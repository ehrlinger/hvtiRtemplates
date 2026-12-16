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
  state$translated <- row(integer(), character(), character())
  state$unresolved <- row(outside, text[outside], paste(
    "Outside the %KAPLAN calls, or beside one on its line, and not translated. A DATA step that derives a",
    "stratum, the time or the event, or filters the cohort, must be ported by hand into \"Derived strata\" or WHERE."
  ))
  note <- function(line, what, reason) state$unresolved <- rbind(state$unresolved, row(line, what, reason))
  finish <- function(regions = character()) {
    read <- in_call & !mixed & !state$refused
    translated <- rbind(row(which(read), text[read], "A %KAPLAN call, read for the choices below."), state$translated)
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
      "RCENSOR= counts censored cases on a row, so the time and event were not migrated. When EVENT= and RCENSOR=",
      "carry a case weight, EVENT=dead*w and RCENSOR=(1-dead)*w as the matching-weight jobs make them, set EVENT",
      "to the 0/1 indicator and CASE_WEIGHT to the weight w. Any other count has no place in the template."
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

  before <- seq_len(nrow(state$unresolved))
  kaplan_end <- vapply(calls, function(call) as.numeric(call$end), numeric(1L))
  plot <- .ac_plot_regions(code, scan, calls, time, note, original, kaplan_end)
  regions <- c(regions, plot$regions)
  state$translated <- rbind(state$translated, plot$translated)
  at <- seq_len(nrow(state$unresolved)) %in% before & state$unresolved$line %in% plot$lines
  state$unresolved$reason[at] <- paste(
    "A %PLOT call that draws the %KAPLAN estimates. Its axis, titles and CI lines are read for the choices",
    "below, as far as they go; the template draws the rest of the figure its own way."
  )

  regions <- vapply(regions, paste, character(1L), collapse = "\n")
  for (name in names(regions)) {
    tryCatch(parse(text = regions[[name]]), error = function(e) {
      stop("Generated ac region '", name, "' is not valid R: ", conditionMessage(e), call. = FALSE)
    })
  }
  finish(regions)
}

# The figure's choices, read from the %PLOT calls that draw the %KAPLAN OUT= dataset: the axis titles
# (LABELX, LABELY), the x-axis's last time and ticks (AXISX ORDER=), and whether the confidence limits are
# drawn as lines (the TUPLE's LINECL=). Each is migrated only when every such call agrees on it and its
# value is plain; otherwise the report says why and the template's value stays. The axis is read only
# when the TUPLE's X= is the INTERVAL= variable, so its times are TIME's own and TIME_SCALE stays 1.
.ac_plot_regions <- function(code, scan, calls, time, note, original, kaplan_end) {
  empty <- list(regions = list(), translated = data.frame(line = integer(), text = character(), reason = character()),
                lines = integer())
  outs <- unique(tolower(stats::na.omit(vapply(calls, function(call) unname(call$args["out"]), character(1L)))))
  if (length(outs) != 1L) return(empty)
  found <- .sas_calls(code, "plot")
  # A macro-valued OUT= names no dataset the source can pin down: %LET may point it elsewhere before %PLOT.
  if (grepl("[&%]", outs)) {
    if (length(found)) {
      note(found[[1L]]$start, "%PLOT", paste(
        "The %KAPLAN OUT= is a macro variable, so which %PLOT call draws its estimates is not known from the",
        "source and no figure choice was migrated. Set them by hand."
      ))
    }
    return(empty)
  }
  drawn <- list()
  for (call in found) {
    # The call's own character offset: a %MACRO opened earlier on its line, even after another call, governs it.
    if (.ac_conditional(scan, call$from)) next
    statements <- .sas_plot_statements(call$text)
    tuples <- Filter(function(s) s$name == "tuple" && identical(tolower(s$args$set %||% ""), outs), statements)
    if (length(tuples)) {
      drawn[[length(drawn) + 1L]] <- list(line = call$start, from = call$from, to = call$to, statements = statements,
                                          tuples = tuples)
    }
  }
  if (!length(drawn)) return(empty)
  lines <- vapply(drawn, `[[`, integer(1L), "line")
  joined <- paste(code, collapse = "\n")
  regions <- list()
  found_rows <- new.env(parent = emptyenv())
  found_rows$translated <- empty$translated
  # The one value every call, and every tuple of a call that draws the estimates, gives for a choice; or
  # NULL with the reason noted. A getter returns one value per call or one per matching tuple.
  shared <- function(what, get) {
    values <- unlist(lapply(drawn, function(d) get(d) %||% NA_character_))
    if (all(is.na(values))) return(NULL)
    if (anyNA(values) || length(unique(values)) > 1L) {
      note(lines[[1L]], what, paste0("The %PLOT calls that draw the %KAPLAN estimates disagree on ", what,
                                     ", or some leave it out, so it was not migrated."))
      return(NULL)
    }
    if (grepl("[&%][A-Za-z_]", values[[1L]])) {
      note(lines[[1L]], what, paste0(what, " uses a macro variable or call, whose value is not in the source; set it by hand."))
      return(NULL)
    }
    values[[1L]]
  }
  statement <- function(d, name) Filter(function(s) s$name == name, d$statements)
  arg <- function(name, key) {
    function(d) {
      s <- statement(d, name)
      if (length(s)) s[[1L]]$args[[key]] else NULL
    }
  }
  unquote <- function(x) {
    x <- trimws(x)
    if (grepl("^'.*'$", x)) return(gsub("''", "'", substr(x, 2L, nchar(x) - 1L), fixed = TRUE))
    if (grepl('^".*"$', x)) return(gsub('""', '"', substr(x, 2L, nchar(x) - 1L), fixed = TRUE))
    x
  }
  quote_r <- function(x) encodeString(x, quote = '"')
  read <- function(what, reason) {
    found_rows$translated <- rbind(found_rows$translated, data.frame(line = lines[[1L]], text = what, reason = reason))
  }

  # The y-axis title names what the tuple's Y= plots. The template draws survival unless COMPLEMENT says
  # otherwise, so a title for anything but %KAPLAN's CUM_SURV would name the wrong curve.
  tuple_arg <- function(key) {
    function(d) vapply(d$tuples, function(t) tolower(t$args[[key]] %||% NA_character_), character(1L))
  }
  y <- shared("TUPLE Y=", tuple_arg("y"))
  # The x-axis's unit: TIME's own only when every tuple plots the INTERVAL= variable and no step between a
  # %PLOT call and the %KAPLAN call just before it rescales it, keeping its name (iv_dead = iv_dead * 12), on
  # a line of its own or just before %PLOT( on the call's line. A %PLOT with no %KAPLAN before it draws a
  # dataset the source has not shown being made, so its time is not known either. The axis title and its
  # limits both follow from it: a title of "Months" over TIME in years is as wrong as limits in months.
  # On top of the name check, .sas_unchanged() proves the plotted dataset reaches each %PLOT unchanged from
  # its %KAPLAN: a whitelist, so a RENAME= or a replacement dataset declines as surely as an assignment.
  x <- shared("TUPLE X=", tuple_arg("x"))
  assigns <- paste0("(^|[;[:space:]])", tolower(time %||% "\001"), "\\s*=")
  # Read with comments and string literals masked, offsets kept: a quoted "data ..." would otherwise split a
  # step, and a title's "(%)" read as a macro.
  lower <- tolower(.sas_mask_strings(paste(.sas_mask_comments(code), collapse = "\n")))
  # A %PLOT call draws and writes no data, so the other plot calls are blanked before the span is read.
  for (other in found) substr(lower, other$from, other$to) <- strrep(" ", other$to - other$from + 1L)
  # Only a %KAPLAN call whose OUT= is the plotted dataset made it, so only one starts the span; a later call
  # writing elsewhere (OUT= left at EVENT, say) is blanked rather than taken for a fresh start.
  writes_outs <- vapply(calls, function(call) outs %in% .sas_kaplan_writes(unname(call$args["out"])), logical(1L))
  for (k in calls[!writes_outs]) substr(lower, k$start, k$end) <- strrep(" ", k$end - k$start + 1L)
  why <- if (is.null(time)) NULL else unlist(lapply(drawn, function(d) {
    before <- kaplan_end[writes_outs & kaplan_end < d$from]
    if (!length(before)) return("a %PLOT call comes before any %KAPLAN")
    if (grepl(assigns, substr(lower, max(before) + 1L, d$from - 1L))) return("a step assigns the INTERVAL= variable")
    .sas_unchanged(lower, outs, tolower(time), max(before) + 1L, d$from - 1L)
  }))
  rescaled <- length(why) > 0L
  units_known <- !rescaled && !is.null(time) && !is.null(x) && identical(x, tolower(time))
  for (axis in c("x", "y")) {
    if (axis == "x" && !units_known) {
      if (!is.null(arg("labelx", "l")(drawn[[1L]]))) {
        note(lines[[1L]], "LABELX L=", paste(
          "The %PLOT axis's time unit is not TIME's (see AXISX ORDER=), so its title may name another unit and",
          "X_LABEL was not migrated. Set X_LABEL with TIME_SCALE by hand."
        ))
      }
      next
    }
    if (axis == "y" && !identical(y, "cum_surv")) {
      if (!is.null(arg("labely", "l")(drawn[[1L]]))) {
        note(lines[[1L]], "LABELY L=", paste(
          "The %PLOT call's TUPLE Y= is not %KAPLAN's CUM_SURV, so its y-axis title may name another curve, such as",
          "mortality, and Y_LABEL was not migrated. Set Y_LABEL, and COMPLEMENT if the figure drew 1 minus survival."
        ))
      }
      next
    }
    label <- shared(paste0("LABEL", toupper(axis), " L="), arg(paste0("label", axis), "l"))
    if (!is.null(label) && nzchar(unquote(label))) {
      name <- paste0(toupper(axis), "_LABEL")
      regions[[paste0("ac-", axis, "-label")]] <- c(paste0("# Migrated from the %PLOT call's LABEL", toupper(axis), " L=."),
                                                    paste0(name, " <- ", quote_r(unquote(label))))
      read(paste0(name, ": [label]"), paste0("The figure's ", axis, "-axis title, from LABEL", toupper(axis), " L=."))
    }
  }

  order <- shared("AXISX ORDER=", arg("axisx", "order"))
  if (!is.null(order)) {
    pattern <- "^\\(?\\s*([0-9.]+)\\s+to\\s+([0-9.]+)\\s+by\\s+([0-9.]+)\\s*\\)?$"
    plain_order <- tolower(trimws(order))
    parts <- regmatches(plain_order, regexec(pattern, plain_order))[[1L]]
    numbers <- suppressWarnings(as.numeric(parts[-1L]))
    if (rescaled) {
      note(lines[[1L]], "AXISX ORDER=", paste0(
        "Between the %KAPLAN call and a %PLOT call that draws its estimates, ", why[[1L]], ", so the axis may not ",
        "be in TIME's unit and PLOT_MAX and X_BREAKS were not migrated. Set them, with TIME_SCALE, by hand."
      ))
    } else if (is.null(time) || is.null(x) || !identical(x, tolower(time))) {
      note(lines[[1L]], "AXISX ORDER=", paste(
        "The %PLOT call's TUPLE X= is not the %KAPLAN INTERVAL= variable, so the axis's unit is not known and",
        "PLOT_MAX and X_BREAKS were not migrated. Set them, with TIME_SCALE, by hand."
      ))
    } else if (length(numbers) != 3L || anyNA(numbers) || numbers[[1L]] != 0 || numbers[[3L]] <= 0 ||
                 numbers[[2L]] <= numbers[[1L]]) {
      note(lines[[1L]], "AXISX ORDER=", "AXISX ORDER= is not \"0 to <last> by <step>\", so PLOT_MAX and X_BREAKS were not migrated.")
    } else {
      breaks <- seq(numbers[[1L]], numbers[[2L]], by = numbers[[3L]])
      vector <- paste0("c(", paste(format(breaks, trim = TRUE), collapse = ", "), ")")
      regions[["ac-plot-max"]] <- c("# Migrated from the %PLOT call's AXISX ORDER=, where its axis ends.",
                                    paste0("PLOT_MAX <- ", format(numbers[[2L]], trim = TRUE)))
      regions[["ac-x-breaks"]] <- c("# Migrated from the %PLOT call's AXISX ORDER=, its ticks.", paste0("X_BREAKS <- ", vector))
      regions[["ac-risk-times"]] <- c("# Counted under the migrated ticks; the SAS figure printed no numbers at risk.",
                                      paste0("RISK_TIMES <- ", vector))
      read(paste0("AXISX ORDER=", order), paste(
        "PLOT_MAX is where the axis ends and X_BREAKS its ticks. The SAS figure had no numbers at risk; RISK_TIMES",
        "counts them under the same ticks."
      ))
    }
  }

  linecl <- shared("TUPLE LINECL=", tuple_arg("linecl"))
  if (!is.null(linecl) && linecl %in% c("0", "1")) {
    regions[["ac-ci-band"]] <- c("# Migrated from the %PLOT call's TUPLE LINECL=, whether the limits are drawn as lines.",
                                 paste0("CI_BAND <- ", if (linecl == "1") "TRUE" else "FALSE"))
    read(paste0("CI_BAND: LINECL=", linecl), "The limits drawn as lines (1) or not (0); the template draws them as a band.")
  } else if (!is.null(linecl)) {
    note(lines[[1L]], "TUPLE LINECL=", "LINECL= is neither 0 nor 1, so CI_BAND was not migrated.")
  }
  ebar <- shared("TUPLE EBAR=", tuple_arg("ebar"))
  if (identical(ebar, "1")) {
    note(lines[[1L]], "TUPLE EBAR=1", paste(
      "The SAS figure drew a bar at the events its DATA step kept limits for, picked by patient. Name those",
      "times in CI_TIMES; the template cannot read them from the source."
    ))
  }
  # The lines read calls cover, by character, less any line that also holds other code: that code, a DATA
  # step between two calls on one line say, keeps the report's "port by hand" row.
  chars <- strsplit(joined, "", fixed = TRUE)[[1L]]
  covered <- logical(length(chars))
  for (d in drawn) covered[seq.int(d$from, d$to)] <- TRUE
  line_of <- 1L + c(0L, cumsum(chars == "\n")[-length(chars)])
  other <- !covered & !chars %in% c("\n", ";", " ", "\t")
  read_lines <- setdiff(unique(line_of[covered]), unique(line_of[other]))
  list(regions = regions, translated = found_rows$translated, lines = read_lines)
}
