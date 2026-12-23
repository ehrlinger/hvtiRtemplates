# bh's ranking, the hand-off from the bh report to hm's check pass. bh ranks the
# candidates by how often the bootstrap screen selects them; the check pass
# prints that ranking beside the model's covariates. It informs the analyst's
# choice of COVARIATES and never makes it.

# The ranking bh saves: one row per phase and candidate, from its frequency table.
# `weights_as` and `weight` are the bag's, for .check_weight_model() in hm.
.bh_ranking <- function(freq, retain_pct, n_boot, complete, weights_as = NULL, weight = NULL) {
  cols <- c("phase", "variable", "n", "pct", "mc_error", "near_threshold", "retained")
  missing <- setdiff(cols, names(freq))
  if (length(missing)) stop("The frequency table has no column ", paste(missing, collapse = ", "), ".", call. = FALSE)
  list(ranking = as.data.frame(freq[cols]), retain_pct = retain_pct, n_boot = n_boot, complete = isTRUE(complete),
       weights_as = weights_as, weight = weight)
}

# The datasets a lineage read, by checksum.
.lineage_sha <- function(lineage) {
  sort(unique(vapply(lineage$data, function(x) if (is.null(x$sha256)) NA_character_ else as.character(x$sha256), character(1L))))
}

# A ranking is hm's to print only when bh screened the data hz fitted: the same
# datasets, by checksum, the same WHERE, and the same patients, by the key hash
# read_job_data() records. Datasets and WHERE can agree while the rows differ (a
# join, a reduction or a study helper in WHERE that changed), so the key hash
# decides. A message shows WHERE as a report may (its masked form), and never a hash.
.check_ranking_data <- function(bh_lineage, hz_lineage) {
  bh_sha <- .lineage_sha(bh_lineage)
  hz_sha <- .lineage_sha(hz_lineage)
  if (!identical(bh_sha, hz_sha)) {
    stop("bh ranked its candidates on other data than hz fitted: bh read ", paste(bh_sha, collapse = ", "),
         " and hz read ", paste(hz_sha, collapse = ", "), ". Point bh's runner at hz's data, run it again, ",
         "and render bh before this check pass.", call. = FALSE)
  }
  bh_sel <- bh_lineage$selection
  hz_sel <- hz_lineage$selection
  if (!identical(.where_text(bh_sel$where), .where_text(hz_sel$where))) {
    bh_where <- .where_shown(bh_sel)
    hz_where <- .where_shown(hz_sel)
    stop("bh ranked its candidates on other rows than hz fitted: bh's WHERE is ",
         if (length(bh_where)) paste(bh_where, collapse = "; ") else "none", " and hz's is ",
         if (length(hz_where)) paste(hz_where, collapse = "; ") else "none", ".", call. = FALSE)
  }
  if (is.null(bh_sel$key_hash) || is.null(hz_sel$key_hash)) {
    stop("bh's ranking or hz's model records no fingerprint of the patients it read, so this check pass cannot ",
         "tell whether bh screened hz's patients. Run ", if (is.null(hz_sel$key_hash)) "hz" else "bh's runner",
         " again with this version, render it, then render this pass again.", call. = FALSE)
  }
  if (!identical(bh_sel$key_hash, hz_sel$key_hash)) {
    stop("bh ranked its candidates on other patients than hz fitted: the datasets and WHERE agree, but the rows ",
         "each one read differ. The data or the cohort settings changed between the two runs. Run bh's runner ",
         "again on hz's data, render bh, then render this pass again.", call. = FALSE)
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

# A selection's WHERE as a report may show it: the masked form read_job_data()
# records, or, for a record without one, the conditions masked here on its ID and
# key columns.
.where_shown <- function(selection) {
  if (!is.null(selection$where_shown)) return(as.character(selection$where_shown))
  where <- .where_text(selection$where)
  if (!length(where)) return(character(0))
  .mask_conditions(where, unique(c(selection$id, selection$key)))
}

# hm-selection.rds, whose candidates the bh runner screens, must come from the
# hz.rds the runner reads: hm's selection runner records that read among its
# artifacts. Candidates chosen against an earlier hz fit name another fit's
# phases, or its rows, and a screen on them ranks nothing hm fits.
.check_selection_hz <- function(sel_lineage, hz_record) {
  same <- vapply(sel_lineage$artifacts, function(a) {
    identical(a$path, hz_record$path) && identical(a$sha256, hz_record$sha256)
  }, logical(1L))
  if (!any(same)) {
    stop("hm-selection.rds was not screened on this hz.rds: hz ran again after hm's selection runner, or the ",
         "selection runner read another set. Run hm's selection runner again, then this runner.", call. = FALSE)
  }
  invisible(TRUE)
}
