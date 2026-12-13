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
  # Which macro each statement sits in, where each definition ends, and which
  # macros run: called in open code after their definition, or from a macro
  # that runs. A call in a comment is not a call.
  stack <- character()
  within <- character(nrow(statements))
  defined <- integer()
  for (i in seq_len(nrow(statements))) {
    within[[i]] <- if (length(stack)) stack[[length(stack)]] else ""
    if (statements$comment[[i]]) next
    if (grepl("^%macro ", code[[i]])) {
      stack <- c(stack, sub("^%macro ([a-z_][a-z0-9_]*).*$", "\\1", code[[i]]))
      within[[i]] <- stack[[length(stack)]]
    } else if (grepl("^%mend\\b", code[[i]]) && length(stack)) {
      defined[[stack[[length(stack)]]]] <- i
      stack <- stack[-length(stack)]
    }
  }
  call_name <- sub("^%([a-z_][a-z0-9_]*).*$", "\\1", code)
  is_call <- !statements$comment & grepl("^%[a-z_][a-z0-9_]*( ?\\(.*\\))?$", code) & call_name %in% names(defined)
  called <- character()
  repeat {
    runs <- is_call & ((!nzchar(within) & seq_along(code) > defined[call_name]) | within %in% called)
    more <- setdiff(call_name[runs], called)
    if (!length(more)) break
    called <- c(called, more)
  }
  ran <- !nzchar(within) | within %in% called
  macro_statement <- grepl("^%(macro|mend)\\b", code)
  # %IF and %DO decide at run time which statements SAS sees, so a job that
  # runs them cannot be read from its source.
  macro_logic <- any(!statements$comment & ran & grepl("^%(if|do|goto)\\b", code))

  # Steps: a PROC or DATA statement and the statements after it, up to RUN,
  # QUIT, the next step or a macro definition. Global statements inside a step
  # stay global; a macro call inside one is part of the step.
  global <- "^(options|libname|filename|title[0-9]*|footnote[0-9]*|%let|%put|ods|goptions)\\b"
  step_of <- rep(NA_integer_, nrow(statements))
  steps <- list()
  current <- NA_integer_
  for (i in seq_len(nrow(statements))) {
    if (statements$comment[[i]] || grepl(global, code[[i]])) next
    if (grepl("^(proc|data) ", code[[i]]) || code[[i]] == "data") {
      steps[[length(steps) + 1L]] <- list(kind = if (startsWith(code[[i]], "proc")) "proc" else "data",
                                          rows = i)
      current <- length(steps)
      step_of[[i]] <- current
    } else if (grepl("^(run|quit)$", code[[i]]) || macro_statement[[i]]) {
      current <- NA_integer_
    } else if (!is.na(current)) {
      steps[[current]]$rows <- c(steps[[current]]$rows, i)
      step_of[[i]] <- current
    }
  }

  # The DATA step that reads the library member the PROCs summarize.
  data_rows <- integer()
  member <- NA_character_
  target <- NA_character_
  sets <- list()
  outputs <- vector("list", nrow(statements))
  for (s in steps[vapply(steps, `[[`, character(1L), "kind") == "data"]) {
    if (!ran[[s$rows[[1L]]]]) next
    data_rows <- c(data_rows, s$rows)
    outputs[s$rows] <- list(.dc_general_outputs(code[[s$rows[[1L]]]]))
    for (i in s$rows[-1L]) {
      if (grepl("^set [a-z_][a-z0-9_]*\\.[a-z_][a-z0-9_]*$", code[[i]])) {
        sets[[length(sets) + 1L]] <- list(row = i, libref = sub("^set ([a-z_][a-z0-9_]*)\\..*$", "\\1", code[[i]]),
                                          member = sub("^set [a-z_][a-z0-9_]*\\.", "", code[[i]]))
      }
    }
  }
  plain_set <- integer()
  libref_reason <- NULL
  if (length(sets) == 1L && grepl("^data [a-z_][a-z0-9_]*$", code[[steps[[step_of[[sets[[1L]]$row]]]]$rows[[1L]]]])) {
    plain_set <- c(steps[[step_of[[sets[[1L]]$row]]]]$rows[[1L]], sets[[1L]]$row)
    target <- outputs[[sets[[1L]]$row]]
    # LIBRARY is the template's libref for the study's datasets folder; any
    # other, or LIBRARY pointed elsewhere, cannot be matched to registered data.
    libnames <- code[ran & grepl("^libname library\\b", code)]
    paths <- ifelse(grepl("['\"]", libnames), sub("^[^'\"]*['\"]([^'\"]*)['\"].*$", "\\1", libnames),
                    sub("^libname library ", "", libnames))
    if (sets[[1L]]$libref != "library") {
      libref_reason <- "The SET reads a libref other than LIBRARY, so it cannot be matched to the study's registered data."
    } else if (!length(paths) || !all(vapply(paths, .dc_general_libname_ok, logical(1L), root = evidence$root,
                                             source = evidence$paths[["source"]]))) {
      libref_reason <- "No LIBNAME LIBRARY names the study's datasets folder, so the SET cannot be matched to registered data."
    } else {
      member <- sets[[1L]]$member
    }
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
    problem <- if (macro_logic) {
      "the job runs %IF or %DO macro logic, so which statements SAS ran cannot be read from its source."
    } else {
      .dc_general_proc_problem(proc, x, code)
    }
    parsed <- if (is.null(problem)) .dc_general_groups(x$raw, proc) else NULL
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
  if (!is.null(libref_reason)) {
    selection$reason <- libref_reason
  } else if (macro_logic) {
    selection$reason <- "The job runs %IF or %DO macro logic, so which data step ran cannot be read from its source."
  } else if (!is.na(member)) {
    if (anyNA(read_data)) {
      selection$reason <- "A PROC names no DATA=, so SAS read the last data set made, not necessarily the SET's."
    } else if (length(read_data) && !all(read_data %in% target)) {
      selection$reason <- "A PROC reads another DATA= than the data set the SET makes."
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

  # Everything else. The overall statistics count only when they read the
  # cohort by name; a PROC that writes the cohort in place changes the data.
  overall <- integer()
  modifies <- integer()
  for (s in steps[vapply(steps, `[[`, character(1L), "kind") == "proc"]) {
    head <- code[[s$rows[[1L]]]]
    if (!ran[[s$rows[[1L]]]] || any(s$rows %in% accounted)) next
    if (.dc_general_writes(code[s$rows], target)) modifies <- c(modifies, s$rows)
    plain <- grepl("^proc contents( data ?= ?[a-z_][a-z0-9_]*)?$", head) ||
      grepl("^proc means( data ?= ?[a-z_][a-z0-9_]*)?( (n|nmiss|mean|std|min|max|sum))*$", head)
    if (length(s$rows) == 1L && plain && !is.na(target) && identical(.dc_general_data_option(head), target)) {
      overall <- c(overall, s$rows)
    }
  }
  for (i in seq_len(nrow(statements))) {
    row <- statements[i, ]
    if (block[[i]] || i %in% accounted) next
    limits <- gsub("\\bobs ?= ?max\\b|\\bfirstobs ?= ?1\\b", "", code[[i]])
    if (ran[[i]] && grepl("^options\\b.*\\b(obs|firstobs) ?=", limits)) {
      changed <- TRUE
      unresolved <- rbind(unresolved, record(row$line, row$text, paste(
        "OBS= or FIRSTOBS= limits the rows SAS read; the R job reads the registered dataset whole,",
        "so this is not reproduced."
      )))
    } else if (row$comment || macro_statement[[i]] || !ran[[i]] || grepl(global, code[[i]]) ||
                 grepl("^(run|quit)$", code[[i]]) || is_call[[i]]) {
      ignored <- rbind(ignored, record(row$line, row$text,
                                       if (!ran[[i]] && !row$comment) "Inside a macro the job never calls."
                                       else "Comment, global statement, macro wrapper or call."))
    } else if (i %in% overall) {
      translated <- rbind(translated, record(row$line, row$text,
                                             "Overall statistics: the job prints the contents and the means."))
    } else if (i %in% plain_set) {
      next
    } else if ((i %in% data_rows && (is.na(target) || anyNA(outputs[[i]]) || target %in% outputs[[i]])) ||
                 i %in% modifies || grepl("^(%inc(lude)?|%vars)\\b", code[[i]])) {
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
  # made by %vars or a DATA step, one the template cannot summarize or will not
  # show, or a banner that reads as a variable commented out.
  check <- function(field, vars, headings = character()) {
    lines <- character()
    rows <- none
    like_name <- headings[grepl("^[a-z_][a-z0-9_]*$", headings) | (!is.null(d) & tolower(headings) %in% tolower(names(d)))]
    if (length(like_name)) {
      lines <- c(lines, paste0("# EDIT: a banner reads as a variable commented out; check the SAS: ",
                               paste(like_name, collapse = ", ")))
      rows <- rbind(rows, record(values[[field]]$line, paste(like_name, collapse = ", "),
                                 paste0(field, ": a banner reads as a variable commented out, not a heading.")))
    }
    if (!length(vars)) return(list(lines = lines, rows = rows))
    if (is.null(d)) {
      return(list(lines = c(lines, "# EDIT: no registered dataset to check these columns against."), rows = rows))
    }
    missing <- setdiff(vars, names(d))
    blocked <- vars[tolower(vars) %in% tolower(.no_values(d, character()))]
    if (length(blocked)) {
      lines <- c(lines, paste0("# EDIT: identifies patients, so the report cannot show it: ", paste(blocked, collapse = ", ")))
      rows <- rbind(rows, record(values[[field]]$line, paste(blocked, collapse = ", "),
                                 paste0(field, ": a column that identifies patients; the template stops on it.")))
    }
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
    checked <- check(field, vars, if (field == "CORR_VARS") character() else names(groups))
    unresolved <- rbind(unresolved, checked$rows)
    declared <- if (field == "CORR_VARS") {
      c("# Variables for the pairwise correlation sweep, the SAS PROC CORR VAR list.",
        paste0("CORR_VARS <- ", vector_r(vars)))
    } else {
      grouped(field, groups, what[[field]])
    }
    regions[[region[[field]]]] <- paste(c(declared, checked$lines), collapse = "\n")
  }
  # The template's CORR_VARS defaults to every continuous variable. When SAS
  # ran no PROC CORR, that default would draw a sweep SAS never printed.
  if (length(values) && !"CORR_VARS" %in% names(values) && !any(vapply(found$corr, `[[`, logical(1L), "ran"))) {
    regions[["dc-general-corr"]] <- paste(c(
      "# EDIT: SAS ran no PROC CORR, so the job draws no correlation sweep. Name the variables to add one.",
      "CORR_VARS <- character()"
    ), collapse = "\n")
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

# Whether a LIBNAME LIBRARY path is the study's datasets folder. A relative
# path is resolved from the job's folder and must reach <root>/datasets. An
# absolute path names the server, which the study root here cannot be mapped
# onto, so it must end in <study folder>/datasets.
.dc_general_libname_ok <- function(path, root, source) {
  path <- sub("/+$", "", gsub("\\\\", "/", trimws(path)))
  if (!nzchar(path)) return(FALSE)
  if (startsWith(path, "/") || grepl("^[a-z]:", path)) {
    return(endsWith(path, paste0("/", tolower(basename(root)), "/datasets")))
  }
  parts <- c(strsplit(dirname(source), "/", fixed = TRUE)[[1L]], strsplit(path, "/", fixed = TRUE)[[1L]])
  out <- character()
  for (part in parts[nzchar(parts) & parts != "."]) {
    if (part != "..") {
      out <- c(out, part)
    } else if (length(out)) {
      out <- out[-length(out)]
    } else {
      return(FALSE)
    }
  }
  identical(out, "datasets")
}

# The data sets a DATA statement writes, with WORK. dropped, or NA when an
# option or an unusual name leaves them unknown. `data;` and `data _null_;`
# write nothing the job reads by name.
.dc_general_outputs <- function(head) {
  names <- strsplit(trimws(sub("^data\\b", "", head)), " ", fixed = TRUE)[[1L]]
  names <- sub("^work\\.", "", names[nzchar(names)])
  if (!all(grepl("^[a-z_][a-z0-9_]*(\\.[a-z_][a-z0-9_]*)?$", names))) return(NA_character_)
  setdiff(names, "_null_")
}

# Whether a PROC step writes the cohort: an OUT=, BASE= or similar option
# naming it, PROC SORT with no OUT= (it replaces its DATA=), or PROC SQL,
# DATASETS or APPEND naming it at all.
.dc_general_writes <- function(code, target) {
  if (is.na(target)) return(FALSE)
  text <- paste(code, collapse = " ")
  proc <- sub("^proc ([a-z_][a-z0-9_]*).*$", "\\1", code[[1L]])
  data <- .dc_general_data_option(code[[1L]])
  grepl(paste0("\\b(out[a-z]*|base) ?= ?(work\\.)?", target, "\\b"), text) ||
    (proc == "sort" && !grepl("\\bout ?=", text) && (is.na(data) || data %in% c(target, paste0("work.", target)))) ||
    (proc %in% c("sql", "datasets", "append") && grepl(paste0("\\b", target, "\\b"), text))
}

# Why a skeleton PROC cannot fill its section, or NULL. Only the options and
# statements the template reproduces are accepted. The reasons are fixed text:
# the migration report masks the source excerpt, not the reason.
.dc_general_proc_problem <- function(proc, x, code) {
  head <- sub("\\bdata ?= ?[a-z_][a-z0-9_.]*", "", x$head)
  options <- strsplit(trimws(sub(paste0("^proc ", proc), "", head)), " ", fixed = TRUE)[[1L]]
  options <- options[nzchar(options)]
  allowed <- switch(proc, freq = character(), univariate = "freq", corr = c("nosimple", "rank"))
  if (length(setdiff(options, allowed))) {
    return(paste0("PROC ", toupper(proc), " has an option the template does not reproduce."))
  }
  others <- code[setdiff(x$rows[-1L], x$lists[1L])]
  keep <- if (proc == "univariate") "^id [a-z_][a-z0-9_]*$" else "^$"
  others <- others[!grepl(keep, others)]
  if (length(x$lists) != 1L) return(paste0("PROC ", toupper(proc), " needs exactly one variable list."))
  if (length(others)) return("the PROC has a statement the template does not reproduce.")
  NULL
}

# A PROC list read as SAS reads it: a list of groups, or the reason it cannot
# be. FREQ and UNIVARIATE lists need a /* banner */ before every name; CORR's
# banners are only comments. Only a FREQ TABLES list takes options after `/`.
.dc_general_groups <- function(raw, proc) {
  headed <- proc != "corr"
  masked <- paste(.sas_mask_comments(strsplit(raw, "\n", fixed = TRUE)[[1L]]), collapse = "\n")
  slash <- regexpr("/", masked, fixed = TRUE)[[1L]]
  if (slash > 0L) {
    if (proc != "freq") return("a VAR list takes no options after `/`.")
    options <- tolower(strsplit(trimws(substr(masked, slash + 1L, nchar(masked))), "[[:space:]]+")[[1L]])
    options <- options[nzchar(options)]
    if (length(setdiff(options, c("missprint", "nocum")))) return("a TABLES option has no equivalent in the template.")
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
      if (grepl("\n", token, fixed = TRUE)) return("a /* banner */ spans lines; SAS read everything inside it as comment.")
      if (!headed) next
      # A boxed banner, /**** Demography ****/, is read for its words.
      heading <- trimws(gsub("^[*[:space:]]+|[*[:space:]]+$", "", substr(token, 3L, nchar(token) - 2L)))
      if (!grepl("[[:alnum:]]", heading)) return("a /* banner */ has no words to head a group.")
      current <- heading
      next
    }
    name <- tolower(token)
    if (!grepl("^[a-z_][a-z0-9_]*$", name) || name %in% c("_all_", "_numeric_", "_character_")) {
      return("a list term is not a plain variable name.")
    }
    if (is.na(current)) return("a variable comes before the first /* banner */.")
    if (name %in% seen) {
      repeated <- c(repeated, name)
      next
    }
    seen <- c(seen, name)
    groups[[current]] <- c(groups[[current]], name)
  }
  # The template labels each group's output from its heading's letters and
  # digits alone; two headings that share a label stop the render.
  labels <- gsub("(^-+|-+$)", "", gsub("[^a-z0-9]+", "-", tolower(names(groups))))
  if (anyDuplicated(labels)) return("two /* banners */ give their groups the same output label.")
  list(groups = groups, repeated = unique(repeated))
}
