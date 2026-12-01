# The hs-setup converter. An hs SAS job applies the hm model to each patient
# with PROC HAZPRED and sets the result against %USMATCHD, the expected
# survival of a matched population. hs-setup reads the model, the rows, the
# time and the event from hm.rds, so the SAS has only the population matching
# to give it: the %USMATCHD call's AGE=, MALE=, OTHER=, TABLE= and SCALE=.

# %USMATCHD's defaults, from its %MACRO statement. They are the same in all
# three versions of the macro in the library, so an omitted argument is
# something the SAS says.
.hs_usmatchd_defaults <- c(age = "age", male = "male", other = "other", table = "sexrace", scale = "years")
.hs_usmatchd_values <- list(table = c("overall", "sex", "race", "sexrace"), scale = c("days", "months", "years"))
.hs_choice_names <- c(age = "AGE_COL  ", male = "MALE_COL ", other = "OTHER_COL", table = "TABLE    ",
                      scale = "SCALE    ")

# One %USMATCHD argument as the study choice it fills, or NA when it does not
# read. A column must be a SAS name, in any case. TABLE= and SCALE= must be
# one of their values exactly as the macro compares them, %IF &TABLE='SEXRACE':
# single-quoted and uppercase. Any other spelling sent the SAS job to its
# error branch, so it never ran with that setting.
.hs_usmatchd_value <- function(key, value) {
  value <- trimws(value)
  if (key %in% names(.hs_usmatchd_values)) {
    inner <- sub("^'([A-Z]+)'$", "\\1", value)
    ok <- !identical(inner, value) && tolower(inner) %in% .hs_usmatchd_values[[key]]
    return(if (ok) tolower(inner) else NA_character_)
  }
  value <- tolower(value)
  if (grepl("^[a-z_][a-z0-9_]{0,31}$", value)) value else NA_character_
}

.migrate_hs_setup <- function(evidence, template) {
  none <- data.frame(line = integer(), text = character(), reason = character())
  row <- function(line, text, reason) data.frame(line = as.integer(line), text = text, reason = rep(reason, length(line)))
  # DATALINES records are not code, and the report masks code: they are
  # blanked before anything reads the source, and listed as withheld.
  inline <- .sas_inline_data(evidence$source)
  source <- inline$source
  text <- sub("\\s+$", "", .sas_mask_literals(.sas_mask_comments(source$text)))
  # The include lines are told apart by the macro's name in a quoted path, so
  # they are read before literals are masked.
  raw <- tolower(.sas_mask_comments(source$text))
  withheld <- seq_along(text) %in% inline$withheld$line
  comment <- nzchar(trimws(evidence$source$text)) & !nzchar(trimws(text)) & !withheld
  blank <- !nzchar(trimws(text))
  text[comment] <- "[comment]"

  calls <- .sas_calls(source$text, "usmatchd")
  # %usmatchd; with no parentheses takes every default. It is found in text
  # with comments, strings and macro quoting masked, so %nrstr(%usmatchd;) is
  # not a call and a comment before the semicolon does not hide one.
  scan <- strsplit(tolower(.sas_mask_macro_quote(paste(text, collapse = "\n"))), "\n", fixed = TRUE)[[1L]]
  length(scan) <- length(text)
  scan[is.na(scan)] <- ""
  for (l in grep("%usmatchd\\s*;", scan)) {
    call <- regmatches(scan[[l]], regexpr("%usmatchd\\s*;", scan[[l]]))
    calls[[length(calls) + 1L]] <- list(start = l, end = l, text = call, bare = TRUE)
  }
  # A call that may not run -- inside a %MACRO definition the job may never
  # invoke, a %DO block, or after %THEN or %ELSE -- is not read, as in the ac
  # converter. Its settings are left for review.
  line_start <- cumsum(c(1L, nchar(scan) + 1L))
  joined <- paste(scan, collapse = "\n")
  dormant <- vapply(calls, function(cl) {
    at <- regexpr("%usmatchd", scan[[cl$start]], fixed = TRUE)
    .ac_conditional(joined, line_start[[cl$start]] + max(at, 1L) - 1L)
  }, logical(1L))
  dormant_lines <- unique(unlist(lapply(calls[dormant], function(cl) seq.int(cl$start, cl$end))))
  calls <- calls[!dormant]
  in_call <- seq_along(text) %in% unlist(lapply(calls, function(cl) seq.int(cl$start, cl$end)))
  dormant_lines <- setdiff(dormant_lines, which(in_call))
  # FILENAME <ref> '<path naming usmatchd>' and the %INC that reads it.
  filenames <- grep("^\\s*filename\\s+[a-z_][a-z0-9_]*\\b.*usmatchd", raw, value = TRUE)
  refs <- sub("^\\s*filename\\s+([a-z_][a-z0-9_]*).*$", "\\1", filenames)
  include <- grepl("^\\s*filename\\b.*usmatchd", raw) |
    grepl(paste0("%inc(lude)?\\s+(['\"][^'\"]*usmatchd", if (length(refs)) paste0("|", refs, "\\b", collapse = ""), ")"), raw)
  include <- include & !in_call
  # An include line that also holds another statement is not ignored: the
  # statement is left for review with the rest of the job.
  inc_statement <- paste0("^%inc(lude)?\\s+(['\"][^'\"]*usmatchd", if (length(refs)) paste0("|", refs, "\\b", collapse = ""), ")")
  for (l in which(include)) {
    statements <- trimws(strsplit(raw[[l]], ";", fixed = TRUE)[[1L]])
    statements <- statements[nzchar(statements)]
    known <- grepl("^filename\\b.*usmatchd", statements) | grepl(inc_statement, statements) |
      grepl("^options\\s+(no)?source2?$", statements)
    if (!all(known)) include[[l]] <- FALSE
  }

  ignored <- rbind(
    row(which(comment), text[comment], "Comment."),
    row(which(include), text[include], "Brings in the %USMATCHD macro; the template calls hvtiRlifetables::us_matched().")
  )
  outside <- which(!in_call & !include & !blank & !comment & !withheld & !(seq_along(text) %in% dormant_lines))
  unresolved <- row(outside, text[outside], paste(
    "Outside the %USMATCHD call and not translated. The template reads the hm model from hm.rds and predicts in its",
    "own chunks; a covariate this job derives must be derived the same way in the hm job's data."
  ))
  unresolved <- rbind(unresolved, row(dormant_lines, text[dormant_lines], paste(
    "A %USMATCHD call inside a %MACRO definition, a %DO block or after %THEN or %ELSE, which may never run,",
    "so it was not read."
  )))
  original <- function(name) {
    begin <- match(paste0("# MIGRATE-BEGIN: ", name), trimws(template))
    end <- match(paste0("# MIGRATE-END: ", name), trimws(template))
    template[seq.int(begin + 1L, end - 1L)]
  }
  # Every return goes through here. Withheld source is marked in the first
  # region, so the chunk region leads and is always present.
  result <- function(regions = character(), translated = none, extra = none) {
    unresolved <- rbind(unresolved, extra)
    if (!length(regions)) regions <- c("hs-setup-lifetable" = paste(original("hs-setup-lifetable"), collapse = "\n"))
    .sas_inline_result(list(regions = regions, translated = translated, unresolved = unresolved[order(unresolved$line), ],
                            ignored = ignored[order(ignored$line), ]), inline)
  }

  call_lines <- which(in_call)
  if (!length(calls)) {
    unresolved <- rbind(unresolved, row(NA_integer_, "%USMATCHD", paste(
      if (length(dormant_lines)) "No %USMATCHD call known to run was found," else "No %USMATCHD call was found,",
      "so the population matching settings keep the template's values and their EDIT: markers."
    )))
    return(result())
  }
  # Calls whose arguments cannot be read safely, or that disagree, migrate
  # nothing: the region keeps the template's text and every marker.
  refuse <- function(reason) {
    result(extra = rbind(row(call_lines, text[call_lines], "A %USMATCHD call; not migrated, see below."),
                         row(NA_integer_, "%USMATCHD", reason)))
  }
  # The argument reader counts parentheses without regard to quotes, so a
  # quoted ( or ) would split an argument in the wrong place.
  if (any(vapply(calls, function(cl) grepl("'[^']*[()][^']*'|\"[^\"]*[()][^\"]*\"", cl$text), logical(1L)))) {
    return(refuse(paste(
      "A %USMATCHD argument holds a quoted parenthesis, which the converter cannot split safely, so the population",
      "matching settings keep the template's values and their EDIT: markers."
    )))
  }
  settings <- lapply(calls, function(cl) {
    # Comments are blanked first, so a key written after one is still a key.
    args <- .sas_arguments(paste(.sas_mask_comments(strsplit(cl$text, "\n", fixed = TRUE)[[1L]]), collapse = "\n"))
    vapply(names(.hs_usmatchd_defaults), function(key) {
      if (is.null(args[[key]])) .hs_usmatchd_defaults[[key]] else .hs_usmatchd_value(key, args[[key]])
    }, character(1L))
  })
  if (length(unique(settings)) > 1L) {
    return(refuse(paste(
      "The job calls %USMATCHD more than once with different settings, and which one this job replaces is the",
      "author's choice, so the population matching settings keep the template's values and their EDIT: markers."
    )))
  }
  values <- settings[[1L]]

  choice <- function(key) {
    line <- paste0(.hs_choice_names[[key]], " <- ")
    if (is.na(values[[key]])) {
      unresolved <<- rbind(unresolved, row(NA_integer_, paste0(toupper(key), "="), paste0(
        "%USMATCHD's ", toupper(key), "= is not ", if (key %in% names(.hs_usmatchd_values)) "one of its values" else "a column name",
        " (a macro variable, say), so ", trimws(.hs_choice_names[[key]]), " keeps the template's value and its EDIT: marker."
      )))
      return(c(paste0("# EDIT: ", trimws(.hs_choice_names[[key]]), ". The SAS job's %USMATCHD ", toupper(key),
                      "= could not be read; this is the template's value."),
               paste0(line, encodeString(.hs_usmatchd_defaults[[key]], quote = '"'))))
    }
    paste0(line, encodeString(values[[key]], quote = '"'))
  }
  # The 1 = male and 1 = non-white coding is %USMATCHD's contract, so the
  # levels migrate with their columns. A column that did not read keeps the
  # template's note on choosing levels.
  body <- original("hs-setup-lifetable")
  levels_note <- body[seq.int(grep("^# EDIT: the values of MALE_COL", body), grep("^MALE_LEVEL <-", body) - 1L)]
  coding <- if (anyNA(values[c("male", "other")])) {
    levels_note
  } else {
    "# %USMATCHD reads MALE as 1 = male, 0 = female, and OTHER as 1 = non-white, 0 = white."
  }
  lifetable <- c(
    "# Population matching, migrated from the SAS job's %USMATCHD call.",
    choice("age"), "", choice("male"), "", coding, "MALE_LEVEL <- 1", "", choice("other"), "", "OTHER_LEVELS <- 1", "",
    "# EDIT: the life table vintage. %USMATCHD took no vintage argument: the SAS job used",
    "# whichever table its copy of the macro carried on the day it ran. See the note on tbl-expected.",
    "VINTAGE   <- NULL", "", choice("table"), "", choice("scale")
  )
  regions <- c(
    "hs-setup-lifetable" = paste(lifetable, collapse = "\n"),
    "hs-setup-expected-note" = paste(c(
      "     EDIT: the life table vintage. The columns and the life table settings in the",
      "     study choices were read from the SAS job's %USMATCHD call; any it could not",
      "     read are marked EDIT: there."
    ), collapse = "\n")
  )
  tryCatch(parse(text = regions[["hs-setup-lifetable"]]), error = function(e) {
    stop("Generated hs-setup region is not valid R: ", conditionMessage(e), call. = FALSE)
  })
  # A line holding the call and another statement: the call is read, the rest is not.
  mixed <- unlist(lapply(calls, function(cl) {
    lines <- seq.int(cl$start, cl$end)
    # A bare call was found in the masked scan, so its line is read from there.
    if (isTRUE(cl$bare)) return(if (nzchar(gsub("[[:space:];]", "", sub(cl$text, "", scan[[cl$start]], fixed = TRUE)))) lines)
    rest <- sub(cl$text, "", paste(source$text[lines], collapse = "\n"), fixed = TRUE)
    rest <- paste(.sas_mask_comments(strsplit(rest, "\n", fixed = TRUE)[[1L]]), collapse = "")
    if (nzchar(gsub("[[:space:];]", "", rest))) lines else integer()
  }))
  unresolved <- rbind(unresolved, row(mixed, text[mixed], paste(
    "Holds the %USMATCHD call, which was read, and another statement, which was not translated."
  )))
  read <- setdiff(call_lines, mixed)
  result(regions, row(read, text[read], "Read from %USMATCHD into the study choices' population matching settings."))
}
