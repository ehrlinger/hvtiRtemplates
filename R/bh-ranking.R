# bh's ranking, the hand-off from the bh report to hm's check pass. bh ranks the
# candidates by how often the bootstrap screen selects them; the check pass
# prints that ranking beside the model's covariates. It informs the analyst's
# choice of COVARIATES and never makes it.

# The ranking bh saves: one row per phase and candidate, from its frequency table.
.bh_ranking <- function(freq, retain_pct, n_boot, complete) {
  cols <- c("phase", "variable", "n", "pct", "mc_error", "near_threshold", "retained")
  missing <- setdiff(cols, names(freq))
  if (length(missing)) stop("The frequency table has no column ", paste(missing, collapse = ", "), ".", call. = FALSE)
  list(ranking = as.data.frame(freq[cols]), retain_pct = retain_pct, n_boot = n_boot, complete = isTRUE(complete))
}

# The datasets a lineage read, by checksum.
.lineage_sha <- function(lineage) {
  sort(unique(vapply(lineage$data, function(x) if (is.null(x$sha256)) NA_character_ else as.character(x$sha256), character(1L))))
}

# A ranking is hm's to print only when bh screened the data hz fitted: the same
# datasets, by checksum, and the same rows. Anything else ranks other patients.
.check_ranking_data <- function(bh_lineage, hz_lineage) {
  bh_sha <- .lineage_sha(bh_lineage)
  hz_sha <- .lineage_sha(hz_lineage)
  if (!identical(bh_sha, hz_sha)) {
    stop("bh ranked its candidates on other data than hz fitted: bh read ", paste(bh_sha, collapse = ", "),
         " and hz read ", paste(hz_sha, collapse = ", "), ". Point bh's runner at hz's data, run it again, ",
         "and render bh before this check pass.", call. = FALSE)
  }
  bh_where <- .where_text(bh_lineage$selection$where)
  hz_where <- .where_text(hz_lineage$selection$where)
  if (!identical(bh_where, hz_where)) {
    stop("bh ranked its candidates on other rows than hz fitted: bh's WHERE is ",
         if (length(bh_where)) paste(bh_where, collapse = "; ") else "none", " and hz's is ",
         if (length(hz_where)) paste(hz_where, collapse = "; ") else "none", ".", call. = FALSE)
  }
  invisible(TRUE)
}

# The ranking beside the model: whether each ranked candidate is in COVARIATES
# for its phase.
.ranking_beside_model <- function(ranking, covariates) {
  in_model <- mapply(function(p, v) v %in% covariates[[p]], ranking$phase, ranking$variable, USE.NAMES = FALSE)
  out <- ranking
  out$in_model <- as.logical(in_model)
  out[order(out$phase, -out$pct), , drop = FALSE]
}

# A recorded WHERE as text, one entry per condition, whether it was recorded as
# a call, a list of calls or text.
.where_text <- function(where) {
  if (is.null(where)) return(character(0))
  if (is.language(where)) return(deparse1(where))
  if (is.list(where)) return(vapply(where, function(w) if (is.language(w)) deparse1(w) else as.character(w), ""))
  as.character(where)
}
