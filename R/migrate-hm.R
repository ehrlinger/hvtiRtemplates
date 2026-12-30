# The hm converter. An hm job's SAS predecessor screens covariates with a
# PROC HAZARD SELECTION statement, usually inside a macro, beside macros it
# never calls and a %check refit. The template reads the candidate lists from
# the .sas itself at render time, so this converter does not transcribe them:
# it names the file and the macro to read, and fills the screen's settings,
# its shape parameters and the calibration horizon. PROC HAZARD is parsed by
# TemporalHazard's translator, as in the hz converter.

.migrate_hm <- function(evidence, template) {
  none <- data.frame(line = integer(), text = character(), reason = character())
  row <- function(line, text, reason) data.frame(line = as.integer(line), text = text, reason = rep(reason, length(line)))
  # DATALINES records are not code, and the report masks code: they are
  # blanked before anything reads the source, and listed as withheld.
  inline <- .sas_inline_data(evidence$source)
  source <- inline$source
  # The macro names keep their case, which the template's grep() needs.
  masked <- sub("\\s+$", "", .sas_mask_literals(.sas_mask_comments(source$text)))
  code <- tolower(masked)
  text <- masked
  withheld <- seq_along(code) %in% inline$withheld$line
  comment <- nzchar(trimws(evidence$source$text)) & !nzchar(trimws(code)) & !withheld
  blank <- !nzchar(trimws(code))
  text[comment] <- "[comment]"
  original <- function(name) {
    begin <- match(paste0("# MIGRATE-BEGIN: ", name), trimws(template))
    end <- match(paste0("# MIGRATE-END: ", name), trimws(template))
    template[seq.int(begin + 1L, end - 1L)]
  }

  # Macros: each definition's span, and whether the file calls it outside it.
  defs <- grep("^\\s*%macro\\s+[a-z_][a-z0-9_]*", code)
  macro_name <- sub("^\\s*%macro\\s+([a-z_][a-z0-9_]*).*$", "\\1", code[defs])
  # Each %MEND closes the innermost open definition, as SAS pairs them.
  macro_end <- rep(length(code), length(defs))
  stack <- integer()
  for (i in seq_along(code)) {
    if (i %in% defs) stack <- c(stack, match(i, defs))
    if (length(stack) && grepl("(^|;)\\s*%mend\\b", code[[i]])) {
      macro_end[[stack[[length(stack)]]]] <- i
      stack <- stack[-length(stack)]
    }
  }
  # A macro runs when a line that runs calls it: from outside every macro, or
  # from inside macros that all run. Settled by iterating from none running.
  called <- rep(FALSE, length(defs))
  line_runs <- function(l) all(called[defs <= l & macro_end >= l])
  repeat {
    now <- vapply(seq_along(defs), function(i) {
      hits <- grep(paste0("%", macro_name[[i]], "(?![a-z0-9_])"), code, perl = TRUE)
      hits <- hits[!(hits %in% seq.int(defs[[i]], macro_end[[i]]))]
      any(vapply(hits, line_runs, logical(1L)))
    }, logical(1L))
    if (identical(now, called)) break
    called <- now
  }
  macro_of <- function(line) {
    inside <- which(defs <= line & macro_end >= line)
    if (length(inside)) inside[[length(inside)]] else NA_integer_
  }

  # PROC HAZARD blocks, in file order, as the translator numbers its fits.
  starts <- grep("^\\s*(%hazard\\s*\\(\\s*)?proc\\s+hazard\\b", code)
  block_lines <- lapply(starts, function(s) {
    ends <- which(seq_along(code) > s & grepl("^\\s*(proc|data)\\s+[a-z_&%]|(^|;)\\s*%mend\\b|(^|;)\\s*run\\s*;", code))
    last <- if (!length(ends)) length(code) else if (grepl("run\\s*;", code[[ends[[1L]]]])) ends[[1L]] else ends[[1L]] - 1L
    lines <- seq.int(s, last)
    lines[!comment[lines] & !blank[lines]]
  })

  unresolved <- none
  translated <- none
  ignored <- row(which(comment), text[comment], "Comment.")
  claimed <- comment | blank | withheld
  outside <- paste("Outside the SELECTION screen and %DECILES, and not translated: another PROC HAZARD block (a %check",
                   "refit, a macro the job never calls) or a DATA step, for the author to review.")
  flag <- function(construct, reason) row(NA_integer_, construct, reason)
  notes <- character()
  note_head <- "# EDIT: review these SAS constructs, which the translator did not carry, before fitting:"
  finish <- function(regions = character(), extra = none) {
    rest <- which(!claimed)
    unresolved <- rbind(unresolved, extra, row(rest, text[rest], outside))
    # A refused job still carries the translator's notes the report points to.
    if (!length(regions)) {
      regions <- c("hm-sas" = paste(c(if (length(notes)) c(note_head, notes, ""), original("hm-sas")), collapse = "\n"))
    }
    .sas_inline_result(list(regions = regions, translated = translated[order(translated$line), ],
                            unresolved = unresolved[order(unresolved$line), ],
                            ignored = ignored[order(ignored$line), ]), inline)
  }
  refuse <- function(reason) finish(extra = flag("PROC HAZARD", reason))

  if (!length(starts)) {
    return(refuse("The job has no PROC HAZARD block, so there is no screen to migrate."))
  }
  translate <- .hz_translator()
  if (is.null(translate)) {
    return(refuse(paste("The hm converter needs TemporalHazard 1.3.1 or later, whose hzr_translate_sas() reads",
                        "PROC HAZARD; the job was not migrated and keeps every EDIT: marker.")))
  }
  path <- file.path(evidence$root, evidence$paths[["source"]])
  job <- tryCatch(suppressWarnings(translate(path)), error = function(e) e)
  if (inherits(job, "error")) {
    # Its message can quote the source, and the report's reasons are not masked.
    return(refuse(paste("TemporalHazard::hzr_translate_sas() stopped on this job, so it was not migrated. Run it",
                        "on the source locally to read why.")))
  }

  # The translator's reasons can quote the source, so they go into the job and
  # the report gets a fixed sentence, as in hz.
  for (i in seq_len(nrow(job$untranslated))) {
    construct <- job$untranslated$construct[[i]]
    why <- paste("Not carried by TemporalHazard::hzr_translate_sas(). Its reason can quote the source, so it is",
                 "written into the job beside SAS_MACRO, not here.")
    unresolved <- rbind(unresolved, row(job$untranslated$line[[i]], construct, why))
    notes <- c(notes, paste0("#   ", unlist(strsplit(paste0(construct, ": ", job$untranslated$reason[[i]]), "\n"))))
  }

  # TemporalHazard from #404 translates no PROC HAZARD step that holds a SAS
  # macro reference (sle=&sle), so its screen has no fit to read. Say so when
  # the screen cannot be found, rather than that the job has none.
  macro_step <- any(grepl("^SAS macros in a PROC HAZARD step", job$untranslated$reason))
  macro_why <- if (macro_step) {
    paste("", "A PROC HAZARD block uses SAS macros, which hzr_translate_sas() does not expand; run the job once in",
          "SAS with `options mprint;` and migrate the expanded step.")
  } else {
    ""
  }

  # The translator's fits, fit, fit_2, ..., one per block, paired in order.
  fit_names <- grep("^fit(_[0-9]+)?$", names(job$calls), value = TRUE)
  fit_names <- fit_names[order(as.integer(sub("^fit_?", "", sub("^fit$", "fit_1", fit_names))))]
  if (length(fit_names) != length(starts)) {
    return(refuse(paste0(paste("The translator's fits do not pair one each with the file's PROC HAZARD blocks (a",
                               "%repeat expansion, or a block it will not translate), so the screen could not be",
                               "located."), macro_why)))
  }
  rhs <- lapply(fit_names, function(n) {
    call <- job$calls[[n]]
    if (is.call(call) && identical(call[[1L]], as.name("<-"))) call[[3L]] else NULL
  })
  stepwise <- vapply(rhs, function(r) is.call(r) && identical(r[[1L]], as.name("hzr_stepwise")), logical(1L))
  arg <- function(r, name) if (is.call(r) && name %in% names(r)) r[[name]] else NULL
  # A maxsteps=0 refit scores what the screen left out; it is a %check, not the screen.
  check <- vapply(rhs, function(r) identical(as.numeric(arg(r, "max_steps")), 0), logical(1L))
  macro <- vapply(starts, macro_of, integer(1L))
  # The translator names the fits that sit in a macro nothing runs, too.
  live <- vapply(starts, line_runs, logical(1L)) & !(fit_names %in% names(job$not_run))
  screens <- which(stepwise & !check & live)
  if (!length(screens)) {
    return(refuse(paste0(paste("No PROC HAZARD block that runs carries a SELECTION screen, so there is nothing to",
                               "migrate; a job with no screen is an hz job."), macro_why)))
  }
  if (length(screens) > 1L) {
    return(refuse(paste("More than one PROC HAZARD block that runs carries a SELECTION screen, and which one this",
                        "job replaces is the author's choice, so the screen was not migrated.")))
  }
  k <- screens[[1L]]
  screen <- rhs[[k]]
  lines <- block_lines[[k]]
  translated <- rbind(translated, row(lines, text[lines], "The SELECTION screen, read through hzr_translate_sas()."))
  claimed[lines] <- TRUE
  regions <- character()

  # The file and the macro the template reads the candidate lists from.
  folders <- strsplit(evidence$paths[["source"]], "/", fixed = TRUE)[[1L]]
  folders[[1L]] <- sub("^[0-9]+_", "", folders[[1L]])
  sas_job <- paste0("SAS_JOB   <- c(", paste(encodeString(folders, quote = "\""), collapse = ", "), ")")
  m <- macro[[k]]
  sas_macro <- NULL
  if (!is.na(m)) {
    # The macro line's own case: the template's grep() is case-sensitive.
    words <- regmatches(masked[[defs[[m]]]], regexec("^\\s*(%[A-Za-z]+)\\s+([A-Za-z_][A-Za-z0-9_]*)", masked[[defs[[m]]]]))[[1L]]
    sas_macro <- paste0("^\\\\s*", words[[2L]], "\\\\s+", words[[3L]], "([^A-Za-z0-9_]|$)")
    def_lines <- c(defs[[m]], macro_end[[m]])
    translated <- rbind(translated, row(def_lines, text[def_lines], "Defines the macro holding the screen; SAS_MACRO names it."))
    claimed[def_lines] <- TRUE
  } else {
    why <- paste("The screen is not inside a macro, so SAS_MACRO, where the template starts reading the candidate",
                 "blocks, was not migrated. Set it to a pattern for a line just above the screen.")
    unresolved <- rbind(unresolved, flag("SAS_MACRO", why))
  }
  body <- c("# Migrated: the SAS job this one was migrated from, and the macro holding its", "# SELECTION screen.",
            sas_job, "", if (is.null(sas_macro)) original("hm-sas")[grep("^SAS_MACRO", original("hm-sas"))] else
              paste0("SAS_MACRO <- \"", sas_macro, "\""))
  if (is.null(sas_macro)) body <- c("# EDIT: the macro holding the SAS job's SELECTION screen.", body)
  if (length(notes)) {
    body <- c(note_head, notes, "", body)
  }
  regions[["hm-sas"]] <- paste(body, collapse = "\n")

  # The screen's settings, each a number in its hzr_stepwise() call.
  settings <- list(SLENTRY = arg(screen, "slentry"), SLSTAY = arg(screen, "slstay"), MAX_STEPS = arg(screen, "max_steps"))
  numeric_setting <- vapply(settings, function(x) is.numeric(x) && length(x) == 1L && is.finite(x), logical(1L))
  # A value the translator cannot read, sle=&sle, falls back to its default in
  # the call and is reported without a line, so it voids that setting anywhere.
  unread <- sub("^non-numeric value for ", "", job$untranslated$reason[grepl("^non-numeric value for ", job$untranslated$reason)])
  numeric_setting[c(SLENTRY = "SLENTRY", SLSTAY = "SLSTAY", MAX_STEPS = "MAXSTEPS") %in% unread] <- FALSE
  # A setting the SAS leaves out takes the translator's default, which is not
  # the SAS's to have said, so only a stated one migrates.
  statement <- regmatches(paste(code[lines], collapse = " "),
                          regexpr("\\b(selection|select|stepwise)\\b[^;]*;", paste(code[lines], collapse = " ")))
  stated <- vapply(c(SLENTRY = "sle|slentry", SLSTAY = "sls|slstay", MAX_STEPS = "maxs|maxsteps"),
                   function(k) any(grepl(paste0("\\b(", k, ")\\s*="), statement)), logical(1L))
  numeric_setting <- numeric_setting & stated
  # The template's screen runs both ways; a one-way or backward SAS screen does not migrate.
  direction <- arg(screen, "direction")
  if (!is.null(direction) && !identical(direction, "both")) numeric_setting[] <- FALSE
  conserve <- arg(arg(screen, "control"), "conserve")
  conserve_note <- if (is.logical(conserve) && length(conserve) == 1L && !is.na(conserve)) {
    c(paste0("# The SAS screen ran with ", if (conserve) "CONSERVE" else "NOCONSERVE", "; edit-fit sets conserve in ctl1 and ctl2."))
  }
  if (all(numeric_setting)) {
    selection <- c("# Migrated from the SAS job's SELECTION statement.", conserve_note,
                   paste0("SLENTRY   <- ", format(settings$SLENTRY, digits = 15L), "   # SAS sle="), "",
                   paste0("SLSTAY    <- ", format(settings$SLSTAY, digits = 15L), "   # SAS sls="), "",
                   paste0("MAX_STEPS <- ", format(as.integer(settings$MAX_STEPS)), "   # SAS maxsteps="))
    regions[["hm-selection"]] <- paste(selection, collapse = "\n")
  } else {
    why <- paste("A SELECTION setting is not stated as a number, or the screen does not run both ways as the",
                 "template's does, so SLENTRY, SLSTAY and MAX_STEPS were not migrated.")
    unresolved <- rbind(unresolved, flag("SELECTION", why))
  }

  # The shape parameters: the screen's base phases, named as hz names them.
  base <- job$calls[[paste0(fit_names[[k]], "_base")]]
  base <- if (is.call(base) && identical(base[[1L]], as.name("<-"))) base[[3L]] else NULL
  phases <- arg(base, "phases")
  phase_calls <- if (is.call(phases) && identical(phases[[1L]], as.name("list"))) as.list(phases)[-1L] else list()
  types <- vapply(phase_calls, function(p) if (.hz_literal_phase(p) && is.character(p[[2L]])) p[[2L]] else NA_character_,
                  character(1L))
  phase_names <- unname(.hz_phase_names[types])
  if (length(types) && !anyNA(phase_names) && !anyDuplicated(phase_names)) {
    evaluated <- stats::setNames(lapply(phase_calls, eval, envir = asNamespace("TemporalHazard")), phase_names)
    shape <- TemporalHazard::hzr_theta_names(evaluated)
    # Four names to a line, as the template writes them.
    quoted <- encodeString(shape, quote = "\"")
    rows <- vapply(split(quoted, ceiling(seq_along(quoted) / 4L)), paste, character(1L), collapse = ", ")
    vector <- paste0(c("SHAPE_PARAMS <- c(", rep("                  ", length(rows) - 1L)), rows,
                     c(rep(",", length(rows) - 1L), ")"))
    regions[["hm-shape"]] <- paste(c("# Migrated from the screen's base phases, named as the hz job names them.", vector),
                                   collapse = "\n")
  } else {
    phase_names <- character()
    why <- "The screen's base phases do not map one each onto early, constant and late, so SHAPE_PARAMS was not migrated."
    unresolved <- rbind(unresolved, flag("SHAPE_PARAMS", why))
  }

  # The candidate blocks the template reads: early and late, each a bare
  # lowercase line in the screen, as sas_variable_block() matches them.
  scope <- arg(screen, "scope")
  offered <- if (is.call(scope)) names(as.list(scope)[-1L]) else character()
  offered <- phase_names[as.integer(sub("^phase_", "", offered))]
  # sas_variable_block() reads from the bare header to the next line that is a bare ;.
  bare_block <- function(p) {
    head <- lines[grepl(paste0("^\\s*", p, "\\s*$"), source$text[lines])]
    if (!length(head)) return(FALSE)
    after <- lines[lines > head[[1L]] & grepl(";", code[lines])]
    length(after) > 0L && grepl("^\\s*;\\s*$", code[[after[[1L]]]])
  }
  marked <- all(c("early", "late") %in% offered) && all(offered %in% c("early", "late")) &&
    all(vapply(c("early", "late"), bare_block, logical(1L)))
  first <- !is.na(m) && !any(starts > defs[[m]] & starts < starts[[k]])
  if (marked && first && !is.null(sas_macro)) {
    regions[["hm-covariates-note"]] <- "# Where the lists come from: SAS_JOB and SAS_MACRO, migrated. They are read from that"
  } else {
    why <- paste("The screen does not offer candidates in exactly the early and late blocks, each on a bare lowercase",
                 "line, which is what the template reads, so the covariate lists must be checked by hand.")
    unresolved <- rbind(unresolved, flag("COVARIATES", why))
  }

  # The calibration horizon, from %DECILES(TIME=).
  # Only calls on lines that run: a %DECILES in a macro nothing calls is not the job's horizon.
  runs <- vapply(seq_along(code), line_runs, logical(1L))
  live_code <- ifelse(runs, code, "")
  joined <- paste(live_code, collapse = "\n")
  deciles <- regmatches(joined, gregexpr("%deciles\\s*\\([^)]*\\)", joined))[[1L]]
  times <- unique(sub("^.*\\btime\\s*=\\s*([0-9.]+).*$", "\\1", deciles[grepl("\\btime\\s*=\\s*[0-9.]+\\s*[,)]", deciles)]))
  decile_lines <- grep("%deciles\\s*\\(", live_code)
  if (length(times) == 1L && length(deciles) && all(grepl("\\btime\\s*=\\s*[0-9.]+\\s*[,)]", deciles)) &&
        !is.na(suppressWarnings(as.numeric(times)))) {
    regions[["hm-deciles"]] <- paste(c("# Migrated from the SAS job's %DECILES(TIME=).", paste0("DECILE_TIME <- ", times)),
                                     collapse = "\n")
    translated <- rbind(translated, row(decile_lines, text[decile_lines], "A %DECILES call, read for DECILE_TIME."))
    claimed[decile_lines] <- TRUE
  } else if (length(deciles)) {
    why <- "The %DECILES calls do not give one numeric TIME=, so DECILE_TIME was not migrated."
    unresolved <- rbind(unresolved, flag("%DECILES", why))
  }

  # The macro's call, and a bare run; ending a block, belong with the screen.
  if (!is.na(m)) {
    calls <- setdiff(grep(paste0("%", macro_name[[m]], "(?![a-z0-9_])"), code, perl = TRUE), seq.int(defs[[m]], macro_end[[m]]))
    translated <- rbind(translated, row(calls, text[calls], "Calls the macro holding the screen."))
    claimed[calls] <- TRUE
  }
  ends <- which(!claimed & grepl("^\\s*((run|quit)\\s*;\\s*)+$", code))
  ignored <- rbind(ignored, row(ends, text[ends], "Ends a SAS step."))
  claimed[ends] <- TRUE

  for (name in names(regions)) {
    tryCatch(parse(text = regions[[name]]), error = function(e) {
      stop("Generated hm region '", name, "' is not valid R: ", conditionMessage(e), call. = FALSE)
    })
  }
  finish(regions)
}
