# The hp converter. An hp job's SAS predecessor builds a reporting grid and a
# plotting grid in DATA steps and runs PROC HAZPRED over each. TemporalHazard's
# translator, hzr_translate_sas(), already turns each grid's DATA step into an
# R call that builds it; this file evaluates those calls and reads the two
# horizons the template asks for, `years` and `t_max`. Everything else an hp
# job needs (its data, time and event) it reads from hz, by set.

# The translator, or NULL when the installed TemporalHazard is absent or older
# than the version whose output these tests pin. A seam for tests.
.hp_translator <- function() {
  if (!requireNamespace("TemporalHazard", quietly = TRUE) ||
        utils::packageVersion("TemporalHazard") < "1.3.1") {
    return(NULL)
  }
  TemporalHazard::hzr_translate_sas
}

# The base functions a translated grid uses. A grid is evaluated with these
# and nothing else, so one that needs anything more fails and is left for
# review rather than run.
.hp_grid_functions <- c("{", "<-", "(", "data.frame", "c", "rep", "seq", "seq_len", "length", "nrow", "with",
                        "exp", "log", "log10", "sqrt", "abs", "round", "floor", "ceiling", "is.finite", "[", "[<-",
                        "$", "$<-", "rownames<-", "!", "+", "-", "*", "/", "^", ":", "==", "!=", "<", ">", "<=", ">=")

# The translator's grid calls come from the study's own SAS, and evaluating
# them is what its emitted document would do. They are evaluated here with
# only .hp_grid_functions in reach, under an empty environment, so a call to
# anything else, file and system functions included, fails to evaluate.
#
# Evaluates one translated grid, `NAME <- local({ ... })`. Returns the grid's
# name, its times, the expression its times were made from when they are that
# expression's value, and a log-spaced grid's bounds; NULL when it does not
# evaluate. The bounds are read from the seq() itself, since SAS steps by
# (max - min) / 999.9 and the last point falls short of max.
.hp_eval_grid <- function(call) {
  ok <- is.call(call) && identical(call[[1L]], as.name("<-")) && is.name(call[[2L]]) &&
    is.call(call[[3L]]) && identical(call[[3L]][[1L]], as.name("local")) &&
    is.call(call[[3L]][[2L]]) && identical(call[[3L]][[2L]][[1L]], as.name("{"))
  if (!ok) return(NULL)
  base <- new.env(parent = emptyenv())
  for (f in .hp_grid_functions) assign(f, get(f, envir = baseenv()), envir = base)
  env <- new.env(parent = base)
  found <- new.env()
  step <- function(statement) {
    out <- eval(statement, env)
    if (!is.call(statement) || !identical(statement[[1L]], as.name("<-")) || !identical(statement[[2L]], as.name(".v"))) {
      return(out)
    }
    rhs <- statement[[3L]]
    found$values <- rhs
    data <- NULL
    if (is.call(rhs) && identical(rhs[[1L]], as.name("with"))) {
      data <- rhs[[2L]]
      rhs <- rhs[[3L]]
    }
    if (is.call(rhs) && identical(rhs[[1L]], as.name("seq"))) {
      args <- match.call(seq.default, rhs)
      if (!is.null(args$from) && !is.null(args$to)) {
        at <- function(x) if (is.null(data)) eval(x, env) else eval(call("with", data, x), env)
        found$bounds <- c(from = at(args$from), to = at(args$to))
      }
    }
    out
  }
  frame <- tryCatch(withCallingHandlers({
    out <- NULL
    for (statement in as.list(call[[3L]][[2L]])[-1L]) out <- step(statement)
    out
  }, warning = function(w) stop(conditionMessage(w), call. = FALSE)), error = function(e) NULL)
  time <- if (is.data.frame(frame)) suppressWarnings(as.numeric(frame$time)) else NULL
  if (!length(time) || anyNA(time)) return(NULL)
  v <- tryCatch(eval(found$values, env), error = function(e) NULL)
  list(name = tolower(as.character(call[[2L]])), time = time,
       expression = if (is.numeric(v) && isTRUE(all.equal(as.numeric(v), time))) found$values else NULL,
       bounds = found$bounds)
}

# A plotting grid: at least 100 points, evenly spaced in log time.
.hp_log_spaced <- function(time) {
  if (length(time) < 100L || any(time <= 0)) return(FALSE)
  steps <- diff(log(time))
  all(steps > 0) && diff(range(steps)) < 1e-6 * mean(steps)
}

.hp_number <- function(x) format(signif(x, 12L), digits = 15L)

.migrate_hp <- function(evidence, template) {
  none <- data.frame(line = integer(), text = character(), reason = character())
  row <- function(line, text, reason) data.frame(line = as.integer(line), text = text, reason = rep(reason, length(line)))
  source <- evidence$source
  # Comments and string literals are masked across lines first, so neither a
  # block comment's later lines nor a literal's are quoted in the report.
  text <- sub("\\s+$", "", .sas_mask_literals(.sas_mask_comments(source$text)))
  code <- tolower(text)
  comment <- nzchar(trimws(source$text)) & !nzchar(trimws(code))
  blank <- !nzchar(trimws(code))
  text[comment] <- "[comment]"
  step_start <- grepl("^\\s*(proc|data)\\s+[a-z_&%]", code)
  ends_step <- grepl("^\\s*(run|quit)\\s*;\\s*$", code)
  libname <- grepl("^\\s*libname\\b", code)
  # A step runs from its first line to its run;, or to the line before the next step.
  step_lines <- function(s) {
    later <- seq_along(code) > s
    stop_at <- which(later & (step_start | ends_step))
    if (!length(stop_at)) return(seq.int(s, length(code)))
    end <- stop_at[[1L]]
    seq.int(s, if (ends_step[[end]]) end else end - 1L)
  }
  hazpred <- integer()
  for (s in grep("^\\s*proc\\s+hazpred\\b", code)) hazpred <- c(hazpred, step_lines(s))
  original <- function(name) {
    begin <- match(paste0("# MIGRATE-BEGIN: ", name), trimws(template))
    end <- match(paste0("# MIGRATE-END: ", name), trimws(template))
    template[seq.int(begin + 1L, end - 1L)]
  }

  translated <- none
  unresolved <- none
  skipped <- rbind(
    row(which(comment), text[comment], "Comment."),
    row(which(libname), text[libname], "Names a SAS library; hp reads the hz job's estimates by set.")
  )
  outside <- paste("Outside the prediction grids and PROC HAZPRED, and not translated. Figure code and any other",
                   "DATA step are the author's to port.")
  flag <- function(construct, reason) row(NA_integer_, construct, reason)
  claimed <- comment | blank | libname | ends_step
  finish <- function(regions = character(), extra = none) {
    unresolved <- rbind(unresolved, extra)
    # A run; that ends a grid step or a PROC HAZPRED block is listed with it.
    ends <- setdiff(which(ends_step), translated$line)
    ignored <- rbind(skipped, row(ends, text[ends], "Ends a SAS step."))
    rest <- which(!claimed)
    unresolved <- rbind(unresolved, row(rest, text[rest], outside))
    list(regions = regions, translated = translated[order(translated$line), ],
         unresolved = unresolved[order(unresolved$line), ], ignored = ignored[order(ignored$line), ])
  }
  refuse <- function(reason) {
    finish(extra = flag("PROC HAZPRED", reason))
  }

  if (!length(hazpred)) {
    return(refuse("The job has no PROC HAZPRED block, so there is no prediction grid to migrate."))
  }
  translate <- .hp_translator()
  if (is.null(translate)) {
    return(refuse(paste("The hp converter needs TemporalHazard 1.3.1 or later, whose hzr_translate_sas() reads",
                        "PROC HAZPRED; the job was not migrated and keeps every EDIT: marker.")))
  }
  path <- file.path(evidence$root, evidence$paths[["source"]])
  job <- tryCatch(suppressWarnings(translate(path)), error = function(e) e)
  if (inherits(job, "error")) {
    # Its message can quote the source, and the report's reasons are not masked.
    return(refuse(paste("TemporalHazard::hzr_translate_sas() stopped on this job, so it was not migrated. Run it",
                        "on the source locally to read why.")))
  }

  why <- "PROC HAZPRED; the template's predict() calls replace it."
  translated <- rbind(translated, row(hazpred, text[hazpred], why))
  claimed[hazpred] <- TRUE

  # The translator's reasons can quote the source, so they go into the job and
  # the report gets a fixed sentence, as in hz.
  notes <- character()
  for (i in seq_len(nrow(job$untranslated))) {
    construct <- job$untranslated$construct[[i]]
    reason <- if (identical(toupper(construct), "CLEVEL")) {
      paste("HAZPRED's CLEVEL= is not migrated. The template's bands are +/-1 SD (CLEVEL <- 0.68268948); change",
            "CLEVEL by hand if the SAS job asked for another level.")
    } else {
      paste("Not carried by TemporalHazard::hzr_translate_sas(). Its reason can quote the source, so it is",
            "written into the job beside the horizons, not here.")
    }
    unresolved <- rbind(unresolved, row(job$untranslated$line[[i]], construct, reason))
    notes <- c(notes, paste0("#   ", unlist(strsplit(paste0(construct, ": ", job$untranslated$reason[[i]]), "\n"))))
  }

  # The grids, evaluated, each one a reporting or a plotting grid.
  grids <- Filter(Negate(is.null), lapply(job$calls[grep("^grid(_[0-9]+)?$", names(job$calls))], .hp_eval_grid))
  plotting <- vapply(grids, function(g) .hp_log_spaced(g$time), logical(1L))
  distinct <- function(gs) gs[!duplicated(lapply(gs, `[[`, "time"))]
  reporting_grids <- distinct(grids[!plotting])
  plotting_grids <- distinct(grids[plotting])

  # The DATA steps that build each grid, by the name the translator gives it.
  grid_lines <- function(gs) {
    names <- unique(vapply(gs, `[[`, character(1L), "name"))
    out <- integer()
    for (n in names) {
      pattern <- paste0("^\\s*data\\s+(work\\.)?", n, "\\b")
      for (s in grep(pattern, code)) out <- c(out, step_lines(s))
    }
    setdiff(out, which(comment | blank))
  }

  years <- NULL
  if (length(reporting_grids) == 1L) {
    g <- reporting_grids[[1L]]
    years <- if (is.null(g$expression)) {
      paste0("c(", paste(.hp_number(g$time), collapse = ", "), ")")
    } else {
      paste(deparse(g$expression, width.cutoff = 500L), collapse = " ")
    }
    lines <- grid_lines(reporting_grids)
    translated <- rbind(translated, row(lines, text[lines], "Builds the reporting grid; migrated to `years`."))
    claimed[lines] <- TRUE
  } else if (length(reporting_grids) > 1L) {
    why <- "The job builds more than one reporting grid, and they disagree, so `years` was not migrated."
    unresolved <- rbind(unresolved, flag("reporting grid", why))
  }

  t_max <- NULL
  if (length(plotting_grids) == 1L) {
    g <- plotting_grids[[1L]]
    lines <- grid_lines(plotting_grids)
    if (is.numeric(g$bounds) && length(g$bounds) == 2L && all(is.finite(g$bounds))) {
      t_max <- .hp_number(exp(g$bounds[["to"]]))
      why <- "Builds the plotting grid; its upper bound is migrated to `t_max`."
      translated <- rbind(translated, row(lines, text[lines], why))
      claimed[lines] <- TRUE
      if (abs(g$bounds[["from"]] + 8) > 1e-8) {
        why <- paste("The SAS plotting grid does not start at log time -8, where the template's grid chunk starts;",
                     "change that chunk by hand if the start matters.")
        unresolved <- rbind(unresolved, flag("plotting grid", why))
      }
    } else {
      why <- "The plotting grid's upper bound was not read from its seq(), so `t_max` was not migrated."
      unresolved <- rbind(unresolved, flag("plotting grid", why))
    }
  } else if (length(plotting_grids) > 1L) {
    why <- "The job builds more than one plotting grid, and they disagree, so `t_max` was not migrated."
    unresolved <- rbind(unresolved, flag("plotting grid", why))
  }

  # The fits PROC HAZPRED read. INHAZ= names a SAS dataset, not an hz fit, so
  # FIT_NAME keeps its marker and the job says what the SAS read.
  inhaz <- unique(unlist(regmatches(code[hazpred], gregexpr("inhaz\\s*=\\s*[a-z_&][a-z0-9_.&]*", code[hazpred]))))
  inhaz <- unique(sub("^inhaz\\s*=\\s*", "", inhaz))
  regions <- character()
  if (length(inhaz)) {
    read <- paste0("# The SAS job read INHAZ=", paste(inhaz, collapse = ", "),
                   "; FIT_NAME names the hz fit that replaces ", if (length(inhaz) > 1L) "them." else "it.")
    regions[["hp-upstream"]] <- paste(c(original("hp-upstream"), read), collapse = "\n")
  }
  if (length(inhaz) > 1L) {
    why <- paste("PROC HAZPRED reads more than one fitted model. A stratified hp job reads the per-stratum fits",
                 "and never the overall one; FIT_NAME names one fit, so check which.")
    unresolved <- rbind(unresolved, flag("INHAZ", why))
  }

  horizons <- original("hp-horizons")
  if (!is.null(years) || !is.null(t_max) || length(notes)) {
    body <- horizons
    if (!is.null(years)) body[grep("^years <- ", body)] <- paste0("years <- ", years, "   # reporting: the table")
    if (!is.null(t_max)) body[grep("^t_max <- ", body)] <- paste0("t_max <- ", t_max, "   # plotting: the curves")
    if (!is.null(years) && !is.null(t_max)) {
      body <- c("# Table horizons and curve limit, migrated from the SAS job's prediction grids,",
                "# in the fit's time units.", body[-grep("^# (EDIT:|Table horizons)", body)])
    }
    if (length(notes)) {
      body <- c("# The SAS constructs the translator did not carry, which the migration report lists:", notes, "", body)
    }
    regions[["hp-horizons"]] <- paste(body, collapse = "\n")
  }
  if (!is.null(years) && !is.null(t_max)) {
    note <- c("     Both grids below were migrated from the SAS job's prediction grids. They",
              "     answer different questions, and a wrong grid does not error -- it",
              "     produces a plausible nomogram.")
    regions[["hp-grid-note"]] <- paste(note, collapse = "\n")
  }
  finish(regions)
}
