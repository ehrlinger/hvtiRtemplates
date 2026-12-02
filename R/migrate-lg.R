# The lg converter. An lg SAS job calibrates each covariate against an event
# with the library's %LOGIT (a continuous covariate, ranked into groups) or
# %LOGITGR (an ordinal covariate, grouped by a column), then plots the group
# rates on six scales. The calls say which covariates, their kind, the number
# of groups, the event, the link and, under COX=1, the follow-up column. The
# window, the plotting constants and the chosen scale are not in them.

# The macros' defaults, from their %MACRO statements in the library. The two
# copies of %LOGIT agree on these; logit.cases adds CASES=1, which weights the
# counts, so any other CASES= refuses.
.lg_defaults <- c(event = "event", groups = "10", gompit = "0", cox = "0", interval = "", cases = "1")
# Every keyword each macro takes. SAS stops on any other, so the call never ran.
.lg_keys <- c("var", "event", "groups", "mean", "max", "min", "prob", "n", "sum", "logit", "in", "out", "gompit", "cox",
              "interval")
.lg_gr_defaults <- c(event = "event", groups = "groups", gompit = "0", cox = "0", interval = "", by = "'ALL'")

# Macro statements and functions that run no code of the job's own, as in the
# lm converter. Any other macro call before the last calibration may derive a
# column the converter cannot see. A function, since this file loads before
# migrate-lm.R.
.lg_macro_statements <- function() c(.lm_macro_statements, "logit", "logitgr")

.lg_reasons <- c(
  call = "Read from a %LOGIT or %LOGITGR call into the study choices.",
  other = paste(
    "Not translated. The template ranks and plots each covariate itself; a covariate or event this job derives",
    "must be derived the same way in the data the template reads."
  ),
  dormant = paste(
    "A %LOGIT or %LOGITGR call inside a %MACRO definition, a %DO block or after %THEN or %ELSE, which may never",
    "run, so it was not read."
  )
)

# A SAS name, lowercased, or NA.
.lg_name <- function(value) {
  value <- tolower(trimws(value))
  if (grepl("^[a-z_][a-z0-9_]{0,31}$", value)) value else NA_character_
}

# One call's settings, or a character string saying why it does not read.
.lg_call <- function(call) {
  ordinal <- grepl("^%logitgr", tolower(call$text))
  defaults <- if (ordinal) .lg_gr_defaults else .lg_defaults
  masked <- paste(.sas_mask_comments(strsplit(call$text, "\n", fixed = TRUE)[[1L]]), collapse = "\n")
  args <- .sas_arguments(masked)
  # The argument reader keeps only key=value pieces, so a positional one is
  # found here. The macros take keywords only, and SAS stops on a positional.
  body <- sub("^[^(]*\\((.*)\\)[^)]*$", "\\1", masked)
  chars <- strsplit(body, "", fixed = TRUE)[[1L]]
  depth <- cumsum((chars == "(") - (chars == ")"))
  pieces <- trimws(strsplit(paste(replace(chars, chars == "," & depth == 0L, "\r"), collapse = ""), "\r", fixed = TRUE)[[1L]])
  if (any(nzchar(pieces) & !grepl("=", pieces, fixed = TRUE))) {
    return("passes a positional argument, which the macro does not take, so it never ran")
  }
  keys <- c(.lg_keys, if (ordinal) "by" else "cases")
  if (any(!names(args) %in% keys)) return("passes an argument the macro does not take, so it never ran")
  value <- function(key) if (is.null(args[[key]])) defaults[[key]] else trimws(args[[key]])
  name <- .lg_name(if (is.null(args$var)) "" else args$var)
  event <- .lg_name(value("event"))
  if (is.na(name) || is.na(event)) return("names a covariate or event that is not a column name")
  if (!value("gompit") %in% "0") return("fits a Gompertz link (GOMPIT=), which the template does not have")
  cox <- value("cox")
  if (!cox %in% c("0", "1")) return("has a COX= that is neither 0 nor 1")
  interval <- value("interval")
  time <- NA_character_
  if (cox == "1") {
    time <- .lg_name(interval)
    if (is.na(time)) return("sets COX=1 without a follow-up column in INTERVAL=")
  }
  if (ordinal) {
    if (!grepl("^('[^']*'|\"[^\"]*\")$", value("by"))) return("calibrates by group (BY=), one calibration per group")
    # %LOGITGR groups by the GROUPS= column and averages VAR= within each
    # group. The template groups an ordinal covariate by its own levels, so
    # the two must name one column.
    if (!identical(.lg_name(value("groups")), name)) {
      return("groups by a column other than the covariate (GROUPS=), which the template does not do")
    }
    groups <- NA_integer_
  } else {
    if (!value("cases") %in% "1") return("weights the counts (CASES=), which the template does not do")
    if (!grepl("^([2-9]|[1-9][0-9]{1,3})$", value("groups"))) return("has a GROUPS= that is not a whole number above 1")
    groups <- as.integer(value("groups"))
  }
  list(name = name, kind = if (ordinal) "ordinal" else "continuous", groups = groups, event = event,
       link = if (cox == "1") "hazard" else "logit", time = time)
}

.migrate_lg <- function(evidence, template) {
  row <- function(line, text, reason) data.frame(line = as.integer(line), text = text, reason = rep(reason, length(line)))
  inline <- .sas_inline_data(evidence$source)
  source <- inline$source
  code <- .sas_mask_comments(source$text)
  text <- sub("\\s+$", "", .sas_mask_literals(code))
  raw <- tolower(code)
  withheld <- seq_along(text) %in% inline$withheld$line
  comment <- nzchar(trimws(evidence$source$text)) & !nzchar(trimws(text)) & !withheld
  text[comment] <- "[comment]"
  begin <- match("# MIGRATE-BEGIN: lg-choices", trimws(template))
  end <- match("# MIGRATE-END: lg-choices", trimws(template))
  region <- template[seq.int(begin + 1L, end - 1L)]

  calls <- c(.sas_calls(source$text, "logit"), .sas_calls(source$text, "logitgr"))
  scan <- strsplit(tolower(.sas_mask_macro_quote(.sas_mask_strings(paste(code, collapse = "\n")))), "\n",
                   fixed = TRUE)[[1L]]
  length(scan) <- length(text)
  scan[is.na(scan)] <- ""
  line_start <- cumsum(c(1L, nchar(scan) + 1L))
  joined <- paste(scan, collapse = "\n")
  # Each call's own position, so two calls on one line are each checked. The
  # calls come back in source order for each macro, as the matches do.
  at <- function(pattern) {
    m <- gregexpr(pattern, joined, perl = TRUE)[[1L]]
    if (m[[1L]] == -1L) integer() else as.integer(m)
  }
  offset <- c(at("%logit\\s*\\("), at("%logitgr\\s*\\("))
  unread <- length(offset) != length(calls)
  if (unread) offset <- rep(1L, length(calls))
  calls <- calls[order(offset)]
  offset <- sort(offset)
  live <- !vapply(offset, function(at) .ac_conditional(joined, at), logical(1L))
  call_lines <- function(cls) unique(unlist(lapply(cls, function(cl) seq.int(cl$start, cl$end))))
  in_call <- seq_along(text) %in% call_lines(calls[live])
  dormant <- seq_along(text) %in% call_lines(calls[!live]) & !in_call
  # A call written with no parentheses takes no VAR=, so it does not read.
  bare <- grep("%logit(gr)?\\s*;", scan)

  # FILENAME <ref> '<path naming logit>' and the %INC that reads it.
  # The path must name the library's own file, in the library's directory on
  # the server: a study's copy of the macro, wherever it sits, may change a
  # default or the calculation, and other code may derive columns.
  file <- "['\"]/programs/apps/sas/macro[.]library/(logit|logit[.]cases|logitgr)([.]sas)?['\"]"
  filenames <- grep(paste0("^\\s*filename\\s+[a-z_][a-z0-9_]*\\s+", file), raw, value = TRUE)
  refs <- sub("^\\s*filename\\s+([a-z_][a-z0-9_]*).*$", "\\1", filenames)
  inc <- paste0("^%inc(lude)?\\s+(", file, if (length(refs)) paste0("|", refs, "\\b", collapse = ""), ")")
  include <- (grepl(paste0("^\\s*filename\\s+[a-z_][a-z0-9_]*\\s+", file), raw) |
                grepl(sub("^\\^", "^\\\\s*", inc), raw)) & !in_call
  for (l in which(include)) {
    statements <- trimws(strsplit(raw[[l]], ";", fixed = TRUE)[[1L]])
    statements <- statements[nzchar(statements)]
    known <- grepl(paste0("^filename\\s+[a-z_][a-z0-9_]*\\s+", file), statements) | grepl(inc, statements) |
      grepl("^options\\s+(no)?source2?$", statements)
    if (!all(known)) include[[l]] <- FALSE
  }

  listed <- nzchar(trimws(text)) & !withheld & !comment
  ignored <- rbind(
    row(which(comment), text[comment], "Comment."),
    row(which(include), text[include], "Brings in the %LOGIT or %LOGITGR macro; the template calibrates in R.")
  )
  other <- which(listed & !in_call & !dormant & !include)
  unresolved <- rbind(row(other, text[other], .lg_reasons[["other"]]),
                      row(which(dormant & listed), text[dormant & listed], .lg_reasons[["dormant"]]))
  result <- function(lines, translated, extra = NULL) {
    rows <- rbind(unresolved, extra)
    .sas_inline_result(list(regions = c("lg-choices" = paste(lines, collapse = "\n")), translated = translated,
                            unresolved = rows[order(rows$line), ], ignored = ignored[order(ignored$line), ]),
                       inline)
  }
  read <- which(in_call & listed)
  refuse <- function(reason) {
    result(region, row(integer(), character(), ""), rbind(
      row(read, text[read], "A %LOGIT or %LOGITGR call; not migrated, see below."),
      row(NA_integer_, "%LOGIT", paste0(reason, ", so the calibration choices keep the template's values and their ",
                                        "EDIT: markers."))
    ))
  }

  if (length(bare)) return(refuse("A %LOGIT or %LOGITGR call has no arguments, so it names no covariate"))
  if (!any(live)) {
    found <- if (length(calls)) "No %LOGIT or %LOGITGR call known to run was found" else "No %LOGIT or %LOGITGR call was found"
    return(refuse(found))
  }
  if (any(!live)) {
    return(refuse(paste("A %LOGIT or %LOGITGR call inside a %MACRO definition, a %DO block or after %THEN or %ELSE",
                        "may calibrate a covariate the converter cannot see")))
  }
  if (unread) return(refuse("A %LOGIT or %LOGITGR call could not be located in the source"))
  # The argument reader counts parentheses without regard to quotes.
  if (any(vapply(calls, function(cl) grepl("'[^']*[()][^']*'|\"[^\"]*[()][^\"]*\"", cl$text), logical(1L)))) {
    return(refuse("A %LOGIT or %LOGITGR argument holds a quoted parenthesis, which the converter cannot split safely"))
  }
  # Only code before the last call can change what the calls read.
  last <- max(offset)
  before <- substr(joined, 1L, last - 1L)
  macros <- substring(regmatches(before, gregexpr("%[a-z_][a-z0-9_]*", before))[[1L]], 2L)
  include_text <- paste(scan[include & line_start[seq_along(scan)] < last], collapse = "\n")
  includes <- regmatches(include_text, gregexpr("%inc(lude)?\\b", include_text))[[1L]]
  macros <- macros[!macros %in% .lg_macro_statements()]
  # A %LOGIT the job defines itself, or one found through its own autocall
  # path, is not the library's.
  if (grepl("%macro\\s+logit(gr)?\\b", joined) || grepl("\\bsasautos\\b", before)) {
    return(refuse("The job defines %LOGIT or %LOGITGR itself or sets its own macro search path"))
  }
  if (length(macros) > length(includes) || any(!macros %in% c("inc", "include"))) {
    return(refuse("The job calls another macro or %INCLUDEs code before calibrating, which may derive a column"))
  }
  settings <- lapply(calls, .lg_call)
  bad <- vapply(settings, is.character, logical(1L))
  if (any(bad)) return(refuse(paste("A %LOGIT or %LOGITGR call", settings[bad][[1L]])))
  shared <- unique(lapply(settings, `[`, c("event", "link", "time")))
  if (length(shared) > 1L) {
    return(refuse("The calls disagree on the event, the link (COX=) or the follow-up column (INTERVAL=)"))
  }
  rows <- unique(lapply(settings, `[`, c("name", "kind", "groups")))
  names_read <- vapply(rows, `[[`, "", "name")
  if (anyDuplicated(names_read)) {
    return(refuse("A covariate is calibrated twice, once as continuous and once as ordinal or with different groups"))
  }

  # A column the job derives before calibrating is not the study's column.
  st <- .bd_statements(code)
  st <- st[st$offset < last, , drop = FALSE]
  low <- tolower(st$text)
  n <- nrow(st)
  step <- integer(n)
  head <- character(n)
  current <- 0L
  for (i in seq_len(n)) {
    if (grepl("^(data|proc)\\b", low[[i]])) current <- i
    step[[i]] <- current
    head[[i]] <- if (current) low[[current]] else ""
    if (grepl("^(run|quit)$", low[[i]])) current <- 0L
  }
  writes <- unlist(lapply(seq_len(n), function(i) {
    # A PROC that writes a dataset (RANK, STANDARD, SQL, DATASETS) may replace a column.
    writer <- grepl("\\bout\\s*=", low[[i]]) || grepl("^proc\\s+(sql|datasets|fedsql|ds2|iml)\\b", head[[i]])
    if (grepl("^proc\\b", head[[i]]) && writer) {
      return("*")
    }
    if (!startsWith(head[[i]], "data") || grepl("^(data|run)\\b", low[[i]])) return(character())
    # A macro variable may name any column.
    if (grepl("\\brename\\s*=", low[[i]]) || grepl("&[a-z_]", low[[i]])) return("*")
    # %LOGITGR groups by formatted values, so a FORMAT changes the groups.
    if (grepl("^format\\b", low[[i]])) return(regmatches(low[[i]], gregexpr("\\b[a-z_][a-z0-9_]*\\b", low[[i]]))[[1L]][-1L])
    # A DATA step's first SET is its source; any other may bring any column.
    if (grepl("^set\\b", low[[i]]) && !any(grepl("^set\\b", low[step == step[[i]] & seq_len(n) < i]))) {
      return(character())
    }
    .bd_writes(low[[i]])
  }))
  columns <- c(names_read, settings[[1L]]$event, settings[[1L]]$time)
  if ("*" %in% writes || any(columns %in% writes)) {
    return(refuse("The job changes a covariate, the event or the follow-up column before calibrating"))
  }

  fill <- settings[[1L]]
  # The comments and line of one choice in the region.
  span <- function(lines, name) {
    at <- grep(paste0("^", name, " <- "), lines)
    first <- at
    while (first > 1L && startsWith(lines[[first - 1L]], "#")) first <- first - 1L
    c(first, at)
  }
  # A filled choice keeps the template's explanation, without its EDIT: marker.
  out <- region
  source_arg <- c(EVENT = "EVENT=", LINK = "COX=", TIME = "INTERVAL=")
  filled <- list(EVENT = fill$event, LINK = fill$link, TIME = if (fill$link == "hazard") fill$time)
  for (name in names(Filter(Negate(is.null), filled))) {
    at <- span(out, name)
    notes <- out[seq.int(at[[1L]], at[[2L]] - 1L)]
    notes[[1L]] <- sub("^# EDIT: (.)", "# \\U\\1", notes[[1L]], perl = TRUE)
    out <- c(out[seq_len(at[[1L]] - 1L)], notes, paste0("# Read from the SAS job's ", source_arg[[name]], "."),
             paste0(name, " <- ", encodeString(filled[[name]], quote = "\"")), out[-seq_len(at[[2L]])])
  }
  at <- span(out, "VARIABLES")
  close <- at[[2L]] + which(out[seq.int(at[[2L]], length(out))] == ")")[[1L]] - 1L
  quoted <- function(x) paste(ifelse(is.na(x), "NA", encodeString(as.character(x), quote = "\"")), collapse = ", ")
  groups <- vapply(rows, function(r) as.character(r$groups), "")
  table <- c(
    out[seq.int(at[[1L]], at[[2L]] - 1L)],
    "# The covariates, their kind and groups from the SAS job's %LOGIT and %LOGITGR calls.",
    if (any(is.na(groups))) c(
      "# %LOGITGR grouped by formatted values: if the SAS dataset carried a format",
      "# that merges levels, check that the R column's levels are the groups SAS drew."
    ),
    "VARIABLES <- data.frame(",
    paste0("  name   = c(", quoted(names_read), "),"),
    paste0("  kind   = c(", quoted(vapply(rows, `[[`, "", "kind")), "),"),
    paste0("  groups = c(", paste(ifelse(is.na(groups), "NA", paste0(groups, "L")), collapse = ", "), "),"),
    paste0("  chosen = c(", paste(rep("NA", length(rows)), collapse = ", "), ")"),
    ")"
  )
  out <- c(out[seq_len(at[[1L]] - 1L)], table, out[-seq_len(close)])
  tryCatch(parse(text = out), error = function(e) {
    stop("Generated lg region is not valid R: ", conditionMessage(e), call. = FALSE)
  })
  result(out, row(read, text[read], .lg_reasons[["call"]]))
}
