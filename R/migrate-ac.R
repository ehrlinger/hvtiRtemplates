# The ac converter. Its SAS predecessor calls the %KAPLAN macro, once for the
# whole cohort and once per stratification variable. TemporalHazard's
# translator does not read %KAPLAN, so the calls are read here: each
# `%kaplan(...)` with balanced parentheses, split at top-level commas into
# KEY=value pairs, from source whose comments are already blanked.

# %KAPLAN's defaults, from its %MACRO statement; kaplan.int adds the REPINT set.
.ac_kaplan_defaults <- c(interval = "interval", event = "event", rcensor = "0", stratify = "'ALL'",
                         clevel = "0.68268948", pevent = "1", repint = "0", repinto = "0",
                         repints = "(1,5,10,15,20,25)")
.ac_kaplan_display <- c("out", "id", "othsums", "hlabel", "elabel", "oevent", "plots", "plotc", "ploth",
                        "plotl", "noprint", "nolist")

# The %kaplan calls in `text`, one string, as list(start, end, args, complete):
# the character offsets of the call, its arguments as a named character
# vector, and whether its parentheses closed. `%kaplan;` takes every default.
# A macro-quoted character, %' %" %( %) or %%, is read as text. Calls are
# found in `scan`, the same text with quoted material blanked, so a call
# written inside a TITLE string is not read; their arguments come from `text`.
.ac_kaplan_calls <- function(text, scan = .ac_scan_text(text)) {
  opens <- gregexpr("(?i)%kaplan(?![a-z0-9_])\\s*[(;]", scan, perl = TRUE)[[1L]]
  if (opens[[1L]] < 0L) return(list())
  chars <- strsplit(text, "", fixed = TRUE)[[1L]]
  lapply(seq_along(opens), function(k) {
    i <- opens[[k]] + attr(opens, "match.length")[[k]]
    if (chars[[i - 1L]] == ";") {
      return(list(start = opens[[k]], end = i - 1L, args = stats::setNames(character(), character()), complete = TRUE))
    }
    depth <- 1L
    quote <- ""
    pieces <- character()
    piece <- character()
    while (i <= length(chars) && depth > 0L) {
      ch <- chars[[i]]
      if (!nzchar(quote) && ch == "%" && i < length(chars) && chars[[i + 1L]] %in% c("'", "\"", "(", ")", "%")) {
        piece <- c(piece, ch, chars[[i + 1L]])
        i <- i + 2L
        next
      }
      if (nzchar(quote)) {
        if (ch == quote) quote <- ""
      } else if (ch %in% c("'", "\"")) {
        quote <- ch
      } else if (ch == "(") {
        depth <- depth + 1L
      } else if (ch == ")") {
        depth <- depth - 1L
      } else if (ch == "," && depth == 1L) {
        pieces <- c(pieces, paste(piece, collapse = ""))
        piece <- character()
        i <- i + 1L
        next
      }
      if (depth > 0L) piece <- c(piece, ch)
      i <- i + 1L
    }
    pieces <- trimws(c(pieces, paste(piece, collapse = "")))
    pieces <- pieces[nzchar(pieces)]
    keys <- tolower(trimws(sub("=.*$", "", pieces)))
    values <- ifelse(grepl("=", pieces, fixed = TRUE), trimws(sub("^[^=]*=", "", pieces)), NA_character_)
    list(start = opens[[k]], end = i - 1L, args = stats::setNames(values, keys), complete = depth == 0L)
  })
}

# `text` with quoted material blanked, offsets kept: string literal contents,
# the bodies of %NRSTR() and %SUPERQ(), which stop macro calls resolving, and
# the escaped characters %' %" %( %) %%, so none of them reads as a call or a
# control word and an escaped quote opens no literal.
.ac_scan_text <- function(text) {
  blank <- function(m) gsub("[^\n]", " ", m)
  text <- gsub("%(['\"()%])", "%_", text, perl = TRUE)
  hits <- gregexpr("(?i)%(?:nrstr|superq)\\s*\\((?:[^()]|\\([^()]*\\))*\\)", text, perl = TRUE)
  regmatches(text, hits) <- lapply(regmatches(text, hits), function(m) {
    open <- regexpr("(", m, fixed = TRUE)
    paste0(substr(m, 1L, open), blank(substr(m, open + 1L, nchar(m) - 1L)), ")")
  })
  hits <- gregexpr("'(?:[^']|'')*'|\"(?:[^\"]|\"\")*\"", text, perl = TRUE)
  regmatches(text, hits) <- lapply(regmatches(text, hits), function(m) {
    paste0(substr(m, 1L, 1L), blank(substr(m, 2L, nchar(m) - 1L)), substr(m, nchar(m), nchar(m)))
  })
  text
}

# Whether a call at `start` may not run: inside a %MACRO definition (which the
# job may never invoke), a %DO block, or after %THEN or %ELSE.
.ac_conditional <- function(text, start) {
  before <- tolower(substr(text, 1L, start - 1L))
  count <- function(pattern) lengths(regmatches(before, gregexpr(pattern, before, perl = TRUE)))
  count("%macro\\b") > count("%mend\\b") || count("%do\\b") > count("%end\\b") ||
    grepl("%(then|else)\\b[^;]*$", before, perl = TRUE)
}

.migrate_ac <- function(evidence, template) {
  row <- function(line, text, reason) data.frame(line = as.integer(line), text = text, reason = rep(reason, length(line)))
  # DATALINES records are not code, and the report masks code: they are
  # blanked before anything reads the source, and listed as withheld.
  # %' and %" are macro-quoted characters, not quotes: they are neutralized
  # for that pass, and only its blanking is applied to the source.
  neutral <- evidence$source
  neutral$text <- gsub("%(['\"])", "%_", neutral$text, perl = TRUE)
  inline <- .sas_inline_data(neutral)
  source <- evidence$source
  source$text <- vapply(seq_along(source$text), function(i) {
    o <- strsplit(source$text[[i]], "", fixed = TRUE)[[1L]]
    n <- strsplit(neutral$text[[i]], "", fixed = TRUE)[[1L]]
    b <- strsplit(inline$source$text[[i]], "", fixed = TRUE)[[1L]]
    o[b == " " & n != " "] <- " "
    paste(o, collapse = "")
  }, character(1L))
  original <- function(name) {
    begin <- match(paste0("# MIGRATE-BEGIN: ", name), trimws(template))
    end <- match(paste0("# MIGRATE-END: ", name), trimws(template))
    template[seq.int(begin + 1L, end - 1L)]
  }
  # Comments are blanked across lines first: a commented-out call is not read,
  # and a block comment's later lines are never quoted in the report.
  # The calls are read from that text; the report quotes it with string
  # literals masked across lines too, which reading must not see, since a
  # masked 'ALL' would no longer say ALL.
  code <- sub("\\s+$", "", .sas_mask_comments(source$text))
  withheld <- seq_along(code) %in% inline$withheld$line
  comment <- nzchar(trimws(evidence$source$text)) & !nzchar(trimws(code)) & !withheld
  text <- sub("\\s+$", "", .sas_mask_literals(code))
  text[comment] <- "[comment]"
  joined <- paste(code, collapse = "\n")
  line_at <- function(offset) 1L + lengths(regmatches(substr(joined, 1L, offset), gregexpr("\n", substr(joined, 1L, offset))))
  scan <- .ac_scan_text(joined)
  found <- .ac_kaplan_calls(joined, scan)
  complete <- vapply(found, `[[`, logical(1L), "complete")
  conditional <- vapply(found, function(call) .ac_conditional(scan, call$start), logical(1L))
  calls <- found[complete & !conditional]
  # Lines a read call covers, and those of them that also hold other code: a
  # filter written beside a call is not translated and must not hide.
  chars <- strsplit(joined, "", fixed = TRUE)[[1L]]
  covered <- logical(length(chars))
  for (call in calls) covered[seq.int(call$start, call$end)] <- TRUE
  line_of <- 1L + c(0L, cumsum(chars == "\n")[-length(chars)])
  keep <- !covered & chars != "\n"
  residual <- vapply(seq_along(code), function(l) paste(chars[keep & line_of == l], collapse = ""), character(1L))
  in_call <- logical(length(code))
  in_call[unique(line_of[covered])] <- TRUE
  mixed <- in_call & nzchar(gsub("[[:space:];]", "", residual))

  blank <- !nzchar(trimws(code))
  boundary <- grepl("(?i)^\\s*run\\s*;\\s*$", code, perl = TRUE)
  # The library's own %KAPLAN, and nothing else: see .sas_macro_source().
  sourced <- .sas_macro_source(tolower(code), "kaplan", c("kaplan", "kaplan[.]int"),
                               "kaplan[.]int[.]txt|kaplan_jr|kaplan[.]txt|kaplanol|kaptest", in_call,
                               max(c(0L, which(in_call))))
  include <- sourced$include
  outside <- which((!in_call | mixed) & !blank & !boundary & !include)
  ignored <- rbind(row(which(comment), text[comment], "Comment."),
                   row(which(boundary), text[boundary], "Step boundary."),
                   row(which(include), text[include], "Brings in the %KAPLAN macro; the template estimates in R."))
  state <- new.env(parent = emptyenv())
  state$refused <- FALSE
  state$unresolved <- row(outside, text[outside], paste(
    "Outside the %KAPLAN calls, or beside one on its line, and not translated. A DATA step that derives a",
    "stratum, the time or the event, or filters the cohort, must be ported by hand into \"Derived strata\" or WHERE."
  ))
  note <- function(line, what, reason) state$unresolved <- rbind(state$unresolved, row(line, what, reason))
  finish <- function(regions = character()) {
    read <- in_call & !mixed & !state$refused
    translated <- row(which(read), text[read], "A %KAPLAN call, read for the choices below.")
    # The withheld-source marker needs a region to sit in.
    if (!length(regions)) regions <- c("ac-data" = paste(original("ac-data"), collapse = "\n"))
    .sas_inline_result(list(regions = regions, translated = translated,
                            unresolved = state$unresolved[order(state$unresolved$line), ],
                            ignored = ignored[order(ignored$line), ]), inline)
  }
  for (call in found[!complete]) {
    note(line_at(call$start), "%KAPLAN", paste(
      "A %KAPLAN call whose parentheses or quotes never close, so it was not read. Check the source; the lines",
      "after it are listed as not translated."
    ))
  }
  for (call in found[complete & conditional]) {
    note(line_at(call$start), "%KAPLAN", paste(
      "A %KAPLAN call inside a %MACRO definition, a %DO block or after %THEN or %ELSE, which may never run,",
      "so it was not read."
    ))
  }
  if (!length(calls)) {
    note(NA_integer_, "%KAPLAN", "No %KAPLAN call was found, so nothing was migrated and every EDIT: marker remains.")
    return(finish())
  }

  if (any(sourced$study)) {
    note(NA_integer_, "%KAPLAN", paste(
      "The job defines %KAPLAN itself, %INCLUDEs code other than the server library's file before calling it or",
      "sets its own macro search path, so its defaults are not known; nothing was migrated and every EDIT: marker remains."
    ))
    read <- which(in_call & !mixed)
    note(read, text[read], "A %KAPLAN call; not migrated, see below.")
    state$refused <- TRUE
    return(finish())
  }
  first_line <- vapply(calls, function(call) line_at(call$start), integer(1L))
  known <- c(names(.ac_kaplan_defaults), .ac_kaplan_display, "in")
  for (k in seq_along(calls)) {
    keys <- names(calls[[k]]$args)
    display <- intersect(keys, .ac_kaplan_display)
    if (length(display)) {
      ignored <- rbind(ignored, row(rep(first_line[[k]], length(display)), toupper(display),
                                    "A display or output option; the template draws and reports its own."))
    }
    unknown <- setdiff(keys, known)
    if (length(unknown)) {
      note(rep(first_line[[k]], length(unknown)), toupper(unknown), "Not a %KAPLAN argument this converter knows.")
    }
  }
  # One value per call, the macro's default where the call gives none.
  value <- function(key) {
    vapply(calls, function(call) {
      v <- call$args[key]
      if (is.na(v)) .ac_kaplan_defaults[[key]] else unname(v)
    }, character(1L))
  }
  # The calls' one shared value for `key`, or NULL with the reason noted.
  agreed <- function(key, which = rep(TRUE, length(calls))) {
    values <- value(key)[which]
    if (any(grepl("&", values, fixed = TRUE))) {
      note(first_line[which][grepl("&", values, fixed = TRUE)][[1L]], toupper(key),
           paste0(toupper(key), "= uses a macro variable, whose value is not in the source; set it by hand."))
      return(NULL)
    }
    if (length(unique(tolower(values))) > 1L) {
      note(first_line[[1L]], toupper(key), paste0("The %KAPLAN calls disagree on ", toupper(key),
                                                  "=, so it was not migrated; two time or event variables are two jobs."))
      return(NULL)
    }
    values[[1L]]
  }
  plain <- "^[A-Za-z_][A-Za-z0-9_]*$"
  quote_r <- function(x) encodeString(x, quote = '"')
  regions <- list()
  # A choice the calls make but that was not migrated keeps the template's
  # value under a marker, so the job cannot render on a default nobody chose.
  # One the calls never make takes the template's default and no marker.
  refused <- function(name, what) {
    c(paste0("# EDIT: ", what, " was not migrated from the %KAPLAN calls; the migration report says why."), original(name))
  }

  # The response, refused whole when RCENSOR counts censored cases.
  time <- agreed("interval")
  event <- agreed("event")
  rcensor <- value("rcensor")
  if (any(grepl("&", rcensor, fixed = TRUE))) {
    note(first_line[[1L]], "RCENSOR", "RCENSOR= uses a macro variable, whose value is not in the source; set it by hand.")
  } else if (any(rcensor != "0")) {
    note(first_line[rcensor != "0"][[1L]], "RCENSOR", paste(
      "RCENSOR= counts censored cases on a row, which the template has no place for, so the time and event",
      "were not migrated."
    ))
  } else if (!is.null(time) && !is.null(event)) {
    if (grepl(plain, time) && grepl(plain, event)) {
      regions[["ac-response"]] <- c("# Migrated from the %KAPLAN calls' INTERVAL= and EVENT=.",
                                    paste0("TIME   <- ", quote_r(tolower(time))), "",
                                    paste0("EVENT  <- ", quote_r(tolower(event))))
    } else {
      note(first_line[[1L]], "INTERVAL/EVENT", "INTERVAL= or EVENT= is not a plain variable name, so it was not migrated.")
    }
  }

  # Strata: every call's STRATIFY= but 'ALL', each analyzed on its own.
  stratify <- value("stratify")
  strata <- character()
  if (any(grepl("&", stratify, fixed = TRUE))) {
    note(first_line[[1L]], "STRATIFY", "STRATIFY= uses a macro variable, whose value is not in the source; set it by hand.")
  } else {
    # Only the quoted 'ALL' is the whole cohort: %KAPLAN sets _CATG=&STRATIFY,
    # so an unquoted all names a variable.
    overall <- toupper(stratify) %in% c("'ALL'", "\"ALL\"")
    strata <- unique(tolower(stratify[!overall]))
    if (!all(grepl(plain, strata))) strata <- character()
    if (length(strata) || all(overall)) {
      regions[["ac-strata"]] <- c(
        "# Migrated from the %KAPLAN calls' STRATIFY=. Each is analyzed on its own, not as a",
        "# cross-tab; a grouping the dataset lacks is made in \"Derived strata\" below.",
        paste0("STRATA <- ", if (length(strata)) paste0("c(", paste(quote_r(strata), collapse = ", "), ")") else "NULL")
      )
    } else {
      note(first_line[[1L]], "STRATIFY", paste(
        "A STRATIFY= value is not a plain variable name, so the strata were not migrated. Make the grouping in",
        "\"Derived strata\" and name it in STRATA."
      ))
    }
  }

  clevel <- agreed("clevel")
  number <- suppressWarnings(as.numeric(clevel))
  if (!is.null(clevel) && !is.na(number) && number > 0 && number < 1) {
    regions[["ac-clevel"]] <- c("# Migrated from the %KAPLAN calls' CLEVEL=.", paste0("CLEVEL <- ", format(number, digits = 15L)))
  } else {
    if (!is.null(clevel)) note(first_line[[1L]], "CLEVEL", "CLEVEL= is not a number between 0 and 1, so it was not migrated.")
    regions[["ac-clevel"]] <- refused("ac-clevel", "CLEVEL=")
  }

  pevent <- agreed("pevent")
  if (!is.null(pevent) && pevent %in% c("0", "1")) {
    regions[["ac-event-only"]] <- c("# Migrated from the %KAPLAN calls' PEVENT=.",
                                    paste0("EVENT_ONLY <- ", if (pevent == "1") "TRUE" else "FALSE"))
  } else {
    if (!is.null(pevent)) note(first_line[[1L]], "PEVENT", "PEVENT= is neither 0 nor 1, so it was not migrated.")
    regions[["ac-event-only"]] <- refused("ac-event-only", "PEVENT=")
  }

  # kaplan.int's reporting times, when the calls report at them.
  report_at <- value("repint") == "1" | value("repinto") == "1"
  if (any(grepl("&", c(value("repint"), value("repinto")), fixed = TRUE))) {
    note(first_line[[1L]], "REPINT", "REPINT= or REPINTO= uses a macro variable, so the reporting times were not migrated.")
    regions[["ac-grid"]] <- refused("ac-grid", "REPINTS=")
  } else if (any(report_at)) {
    repints <- agreed("repints", report_at)
    times <- if (is.null(repints)) NA else suppressWarnings(as.numeric(strsplit(gsub("[()[:space:]]", "", repints), ",")[[1L]]))
    if (!anyNA(times) && length(times)) {
      regions[["ac-grid"]] <- c("# Migrated from the %KAPLAN calls' REPINTS=, the times they report at.",
                                paste0("grid <- c(", paste(format(times, trim = TRUE), collapse = ", "), ")"))
    } else {
      if (!is.null(repints)) {
        note(first_line[[1L]], "REPINTS", "REPINTS= is not a list of numbers, so the reporting times were not migrated.")
      }
      regions[["ac-grid"]] <- refused("ac-grid", "REPINTS=")
    }
  }

  # The dataset: IN=, or the one plain SET of the job's DATA steps. IN= with
  # dataset options may carry a WHERE= filter, so it is not read at all.
  # Calls over different inputs cannot share one DATASET, and a call with no
  # IN= reads whatever dataset SAS made last, so neither falls back to SET.
  inputs <- tolower(vapply(calls, function(call) unname(call$args["in"]), character(1L)))
  candidates <- character()
  refused_in <- TRUE
  if (any(grepl("&", inputs, fixed = TRUE))) {
    note(first_line[grepl("&", inputs, fixed = TRUE)][[1L]], "IN=",
         "IN= uses a macro variable, whose value is not in the source, so DATASET was not migrated.")
  } else if (length(unique(inputs)) > 1L) {
    note(first_line[[1L]], "IN=", paste(
      "The %KAPLAN calls read different datasets, or some name IN= and some do not, and one job reads one",
      "DATASET, so it was not migrated."
    ))
  } else if (any(grepl("(", inputs, fixed = TRUE))) {
    note(first_line[[1L]], "IN=", paste(
      "IN= carries dataset options, a WHERE= filter among them perhaps, which the template's WHERE must take;",
      "port them by hand. DATASET was not migrated."
    ))
  } else {
    lower <- tolower(code)
    sets <- unlist(regmatches(lower, gregexpr("(?:^|;)\\s*set\\s+[a-z_][a-z0-9_.]*\\s*;", lower, perl = TRUE)))
    sets <- unique(sub("^.*[.]", "", sub("\\s*;$", "", sub("^.*set\\s+", "", sets))))
    refused_in <- FALSE
    inputs <- sub("^.*[.]", "", unique(stats::na.omit(inputs)))
    candidates <- unique(c(if (length(inputs) == 1L) inputs, if (length(sets) == 1L) sets))
  }
  dataset <- NULL
  data <- NULL
  for (candidate in candidates) {
    if (!grepl(plain, candidate)) next
    selection <- .dc_tables_dataset(evidence$root, candidate)
    if (!is.na(selection$dataset)) {
      dataset <- selection$dataset
      data <- selection$data
      break
    }
  }
  if (is.null(dataset) && !refused_in) {
    note(NA_integer_, "IN=", "Neither IN= nor a single plain SET names a registered dataset, so DATASET was not migrated.")
  } else if (!is.null(dataset)) {
    # A stratum the dataset lacks was made in the job's DATA steps.
    absent <- setdiff(strata, tolower(names(data)))
    if (length(absent)) {
      note(first_line[[1L]], toupper(absent), paste(
        "A stratum the registered dataset has no column for, made in the SAS DATA steps: derive it in",
        "\"Derived strata\" before rendering."
      ))
    }
    regions[["ac-data"]] <- c("# The registered dataset the %KAPLAN calls read, through IN= or the DATA step's SET.",
                              paste0("DATASET <- ", quote_r(dataset)))
  }

  regions <- vapply(regions, paste, character(1L), collapse = "\n")
  for (name in names(regions)) {
    tryCatch(parse(text = regions[[name]]), error = function(e) {
      stop("Generated ac region '", name, "' is not valid R: ", conditionMessage(e), call. = FALSE)
    })
  }
  finish(regions)
}
