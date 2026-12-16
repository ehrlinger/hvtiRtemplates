.source_lines <- function(path) {
  lines <- readLines(path, warn = FALSE)
  data.frame(
    line = seq_along(lines),
    text = lines,
    stringsAsFactors = FALSE
  )
}

# A SAS macro quoting call and its balanced argument, as one token. Inside
# it a semicolon does not end the statement, so splitting there would leave
# the rest of a %let value outside the %let. %( %) %' and %" are escapes.
# The body is possessive, so an unbalanced call fails fast and is left to the
# caller's ordinary tokens.
.sas_macro_quote <- paste0(
  "(?i:%(?:nr)?(?:str|quote|bquote)|%superq)\\s*",
  "(\\((?>(?:%.|'(?:[^']|'')*'|\"(?:[^\"]|\"\")*\"|[^()%'\"]+|['\"%]|(?-1))*)\\))"
)

.sas_inline_data <- function(source) {
  text <- paste(source$text, collapse = "\n")
  starts <- cumsum(c(1L, nchar(source$text) + 1L))
  withheld <- data.frame(line = integer(), text = character(), reason = character())
  hide <- function(text, first, last, label) {
    rows <- withheld[FALSE, ]
    if (last < first) return(list(text = text, rows = rows))
    payload <- substr(text, first, last)
    lines <- strsplit(payload, "\n", fixed = TRUE)[[1L]]
    offsets <- cumsum(c(0L, nchar(lines) + 1L))[seq_along(lines)]
    locations <- findInterval(first + offsets[nzchar(trimws(lines))], starts)
    if (length(locations)) {
      rows <- data.frame(
        line = source$line[locations], text = label,
        reason = "Review withheld source locally; no patient values copied or source choices inferred."
      )
    }
    substr(text, first, last) <- gsub("[^\n]", " ", payload)
    list(text = text, rows = rows)
  }
  pattern <- "(?s)^(?:/\\*.*?(?:\\*/|$)|'(?:[^']|'')*'|\"(?:[^\"]|\"\")*\"|;|[^;'\"/%]+|[/%%])"
  pos <- statement_start <- 1L
  statement <- ""
  while (pos <= nchar(text)) {
    remaining <- substr(text, pos, nchar(text))
    # Statement comments end at a semicolon even with unmatched apostrophes.
    # Mask them before the downstream statement readers inspect quotes.
    comment_pattern <- if (nzchar(trimws(statement))) "^[[:space:]]*%\\*[^;]*(?:;|$)" else "^[[:space:]]*%?\\*[^;]*(?:;|$)"
    comment <- regmatches(remaining, regexpr(comment_pattern, remaining, perl = TRUE))
    if (length(comment) && nzchar(comment)) {
      substr(text, pos, pos + nchar(comment) - 1L) <- gsub("[^\n]", " ", comment)
      pos <- pos + nchar(comment)
      if (!nzchar(trimws(statement))) statement_start <- pos
      next
    }
    token <- regmatches(remaining, regexpr(pattern, remaining, perl = TRUE))
    if (!length(token) || !nzchar(token) || (startsWith(token, "/*") && !endsWith(token, "*/"))) {
      hidden <- hide(text, statement_start, nchar(text), "SAS source content withheld after uncertain tokenization; review locally.")
      text <- hidden$text
      withheld <- rbind(withheld, hidden$rows)
      break
    }
    pos <- pos + nchar(token)
    if (startsWith(token, "/*")) {
      statement <- paste0(statement, " ")
    } else if (token != ";") {
      statement <- paste0(statement, token)
    } else {
      alias <- tolower(trimws(statement))
      statement <- ""
      statement_start <- pos
      if (!grepl("^(datalines|cards|lines)4?$", alias)) next
      remaining <- substr(text, pos, nchar(text))
      terminator <- if (endsWith(alias, "4")) ";;;;" else ";"
      # Only a standalone terminator on a subsequent line is unambiguous.
      # Same-line payload and apparent terminators stay data, through EOF if
      # necessary. Record quotes and semicolons never enter the SAS tokenizer.
      ending <- regexpr(paste0("(?m)(?<=\n)[[:blank:]]*", terminator, "[[:blank:]]*$"), remaining, perl = TRUE)
      size <- if (ending[[1L]] > 0L) ending[[1L]] + attr(ending, "match.length") - 1L else nchar(remaining)
      hidden <- hide(text, pos, pos + size - 1L, "Inline SAS data content withheld; review the source locally.")
      text <- hidden$text
      withheld <- rbind(withheld, hidden$rows)
      pos <- pos + size
      statement_start <- pos
    }
  }
  source$text <- vapply(seq_len(nrow(source)), function(i) {
    substr(text, starts[[i]], starts[[i]] + nchar(source$text[[i]]) - 1L)
  }, character(1L))
  list(source = source, withheld = withheld)
}

.sas_inline_result <- function(result, inline) {
  if (!is.null(inline) && nrow(inline$withheld)) {
    result$unresolved <- rbind(result$unresolved, inline$withheld)
    result$regions[[1L]] <- paste(result$regions[[1L]],
                                  "# EDIT: review withheld SAS source locally before interpreting this job.", sep = "\n")
  }
  result
}

.sas_mask_comments <- function(lines) {
  masked <- as.character(lines)
  in_block <- FALSE
  in_statement <- FALSE
  in_comment <- FALSE
  quote <- ""

  for (i in seq_along(masked)) {
    chars <- strsplit(masked[[i]], "", fixed = TRUE)[[1L]]
    j <- 1L

    while (j <= length(chars)) {
      char <- chars[[j]]
      next_char <- if (j < length(chars)) chars[[j + 1L]] else ""
      if (in_comment) {
        chars[[j]] <- " "
        if (char == ";") in_comment <- FALSE
        j <- j + 1L
      } else if (nzchar(quote)) {
        if (char == quote) {
          if (next_char == quote) {
            j <- j + 1L
          } else {
            quote <- ""
          }
        }
        j <- j + 1L
      } else if (in_block) {
        closes_block <- chars[[j]] == "*" && j < length(chars) && chars[[j + 1L]] == "/"
        chars[[j]] <- " "
        if (closes_block) {
          chars[[j + 1L]] <- " "
          in_block <- FALSE
          j <- j + 2L
        } else {
          j <- j + 1L
        }
      } else if (char == "/" && next_char == "*") {
        chars[[j]] <- " "
        chars[[j + 1L]] <- " "
        in_block <- TRUE
        j <- j + 2L
      } else if ((char == "%" && next_char == "*") ||
                   (char == "*" && !in_statement)) {
        in_comment <- TRUE
        chars[[j]] <- " "
        j <- j + 1L
      } else {
        if (char %in% c("'", '"')) quote <- char
        if (char == ";") {
          in_statement <- FALSE
        } else if (nzchar(trimws(char))) {
          in_statement <- TRUE
        }
        j <- j + 1L
      }
    }

    masked[[i]] <- paste(chars, collapse = "")
  }

  masked
}

# Blank the contents of quoted strings, keeping the quotes, newlines and every
# offset, so a macro name or parenthesis inside a title is neither found as a
# call nor counted while matching a real call's parentheses. A doubled quote
# inside a string is an escaped quote, as in SAS.
.sas_mask_strings <- function(text) {
  chars <- strsplit(text, "", fixed = TRUE)[[1L]]
  quote <- ""
  j <- 1L
  while (j <= length(chars)) {
    char <- chars[[j]]
    if (!nzchar(quote)) {
      if (char %in% c("'", '"')) quote <- char
    } else if (char == quote) {
      if (j < length(chars) && chars[[j + 1L]] == quote) {
        chars[[j]] <- " "
        chars[[j + 1L]] <- " "
        j <- j + 1L
      } else {
        quote <- ""
      }
    } else if (char != "\n") {
      chars[[j]] <- " "
    }
    j <- j + 1L
  }
  paste(chars, collapse = "")
}

# Blank a %str()/%nrstr()/%quote()/%nrquote()/%bquote()/%nrbquote()/%superq()
# macro-quoted span with same-length filler, keeping newlines so offsets and
# line numbers are unaffected. A macro name inside SAS macro quoting is text,
# not a call (the same reasoning `.sas_mask_strings` applies to quoted
# strings), so it must not be found by the call search below.
.sas_mask_macro_quote <- function(text) {
  matches <- gregexpr(.sas_macro_quote, text, perl = TRUE)[[1L]]
  if (matches[[1L]] == -1L) return(text)
  lengths <- attr(matches, "match.length")
  for (i in seq_along(matches)) {
    start <- matches[[i]]
    end <- start + lengths[[i]] - 1L
    span <- substr(text, start, end)
    substr(text, start, end) <- gsub("[^\n]", " ", span)
  }
  text
}

.sas_calls <- function(lines, name) {
  masked <- .sas_mask_comments(lines)
  source <- paste(lines, collapse = "\n")
  scan_text <- .sas_mask_strings(paste(masked, collapse = "\n"))
  scan_text <- .sas_mask_macro_quote(scan_text)
  pattern <- paste0("(?i)%", name, "[[:space:]]*\\(")
  starts <- gregexpr(pattern, scan_text, perl = TRUE)[[1L]]

  if (starts[[1L]] == -1L) {
    return(list())
  }

  lengths <- attr(starts, "match.length")
  line_starts <- cumsum(c(1L, nchar(lines) + 1L))
  calls <- list()

  for (i in seq_along(starts)) {
    open <- starts[[i]] + lengths[[i]] - 1L
    depth <- 0L
    close <- NA_integer_

    for (j in seq.int(open, nchar(scan_text))) {
      char <- substr(scan_text, j, j)
      if (char == "(") {
        depth <- depth + 1L
      } else if (char == ")") {
        depth <- depth - 1L
        if (depth == 0L) {
          close <- j
          break
        }
      }
    }

    if (!is.na(close)) {
      calls[[length(calls) + 1L]] <- list(
        start = findInterval(starts[[i]], line_starts),
        end = findInterval(close, line_starts),
        text = substr(source, starts[[i]], close),
        from = starts[[i]],
        to = close
      )
    }
  }

  calls
}

.sas_arguments <- function(call) {
  source <- paste(call, collapse = "\n")
  macro <- regexpr("^[[:space:]]*%[^[:space:](]+[[:space:]]*\\(", source, perl = TRUE)
  open <- if (macro[[1L]] > 0L) {
    macro[[1L]] + attr(macro, "match.length") - 1L
  } else {
    -1L
  }

  if (open > 0L) {
    chars <- strsplit(source, "", fixed = TRUE)[[1L]]
    depth <- 0L
    close <- NA_integer_
    for (i in seq.int(open, length(chars))) {
      if (chars[[i]] == "(") {
        depth <- depth + 1L
      } else if (chars[[i]] == ")") {
        depth <- depth - 1L
        if (depth == 0L) {
          close <- i
          break
        }
      }
    }
    source <- substr(source, open + 1L, close - 1L)
  }

  masked <- .sas_mask_comments(source)
  chars <- strsplit(masked, "", fixed = TRUE)[[1L]]
  depth <- 0L
  starts <- 1L
  pieces <- character()

  for (i in seq_along(chars)) {
    if (chars[[i]] == "(") {
      depth <- depth + 1L
    } else if (chars[[i]] == ")") {
      depth <- depth - 1L
    } else if (chars[[i]] == "," && depth == 0L) {
      pieces <- c(pieces, substr(source, starts, i - 1L))
      starts <- i + 1L
    }
  }
  pieces <- c(pieces, substr(source, starts, nchar(source)))

  arguments <- list()
  for (piece in pieces) {
    equals <- regexpr("=", piece, fixed = TRUE)[[1L]]
    if (equals > 0L) {
      key <- tolower(trimws(substr(piece, 1L, equals - 1L)))
      arguments[[key]] <- trimws(substr(piece, equals + 1L, nchar(piece)))
    }
  }

  arguments
}

.sas_grouped_vars <- function(text) {
  source <- paste(text, collapse = "\n")
  starts <- gregexpr("(?s)/\\*.*?\\*/", source, perl = TRUE)[[1L]]

  if (starts[[1L]] == -1L) {
    return(stats::setNames(list(), character()))
  }

  lengths <- attr(starts, "match.length")
  headings <- vapply(
    seq_along(starts),
    function(i) {
      comment <- substr(source, starts[[i]], starts[[i]] + lengths[[i]] - 1L)
      trimws(sub("\\*/$", "", sub("^/\\*", "", comment)))
    },
    character(1L)
  )

  if (any(!nzchar(headings))) {
    stop("SAS variable-list group headings must not be empty.", call. = FALSE)
  }
  if (anyDuplicated(headings)) {
    stop("SAS variable-list group headings must be unique.", call. = FALSE)
  }

  variables <- lapply(seq_along(starts), function(i) {
    segment_start <- starts[[i]] + lengths[[i]]
    segment_end <- if (i == length(starts)) {
      nchar(source)
    } else {
      starts[[i + 1L]] - 1L
    }
    segment <- trimws(substr(source, segment_start, segment_end))
    if (!nzchar(segment)) {
      return(character())
    }
    strsplit(segment, "[[:space:]]+", perl = TRUE)[[1L]]
  })

  stats::setNames(variables, headings)
}

.sas_log_findings <- function(lines, path = NA_character_) {
  lines <- as.character(lines)
  note_pattern <- paste0(
    "^[[:space:]]*NOTE:.*([0-9][0-9,]*[[:space:]]+observations?|",
    "observations?[[:space:]]+(read|created|written|deleted|added))"
  )
  severity <- ifelse(
    grepl("^[[:space:]]*ERROR(?:[[:space:]]+[0-9]+-[0-9]+)?:", lines, ignore.case = TRUE, perl = TRUE),
    "error",
    ifelse(
      grepl("^[[:space:]]*WARNING:", lines, ignore.case = TRUE),
      "warning",
      ifelse(
        grepl(note_pattern, lines, ignore.case = TRUE),
        "note",
        NA_character_
      )
    )
  )
  keep <- !is.na(severity)
  messages <- lines[keep]
  capture <- function(pattern, group) {
    matches <- regmatches(messages, regexec(pattern, messages, ignore.case = TRUE, perl = TRUE))
    vapply(matches, function(x) if (length(x) > group) x[[group + 1L]] else NA_character_, character(1L))
  }
  count <- "([0-9]+(?:,[0-9]{3})*)"
  read_pattern <- paste0("^[[:space:]]*NOTE:[[:space:]]+There (?:were|was) ", count,
                         " observations? (?:read|created|written|deleted|added)\\b")
  dataset_pattern <- paste0("^[[:space:]]*NOTE:[[:space:]]+The data set [^[:space:]]+ has ", count,
                            " observations? and ", count, " variables?\\b")
  # Only complete recognized count prefixes supply numeric facts. Numbers
  # elsewhere in a diagnostic may be observation values or identifiers.
  observations <- as.numeric(gsub(",", "", capture(read_pattern, 1L), fixed = TRUE))
  dataset_counts <- as.numeric(gsub(",", "", capture(dataset_pattern, 1L), fixed = TRUE))
  observations[is.na(observations)] <- dataset_counts[is.na(observations)]

  data.frame(
    line = which(keep),
    severity = unname(severity[keep]),
    category = ifelse(severity[keep] == "note", "observation_note", paste0("sas_", severity[keep])),
    error_code = capture("^[[:space:]]*ERROR[[:space:]]+([0-9]+-[0-9]+):", 1L),
    observations = observations,
    variables = as.numeric(gsub(",", "", capture(dataset_pattern, 2L), fixed = TRUE)),
    path = rep(unname(path), sum(keep)),
    text = rep("SAS log message content withheld; review the source locally.", sum(keep)),
    stringsAsFactors = FALSE
  )
}

.listing_facts <- function(lines) {
  lines <- as.character(lines)
  keep <- nzchar(trimws(lines))

  # Listings can interleave aggregate tables and patient observations. Without
  # a verified table schema, retain locations only, never arbitrary cell text.
  data.frame(
    line = which(keep),
    text = rep("Nonblank listing line; content withheld. Review the source locally.", sum(keep)),
    stringsAsFactors = FALSE
  )
}

# The report masks source one line at a time, so a string literal spanning
# lines would leave its middle lines unmasked. This masks each literal's
# contents across lines first, keeping the line count and both quotes: a
# later per-line pass then sees, at worst, a quote that does not close.
.sas_mask_literals <- function(lines) {
  if (!length(lines)) return(lines)
  joined <- paste(lines, collapse = "\n")
  hits <- gregexpr("'(?:[^']|'')*'|\"(?:[^\"]|\"\")*\"", joined, perl = TRUE)
  regmatches(joined, hits) <- lapply(regmatches(joined, hits), function(m) {
    quote <- substr(m, 1L, 1L)
    breaks <- lengths(regmatches(m, gregexpr("\n", m, fixed = TRUE)))
    paste0(quote, "[string]", strrep("\n", breaks), quote)
  })
  out <- strsplit(joined, "\n", fixed = TRUE)[[1L]]
  length(out) <- length(lines)
  out[is.na(out)] <- ""
  out
}

# Where a job's macro comes from. `raw` is the job's lines, lowercased, with
# comments masked and string literals kept, since the paths are literals.
# `macros` are the macro names; `files` the library files that define the
# canonical macro and `variants` the other library files that define it too, as
# regular expressions; `in_call` marks the lines a read call covers, and
# `last_line` is the line of the last read call: code after it cannot change
# the macro the calls ran.
#
# Only the server library's own file is trusted: a study's copy of the macro,
# wherever it sits, or the library's variants beside it, may change a default
# or the calculation. Returns list(include, study), each one flag per line.
# `include` marks a line whose every statement brings in the library's file --
# a FILENAME naming it or the library directory, an %INC of that path, of such
# a fileref assigned before it or of its members, one source to a statement --
# or is OPTIONS SOURCE2, so it can be ignored. `study` marks, up to
# `last_line`, anything after which the macro the calls run is not known to be
# the library's: an %INC of anything but the library's files, or of a variant;
# a %MACRO definition of one of the macros; a FILENAME that points a trusted
# fileref elsewhere or clears it; and a SASAUTOS=, MSTORED or SASMSTORE=
# setting, which may find a compiled or autocall copy. An %INC of another
# library file, hazpred say, cannot define the macro and is left to the
# converter like any other line.
.sas_macro_source <- function(raw, macros, files, variants, in_call = rep(FALSE, length(raw)),
                              last_line = length(raw)) {
  stem <- paste(macros, collapse = "|")
  home <- "['\"]/programs/apps/sas/macro[.]library"
  dir <- paste0(home, "/?['\"]")
  file <- paste0("(", paste(files, collapse = "|"), ")([.]sas)?")
  variant <- if (length(variants)) paste0("(", paste(variants, collapse = "|"), ")([.]sas)?") else "(?!)"
  library <- paste0(home, "/", file, "['\"]")
  any_file <- paste0(home, "/[^'\"/]+['\"]")
  # Statements are read across lines, so one split over two lines, or written
  # after %THEN, is still seen. Keywords are read with string literals masked,
  # so text in a TITLE or PUT is not taken for a statement; paths, unmasked.
  joined <- paste(raw, collapse = "\n")
  chars <- strsplit(joined, "", fixed = TRUE)[[1L]]
  line_of <- 1L + c(0L, cumsum(chars == "\n"))[seq_along(chars)]
  masked <- .sas_mask_strings(joined)
  ends <- c(which(strsplit(masked, "", fixed = TRUE)[[1L]] == ";"), length(chars) + 1L)
  starts <- c(1L, utils::head(ends, -1L) + 1L)
  statements <- substring(joined, starts, ends - 1L)
  keywords <- trimws(substring(masked, starts, ends - 1L))
  # A statement starts at its first word, not at the line break before it.
  lead <- nchar(statements) - nchar(sub("^\\s+", "", statements))
  statements <- trimws(statements)
  first <- line_of[pmin(starts + lead, length(chars))]
  last <- line_of[pmin(ends, length(chars))]
  index <- seq_along(statements)
  # The filerefs a FILENAME statement assigns to `target`, each with the
  # statement that first does so.
  assigned <- function(target) {
    at <- grep(paste0("^filename\\s+[a-z_][a-z0-9_]*\\s+", target, "(\\s[^;]*)?$"), statements)
    refs <- sub("^filename\\s+([a-z_][a-z0-9_]*).*$", "\\1", statements[at])
    at[!duplicated(refs)] |> stats::setNames(refs[!duplicated(refs)])
  }
  alternation <- function(refs) if (length(refs)) paste(names(refs), collapse = "|") else "(?!)"
  refs <- assigned(library)
  dirs <- assigned(dir)
  # A fileref read before the FILENAME that points it at the library may name
  # anything, so only a later %INC of it is trusted.
  after <- function(pattern, refs) {
    hit <- regmatches(statements, regexec(pattern, statements, perl = TRUE))
    vapply(index, function(i) {
      ref <- if (length(hit[[i]]) > 1L) hit[[i]][[2L]] else ""
      nzchar(ref) && ref %in% names(refs) && i > refs[[ref]]
    }, logical(1L))
  }
  option <- "(\\s*/[^;]*)?$"
  inc <- "^%inc(?:lude)?(?:\\s+|(?=['\"]))"
  brings <- grepl(paste0("^filename\\s+[a-z_][a-z0-9_]*\\s+(", library, "|", dir, ")(\\s[^;]*)?$"), statements) |
    grepl(paste0(inc, library, option), statements, perl = TRUE) |
    after(paste0(inc, "(", alternation(refs), ")", option), refs) |
    after(paste0(inc, "(", alternation(dirs), ")\\s*\\(\\s*", file, "(\\s*,\\s*", file, ")*\\s*\\)", option), dirs)
  quiet <- grepl("^options\\s+(no)?source2?$", statements)
  include <- vapply(seq_along(raw), function(l) {
    on <- nzchar(statements) & first <= l & last >= l
    any(brings & on) && all((brings | quiet)[on])
  }, logical(1L)) & !in_call
  # Another library file cannot define the macro unless it is a variant.
  others <- assigned(any_file)
  others <- others[!grepl(paste0(home, "/", variant, "['\"]"), statements[others], perl = TRUE)]
  member <- "[a-z_][a-z0-9_.]*"
  elsewhere <- (grepl(paste0(inc, any_file, option), statements, perl = TRUE) |
                  after(paste0(inc, "(", alternation(others), ")", option), others) |
                  after(paste0(inc, "(", alternation(dirs), ")\\s*\\(\\s*", member, "(\\s*,\\s*", member, ")*\\s*\\)",
                               option), dirs)) &
    !grepl(paste0(home, "/", variant, "['\"]"), statements, perl = TRUE) &
    !grepl(paste0("[(,]\\s*", variant, "\\s*[,)]"), statements, perl = TRUE)
  study <- (grepl("(^|%then\\s+|%else\\s+|%do\\s+)%inc(lude)?\\b", keywords) & !brings & !elsewhere) |
    grepl(paste0("%macro\\s+(", stem, ")\\b"), keywords) | grepl("^options\\b.*\\b(sasautos|mstored|sasmstore)\\b", keywords) |
    # A trusted fileref pointed elsewhere, or cleared, may bring in anything.
    (grepl(paste0("^filename\\s+(", alternation(c(refs, dirs)), ")\\b"), statements, perl = TRUE) & !brings)
  study <- study & first <= last_line
  list(include = include, study = vapply(seq_along(raw), function(l) any(study & first <= l & last >= l), logical(1L)))
}

# The statements of one %PLOT call, the house PostScript plot macro the ac and hp jobs draw their figures
# with. Its argument is a run of statements, each a name and its options and each closed by `end;`:
#   %plot(labelx l="Years", end; axisx order=(0 to 15 by 5), end; tuple set=plout, x=iv_dead, end;)
# Returns a list of list(name, args), in source order, `args` as .sas_arguments() reads them. An `end`
# inside a quoted label or a parenthesized value does not close a statement.
.sas_plot_statements <- function(call) {
  source <- paste(call, collapse = "\n")
  open <- regexpr("(", source, fixed = TRUE)[[1L]]
  body <- substr(source, open + 1L, nchar(source) - 1L)
  scan <- .sas_mask_strings(body)
  chars <- strsplit(scan, "", fixed = TRUE)[[1L]]
  depth <- cumsum((chars == "(") - (chars == ")"))
  ends <- gregexpr("(?i)(?<![a-z0-9_])end\\s*;", scan, perl = TRUE)[[1L]]
  ends <- if (ends[[1L]] < 0L) integer() else ends[depth[ends] == 0L]
  from <- c(1L, ends + attr(regexpr("(?i)end\\s*;", substring(scan, ends), perl = TRUE), "match.length"))
  to <- c(ends - 1L, nchar(body))
  out <- list()
  for (k in seq_along(from)) {
    statement <- trimws(substr(body, from[[k]], to[[k]]))
    statement <- sub(",\\s*$", "", statement)
    if (!nzchar(statement)) next
    name <- tolower(sub("^([A-Za-z_][A-Za-z0-9_]*).*$", "\\1", statement))
    rest <- trimws(substr(statement, nchar(name) + 1L, nchar(statement)))
    out[[length(out) + 1L]] <- list(name = name, args = .sas_plot_options(rest))
  }
  out
}

# A %PLOT statement's options, `key=value` split at commas outside quotes and parentheses, so a title such
# as l="Years, after repair" stays whole. Keys are lower case, as SAS reads them either way.
.sas_plot_options <- function(text) {
  if (!nzchar(text)) return(list())
  chars <- strsplit(.sas_mask_strings(text), "", fixed = TRUE)[[1L]]
  depth <- cumsum((chars == "(") - (chars == ")"))
  cuts <- which(chars == "," & depth == 0L)
  pieces <- trimws(substring(text, c(1L, cuts + 1L), c(cuts - 1L, nchar(text))))
  pieces <- pieces[grepl("=", pieces, fixed = TRUE)]
  stats::setNames(as.list(trimws(sub("^[^=]*=", "", pieces))), tolower(trimws(sub("=.*$", "", pieces))))
}

# Whether `var` of `dataset` reaches a %PLOT unchanged from the step that produced it, judged on `text`
# (one string, lower case, comments masked) between offsets `from` and `to`. This is a whitelist, not a list
# of rescale spellings. Between the producer and the %PLOT the span may hold only:
#   * DATA steps that do not write `dataset`, or write it reading only `set dataset;`, with no dataset
#     options, no RENAME, ARRAY or INPUT, and no assignment to `var`;
#   * PROC steps whose every mention of `dataset` is `data=dataset`, with no OUT=, BASE=, MODIFY, RENAME or
#     APPEND (PROC SORT DATA= reorders it and is fine; PROC DATASETS MODIFY or PROC APPEND BASE= is not);
#   * global statements such as TITLE or OPTIONS, which write no data.
# Any macro call or reference (% or &) declines: a macro can remake anything. The caller masks comments
# and string literals first, keeping offsets, so a quoted "data ..." or '(%)' is neither a step nor a macro.
# Returns NULL when the unit is proved, or the reason it is not.
.sas_unchanged <- function(text, dataset, var, from, to) {
  if (!grepl("^[a-z_][a-z0-9_]*$", dataset) || !grepl("^[a-z_][a-z0-9_]*$", var)) {
    return("the plotted dataset or variable is not a plain name")
  }
  if (to < from) return(NULL)
  span <- substr(text, from, to)
  # The dataset as a step may name it: bare, or after any libref (work.p_plot is p_plot), so a writer cannot
  # hide behind a libref. Only bare or WORK. is the dataset itself where a step must read or write just it.
  any_lib <- paste0("(?:[a-z_][a-z0-9_]*\\.)?", dataset)
  own <- paste0("(?:work\\.)?", dataset)
  if (grepl("[%&]", span)) return("a macro call or reference may remake the data")
  # Code that names a dataset inside a string, which the caller masked: a name literal ('p_plot'n), generated
  # code (CALL EXECUTE, DOSUB, DOSUBL) or a hash object's output(dataset: ...).
  if (grepl("['\"]n\\b|\\bcall\\s+execute\\b|\\bdosubl?\\b|\\.\\s*output\\s*\\(", span, perl = TRUE)) {
    return("a name literal, CALL EXECUTE, DOSUB(L) or hash OUTPUT may write the data")
  }
  # PROC SORT DATA=ds OUT=ds, with no dataset options, only reorders or drops duplicate rows, so its OUT= is
  # blanked. Not other PROCs: MEANS, STANDARD, RANK or TRANSPOSE with OUT=ds replace or rescale the data.
  sorts <- gregexpr("(?:^|;)\\s*\\Kproc\\s+sort\\b[^;]*", span, perl = TRUE)[[1L]]
  same <- paste0("\\s*=\\s*", own, "\\b(?!\\s*[(.])")
  for (k in seq_along(sorts[sorts > 0L])) {
    statement <- substr(span, sorts[[k]], sorts[[k]] + attr(sorts, "match.length")[[k]] - 1L)
    in_place <- lengths(regmatches(statement, gregexpr("\\b(data|out)\\s*=", statement, perl = TRUE))) == 2L &&
      grepl(paste0("\\bdata", same), statement, perl = TRUE) && grepl(paste0("\\bout", same), statement, perl = TRUE)
    if (in_place) {
      kept <- gsub(paste0("\\bout", same), "", statement, perl = TRUE)
      substr(span, sorts[[k]], sorts[[k]] + nchar(statement) - 1L) <- formatC(kept, width = -nchar(statement))
    }
  }
  if (grepl(paste0("\\bout\\s*=\\s*", any_lib, "\\b"), span, perl = TRUE)) {
    return(paste("another step writes", dataset, "again"))
  }
  if (grepl(paste0("\\b(table|into)\\s+", any_lib, "\\b"), span, perl = TRUE)) return(paste("PROC SQL makes", dataset))
  # A step starts only where a statement does: a variable named PROC or DATA (if proc then ...; keep data ...)
  # is not a step, and splitting there would leave the rest of the step unread.
  starts <- gregexpr("(?:^|;)\\s*\\K(data|proc)\\s+[a-z_]", span, perl = TRUE)[[1L]]
  if (starts[[1L]] == -1L) return(NULL)
  bounds <- c(starts, nchar(span) + 1L)
  mention <- paste0("(^|[^a-z0-9_])", dataset, "($|[^a-z0-9_])")
  for (i in seq_along(starts)) {
    step <- substr(span, bounds[[i]], bounds[[i + 1L]] - 1L)
    if (startsWith(step, "proc")) {
      if (!grepl(mention, step, perl = TRUE)) next
      as_input <- gsub(paste0("\\bdata\\s*=\\s*", any_lib, "\\b"), " ", step, perl = TRUE)
      if (grepl(mention, as_input, perl = TRUE) || grepl("\\b(out|base)\\s*=|\\b(modify|rename|append)\\b", step, perl = TRUE)) {
        return(paste("a PROC step may modify", dataset, "in place"))
      }
      next
    }
    head_end <- regexpr(";", step, fixed = TRUE)
    head <- if (head_end > 0L) substr(step, 1L, head_end) else step
    # A DATA step that names the dataset in its head, bare or as WORK., is examined; perm.p_plot is another dataset.
    if (!grepl(paste0("(^|[^a-z0-9_.])", own, "($|[^a-z0-9_])"), sub("^data", "", head), perl = TRUE)) next
    body <- if (head_end > 0L) substr(step, head_end + 1L, nchar(step)) else ""
    plain_head <- grepl(paste0("^data\\s+", own, "\\s*;$"), head, perl = TRUE)
    reads <- regmatches(body, gregexpr("\\b(set|merge|update|modify)\\b[^;]*;", body, perl = TRUE))[[1L]]
    reads_itself <- length(reads) == 1L && grepl(paste0("^set\\s+", own, "\\s*;$"), reads[[1L]], perl = TRUE)
    if (!plain_head || !reads_itself || grepl("\\b(rename|array|input)\\b", body, perl = TRUE)) {
      return(paste("a DATA step remakes", dataset, "from another dataset, with options, or with a RENAME, ARRAY or INPUT"))
    }
    if (grepl(paste0("(^|[^a-z0-9_.])", var, "\\s*="), body, perl = TRUE)) return(paste("a DATA step assigns", var, "in", dataset))
  }
  NULL
}

# The datasets a %KAPLAN call writes, from the macro's source: its OUT= (`out`, NA for none, which is the
# macro's default EVENT) and its scratch datasets. A caller blanks a %KAPLAN call that writes none of these
# under the plotted dataset's name, so .sas_unchanged() does not read it as an unknown macro.
.sas_kaplan_writes <- function(out) {
  out <- tolower(trimws(out))
  c(if (is.na(out) || !nzchar(out)) "event" else out, "_refine_", "outtest", "s1", "nset", "basic", "basic1",
    "kaplan", "print", "plot")
}
