# bl's carried-forward selection, the hand-off from a bl screen to the
# imputation (mi) and the propensity model (lm-propensity_binary). The SAS
# summary job ended with the analyst's list written as comments; here it is a
# table the report prints and a file the next two jobs print beside their own
# variable lists. It informs those lists and never makes them.

# The variables a bl screen carries forward: every candidate retained at
# RETAIN_PCT that belongs to no declared cluster, the members the analyst
# chose for each cluster, and the variables carried whatever the screen did.
# `freq` is boot_frequencies() output, `clusters` the CLUSTERS list and
# `cluster_pct` boot_clusters() output.
.bl_selection <- function(freq, clusters, cluster_pct, carry, force, retain_pct, n_boot) {
  cols <- c("variable", "pct", "retained")
  missing <- setdiff(cols, names(freq))
  if (length(missing)) stop("The frequency table has no column ", paste(missing, collapse = ", "), ".", call. = FALSE)
  if (!is.list(carry) || (length(carry) && (is.null(names(carry)) || any(!nzchar(names(carry))) ||
                                              anyDuplicated(names(carry))))) {
    stop("CARRY must be a list naming each cluster once, such as list(Age = \"age\").", call. = FALSE)
  }
  unknown <- setdiff(names(carry), names(clusters))
  if (length(unknown)) {
    stop("CARRY names ", paste(unknown, collapse = ", "), ", which CLUSTERS does not declare.", call. = FALSE)
  }
  for (nm in names(carry)) {
    pick <- carry[[nm]]
    if (!is.character(pick) || !length(pick) || anyNA(pick)) {
      stop("CARRY$", nm, " must name one or more of the cluster's members.", call. = FALSE)
    }
    stray <- setdiff(pick, clusters[[nm]])
    if (length(stray)) {
      stop("CARRY$", nm, " names ", paste(stray, collapse = ", "), ", which is not a member of the ", nm,
           " cluster (", paste(clusters[[nm]], collapse = ", "), ").", call. = FALSE)
    }
  }
  if (!is.character(force) || anyNA(force) || anyDuplicated(force)) {
    stop("FORCE must name each variable once, or be character().", call. = FALSE)
  }
  members <- unlist(clusters, use.names = FALSE)
  pct_of <- function(v) {
    i <- match(v, freq$variable)
    ifelse(is.na(i), NA_real_, freq$pct[i])
  }
  single <- freq$variable[freq$retained & !freq$variable %in% members]
  rows <- list(data.frame(variable = single, reason = rep("retained", length(single)), pct = pct_of(single)))
  for (nm in names(carry)) {
    rows[[length(rows) + 1L]] <- data.frame(variable = carry[[nm]], reason = paste0("chosen from cluster ", nm),
                                            pct = pct_of(carry[[nm]]))
  }
  forced <- setdiff(force, unlist(lapply(rows, `[[`, "variable")))
  rows[[length(rows) + 1L]] <- data.frame(variable = forced, reason = rep("carried regardless", length(forced)),
                                          pct = pct_of(forced))
  selection <- do.call(rbind, rows)
  dup <- unique(selection$variable[duplicated(selection$variable)])
  if (length(dup)) {
    stop(paste(dup, collapse = ", "), " is chosen from more than one cluster. Carry it from one.", call. = FALSE)
  }
  rownames(selection) <- NULL
  cl <- cluster_pct[cluster_pct$pct_any >= retain_pct, , drop = FALSE]
  unpicked <- setdiff(cl$cluster, names(carry))
  list(selection = selection, unpicked = unpicked, retain_pct = retain_pct, n_boot = n_boot)
}

# The selection beside a downstream job's own list: whether each carried
# variable is in it, and the job's own variables the screen did not carry.
.bl_selection_beside <- function(selection, used) {
  out <- selection
  out$in_job <- out$variable %in% used
  extra <- setdiff(used, out$variable)
  if (length(extra)) {
    out <- rbind(out, data.frame(variable = extra, reason = rep("not carried by bl", length(extra)),
                                 pct = rep(NA_real_, length(extra)), in_job = rep(TRUE, length(extra))))
  }
  rownames(out) <- NULL
  out
}
