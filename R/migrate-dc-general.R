# Legacy dc.general jobs, the tp.dc.general.sas lineage, migrate into a
# dc-general job. The template's three PROCs carry the study's choices: the
# PROC FREQ TABLES list, the PROC UNIVARIATE VAR list and the PROC CORR VAR
# list, each grouped under /* banner */ comments. A PROC fills its section only
# when it ran, and only when its list reads exactly as SAS read it; anything
# else keeps the template's EDIT: marker. The design note in dev/specs, dated
# 2026-12-12, says which shapes are supported.
.migrate_dc_general <- function(evidence, template) {
  inline <- .sas_inline_data(evidence$source)
  evidence$source <- inline$source
  statements <- .gfup_statements(evidence$source)
  none <- data.frame(line = integer(), text = character(), reason = character())
  translated <- unresolved <- ignored <- none
  record <- function(line, text, reason) data.frame(line = line, text = text, reason = reason)
  code <- tolower(trimws(gsub("[[:space:]]+", " ", statements$code)))
  block <- statements$comment & !nzchar(code)
  # Which macro each statement sits in, and which macros the job calls
  # outside any macro. A call in a comment is not a call.
  stack <- character()
  within <- character(nrow(statements))
  for (i in seq_len(nrow(statements))) {
    if (statements$comment[[i]]) {
      within[[i]] <- if (length(stack)) stack[[length(stack)]] else ""
      next
    }
    if (grepl("^%macro ", code[[i]])) {
      stack <- c(stack, sub("^%macro ([a-z_][a-z0-9_]*).*$", "\\1", code[[i]]))
      within[[i]] <- stack[[length(stack)]]
    } else if (grepl("^%mend\\b", code[[i]])) {
      within[[i]] <- if (length(stack)) stack[[length(stack)]] else ""
      stack <- stack[-length(stack)]
    } else {
      within[[i]] <- if (length(stack)) stack[[length(stack)]] else ""
    }
  }
  top_calls <- code[!statements$comment & !nzchar(within) & grepl("^%[a-z_][a-z0-9_]*(\\(\\))?$", code)]
  called <- sub("^%([a-z_][a-z0-9_]*).*$", "\\1", top_calls)
  ran <- !nzchar(within) | within %in% called
  macro_statement <- grepl("^%(macro|mend)\\b", code)

  # Steps: a PROC or DATA statement and the statements after it, up to the
  # next step boundary. Global statements inside a step stay global.
  global <- "^(options|libname|filename|title[0-9]*|footnote[0-9]*|%let|%put|ods|goptions)\\b"
  step_of <- rep(NA_integer_, nrow(statements))
  steps <- list()
  current <- NA_integer_
  for (i in seq_len(nrow(statements))) {
    if (statements$comment[[i]]) next
    if (grepl("^(proc|data) ", code[[i]]) || code[[i]] == "data") {
      steps[[length(steps) + 1L]] <- list(kind = if (startsWith(code[[i]], "proc")) "proc" else "data",
                                          rows = i)
      current <- length(steps)
      step_of[[i]] <- current
    } else if (grepl("^(run|quit)$", code[[i]]) || macro_statement[[i]] || grepl("^%[a-z_]", code[[i]])) {
      current <- NA_integer_
    } else if (!is.na(current) && !grepl(global, code[[i]])) {
      steps[[current]]$rows <- c(steps[[current]]$rows, i)
      step_of[[i]] <- current
    }
  }

  # The DATA step that reads the library member the PROCs summarize.
  data_rows <- integer()
  member <- NA_character_
  target <- NA_character_
  sets <- list()
  data_target <- rep(NA_character_, nrow(statements))
  for (s in steps[vapply(steps, `[[`, character(1L), "kind") == "data"]) {
    if (!ran[[s$rows[[1L]]]]) next
    data_rows <- c(data_rows, s$rows)
    data_target[s$rows] <- sub("^data ([a-z_][a-z0-9_]*).*$", "\\1", code[[s$rows[[1L]]]])
    for (i in s$rows[-1L]) {
      if (grepl("^set [a-z_][a-z0-9_]*\\.[a-z_][a-z0-9_]*$", code[[i]])) {
        sets[[length(sets) + 1L]] <- list(row = i, member = sub("^set [a-z_][a-z0-9_]*\\.", "", code[[i]]),
                                          target = data_target[[i]])
      }
    }
  }
  plain_set <- integer()
  if (length(sets) == 1L && grepl("^data [a-z_][a-z0-9_]*$", code[[steps[[step_of[[sets[[1L]]$row]]]]$rows[[1L]]]])) {
    member <- sets[[1L]]$member
    target <- sets[[1L]]$target
    plain_set <- c(steps[[step_of[[sets[[1L]]$row]]]]$rows[[1L]], sets[[1L]]$row)
  }
  changed <- FALSE

  # The skeleton PROCs, by section.
  sections <- c(freq = "CATEGORICAL", univariate = "CONTINUOUS", corr = "CORR_VARS")
  found <- list(freq = list(), univariate = list(), corr = list())
  accounted <- integer()
  read_data <- character()
  for (s in steps[vapply(steps, `[[`, character(1L), "kind") == "proc"]) {
    head <- code[[s$rows[[1L]]]]
    proc <- sub("^proc ([a-z_][a-z0-9_]*).*$", "\\1", head)
    if (!proc %in% names(found)) next
    list_keyword <- if (proc == "freq") "tables?" else "var"
    lists <- s$rows[grepl(paste0("^", list_keyword, "\\b"), code[s$rows])]
    raw <- if (length(lists)) sub(paste0("(?is)^\\s*", list_keyword, "\\b"), "", statements$text[[lists[[1L]]]],
                                  perl = TRUE) else ""
    raw <- sub(";\\s*$", "", raw)
    skeleton <- proc == "corr" || (length(lists) && grepl("^\\s*/\\*", raw))
    if (!skeleton) next
    found[[proc]][[length(found[[proc]]) + 1L]] <- list(rows = s$rows, head = head, lists = lists, raw = raw,
                                                        ran = ran[[s$rows[[1L]]]])
    accounted <- c(accounted, s$rows)
  }
  regions <- character()
  values <- list()
  for (proc in names(found)) {
    field <- sections[[proc]]
    running <- Filter(function(x) x$ran, found[[proc]])
    for (x in Filter(function(x) !x$ran, found[[proc]])) {
      unresolved <- rbind(unresolved, record(statements$line[[x$rows[[1L]]]], x$head,
                                             paste0(field, ": defined in a macro the job never calls, so SAS ",
                                                    "printed nothing for it; the template's choice is kept.")))
    }
    if (!length(running)) next
    if (length(running) > 1L) {
      for (x in running) {
        unresolved <- rbind(unresolved, record(statements$line[[x$rows[[1L]]]], x$head,
                                               paste0(field, ": more than one PROC ", toupper(proc),
                                                      " ran; the template's choice is kept.")))
      }
      next
    }
    x <- running[[1L]]
    line <- statements$line[[x$rows[[1L]]]]
    problem <- .dc_general_proc_problem(proc, x, code)
    parsed <- if (is.null(problem)) .dc_general_groups(x$raw, headed = proc != "corr") else NULL
    if (is.null(problem) && is.character(parsed)) problem <- parsed
    if (!is.null(problem)) {
      unresolved <- rbind(unresolved, record(line, x$head, paste0(field, ": ", problem,
                                                                  " The template's choice is kept.")))
      next
    }
    for (i in x$rows[grepl("^id ", code[x$rows])]) {
      ignored <- rbind(ignored, record(statements$line[[i]], statements$text[[i]], paste(
        "ID_COL stays NULL: the report never shows a patient identifier. Set it to list the extreme values",
        "with their identifier on the console."
      )))
    }
    read_data <- c(read_data, .dc_general_data_option(x$head))
    values[[field]] <- list(groups = parsed$groups, line = line)
    if (length(parsed$repeated)) {
      translated <- rbind(translated, record(line, paste(parsed$repeated, collapse = ", "),
                                             paste0(field, ": named more than once; kept at the first place.")))
    }
    flat <- unique(unlist(parsed$groups, use.names = FALSE))
    translated <- rbind(translated, record(line, paste0(field, ": ", if (length(flat)) paste(flat, collapse = ", ")
                                                        else "(none)"),
                                           paste0("The PROC ", toupper(proc), " list as SAS read it",
                                                  if (proc != "corr") ", one group per banner, in order." else ".")))
  }

  # DATASET: the one SET member, read by every filled PROC.
  read_data <- unique(read_data)
  selection <- list(dataset = NA_character_, data = NULL,
                    reason = "Exactly one SET <libref>.<member> is required to select registered data.")
  if (!is.na(member)) {
    if (anyNA(read_data)) {
      selection$reason <- "A PROC names no DATA=, so SAS read the last data set made, not necessarily the SET's."
    } else if (length(read_data) && !all(read_data %in% target)) {
      selection$reason <- paste0("A PROC reads DATA=", paste(setdiff(read_data, target), collapse = ", "),
                                 ", not the data set the SET makes.")
    } else {
      selection <- .dc_tables_dataset(evidence$root, member)
    }
  }
  set_line <- if (length(plain_set)) statements$line[[plain_set[[2L]]]] else NA_integer_
  set_text <- if (length(plain_set)) statements$text[[plain_set[[2L]]]] else "No plain SET <libref>.<member>"
  if (is.na(selection$dataset)) {
    unresolved <- rbind(unresolved, record(set_line, set_text, selection$reason))
  } else {
    translated <- rbind(translated, record(set_line, set_text, selection$reason))
  }

  # Everything else.
  overall <- integer()
  for (s in steps[vapply(steps, `[[`, character(1L), "kind") == "proc"]) {
    head <- code[[s$rows[[1L]]]]
    if (length(s$rows) == 1L && (grepl("^proc contents( data ?= ?[a-z_][a-z0-9_]*)?$", head) ||
                                   grepl("^proc means( data ?= ?[a-z_][a-z0-9_]*)?( (n|nmiss|mean|std|min|max|sum))*$",
                                         head))) {
      overall <- c(overall, s$rows)
    }
  }
  for (i in seq_len(nrow(statements))) {
    row <- statements[i, ]
    if (block[[i]] || i %in% accounted) next
    if (row$comment || macro_statement[[i]] || !ran[[i]] || grepl(global, code[[i]]) ||
          grepl("^(run|quit)$", code[[i]]) || grepl("^%(freq|cdfs|corr)(\\(\\))?$", code[[i]])) {
      ignored <- rbind(ignored, record(row$line, row$text,
                                       if (!ran[[i]] && !row$comment) "Inside a macro the job never calls."
                                       else "Comment, global statement, macro wrapper or call."))
    } else if (i %in% overall) {
      translated <- rbind(translated, record(row$line, row$text,
                                             "Overall statistics: the job prints the contents and the means."))
    } else if (i %in% plain_set) {
      next
    } else if ((i %in% data_rows && (is.na(target) || identical(data_target[[i]], target))) ||
                 grepl("^(%inc|%vars)\\b", code[[i]])) {
      changed <- TRUE
      unresolved <- rbind(unresolved, record(row$line, row$text, paste(
        "The SAS job changed the data before the procedures; the R job reads the registered dataset",
        "as it stands, so this is not reproduced."
      )))
    } else {
      unresolved <- rbind(unresolved, record(row$line, row$text,
                                             "Not migrated: review, and port it by hand if the study still needs it."))
    }
  }

  # The job's regions. A section the SAS did not settle keeps the template's text.
  quote_r <- function(x) encodeString(x, quote = '"')
  vector_r <- function(x) if (length(x)) paste0("c(", paste(quote_r(x), collapse = ", "), ")") else "character(0)"
  d <- selection$data
  # A filled list the registered data cannot confirm keeps a marker: a column
  # made by %vars or a DATA step, or one the template cannot summarize.
  check <- function(field, vars) {
    lines <- character()
    rows <- none
    if (!length(vars)) return(list(lines = lines, rows = rows))
    if (is.null(d)) return(list(lines = "# EDIT: no registered dataset to check these columns against.", rows = rows))
    missing <- setdiff(vars, names(d))
    other <- character()
    if (field != "CATEGORICAL") {
      present <- setdiff(vars, missing)
      other <- present[!vapply(present, function(v) is.numeric(d[[v]]), logical(1L))]
    }
    if (length(missing)) {
      lines <- c(lines, paste0("# EDIT: not in the registered dataset (made by %vars or a DATA step?): ",
                               paste(missing, collapse = ", ")))
      rows <- rbind(rows, record(values[[field]]$line, paste(missing, collapse = ", "),
                                 paste0(field, ": not in the registered dataset ", selection$dataset, ".")))
    }
    if (length(other)) {
      lines <- c(lines, paste0("# EDIT: not numeric in the registered dataset: ", paste(other, collapse = ", ")))
      rows <- rbind(rows, record(values[[field]]$line, paste(other, collapse = ", "),
                                 paste0(field, ": not numeric in the registered dataset ", selection$dataset, ".")))
    }
    list(lines = lines, rows = rows)
  }
  grouped <- function(field, groups, what) {
    lines <- paste0("# ", what, ", from the SAS job, one group per /* banner */, in order.")
    if (!length(groups)) return(c(lines, paste0(field, " <- list()")))
    items <- vapply(names(groups), function(name) {
      key <- if (identical(make.names(name), name)) name else encodeString(name, quote = "`")
      paste0("  ", key, " = ", vector_r(groups[[name]]))
    }, character(1L))
    c(lines, paste0(field, " <- list("), paste0(items, c(rep(",", length(items) - 1L), "")), ")")
  }
  what <- c(CATEGORICAL = "Categorical variables, the PROC FREQ TABLES list",
            CONTINUOUS = "Continuous variables, the PROC UNIVARIATE VAR list")
  region <- c(CATEGORICAL = "dc-general-categorical", CONTINUOUS = "dc-general-continuous",
              CORR_VARS = "dc-general-corr")
  for (field in names(values)) {
    groups <- values[[field]]$groups
    vars <- unique(unlist(groups, use.names = FALSE))
    checked <- check(field, vars)
    unresolved <- rbind(unresolved, checked$rows)
    declared <- if (field == "CORR_VARS") {
      c("# Variables for the pairwise correlation sweep, the SAS PROC CORR VAR list.",
        paste0("CORR_VARS <- ", vector_r(vars)))
    } else {
      grouped(field, groups, what[[field]])
    }
    regions[[region[[field]]]] <- paste(c(declared, checked$lines), collapse = "\n")
  }
  data <- paste0("DATASET <- ", if (is.na(selection$dataset)) "NA_character_" else quote_r(selection$dataset))
  if (is.na(selection$dataset)) data <- c(data, "# EDIT: resolve the registered dataset for the SAS input.")
  if (changed) {
    data <- c(data, paste("# EDIT: the SAS job changed its data before the procedures (see the migration report);",
                          "subset with WHERE or ANALYSIS_SET if the study still needs it."))
  }
  # The data region comes first, so .sas_inline_result() adds its marker there.
  regions <- c("dc-general-data" = paste(data, collapse = "\n"), regions)
  .sas_inline_result(list(regions = regions, translated = translated, unresolved = unresolved, ignored = ignored),
                     inline)
}

# The DATA= a PROC statement names. Without one SAS reads the last data set
# made, which need not be the one the SET makes, so it is NA: unknown.
.dc_general_data_option <- function(head) {
  if (!grepl("\\bdata ?= ?[a-z_][a-z0-9_.]*", head)) return(NA_character_)
  sub("^.*\\bdata ?= ?([a-z_][a-z0-9_.]*).*$", "\\1", head)
}

# Why a skeleton PROC cannot fill its section, or NULL. Only the options and
# statements the template reproduces are accepted.
.dc_general_proc_problem <- function(proc, x, code) {
  head <- sub("\\bdata ?= ?[a-z_][a-z0-9_.]*", "", x$head)
  options <- strsplit(trimws(sub(paste0("^proc ", proc), "", head)), " ", fixed = TRUE)[[1L]]
  options <- options[nzchar(options)]
  allowed <- switch(proc, freq = character(), univariate = "freq", corr = c("nosimple", "rank"))
  if (length(setdiff(options, allowed))) {
    return(paste0("PROC ", toupper(proc), " option ", paste(setdiff(options, allowed), collapse = " "),
                  " has no equivalent in the template."))
  }
  others <- code[setdiff(x$rows[-1L], x$lists[1L])]
  keep <- if (proc == "univariate") "^id [a-z_][a-z0-9_]*$" else "^$"
  others <- others[!grepl(keep, others)]
  if (length(x$lists) != 1L) return(paste0("PROC ", toupper(proc), " needs exactly one variable list."))
  if (length(others)) {
    return(paste0("the PROC has a statement the template does not reproduce: ",
                  sub("^([a-z_%]+).*$", "\\1", others[[1L]]), "."))
  }
  NULL
}

# A PROC list read as SAS reads it: a list of groups, or the reason it cannot
# be. With `headed`, every name must follow a /* banner */.
.dc_general_groups <- function(raw, headed = TRUE) {
  masked <- paste(.sas_mask_comments(strsplit(raw, "\n", fixed = TRUE)[[1L]]), collapse = "\n")
  slash <- regexpr("/", masked, fixed = TRUE)[[1L]]
  if (slash > 0L) {
    options <- tolower(strsplit(trimws(substr(masked, slash + 1L, nchar(masked))), "[[:space:]]+")[[1L]])
    options <- options[nzchar(options)]
    bad <- setdiff(options, c("missprint", "nocum"))
    if (length(bad)) return(paste0("TABLES option ", paste(bad, collapse = " "), " has no equivalent in the template."))
    raw <- substr(raw, 1L, slash - 1L)
  }
  tokens <- regmatches(raw, gregexpr("(?s)/\\*.*?(?:\\*/|$)|[^[:space:]/]+|/", raw, perl = TRUE))[[1L]]
  groups <- list()
  current <- if (headed) NA_character_ else "all"
  seen <- character()
  repeated <- character()
  for (token in tokens) {
    if (startsWith(token, "/*")) {
      if (!endsWith(token, "*/") || nchar(token) < 4L) return("a /* banner */ is not closed.")
      if (!headed) next
      heading <- trimws(substr(token, 3L, nchar(token) - 2L))
      if (grepl("\n", heading, fixed = TRUE)) {
        return("a /* banner */ spans lines; SAS read everything inside it as comment.")
      }
      if (!nzchar(heading)) return("a /* banner */ is empty.")
      current <- heading
      next
    }
    name <- tolower(token)
    if (!grepl("^[a-z_][a-z0-9_]*$", name)) return(paste0("`", token, "` is not a plain variable name."))
    if (is.na(current)) return("a variable comes before the first /* banner */.")
    if (name %in% seen) {
      repeated <- c(repeated, name)
      next
    }
    seen <- c(seen, name)
    groups[[current]] <- c(groups[[current]], name)
  }
  list(groups = groups, repeated = unique(repeated))
}
