# The bh converter: a SAS job that screens a multiphase hazard model's
# candidates with the library's %HAZBOOT (bootstrap.hazard.sas) becomes the bh
# report and its runner. The converter writes the screen's settings from the
# %HAZBOOT call. The model is not written: the runner screens the candidates
# hm's selection runner offered, with hz's shapes held, read from
# hm-selection.rds and hz.rds. The study's %HMMODEL is read by TemporalHazard's
# translator, as hz and hm read PROC HAZARD, from a temporary file holding
# exactly the PROC HAZARD step %HAZBOOT runs per replicate, only to list the
# candidates it offered each phase, for the analyst to compare with hm's.
# The design is in the 2026-12-02 bh converter spec under dev/specs.

# %HAZBOOT's defaults, from its %MACRO statement in the library.
.bh_defaults <- c(`in` = "in", `_tvc` = "0", `_idvar` = "_idvar", outearly = "outearly", outconst = "outconst",
                  outlate = "outlate", seed = "-1", resampl = "1000", fraction = "1.0", fixed = "0", sle = "0.07",
                  sls = "0.05", mxs = "100", test = "0")

.bh_reasons <- c(
  other = paste("Outside the %HAZBOOT call and %HMMODEL, and not translated. A DATA step that derives a candidate or",
                "filters the rows must be ported by hand, into hz, whose rows the runner screens: a derived column before",
                "hz reads it, a filter into hz's WHERE."),
  dormant = paste("A %HAZBOOT call inside a %MACRO definition, a %DO block or after %THEN or %ELSE, which may never",
                  "run, so it was not read."),
  model = paste("%HMMODEL, the model %HAZBOOT screens. The runner does not read it: it screens the candidates hm's",
                "selection runner offered, with hz's shapes held. Check that hm's selection runner offers each phase",
                "the candidates this model offered."),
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
  # The model's lines are listed for review, with the candidates it offered each
  # phase, or why they could not be read: the runner takes its model from hz and hm.
  offered <- if (is.character(model)) paste("The job", model) else .bh_model_candidates(model, s)
  model_rows <- if (is.list(model)) which(in_model & listed) else integer()
  note <- paste0(if (is.list(offered)) offered$text else paste0(offered, ", so its candidates are not listed"),
                 ". The runner reads its model from hz.rds and hm-selection.rds.")
  num <- function(x) format(x, scientific = FALSE, trim = TRUE)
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
  regions <- c(`bh-expect` = paste(c("# Read from the SAS job's %HAZBOOT RESAMPL=, the valid models it asked for.",
                                     paste0("EXPECT_BOOT   <- ", s$n_rep)), collapse = "\n"),
               `bh-phase` = paste(c(
                 "# The runner's scope names each phase as hz's phases are named, so a term is",
                 "# `<phase>.<variable>`.",
                 "PHASE_OF <- function(term) sub(\"[.].*$\", \"\", term)"
               ), collapse = "\n"))
  extra <- rbind(row(model_rows, text[model_rows], .bh_reasons[["model"]]),
                 row(NA_integer_, "MOVE", .bh_reasons[["move"]]),
                 row(NA_integer_, "%HMMODEL", note))
  read <- which(in_call & listed)
  result(translated = row(read, text[read], paste("The %HAZBOOT call, read for the runner's screen settings and the",
                                                  "report's EXPECT_BOOT.")),
         extra = extra, regions = regions, runner = runner)
}

# The candidates %HMMODEL offers each phase, as list(text =) holding one
# sentence, or a string saying why they could not be read. Read by TemporalHazard's translator from exactly
# the PROC HAZARD step %HAZBOOT runs, less its printing and optimizer options.
.bh_model_candidates <- function(model, s) {
  translate <- .hz_translator()
  if (is.null(translate)) {
    return("Reading %HMMODEL needs TemporalHazard 1.3.1 or later, whose hzr_translate_sas() reads the model")
  }
  num <- function(x) format(x, scientific = FALSE, trim = TRUE)
  step <- tempfile(fileext = ".sas")
  on.exit(unlink(step), add = TRUE)
  writeLines(c("PROC HAZARD DATA=BOOTSTRP;", model$body,
               paste0("SELECTION SLE=", num(s$sle), " SLS=", num(s$sls), " MAXSTEPS=", s$max_steps, ";"), "RUN;"), step)
  job <- tryCatch(suppressWarnings(translate(step)), error = function(e) e)
  # Neither its message nor its reasons go in the report, which does not mask them.
  if (inherits(job, "error")) return("TemporalHazard::hzr_translate_sas() stopped on %HMMODEL")
  # MOVE is %HAZBOOT's own default, noted with every screen; anything else uncarried leaves the list unsure.
  if (any(!startsWith(job$untranslated$construct, "MOVE "))) {
    return("%HMMODEL holds a statement TemporalHazard::hzr_translate_sas() does not carry")
  }
  rhs <- function(call) if (is.call(call) && identical(call[[1L]], as.name("<-"))) call[[3L]] else NULL
  base <- rhs(job$calls$fit_base)
  screen <- rhs(job$calls$fit)
  if (!is.call(base) || !identical(base[[1L]], as.name("hazard")) ||
        !is.call(screen) || !identical(screen[[1L]], as.name("hzr_stepwise"))) {
    return("%HMMODEL does not translate to one base fit and one stepwise screen")
  }
  phase_calls <- as.list(as.list(base)[-1L]$phases)[-1L]
  types <- vapply(phase_calls, function(p) if (.hz_literal_phase(p) && is.character(p[[2L]])) p[[2L]] else NA_character_,
                  character(1L))
  phase_names <- unname(.hz_phase_names[types])
  if (!length(types) || anyNA(phase_names) || anyDuplicated(phase_names)) {
    return("The phases of %HMMODEL do not map one each onto early, constant and late")
  }
  scope <- as.list(screen$scope)[-1L]
  at <- suppressWarnings(as.integer(sub("^phase_", "", names(scope))))
  if (!length(scope) || anyNA(at) || any(at < 1L | at > length(phase_names)) || anyDuplicated(at)) {
    return("The translated screen offers its candidates to phases the converter cannot name")
  }
  # Each is an unevaluated `~ a + b`; anything but a sum of names is shown as it deparses.
  plain <- function(x) {
    if (is.name(x)) return(as.character(x))
    if (is.call(x) && identical(x[[1L]], as.name("+")) && length(x) == 3L) return(c(plain(x[[2L]]), plain(x[[3L]])))
    paste(deparse(x, width.cutoff = 500L), collapse = " ")
  }
  terms <- lapply(scope, function(f) {
    if (is.call(f) && identical(f[[1L]], as.name("~")) && length(f) == 2L) tolower(plain(f[[2L]])) else character()
  })
  names(terms) <- phase_names[at]
  terms <- terms[lengths(terms) > 0L]
  if (!length(terms)) return("%HMMODEL offers no candidates to screen")
  list(text = paste0("%HMMODEL offered ", paste0(names(terms), ": ", vapply(terms, paste, character(1L), collapse = ", "),
                                                 collapse = "; ")))
}
