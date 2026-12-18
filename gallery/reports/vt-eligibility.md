# Virtual twins: eligibility

# Virtual twins: eligibility

Published

2026-12-18 15:24

Gallery job on the synthetic cohort: which patients mitral repair and
replacement can each speak for.

A `vt-eligibility` job is step 2 of a virtual-twins analysis, after an
optional `vp-fit` screen and before the outcome models. It judges, for
each patient, whether the other arm holds patients like them. A model
fitted on one arm and used to predict a patient who received the other
is an extrapolation, and where no comparable patients exist the
prediction says nothing.

The judgment is saved as an eligibility set that any outcome model
reads: `vt-survival_fit`’s survival forests by `ELIG_SET`, or a
collaborator’s own model through the optional ID file. It reads no
outcome, so it can be settled before any outcome is analyzed, and
judging on clinically chosen `ELIGIBILITY_VARS` rather than a screen’s
predictors keeps it apart from the outcome altogether.

This template is **in flight**: it was split out of `vt-survival_fit`,
where it ran in two studies, and becomes shipped with `vt-survival_fit`.

Code

``` r
SUBJECT <- "eligible"
TYPE    <- "vt"
.in <- knitr::current_input(dir = TRUE)
suppressPackageStartupMessages({
  library(randomForestSRC)
  library(cluster)
  library(hvtiRpropensity)
  library(hvtiPlotR)
  library(hvtiRutilities)
})
# One thread, so a fit reproduces from machine to machine. Left unset,
# randomForestSRC runs on every core its OpenMP build can see, and the propensity
# forest and the imputation beside it changed with the thread count with every seed held fixed.
options(rf.cores = 1L, mc.cores = 1L)
# The floors hvtiRtemplates declares for these packages; hvtiPlotR has
# its own check, below. Below them a call here can fail or change meaning, and
# the message would arrive mid-render rather than here.
for (.floor in list(c("randomForestSRC", "3.7.0"), c("hvtiRpropensity", "0.2.8"))) {
  if (utils::packageVersion(.floor[1]) < .floor[2]) {
    stop("This job needs ", .floor[1], " >= ", .floor[2], "; ", utils::packageVersion(.floor[1]),
         " is installed.\nUpdate it, then re-render.", call. = FALSE)
  }
}
# 2.8.20 for hv_group_palette(), which colors the arms in the figures.
if (utils::packageVersion("hvtiPlotR") < "2.8.29") {
  stop("This job needs hvtiPlotR >= 2.8.29 (the package floor) for hv_group_palette(); ",
       utils::packageVersion("hvtiPlotR"),
       " is installed.\nUpdate it, then re-render.", call. = FALSE)
}
# The study root is the nearest directory above this file holding _study.yml,
# so the job renders the same from the Render button, quarto render, or
# render_job(), at any depth, with no path in this document to edit.
# Without the guard in .job_setup(), an unedited job renders green over a
# meaningless analysis. Here that is a judgment of the template's placeholder
# arms, whose tables look exactly like a result.
# To render a job you have not finished, leave a chunk out with the chunk
# option skip, giving the reason in quotes, or call hvtiRtemplates::stop_here()
# in a chunk to leave out everything below it. A draft lists each one in a
# callout; a final render refuses them, as it refuses an unresolved marker.
# ?stop_here has more.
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

# The draft banners, if any, and the box under the title, after all the code above.
.job$notice
```

**final** · data `built` `built_20261218.parquet`, dated 2026-12-18 ·
rendered by gallery on gallery · hvtiRtemplates 1.7.7

## Study choices

Edit these values for this study before rendering.

Code

``` r
# Demo: the dataset this job reads, by the name _study.yml registers it under.
# "study" is the study's built dataset, whatever its file is called. A file name
# with its extension, such as "match_set.rds", reads an unregistered file from
# the study's datasets folder, and marks the report a draft.
DATASET <- "built"

# Demo: a named subset of the study dataset, such as the CABG patients alone,
# saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole.
# Only the study dataset has analysis sets, so any other DATASET needs NULL
# here. WHERE then filters the set's rows further. A subset that several jobs
# share belongs in an analysis set, so each reads the same patients; WHERE
# suits a subset only this job uses, or a first look.
ANALYSIS_SET <- NULL

# Demo: rows to keep, dplyr::filter() style, or NULL to keep every row:
#   WHERE <- quote(age >= 18)
#   WHERE <- rlang::exprs(age >= 18, hx_chf == 1)
# WHERE applies to the whole job, every table and figure. To report a subgroup
# beside the whole cohort, add a second job named for it, such as subject
# "cabg", and give that job the WHERE.
WHERE <- NULL

# Demo: the identifier of the unit this job counts, one column. Usually the patient, "ccfid".
# Where a patient enters the study once per operation, name the study's "ccfidu" (the ccfid and
# operation date together), so each operation is its own unit. If the data has no "ccfid" column,
# the job uses MRN, then eMRN; name another column, such as "randid", if the study uses one.
ID <- "patient_id"

# Demo: what makes a row unique. NULL takes the key registered for DATASET, or ID
# when none is; this job judges one row per ID, so a repeated ID stops it.
KEY <- NULL

# Optional, and needs no edit: NULL reads the cohort alone. To join one
# registered ancillary dataset (labs, echoes), name it in JOIN. The cohort
# above decides the patients, one row each; the joined records of other
# patients are dropped and counted in the data table.
#   JOIN_VARS: the cohort columns each joined row carries; NULL carries all.
#   REDUCE: NULL keeps a row per joined record; list(rule = "first", by = "date")
#     keeps one row per patient. This job judges one row per
#     patient, so a long JOIN without REDUCE stops here.
#   JOIN_KEY: overrides the joined dataset's registered key.
JOIN <- NULL
JOIN_VARS <- NULL
REDUCE <- NULL
JOIN_KEY <- NULL
ARM <- "mv_procedure"
# Demo: the two arms, in the order the outcome jobs take the difference: vt-survival_fit's
# positive diff favors ARMS[1], and the propensity score is the chance of ARMS[1].
ARMS <- c("repair", "replace")
# Demo: rows that received neither arm are judged against both, and must pass both.
# NULL treats a missing ARM as no arm; a vector of levels names them.
NO_ARM <- NULL
# Demo: the variables eligibility is judged on. Eligibility asks whether an arm
# holds patients like this one in what the treatment acts on, which need not be
# what predicts the outcome: a repair chosen by anatomy can be judged on the
# anatomy alone, while the outcome models still adjust for everything else. A
# clinically chosen set keeps the judgment apart from the outcome, which is the
# better practice. NULL judges on the selected set of the vp-fit screen in VP_SET.
# A sid set keeps the variables it was clustered on.
ELIGIBILITY_VARS <- c("age", "female", "bmi", "hx_chf", "hx_dm", "nyha_pr", "lvef", "creat_pr", "lvedd", "lvesd", "la_diam", "rvsp", "e_e")
# Demo: a vp-fit set ("<subject>-<type>") whose selected set is judged on, used
# only when ELIGIBILITY_VARS is NULL. The screen must not have seen the arm: that
# is what makes it treatment-blind, and this job checks it.
VP_SET <- NULL
# Demo: anything measured after the treatment decision. A screen does not know
# when a variable was measured, and a later procedure flag tells the arms apart
# because it is part of the path from one of them.
EXCLUDE <- character()
# Demo: eligibility methods, one or more of "gower", "sid", "isolation",
# "impute.ood" and "outpro". "sid" reads the SID distance of the sid set named in
# SID_SET. "isolation" grows an isolation forest (the isotree package) on each
# arm: Gower asks whether the arm holds a patient like this one, the forest
# whether the arm rarely produces this combination of values. They catch
# different kinds of unusual. "impute.ood" (randomForestSRC) asks whether the
# arm's other values predict each of this patient's values, so it catches a
# combination the arm does not hold together. "outpro" (varPro) is the mean
# distance to the patient's nearest patients in the arm, on standardized
# variables; it needs every eligibility variable observed.
ELIGIBILITY <- c("gower", "sid")
# Demo: "any" flags a patient any method flags, so with two methods a patient is
# eligible only when both keep them; "all" flags only when every method does. To
# decide by one method alone, name only that one in ELIGIBILITY.
COMBINE <- "any"
# Demo: the Gower line. "max" is the arm's own largest nearest-neighbor gap, the
# rule with no tuning. A number in (0, 1) is that quantile of the gaps instead
# (stats::quantile()), which flags more patients: one isolated patient in an arm
# sets its largest gap, and a quantile keeps that one gap from deciding the line.
# A SID distance keeps the largest gap.
GOWER_REFERENCE <- "max"
SID_SET <- "echo-sid"
# Demo: the isolation-forest cutoff, a quantile of the arm's own cross-fitted
# scores. A patient the arm's forest isolates more readily than this share of
# the arm's own patients is flagged. There is no "largest" as with Gower: the
# arm's single most unusual score is mostly noise from the random cuts. The 95th
# and 99.5th percentiles are reported beside it.
ISOLATION_CUTOFF <- 0.99
# Demo: the impute.ood and outpro cutoffs, each a quantile of the arm's own
# scores, as ISOLATION_CUTOFF is; impute.ood's are cross-fitted. A patient scoring
# above the line is flagged. The 95th and 99.5th percentiles are reported beside each.
IMPUTE_OOD_CUTOFF <- 0.99
OUTPRO_CUTOFF <- 0.99
# Demo: when one arm's ages were capped for de-identification (HIPAA caps at
# 90), the age column and the cap, as one named number: c(age = 90). Both arms
# are capped, so an uncapped 95 does not look out of range against an arm that
# can only say 90. NULL leaves ages as read.
AGE_CAP <- NULL
# Demo: graded predictors coded as numbers (a 0 to 3 degree, say). The Gower
# distance ranks them, so 0 against 3 is farther than 0 against 1; unnamed, every
# mismatched grade counts the same. Names the eligibility variables do not include are ignored.
ORDINAL <- character()
# Demo: for stacked multiple imputations, the column numbering them. This
# release uses one completed dataset, IMPUTATION_USE; pooling is not done.
IMPUTATION <- NULL
IMPUTATION_USE <- 1
# Demo: trees in the propensity forest the comparison uses. 1000 is what vt-survival_fit's
# NTREE gave it before eligibility moved here, so an upgraded job keeps its flags.
PS_NTREE <- 1000
# Demo: covariates drawn by arm, one density each (bars for a factor), so a reader
# sees where the arms differ in what matters clinically. NULL draws none.
KEY_VARS <- c("age", "lvef", "nyha_pr")
# Demo: TRUE also writes eligibility-ids.csv beside the set: each judged patient's
# study ID, arm and verdicts, for a collaborator's own outcome model. It holds real
# IDs, so it is off unless asked for, and refused when ID is an MRN.
EXPORT_IDS <- FALSE
SEED <- 1024                                # Demo: seeds the isolation, impute.ood and propensity forests.

# Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher);
# options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package.
# SAVE_FIGURES <- FALSE saves none; FIGURES keeps only the figures whose names
# start with one of its entries, e.g. FIGURES <- c("vt-eligibility-mds"). The names are the
# file names, listed for each template in the templates README.
SAVE_FIGURES <- TRUE
FIGURES <- NULL
```

## Cohort

Code

``` r
# The checksum of every dataset in manifest.yaml is checked before anything is
# read, so a result can name the data that produced it. It stops on a mismatch.
hvtiRutilities::verify_manifest(file.path(.root, "manifest.yaml"))
.cfg <- study_config(start = .root, require_data = hvtiRtemplates:::.needs_study_dataset(DATASET, ANALYSIS_SET))
# Stacked imputations repeat each patient once per imputation, so a row is unique on the ID and the imputation.
if (!is.null(IMPUTATION)) KEY <- unique(c(if (is.null(KEY)) ID else KEY, IMPUTATION))
job_data <- hvtiRtemplates::read_job_data(.cfg, dataset = DATASET, analysis_set = ANALYSIS_SET,
                                          where = WHERE, id_col = ID, key_cols = KEY, join = JOIN, join_cols = JOIN_VARS,
                                          reduce = REDUCE, join_key_cols = JOIN_KEY, one_row_per_patient = TRUE,
                                          imputation_col = IMPUTATION)
d <- job_data$data
.provenance_data <- c(if (exists(".provenance_data")) .provenance_data else list(), list(job_data$provenance),
                      if (!is.null(job_data$provenance_join)) list(job_data$provenance_join))
knitr::kable(job_data$record, col.names = c("Data", ""))
if (!is.null(IMPUTATION)) {
  IMPUTATION <- attr(job_data$record, "selection")$imputation
  .m <- length(unique(d[[IMPUTATION]]))
  if (!IMPUTATION_USE %in% d[[IMPUTATION]]) {
    stop("IMPUTATION_USE = ", IMPUTATION_USE, " is not an imputation in ", IMPUTATION, ".", call. = FALSE)
  }
  d <- d[d[[IMPUTATION]] == IMPUTATION_USE, setdiff(names(d), IMPUTATION), drop = FALSE]
  cat("This job uses imputation ", IMPUTATION_USE, " of ", .m, ". Eligibility is not pooled across imputations.\n",
      sep = "")
}
# read_job_data() matches ID case-insensitively and falls back from ccfid to an
# MRN, without changing ID here. Take the name it resolved.
ID <- attr(job_data$record, "selection")$id
# This job saves one row per patient (elig.rds), and vt-survival_fit and a sid set join on
# it. No saved artifact holds a raw identifier, an MRN least of all (#203), so the
# ID is replaced here by its digest under the study's key, the form a sid set
# saves too. Everything below, and everything saved, carries only the digest.
# The one exception is the ID file EXPORT_IDS asks for: its map from digest to ID
# is taken here, used by the export chunk, and removed there.
.id_key <- hvtiRtemplates:::.study_id_key(.root)
.id_map <- if (isTRUE(EXPORT_IDS)) data.frame(raw = d[[ID]], digest = hvtiRtemplates:::.id_digest(d[[ID]], .id_key))
d[[ID]] <- hvtiRtemplates:::.id_digest(d[[ID]], .id_key)
.no_arm <- if (is.null(NO_ARM)) is.na(d[[ARM]]) else d[[ARM]] %in% NO_ARM
.treated <- d[[ARM]] %in% ARMS
.other <- !.no_arm & !.treated
if (any(.other)) {
  stop(sum(.other), " row(s) have an ARM that is neither in ARMS nor NO_ARM: ",
       paste(unique(d[[ARM]][.other]), collapse = ", "), ".", call. = FALSE)
}
# Arms are names, never positions. A numeric ARM (0 and 1) would otherwise index
# the lists of judgments by position, so ARMS and the arm column become text once,
# here, and every list below is keyed by that text. A missing arm stays NA.
ARMS <- as.character(ARMS)
d[[ARM]] <- as.character(d[[ARM]])
# Eligibility compares an arm's patients with each other, so each arm needs two of them.
.arm_counts <- function(d) {
  counts <- do.call(base::rbind, lapply(ARMS, function(a) data.frame(Arm = a, Patients = sum(d[[ARM]] %in% a))))
  thin <- counts$Patients < 2
  if (any(thin)) {
    stop("Each arm needs at least 2 treated patients; ",
         paste0(counts$Arm[thin], " has ", counts$Patients[thin], collapse = "; "), ".", call. = FALSE)
  }
  counts
}
.counts <- .arm_counts(d)
.counts <- base::rbind(.counts, data.frame(Arm = "No arm", Patients = sum(.no_arm)))
knitr::kable(.counts)
```

| Data                |                                          |
|:--------------------|:-----------------------------------------|
| Source              | dataset `built` (built_20261218.parquet) |
| Rows read           | 800                                      |
| ID                  | `patient_id`                             |
| Identifiers dropped | none                                     |
| Rows kept           | 800 rows on 800 patients                 |

| Arm     | Patients |
|:--------|---------:|
| repair  |      412 |
| replace |      388 |
| No arm  |        0 |

Table 1: The data this job read

## The variables judged on

Code

``` r
.vp_read <- NULL
if (is.null(ELIGIBILITY_VARS)) {
  if (is.null(VP_SET)) stop("Name the variables to judge on in ELIGIBILITY_VARS, or a vp-fit set in VP_SET.", call. = FALSE)
  .vp_path <- file.path(dirname(dirname(set_path("estimates", "elig.rds"))), VP_SET, "vp.rds")
  if (!file.exists(.vp_path)) stop("No vp-fit screen at ", .vp_path, ". Render that job first.", call. = FALSE)
  .vp_read <- hvtiRtemplates:::.read_handoff(.vp_path, "screen", .cfg, "the vp-fit job")
  if (tolower(ARM) %in% tolower(.vp_read$value$coverage$variable)) {
    stop("The screen in ", VP_SET, " was given ", ARM, " as a candidate, so it is not treatment-blind. ",
         "Re-run vp-fit without the arm.", call. = FALSE)
  }
  .elig_vars <- .vp_read$value$selected
  .provenance_data <- c(.provenance_data, .vp_read$lineage$data)
} else {
  .elig_vars <- ELIGIBILITY_VARS
}
.elig_vars <- setdiff(.elig_vars, EXCLUDE)
.leaks <- intersect(tolower(.elig_vars), tolower(c(ARM, ID)))
if (length(.leaks)) {
  stop("ELIGIBILITY_VARS (or the screen) includes the arm or the ID: ", paste(.leaks, collapse = ", "), ".",
       call. = FALSE)
}
.missing <- setdiff(.elig_vars, names(d))
if (length(.missing)) {
  stop("ELIGIBILITY_VARS not in the data: ", paste(.missing, collapse = ", "), ".",
       hvtiRtemplates:::.column_case_hint(.missing, names(d)),
       call. = FALSE)
}
if (!length(.elig_vars)) stop("No eligibility variables are left after EXCLUDE.", call. = FALSE)
if (!is.null(AGE_CAP)) {
  if (!is.numeric(AGE_CAP) || length(AGE_CAP) != 1L || !is.finite(AGE_CAP) || is.null(names(AGE_CAP)) ||
        !names(AGE_CAP) %in% names(d) || !is.numeric(d[[names(AGE_CAP)]])) {
    stop("AGE_CAP must be one named number, a numeric age column and its cap, e.g. c(age = 90).", call. = FALSE)
  }
  if (tolower(names(AGE_CAP)) %in% tolower(c(ID, ARM))) {
    stop("AGE_CAP names ", names(AGE_CAP), ", the ID or the arm; name the age column.", call. = FALSE)
  }
  .age <- names(AGE_CAP)
  .capped <- !is.na(d[[.age]]) & d[[.age]] > AGE_CAP
  cat(sum(.capped), " patient(s) with ", .age, " above ", AGE_CAP, " capped at ", AGE_CAP, " (AGE_CAP), in every arm.\n",
      sep = "")
  d[[.age]] <- pmin(d[[.age]], unname(AGE_CAP))
}
.chr <- .elig_vars[vapply(d[.elig_vars], is.character, logical(1L))]
d[.chr] <- lapply(d[.chr], factor)
# Every column read, kept for explaining a sid set's flags: its variables are known only once the set is read.
.d_read <- d
d <- d[, c(ID, ARM, .elig_vars), drop = FALSE]
cat("Eligibility variables:", paste(.elig_vars, collapse = ", "), "\n")
```

    Eligibility variables: age, female, bmi, hx_chf, hx_dm, nyha_pr, lvef, creat_pr, lvedd, lvesd, la_diam, rvsp, e_e 

## Eligibility

A patient’s prediction under the arm they did not receive is only as
good as the patients it was learned from. **Out of distribution** means
a patient has no close counterpart in an arm, so a model fitted on that
arm would be extrapolating for them. The rule is the same for every
distance this job can use. For each arm, each patient’s nearest neighbor
in that arm (never themself) is compared with the largest
nearest-neighbor distance among the arm’s own patients. That reference
is the arm’s own largest gap: a patient farther from the arm than its
own members are from each other is outside what the arm covers. For
Gower, `GOWER_REFERENCE` can set the line at a quantile of those gaps
instead, a stricter rule that one isolated patient in the arm cannot
loosen. A treated patient is judged against the other arm; a patient
with no arm is judged against both and must pass both.

The isolation forest (`"isolation"` in `ELIGIBILITY`) asks the same
question by a different route. It grows random trees on one arm’s
patients, each split on one variable at a random cut, until a patient
stands alone. A patient the arm rarely produces, an odd mix of values,
stands alone after few cuts and scores high. The arm’s own patients are
scored cross-fitted, in five folds, each by the forest grown on the
other four, because a forest isolates a patient it was grown on more
easily and an in-sample reference would set the line too high. A judged
patient is dealt one of the five folds too and scored by that fold’s
forest, so both sides are scored the same way: by one forest, grown on
four fifths of the arm, that never saw them. The line is
`ISOLATION_CUTOFF`, a quantile of the arm’s own scores.

`"impute.ood"` asks whether the arm’s patients predict this patient’s
values from one another. On one arm, randomForestSRC’s `impute.learn()`
grows a forest for each eligibility variable that predicts it from the
rest, and `impute.ood()` scores a patient by how far each forest’s
prediction misses their value, each miss calibrated against the arm’s
own out-of-bag misses, combined into one score between 0 and 1. A
patient whose values the arm never sees together scores high, even when
each value alone is common. It is cross-fitted in five folds, as the
isolation forest is, and the line is `IMPUTE_OOD_CUTOFF`, a quantile of
the arm’s own cross-fitted scores. A missing value is left out of the
score. The reason for each flag names the variables the score is highest
on.

`"outpro"` measures distance, as Gower does, but averaged over a
patient’s nearest patients in the arm rather than the one nearest, with
every variable standardized by the arm’s own spread (varPro’s
`outpro()`, `distancef = "knn"`). No outcome enters: the forest it is
handed is grown without one, and every eligibility variable weighs the
same, a factor’s columns sharing one variable’s weight among them. The
arm’s own patients are scored among their fellow members, never against
themselves, and the line is `OUTPRO_CUTOFF`, a quantile of those scores.
A distance needs every value, so a patient missing one stops the job;
read a completed imputation for it. A variable that never varies within
an arm cannot be standardized there and drops out of that arm’s
distance, so outpro does not see a level the arm never shows; impute.ood
does, and the table of eligible patients outside the arm’s range lists
them.

Patients are **flagged, not dropped**. The flags are saved in this job’s
set, and the outcome jobs that read it carry them, so a report can show
the effect with and without the flagged patients.

Code

``` r
# One rule, applied to any patient-by-patient distance. For each arm, each
# patient's nearest neighbor in that arm (never themself) is compared with the
# largest nearest-neighbor distance among the arm's own patients. Farther than
# that, STRICTLY, and the arm's forest would be extrapolating. A treated patient
# is judged against the other arm; a row with no arm against both.
#
# A distance can be unavailable: Gower gives NA for two patients who share no
# observed predictor. An unavailable distance is no evidence of nearness, so it
# counts as infinitely far. A patient with no finite distance to any patient in
# an arm has no comparable neighbor there and is out of distribution for it,
# with that reason; an arm member with no finite within-arm neighbor does not
# set the arm's reference. Every judged patient therefore gets TRUE or FALSE,
# never NA.
# `rule` sets the line: "max", the arm's largest gap, or a quantile of the gaps in (0, 1).
vt_ood <- function(dist, ids, arm, arms, rule = "max") {
  dist <- as.matrix(dist)[ids, ids, drop = FALSE]
  dist[is.na(dist)] <- Inf
  diag(dist) <- Inf
  rows <- lapply(arms, function(a) {
    members <- which(arm %in% a)
    nn_within <- apply(dist[members, members, drop = FALSE], 1L, min)
    nn_within <- nn_within[is.finite(nn_within)]
    # An arm whose members have no finite neighbor has no reference gap, so nobody can be shown
    # to sit inside it: they are flagged with that reason, and the eligibility chunk stops on it.
    reference <- if (!length(nn_within)) NA_real_ else if (identical(rule, "max")) max(nn_within) else
      unname(stats::quantile(nn_within, rule))
    line <- if (identical(rule, "max")) "largest gap" else paste0(signif(100 * rule, 3), "th-percentile gap")
    judged <- which(is.na(arm) | !arm %in% c(a, NA))
    if (!length(judged)) return(NULL)
    sub <- dist[judged, members, drop = FALSE]
    nn <- apply(sub, 1L, which.min)
    distance <- sub[cbind(seq_along(judged), nn)]
    none <- !is.finite(distance)
    out <- none | is.na(reference) | distance > reference
    reason <- ifelse(none, sprintf("no comparable %s patient (no predictor observed in common)", a), "")
    if (is.na(reference)) {
      reason[!none] <- sprintf("arm %s has no reference gap", a)
    } else {
      reason[out & !none] <- sprintf("nearest %s patient at %.3f, beyond that arm's %s %.3f",
                                     a, distance[out & !none], line, reference)
    }
    data.frame(ID = ids[judged], method = NA_character_, arm = a, nn_id = ifelse(none, NA, ids[members][nn]),
               distance = distance, reference = reference,
               ratio = if (length(nn_within)) distance / stats::median(nn_within) else NA_real_,
               in_distribution = !out, reason = reason)
  })
  do.call(base::rbind, rows)
}

# Gower over the eligibility variables only (the model predictors unless
# ELIGIBILITY_VARS names others): mixed types, no model, bounded in [0, 1].
# A 0/1 column is declared symmetric binary. daisy() would otherwise treat it as
# interval scaled, which gives the same distance, and warn in every report.
# daisy() scores any mismatch of an unordered factor as 1, so a grade of 0
# against 3 would count the same as 0 against 1. The `ordinal` predictors become
# ordered factors, levels sorted by their numeric codes, which daisy ranks and
# scales to [0, 1]. Only the distance sees this; the data are kept as read.
vt_elig_gower <- function(d, predictors, id, ordinal = character()) {
  x <- d[predictors]
  for (v in intersect(ordinal, predictors)) {
    lv <- levels(factor(x[[v]]))
    num <- suppressWarnings(as.numeric(lv))
    if (anyNA(num)) {
      stop("ORDINAL predictor ", v, " has levels that are not numeric codes: ", paste(lv[is.na(num)], collapse = ", "),
           ".", call. = FALSE)
    }
    x[[v]] <- factor(as.character(x[[v]]), levels = lv[order(num)], ordered = TRUE)
  }
  binary <- predictors[vapply(x, function(col) {
    col <- stats::na.omit(col)
    is.numeric(col) && length(unique(col)) == 2L && all(col %in% c(0, 1))
  }, logical(1L))]
  m <- as.matrix(cluster::daisy(x, metric = "gower", type = if (length(binary)) list(symm = binary) else list()))
  dimnames(m) <- list(d[[id]], d[[id]])
  m
}

# Which predictors put an out-of-distribution patient outside the arm they were
# judged against: a number outside the range the arm's patients span, or a level
# that at most `rare` of them share. A distance says how far; this says why, in
# terms a clinician can check against the chart. At most `n` are named; a patient
# with none is unusual only in combination.
vt_ood_features <- function(out_rows, d, id, arm_of, predictors, n = 3L, rare = 2L) {
  vapply(seq_len(nrow(out_rows)), function(i) {
    p <- d[match(out_rows$ID[i], d[[id]]), , drop = FALSE]
    members <- d[arm_of %in% out_rows$arm[i], , drop = FALSE]
    why <- character()
    for (v in predictors) {
      a <- p[[v]]
      u <- members[[v]]
      if (is.na(a)) next
      if (is.numeric(u) && !all(stats::na.omit(u) %in% c(0, 1))) {
        rg <- range(u, na.rm = TRUE)
        if (a < rg[1] || a > rg[2]) {
          why <- c(why, sprintf("%s %s outside %s's range [%s, %s]", v, format(signif(a, 3)), out_rows$arm[i],
                                format(signif(rg[1], 3)), format(signif(rg[2], 3))))
        }
      } else {
        k <- sum(as.character(u) == as.character(a), na.rm = TRUE)
        if (k <= rare) why <- c(why, sprintf("%s = %s (%d of %d in %s)", v, as.character(a), k, nrow(members), out_rows$arm[i]))
      }
    }
    if (!length(why)) "none alone; unusual in combination" else paste(utils::head(why, n), collapse = "; ")
  }, character(1L))
}

# Each method's flags explained by the variables that method's distance used:
# the eligibility set for Gower, the sid set's own for SID. Explaining a SID flag
# by variables the distance never saw would name a cause it did not have, so
# when a method's variables are unknown or absent from the data, say so.
vt_flag_features <- function(out_rows, d, id, arm_of, vars_by_method) {
  out <- character(nrow(out_rows))
  for (m in unique(out_rows$method)) {
    at <- which(out_rows$method == m)
    vars <- vars_by_method[[m]]
    absent <- setdiff(vars, names(d))
    out[at] <- if (!length(vars)) {
      sprintf("not computed: the %s set records no variables", m)
    } else if (length(absent)) {
      sprintf("not computed: %s used %s, not in this job's data", m, paste(absent, collapse = ", "))
    } else {
      vt_ood_features(out_rows[at, , drop = FALSE], d, id, arm_of, vars)
    }
  }
  out
}

# The SID distance a sid job saved. Read, never refit, and refused when it does
# not cover every patient here.
# Returns the distance with the whole reader result as attribute "read", so the
# eligibility chunk can carry the sid set's record and lineage into elig.rds.
vt_elig_sid <- function(path, ids, cfg, key = NULL,
                        read = function(p) hvtiRtemplates:::.read_handoff(p, "SID fit", cfg, "the sid job")) {
  if (!file.exists(path)) stop("No sid clustering at ", path, ". Render that job first.", call. = FALSE)
  got <- read(path)
  # A sid set's distance is labeled by ID digests under the study key, with the
  # key's fingerprint saved beside it. A different fingerprint means the key
  # changed since, and every digest would miss.
  if (!is.null(key) && !identical(got$value$id_key, hvtiRtemplates:::.id_key_fingerprint(key))) {
    stop("The sid set at ", path, " was digested under a different study key. Re-render it.", call. = FALSE)
  }
  m <- as.matrix(got$value$dist)
  absent <- setdiff(ids, rownames(m))
  if (length(absent)) {
    stop(length(absent), " patient(s) in this job are not in the sid distance at ", path, ".", call. = FALSE)
  }
  structure(m[ids, ids, drop = FALSE], read = got)
}

# The isolation-forest judgment, in vt_ood()'s row shape so the methods combine
# alike: `distance` holds the score (higher is more unusual) and `reference` the
# arm's line, the `cutoff` quantile of its own scores. Each arm's patients are
# split into `folds` folds; a member is scored by the forest grown on the other
# folds. A judged patient is dealt a fold the same way and scored by that fold's
# forest alone, so both sides get one forest that never saw them, grown on the same
# share of the arm. A mean over all the forests would be a less noisy score than
# the one the line is a quantile of, and would be judged against the wrong line.
# Missing values are handled inside the trees. Returns the rows with the
# flag counts at each quantile in `sensitivity` as attribute "sensitivity".
vt_elig_isolation <- function(d, vars, ids, arm, arms, cutoff = 0.99, sensitivity = c(0.95, 0.995),
                              folds = 5L, seed = 1L, ntrees = 500L, sample_size = 256L) {
  if (!requireNamespace("isotree", quietly = TRUE)) {
    stop("ELIGIBILITY includes \"isolation\", which needs the isotree package. Install it, then re-render.", call. = FALSE)
  }
  if (!is.numeric(cutoff) || length(cutoff) != 1L || is.na(cutoff) || cutoff <= 0 || cutoff >= 1) {
    stop("ISOLATION_CUTOFF must be one number between 0 and 1, such as 0.99.", call. = FALSE)
  }
  x <- d[vars]
  probs <- sort(unique(c(sensitivity, cutoff)))
  sens <- list()
  rows <- lapply(arms, function(a) {
    members <- which(arm %in% a)
    judged <- which(is.na(arm) | !arm %in% c(a, NA))
    if (!length(judged)) return(NULL)
    # Cross-fitting holds a fold out of each forest, and a forest needs two patients to grow on.
    if (length(members) < 3L) {
      stop("Arm ", a, " has ", length(members), " patient(s); the isolation forest needs at least 3. ",
           "Leave \"isolation\" out of ELIGIBILITY.", call. = FALSE)
    }
    k <- min(folds, length(members))
    set.seed(seed)
    fold <- sample(rep_len(seq_len(k), length(members)))
    fold_judged <- sample(rep_len(seq_len(k), length(judged)))
    own <- numeric(length(members))
    score <- numeric(length(judged))
    for (f in seq_len(k)) {
      train <- members[fold != f]
      fit <- isotree::isolation.forest(x[train, , drop = FALSE], ntrees = ntrees, ndim = 1L, nthreads = 1L,
                                       sample_size = min(sample_size, length(train)), seed = seed + f)
      own[fold == f] <- stats::predict(fit, x[members[fold == f], , drop = FALSE])
      if (any(fold_judged == f)) score[fold_judged == f] <- stats::predict(fit, x[judged[fold_judged == f], , drop = FALSE])
    }
    lines <- stats::quantile(own, probs, names = FALSE)
    reference <- lines[probs == cutoff]
    sens[[a]] <<- data.frame(arm = a, quantile = probs, cutoff = lines, judged = length(judged),
                             flagged = vapply(lines, function(l) sum(score > l), integer(1L)))
    out <- score > reference
    data.frame(ID = ids[judged], method = NA_character_, arm = a, nn_id = NA_character_, distance = score,
               reference = reference, ratio = score / stats::median(own), in_distribution = !out,
               reason = ifelse(out, sprintf("isolation score %.3f, above %s's %s quantile %.3f", score, a,
                                            format(cutoff), reference), ""))
  })
  structure(do.call(base::rbind, rows), sensitivity = do.call(base::rbind, unname(sens)))
}

# One arm's rows for a method that scores patients (higher is more unusual) rather
# than measuring a gap, in vt_ood()'s row shape: the line is the `cutoff` quantile
# of the arm's own scores `own`, and the sensitivity rows count the flags at each
# quantile in `probs`. An NA score is a patient the method could not score; as
# with a patient vt_ood() finds no finite distance for, that is no evidence of
# nearness, so they are out of distribution, with that reason. `why` is appended
# to a flagged patient's reason, and `fmt` prints the score and the line.
vt_cutoff_rows <- function(a, ids, own, score, cutoff, probs, label, why = "", fmt = "%.3f") {
  lines <- stats::quantile(own, probs, names = FALSE, na.rm = TRUE)
  reference <- lines[probs == cutoff]
  none <- is.na(score)
  out <- none | score > reference
  reason <- ifelse(none, sprintf("no %s: no eligibility variable observed", label),
                   ifelse(out, sprintf(paste0("%s ", fmt, ", above %s's %s quantile ", fmt, "%s"), label, score, a,
                                       format(cutoff), reference, why), ""))
  list(rows = data.frame(ID = ids, method = NA_character_, arm = a, nn_id = NA_character_, distance = score,
                         reference = reference, ratio = score / stats::median(own, na.rm = TRUE), in_distribution = !out,
                         reason = reason),
       sensitivity = data.frame(arm = a, quantile = probs, cutoff = lines, judged = length(score),
                                flagged = vapply(lines, function(l) sum(none | score > l), integer(1L))))
}

# The impute.ood judgment (randomForestSRC). Grown on one arm, impute.learn() keeps
# a forest per eligibility variable that predicts it from the others; impute.ood()
# scores a patient by how badly those forests reconstruct each of their values,
# each variable calibrated against the arm's own out-of-bag errors, and combines
# them into one score in [0, 1]. Higher is more unusual. Cross-fitted as the
# isolation forest is, for the same reason: in five folds, each fold's forests
# grown on the other four, a judged patient dealt one fold. The line is the
# `cutoff` quantile of the arm's own cross-fitted scores. impute.ood() also returns
# a percentile, against a reference of its own; the line here is drawn as the
# isolation forest's is, so the two cutoffs mean the same thing.
# A missing value is left out of the score, which is built from the variables a
# patient has; a patient with none observed has no score and is flagged. A level
# the arm never shows scores as far out as it can.
vt_elig_imputeood <- function(d, vars, ids, arm, arms, cutoff = 0.99, sensitivity = c(0.95, 0.995),
                              folds = 5L, seed = 1L, ntree = 100L) {
  if (!is.numeric(cutoff) || length(cutoff) != 1L || is.na(cutoff) || cutoff <= 0 || cutoff >= 1) {
    stop("IMPUTE_OOD_CUTOFF must be one number between 0 and 1, such as 0.99.", call. = FALSE)
  }
  if (length(vars) < 2L) {
    stop("\"impute.ood\" scores each eligibility variable by how well the others predict it, so it needs at least two. ",
         "Leave \"impute.ood\" out of ELIGIBILITY.", call. = FALSE)
  }
  x <- d[vars]
  probs <- sort(unique(c(sensitivity, cutoff)))
  sens <- list()
  rows <- lapply(arms, function(a) {
    members <- which(arm %in% a)
    judged <- which(is.na(arm) | !arm %in% c(a, NA))
    if (!length(judged)) return(NULL)
    if (length(members) < 3L) {
      stop("Arm ", a, " has ", length(members), " patient(s); impute.ood needs at least 3. ",
           "Leave \"impute.ood\" out of ELIGIBILITY.", call. = FALSE)
    }
    k <- min(folds, length(members))
    set.seed(seed)
    fold <- sample(rep_len(seq_len(k), length(members)))
    fold_judged <- sample(rep_len(seq_len(k), length(judged)))
    own <- rep(NA_real_, length(members))
    score <- rep(NA_real_, length(judged))
    per_var <- matrix(NA_real_, length(judged), length(vars), dimnames = list(NULL, vars))
    for (f in seq_len(k)) {
      set.seed(seed + f)
      # droplevels(): a level absent from the training folds is an empty class, which the forests warn about.
      fit <- randomForestSRC::impute.learn(data = droplevels(x[members[fold != f], , drop = FALSE]), target.mode = "all",
                                           save.ood = TRUE, verbose = FALSE, ntree = ntree,
                                           full.sweep.options = list(ntree = ntree, nsplit = 10L))
      own[fold == f] <- randomForestSRC::impute.ood(fit, x[members[fold == f], , drop = FALSE], verbose = FALSE)$score
      at <- fold_judged == f
      if (any(at)) {
        o <- randomForestSRC::impute.ood(fit, x[judged[at], , drop = FALSE], return.details = TRUE, verbose = FALSE)
        score[at] <- o$score
        per_var[at, colnames(o$target.score)] <- o$target.score
      }
    }
    # The variables each judged patient's score is highest on, at most three: what to check in the chart.
    why <- apply(per_var, 1L, function(s) {
      s <- utils::head(sort(s[!is.na(s)], decreasing = TRUE), 3L)
      if (!length(s)) "" else paste0("; highest on ", paste(sprintf("%s (%.2f)", names(s), s), collapse = ", "))
    })
    # Six places: the combined score crowds toward 1, and at three a flag reads "1.000, above 1.000".
    got <- vt_cutoff_rows(a, ids[judged], own, score, cutoff, probs, "impute.ood score", why, fmt = "%.6f")
    sens[[a]] <<- got$sensitivity
    got$rows
  })
  structure(do.call(base::rbind, rows), sensitivity = do.call(base::rbind, unname(sens)))
}

# The eligibility variables as numbers, for outpro's distance: a number as read, a
# two-level factor as one 0/1 column, and a factor of more levels as one 0/1
# column per level. One column for a binary variable, not two, so a sex mismatch
# counts once. Encoded on every patient together, so each arm gets the same columns.
# Attribute "variable" names the eligibility variable each column came from.
vt_outpro_x <- function(x) {
  cols <- lapply(names(x), function(v) {
    col <- x[[v]]
    if (is.numeric(col)) return(stats::setNames(data.frame(as.numeric(col)), v))
    col <- factor(col)
    lv <- levels(col)
    keep <- if (length(lv) == 2L) lv[2L] else lv
    stats::setNames(as.data.frame(lapply(keep, function(l) as.numeric(col == l))), paste0(v, "_", keep))
  })
  out <- do.call(base::cbind, cols)
  variable <- rep(names(x), vapply(cols, ncol, integer(1L)))
  names(out) <- make.names(names(out), unique = TRUE)
  structure(out, variable = stats::setNames(variable, names(out)))
}

# The outpro judgment (varPro), with distancef = "knn": a patient's score is the
# mean distance to their nearest patients in the arm, each variable standardized by
# the arm's own mean and standard deviation, every eligibility variable weighted
# equally. outpro() squares the weights it is given and scales them to sum to 1,
# so each of a factor's k columns gets 1 / sqrt(k): together they weigh what one
# number or one binary does, and a many-level factor does not outweigh the rest.
# The weights are set per arm, over the columns that vary in it. The forest
# outpro() is handed is unsupervised, grown with no outcome, and the knn distance
# never consults its trees; it carries the arm's data and variable list. outpro's
# own variable selection would rank variables by their importance for an outcome,
# so it is not used. The line is the `cutoff` quantile of the arm's own scores,
# each found among the arm's other patients (outpro() leaves a patient out of their
# own neighbors when it scores the training data), so the reference is not
# flattered by self-matches. A variable constant within an arm cannot be
# standardized there and drops out of that arm's distance. Nothing here is drawn
# at random, so the scores do not change with SEED.
vt_elig_outpro <- function(d, vars, ids, arm, arms, cutoff = 0.99, sensitivity = c(0.95, 0.995), seed = 1L,
                           ntree = 50L) {
  if (!requireNamespace("varPro", quietly = TRUE)) {
    stop("ELIGIBILITY includes \"outpro\", which needs the varPro package. Install it, then re-render.", call. = FALSE)
  }
  if (!is.numeric(cutoff) || length(cutoff) != 1L || is.na(cutoff) || cutoff <= 0 || cutoff >= 1) {
    stop("OUTPRO_CUTOFF must be one number between 0 and 1, such as 0.99.", call. = FALSE)
  }
  x <- vt_outpro_x(d[vars])
  miss <- !stats::complete.cases(x)
  if (any(miss)) {
    stop("\"outpro\" measures a distance on every eligibility variable, and ", sum(miss), " patient(s) are missing one. ",
         "Read a completed imputation (IMPUTATION), or leave \"outpro\" out of ELIGIBILITY.", call. = FALSE)
  }
  cols <- names(x)
  variable <- attr(x, "variable")
  # An unsupervised forest needs two variables. With one, a constant column is
  # added for the forest alone; the weights below leave it out of the distance.
  if (length(cols) < 2L) x$.outpro_pad <- 0
  probs <- sort(unique(c(sensitivity, cutoff)))
  sens <- list()
  rows <- lapply(arms, function(a) {
    members <- which(arm %in% a)
    judged <- which(is.na(arm) | !arm %in% c(a, NA))
    if (!length(judged)) return(NULL)
    if (length(members) < 3L) {
      stop("Arm ", a, " has ", length(members), " patient(s); outpro needs at least 3. ",
           "Leave \"outpro\" out of ELIGIBILITY.", call. = FALSE)
    }
    set.seed(seed)
    fit <- randomForestSRC::rfsrc(data = x[members, , drop = FALSE], ntree = ntree, seed = -abs(seed))
    varying <- cols[vapply(x[members, cols, drop = FALSE], function(v) isTRUE(stats::sd(v) > 0), logical(1L))]
    if (!length(varying)) {
      stop("No eligibility variable varies within arm ", a, ", so outpro has no distance there. ",
           "Leave \"outpro\" out of ELIGIBILITY.", call. = FALSE)
    }
    k <- table(variable[varying])
    weights <- stats::setNames(1 / sqrt(as.numeric(k[variable[varying]])), varying)
    set.seed(seed)
    ref <- varPro::outpro(fit, distancef = "knn", reduce = weights)$distance
    if (!isTRUE(attr(ref, "knn.self.excluded"))) {
      stop("varPro::outpro() counted the arm's own patients among their neighbors, so arm ", a,
           "'s line would sit too low. Check the varPro version.", call. = FALSE)
    }
    set.seed(seed)
    score <- varPro::outpro(fit, newdata = x[judged, , drop = FALSE], distancef = "knn", reduce = weights)$distance
    got <- vt_cutoff_rows(a, ids[judged], as.numeric(ref), as.numeric(score), cutoff, probs, "outpro distance")
    sens[[a]] <<- got$sensitivity
    got$rows
  })
  structure(do.call(base::rbind, rows), sensitivity = do.call(base::rbind, unname(sens)))
}

# Eligible patients with a value the arm they were judged against never shows: a
# number outside the arm's observed range, or a level none of its patients has.
# Every method folds every variable into one number, so one extreme value
# among many can leave a patient eligible while the arm's forest extrapolates on
# that variable for them. They stay eligible; this lists them for review. `pairs`
# holds the ID and arm of each eligible patient's judgments.
vt_outside_range <- function(pairs, d, id, arm_of, vars) {
  hits <- lapply(vars, function(v) {
    do.call(base::rbind, lapply(unique(pairs$arm), function(a) {
      p <- pairs$ID[pairs$arm == a]
      x <- d[[v]][match(p, d[[id]])]
      u <- stats::na.omit(d[[v]][arm_of %in% a])
      if (!length(u)) return(NULL)
      # Binary is a property of the column, as in vt_elig_gower(), not of one arm's values.
      if (is.numeric(u) && !all(stats::na.omit(d[[v]]) %in% c(0, 1))) {
        rg <- range(u)
        side <- ifelse(x < rg[1], "below", ifelse(x > rg[2], "above", NA_character_))
        seen <- sprintf("[%s, %s]", format(signif(rg[1], 3)), format(signif(rg[2], 3)))
      } else {
        side <- ifelse(!is.na(x) & !as.character(x) %in% as.character(u), "a level not in the arm", NA_character_)
        seen <- paste(sort(unique(as.character(u))), collapse = ", ")
      }
      hit <- !is.na(side)
      if (!any(hit)) return(NULL)
      data.frame(ID = p[hit], arm = a, variable = v, value = as.character(x[hit]), side = side[hit], arm_values = seen)
    }))
  })
  out <- do.call(base::rbind, hits)
  if (is.null(out)) {
    out <- data.frame(ID = character(), arm = character(), variable = character(), value = character(),
                      side = character(), arm_values = character())
  }
  out
}

# A patient is eligible when every arm they were judged against passed, per
# method; then methods combine: "any" flag excludes, or "all" must.
vt_combine <- function(rows, combine = c("any", "all")) {
  combine <- match.arg(combine)
  per <- stats::aggregate(in_distribution ~ ID + method, rows, all)
  flagged <- stats::aggregate(!in_distribution ~ ID, per, if (combine == "any") any else all)
  data.frame(ID = flagged$ID, elig = !flagged[[2]])
}

# How far eligibility rules overlap. `flags` holds one column per rule, TRUE
# where the patient is eligible and NA where the rule did not judge them;
# `group` is each patient's arm. Returns the count of patients under each exact
# set of flagging rules by group, with the rules that did not judge them named,
# and, for each pair of rules, their agreement
# over the patients both judged, with Cohen's kappa (NA when both rules give
# everyone the same answer, so chance agreement is total).
vt_overlap <- function(flags, group) {
  combo <- apply(flags, 1L, function(x) {
    hit <- names(flags)[!is.na(x) & !x]
    unjudged <- names(flags)[is.na(x)]
    paste0(if (length(hit)) paste(hit, collapse = " + ") else "none",
           if (length(unjudged)) paste0("; not judged by ", paste(unjudged, collapse = ", ")))
  })
  tab <- table(combo, group)
  combinations <- data.frame(flagged_by = rownames(tab), unclass(tab)[, , drop = FALSE], check.names = FALSE,
                             row.names = NULL)
  combinations <- combinations[order(!startsWith(combinations$flagged_by, "none"), combinations$flagged_by), , drop = FALSE]
  pairs <- if (ncol(flags) > 1L) {
    do.call(base::rbind, lapply(utils::combn(names(flags), 2L, simplify = FALSE), function(p) {
      a <- flags[[p[1]]]
      b <- flags[[p[2]]]
      ok <- !is.na(a) & !is.na(b)
      a <- a[ok]
      b <- b[ok]
      po <- mean(a == b)
      pe <- mean(a) * mean(b) + mean(!a) * mean(!b)
      data.frame(rules = paste(p, collapse = " vs "), judged = sum(ok), both_eligible = sum(a & b),
                 both_flagged = sum(!a & !b), only_first = sum(!a & b), only_second = sum(a & !b),
                 kappa = if (sum(ok) && pe < 1) round((po - pe) / (1 - pe), 2) else NA_real_)
    }))
  }
  list(combinations = combinations, pairs = pairs)
}
```

Code

``` r
.methods <- match.arg(ELIGIBILITY, c("gower", "sid", "isolation", "impute.ood", "outpro"), several.ok = TRUE)
# Floors for the methods that need more than the setup chunk checks, only when chosen. randomForestSRC 3.8.0
# corrected impute.ood()'s scores above the training reference, the scores the line is drawn among; varPro 3.3.0
# is hvtiRtemplates' floor, and has outpro()'s knn distance on an unsupervised forest.
.method_floors <- list(impute.ood = c("randomForestSRC", "3.8.0"), outpro = c("varPro", "3.3.0"))
for (.floor in .method_floors[intersect(.methods, names(.method_floors))]) {
  if (!requireNamespace(.floor[1], quietly = TRUE) || utils::packageVersion(.floor[1]) < .floor[2]) {
    stop("This job needs ", .floor[1], " >= ", .floor[2], " for the methods in ELIGIBILITY.\nUpdate it, then re-render.",
         call. = FALSE)
  }
}
.ids <- d[[ID]]
.arm <- ifelse(.no_arm, NA_character_, as.character(d[[ARM]]))
.sid_read <- NULL
# The Gower distance is computed once, whether or not "gower" is a method: the
# map of the cohort (fig-mds) is drawn on it, as the one distance that reads every
# type of variable. It is kept in memory, never saved: it is patient by patient.
.gower <- vt_elig_gower(d, .elig_vars, ID, ORDINAL)
.dist <- list(
  gower = function() .gower,
  sid = function() {
    if (is.null(SID_SET)) stop("ELIGIBILITY includes \"sid\"; name the sid set in SID_SET.", call. = FALSE)
    m <- vt_elig_sid(file.path(dirname(dirname(set_path("estimates", "elig.rds"))), SID_SET, "sid.rds"), .ids, .cfg,
                     key = .id_key)
    # The sid set decided some flags, so its record and data lineage travel
    # into elig.rds with the vp screen's (see `save`).
    .sid_read <<- attr(m, "read")
    .provenance_data <<- c(.provenance_data, .sid_read$lineage$data)
    m
  }
)
if (!identical(GOWER_REFERENCE, "max") &&
      !(is.numeric(GOWER_REFERENCE) && length(GOWER_REFERENCE) == 1L && isTRUE(GOWER_REFERENCE > 0 & GOWER_REFERENCE < 1))) {
  stop("GOWER_REFERENCE must be \"max\" or one number strictly between 0 and 1, a quantile of the arm's gaps.", call. = FALSE)
}
.judged <- lapply(stats::setNames(.methods, .methods), function(m) {
  if (m == "isolation") return(vt_elig_isolation(d, .elig_vars, .ids, .arm, ARMS, cutoff = ISOLATION_CUTOFF, seed = SEED))
  if (m == "impute.ood") return(vt_elig_imputeood(d, .elig_vars, .ids, .arm, ARMS, cutoff = IMPUTE_OOD_CUTOFF, seed = SEED))
  if (m == "outpro") return(vt_elig_outpro(d, .elig_vars, .ids, .arm, ARMS, cutoff = OUTPRO_CUTOFF, seed = SEED))
  vt_ood(.dist[[m]](), .ids, .arm, ARMS, rule = if (m == "gower") GOWER_REFERENCE else "max")
})
.iso_sens <- attr(.judged$isolation, "sensitivity")
.imputeood_sens <- attr(.judged$impute.ood, "sensitivity")
.outpro_sens <- attr(.judged$outpro, "sensitivity")
.elig_rows <- do.call(base::rbind, unname(lapply(.methods, function(m) transform(.judged[[m]], method = m))))
if (anyNA(.elig_rows$reference)) {
  .bad <- unique(.elig_rows$method[is.na(.elig_rows$reference)])
  stop("An arm has no two patients with a finite distance by ", paste(.bad, collapse = ", "),
       ", so its reference gap is undefined. Check the predictors' missingness.", call. = FALSE)
}
.elig_rows$features <- ""
.ood_at <- which(!.elig_rows$in_distribution)
.sid_vars <- if (!is.null(.sid_read)) .sid_read$value$vars
.elig_rows$features[.ood_at] <- vt_flag_features(.elig_rows[.ood_at, ], .d_read, ID, .arm,
                                                 list(gower = .elig_vars, sid = .sid_vars, isolation = .elig_vars,
                                                      impute.ood = .elig_vars, outpro = .elig_vars))
# With no finite distance there is no comparison to explain; vt_ood()'s reason says why.
.nofin <- .ood_at[!is.finite(.elig_rows$distance[.ood_at])]
.elig_rows$features[.nofin] <- .elig_rows$reason[.nofin]
.elig <- vt_combine(.elig_rows, COMBINE)
for (m in .methods) {
  .one <- vt_combine(.elig_rows[.elig_rows$method == m, ], "any")
  .elig[[paste0("elig_", m)]] <- .one$elig[match(.elig$ID, .one$ID)]
}
# The eligibility variables. An outcome job checks its own model's other variables:
# a variable left out here is one its model still extrapolates on.
.outside <- vt_outside_range(unique(.elig_rows[.elig_rows$ID %in% .elig$ID[.elig$elig], c("ID", "arm")]), d, ID, .arm,
                             .elig_vars)
# For comparison only, never part of the combined rule: forest propensity common
# support, on the eligibility variables, as Gower judges. ps_forest() refuses
# missing values, while Gower and the isolation forest take them as they are. So
# the propensity model gets a forest-imputed copy of the treated patients'
# variables, seeded, and every other judgment keeps the data as read. The arm is
# left out of the imputation, so the treatment does not shape the variables that
# then predict it. The propensity model an outcome job weights by is that job's,
# on its own model's variables (vt-survival_fit's eligibility$ps); this one is not saved.
vt_ps <- function(vars) {
  x <- d[.treated, c(ID, ARM, vars), drop = FALSE]
  if (anyNA(x[vars])) {
    imp <- x[vars]
    # impute() drops a patient who is missing every predictor, so the imputed
    # rows are matched back by ID (its row names), never by position.
    rownames(imp) <- x[[ID]]
    set.seed(SEED)
    imputed <- randomForestSRC::impute(data = imp, ntree = 100L, seed = -abs(SEED), verbose = FALSE)
    back <- match(x[[ID]], rownames(imputed))
    if (anyNA(back)) {
      cat(sum(is.na(back)), " treated patient(s) could not be scored for the propensity sensitivity ",
          "(no predictor observed); they are not eligible under it.\n", sep = "")
    }
    x <- x[!is.na(back), , drop = FALSE]
    x[vars] <- imputed[back[!is.na(back)], vars, drop = FALSE]
  }
  set.seed(SEED)
  # The propensity forest keeps its formula too, and reformulate() would tie it to this
  # environment (and the raw IDs in `job_data`); point it at the global environment.
  ps_forest(stats::reformulate(vars, ARM, env = globalenv()), data = x, treatment_col = ARM, id_col = ID,
            treated_level = ARMS[1], ntree = PS_NTREE, seed = -abs(SEED))
}
.ps_elig <- vt_ps(.elig_vars)
# ps_support() adds weak_common (outside the range both arms occupy) to $data.
# Patients with no arm have no propensity score and are not judged by it.
.support <- ps_support(.ps_elig)$data
.elig$elig_propensity <- .elig$ID %in% .support[[ID]][!.support$weak_common]
# Also for comparison only: the caliper the group matches by, 0.2 pooled standard deviations of the
# logit of the propensity score (Austin 2011; the COMMENCE rule, confirmed 2026-11-30), as
# hvtiRpropensity::ps_match(caliper_sd = 0.2, scale = "logit") computes it. It asks whether a patient
# has anyone in the other arm that close, not whether a 1:1 match would pair them: with arms of unequal
# size, matching without replacement leaves most of the larger arm unpaired however well they overlap.
# A forest's score can be 0 or 1, whose logit is infinite, so it is held half a tree's vote from either end.
.half_vote <- 1 / (2 * PS_NTREE)
.logit <- stats::qlogis(pmin(pmax(.support$prob_t, .half_vote), 1 - .half_vote))
.ps_arm <- as.character(.support[[ARM]])
.caliper <- 0.2 * sqrt((stats::var(.logit[.ps_arm == ARMS[1]], na.rm = TRUE) +
                          stats::var(.logit[.ps_arm == ARMS[2]], na.rm = TRUE)) / 2)
# The nearest score in the other arm, from either side of each patient's place among its sorted scores.
vt_nearest_gap <- function(x, ref) {
  ref <- sort(ref[!is.na(ref)])
  j <- findInterval(x, ref)
  below <- ifelse(j >= 1L, x - ref[pmax(j, 1L)], Inf)
  above <- ifelse(j < length(ref), ref[pmin(j + 1L, length(ref))] - x, Inf)
  pmin(below, above)
}
.gap <- rep(NA_real_, length(.logit))
for (.a in ARMS) {
  .here <- .ps_arm == .a & !is.na(.logit)
  .gap[.here] <- vt_nearest_gap(.logit[.here], .logit[.ps_arm != .a])
}
.support$weak_caliper <- .gap > .caliper
.elig$elig_caliper <- .elig$ID %in% .support[[ID]][.support$weak_caliper %in% FALSE]
.elig$elig_none <- TRUE
```

### Who is out of distribution

Code

``` r
# Counts only. A row here would describe one patient, so the rows, with each patient's
# distance and the features behind it, stay in elig.rds under rows.
.out <- .elig_rows[!.elig_rows$in_distribution, c("method", "arm")]
cat(nrow(.out), "patient-by-arm judgments are out of distribution; each is in `elig.rds`, under `rows`.\n")
```

    0 patient-by-arm judgments are out of distribution; each is in `elig.rds`, under `rows`.

Code

``` r
# Factors, so a job with no patient out of distribution still prints its table of zeros.
.ood_counts <- table(method = factor(.out$method, unique(.elig_rows$method)), arm = factor(.out$arm, unique(.elig_rows$arm)))
knitr::kable(as.data.frame(.ood_counts, responseName = "patients"), row.names = FALSE)
```

| method | arm     | patients |
|:-------|:--------|---------:|
| gower  | repair  |        0 |
| sid    | repair  |        0 |
| gower  | replace |        0 |
| sid    | replace |        0 |

Table 2: Patients out of distribution, by method and the arm they were
judged against

Code

``` r
# The rows a figure draws for one method, labeled by the arm judged against, with
# each patient's combined verdict beside the method's own.
vt_fig_rows <- function(rows, method) {
  x <- rows[rows$method == method & is.finite(rows$distance), , drop = FALSE]
  x$against <- factor(paste("Judged against", x$arm), paste("Judged against", ARMS))
  x$verdict <- factor(ifelse(x$in_distribution, "In distribution", "Out of distribution"),
                      c("In distribution", "Out of distribution"))
  x
}
vt_fig_lines <- function(x) unique(x[c("against", "reference")])
# Every figure colors a patient by their own arm, in the house's group colors, gray when they have no arm, and
# black over either when the figure's rule puts them out of distribution: the colors the mirror histogram and the
# covariate figures use, so a color means one thing throughout the report.
.own_colors <- c(stats::setNames(hvtiPlotR::hv_group_palette(ARMS), ARMS), `No arm` = "gray60",
                 `Out of distribution` = "black")
vt_own <- function(ids) {
  a <- as.character(.arm[match(ids, .ids)])
  a[is.na(a)] <- "No arm"
  a
}
vt_shown <- function(ids, in_dist) factor(ifelse(in_dist, vt_own(ids), "Out of distribution"), names(.own_colors))
# The patients an arm is judged against are the other arm's, and those with no arm.
vt_judged <- function(against_arm) {
  ifelse(against_arm == ARMS[1], paste(ARMS[2], "judged against", ARMS[1]), paste(ARMS[1], "judged against", ARMS[2]))
}
.judged_colors <- stats::setNames(rev(hvtiPlotR::hv_group_palette(ARMS)), vt_judged(ARMS))
# The table under a figure, as the data frame its tbl- chunk prints: the judged patients its rule keeps and flags,
# by the arm judged against, and by the rule when the figure draws several. Counts only. The identifiability check
# reads them after the last one; see vt_fig_keep().
vt_fig_counts <- function(against, in_dist, rule = NULL) {
  out <- data.frame(Rule = character(), `Judged against` = character(), `In distribution` = integer(),
                    `Out of distribution` = integer(), Patients = integer(), check.names = FALSE)
  # aggregate() refuses no rows, and a figure with nothing drawn has nothing to count.
  if (length(in_dist)) {
    x <- data.frame(rule = if (is.null(rule)) "" else as.character(rule), against = as.character(against),
                    inside = in_dist)
    a <- stats::aggregate(cbind(kept = inside, flagged = !inside) ~ rule + against, x, sum)
    a <- a[order(a$rule, match(sub("^Judged against ", "", a$against), ARMS)), , drop = FALSE]
    out <- data.frame(Rule = a$rule, `Judged against` = sub("^Judged against ", "", a$against),
                      `In distribution` = a$kept, `Out of distribution` = a$flagged,
                      Patients = a$kept + a$flagged, check.names = FALSE)
  }
  if (is.null(rule)) out$Rule <- NULL
  out
}
# Each counts table is kept as it is printed, so the identifiability check, which runs after the last of them,
# reads every count the report shows.
.fig_counts <- new.env()
vt_fig_keep <- function(name, x) {
  assign(name, x, envir = .fig_counts)
  x
}
# The combined verdict for each patient against each arm: under "any" a patient is
# in distribution for an arm only when every method keeps them, under "all" when any does.
.per_arm <- stats::aggregate(in_distribution ~ ID + arm, .elig_rows, if (COMBINE == "any") all else any)
.per_arm$against <- paste("Judged against", .per_arm$arm)
```

Code

``` r
.plot <- .elig_rows[is.finite(.elig_rows$distance), ]
.plot <- do.call(base::rbind, lapply(split(.plot, list(.plot$method, .plot$arm), drop = TRUE), function(x) {
  x$rank <- rank(x$distance, ties.method = "first")
  x
}))
.ref <- unique(.plot[c("method", "arm", "reference")])
.plot$shown <- vt_shown(.plot$ID, .plot$in_distribution)
.fig <- ggplot2::ggplot(.plot, ggplot2::aes(x = rank, y = distance, color = shown)) +
  ggplot2::geom_point() +
  ggplot2::geom_hline(data = .ref, ggplot2::aes(yintercept = reference), linetype = "dashed") +
  ggplot2::facet_grid(method ~ arm, scales = "free", labeller = ggplot2::labeller(arm = function(x) paste("Judged against", x))) +
  ggplot2::scale_color_manual(values = .own_colors, drop = TRUE) +
  ggplot2::labs(x = "Patient rank", y = "Distance, or score", color = NULL) +
  hvtiPlotR::theme_hv_manuscript(base_size = 12) +
  ggplot2::theme(legend.position = "top")
save_figure(.fig, "vt-eligibility-ranked")
.fig
```

![](assets/384443d4460a1d2c474d645bfe6d64bd.png)

Figure 1: Distance to the nearest patient of the arm judged against (for
the isolation forest, impute.ood and outpro, the score), patients ranked
within each panel. The dashed line is that arm’s line, its largest
nearest-neighbor gap among its own patients (for Gower, the
GOWER_REFERENCE quantile of those gaps when one is set; for the
isolation forest, impute.ood and outpro, the ISOLATION_CUTOFF,
IMPUTE_OOD_CUTOFF or OUTPRO_CUTOFF quantile of its own scores): points
above it are out of distribution, and black. A patient kept is in their
own arm’s color.

Code

``` r
.n <- vt_fig_counts(paste("Judged against", .plot$arm), .plot$in_distribution, rule = .plot$method)
knitr::kable(vt_fig_keep("counts under the ranked figure", .n), row.names = FALSE)
```

| Rule  | Judged against | In distribution | Out of distribution | Patients |
|:------|:---------------|----------------:|--------------------:|---------:|
| gower | repair         |             388 |                   0 |      388 |
| gower | replace        |             412 |                   0 |      412 |
| sid   | repair         |             388 |                   0 |      388 |
| sid   | replace        |             412 |                   0 |      412 |

Table 3: The figure above, counted: judged patients in and out of
distribution by each method.

Code

``` r
# Only with "isolation" in ELIGIBILITY. The cutoff in use is ISOLATION_CUTOFF; the
# rest show how many patients sit between the lines, so a reader can see how much
# the eligible count depends on the choice.
if (is.null(.iso_sens)) {
  cat("The isolation forest is not among the ELIGIBILITY methods.\n")
} else {
  knitr::kable(transform(.iso_sens, in_use = quantile == ISOLATION_CUTOFF), digits = 3, row.names = FALSE)
}
```

    The isolation forest is not among the ELIGIBILITY methods.

Table 4: Isolation forest: patients flagged against each arm at the
cutoff in use and at the quantiles beside it

Code

``` r
# As the isolation table above, for the two other methods drawn by a quantile of the arm's own scores.
.cut_sens <- do.call(base::rbind, list(
  if (!is.null(.imputeood_sens)) transform(.imputeood_sens, method = "impute.ood", in_use = quantile == IMPUTE_OOD_CUTOFF),
  if (!is.null(.outpro_sens)) transform(.outpro_sens, method = "outpro", in_use = quantile == OUTPRO_CUTOFF)
))
if (is.null(.cut_sens)) {
  cat("Neither impute.ood nor outpro is among the ELIGIBILITY methods.\n")
} else {
  knitr::kable(.cut_sens[c("method", setdiff(names(.cut_sens), "method"))], digits = 3, row.names = FALSE)
}
```

    Neither impute.ood nor outpro is among the ELIGIBILITY methods.

Table 5: impute.ood and outpro: patients flagged against each arm at the
cutoff in use and at the quantiles beside it

### Eligible, with a value the arm does not cover

Every eligibility method folds every eligibility variable into one
number, so one extreme value among many can leave a patient in
distribution. A model fitted on the arm still extrapolates on that
variable for them. These patients stay eligible; this counts them for
review, and a value outside the arm is often a data error or a unit
mix-up, worth checking against the chart.

Code

``` r
# Counts only, as above. The arm's range or levels are not shown either: an age
# range can carry an age over 89, and a level an identifier. Each patient, with the
# value and the arm's range, is in elig.rds under outside_range.
if (!nrow(.outside)) {
  cat("No eligible patient has a value outside the arm they were judged against.\n")
} else {
  .outside_counts <- stats::aggregate(ID ~ variable + arm + side, .outside, length)
  names(.outside_counts)[names(.outside_counts) == "ID"] <- "patients"
  knitr::kable(.outside_counts[order(.outside_counts$variable, .outside_counts$arm), ], row.names = FALSE)
}
```

| variable | arm     | side  | patients |
|:---------|:--------|:------|---------:|
| age      | repair  | above |        3 |
| age      | replace | below |        3 |
| bmi      | repair  | below |        2 |
| bmi      | replace | above |        2 |
| creat_pr | repair  | above |        1 |
| creat_pr | replace | below |        1 |
| e_e      | repair  | below |        3 |
| e_e      | replace | above |        4 |
| la_diam  | replace | above |        2 |
| la_diam  | replace | below |        2 |
| lvedd    | repair  | above |        1 |
| lvedd    | repair  | below |        1 |
| lvef     | repair  | below |        2 |
| lvesd    | repair  | above |        7 |
| lvesd    | replace | below |        6 |
| rvsp     | repair  | above |        1 |
| rvsp     | repair  | below |        1 |

Table 6: Eligible patients with a value outside what the arm judged
against shows, by variable

### How far the rules overlap

Each rule asks the same question by a different route, and rules that
answer it alike flag the same patients. Where they flag different
patients, the combined rule depends on which were chosen, and so does
the effect estimated on the patients it keeps. Two propensity rules are
shown beside the rules in `ELIGIBILITY`, for comparison only: common
support (a score outside the range both arms occupy) and the matching
caliper (no one in the other arm within 0.2 standard deviations of the
logit score). They judge patients with an arm alone.

Code

``` r
.rules <- c(stats::setNames(.methods, .methods), propensity = "propensity", caliper = "caliper")
.flags <- as.data.frame(lapply(.rules, function(m) .elig[[paste0("elig_", m)]]))
.elig_arm <- .arm[match(.elig$ID, .ids)]
# A patient with no arm, or a treated patient the propensity model could not
# score (every eligibility variable missing), has no propensity score: not
# judged, rather than flagged. elig_propensity, vt-survival_explain's sensitivity, still counts them ineligible.
.flags$propensity[is.na(.elig_arm) | !.elig$ID %in% .support[[ID]]] <- NA
.flags$caliper[is.na(.flags$propensity)] <- NA
.overlap <- vt_overlap(.flags, ifelse(is.na(.elig_arm), "No arm", .elig_arm))
knitr::kable(.overlap$combinations, row.names = FALSE)
```

| flagged_by | repair | replace |
|:-----------|-------:|--------:|
| none       |    411 |     387 |
| propensity |      1 |       1 |

Table 7: Patients by the rules that flag them, in each arm. A patient
appears once, under the exact set of rules that flag them.

Code

``` r
knitr::kable(.overlap$pairs, row.names = FALSE)
```

| rules | judged | both_eligible | both_flagged | only_first | only_second | kappa |
|:---|---:|---:|---:|---:|---:|---:|
| gower vs sid | 800 | 800 | 0 | 0 | 0 | NA |
| gower vs propensity | 800 | 798 | 0 | 0 | 2 | 0 |
| gower vs caliper | 800 | 800 | 0 | 0 | 0 | NA |
| sid vs propensity | 800 | 798 | 0 | 0 | 2 | 0 |
| sid vs caliper | 800 | 800 | 0 | 0 | 0 | NA |
| propensity vs caliper | 800 | 798 | 0 | 2 | 0 | 0 |

Table 8: Agreement between each pair of rules, over the patients both
judged. Kappa is agreement beyond chance: 1 is the same patients, 0 no
more alike than chance.

### The judgment, drawn

The figures below draw what the tables count, in the forms the
virtual-twins supplements have used. Each patient-by-arm judgment is a
point or a mark: a treated patient against the other arm, a patient with
no arm against both. Out-of-distribution patients are black throughout.
A figure that needs a method not in `ELIGIBILITY` says so and draws
nothing.

Code

``` r
if (!"gower" %in% .methods) {
  cat("\"gower\" is not among the ELIGIBILITY methods, so there is no Gower distance to draw.\n")
} else {
  .g <- vt_fig_rows(.elig_rows, "gower")
  .g$judged <- factor(vt_judged(.g$arm), vt_judged(ARMS))
  .g$shown <- vt_shown(.g$ID, .g$in_distribution)
  .gl <- vt_fig_lines(.g)
  .gl$judged <- factor(vt_judged(sub("^Judged against ", "", .gl$against)), vt_judged(ARMS))
  .fig <- ggplot2::ggplot(.g, ggplot2::aes(x = distance)) +
    ggplot2::geom_density(ggplot2::aes(color = judged, fill = judged), alpha = 0.2) +
    ggplot2::geom_vline(data = .gl, ggplot2::aes(xintercept = reference, color = judged), linetype = "dashed") +
    ggplot2::scale_color_manual(values = .judged_colors, aesthetics = c("color", "fill")) +
    # The rug marks each judged patient in their own arm's color, black when this method flags them.
    ggplot2::geom_rug(ggplot2::aes(group = judged), sides = "b", color = .own_colors[as.character(.g$shown)],
                      length = grid::unit(0.04, "npc")) +
    ggplot2::labs(x = "Gower distance to the nearest patient in the arm", y = "Density", color = NULL, fill = NULL) +
    hvtiPlotR::theme_hv_manuscript(base_size = 12) +
    ggplot2::theme(legend.position = "top")
  save_figure(.fig, "vt-eligibility-gower-density")
  .fig
}
```

![](assets/58ac1b50b7cc44ada22122b83353e1b2.png)

Figure 2: Gower distance from each judged patient to their nearest
patient in the arm judged against, as a density for the patients judged
against each arm, in their own arm’s color. The dashed lines are each
arm’s cutoff; the marks along the axis are the judged patients, black
where Gower puts them out of distribution.

Code

``` r
if ("gower" %in% .methods) {
  .n <- vt_fig_counts(.g$against, .g$in_distribution)
  knitr::kable(vt_fig_keep("counts under the Gower density figure", .n), row.names = FALSE)
}
```

| Judged against | In distribution | Out of distribution | Patients |
|:---------------|----------------:|--------------------:|---------:|
| repair         |             388 |                   0 |      388 |
| replace        |             412 |                   0 |      412 |

Table 9: The figure above, counted: judged patients in and out of
distribution by Gower.

Code

``` r
if (!"isolation" %in% .methods) {
  cat("\"isolation\" is not among the ELIGIBILITY methods, so there is no isolation score to draw.\n")
} else {
  .g <- vt_fig_rows(.elig_rows, "isolation")
  .g$judged <- factor(vt_judged(.g$arm), vt_judged(ARMS))
  .g$shown <- vt_shown(.g$ID, .g$in_distribution)
  .gl <- vt_fig_lines(.g)
  .gl$judged <- factor(vt_judged(sub("^Judged against ", "", .gl$against)), vt_judged(ARMS))
  .fig <- ggplot2::ggplot(.g, ggplot2::aes(x = distance)) +
    ggplot2::geom_density(ggplot2::aes(color = judged, fill = judged), alpha = 0.2) +
    ggplot2::geom_vline(data = .gl, ggplot2::aes(xintercept = reference, color = judged), linetype = "dashed") +
    ggplot2::scale_color_manual(values = .judged_colors, aesthetics = c("color", "fill")) +
    # The rug marks each judged patient in their own arm's color, black when this method flags them.
    ggplot2::geom_rug(ggplot2::aes(group = judged), sides = "b", color = .own_colors[as.character(.g$shown)],
                      length = grid::unit(0.04, "npc")) +
    ggplot2::labs(x = "Isolation score", y = "Density", color = NULL, fill = NULL) +
    hvtiPlotR::theme_hv_manuscript(base_size = 12) +
    ggplot2::theme(legend.position = "top")
  save_figure(.fig, "vt-eligibility-isolation-density")
  .fig
}
```

    "isolation" is not among the ELIGIBILITY methods, so there is no isolation score to draw.

Code

``` r
if ("isolation" %in% .methods) {
  .n <- vt_fig_counts(.g$against, .g$in_distribution)
  knitr::kable(vt_fig_keep("counts under the isolation density figure", .n), row.names = FALSE)
}
```

Table 10: The figure above, counted: judged patients in and out of
distribution by the isolation forest.

Code

``` r
if (!all(c("gower", "isolation") %in% .methods)) {
  cat("The scatter needs both \"gower\" and \"isolation\" among the ELIGIBILITY methods.\n")
} else {
  .g <- vt_fig_rows(.elig_rows, "gower")
  .i <- vt_fig_rows(.elig_rows, "isolation")
  .gi <- merge(.g[c("ID", "against", "distance", "reference")], .i[c("ID", "against", "distance", "reference")],
               by = c("ID", "against"), suffixes = c("_gower", "_isolation"))
  .in_dist <- .per_arm$in_distribution[match(paste(.gi$ID, .gi$against), paste(.per_arm$ID, .per_arm$against))]
  .gi$in_distribution <- .in_dist
  .gi$shown <- vt_shown(.gi$ID, .in_dist)
  .gi <- .gi[order(.gi$shown == "Out of distribution"), ]
  .lines <- unique(.gi[c("against", "reference_gower", "reference_isolation")])
  .fig <- ggplot2::ggplot(.gi, ggplot2::aes(x = distance_gower, y = distance_isolation, color = shown)) +
    ggplot2::geom_point() +
    ggplot2::geom_vline(data = .lines, ggplot2::aes(xintercept = reference_gower), linetype = "dashed") +
    ggplot2::geom_hline(data = .lines, ggplot2::aes(yintercept = reference_isolation), linetype = "dashed") +
    ggplot2::facet_wrap(~against) +
    ggplot2::scale_color_manual(values = .own_colors, drop = TRUE) +
    ggplot2::labs(x = "Gower distance to the nearest patient in the arm", y = "Isolation score", color = NULL) +
    hvtiPlotR::theme_hv_manuscript(base_size = 12) +
    ggplot2::theme(legend.position = "top", aspect.ratio = 1)
  save_figure(.fig, "vt-eligibility-gower-isolation", width = 6.5, height = 4.5)
  .fig
}
```

    The scatter needs both "gower" and "isolation" among the ELIGIBILITY methods.

Code

``` r
if (all(c("gower", "isolation") %in% .methods)) {
  .n <- vt_fig_counts(.gi$against, .gi$in_distribution)
  knitr::kable(vt_fig_keep("counts under the Gower against isolation figure", .n), row.names = FALSE)
}
```

Table 11: The figure above, counted: judged patients the combined rule
(any) keeps and flags.

Code

``` r
if (!"gower" %in% .methods) {
  cat("\"gower\" is not among the ELIGIBILITY methods, so there is no Gower distance to draw.\n")
} else {
  .g <- vt_fig_rows(.elig_rows, "gower")
  .g$shown <- vt_shown(.g$ID, .g$in_distribution)
  .fig <- ggplot2::ggplot(.g, ggplot2::aes(x = against, y = distance, color = shown)) +
    # Seeded, so the jitter, and the figure, are the same on every render.
    ggplot2::geom_point(position = ggplot2::position_jitter(width = 0.2, height = 0, seed = SEED)) +
    # Each arm's cutoff across its own strip only.
    ggplot2::geom_errorbar(data = vt_fig_lines(.g), ggplot2::aes(x = against, ymin = reference, ymax = reference),
                           width = 0.6, linetype = "dashed", inherit.aes = FALSE) +
    ggplot2::scale_color_manual(values = .own_colors, drop = TRUE) +
    ggplot2::labs(x = NULL, y = "Gower distance to the nearest patient", color = NULL) +
    hvtiPlotR::theme_hv_manuscript(base_size = 12) +
    ggplot2::theme(legend.position = "top")
  save_figure(.fig, "vt-eligibility-distance-strip")
  .fig
}
```

![](assets/cbfceefe5672302b5de0d68180fe0c94.png)

Figure 3: Gower distance of each judged patient to the arm judged
against, one strip per arm, jittered sideways. The dashed line is the
arm’s cutoff; points above it are out of distribution by Gower, and
black. A patient kept is in their own arm’s color.

Code

``` r
if ("gower" %in% .methods) {
  .n <- vt_fig_counts(.g$against, .g$in_distribution)
  knitr::kable(vt_fig_keep("counts under the distance strip", .n), row.names = FALSE)
}
```

| Judged against | In distribution | Out of distribution | Patients |
|:---------------|----------------:|--------------------:|---------:|
| repair         |             388 |                   0 |      388 |
| replace        |             412 |                   0 |      412 |

Table 12: The figure above, counted: judged patients in and out of
distribution by Gower.

Code

``` r
# A pair with no observed variable in common has no Gower distance; the map
# needs every pair, so such a pair is drawn at 1, the largest Gower can be.
.mds_d <- .gower
.mds_d[is.na(.mds_d)] <- 1
.mds <- stats::cmdscale(stats::as.dist(.mds_d), k = 2L)
.mds <- data.frame(ID = rownames(.mds), dim1 = .mds[, 1L], dim2 = .mds[, 2L])
.map <- do.call(base::rbind, lapply(ARMS, function(a) {
  x <- .mds
  x$against <- paste("Judged against", a)
  v <- .per_arm[.per_arm$arm == a, ]
  x$role <- ifelse(.arm[match(x$ID, .ids)] %in% a, "Arm judged against",
                   ifelse(v$in_distribution[match(x$ID, v$ID)], "In distribution", "Out of distribution"))
  x[!is.na(x$role), , drop = FALSE]
}))
.map$against <- factor(.map$against, paste("Judged against", ARMS))
.map$role <- factor(.map$role, c("Arm judged against", "In distribution", "Out of distribution"))
.map$shown <- vt_shown(.map$ID, .map$role != "Out of distribution")
.map$reference <- .map$role == "Arm judged against"
# Drawn in that order, so the flagged patients sit on top.
.map <- .map[order(.map$role), , drop = FALSE]
.fig <- ggplot2::ggplot(.map, ggplot2::aes(x = dim1, y = dim2, color = shown, alpha = reference)) +
  ggplot2::geom_point(size = 1.2) +
  ggplot2::facet_wrap(~against) +
  ggplot2::scale_color_manual(values = .own_colors, drop = TRUE) +
  ggplot2::scale_alpha_manual(values = c(`TRUE` = 0.2, `FALSE` = 1), guide = "none") +
  ggplot2::labs(x = "Dimension 1", y = "Dimension 2", color = NULL) +
  hvtiPlotR::theme_hv_manuscript(base_size = 12) +
  ggplot2::theme(legend.position = "top", aspect.ratio = 1)
save_figure(.fig, "vt-eligibility-mds", width = 6.5, height = 4.5)
.fig
```

![](assets/59a3102192b8ec3cd6152ba2df945666.png)

Figure 4: A map of the cohort: classical multidimensional scaling of the
Gower distance over the eligibility variables, two dimensions. Each
patient is in their own arm’s color. In each panel the arm judged
against is faded, and the patients judged against it are drawn full,
black when the combined rule puts them out of distribution for that arm.
Nearness on the map is approximate: two dimensions cannot hold every
distance.

Code

``` r
.judged_map <- .map[!.map$reference, , drop = FALSE]
.n <- vt_fig_counts(.judged_map$against, .judged_map$role == "In distribution")
knitr::kable(vt_fig_keep("counts under the map", .n), row.names = FALSE)
```

| Judged against | In distribution | Out of distribution | Patients |
|:---------------|----------------:|--------------------:|---------:|
| repair         |             388 |                   0 |      388 |
| replace        |             412 |                   0 |      412 |

Table 13: The figure above, counted: judged patients the combined rule
(any) keeps and flags.

Code

``` r
.ps_plot <- .support[c(ARM, "prob_t")]
.ps_plot$matched <- as.integer(.support$weak_caliper %in% FALSE)
# hv_mirror_hist() draws the first of group_levels above the axis, so ARMS[1], whose chance the score is, sits on top.
# Every patient is drawn white behind the matched patients in the arm's color.
.ps_colors <- stats::setNames(hvtiPlotR::hv_group_palette(ARMS), ARMS)
.fig <- plot(hvtiPlotR::hv_mirror_hist(.ps_plot, score_col = "prob_t", group_col = ARM, match_col = "matched",
                                       group_levels = ARMS, group_labels = ARMS)) +
  ggplot2::scale_fill_manual(values = c(before_g0 = "white", before_g1 = "white", matched_g0 = .ps_colors[[ARMS[1]]],
                                        matched_g1 = .ps_colors[[ARMS[2]]])) +
  ggplot2::annotate("text", x = 0, y = c(Inf, -Inf), label = ARMS, hjust = 0, vjust = c(1.5, -0.5)) +
  ggplot2::labs(x = paste0("Propensity score: chance of ", ARMS[1], " (%)"), y = "Patients") +
  hvtiPlotR::theme_hv_manuscript(base_size = 12)
save_figure(.fig, "vt-eligibility-propensity")
.fig
```

![](assets/6c249ac7ec5362dfbae8448981fb9aa9.png)

Figure 5: For comparison only, not part of the eligibility rule: each
patient’s propensity score, the modeled chance of the first arm given
the eligibility variables, the first arm above the axis and the second
below. The outlined bars are every patient; the filled part, those with
a patient in the other arm within the matching caliper, 0.2 standard
deviations of the logit score.

Code

``` r
# Patients with an arm and a propensity score: those the figure draws.
.ps_n <- .support[!is.na(.support$prob_t), , drop = FALSE]
knitr::kable(vt_fig_keep("counts under the propensity figure", data.frame(
  Arm = ARMS,
  Patients = vapply(ARMS, function(a) sum(.ps_n[[ARM]] == a), integer(1L)),
  `Match within the caliper` = vapply(ARMS, function(a) sum(.ps_n[[ARM]] == a & .ps_n$weak_caliper %in% FALSE), integer(1L)),
  `No match within the caliper` = vapply(ARMS, function(a) sum(.ps_n[[ARM]] == a & .ps_n$weak_caliper %in% TRUE), integer(1L)),
  `Outside common support` = vapply(ARMS, function(a) sum(.ps_n[[ARM]] == a & .ps_n$weak_common %in% TRUE), integer(1L)),
  check.names = FALSE
)), row.names = FALSE)
```

| Arm | Patients | Match within the caliper | No match within the caliper | Outside common support |
|:---|---:|---:|---:|---:|
| repair | 412 | 412 | 0 | 1 |
| replace | 388 | 388 | 0 | 1 |

Table 14: The figure above, counted, for comparison only: patients with
and without a match within the caliper, and outside the range both arms
occupy.

Code

``` r
if (is.null(KEY_VARS)) {
  cat("KEY_VARS is NULL, so no covariate is drawn.\n")
} else {
  .missing <- setdiff(KEY_VARS, names(.d_read))
  if (length(.missing)) {
    stop("KEY_VARS not in the data: ", paste(.missing, collapse = ", "), ".",
         hvtiRtemplates:::.column_case_hint(.missing, names(.d_read)), call. = FALSE)
  }
  .kv <- .d_read[!.no_arm, c(ARM, KEY_VARS), drop = FALSE]
  .kv[[ARM]] <- factor(.kv[[ARM]], ARMS)
  .num <- KEY_VARS[vapply(.kv[KEY_VARS], function(x) is.numeric(x) && !all(stats::na.omit(x) %in% c(0, 1)), logical(1L))]
  .lev <- setdiff(KEY_VARS, .num)
  .kcol <- .own_colors[ARMS]
  if (length(.num)) {
    .long <- do.call(base::rbind, lapply(.num, function(v) data.frame(arm = .kv[[ARM]], variable = v, value = .kv[[v]])))
    .fig <- ggplot2::ggplot(.long[!is.na(.long$value), ], ggplot2::aes(x = value, color = arm, fill = arm)) +
      ggplot2::geom_density(alpha = 0.2) +
      ggplot2::facet_wrap(~variable, scales = "free") +
      ggplot2::scale_color_manual(values = .kcol) + ggplot2::scale_fill_manual(values = .kcol) +
      ggplot2::labs(x = NULL, y = "Density", color = "Arm", fill = "Arm") +
      hvtiPlotR::theme_hv_manuscript(base_size = 12) +
      ggplot2::theme(legend.position = "top")
    save_figure(.fig, "vt-eligibility-key-vars", width = 6.5, height = 2 + 2.5 * ceiling(length(.num) / 3))
    print(.fig)
  }
  if (length(.lev)) {
    .long <- do.call(base::rbind, lapply(.lev, function(v) {
      x <- data.frame(arm = .kv[[ARM]], variable = v, value = as.character(.kv[[v]]))
      x <- x[!is.na(x$value), , drop = FALSE]
      tab <- as.data.frame(prop.table(table(arm = x$arm, value = x$value), 1L), responseName = "share")
      tab$variable <- v
      tab
    }))
    .fig <- ggplot2::ggplot(.long, ggplot2::aes(x = value, y = share, fill = arm)) +
      ggplot2::geom_col(position = "dodge") +
      ggplot2::facet_wrap(~variable, scales = "free_x") +
      ggplot2::scale_fill_manual(values = .kcol) +
      ggplot2::scale_y_continuous(labels = function(x) paste0(round(100 * x), "%")) +
      ggplot2::labs(x = NULL, y = "Share of the arm", fill = "Arm") +
      hvtiPlotR::theme_hv_manuscript(base_size = 12) +
      ggplot2::theme(legend.position = "top")
    save_figure(.fig, "vt-eligibility-key-levels", width = 6.5, height = 2 + 2.5 * ceiling(length(.lev) / 3))
    print(.fig)
  }
}
```

![](assets/8c18714b4c19cc9a31a1fa416d3cd8ea.png)

Figure 6: The covariates named in KEY_VARS, by arm: a density for each
number, the share at each level for each factor.

Code

``` r
# The patients the covariates above are drawn for, by the combined rule's verdict.
if (!is.null(KEY_VARS)) {
  .kv_arm <- vt_own(.elig$ID)
  knitr::kable(vt_fig_keep("counts under the covariate figures", data.frame(
    Arm = ARMS,
    Eligible = vapply(ARMS, function(a) sum(.kv_arm == a & .elig$elig), integer(1L)),
    Flagged = vapply(ARMS, function(a) sum(.kv_arm == a & !.elig$elig), integer(1L)),
    Patients = vapply(ARMS, function(a) sum(.kv_arm == a), integer(1L))
  )), row.names = FALSE)
}
```

| Arm     | Eligible | Flagged | Patients |
|:--------|---------:|--------:|---------:|
| repair  |      412 |       0 |      412 |
| replace |      388 |       0 |      388 |

Table 15: The patients the covariates above are drawn for, by the
combined rule (any).

Code

``` r
# Flags what a reader could learn about one patient, by column and count. It changes no number.
# What this report counts: patients by arm, the patients each method flags against each arm, and the
# patients under each set of flagging rules, and every table under a figure. It runs after the last of those
# tables, so it reads them all. The rows behind them stay in elig.rds.
cat(hvtiRtemplates:::.identifiability_notice(rbind(
  hvtiRtemplates:::.identifiability_counts(.counts$Patients, "patients by arm"),
  hvtiRtemplates:::.identifiability_counts(.ood_counts, "out of distribution, by method and arm"),
  hvtiRtemplates:::.identifiability_counts(as.matrix(.overlap$combinations[-1L]), "patients by the rules that flag them"),
  do.call(base::rbind, lapply(ls(.fig_counts), function(n) {
    x <- get(n, envir = .fig_counts)
    hvtiRtemplates:::.identifiability_counts(as.matrix(x[vapply(x, is.numeric, NA)]), n)
  }))
)))
```

WarningBefore this goes in a manuscript

A number published from this report can point to one patient: a count of
3, an age of 94, the one longest follow-up. The checks below found such
numbers here. Nothing has been changed. For each, decide whether to
publish it as it is, round or group it, or leave it out.

- 2 cells of `patients by the rules that flag them` hold fewer than 5
  patients. A count that small lets a reader who knows one patient’s
  details find that patient in the table. Combine levels so each cell
  holds 5 or more, or decide that the count can be shown.
- 2 cells of `counts under the propensity figure` hold fewer than 5
  patients. A count that small lets a reader who knows one patient’s
  details find that patient in the table. Combine levels so each cell
  holds 5 or more, or decide that the count can be shown.

## Handoff

Code

``` r
# The product of this job, and what vt-survival_fit reads by ELIG_SET, in one file so its
# parts cannot drift apart. It holds no outcome and assumes no outcome model: any
# job that compares the arms can read `decision`. `decision` is each patient's
# combined verdict (`elig`) beside each rule's (`elig_<rule>`); `arm` is the arm
# every patient read was in, so a reader can check it puts them in the same one.
elig_handoff <- hvtiRtemplates:::.attach_handoff_lineage(
  list(rows = .elig_rows, decision = .elig, arm = data.frame(ID = .ids, arm = .arm),
       methods = .methods, combine = COMBINE, gower_reference = GOWER_REFERENCE, sid_set = SID_SET,
       ordinal = ORDINAL, variables = .elig_vars, sid_variables = .sid_vars,
       isolation = list(cutoff = ISOLATION_CUTOFF, sensitivity = .iso_sens),
       impute_ood = list(cutoff = IMPUTE_OOD_CUTOFF, sensitivity = .imputeood_sens),
       outpro = list(cutoff = OUTPRO_CUTOFF, sensitivity = .outpro_sens), age_cap = AGE_CAP,
       outside_range = .outside, ps_support = .support[c(ID, ARM, "prob_t", "weak_common", "weak_caliper")], ps_caliper = .caliper,
       settings = list(id = ID, id_key = hvtiRtemplates:::.id_key_fingerprint(.id_key), arm = ARM, arms = ARMS,
                       no_arm = NO_ARM, seed = SEED, ps_ntree = PS_NTREE, vp_set = VP_SET,
                       imputation = IMPUTATION, imputation_use = IMPUTATION_USE,
                       imputation_m = if (!is.null(IMPUTATION)) .m,
                       # Everything read_job_data() was given, so a reader can check it read the same patients.
                       read = list(dataset = DATASET, analysis_set = ANALYSIS_SET, where = WHERE, key = KEY,
                                   join = JOIN, join_vars = JOIN_VARS, reduce = REDUCE, join_key = JOIN_KEY))),
  # .provenance_data already holds the vp and sid sets' data lineage (appended
  # where each was read); their handoff records go in as artifacts.
  data = .provenance_data,
  artifacts = c(list(), if (!is.null(.vp_read)) c(.vp_read$lineage$artifacts, list(.vp_read$record)),
                if (!is.null(.sid_read)) c(.sid_read$lineage$artifacts, list(.sid_read$record))),
  selection = attr(job_data$record, "selection")
)
saveRDS(elig_handoff, set_path("estimates", "elig.rds"))
```

Code

``` r
# Only with EXPORT_IDS <- TRUE: each judged patient's study ID, arm and verdicts,
# for an outcome model this study does not run, such as a collaborator's. Built
# here, from the map tbl-data took before the ID was digested, so the data are
# not read twice. It stops, writing nothing, when a verdict does not match
# exactly one ID or when the key differs from the one elig.rds was saved under.
vt_export_ids <- function(decision, id_map, arm, id, arm_col, methods, key_fingerprint, saved_fingerprint, path) {
  if (tolower(id) %in% hvtiRtemplates:::.job_identifier_names) {
    stop("EXPORT_IDS writes the ID, and ID is ", id, ", a medical record number. Name a study ID ",
         "(ccfid, ccfidu or the study's own) in ID, or leave EXPORT_IDS FALSE.", call. = FALSE)
  }
  if (!identical(key_fingerprint, saved_fingerprint)) {
    stop("The study's ID key differs from the one elig.rds was saved under; nothing was written.", call. = FALSE)
  }
  id_map <- unique(id_map)
  hits <- vapply(decision$ID, function(x) sum(id_map$digest == x), integer(1L))
  if (any(hits != 1L)) {
    stop(sum(hits != 1L), " of ", nrow(decision), " judged patients did not match exactly one ", id,
         "; nothing was written.", call. = FALSE)
  }
  out <- data.frame(id_map$raw[match(decision$ID, id_map$digest)], arm[match(decision$ID, arm$ID), "arm"],
                    decision[c("elig", paste0("elig_", methods))])
  names(out)[1:2] <- c(id, arm_col)
  out <- out[order(out[[arm_col]], out[[id]], na.last = TRUE), , drop = FALSE]
  utils::write.csv(out, path, row.names = FALSE)
  invisible(out)
}
if (isTRUE(EXPORT_IDS)) {
  .ids_out <- vt_export_ids(.elig, .id_map, elig_handoff$arm, ID, ARM, .methods,
                            hvtiRtemplates:::.id_key_fingerprint(.id_key),
                            readRDS(set_path("estimates", "elig.rds"))$settings$id_key,
                            set_path("estimates", "eligibility-ids.csv"))
  cat("::: {.callout-warning}\n`eligibility-ids.csv`, beside `elig.rds`, holds ", nrow(.ids_out), " patients' real ",
      "study IDs. It stays in this study's folder; send it only through an approved channel, never as an email ",
      "attachment or on a drive outside the study.\n:::\n", sep = "")
  rm(.ids_out)
}
# The map from digest to ID is used by nothing below; no later object holds it.
rm(.id_map)
```

## About this run

| Group | Item | Value |
|:---|:---|:---|
| Run | Started | 2026-12-18 15:23:54 EST |
|  | Ended | 2026-12-18 15:24:00 EST |
|  | Duration | 6 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Identifiability | small: `patients by the rules that flag them` | 2 |
|  | small: `counts under the propensity figure` | 2 |
| Job | File | vt.eligibility.eligible.vt.qmd |
|  | Template | vt.eligibility |
|  | Subject | eligible |
|  | Type | vt |
|  | hvtiRtemplates | 1.7.7 |
| Dataset `built` | Version file | built_20261218.parquet |
|  | Version date | 2026-12-18 |
|  | Source file | built.rds |
|  | Rows kept | 800 rows on 800 patients |
|  | WHERE | none |
|  | sha256 | d99147a5c095 |
|  | Manifest | current |
| Reproducibility | Seed | 1024 |
|  | renv | not active |
|  | Packages | randomForestSRC 3.10.0, cluster 2.1.8.3, hvtiRpropensity 1.0.0, hvtiPlotR 2.8.29, hvtiRutilities 1.5.33 |
