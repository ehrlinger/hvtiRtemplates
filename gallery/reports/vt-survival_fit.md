# Virtual twins: fit

# Virtual twins: fit

Published

2026-12-18 15:24

Gallery job on the synthetic cohort: mitral repair against replacement,
and freedom from reintervention to eight years.

A `vt-survival_fit` job builds virtual twins. A forest is grown on each
arm alone, and every patient is then predicted under **both** arms: the
arm they received and the one they did not. That gives each patient two
predicted survival curves, one per arm. The difference in restricted
mean survival time (RMST) to `HORIZON` between the two curves is the
patient’s estimated effect of the treatment.

A patient’s twin curve for the arm they did not receive is an
extrapolation from patients who did. Where no such patients resemble
them, the prediction says nothing. Which patients have comparable
patients in the other arm is judged before this job, by a
`vt-eligibility` job, and read here from its set (`ELIG_SET`).

This template is **in flight**: it is built from one study, and a second
study running it through to `vt-survival_explain` is what moves it to
shipped.

Code

``` r
SUBJECT <- "reint"
TYPE    <- "vt"
.in <- knitr::current_input(dir = TRUE)
suppressPackageStartupMessages({
  library(randomForestSRC)
  library(hvtiRpropensity)
  library(hvtiPlotR)
  library(hvtiRutilities)
})
# One thread, so a fit reproduces from machine to machine. Left unset,
# randomForestSRC runs on every core its OpenMP build can see, and the forests
# changed with the thread count with every seed held fixed.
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
# 2.8.20 for hv_group_palette(), which colors the observed-against-expected figure, and
# 2.8.23 for hv_rmst_curves(facet_col =, arm_col =).
if (utils::packageVersion("hvtiPlotR") < "2.8.29") {
  stop("This job needs hvtiPlotR >= 2.8.29 (the package floor) for hv_group_palette() and hv_rmst_curves(facet_col =); ",
       utils::packageVersion("hvtiPlotR"),
       " is installed.\nUpdate it, then re-render.", call. = FALSE)
}
# The study root is the nearest directory above this file holding _study.yml,
# so the job renders the same from the Render button, quarto render, or
# render_job(), at any depth, with no path in this document to edit.
# Without the guard in .job_setup(), an unedited job renders green over a
# meaningless analysis. Here that is a fit of the template's placeholder
# arms and outcome, whose tables look exactly like a result.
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
# when none is; this job models one row per ID, so a repeated ID stops it.
KEY <- NULL

# Optional, and needs no edit: NULL reads the cohort alone. To join one
# registered ancillary dataset (labs, echoes), name it in JOIN. The cohort
# above decides the patients, one row each; the joined records of other
# patients are dropped and counted in the data table.
#   JOIN_VARS: the cohort columns each joined row carries; NULL carries all.
#   REDUCE: NULL keeps a row per joined record; list(rule = "first", by = "date")
#     keeps one row per patient. This job models one row per
#     patient, so a long JOIN without REDUCE stops here.
#   JOIN_KEY: overrides the joined dataset's registered key.
JOIN <- NULL
JOIN_VARS <- NULL
REDUCE <- NULL
JOIN_KEY <- NULL
# Demo: the outcome, follow-up time and its 0/1 event. A cohort with no outcome
# yet, or whose outcomes someone else will model, needs the vt-eligibility job alone.
TIME <- "iv_reint"
STATUS <- "reint"
ARM <- "mv_procedure"
# Demo: the two arms, in the order the difference is taken: a positive diff
# favors ARMS[1].
ARMS <- c("repair", "replace")
# Demo: rows that received neither arm are predicted under both and fit by
# neither. NULL treats a missing ARM as no arm; a vector of levels names them.
NO_ARM <- NULL
# Demo: a vp-fit set ("<subject>-<type>") whose selected set the forests use,
# or NULL to use PREDICTORS. The screen must not have seen the arm: that is what
# makes it treatment-blind, and this job checks it.
VP_SET <- NULL
PREDICTORS <- c("age", "female", "bmi", "hx_chf", "hx_dm", "nyha_pr", "lvef", "creat_pr", "lvedd", "lvesd", "la_diam", "rvsp", "e_e")
# Demo: anything measured after the treatment decision. A screen does not know
# when a variable was measured, and a later procedure flag predicts the outcome
# because it is part of the path to it.
EXCLUDE <- character()
# Demo: the vt-eligibility set ("<subject>-<type>") that judged these patients.
# Render that job first. Every patient this job models must be in it, in the same
# arm; its methods, rule, variables and AGE_CAP are this job's eligibility.
ELIG_SET <- "eligible-vt"
# Demo: the fewest events per candidate feature an arm's forest may have before
# the report is marked draft (a final render stops). 20 is a guess, the low end
# of a 20 to 30 rule of thumb with no study behind it; 0 reports the ratio only.
MIN_EVENTS_PER_FEATURE <- 0
# Demo: "na.impute" imputes missing predictors inside each forest; "na.omit"
# drops the patient. The outcome is required either way.
NA_ACTION <- "na.impute"
# Demo: for stacked multiple imputations, the column numbering them. This
# release uses one completed dataset, IMPUTATION_USE; pooling is not done.
IMPUTATION <- NULL
IMPUTATION_USE <- 1
# Demo: the RMST horizon, in TIME's units. Keep it inside the follow-up of both
# arms; past the last follow-up every curve is cut at the same place and the
# difference means nothing. This job stops if it is not.
HORIZON <- 8
# The observed-against-expected test follows each patient to TAU at most. NULL
# takes the lower of the two arms' longest follow-up times, the furthest both
# forests have data for; past it a forest's cumulative hazard is held at its last step.
TAU <- NULL
# Demo: the level of the observed-against-expected interval. 95% because the
#       test's p-value is read against 0.05, and a reader takes an interval
#       beside a p-value for 95%. The Kaplan-Meier above is 70%, and the one
#       drawn against the expected curve is always 95%; the level is printed
#       beside every interval either way.
TEST_LEVEL <- 0.95
# How many patients' curves the spaghetti figure draws per panel. More than
# that are thinned to patients spaced evenly through the ranking of predicted
# survival, so the drawn lines keep the cohort's spread and need no seed.
SPAGHETTI_N <- 200
NTREE <- 500
NSPLIT <- 8
SEED <- 1024                                # Demo: part of every cache key.
# Set TRUE after changing a choice above. A cache whose inputs changed stops the
# render instead of returning the old result; TRUE recomputes only the caches
# that are out of date.
REFIT <- FALSE

# Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher);
# options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package.
# SAVE_FIGURES <- FALSE saves none; FIGURES keeps only the figures whose names
# start with one of its entries, e.g. FIGURES <- c("vt-fit-km"). The names are the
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
  cat("This job uses imputation ", IMPUTATION_USE, " of ", .m, ". The forests are not pooled across imputations.\n",
      sep = "")
}
# read_job_data() matches ID case-insensitively and falls back from ccfid to an
# MRN, without changing ID here. Take the name it resolved.
ID <- attr(job_data$record, "selection")$id
# This job saves one row per patient (vt.rds), and a sid set joins on it. No
# saved artifact holds a raw identifier, an MRN least of all (#203), so the ID
# is replaced here by its digest under the study's key, the form a sid set
# saves too. Everything below, and everything saved, carries only the digest.
.id_key <- hvtiRtemplates:::.study_id_key(.root)
d[[ID]] <- hvtiRtemplates:::.id_digest(d[[ID]], .id_key)
.no_arm <- if (is.null(NO_ARM)) is.na(d[[ARM]]) else d[[ARM]] %in% NO_ARM
.treated <- d[[ARM]] %in% ARMS
.other <- !.no_arm & !.treated
if (any(.other)) {
  stop(sum(.other), " row(s) have an ARM that is neither in ARMS nor NO_ARM: ",
       paste(unique(d[[ARM]][.other]), collapse = ", "), ".", call. = FALSE)
}
# Arms are names, never positions. A numeric ARM (0 and 1) would otherwise index
# the lists of forests by position, so ARMS and the arm column become text once,
# here, and every list below is keyed by that text. A missing arm stays NA.
ARMS <- as.character(ARMS)
d[[ARM]] <- as.character(d[[ARM]])
if (is.null(TIME) || is.null(STATUS)) {
  stop("vt-survival_fit needs the outcome in TIME and STATUS. Eligibility with no outcome is the vt-eligibility job; ",
       "upgrade_job() turns an eligibility-only vt-survival_fit job into one.", call. = FALSE)
}
.no_outcome <- .treated & (is.na(d[[TIME]]) | is.na(d[[STATUS]]))
if (any(.no_outcome)) {
  stop(sum(.no_outcome), " treated patient(s) have no outcome. A forest cannot learn from them, and imputing one ",
       "would invent follow-up. Resolve them in the dataset build.", call. = FALSE)
}
if (!all(d[[STATUS]][.treated] %in% c(0, 1))) stop(STATUS, " must be coded 0 and 1.", call. = FALSE)
NA_ACTION <- match.arg(NA_ACTION, c("na.impute", "na.omit"))
# Run again after na.omit drops patients (predictors chunk): the guard must hold for the patients the forests see.
.arm_counts <- function(d, when = "") {
  counts <- do.call(base::rbind, lapply(ARMS, function(a) {
    i <- d[[ARM]] %in% a
    data.frame(Arm = a, Patients = sum(i), Events = sum(d[[STATUS]][i] == 1, na.rm = TRUE))
  }))
  thin <- counts$Patients < 2 | counts$Events < 1
  if (any(thin)) {
    stop("Each arm needs at least 2 treated patients and 1 event", when, "; ",
         paste0(counts$Arm[thin], " has ", counts$Patients[thin], " patient(s) and ", counts$Events[thin], " event(s)",
                collapse = "; "), ".", call. = FALSE)
  }
  counts
}
.counts <- .arm_counts(d)
.counts <- base::rbind(.counts, data.frame(Arm = "No arm", Patients = sum(.no_arm), Events = NA_integer_))
knitr::kable(.counts)
```

| Data                |                                          |
|:--------------------|:-----------------------------------------|
| Source              | dataset `built` (built_20261218.parquet) |
| Rows read           | 800                                      |
| ID                  | `patient_id`                             |
| Identifiers dropped | none                                     |
| Rows kept           | 800 rows on 800 patients                 |

| Arm     | Patients | Events |
|:--------|---------:|-------:|
| repair  |      412 |     72 |
| replace |      388 |     57 |
| No arm  |        0 |     NA |

Table 1: The data this job read

Code

``` r
# The eligibility set this job's patients were judged in. Read, never recomputed,
# and refused when it cannot be the judgment of these patients: digested under
# another study key, read from other data, or putting a patient in another arm.
if (is.null(ELIG_SET)) stop("Name the vt-eligibility set in ELIG_SET; render that job first.", call. = FALSE)
.elig_path <- file.path(dirname(dirname(set_path("estimates", "vt.rds"))), ELIG_SET, "elig.rds")
if (!file.exists(.elig_path)) {
  stop("No eligibility set at ", .elig_path, ". Render the vt-eligibility job first.", call. = FALSE)
}
.elig_read <- hvtiRtemplates:::.read_handoff(.elig_path, "eligibility", .cfg, "the vt-eligibility job")
.elig_set <- .elig_read$value
if (!identical(.elig_set$settings$id_key, hvtiRtemplates:::.id_key_fingerprint(.id_key))) {
  stop("The eligibility set ", ELIG_SET, " was digested under a different study key. Re-render it.", call. = FALSE)
}
# A stacked imputed file holds every completed dataset under one hash, so the hash check below cannot tell
# imputation 1 from imputation 2: compare the completed dataset itself, or the flags were judged on other values.
.imp_set <- .elig_set$settings[c("imputation", "imputation_use")]
.imp_now <- list(imputation = IMPUTATION, imputation_use = if (!is.null(IMPUTATION)) IMPUTATION_USE)
if (is.null(.imp_set$imputation)) .imp_set$imputation_use <- NULL
if (!identical(.imp_set$imputation, .imp_now$imputation) ||
      !identical(as.character(.imp_set$imputation_use), as.character(.imp_now$imputation_use))) {
  .imp_say <- function(x) if (is.null(x$imputation)) "no imputation" else paste0(x$imputation, " = ", x$imputation_use)
  stop("The eligibility set ", ELIG_SET, " was judged on ", .imp_say(.imp_set), ", and this job reads ",
       .imp_say(.imp_now), ". Set IMPUTATION and IMPUTATION_USE alike in both jobs.", call. = FALSE)
}
.sha_now <- c(job_data$provenance$sha256, job_data$provenance_join$sha256)
.sha_set <- unlist(lapply(.elig_read$lineage$data, function(x) x$sha256))
if (length(setdiff(.sha_now, .sha_set))) {
  stop("The data this job read are not the data ", ELIG_SET, " judged. Re-render the vt-eligibility job.", call. = FALSE)
}
.provenance_data <- c(.provenance_data, .elig_read$lineage$data)
.set_arm <- .elig_set$arm$arm[match(d[[ID]], .elig_set$arm$ID)]
.absent <- !d[[ID]] %in% .elig_set$decision$ID
if (any(.absent)) {
  stop(sum(.absent), " patient(s) this job models are not in the eligibility set ", ELIG_SET,
       ". Judge the same cohort there (its DATASET, ANALYSIS_SET and WHERE).", call. = FALSE)
}
.moved <- !(is.na(.set_arm) & .no_arm) & !(!is.na(.set_arm) & !.no_arm & .set_arm == d[[ARM]])
if (any(.moved)) {
  stop(sum(.moved), " patient(s) are in another arm in the eligibility set ", ELIG_SET, " than here. ",
       "Check ARM, ARMS and NO_ARM in both jobs.", call. = FALSE)
}
.unmodeled <- sum(!.elig_set$decision$ID %in% d[[ID]])
cat("Eligibility from ", ELIG_SET, ": ", paste(.elig_set$methods, collapse = ", "), " combined by \"", .elig_set$combine,
    "\", on ", paste(.elig_set$variables, collapse = ", "), ".",
    if (.unmodeled) paste0(" The set judged ", .unmodeled, " patient(s) this job does not model."), "\n", sep = "")
```

    Eligibility from eligible-vt: gower, sid combined by "any", on age, female, bmi, hx_chf, hx_dm, nyha_pr, lvef, creat_pr, lvedd, lvesd, la_diam, rvsp, e_e.

## Predictors

Code

``` r
.vp_read <- NULL
if (!is.null(VP_SET)) {
  .vp_path <- file.path(dirname(dirname(set_path("estimates", "vt.rds"))), VP_SET, "vp.rds")
  if (!file.exists(.vp_path)) stop("No vp-fit screen at ", .vp_path, ". Render that job first.", call. = FALSE)
  .vp_read <- hvtiRtemplates:::.read_handoff(.vp_path, "screen", .cfg, "the vp-fit job")
  if (tolower(ARM) %in% tolower(.vp_read$value$coverage$variable)) {
    stop("The screen in ", VP_SET, " was given ", ARM, " as a candidate, so it is not treatment-blind. ",
         "Re-run vp-fit without the arm.", call. = FALSE)
  }
  .predictors <- .vp_read$value$selected
  .provenance_data <- c(.provenance_data, .vp_read$lineage$data)
} else {
  .predictors <- PREDICTORS
}
.predictors <- setdiff(.predictors, EXCLUDE)
.leaks <- intersect(tolower(.predictors), tolower(c(ARM, TIME, STATUS, ID)))
if (length(.leaks)) {
  stop("PREDICTORS (or the screen) includes the arm, outcome or ID: ", paste(.leaks, collapse = ", "), ".",
       call. = FALSE)
}
.missing <- setdiff(.predictors, names(d))
if (length(.missing)) {
  stop("Not in the data this job read: ", paste(.missing, collapse = ", "), ".",
       hvtiRtemplates:::.column_case_hint(.missing, names(d)),
       call. = FALSE)
}
if (!length(.predictors)) stop("No predictors are left after EXCLUDE.", call. = FALSE)
# The eligibility set's age cap, when it had one: the forests see the ages it judged,
# and vt-survival_explain caps the age it re-reads by the same number (eligibility$age_cap).
.age_cap <- .elig_set$age_cap
if (!is.null(.age_cap) && names(.age_cap) %in% names(d)) {
  .age <- names(.age_cap)
  .capped <- !is.na(d[[.age]]) & d[[.age]] > .age_cap
  cat(sum(.capped), " patient(s) with ", .age, " above ", .age_cap, " capped at ", .age_cap,
      " (the eligibility set's AGE_CAP), in every arm.\n", sep = "")
  d[[.age]] <- pmin(d[[.age]], unname(.age_cap))
}
.chr <- .predictors[vapply(d[.predictors], is.character, logical(1L))]
d[.chr] <- lapply(d[.chr], factor)
if (NA_ACTION == "na.omit") {
  .kept <- stats::complete.cases(d[.predictors])
  cat(sum(!.kept), "patient(s) missing a predictor were dropped (NA_ACTION = \"na.omit\").\n")
  d <- d[.kept, , drop = FALSE]
  invisible(.arm_counts(d, " after NA_ACTION = \"na.omit\" dropped patients"))
  .no_arm <- .no_arm[.kept]
  .treated <- .treated[.kept]
}
d <- d[, c(ID, ARM, TIME, STATUS, .predictors), drop = FALSE]
cat("Predictors:", paste(.predictors, collapse = ", "), "\n")
```

    Predictors: age, female, bmi, hx_chf, hx_dm, nyha_pr, lvef, creat_pr, lvedd, lvesd, la_diam, rvsp, e_e 

Code

``` r
# Each arm's forest is grown on that arm alone, so each arm's events are what its splits have.
.epf <- hvtiRtemplates:::.check_events_per_feature(
  vapply(ARMS, function(a) sum(d[[STATUS]][d[[ARM]] %in% a & .treated] == 1), numeric(1L)),
  length(.predictors), MIN_EVENTS_PER_FEATURE
)
cat("Events per candidate feature:",
    paste0(.epf$group, " ", .epf$events_per_feature, " (", .epf$events, " events)", collapse = "; "), "\n")
```

    Events per candidate feature: repair 5.5 (72 events); replace 4.4 (57 events) 

## The observed outcome

What happened in each arm, before any model: Kaplan-Meier, with 70%
confidence limits (about one standard error). The twins below predict
each patient under both arms, so this is the check that each arm’s
follow-up reaches the horizon with patients still at risk. An arm with
few at risk at `HORIZON` carries a twin curve there that rests on little
data.

Code

``` r
.km_data <- d[.treated, c(TIME, STATUS, ARM), drop = FALSE]
.km_data[[ARM]] <- factor(.km_data[[ARM]], levels = ARMS)
.km_data[[STATUS]] <- as.integer(.km_data[[STATUS]])
.km_times <- sort(unique(c(pretty(c(0, max(.km_data[[TIME]]))), HORIZON)))
.km <- hvtiPlotR::hv_survival(.km_data, time_col = TIME, event_col = STATUS, group_col = ARM, conf_level = 0.70,
                              report_times = .km_times)
.km_at <- .km$tables$report[.km$tables$report$report_time == HORIZON, , drop = FALSE]
# The number at risk comes from the risk table the figure draws, so table and figure agree; the report
# table's own n.risk is survfit's, counted just before the time, and can differ by a patient.
.km_risk <- .km$tables$risk[.km$tables$risk$report_time == HORIZON, , drop = FALSE]
.km_tbl <- do.call(base::rbind, lapply(ARMS, function(a) {
  x <- .km_data[.km_data[[ARM]] == a, , drop = FALSE]
  h <- .km_at[as.character(.km_at$strata) == a, , drop = FALSE]
  k <- .km_risk$n.risk[as.character(.km_risk$strata) == a]
  data.frame(arm = a, patients = nrow(x), events = sum(x[[STATUS]] == 1L), last_follow_up = max(x[[TIME]]),
             at_risk = if (length(k)) k else 0L, survival = if (nrow(h)) h$surv else NA_real_,
             lower = if (nrow(h)) h$lower else NA_real_, upper = if (nrow(h)) h$upper else NA_real_)
}))
names(.km_tbl)[5:8] <- paste0(c("at_risk", "survival", "lower", "upper"), "_", HORIZON)
knitr::kable(.km_tbl, digits = 3, row.names = FALSE)
```

| arm     | patients | events | last_follow_up | at_risk_8 | survival_8 | lower_8 | upper_8 |
|:--------|---------:|-------:|---------------:|----------:|-----------:|--------:|--------:|
| repair  |      412 |     72 |         34.426 |       168 |      0.818 |   0.793 |   0.840 |
| replace |      388 |     57 |         30.877 |       147 |      0.855 |   0.829 |   0.877 |

Table 2: Each arm’s observed outcome: patients, events, and Kaplan-Meier
survival at the horizon with 70% confidence limits

Code

``` r
.fig <- plot(.km) +
  ggplot2::geom_vline(xintercept = HORIZON, linetype = "dashed") +
  ggplot2::labs(x = "Time", y = "Survival (%)", color = "Arm", fill = "Arm") +
  hvtiPlotR::theme_hv_manuscript(base_size = 12) +
  # The house theme drops the legend; two arms need it to tell the curves apart.
  ggplot2::theme(legend.position = "top")
.fig <- hvtiPlotR::hv_atrisk_compose(.fig, hvtiPlotR::hv_atrisk(.km))
save_figure(.fig, "vt-fit-km", height = 5)
.fig
```

![](assets/214504ee434ed5ad81cb324958738553.png)

Figure 1: Kaplan-Meier survival in each arm, with 70% confidence limits
and the numbers at risk. The dashed line is the RMST horizon.

## Eligibility

Whether the other arm holds patients like each patient was judged by the
`vt-eligibility` job, and is read from its set (`ELIG_SET`): its
methods, rule and variables, each patient’s verdict, and the tables that
explain them, which its report shows. Patients are **flagged, not
dropped**: the forests learn from every treated patient, and the effect
estimates carry the flags, so a report can show the effect with and
without the flagged patients.

Code

``` r
# The verdicts this job's patients were given. A patient the set judged and this
# job does not model (dropped by NA_ACTION = "na.omit", say) is left out here.
.ids <- d[[ID]]
.arm <- ifelse(.no_arm, NA_character_, as.character(d[[ARM]]))
.elig <- .elig_set$decision[.elig_set$decision$ID %in% .ids, , drop = FALSE]
.elig_rows <- .elig_set$rows[.elig_set$rows$ID %in% .ids, , drop = FALSE]
# Values outside what the arm shows, for the forests' predictors the set did not
# judge on: the arm's forest extrapolates on them too. The set's own table covers
# its variables (`outside_range` in elig.rds).
# Eligible patients with a value the arm they were judged against never shows: a
# number outside the arm's observed range, or a level none of its patients has.
# `pairs` holds the ID and arm of each eligible patient's judgments.
vt_outside_range <- function(pairs, d, id, arm_of, vars) {
  hits <- lapply(vars, function(v) {
    do.call(base::rbind, lapply(unique(pairs$arm), function(a) {
      p <- pairs$ID[pairs$arm == a]
      x <- d[[v]][match(p, d[[id]])]
      u <- stats::na.omit(d[[v]][arm_of %in% a])
      if (!length(u)) return(NULL)
      # Binary is a property of the column, not of one arm's values.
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
.unjudged_vars <- setdiff(.predictors, .elig_set$variables)
.outside <- vt_outside_range(unique(.elig_rows[.elig_rows$ID %in% .elig$ID[.elig$elig], c("ID", "arm")]), d, ID, .arm,
                             .unjudged_vars)
# The propensity model vt-survival_explain weights the betas with, on the forests'
# predictors: weights from the eligibility variables alone would leave the other
# confounders unbalanced. ps_forest() refuses missing predictors, while the arm
# forests impute them (NA_ACTION = "na.impute"). So the propensity model gets a
# forest-imputed copy of the treated patients' predictors, seeded, and the arm
# forests keep the data as read. The arm is left out of the imputation, so the
# treatment does not shape the predictors that then predict it. Under "na.omit"
# nothing is missing and the copy equals d.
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
    x <- x[!is.na(back), , drop = FALSE]
    x[vars] <- imputed[back[!is.na(back)], vars, drop = FALSE]
  }
  set.seed(SEED)
  # The propensity forest keeps its formula too, and reformulate() would tie it to this
  # environment (and the raw IDs in `job_data`); point it at the global environment.
  ps_forest(stats::reformulate(vars, ARM, env = globalenv()), data = x, treatment_col = ARM, id_col = ID,
            treated_level = ARMS[1], ntree = NTREE, seed = -abs(SEED))
}
.ps <- vt_ps(.predictors)
```

Code

``` r
.elig_arm <- .arm[match(.elig$ID, .ids)]
.elig_counts <- as.data.frame(table(arm = factor(ifelse(is.na(.elig_arm), "No arm", .elig_arm), c(ARMS, "No arm")),
                                    eligible = factor(.elig$elig, c(TRUE, FALSE), c("eligible", "flagged"))),
                              responseName = "patients")
knitr::kable(stats::reshape(.elig_counts, idvar = "arm", timevar = "eligible", direction = "wide"), row.names = FALSE,
             col.names = c("Arm", "Eligible", "Flagged"))
```

| Arm     | Eligible | Flagged |
|:--------|---------:|--------:|
| repair  |      412 |       0 |
| replace |      388 |       0 |
| No arm  |        0 |       0 |

Table 3: Patients in distribution under the eligibility set’s combined
rule, by arm

### Eligible, with a predictor value the arm does not cover

The eligibility set checks its own variables for values an arm never
shows. A forest predictor it did not judge on can still put a patient
outside what the arm covers, and the arm’s forest extrapolates on it.
These patients stay eligible; this counts them for review.

Code

``` r
# Counts only. Each patient, with the value and the arm's range, is in vt.rds under eligibility$outside_range.
if (!length(.unjudged_vars)) {
  cat("The eligibility set judged on every predictor; its own report lists the values outside an arm.\n")
} else if (!nrow(.outside)) {
  cat("No eligible patient has a value of", paste(.unjudged_vars, collapse = ", "), "outside the arm judged against.\n")
} else {
  .outside_counts <- stats::aggregate(ID ~ variable + arm + side, .outside, length)
  names(.outside_counts)[names(.outside_counts) == "ID"] <- "patients"
  knitr::kable(.outside_counts[order(.outside_counts$variable, .outside_counts$arm), ], row.names = FALSE)
}
```

    The eligibility set judged on every predictor; its own report lists the values outside an arm.

Table 4: Eligible patients with a value of a predictor the eligibility
set did not judge on, outside what the arm judged against shows

## The arm forests

One survival forest per arm, grown on the patients who received that
arm. A patient’s own-arm curve comes from their forest out of bag, so no
one is predicted by trees grown on them.

Code

``` r
# vt.rds, the forests' cache names and the figure names keep this template's name from before
# 2026-12, vt-fit: a study's saved forests are reused rather than regrown, its explain job finds
# the fit, and a FIGURES choice written then still matches.
CACHE_DIR <- dirname(set_path("estimates", "vt.rds"))
.model <- stats::as.formula(paste0("Surv(", TIME, ", ", STATUS, ") ~ ", paste(.predictors, collapse = " + ")))
# The saved forest keeps this formula, and a formula keeps the environment it
# was made in, `job_data` and its patient IDs included. Point it at the global
# environment, which a saved file only refers to (rfs-fit does the same).
environment(.model) <- globalenv()
# The IDs of each forest's training rows, in training order. survival.oob rows
# follow this order, and vt_curves() matches on it rather than on d's order.
.train_ids <- stats::setNames(lapply(ARMS, function(a) d[[ID]][d[[ARM]] %in% a & .treated]), ARMS)
.forests <- stats::setNames(lapply(ARMS, function(a) {
  da <- d[d[[ARM]] %in% a & .treated, c(TIME, STATUS, .predictors), drop = FALSE]
  set.seed(SEED)
  cache_fit(paste0("vt-fit-", a),
            rfsrc(.model, data = da, ntree = NTREE, nsplit = NSPLIT, na.action = NA_ACTION,
                  importance = "none", block.size = 1, seed = -abs(SEED)),
            seed = SEED, dir = CACHE_DIR, refit = REFIT)
}), ARMS)
```

The C-index below is computed from each forest’s out-of-bag predictions,
not from the stored error rate (which is not the C-index).

Code

``` r
.perf <- do.call(base::rbind, lapply(ARMS, function(a) {
  f <- .forests[[a]]
  # yvar is the response as a data frame (time, status) for a survival forest.
  yt <- f$yvar[[1]]
  ys <- f$yvar[[2]]
  cc <- survival::concordance(survival::Surv(yt, ys) ~ f$predicted.oob, reverse = TRUE)
  se <- sqrt(cc$var)
  data.frame(arm = a, patients = f$n, events = sum(ys == 1), c_index = cc$concordance,
             lower = cc$concordance - 1.96 * se, upper = cc$concordance + 1.96 * se)
}))
cat(knitr::kable(.perf, digits = 3), sep = "\n")
```

Code

``` r
.weak <- .perf$arm[which(.perf$lower <= 0.5)]
if (length(.weak)) {
  cat("\n**The interval for", paste(.weak, collapse = " and "), "includes 0.5.** That arm's half of every",
      "contrast below is exploratory.\n")
}
```

| arm     | patients | events | c_index | lower | upper |
|:--------|---------:|-------:|--------:|------:|------:|
| repair  |      412 |     72 |   0.734 | 0.676 | 0.792 |
| replace |      388 |     57 |   0.401 | 0.314 | 0.489 |

Table 5: **The interval for replace includes 0.5.** That arm’s half of
every contrast below is exploratory.

The C-index says whether a forest ranks patients; it says nothing about
whether the survival it predicts is the right level, and the RMST
difference is a difference of levels. Calibration checks that: each
arm’s patients are split into fifths by their out-of-bag predicted
survival at the horizon, and each fifth’s mean prediction is set beside
its Kaplan-Meier survival. A small arm can rank well and still be far
off here.

Code

``` r
# Out-of-bag predicted survival at the horizon against Kaplan-Meier within
# groups of predicted survival, for one survival forest. survival.oob and yvar
# share the training order, so no matching by ID is needed. A patient never out
# of bag has no prediction and is left out, counted. A group whose follow-up
# ends before the horizon has no observed survival there: extending its curve
# would treat the last censored patients as immortal. It is NA, counted, unless
# the curve had already reached zero.
vt_calibration <- function(f, horizon, groups = 5L) {
  at <- findInterval(horizon, f$time.interest)
  pred <- if (at == 0L) rep(1, f$n) else f$survival.oob[, at]
  time <- f$yvar[[1]]
  status <- f$yvar[[2]]
  ok <- !is.na(pred)
  pred <- pred[ok]
  time <- time[ok]
  status <- status[ok]
  breaks <- unique(stats::quantile(pred, seq(0, 1, length.out = groups + 1L), names = FALSE))
  g <- if (length(breaks) > 1L) cut(pred, breaks, include.lowest = TRUE, labels = FALSE) else rep(1L, length(pred))
  out <- do.call(base::rbind, lapply(sort(unique(g)), function(k) {
    s <- g == k
    km <- summary(survival::survfit(survival::Surv(time[s], status[s]) ~ 1), times = horizon, extend = TRUE)
    observed <- if (length(km$surv)) km$surv else NA_real_
    if (max(time[s]) < horizon && !isTRUE(observed == 0)) observed <- NA_real_
    data.frame(group = k, patients = sum(s), events = sum(status[s] == 1), predicted = mean(pred[s]),
               observed = observed)
  }))
  attr(out, "no_prediction") <- sum(!ok)
  attr(out, "unsupported") <- sum(is.na(out$observed))
  out
}
```

Code

``` r
.cal <- do.call(base::rbind, lapply(ARMS, function(a) {
  x <- vt_calibration(.forests[[a]], HORIZON)
  if (attr(x, "no_prediction")) {
    cat(attr(x, "no_prediction"), " ", a, " patient(s) were never out of bag and have no calibration prediction; ",
        "raise NTREE.\n\n", sep = "")
  }
  if (attr(x, "unsupported")) {
    cat(attr(x, "unsupported"), " ", a, " fifth(s) have no follow-up to ", HORIZON,
        " and no observed survival there; they are left out of the error.\n\n", sep = "")
  }
  cbind(arm = a, x)
}))
cat(knitr::kable(.cal, digits = 3, row.names = FALSE), sep = "\n")
```

Code

``` r
# One number per arm: the mean distance between predicted and observed over the fifths, in percentage points.
.cal_error <- tapply(abs(.cal$predicted - .cal$observed), .cal$arm, mean, na.rm = TRUE)[ARMS]
cat("\nMean calibration error at ", HORIZON, ", in percentage points: ",
    paste0(ARMS, " ", format(round(100 * .cal_error, 1), nsmall = 1), collapse = ", "), ".\n", sep = "")
```

| arm     | group | patients | events | predicted | observed |
|:--------|------:|---------:|-------:|----------:|---------:|
| repair  |     1 |       83 |     33 |     0.504 |    0.508 |
| repair  |     2 |       82 |     17 |     0.750 |    0.754 |
| repair  |     3 |       82 |      9 |     0.888 |    0.894 |
| repair  |     4 |       82 |      8 |     0.930 |    0.951 |
| repair  |     5 |       83 |      5 |     0.962 |    0.954 |
| replace |     1 |       78 |     10 |     0.767 |    0.857 |
| replace |     2 |       77 |      7 |     0.822 |    0.928 |
| replace |     3 |       78 |     13 |     0.851 |    0.881 |
| replace |     4 |       77 |     13 |     0.877 |    0.847 |
| replace |     5 |       78 |     14 |     0.908 |    0.760 |

Table 6: Mean calibration error at 8, in percentage points: repair 0.9,
replace 8.1.

Code

``` r
.lim <- range(c(.cal$predicted, .cal$observed), na.rm = TRUE)
.fig <- ggplot2::ggplot(.cal[!is.na(.cal$observed), , drop = FALSE], ggplot2::aes(x = predicted, y = observed)) +
  ggplot2::geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "gray40") +
  ggplot2::geom_line() +
  ggplot2::geom_point(size = 2) +
  ggplot2::facet_wrap(~ arm) +
  ggplot2::coord_equal(xlim = .lim, ylim = .lim) +
  ggplot2::labs(x = paste("Predicted survival at", HORIZON, "(out of bag)"), y = "Observed, Kaplan-Meier") +
  hvtiPlotR::theme_hv_manuscript(base_size = 12)
save_figure(.fig, "vt-fit-calibration")
.fig
```

![](assets/d825e5eb3c98d3cb9ef9b92c3423a9ce.png)

Figure 2: Calibration at the horizon. Each point is a fifth of an arm’s
patients; the dashed line is perfect agreement. Points below it: the
forest predicts better survival than was observed.

Code

``` r
# Flags what a reader could learn about one patient, by column and count. It changes no number.
# What this report counts: patients and events by arm, the longest follow-up and the numbers at risk
# of the observed outcome, the patients eligible and flagged by arm, and each calibration fifth's
# patients and events. The rows behind them stay in vt.rds; the eligibility tables' counts are checked
# in the vt-eligibility report that prints them.
.never_oob <- vapply(ARMS, function(a) .forests[[a]]$n - sum(.cal$patients[.cal$arm == a]), numeric(1L))
.outcome_findings <- rbind(
  hvtiRtemplates:::.identifiability_check(.km_data, extremes = TIME, within = ARM, upper_only = TRUE, tables = list(c(ARM, STATUS))),
  hvtiRtemplates:::.identifiability_counts(.km$tables$risk$n.risk, "each arm's observed outcome", check = "at_risk"),
  hvtiRtemplates:::.identifiability_counts(c(.cal$patients, .cal$events, .cal$patients - .cal$events), "calibration fifths"),
  hvtiRtemplates:::.identifiability_counts(.never_oob, "patients never out of bag")
)
cat(hvtiRtemplates:::.identifiability_notice(rbind(
  .outcome_findings,
  hvtiRtemplates:::.identifiability_counts(.counts$Patients, "patients by arm"),
  hvtiRtemplates:::.identifiability_counts(.elig_counts$patients, "patients eligible and flagged, by arm")
)))
```

WarningBefore this goes in a manuscript

A number published from this report can point to one patient: a count of
3, an age of 94, the one longest follow-up. The checks below found such
numbers here. Nothing has been changed. For each, decide whether to
publish it as it is, round or group it, or leave it out.

- 1 of the numbers at risk shown for `each arm's observed outcome` is
  under 5 patients. The last few patients followed can be recognized by
  anyone who knows how long they have been followed. End the table or
  figure where 5 or more remain, or decide that the count can be shown.

## Twin curves

Code

``` r
# Two curves per patient. The arm a patient received comes from that arm's
# forest OUT OF BAG, so no one is predicted by trees grown on them. The other
# arm comes from predict() on the other forest. Rows with no arm get both from
# predict(). Everything is keyed by ID: predict() returns rows in the order it
# was given them, and pairing by position silently swaps patients. Under
# na.impute predict() imputes the new rows at random, so it takes the seed too.
# Each row also carries the forest's cumulative hazard, chf (chf.oob for the
# own arm), which the observed-against-expected test reads; it is not -log(surv),
# which is infinite where a forest's survival reaches 0. The handoff drops it.
vt_curves <- function(forests, train_ids, d, id, arm, arms, no_arm, seed) {
  out <- list()
  for (a in arms) {
    f <- forests[[a]]
    own <- d[[arm]] %in% a & !no_arm
    own_ids <- d[[id]][own]
    # survival.oob rows are in TRAINING order, which train_ids records; d may
    # be in any order, so each own-arm patient is matched to their row by ID.
    at <- match(own_ids, train_ids[[a]])
    if (anyNA(at)) stop(sum(is.na(at)), " arm ", a, " patient(s) are not among its forest's training rows.", call. = FALSE)
    oob <- f$survival.oob[at, , drop = FALSE]
    out[[length(out) + 1L]] <- data.frame(ID = rep(own_ids, each = length(f$time.interest)), arm_of_curve = a,
                                          time = f$time.interest, surv = as.vector(t(oob)),
                                          chf = as.vector(t(f$chf.oob[at, , drop = FALSE])))
    other <- d[!own, , drop = FALSE]
    p <- predict(f, newdata = other[, f$xvar.names, drop = FALSE], na.action = "na.impute",
                 seed = seed)
    out[[length(out) + 1L]] <- data.frame(ID = rep(other[[id]], each = length(f$time.interest)), arm_of_curve = a,
                                          time = f$time.interest, surv = as.vector(t(p$survival)),
                                          chf = as.vector(t(p$chf)))
  }
  do.call(base::rbind, out)
}
```

Code

``` r
.own_n <- vapply(ARMS, function(a) .forests[[a]]$n, integer(1L))
stopifnot(all(.own_n == lengths(.train_ids[ARMS])))
set.seed(SEED)
.curves <- vt_curves(.forests, .train_ids, d, ID, ARM, ARMS, no_arm = .no_arm, seed = -abs(SEED))
```

## The difference in restricted mean survival time

Code

``` r
# RMST to the horizon: the area under a step survival curve, which starts at 1.
# The horizon must sit inside both arms' follow-up; past it every curve is cut
# at the same place and the difference is an artifact (a horizon in days on a
# fit in years gave identical curves once).
vt_rmst <- function(curves, horizon, arms, followup) {
  past <- names(followup)[followup < horizon]
  if (length(past)) {
    stop("HORIZON (", horizon, ") is beyond the largest follow-up time in arm(s) ", paste(past, collapse = ", "),
         " (", paste(signif(followup[past], 3), collapse = ", "), "). Check its units against TIME.", call. = FALSE)
  }
  # The risk is 1 - S(horizon), where S includes a step AT the horizon; the
  # area stops at the horizon, so a step there adds nothing to it.
  one <- function(t, s) {
    keep <- t < horizon
    knots <- c(0, t[keep], horizon)
    steps <- c(1, s[keep])
    at <- c(1, s[t <= horizon])
    c(rmst = sum(diff(knots) * steps), risk = 1 - utils::tail(at, 1L))
  }
  per <- lapply(split(curves, list(curves$ID, curves$arm_of_curve), drop = TRUE), function(x) {
    x <- x[order(x$time), ]
    v <- one(x$time, x$surv)
    data.frame(ID = x$ID[1L], arm_of_curve = x$arm_of_curve[1L], rmst = v[["rmst"]], risk = v[["risk"]])
  })
  long <- do.call(base::rbind, per)
  wide <- stats::reshape(long, idvar = "ID", timevar = "arm_of_curve", direction = "wide", sep = "_")
  wide$diff <- wide[[paste0("rmst_", arms[1])]] - wide[[paste0("rmst_", arms[2])]]
  # log_rr is +/-Inf or NaN when a patient's risk is 0 under an arm (vt-survival_explain drops and counts those).
  wide$log_rr <- log(wide[[paste0("risk_", arms[1])]] / wide[[paste0("risk_", arms[2])]])
  rownames(wide) <- NULL
  wide
}
```

Code

``` r
.followup <- vapply(ARMS, function(a) max(d[[TIME]][d[[ARM]] %in% a & .treated]), numeric(1L))
.rmst <- vt_rmst(.curves, HORIZON, ARMS, .followup)
# no_arm marks the patients who received neither arm. Their arm is NA, never a label, so
# an arm that is really named "none" cannot be confused with them.
.rmst <- merge(data.frame(ID = d[[ID]], arm = ifelse(.no_arm, NA_character_, d[[ARM]]), no_arm = .no_arm),
               .rmst, by = "ID")
.rmst <- merge(.rmst, .elig, by = "ID")
```

Code

``` r
.in_dist <- .rmst$ID[.rmst$elig]
if (!length(.in_dist)) {
  cat("No patient is in distribution under the combined rule; see the eligibility tables.\n")
} else {
  .mc <- .curves[.curves$ID %in% .in_dist, ]
  .at <- match(.mc$ID, .rmst$ID)
  .mc$received <- ifelse(.rmst$no_arm[.at], "No arm", .rmst$arm[.at])
  .mc <- stats::aggregate(surv ~ received + arm_of_curve + time, data = .mc, FUN = mean)
  # hv_rmst_curves() wants right-continuous steps that start at time 0 with surv 1.
  .mc <- do.call(base::rbind, lapply(split(.mc, list(.mc$received, .mc$arm_of_curve), drop = TRUE), function(x) {
    base::rbind(data.frame(received = x$received[1L], arm_of_curve = x$arm_of_curve[1L], time = 0, surv = 1), x[order(x$time), ])
  }))
  .mc$facet <- paste("Received", .mc$received)
  .mc$arm <- .mc$arm_of_curve
  .fig <- plot(hvtiPlotR::hv_rmst_curves(.mc, tau = HORIZON, facet_col = "facet", arm_col = "arm")) +
    ggplot2::labs(x = "Time", y = "Mean predicted survival", color = "Curve under", fill = "Curve under")
  save_figure(.fig, "vt-fit-curves")
  .fig
}
```

![](assets/eea848a91911f7464a734e24a803130d.png)

Figure 3: Mean predicted survival under each arm’s forest, for patients
in distribution, by the arm they received. The shaded area to the
horizon is the restricted mean survival time.

## Observed against expected

Two curves give no p-value. This section gives one: for each arm forest
and each arm received, the **deaths observed** against the **deaths the
forest expects** for those same patients, each followed for as long as
they actually were. A patient’s expected deaths are the forest’s
cumulative hazard at that patient’s own follow-up, read off its time
grid as a step, and the group’s are their sum, E. The ratio O/E, its
exact Poisson interval and the chi-squared test of O against E are the
one-sample log-rank test (Breslow 1975; Finkelstein, Muzikansky and
Schoenfeld 2003). It is the test `hs-concordance` runs on hazard models,
through the same helper.

Eight things to say beside the result:

- **What the test assumes is a fixed reference, not that O and E are
  independent.** They never are: E is summed over each patient’s own
  follow-up, which ends at their death when there is one, so a group’s
  deaths and its expectation share the same follow-up even against a
  hazard known exactly. The test is justified through O - E, a
  counting-process statistic that has mean 0 when the group dies at the
  reference’s rate. What it needs is a reference that did not learn from
  the deaths it is tested against.
- **The other arm’s forest is that kind of reference.** The patients of
  arm B are not among arm A’s forest’s training rows, which this job
  checks by ID (`in_fit`): the samples that trained the forest and that
  test it are disjoint. Their deaths against what arm A’s forest expects
  for them is the twins’ counterfactual comparison as a count.
- **A forest against its own arm is tested out of bag, and its p-value
  is approximate.** No patient is predicted by trees grown on them, so
  the cell is an honest calibration of the forest, and O/E near 1 is
  what a well-calibrated forest gives. But the arm’s other patients grew
  those trees, and their deaths are in the same O, so the reference was
  partly fitted to the deaths it is tested against. Read its interval
  and p-value as a calibration check, not as evidence at their face
  value. The table marks the cell `tested, out of bag`.
- **Patients in distribution only**, as in the twin curves above: an
  out-of-distribution patient’s other-arm prediction is an
  extrapolation.
- **The forest’s own uncertainty is not in the test.** E is treated as
  fixed. A forest has no delta method, so adding it would mean
  bootstrapping the forests.
- **Follow-up stops at `TAU`.** Deaths and expectations are both counted
  to `TAU` and no further, and the figures stop there too.
- **The band is the spread of the patients’ predictions**, their 15th to
  85th percentiles, and not a confidence interval of anything. A forest
  gives no per-patient limits, so there is no average of them to draw,
  and the interval of the mean curve would need the bootstrap too.
- **A large p-value is not evidence of agreement.** The test asks
  whether the deaths depart from the forest’s expectation by more than
  chance allows. It does not measure agreement. An arm with few deaths
  rarely rejects even a poorly calibrated forest, so read O/E and its
  interval for how close the forest is, and a nonsignificant result only
  as no detected departure.

Code

``` r
if (is.null(TAU)) TAU <- min(.followup)
if (!is.numeric(TAU) || length(TAU) != 1L || !is.finite(TAU) || TAU <= 0) {
  stop("TAU must be NULL or one positive number, in TIME's units.", call. = FALSE)
}
if (TAU > min(.followup)) {
  stop("TAU (", TAU, ") is beyond the follow-up of arm ", names(which.min(.followup)), " (",
       signif(min(.followup), 4), "). Leave TAU NULL to stop there.", call. = FALSE)
}
if (!is.numeric(SPAGHETTI_N) || length(SPAGHETTI_N) != 1L || !is.finite(SPAGHETTI_N) || SPAGHETTI_N < 1) {
  stop("SPAGHETTI_N must be one positive number.", call. = FALSE)
}
# The patients counted: treated and in distribution, by the arm they received.
.oe_pat <- data.frame(ID = d[[ID]], arm = d[[ARM]], time = d[[TIME]], event = d[[STATUS]])[.treated, , drop = FALSE]
.oe_pat <- .oe_pat[.oe_pat$ID %in% .rmst$ID[.rmst$elig], , drop = FALSE]
.oe_pat$t <- pmin(.oe_pat$time, TAU)
.oe_pat$ev <- as.integer(.oe_pat$event == 1 & .oe_pat$time <= TAU)

# One forest's curves for some patients, as patients x times matrices of survival
# and cumulative hazard, rows in the order of `ids`. .curves holds every patient
# under every forest on that forest's own grid.
.oe_matrix <- function(a, ids) {
  x <- .curves[.curves$arm_of_curve == a & .curves$ID %in% ids, , drop = FALSE]
  x <- x[order(match(x$ID, ids), x$time), , drop = FALSE]
  times <- .forests[[a]]$time.interest
  list(times = times, surv = matrix(x$surv, ncol = length(times), byrow = TRUE),
       chf = matrix(x$chf, ncol = length(times), byrow = TRUE), ids = unique(x$ID))
}

# One cell per arm forest and arm received.
.oe_cells <- list()
for (a in ARMS) for (g in ARMS) {
  p <- .oe_pat[.oe_pat$arm == g, , drop = FALSE]
  m <- .oe_matrix(a, p$ID)
  stopifnot(identical(m$ids, p$ID))
  # A patient never out of bag has no own-arm curve; they are left out and counted.
  ok <- stats::complete.cases(m$surv) & stats::complete.cases(m$chf)
  .oe_cells[[length(.oe_cells) + 1L]] <- list(model = a, group = g, ids = p$ID[ok], times = m$times,
                                              surv = m$surv[ok, , drop = FALSE], chf = m$chf[ok, , drop = FALSE],
                                              t = p$t[ok], ev = p$ev[ok], no_prediction = sum(!ok),
                                              in_fit = sum(p$ID %in% .train_ids[[a]]))
}
oe <- do.call(base::rbind, lapply(.oe_cells, function(cell) {
  # Each patient's expected deaths: the forest's cumulative hazard at their own
  # follow-up, the step at or before it, and 0 before the forest's first time.
  k <- findInterval(cell$t, cell$times)
  h <- ifelse(k == 0L, 0, cell$chf[cbind(seq_along(k), pmax(k, 1L))])
  inference <- if (!length(h) || sum(h) <= 0) {
    "none: no patients or no expected deaths"
  } else if (cell$in_fit > 0L) {
    "tested, out of bag"
  } else {
    "tested"
  }
  r <- if (startsWith(inference, "none: no patients")) {
    data.frame(n = length(h), observed = sum(cell$ev), expected = sum(h), ratio = NA_real_, lower = NA_real_,
               upper = NA_real_, level = TEST_LEVEL, chisq = NA_real_, p = NA_real_)
  } else {
    hvtiRtemplates:::.one_sample_logrank(cell$ev, h, TEST_LEVEL)
  }
  data.frame(model = cell$model, group = cell$group, inference = inference, in_fit = cell$in_fit,
             no_prediction = cell$no_prediction, r)
}))
.cap_oe <- paste0("Observed against forest-expected deaths to ", signif(TAU, 4), ", by arm forest and arm received, ",
                  "patients in distribution, with ", 100 * TEST_LEVEL, "% intervals")
cat("Follow-up is counted to TAU = ", signif(TAU, 4), " (", TIME, "'s units); ", sum(.oe_pat$time > TAU),
    " patient(s) followed longer are censored there. ", sum(!.treated) + sum(!d[[ID]][.treated] %in% .oe_pat$ID),
    " patient(s) with no arm or out of distribution are not counted. Intervals are ", 100 * TEST_LEVEL, "%.\n",
    sep = "")
```

Follow-up is counted to TAU = 30.88 (iv_reint’s units); 5 patient(s)
followed longer are censored there. 0 patient(s) with no arm or out of
distribution are not counted. Intervals are 95%.

Code

``` r
if (any(oe$no_prediction > 0L)) {
  cat("\n", sum(oe$no_prediction), " patient(s) were never out of bag and have no own-arm prediction; ",
      "raise NTREE.\n", sep = "")
}
# Cells of fewer than five patients or events, by count.
cat(hvtiRtemplates:::.identifiability_notice(rbind(
  hvtiRtemplates:::.identifiability_counts(c(oe$n, oe$observed, oe$n - oe$observed), "observed against expected")
)))
```

Code

``` r
knitr::kable(transform(oe[c("model", "group", "inference", "in_fit", "n", "observed", "expected", "ratio", "lower", "upper",
                            "chisq", "p")], p = hvtiRtemplates:::.format_p(p)), row.names = FALSE, digits = 4)
```

| model | group | inference | in_fit | n | observed | expected | ratio | lower | upper | chisq | p |
|:---|:---|:---|---:|---:|---:|---:|---:|---:|---:|---:|:---|
| repair | repair | tested, out of bag | 412 | 412 | 72 | 77.4830 | 0.9292 | 0.7271 | 1.1702 | 0.3880 | .5 |
| repair | replace | tested | 0 | 388 | 57 | 82.1181 | 0.6941 | 0.5257 | 0.8993 | 7.6831 | .006 |
| replace | repair | tested | 0 | 412 | 72 | 71.6399 | 1.0050 | 0.7864 | 1.2657 | 0.0018 | \>.9 |
| replace | replace | tested, out of bag | 388 | 388 | 57 | 61.8371 | 0.9218 | 0.6981 | 1.1943 | 0.3784 | .5 |

Table 7: Observed against forest-expected deaths to 30.88, by arm forest
and arm received, patients in distribution, with 95% intervals

### The average expected curve

Each forest’s average expected curve is the mean of its patients’
predicted survival on the forest’s own time grid to `TAU`, set against
the Kaplan-Meier estimate of the same patients, with **95%** limits,
beside the test in each panel’s title. The band is the 15th to 85th
percentiles of the patients’ predictions.

Code

``` r
oe_curves <- list()
.lines <- list()
# The band's label, for the caption, whichever cells have patients.
.band_label <- attr(hvtiRtemplates:::.cohort_curve_band(matrix(1), band = "spread"), "label")
for (cell in .oe_cells) {
  # A cell with no one in distribution has no curve; the table says so.
  if (!length(cell$ids)) next
  b <- hvtiRtemplates:::.cohort_curve_band(cell$surv, band = "spread")
  # The curve drawn must be the mean of the predictions the RMST table reads.
  # vt_rmst() takes each patient's survival at the horizon by its own path, so
  # a change to either would part them silently.
  at <- findInterval(HORIZON, cell$times)
  risk <- .rmst[[paste0("risk_", cell$model)]][match(cell$ids, .rmst$ID)]
  stopifnot(isTRUE(all.equal(if (at == 0L) 1 else b$mean[at], mean(1 - risk))))
  # Every curve runs from 1 at time 0 to TAU, where the test and the Kaplan-Meier
  # stop. TAU rarely falls on a forest time, so each curve's last step is held
  # to it; before a forest's first time every curve is still 1.
  keep <- cell$times <= TAU
  .t <- c(0, cell$times[keep])
  .to_tau <- function(v) {
    v <- c(1, v[keep])
    if (TAU > .t[length(.t)]) c(v, v[length(v)]) else v
  }
  .tt <- if (TAU > .t[length(.t)]) c(.t, TAU) else .t
  panel <- local({
    r <- oe[oe$model == cell$model & oe$group == cell$group, , drop = FALSE]
    test <- if (startsWith(r$inference, "none")) {
      paste0("O/E ", formatC(r$ratio, digits = 2, format = "f"), " (no test: ", sub("^none: ", "", r$inference), ")")
    } else {
      paste0("O/E ", formatC(r$ratio, digits = 2, format = "f"), " (", 100 * TEST_LEVEL, "% ",
             formatC(r$lower, digits = 2, format = "f"), " to ", formatC(r$upper, digits = 2, format = "f"),
             "), P ", hvtiRtemplates:::.format_p(r$p), if (r$inference != "tested") ", out of bag")
    }
    paste0("received ", cell$group, ", ", cell$model, " forest\n", test)
  })
  oe_curves[[length(oe_curves) + 1L]] <- data.frame(model = cell$model, group = cell$group, panel = panel,
                                                    time = .tt, mean = .to_tau(b$mean), lower = .to_tau(b$lower),
                                                    upper = .to_tau(b$upper))
  # The spaghetti's patients: all of them, or SPAGHETTI_N spaced evenly through
  # the ranking of survival at TAU, so the thinned lines keep the spread.
  .sv <- t(apply(cell$surv, 1L, .to_tau))
  pick <- order(.sv[, length(.tt)])
  if (length(pick) > SPAGHETTI_N) pick <- pick[unique(round(seq(1, length(pick), length.out = SPAGHETTI_N)))]
  .lines[[length(.lines) + 1L]] <- data.frame(panel = panel, patient = rep(pick, each = length(.tt)), time = .tt,
                                              surv = as.vector(t(.sv[pick, , drop = FALSE])))
}
oe_curves <- do.call(base::rbind, oe_curves)
# The band and the mean as step coordinates: geom_ribbon() joins successive
# points with straight lines, which would slope across a gap in which every
# patient's prediction, and so the band, is constant.
# With no one in distribution there are no curves, and nothing to expand.
.oe_band <- if (!is.null(oe_curves)) {
  do.call(base::rbind, lapply(split(oe_curves, oe_curves$panel), hvtiRtemplates:::.step_frame))
}
.lines <- do.call(base::rbind, .lines)
# The Kaplan-Meier of each arm received, to TAU as the test counts it, one copy
# per panel. A limit survfit() leaves undefined stays NA and is not drawn.
.oe_km <- do.call(base::rbind, lapply(Filter(function(cell) length(cell$ids) > 0L, .oe_cells), function(cell) {
  step <- hvtiRtemplates:::.km_steps(cell$t, cell$ev, 0.95)
  step$panel <- unique(oe_curves$panel[oe_curves$model == cell$model & oe_curves$group == cell$group])
  step
}))
.oe_km_band <- .oe_km[!is.na(.oe_km$lower) & !is.na(.oe_km$upper), , drop = FALSE]
.cap_oe_km <- paste0("Kaplan-Meier survival of each arm received, with 95% limits, against the average survival each ",
                     "arm forest expects for the same patients. Band: ", .band_label, ".")
.cap_spaghetti <- paste0("Each patient's predicted survival (thin lines; at most ", SPAGHETTI_N, " per panel, spaced ",
                         "evenly through the ranking at TAU) and their average (heavy line).")
.npanel <- length(unique(oe_curves$panel))
.oe_none <- "No patient is in distribution under the combined rule, so there is no curve to draw.\n"
```

Code

``` r
if (!.npanel) {
  cat(.oe_none)
} else {
  .cols <- hvtiRtemplates:::.group_colors(c("Kaplan-Meier", "Expected"))
  .fig <- ggplot2::ggplot(mapping = ggplot2::aes(x = .data$time)) +
    ggplot2::geom_ribbon(data = .oe_km_band, ggplot2::aes(ymin = 100 * .data$lower, ymax = 100 * .data$upper,
                                                          fill = "Kaplan-Meier"), alpha = 0.15) +
    ggplot2::geom_path(data = .oe_km, ggplot2::aes(y = 100 * .data$surv, color = "Kaplan-Meier")) +
    ggplot2::geom_ribbon(data = .oe_band, ggplot2::aes(ymin = 100 * .data$lower, ymax = 100 * .data$upper,
                                                       fill = "Expected"), alpha = 0.25) +
    ggplot2::geom_path(data = .oe_band, ggplot2::aes(y = 100 * .data$mean, color = "Expected"), linewidth = 0.8) +
    ggplot2::facet_wrap(~panel) +
    ggplot2::scale_color_manual(values = .cols, name = NULL) +
    ggplot2::scale_fill_manual(values = .cols, name = NULL) +
    ggplot2::scale_y_continuous(limits = c(0, 100)) +
    ggplot2::labs(x = "Time", y = "Survival (%)") +
    hvtiPlotR::theme_hv_manuscript(base_size = 12) +
    ggplot2::theme(legend.position = "top")
  save_figure(.fig, "vt-fit-expected-km", width = 6.5, height = min(9, 1 + 2.75 * ceiling(.npanel / 2)))
  .fig
}
```

![](assets/1b716636a6f10d42c7ecb2fcdbcd7193.png)

Figure 4: Kaplan-Meier survival of each arm received, with 95% limits,
against the average survival each arm forest expects for the same
patients. Band: 15th to 85th percentiles of the patients’ predictions
(their spread, not a confidence interval).

Code

``` r
if (!.npanel) {
  cat(.oe_none)
} else {
  .fig <- ggplot2::ggplot(.lines, ggplot2::aes(x = .data$time, y = 100 * .data$surv)) +
    ggplot2::geom_step(ggplot2::aes(group = .data$patient), alpha = 0.15, color = "gray40") +
    ggplot2::geom_step(data = oe_curves, ggplot2::aes(y = 100 * .data$mean), linewidth = 1) +
    ggplot2::facet_wrap(~panel) +
    ggplot2::scale_y_continuous(limits = c(0, 100)) +
    ggplot2::labs(x = "Time", y = "Predicted survival (%)") +
    hvtiPlotR::theme_hv_manuscript(base_size = 12)
  save_figure(.fig, "vt-fit-spaghetti", width = 6.5, height = min(9, 1 + 2.75 * ceiling(.npanel / 2)))
  .fig
}
```

![](assets/f644e6f8c537f40f4079afa49d0e484e.png)

Figure 5: Each patient’s predicted survival (thin lines; at most 200 per
panel, spaced evenly through the ranking at TAU) and their average
(heavy line).

## Handoff

Code

``` r
# The product of this job, and what vt-survival_explain reads, in one file so its parts
# cannot drift apart. The forests are kept so vt-survival_explain grows none. `eligibility` is
# the set's, for this job's patients, in the shape vt-survival_explain reads: `decision` is each
# patient's combined verdict (`elig`) beside each rule's (`elig_<rule>`), and `ps` is
# this job's propensity model on the forests' predictors. The outside-range rows are the
# set's for the variables it judged, and this job's for the predictors it did not.
.outside_all <- base::rbind(.elig_set$outside_range[.elig_set$outside_range$ID %in% .ids, , drop = FALSE], .outside)
vt_handoff <- hvtiRtemplates:::.attach_handoff_lineage(
  list(rmst = .rmst, curves = .curves[c("ID", "arm_of_curve", "time", "surv")],
       forests = .forests, oe = oe,
       eligibility = list(rows = .elig_rows, decision = .elig, methods = .elig_set$methods, combine = .elig_set$combine,
                          gower_reference = .elig_set$gower_reference, sid_set = .elig_set$sid_set,
                          ordinal = .elig_set$ordinal, variables = .elig_set$variables,
                          sid_variables = .elig_set$sid_variables, ps = .ps, isolation = .elig_set$isolation,
                          age_cap = .elig_set$age_cap, elig_set = ELIG_SET,
                          outside_range = .outside_all),
       predictors = list(names = .predictors, vp_set = VP_SET),
       settings = list(performance = .perf, calibration = .cal,
                       arms = ARMS, horizon = HORIZON, tau = TAU, test_level = TEST_LEVEL,
                       ntree = NTREE, seed = SEED,
                       time = TIME, status = STATUS,
                       id = ID, id_key = hvtiRtemplates:::.id_key_fingerprint(.id_key),
                       arm = ARM, imputation = IMPUTATION, imputation_use = IMPUTATION_USE,
                       imputation_m = if (!is.null(IMPUTATION)) .m,
                       # Everything read_job_data() was given, so vt-survival_explain reads the same patients and values.
                       read = list(dataset = DATASET, analysis_set = ANALYSIS_SET, where = WHERE, key = KEY,
                                   join = JOIN, join_vars = JOIN_VARS, reduce = REDUCE, join_key = JOIN_KEY))),
  # .provenance_data already holds the vp and eligibility sets' data lineage (appended
  # where each was read); their handoff records go in as artifacts.
  data = .provenance_data,
  artifacts = c(list(), if (!is.null(.vp_read)) c(.vp_read$lineage$artifacts, list(.vp_read$record)),
                c(.elig_read$lineage$artifacts, list(.elig_read$record))),
  analysis = list(time = list(variable = TIME), event = list(variable = STATUS, event = 1L, censored = 0L)),
  selection = attr(job_data$record, "selection")
)
saveRDS(vt_handoff, set_path("estimates", "vt.rds"))
```

## About this run

| Group | Item | Value |
|:---|:---|:---|
| Run | Started | 2026-12-18 15:24:07 EST |
|  | Ended | 2026-12-18 15:24:17 EST |
|  | Duration | 10 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Identifiability | at_risk: `each arm's observed outcome` | 1 |
| Job | File | vt.survival_fit.reint.vt.qmd |
|  | Template | vt.survival_fit |
|  | Subject | reint |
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
|  | Packages | randomForestSRC 3.10.0, hvtiRpropensity 1.0.0, hvtiPlotR 2.8.29, hvtiRutilities 1.5.33 |
