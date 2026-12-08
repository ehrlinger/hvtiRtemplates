# The vars hook of read_job_data(): a job names, in VARS, functions in the study's R/ (the "pieces" of its
# R/vars.R), and read_job_data() runs them in order on the whole study dataset, after the identifiers are dropped
# and before any join or WHERE, the order SAS's `%vars; subset` runs in. An aggregate such as a screening mean or a
# missingness rate therefore always sees every built row, whatever rows the job keeps. See
# dev/specs/2026-12-02-vars-first-slice-plan.md, step 2, and 2026-10-14-bd-vars-action-items-design.md, 5.3.
#
# A piece takes a data frame and returns it. The actions it calls (hvtiRdatabuild::transform_ln() and its
# siblings) append to the data's "vars_actions" attribute, naming the columns each creates (`into`) and the
# existing columns whose missing values it fills (`fills`). Those are the only columns a piece may write.

.vars_attr <- "vars_actions"

.check_vars_setting <- function(vars) {
  if (is.null(vars)) return(invisible(NULL))
  if (!is.character(vars) || !length(vars) || anyNA(vars) || !all(nzchar(vars)) || anyDuplicated(vars)) {
    stop("VARS must be NULL or the names of functions in the study's R/, each once, in the order they run, ",
         "such as VARS <- c(\"vars_transforms\").", call. = FALSE)
  }
  invisible(vars)
}

# A digest of the values a piece wrote, on the whole build, rows ordered by the study key. The action record alone
# cannot show a changed result: a piece whose arithmetic changed reports the same action, columns, arguments and
# counts. Values, not code, so a comment edit in R/vars.R forces no rerun and a changed result always does.
.vars_digest <- function(d, cols, key) {
  ord <- do.call(order, c(unname(as.list(d[key])), method = "radix"))
  values <- lapply(d[sort(cols, method = "radix")], function(x) {
    x <- x[ord]
    attributes(x) <- attributes(x)[intersect(names(attributes(x)), c("class", "levels"))]
    x
  })
  digest::digest(values, algo = "sha256")
}

# Values compared, not storage: a fill that widens an integer column to double changes no observed value.
# A key or value as text that does not depend on its storage: 100000L and 1e5 both give "100000".
.vars_text <- function(x) if (is.numeric(x)) sprintf("%.17g", as.double(x)) else as.character(x)

.vars_same <- function(a, b) {
  if (is.numeric(a) && is.numeric(b)) return(identical(as.double(a), as.double(b)))
  identical(as.vector(a), as.vector(b)) && identical(class(a), class(b))
}

# A piece is the study's: looked up from the job's environment up to the global environment, where a render sources
# the study's R/, never in a package namespace or on the search path, so `vars` cannot resolve to ggplot2::vars().
.find_vars_piece <- function(name, env) {
  while (!identical(env, emptyenv())) {
    if (!isNamespace(env) && !identical(env, baseenv()) && !startsWith(environmentName(env), "imports:")) {
      f <- get0(name, envir = env, mode = "function", inherits = FALSE)
      if (!is.null(f)) return(f)
    }
    if (identical(env, globalenv())) break
    env <- parent.env(env)
  }
  NULL
}

# Runs the pieces in order on `d`. Returns the data with the attribute removed, the columns written, and the record
# the selection keeps: the piece names, each piece's actions and each piece's digest.
.run_vars_pieces <- function(d, pieces, env, key) {
  actions <- list()
  digests <- character()
  written <- character()
  for (piece in pieces) {
    f <- .find_vars_piece(piece, env)
    if (is.null(f)) {
      stop("VARS names `", piece, "`, which is not a function in the study's R/. Define it in the study's ",
           "R/vars.R, or take it out of VARS.", call. = FALSE)
    }
    before <- d
    attr(before, .vars_attr) <- NULL
    after <- f(before)
    who <- paste0("The vars piece `", piece, "`")
    if (!is.data.frame(after)) {
      stop(who, " returned ", class(after)[1L], ", not a data frame. A piece takes the data and returns it.",
           call. = FALSE)
    }
    if (nrow(after) != nrow(before)) {
      stop(who, " returned ", nrow(after), " rows from ", nrow(before), ". A vars piece never adds or removes ",
           "rows: remove patients in the build or with WHERE.", call. = FALSE)
    }
    acts <- attr(after, .vars_attr, exact = TRUE)
    if (is.null(acts)) acts <- list()
    attr(after, .vars_attr) <- NULL
    into <- unique(unlist(lapply(acts, `[[`, "into"), use.names = FALSE))
    fills <- unique(unlist(lapply(acts, `[[`, "fills"), use.names = FALSE))
    removed <- setdiff(names(before), names(after))
    if (length(removed)) {
      stop(who, " removed column(s) ", paste0("`", removed, "`", collapse = ", "), ". A vars piece adds columns ",
           "and fills missing values; drop columns in the build.", call. = FALSE)
    }
    unnamed <- setdiff(setdiff(names(after), names(before)), into)
    if (length(unnamed)) {
      stop(who, " added column(s) ", paste0("`", unnamed, "`", collapse = ", "), " that no action in its record ",
           "names. Write columns through the vars actions, which record what they did.", call. = FALSE)
    }
    for (col in names(before)) {
      b <- before[[col]]
      a <- after[[col]]
      if (.vars_same(a, b)) next
      if (!col %in% fills) {
        stop(who, " changed column `", col, "`, which no action in its record names. A vars piece never ",
             "changes an existing value: a correction goes in the study's overlay.", call. = FALSE)
      }
      observed <- !is.na(b)
      if (!.vars_same(a[observed], b[observed])) {
        changed <- is.na(a[observed]) | .vars_text(a[observed]) != .vars_text(b[observed])
        stop(who, " changed ", sum(changed),
             " non-missing value(s) of `", col, "`, which it fills. A fill only replaces missing values.",
             call. = FALSE)
      }
    }
    piece_cols <- intersect(c(into, fills), names(after))
    actions[[piece]] <- acts
    digests[[piece]] <- .vars_digest(after, piece_cols, key)
    written <- union(written, piece_cols)
    d <- after
  }
  list(data = d, written = written, record = list(pieces = pieces, actions = actions, digest = digests))
}

# With ANALYSIS_SET the read returns a subset, so the pieces run on the whole study dataset and the columns they wrote
# are carried onto the set's rows, matched on the study's key: an added column is added, a filled column replaced by
# its filled whole-build values.
.carry_vars <- function(set, whole, written, key, analysis_set) {
  missing_key <- key[!tolower(key) %in% tolower(names(set))]
  if (length(missing_key)) {
    stop("ANALYSIS_SET `", analysis_set, "` does not carry the study key (", paste0("`", missing_key, "`", collapse = ", "),
         "), so the columns VARS writes on the whole study dataset cannot be matched to its rows. Add the key to the ",
         "set's vars in _study.yml and write the set again, or read the study dataset with WHERE.", call. = FALSE)
  }
  set_key <- .match_columns(key, names(set))
  tuple <- function(x, k) do.call(paste, c(unname(lapply(x[k], .vars_text)), sep = "\r"))
  whole_tuples <- tuple(whole, key)
  if (anyDuplicated(whole_tuples)) {
    stop("The study key (", paste0("`", key, "`", collapse = ", "), ") repeats in the study dataset, so the columns VARS ",
         "writes cannot be matched to ANALYSIS_SET `", analysis_set, "`'s rows one to one. Register the study dataset with ",
         "a key that names one row, or read it with WHERE.", call. = FALSE)
  }
  at <- match(tuple(set, set_key), whole_tuples)
  if (anyNA(at)) {
    stop(sum(is.na(at)), " row(s) of ANALYSIS_SET `", analysis_set, "` have no row in the study dataset, so VARS ",
         "cannot carry its columns to them. The set was written from another version of the study dataset: ",
         "write it again.", call. = FALSE)
  }
  for (col in written) {
    value <- whole[[col]][at]
    have <- .match_columns(col, names(set))
    if (length(have) && have %in% names(set)) {
      # A column the set holds keeps its own values: only its missing cells take the whole build's, and an observed
      # value that differs means the set and the build disagree.
      mine <- set[[have]]
      observed <- !is.na(mine)
      # A column with nothing observed has nothing to disagree with, and takes the build's values and type whole,
      # rather than a logical NA column's.
      if (!any(observed)) {
        set[[have]] <- value
        next
      }
      if (!.vars_same(mine[observed], value[observed])) {
        stop("ANALYSIS_SET `", analysis_set, "` holds values of `", have, "` that differ from the study dataset's, so ",
             "VARS cannot fill it from the whole build. The set was written from another version of the study ",
             "dataset: write it again.", call. = FALSE)
      }
      mine[!observed] <- value[!observed]
      set[[have]] <- mine
    } else {
      set[[col]] <- value
    }
  }
  set
}

# One "About this run" row per action, saying what it did. Values never appear: names, arguments and counts only.
.vars_rows <- function(record) {
  rows <- list()
  for (piece in record$pieces) {
    acts <- record$actions[[piece]]
    if (!length(acts)) {
      rows[[length(rows) + 1L]] <- c("Vars", paste0("`", piece, "`: no recorded action"))
      next
    }
    for (a in acts) {
      args <- if (length(a$args)) {
        paste0(", ", paste(names(a$args), vapply(a$args, function(v) paste(format(v), collapse = " "), ""),
                           sep = " = ", collapse = ", "))
      }
      out <- c(a$into, a$fills)
      done <- if (identical(a$status, "applied")) paste(format(a$n_set, big.mark = ","), "set") else a$status
      rows[[length(rows) + 1L]] <- c("Vars", paste0(
        "`", piece, "`: ", a$action, "(", paste0("`", a$inputs, "`", collapse = ", "), args, ")",
        if (length(out)) paste0(" -> ", paste0("`", out, "`", collapse = ", ")), ", ", done
      ))
    }
  }
  rows
}
