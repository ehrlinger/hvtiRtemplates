# The two tables a SAS bootstrap summary job printed: %sumboot's Summary of
# Results and %cluster's counts, stacked as its Cluster Summary. The bl, br, bc
# and bh reports show them in the SAS layout.

#' %sumboot's Summary of Results
#'
#' One row per term, in [hvtiRbootstrap::boot_summary()]'s order (most often
#' selected first), with the columns `%sumboot` printed. `min`, `max`, `mean`
#' and `std` describe the coefficient over the replicates that selected the term.
#'
#' @param summary A data frame from `hvtiRbootstrap::boot_summary()`.
#' @return A data frame: `obs`, `variable`, `n`, `pct`, `min`, `max`, `mean`,
#'   `std`.
#' @noRd
.sumboot_table <- function(summary) {
  need <- c("variable", "n", "pct", "mean", "sd", "min", "max")
  missing <- setdiff(need, names(summary))
  if (length(missing)) {
    stop("The bootstrap summary has no ", paste(missing, collapse = ", "), " column.", call. = FALSE)
  }
  data.frame(obs = seq_len(nrow(summary)), variable = summary$variable, n = summary$n, pct = summary$pct,
             min = summary$min, max = summary$max, mean = summary$mean, std = summary$sd,
             stringsAsFactors = FALSE)
}

#' %cluster's counts for each declared cluster, stacked
#'
#' For each cluster, how many replicates selected 0, 1, 2, ... of its members
#' (`ncluster`), as a count and a percent of all replicates. `pctclust`, on
#' each cluster's first row, is the percent of replicates that selected at
#' least one member. SAS printed it only on the `ncluster = 0` row, so a
#' cluster every replicate reached showed a blank; here it reads 100.
#'
#' @param coefs A numeric matrix, one row per replicate and one column per
#'   term, `NA` where the replicate did not select the term.
#' @param clusters A named list of character vectors of terms.
#' @return A data frame: `obs`, `ncluster`, `count`, `percent`, `clname`,
#'   `pctclust`, in the order the clusters were declared.
#' @noRd
.cluster_distribution <- function(coefs, clusters) {
  if (!is.matrix(coefs) || is.null(colnames(coefs))) stop("`coefs` must be a matrix with term names.", call. = FALSE)
  if (!is.list(clusters) || !length(clusters) || is.null(names(clusters)) || any(!nzchar(names(clusters)))) {
    stop("`clusters` must be a non-empty named list.", call. = FALSE)
  }
  absent <- setdiff(unlist(clusters, use.names = FALSE), colnames(coefs))
  if (length(absent)) {
    stop("Clusters name terms no replicate carries: ", paste(absent, collapse = ", "), ".", call. = FALSE)
  }
  rows <- lapply(names(clusters), function(nm) {
    k <- rowSums(!is.na(coefs[, clusters[[nm]], drop = FALSE]))
    tab <- table(k)
    count <- as.integer(tab)
    pctclust <- rep(NA_real_, length(count))
    pctclust[1L] <- 100 * mean(k > 0)
    data.frame(ncluster = as.integer(names(tab)), count = count, percent = 100 * count / length(k),
               clname = nm, pctclust = pctclust, stringsAsFactors = FALSE)
  })
  out <- do.call(rbind, rows)
  cbind(obs = seq_len(nrow(out)), out)
}
