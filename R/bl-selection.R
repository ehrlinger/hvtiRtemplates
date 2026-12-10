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
.bl_selection <- function(freq, clusters, cluster_pct, carry, force, retain_pct, n_boot, complete = TRUE) {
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
    if (anyDuplicated(pick)) {
      stop("CARRY$", nm, " names ", paste(unique(pick[duplicated(pick)]), collapse = ", "), " more than once.",
           call. = FALSE)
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
  # The reason names the cluster's own frequency, which is what put the member here: a member's own
  # frequency can sit below the cutoff while its cluster's is well above it. A cluster the screen did not
  # keep is said so, since a member carried from it is the analyst's choice and not the screen's.
  for (nm in names(carry)) {
    cl_pct <- cluster_pct$pct_any[match(nm, cluster_pct$cluster)]
    kept <- !is.na(cl_pct) && cl_pct >= retain_pct
    reason <- paste0("chosen from cluster ", nm, if (kept) ", kept in " else ", NOT kept: selected in ",
                     format(round(cl_pct, 1), nsmall = 1), "%")
    rows[[length(rows) + 1L]] <- data.frame(variable = carry[[nm]], reason = reason, pct = pct_of(carry[[nm]]))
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
  list(selection = selection, unpicked = unpicked, retain_pct = retain_pct, n_boot = n_boot,
       complete = isTRUE(complete))
}

# How the screen behind a bl list differs from the data a reading job read:
# another analysis set, another WHERE, or another version of a dataset both
# read. One sentence per difference; none when they agree. A job that reads
# mi's output reads another dataset than bl did, so datasets are compared by
# name and only a version of the same one counts. Not a stop: the list only
# informs a choice, and the analyst decides whether it still applies.
.bl_selection_drift <- function(lineage, data, selection) {
  bl_sel <- lineage$selection
  if (is.null(bl_sel)) return("bl's list records no selection, so it cannot be compared with this job's data.")
  out <- character()
  if (!identical(bl_sel$analysis_set, selection$analysis_set)) {
    set_shown <- function(x) if (is.null(x)) "none" else x
    out <- c(out, paste0("bl screened analysis set ", set_shown(bl_sel$analysis_set), " and this job read ",
                         set_shown(selection$analysis_set), "."))
  }
  if (!identical(.where_text(bl_sel$where), .where_text(selection$where))) {
    where_shown <- function(s) {
      w <- .where_shown(s)
      if (length(w)) paste(w, collapse = "; ") else "none"
    }
    out <- c(out, paste0("bl's WHERE is ", where_shown(bl_sel), " and this job's is ", where_shown(selection), "."))
  }
  for (rec in data) {
    for (bl_rec in lineage$data) {
      if (identical(rec$dataset, bl_rec$dataset) && !identical(rec$sha256, bl_rec$sha256)) {
        out <- c(out, paste0("bl screened another version of ", rec$dataset, " than this job read."))
      }
    }
  }
  unique(out)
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

# Where a reading job finds bl's list: BL_SET's folder in the study's
# estimates, or the job's own set when BL_SET is NULL. Looked up without
# set_path(), which would make the folder when it is not there.
.bl_selection_path <- function(bl_set, root, subject, type) {
  if (!is.null(bl_set) &&
        (!is.character(bl_set) || length(bl_set) != 1L || is.na(bl_set) || !grepl("^[A-Za-z0-9_]+-[A-Za-z0-9_]+$", bl_set))) {
    stop("BL_SET must be NULL or one set name, \"<subject>-<type>\", such as \"treatment-propensity\".", call. = FALSE)
  }
  set <- if (is.null(bl_set)) paste0(subject, "-", type) else bl_set
  path <- file.path(hvtiRutilities::study_dir("estimates", root), set, "bl-selection.rds")
  if (!is.null(bl_set) && !file.exists(path)) {
    stop("BL_SET names ", bl_set, ", and there is no bl-selection.rds there. Render the bl job in that set first, ",
         "or set BL_SET to the set it is in.", call. = FALSE)
  }
  path
}
