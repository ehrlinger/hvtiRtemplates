# The bl, br and bc converters: a SAS job that screens a logistic (bl,
# PROC=LOGISTIC), linear (br, PROC=REG) or Cox (bc, PROC=PHREG) model's
# candidates with the library's %BOOTREG (bootstrap.models.sas) becomes the
# report and its runner. Almost every setting lands in the runner, which
# screens; the report only reads the bag. See dev/specs/2026-12-02-bl-converter-design.md,
# 2026-12-02-br-converter-design.md and 2026-12-13-bc-converter-design.md.

# The PROC= each template's runner fits, and how the refusal names the others.
.bootreg_procs <- c(bl = "logistic", br = "reg", bc = "phreg")
.bootreg_other <- c(bl = "a linear screen is br and a Cox screen bc", br = "a logistic screen is bl and a Cox screen bc",
                    bc = "a logistic screen is bl and a linear screen br")

# %BOOTREG's defaults, from its %MACRO statement in the library.
.bl_defaults <- c(`in` = "in", order = "descending", seed = "-1", resampl = "1000", outboot = "outboot",
                  fraction = "1.0", proc = "logistic", fixed = "0", select = "stepwise", sle = "0.1", sls = "0.05",
                  include = "0", start = "0", maxstep = "0", test = "0")

.bl_reasons <- c(
  other = paste("Outside the %BOOTREG call and not translated. A DATA step that derives a candidate or filters the",
                "rows must be ported by hand: a derived column before the runner reads it, a filter into WHERE."),
  dormant = paste("A %BOOTREG call inside a %MACRO definition, a %DO block or after %THEN or %ELSE, which may never",
                  "run, so it was not read.")
)

# One call's settings, or a string saying why it does not read.
.bl_call <- function(call, prefix = "bl") {
  pieces <- .boot_args(call)
  keyed <- grepl("^[a-z_][a-z0-9_]*\\s*=", pieces)
  # RGMODEL is the one positional argument, and SAS binds it first.
  if (!length(pieces) || keyed[[1L]] || !nzchar(pieces[[1L]])) return("names no model (RGMODEL) first")
  if (any(!keyed[-1L])) return("passes a second positional argument, which the macro does not take")
  keys <- sub("\\s*=.*$", "", pieces[keyed])
  values <- trimws(sub("^[^=]*=", "", pieces[keyed]))
  if (any(!keys %in% names(.bl_defaults))) return("passes an argument the macro does not take, so it never ran")
  if (anyDuplicated(keys)) return("passes an argument twice")
  if (any(grepl("&", c(pieces[[1L]], values), fixed = TRUE))) {
    return("uses a macro variable, whose value is not in the source")
  }
  settings <- .bl_defaults
  settings[keys] <- values

  if (settings[["proc"]] != .bootreg_procs[[prefix]]) return(paste0("fits another model (PROC=); ", .bootreg_other[[prefix]]))
  if (settings[["fixed"]] != "0" || settings[["select"]] != "stepwise") {
    return("does not select stepwise (FIXED= or SELECT=), which the runner does not offer")
  }
  if (any(settings[c("include", "start", "maxstep")] != "0")) {
    return("forces or limits the selection (INCLUDE=, START= or MAXSTEP=), which the runner does not offer")
  }
  if (settings[["test"]] != "0") return("is a test run (TEST=), which replaces RESAMPL= with a test count")
  # The macro passes ORDER= to PROC LOGISTIC alone, and blanks it for any other PROC.
  if (prefix == "bl" && settings[["order"]] != "descending") return("models the lower response level (ORDER=)")
  if (!grepl("^[1-9][0-9]{0,6}$", settings[["resampl"]])) return("has a RESAMPL= that is not a whole number above 0")
  sle <- .boot_level(settings[["sle"]])
  sls <- .boot_level(settings[["sls"]])
  if (is.na(sle) || is.na(sls)) return("has an SLE= or SLS= that is not a level between 0 and 1")
  # SAS's random-number functions take a seed below 2^31 - 1, and so does set.seed().
  if (!grepl("^-?[0-9]{1,10}$", settings[["seed"]]) || abs(as.numeric(settings[["seed"]])) > 2147483646) {
    return("has a SEED= that is not a whole number SAS accepts")
  }
  if (!grepl("^([0-9]*[.])?[0-9]+$", settings[["fraction"]])) return("has a FRACTION= that is not a number")

  out <- list(n_rep = as.integer(settings[["resampl"]]), sle = sle, sls = sls, seed = as.numeric(settings[["seed"]]),
              fraction = as.numeric(settings[["fraction"]]), input = settings[["in"]])
  plain <- function(terms) length(terms) && all(grepl("^[a-z_][a-z0-9_]*$", terms))
  if (prefix == "bc") {
    # PHREG's response is <time>*<event>(<censoring values>).
    model <- regmatches(pieces[[1L]], regexec("^model ([a-z_][a-z0-9_]*) ?[*] ?([a-z_][a-z0-9_]*) ?[(]([^)]*)[)] ?= ?(.*)$",
                                              pieces[[1L]]))[[1L]]
    if (!length(model)) {
      return("has a model that is not MODEL <time>*<event>(0) = <candidates>, a (start, stop) time among them")
    }
    # The runner fits Surv(time, event) on a 0/1 event, which is censoring on 0 alone.
    if (gsub(" ", "", model[[4L]]) != "0") return("censors on values other than 0 alone, which a 0/1 event cannot express")
    terms <- strsplit(trimws(model[[5L]]), " ", fixed = TRUE)[[1L]]
    if (!plain(terms)) return("offers a candidate that is not a plain column name: an interaction, a bar, an option or a list")
    if (model[[2L]] == model[[3L]]) return("uses one column for the time and the event")
    if (any(model[2:3] %in% terms)) return("offers the time or the event as a candidate, so no replicate could fit")
    return(c(out, list(time = model[[2L]], event = model[[3L]], pool = unique(terms))))
  }
  model <- regmatches(pieces[[1L]], regexec("^model ([a-z_][a-z0-9_]*) ?= ?(.*)$", pieces[[1L]]))[[1L]]
  if (!length(model)) return("has a model that is not MODEL <outcome> = <candidates>, an events/trials response among them")
  terms <- strsplit(trimws(model[[3L]]), " ", fixed = TRUE)[[1L]]
  if (!plain(terms)) return("offers a candidate that is not a plain column name: an interaction, a bar, an option or a list")
  if (model[[2L]] %in% terms) return("offers the outcome as a candidate, so no replicate could fit")
  c(out, list(outcome = model[[2L]], pool = unique(terms)))
}

.migrate_br <- function(evidence, template) .migrate_bl(evidence, template, "br")
.migrate_bc <- function(evidence, template) .migrate_bl(evidence, template, "bc")

.migrate_bl <- function(evidence, template, prefix = "bl") {
  region <- function(name) paste0(prefix, "-", name)
  row <- function(line, text, reason) data.frame(line = as.integer(line), text = text, reason = rep(reason, length(line)))
  inline <- .sas_inline_data(evidence$source)
  source <- inline$source
  code <- .sas_mask_comments(source$text)
  text <- sub("\\s+$", "", .sas_mask_literals(code))
  raw <- tolower(code)
  withheld <- seq_along(text) %in% inline$withheld$line
  comment <- nzchar(trimws(evidence$source$text)) & !nzchar(trimws(text)) & !withheld
  text[comment] <- "[comment]"

  found <- .boot_calls(source$text, code, "bootreg")
  calls <- found$calls
  live <- found$live
  unread <- found$unread
  in_call <- found$in_call
  dormant <- found$dormant
  # A call written with no parentheses names no model, so it does not read.
  bare <- found$bare

  # The library's own %BOOTREG, and nothing else: see .sas_macro_source().
  sourced <- .sas_macro_source(raw, "bootreg", "bootstrap[.]models",
                               "bootstrap[.]models[.](asa|test)|bootstrap[.]logistic[.]prediction|bootstrap_models_asahp",
                               in_call, max(c(0L, which(in_call))))
  include <- sourced$include

  listed <- nzchar(trimws(text)) & !withheld & !comment
  ignored <- rbind(
    row(which(comment), text[comment], "Comment."),
    row(which(include), text[include], "Brings in the %BOOTREG macro; the runner screens in R.")
  )
  other <- which(listed & !in_call & !dormant & !include)
  unresolved <- rbind(row(other, text[other], .bl_reasons[["other"]]),
                      row(which(dormant & listed), text[dormant & listed], .bl_reasons[["dormant"]]))
  none <- row(integer(), character(), "")
  # Withheld source is marked in the report's first region, so one is always
  # returned: the template's own text when nothing was migrated.
  begin <- match(paste0("# MIGRATE-BEGIN: ", region("expect")), trimws(template))
  end <- match(paste0("# MIGRATE-END: ", region("expect")), trimws(template))
  original <- stats::setNames(paste(template[seq.int(begin + 1L, end - 1L)], collapse = "\n"), region("expect"))
  result <- function(translated = none, extra = none, regions = original, runner = character()) {
    rows <- rbind(unresolved, extra)
    .sas_inline_result(list(regions = regions, runner_regions = runner, translated = translated,
                            unresolved = rows[order(rows$line), ], ignored = ignored[order(ignored$line), ]),
                       inline)
  }
  read <- which(in_call & listed)
  refuse <- function(reason) {
    result(extra = rbind(
      row(read, text[read], "A %BOOTREG call; not migrated, see below."),
      row(NA_integer_, "%BOOTREG", paste0(reason, ", so the screen's settings keep the templates' values and their ",
                                          "EDIT: markers in the runner and the report."))
    ))
  }

  if (length(bare)) return(refuse("A %BOOTREG call has no arguments, so it names no model"))
  if (!any(live)) {
    return(refuse(if (length(calls)) "No %BOOTREG call known to run was found" else "No %BOOTREG call was found"))
  }
  if (any(!live)) {
    return(refuse(paste("A %BOOTREG call inside a %MACRO definition, a %DO block or after %THEN or %ELSE may screen",
                        "a model the converter cannot see")))
  }
  if (length(calls) > 1L) return(refuse("The job calls %BOOTREG more than once, and each call is a screen of its own"))
  if (unread) return(refuse("The %BOOTREG call could not be located in the source"))
  if (any(sourced$study)) {
    return(refuse(paste("The job defines %BOOTREG itself, %INCLUDEs code other than the server library's file before",
                        "calling it or sets its own macro search path")))
  }
  # The argument reader counts parentheses without regard to quotes.
  if (grepl("'[^']*[()][^']*'|\"[^\"]*[()][^\"]*\"", calls[[1L]]$text)) {
    return(refuse("A %BOOTREG argument holds a quoted parenthesis, which the converter cannot split safely"))
  }
  s <- .bl_call(calls[[1L]], prefix)
  if (is.character(s)) return(refuse(paste("The %BOOTREG call", s)))

  q <- function(x) encodeString(x, quote = "\"")
  num <- function(x) format(x, scientific = FALSE, trim = TRUE)
  notes <- character()
  if (prefix == "bc") {
    notes <- c(notes, paste("PROC PHREG breaks tied event times by Breslow's method; the runner's coxph() uses Efron's,",
                            "so coefficients and the screen can differ slightly where event times tie."),
               paste("PROC PHREG's stepwise selection enters a term on its score test; the runner's fit_cox() enters it on",
                     "the likelihood-ratio test, so a candidate near SLE can enter in one and not the other, and its",
                     "share of the bag can differ from the SAS screen's."))
  }
  if (s$fraction != 1) {
    notes <- c(notes, paste("FRACTION= is not 1, but the macro always draws the full sample, so the runner's full draw is",
                            "what the SAS did."))
  }

  found <- .boot_dataset(evidence$root, code, s$input, calls[[1L]]$start)
  dataset <- found$dataset
  data <- found$data
  notes <- c(notes, found$note)

  runner <- stats::setNames(paste(c(
    "# Read from the SAS job's %BOOTREG RESAMPL=, SLE= and SLS=.",
    paste0("N_REP <- ", s$n_rep),
    paste0("SLE <- ", num(s$sle)),
    paste0("SLS <- ", num(s$sls)),
    if (s$seed > 0) {
      c("# SEED= from the SAS job. R draws differently from SAS, so the same seed does not repeat its replicates.",
        paste0("SEED <- ", num(s$seed)))
    } else {
      c("# The SAS job drew a clock seed (SEED=-1), so it chose none; this one makes the R run reproducible.",
        "SEED <- 20260101")
    }
  ), collapse = "\n"), region("screen"))
  pool <- function(x) paste0("POOL <- c(", paste(vapply(x, q, ""), collapse = ", "), ")")
  model <- function(columns) {
    if (prefix == "bc") {
      return(c("# Read from the SAS job's %BOOTREG model statement: the time, the event, then every candidate it offered.",
               paste0("TIME <- ", q(columns[[1L]])), paste0("EVENT <- ", q(columns[[2L]])), "", pool(columns[-(1:2)])))
    }
    c("# Read from the SAS job's %BOOTREG model statement: the outcome, then every candidate it offered.",
      paste0("OUTCOME <- ", q(columns[[1L]])), "", pool(columns[-1L]))
  }
  columns <- if (prefix == "bc") c(s$time, s$event, s$pool) else c(s$outcome, s$pool)
  # The event as the runner fits it: 0 censored, 1 an event, and nothing else. A column with
  # no event (all 0 or all missing) is likely one the SAS DATA steps fill in.
  binary <- function(x) (is.numeric(x) || is.logical(x)) && all(x[!is.na(x)] %in% c(0, 1)) && any(x %in% 1)
  # The runner builds its formula from these names, so each must be a name R reads as one: SAS allows
  # `_time` and `repeat`, which R does not. Quoting them would put backticks into the coefficient names
  # the bag matches POOL and BASE against.
  unusable <- columns[make.names(columns) != columns]
  if (length(unusable)) {
    notes <- c(notes, paste0("A column of the model (", paste(unusable, collapse = ", "), ") is not a name R can use in the ",
                             "runner's formula; the model was not migrated. Rename it before the screen, then set the model."))
  }
  # PHREG drops a row whose failure time is negative; coxph() keeps a negative censored time.
  usable_time <- function(x) is.numeric(x) && all(x[!is.na(x)] >= 0)
  if (is.null(dataset)) {
    confirm <- if (prefix == "bc") {
      paste("# EDIT: confirm each column below is in DATASET, that EVENT is 0/1 and that TIME is never negative;",
            "the SAS DATA steps may have made some.")
    } else {
      "# EDIT: confirm each column below is in DATASET; the SAS DATA steps may have made some."
    }
    if (!length(unusable)) runner[[region("model")]] <- paste(c(confirm, model(columns)), collapse = "\n")
  } else {
    absent <- setdiff(columns, tolower(names(data)))
    at <- function(x) data[[match(x, tolower(names(data)))]]
    if (length(unusable)) {
      # Noted above.
    } else if (length(absent)) {
      named <- if (prefix == "bc") c("The time, the event", "TIME, EVENT") else c("The outcome", "OUTCOME")
      notes <- c(notes, paste0(named[[1L]], " or a candidate is not a column of the registered dataset, so the SAS DATA steps ",
                               "made it; the model was not migrated. Derive it before the screen, then set ", named[[2L]],
                               " and POOL."))
    } else if (prefix == "bc" && !binary(at(s$event))) {
      # PHREG counts any value but the censoring value 0 as an event; Surv() reads 1, 2, ... as states.
      notes <- c(notes, paste("The event is not coded 0/1 in the registered dataset, or holds no event, so either the",
                              "screen's Surv(time, event) would not read it as PHREG did or the SAS DATA steps fill it in;",
                              "the model was not migrated. Make it a 0/1 event before the screen."))
    } else if (prefix == "bc" && !usable_time(at(s$time))) {
      notes <- c(notes, paste("The time in the registered dataset is negative for some rows, or not a number. PROC PHREG",
                              "leaves out a row with a negative time and the runner's coxph() keeps it, so the two screen",
                              "different rows; the model was not migrated. Filter those rows (WHERE) or fix the time, then",
                              "set the model."))
    } else if (prefix == "br" && !is.numeric(at(s$outcome))) {
      # lm() fits a factor or text response without an error and returns coefficients that mean nothing.
      notes <- c(notes, paste("The outcome is not a number in the registered dataset (a factor, text or TRUE/FALSE), which",
                              "a linear screen cannot fit; the model was not migrated. Recode it before the screen."))
    } else {
      # SAS names are not case-sensitive and R's are: write the dataset's own spelling.
      column <- function(x) names(data)[match(x, tolower(names(data)))]
      runner[[region("model")]] <- paste(model(column(columns)), collapse = "\n")
    }
    runner[[region("data")]] <- paste(c("# The registered dataset the %BOOTREG call reads, through IN= or the DATA step's SET.",
                                        paste0("DATASET <- ", q(dataset))), collapse = "\n")
  }
  regions <- stats::setNames(paste(c("# Read from the SAS job's %BOOTREG RESAMPL=, the valid models the runner asks for.",
                                     paste0("EXPECT_BOOT <- ", s$n_rep)), collapse = "\n"), region("expect"))
  for (name in names(runner)) parse(text = runner[[name]])
  parse(text = regions[[1L]])
  done <- if (region("model") %in% names(runner)) "model and screen" else "screen; the model was not written, see below,"
  reason <- paste0("The %BOOTREG call, read for the runner's ", done, " and the report's EXPECT_BOOT.")
  result(translated = row(read, text[read], reason),
         extra = row(rep(NA_integer_, length(notes)), rep("%BOOTREG", length(notes)), notes),
         regions = regions, runner = runner)
}

# The dataset a bootstrap macro reads: IN=, or the plain SET of the DATA step
# that builds IN= before the call (line `before`), as .boot_set_source() traces
# it. IN= with dataset options may carry a WHERE= filter, so it is not read.
# Returns the dataset's name and rows, or NULL and a note.
.boot_dataset <- function(root, code, input, before) {
  if (grepl("(", input, fixed = TRUE)) {
    return(list(dataset = NULL, data = NULL, note = paste(
      "IN= carries dataset options, a WHERE= filter among them perhaps; port them by hand. DATASET was not migrated."
    )))
  }
  traced <- .boot_set_source(code, input, before)
  for (candidate in unique(c(sub("^.*[.]", "", input), traced[!is.na(traced)]))) {
    selection <- .dc_tables_dataset(root, candidate)
    if (!is.na(selection$dataset)) return(list(dataset = selection$dataset, data = selection$data, note = character()))
  }
  list(dataset = NULL, data = NULL,
       note = paste("Neither IN= nor the one plain SET of the DATA step that builds it before the call names a",
                    "registered dataset, so DATASET was not migrated."))
}

# The dataset a bootstrap macro's IN= was built from: the last DATA step before
# the call (line `before`) that creates IN=, when that step is exactly
# `DATA <in>; SET <source>;`. Any other shape (options, MERGE, a second source,
# no such step, or one only after the call) is NA, and DATASET is left for review.
.boot_set_source <- function(code, input, before) {
  name <- sub("^work[.]", "", tolower(input))
  if (!grepl("^[a-z_][a-z0-9_]*$", name)) return(NA_character_)
  text <- tolower(paste(code[seq_len(before - 1L)], collapse = "\n"))
  steps <- gregexpr(paste0("(?:^|;)\\s*data\\s+(?:work[.])?", name, "\\b[^;]*;"), text, perl = TRUE)[[1L]]
  if (steps[[1L]] == -1L) return(NA_character_)
  last <- length(steps)
  statement <- substring(text, steps[[last]], steps[[last]] + attr(steps, "match.length")[[last]] - 1L)
  if (!grepl(paste0("data\\s+(?:work[.])?", name, "\\s*;$"), statement, perl = TRUE)) return(NA_character_)
  rest <- substring(text, steps[[last]] + attr(steps, "match.length")[[last]])
  source <- regmatches(rest, regexec("^\\s*set\\s+([a-z_][a-z0-9_.]*)\\s*;", rest))[[1L]]
  if (length(source)) sub("^.*[.]", "", source[[2L]]) else NA_character_
}

# A bootstrap macro's calls in the source: which are known to run (not inside a
# %MACRO definition, a %DO block or after %THEN or %ELSE), the lines each covers,
# and any written with no parentheses. `unread` is TRUE when the calls could not
# be matched to their places in the masked source.
.boot_calls <- function(source_text, code, name) {
  calls <- .sas_calls(source_text, name)
  scan <- strsplit(tolower(.sas_mask_macro_quote(.sas_mask_strings(paste(code, collapse = "\n")))), "\n",
                   fixed = TRUE)[[1L]]
  length(scan) <- length(code)
  scan[is.na(scan)] <- ""
  joined <- paste(scan, collapse = "\n")
  m <- gregexpr(paste0("%", name, "\\s*\\("), joined, perl = TRUE)[[1L]]
  offset <- if (m[[1L]] == -1L) integer() else as.integer(m)
  unread <- length(offset) != length(calls)
  if (unread) offset <- rep(1L, length(calls))
  live <- !vapply(offset, function(at) .ac_conditional(joined, at), logical(1L))
  call_lines <- function(cls) unique(unlist(lapply(cls, function(cl) seq.int(cl$start, cl$end))))
  in_call <- seq_along(code) %in% call_lines(calls[live])
  list(calls = calls, live = live, unread = unread, in_call = in_call,
       dormant = seq_along(code) %in% call_lines(calls[!live]) & !in_call,
       bare = grep(paste0("%", name, "\\s*;"), scan))
}

# A macro call's arguments, split on the commas outside parentheses, lowercased,
# each with its runs of white space made one space.
.boot_args <- function(call) {
  masked <- paste(.sas_mask_comments(strsplit(call$text, "\n", fixed = TRUE)[[1L]]), collapse = "\n")
  body <- sub("^[^(]*\\((.*)\\)[^)]*$", "\\1", masked)
  chars <- strsplit(body, "", fixed = TRUE)[[1L]]
  depth <- cumsum((chars == "(") - (chars == ")"))
  pieces <- trimws(strsplit(paste(replace(chars, chars == "," & depth == 0L, "\r"), collapse = ""), "\r",
                            fixed = TRUE)[[1L]])
  gsub("\\s+", " ", tolower(pieces))
}

# A selection level written as a plain number in (0, 1], or NA.
.boot_level <- function(x) {
  v <- suppressWarnings(as.numeric(x))
  if (grepl("^([0-9]*[.])?[0-9]+$", x) && !is.na(v) && v > 0 && v <= 1) v else NA_real_
}
