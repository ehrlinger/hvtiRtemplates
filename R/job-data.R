# The shared data step every template calls. See
# dev/specs/2026-09-29-template-data-contract-design.md for the design.

.job_identifier_names <- c("mrn", "emrn")

.resolve_job_id <- function(d, id) {
  if (!is.character(id) || length(id) != 1L || is.na(id) || !nzchar(id)) {
    stop("ID must name one column, such as \"ccfid\".", call. = FALSE)
  }
  if (id %in% names(d)) return(list(id = id, fallback = FALSE))
  same <- names(d)[tolower(names(d)) == tolower(id)]
  if (length(same)) return(list(id = same[[1L]], fallback = FALSE))
  if (identical(id, "ccfid")) {
    for (candidate in c("mrn", "emrn")) {
      hit <- names(d)[tolower(names(d)) == candidate]
      if (length(hit)) return(list(id = hit[[1L]], fallback = TRUE))
    }
    stop("This dataset has no ccfid, MRN or eMRN column. Name the patient identifier ",
         "in ID in edit-study-choices, for example ID <- \"randid\".",
         call. = FALSE)
  }
  stop("ID names a column this dataset does not have: ", id,
       ". Change ID in edit-study-choices.", call. = FALSE)
}

# hvtiRutilities::read_built() lowercases column names, so an explicit
# setting such as ID <- "MRN" names the column `mrn`.
.match_columns <- function(cols, present) {
  hit <- match(tolower(cols), tolower(present))
  ifelse(cols %in% present | is.na(hit), cols, present[hit])
}

# The same lowercasing makes a study choice typed as the source spells it, such as
# D_recovered, name no column, and an "unknown column" error alone does not say why
# (#724). This is the sentence a template's error adds: the column each name was
# meant for, or "" when no name differs from a column only in case. The choice
# still stops the job, so what the author typed is never rewritten.
.column_case_hint <- function(unknown, present) {
  meant <- present[match(tolower(unknown), tolower(present))]
  meant <- unique(meant[!is.na(meant)])
  if (!length(meant)) return("")
  # Only what read_built() lowercased is said to be read that way: a column kept in its own case is not.
  lead <- if (all(meant == tolower(meant))) "Column names are read in lowercase" else "Column names must match in case"
  paste0(" ", lead, ": did you mean ", paste0("\"", meant, "\"", collapse = ", "), "?")
}

# Direct identifiers no analysis job needs, matched on the whole column name
# ignoring case. ccfid, MRN, eMRN, masterid (masterid0, masterid1) and a Social
# Security number are dropped whatever the column holds. A patient name or contact detail is dropped only as
# text, so a 0/1 phone or email indicator, contact by that route, stays, whether
# it is held as numbers, text or a factor. Whole
# names only, so pt_mrn, surgeon_name_code and phone_followup stay. Dates and
# zip codes are not here: the EDA reads dates, and a build may need either.
.identifier_name_pattern <- paste0(
  "^(ccfid|e?mrn|master_?id[0-9]*|((pt|pat|patient)_?)?",
  "(ssn|soc_?sec(urity)?|social_?security)(_?(no|num|number))?)$"
)
# An SSN name with one qualifier after it, ssn_base, ssn_ssdi or ssn_num_base,
# since a build that links sources keeps one SSN per source. The qualifier may
# instead make it an indicator, ssn_missing or ssn_flag, so such a column stays
# when every value it holds is an indicator's. ssn_numeric_flag, two tokens on,
# is not matched.
.identifier_qualified_pattern <-
  "^((pt|pat|patient)_?)?(ssn|soc_?sec(urity)?|social_?security)(_?(no|num|number))?_[a-z0-9]+$"
.identifier_text_pattern <- paste0(
  "^(((pt|pat|patient)_?)?((first|last|middle|full|f|l|m)_?)?name|surname",
  "|addr(ess)?[0-9]?|street(_?address)?|((home|cell|work)_?)?phone(_?(no|num|number))?|telephone",
  "|e_?mail(_?address)?)$"
)
# Columns the value rule leaves alone: a raw SAS datetime counts seconds from
# 1960, so 1963 to 1991 falls among nine-digit numbers.
.date_name_pattern <- "(^|_)(dt|dttm|date|datetime|time|tm)($|_)|_dt$"

# A column of Social Security numbers under a name the patterns do not know:
# text written ###-##-####, with spaces or dots in place of the hyphens, or as
# nine digits, or whole numbers below 1e9 most of which have nine digits, since
# an SSN held as a number loses its leading zeros. Text with no digit, a blank or
# an UNK, is read as missing. It needs ten distinct values, so a short code
# column is not read as one.
.looks_like_ssn <- function(x) {
  if (is.factor(x)) x <- as.character(x)
  if (is.character(x)) x <- x[grepl("[0-9]", x)]
  seen <- unique(x[!is.na(x)])
  if (length(seen) < 10L) return(FALSE)
  if (is.character(seen)) {
    return(all(grepl("^([0-9]{3}([- .])[0-9]{2}\\2[0-9]{4}|[0-9]{9})$", trimws(seen), perl = TRUE)))
  }
  is.numeric(seen) && all(seen == floor(seen) & seen > 0 & seen < 1e9) && mean(seen >= 1e8) >= 0.5
}

# Every value an indicator's: 0/1, Y/N, yes/no or true/false, held as numbers,
# logicals, text or factor levels.
.is_indicator <- function(x) {
  seen <- unique(tolower(trimws(as.character(x[!is.na(x)]))))
  all(seen %in% c("0", "1", "y", "n", "yes", "no", "true", "false", "t", "f", ""))
}

# A name or contact column counts as text unless it is an indicator.
.is_identifier_text <- function(x) (is.character(x) || is.factor(x)) && !.is_indicator(x)

# The ID and any KEY column are kept whatever their name: a job keyed on ccfid
# under another ID still needs it. `identifiers` are the columns dropped for
# their name or values as an identifier number, whose values WHERE refuses too;
# a name or contact column is not among them.
.drop_identifiers <- function(d, id, key = character()) {
  others <- setdiff(names(d), c(id, key))
  is_text <- vapply(d[others], .is_identifier_text, logical(1L))
  qualified <- grepl(.identifier_qualified_pattern, others, ignore.case = TRUE)
  qualified[qualified] <- !vapply(d[others[qualified]], .is_indicator, logical(1L))
  numbers <- others[grepl(.identifier_name_pattern, others, ignore.case = TRUE) | qualified]
  by_name <- union(numbers, others[is_text & grepl(.identifier_text_pattern, others, ignore.case = TRUE)])
  rest <- setdiff(others, by_name)
  rest <- rest[!grepl(.date_name_pattern, rest, ignore.case = TRUE)]
  by_value <- rest[vapply(d[rest], .looks_like_ssn, logical(1L))]
  drop <- names(d)[names(d) %in% c(by_name, by_value)]
  list(data = d[setdiff(names(d), drop)], dropped = drop, by_value = by_value,
       identifiers = names(d)[names(d) %in% c(numbers, by_value)])
}

# The record's note for a column dropped by its values: its name alone gives no reason.
.ssn_notes <- function(by_value) {
  if (length(by_value)) {
    paste0("`", by_value, "` dropped: its values are shaped like Social Security numbers. ",
           "Drop the column in the build.")
  }
}

.where_conditions <- function(where) {
  if (is.null(where)) return(list())
  if (is.call(where) || is.name(where)) return(list(where))
  if (is.list(where) && length(where) &&
        all(vapply(where, function(x) is.call(x) || is.name(x),
                   logical(1L)))) {
    return(unname(where))
  }
  stop("WHERE must be NULL, one condition from quote(), or a list from ",
       "rlang::exprs().", call. = FALSE)
}

# A WHERE condition that mentions the ID or KEY columns is shown with its
# values replaced by <value>, so no identifier, key or date value reaches a
# report or a message. The exact text stays in the selection, to rebuild rows.
# TRUE/FALSE and NULL stay visible: they are part of the condition's shape,
# not a value read from the data. Any other atomic constant, including a
# Date or POSIXct inlined with `!!`, is a value and is masked.
.is_maskable_value <- function(e) is.atomic(e) && !is.null(e) && !is.logical(e)

# Functions that turn a string into a column reference, as get("ccfid") or
# eval(as.name("ccfid")) do, or that call a function named by a string, as
# do.call("get", ...) does. A condition calling one can reach any column under
# a name all.vars() does not see, so it is masked like one that uses .data, and
# the refusal below cannot tell which column it reaches.
.string_lookups <- c("get", "get0", "mget", "eval", "evalq", "as.name", "as.symbol", "sym", "parse", "str2lang",
                     "str2expression", "do.call", "match.fun", "Recall")

# The lookup functions themselves, so a call through another name bound to one
# (alias <- get) is read as that lookup.
.lookup_alias <- function(name, env) {
  fn <- get0(name, envir = env, mode = "function")
  if (is.null(fn)) return(NULL)
  lookups <- list(get = base::get, get0 = base::get0, mget = base::mget, eval = base::eval, evalq = base::evalq,
                  as.name = base::as.name, as.symbol = base::as.symbol, sym = rlang::sym, parse = base::parse,
                  str2lang = base::str2lang, str2expression = base::str2expression, do.call = base::do.call,
                  match.fun = base::match.fun, Recall = base::Recall)
  for (lookup in names(lookups)) if (identical(fn, lookups[[lookup]])) return(lookup)
  NULL
}

.is_string_lookup <- function(e) {
  if (!is.call(e)) return(FALSE)
  head <- e[[1L]]
  if (is.call(head)) {
    # pkg::fn names a function; any other call in call position computes one at
    # run time, as match.fun("get")("ccfid") does, so it is treated as a lookup.
    if (!(length(head) == 3L && (identical(head[[1L]], as.name("::")) || identical(head[[1L]], as.name(":::"))))) {
      return(TRUE)
    }
    head <- head[[3L]]
  }
  is.name(head) && as.character(head) %in% .string_lookups
}

.uses_string_lookup <- function(e) {
  if (!is.call(e)) return(FALSE)
  if (.is_string_lookup(e)) return(TRUE)
  for (i in seq_along(e)) if (!(is.name(e[[i]]) && !nzchar(as.character(e[[i]]))) && .uses_string_lookup(e[[i]])) return(TRUE)
  FALSE
}

# A condition that uses .data can reach any column, the ID included, through
# a string such as .data[["ccfid"]], which all.vars() does not see as a column,
# so it is masked as though it named the ID. The column named inside .data[[ ]]
# stays visible: it is the condition's shape, not a value.
.mask_condition <- function(x, cols, force = FALSE) {
  text <- if (is.character(x)) x else paste(deparse(x, width.cutoff = 500L), collapse = " ")
  expr <- if (is.character(x)) tryCatch(str2lang(x), error = function(e) NULL) else x
  vars <- tolower(all.vars(expr))
  if (is.null(expr) || !(force || ".data" %in% vars || length(intersect(vars, tolower(cols))) ||
                           .uses_string_lookup(expr))) {
    return(text)
  }
  mask <- function(e) {
    if (.is_pronoun_lookup(e, ".data")) return(e)
    if (is.call(e)) {
      # Testing e[[i]] in place, never binding it: an empty argument, as in
      # x[, 1], cannot be assigned to a variable.
      for (i in seq_along(e)[-1L]) {
        if (is.call(e[[i]]) || .is_maskable_value(e[[i]])) e[[i]] <- mask(e[[i]])
      }
      return(e)
    }
    if (.is_maskable_value(e)) return(as.name("<value>"))
    e
  }
  paste(deparse(mask(expr), width.cutoff = 500L, backtick = FALSE), collapse = " ")
}

.is_pronoun_lookup <- function(e, pronoun) {
  is.call(e) && length(e) == 3L && (identical(e[[1L]], as.name("$")) || identical(e[[1L]], as.name("[["))) &&
    identical(e[[2L]], as.name(pronoun))
}

# How to name an outside value that cannot be fixed into a condition.
.outside_kind <- function(value) {
  if (is.data.frame(value)) "a data frame" else if (is.environment(value)) "an environment" else
    if (isS4(value)) "an S4 object" else if (is.list(value)) "a list" else paste("of class", class(value)[[1L]])
}

# A condition is saved as text and re-evaluated by downstream jobs in another
# environment, so a value it takes from outside the data is fixed into it here:
# .env$x, .env[["x"]] and a bare symbol that is not a column of `cols` become
# the value of x in `env`, as rlang::eval_tidy() would find it. Every symbol in
# call position is left alone, as is a symbol found nowhere, so eval_tidy()
# still names it in its error, and so is a name whose value is a function. Only
# an atomic value, NULL, a symbol or a call is fixed in; a data frame, list,
# environment or S4 object stops (see value_of below).
.resolve_outside <- function(cond, cols, env) {
  value_of <- function(name) {
    if (!is.character(name) || length(name) != 1L || !exists(name, envir = env)) return(NULL)
    value <- get(name, envir = env)
    # A function name carries no data, so it is left as the name.
    if (is.function(value)) return(NULL)
    # Only a value or a piece of a condition can be fixed in. A data frame,
    # list, environment or S4 object would be saved whole, whatever columns it
    # holds (the ID included), so it stops, named but never printed.
    if (!(is.null(value) || (is.atomic(value) && !isS4(value)) || is.name(value) || is.call(value))) {
      stop("WHERE takes `", name, "` from outside the data, and it is ", .outside_kind(value), ", not a value. ",
           "A condition is saved as text, so `", name, "` would be saved whole; filter on a column of the data ",
           "instead.", call. = FALSE)
    }
    list(value)
  }
  walk <- function(e) {
    if (is.name(e)) {
      name <- as.character(e)
      if (name %in% c(cols, ".data", ".env")) return(e)
      value <- value_of(name)
      return(if (is.null(value)) e else value[[1L]])
    }
    if (!is.call(e)) return(e)
    if (.is_pronoun_lookup(e, ".env")) {
      value <- value_of(if (is.name(e[[3L]])) as.character(e[[3L]]) else e[[3L]])
      return(if (is.null(value)) e else value[[1L]])
    }
    # The right side of $, @ and :: names a field, not a variable; a formula or
    # function has its own scope.
    head <- e[[1L]]
    if (is.name(head) && as.character(head) %in% c("$", "@", "::", ":::", "~", "function")) return(e)
    # A function bound to a lookup under another name is written as that lookup.
    lookup <- if (is.name(head)) .lookup_alias(as.character(head), env)
    if (!is.null(lookup)) e[[1L]] <- as.name(lookup)
    for (i in seq_along(e)[-1L]) {
      # Tested in place, never bound: an empty argument, as in x[, 1], cannot
      # be assigned to a variable.
      if (is.name(e[[i]]) && !nzchar(as.character(e[[i]]))) next
      # Assigned through [ ], so a NULL value is kept rather than deleting the argument.
      e[i] <- list(walk(e[[i]]))
    }
    e
  }
  walk(cond)
}

# The recorded text of a condition, which a downstream job parses to rebuild the rows. The default 15
# significant digits keep a typed 0.1 readable, but can round a value fixed in from outside the data
# (1/3, a mean), so fall back to 17 digits when the short text does not read back to the same condition.
.condition_text <- function(cond) {
  text <- paste(deparse(cond, width.cutoff = 500L), collapse = " ")
  if (identical(str2lang(text), cond)) return(text)
  paste(deparse(cond, width.cutoff = 500L, control = c("keepNA", "keepInteger", "niceNames", "showAttributes",
                                                       "digits17")), collapse = " ")
}

.mask_conditions <- function(x, cols) vapply(as.character(x), .mask_condition, "", cols = cols, USE.NAMES = FALSE)

# The columns a condition names, for the refusal below, read from the condition
# after .resolve_outside() has fixed outside values into it. Unlike the masking,
# which hides the values of any condition that uses .data, this resolves
# .data$x and .data[["x"]] to x, so a filter on an ordinary column through .data
# is allowed. A remaining bare name is a column; the field after $ or @ (as in
# .env$x) is not, nor is a string outside .data[[ ]] (as in .env[["x"]]). Any
# other use of .data, and a string lookup such as get(), reaches a column that
# cannot be known here, and is reported as `opaque`.
.where_columns <- function(expr) {
  found <- character()
  opaque <- FALSE
  walk <- function(e) {
    if (.is_pronoun_lookup(e, ".data")) {
      index <- e[[3L]]
      if (identical(e[[1L]], as.name("$")) && (is.name(index) || is.character(index))) {
        found <<- c(found, as.character(index))
      } else if (is.character(index) && length(index) == 1L) {
        found <<- c(found, index)
      } else {
        opaque <<- TRUE
        walk(index)
      }
      return(invisible())
    }
    if (is.name(e)) {
      name <- as.character(e)
      if (identical(name, ".data")) opaque <<- TRUE else found <<- c(found, name)
      return(invisible())
    }
    if (!is.call(e)) return(invisible())
    if (.is_string_lookup(e)) opaque <<- TRUE
    head <- e[[1L]]
    if (is.name(head) && as.character(head) %in% c("$", "@")) return(walk(e[[2L]]))
    if (is.call(head)) walk(head)
    # Tested in place, never bound: an empty argument cannot be assigned.
    for (i in seq_along(e)[-1L]) if (!(is.name(e[[i]]) && !nzchar(as.character(e[[i]])))) walk(e[[i]])
    invisible()
  }
  walk(expr)
  list(columns = unique(found), opaque = opaque)
}

# Every condition's exact text is saved in the job's hand-off, so a condition on
# the patient identifier would put identifier values in the job's output. Each
# condition is checked, after outside values are fixed in and before any is
# evaluated, and the message shows only the masked text. `identifiers` are the
# ID and any MRN or eMRN column. The condition carries `shown` and `what`, so an
# upstream rebuild can say where the condition lives.
#
# Names cannot see an alias or a wrapper (f <- function(x) get(x)), nor a copy
# of the ID under another name, so the values are checked too: every constant
# in the resolved condition, literal or folded from constants (.where_foldable), as text,
# against the values of the ID, MRN and eMRN columns (`id_values`, a named list
# of their unique values as text). A value computed from a data column is not
# seen. `data_cols` and `env` are the data's columns and the condition's
# environment; the environment is only consulted to refuse folding a shadowed
# function, never to call one.
.refuse_identifier_where <- function(conditions, identifiers, cols, id_values = list(), data_cols = NULL,
                                     env = emptyenv()) {
  # Every name check runs before any value is computed, across all conditions.
  for (pass in c("names", "values")) for (cond in conditions) {
    named <- .where_columns(cond)
    reached <- if (pass == "names") identifiers[tolower(identifiers) %in% tolower(named$columns)] else character()
    opaque <- pass == "names" && named$opaque
    matched <- character()
    if (pass == "values" && length(id_values)) {
      constants <- .where_constants(cond, data_cols, env)
      constants <- constants[nchar(constants) >= .min_id_value_chars]
      matched <- names(id_values)[vapply(id_values, function(v) any(constants %in% v), logical(1L))]
    }
    if (!length(reached) && !opaque && !length(matched)) next
    what <- if (length(reached)) {
      paste0("uses the patient identifier (", paste0("`", reached, "`", collapse = ", "), ")")
    } else if (opaque) {
      paste0("reaches a column through .data or a string lookup such as get(), so it may reach the patient ",
             "identifier; name the column literally, as age or .data$age")
    } else {
      paste0("holds a value that is also a patient identifier in the data (in ",
             paste0("`", matched, "`", collapse = ", "), "), so the filter would save it. A threshold that ",
             "happens to equal a patient's identifier is refused too")
    }
    shown <- .mask_condition(cond, unique(c(identifiers, cols)), force = length(matched) > 0L)
    stop(errorCondition(paste0(
      "WHERE condition `", shown, "` ", what, ". Each WHERE condition is saved, values included, in this ",
      "job's output, so a filter on identifier values would be saved with it. Exclude those patients in the ",
      "dataset build, or with an hvtiRdatabuild analysis set, and remove the condition from WHERE."
      # The family's class first; the old hvti_where_identifier stays for one release, so a handler written for it
      # still catches the refusal.
    ), class = c("hvtiRtemplates_where_identifier", "hvti_where_identifier"), call = NULL, shown = shown, what = what))
  }
  invisible(TRUE)
}

# Real ccfid and MRN values are 6 to 10 digits, so a shorter constant (1, 18, 2015) is a threshold, not an ID.
.min_id_value_chars <- 5L

# The only functions the value check calls. Validation must never run a user's
# code (a stateful call would run twice, a refused one would run at all), so it
# folds just pure arithmetic, c(), paste and coercion of constants, from baseenv().
.where_foldable <- c("+", "-", "*", "/", "^", "%%", "%/%", "(", "c", "paste", "paste0", "as.numeric", "as.double",
                     "as.integer", "as.character")

# Every atomic constant in a condition, as .id_text() writes it: each literal,
# and the value of each maximal subexpression built only from .where_foldable
# calls over literals, so arithmetic such as 4730000000 + 1 cannot hide an
# identifier. The fold is evaluated in baseenv(); a function name shadowed in
# `env` by anything else is not folded, nor is any other call, which is left to
# the filter. Logical constants and NA are left out: neither can be an identifier.
.where_constants <- function(expr, data_cols = NULL, env = emptyenv()) {
  found <- character()
  add <- function(value) {
    if (is.atomic(value) && !is.null(value) && !is.logical(value)) found <<- c(found, .id_text(value[!is.na(value)]))
  }
  foldable <- function(e) {
    if (is.atomic(e)) return(TRUE)
    if (!is.call(e) || !is.name(e[[1L]])) return(FALSE)
    name <- as.character(e[[1L]])
    if (!name %in% .where_foldable) return(FALSE)
    bound <- get0(name, envir = env, mode = "function")
    if (!is.null(bound) && !identical(bound, get(name, envir = baseenv()))) return(FALSE)
    all(vapply(as.list(e)[-1L], foldable, logical(1L)))
  }
  walk <- function(e) {
    if (is.atomic(e)) return(add(e))
    if (!is.call(e)) return(invisible())
    if (!is.null(data_cols) && foldable(e)) {
      add(tryCatch(eval(e, baseenv()), error = function(err) NULL))
    }
    for (i in seq_along(e)) if (!(is.name(e[[i]]) && !nzchar(as.character(e[[i]])))) walk(e[[i]])
    invisible()
  }
  walk(expr)
  unique(found)
}

.apply_where <- function(d, where, env = parent.frame(), cols = character(), identifiers = character(),
                         id_values = list()) {
  # Outside values are fixed in first: one can be a symbol or a whole condition
  # that names the ID, which the refusal must see.
  conditions <- lapply(.where_conditions(where), .resolve_outside, cols = names(d), env = env)
  .refuse_identifier_where(conditions, identifiers, cols, id_values, data_cols = names(d), env = env)
  steps <- data.frame(condition = character(), shown = character(), removed = integer(),
                      missing = integer())
  # Which of the rows given are kept, for a caller that filters other rows alike.
  rows <- seq_len(nrow(d))
  for (cond in conditions) {
    label <- .condition_text(cond)
    shown <- .mask_condition(cond, cols)
    keep <- tryCatch(rlang::eval_tidy(cond, data = d, env = env), error = function(e) {
      stop("WHERE condition `", shown, "`: ", conditionMessage(e), call. = FALSE)
    })
    if (!is.logical(keep) ||
          !length(keep) %in% c(1L, nrow(d))) {
      stop("Each WHERE condition must give TRUE or FALSE for every row: ",
           shown, call. = FALSE)
    }
    keep <- rep_len(keep, nrow(d))
    missing <- sum(is.na(keep))
    kept <- !is.na(keep) & keep
    steps[nrow(steps) + 1L, ] <- list(label, shown, sum(!kept), missing)
    d <- d[kept, , drop = FALSE]
    rows <- rows[kept]
  }
  rownames(d) <- NULL
  list(data = d, steps = steps, rows = rows)
}

# `stale` holds the out-of-date notes of the read. A KEY error stops the job
# before its data table, where those notes are shown, so the error carries
# them: a rebuilt source that fixed the repeat is not read until registered.
# Without them, `current` (from .key_repeat_hint()) says the data read are
# the latest, so the repeat is in the build, and how to list it.
.check_job_key <- function(d, key, id, stale = character(), current = "") {
  why <- if (length(stale)) paste0(" ", paste(stale, collapse = " ")) else ""
  if (!is.character(key) || !length(key) || anyNA(key)) {
    stop("KEY must name one or more columns, such as ID or c(ID, \"iv_echo\").",
         call. = FALSE)
  }
  absent <- setdiff(key, names(d))
  if (length(absent)) {
    stop("KEY names a column this dataset does not have: ",
         paste(absent, collapse = ", "),
         ". Change KEY in edit-study-choices.", why, call. = FALSE)
  }
  repeats <- sum(duplicated(d[key]))
  if (repeats) {
    stop(repeats, if (repeats == 1L) " value of KEY repeats" else
           " values of KEY repeat",
         ". Each row must be unique on KEY; for repeated measures add the ",
         "visit time or date, for example KEY <- c(ID, \"iv_echo\").",
         if (length(stale)) why else current, call. = FALSE)
  }
  list(rows = nrow(d), patients = length(unique(d[[id]])))
}

# What a KEY repeat means when the read was not stale: the data read are the
# latest, registered or working, so the repeat is in the build. A single
# dataset gets the call that lists the repeated rows, naming the job's study
# by its root, since the console it is pasted into may be in another study or
# none; a joined result, whose rows no one call reads, is only told the data
# are current.
.key_repeat_hint <- function(read, dataset, analysis_set, key, cfg, joined = FALSE) {
  if (joined) return(" The registered versions read are current, so the repeat is in the data, not a stale version.")
  file <- is.null(analysis_set) && .is_dataset_file(dataset)
  what <- if (!is.null(analysis_set)) {
    paste0("The analysis set `", analysis_set, "` is current")
  } else if (file) {
    paste0("`", dataset, "` is an unregistered file, read as it stands")
  } else if (isTRUE(read$record$working)) {
    paste0("This job read the working build of `", dataset, "`")
  } else {
    paste0("The registered version of `", dataset, "` is current")
  }
  # A named dataset is read without the study dataset, so the command must not require it either.
  study <- paste0("cfg = hvtiRutilities::study_config(start = ", encodeString(cfg$root, quote = "\""),
                  if (!.needs_study_dataset(dataset, analysis_set)) ", require_data = FALSE", ")")
  call <- if (!is.null(analysis_set)) {
    paste0("hvtiRdatabuild::read_analysis_set(", encodeString(analysis_set, quote = "\""), ", ", study, ")")
  } else if (file) {
    # The job lowercases a file's column names, and duplicate_keys() matches them exactly, so the call does too.
    path <- file.path(hvtiRutilities::study_dir("datasets", cfg$root), dataset)
    paste0("local({d <- hvtiRutilities::read_clinical_data(", encodeString(path, quote = "\""),
           ", convert_types = FALSE); names(d) <- tolower(names(d)); d})")
  } else {
    paste0("hvtiRutilities::read_built(", study, ", dataset = ", encodeString(dataset, quote = "\""), ")")
  }
  where <- if (file) "file" else "build"
  paste0(" ", what, ", so the repeat is in the ", where, " itself. List the repeated rows with ",
         "hvtiRutilities::duplicate_keys(", call, ", ", paste(deparse(key), collapse = ""),
         ") and correct them in the ", where, ".")
}

# A model job's settings name the columns it models, such as OUTCOME and
# PREDICTORS. A column the data lack stops here, naming the setting to change,
# rather than inside the fitting package with an error that names one of its
# functions. A setting may hold model terms such as "I(age^2)", so the columns
# are the variables those terms use. `.`, the all-columns shorthand, is never
# missing. NULL settings are skipped.
.check_job_columns <- function(d, ...) {
  settings <- list(...)
  for (setting in names(settings)) {
    terms <- settings[[setting]]
    if (is.null(terms)) next
    absent <- setdiff(all.vars(stats::reformulate(terms)), c(names(d), "."))
    if (length(absent)) {
      stop(setting, " names ", if (length(absent) == 1L) "a column" else "columns",
           " this dataset does not have: ", paste(absent, collapse = ", "),
           ". Change ", setting, " in edit-study-choices.", call. = FALSE)
    }
  }
  invisible(d)
}

# Who the model will lose to missing values, said beside the data rather than
# left for a fit to drop silently or to fail on with an error about lengths.
# Each setting holds model terms, as .check_job_columns() reads them, and the
# terms are evaluated as the fit evaluates them, so log(x) counts the rows where
# x <= 0 as missing and a term that fills in missing values counts none. `.` is
# every column. A term named by two settings is listed under the first. The
# table lists each term with a missing value, most missing first, then the
# cohort. action: "drop" (the fit drops incomplete rows), "impute" (it keeps and
# imputes them) or "stop" (the fit cannot take them, so stop here, naming them).
# imputation names the column of stacked multiply imputed data, which a fit
# takes one imputation at a time, so each imputation is counted on its own and
# counts that differ between imputations are shown as a range.
.missing_cases <- function(d, ..., action = c("drop", "impute", "stop"), imputation = NULL) {
  action <- match.arg(action)
  settings <- Filter(Negate(is.null), list(...))
  stacks <- if (is.null(imputation)) list(d) else unname(split(d, d[[imputation]]))
  # One logical column per term, TRUE where that row's term is missing.
  terms_missing <- function(s) {
    out <- list()
    for (setting in names(settings)) {
      mf <- stats::model.frame(stats::reformulate(settings[[setting]]), s, na.action = stats::na.pass)
      for (term in setdiff(names(mf), names(out))) {
        x <- mf[[term]]
        miss <- if (is.matrix(x)) rowSums(is.na(x)) > 0L else is.na(x)
        out[[term]] <- structure(miss, setting = setting)
      }
    }
    out
  }
  counted <- lapply(stacks, terms_missing)
  setting_of <- vapply(counted[[1L]], attr, "", which = "setting")
  per_term <- vapply(names(setting_of), function(t) range(vapply(counted, function(m) sum(m[[t]]), 0)), numeric(2L))
  n <- vapply(stacks, nrow, 0L)
  incomplete <- vapply(counted, function(m) if (length(m)) sum(Reduce(`|`, m)) else 0L, 0)
  show <- function(x) if (min(x) == max(x)) format(min(x)) else paste(min(x), "to", max(x))
  hit <- colnames(per_term)[per_term[2L, ] > 0]
  hit <- hit[order(-per_term[2L, hit])]
  if (action == "stop" && any(incomplete > 0)) {
    stop(show(incomplete), " of ", show(n), " rows have a missing value in the model's variables: ",
         paste0(hit, " (", vapply(hit, function(t) show(per_term[, t]), ""), ")", collapse = ", "),
         ". Resolve them in the dataset build, fill them with an `mi` job and fit hz on its imputed_mean, ",
         "or leave the variable out of ",
         paste(unique(setting_of[hit]), collapse = " or "), ".", call. = FALSE)
  }
  per <- if (length(stacks) == 1L) "" else if (length(unique(incomplete)) == 1L) {
    paste(" in each of", length(stacks), "imputations")
  } else {
    paste(" per imputation, across", length(stacks), "imputations")
  }
  cohort <- if (action == "impute") {
    paste0(show(n), " of ", show(n), " rows analyzed", per, "; ",
           if (any(incomplete > 0)) paste(show(incomplete), "with a missing value imputed") else "none imputed")
  } else {
    paste0(show(n - incomplete), " of ", show(n), " rows analyzed", per, "; ",
           if (any(incomplete > 0)) paste(show(incomplete), "dropped") else "none dropped")
  }
  data.frame(Variable = c(hit, "Complete cases"), Setting = c(unname(setting_of[hit]), ""),
             Missing = c(vapply(hit, function(t) show(per_term[, t]), ""), cohort), row.names = NULL)
}

# Which patients were kept, not only how many: a hash of the sorted KEY values,
# one string per row with the KEY columns joined by "\r". Sorted by radix, which
# does not depend on the locale. Only the hash is recorded, never the values.
.key_hash <- function(d, key) {
  tuples <- do.call(paste, c(unname(as.list(d[key])), sep = "\r"))
  digest::digest(sort(unique(tuples), method = "radix"), algo = "sha256")
}

# "built" is a second name for the study dataset (hvtiRutilities 1.5.1). The
# selection records "study", so an upstream job's record and a downstream
# setting agree whichever name each used.
.canonical_job_dataset <- function(dataset) {
  if (identical(dataset, "built")) "study" else dataset
}

#' Read a job's data, keep its rows, and record what was done
#'
#' @description The shared data step of every analysis template. It reads a
#'   registered dataset (or an hvtiRdatabuild analysis set), resolves the
#'   patient identifier, drops the medical record number columns, keeps the rows
#'   `where` selects and checks that rows are unique on `key_cols`.
#'
#' @param cfg Study configuration, from [hvtiRutilities::study_config()].
#' @param dataset Name of a dataset registered in `_study.yml`;
#'   `"built"` and `"study"` both name the study dataset, and the
#'   selection records `"study"`. A file name with its extension, such as
#'   `"match_set.rds"`, reads that file from the study's datasets folder
#'   without registering it, in any format
#'   [hvtiRutilities::read_clinical_data()] reads (`.rda` and `.RData` from
#'   hvtiRutilities 1.5.27). The job runs, as a **draft**: the render warns,
#'   the data table and "About this run" say the data are unregistered and
#'   give the [hvtiRutilities::register_data()] call that fixes it, and a
#'   final render downstream refuses a hand-off saved from these rows.
#'   Register the file before a result leaves the study: until then nothing
#'   checks that a rebuilt file is the one the numbers came from.
#' @param analysis_set Name of an analysis set written by
#'   `hvtiRdatabuild::write_analysis_set()`, or `NULL` to read
#'   `dataset` whole. Analysis sets derive from the study dataset only.
#' @param where Rows to keep: `NULL`, one condition from `quote()`, or
#'   a list from `rlang::exprs()`, all of which must hold. Conditions follow
#'   `dplyr::filter()`: a row where a condition is `NA` is dropped. A
#'   value from outside the data, written `.env$min_age` or as a name that
#'   is not a column, is fixed into the condition when the data are read, so the
#'   recorded condition rebuilds the same rows wherever it runs. Only a plain
#'   name and `.env$x` are fixed in; `x$y` and `x@y` are kept as
#'   written, and a name for a function stays a name. Such a value must be a
#'   vector, `NULL`, a symbol or a call; a data frame, list, environment or
#'   S4 object stops, since it would be saved whole. A condition
#'   that mentions the `id_col` column, a column named `MRN` or
#'   `eMRN` (ignoring case), or an SSN or `masterid` column dropped
#'   below, in this dataset or a joined one, directly or as `.data$x` or
#'   `.data[["x"]]`, stops before any row is filtered, because each
#'   condition is saved, values included, in the job's output. Exclude those
#'   patients in the dataset build, or with an hvtiRdatabuild analysis set,
#'   instead. A value from outside the data is fixed in before this check, so
#'   `.data[[nm]]` is judged by the column `nm` names. A column
#'   reached any other way, as by `.data[[paste0(...)]]` or a string
#'   lookup such as `get()`, stops too, since it cannot be known.
#'   A function bound to such a lookup under another name is read as that
#'   lookup. Values are checked as well as names, after every name check: the
#'   check covers literal values (including a vector fixed in from outside) of
#'   five or more characters that equal a value of the identifier, `MRN`,
#'   `eMRN`, SSN or `masterid` columns in the data, and folds only arithmetic,
#'   `c()`, `paste`/`paste0` and numeric or character coercion
#'   of constants (such as `4730000000 + 1`) to check their result. So a
#'   wrapper function or a copy of the identifier under another name is caught
#'   when it is compared with such a value. The check never calls any other
#'   function: a value produced by any other call, or computed from a data
#'   column, as in `id2 / 2 != 2365000000.5`, is not checked. A threshold
#'   that happens to equal a patient's identifier is refused too, and the
#'   message says so; numbers are compared as whole numbers where they are
#'   whole, and `NA` never matches. Thresholds shorter than five
#'   characters, such as 1, 18 or 2015, are not checked, so a study keyed on
#'   shorter identifiers relies on the name checks.
#' @param id_col The patient identifier column. It has no default: leaving it
#'   out warns, for one release, and reads `"ccfid"`. When it is
#'   `"ccfid"` and absent, `MRN` and then `eMRN` are used.
#' @param key_cols Columns that make a row unique. `NULL` (the default) uses
#'   the key registered for `dataset`, and `id_col`, one row per
#'   patient, when none is registered. Add a visit time or date for repeated
#'   measures. A key that differs from the registered one is noted in the
#'   record. Templates pass their `KEY`, a study choice the analyst
#'   reviews, so the default serves a direct call. With `join`, the cohort must be one row per patient. A key
#'   of cohort columns is checked on the cohort, and the result is keyed as
#'   `reduce` says; a key that names a joined column, such as a visit
#'   time only the joined dataset carries, is checked on the joined rows and
#'   keys the result.
#' @param join Name of one registered ancillary dataset (such as echoes or
#'   labs) to join to the cohort on `id_col`, or `NULL`. The cohort,
#'   `dataset` or `analysis_set`, decides the patients: joined
#'   records of other patients are dropped and counted, and a cohort patient
#'   with no joined record is kept or counted, as `keep_unjoined` says. A dataset registered
#'   with a `kind` other than `"ancillary"` is refused.
#' @param join_cols Cohort columns each joined row carries, the `id_col`
#'   always among them; `NULL` carries all of them. A column both
#'   datasets have stops, so list only the cohort columns the job needs.
#' @param reduce `NULL` keeps one row per joined record, keyed on the
#'   joined dataset's key. `list(rule = "first", by = "echo_date")`
#'   keeps one row per cohort patient (per operation when `id_col` is `"ccfidu"`), keyed on `id_col`: the record with
#'   the smallest `by` (`"first"`), the largest (`"last"`),
#'   or the one nearest a cohort column (`rule = "nearest"` with
#'   `to = "dt_surg"`). A patient with no record keeps the row with the
#'   joined columns missing. `by` may name several columns, such as
#'   `c("echo_date", "echo_seq")`: each later one breaks a tie on those
#'   before it, in the same direction, and a missing tie-break value loses the
#'   tie. Records with no value in the first `by` column are left out and
#'   counted, and a patient whose chosen record still ties with another stops
#'   the read, since picking one would be a hidden choice.
#' @param keep_unjoined With `join` and no `reduce`, what becomes of a cohort
#'   patient who has no joined record. `NULL`, the default, decides by the
#'   join's type. A wide join, whose key is `id_col` alone (one row per
#'   patient, such as an age file), keeps the patient as one row with the joined
#'   columns missing, so it adds columns and loses no one. A long join, of
#'   repeated records such as echoes, leaves the patient out, since its rows
#'   are the records. `TRUE` or `FALSE` overrides either. Patients left out are
#'   counted in the data table and returned as `unjoined`. When `id_col` is
#'   `"ccfidu"`, all of this is per operation, not per patient. With `reduce`, every
#'   cohort patient, or operation, keeps one row either way. When patients are left out the
#'   read also warns, with class `hvtiRtemplates_unjoined`, so a rendered
#'   report says how many.
#' @param vars `NULL`, the default, or the names of functions in the study's
#'   `R/` (the pieces of its `R/vars.R`), run in order on the whole study
#'   dataset after the identifiers are dropped and before any `join` or
#'   `where`, as SAS runs `%vars` before it subsets. An aggregate a piece
#'   computes, such as a screening mean, therefore sees every built row
#'   whatever rows the job keeps. With `analysis_set`, the pieces run on the
#'   whole study dataset as well, and the columns they write are carried onto
#'   the set's rows by the study's key, which the set must keep. A piece takes
#'   the data and returns it, and writes only through actions that record
#'   what they did in the data's `"vars_actions"` attribute, such as
#'   `hvtiRdatabuild::transform_ln()`: it may add the columns its record names
#'   in `into` and fill missing values of those it names in `fills`, and stops
#'   if it adds or removes rows, adds or removes any other column, or changes
#'   any other value. Names, not functions, so a downstream job can replay
#'   them.
#' @param join_key_cols Columns that make the joined dataset's rows unique,
#'   overriding its registered key. A join needs one or the other.
#' @param one_row_per_patient `TRUE` for a job that models one row per
#'   patient, such as a hazard, logistic or random forest fit. Such a job stops
#'   on a long `join`, keyed on more than `id_col`, without `reduce`, before
#'   any data are read, since it would count every joined record as a patient;
#'   a wide join, keyed on `id_col` alone, adds columns and is allowed. It also
#'   stops on rows
#'   kept that repeat a patient, as a dataset of repeated records read whole
#'   would, after the rows are selected. `FALSE`,
#'   the default, accepts the long form, as descriptive jobs and jobs that model
#'   repeated measures need.
#' @param whole_patients `TRUE` for a job that models intervals of a
#'   patient's follow-up, such as a random hazard forest on counting-process
#'   rows. With a `where`, it stops when a patient kept by `where`
#'   lost some of their rows but not all, since that shortens follow-up without
#'   a word. An `analysis_set` is not checked: one that selects intervals
#'   rather than patients shortens follow-up unnoticed. `FALSE`, the
#'   default, checks nothing.
#' @param imputation_col `NULL`, the default, or the name of the column that
#'   numbers the imputations of stacked multiple imputations, one row per
#'   patient per imputation. With `one_row_per_patient = TRUE` the rows
#'   are then counted within each imputation, so a patient who appears once in
#'   every imputation passes, and one who appears twice in the same imputation
#'   still stops the read. The column must be in the data read, and in
#'   `key_cols` for the rows to be unique. It is matched ignoring case, as
#'   `key_cols` is. It must hold no missing value and must not be the patient
#'   identifier. The record says how many imputations the rows hold. It is
#'   not inferred from `key_cols`, since a visit column in `key_cols` makes a
#'   long dataset, not an imputation.
#'
#' @param id,key,join_vars,join_key,imputation Deprecated: the old names of
#'   `id_col`, `key_cols`, `join_cols`, `join_key_cols` and
#'   `imputation_col`. They work, with a warning, for one more release;
#'   giving an old name with its new one is an error.
#'
#' @details Direct identifiers are dropped unless one is the identifier, from a
#'   joined dataset too: columns named, ignoring case, `ccfid`, `MRN`,
#'   `eMRN`, `masterid` (`masterid0`, `masterid1`), a Social
#'   Security number (`ssn`, `soc_sec`, `social_security`,
#'   `pt_ssn`, or one with a source qualifier such as `ssn_base` or
#'   `ssn_num_base`, unless every value is an indicator's, as in a 0/1
#'   `ssn_missing`), and, held as text, a patient name
#'   (`name`, `first_name`, `pt_name`, `surname`) or contact
#'   details (`address`, `street`, `phone`, `email`). Any
#'   other column whose values are shaped like Social Security numbers is dropped
#'   too, and the record notes it by name; a column named as a date or time is
#'   not read for that shape. A KEY column is never dropped. The
#'   record lists every column dropped. An explicit `id_col` or `key_cols`
#'   matches its column ignoring case, because
#'   `hvtiRutilities::read_built()` lowercases column names. Identifier,
#'   key and date values are not printed: the record holds counts, and a
#'   `where` condition that mentions a `key_cols` column, uses
#'   `.data` or calls a string lookup such as `get()` is shown, in
#'   the record and in error messages, with its values replaced by
#'   `<value>`. So is a condition on `id_col` in a selection saved before
#'   such conditions were refused. Every setting is checked before the data are
#'   read, and `join`'s registration too; only what needs the data, such
#'   as whether a column exists, is checked after. With `join`,
#'   `where` applies to the joined rows, so a condition may name a column
#'   from either dataset, though not a cohort column `join_cols` leaves
#'   out; the joined dataset's identifier values are refused in it as the
#'   cohort's are. With `reduce`, a condition that names a column of the
#'   joined dataset filters its records before one is chosen per patient, so
#'   `rule = "last"` with `echo_type == "TTE"` keeps each patient's
#'   last such echo, and a patient left with no record is counted as having none.
#'   The other conditions filter the reduced rows. The data table shows them in
#'   that order; the selection records them as written.
#'
#' @return A list:
#'   \itemize{
#'     \item `data`, the selected rows, each column named in the study's
#'       `labels_overrides.yml` carrying that label;
#'     \item `record`, a data frame of `step` and `value` to
#'       print, whose `"selection"` attribute holds the settings used. Its
#'       `"Source"` row names the file read, the dated version for a
#'       dataset registered as one. When the dataset's source has been rebuilt
#'       since it was registered, the registered version is read and a final
#'       `"Note"` row says so, naming
#'       `hvtiRutilities::update_manifest()`, the call that registers the
#'       new file. A stale analysis set read in a draft gets a `"Note"`
#'       row the same way. With `join`, rows name the joined dataset
#'       and the rows read from it, count its records outside the cohort and
#'       the cohort patients with none, and name the reduction. The counts
#'       say operations rather than patients when `id_col` is
#'       `"ccfidu"`. When the
#'       study has a `labels_overrides.yml` beside `_study.yml`, a
#'       `"Labels"` row counts the columns it labeled;
#'     \item `provenance`, the read's provenance record;
#'     \item `provenance_join`, the joined dataset's provenance record,
#'       naming the version read, or `NULL` without `join`;
#'     \item `attrition`, an analysis set's per-rule attrition table, or
#'       `NULL` for a dataset read whole;
#'     \item `unjoined`, the number of cohort patients (operations when
#'       `id_col` is `"ccfidu"`) left out for having no joined record, 0 when
#'       none were, or `NULL` without `join`.
#'   }
#'   The `"selection"` attribute is a list that a job saves in its
#'   hand-off, so a downstream job can rebuild the same rows:
#'   \itemize{
#'     \item `dataset`, with `"built"` recorded as `"study"`,
#'       and `analysis_set`, as given;
#'     \item `where`, the exact text of each condition, values included,
#'       used to rebuild the rows; it stays inside the study and is never
#'       printed;
#'     \item `where_shown`, the same conditions as a report may show them,
#'       with the values of any condition on a `key_cols` column, or using
#'       `.data` or a string lookup, replaced;
#'     \item `id` and `key`, the resolved column names, the
#'       key being the joined result's when there is a join;
#'     \item `imputation`, the resolved name of the imputation column in
#'       the data's own spelling, present only when `imputation_col` was
#'       given, so a job can pass it on to a fit;
#'     \item `vars`, present only with `vars`: `pieces`, the names run;
#'       `actions`, each piece's action record; and `digest`, per piece a
#'       SHA-256 hash of the whole-build values it wrote, rows ordered by the
#'       key. A downstream job reruns the pieces and stops when either
#'       differs, so a changed piece cannot pass as the one the upstream fit
#'       used;
#'     \item `join`, `join_vars`, `reduce` and
#'       `join_key`, the join as read, with `join_vars`,
#'       `join_key` and `reduce`'s columns spelled as the data
#'       spell them and `reduce`'s fields in name order, so the same join
#'       written two ways records the same; and `cohort_key`, the cohort's
#'       own key. All five are present only with a join;
#'     \item `rows` and `patients`, the counts kept;
#'     \item `key_hash`, a SHA-256 hash of the kept `key_cols` values,
#'       with a join the joined dataset's key values too, so a downstream job
#'       can tell that it rebuilt the same patients, and with `reduce` the
#'       same chosen records, and not only the same counts.
#'   }
#'
#' @examples
#' \donttest{
#' root <- file.path(tempdir(), "job-data-example")
#' dir.create(root)
#' hvtiRutilities::study_setup(root, "Example", 1L, adopt = TRUE, cleanup = FALSE, renv = FALSE)
#' d <- data.frame(ccfid = 1:4, age = c(15, 40, 55, 70))
#' utils::write.csv(d, file.path(hvtiRutilities::study_dir("datasets", root), "built.csv"),
#'                  row.names = FALSE)
#' hvtiRutilities::register_data(root = root, file = "built.csv")
#' cfg <- hvtiRutilities::study_config(start = root)
#' job <- read_job_data(cfg, id_col = "ccfid", where = quote(age >= 18))
#' job$record
#' unlink(root, recursive = TRUE)
#' }
#' @export
read_job_data <- function(cfg, dataset = "study", analysis_set = NULL, where = NULL,
                          id_col, key_cols = NULL, join = NULL, join_cols = NULL, reduce = NULL,
                          join_key_cols = NULL, one_row_per_patient = FALSE, imputation_col = NULL,
                          whole_patients = FALSE, keep_unjoined = NULL, vars = NULL, id, key, join_vars, join_key,
                          imputation) {
  fn <- "read_job_data"
  if (!missing(id)) id_col <- .take_renamed(fn, "id", "id_col", id, !missing(id_col))
  if (!missing(key)) key_cols <- .take_renamed(fn, "key", "key_cols", key, !missing(key_cols))
  if (!missing(join_vars)) join_cols <- .take_renamed(fn, "join_vars", "join_cols", join_vars, !missing(join_cols))
  if (!missing(join_key)) {
    join_key_cols <- .take_renamed(fn, "join_key", "join_key_cols", join_key, !missing(join_key_cols))
  }
  if (!missing(imputation)) {
    imputation_col <- .take_renamed(fn, "imputation", "imputation_col", imputation, !missing(imputation_col))
  }
  if (missing(id_col)) id_col <- .dropped_default(fn, "id_col", "ccfid")
  # The body reads the settings under the names it was written with.
  id <- id_col
  key <- key_cols
  join_vars <- join_cols
  join_key <- join_key_cols
  imputation <- imputation_col
  .check_job_settings(dataset, analysis_set, where, id, key, join, join_vars, reduce, join_key, one_row_per_patient,
                      imputation, whole_patients)
  .check_vars_setting(vars)
  if (!is.null(keep_unjoined) && (!is.logical(keep_unjoined) || length(keep_unjoined) != 1L || is.na(keep_unjoined))) {
    stop("keep_unjoined must be NULL, TRUE or FALSE.", call. = FALSE)
  }
  # The registration JOIN needs is checked before either dataset is read.
  join_shape <- if (!is.null(join)) .join_shape(cfg, join, join_key)
  if (!is.null(join_shape)) .check_one_row_join(one_row_per_patient, join, reduce, join_shape$key, id)
  read <- .read_job_source(cfg, dataset, analysis_set)
  d <- read$value
  # Taken now: subsetting the columns below drops attributes. `ps_bundle` is carried too, by name, because cm-match
  # records on match_set the bundle that made the match and cm-cox reads it from the data this returns.
  attrition <- attr(d, "attrition", exact = TRUE)
  ps_bundle <- attr(d, "ps_bundle", exact = TRUE)
  rows_read <- nrow(d)
  who <- .resolve_job_id(d, id)
  # Compared as the ID resolved, so KEY <- ID after a fallback to MRN agrees
  # with a dataset registered on its MRN.
  resolved <- .resolve_job_key(if (!is.null(key)) replace(key, key == id, who$id),
                               if (is.null(analysis_set)) .registered_shape(cfg, dataset)$key, who$id, "KEY",
                               "the registered key")
  key <- .match_columns(replace(resolved$key, resolved$key == id, who$id), names(d))
  ids <- .drop_identifiers(d, who$id, key)
  # VARS runs here, on the whole study dataset, before any join or WHERE (decision 5 of the vars design).
  vars_run <- NULL
  if (!is.null(vars)) {
    if (is.null(analysis_set)) {
      vars_run <- .run_vars_pieces(ids$data, vars, parent.frame(), if (length(key)) key else who$id)
      ids$data <- vars_run$data
    } else {
      # The read returned the subset; the pieces run on the whole study dataset and their columns are carried over.
      whole_read <- .read_job_source(cfg, dataset, NULL)
      whole <- whole_read$value
      # What the pieces read is part of what this job read: a working study build makes the job a draft, and its
      # notes are shown, though the source named is the analysis set.
      if (isTRUE(whole_read$record$working)) read$record$working <- TRUE
      read$notes <- unique(c(read$notes, whole_read$notes))
      whole_key <- .resolve_job_key(NULL, .registered_shape(cfg, dataset)$key, who$id, "KEY", "the registered key")$key
      whole_key <- .match_columns(replace(whole_key, whole_key == id, who$id), names(whole))
      vars_run <- .run_vars_pieces(.drop_identifiers(whole, who$id, whole_key)$data, vars, parent.frame(), whole_key)
      ids$data <- .carry_vars(ids$data, vars_run$data, vars_run$written, whole_key, analysis_set)
    }
  }
  notes <- c(read$notes, resolved$note, .ssn_notes(ids$by_value))
  # MRN, eMRN and every other identifier number dropped, an SSN or masterid,
  # are refused even when dropped: the condition would be saved.
  identifiers <- unique(c(who$id, names(d)[tolower(names(d)) %in% .job_identifier_names], .job_identifier_names,
                          ids$identifiers))
  # Their values too, read from `d` before they are dropped.
  id_values <- if (!is.null(where)) {
    lapply(d[intersect(identifiers, names(d))], function(x) unique(.id_text(x[!is.na(x)])))
  }
  caller <- parent.frame()
  joined <- NULL
  # With REDUCE, a WHERE condition naming a joined column filters the records
  # before one is chosen per patient; the others filter the reduced rows. Every
  # condition is refused or allowed, by name and by value, before any is run.
  on_records <- rep(FALSE, length(.where_conditions(where)))
  record_filter <- if (!is.null(join) && !is.null(reduce) && length(on_records)) {
    function(records, record_cols, join_values) {
      values <- if (is.null(id_values)) list() else id_values
      for (col in names(join_values)) values[[col]] <- unique(c(values[[col]], join_values[[col]]))
      .check_where_join_vars(where, setdiff(names(ids$data), names(records)))
      conditions <- lapply(.where_conditions(where), .resolve_outside, cols = names(records), env = caller)
      .refuse_identifier_where(conditions, unique(c(identifiers, names(join_values))), c(who$id, key, join_shape$key), values,
                               data_cols = names(records), env = caller)
      on_records <<- vapply(conditions, function(cond) any(.where_columns(cond)$columns %in% record_cols), logical(1L))
      .apply_where(records, if (any(on_records)) .where_conditions(where)[on_records], env = caller,
                   cols = c(who$id, key, join_shape$key), identifiers = unique(c(identifiers, names(join_values))),
                   id_values = values)
    }
  }
  if (!is.null(join)) {
    # A KEY wholly of cohort columns is the cohort's own, checked before the
    # join, and the joined rows are keyed as the join says. A KEY that names a
    # joined column, such as a visit time only the joined records carry, is the
    # joined rows' key and is checked on them, after WHERE, as any KEY is.
    # The cohort columns the joined rows carry: one JOIN_VARS leaves out is not
    # the cohort's in KEY, even when the joined dataset has one of that name.
    carried <- if (is.null(join_vars)) names(ids$data) else c(who$id, join_vars)
    cohort_only <- all(tolower(key) %in% tolower(intersect(names(ids$data), .match_columns(carried, names(ids$data)))))
    if (cohort_only) {
      .check_job_key(ids$data, key, who$id, read$out_of_date, .key_repeat_hint(read, dataset, analysis_set, key, cfg))
    }
    cohort_key <- key
    cohort_cols <- ids$data[0L, , drop = FALSE]
    joined <- .read_join(cfg, join, join_shape, ids$data, who$id, join_vars, reduce, values = !is.null(where),
                         filter = record_filter, key = if (is.null(key)) character() else key,
                         keep_unjoined = keep_unjoined)
    .check_where_join_vars(where, setdiff(names(ids$data), names(joined$data)))
    ids$data <- joined$data
    ids$dropped <- unique(c(ids$dropped, joined$dropped))
    key <- if (cohort_only) joined$key else .match_columns(key, names(joined$data))
    notes <- c(notes, joined$notes)
    for (col in names(joined$id_values)) id_values[[col]] <- unique(c(id_values[[col]], joined$id_values[[col]]))
    identifiers <- unique(c(identifiers, names(joined$id_values)))
  }
  kept <- .apply_where(ids$data, if (!all(on_records)) .where_conditions(where)[!on_records], env = caller,
                       cols = c(who$id, key), identifiers = identifiers,
                       id_values = if (is.null(id_values)) list() else id_values)
  if (whole_patients && !is.null(where)) .check_whole_patients(ids$data, kept$data, who$id)
  counts <- .check_job_key(kept$data, key, who$id, c(read$out_of_date, joined$out_of_date),
                           .key_repeat_hint(read, dataset, analysis_set, key, cfg,
                                            joined = !is.null(join)))
  imputation_col <- if (!is.null(imputation)) .match_imputation(imputation, names(kept$data), who$id, kept$data)
  if (!is.null(imputation_col)) {
    counts$imputations <- length(unique(kept$data[[imputation_col]][!is.na(kept$data[[imputation_col]])]))
  }
  # A long DATASET, such as an ancillary one read whole, would count every
  # record as a patient as a long JOIN would. Checked on the rows kept, the
  # one test that holds for every route: a registered kind or key cannot see an
  # analysis set or dataset with repeated patients under a key of the ID alone.
  # Stacked imputations repeat every patient once per imputation, so with
  # IMPUTATION a patient is counted within each one.
  if (one_row_per_patient) {
    repeated <- if (is.null(imputation_col)) {
      counts$rows > counts$patients
    } else {
      # Compared on the two columns themselves, as the KEY check does, so an integer64 ID keeps its own values.
      anyDuplicated(kept$data[c(who$id, imputation_col)]) > 0L
    }
    if (repeated) .stop_repeated_patients(kept$data, who$id, counts, imputation_col)
  }
  labeled <- .apply_study_labels(kept$data, cfg$root)
  kept$data <- labeled$data
  record <- .job_record(read$source, rows_read, who, ids$dropped, kept$steps, counts, notes = unique(notes),
                        join = joined$summary, labels = labeled$applied, vars = vars_run$record)
  # Recorded in the order written, wherever each condition ran, so a downstream
  # job's WHERE in that order agrees.
  steps <- rbind(joined$summary$steps, kept$steps)[order(c(which(on_records), which(!on_records))), , drop = FALSE]
  attr(record, "selection") <- list(
    dataset = .canonical_job_dataset(dataset), analysis_set = analysis_set, where = steps$condition,
    where_shown = steps$shown,
    id = who$id, key = key, rows = counts$rows, patients = counts$patients,
    # With a join, the joined dataset's key too: a reduced result is keyed on
    # the ID alone, and only the chosen records' key says which record was chosen.
    key_hash = .key_hash(kept$data, unique(c(key, joined$join_key)))
  )
  # Only with stacked imputations, and in the data's own spelling, as the ID is: a
  # selection without them keeps the fields it had before, so the two compare identical.
  if (!is.null(imputation_col)) attr(record, "selection")$imputation <- imputation_col
  # Only with VARS, so a selection saved before the hook compares identical to one read without it.
  if (!is.null(vars_run)) attr(record, "selection")$vars <- vars_run$record
  # Only with a join: a selection without one keeps the fields it had before
  # joins existed, so the two compare identical. A NULL field reads as absent.
  if (!is.null(join)) {
    attr(record, "selection") <- c(attr(record, "selection"), list(
      join = join, join_vars = if (!is.null(join_vars)) .match_columns(join_vars, names(cohort_cols)),
      reduce = joined$reduce, join_key = joined$join_key, cohort_key = cohort_key
    ))
    # Recorded on every long join, so a downstream job rebuilds the same rows,
    # and a selection saved before the field existed reads as the inner join it was.
    if (is.null(reduce)) attr(record, "selection")$keep_unjoined <- joined$keep_unjoined
  }
  .note_job_read(read$record, attr(record, "selection"), read$notes, joined)
  # Said by the read itself, so every report shows it, whatever its template.
  if (isTRUE(joined$summary$left_out > 0L)) .warn_unjoined(joined$summary$left_out, join, who$id)
  if (!is.null(ps_bundle)) attr(kept$data, "ps_bundle") <- ps_bundle
  list(data = kept$data, record = record, provenance = read$record,
       provenance_join = joined$provenance, attrition = attrition,
       unjoined = if (!is.null(join)) joined$summary$left_out)
}

# The IMPUTATION column in the data read, matched ignoring case as KEY is.
.match_imputation <- function(imputation, cols, id, d) {
  absent <- setdiff(tolower(imputation), tolower(cols))
  if (length(absent)) {
    stop("imputation names a column this dataset does not have: ", imputation, ". Change IMPUTATION in ",
         "edit-study-choices.", call. = FALSE)
  }
  col <- .match_columns(imputation, cols)
  if (identical(tolower(col), tolower(id))) {
    stop("IMPUTATION names the patient ID column, ", col, ", which cannot number imputations. Change IMPUTATION in ",
         "edit-study-choices to the column that holds the imputation index.", call. = FALSE)
  }
  missing <- sum(is.na(d[[col]]))
  if (missing) {
    stop("IMPUTATION names a column with ", missing, " missing value", if (missing != 1L) "s", ": ", col,
         ". Every row of stacked imputations needs its imputation index.", call. = FALSE)
  }
  col
}

# The refusal for a repeated patient. With IMPUTATION the patient is repeated
# within an imputation, which the message says; the counts are those of the read.
.stop_repeated_patients <- function(d, id, counts, imputation = NULL) {
  # Compared on the columns themselves, not on their text, so an integer64 ID keeps its own values.
  repeats <- length(unique(d[[id]][duplicated(d[c(id, imputation)])]))
  stop("This job models one row per patient, but ", .n_units(repeats, id), if (repeats == 1L) " has" else " have",
       " more than one row ", if (is.null(imputation)) "in the data read" else "within an imputation of the data read",
       " (", counts$rows, " rows on ", .n_units(counts$patients, id), "). Read a ",
       "dataset of one row per patient, and JOIN the repeated records with REDUCE to keep one per patient, or use a ",
       "template that takes repeated records", .such_as(.long_join_templates()), ".", call. = FALSE)
}

# A WHERE that keeps some of a patient's rows and drops others shortens that
# patient's follow-up without a word, and a job over intervals of follow-up
# cannot tell the rows it lost from time the patient was not at risk. So a job
# that models intervals asks for whole patients: each one kept with every row,
# or dropped. Counts only; no identifier reaches the message.
.check_whole_patients <- function(before, after, id) {
  patients <- unique(before[[id]][!is.na(before[[id]])])
  n_before <- tabulate(match(before[[id]], patients), length(patients))
  n_after <- tabulate(match(after[[id]], patients), length(patients))
  kept <- n_after > 0L
  partial <- sum(n_after[kept] < n_before[kept])
  if (partial) {
    stop(.n_units(partial, id), " kept by WHERE lost some of their rows but not ",
         "all. This job models intervals of follow-up, so WHERE must keep or drop a patient whole: select on a ",
         "column whose value is the same on every row of a patient, such as a baseline one.", call. = FALSE)
  }
  invisible(NULL)
}

# The key a dataset was registered with, and its kind. The study dataset's
# key is the top-level `key` of _study.yml; a named dataset's is on its entry.
.registered_shape <- function(cfg, dataset) {
  if (identical(.canonical_job_dataset(dataset), "study")) return(list(kind = "built", key = cfg$key))
  contract <- cfg$additional_datasets[[dataset]]
  list(kind = contract$kind, key = contract$key)
}

# A job's key overrides the registered one, and says so when they differ.
.resolve_job_key <- function(key, registered, fallback, setting, whose) {
  if (is.null(key)) return(list(key = if (is.null(registered)) fallback else registered, note = NULL))
  note <- if (!is.null(registered) && !setequal(tolower(key), tolower(registered))) {
    paste0("This job's ", setting, " (", toString(key), ") differs from ", whose, " (", toString(registered), ").")
  }
  list(key = key, note = note)
}

# Reads the dataset JOIN names and joins it to the cohort. Its identifier is
# the cohort's, by name: joining MRN to ccfid values would match nothing, or
# worse, so no fallback is taken here.
.join_shape <- function(cfg, join, join_key) {
  if (!identical(.canonical_job_dataset(join), "study") && !join %in% names(cfg$additional_datasets)) {
    named <- names(cfg$additional_datasets)
    stop("JOIN names `", join, "`, which is not registered in _study.yml",
         if (length(named)) paste0(" (registered: ", toString(named), ")"), ". Register it with ",
         "hvtiRutilities::register_data(kind = \"ancillary\", key_cols = ...), or correct JOIN.", call. = FALSE)
  }
  shape <- .registered_shape(cfg, join)
  if (!is.null(shape$kind) && !identical(shape$kind, "ancillary")) {
    stop("JOIN names `", join, "`, registered as a ", shape$kind, " dataset. JOIN takes an ancillary dataset.",
         call. = FALSE)
  }
  resolved <- .resolve_job_key(join_key, shape$key, NULL, "JOIN_KEY", paste0("`", join, "`'s registered key"))
  if (is.null(resolved$key)) {
    stop("`", join, "` has no registered key and this job sets no JOIN_KEY. Register it with key_cols = ... in ",
         "hvtiRutilities::register_data(), or set JOIN_KEY in this job's study choices.", call. = FALSE)
  }
  resolved
}

# JOIN_VARS leaves cohort columns out before WHERE runs on the joined rows. A
# condition naming one would otherwise take a value of that name from outside
# the data, silently, as WHERE does for any name that is not a column.
.check_where_join_vars <- function(where, left_out) {
  if (is.null(where) || !length(left_out)) return(invisible(TRUE))
  named <- unique(unlist(lapply(.where_conditions(where), function(cond) .where_columns(cond)$columns)))
  hit <- intersect(named, left_out)
  if (length(hit)) {
    stop("WHERE names ", toString(hit), ", a cohort column JOIN_VARS leaves out. Add it to JOIN_VARS.", call. = FALSE)
  }
  invisible(TRUE)
}

.read_join <- function(cfg, join, resolved, cohort, cohort_id, join_vars, reduce, values = FALSE, filter = NULL,
                       key = character(), keep_unjoined = NULL) {
  jr <- .read_job_source(cfg, join, NULL)
  a <- jr$value
  a_id <- names(a)[tolower(names(a)) == tolower(cohort_id)]
  if (!length(a_id)) {
    stop("`", join, "` has no `", cohort_id, "` column, the identifier this job's cohort uses, so it cannot be ",
         "joined on it.", call. = FALSE)
  }
  a_id <- a_id[[1L]]
  jkey <- .match_columns(replace(resolved$key, tolower(resolved$key) == tolower(cohort_id), a_id), names(a))
  # A rebuilt, unregistered source is not what was read: either key error says so.
  stale <- if (length(jr$out_of_date)) paste0(" ", paste(jr$out_of_date, collapse = " "))
  absent <- setdiff(jkey, names(a))
  if (length(absent)) {
    stop("The key for `", join, "` names a column it does not have: ", toString(absent),
         ". Change JOIN_KEY in edit-study-choices.", stale, call. = FALSE)
  }
  repeats <- sum(duplicated(a[jkey]))
  if (repeats) {
    stop(repeats, if (repeats == 1L) " row" else " rows", " of `", join, "` repeat on its key (", toString(jkey),
         "). Set JOIN_KEY to columns that make each row unique.", stale, call. = FALSE)
  }
  # The job's KEY is kept as the join key is: it may name a joined column whose
  # values the SSN rule would otherwise read as identifiers.
  job_key <- .match_columns(replace(key, tolower(key) == tolower(cohort_id), a_id), names(a))
  a_ids <- .drop_identifiers(a, a_id, union(jkey, intersect(job_key, names(a))))
  # Identifier values of the joined dataset are refused in WHERE as the cohort's are.
  id_values <- if (values) {
    held <- names(a)[tolower(names(a)) %in% c(tolower(cohort_id), .job_identifier_names, tolower(a_ids$identifiers))]
    stats::setNames(lapply(a[held], function(x) unique(.id_text(x[!is.na(x)]))), replace(held, held == a_id, cohort_id))
  }
  j <- .join_ancillary(cohort, a_ids$data, cohort_id, a_id, jkey, join_vars, reduce,
                       filter = if (!is.null(filter)) function(records, cols) filter(records, cols, id_values),
                       keep_unjoined = keep_unjoined)
  list(
    data = j$data, key = j$key, dropped = a_ids$dropped, notes = c(jr$notes, resolved$note, .ssn_notes(a_ids$by_value)),
    out_of_date = jr$out_of_date,
    provenance = jr$record, join_key = replace(jkey, jkey == a_id, cohort_id), id_values = id_values, reduce = j$reduce,
    keep_unjoined = j$keep_unjoined,
    summary = list(source = jr$source, rows = nrow(a), outside = j$outside, without = j$without, left_out = j$left_out,
                   ignored = j$ignored, unvalued = j$unvalued, rule = j$rule, steps = j$steps)
  )
}

# Every setting is checked before the read, so a typo fails fast and is named.
.check_job_settings <- function(dataset, analysis_set, where, id, key, join = NULL, join_vars = NULL, reduce = NULL,
                                join_key = NULL, one_row_per_patient = FALSE, imputation = NULL,
                                whole_patients = FALSE) {
  if (!is.character(dataset) || length(dataset) != 1L || is.na(dataset) || !nzchar(dataset)) {
    stop("DATASET must name one dataset registered in _study.yml, such as \"built\".", call. = FALSE)
  }
  if (!is.null(analysis_set) &&
        (!is.character(analysis_set) || length(analysis_set) != 1L || is.na(analysis_set) || !nzchar(analysis_set))) {
    stop("ANALYSIS_SET must be NULL or name one analysis set, such as \"eda\".", call. = FALSE)
  }
  if (!is.null(analysis_set) && !identical(.canonical_job_dataset(dataset), "study")) {
    stop("An analysis set is written from the study dataset (\"built\"), not `", dataset,
         "`. Set ANALYSIS_SET <- NULL to read `", dataset, "` whole.", call. = FALSE)
  }
  .where_conditions(where)
  if (!is.character(id) || length(id) != 1L || is.na(id) || !nzchar(id)) {
    stop("ID must name one column, such as \"ccfid\".", call. = FALSE)
  }
  if (!is.null(key) && (!is.character(key) || !length(key) || anyNA(key) || !all(nzchar(key)))) {
    stop("KEY must be NULL or name one or more columns, such as ID or c(ID, \"iv_echo\").", call. = FALSE)
  }
  if (!is.null(join) && (!is.character(join) || length(join) != 1L || is.na(join) || !nzchar(join))) {
    stop("JOIN must be NULL or name one registered ancillary dataset, such as \"echo\".", call. = FALSE)
  }
  if (!is.null(join) && identical(.canonical_job_dataset(join), .canonical_job_dataset(dataset))) {
    stop("JOIN names the dataset this job already reads, `", dataset, "`.", call. = FALSE)
  }
  if (is.null(join) && (!is.null(join_vars) || !is.null(reduce) || !is.null(join_key))) {
    stop("JOIN_VARS, REDUCE and JOIN_KEY apply only with JOIN. Set JOIN, or set them back to NULL.", call. = FALSE)
  }
  if (!is.null(join_vars) && (!is.character(join_vars) || !length(join_vars) || anyNA(join_vars) ||
                                !all(nzchar(join_vars)))) {
    stop("JOIN_VARS must be NULL or name cohort columns.", call. = FALSE)
  }
  if (!is.null(reduce)) .check_reduce_setting(reduce)
  if (!is.null(join_key) && (!is.character(join_key) || !length(join_key) || anyNA(join_key) ||
                               !all(nzchar(join_key)))) {
    stop("JOIN_KEY must be NULL or name one or more columns.", call. = FALSE)
  }
  if (!is.logical(one_row_per_patient) || length(one_row_per_patient) != 1L || is.na(one_row_per_patient)) {
    stop("one_row_per_patient must be TRUE or FALSE.", call. = FALSE)
  }
  if (!is.logical(whole_patients) || length(whole_patients) != 1L || is.na(whole_patients)) {
    stop("whole_patients must be TRUE or FALSE.", call. = FALSE)
  }
  if (!is.null(imputation) && (!is.character(imputation) || length(imputation) != 1L || is.na(imputation) ||
                                 !nzchar(imputation))) {
    stop("imputation must be NULL or name one column, such as \"imp\".", call. = FALSE)
  }
  invisible(TRUE)
}

# A long join, keyed on more than the ID, would count every joined record as a
# patient. A wide one, keyed on the ID alone such as an age file, adds columns
# to the cohort and keeps one row per patient, so it is allowed. Checked once
# the join's key is resolved from its registration, before any data is read; a
# wide key that repeats stops in .read_join(), and the rows kept are checked
# again after the read.
.check_one_row_join <- function(one_row_per_patient, join, reduce, join_key, id) {
  if (!one_row_per_patient || is.null(join) || !is.null(reduce)) return(invisible(TRUE))
  if (all(tolower(join_key) == tolower(id))) return(invisible(TRUE))
  stop("JOIN names `", join, "`, keyed on ", toString(join_key), ", but this job models one row per patient, so a ",
       "long join would count every joined record as a patient. Set REDUCE to keep one record per patient, for ",
       "example REDUCE <- list(rule = \"last\", by = \"<date>\"), or use a template that takes repeated records",
       .such_as(.long_join_templates()), ". A join keyed on ", id, " alone needs no REDUCE.", call. = FALSE)
}

# The templates that take a long join: each one that reads its own data with
# read_job_data() and does not set one_row_per_patient = TRUE. Read from the
# installed templates, where that setting is written, so the refusal above
# cannot name a template that refuses too. hz sets it to is.null(START): its
# start/stop rows refuse a long join too, in .check_start_settings(). A deprecated template is left out.
.long_join_templates <- function(root = system.file("templates", package = "hvtiRtemplates")) {
  files <- list.files(root, pattern = "[.]qmd$", recursive = TRUE, full.names = TRUE)
  takes <- vapply(files, function(f) {
    text <- paste(readLines(f, warn = FALSE), collapse = "\n")
    grepl("read_job_data(.cfg, dataset = DATASET", text, fixed = TRUE) &&
      !grepl("one_row_per_patient = (TRUE|is[.]null[(]START[)])", text)
  }, logical(1L))
  stems <- sub("[.]qmd$", "", basename(files[takes]))
  # A deprecated template is not one to recommend, so the catalog's `deprecated_by` rows are left out.
  catalog <- template_catalog()
  catalog <- catalog[!is.na(catalog$deprecated_by), , drop = FALSE]
  deprecated <- paste0(catalog$prefix, ifelse(is.na(catalog$qualifier), "", paste0("-", catalog$qualifier)))
  sort(setdiff(stems, deprecated), method = "radix")
}

.such_as <- function(x) {
  if (!length(x)) return("")
  paste0(", such as ", if (length(x) == 1L) x else paste(toString(x[-length(x)]), "or", x[length(x)]))
}

.require_databuild <- function(version = if (requireNamespace("hvtiRdatabuild", quietly = TRUE)) {
  utils::packageVersion("hvtiRdatabuild")
}) {
  if (is.null(version) || version < "0.3.0") {
    stop("ANALYSIS_SET needs hvtiRdatabuild 0.3.0 or later",
         if (!is.null(version)) paste0(" (", version, " is installed)"),
         "; install it or set ANALYSIS_SET <- NULL.", call. = FALSE)
  }
  invisible(TRUE)
}

.read_job_source <- function(cfg, dataset, analysis_set) {
  if (is.null(analysis_set) && .is_dataset_file(dataset)) return(.read_unregistered(dataset, cfg))
  if (is.null(analysis_set)) {
    read <- .read_registered(dataset, cfg)
    read$source <- paste0("dataset `", dataset, "` (", basename(read$record$path), ")")
    return(read)
  }
  path <- file.path(hvtiRutilities::study_dir("datasets", cfg$root), paste0(analysis_set, ".parquet"))
  .check_analysis_set_built(path, analysis_set)
  .require_databuild()
  # A stale set, read in a draft, signals hvtiRutilities_out_of_date; the
  # message becomes a note in the data table, as a dataset's does.
  read <- .with_out_of_date_notes(.provenance_file_read(
    paste0("analysis_set:", analysis_set), path, cfg,
    function() hvtiRdatabuild::read_analysis_set(analysis_set, cfg = cfg),
    role = paste0("analysis_set:", analysis_set)
  ))
  read$source <- paste0("analysis set `", analysis_set, "` of the study dataset")
  read
}

# Whether a job's data needs the study dataset registered, so study_config()
# should require it. A job that names another registered dataset, or a file,
# reads it without the study default; an analysis set is cut from the study
# dataset, so it does need it.
.needs_study_dataset <- function(dataset, analysis_set = NULL) {
  !is.null(analysis_set) || is.null(dataset) || identical(.canonical_job_dataset(dataset), "study")
}

# A registered name is lowercase letters, digits and underscores, so a DATASET
# carrying an extension can only be a file name.
.is_dataset_file <- function(dataset) grepl("\\.[A-Za-z0-9]+$", dataset)

# The name to suggest registering a DATASET file under: its stem, made a legal
# name, then suffixed until it is neither reserved ("study", "built") nor taken
# by a registered dataset, so the suggested register_data() call succeeds.
.register_name <- function(dataset, cfg = NULL) {
  stem <- gsub("[^a-z0-9_]", "_", sub("\\.[^.]+$", "", tolower(dataset)))
  if (!grepl("^[a-z]", stem)) stem <- paste0("d_", stem)
  taken <- c("study", "built", names(cfg$additional_datasets))
  name <- stem
  n <- 1L
  while (name %in% taken) {
    name <- paste0(stem, "_file", if (n > 1L) n)
    n <- n + 1L
  }
  name
}

.register_call <- function(dataset, name) {
  paste0("hvtiRutilities::register_data(\"", dataset, "\", dataset = \"", name, "\", role = \"named\")")
}

# Reads a file in the datasets folder that was never registered. The job runs,
# as a draft: the record carries working = TRUE, so a final render downstream
# refuses a hand-off saved from these rows (.check_handoff_working()), and the
# data table, "About this run" and the render log all say why and how to fix it.
# Column names and types are normalized as read_built() normalizes a working
# read, so ID, KEY and WHERE mean the same whichever way the data arrive.
.read_unregistered <- function(dataset, cfg) {
  if (grepl("[/\\\\]", dataset)) {
    stop("DATASET names `", dataset, "`, a path. Name a file in the study's datasets folder by its name alone.",
         call. = FALSE)
  }
  path <- file.path(hvtiRutilities::study_dir("datasets", cfg$root), dataset)
  if (!file.exists(path)) {
    stop("DATASET names the file `", dataset, "`, which is not in the study's datasets folder (",
         basename(dirname(path)), "/). Put the file there, or name a registered dataset.", call. = FALSE)
  }
  read <- .provenance_file_read(dataset, file.path(basename(dirname(path)), dataset), cfg, function() {
    raw <- as.data.frame(hvtiRutilities::read_clinical_data(path, convert_types = FALSE))
    lower <- tolower(names(raw))
    if (anyDuplicated(lower)) {
      stop("Lowercasing the column names of ", dataset, " gives duplicates: ",
           toString(unique(lower[duplicated(lower)])), ". Rename them at the source.", call. = FALSE)
    }
    names(raw) <- lower
    logi <- vapply(raw, is.logical, logical(1L))
    raw[logi] <- lapply(raw[logi], as.integer)
    labeled <- vapply(raw, function(x) inherits(x, "haven_labelled"), logical(1L))
    raw[labeled] <- lapply(raw[labeled], function(x) structure(as.vector(x), label = attr(x, "label")))
    raw
  })
  read$record$working <- TRUE
  name <- .register_name(dataset, cfg)
  call <- .register_call(dataset, name)
  read$notes <- c(paste0(
    "**Unregistered data.** This job read ", dataset, " straight from the datasets folder. It is not in ",
    "_study.yml or manifest.yaml, so nothing checks that the file is the one these numbers came from: rebuild it ",
    "and the next render changes without a word. Every number here is a draft. Register it once with ", call,
    ", set DATASET <- \"", name, "\" and render again."
  ), read$notes)
  .run_mark_draft(paste0("it read ", dataset, ", which is not registered"))
  warning("DATASET `", dataset, "` is not registered, so this render is a draft. Register it with ", call,
          " and set DATASET <- \"", name, "\".", call. = FALSE)
  read$source <- paste0("unregistered file `", dataset, "`")
  read
}

# Runs a read (a list), keeping each hvtiRutilities_out_of_date message as a
# note in its `notes` instead of letting it print. Any other message passes.
.with_out_of_date_notes <- function(read) {
  notes <- character()
  read <- withCallingHandlers(read, hvtiRutilities_out_of_date = function(m) {
    notes <<- c(notes, trimws(conditionMessage(m)))
    invokeRestart("muffleMessage")
  })
  read$notes <- unique(c(read$notes, notes))
  read$out_of_date <- unique(c(read$out_of_date, notes))
  read
}

# Reads a registered dataset. When its source has been rebuilt but not
# registered, hvtiRutilities reads the registered version and signals a
# message of class hvtiRutilities_out_of_date. The message is kept as a note
# for the job's data table, where a reader sees it beside the file the job
# read, instead of a bare message wherever the chunk happens to print it.
.read_registered <- function(dataset, cfg) {
  .with_out_of_date_notes(.with_working_read(.provenance_read(dataset, cfg, function() {
    hvtiRutilities::read_built(cfg = cfg, dataset = dataset)
  })))
}

# A read of the working file, not a registered version, is a draft whatever the render
# was asked to be. hvtiRutilities signals it as hvtiRutilities_working_read. The run is
# marked a draft, so "About this run" opens with the notice. The data table's first note
# says so beside the file read, and the record carries working = TRUE, so a hand-off
# saved from these rows is refused by a final render downstream (.check_handoff_working()).
# HVTI_DATA=working signals the same condition for a dataset that is registered, so the
# note names that setting there rather than sending the analyst to register it again.
.with_working_read <- function(read) {
  file <- NULL
  read <- withCallingHandlers(read, hvtiRutilities_working_read = function(m) {
    file <<- sub("^Read the working (.+?), not a registered version.*$", "\\1", trimws(conditionMessage(m)))
    invokeRestart("muffleMessage")
  })
  if (is.null(file)) return(read)
  read$record$working <- TRUE
  if (identical(Sys.getenv("HVTI_DATA"), "working")) {
    note <- paste0("**Working data.** HVTI_DATA=working made this job read the working ", file, " rather than ",
                   "its registered version, so every number here is a draft. Unset HVTI_DATA and render again.")
    reason <- paste0("HVTI_DATA=working made it read the working ", file)
  } else {
    note <- paste0("**Unregistered data.** This job read the working ", file, ", which has no registered ",
                   "version, so every number here is a draft. Register the build with ",
                   "hvtiRutilities::update_manifest() and render again.")
    reason <- paste0("it read the working ", file, ", which is unregistered")
  }
  read$notes <- c(note, read$notes)
  .run_mark_draft(reason)
  read
}

# Checked before anything else, hvtiRdatabuild included: a new study has no
# analysis sets, and the reader's own error is a missing-file path that names
# neither the setting nor the way out (#173).
.check_analysis_set_built <- function(path, analysis_set) {
  if (!file.exists(path)) {
    stop("ANALYSIS_SET names `", analysis_set, "`, an analysis set this study has not built. ",
         "Set ANALYSIS_SET <- NULL to read the registered study dataset, or build the set with ",
         "hvtiRdatabuild::write_analysis_set() first.", call. = FALSE)
  }
  invisible(path)
}

# One data-table row per WHERE step.
.where_rows <- function(steps) {
  lapply(seq_len(if (is.null(steps)) 0L else nrow(steps)), function(i) {
    c(paste0("`", steps$shown[[i]], "`"),
      paste0("removed ", steps$removed[[i]], if (steps$missing[[i]]) paste0(" (", steps$missing[[i]], " missing)") else ""))
  })
}

# What the ID counts, for a report's "rows on N ...": a ccfidu is one operation, as each template's ID
# comment says, and any other ID is taken as the patient's.
.unit_noun <- function(id) if (identical(tolower(id), "ccfidu")) "operations" else "patients"

# "1 operation", "1,234 patients": a count of what the ID counts.
.n_units <- function(n, id) {
  units <- .unit_noun(id)
  paste(format(n, big.mark = ","), if (n == 1L) sub("s$", "", units) else units)
}

.job_record <- function(source, rows_read, who, dropped, steps, counts, notes = character(), join = NULL,
                        labels = NULL, vars = NULL) {
  rows <- list(
    c("Source", source),
    c("Rows read", format(rows_read, big.mark = ",")),
    c("ID", if (who$fallback) paste0("`", who$id, "` (no ccfid; fell back to ", who$id, ")") else paste0("`", who$id, "`")),
    c("Identifiers dropped", if (length(dropped)) paste0("`", dropped, "`", collapse = ", ") else "none")
  )
  # VARS runs on the whole study dataset, before the join and WHERE.
  if (!is.null(vars)) rows <- c(rows, .vars_rows(vars))
  # The join comes before WHERE, which runs on the joined rows.
  units <- .unit_noun(who$id)
  if (!is.null(join)) {
    rows[[length(rows) + 1L]] <- c("Joined", paste0(join$source, ", ", format(join$rows, big.mark = ","), " rows read"))
    rows[[length(rows) + 1L]] <- c("Joined records outside the cohort", format(join$outside, big.mark = ","))
    # With REDUCE, WHERE on joined columns filters the records first, so the
    # patients left with no record are counted after it.
    rows <- c(rows, .where_rows(join$steps))
    rows[[length(rows) + 1L]] <- c(paste("Cohort", units, "with no joined record"), paste0(
      format(join$without, big.mark = ","),
      if (isTRUE(join$left_out > 0L)) paste(", left out: a long join keeps the", units, "with records") else ""
    ))
    if (!is.null(join$rule)) rows[[length(rows) + 1L]] <- c(paste("Reduced to one row per", sub("s$", "", units)), join$rule)
    if (isTRUE(join$ignored > 0L)) {
      # A patient whose records all lack the value has none chosen, and is not
      # among the patients with no joined record above, so is counted here.
      left <- if (is.null(join$unvalued)) 0L else join$unvalued
      rows[[length(rows) + 1L]] <- c("Joined records with no reduction value", paste0(
        format(join$ignored, big.mark = ","),
        if (left) paste0(", leaving ", .n_units(left, who$id),
                         " with no record chosen")
      ))
    }
  }
  rows <- c(rows, .where_rows(steps))
  rows[[length(rows) + 1L]] <- c("Rows kept", paste0(format(counts$rows, big.mark = ","), " rows on ",
                                                     format(counts$patients, big.mark = ","), " ", units,
                                                     if (!is.null(counts$imputations)) {
                                                       paste0(", in ", counts$imputations, " imputation",
                                                              if (counts$imputations != 1L) "s")
                                                     }))
  if (!is.null(labels)) {
    rows[[length(rows) + 1L]] <- c("Labels", paste0(.label_overrides_file, ", ", labels, " applied"))
  }
  for (note in notes) rows[[length(rows) + 1L]] <- c("Note", note)
  data.frame(step = vapply(rows, `[[`, "", 1L), value = vapply(rows, `[[`, "", 2L))
}

# A study's labels_overrides.yml, at its root beside _study.yml, labels the columns it names in every job's data
# (#726). hvtiRutilities::label_map() tells a job whose columns lack labels, as a joined CSV's do, to add one, and
# apply_label_overrides() documents the file at the study root, but no job read it. Read here, it labels the cohort
# and the joined columns alike, after the join and WHERE, so every template gets it. A name is matched ignoring case,
# since the data's names are read in lowercase (#724). A name the data lacks is passed over without a word: one file
# serves every job, and a joined dataset's columns are absent from a job that does not join it. Returns the data and
# the number of columns labeled, NULL when the study has no such file.
.label_overrides_file <- "labels_overrides.yml"

.apply_study_labels <- function(d, root) {
  path <- if (is.character(root) && length(root) == 1L) file.path(root, .label_overrides_file)
  if (is.null(path) || !file.exists(path)) return(list(data = d, applied = NULL))
  overrides <- .read_label_yaml(path, "label")
  # The whole file is checked, not only the names this job's data has, so a malformed file fails in every job alike.
  for (key in names(overrides)) {
    label <- overrides[[key]]
    if (!(is.character(label) || is.numeric(label)) || length(label) != 1L || is.na(label) || !nzchar(label)) {
      stop(.label_overrides_file, " must give ", key, " one label as text.", call. = FALSE)
    }
  }
  twice <- unique(tolower(names(overrides))[duplicated(tolower(names(overrides)))])
  if (length(twice)) {
    stop(.label_overrides_file, " names ", paste(twice, collapse = ", "), " more than once, in different cases. ",
         "Column names are read in lowercase, so keep one entry for each.", call. = FALSE)
  }
  cols <- names(d)[match(tolower(names(overrides)), tolower(names(d)))]
  for (i in which(!is.na(cols))) attr(d[[cols[[i]]]], "label") <- as.character(overrides[[i]])
  list(data = d, applied = length(unique(cols[!is.na(cols)])))
}

# A downstream job reuses its upstream job's selection. A setting the job sets
# itself must agree; one left NULL is taken from upstream. Every field the
# upstream selection carries keeps its upstream value, including the ones not
# compared here (rows, patients): a setting only fills a field upstream lacks.
.upstream_fields <- c(dataset = "DATASET", analysis_set = "ANALYSIS_SET", where = "WHERE", id = "ID",
                      key = "KEY", time = "TIME", event = "EVENT", join = "JOIN", join_vars = "JOIN_VARS",
                      reduce = "REDUCE", join_key = "JOIN_KEY")

.join_fields <- c("join", "join_vars", "reduce", "join_key")

.check_upstream_selection <- function(upstream, settings) {
  if (is.null(settings)) settings <- list()
  if (is.null(upstream)) return(settings)
  if (!is.null(settings$dataset)) settings$dataset <- .canonical_job_dataset(settings$dataset)
  if (!is.null(upstream$dataset)) upstream$dataset <- .canonical_job_dataset(upstream$dataset)
  out <- upstream
  for (field in intersect(names(.upstream_fields), names(settings))) {
    mine <- settings[[field]]
    if (is.null(mine)) next
    if (field == "reduce") {
      # Compared as its one-line description.
      mine <- .reduce_text(mine)
    } else if (is.call(mine) || is.name(mine) || is.list(mine)) {
      mine <- vapply(.where_conditions(mine), function(x) paste(deparse(x, width.cutoff = 500L), collapse = " "), "")
    }
    # An upstream selection without the join fields read no join, whether it
    # predates them or was saved without one, so a join here cannot rebuild it.
    if (!field %in% names(upstream) && !field %in% .join_fields) {
      out[[field]] <- mine
      next
    }
    theirs <- if (field == "reduce") .reduce_text(upstream[[field]]) else as.character(upstream[[field]])
    same <- if (field %in% c("id", "key", "join_vars", "join_key", "reduce")) {
      identical(tolower(mine), tolower(theirs))
    } else {
      identical(as.character(mine), theirs)
    }
    if (!same) {
      if (field == "where") {
        cols <- unique(c(upstream$id, upstream$key, settings$id, settings$key))
        mine <- .mask_conditions(mine, cols)
        theirs <- .mask_conditions(theirs, cols)
      }
      stop(.upstream_fields[[field]], " here (", paste(mine, collapse = ", "), ") differs from the upstream job's (",
           if (length(theirs)) paste(theirs, collapse = ", ") else "none", "). Leave it NULL to use the upstream value, or rerun ",
           "the upstream job with the new value.", call. = FALSE)
    }
  }
  out
}

# The data step of a downstream job: take the upstream job's selection from
# its hand-off lineage, check this job's settings against it, and (unless the
# job reads no data) rebuild exactly the upstream rows. `rerun` says what to
# run again when the hand-off carries no selection; a bootstrap report names
# its runner, which is a study script and not a template.
.read_upstream_job_data <- function(cfg, lineage, settings, read = TRUE, source = NULL,
                                    rerun = "Rerun the upstream job with the current template, then rerun this one.") {
  upstream <- lineage$selection
  if (is.null(upstream)) {
    stop("The upstream job's saved output", if (!is.null(source)) paste0(" (", source, ")"),
         " carries no single recorded data selection: it predates the data contract, or its inputs ",
         "disagreed and were combined. ", rerun, call. = FALSE)
  }
  sel <- .check_upstream_selection(upstream, settings)
  if (!read) return(list(selection = sel))
  where <- if (length(sel$where)) lapply(sel$where, str2lang)
  # A long join saved before keep_unjoined was recorded was an inner join (#613).
  keep_unjoined <- if (!is.null(sel$keep_unjoined)) sel$keep_unjoined else is.null(sel$join) || !is.null(sel$reduce)
  job_data <- withCallingHandlers(
    # With a join the recorded key is the joined result's; the cohort's own is
    # recorded beside it.
    do.call(read_job_data, list(cfg, dataset = sel$dataset, analysis_set = sel$analysis_set,
                                where = where, id_col = sel$id, key_cols = if (is.null(sel$join)) sel$key else sel$cohort_key,
                                join = sel$join, join_cols = sel$join_vars, reduce = sel$reduce,
                                join_key_cols = sel$join_key, keep_unjoined = keep_unjoined,
                                vars = sel$vars$pieces),
            quote = TRUE, envir = parent.frame()),
    # A file saved before WHERE on the identifier was refused can carry one.
    hvtiRtemplates_where_identifier = function(e) {
      stop("The upstream job's saved output", if (!is.null(source)) paste0(" (", source, ")"),
           " has a WHERE condition, `", e$shown, "`, that ", e$what, ", which this version refuses: each WHERE ",
           "condition is saved, values included, in a job's output. Exclude those patients in the dataset build, ",
           "or with an hvtiRdatabuild analysis set; remove it from the upstream job's WHERE, then rerun the ",
           "upstream job, and this one.", call. = FALSE)
    }
  )
  now <- attr(job_data$record, "selection")
  if (!identical(as.integer(now$rows), as.integer(upstream$rows)) ||
        !identical(as.integer(now$patients), as.integer(upstream$patients))) {
    stop("The upstream job used ", upstream$rows, " rows on ", .n_units(upstream$patients, now$id), "; this job read ",
         now$rows, " rows on ", .n_units(now$patients, now$id), ". This job did not rebuild the upstream cohort: ",
         "WHERE may refer to a variable rather than a value, or the data changed since the upstream job ran. ",
         "Rerun the upstream job.", call. = FALSE)
  }
  # The vars pieces were rerun from the study's R/ as it stands now: what they did, and the values they wrote, must
  # be what the upstream fit used. Without this the row, patient and key checks all pass over changed columns.
  if (!is.null(upstream$vars) &&
        (!identical(now$vars$actions, upstream$vars$actions) || !identical(now$vars$digest, upstream$vars$digest))) {
    stop("The study's vars pieces (", paste0("`", upstream$vars$pieces, "`", collapse = ", "), ") changed since the ",
         "upstream job ran: they now ", if (!identical(now$vars$actions, upstream$vars$actions)) "record other actions"
         else "write other values", ". Rerun the upstream job.", call. = FALSE)
  }
  # A selection recorded before key_hash existed is checked on its counts alone.
  if (!is.null(upstream$key_hash) && !identical(now$key_hash, upstream$key_hash)) {
    stop("The patients this job read differ from the upstream job's, though the counts may match. ",
         "The data changed since the upstream job ran; rerun the upstream job.", call. = FALSE)
  }
  list(job_data = job_data, selection = sel)
}

# A downstream hazard job's cohort gate. The counts are typed once, as EXPECTED
# in the first job of the set (ac, hz), which saves them as its hand-off's
# `cohort`. A later job checks its rebuilt rows against those, so the same
# numbers are never retyped. Returns this job's counts, invisibly.
.check_upstream_cohort <- function(d, lineage, event, time, source) {
  keys <- c("n", "n_events", "n_censored")
  want <- lineage$cohort
  if (!is.list(want) || !all(keys %in% names(want))) {
    stop("The upstream job's saved output (", source, ") records no cohort counts: it predates them. ",
         "Rerun the upstream job with the current template, then rerun this one.", call. = FALSE)
  }
  # Checked before coercing: as.integer() truncates, so a saved n of 3.7 would
  # otherwise pass against a count of 3. Raised by Codex on #255.
  whole <- vapply(want[keys], function(x) {
    is.numeric(x) && length(x) == 1L && is.finite(x) && x >= 0 && x == round(x)
  }, logical(1L))
  if (!all(whole)) {
    stop("The upstream job's saved output (", source, ") records cohort counts that are not whole, ",
         "non-negative numbers (", paste(keys[!whole], collapse = ", "), "), so it is not a valid hand-off. ",
         "Rerun the upstream job with the current template, then rerun this one.", call. = FALSE)
  }
  want <- lapply(want[keys], as.integer)
  cc <- hvtiRutilities::cohort_counts(d, time_col = time, event_col = event)
  if (!identical(cc[keys], want)) {
    stop("The upstream job (", source, ") counted N=", want$n, " / events=", want$n_events, " / censored=",
         want$n_censored, "; this job counts N=", cc$n, " / events=", cc$n_events, " / censored=", cc$n_censored,
         " on the same rows. The data changed since the upstream job ran; rerun the upstream job, then this one.",
         call. = FALSE)
  }
  invisible(cc)
}

#' Stop on a bootstrap bag that carries patient-level data
#'
#' A bag holds a screen's replicates and its settings, never the rows it
#' resampled. `boot_bag()` builds one that way, but a hazard bag is a list
#' its runner writes by hand, and a field, or the environment of a formula or
#' a function saved in it, can hold the runner's data.
#'
#' The guard is by NAME. It stops on a list element, data frame column or
#' matrix column named for the job's ID, MRN or eMRN (ignoring case), wherever
#' it sits, and on such a binding in an environment a formula or function in
#' the bag carries. It does not see an ID stored under another name, an ID
#' used as row names, or data in an environment it does not walk: a named
#' environment (global, package, namespace), which is saved by reference, and
#' an unforced promise, which is skipped because reading it would evaluate it.
#' A binding that cannot be read, and an active binding, which is never
#' evaluated, are reported rather than passed. The carried lineage is searched
#' like any other attribute, except that the names of the selection's own
#' fields are not matched: `read_job_data()` writes them, and its
#' `id` field holds a column name, not patient values.
#'
#' @param bag The bag or chunk, as read.
#' @param id The job's resolved ID column.
#' @param source What to call the bag in the message.
#' @return `TRUE`, invisibly, or an error naming each place found.
#' @noRd
.check_bag_identifiers <- function(bag, id, source = "The bootstrap bag") {
  wanted <- unique(tolower(c(id, .job_identifier_names)))
  seen <- list()
  found <- character()
  walk <- function(x, at, match_names = TRUE) {
    if (is.environment(x)) {
      if (nzchar(environmentName(x)) || any(vapply(seen, identical, logical(1L), x))) return(invisible())
      seen[[length(seen) + 1L]] <<- x
      names <- ls(x, all.names = TRUE)
      # Reading either would run code: an unforced promise is skipped, and an
      # active binding, which could return anything, is reported unread.
      active <- names[rlang::env_binding_are_active(x, names)]
      for (name in active) found <<- c(found, paste0(at, ": ", name, " (an active binding, not read)"))
      lazy <- names[rlang::env_binding_are_lazy(x, names)]
      for (name in setdiff(names, c(active, lazy))) {
        here <- paste0(at, ": ", name)
        value <- tryCatch(get(name, envir = x), error = function(e) {
          found <<- c(found, paste0(here, " (unreadable: ", conditionMessage(e), ")"))
          NULL
        })
        if (tolower(name) %in% wanted && length(value)) found <<- c(found, here)
        walk(value, here)
      }
      return(walk(parent.env(x), at))
    }
    if (is.function(x) && !is.primitive(x)) walk(environment(x), paste0(at, ", a function's environment"))
    hit <- if (match_names) unique(c(names(x), colnames(x))) else colnames(x)
    hit <- hit[tolower(hit) %in% wanted]
    if (length(hit) && length(x)) found <<- c(found, paste0(at, "$", hit))
    extra <- attributes(x)
    extra <- extra[setdiff(names(extra), c("names", "row.names", "class", "dim", "dimnames"))]
    for (name in names(extra)) walk(extra[[name]], paste0(at, ", attribute ", name))
    if (is.list(x)) {
      labels <- if (is.null(names(x))) rep("", length(x)) else names(x)
      for (i in seq_along(x)) {
        here <- paste0(at, if (nzchar(labels[[i]])) paste0("$", labels[[i]]) else paste0("[[", i, "]]"))
        # The selection's fields are named by read_job_data(), and `id` holds a
        # column name; what they hold is still searched.
        walk(x[[i]], here, match_names = here != "bag, attribute hvti_provenance$selection")
      }
    }
    invisible()
  }
  walk(bag, "bag")
  if (length(found)) {
    stop(source, " holds patient-level data: ", paste(unique(found), collapse = "; "), ". A bag holds the screen's ",
         "replicates and its settings, never the rows it resampled or their patient identifier. Delete this ",
         "file and rerun the bootstrap runner without changing what it saves.",
         call. = FALSE)
  }
  invisible(TRUE)
}
