# Legacy standardized-difference jobs migrate into a dc-stddiff job. Three SAS
# macros made the balance table: %std_dif (2009), %stddiff and %stddiffci
# (2019), and %summarytable with ASD=1, which calls %stddiff. Each reaches
# %stddiff's arguments by a fixed rule, so the group, the four variable lists,
# MATCH, WEIGHT, N_PERM and OUTCOMES are read from the calls. A region that
# cannot be read exactly keeps the template's text and EDIT: marker. DATASET,
# ANALYSIS_SET and WHERE always stay marked. The design note in dev/specs,
# dated 2026-12-13, has the mapping and the refusals.
# A blank SAS argument takes the macro's default.
.dc_stddiff_or <- function(x, y) if (is.null(x) || !nzchar(trimws(x))) y else x

.migrate_dc_stddiff <- function(evidence, template) {
  inline <- .sas_inline_data(evidence$source)
  evidence$source <- inline$source
  statements <- .gfup_statements(evidence$source)
  statements <- statements[order(statements$line, seq_len(nrow(statements))), ]
  code <- tolower(trimws(gsub("[[:space:]]+", " ", statements$code)))
  active <- !statements$comment & nzchar(code)
  ends <- statements$line + lengths(regmatches(statements$text, gregexpr("\n", statements$text, fixed = TRUE)))
  none <- data.frame(line = integer(), text = character(), reason = character())
  record <- function(line, text, reason) data.frame(line = line, text = text, reason = reason)
  rows <- new.env(parent = emptyenv())
  rows$translated <- rows$unresolved <- rows$ignored <- none
  add <- function(kind, line, text, reason) rows[[kind]] <- rbind(rows[[kind]], record(line, text, reason))
  fail <- new.env(parent = emptyenv())
  refuse <- function(regions, line, text, reason) {
    for (region in regions) if (is.null(fail[[region]])) fail[[region]] <- reason
    add("unresolved", line, text, reason)
  }
  all_regions <- c("group", "variables", "match", "weight", "perm", "outcomes")

  # Which statements sit inside a %macro definition, and in which. A %mend
  # ends the statement it closes, which need not start with it: the job-control
  # lines that old jobs wrap in %macro skip; ... %mend; carry no semicolons.
  stack <- character()
  within <- character(length(code))
  for (i in seq_along(code)) {
    if (!active[[i]]) next
    if (grepl("^%macro [a-z_]", code[[i]])) stack <- c(stack, sub("^%macro ([a-z_][a-z0-9_]*).*$", "\\1", code[[i]]))
    within[[i]] <- if (length(stack)) stack[[length(stack)]] else ""
    if (grepl("(^|[[:space:]])%mend( [a-z_][a-z0-9_]*)?$", code[[i]]) && length(stack)) stack <- stack[-length(stack)]
  }
  in_macro <- nzchar(within)
  # Macros that run: called in open code, or from a macro that runs.
  invokes <- active & grepl("^%[a-z_][a-z0-9_]*( ?\\(.*\\))?$", code)
  invoked <- sub("^%([a-z_][a-z0-9_]*).*$", "\\1", code)
  called <- character()
  repeat {
    more <- setdiff(invoked[invokes & (!in_macro | within %in% called)], called)
    if (!length(more)) break
    called <- c(called, more)
  }

  call_head <- "^%(std_?dif[a-z0-9_]*|stddiff[a-z0-9_]*|summarytable[a-z0-9_]*) ?\\("
  supported <- c("std_dif", "stddiff", "stddiffci", "summarytable")
  heads <- which(active & grepl(call_head, code))
  # A macro call needs no semicolon, so a call can share a statement with the
  # one before or after it. Only a statement that is one whole call is read.
  token <- "%(std_?dif[a-z0-9_]*|stddiff[a-z0-9_]*|summarytable[a-z0-9_]*) ?\\("
  unquoted <- gsub("'(?:[^']|'')*'|\"(?:[^\"]|\"\")*\"", " ", code, perl = TRUE)
  count <- lengths(regmatches(unquoted, gregexpr(token, unquoted, perl = TRUE)))
  stray <- which(active & count > 0L & !(seq_along(code) %in% heads & count == 1L))
  if (!length(heads) && !length(stray)) {
    stop("dc-stddiff migration requires a %std_dif, %stddiff, %stddiffci or %summarytable call.", call. = FALSE)
  }
  macro_of <- sub("^%([a-z0-9_]+).*$", "\\1", code[heads])
  if (any(!macro_of %in% supported)) {
    refuse(all_regions, statements$line[heads[!macro_of %in% supported]], statements$text[heads[!macro_of %in% supported]],
           "Calls another standardized-difference macro, which the template does not reproduce.")
  }
  if (any(in_macro[heads])) {
    refuse(all_regions, statements$line[heads[in_macro[heads]]], statements$text[heads[in_macro[heads]]],
           "The call sits inside a %macro definition, so whether it runs is decided at run time.")
  }
  open_ended <- union(heads[!grepl("\\)$", code[heads])], stray)
  if (length(open_ended)) {
    refuse(all_regions, statements$line[open_ended], statements$text[open_ended],
           "A call shares a statement with another, for want of a semicolon, so where it ends cannot be read.")
  }
  logic <- which(active & !in_macro & grepl("^%(if|do|goto)\\b", code))
  if (length(logic)) {
    refuse(all_regions, statements$line[logic], statements$text[logic],
           "%IF, %DO or %GOTO in open code decides at run time which statements SAS sees.")
  }

  # Open-code %let definitions, for lists passed as &name.
  let_rows <- which(active & grepl("^%let ", code))
  let_name <- sub("^%let ([a-z_][a-z0-9_]*) ?=.*$", "\\1", code[let_rows])
  state <- new.env(parent = emptyenv())
  state$let_used <- integer()
  consumed <- integer()
  plain <- "^[a-z_][a-z0-9_]{0,31}$"
  # _ALL_, _NUMERIC_ and _CHARACTER_ are SAS name lists, not variables.
  is_name <- function(x) grepl(plain, x) & !x %in% c("_all_", "_numeric_", "_character_")
  # Only the macro's own file: a fileref of its name, or a path ending in it.
  macros <- "(std_dif|stddiff|stddiffci|summarytable)"
  macro_include <- paste0("^%inc(lude)? (", macros, "|['\"][^'\"]*[/!]", macros, "[.]sas['\"])$")
  # Another %include, CALL SYMPUT, PROC SQL's INTO : or %SYMDEL can redefine a
  # macro variable after its %let statement.
  redefines <- active & ((grepl("^%inc(lude)?\\b", code) & !grepl(macro_include, code)) |
                           grepl("\\bcall symputx? ?\\(|\\binto ?:|^%symdel\\b", code))
  read_list <- function(value, line) {
    value <- trimws(gsub("[[:space:]]+", " ", tolower(value %||% "")))
    if (!nzchar(value)) return(character())
    out <- character()
    for (token in strsplit(value, " ", fixed = TRUE)[[1L]]) {
      if (grepl("^&[a-z_][a-z0-9_]*\\.?$", token)) {
        name <- sub("^&([a-z_][a-z0-9_]*)\\.?$", "\\1", token)
        def <- let_rows[let_name == name]
        if (length(def) != 1L || in_macro[[def]] || statements$line[[def]] >= line) return(NULL)
        if (any(redefines & statements$line > statements$line[[def]] & statements$line < line)) return(NULL)
        values <- trimws(sub("^%let [a-z_][a-z0-9_]* ?= ?", "", code[[def]]))
        values <- if (nzchar(values)) strsplit(values, " ", fixed = TRUE)[[1L]] else character()
        if (any(!is_name(values))) return(NULL)
        state$let_used <- c(state$let_used, def)
        out <- c(out, values)
      } else if (is_name(token)) {
        out <- c(out, token)
      } else {
        return(NULL)
      }
    }
    out
  }
  one_column <- function(value) {
    value <- trimws(tolower(value %||% ""))
    if (!nzchar(value)) return("")
    if (is_name(value)) value else NA_character_
  }

  # Each macro's presentation and output arguments, from its signature. Any
  # other argument the converter does not read may carry variables or a filter.
  presentation <- list(
    std_dif = c("sig", "out"), stddiff = c("blackbox", "out"), stddiffci = c("blackbox", "out"),
    summarytable = c("pp", "colpct", "pvalues", "cutexact", "totalcol", "ncol", "misscol", "adhoc", "oddsratios",
                     "unitscon1", "unitscon2", "unitscon3", "sortby", "list", "out", "rtfout", "rtffile", "xmlfile",
                     "pdffile", "odsmemo", "desclabel", "printptype", "sdopt", "tbltitle", "bdytitle", "style", "page",
                     "printfn", "addfn", "daytime", "f1", "f2", "f3", "f4", "pfmt", "labeln", "perfmt", "cwidth1",
                     "cwidth2", "cwidth3", "printp", "prints", "asdfmt", "papersize")
  )
  names_in <- function(x) strsplit(trimws(gsub("\\([^)]*\\)", " ", x)), " +")[[1L]]
  # A dataset named in WORK is the same dataset with or without the libref.
  dataset <- function(x) sub("^work[.]", "", tolower(trimws(x)))

  # Each supported call in open code, read into one comparison.
  calls <- list()
  for (k in seq_along(heads)) {
    i <- heads[[k]]
    macro <- macro_of[[k]]
    if (!macro %in% supported || in_macro[[i]] || i %in% open_ended) next
    args <- .sas_arguments(statements$code[[i]])
    names(args) <- tolower(names(args))
    line <- statements$line[[i]]
    text <- statements$text[[i]]
    get <- function(name) args[[name]] %||% ""
    # An argument left out takes the signature's default; one given blank is blank.
    arg <- function(name, default) trimws(if (name %in% names(args)) get(name) else default)
    # A flag the macro tests with %IF &flag.=1: "1", "0" (blank is not 1), or NA
    # when it is not a literal, so it is decided at run time.
    flag <- function(name) {
      value <- arg(name, "0")
      if (value %in% c("", "0")) "0" else if (value == "1") "1" else NA_character_
    }
    if (macro == "summarytable") {
      asd <- flag("asd")
      if (is.na(asd)) {
        refuse(all_regions, line, text, "ASD= is not a literal 0 or 1, so whether the call compares groups is decided at run time.")
        next
      }
      if (asd == "0") {
        add("unresolved", line, text,
            "A %summarytable call without ASD=1 prints no standardized differences; it is a dc-tables job.")
        # Its settings still say what the job compared, so they keep the markers they govern.
        if (!identical(flag("mwoutcomes"), "0")) {
          refuse("outcomes", line, text, "A %summarytable call without ASD=1 compares outcomes, or may.")
        }
        if (!identical(flag("propenmt"), "0") || nzchar(trimws(get("subset")))) {
          refuse("match", line, text, "A %summarytable call without ASD=1 reads a matched or subset cohort, or may.")
        }
        if (nzchar(trimws(get("weight")))) {
          refuse("weight", line, text, "A %summarytable call without ASD=1 is weighted.")
        }
        next
      }
      lists <- list(group = one_column(get("class")), gaussian = read_list(get("con1"), line),
                    nong = read_list(paste(get("con2"), get("con3"), get("ord1")), line),
                    binary = read_list(get("cat1"), line), catg = read_list(get("cat2"), line))
      propenmt <- flag("propenmt")
      subset <- one_column(get("subset"))
      # PROPENMT=1 says the call is the matched comparison; without a SUBSET=
      # column its rows are whatever DATA= holds, which is not read here.
      match <- if (is.na(propenmt)) {
        refuse("match", line, text, "PROPENMT= is not a literal 0 or 1, so which comparison the call makes is decided at run time.")
        ""
      } else if (propenmt == "1") {
        if (nzchar(subset)) subset else NA_character_
      } else if (nzchar(trimws(get("subset")))) {
        NA_character_
      } else {
        ""
      }
      data <- dataset(get("data"))
      asdci <- flag("asdci")
      if (is.na(asdci)) refuse("perm", line, text, "ASDCI= is not a literal 0 or 1, so whether SAS permuted is decided at run time.")
      nperm <- if (identical(asdci, "1")) arg("nperm", "1000") else "0"
      mwoutcomes <- flag("mwoutcomes")
      if (is.na(mwoutcomes)) {
        refuse(c("variables", "outcomes"), line, text,
               "MWOUTCOMES= is not a literal 0 or 1, so whether the lists are outcomes is decided at run time.")
      }
      outcomes <- identical(mwoutcomes, "1")
      known <- c("data", "class", "con1", "con2", "con3", "cat1", "cat2", "ord1", "subset", "weight",
                 "propenmt", "asd", "asdci", "nperm", "mwoutcomes")
    } else if (macro == "std_dif") {
      lists <- list(group = one_column(get("group")), gaussian = read_list(get("continuous"), line),
                    nong = character(), binary = read_list(get("binary"), line), catg = character())
      match <- ""
      nperm <- "0"
      outcomes <- FALSE
      # LIBNAME= is half the input's name: in=built is a different dataset in another library.
      library <- tolower(arg("libname", "work"))
      data <- dataset(if (library %in% c("", "work")) get("in") else paste0(library, ".", trimws(get("in"))))
      known <- c("libname", "in", "group", "groupvalue", "continuous", "binary")
    } else {
      lists <- list(group = one_column(get("group")), gaussian = read_list(get("gaussian"), line),
                    nong = read_list(get("nong_ord"), line), binary = read_list(get("binary"), line),
                    catg = read_list(get("catg"), line))
      match <- one_column(get("subset"))
      # %stddiffci's signature gives NPERM no default, so a blank count stops SAS.
      nperm <- if (macro == "stddiffci") arg("nperm", "") else "0"
      data <- dataset(arg("dsn", "built"))
      outcomes <- FALSE
      # NPERM= is %stddiffci's alone; %stddiff has no such parameter, and SAS stops on it.
      known <- c("dsn", "group", "gaussian", "nong_ord", "binary", "catg", "subset", "weight",
                 if (macro == "stddiffci") "nperm")
    }
    for (name in setdiff(names(args), known)) {
      if (name %in% presentation[[macro]]) {
        add("ignored", line, paste0(name, "=", args[[name]]),
            "Presentation or output argument; the template's table and figure replace it.")
      } else {
        refuse(c("variables", "match"), line, paste0(name, "=", args[[name]]),
               "An argument the converter does not read; it may carry variables or a filter.")
      }
    }
    calls[[length(calls) + 1L]] <- list(
      macro = macro, row = i, line = line, end = ends[[i]], lists = lists, match = match,
      weight = if (macro == "std_dif") "" else one_column(get("weight")), nperm = nperm, outcomes = outcomes,
      groupvalue = gsub("[[:space:]]+", " ", arg("groupvalue", "0 1")), input = data, data = data
    )
  }

  # The calls agree on the group and the four lists, as sets.
  values <- list()
  if (length(calls)) {
    family <- unique(vapply(calls, function(x) if (x$macro == "stddiffci") "stddiff" else x$macro, character(1L)))
    first <- calls[[1L]]$lists
    unreadable <- vapply(calls, function(x) {
      is.na(x$lists$group) || !nzchar(x$lists$group) || any(vapply(x$lists[-1L], is.null, logical(1L)))
    }, logical(1L))
    same <- function(x) {
      identical(x$lists$group, first$group) &&
        all(vapply(c("gaussian", "nong", "binary", "catg"), function(n) setequal(x$lists[[n]], first[[n]]), logical(1L)))
    }
    vars <- unlist(first[-1L], use.names = FALSE)
    lines_of <- vapply(calls, `[[`, integer(1L), "line")
    if (length(family) > 1L) {
      refuse(c("group", "variables", "match"), lines_of, rep("[calls]", length(calls)),
             "The job mixes standardized-difference macros; port it by hand.")
    } else if (any(unreadable)) {
      refuse(c("group", "variables"), lines_of[unreadable], rep("[call]", sum(unreadable)),
             "A group or list is not plain SAS names, or names a %let not defined once above the call.")
    } else if (!all(vapply(calls, same, logical(1L)))) {
      refuse(c("group", "variables"), lines_of, rep("[calls]", length(calls)),
             "The calls disagree on the group or the variable lists.")
    } else if (anyDuplicated(vars)) {
      refuse(c("group", "variables"), lines_of[[1L]], paste(vars[duplicated(vars)], collapse = ", "),
             "A variable is given more than one type.")
    } else if (!length(vars)) {
      refuse("variables", lines_of[[1L]], "[call]", "The calls name no variables.")
    }
    if (any(vapply(calls, `[[`, logical(1L), "outcomes"))) {
      refuse(c("variables", "outcomes"), lines_of, rep("[calls]", length(calls)),
             "A %summarytable call with MWOUTCOMES=1 compares outcomes; the lists are not baseline variables.")
    }
    values$group <- first$group
    values$lists <- first[-1L]
    values$group_1 <- all(vapply(calls, function(x) x$macro == "std_dif" && x$groupvalue == "0 1", logical(1L)))

    # MATCH: a column named by SUBSET=, or %std_dif's second call on where <column>=1.
    if (identical(family, "std_dif")) {
      values$match <- character()
      if (length(calls) == 2L) {
        step <- .dc_stddiff_match_step(code, active & !in_macro, statements$line, calls[[1L]], calls[[2L]])
        if (is.null(step)) {
          refuse("match", calls[[2L]]$line, "[call]",
                 "The second %std_dif call does not read the first call's data kept to where <column>=1.")
        } else {
          values$match <- step$column
          consumed <- c(consumed, step$rows)
          add("translated", statements$line[step$rows], statements$text[step$rows],
              "The matched comparison's rows: MATCH.")
        }
      } else if (length(calls) > 2L) {
        refuse("match", lines_of, rep("[calls]", length(calls)),
               "More than two %std_dif calls; the template makes one unadjusted and one matched comparison.")
      }
    } else {
      matches <- vapply(calls, `[[`, character(1L), "match")
      weights <- vapply(calls, `[[`, character(1L), "weight")
      if (length(unique(vapply(calls, `[[`, character(1L), "data"))) > 1L) {
        refuse(c("match", "weight"), lines_of, rep("[calls]", length(calls)),
               "The calls read different datasets, so which comparison each makes cannot be read from its arguments.")
      }
      if (anyNA(matches)) {
        refuse("match", lines_of[is.na(matches)], "[call]",
               paste("SUBSET= is not one column, %summarytable's SUBSET= filters the whole table, or PROPENMT=1",
                     "names no SUBSET= column."))
      }
      if (anyNA(weights)) refuse("weight", lines_of[is.na(weights)], "[call]", "WEIGHT= is not one column.")
      if (any(nzchar(matches) & nzchar(weights), na.rm = TRUE)) {
        refuse(c("match", "weight"), lines_of[which(nzchar(matches) & nzchar(weights))], "[call]",
               "A call is both matched and weighted; the template weights the matched comparison with MATCH_WEIGHT.")
      }
      values$match <- unique(matches[!is.na(matches) & nzchar(matches)])
      values$weight <- unique(weights[!is.na(weights) & nzchar(weights)])
      if (length(values$match) > 1L) {
        refuse("match", lines_of, rep("[calls]", length(calls)), "The calls name more than one matched column.")
      }
      if (length(values$weight) > 1L) {
        refuse("weight", lines_of, rep("[calls]", length(calls)), "The calls name more than one weight.")
      }
    }
    # The template permutes the unweighted comparisons only, so their count is the one read.
    each_perm <- vapply(calls, `[[`, character(1L), "nperm")
    # A WEIGHT= that is not one column may weight the call, so its count is not read either.
    weighted <- vapply(calls, function(x) is.na(x$weight) || nzchar(x$weight), logical(1L))
    nperm <- setdiff(unique(each_perm[!weighted]), "0")
    if (length(nperm) > 1L ||
          (length(nperm) == 1L && (!grepl("^[0-9]+$", nperm) || is.na(suppressWarnings(as.integer(nperm)))))) {
      refuse("perm", lines_of, rep("[calls]", length(calls)),
             "The calls ask for different, blank or unreadable permutation counts.")
    } else if (!length(nperm) && any(weighted & each_perm != "0")) {
      refuse("perm", lines_of[weighted & each_perm != "0"], "[call]",
             "Only the weighted call asks for permutations, which the template does not draw for a weighted comparison.")
    }
    values$nperm <- if (length(nperm)) nperm[[1L]] else "0"

    # A DATA step that keeps some rows of a dataset a call reads, before the
    # last call, may be the matched cohort, so "no matched comparison" and the
    # column read from the calls are both unsafe.
    inputs <- unique(vapply(calls, `[[`, character(1L), "data"))
    last_call <- max(lines_of)
    for (j in which(active & !in_macro & grepl("^data ", code) & statements$line < last_call)) {
      if (j %in% consumed) next
      written <- dataset(names_in(sub("^data ", "", code[[j]])))
      if (!any(written %in% inputs)) next
      rest <- which(active & seq_along(code) > j)
      stop_at <- rest[grepl("^(data|proc|run|quit)\\b|^%", code[rest])][1L]
      body <- c(j, if (is.na(stop_at)) rest else rest[rest < stop_at])
      keeps <- grepl("(^| |\\()where\\b", code[body]) | grepl("(^| )(delete|output)\\b", code[body]) |
        (grepl("^if ", code[body]) & !grepl(" then\\b", code[body]))
      if (any(keeps)) {
        refuse("match", statements$line[body[keeps]], statements$text[body[keeps]],
               "A DATA step keeps some rows of a dataset a call reads, which may be the matched cohort.")
      }
    }
    sorts <- which(active & !in_macro & grepl("^proc sort\\b", code) & grepl("\\bnodup(key)?\\b", code) &
                     statements$line < last_call)
    for (j in sorts) {
      out <- if (grepl(" out ?=", code[[j]])) sub("^.* out ?= ?([^ ;()]+).*$", "\\1", code[[j]]) else
        if (grepl(" data ?=", code[[j]])) sub("^.* data ?= ?([^ ;()]+).*$", "\\1", code[[j]]) else "_last_"
      if (dataset(out) %in% c(inputs, "_last_")) {
        refuse("match", statements$line[[j]], statements$text[[j]],
               "A PROC SORT drops duplicate rows of a dataset a call reads, which may be the matched cohort.")
      }
    }
  } else {
    for (region in all_regions) if (is.null(fail[[region]])) fail[[region]] <- "No call makes a balance table."
  }
  lists_read <- is.null(fail$group) && is.null(fail$variables)
  for (x in calls) {
    if (!lists_read) {
      add("unresolved", x$line, paste0("%", x$macro, ": [call]"), "A call whose group or lists stay marked.")
      next
    }
    reason <- "Group and variable lists, as the macro computes them."
    if (x$macro == "std_dif" && x$groupvalue == "0 1") {
      reason <- paste("Group and variable lists. %std_dif printed group 0 minus group 1; the template prints",
                      "group 1 minus group 0, so the signs flip. Its CONTINUOUS= list is Gaussian, as it computed it.")
    } else if (x$macro == "std_dif") {
      reason <- paste("Group and variable lists. %std_dif printed the first GROUPVALUE= level minus the second;",
                      "check which level is the template's group 1 and the direction of each difference.",
                      "Its CONTINUOUS= list is Gaussian, as it computed it.")
    }
    add("translated", x$line, paste0("%", x$macro, ": ", paste(unlist(x$lists[-1L], use.names = FALSE), collapse = ", ")),
        reason)
  }
  for (def in unique(state$let_used)) {
    if (lists_read) {
      add("translated", statements$line[[def]], statements$text[[def]], "A list the calls read.")
    } else {
      add("unresolved", statements$line[[def]], statements$text[[def]], "A list the calls read; the lists stay marked.")
    }
  }

  # Every other statement, a step at a time. A step that reads what a call
  # wrote, or what such a step wrote, formats the SAS output. Any other step
  # above the last call made the data the comparison reads, which stays for
  # review: DATASET, ANALYSIS_SET and WHERE are the author's.
  last <- max(ends[union(heads, stray)])
  # The end of the last balance call read; a %summarytable without ASD=1 is not one.
  last_balance <- if (length(calls)) max(vapply(calls, `[[`, numeric(1L), "end")) else last
  state$outs <- unlist(lapply(seq_along(heads), function(k) {
    args <- .sas_arguments(statements$code[[heads[[k]]]])
    names(args) <- tolower(names(args))
    defaults <- switch(macro_of[[k]], std_dif = c(out = "stddif"), summarytable = c(out = "_out_", rtfout = "_rtf_"),
                       stddiff = , stddiffci = c(out = "est.stddiff"), character())
    vapply(names(defaults), function(n) tolower(trimws(.dc_stddiff_or(args[[n]], defaults[[n]]))), character(1L))
  }), use.names = FALSE)
  global <- "^(options|libname|filename|title[0-9]*|footnote[0-9]*|%let|%put|ods|goptions|%global)\\b"
  todo <- setdiff(which(active), c(heads, stray, state$let_used, logic, consumed))
  state$step <- integer()
  close_step <- function() {
    step <- state$step
    if (!length(step)) return(invisible())
    reads <- unlist(lapply(code[step], function(x) {
      if (grepl("^(set|merge|update) ", x)) return(names_in(sub("^[a-z]+ ", "", x)))
      if (grepl("^proc ", x) && grepl(" data ?= ?[a-z_&]", x)) return(sub("^.* data ?= ?([^ ]+).*$", "\\1", x))
      character()
    }), use.names = FALSE)
    output <- any(reads %in% state$outs) || statements$line[[step[[1L]]]] > last
    if (output && grepl("^data ", code[[step[[1L]]]])) {
      state$outs <- c(state$outs, names_in(sub("^data ", "", code[[step[[1L]]]])))
    }
    for (j in step) {
      if (output) {
        add("ignored", statements$line[[j]], statements$text[[j]],
            "Formats or saves the SAS output; the template's table and figure replace it.")
      } else {
        add("unresolved", statements$line[[j]], statements$text[[j]],
            "Data the comparison reads. DATASET, ANALYSIS_SET and WHERE stay marked: set them by hand.")
      }
    }
    state$step <- integer()
  }
  for (i in todo) {
    if (in_macro[[i]]) {
      close_step()
      if (within[[i]] %in% called) {
        add("unresolved", statements$line[[i]], statements$text[[i]],
            "Runs inside a macro the job calls; review it by hand.")
      } else {
        add("ignored", statements$line[[i]], statements$text[[i]], "Inside a macro the job never calls.")
      }
      next
    }
    if (grepl("^%[a-z_]", code[[i]]) && !grepl(global, code[[i]]) && !grepl(macro_include, code[[i]]) &&
          statements$line[[i]] > last_balance) {
      close_step()
      refuse("outcomes", statements$line[[i]], statements$text[[i]],
             "A macro call after the balance calls may compare outcomes, which the converter cannot read.")
      next
    }
    if (grepl(global, code[[i]]) || grepl(macro_include, code[[i]])) {
      add("ignored", statements$line[[i]], statements$text[[i]],
          "Global statement or the macro's own %include; the template sets its own options and loads the R port.")
      next
    }
    if (grepl("^(data|proc) ", code[[i]]) || grepl("^%", code[[i]])) close_step()
    state$step <- c(state$step, i)
    if (grepl("^(run|quit)$", code[[i]]) || grepl("^%", code[[i]])) close_step()
  }
  close_step()

  regions <- .dc_stddiff_regions(values, fail, template)
  for (name in names(regions)) {
    tryCatch(parse(text = regions[[name]]), error = function(e) {
      stop("Generated dc-stddiff region '", name, "' is not valid R: ", conditionMessage(e), call. = FALSE)
    })
  }
  sorted <- function(x) x[order(x$line), , drop = FALSE]
  .sas_inline_result(list(regions = regions, translated = sorted(rows$translated),
                          unresolved = sorted(rows$unresolved), ignored = sorted(rows$ignored)), inline)
}

# The step that keeps the first %std_dif call's data to where <column>=1 for
# the second call: data <in>; set <first in>; where <column>=1; and nothing
# else, the only step writing <in> between the two calls.
.dc_stddiff_match_step <- function(code, runs, lines, first, second) {
  if (!nzchar(first$input) || !nzchar(second$input)) return(NULL)
  # Open code only: a macro body runs only where the macro is called.
  between <- which(runs & lines > first$end & lines < second$line)
  # Nothing else between the calls may rewrite either input: a PROC that edits
  # datasets in place, a PROC SORT without OUT= (NODUPKEY drops rows), a PROC
  # writing OUT= to an input, or a macro call or %include whose effect is not read.
  inputs <- c(first$input, second$input)
  proc_data <- function(x) {
    if (!grepl(" data ?=", x)) return("_last_")
    sub("^work[.]", "", sub("^.* data ?= ?([^ ;()]+).*$", "\\1", x))
  }
  proc_out <- sub("^work[.]", "", sub("^.* out ?= ?([^ ;()]+).*$", "\\1", code[between]))
  rewrites <- grepl("^proc (sql|datasets|append|copy|import)\\b", code[between]) |
    (grepl("^proc ", code[between]) & grepl(" out ?=", code[between]) & proc_out %in% inputs) |
    (grepl("^proc sort\\b", code[between]) & !grepl(" out ?=", code[between]) &
       vapply(code[between], proc_data, character(1L)) %in% c(inputs, "_last_")) |
    (grepl("^%", code[between]) & !grepl("^%(let|put|global)\\b", code[between]))
  if (any(rewrites)) return(NULL)
  outputs <- function(i) {
    head <- sub("^data ", "", code[[i]])
    head <- gsub("\\([^)]*\\)", " ", head)
    sub("^work[.]", "", strsplit(trimws(head), " +")[[1L]])
  }
  writes <- between[grepl("^data ", code[between]) & vapply(between, function(i) second$input %in% outputs(i), logical(1L))]
  if (length(writes) != 1L || !identical(outputs(writes), second$input)) return(NULL)
  # The first call's data must be the same rows when the matched set is cut from it.
  data_steps <- between[grepl("^data ", code[between])]
  if (first$input != second$input && any(vapply(data_steps, function(i) first$input %in% outputs(i), logical(1L)))) {
    return(NULL)
  }
  rest <- between[between > writes]
  stop_at <- rest[grepl("^(data|proc|run|quit)\\b|^%", code[rest])][1L]
  body <- if (is.na(stop_at)) rest else rest[rest < stop_at]
  if (length(body) != 2L || sub("^set work[.]", "set ", code[[body[[1L]]]]) != paste("set", first$input)) return(NULL)
  where <- regmatches(code[[body[[2L]]]], regexec("^where ([a-z_][a-z0-9_]*) ?(=|eq) ?1$", code[[body[[2L]]]]))[[1L]]
  if (!length(where)) return(NULL)
  run <- if (!is.na(stop_at) && grepl("^run$", code[[stop_at]])) stop_at else integer()
  list(column = where[[2L]], rows = c(writes, body, run))
}

.dc_stddiff_regions <- function(values, fail, template) {
  region_text <- function(name) {
    begin <- which(trimws(template) == paste0("# MIGRATE-BEGIN: dc-stddiff-", name))
    end <- which(trimws(template) == paste0("# MIGRATE-END: dc-stddiff-", name))
    if (length(begin) != 1L || length(end) != 1L || end <= begin + 1L) {
      template <- readLines(system.file("templates", "10_descriptive", "dc-stddiff.qmd", package = "hvtiRtemplates"))
      begin <- which(trimws(template) == paste0("# MIGRATE-BEGIN: dc-stddiff-", name))
      end <- which(trimws(template) == paste0("# MIGRATE-END: dc-stddiff-", name))
    }
    paste(template[seq.int(begin + 1L, end - 1L)], collapse = "\n")
  }
  vec <- function(name, x, width = 100L) {
    if (!length(x)) return(paste(name, "<- character()"))
    items <- encodeString(x, quote = '"')
    lead <- paste0(name, " <- c(")
    out <- character()
    current <- lead
    for (k in seq_along(items)) {
      piece <- paste0(items[[k]], if (k < length(items)) ", " else ")")
      if (nchar(current) + nchar(piece) > width && current != lead && !grepl("^ +$", current)) {
        out <- c(out, sub(" +$", "", current))
        current <- strrep(" ", nchar(lead))
      }
      current <- paste0(current, piece)
    }
    c(out, current)
  }
  quote <- function(x) encodeString(x, quote = '"')
  regions <- list()
  if (is.null(fail$group)) {
    group_1 <- if (isTRUE(values$group_1)) {
      c("# GROUPVALUE=0 1 in the SAS call: GROUP is coded 0/1.", "GROUP_1 <- NULL")
    } else {
      c("# EDIT: NULL when GROUP is coded 0/1 or TRUE/FALSE; otherwise the value of GROUP that is",
        "# group 1. The SAS call does not say which level that is.", "GROUP_1 <- NULL")
    }
    regions$group <- c("# From the SAS call's group. Each difference is group 1 minus group 0.",
                       paste("GROUP <-", quote(values$group)), group_1)
  } else {
    regions$group <- region_text("group")
  }
  if (is.null(fail$variables)) {
    regions$variables <- c("# From the SAS call's lists. The type chooses the formula; a skewed or ordinal variable",
                           "# belongs in NONG_ORD.",
                           vec("GAUSSIAN   ", values$lists$gaussian), vec("NONG_ORD   ", values$lists$nong),
                           vec("BINARY     ", values$lists$binary), vec("CATEGORICAL", values$lists$catg))
  } else {
    regions$variables <- region_text("variables")
  }
  regions$match <- if (!is.null(fail$match)) {
    region_text("match")
  } else if (length(values$match)) {
    c("# The SAS job's matched comparison. A cm-match job registers the match as the dataset",
      "# \"match_set\", with this column marking its rows.", paste("MATCH <-", quote(values$match)))
  } else {
    c("# The SAS job made no matched comparison.", "MATCH <- NULL")
  }
  regions$weight <- if (!is.null(fail$weight)) {
    region_text("weight")
  } else if (length(values$weight)) {
    c("# The SAS job's weighted comparison. Every weight must be positive and finite.",
      paste("WEIGHT <-", quote(values$weight)))
  } else {
    c("# The SAS job made no weighted comparison.", "WEIGHT <- NULL")
  }
  if (is.null(fail$perm)) {
    note <- if (values$nperm == "0") "# The SAS job drew no permutation reference." else "# The SAS job's permutation count."
    regions$perm <- c(note, paste("N_PERM <-", as.integer(values$nperm)), "SEED   <- 20261006")
  } else {
    regions$perm <- region_text("perm")
  }
  regions$outcomes <- if (is.null(fail$outcomes)) {
    c("# The SAS job compared no outcomes.", "OUTCOMES <- character()")
  } else {
    region_text("outcomes")
  }
  names(regions) <- paste0("dc-stddiff-", names(regions))
  vapply(regions, paste, character(1L), collapse = "\n")
}
