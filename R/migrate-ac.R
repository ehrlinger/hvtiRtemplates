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

# The %kaplan( calls in `text`, one string, as list(start, end, args): the
# character offsets of the call and its arguments as a named character vector.
.ac_kaplan_calls <- function(text) {
  opens <- gregexpr("(?i)%kaplan\\s*\\(", text, perl = TRUE)[[1L]]
  if (opens[[1L]] < 0L) return(list())
  chars <- strsplit(text, "", fixed = TRUE)[[1L]]
  lapply(seq_along(opens), function(k) {
    i <- opens[[k]] + attr(opens, "match.length")[[k]]
    depth <- 1L
    quote <- ""
    pieces <- character()
    piece <- character()
    while (i <= length(chars) && depth > 0L) {
      ch <- chars[[i]]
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
    list(start = opens[[k]], end = i - 1L, args = stats::setNames(values, keys))
  })
}

.migrate_ac <- function(evidence, template) {
  row <- function(line, text, reason) data.frame(line = as.integer(line), text = text, reason = rep(reason, length(line)))
  source <- evidence$source
  # Comments are blanked across lines first: a commented-out call is not read,
  # and a block comment's later lines are never quoted in the report.
  text <- sub("\\s+$", "", .sas_mask_comments(source$text))
  comment <- nzchar(trimws(source$text)) & !nzchar(trimws(text))
  text[comment] <- "[comment]"
  code <- ifelse(comment, "", text)
  joined <- paste(code, collapse = "\n")
  line_at <- function(offset) 1L + lengths(regmatches(substr(joined, 1L, offset), gregexpr("\n", substr(joined, 1L, offset))))
  calls <- .ac_kaplan_calls(joined)
  in_call <- logical(length(code))
  for (call in calls) in_call[seq.int(line_at(call$start), line_at(call$end))] <- TRUE

  blank <- !nzchar(trimws(code))
  boundary <- grepl("(?i)^\\s*run\\s*;\\s*$", code, perl = TRUE)
  outside <- which(!in_call & !blank & !boundary)
  ignored <- rbind(row(which(comment), text[comment], "Comment."),
                   row(which(boundary), text[boundary], "Step boundary."))
  state <- new.env(parent = emptyenv())
  state$unresolved <- row(outside, text[outside], paste(
    "Outside the %KAPLAN calls and not translated. A DATA step that derives a stratum, the time or the event,",
    "or filters the cohort, must be ported by hand into \"Derived strata\" or WHERE."
  ))
  note <- function(line, what, reason) state$unresolved <- rbind(state$unresolved, row(line, what, reason))
  finish <- function(regions = character()) {
    translated <- row(which(in_call), text[in_call], "A %KAPLAN call, read for the choices below.")
    list(regions = regions, translated = translated, unresolved = state$unresolved[order(state$unresolved$line), ],
         ignored = ignored[order(ignored$line), ])
  }
  if (!length(calls)) {
    note(NA_integer_, "%KAPLAN", "No %KAPLAN call was found, so nothing was migrated and every EDIT: marker remains.")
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
  agreed <- function(key) {
    values <- value(key)
    if (any(grepl("&", values, fixed = TRUE))) {
      note(first_line[grepl("&", values, fixed = TRUE)][[1L]], toupper(key),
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

  # The response, refused whole when RCENSOR counts censored cases.
  time <- agreed("interval")
  event <- agreed("event")
  rcensor <- value("rcensor")
  if (any(rcensor != "0")) {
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
    strata <- unique(tolower(stratify[toupper(gsub("['\"]", "", stratify)) != "ALL"]))
    if (!all(grepl(plain, strata))) strata <- character()
    if (length(strata) || all(toupper(gsub("['\"]", "", stratify)) == "ALL")) {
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
  } else if (!is.null(clevel)) {
    note(first_line[[1L]], "CLEVEL", "CLEVEL= is not a number between 0 and 1, so it was not migrated.")
  }

  pevent <- agreed("pevent")
  if (!is.null(pevent) && pevent %in% c("0", "1")) {
    regions[["ac-event-only"]] <- c("# Migrated from the %KAPLAN calls' PEVENT=.",
                                    paste0("EVENT_ONLY <- ", if (pevent == "1") "TRUE" else "FALSE"))
  } else if (!is.null(pevent)) {
    note(first_line[[1L]], "PEVENT", "PEVENT= is neither 0 nor 1, so it was not migrated.")
  }

  # kaplan.int's reporting times, when the calls report at them.
  report_at <- value("repint") == "1" | value("repinto") == "1"
  if (any(report_at)) {
    repints <- agreed("repints")
    times <- if (is.null(repints)) NA else suppressWarnings(as.numeric(strsplit(gsub("[()[:space:]]", "", repints), ",")[[1L]]))
    if (!anyNA(times) && length(times)) {
      regions[["ac-grid"]] <- c("# Migrated from the %KAPLAN calls' REPINTS=, the times they report at.",
                                paste0("grid <- c(", paste(format(times, trim = TRUE), collapse = ", "), ")"))
    } else if (!is.null(repints)) {
      note(first_line[[1L]], "REPINTS", "REPINTS= is not a list of numbers, so the reporting times were not migrated.")
    }
  }

  # The dataset: IN=, or the one plain SET of the job's DATA steps.
  inputs <- unique(tolower(sub("^.*[.]", "", stats::na.omit(vapply(calls, function(call) unname(call$args["in"]), character(1L))))))
  sets <- unlist(regmatches(tolower(code), gregexpr("(?:^|;)\\s*set\\s+[a-z_][a-z0-9_.]*\\s*;", tolower(code), perl = TRUE)))
  sets <- unique(sub("^.*[.]", "", sub("\\s*;$", "", sub("^.*set\\s+", "", sets))))
  dataset <- NULL
  data <- NULL
  for (candidate in unique(c(if (length(inputs) == 1L) inputs, if (length(sets) == 1L) sets))) {
    if (!grepl(plain, candidate)) next
    selection <- .dc_tables_dataset(evidence$root, candidate)
    if (!is.na(selection$dataset)) {
      dataset <- selection$dataset
      data <- selection$data
      break
    }
  }
  if (is.null(dataset)) {
    note(NA_integer_, "IN=", "Neither IN= nor a single plain SET names a registered dataset, so DATASET was not migrated.")
  } else {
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
