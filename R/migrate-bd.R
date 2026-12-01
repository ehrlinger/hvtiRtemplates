# The bd converter. A SAS build job cuts its cohort from the master with
# `if <condition> then delete;` in the DATA step that SETs the master. Those
# conditions become EXCLUDE rules. A SAS comparison is never missing: a
# missing value compares lower than every number. So each comparison is
# written to give the SAS answer, TRUE or FALSE, for every row; a literal port
# gives NA for a missing value, which build_cohort() keeps, and so keeps rows
# the SAS job deleted. See dev/specs/2026-12-01-bd-converter-design.md.

.bd_months <- c(jan = 1L, feb = 2L, mar = 3L, apr = 4L, may = 5L, jun = 6L, jul = 7L, aug = 8L, sep = 9L,
                oct = 10L, nov = 11L, dec = 12L)
.bd_mnemonics <- c(lt = "<", le = "<=", gt = ">", ge = ">=", eq = "=", ne = "ne")

# The tokens of a SAS condition, or NULL when it holds anything the
# translator does not read. Each token is list(type, value): name, number,
# string, date, missing, op, not, and, or, in, lparen, rparen, comma.
.bd_tokens <- function(x) {
  tokens <- list()
  tok <- function(type, value = "") list(type = type, value = value)
  i <- 1L
  n <- nchar(x)
  while (i <= n) {
    rest <- substr(x, i, n)
    m <- function(pattern) {
      hit <- regmatches(rest, regexpr(pattern, rest, perl = TRUE))
      if (length(hit)) hit else NULL
    }
    if (!is.null(hit <- m("^\\s+"))) {
      i <- i + nchar(hit)
      next
    }
    if (!is.null(hit <- m("^'(?:[^']|'')*'[dD](?![A-Za-z0-9_])|^\"(?:[^\"]|\"\")*\"[dD](?![A-Za-z0-9_])"))) {
      tokens[[length(tokens) + 1L]] <- tok("date", substr(hit, 2L, nchar(hit) - 2L))
    } else if (!is.null(hit <- m("^'(?:[^']|'')*'(?![A-Za-z0-9_])"))) {
      tokens[[length(tokens) + 1L]] <- tok("string", gsub("''", "'", substr(hit, 2L, nchar(hit) - 1L), fixed = TRUE))
    } else if (!is.null(hit <- m("^\"(?:[^\"]|\"\")*\"(?![A-Za-z0-9_])"))) {
      tokens[[length(tokens) + 1L]] <- tok("string", gsub("\"\"", "\"", substr(hit, 2L, nchar(hit) - 1L), fixed = TRUE))
    } else if (!is.null(hit <- m("^-?(?:[0-9]++(?:\\.[0-9]*+)?|\\.[0-9]++)(?:[eE][-+]?[0-9]++)?+(?![A-Za-z0-9_.])"))) {
      tokens[[length(tokens) + 1L]] <- tok("number", hit)
    } else if (!is.null(hit <- m("^\\.(?![A-Za-z0-9_])"))) {
      tokens[[length(tokens) + 1L]] <- tok("missing")
    } else if (!is.null(hit <- m("^[A-Za-z_][A-Za-z0-9_]*+(?![.&%])"))) {
      word <- tolower(hit)
      if (word %in% names(.bd_mnemonics)) {
        tokens[[length(tokens) + 1L]] <- tok("op", .bd_mnemonics[[word]])
      } else if (word %in% c("and", "or", "not", "in")) {
        tokens[[length(tokens) + 1L]] <- tok(word)
      } else if (startsWith(word, "_") || !identical(make.names(word), word)) {
        # _N_ and _ERROR_ are SAS's, not columns, and a name R reserves
        # cannot be written bare.
        return(NULL)
      } else {
        tokens[[length(tokens) + 1L]] <- tok("name", word)
      }
    } else if (!is.null(hit <- m("^(?:<=|>=|\\^=|~=|=|<|>)"))) {
      tokens[[length(tokens) + 1L]] <- tok("op", if (hit %in% c("^=", "~=")) "ne" else hit)
    } else if (grepl("^&[A-Za-z_]", rest)) {
      # A macro variable, whose value the converter cannot know.
      return(NULL)
    } else if (!is.null(hit <- m("^[&|^~(),]"))) {
      symbol <- c("&" = "and", "|" = "or", "^" = "not", "~" = "not", "(" = "lparen", ")" = "rparen", "," = "comma")
      tokens[[length(tokens) + 1L]] <- tok(symbol[[hit]])
    } else {
      return(NULL)
    }
    i <- i + nchar(hit)
  }
  tokens
}

# A literal token as R source, or NULL: a number as written, a string quoted,
# a date literal as.Date(), with a four-digit year.
.bd_literal <- function(tok) {
  switch(tok$type,
    number = tok$value,
    string = encodeString(sub("\\s+$", "", tok$value), quote = '"'),
    date = {
      parts <- regmatches(tolower(tok$value), regexec("^([0-9]{1,2})([a-z]{3})([0-9]{4})$", tolower(tok$value)))[[1L]]
      if (!length(parts) || !parts[[3L]] %in% names(.bd_months)) return(NULL)
      date <- sprintf("%s-%02d-%02d", parts[[4L]], .bd_months[[parts[[3L]]]], as.integer(parts[[2L]]))
      if (is.na(as.Date(date, optional = TRUE))) return(NULL)
      paste0("as.Date(\"", date, "\")")
    },
    NULL
  )
}

# One SAS comparison as R that is TRUE or FALSE for every row, as SAS's is.
# `column` is a lowercased name, `tok` the literal token, `op` one of < <= >
# >= = ne. NULL when SAS's answer has no exact R form.
.bd_comparison <- function(column, op, tok) {
  if (tok$type == "missing") {
    return(switch(op, "=" = paste0("is.na(", column, ")"), ne = paste0("!is.na(", column, ")"), NULL))
  }
  value <- .bd_literal(tok)
  if (is.null(value)) return(NULL)
  if (tok$type == "string") {
    # A blank string is SAS's character missing. SAS orders strings
    # blank-padded, which R does not, so only equality translates.
    if (!nzchar(trimws(tok$value))) value <- "c(NA, \"\")"
    return(switch(op, "=" = paste0(column, " %in% ", value), ne = paste0("!(", column, " %in% ", value, ")"), NULL))
  }
  switch(op,
    "=" = paste0(column, " %in% ", value),
    ne = paste0("!(", column, " %in% ", value, ")"),
    "<" = , "<=" = paste0("(is.na(", column, ") | ", column, " ", op, " ", value, ")"),
    ">" = , ">=" = paste0("(!is.na(", column, ") & ", column, " ", op, " ", value, ")")
  )
}

# A SAS condition as R source that is TRUE or FALSE for every row, as SAS's
# is, or NULL when any part of it does not translate exactly.
.bd_condition <- function(x) {
  tokens <- .bd_tokens(x)
  if (is.null(tokens) || !length(tokens)) return(NULL)
  at <- new.env()
  at$pos <- 1L
  peek <- function(k = 0L) if (at$pos + k <= length(tokens)) tokens[[at$pos + k]] else list(type = "end", value = "")
  take <- function() {
    tok <- peek()
    at$pos <- at$pos + 1L
    tok
  }
  fail <- function() stop("untranslatable", call. = FALSE)
  literal_types <- c("number", "string", "date", "missing")
  flip <- c("<" = ">", "<=" = ">=", ">" = "<", ">=" = "<=", "=" = "=", ne = "ne")
  in_list <- function(column, negate) {
    if (take()$type != "lparen") fail()
    values <- character()
    types <- character()
    repeat {
      tok <- take()
      if (!tok$type %in% c("number", "string", "date")) fail()
      value <- .bd_literal(tok)
      if (is.null(value)) fail()
      # A blank string is SAS's character missing, as in a comparison.
      if (tok$type == "string" && !nzchar(trimws(tok$value))) value <- "NA, \"\""
      values <- c(values, value)
      types <- c(types, tok$type)
      sep <- take()$type
      if (sep == "rparen") break
      if (sep != "comma") fail()
    }
    if (length(unique(types)) > 1L) fail()
    out <- paste0(column, " %in% c(", paste(values, collapse = ", "), ")")
    if (negate) paste0("!(", out, ")") else out
  }
  atom <- function() {
    tok <- peek()
    if (tok$type == "lparen") {
      take()
      inner <- or_expr()
      if (take()$type != "rparen") fail()
      return(paste0("(", inner, ")"))
    }
    if (tok$type == "name" && tok$value == "missing" && peek(1L)$type == "lparen") {
      take()
      take()
      column <- take()
      if (column$type != "name" || take()$type != "rparen") fail()
      return(paste0("(is.na(", column$value, ") | ", column$value, " %in% \"\")"))
    }
    if (tok$type == "name") {
      take()
      if (peek()$type == "in") {
        take()
        return(in_list(tok$value, FALSE))
      }
      if (peek()$type == "not" && peek(1L)$type == "in") {
        take()
        take()
        return(in_list(tok$value, TRUE))
      }
      op <- take()
      value <- take()
      if (op$type != "op" || !value$type %in% literal_types) fail()
      out <- .bd_comparison(tok$value, op$value, value)
      if (is.null(out)) fail()
      return(out)
    }
    if (tok$type %in% literal_types) {
      take()
      op <- take()
      column <- take()
      if (op$type != "op" || column$type != "name") fail()
      out <- .bd_comparison(column$value, flip[[op$value]], tok)
      if (is.null(out)) fail()
      return(out)
    }
    fail()
  }
  # SAS ranks NOT above a comparison, so `not age > 18` is `(not age) > 18`.
  # Only a NOT before a parenthesized group or missing() reads as R's !.
  not_expr <- function() {
    if (peek()$type == "not") {
      take()
      nxt <- peek()
      if (!(nxt$type == "lparen" || nxt$type == "not" || (nxt$type == "name" && nxt$value == "missing"))) fail()
      return(paste0("!", not_expr()))
    }
    atom()
  }
  and_expr <- function() {
    out <- not_expr()
    while (peek()$type == "and") {
      take()
      out <- paste(out, "&", not_expr())
    }
    out
  }
  or_expr <- function() {
    out <- and_expr()
    while (peek()$type == "or") {
      take()
      out <- paste(out, "|", and_expr())
    }
    out
  }
  tryCatch({
    value <- or_expr()
    if (peek()$type != "end") fail()
    value
  }, error = function(e) NULL)
}

# The columns a SAS condition reads, lowercased.
.bd_columns <- function(x) {
  tokens <- .bd_tokens(x)
  if (is.null(tokens)) return(character())
  names <- vapply(tokens, function(t) if (t$type == "name") t$value else "", "")
  calls <- c(vapply(tokens[-1L], `[[`, "", "type"), "end") == "lparen"
  unique(names[nzchar(names) & !(names == "missing" & calls)])
}

# Runs of whitespace as one space, outside quotes only: a string literal's
# spaces are its value.
.bd_squash <- function(x) {
  parts <- regmatches(x, gregexpr("'(?:[^']|'')*'|\"(?:[^\"]|\"\")*\"", x, perl = TRUE), invert = NA)[[1L]]
  outside <- seq_along(parts) %% 2L == 1L
  parts[outside] <- gsub("\\s+", " ", parts[outside])
  trimws(paste(parts, collapse = ""))
}

# The columns a statement may change, lowercased, or "*" when it may change
# any. Conditions are stripped first, so `if flag = 1 then age = 10` writes
# age. A statement that reads data or declares variables writes every name it
# holds, and an array element may be any column.
.bd_writes <- function(statement) {
  repeat {
    rest <- sub("^(else\\s+)?if\\b.*?\\bthen\\s+|^else\\s+", "", statement, perl = TRUE)
    if (identical(rest, statement)) break
    statement <- rest
  }
  if (grepl("^(retain|input|infile|call|length|attrib)\\b", statement)) {
    words <- regmatches(statement, gregexpr("\\b[a-z_][a-z0-9_]*\\b", statement))[[1L]]
    return(words[-1L])
  }
  # Another dataset read, an array or a RENAME statement may bring or change
  # any column.
  if (grepl("^(array|set|merge|update|modify|rename)\\b", statement)) return("*")
  target <- regmatches(statement, regexec("^([a-z_][a-z0-9_]*)\\s*([({\\[][^=]*)?(=|\\+)", statement))[[1L]]
  if (!length(target)) return(character())
  # An array element names the array, not the column it stands for.
  if (nzchar(target[[3L]])) "*" else target[[2L]]
}

# The statements of comment-masked SAS lines, split on semicolons outside
# quotes: the text, its first and last line, and the offset of its first
# character in the lines joined with newlines.
.bd_statements <- function(lines) {
  joined <- paste(lines, collapse = "\n")
  chars <- strsplit(joined, "", fixed = TRUE)[[1L]]
  line_of <- 1L + cumsum(c(0L, chars[-length(chars)] == "\n"))
  out <- data.frame(text = character(), first = integer(), last = integer(), offset = integer())
  add <- function(from, to, end = to) {
    if (to < from) return(out)
    piece <- chars[seq.int(from, to)]
    filled <- which(!piece %in% c(" ", "\t", "\n", "\r"))
    if (!length(filled)) return(out)
    rbind(out, data.frame(text = .bd_squash(paste(piece, collapse = "")),
                          first = line_of[[from + filled[[1L]] - 1L]],
                          last = line_of[[max(from + max(filled) - 1L, min(end, length(chars)))]],
                          offset = from + filled[[1L]] - 1L))
  }
  quote <- ""
  start <- 1L
  for (i in seq_along(chars)) {
    char <- chars[[i]]
    if (nzchar(quote)) {
      if (char == quote) quote <- ""
    } else if (char %in% c("'", "\"")) {
      quote <- char
    } else if (char == ";") {
      # The statement runs to its semicolon, which may sit on a line of its own.
      out <- add(start, i - 1L, i)
      start <- i + 1L
    }
  }
  add(start, length(chars))
}

.bd_reasons <- c(
  translated = "An `if ... then delete` of the master step, translated into an EXCLUDE rule.",
  untranslatable = paste(
    "An `if ... then delete` of the master step whose condition has no exact translation, or reads a column the",
    "step derives or renames before it, or follows an OUTPUT, RETURN or other jump; the job keeps it in EXCLUDE as a",
    "comment, marked EDIT:, to port by hand."
  ),
  dormant = "Inside a %MACRO definition, a %DO block or after %THEN or %ELSE, which may never run, so it was not read.",
  nested = paste(
    "A delete inside a DO block or after ELSE applies only under a further condition, so it was not translated;",
    "port it into EXCLUDE by hand."
  ),
  elsewhere = "A delete outside the DATA step that reads the master, so it was not translated.",
  subset = paste(
    "A subsetting IF or a WHERE in the master step, not translated in this version; its negation belongs in",
    "EXCLUDE."
  ),
  master = "Reads the SAS master; the job's MASTER names a parquet snapshot instead.",
  report = "Describes the dataset; the template's report replaces it.",
  libname = "A libname; the template finds the study's folders itself.",
  other = paste(
    "Not translated. Derived columns go in the derive chunk, the columns kept in KEEP, a cohort list in COHORT and",
    "the dataset's name in DATASET_ID."
  )
)

.migrate_bd <- function(evidence, template) {
  row <- function(line, text, reason) data.frame(line = as.integer(line), text = text, reason = rep(reason, length(line)))
  # DATALINES records are not code, and the report masks code: they are
  # blanked before anything reads the source, and listed as withheld.
  inline <- .sas_inline_data(evidence$source)
  code <- .sas_mask_comments(inline$source$text)
  text <- sub("\\s+$", "", .sas_mask_literals(code))
  withheld <- seq_along(text) %in% inline$withheld$line
  comment <- nzchar(trimws(evidence$source$text)) & !nzchar(trimws(text)) & !withheld
  text[comment] <- "[comment]"
  original <- function(name) {
    begin <- match(paste0("# MIGRATE-BEGIN: ", name), trimws(template))
    end <- match(paste0("# MIGRATE-END: ", name), trimws(template))
    template[seq.int(begin + 1L, end - 1L)]
  }

  st <- .bd_statements(code)
  low <- tolower(st$text)
  joined <- paste(code, collapse = "\n")
  n <- nrow(st)
  # Each statement's step, the kind of step, and its DO depth within it.
  step <- integer(n)
  head <- character(n)
  depth <- integer(n)
  current <- 0L
  current_head <- ""
  d <- 0L
  for (i in seq_len(n)) {
    if (grepl("^(data|proc)\\b", low[[i]])) {
      current <- i
      current_head <- low[[i]]
      d <- 0L
    }
    step[[i]] <- current
    head[[i]] <- current_head
    depth[[i]] <- d
    if (grepl("^(do|select)\\b|\\b(then|else|otherwise)\\s+do\\b|^when\\b.*\\)\\s*do\\b", low[[i]])) d <- d + 1L
    if (low[[i]] == "end") d <- max(0L, d - 1L)
    if (grepl("^(run|quit)$", low[[i]])) {
      current <- 0L
      current_head <- ""
    }
  }
  live <- !vapply(st$offset, function(at) .ac_conditional(joined, at), logical(1L))
  master_pattern <- "\\b[a-z_][a-z0-9_]*\\.built(_[a-z0-9_]+)?\\b"
  reads_master <- grepl("^set\\b", low) & grepl(master_pattern, low) & startsWith(head, "data")
  masters <- unique(step[reads_master])
  master <- if (length(masters) == 1L) masters else NA_integer_
  member <- if (is.na(master)) NA_character_ else regmatches(low[reads_master][[1L]], regexpr(master_pattern, low[reads_master][[1L]]))

  # A bare `delete;` inside a DO block is a delete under the block's condition.
  is_delete <- grepl("^(else\\s+)?if\\b.*\\bthen\\s+delete$|^else\\s+delete$", low) | (low == "delete" & depth > 0L)
  in_master <- !is.na(master) & step == master
  rule <- is_delete & in_master & live & depth == 0L & startsWith(low, "if")
  condition <- sub("^\\s*if\\s+(.*?)\\s+then\\s+delete\\s*$", "\\1", st$text, ignore.case = TRUE, perl = TRUE)
  # EXCLUDE runs on the master's columns before the derive chunk. A rule
  # reading a column the step may change or rename before it, even under a
  # condition, or following control flow that ends the row's pass early,
  # means something else there.
  writes <- lapply(low, .bd_writes)
  writes[reads_master] <- list(character())
  flow <- grepl("(^|\\b(then|else)\\s+)(output|return|goto|link|stop)\\b", low)
  renames <- grepl("\\brename\\s*=", low)
  translation <- rep(NA_character_, n)
  for (i in which(rule)) {
    before <- which(step == master & seq_len(n) < i)
    columns <- .bd_columns(condition[[i]])
    written <- unlist(writes[before])
    if ("*" %in% written || any(columns %in% written) || any(flow[before]) ||
          any(vapply(columns, function(col) any(renames[before] & grepl(paste0("\\b", col, "\\b"), low[before])), logical(1L)))) {
      next
    }
    r <- .bd_condition(condition[[i]])
    if (!is.null(r)) translation[[i]] <- r
  }

  # Each statement's class, assigned in rising priority: a later line wins.
  class <- rep("other", n)
  class[grepl("^libname\\b", low)] <- "libname"
  class[grepl("^proc\\s+(contents|means)\\b", head)] <- "report"
  class[reads_master] <- "master"
  class[in_master & (grepl("^if\\b", low) & !grepl("\\bthen\\b", low) | grepl("^where\\b", low))] <- "subset"
  class[is_delete] <- "elsewhere"
  class[is_delete & in_master] <- "nested"
  class[is_delete & !live] <- "dormant"
  class[rule] <- "untranslatable"
  class[rule & !is.na(translation)] <- "translated"
  kind <- ifelse(class == "translated", "translated", ifelse(class %in% c("master", "report", "libname"), "ignored", "unresolved"))

  # Each line takes the worst of the statements on it: unresolved, then
  # translated, then ignored.
  rank <- c(ignored = 1L, translated = 2L, unresolved = 3L)
  line_kind <- rep("", length(text))
  line_reason <- rep("", length(text))
  for (i in seq_len(n)) {
    for (l in seq.int(st$first[[i]], st$last[[i]])) {
      # On a tie, a specific reason replaces the generic one.
      if (!nzchar(line_kind[[l]]) || rank[[kind[[i]]]] > rank[[line_kind[[l]]]] ||
            (kind[[i]] == line_kind[[l]] && line_reason[[l]] == .bd_reasons[["other"]])) {
        line_kind[[l]] <- kind[[i]]
        line_reason[[l]] <- .bd_reasons[[class[[i]]]]
      }
    }
  }
  listed <- nzchar(trimws(text)) & !withheld & !comment
  pick <- function(k) which(listed & line_kind == k)
  report <- function(k) data.frame(line = pick(k), text = text[pick(k)], reason = line_reason[pick(k)])
  ignored <- rbind(row(which(comment), text[comment], "Comment."), report("ignored"))
  translated <- report("translated")
  unresolved <- report("unresolved")

  master_region <- original("bd-master")
  exclude_region <- original("bd-exclude")
  if (is.na(master)) {
    unresolved <- rbind(unresolved, row(NA_integer_, "SET", paste(
      if (length(masters)) "Several DATA steps read the master," else "No DATA step reads the master (a SET of <libref>.built),",
      "so EXCLUDE keeps the template's rule and its EDIT: marker."
    )))
  } else {
    at <- grep("^MASTER <-", master_region)
    master_region <- c(master_region[seq_len(at - 1L)],
                       paste0("# The SAS job read its master as ", member, ", through SET."),
                       master_region[seq.int(at, length(master_region))])
  }
  rules <- which(rule)
  if (!is.na(master) && !length(rules)) {
    unresolved <- rbind(unresolved, row(NA_integer_, "if ... then delete", paste(
      "The master step has no top-level `if ... then delete`, so EXCLUDE keeps the template's rule and its EDIT: marker."
    )))
  }
  if (length(rules)) {
    body <- character()
    last <- max(c(0L, which(!is.na(translation[rules]))))
    for (k in seq_along(rules)) {
      i <- rules[[k]]
      if (is.na(translation[[i]])) {
        body <- c(body, paste0("  # EDIT: port SAS rule ", k, " by hand: ", st$text[[i]], ";"))
      } else {
        body <- c(body, paste0("  # SAS: ", st$text[[i]], ";"),
                  paste0("  ", translation[[i]], " ~ \"SAS rule ", k, "\"", if (k < last) ","))
      }
    }
    exclude_region <- c(
      "# Who is excluded, in order, as condition ~ \"Reason\", migrated from the SAS job's `if ... then delete`.",
      "# EDIT: name each rule's reason. The SAS gives none, and the report prints it, so make it a category.",
      "# SAS never compares a missing value as missing: it is lower than every number. Each rule gives SAS's answer",
      "# for a missing value, so `age < 18` reads is.na(age) | age < 18. The SAS statement sits above its rule.",
      exclude_region[seq.int(2L, grep("^EXCLUDE <-", exclude_region) - 1L)],
      "EXCLUDE <- list(", body, ")"
    )
  }
  regions <- c("bd-master" = paste(master_region, collapse = "\n"), "bd-exclude" = paste(exclude_region, collapse = "\n"))
  tryCatch(parse(text = regions[["bd-exclude"]]), error = function(e) {
    stop("Generated bd-exclude region is not valid R: ", conditionMessage(e), call. = FALSE)
  })
  .sas_inline_result(list(regions = regions, translated = translated,
                          unresolved = unresolved[order(unresolved$line), ], ignored = ignored[order(ignored$line), ]),
                     inline)
}
