# The bh converter: a SAS job that screens a multiphase hazard model's
# candidates with the library's %HAZBOOT (bootstrap.hazard.sas) becomes the bh
# report and its runner. The study's %HMMODEL holds the model; it is read by
# TemporalHazard's translator, as hz and hm read PROC HAZARD, from a temporary
# file holding exactly the PROC HAZARD step %HAZBOOT runs per replicate. The
# design is in the 2026-12-02 bh converter spec under dev/specs.

# %HAZBOOT's defaults, from its %MACRO statement in the library.
.bh_defaults <- c(`in` = "in", `_tvc` = "0", `_idvar` = "_idvar", outearly = "outearly", outconst = "outconst",
                  outlate = "outlate", seed = "-1", resampl = "1000", fraction = "1.0", fixed = "0", sle = "0.07",
                  sls = "0.05", mxs = "100", test = "0")

# The base fit's arguments the runner's hazard() call writes. Anything else
# (covariates forced in, a start time, interval censoring, optimizer control)
# is a model the runner's base does not fit.
.bh_base_args <- c("data", "time", "status", "fit", "dist", "phases", "theta", "weights")

.bh_reasons <- c(
  other = paste("Outside the %HAZBOOT call and %HMMODEL, and not translated. A DATA step that derives a candidate or",
                "filters the rows must be ported by hand: a derived column before the runner reads it, a filter into WHERE."),
  dormant = paste("A %HAZBOOT call inside a %MACRO definition, a %DO block or after %THEN or %ELSE, which may never",
                  "run, so it was not read."),
  move = paste("%HAZBOOT's PROC HAZARD keeps a variable it removed from a phase out of that phase (MOVE=1);",
               "hzr_stepwise() counts moves differently and can re-enter it, so a replicate may select differently.")
)

# One call's settings, or a string saying why it does not read.
.bh_call <- function(call) {
  pieces <- .boot_args(call)
  keyed <- grepl("^[a-z_][a-z0-9_]*\\s*=", pieces)
  if (any(!keyed)) return("passes a positional argument, which the macro does not take")
  keys <- sub("\\s*=.*$", "", pieces)
  values <- trimws(sub("^[^=]*=", "", pieces))
  if (any(!keys %in% names(.bh_defaults))) return("passes an argument the macro does not take, so it never ran")
  if (anyDuplicated(keys)) return("passes an argument twice")
  if (any(grepl("&", values, fixed = TRUE))) return("uses a macro variable, whose value is not in the source")
  settings <- .bh_defaults
  settings[keys] <- values

  if (settings[["_tvc"]] != "0") {
    return("resamples patients on start/stop rows (_TVC=1), which the converter does not yet migrate")
  }
  if (settings[["fixed"]] != "0") return("does not select (FIXED=1), which the runner does not offer")
  if (settings[["test"]] != "0") return("is a test run (TEST=), which replaces RESAMPL= with a test count")
  if (!grepl("^[1-9][0-9]{0,6}$", settings[["resampl"]])) return("has a RESAMPL= that is not a whole number above 0")
  if (!grepl("^[1-9][0-9]{0,4}$", settings[["mxs"]])) return("has an MXS= that is not a whole number above 0")
  sle <- .boot_level(settings[["sle"]])
  sls <- .boot_level(settings[["sls"]])
  if (is.na(sle) || is.na(sls)) return("has an SLE= or SLS= that is not a level between 0 and 1")
  # SAS's random-number functions take a seed below 2^31 - 1, and so does set.seed().
  if (!grepl("^-?[0-9]{1,10}$", settings[["seed"]]) || abs(as.numeric(settings[["seed"]])) > 2147483646) {
    return("has a SEED= that is not a whole number SAS accepts")
  }
  # Unlike %BOOTREG, %HAZBOOT draws DS_SIZE * FRACTION rows, and the runner draws them all.
  fraction <- suppressWarnings(as.numeric(settings[["fraction"]]))
  if (!grepl("^([0-9]*[.])?[0-9]+$", settings[["fraction"]]) || is.na(fraction) || fraction != 1) {
    return("draws a fraction of the rows (FRACTION= other than 1), and the runner draws them all")
  }
  list(n_rep = as.integer(settings[["resampl"]]), sle = sle, sls = sls, max_steps = as.integer(settings[["mxs"]]),
       seed = as.numeric(settings[["seed"]]), input = settings[["in"]])
}

# The job's one %MACRO HMMODEL: its lines and its body as SAS text, or a
# string saying why it does not read. `code` has its comments blanked.
.bh_hmmodel <- function(code) {
  joined <- paste(code, collapse = "\n")
  lower <- tolower(.sas_mask_strings(joined))
  open <- gregexpr("%macro\\s+hmmodel\\b[^;]*;", lower, perl = TRUE)[[1L]]
  if (open[[1L]] == -1L) return("defines no %MACRO HMMODEL, which %HAZBOOT fits")
  if (length(open) > 1L) return("defines %MACRO HMMODEL more than once")
  from <- as.integer(open) + attr(open, "match.length")
  close <- regexpr("%mend\\b[^;]*;", substring(lower, from), perl = TRUE)
  if (close == -1L) return("never closes %MACRO HMMODEL with %MEND")
  body <- substring(joined, from, from + close - 2L)
  # A macro call, %IF or a macro variable in the body is a model the source does not state.
  if (grepl("[%&]", .sas_mask_strings(body))) {
    return("holds a macro call, a %IF or a macro variable in %HMMODEL, so its model is not in the source")
  }
  # Code sharing the %MACRO or %MEND line would be neither read nor listed for review.
  end <- from + close + attr(close, "match.length") - 1L
  before <- sub("^.*\n", "", substring(lower, 1L, as.integer(open) - 1L))
  after <- sub("\n.*$", "", substring(lower, end))
  if (nzchar(trimws(before)) || nzchar(trimws(after))) {
    return("writes other code on the %MACRO HMMODEL or %MEND line, which the converter cannot list for review")
  }
  line_of <- function(at) 1L + lengths(regmatches(substring(joined, 1L, at - 1L), gregexpr("\n", substring(joined, 1L, at - 1L))))
  first <- line_of(as.integer(open))
  last <- line_of(from + close + attr(close, "match.length") - 2L)
  list(lines = seq.int(first, last), body = body)
}

.migrate_bh <- function(evidence, template) {
  row <- function(line, text, reason) data.frame(line = as.integer(line), text = text, reason = rep(reason, length(line)))
  inline <- .sas_inline_data(evidence$source)
  source <- inline$source
  code <- .sas_mask_comments(source$text)
  text <- sub("\\s+$", "", .sas_mask_literals(code))
  raw <- tolower(code)
  withheld <- seq_along(text) %in% inline$withheld$line
  comment <- nzchar(trimws(evidence$source$text)) & !nzchar(trimws(text)) & !withheld
  text[comment] <- "[comment]"

  found <- .boot_calls(source$text, code, "hazboot")
  calls <- found$calls
  live <- found$live
  in_call <- found$in_call
  dormant <- found$dormant
  model <- .bh_hmmodel(code)
  in_model <- if (is.list(model)) seq_along(text) %in% model$lines else logical(length(text))

  # The library's own %HAZBOOT, and nothing else: see .sas_macro_source().
  # bootstrap.hazard has many variants beside it, none of them trusted.
  sourced <- .sas_macro_source(raw, "hazboot", "bootstrap[.]hazard",
                               paste0("bootstrap[.]hazard(101703|_cp_2evnt|_cp_2evnt_jr|_cp_3evnt_ph|_jr|_jr1|_p|_tvc|",
                                      "[.]grid)|tp[.]bootstrap[.]hazard_cp_2evnt"),
                               in_call, max(c(0L, which(in_call))))
  include <- sourced$include

  listed <- nzchar(trimws(text)) & !withheld & !comment
  ignored <- rbind(
    row(which(comment), text[comment], "Comment."),
    row(which(include), text[include], "Brings in the %HAZBOOT macro; the runner screens in R.")
  )
  other <- which(listed & !in_call & !dormant & !include & !in_model)
  unresolved <- rbind(row(other, text[other], .bh_reasons[["other"]]),
                      row(which(dormant & listed), text[dormant & listed], .bh_reasons[["dormant"]]))
  none <- row(integer(), character(), "")
  # Withheld source is marked in the report's first region, so one is always
  # returned: the template's own text when nothing was migrated.
  begin <- match("# MIGRATE-BEGIN: bh-expect", trimws(template))
  end <- match("# MIGRATE-END: bh-expect", trimws(template))
  original <- c(`bh-expect` = paste(template[seq.int(begin + 1L, end - 1L)], collapse = "\n"))
  result <- function(translated = none, extra = none, regions = original, runner = character()) {
    rows <- rbind(unresolved, extra)
    .sas_inline_result(list(regions = regions, runner_regions = runner, translated = translated,
                            unresolved = rows[order(rows$line), ], ignored = ignored[order(ignored$line), ]),
                       inline)
  }
  read <- which((in_call | in_model) & listed)
  refuse <- function(reason) {
    result(extra = rbind(
      row(read, text[read], "The %HAZBOOT call or %HMMODEL; not migrated, see below."),
      row(NA_integer_, "%HAZBOOT", paste0(reason, ", so the screen's settings keep the templates' values and their ",
                                          "EDIT: markers in the runner and the report."))
    ))
  }

  if (length(found$bare)) return(refuse("A %HAZBOOT call has no arguments in parentheses, so its dataset is unknown"))
  if (!any(live)) {
    return(refuse(if (length(calls)) "No %HAZBOOT call known to run was found" else "No %HAZBOOT call was found"))
  }
  if (any(!live)) {
    return(refuse(paste("A %HAZBOOT call inside a %MACRO definition, a %DO block or after %THEN or %ELSE may screen",
                        "a model the converter cannot see")))
  }
  if (length(calls) > 1L) return(refuse("The job calls %HAZBOOT more than once, and each call is a screen of its own"))
  if (found$unread) return(refuse("The %HAZBOOT call could not be located in the source"))
  if (any(sourced$study)) {
    return(refuse(paste("The job defines %HAZBOOT itself, %INCLUDEs code other than the server library's file before",
                        "calling it or sets its own macro search path")))
  }
  if (grepl("'[^']*[()][^']*'|\"[^\"]*[()][^\"]*\"", calls[[1L]]$text)) {
    return(refuse("A %HAZBOOT argument holds a quoted parenthesis, which the converter cannot split safely"))
  }
  s <- .bh_call(calls[[1L]])
  if (is.character(s)) return(refuse(paste("The %HAZBOOT call", s)))
  if (is.character(model)) return(refuse(paste("The job", model)))

  translate <- .hz_translator()
  if (is.null(translate)) {
    return(refuse(paste("The bh converter needs TemporalHazard 1.3.1 or later, whose hzr_translate_sas() reads",
                        "the model")))
  }
  num <- function(x) format(x, scientific = FALSE, trim = TRUE)
  # Exactly the PROC HAZARD step %HAZBOOT runs, less its printing and optimizer options.
  step <- tempfile(fileext = ".sas")
  on.exit(unlink(step), add = TRUE)
  writeLines(c("PROC HAZARD DATA=BOOTSTRP;", model$body,
               paste0("SELECTION SLE=", num(s$sle), " SLS=", num(s$sls), " MAXSTEPS=", s$max_steps, ";"), "RUN;"), step)
  job <- tryCatch(suppressWarnings(translate(step)), error = function(e) e)
  # Neither its message nor its reasons go in the report, which does not mask them.
  if (inherits(job, "error")) return(refuse("TemporalHazard::hzr_translate_sas() stopped on %HMMODEL"))
  constructs <- job$untranslated$construct
  # MOVE is %HAZBOOT's own default, reported with every screen; the report notes it below.
  if (any(!startsWith(constructs, "MOVE "))) {
    return(refuse(paste("%HMMODEL holds a statement TemporalHazard::hzr_translate_sas() does not carry; run it on a",
                        "PROC HAZARD step holding the body to read which")))
  }
  if (!setequal(names(job$calls), c("data", "status", "fit_base", "fit", "screen_check"))) {
    return(refuse("%HMMODEL does not translate to one base fit and one stepwise screen"))
  }
  rhs <- function(call) if (is.call(call) && identical(call[[1L]], as.name("<-"))) call[[3L]] else NULL
  base <- rhs(job$calls$fit_base)
  screen <- rhs(job$calls$fit)
  if (!is.call(base) || !identical(base[[1L]], as.name("hazard")) ||
        !is.call(screen) || !identical(screen[[1L]], as.name("hzr_stepwise"))) {
    return(refuse("%HMMODEL does not translate to one base fit and one stepwise screen"))
  }
  args <- as.list(base)[-1L]
  if (!all(names(args) %in% .bh_base_args)) {
    return(refuse(paste("%HMMODEL fits more than the runner's base model: a start time (LCENSOR), interval censoring,",
                        "or a covariate in every replicate")))
  }

  # The phases, named as the template names them.
  phase_calls <- as.list(args$phases)[-1L]
  types <- vapply(phase_calls, function(p) if (.hz_literal_phase(p) && is.character(p[[2L]])) p[[2L]] else NA_character_,
                  character(1L))
  phase_names <- unname(.hz_phase_names[types])
  if (!length(types) || anyNA(phase_names) || anyDuplicated(phase_names)) {
    return(refuse("The phases do not map one each onto the template's early, constant and late"))
  }
  names(phase_calls) <- phase_names
  # Safe to evaluate: each is an hzr_phase() call over literal values, checked above.
  phases <- eval(as.call(c(as.name("list"), phase_calls)), asNamespace("TemporalHazard"))
  theta <- as.list(args$theta)[-1L]
  if (length(theta) != length(TemporalHazard::hzr_theta_names(phases))) {
    return(refuse("The translated starting values do not match the phases"))
  }

  # The scope, per phase, each term a plain column.
  scope <- as.list(screen$scope)[-1L]
  at <- suppressWarnings(as.integer(sub("^phase_", "", names(scope))))
  if (!length(scope) || anyNA(at) || any(at < 1L | at > length(phase_names)) || anyDuplicated(at)) {
    return(refuse("The translated screen offers its candidates to phases the converter cannot name"))
  }
  # Each is an unevaluated `~ a + b`: its terms, or NA for anything but a sum of names. The translator
  # emits only names today (an interaction or FIXMUE is a construct it does not carry, refused above);
  # this guard keeps anything else out of the code written into the runner.
  plain <- function(x) {
    if (is.name(x)) return(as.character(x))
    if (is.call(x) && identical(x[[1L]], as.name("+")) && length(x) == 3L) return(c(plain(x[[2L]]), plain(x[[3L]])))
    NA_character_
  }
  # A phase offered no candidates translates to NULL: it is fitted, and screens nothing.
  terms <- lapply(scope, function(f) {
    if (is.null(f)) return(character())
    if (is.call(f) && identical(f[[1L]], as.name("~")) && length(f) == 2L) plain(f[[2L]]) else NA_character_
  })
  terms <- lapply(terms, tolower)
  names(terms) <- phase_names[at]
  pool <- unique(unlist(terms, use.names = FALSE))
  resp_vars <- .hz_read_weights(args$weights)
  # Read before the time and event, which a WEIGHT or RCENSOR job has too: either
  # needs a weight the runner's 0/1 response does not carry.
  if (!is.null(resp_vars$event) && (!is.null(resp_vars$weight) || resp_vars$rcensor)) {
    return(refuse(paste("The SAS job has a", if (resp_vars$rcensor) "RCENSOR" else "WEIGHT", "statement, which the",
                        "runner's 0/1 response does not carry")))
  }
  if (!is.name(args$time) || is.null(resp_vars$event)) {
    return(refuse("The time or event column could not be read"))
  }
  time <- tolower(as.character(args$time))
  event <- tolower(resp_vars$event)
  # Written into the runner as R names, so each must be one R reads as a name: not `_x`, `in` or `NA`.
  columns <- c(time, event, unlist(terms))
  if (anyNA(columns) || any(make.names(columns) != columns)) {
    return(refuse("The time, the event or a candidate in %HMMODEL is not a plain column name R can write"))
  }
  if (!length(pool)) return(refuse("%HMMODEL offers no candidates to screen"))
  if (any(c(time, event) %in% pool)) return(refuse("%HMMODEL offers its time or event column as a candidate"))

  notes <- character()
  dataset <- .boot_dataset(evidence$root, code, s$input, calls[[1L]]$start)
  notes <- c(notes, dataset$note)
  data <- dataset$data
  q <- function(x) encodeString(x, quote = "\"")
  column <- function(x) x
  confirm <- NULL
  migrate_model <- TRUE
  if (is.null(data)) {
    confirm <- c("# EDIT: confirm each column named here is in DATASET, and that the event is 0/1: the SAS DATA",
                 "# steps may have made some, and PROC HAZARD weights a row by an event count above 1.")
  } else {
    absent <- setdiff(c(time, event, pool), tolower(names(data)))
    status <- if (length(absent)) NULL else data[[match(event, tolower(names(data)))]]
    # Surv() reads a factor event as several states, which hazard() refuses, so only a number or TRUE/FALSE is written.
    coded <- is.numeric(status) || is.logical(status)
    counts <- coded && any(status > 1, na.rm = TRUE)
    if (length(absent)) {
      notes <- c(notes, paste("The time, the event or a candidate is not a column of the registered dataset, so the SAS",
                              "DATA steps made it; the model was not migrated. Derive it before the screen."))
      migrate_model <- FALSE
    } else if (!coded) {
      notes <- c(notes, paste("The event is not a number in the registered dataset (a factor or text), which",
                              "survival::Surv() does not read as 0/1; the model was not migrated. Recode it to 0/1",
                              "before the screen."))
      migrate_model <- FALSE
    } else if (counts) {
      notes <- c(notes, paste("The event counts more than one event on some rows, which PROC HAZARD weights by and the",
                              "runner's 0/1 response does not; the model was not migrated."))
      migrate_model <- FALSE
    }
    # SAS names are not case-sensitive and R's are: write the dataset's own spelling.
    column <- function(x) names(data)[match(x, tolower(names(data)))]
  }

  runner <- c(`bh-screen` = paste(c(
    paste0("# EDIT: replicates per chunk. The SAS job asked %HAZBOOT for RESAMPL=", s$n_rep, " valid models in one"),
    "# run; divide them across the chunks you launch. The report's EXPECT_BOOT holds that total.",
    "N_BOOT <- 20L",
    "# Read from the SAS job's %HAZBOOT SLE=, SLS= and MXS=.",
    paste0("SLENTRY <- ", num(s$sle)),
    paste0("SLSTAY <- ", num(s$sls)),
    paste0("MAX_STEPS <- ", s$max_steps, "L"),
    if (s$seed > 0 && s$seed <= 2147383646) {
      c("# SEED= from the SAS job, the base each chunk adds its number to. R draws differently from SAS, so the",
        "# same seed does not repeat its replicates.",
        paste0("SEED <- ", num(s$seed), " + CHUNK"))
    } else {
      c("# The SAS job drew a clock seed (SEED=-1), or one too large to add chunk numbers to; this one makes the",
        "# R run reproducible.",
        "SEED <- 20260100L + CHUNK")
    }
  ), collapse = "\n"))
  if (!is.null(dataset$dataset)) {
    runner[["bh-data"]] <- paste(c("# The registered dataset the %HAZBOOT call reads, through IN= or the DATA step's SET.",
                                   paste0("DATASET <- ", q(dataset$dataset))), collapse = "\n")
  }
  regions <- c(`bh-expect` = paste(c("# Read from the SAS job's %HAZBOOT RESAMPL=, the valid models it asked for.",
                                     paste0("EXPECT_BOOT   <- ", s$n_rep)), collapse = "\n"))
  if (migrate_model) {
    one_line <- function(x) paste(deparse(x, width.cutoff = 500L), collapse = " ")
    formula <- function(t) paste("~", paste(column(t), collapse = " + "))
    runner[["bh-pool"]] <- paste(c(
      confirm,
      "# Read from the SAS job's %HMMODEL: every candidate its phase statements offered, in order.",
      paste0("POOL <- c(", paste(q(column(pool)), collapse = ", "), ")")
    ), collapse = "\n")
    runner[["bh-columns"]] <- paste0("d <- job$data[c(", q(column(time)), ", ", q(column(event)), ", POOL)]")
    runner[["bh-model"]] <- paste(c(
      "# Read from the SAS job's %HMMODEL: its TIME and EVENT, the phases with the shapes it held (FIX...), and",
      "# its PARMS starting values, log() on the log-scale positions. The formula is written literally: the",
      "# report's health check shows what a formula held in a variable does.",
      "phases <- list(",
      paste0("  ", names(phase_calls), " = ", vapply(phase_calls, one_line, character(1L)),
             c(rep(",", length(phase_calls) - 1L), "")),
      ")",
      paste0("base <- hazard(survival::Surv(", column(time), ", ", column(event), ") ~ 1, data = d, dist = \"multiphase\", ",
             "phases = phases,"),
      paste0("               theta = ", one_line(args$theta), ", fit = TRUE)")
    ), collapse = "\n")
    runner[["bh-scope"]] <- paste(c(
      "# Read from the SAS job's %HMMODEL phase statements: each phase's candidates, written literally.",
      "# id: the patient of each row, given as values rather than a column of `d`, so the identifier still never",
      "# reaches the screen's data. NULL resamples rows.",
      paste0("bs <- hzr_bootstrap(base, n_boot = N_BOOT, seed = SEED, scope = list(",
             paste0(names(terms)[lengths(terms) > 0L], " = ", vapply(terms[lengths(terms) > 0L], formula, character(1L)),
                    collapse = ", "), "),"),
      "                    slentry = SLENTRY, slstay = SLSTAY, max_steps = MAX_STEPS,",
      "                    id = if (segmented) job$data[[selection$id]])"
    ), collapse = "\n")
    runner[["bh-offered"]] <- paste(c(
      paste0("offered <- c(", paste0(names(terms), " = ", lengths(terms), "L", collapse = ", "), ")"),
      paste0("base_params <- c(", paste(q(paste0(names(phases), ".log_mu")), collapse = ", "), ")")
    ), collapse = "\n")
    regions[["bh-phase"]] <- paste(c(
      "# The runner's scope names each phase as the SAS job's phase statements did, so a term is",
      "# `<phase>.<variable>`.",
      "PHASE_OF <- function(term) sub(\"[.].*$\", \"\", term)"
    ), collapse = "\n")
  }
  written <- c(runner, regions)
  if (!all(vapply(written, function(x) !inherits(tryCatch(parse(text = x), error = identity), "error"), logical(1L)))) {
    return(refuse("The R written from %HMMODEL does not parse"))
  }
  extra <- rbind(row(NA_integer_, "MOVE", .bh_reasons[["move"]]),
                 row(rep(NA_integer_, length(notes)), rep("%HAZBOOT", length(notes)), notes))
  done <- if (migrate_model) "model and screen" else "screen settings; the model was not written, see below,"
  result(translated = row(read, text[read], paste("The %HAZBOOT call and %HMMODEL, read for the runner's", done,
                                                  "and the report's EXPECT_BOOT.")),
         extra = extra, regions = regions, runner = runner)
}
