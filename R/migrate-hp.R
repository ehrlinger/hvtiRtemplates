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
       # Kept only when it names no column: a grid built over a SET reads
       # with(<grid>[1L, ], ...), and the job has no such grid.
       expression = if (is.numeric(v) && isTRUE(all.equal(as.numeric(v), time)) && !length(all.vars(found$values))) {
         found$values
       },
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
  # DATALINES records are not code, and the report masks code: they are
  # blanked before anything reads the source, and listed as withheld.
  inline <- .sas_inline_data(evidence$source)
  source <- inline$source
  # Comments and string literals are masked across lines first, so neither a
  # block comment's later lines nor a literal's are quoted in the report.
  text <- sub("\\s+$", "", .sas_mask_literals(.sas_mask_comments(source$text)))
  code <- tolower(text)
  withheld <- seq_along(code) %in% inline$withheld$line
  comment <- nzchar(trimws(evidence$source$text)) & !nzchar(trimws(code)) & !withheld
  blank <- !nzchar(trimws(code))
  text[comment] <- "[comment]"
  # A PROC HAZPRED may sit inside the %HAZPRED( ... ); wrapper, on its line or alone above it.
  wrap_open <- grepl("^\\s*%hazpred\\s*\\(", code)
  step_start <- grepl("^\\s*(%hazpred\\s*\\(\\s*)?(proc|data)\\s+[a-z_&%]", code) | wrap_open
  # A line of nothing but run; and quit; statements, and any line holding one.
  ends_step <- grepl("^\\s*((run|quit)\\s*;\\s*)+$", code)
  has_end <- grepl("(^|;)\\s*(run|quit)\\s*;", code)
  libname <- grepl("^\\s*libname\\b", code)
  # A step runs from its first line to the first line holding its run; or
  # quit;, which may be the first line itself, or to the line before the next
  # step. Comment and blank lines inside it are not claimed by it.
  step_lines <- function(s) {
    stop_at <- which(seq_along(code) >= s & (has_end | (step_start & seq_along(code) > s)))
    last <- if (!length(stop_at)) length(code) else if (has_end[[stop_at[[1L]]]]) stop_at[[1L]] else stop_at[[1L]] - 1L
    lines <- seq.int(s, last)
    lines[!comment[lines] & !blank[lines]]
  }
  # Each PROC HAZPRED block's lines, and its header up to the PROC statement's
  # semicolon, which may continue onto later lines. A wrapped block ends at the
  # wrapper's closing );.
  hazpred <- integer()
  headers <- character()
  for (s in grep("^\\s*(%hazpred\\s*\\(\\s*)?proc\\s+hazpred\\b", code)) {
    open_above <- s > 1L && grepl("^\\s*%hazpred\\s*\\(\\s*$", code[[s - 1L]])
    if (wrap_open[[s]] || open_above) {
      close <- which(seq_along(code) >= s & grepl("(;\\s*|^\\s*)\\)\\s*;\\s*$", code))
      lines <- seq.int(if (open_above) s - 1L else s, if (length(close)) close[[1L]] else length(code))
      lines <- lines[!comment[lines] & !blank[lines]]
    } else {
      lines <- step_lines(s)
    }
    hazpred <- c(hazpred, lines)
    statement <- sub(";.*$", "", sub("^.*?proc\\s+hazpred\\b", "", paste(code[lines[lines >= s]], collapse = " "), perl = TRUE))
    headers[[as.character(s)]] <- statement
  }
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
    rest <- which(!claimed & !withheld)
    unresolved <- rbind(unresolved, row(rest, text[rest], outside))
    # The withheld-source marker needs a region to sit in.
    if (!length(regions)) regions <- c("hp-upstream" = paste(original("hp-upstream"), collapse = "\n"))
    .sas_inline_result(list(regions = regions, translated = translated[order(translated$line), ],
                            unresolved = unresolved[order(unresolved$line), ],
                            ignored = ignored[order(ignored$line), ]), inline)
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
    # The last DATA step of that name before the PROC HAZPRED that reads it.
    for (n in names) {
      reads <- as.integer(names(headers)[grepl(paste0("\\bdata\\s*=\\s*(work\\.)?", n, "\\b"), headers)])
      steps <- grep(paste0("^\\s*data\\s+(work\\.)?", n, "\\b"), code)
      if (length(reads)) steps <- steps[steps < reads[[1L]]]
      if (length(steps)) out <- c(out, step_lines(steps[[length(steps)]]))
    }
    out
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
    # The seq() bound is the horizon only when the grid's times are exp() of
    # that sequence: within one step of the last point, never past it. A grid
    # whose times are rescaled, months = exp(ln_t) * 12, fails this.
    step <- mean(diff(log(g$time)))
    on_scale <- is.numeric(g$bounds) && length(g$bounds) == 2L && all(is.finite(g$bounds)) &&
      g$bounds[["to"]] >= log(max(g$time)) - 1e-8 && g$bounds[["to"]] - log(max(g$time)) <= step * (1 + 1e-6) &&
      abs(g$bounds[["from"]] - log(min(g$time))) < 1e-8
    if (on_scale) {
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
      why <- paste("The plotting grid's times are not exp() of the sequence it steps through, so its upper bound",
                   "is not its horizon in the fit's units, and `t_max` was not migrated.")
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

  # A PROC HAZPRED that sets CLEVEL= asked for bands other than the template's
  # +/-1 SD. The level is not migrated, since hp draws its bands beside ac's,
  # but the job must not render on 0.68268948 until someone has chosen it.
  # CLIMITS= is the same choice: the translator carries it into predict()'s
  # level, so it reaches the report only from here.
  levels <- c("CLEVEL", "CLIMITS")[c(any(grepl("\\bclevel\\s*=", code[hazpred])), any(grepl("\\bclimits\\s*=", code[hazpred])))]
  if ("CLIMITS" %in% levels && !"CLIMITS" %in% toupper(unresolved$text)) {
    unresolved <- rbind(unresolved, flag("CLIMITS", paste(
      "HAZPRED's CLIMITS= is not migrated. The template's bands are +/-1 SD (CLEVEL <- 0.68268948); change",
      "CLEVEL by hand if the SAS job asked for another level."
    )))
  }
  if (length(levels)) {
    marker <- c(paste0("# EDIT: the SAS job's PROC HAZPRED set ", paste0(levels, "=", collapse = " and "),
                       ". Set CLEVEL to match it, or keep +/-1 SD on"),
                "# purpose; the migration report has the row.")
    regions[["hp-clevel"]] <- paste(c(marker, original("hp-clevel")), collapse = "\n")
  }

  plot <- .hp_plot_regions(code, original)
  regions <- c(regions, plot$regions)
  unresolved <- rbind(unresolved, plot$unresolved)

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

# The figures' axes, read from the job's %PLOT calls: the survival figure is a call with a tuple whose Y=
# names a survival column, the hazard figure one whose Y= names a hazard column. AXISX ORDER= gives X_MAX
# and X_BREAKS, read only when every such call agrees and the plotted time is in years, the template's
# PLOT_UNIT; the hazard call's AXISY ORDER= gives HAZ_Y_MAX, in percent per year as SAS plotted it.
# Error bars drawn at events a DATA step picked by patient are left to CI_TIMES, with a row in the report.
.hp_plot_regions <- function(code, original) {
  none <- data.frame(line = integer(), text = character(), reason = character())
  found <- new.env(parent = emptyenv())
  found$unresolved <- none
  flag <- function(line, construct, reason) {
    found$unresolved <- rbind(found$unresolved, data.frame(line = as.integer(line), text = construct, reason = reason))
  }
  scan <- .ac_scan_text(paste(code, collapse = "\n"))
  drawn <- list()
  plots <- .sas_calls(code, "plot")
  for (call in plots) {
    if (.ac_conditional(scan, call$from)) next
    statements <- .sas_plot_statements(call$text)
    ys <- vapply(Filter(function(s) s$name == "tuple", statements), function(s) tolower(s$args$y %||% ""), character(1L))
    kind <- if (any(grepl("haz", ys))) "hazard" else if (any(grepl("surv", ys))) "survival" else NA_character_
    if (!is.na(kind)) {
      drawn[[length(drawn) + 1L]] <- list(line = call$start, from = call$from, kind = kind, statements = statements)
    }
  }
  regions <- character()
  if (!length(drawn)) return(list(regions = regions, unresolved = none))
  option <- function(d, name, key) {
    s <- Filter(function(s) s$name == name, d$statements)
    if (length(s)) tolower(trimws(s[[1L]]$args[[key]] %||% NA_character_)) else NA_character_
  }
  axis_range <- function(order) {
    parts <- regmatches(order, regexec("^\\(?\\s*([0-9.]+)\\s+to\\s+([0-9.]+)\\s+by\\s+([0-9.]+)\\s*\\)?$", order))[[1L]]
    numbers <- suppressWarnings(as.numeric(parts[-1L]))
    if (length(numbers) == 3L && !anyNA(numbers) && numbers[[1L]] == 0 && numbers[[3L]] > 0 && numbers[[2L]] > 0) numbers else NULL
  }
  first <- drawn[[1L]]$line

  xs <- unique(unlist(lapply(drawn, function(d) {
    vapply(Filter(function(s) s$name == "tuple", d$statements), function(s) tolower(s$args$x %||% ""), character(1L))
  })))
  # Every tuple must plot years, as the shared axis is read in years: the prediction grids' YEARS, or a data
  # interval (IV_...) that no step reassigns. A name such as T, made from years by a DATA step, says nothing.
  # A step "reassigns" an interval by assigning it, renaming another column to it, or naming an SQL column
  # AS it. Only a plain name reaches the regex; anything else is not in years.
  in_years <- function(x) {
    made <- function(v) {
      patterns <- paste0(c("(^|[;[:space:]])", "rename\\s*=\\s*\\([^)]*=\\s*", "\\bas\\s+"), v,
                         c("\\s*=", "\\b", "\\b"))
      any(vapply(patterns, function(p) any(grepl(p, code)), logical(1L)))
    }
    plain <- grepl("^iv_[a-z0-9_]+$", x)
    x %in% c("years", "year") | (plain & !vapply(ifelse(plain, x, "iv_"), made, logical(1L)))
  }
  # And each tuple's dataset must reach its %PLOT unchanged from the step whose OUT= made it (PROC HAZPRED's,
  # or %KAPLAN's for the Kaplan-Meier points), as .sas_unchanged() proves; a name check alone missed
  # years = years * 12 on the way.
  # .sas_unchanged() reads lower case with comments masked, offsets kept, and the other %PLOT calls
  # blanked: they draw and write no data, and their % would read as a macro call.
  joined <- tolower(paste(.sas_mask_comments(code), collapse = "\n"))
  for (other in plots) substr(joined, other$from, other$to) <- strrep(" ", other$to - other$from + 1L)
  plain <- function(x) grepl("^[a-z_][a-z0-9_]*$", x)
  # A %KAPLAN call is the house macro, whose source is known: it writes its OUT= (EVENT by default) and its
  # scratch datasets, and nothing else. One that writes none of those under a tuple's dataset name is blanked
  # for that tuple, as the Kaplan-Meier points' %KAPLAN commonly follows PROC HAZPRED. Any other macro declines.
  kaplans <- .sas_calls(code, "kaplan")
  kaplan_writes <- function(k) {
    out <- regmatches(tolower(k$text), regexec("\\bout\\s*=\\s*([a-z_][a-z0-9_]*)", tolower(k$text)))[[1L]]
    .sas_kaplan_writes(if (length(out)) out[[2L]] else NA_character_)
  }
  provenance <- unlist(lapply(drawn, function(d) {
    lapply(Filter(function(s) s$name == "tuple", d$statements), function(t) {
      ds <- tolower(t$args$set %||% "")
      v <- tolower(t$args$x %||% "")
      if (!plain(ds) || !plain(v)) return("a tuple's SET= or X= is not a plain name")
      made <- gregexpr(paste0("\\bout\\s*=\\s*", ds, "\\b"), substr(joined, 1L, d$from - 1L), perl = TRUE)[[1L]]
      # Only PROC HAZPRED's OUT= or a %KAPLAN's makes the plotted data. A later PROC SORT or MEANS with OUT= of the
      # same name, reading a rescaled copy, stays inside the span, where .sas_unchanged() declines it.
      producer <- vapply(made, function(at) {
        before <- substr(joined, 1L, at - 1L)
        semis <- gregexpr(";", before, fixed = TRUE)[[1L]]
        statement <- substr(before, if (semis[[1L]] == -1L) 1L else max(semis) + 1L, nchar(before))
        grepl("^\\s*(%hazpred\\s*\\(\\s*)?proc\\s+hazpred\\b", statement, perl = TRUE) ||
          any(vapply(kaplans, function(k) k$from <= at && at <= k$to, logical(1L)))
      }, logical(1L))
      if (made[[1L]] == -1L || !any(producer)) {
        return(paste("no PROC HAZPRED or %KAPLAN before the %PLOT makes", ds, "with OUT="))
      }
      last <- max((made + attr(made, "match.length") - 1L)[producer])
      text <- joined
      for (k in kaplans) {
        if (k$to < d$from && !ds %in% kaplan_writes(k)) substr(text, k$from, k$to) <- strrep(" ", k$to - k$from + 1L)
      }
      .sas_unchanged(text, ds, v, last + 1L, d$from - 1L)
    })
  }))
  orders <- unique(vapply(drawn, option, character(1L), name = "axisx", key = "order"))
  if (length(orders) > 1L || anyNA(orders)) {
    flag(first, "AXISX ORDER=", paste("The %PLOT calls disagree on the time axis, or some leave it out, so X_MAX and",
                                      "X_BREAKS were not migrated."))
  } else if (!all(in_years(xs))) {
    flag(first, "AXISX ORDER=", paste(
      "A %PLOT tuple plots a time that is not known to be in years (X= is not YEARS, or an IV_ interval no step",
      "reassigns), so the axis's unit is not known and X_MAX and X_BREAKS were not migrated. Set them, with",
      "PLOT_UNIT and DATA_UNIT, by hand."
    ))
  } else if (length(provenance)) {
    flag(first, "AXISX ORDER=", paste0(
      "Between the step that made a plotted dataset and its %PLOT, ", provenance[[1L]], ", so the axis's unit is ",
      "not known and X_MAX and X_BREAKS were not migrated. Set them, with PLOT_UNIT and DATA_UNIT, by hand."
    ))
  } else if (is.null(axis_range(orders))) {
    flag(first, "AXISX ORDER=", "AXISX ORDER= is not \"0 to <last> by <step>\", so X_MAX and X_BREAKS were not migrated.")
  } else {
    numbers <- axis_range(orders)
    breaks <- seq(numbers[[1L]], numbers[[2L]], by = numbers[[3L]])
    regions[["hp-x-axis"]] <- paste(c(
      "# The time axis, in PLOT_UNIT, migrated from the SAS %PLOT calls' AXISX ORDER=: where it ends and its ticks.",
      paste0("X_MAX <- ", format(numbers[[2L]], trim = TRUE)),
      paste0("X_BREAKS <- c(", paste(format(breaks, trim = TRUE), collapse = ", "), ")")
    ), collapse = "\n")
  }

  hazard <- Filter(function(d) d$kind == "hazard", drawn)
  if (length(hazard)) {
    tops <- unique(vapply(hazard, option, character(1L), name = "axisy", key = "order"))
    numbers <- if (length(tops) == 1L && !is.na(tops)) axis_range(tops) else NULL
    if (is.null(numbers)) {
      if (!all(is.na(tops))) {
        flag(hazard[[1L]]$line, "AXISY ORDER=", paste("The hazard figure's AXISY ORDER= is not one \"0 to <top> by <step>\",",
                                                      "so HAZ_Y_MAX was not migrated."))
      }
    } else if (numbers[[2L]] <= 1) {
      flag(hazard[[1L]]$line, "AXISY ORDER=", paste(
        "The hazard figure's axis tops out at", format(numbers[[2L]]), "which reads as a fraction, not percent per year",
        "(SAS jobs plot the hazard times 100), so HAZ_Y_MAX was not migrated."
      ))
    } else {
      regions[["hp-haz-y-max"]] <- paste(c(
        "# The top of the hazard axis, in percent per PLOT_UNIT, migrated from the SAS hazard figure's AXISY ORDER=.",
        paste0("HAZ_Y_MAX <- ", format(numbers[[2L]], trim = TRUE))
      ), collapse = "\n")
    }
  }

  ebar <- vapply(drawn, function(d) {
    any(vapply(Filter(function(s) s$name == "tuple", d$statements), function(s) identical(s$args$ebar, "1"), logical(1L)))
  }, logical(1L))
  if (any(ebar)) {
    flag(drawn[ebar][[1L]]$line, "TUPLE EBAR=1", paste(
      "The SAS figure drew error bars at the events its DATA step kept limits for, picked by patient. Name those",
      "times in CI_TIMES; the template cannot read them from the source."
    ))
  }
  list(regions = regions, unresolved = found$unresolved)
}
