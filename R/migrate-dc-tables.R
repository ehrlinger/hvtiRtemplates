.migrate_dc_tables <- function(evidence, template) {
  inline <- .sas_inline_data(evidence$source)
  evidence$source <- inline$source
  calls <- .sas_calls(evidence$source$text, "desc_tab")
  if (!length(calls)) stop("dc-tables migration requires a %desc_tab call.", call. = FALSE)
  args <- lapply(calls, function(call) .sas_arguments(call$text))
  scalar <- function(name) {
    vapply(args, function(x) {
      if (is.null(x[[name]])) "" else tolower(trimws(x[[name]]))
    }, character(1L))
  }
  inputs <- unique(scalar("input"))
  # tp.dc.tables.ods.sas writes each table twice, overall (by= blank) and by
  # group. One R table holds both: BY names the group and its Overall column
  # is the overall call. Only two different groups cannot be one table.
  by_calls <- scalar("by")
  overall_calls <- !nzchar(by_calls)
  by <- unique(by_calls[!overall_calls])
  if (length(inputs) != 1L || length(by) > 1L) {
    stop("All %desc_tab calls must use the same input and one group (by=, or by= blank for the overall ",
         "table); separate conflicting jobs.", call. = FALSE)
  }
  if (!length(by)) by <- ""
  if (nzchar(by) && !grepl("^[a-z_][a-z0-9_]*$", by)) {
    stop("dc-tables requires one plain BY variable.", call. = FALSE)
  }
  types <- scalar("vartype")
  if (any(!types %in% c("category", "continuous"))) {
    stop("Unsupported %desc_tab vartype; expected category or continuous.", call. = FALSE)
  }
  groups <- list()
  buckets <- list(continuous = character(), category = character())
  translated <- data.frame(line = integer(), text = character(), reason = character())
  unresolved <- translated
  record <- function(line, text, reason) data.frame(line = line, text = text, reason = reason)
  like_names <- 0L
  first <- list()
  for (i in seq_along(calls)) {
    parsed <- .dc_tables_groups(args[[i]]$varlist)
    if (attr(parsed, "like_names") > 0L) {
      like_names <- like_names + attr(parsed, "like_names")
      unresolved <- rbind(unresolved, record(calls[[i]]$start, paste0("[heading] x", attr(parsed, "like_names"),
                                                                      ": reads as variables"),
                                             "A heading written as lower-case names reads as variables commented out."))
    }
    if (attr(parsed, "dropped") > 0L) {
      translated <- rbind(translated, record(
        calls[[i]]$start, paste0("[heading] x", attr(parsed, "dropped"), ": no variables"),
        paste("A /* heading */ with no variable after it, such as a section over subsections or a list commented out.",
              "SAS removes comments from a macro argument, so %desc_tab printed nothing for it; it is left out of GROUPS.")
      ))
    }
    # A variable %desc_tab printed twice, under another heading or as the other vartype, was the author
    # showing it two ways, such as NYHA class as a mean and as counts. Its first appearance is a plain row;
    # a later one becomes a view, "<column>:<vartype>", which dc-tables summarizes from a copy. The same
    # heading repeated by the overall and by-group calls is one table, so it adds nothing.
    fresh <- character()
    for (group in names(parsed)) {
      for (variable in parsed[[group]]) {
        token <- variable
        if (variable %in% names(first)) {
          at <- first[[variable]]
          if (identical(at, paste(group, types[[i]]))) next
          token <- paste0(variable, ":", types[[i]])
          if (token %in% groups[[group]]) next
          if (token %in% unlist(groups, use.names = FALSE)) {
            unresolved <- rbind(unresolved, record(calls[[i]]$start, paste0(variable, " (third view)"),
                                                   paste("Shown a third time; dc-tables shows a column at most once per",
                                                         "vartype, so this row is left out of GROUPS.")))
            next
          }
          translated <- rbind(translated, record(calls[[i]]$start, paste0(token, " (view)"),
                                                 "Shown again in the SAS; a second row of the same column in GROUPS."))
        } else {
          first[[variable]] <- paste(group, types[[i]])
          fresh <- c(fresh, variable)
        }
        groups[[group]] <- unique(c(groups[[group]], token))
      }
    }
    variables <- tolower(strsplit(trimws(.sas_mask_comments(args[[i]]$varlist)), "[[:space:]]+")[[1L]])
    # A bucket lists each column's first row once, in source row order.
    buckets[[types[[i]]]] <- c(buckets[[types[[i]]]], unique(variables[variables %in% fresh]))
    translated <- rbind(translated, record(
      calls[[i]]$start, paste0(types[[i]], ": ", paste(variables, collapse = ", ")),
      "Declared vartype and source row order."
    ))
    # A heading is a SAS comment body. It becomes a GROUPS key in the job, but
    # reports carry no source-comment text, so the report row names a placeholder.
    for (group in names(parsed)) {
      translated <- rbind(translated, record(calls[[i]]$start,
                                             paste0("[heading]: ", paste(parsed[[group]], collapse = ", ")),
                                             "Source comment heading and grouped rows."))
    }
    # A blank argument takes the macro's default, as SAS passes it.
    exposure <- trimws(args[[i]]$exposure %||% "")
    if (nzchar(exposure) && exposure != "1") {
      unresolved <- rbind(unresolved, record(calls[[i]]$start, paste0("exposure=", exposure),
                                             paste("%desc_tab treated the group as an outcome and printed incidence",
                                                   "by row; dc-tables does not reproduce it.")))
    }
    presentation <- setdiff(names(args[[i]]), c("input", "by", "varlist", "vartype", "perctile", "exposure"))
    for (name in presentation) {
      unresolved <- rbind(unresolved, record(calls[[i]]$start, paste0(name, "=", args[[i]][[name]]),
                                             "SAS presentation or unsupported option: review; no equivalent assumed."))
    }
  }
  # An overall call may summarize the group variable itself. In the R table it
  # is BY, so its levels are the columns and their counts the column headers;
  # it cannot also be a row.
  view_source <- function(x) sub(":.*$", "", x)
  if (nzchar(by) && by %in% view_source(unlist(groups, use.names = FALSE))) {
    groups <- lapply(groups, function(g) g[view_source(g) != by])
    groups <- groups[lengths(groups) > 0L]
    buckets <- lapply(buckets, setdiff, y = by)
    translated <- rbind(translated, record(
      calls[[which(overall_calls)[[1L]]]]$start, paste0(by, " (row)"),
      paste0(by, " is BY: its levels are the columns and their counts the column headers, so it is not also a row.")
    ))
  }
  selection <- .dc_tables_dataset(evidence$root, inputs)
  selected <- record(calls[[1L]]$start, paste0("input=", inputs), selection$reason)
  if (is.na(selection$dataset)) {
    unresolved <- rbind(unresolved, selected)
  } else {
    translated <- rbind(translated, selected)
  }
  translated <- rbind(translated, record(calls[[1L]]$start, paste0("by=", by),
                                         "BY selects a column, not a comparison test or a subset of levels."))
  d <- selection$data
  # The Overall column is the overall calls only when every patient has a
  # group: hv_tbl_summary() leaves out rows whose BY is missing, and SAS's
  # by= blank call counted them.
  if (nzchar(by) && any(overall_calls)) {
    overall_line <- calls[[which(overall_calls)[[1L]]]]$start
    no_group <- if (!is.null(d) && by %in% names(d)) sum(is.na(d[[by]])) else NA_integer_
    if (identical(no_group, 0L)) {
      translated <- rbind(translated, record(
        overall_line, "by= (blank)",
        "The overall calls are the table's Overall column, beside the BY groups; one table replaces both RTFs."
      ))
    } else if (is.na(no_group)) {
      unresolved <- rbind(unresolved, record(
        overall_line, "by= (blank)",
        paste("The registered data cannot show whether every patient has a", by, "value; the R table's",
              "Overall column leaves out patients without one, which SAS's overall calls counted.")
      ))
    } else {
      unresolved <- rbind(unresolved, record(
        overall_line, "by= (blank)",
        paste(no_group, "patients have no", by, "value. SAS's overall calls counted them; the R table's",
              "Overall column leaves them out, so it is not the SAS overall table.")
      ))
    }
  }
  binary <- categorical <- character()
  unknown <- character()
  # The buckets hold each column's first row; a category view of a continuous column is classified too.
  rows <- unlist(groups, use.names = FALSE)
  category_views <- view_source(rows[endsWith(rows, ":category")])
  continuous_any <- unique(c(buckets$continuous, view_source(rows[endsWith(rows, ":continuous")])))
  classify <- unique(c(buckets$category, category_views))
  for (variable in classify) {
    values <- if (!is.null(d) && variable %in% names(d)) unique(stats::na.omit(d[[variable]])) else NULL
    if (is.numeric(values) && setequal(values, c(0, 1))) {
      binary <- c(binary, variable)
    } else if (length(values) >= 2L) {
      categorical <- c(categorical, variable)
    } else {
      unknown <- c(unknown, variable)
    }
  }
  # A view of a category variable takes the variable's classification: a 0/1 column is counted as binary.
  # A view whose column the data cannot classify is shown by level, and the classification row above
  # already asks for review.
  binary_views <- intersect(binary, setdiff(category_views, buckets$category))
  binary <- setdiff(binary, binary_views)
  categorical <- setdiff(categorical, setdiff(category_views, buckets$category))
  groups <- lapply(groups, function(g) {
    at <- endsWith(g, ":category")
    g[at] <- paste0(view_source(g[at]), ifelse(view_source(g[at]) %in% c(binary, binary_views), ":binary", ":categorical"))
    g
  })
  # A view is written "<column>:<bucket>", and the template reads a row that exactly names a column as that
  # column. A registered dataset that carries such a name as a real column would take the view's row, so the
  # view is left out of GROUPS and reported rather than written as a row that means another variable.
  if (!is.null(d)) {
    clash <- intersect(grep(":", unlist(groups, use.names = FALSE), fixed = TRUE, value = TRUE), names(d))
    if (length(clash)) {
      groups <- Filter(length, lapply(groups, function(g) setdiff(g, clash)))
      unresolved <- rbind(unresolved, record(calls[[1L]]$start, paste(clash, collapse = ", "), paste(
        "The registered data has a column with this view's name, so the view cannot be written in GROUPS and is",
        "left out. Rename that column, or add the view by hand."
      )))
    }
  }
  if (length(binary) || length(categorical)) {
    translated <- rbind(translated, record(
      calls[[1L]]$start,
      paste0("BINARY: ", paste(binary, collapse = ", "), "; CATEGORICAL: ", paste(categorical, collapse = ", ")),
      paste("Classification from registered dataset", selection$dataset,
            "(binary requires observed numeric 0 and 1; categorical requires at least two other observed levels).")
    ))
  }
  if (length(unknown) || is.null(d)) {
    unresolved <- rbind(unresolved, record(calls[[1L]]$start,
                                           paste("classification:", paste(unknown, collapse = ", ")),
                                           paste("Registered data cannot prove the binary/categorical split.", selection$reason)))
  }
  missing <- setdiff(c(continuous_any, if (nzchar(by)) by), if (is.null(d)) character() else names(d))
  if (length(missing)) {
    unresolved <- rbind(unresolved, record(calls[[1L]]$start, paste(missing, collapse = ", "),
                                           "Column presence cannot be verified in the selected registered data."))
  }
  titles <- .dc_tables_titles(evidence$source)
  for (i in seq_len(nrow(titles))) {
    unresolved <- rbind(unresolved, record(titles$line[[i]], titles$text[[i]],
                                           "Review title against MANUSCRIPT_CAPTION, the Word table's caption."))
  }
  for (path in evidence$reference) {
    if (grepl("[.]rtf$", path, ignore.case = TRUE)) {
      text <- readLines(file.path(evidence$root, path), warn = FALSE)
      if (length(text)) {
        unresolved <- rbind(unresolved, record(
          seq_along(text), rep(path, length(text)),
          "RTF content withheld; review the referenced source line locally."
        ))
      } else {
        unresolved <- rbind(unresolved, record(NA_integer_, path, "Empty RTF reference: supply readable output for comparison."))
      }
    } else {
      unresolved <- rbind(unresolved, record(NA_integer_, path, "Output reference requires manual comparison."))
    }
  }
  # What %desc_tab printed: a p-value whenever by= named a group, and both the
  # mean +/- SD and three percentiles (perctile=, 15 50 85 by default) for each
  # continuous variable.
  compare <- if (nzchar(by)) "pvalue" else "none"
  continuous_stat <- if (length(continuous_any)) "both" else "median"
  percentiles <- c(15, 85)
  if (length(continuous_any)) {
    continuous_calls <- which(types == "continuous")
    given <- unique(vapply(args[continuous_calls], function(x) {
      given <- trimws(x$perctile %||% "")
      if (!nzchar(given)) given <- "15 50 85"
      paste(strsplit(given, "[[:space:]]+")[[1L]], collapse = " ")
    }, character(1L)))
    triple <- suppressWarnings(as.numeric(strsplit(given[[1L]], " ", fixed = TRUE)[[1L]]))
    if (length(given) == 1L && length(triple) == 3L && !anyNA(triple) && triple[[2L]] == 50 &&
          triple[[1L]] < 50 && triple[[3L]] > 50 && all(triple == round(triple))) {
      percentiles <- triple[c(1L, 3L)]
      translated <- rbind(translated, record(calls[[continuous_calls[[1L]]]]$start, paste0("perctile=", given),
                                             "Low and high percentiles; the middle one is the median."))
    } else {
      unresolved <- rbind(unresolved, record(calls[[continuous_calls[[1L]]]]$start,
                                             paste0("perctile=", paste(given, collapse = " | ")),
                                             "Not one low/median/high triple across the calls; PERCENTILES keeps 15, 85."))
    }
    unresolved <- rbind(unresolved, record(
      NA_integer_, "PCTLDEF=4",
      paste("%desc_tab computed percentiles with PROC STDIZE PCTLDEF=4; the R table uses SAS's default",
            "definition (PCTLDEF=5), so the low and high percentiles can differ in small groups. The median agrees.")
    ))
  }
  if (nzchar(by) && length(continuous_any)) {
    unresolved <- rbind(unresolved, record(
      NA_integer_, "continuous test",
      paste("%desc_tab reported the Kruskal-Wallis chi-square p-value for any number of groups; for two",
            "groups the R table uses the Wilcoxon rank-sum test, exact in small groups, so p-values differ",
            "(for groups 1-5 and 6-10: 0.0090 in SAS, 0.0079 in R).")
    ))
  }
  if (nzchar(by) && length(buckets$category)) {
    unresolved <- rbind(unresolved, record(
      NA_integer_, "categorical test",
      paste("%desc_tab always used chi-square; the R table uses Fisher's exact test when any expected cell",
            "count is under 5, so p-values for sparse categorical rows differ.")
    ))
  }
  translated <- rbind(translated, record(calls[[1L]]$start,
                                         paste0("COMPARE: ", compare, "; CONTINUOUS_STAT: ", continuous_stat),
                                         "What %desc_tab printed: a p-value when by= named a group; mean +/- SD and percentiles."))
  # The Word table's layout. The compare layout draws one statistic per group,
  # so %desc_tab's mean +/- SD beside its percentiles needs the describe layout.
  layout <- if (identical(continuous_stat, "both")) "describe" else "compare"
  layout_reason <- if (identical(layout, "describe")) {
    "CONTINUOUS_STAT is both, which only the describe layout draws in the Word table."
  } else {
    paste0("One statistic per variable: the compare layout, ",
           if (nzchar(by)) "one n column beside the groups." else "one n column for the whole cohort, as there is no by= group.")
  }
  translated <- rbind(translated, record(calls[[1L]]$start, paste0("MANUSCRIPT_LAYOUT: ", layout), layout_reason))
  unresolved <- rbind(unresolved, record(NA_integer_, "abbreviations, Word filename",
                                         "Template defaults require review; SAS options do not prove these choices."))
  statements <- .gfup_statements(evidence$source)
  # Only presentation statements and complete calls are accounted for above.
  # Without DATA-step lineage, even a matching input name cannot prove that
  # the registered rows and measurements are the ones supplied to the macro.
  exterior <- statements[!statements$comment & !grepl(
    "^(%desc_tab[[:space:]]*\\(|title[0-9]*\\b|footnote[0-9]*\\b|options\\b|ods\\b|run$|quit$)",
    statements$code, ignore.case = TRUE, perl = TRUE
  ), ]
  if (nrow(exterior)) {
    unresolved <- rbind(unresolved, record(
      exterior$line, exterior$text,
      "Unsupported source logic; verify cohort and measurements in the registered data build."
    ))
    translated$reason <- paste("Candidate only; source logic prevents deterministic mapping.", translated$reason)
    # Nothing is mapped, so the layout falls back to compare; its reason says so
    # rather than naming a statistic that is no longer chosen.
    at <- startsWith(translated$text, "MANUSCRIPT_LAYOUT: ")
    translated$text[at] <- "MANUSCRIPT_LAYOUT: compare"
    translated$reason[at] <- paste("Candidate only; source logic prevents deterministic mapping.",
                                   "With nothing mapped there is no group, so the layout is the compare layout,",
                                   "one n column for the whole cohort.")
    unresolved <- rbind(unresolved, translated)
    translated <- translated[FALSE, ]
    selection$dataset <- NA_character_
    # Nothing is mapped, so no row is declared: NULL buckets let the template classify every row from the
    # data. Empty vectors would declare no row at all, and the template refuses a GROUPS row no bucket holds.
    buckets$continuous <- binary <- categorical <- NULL
    by <- ""
    compare <- "none"
    continuous_stat <- "median"
    percentiles <- c(15, 85)
    layout <- "compare"
  }
  quote_r <- function(x) encodeString(x, quote = '"')
  vector_r <- function(x) if (length(x)) paste0("c(", paste(quote_r(x), collapse = ", "), ")") else "character(0)"
  bucket_r <- function(x) if (is.null(x)) "NULL" else vector_r(x)
  group_lines <- vapply(names(groups), function(name) {
    key <- if (identical(make.names(name), name)) name else encodeString(name, quote = "`")
    paste0("  ", key, " = ", vector_r(groups[[name]]))
  }, character(1L))
  group_lines <- paste0(group_lines, c(rep(",", length(group_lines) - 1L), ""))
  # The data region holds DATASET alone: ANALYSIS_SET, WHERE, ID and KEY keep
  # the template's defaults, which read the whole dataset as the SAS job did.
  data_lines <- paste0("DATASET <- ", if (is.na(selection$dataset)) "NA_character_" else quote_r(selection$dataset))
  if (is.na(selection$dataset)) data_lines <- c(data_lines, "# EDIT: resolve the registered dataset for the SAS input.")
  config <- c(
    paste0("BY <- ", if (nzchar(by)) quote_r(by) else "NULL"),
    "GROUPS <- list(", group_lines, ")",
    paste0("CONTINUOUS <- ", bucket_r(buckets$continuous)),
    paste0("BINARY <- ", bucket_r(binary)), paste0("CATEGORICAL <- ", bucket_r(categorical)),
    paste0("COMPARE <- ", quote_r(compare), ' # "none", "pvalue", "smd" or "both"'),
    paste0("CONTINUOUS_STAT <- ", quote_r(continuous_stat),
           ' # "median", "mean" or "both" ("both" needs MANUSCRIPT_LAYOUT "describe")'),
    paste0("PERCENTILES <- c(", paste(percentiles, collapse = ", "), ")"),
    "ABBREVIATIONS <- character(0)", 'WORD_FILE <- "dc-tables.docx"',
    paste0("MANUSCRIPT_LAYOUT <- ", quote_r(layout), ' # "compare" (one n column) or "describe" (an n per group)'),
    "# EDIT: review SAS presentation choices in the migration report.",
    "# EDIT: confirm comparison, summaries, percentiles, abbreviations, Word filename and Word table layout."
  )
  if (length(unknown) || is.null(d) || length(missing)) {
    config <- c(config, "# EDIT: resolve registered-data column checks and binary/categorical classification.")
  }
  if (nrow(exterior)) config <- c(config, "# EDIT: resolve source cohort and measurement logic before enabling mappings.")
  if (like_names > 0L) {
    config <- c(config, paste0("# EDIT: ", like_names, " GROUPS heading", if (like_names > 1L) "s read" else " reads",
                               " as variables commented out, not a heading; check the SAS and rename the group."))
  }
  .sas_inline_result(list(
    regions = c("dc-tables-data" = paste(data_lines, collapse = "\n"),
                "dc-tables-config" = paste(config, collapse = "\n")),
    translated = translated, unresolved = unresolved, ignored = data.frame()
  ), inline)
}

.dc_tables_titles <- function(source) {
  text <- paste(source$text, collapse = "\n")
  # Keep quoted strings (including doubled quotes) and block comments whole,
  # so only a semicolon outside them ends a title statement.
  pattern <- paste0(
    "(?s)/\\*.*?\\*/|", .sas_macro_quote, "|'(?:[^']|'')*'|\"(?:[^\"]|\"\")*\"|;|",
    "[^[:space:];'\"/%]+|[/%]"
  )
  positions <- gregexpr(pattern, text, perl = TRUE)[[1L]]
  tokens <- regmatches(text, list(positions))[[1L]]
  line_starts <- cumsum(c(1L, nchar(source$text) + 1L))
  out <- data.frame(line = integer(), text = character())
  start <- NA_integer_
  is_title <- FALSE
  for (i in seq_along(tokens)) {
    token <- tokens[[i]]
    if (startsWith(token, "/*")) next
    if (token == ";") {
      if (is_title) {
        out <- rbind(out, data.frame(
          line = source$line[[findInterval(start, line_starts)]],
          text = substr(text, start, positions[[i]])
        ))
      }
      start <- NA_integer_
      is_title <- FALSE
    } else if (is.na(start)) {
      start <- positions[[i]]
      is_title <- grepl("^title[0-9]*$", token, ignore.case = TRUE)
    }
  }
  out
}

.dc_tables_groups <- function(varlist) {
  if (is.null(varlist) || !grepl("^[[:space:]]*/\\*", varlist)) {
    stop("Every table variable must follow a /* group */ heading.", call. = FALSE)
  }
  # SAS comments do not nest, so a `/*` left after removing closed comments is unclosed.
  if (grepl("/*", gsub("(?s)/\\*.*?\\*/", "", varlist, perl = TRUE), fixed = TRUE)) {
    stop("A /* group */ heading in a %desc_tab varlist is not closed.", call. = FALSE)
  }
  # Parse each original comment segment with the shared helper, then merge.
  # The helper deliberately rejects duplicate headings within a single input.
  starts <- gregexpr("(?s)/\\*.*?\\*/", varlist, perl = TRUE)[[1L]]
  groups <- list()
  dropped <- 0L
  like_names <- 0L
  after_empty <- FALSE
  for (i in seq_along(starts)) {
    end <- if (i < length(starts)) starts[[i + 1L]] - 1L else nchar(varlist)
    segment <- substr(varlist, starts[[i]], end)
    # SAS's macro processor strips a comment from a macro argument before %desc_tab reads it, so a heading
    # with no names after it, such as a section heading over subsections or a list commented out, printed
    # nothing. It is dropped, as SAS dropped it, and counted for the report.
    if (!nzchar(trimws(sub("(?s)^/\\*.*?\\*/", "", segment, perl = TRUE)))) {
      dropped <- dropped + 1L
      after_empty <- TRUE
      next
    }
    parsed <- .sas_grouped_vars(segment)
    group <- names(parsed)[[1L]]
    # After a dropped heading, a heading written as lower-case names reads as variables commented out, which
    # would name the group after them: `/* Size */ /* age */ bmi` drops Size and files bmi under "age". It is
    # kept, and flagged. A lower-case heading with nothing dropped before it is the author's own label.
    if (after_empty && grepl("^[a-z_][a-z0-9_]*([[:space:]]+[a-z_][a-z0-9_]*)*$", group)) like_names <- like_names + 1L
    after_empty <- FALSE
    variables <- tolower(parsed[[1L]])
    if (!length(variables) || any(!grepl("^[a-z_][a-z0-9_]*$", variables))) {
      stop("Each table group needs plain SAS variable names; variable-list expressions require review.", call. = FALSE)
    }
    groups[[group]] <- c(groups[[group]], variables)
  }
  structure(groups, dropped = dropped, like_names = like_names)
}

.dc_tables_dataset <- function(root, input) {
  unresolved <- function(reason, dataset = NA_character_) list(dataset = dataset, data = NULL, reason = reason)
  cfg <- tryCatch(hvtiRutilities::study_config(root), error = function(e) e)
  if (inherits(cfg, "error")) return(unresolved(conditionMessage(cfg)))
  keys <- c("study", names(cfg$additional_datasets))
  files <- c(cfg$built, vapply(cfg$additional_datasets, function(x) x$built, character(1L)))
  stems <- tolower(tools::file_path_sans_ext(basename(files)))
  matches <- which(tolower(keys) == input | stems == input)
  # SAS `set built;` names a file, so a stem match above wins. Only when no
  # file is called built does the word select the study dataset by its name.
  if (!length(matches) && identical(input, "built")) matches <- 1L
  if (!nzchar(input) || length(matches) != 1L) {
    return(unresolved("SAS input does not uniquely match a registered dataset key or filename stem."))
  }
  # Written as "built", as the templates say; "study" is its older name.
  dataset <- c("built", keys[-1L])[[matches]]
  data <- tryCatch(hvtiRutilities::read_built(cfg, dataset = dataset), error = function(e) e)
  if (inherits(data, "error")) return(unresolved(conditionMessage(data), dataset))
  list(dataset = dataset, data = data, reason = paste("Selected registered dataset", dataset, "by key or filename stem."))
}
