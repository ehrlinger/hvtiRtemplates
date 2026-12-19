# SID clustering: stability

# SID clustering: stability

Published

2026-12-19 11:24

This job asks which of the reported clusters the data fix and which they
leave open. The forest behind SID clustering makes random choices, so
the clusters a `sid-clusters` job reports are one draw from the method.
This job grows the SID forest again `REPEATS` times on the same patients
and the same imputed values, changing only the random seed, clusters
exactly as `sid-clusters` does, and compares every refit with the
reported solution.

It reports agreement (adjusted Rand index), how often each reported
group is found again and how much it overlaps (Jaccard index), where a
group’s patients go when no refit cluster matches it, a co-association
matrix that needs no labels at all, and, if `TRACK` names one, the share
of a binary characteristic, or of one level of a coded one, in each
group across the refits. When `sid-clusters` matched its clusters to a
`REFERENCE`, such as a published assignment, the refits are also
measured against the reference’s groups, beside this rerun’s own. With
`DROP_VARS` set it repeats the refits without the named clustering
variables, the check a reviewer asks for when a variable might build the
groups it is then used to describe. Four more checks are optional and
off by default: another grouping of the clusters at K (`ALT_COLLAPSE`)
or at another K (`ALT_K`), measured on the same refits; refits with
inputs indexed to body size adjusted for it (`SIZE_FREE_N`); and refits
on new imputations (`IMPUTE_N`).

**What this does not cover.** By default the patients are not resampled,
though each tree still samples them anew with each seed, and the
imputation is not repeated: this is the method’s own randomness only. A
group that comes back across many seeds is fixed by the data, not the
draw; one that comes and goes depends on the forest’s randomness.
`BOOT_REPEATS` adds subsamples of patients, drawn without replacement,
and `IMPUTE_N` adds refits on new imputations. Other analyst choices (K
and the variables) are covered by sensitivity analyses.

**More.** The package site’s article on SID clustering says how to read
the adjusted Rand index, each group’s Jaccard index, the co-association
matrix and PAC, the patient subsamples and the `DROP_VARS` comparison:
<https://ehrlinger.github.io/hvtiRtemplates/articles/method-sid.html>

This template is **in flight**: one study has run its shape end to end.

Code

``` r
SUBJECT <- "echo"
TYPE    <- "sid"
.in <- knitr::current_input(dir = TRUE)
suppressPackageStartupMessages({
  library(cluster)
  library(randomForestSRC)
  library(hvtiPlotR)
  library(hvtiRutilities)
})
# rf.cores = 1: randomForestSRC's results change with the thread count even
# with every seed held fixed, so a refit is only reproducible single-threaded.
options(rf.cores = 1L, mc.cores = 1L)
# The oldest versions this template works with.
if (utils::packageVersion("cluster") < "2.1.8") {
  stop("This job needs cluster >= 2.1.8; ", utils::packageVersion("cluster"),
       " is installed.\nUpdate it, then re-render.", call. = FALSE)
}
if (utils::packageVersion("hvtiPlotR") < "2.8.29") {
  stop("This job needs hvtiPlotR >= 2.8.29 (the package floor); ", utils::packageVersion("hvtiPlotR"),
       " is installed.\nUpdate it, then re-render.", call. = FALSE)
}
# To render a job you have not finished, leave a chunk out with the chunk
# option skip, giving the reason in quotes, or call hvtiRtemplates::stop_here()
# in a chunk to leave out everything below it. ?stop_here has more.
.job <- hvtiRtemplates:::.job_setup(SUBJECT, TYPE, envir = environment())
.root <- .job$root
set_path <- .job$set_path
.provenance_data <- list()
# Saves a figure as <name>.png and .pdf in this set's graphs/ folder (or `kind`'s),
# under the SAVE_FIGURES and FIGURES study choices.
save_figure <- function(plot, name, width = 6, height = 4, kind = "graphs", linked = FALSE) {
  hvtiRtemplates:::.save_figure(plot, set_path(kind, paste0(name, ".png")), width, height,
                                SAVE_FIGURES, FIGURES, linked)
}
.job$notice
```

**final** · data: see About this run · rendered by gallery on gallery ·
hvtiRtemplates 1.7.8

## Study choices

Edit these values for this study before rendering.

Code

``` r
# Demo: the number of refits. Each grows sid-fit's whole set of forests again, so
# the job takes REPEATS times as long as sid-fit's forests (50 refits of a 5000-tree
# forest on 774 patients took about 5.5 hours). 50 is enough to see whether
# the agreement is unimodal; 20 shows the gross picture.
REPEATS <- 10

# Demo: where the refit seeds start. Refit r's forests are seeded from
# SEED_OFFSET + (r - 1) * M + 1, M seeds apiece. The render stops if any of them
# is sid-fit's own forest seed. Adding refits later reuses the ones already cached.
SEED_OFFSET <- 100

# Demo: optionally, a binary cohort column (0/1 or TRUE/FALSE) whose share is
# tracked in each reported group across the refits, such as the repair
# pathway when a group is known for it, or one level of a coded column:
#   TRACK <- list(var = "<coded column>", level = 2)
# which tracks the share of patients at that level. It need not be a
# clustering variable. NULL tracks nothing.
TRACK <- NULL

# Demo: optionally, clustering variables to leave out in a second set of
# REPEATS refits, compared with the first. Use it when a variable might build
# the groups it is later used to describe. NULL runs no second set; setting it
# doubles the run time.
DROP_VARS <- NULL

# Demo: optionally, the number of patient subsamples. Each grows sid-fit's
# forests on a random BOOT_FRACTION of the patients, drawn without replacement,
# and clusters them as sid-clusters does, so it asks whether the clusters come
# back from other patients, not only from other seeds. Each costs about as much
# as a refit. 0 runs none.
BOOT_REPEATS <- 0

# Demo: the share of the patients in each subsample, a whole percentage such
# as 0.8 (the cache names carry it). Drawn without
# replacement: a patient drawn twice would share every leaf with its copy, and
# the clusters would look more stable than they are.
BOOT_FRACTION <- 0.8

# Demo: optionally, an alternative grouping of the clusters at K, measured
# beside the reported groups on the same refits and subsamples: a named list
# with one entry per group, naming the letters it joins, such as
#   ALT_COLLAPSE <- list(`C+E` = c("C", "E"), `D+F+G` = c("D", "F", "G"))
# Letters not named stay as they are. No refit is grown again. NULL measures none.
ALT_COLLAPSE <- NULL

# Demo: optionally, groupings of the clusters at another K, ALT_K_K, each
# measured on the same refits and subsamples as ALT_COLLAPSE is at K: a named
# list of groupings, each written as ALT_COLLAPSE is, such as
#   ALT_K <- list(proposed = list(`E+I` = c("E", "I"), `D+F+G` = c("D", "F", "G")))
# No refit is grown again. NULL measures none.
ALT_K <- NULL

# Demo: the K at which ALT_K's groupings are measured, one of the K
# sid-clusters drew. Used only when ALT_K is set.
ALT_K_K <- NULL

# Demo: optionally, the number of size-adjusted refits. The first SIZE_FREE_N
# refit seeds are grown again with each SIZE_FREE_VARS input replaced by its
# residual from a linear fit of log(x) on log(SIZE_VAR), so each has a twin
# among the refits that differs only in that adjustment. It removes a straight-
# line association on the log scale from those inputs, not every trace of size:
# read the result as sensitivity to the adjustment. Use it when inputs indexed
# to body size might build a group of small or large patients. Each costs
# about as much as a refit, and
# SIZE_FREE_N cannot exceed REPEATS. 0 runs none. After changing SIZE_VAR or
# SIZE_FREE_VARS, set REFIT <- TRUE, as for DROP_VARS.
SIZE_FREE_N <- 0

# Demo: the body-size column the size-adjusted refits regress on, such as body
# surface area at the measurement. It must be finite, positive for every
# patient and not constant, and need not be a clustering variable.
SIZE_VAR <- NULL

# Demo: the clustering variables to adjust for size, such as the measurements the
# build indexed to body size. Each must be numeric and never negative; a zero
# (a defect that is absent) stays below every positive value, keeping its order.
SIZE_FREE_VARS <- NULL

# Demo: the K at which the size-adjusted refits are measured, one of the K
# sid-clusters drew, such as the K where a group of small patients splits off.
# NULL measures them at K.
SIZE_FREE_K <- NULL

# Demo: optionally, the number of refits grown on new imputations. Draw j fills
# the missing values again with sid-fit's own imputation call, M times as
# sid-fit does, changing only the seed, and is grown with the j-th refit seed.
# Each is compared with its twin, the refit from the same seed on sid-fit's
# imputations, so the pair differs only in the imputed values. A draw costs M
# imputations and one refit. At most REPEATS / 2; 0 runs none.
IMPUTE_N <- 0

# Demo: where the new imputations' seeds start. Draw j's imputation m is seeded
# IMPUTE_SEED_OFFSET + (j - 1) * M + m. The render stops if any of them is one
# of sid-fit's own imputation seeds.
IMPUTE_SEED_OFFSET <- 5000

# Demo: the co-association band counted as ambiguous: a pair of patients
# clustered together in more than the first share of refits and fewer than the
# second (PAC, the proportion of ambiguous clustering).
PAC_BAND <- c(0.1, 0.9)

# Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher);
# options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package.
# SAVE_FIGURES <- FALSE saves none; FIGURES keeps only the figures whose names
# start with one of its entries, e.g. FIGURES <- c("sid-stability-agreement").
SAVE_FIGURES <- TRUE
FIGURES <- NULL

# Set TRUE after changing a choice above. A cache whose inputs changed stops the
# render instead of returning the old result; TRUE recomputes only the caches
# that are out of date.
REFIT <- FALSE
```

Code

``` r
# Adjusted Rand index between two labelings of the same patients (Hubert and
# Arabie 1985). Labels are compared only as partitions, so names do not matter.
stab_ari <- function(a, b) {
  tab <- table(a, b)
  n <- sum(tab)
  pairs <- sum(choose(tab, 2))
  ra <- sum(choose(rowSums(tab), 2))
  cb <- sum(choose(colSums(tab), 2))
  expected <- ra * cb / choose(n, 2)
  top <- (ra + cb) / 2 - expected
  if (top == 0) return(if (pairs == expected) 1 else 0)
  (pairs - expected) / top
}

# Gives each refit cluster the reference label it overlaps most (Jaccard
# index), so several refit clusters may take one label and a reference label
# may be taken by none. Returns the mapped label for every patient. Ties go to
# the reference label that sorts first, never to the order PAM numbered them.
stab_best_match <- function(draw, ref) {
  draw <- as.character(draw)
  ref <- as.character(ref)
  refs <- sort(unique(ref))
  lab <- vapply(sort(unique(draw)), function(g) {
    b <- draw == g
    j <- vapply(refs, function(r) {
      a <- ref == r
      sum(a & b) / sum(a | b)
    }, numeric(1))
    refs[which.max(j)]
  }, character(1))
  unname(lab[draw])
}

# Jaccard index between the patients carrying `group` in two labelings; 0
# when neither has any (no refit cluster matched the group).
stab_jaccard <- function(mapped, ref, group) {
  a <- ref == group
  b <- mapped == group
  u <- sum(a | b)
  if (u == 0) 0 else sum(a & b) / u
}

# Share of labelings (columns) in which each pair of patients (rows) is in
# one cluster. Accumulated one labeling at a time, so memory stays n by n.
stab_coassoc <- function(labels) {
  labels <- as.matrix(labels)
  co <- matrix(0, nrow(labels), nrow(labels), dimnames = list(rownames(labels), rownames(labels)))
  for (j in seq_len(ncol(labels))) co <- co + outer(labels[, j], labels[, j], `==`)
  co / ncol(labels)
}

# Proportion of ambiguous clustering (Senbabaoglu et al. 2014): the share of
# distinct pairs whose co-association lies strictly inside `band`.
stab_pac <- function(co, band = c(0.1, 0.9)) {
  v <- co[upper.tri(co)]
  mean(v > band[1] & v < band[2])
}

# A share as a percentage. Under 1% keeps one decimal (2 of 369 is 0.5%, not
# 0%); halves round up, not to even as sprintf() does (9 of 40 is 23%).
stab_pct <- function(x) {
  up <- function(v, d) floor(v * 10^d + 0.5 + 1e-9) / 10^d
  ifelse(is.na(x), "-", ifelse(x > 0 & x < 0.01, sprintf("%.1f%%", up(100 * x, 1)),
                               sprintf("%.0f%%", up(100 * x, 0))))
}

# Median (range), for summaries over refits.
stab_q <- function(x, d = 2) {
  if (!length(x)) return("-")
  sprintf(paste0("%.", d, "f (%.", d, "f to %.", d, "f)"), stats::median(x), min(x), max(x))
}
```

## The reported solution

Code

``` r
.cfg <- study_config(start = .root, require_data = FALSE)
.need <- c(sid = "sid.rds", clusters = "sid-clusters.rds")
for (f in .need) {
  if (!file.exists(set_path("estimates", f))) {
    stop("No ", f, " in this set. Render sid-fit, then sid-clusters, before this job: it compares refits ",
         "with the solution sid-clusters reports.", call. = FALSE)
  }
}
.sid_read <- hvtiRtemplates:::.read_handoff(set_path("estimates", "sid.rds"), "SID fit", .cfg, "the sid-fit job")
sid <- .sid_read$value
.cl_read <- hvtiRtemplates:::.read_handoff(set_path("estimates", "sid-clusters.rds"), "SID clusters", .cfg,
                                           "the sid-clusters job")
sid_cl <- .cl_read$value
.provenance_data <- .sid_read$lineage$data
.provenance_artifacts <- c(.sid_read$lineage$artifacts, list(.sid_read$record), list(.cl_read$record))
if (!identical(sid_cl$id_key, sid$id_key)) {
  stop("sid-clusters.rds and sid.rds were made with different ID keys. Render sid-clusters again.", call. = FALSE)
}
# The reported clusters must come from this sid.rds. A sid-fit rerun with other settings keeps
# the patients and the key, so only the checksum sid-clusters recorded for the sid.rds it read
# shows that its solution belongs to an older forest.
.cl_sid_sha <- unlist(lapply(.cl_read$lineage$artifacts, function(a) a$sha256))
if (!.sid_read$record$sha256 %in% .cl_sid_sha) {
  stop("sid-clusters was rendered on an earlier sid.rds than the one in this set. Render sid-clusters again, ",
       "so the refits are compared with the solution of the current forest.", call. = FALSE)
}
K <- sid_cl$k
if (is.null(K) || is.null(sid_cl$clusters)) {
  stop("sid-clusters has not reported a solution (its K is NULL). Choose K there and render it again.", call. = FALSE)
}
.ids <- rownames(sid$dist)
if (!identical(sid_cl$clusters$id, .ids)) {
  stop("sid-clusters.rds does not list the patients of sid.rds in the same order. Render sid-clusters again.",
       call. = FALSE)
}
# The reference: letters at K, and the groups reported, which are the letters
# themselves unless sid-clusters collapsed some of them.
ref_letter <- sid_cl$clusters$cluster
ref_group <- if (is.null(sid_cl$clusters$group)) ref_letter else sid_cl$clusters$group
.k_range <- as.integer(sub("^pm", "", names(sid_cl$letters)))
ref_pam <- lapply(stats::setNames(.k_range, .k_range), function(k) sid_cl$pam[[k]]$clustering)
# What PAM clustered on in sid-clusters, so the refits use the same metric. A sid-clusters.rds from before
# PAM_ON existed ran PAM on the SID distance.
pam_on <- if (is.null(sid_cl$pam_on)) "sid" else sid_cl$pam_on
# How sid-clusters cut the distance, so the refits cut it the same way. A sid-clusters.rds from before
# CLUSTER_METHOD existed ran PAM.
cluster_method <- if (is.null(sid_cl$cluster_method)) "pam" else sid_cl$cluster_method
if (!cluster_method %in% c("pam", "hclust")) {
  stop("sid-clusters.rds names CLUSTER_METHOD \"", cluster_method, "\", which this job cannot refit. Render sid-clusters again.",
       call. = FALSE)
}
# Each patient's group in sid-clusters' REFERENCE, NA where it has none, and the group COLLAPSE makes of it.
# NULL when sid-clusters set no REFERENCE. sid-clusters read the reference and checked its IDs, so this job
# measures against exactly the groups that job matched its letters to.
ref_pub_letter <- sid_cl$clusters$reference
ref_pub_group <- if (is.null(sid_cl$clusters$reference_group)) ref_pub_letter else sid_cl$clusters$reference_group
ref_assigned <- if (!is.null(ref_pub_letter)) sum(!is.na(ref_pub_letter))
if (!is.null(ref_pub_letter)) {
  # The reference dataset sid-clusters read joins this job's lineage.
  .sha_sid <- vapply(.provenance_data, function(p) p$sha256, "")
  .provenance_data <- c(.provenance_data, Filter(function(p) !p$sha256 %in% .sha_sid, .cl_read$lineage$data))
}
.s <- sid$settings
cat("Patients:", length(.ids), " K:", K, " Reported groups:", toString(sort(unique(ref_group))), "\n",
    "SID settings from sid-fit: ntree ", .s$ntree, ", reduce ", .s$sid_reduce, ", seed ", .s$seed, "\n",
    if (cluster_method == "hclust") {
      "Clusters by: complete-linkage hierarchical clustering of the SID distance, as sid-clusters ran it\n"
    } else {
      paste0("PAM on: ", if (pam_on == "profile") "the profile distance, as sid-clusters ran it" else "the SID distance", "\n")
    },
    if (!is.null(ref_pub_letter)) {
      paste0("Reference: `", sid_cl$reference$dataset, "`, ", ref_assigned, " of ", length(.ids),
             " patients assigned, groups ", toString(sort(unique(stats::na.omit(ref_pub_group)))), "\n")
    }, sep = "")
```

    Patients:800 K:3 Reported groups:A, B, C
    SID settings from sid-fit: ntree 1000, reduce TRUE, seed 1024
    PAM on: the SID distance

## The data the refits use

The refits must see exactly the values the reported forest saw:
sid-fit’s patients, matched by ID digest, with the missing values filled
from sid-fit’s own imputations, never imputed again. With `M > 1` every
refit grows one forest on each of the M completed datasets, takes each
forest’s distance matrix and averages the M matrices before clustering;
no forest is averaged. The refits vary the forests’ seeds alone. The job
stops if the data changed.

Code

``` r
.key <- tryCatch(hvtiRtemplates:::.study_id_key(.root, create = FALSE), error = function(e) {
  stop("This study's patient-ID key is missing. Restore the study's .hvti/id_key (copying a study loses hidden files); ",
       "rerunning sid-fit would make a new key that no saved result matches.", call. = FALSE)
})
if (!identical(hvtiRtemplates:::.id_key_fingerprint(.key), sid$id_key)) {
  stop("This study's ID key has changed since sid-fit ran, so its patients cannot be matched. Rerun sid-fit.",
       call. = FALSE)
}
.up <- hvtiRtemplates:::.read_upstream_job_data(.cfg, .sid_read$lineage, list(), source = "sid.rds")
job_data <- .up$job_data
.provenance_data <- c(.provenance_data, list(job_data$provenance),
                      if (!is.null(job_data$provenance_join)) list(job_data$provenance_join))
# The datasets read now must be the ones sid-fit recorded. The rebuild checks the patients, not
# their values, so a re-registered dataset with changed measurements would otherwise be refit
# and its changes reported as seed instability.
.sha_now <- c(job_data$provenance$sha256, job_data$provenance_join$sha256)
.sha_fit <- unlist(lapply(.sid_read$lineage$data, function(p) p$sha256))
if (length(setdiff(.sha_now, .sha_fit))) {
  stop("The dataset changed since sid-fit ran. Render sid-fit and sid-clusters again.", call. = FALSE)
}
.rows <- match(.ids, hvtiRtemplates:::.id_digest(job_data$data[[.up$selection$id]], .key))
if (anyNA(.rows)) stop("The rebuilt cohort lacks patients the SID fit clustered; rerun sid-fit.", call. = FALSE)
cohort <- job_data$data[.rows, , drop = FALSE]
x <- cohort[sid$vars]
# As sid-fit does: text variables, and the variables its FACTORS declared, become factors before the forest.
# A sid.rds from before FACTORS records none.
.chr <- names(x)[vapply(x, is.character, logical(1))]
x[.chr] <- lapply(x[.chr], factor)
.fac <- intersect(sid$settings$factors, names(x))
x[.fac] <- lapply(x[.fac], factor)
CACHE_DIR <- dirname(set_path("estimates", "sid.rds"))
M <- as.integer(.s$m)
# The observed values can agree while the imputed ones differ: an interrupted sid-fit rerun
# may replace an imputation cache before sid.rds. sid-fit records a fingerprint of each
# completed dataset its forests saw, so the refits are held to exactly those values.
if (length(sid$data_fingerprint) != M) {
  stop("sid.rds does not record a fingerprint for each of its ", M, " completed datasets (sid-fit before this ",
       "release). Render sid-fit and sid-clusters again.", call. = FALSE)
}
# Completed dataset m, as sid-fit's forest m saw it.
completed <- function(m) {
  if (!anyNA(x)) return(x)
  path <- file.path(CACHE_DIR, paste0("sid-fit-impute-", m, ".rds"))
  if (!file.exists(path)) {
    stop("The data have missing values but sid-fit's imputation cache ", basename(path), " is not in ", CACHE_DIR,
         ". Render sid-fit again to restore it; this job does not impute on its own.", call. = FALSE)
  }
  imp <- readRDS(path)$value
  filled <- as.data.frame(if (inherits(imp, "mids")) mice::complete(imp, 1) else imp)[sid$vars]
  # The cache holds no IDs, so its rows are checked against the observed values:
  # if they line up, every observed value agrees with the cached copy.
  agree <- vapply(sid$vars, function(v) {
    o <- !is.na(x[[v]])
    nrow(filled) == nrow(x) && identical(as.character(filled[[v]][o]), as.character(x[[v]][o]))
  }, logical(1))
  if (!all(agree)) {
    stop("sid-fit's cached imputation ", m, " does not match the rebuilt cohort (", toString(sid$vars[!agree]),
         "). The data or sid-fit's choices changed since it ran: render sid-fit and sid-clusters again.", call. = FALSE)
  }
  filled
}
x_m <- lapply(seq_len(M), completed)
.fp_bad <- which(vapply(x_m, hvtiRtemplates:::.sid_data_fingerprint, character(1)) != sid$data_fingerprint)
if (length(.fp_bad)) {
  stop("The data rebuilt here differ from the completed data sid-fit's forest ", toString(.fp_bad), " saw (its ",
       "imputation cache was replaced, or its choices changed). Render sid-fit and sid-clusters again.", call. = FALSE)
}
cat("Values filled from each of sid-fit's ", M, " imputation(s): ", sum(is.na(x)), "\n", sep = "")
```

    Values filled from each of sid-fit's 1 imputation(s): 203

Code

``` r
# The name TRACK is shown under in the tables and figure: the column, or the column and its level.
.track_label <- NULL
if (!is.null(TRACK)) {
  .one <- function(v) length(v) == 1L && !is.na(v)
  .level_form <- is.list(TRACK) && length(TRACK) == 2L && setequal(names(TRACK), c("var", "level")) &&
    is.character(TRACK$var) && .one(TRACK$var) && .one(TRACK$level)
  if (!.level_form && !(is.character(TRACK) && .one(TRACK))) {
    stop("TRACK must be NULL, a 0/1 column name, or list(var = \"<coded column>\", level = <one of its values>).",
         call. = FALSE)
  }
  .track_var <- tolower(if (.level_form) TRACK$var else TRACK)
  if (!requireNamespace("patchwork", quietly = TRUE)) {
    stop("TRACK draws a second panel, which needs the patchwork package. Install it, then re-render.", call. = FALSE)
  }
  if (!.track_var %in% names(cohort)) stop("TRACK names a column the cohort does not have: ", .track_var, call. = FALSE)
  # TRACK's name and level print in the table headings and the figure, so an identifier column is refused
  # before its values are read: the cohort keeps the ID, which a level check alone would let through.
  .no_show <- hvtiRtemplates:::.no_values(cohort, .up$selection$id, attr(job_data$record, "selection")$key)
  hvtiRtemplates:::.refuse_display(.track_var, .no_show, "TRACK")
  track <- cohort[[.track_var]]
  if (.level_form) {
    # Compared as text, so a level written 2 matches a column stored as 2, "2" or a factor level "2".
    if (!as.character(TRACK$level) %in% as.character(stats::na.omit(track))) {
      stop("TRACK's level, ", TRACK$level, ", is not a value of ", .track_var, ".", call. = FALSE)
    }
    track <- as.integer(as.character(track) == as.character(TRACK$level))
    .track_label <- paste0(.track_var, " = ", TRACK$level)
  } else {
    if (is.logical(track)) track <- as.integer(track)
    if (!all(stats::na.omit(track) %in% c(0, 1))) {
      stop("TRACK must be a 0/1 or TRUE/FALSE column; for a coded column, name one level: ",
           "TRACK <- list(var = \"", .track_var, "\", level = <one of its values>).", call. = FALSE)
    }
    .track_label <- .track_var
  }
}
if (!is.null(DROP_VARS)) {
  DROP_VARS <- tolower(DROP_VARS)
  .bad <- setdiff(DROP_VARS, sid$vars)
  if (length(.bad)) stop("DROP_VARS names variable(s) sid-fit did not cluster on: ", toString(.bad), call. = FALSE)
  if (length(setdiff(sid$vars, DROP_VARS)) < 2L) stop("DROP_VARS leaves fewer than two variables.", call. = FALSE)
}
# The optional checks below are read only after the refits, so their choices are checked here, before any forest
# grows: a mistyped letter would otherwise stop the render hours in.
.whole <- function(v, lo = 0) is.numeric(v) && length(v) == 1L && !is.na(v) && v >= lo && v == trunc(v)
if (!.whole(REPEATS, 2)) stop("REPEATS must be a whole number, 2 or more.", call. = FALSE)
# A grouping of the letters at one K, written as ALT_COLLAPSE is: named groups, each letter in at most one.
.check_grouping <- function(gp, at, what) {
  if (!is.list(gp) || !length(gp) || is.null(names(gp)) || any(!nzchar(names(gp))) || anyDuplicated(names(gp))) {
    stop(what, " must be a list of groups, each with its own name.", call. = FALSE)
  }
  .bad <- setdiff(unlist(gp), at)
  if (length(.bad)) stop(what, " names letters that are not clusters at that K: ", toString(.bad), call. = FALSE)
  if (anyDuplicated(unlist(gp))) stop(what, " puts a letter in two groups.", call. = FALSE)
  # A group named as a letter left on its own would merge with that letter's patients.
  .clash <- intersect(names(gp), setdiff(at, unlist(gp)))
  if (length(.clash)) stop(what, " names a group after a letter it leaves alone: ", toString(.clash), call. = FALSE)
}
.letters_k <- function(k) unique(unname(sid_cl$letters[[paste0("pm", k)]]))
if (!is.null(ALT_COLLAPSE)) .check_grouping(ALT_COLLAPSE, unique(as.character(ref_letter)), "ALT_COLLAPSE")
if (!is.null(ALT_K)) {
  if (!.whole(ALT_K_K) || !ALT_K_K %in% .k_range) {
    stop("ALT_K_K must be one of the K sid-clusters drew: ", toString(.k_range), ".", call. = FALSE)
  }
  if (!is.list(ALT_K) || is.null(names(ALT_K)) || any(!nzchar(names(ALT_K))) || anyDuplicated(names(ALT_K))) {
    stop("ALT_K must be a list of groupings, each with its own name.", call. = FALSE)
  }
  for (.nm in names(ALT_K)) .check_grouping(ALT_K[[.nm]], .letters_k(ALT_K_K), paste0("ALT_K grouping '", .nm, "'"))
}
if (!.whole(SIZE_FREE_N)) stop("SIZE_FREE_N must be 0 or a whole number.", call. = FALSE)
size_free_k <- if (is.null(SIZE_FREE_K)) K else SIZE_FREE_K
if (SIZE_FREE_N > 0) {
  if (SIZE_FREE_N > REPEATS) stop("SIZE_FREE_N cannot exceed REPEATS: each size-adjusted refit needs its twin.", call. = FALSE)
  if (!.whole(size_free_k) || !size_free_k %in% .k_range) {
    stop("SIZE_FREE_K must be NULL or one of the K sid-clusters drew: ", toString(.k_range), ".", call. = FALSE)
  }
  if (!is.character(SIZE_VAR) || length(SIZE_VAR) != 1L) stop("SIZE_FREE_N > 0 needs SIZE_VAR, one column name.", call. = FALSE)
  SIZE_VAR <- tolower(SIZE_VAR)
  .size <- cohort[[SIZE_VAR]]
  if (!is.numeric(.size) || !all(is.finite(.size)) || any(.size <= 0)) {
    stop("SIZE_VAR must name a numeric cohort column, finite and positive for every patient: ", SIZE_VAR, call. = FALSE)
  }
  # A constant size leaves nothing to regress on, and its eta-squared would be 0/0.
  if (!(stats::var(log(.size)) > 0)) stop("SIZE_VAR does not vary across the patients: ", SIZE_VAR, call. = FALSE)
  if (!is.character(SIZE_FREE_VARS) || !length(SIZE_FREE_VARS)) {
    stop("SIZE_FREE_N > 0 needs SIZE_FREE_VARS, the clustering variables to adjust for size.", call. = FALSE)
  }
  SIZE_FREE_VARS <- tolower(SIZE_FREE_VARS)
  .bad <- setdiff(SIZE_FREE_VARS, sid$vars)
  if (length(.bad)) stop("SIZE_FREE_VARS names variable(s) sid-fit did not cluster on: ", toString(.bad), call. = FALSE)
  .bad <- SIZE_FREE_VARS[!vapply(SIZE_FREE_VARS, function(v) {
    is.numeric(x[[v]]) && all(x[[v]] >= 0, na.rm = TRUE) && sum(x[[v]] > 0, na.rm = TRUE) >= 3L
  }, logical(1))]
  if (length(.bad)) {
    stop("SIZE_FREE_VARS must be numeric, never negative, with at least three positive values: ", toString(.bad),
         call. = FALSE)
  }
}
if (!.whole(IMPUTE_N)) stop("IMPUTE_N must be 0 or a whole number.", call. = FALSE)
if (IMPUTE_N > 0) {
  if (2L * IMPUTE_N > REPEATS) {
    stop("IMPUTE_N can be at most REPEATS / 2: each draw needs its twin and a second refit for the seed-only ",
         "comparison.", call. = FALSE)
  }
  if (!anyNA(x)) stop("sid-fit imputed nothing, so there is nothing to redraw. Set IMPUTE_N <- 0.", call. = FALSE)
  if (!identical(.s$impute, "mice") && !identical(.s$impute, "forest")) {
    stop("IMPUTE_N redraws sid-fit's imputation, which must be \"mice\" or \"forest\"; sid.rds records ",
         if (is.null(.s$impute)) "none" else .s$impute, ".", call. = FALSE)
  }
  if (identical(.s$impute, "mice") && is.null(.s$mice_maxit)) {
    stop("sid.rds records no MICE_MAXIT, so its mice call cannot be repeated. Render sid-fit again.", call. = FALSE)
  }
  # .whole() alone accepts Inf, and an offset near the top of R's integers overflows to NA on the first seed.
  if (!.whole(IMPUTE_SEED_OFFSET) || !is.finite(IMPUTE_SEED_OFFSET)) {
    stop("IMPUTE_SEED_OFFSET must be a whole number, 0 or more.", call. = FALSE)
  }
  if (IMPUTE_SEED_OFFSET + IMPUTE_N * M > .Machine$integer.max) {
    stop("IMPUTE_SEED_OFFSET puts the new imputations' seeds past R's largest integer, ", .Machine$integer.max,
         ". Lower it.", call. = FALSE)
  }
  # Draw j's imputation m, as sid-fit seeds its imputation m SEED + m - 1.
  imp_seeds <- matrix(as.integer(IMPUTE_SEED_OFFSET) + seq_len(IMPUTE_N * M), IMPUTE_N, M, byrow = TRUE)
  .clash <- intersect(imp_seeds, .s$seed + seq_len(M) - 1L)
  if (length(.clash)) {
    stop("The new imputations' seeds include sid-fit's own imputation seed(s) ", toString(.clash),
         ". Move IMPUTE_SEED_OFFSET.", call. = FALSE)
  }
}
```

## The refits

Each refit grows sid-fit’s forests again with sid-fit’s settings and new
seeds, then clusters at every K that sid-clusters drew, by the method it
used. Only the cluster labels are cached, one file per refit, so an
interrupted run resumes where it stopped and raising `REPEATS` later
reuses the refits already made.

Code

``` r
if (!is.numeric(REPEATS) || length(REPEATS) != 1L || REPEATS < 2 || REPEATS != trunc(REPEATS)) {
  stop("REPEATS must be a whole number, 2 or more.", call. = FALSE)
}
# Refit r seeds its M forests base_r, ..., base_r + M - 1, as sid-fit seeds its forests SEED + m - 1,
# with the bases M apart so no two refits share a forest seed.
seeds <- as.integer(SEED_OFFSET) + (seq_len(REPEATS) - 1L) * M + 1L
.clash <- intersect(as.vector(outer(seeds, seq_len(M) - 1L, `+`)), .s$seed + seq_len(M) - 1L)
if (length(.clash)) {
  stop("The refit seeds include sid-fit's own forest seed(s) ", toString(.clash), ". Move SEED_OFFSET.", call. = FALSE)
}
# One quoted call, handed to both cache_would_fit() and cache_fit() so they key
# the same code. Its inputs are the variables of run_refits() below: the M
# completed datasets, sid-fit's settings, the K range and the refit's base seed.
# Each forest is grown as sid-fit grows forest m: R's generator set to its seed,
# and the same seed handed to the forest. With refit_seed = sid-fit's SEED this
# rebuilds sid-fit's distance exactly. sid-fit's SID_ARGS, the other sidClustering() arguments its forests were
# grown with, are spliced into every call, so a refit differs from the reported forest only by its seed. A sid.rds
# from before SID_ARGS records none; with none the calls, and so the refit cache keys, are as they were.
.sid_args <- if (is.null(.s$sid_args)) list() else .s$sid_args
.refit_code <- bquote({
  dists <- lapply(seq_along(refit_x), function(m) {
    s <- refit_seed + m - 1L
    set.seed(s)
    o <- sidClustering(refit_x[[m]], method = "sid", ntree = refit_ntree, reduce = refit_reduce, seed = -abs(s), ..(.sid_args))
    if (is.null(o$dist)) stop("sidClustering() failed on imputation ", m, " (it returned no distance).", call. = FALSE)
    o$dist
  })
  d <- stats::as.dist(Reduce(`+`, dists) / length(dists))
  # PAM on the SID distance itself, exactly as sid-clusters runs it.
  vapply(refit_k, function(k) cluster::pam(d, k, cluster.only = TRUE), integer(nrow(refit_x[[1L]])))
}, splice = TRUE)
# The same refit for a sid-clusters run with PAM_ON = "profile": each patient's row of distances is a point, and
# PAM runs on the Euclidean distance between rows, as pam(D, k) on the matrix does. Kept as a second call rather
# than a switch inside the first, because cache_fit() keys on the code's text and a change to the first would
# make every refit cached under it stale.
.refit_code_profile <- bquote({
  dists <- lapply(seq_along(refit_x), function(m) {
    s <- refit_seed + m - 1L
    set.seed(s)
    o <- sidClustering(refit_x[[m]], method = "sid", ntree = refit_ntree, reduce = refit_reduce, seed = -abs(s), ..(.sid_args))
    if (is.null(o$dist)) stop("sidClustering() failed on imputation ", m, " (it returned no distance).", call. = FALSE)
    o$dist
  })
  # The Euclidean distance between rows, which is what pam() computes from a matrix, computed once for every K.
  d <- stats::dist(Reduce(`+`, dists) / length(dists))
  vapply(refit_k, function(k) cluster::pam(d, k, cluster.only = TRUE), integer(nrow(refit_x[[1L]])))
}, splice = TRUE)
.refit_code_hclust <- bquote({
  dists <- lapply(seq_along(refit_x), function(m) {
    s <- refit_seed + m - 1L
    set.seed(s)
    o <- sidClustering(refit_x[[m]], method = "sid", ntree = refit_ntree, reduce = refit_reduce, seed = -abs(s), ..(.sid_args))
    if (is.null(o$dist)) stop("sidClustering() failed on imputation ", m, " (it returned no distance).", call. = FALSE)
    o$dist
  })
  # One complete-linkage tree of the SID distance, cut at each K, as sid-clusters runs it with
  # CLUSTER_METHOD = "hclust". A third call, for the reason the profile refit is a second.
  tree <- stats::hclust(stats::as.dist(Reduce(`+`, dists) / length(dists)), method = "complete")
  vapply(refit_k, function(k) unname(stats::cutree(tree, k = k)), integer(nrow(refit_x[[1L]])))
}, splice = TRUE)
.refit_pam <- if (cluster_method == "hclust") {
  .refit_code_hclust
} else if (pam_on == "profile") {
  .refit_code_profile
} else {
  .refit_code
}
# `x_for` is the M completed datasets every refit uses, or a function of the refit's index that returns them
# (a patient subsample draws its own rows).
run_refits <- function(x_for, tag, unit, use_seeds = seeds) {
  refit_ntree <- .s$ntree
  refit_reduce <- .s$sid_reduce
  refit_k <- .k_range
  # Profile and hclust refits are cached under names of their own, so switching PAM_ON or CLUSTER_METHOD in
  # sid-clusters and back reuses each.
  .variant <- if (cluster_method == "hclust") "hclust-" else if (pam_on == "profile") "profile-" else ""
  names <- sprintf("sid-stability-%s%s-%d", .variant, tag, use_seeds)
  x_at <- function(i) if (is.function(x_for)) x_for(i) else x_for
  todo <- vapply(seq_along(use_seeds), function(i) {
    refit_seed <- use_seeds[i]
    refit_x <- x_at(i)
    hvtiRutilities::cache_would_fit(names[i], .refit_pam, seed = refit_seed, dir = CACHE_DIR, refit = REFIT,
                                    packages = c("randomForestSRC", "cluster"))
  }, logical(1))
  if (any(todo)) {
    hvtiRtemplates::guard_long_fit(names[todo], dir = CACHE_DIR, refit = REFIT,
                                   why = sprintf("%d refits each grow %d %d-tree SID forest(s)", sum(todo), M, refit_ntree))
  }
  # Each refit that fits is reported to job_status() and the render log as done of total, with an estimate of
  # what is left. Refits read from the cache are not counted, so they do not make the estimate look fast.
  # Outside a render the reporter is NULL.
  tick <- .job$progress(unit)
  lab <- vector("list", length(use_seeds))
  for (i in seq_along(use_seeds)) {
    refit_seed <- use_seeds[i]
    refit_x <- x_at(i)
    m <- cache_fit(names[i], .refit_pam, seed = refit_seed, dir = CACHE_DIR, refit = REFIT,
                   packages = c("randomForestSRC", "cluster"))
    colnames(m) <- paste0("pm", refit_k)
    lab[[i]] <- m
    if (todo[i] && !is.null(tick)) tick(sum(todo[seq_len(i)]), sum(todo))
  }
  stats::setNames(lab, use_seeds)
}
refits <- run_refits(x_m, "all", "refit")
refits_drop <- if (!is.null(DROP_VARS)) {
  run_refits(lapply(x_m, function(d) d[setdiff(sid$vars, DROP_VARS)]), "drop", "refit without DROP_VARS")
}
.drop_note <- if (!is.null(DROP_VARS)) paste0(" and ", length(refits_drop), " without ", toString(DROP_VARS))
# Patient subsamples. Subsample b draws its patients from its own seed, then grows its forests from that seed as a
# refit does; its cache name carries the fraction, so changing BOOT_FRACTION starts a new set.
.boot_ok <- is.numeric(BOOT_REPEATS) && length(BOOT_REPEATS) == 1L && BOOT_REPEATS >= 0 &&
  BOOT_REPEATS == trunc(BOOT_REPEATS) && BOOT_REPEATS != 1
if (!.boot_ok) {
  stop("BOOT_REPEATS must be 0, or a whole number 2 or more.", call. = FALSE)
}
# A whole percentage, because the cache names carry it: 0.8 and 0.804 would share the name sub80 and the second
# would stop on the first's stale cache.
if (!is.numeric(BOOT_FRACTION) || length(BOOT_FRACTION) != 1L || !(BOOT_FRACTION >= 0.5 && BOOT_FRACTION < 1) ||
      abs(100 * BOOT_FRACTION - round(100 * BOOT_FRACTION)) > 1e-8) {
  stop("BOOT_FRACTION must be a whole percentage of the patients, from 0.5 to 0.99, such as 0.8.", call. = FALSE)
}
boot_seeds <- as.integer(SEED_OFFSET) + (seq_len(BOOT_REPEATS) - 1L) * M + 1L
if (length(intersect(as.vector(outer(boot_seeds, seq_len(M) - 1L, `+`)), .s$seed + seq_len(M) - 1L))) {
  stop("The subsample seeds include sid-fit's own forest seed(s). Move SEED_OFFSET.", call. = FALSE)
}
# The rows of subsample b, in their original order.
boot_rows <- lapply(boot_seeds, function(s) {
  set.seed(s)
  sort(sample.int(length(.ids), round(BOOT_FRACTION * length(.ids))))
})
names(boot_rows) <- boot_seeds
refits_boot <- if (BOOT_REPEATS > 0) {
  run_refits(function(i) lapply(x_m, function(d) d[boot_rows[[i]], , drop = FALSE]),
             sprintf("sub%02.0f", 100 * BOOT_FRACTION), "patient subsample", use_seeds = boot_seeds)
}
.boot_note <- if (BOOT_REPEATS > 0) {
  sprintf(", and %d subsamples of %.0f%% of the patients", BOOT_REPEATS, 100 * BOOT_FRACTION)
}
cat("Refits: ", length(refits), .drop_note, .boot_note, "\n", sep = "")
```

    Refits: 10

Code

``` r
# Groups in the order sid-clusters showed them (its ORDER_BY, or by letter); a group it gave no
# place, such as a reference's, follows by letter. A sid-clusters.rds from before group_order lists by letter.
stab_levels <- function(g) {
  u <- unique(stats::na.omit(as.character(g)))
  c(intersect(sid_cl$group_order, u), sort(setdiff(u, sid_cl$group_order)))
}
groups <- stab_levels(ref_group)
# Each refit measured against `group`, the reported groups by default, or the reference's. A refit's
# clusters take the `letter` they overlap most, then collapse as `letter` collapsed to `group`. Patients
# with no group (a reference that leaves some unassigned) are left out of the match and the measures.
# `k` is the K whose clusters are matched, K by default. `rows`, for patient subsamples, gives each draw's
# rows (named by seed): a draw is measured on the patients it holds, and the others are NA in `mapped`.
summarize_refits <- function(lab, letter = ref_letter, group = ref_group, k = K, rows = NULL) {
  keep <- !is.na(group)
  grps <- stab_levels(group[keep])
  to_group <- tapply(group[keep], letter[keep], unique)
  per <- lapply(names(lab), function(s) {
    r <- if (is.null(rows)) seq_along(group) else rows[[s]]
    u <- r[keep[r]]
    draw <- lab[[s]][, paste0("pm", k)]
    mapped <- rep(NA_character_, length(group))
    mapped[u] <- unname(to_group[stab_best_match(draw[keep[r]], letter[u])])
    by_group <- do.call(rbind, lapply(grps, function(g) {
      inn <- !is.na(mapped) & mapped == g
      # A subsample that drew none of the group's patients cannot measure it: NA, left out of its summary.
      # Every refit holds every patient, so this arises only in subsamples.
      held <- any(group[u] == g)
      data.frame(seed = as.integer(s), group = g, matched = if (held) any(inn) else NA, n = sum(inn),
                 jaccard = if (held) stab_jaccard(mapped[u], group[u], g) else NA_real_,
                 track = if (!is.null(TRACK) && any(inn)) mean(track[inn], na.rm = TRUE) else NA_real_)
    }))
    ari_k <- vapply(.k_range, function(kk) stab_ari(ref_pam[[as.character(kk)]][r], lab[[s]][, paste0("pm", kk)]),
                    numeric(1))
    list(by_group = by_group, mapped = mapped,
         by_refit = data.frame(seed = as.integer(s), ari_groups = stab_ari(group[u], mapped[u]),
                               t(stats::setNames(ari_k, paste0("ari_k", .k_range)))))
  })
  list(by_group = do.call(rbind, lapply(per, `[[`, "by_group")),
       by_refit = do.call(rbind, lapply(per, `[[`, "by_refit")),
       # Columns named by seed: tbl-lost picks the refits that lost a group by seed.
       mapped = `colnames<-`(do.call(cbind, lapply(per, `[[`, "mapped")), names(lab)))
}
stab <- summarize_refits(refits)
stab_drop <- if (!is.null(refits_drop)) summarize_refits(refits_drop)
stab_ref <- if (!is.null(ref_pub_letter)) summarize_refits(refits, ref_pub_letter, ref_pub_group)
stab_boot <- if (!is.null(refits_boot)) summarize_refits(refits_boot, rows = boot_rows)
# The clusters at K before COLLAPSE, each measured on its own: the same refits, matched to the letters.
collapsed <- !identical(as.character(ref_letter), as.character(ref_group))
clusters <- {
  u <- sort(unique(stats::na.omit(as.character(ref_letter))))
  o <- sid_cl$orders[[paste0("pm", K)]]
  c(intersect(o, u), setdiff(u, o))
}
stab_cl <- if (collapsed) summarize_refits(refits, ref_letter, ref_letter)
stab_boot_cl <- if (collapsed && !is.null(refits_boot)) summarize_refits(refits_boot, ref_letter, ref_letter, rows = boot_rows)
# Each patient's letter at every K, from sid-clusters' map of PAM numbers to letters.
letters_at <- lapply(stats::setNames(.k_range, .k_range), function(k) {
  unname(sid_cl$letters[[paste0("pm", k)]][as.character(ref_pam[[as.character(k)]])])
})
```

## Agreement with the reported groups

Code

``` r
.a <- stab$by_refit$ari_groups
# The subsamples' ARI with the reported groups, NA when none were drawn.
.b_ari <- function(f) if (is.null(stab_boot)) NA_real_ else match.fun(f)(stab_boot$by_refit$ari_groups)
# The ARI summary an ar analysis report quotes, and the paragraph it pastes into
# its Methods slot. Reword it here when the method changes, not in each study.
# The file name must not start with "sid-stability-": that prefix marks the refit
# caches in the same folder.
hvtiRtemplates:::.save_exhibit(list(refits = REPEATS, ari_median = stats::median(.a), ari_min = min(.a),
                                    ari_max = max(.a), boot_draws = BOOT_REPEATS, boot_fraction = BOOT_FRACTION,
                                    boot_ari_median = .b_ari("median"), boot_ari_min = .b_ari("min"),
                                    boot_ari_max = .b_ari("max")),
                               "value", set_path("estimates", "ar-sid-stability.rds"))
# With patient subsamples the paragraph says so: the report quotes their results, so its Methods must name them.
.boot_methods <- if (BOOT_REPEATS > 0) {
  sprintf(paste(" Stability to the patients was assessed by growing the forests again on %d random subsamples of %.0f%%",
                "of the patients, drawn without replacement, and measuring each group on the patients each subsample held."),
          BOOT_REPEATS, 100 * BOOT_FRACTION)
} else {
  ""
}
# The size-adjusted refits and new imputations are named too, when they ran, for the same reason.
.extra_methods <- paste0(
  if (SIZE_FREE_N > 0) {
    sprintf(paste(" Sensitivity to adjustment for body size was assessed by growing %d refits again with %d inputs",
                  "replaced by their residuals from a linear regression of their logarithm on the logarithm of %s, each",
                  "compared with the refit from the same seed."), SIZE_FREE_N, length(SIZE_FREE_VARS), SIZE_VAR)
  },
  if (IMPUTE_N > 0) {
    sprintf(paste(" Stability to the imputation was assessed by growing %d refits on new imputations, made as the",
                  "original ones were but from new seeds, each compared with the refit from the same seed."), IMPUTE_N)
  }
)
hvtiRtemplates:::.methods_text(paste0(sprintf(
  paste("Stability was assessed by growing the clustering forests again %d times with new seeds, holding the data,",
        "imputations and settings fixed, and clustering each refit the same way. Each refit's clusters took the",
        "letter of the reported cluster they overlapped most; its groups were compared with the reported groups",
        "by the adjusted Rand index and, group by group, by the Jaccard index."),
  REPEATS
), .boot_methods, .extra_methods))
cat("Adjusted Rand index between each refit's groups and the reported groups, median (range) over ",
    REPEATS, " refits: **", stab_q(.a), "**.\n\n", sep = "")
```

Adjusted Rand index between each refit’s groups and the reported groups,
median (range) over 10 refits: **1.00 (0.98 to 1.00)**.

Code

``` r
.gap <- if (length(.a) > 2) max(diff(sort(.a))) else 0
if (.gap >= 0.15) {
  .cut <- sort(.a)[which.max(diff(sort(.a)))]
  cat("The values fall in two sets with nothing between: ", sum(.a <= .cut), " refits at ",
      sprintf("%.2f to %.2f", min(.a), .cut), " and ", sum(.a > .cut), " at ",
      sprintf("%.2f to %.2f", min(.a[.a > .cut]), max(.a)),
      ". The label-free ARIs below say whether the low set clusters differently or is relabeled.\n", sep = "")
}
```

Code

``` r
# `group` and `with` name what the refits were measured against: the reported groups, or the reference's.
tbl_stability <- function(st, group = ref_group, with = "reported") {
  do.call(rbind, lapply(stab_levels(group), function(g) {
    s <- st$by_group[st$by_group$group == g, ]
    at <- which(group == g)
    out <- data.frame(Group = g, Patients = length(at),
                      Jaccard = stab_q(s$jaccard),
                      `Refits with a matching group` = sprintf("%d of %d", sum(s$matched), nrow(s)),
                      check.names = FALSE)
    names(out)[3L] <- paste0("Jaccard with ", with, ", median (range)")
    if (!is.null(TRACK)) {
      u <- s$track[s$matched]
      out[[paste0(.track_label, ", ", with)]] <- stab_pct(mean(track[at], na.rm = TRUE))
      out[[paste0(.track_label, " across refits, range")]] <- if (length(u)) {
        sprintf("%s to %s", stab_pct(min(u)), stab_pct(max(u)))
      } else {
        "-"
      }
    }
    out
  }))
}
knitr::kable(tbl_stability(stab), align = "l")
# The same per-group summary, unformatted, for an ar analysis report.
hvtiRtemplates:::.save_exhibit(do.call(rbind, lapply(groups, function(g) {
  s <- stab$by_group[stab$by_group$group == g, ]
  data.frame(group = g, patients = sum(ref_group == g, na.rm = TRUE), jaccard_median = stats::median(s$jaccard),
             jaccard_min = min(s$jaccard), jaccard_max = max(s$jaccard), refits_matched = sum(s$matched),
             refits = nrow(s))
})), "table", set_path("documents", "sid-stability-groups.rds"))
```

| Group | Patients | Jaccard with reported, median (range) | Refits with a matching group |
|:---|:---|:---|:---|
| A | 400 | 1.00 (0.99 to 1.00) | 10 of 10 |
| B | 246 | 1.00 (0.99 to 1.00) | 10 of 10 |
| C | 154 | 0.99 (0.99 to 1.00) | 10 of 10 |

Table 1: Each reported group across the refits

A refit with no cluster matched to a group counts as Jaccard 0 for that
group, so the median includes the refits that lost it.

Code

``` r
.pd <- stab$by_group
.pd$group <- factor(.pd$group, groups)
.med <- data.frame(group = factor(groups, groups),
                   m = vapply(groups, function(g) stats::median(.pd$jaccard[.pd$group == g]), numeric(1)))
.p1 <- ggplot2::ggplot(.pd, ggplot2::aes(group, jaccard)) +
  ggplot2::geom_point(ggplot2::aes(shape = matched), position = ggplot2::position_jitter(width = 0.15, height = 0, seed = 1)) +
  ggplot2::geom_crossbar(data = .med, ggplot2::aes(group, m, ymin = m, ymax = m), width = 0.5) +
  ggplot2::scale_shape_manual(values = c(`TRUE` = 16, `FALSE` = 1), guide = "none") +
  ggplot2::labs(x = NULL, y = "Jaccard with reported group") +
  hvtiPlotR::theme_hv_manuscript(base_size = 12)
.plt_agree <- if (!is.null(TRACK)) {
  .pt <- .pd[.pd$matched, ]
  .ref_t <- data.frame(group = factor(groups, groups),
                       track = vapply(groups, function(g) mean(track[ref_group == g], na.rm = TRUE), numeric(1)))
  .p2 <- ggplot2::ggplot(.pt, ggplot2::aes(group, track)) +
    ggplot2::geom_point(position = ggplot2::position_jitter(width = 0.15, height = 0, seed = 1)) +
    ggplot2::geom_point(data = .ref_t, shape = 23, size = 3, fill = "white") +
    ggplot2::scale_y_continuous(labels = function(v) paste0(100 * v, "%")) +
    ggplot2::labs(x = NULL, y = paste0(.track_label, ", share")) +
    hvtiPlotR::theme_hv_manuscript(base_size = 12)
  patchwork::wrap_plots(.p1, .p2, nrow = 1)
} else {
  .p1
}
save_figure(.plt_agree, "sid-stability-agreement", width = 6.5, height = 3.5)
hvtiRtemplates:::.record_exhibit(set_path("graphs", "sid-stability-agreement.png"), "figure")
print(.plt_agree)
```

![](assets/1fc57d4857d72b329990b2b956dc2334.png)

Figure 1: Overlap of each refit’s group with the reported one (left) and
the TRACK share, if set (right); open circles: no match

## Agreement with the reference

## Label-free agreement

The adjusted Rand index of each refit’s raw cluster labels with
sid-clusters’ at every K, with no matching of labels. If a low-agreement
refit is low here too, it clustered the patients differently; if it is
high here, the matching relabeled a small change.

Code

``` r
.lf <- vapply(paste0("ari_k", .k_range), function(v) stab_q(stab$by_refit[[v]]), character(1))
knitr::kable(data.frame(K = .k_range, ARI = .lf), row.names = FALSE)
```

|   K | ARI                 |
|----:|:--------------------|
|   2 | 0.99 (0.98 to 1.00) |
|   3 | 1.00 (0.98 to 1.00) |
|   4 | 0.96 (0.91 to 0.98) |
|   5 | 0.93 (0.89 to 0.95) |
|   6 | 0.73 (0.70 to 0.90) |

Table 2: Adjusted Rand index of the raw cluster labels at each K, median
(range) over refits

## When a group is not found

For each group with no matching refit cluster in some refits, where its
patients were placed in those refits.

Code

``` r
.lost <- lapply(groups, function(g) {
  s <- stab$by_group$seed[stab$by_group$group == g & !stab$by_group$matched]
  if (!length(s)) return(NULL)
  dest <- stab$mapped[ref_group == g, as.character(s), drop = FALSE]
  shares <- table(factor(dest, groups)) / length(dest)
  data.frame(group = g, refits = length(s), t(stab_pct(as.numeric(shares))), check.names = FALSE) |>
    stats::setNames(c("Group", "Refits without it", paste("to", groups)))
})
.lost <- do.call(rbind, .lost)
if (is.null(.lost)) cat("Every group was matched in every refit.\n") else knitr::kable(.lost, row.names = FALSE)
```

    Every group was matched in every refit.

Table 3: Where a group’s patients go in the refits that do not find it
(share of patient-refits)

## Co-association

The share of refits in which each pair of patients is in one cluster at
K. It needs no labels, so it shows the structure without any matching
rule. A dark block on the diagonal is a group the refits keep together;
shading off the diagonal shows which groups exchange patients. PAC, the
proportion of ambiguous clustering, printed below, is the share of pairs
whose co-association falls strictly between the two `PAC_BAND` cutoffs;
with the default band, 10% and 90%, it is low when most pairs are almost
always together or almost always apart.

Code

``` r
co <- stab_coassoc(do.call(cbind, lapply(refits, function(m) m[, paste0("pm", K)])))
dimnames(co) <- list(.ids, .ids)
pac <- stab_pac(co, PAC_BAND)
.stays <- rowMeans(stab$mapped == ref_group)
.ord <- order(factor(ref_group, groups), ref_letter, -.stays)
.between <- outer(groups, groups, Vectorize(function(a, b) {
  m <- co[ref_group == a, ref_group == b, drop = FALSE]
  if (a == b) mean(m[upper.tri(m)]) else mean(m)
}))
dimnames(.between) <- list(groups, groups)
cat("PAC (pairs together in more than ", 100 * PAC_BAND[1], "% and fewer than ", 100 * PAC_BAND[2],
    "% of refits): ", sprintf("%.2f", pac), "\n", sep = "")
```

    PAC (pairs together in more than 10% and fewer than 90% of refits): 0.01

Code

``` r
knitr::kable(round(.between, 2))
```

|     |    A |   B |    C |
|:----|-----:|----:|-----:|
| A   | 1.00 |   0 | 0.01 |
| B   | 0.00 |   1 | 0.00 |
| C   | 0.01 |   0 | 0.99 |

Table 4: Mean co-association within (diagonal) and between reported
groups

Code

``` r
.cd <- data.frame(i = rep(seq_along(.ord), each = length(.ord)), j = rep(seq_along(.ord), length(.ord)),
                  v = as.vector(co[.ord, .ord]))
.edges <- cumsum(table(factor(ref_group, groups)))
.plt_co <- ggplot2::ggplot(.cd, ggplot2::aes(i, j, fill = v)) +
  ggplot2::geom_raster() +
  ggplot2::scale_fill_gradient(low = "white", high = "#08306b", limits = c(0, 1), name = "Together") +
  ggplot2::geom_vline(xintercept = .edges + 0.5, linewidth = 0.3) +
  ggplot2::geom_hline(yintercept = .edges + 0.5, linewidth = 0.3) +
  ggplot2::scale_y_reverse() +
  ggplot2::coord_fixed() +
  ggplot2::labs(x = NULL, y = NULL) +
  hvtiPlotR::theme_hv_manuscript(base_size = 12) +
  ggplot2::theme(axis.text = ggplot2::element_blank(), axis.ticks = ggplot2::element_blank())
save_figure(.plt_co, "sid-stability-coassociation", width = 6.5, height = 5.5)
print(.plt_co)
```

![](assets/5555238fc3fdd04dc36e853d312843ed.png)

Figure 2: Share of refits that put each pair of patients together
(white, never; dark, always), ordered by reported group

## The clusters before COLLAPSE

When sid-clusters combined clusters with `COLLAPSE`, the tables above
measure the groups it made. Here the same refits are measured against
the clusters at K, so each combined cluster has its own overlap, and the
co-association between clusters shows which of them the refits keep
apart. No refit is grown again. Shown only when sid-clusters set
`COLLAPSE`.

Code

``` r
# Each level's overlap across a set of refits, unformatted: the exhibit an ar report reads. `refits` counts the
# draws that could assess the level: a subsample that drew none of its patients is left out, not counted as 0.
stab_jac_tab <- function(st, levels, ref, k = K) {
  do.call(rbind, lapply(levels, function(g) {
    s <- st$by_group[st$by_group$group == g & !is.na(st$by_group$jaccard), ]
    j <- if (nrow(s)) s$jaccard else NA_real_
    data.frame(k = k, level = g, patients = sum(ref == g, na.rm = TRUE), jaccard_median = stats::median(j),
               jaccard_min = min(j), jaccard_max = max(j), refits_matched = sum(s$matched), refits = nrow(s))
  }))
}
# The same, formatted for the page.
stab_jac_show <- function(tab, what = "Cluster") {
  out <- data.frame(tab$level, tab$patients,
                    sprintf("%.2f (%.2f to %.2f)", tab$jaccard_median, tab$jaccard_min, tab$jaccard_max),
                    sprintf("%d of %d", tab$refits_matched, tab$refits))
  stats::setNames(out, c(what, "Patients", "Jaccard, median (range)", "Found in, of the draws that hold it"))
}
```

## Across K

Each cluster’s median overlap with its refits at every K that
sid-clusters drew, by the letters it carried across K. A lineage that
holds at small K and fades as K grows is a cluster the data support only
coarsely; the Sankey and lineage table in sid-clusters show where its
patients go.

Code

``` r
stab_by_k <- function(lab, rows = NULL) {
  do.call(rbind, lapply(.k_range, function(k) {
    at <- letters_at[[as.character(k)]]
    st <- summarize_refits(lab, at, at, k = k, rows = rows)
    stab_jac_tab(st, sort(unique(at)), at, k = k)
  }))
}
.by_k <- stab_by_k(refits)
.by_k$sample <- "seeds"
if (!is.null(refits_boot)) {
  .by_k_boot <- stab_by_k(refits_boot, boot_rows)
  .by_k_boot$sample <- "patients"
  .by_k <- rbind(.by_k, .by_k_boot)
}
hvtiRtemplates:::.save_exhibit(.by_k, "table", set_path("documents", "sid-stability-by-k.rds"))
.wide_k <- function(tab) {
  w <- stats::reshape(data.frame(level = tab$level, k = tab$k, j = sprintf("%.2f", tab$jaccard_median)),
                      idvar = "level", timevar = "k", direction = "wide")
  names(w) <- c("Cluster", paste0("K = ", unique(tab$k)))
  w[is.na(w)] <- ""
  o <- sid_cl$orders[[paste0("pm", max(.k_range))]]
  w[order(match(w$Cluster, o), w$Cluster), , drop = FALSE]
}
knitr::kable(.wide_k(.by_k[.by_k$sample == "seeds", ]), row.names = FALSE, align = "l")
```

| Cluster | K = 2 | K = 3 | K = 4 | K = 5 | K = 6 |
|:--------|:------|:------|:------|:------|:------|
| A       | 1.00  | 1.00  | 0.96  | 0.96  | 0.38  |
| B       | 0.99  | 1.00  | 0.99  | 0.92  | 0.91  |
| C       |       | 0.99  | 0.99  | 0.99  | 0.99  |
| D       |       |       | 0.93  | 0.94  | 0.81  |
| E       |       |       |       | 0.90  | 0.90  |
| F       |       |       |       |       | 0.52  |

Table 5: Median Jaccard of each cluster with the refits, at each K
(blank where the cluster does not exist)

## Patient subsamples

The refits above change only the forest’s seed. Here each draw grows the
forests on `BOOT_FRACTION` of the patients, drawn without replacement,
and clusters them as sid-clusters does. A cluster is measured on the
patients the draw holds (the subset logic of Hennig’s clusterboot), so a
cluster that holds here comes back from other patients, not only from
other seeds. Shown when `BOOT_REPEATS` is above 0.

## An alternative grouping

When the co-association suggests the clusters at K could be grouped
another way than the reported groups, `ALT_COLLAPSE` names that grouping
and the same refits and patient subsamples are measured against it,
beside the reported groups. A refit’s clusters are matched to the
letters first and then grouped, as for the reported groups, so the two
are measured the same way. No refit is grown again. Shown when
`ALT_COLLAPSE` is set.

## Without the dropped variables

## Groupings at another K

Groupings of the clusters at `ALT_K_K`, set by `ALT_K`, measured on the
same refits and patient subsamples as the alternative grouping at K. A
refit’s clusters at `ALT_K_K` are matched to the letters first and then
grouped, so a grouping holds when its clusters trade patients with each
other and not with the rest. No refit is grown again. Shown when `ALT_K`
is set.

## Size-adjusted refits

When some inputs are indexed to body size, a group of small or large
patients may come from the indexing rather than the anatomy. Here the
first `SIZE_FREE_N` refit seeds are grown again with every input in
`SIZE_FREE_VARS` replaced by its residual from a linear fit of log(x) on
log(`SIZE_VAR`), pooled over all patients with no group information.
Each such refit is compared with its twin, the refit from the same seed
on the inputs as they are. Clusters at `SIZE_FREE_K` are matched to
their letters as before.

The adjustment removes only a straight-line association on the log scale
from the inputs named. Zeros keep their place below the positive values,
a curved association stays, and the other clustering variables are
untouched, so body size can still reach the forest. Read the result as
sensitivity to this adjustment: a cluster that comes back about as well
adjusted as in its twins does not depend on it, and one that is lost
depends on it, through body size or through whatever else the adjustment
changed. The eta-squared is the share of the variance in `SIZE_VAR` that
the clusters explain. Shown when `SIZE_FREE_N` is above 0.

## Repeated imputation

Every refit above uses sid-fit’s imputations, so none of them measures
what the imputed values decide. Here `IMPUTE_N` new sets of imputations
are drawn with sid-fit’s own imputation call, M per draw as sid-fit
makes them, changing only the seed, and draw j is grown with the j-th
refit seed. Each is compared with its twin, the refit from the same seed
on sid-fit’s imputations: the pair differs only in the imputed values.
The adjusted Rand index between twins measures the imputation alone;
between two refits on sid-fit’s imputations, the seed alone. If the
clusters come back about as well on new imputations as in their twins,
the imputation did not make them. Shown when `IMPUTE_N` is above 0.

## Save

Code

``` r
# Patients are named by ID digest, as in sid.rds, never by ID.
.cohort <- list(n = as.integer(length(.ids)))
sid_stability_handoff <- hvtiRtemplates:::.attach_handoff_lineage(
  list(id_key = sid$id_key, k = K, seeds = seeds, by_refit = stab$by_refit, by_group = stab$by_group,
       coassoc = co, pac = pac, stays = stats::setNames(.stays, .ids),
       drop = if (!is.null(DROP_VARS)) list(vars = DROP_VARS, by_refit = stab_drop$by_refit,
                                            by_group = stab_drop$by_group),
       clusters = if (collapsed) list(by_group = stab_cl$by_group),
       subsamples = if (!is.null(refits_boot)) list(fraction = BOOT_FRACTION, rows = boot_rows,
                                                    by_refit = stab_boot$by_refit, by_group = stab_boot$by_group,
                                                    clusters = if (collapsed) stab_boot_cl$by_group),
       by_k = .by_k,
       reference = if (!is.null(stab_ref)) list(dataset = sid_cl$reference$dataset, assigned = ref_assigned,
                                                by_refit = stab_ref$by_refit, by_group = stab_ref$by_group),
       alt_groups = if (!is.null(ALT_COLLAPSE)) list(groups = ALT_COLLAPSE, by_refit = stab_alt$by_refit,
                                                     by_group = stab_alt$by_group, subsamples = stab_alt_boot$by_group),
       alt_groups_k = if (!is.null(ALT_K)) list(k = ALT_K_K, groupings = ALT_K, table = .alt_k),
       size_free = if (SIZE_FREE_N > 0) list(size_var = SIZE_VAR, vars = SIZE_FREE_VARS, k = size_free_k, seeds = sf_seeds,
                                             table = .sf_out, eta2 = list(reported = .e_ref, twins = .e_tw, size_free = .e_sf)),
       impute = if (IMPUTE_N > 0) list(method = .s$impute, seeds = imp_seeds, refit_seeds = tw_seeds, moved = .moved,
                                       logged = .logged, ari_imputation = .ari_imp, ari_seed = .ari_seed, table = .imp_out),
       settings = list(repeats = REPEATS, seed_offset = SEED_OFFSET, boot_repeats = BOOT_REPEATS, track = TRACK, pac_band = PAC_BAND,
                       pam_on = pam_on, cluster_method = cluster_method, alt_collapse = ALT_COLLAPSE, alt_k = ALT_K,
                       alt_k_k = ALT_K_K, size_free_n = SIZE_FREE_N, size_var = SIZE_VAR, size_free_vars = SIZE_FREE_VARS,
                       size_free_k = SIZE_FREE_K, impute_n = IMPUTE_N, impute_seed_offset = IMPUTE_SEED_OFFSET)),
  data = .provenance_data,
  artifacts = .provenance_artifacts,
  cohort = .cohort
)
saveRDS(sid_stability_handoff, set_path("estimates", "sid-stability.rds"))
```

## About this run

| Group | Item | Value |
|:---|:---|:---|
| Run | Started | 2026-12-19 11:24:15 EST |
|  | Ended | 2026-12-19 11:24:53 EST |
|  | Duration | 38 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Job | File | sid.stability.echo.sid.qmd |
|  | Template | sid.stability |
|  | Subject | echo |
|  | Type | sid |
|  | hvtiRtemplates | 1.7.8 |
| Dataset `built` | Version file | built_20261219.parquet |
|  | Version date | 2026-12-19 |
|  | Source file | built.rds |
|  | Rows kept | 800 rows on 800 patients |
|  | WHERE | none |
|  | sha256 | d99147a5c095 |
|  | Manifest | current |
| Upstream | Handoff | `echo-sid/sid.rds` (SID fit), rendered 2026-12-19 11:23:55 -0500, data built_20261219.parquet |
|  | Handoff | `echo-sid/sid-clusters.rds` (SID clusters), rendered 2026-12-19 11:24:05 -0500, data built_20261219.parquet |
| Reproducibility | renv | not active |
|  | Packages | cluster 2.1.8.3, randomForestSRC 3.10.0, hvtiPlotR 2.8.29, hvtiRutilities 1.5.33 |
