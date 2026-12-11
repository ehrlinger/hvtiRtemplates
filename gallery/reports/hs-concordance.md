# Concordance: every patient through every group’s model

# Concordance: every patient through every group’s model

Published

2026-12-11 03:22

An `hs-concordance` job predicts **every patient through every treatment
group’s model**. Each group’s risk-factor model was fitted by its own
`hm` job, on that group’s patients; this job reads them all, and asks of
each patient what the model for each treatment predicts at one horizon.
The corpus calls the result concordance and discordance: whether the
treatment a patient received is the one the models favor.

**This job reads models from other sets on purpose.** An `hs-setup` job
reads the `hm.rds` in its own set, so that a prediction can never be
filed against a model it did not come from. Here the crossing is the
point, so it is declared: `MODELS` below names the set each model comes
from, and every model read is recorded in this job’s provenance.

**The job has a core and an optional decision.** The core predicts and
saves. The section headed “Decision” chooses a best treatment per
patient and tables it against the treatment received. Delete that
section if the study does not make that claim; the rest of the job does
not depend on it.

**The job also tests observed against expected.** For each model and
each group received, it counts the deaths observed and sets them against
the deaths the model expects for those patients over their own
follow-up, the one-sample log-rank test. That is the p-value no pair of
curves gives. With a single model it is the whole job: a cohort scored
through a model fitted on another cohort, `GROUP` left `NULL`, and the
decision section deleted.

The design, with the three studies it was drawn from and the failures
each guard below exists for, is in
`hvtiRtemplates:dev/specs/2026-09-30-hs-concordance-design.md`; the test
and the bands are in
`dev/specs/2026-11-10-hs-oe-test-and-bands-design.md`.

Code

``` r
SUBJECT <- "dead"
TYPE    <- "approach"
.in <- knitr::current_input(dir = TRUE)
.provenance_artifacts <- list()
suppressPackageStartupMessages({
  library(TemporalHazard)
  library(hvtiRutilities)
})
# The study root is the nearest directory above this file holding _study.yml,
# so the job renders the same from the Render button, quarto render, or
# render_job(), at any depth, with no path in this document to edit.
# Without the guard in .job_setup(), an unedited job renders green over a
# meaningless analysis. In THIS file that would be a table of best treatments,
# which reads as a clinical recommendation whether or not anyone finished the
# job.
# To render a job you have not finished, leave a chunk out with the chunk
# option skip, giving the reason in quotes, or call hvtiRtemplates::stop_here()
# in a chunk to leave out everything below it. A draft lists each one in a
# callout; a final render refuses them, as it refuses an unresolved marker.
# ?stop_here has more.
.job <- hvtiRtemplates:::.job_setup(SUBJECT, TYPE, envir = environment())
.root <- .job$root
set_path <- .job$set_path
.provenance_data <- list()
# The figures draw with hvtiPlotR. Checked here, before any model is read, so a
# missing package stops the render at once rather than after the predictions.
if (!requireNamespace("hvtiPlotR", quietly = TRUE)) stop("This job needs hvtiPlotR for its figures.", call. = FALSE)
if (utils::packageVersion("hvtiPlotR") < "2.8.26") {
  stop("This job needs hvtiPlotR >= 2.8.26 for hv_group_palette(); ", utils::packageVersion("hvtiPlotR"),
       " is installed.\nUpdate it, then re-render.", call. = FALSE)
}
# Saves a figure as <name>.png and .pdf in this set's graphs/ folder,
# under the SAVE_FIGURES and FIGURES study choices.
save_figure <- function(plot, name, width = 6, height = 4, kind = "graphs", linked = FALSE) {
  hvtiRtemplates:::.save_figure(plot, set_path(kind, paste0(name, ".png")), width, height,
                                SAVE_FIGURES, FIGURES, linked)
}
# This job reads other sets' models by path, in the models chunk. It writes only
# into its own set, the comparison set that SUBJECT and TYPE name.
# The draft banners, if any, and the box under the title, after all the code above.
.job$notice
```

**final** · data `built` `built_20261211.parquet`, dated 2026-12-11 ·
rendered by gallery on gallery · hvtiRtemplates 1.7.4

## Study choices

Edit these values for this study before rendering.

Code

``` r
# The data and rows this job predicts for. Unlike hs-setup, these are this
# job's own choice, not taken from a model: each hm model was fitted on ONE
# group's rows, and this job predicts for all of them.
# Demo: the dataset this job reads, by the name _study.yml registers it under.
# "built" is the study's built dataset, whatever its file is called. A file name
# with its extension, such as "match_set.rds", reads an unregistered file from
# the study's datasets folder, and marks the report a draft.
DATASET <- "built"

# Demo: a named subset of the study dataset, such as the CABG patients alone,
# saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole.
# Only the study dataset has analysis sets, so any other DATASET needs NULL
# here. WHERE then filters the set's rows further.
ANALYSIS_SET <- NULL

# Demo: rows to keep, dplyr::filter() style, or NULL to keep every row. Keep every
# group being compared: this job predicts for all of them, from each group's model.
WHERE <- quote(!is.na(creat_pr))

# Demo: the identifier of the unit this job counts, one column. Usually the patient, "ccfid".
# Where a patient enters the study once per operation, name the study's "ccfidu" (the ccfid and
# operation date together), so each operation is its own unit. If the data has no "ccfid" column,
# the job uses MRN, then eMRN; name another column, such as "randid", if the study uses one.
ID <- "patient_id"

# Demo: the column or columns that make each row unique, checked as the data are read.
# KEY <- ID means one row per ID. Repeated measures add the visit's time or date,
# for example KEY <- c(ID, "iv_echo"): ID still names the patient or operation, KEY the row.
KEY <- ID

# Optional, and needs no edit: NULL reads the cohort alone. To join one
# registered ancillary dataset (echoes, labs), name it in JOIN. The cohort
# above decides the patients, one row each; the joined records of other
# patients are dropped and counted in the data table.
#   JOIN_VARS: the cohort columns each joined row carries; NULL carries all,
#     and a column both datasets have stops, so list only those the job needs.
#   REDUCE: NULL keeps a row per joined record, keyed on that dataset's key;
#     list(rule = "first", by = "echo_date") keeps one row per patient ("last",
#     or "nearest" with to = a cohort date column). WHERE on a joined column
#     filters the records first, so "last" with WHERE echo_type == "TTE"
#     keeps each patient's last TTE. A tie stops: picking one record
#     silently would be a hidden choice; by = c("echo_date", "echo_seq")
#     breaks it. This job models one row per
#     patient, so a long JOIN without REDUCE stops here.
#   JOIN_KEY: overrides the joined dataset's registered key.
JOIN <- NULL
JOIN_VARS <- NULL
REDUCE <- NULL
JOIN_KEY <- NULL

# The follow-up time and event columns every hm model was fitted on. NULL takes
# the columns the models recorded; set one only to confirm it. A value that
# differs from a model's stops the job, and so does a pair of models that
# disagree, because HORIZON below is one number applied to every model.
TIME <- NULL
EVENT <- NULL

# Demo: the counts this cohort must have. The invalid defaults stop an unedited
#       job before it predicts for a cohort nobody reconciled.
EXPECTED <- list(n = 725L, n_events = 406L, n_censored = 319L)

# Demo: one entry per treatment group. The NAME is the group's label and must
#       be a value of the GROUP column. The VALUE is the set whose hm job
#       fitted that group's model, "<subject>-<type>".
MODELS <- c(surgical = "dead-surgical", transcatheter = "dead-transcatheter")

# Demo: the column recording the treatment each patient actually received.
#       With ONE model, NULL puts every patient in that model's group: a
#       cohort scored through a model fitted on another cohort.
GROUP <- "approach"

# Demo: the single horizon, in TIME's own units. If the hm jobs worked in
#       years, 30 days is 30/365.25, not 30. A wrong unit gives a plausible
#       number at the wrong time, the failure with no symptom.
HORIZON <- 5

# Demo: columns a later plotting job needs beside each prediction, such as
#       age. They are saved once per patient, because the saved predictions
#       carry a row number, not a patient identifier.
CARRY <- c("age")

# Demo: how the cohort was made comparable across groups: "none", "matched"
#       or "common_support". Say which, and why, in the text above. The three
#       studies this template was drawn from made three different choices,
#       so there is no default.
OVERLAP <- "none"

# Demo: TRUE only when a MODELS entry is a path to another study's hm.rds.
#       Setting it is also your statement that the other study's time is in
#       TIME's unit: the saved model records its time column's name and no
#       unit, so this is the one check here that rests on your word. Write
#       the unit in the text above.
CROSS_STUDY <- FALSE

# The observed-against-expected test follows each patient to TAU at most. NULL
# takes the shortest of the models' last observed times, the furthest every
# model has data for; past it a model's expectation is its form running on.
TAU <- NULL

# Demo: the models whose fitting patients you have confirmed, from the study's
#       own records, are not the patients of the groups tested against them,
#       e.g. INDEPENDENT <- "pci" for a model fitted on another cohort. Only
#       these get an interval and a p-value, and only for groups with no row
#       matching the model's fitted data. The job cannot check it: no saved
#       model names its patients. A model fitted on any of the same deaths
#       makes the test meaningless, so leave a model out when unsure.
INDEPENDENT <- character()

# Demo: the level of the observed-against-expected interval. 95% because the
#       test's p-value is read against 0.05, and a reader takes an interval
#       beside a p-value for 95%. It is NOT CLEVEL's 68%: set CLEVEL's value
#       here instead for one coverage across the report. Either way the level
#       is printed beside every interval.
TEST_LEVEL <- 0.95

# Demo: the band drawn around each average expected curve, "limits_mean" or
#       "spread". There is no default, because the old habit, averaging each
#       patient's limits, needs saying for what it is:
#   "limits_mean": the average of the patients' limits, at CLEVEL (68%). It is
#     not an interval for the mean curve, wider or narrower, and is labeled so.
#   "spread": the 15th to 85th percentiles of the patients' predictions. How
#     much patients differ; not a confidence interval of anything.
#   The confidence interval of the mean curve itself waits on TemporalHazard#731.
BAND <- "limits_mean"

# How many patients' curves the spaghetti figure draws per panel. More than
# that are thinned to patients spaced evenly through the ranking of predicted
# survival, so the drawn lines keep the cohort's spread and need no seed.
SPAGHETTI_N <- 200

# Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher);
# options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package.
# SAVE_FIGURES <- FALSE saves none; FIGURES keeps only the figures whose names
# start with one of its entries, e.g. FIGURES <- c("hs-concordance-expected-km").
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
job_data <- hvtiRtemplates::read_job_data(.cfg, dataset = DATASET, analysis_set = ANALYSIS_SET,
                                          where = WHERE, id_col = ID, key_cols = KEY, join = JOIN, join_cols = JOIN_VARS,
                                          reduce = REDUCE, join_key_cols = JOIN_KEY, one_row_per_patient = TRUE)
d <- job_data$data
.provenance_data <- c(if (exists(".provenance_data")) .provenance_data else list(), list(job_data$provenance),
                      if (!is.null(job_data$provenance_join)) list(job_data$provenance_join))
knitr::kable(job_data$record, col.names = c("Data", ""))
```

| Data                |                                          |
|:--------------------|:-----------------------------------------|
| Source              | dataset `built` (built_20261211.parquet) |
| Rows read           | 800                                      |
| ID                  | `patient_id`                             |
| Identifiers dropped | none                                     |
| `!is.na(creat_pr)`  | removed 75                               |
| Rows kept           | 725 rows on 725 patients                 |

Table 1: The data this job read

Code

``` r
# unnumbered: its child chunk carries its own label and caption
if (!is.null(job_data$attrition)) {
  .fence <- strrep("`", 3)
  cat(knitr::knit_child(text = c(
    paste0(.fence, "{r}"), "#| label: tbl-data-attrition",
    paste0("#| tbl-cap: ", encodeString(paste0("Analysis set `", ANALYSIS_SET, "`: exclusions, in order"), quote = "\"")),
    "knitr::kable(job_data$attrition)", .fence
  ), envir = environment(), quiet = TRUE), sep = "\n")
}
```

## Models

Code

``` r
# Names first. They become model identifiers and the decision table's columns,
# so an empty or repeated one would make a winning model ambiguous.
if (is.null(MODELS) || !length(MODELS)) {
  stop("MODELS is unset. Name one hm set per treatment group, e.g. ",
       "c(cabg = \"dead-cabg\", pci = \"dead-pci\").", call. = FALSE)
}
.mn <- names(MODELS)
if (is.null(.mn) || anyNA(.mn) || any(!nzchar(.mn))) {
  stop("Every MODELS entry needs a name: the treatment group it models.", call. = FALSE)
}
if (anyDuplicated(.mn)) {
  stop("MODELS names must be unique; repeated: ", paste(unique(.mn[duplicated(.mn)]), collapse = ", "), ".",
       call. = FALSE)
}

# An entry with a path separator, "/" or "\\", is a path to an hm.rds; anything
# else is a set in this study. A path is refused unless CROSS_STUDY says it
# was meant, so a mistyped set name cannot quietly become a read from somewhere
# else.
.is_path <- stats::setNames(grepl("[/\\]", MODELS), .mn)
if (any(.is_path) && !isTRUE(CROSS_STUDY)) {
  stop("MODELS entr", if (sum(.is_path) == 1L) "y " else "ies ", paste(.mn[.is_path], collapse = ", "),
       " name a path, not a set. Set CROSS_STUDY <- TRUE if a model from another study is meant.",
       call. = FALSE)
}
.set_path <- file.path(hvtiRutilities::study_dir("estimates", .root), MODELS, "hm.rds")
.model_path <- stats::setNames(ifelse(.is_path, MODELS, .set_path), .mn)
.absent_model <- !file.exists(.model_path)
if (any(.absent_model)) {
  stop("No hm.rds for ", paste0(.mn[.absent_model], " (", .model_path[.absent_model], ")", collapse = ", "),
       ". Render that set's hm job first.", call. = FALSE)
}
# Two groups read through one model would compare a model with itself and
# still produce numbers. One of the three source jobs did exactly that.
.real <- normalizePath(.model_path)
if (anyDuplicated(.real)) {
  stop("MODELS entries ", paste(.mn[.real %in% .real[duplicated(.real)]], collapse = ", "),
       " resolve to the same file. Each group needs its own model.", call. = FALSE)
}

models <- list()
.times <- character()
.events <- character()
for (m in .mn) {
  # A model from another study is recorded against that study's root, which
  # is where its provenance is anchored.
  .mcfg <- if (.is_path[[m]]) study_config(start = dirname(.model_path[[m]]), require_data = FALSE) else .cfg
  .read <- hvtiRtemplates:::.read_handoff(.model_path[[m]], "hazard-regression-model", .mcfg,
                                          paste0("the hm job for ", m))
  # The time and event the hm job recorded, checked against TIME and EVENT
  # when they are set, as hm, hp and hs-setup check theirs against upstream.
  .rec <- .read$lineage$selection
  if (is.null(.rec$time) || is.null(.rec$event)) {
    stop("The hm model for ", m, " records no time and event column: it predates the data contract. ",
         "Rerun that hm job, then this one.", call. = FALSE)
  }
  hvtiRtemplates:::.check_upstream_selection(.rec, list(time = TIME, event = EVENT))
  # A start/stop model has no single covariate row per patient to predict from.
  hvtiRtemplates:::.stop_start_stop_prediction(.rec$start, paste0("the hm model for ", m))
  # A model weighted by the SAS job's WEIGHT predicts weighted events, not patients.
  hvtiRtemplates:::.stop_weighted_prediction(.rec$weight, paste0("the hm model for ", m))
  .times[[m]] <- .rec$time
  .events[[m]] <- .rec$event
  models[[m]] <- .read$value
  .provenance_data <- c(.provenance_data, .read$lineage$data)
  .provenance_artifacts <- c(.provenance_artifacts, .read$lineage$artifacts, list(.read$record))
}
# HORIZON is one number applied to every model, so the models share one time
# scale and one event.
if (length(unique(.times)) > 1L || length(unique(.events)) > 1L) {
  stop("The hm models were fitted on different time or event columns (",
       paste0(.mn, ": ", .times, " / ", .events, collapse = "; "), "). HORIZON is one number applied to ",
       "every model, so every model must share one time scale.", call. = FALSE)
}
TIME <- unname(.times[[1L]])
EVENT <- unname(.events[[1L]])
```

Code

``` r
cc <- cohort_counts(d, time_col = TIME, event_col = EVENT)
assert_cohort(d, expected = EXPECTED, time_col = TIME, event_col = EVENT)

# The three studies this template was drawn from made three overlap choices,
# and a fourth study made a fourth. Which one a study makes decides what its
# comparison means, so it is declared and saved, never defaulted.
.overlaps <- c("none", "matched", "common_support")
if (is.null(OVERLAP) || length(OVERLAP) != 1L || !OVERLAP %in% .overlaps) {
  stop("OVERLAP must be one of ", paste0("\"", .overlaps, "\"", collapse = ", "),
       ". Say in the text above how the cohort was made comparable across groups.", call. = FALSE)
}
```

Code

``` r
# Every group in the cohort must have a model: a patient whose own treatment
# has none cannot be compared with what they received. An author who means to
# leave a group out filters it with WHERE, where the choice is visible.
.selection <- attr(job_data$record, "selection")
# With one model there is nothing to compare between groups, so GROUP may be
# NULL and every patient is in that model's group. With two or more it may not:
# a patient with no recorded treatment cannot be crossed with the others.
if (is.null(GROUP) && length(models) == 1L) {
  .actual <- rep(names(models), nrow(d))
} else {
  if (!is.null(GROUP)) {
    hvtiRtemplates:::.refuse_display(GROUP, hvtiRtemplates:::.no_values(d, .selection$id, .selection$key), "GROUP")
  }
  if (is.null(GROUP) || !GROUP %in% names(d)) {
    stop("GROUP must name the column recording each patient's treatment; got ",
         if (is.null(GROUP)) "NULL" else paste0("\"", GROUP, "\""),
         ". It may be NULL only when MODELS has one entry.", call. = FALSE)
  }
  .actual <- as.character(d[[GROUP]])
}
if (anyNA(.actual)) {
  stop(sum(is.na(.actual)), " patient(s) have no value in ", GROUP, ". Filter them with WHERE.", call. = FALSE)
}
.no_model <- setdiff(unique(.actual), names(models))
if (length(.no_model)) {
  stop("Group(s) ", paste(.no_model, collapse = ", "), " in ", GROUP, " have no model in MODELS. ",
       "Add the model, or filter the group out with WHERE.", call. = FALSE)
}
# The reverse is allowed: a model no patient carries is a treatment nobody in
# this cohort received, which is a comparison worth making. It is reported.
knitr::kable(data.frame(model = names(models), patients = as.vector(table(factor(.actual, names(models))))))
```

| model         | patients |
|:--------------|---------:|
| surgical      |      460 |
| transcatheter |      265 |

Table 2: Patients who received each modeled treatment

Code

``` r
# Each model's covariates are taken from its artifact, not re-declared, so the
# list cannot drift from the screen its hm job ran. The models need not share
# them: each group's model is its own, and the table shows where they differ.
covariates <- lapply(models, function(a) unique(unlist(a$covariates, use.names = FALSE)))
for (m in names(covariates)) {
  .miss <- setdiff(covariates[[m]], names(d))
  if (length(.miss)) {
    stop("The model for ", m, " was fitted on column(s) absent from this cohort: ",
         paste(.miss, collapse = ", "), ".", call. = FALSE)
  }
}
.all_cov <- sort(unique(unlist(covariates, use.names = FALSE)))
.cov_tbl <- data.frame(covariate = .all_cov,
                       vapply(covariates, function(v) ifelse(.all_cov %in% v, "yes", ""), character(length(.all_cov))),
                       check.names = FALSE)
knitr::kable(.cov_tbl)
# `hm` fitted on covariates_to_numeric(d, ...), so the conversion is redone
# here before any model sees the data, exactly as hs-setup does.
.clash <- intersect(.all_cov, "time")
if (length(.clash)) {
  stop("A covariate is named \"time\", which collides with the horizon column predict() needs. ",
       "Rename it in the built dataset.", call. = FALSE)
}
dd <- covariates_to_numeric(d, .all_cov)
```

| covariate | surgical | transcatheter |
|:----------|:---------|:--------------|
| age       | yes      | yes           |
| hx_chf    | yes      | yes           |
| lvef      | yes      | yes           |

Table 3: Covariates in each group’s model

## Horizon and support

Code

``` r
if (!is.numeric(HORIZON) || length(HORIZON) != 1L || !is.finite(HORIZON) || HORIZON <= 0) {
  stop("HORIZON must be one positive number, in TIME's units.", call. = FALSE)
}
# Each model is checked against its OWN follow-up. One of the three source jobs
# predicted a group at 10 years whose own header said it had no 10-year data.
.max_obs <- vapply(models, function(a) {
  t <- a$reported$data$frame[[TIME]]
  if (!any(is.finite(t))) NA_real_ else max(t, na.rm = TRUE)
}, numeric(1L))
.short <- is.na(.max_obs) | .max_obs < HORIZON
if (any(.short)) {
  stop("HORIZON (", HORIZON, ") is beyond the last observed time of the model for ",
       paste0(names(models)[.short], " (", signif(.max_obs[.short], 4), ")", collapse = ", "),
       ". A model's prediction past its own follow-up is its parametric form running on, not an estimate.",
       call. = FALSE)
}
# TAU, where the observed-against-expected test stops following patients, is
# held to the same rule, against every model at once: each cell of the test
# must count deaths over the same span.
if (is.null(TAU)) TAU <- min(.max_obs)
if (!is.numeric(TAU) || length(TAU) != 1L || !is.finite(TAU) || TAU <= 0) {
  stop("TAU must be NULL or one positive number, in TIME's units.", call. = FALSE)
}
if (TAU > min(.max_obs)) {
  stop("TAU (", TAU, ") is beyond the last observed time of the model for ", names(which.min(.max_obs)), " (",
       signif(min(.max_obs), 4), "). Leave TAU NULL to stop there.", call. = FALSE)
}
```

Predicting a patient through another group’s model is the purpose of
this job, so a patient outside a model’s fitted range is not refused.
The table below counts them, per model and covariate, so a reader can
see how far each comparison reaches beyond the data behind it. What
counts as too far is a clinical judgment.

Code

``` r
support <- do.call(rbind, lapply(names(models), function(m) {
  frame <- models[[m]]$reported$data$frame
  do.call(rbind, lapply(covariates[[m]], function(v) {
    if (!is.numeric(frame[[v]]) || !is.numeric(dd[[v]])) return(NULL)
    lo <- min(frame[[v]], na.rm = TRUE)
    hi <- max(frame[[v]], na.rm = TRUE)
    data.frame(model = m, covariate = v, fitted_min = lo, fitted_max = hi,
               below = sum(dd[[v]] < lo, na.rm = TRUE), above = sum(dd[[v]] > hi, na.rm = TRUE))
  }))
}))
knitr::kable(support, row.names = FALSE, digits = 3)
```

| model         | covariate | fitted_min | fitted_max | below | above |
|:--------------|:----------|-----------:|-----------:|------:|------:|
| surgical      | age       |         32 |         98 |     0 |     3 |
| surgical      | hx_chf    |          0 |          1 |     0 |     0 |
| surgical      | lvef      |         20 |         75 |     0 |     0 |
| transcatheter | age       |         35 |        100 |     5 |     0 |
| transcatheter | hx_chf    |          0 |          1 |     0 |     0 |
| transcatheter | lvef      |         22 |         73 |     1 |     7 |

Table 4: Patients outside each model’s fitted range, by covariate

## Predictions

⚠️ **The confidence limits here are about 68%, not 95%.** `CLEVEL` is
`0.68268948`, plus or minus one standard error, the SAS `HAZPRED`
convention that `hs-setup` also uses. A 95% band is nearly twice as
wide. The limits travel in the saved artifact, so **state the coverage
wherever they are shown.**

Code

``` r
# SAS convention, not a study choice: +/-1 SD, NOT 95%, with survival limits on
# the logit scale. hs-setup and hp use both; changing them here alone would put
# two coverages side by side with nothing saying so.
CLEVEL <- 0.68268948

pred <- do.call(rbind, lapply(names(models), function(m) {
  nd <- dd[, covariates[[m]], drop = FALSE]
  nd$time <- HORIZON
  p <- predict(models[[m]]$reported, newdata = nd, type = "survival",
               se.fit = TRUE, level = CLEVEL, conf.type = "logit")
  data.frame(row = seq_len(nrow(dd)), group = .actual, model = m,
             fit = p$fit, se.fit = p$se.fit, lower = p$lower, upper = p$upper)
}))

# A missing prediction is a failed one, and is caught before the range check,
# which would otherwise pass an all-NA result silently.
.bad <- !is.finite(pred$fit)
if (any(.bad)) {
  stop(sum(.bad), " of ", nrow(pred), " predictions are NA or non-finite, from model(s) ",
       paste(unique(pred$model[.bad]), collapse = ", "), ".", call. = FALSE)
}
# A finite fit with NA limits has one of two causes, and the fixes differ.
# Without a usable variance matrix, predict() returns se.fit as NA, and every
# limit with it. With one, a limit can still be undefined at the boundary: the
# logit limits need 0 < survival < 1, so a prediction of exactly 1 (or 0) has
# none. Left alone, either NA reaches the decision below, which stops on
# "missing value where TRUE/FALSE needed" and names neither the model nor the
# cause. This stops even where the decision is deleted: predictions without
# limits are not a result to save.
.no_cl <- !is.finite(pred$lower) | !is.finite(pred$upper)
.no_se <- .no_cl & !is.finite(pred$se.fit)
if (any(.no_se)) {
  stop("No confidence limits from the model(s) for ", paste(unique(pred$model[.no_se]), collapse = ", "),
       ": the hm fit has no usable variance matrix, missing or with a standard error ",
       "that is not finite, so no difference between groups can be judged. Refit that ",
       "group's hm model with fewer candidate covariates or with its shapes fixed.", call. = FALSE)
}
if (any(.no_cl)) {
  stop(sum(.no_cl), " of ", nrow(pred), " predictions from model(s) ",
       paste(unique(pred$model[.no_cl]), collapse = ", "), " have a standard error but no ",
       "confidence limits: the logit limits are undefined where predicted survival at ",
       "HORIZON is exactly 0 or 1 (here ", paste(unique(signif(pred$fit[.no_cl], 3)), collapse = ", "),
       "). Check HORIZON and the patients predicted there.", call. = FALSE)
}
stopifnot(all(pred$fit >= 0 & pred$fit <= 1))

# One row per patient: the treatment received and the CARRY columns a plotting
# job needs. The patient identifier is never saved: a study's ID can be the
# medical record number, and this file travels.
.id_col <- attr(job_data$record, "selection")$id
.carry_bad <- CARRY[tolower(CARRY) %in% tolower(c(.id_col, ID, "mrn", "emrn"))]
if (length(.carry_bad)) {
  stop("CARRY may not name a patient identifier: ", paste(.carry_bad, collapse = ", "), ".", call. = FALSE)
}
# `row` and `group` are the frame's own columns; a CARRY column of either name
# would sit beside them under the same name, and a reader takes the first.
.carry_clash <- intersect(CARRY, c("row", "group"))
if (length(.carry_clash)) {
  stop("CARRY may not name ", paste(.carry_clash, collapse = ", "), ": the saved frame already has ",
       "`row` and `group` columns. The treatment received is saved as `group` whatever GROUP is called.",
       call. = FALSE)
}
.carry_miss <- setdiff(CARRY, names(d))
if (length(.carry_miss)) {
  stop("CARRY names column(s) not in the cohort: ", paste(.carry_miss, collapse = ", "), ".",
       hvtiRtemplates:::.column_case_hint(.carry_miss, names(d)), call. = FALSE)
}
patients <- data.frame(row = seq_len(nrow(d)), group = .actual)
patients <- cbind(patients, d[, CARRY, drop = FALSE])

# The mean beside the median and the 15th and 85th percentiles, because the
# average curve below is a MEAN: when a few high-risk patients pull it down, it
# sits below the median, and this table shows that before anyone has to
# argue it. Percentiles are R's default, type 7.
summary_tbl <- do.call(rbind, lapply(split(pred, list(pred$model, pred$group), drop = TRUE), function(g) {
  q <- stats::quantile(g$fit, c(0.15, 0.85), names = FALSE, type = 7)
  data.frame(model = g$model[[1L]], group = g$group[[1L]], n = nrow(g), mean = mean(g$fit), q15 = q[[1L]],
             median = stats::median(g$fit), q85 = q[[2L]])
}))
knitr::kable(summary_tbl, row.names = FALSE, digits = 4)
```

| model         | group         |   n |   mean |    q15 | median |    q85 |
|:--------------|:--------------|----:|-------:|-------:|-------:|-------:|
| surgical      | surgical      | 460 | 0.7449 | 0.6136 | 0.7702 | 0.8758 |
| transcatheter | surgical      | 460 | 0.7305 | 0.6226 | 0.7468 | 0.8401 |
| surgical      | transcatheter | 265 | 0.5712 | 0.3477 | 0.5886 | 0.7769 |
| transcatheter | transcatheter | 265 | 0.5942 | 0.4330 | 0.6001 | 0.7474 |

Table 5: Predicted survival at 5, by model and treatment received

## Observed against expected

Two curves give no p-value. This section gives one: for each model and
each group received, the **deaths observed** against the **deaths the
model expects** for those same patients, each followed for as long as
they actually were. A patient’s expected deaths are the model’s
cumulative hazard at that patient’s own follow-up, and the group’s are
their sum, E. The ratio O/E, its exact Poisson interval and the
chi-squared test of O against E are the one-sample log-rank test
(Breslow 1975; Finkelstein, Muzikansky and Schoenfeld 2003).

Five things to say beside the result:

- **A test needs a model fitted on other patients, and only you can
  confirm that.** O and E are never independent: both run over each
  patient’s own follow-up, which ends at their death when there is one.
  The test rests instead on O - E against a fixed reference, and a model
  estimated from the same deaths it is tested against is not fixed: it
  has learned those deaths, E is pulled toward O, the fit looks better
  than it is, and the p-value has no valid reference distribution. No
  saved model carries a patient identifier, so this job cannot prove
  which patients fitted it. A cell therefore gets an interval and a
  p-value only when its model is named in `INDEPENDENT`, your statement
  from the study’s own records that the patients who fitted it are not
  this group’s, AND no row of the group matches a row of the model’s
  fitted data. Every other cell shows O, E and O/E as a description,
  with no inference, and says why.
- **Matching rows are a warning, not an identification.** `in_fit`
  counts the group’s rows whose covariates, follow-up and event equal a
  row the model was fitted on. Two patients can share those values, and
  a re-extracted dataset can differ in a decimal, so a match is a reason
  to withhold the test, never proof of who the patients are, and no
  match is no proof of independence.
- **The model’s own uncertainty is not in the test.** E is treated as
  fixed even for an independent model. When it was fitted on a cohort
  much larger than this one that is a small omission; with cohorts of
  similar size the p-value is optimistic. Adding it waits on
  TemporalHazard#731.
- **Follow-up stops at `TAU`.** Past the last time a model has data for,
  its expectation is its parametric form running on, so deaths and
  expectations are both counted to `TAU` and no further, and the figures
  stop there too.
- **A large p-value is not evidence of agreement.** The test asks
  whether the deaths depart from the model’s expectation by more than
  chance allows. It does not measure agreement. A small group, or one
  with few deaths, rarely rejects even a poorly calibrated model, so
  read O/E and its interval for how close the model is, and a
  nonsignificant result only as no detected departure.

Code

``` r
# The cohort's own follow-up and event, the deaths the models' expectations are
# counted against. Both are this job's TIME and EVENT, which every model shares.
.time <- d[[TIME]]
.event <- d[[EVENT]]
if (anyNA(.time) || anyNA(.event) || !all(.event %in% c(0, 1))) {
  stop("The observed-against-expected test needs every patient's ", TIME, " and a 0/1 ", EVENT,
       " with none missing.", call. = FALSE)
}
.t_oe <- pmin(.time, TAU)
.ev_oe <- as.integer(.event == 1 & .time <= TAU)
.groups <- intersect(names(models), unique(.actual))
if (!is.character(INDEPENDENT) || anyNA(INDEPENDENT) || length(setdiff(INDEPENDENT, names(models)))) {
  stop("INDEPENDENT must name models in MODELS; got ", paste(setdiff(INDEPENDENT, names(models)), collapse = ", "),
       ".", call. = FALSE)
}

# Rows of a group that equal a row of the model's fitted data, on its
# covariates, follow-up and event. A factor is keyed by its label, never its
# code: the fitted frame holds one group's levels and this cohort all of them.
# Rows are matched as multisets, so two patients who share every value are
# counted no more often than the fit holds them. This flags overlap; it does
# not identify anyone, and finding none proves nothing.
.row_key <- function(frame, cols) {
  do.call(paste, c(lapply(cols, function(v) {
    x <- frame[[v]]
    if (is.numeric(x)) sprintf("%.15g", x) else as.character(x)
  }), sep = "\r"))
}

oe <- do.call(rbind, lapply(names(models), function(m) {
  nd <- dd[, covariates[[m]], drop = FALSE]
  nd$time <- .t_oe
  h <- predict(models[[m]]$reported, newdata = nd, type = "cumulative_hazard")
  if (any(!is.finite(h))) {
    stop(sum(!is.finite(h)), " expected cumulative hazard(s) from the model for ", m, " are not finite. ",
         "A follow-up of exactly 0 can do this for a model whose early phase has nu > 0 and m = 0.", call. = FALSE)
  }
  .cols <- c(covariates[[m]], TIME, EVENT)
  .fitted <- .row_key(models[[m]]$reported$data$frame, .cols)
  .ours <- .row_key(dd, .cols)
  .tf <- table(.fitted)
  do.call(rbind, lapply(.groups, function(g) {
    rows <- .actual == g
    .tg <- table(.ours[rows])
    .k <- intersect(names(.tg), names(.tf))
    inside <- as.integer(sum(pmin(.tg[.k], .tf[.k])))
    inference <- if (inside > 0L) {
      "none: rows match the fit"
    } else if (!m %in% INDEPENDENT) {
      "none: independence not confirmed"
    } else {
      "tested"
    }
    r <- hvtiRtemplates:::.one_sample_logrank(.ev_oe[rows], h[rows], TEST_LEVEL)
    if (inference != "tested") r[c("lower", "upper", "chisq", "p")] <- NA_real_
    data.frame(model = m, group = g, inference = inference, in_fit = inside, r)
  }))
}))
# Captions too long for a chunk option line, built here.
.cap_oe <- paste0("Observed against model-expected deaths to ", signif(TAU, 4), ", by model and treatment received, with ",
                  100 * TEST_LEVEL, "% intervals")
cat("Follow-up is counted to TAU = ", signif(TAU, 4), " (", TIME, "'s units); ", sum(.time > TAU),
    " patient(s) followed longer are censored there. Intervals are ", 100 * TEST_LEVEL, "%.\n", sep = "")
```

Follow-up is counted to TAU = 34.43 (iv_dead’s units); 1 patient(s)
followed longer are censored there. Intervals are 95%.

Code

``` r
knitr::kable(transform(oe[c("model", "group", "inference", "in_fit", "n", "observed", "expected", "ratio", "lower", "upper",
                            "chisq", "p")], p = hvtiRtemplates:::.format_p(p)), row.names = FALSE, digits = 4)
```

| model | group | inference | in_fit | n | observed | expected | ratio | lower | upper | chisq | p |
|:---|:---|:---|---:|---:|---:|---:|---:|---:|---:|---:|:---|
| surgical | surgical | none: rows match the fit | 460 | 460 | 231 | 231.0000 | 1.0000 | NA | NA | NA | NA |
| surgical | transcatheter | none: independence not confirmed | 0 | 265 | 175 | 189.4746 | 0.9236 | NA | NA | NA | NA |
| transcatheter | surgical | none: independence not confirmed | 0 | 460 | 231 | 258.0767 | 0.8951 | NA | NA | NA | NA |
| transcatheter | transcatheter | none: rows match the fit | 265 | 265 | 175 | 174.9956 | 1.0000 | NA | NA | NA | NA |

Table 6: Observed against model-expected deaths to 34.43, by model and
treatment received, with 95% intervals

### The average expected curve

Each model’s average expected curve is the mean of its patients’
predicted survival, over a grid to `TAU`, set against the Kaplan-Meier
estimate of the same patients, with the test above in each panel’s
title. The band around the average curve is the one `BAND` names, and
its label says what it is: neither choice is the confidence interval of
the mean curve, which waits on TemporalHazard#731. The average of the
patients’ limits is not a bound on that interval either: the limits are
formed on the logit scale, and averaging them after transforming back
can fall inside the mean curve’s own interval. ⚠️ With `limits_mean` the
patients’ limits are `CLEVEL`’s **68%**; the Kaplan-Meier band is
**95%**. Both curves stop at `TAU`, where the test stops counting.

Code

``` r
# The grid runs to TAU, where the test and the Kaplan-Meier stop, and no
# further. It holds HORIZON when HORIZON is within it, so the average curve can
# be checked against the predictions table there; a grid point within rounding
# of HORIZON is dropped for it, as hs-setup does. A HORIZON past TAU is checked
# by a prediction of its own instead, and is not drawn.
.grid <- seq(0, TAU, length.out = 51L)[-1L]
if (HORIZON <= TAU) .grid <- sort(c(.grid[abs(.grid - HORIZON) > 1e-8 * TAU], HORIZON))
.at <- match(HORIZON, .grid)
if (!is.numeric(SPAGHETTI_N) || length(SPAGHETTI_N) != 1L || !is.finite(SPAGHETTI_N) || SPAGHETTI_N < 1) {
  stop("SPAGHETTI_N must be one positive number.", call. = FALSE)
}
# BAND is checked before any prediction, by the helper that draws it. Only
# "limits_mean" needs the patients' limits, and the delta method over every
# patient and grid time is the costly part, so "spread" asks for none.
invisible(hvtiRtemplates:::.cohort_curve_band(matrix(1), matrix(1), matrix(1), BAND, CLEVEL))
.limits <- identical(BAND, "limits_mean")

curves <- list()
.lines <- list()
for (m in names(models)) {
  .nd <- dd[rep(seq_len(nrow(dd)), times = length(.grid)), covariates[[m]], drop = FALSE]
  .nd$time <- rep(.grid, each = nrow(dd))
  .p <- predict(models[[m]]$reported, newdata = .nd, type = "survival", se.fit = .limits, level = CLEVEL,
                conf.type = "logit")
  # Patients in rows, grid times in columns: the frame repeats the patients once per time.
  .s <- matrix(if (.limits) .p$fit else .p, nrow = nrow(dd))
  .lo <- if (.limits) matrix(.p$lower, nrow = nrow(dd))
  .hi <- if (.limits) matrix(.p$upper, nrow = nrow(dd))
  for (g in .groups) {
    rows <- .actual == g
    .b <- hvtiRtemplates:::.cohort_curve_band(.s[rows, , drop = FALSE], if (.limits) .lo[rows, , drop = FALSE],
                                              if (.limits) .hi[rows, , drop = FALSE], BAND, CLEVEL)
    # The curve drawn must be the mean of the patients' predictions the table
    # reports, and the limits' average the mean of theirs. Separate predict()
    # calls build the two, so a change to either would part them silently.
    .ph <- pred[pred$model == m & pred$group == g, , drop = FALSE]
    .avg <- if (is.na(.at)) {
      .h <- dd[rows, covariates[[m]], drop = FALSE]
      .h$time <- HORIZON
      .hp <- predict(models[[m]]$reported, newdata = .h, type = "survival", se.fit = .limits, level = CLEVEL,
                     conf.type = "logit")
      if (.limits) colMeans(.hp[c("fit", "lower", "upper")]) else c(fit = mean(.hp))
    } else {
      c(fit = .b$mean[.at], lower = .b$lower[.at], upper = .b$upper[.at])
    }
    stopifnot(isTRUE(all.equal(unname(.avg[["fit"]]), mean(.ph$fit))))
    if (.limits) {
      stopifnot(isTRUE(all.equal(unname(.avg[["lower"]]), mean(.ph$lower))),
                isTRUE(all.equal(unname(.avg[["upper"]]), mean(.ph$upper))))
    }
    curves[[length(curves) + 1L]] <- data.frame(model = m, group = g, time = c(0, .grid), mean = c(1, .b$mean),
                                                lower = c(1, .b$lower), upper = c(1, .b$upper))
    # The spaghetti's patients: all of them, or SPAGHETTI_N spaced evenly through
    # the ranking of survival at the grid's end, so the thinned lines keep the spread.
    .pick <- which(rows)
    .pick <- .pick[order(.s[.pick, length(.grid)])]
    if (length(.pick) > SPAGHETTI_N) .pick <- .pick[unique(round(seq(1, length(.pick), length.out = SPAGHETTI_N)))]
    .lines[[length(.lines) + 1L]] <- data.frame(model = m, group = g, patient = rep(.pick, each = length(.grid) + 1L),
                                                time = c(0, .grid), surv = as.vector(t(cbind(1, .s[.pick, , drop = FALSE]))))
  }
}
curves <- do.call(rbind, curves)
.lines <- do.call(rbind, .lines)
.band_label <- attr(.b, "label")
.cap_km <- paste0("Kaplan-Meier survival of each group received, with 95% limits, against the average survival each ",
                  "model expects for the same patients. Band: ", .band_label, ".")
.cap_spaghetti <- paste0("Each patient's predicted survival (thin lines; at most ", SPAGHETTI_N, " per panel, spaced ",
                         "evenly through the ranking at the last time) and their average (heavy line), the average ",
                         "expected curve above.")

# Each panel's title carries its test, so the picture that cannot give a
# p-value sits beside the number that does.
.panel <- function(m, g) {
  r <- oe[oe$model == m & oe$group == g, , drop = FALSE]
  test <- if (r$inference != "tested") {
    paste0("O/E ", formatC(r$ratio, digits = 2, format = "f"), " (no test: ", sub("^none: ", "", r$inference), ")")
  } else {
    paste0("O/E ", formatC(r$ratio, digits = 2, format = "f"), " (", 100 * TEST_LEVEL, "% ",
           formatC(r$lower, digits = 2, format = "f"), " to ", formatC(r$upper, digits = 2, format = "f"),
           "), P ", hvtiRtemplates:::.format_p(r$p))
  }
  paste0("received ", g, ", ", m, " model\n", test)
}
curves$panel <- mapply(.panel, curves$model, curves$group)
.lines$panel <- mapply(.panel, .lines$model, .lines$group)

# The Kaplan-Meier estimate of each group received, to TAU, as the test counts
# it, with 95% limits, as steps. A limit survfit() leaves undefined, as at a
# survival of 0, stays NA and that stretch of the band is not drawn.
.km <- do.call(rbind, lapply(.groups, function(g) {
  rows <- .actual == g
  step <- hvtiRtemplates:::.km_steps(.t_oe[rows], .ev_oe[rows], 0.95)
  step$group <- g
  step
}))
# One copy per panel, in step order: merge() would reorder the steps.
.pan <- unique(curves[c("model", "group", "panel")])
.km <- do.call(rbind, lapply(seq_len(nrow(.pan)), function(i) {
  k <- .km[.km$group == .pan$group[[i]], , drop = FALSE]
  k$panel <- .pan$panel[[i]]
  k
}))
# The band only where survfit() defines both limits.
.km_band <- .km[!is.na(.km$lower) & !is.na(.km$upper), , drop = FALSE]
```

Code

``` r
.cols <- hvtiRtemplates:::.group_colors(c("Kaplan-Meier", "Expected"))
.fig <- ggplot2::ggplot(mapping = ggplot2::aes(x = .data$time)) +
  ggplot2::geom_ribbon(data = .km_band, ggplot2::aes(ymin = 100 * .data$lower, ymax = 100 * .data$upper, fill = "Kaplan-Meier"),
                       alpha = 0.15) +
  ggplot2::geom_path(data = .km, ggplot2::aes(y = 100 * .data$surv, color = "Kaplan-Meier")) +
  ggplot2::geom_ribbon(data = curves, ggplot2::aes(ymin = 100 * .data$lower, ymax = 100 * .data$upper, fill = "Expected"),
                       alpha = 0.25) +
  ggplot2::geom_line(data = curves, ggplot2::aes(y = 100 * .data$mean, color = "Expected"), linewidth = 0.8) +
  ggplot2::facet_wrap(~panel) +
  ggplot2::scale_color_manual(values = .cols, name = NULL) +
  ggplot2::scale_fill_manual(values = .cols, name = NULL) +
  ggplot2::scale_y_continuous(limits = c(0, 100)) +
  ggplot2::labs(x = TIME, y = "Survival (%)") +
  hvtiPlotR::theme_hv_manuscript(base_size = 12) +
  ggplot2::theme(legend.position = "top")
# Two panels a row on the page's 6.5 in, as tall as the rows need up to its 9 in.
.npanel <- length(unique(curves$panel))
save_figure(.fig, "hs-concordance-expected-km", width = 6.5, height = min(9, 1 + 2.75 * ceiling(.npanel / 2)))
.fig
```

![](assets/65950e85dda860b4cdb966b0e16bae81.png)

Figure 1: Kaplan-Meier survival of each group received, with 95% limits,
against the average survival each model expects for the same patients.
Band: Average of the patients’ 68% limits (not an interval for the mean
curve).

Code

``` r
.fig <- ggplot2::ggplot(.lines, ggplot2::aes(x = .data$time, y = 100 * .data$surv)) +
  ggplot2::geom_line(ggplot2::aes(group = .data$patient), alpha = 0.15, color = "gray40") +
  ggplot2::geom_line(data = curves, ggplot2::aes(y = 100 * .data$mean), linewidth = 1) +
  ggplot2::facet_wrap(~panel) +
  ggplot2::scale_y_continuous(limits = c(0, 100)) +
  ggplot2::labs(x = TIME, y = "Predicted survival (%)") +
  hvtiPlotR::theme_hv_manuscript(base_size = 12)
save_figure(.fig, "hs-concordance-spaghetti", width = 6.5, height = min(9, 1 + 2.75 * ceiling(.npanel / 2)))
.fig
```

![](assets/3fe82c4662d5baa99027f12d30d36edd.png)

Figure 2: Each patient’s predicted survival (thin lines; at most 200 per
panel, spaced evenly through the ranking at the last time) and their
average (heavy line), the average expected curve above.

## Decision

A patient’s **best-predicted** treatment is the model giving the highest
survival. It is called **optimal** only when the choice is separated:
the best model’s lower limit lies above the runner-up’s upper limit.
Point estimates that differ in the fourth decimal are not a choice, and
exact equality would not catch them. The limits are about 68%, so
“separated” means separated at that coverage. The template sets no
clinical tolerance of its own; what difference in survival matters is
the study’s to say.

Code

``` r
# Demo: optional. A named list, model -> the logical column saying which
#       patients were eligible for that treatment. An ineligible prediction
#       takes no part in the choice and is left unchanged in `pred`.
ELIGIBLE <- list()
```

Code

``` r
.wide <- function(col) {
  w <- vapply(names(models), function(m) pred[[col]][pred$model == m], numeric(nrow(d)))
  matrix(w, nrow = nrow(d), dimnames = list(NULL, names(models)))
}
.fit <- .wide("fit")
.lo <- .wide("lower")
.hi <- .wide("upper")
# An unnamed entry would be skipped by the loop below, leaving every model
# eligible: a malformed eligibility rule must stop, not become an unmasked choice.
if (length(ELIGIBLE) && (is.null(names(ELIGIBLE)) || any(!nzchar(names(ELIGIBLE))) ||
                           anyDuplicated(names(ELIGIBLE)))) {
  stop("Every ELIGIBLE entry needs a unique name: the model it applies to.", call. = FALSE)
}
for (m in names(ELIGIBLE)) {
  if (!m %in% names(models)) stop("ELIGIBLE names ", m, ", which is not in MODELS.", call. = FALSE)
  .ok <- d[[ELIGIBLE[[m]]]]
  if (!is.logical(.ok) || anyNA(.ok)) {
    stop("ELIGIBLE column for ", m, " must be logical with no missing values.", call. = FALSE)
  }
  .fit[!.ok, m] <- NA
}

.choose <- function(i) {
  f <- .fit[i, ]
  ok <- which(!is.na(f))
  if (length(ok) < 2L) {
    return(c(best = if (length(ok)) names(f)[ok] else NA_character_, optimal = NA_character_, tie = "FALSE"))
  }
  o <- ok[order(f[ok], decreasing = TRUE)]
  tie <- f[o[1L]] == f[o[2L]]
  separated <- !tie && .lo[i, o[1L]] > .hi[i, o[2L]]
  c(best = if (tie) NA_character_ else names(f)[o[1L]],
    optimal = if (separated) names(f)[o[1L]] else NA_character_,
    tie = as.character(tie))
}
.ch <- vapply(seq_len(nrow(d)), .choose, character(3L))
decision <- data.frame(row = seq_len(nrow(d)), group = .actual,
                       best = .ch["best", ], optimal = .ch["optimal", ], tie = .ch["tie", ] == "TRUE")

.levels <- names(models)
# A tie, or a patient with fewer than two eligible models, has no best model.
# They are counted in their own columns so every patient is in the table.
.best_lbl <- ifelse(decision$tie, "(tie)", ifelse(is.na(decision$best), "(no choice)", decision$best))
best_tbl <- table(received = factor(decision$group, .levels),
                  best = factor(.best_lbl, c(.levels, "(tie)", "(no choice)")))
.sep <- !is.na(decision$optimal)
.optimal_caption <- paste0("Treatment received against optimal treatment, the ", sum(.sep),
                           " patients whose choice is separated at ~68%; ", sum(!.sep), " are not")
cat(sum(decision$tie), "patient(s) have an exact tie between their two best models.\n")
```

    0 patient(s) have an exact tie between their two best models.

Code

``` r
knitr::kable(best_tbl)
```

|               | surgical | transcatheter | (tie) | (no choice) |
|:--------------|---------:|--------------:|------:|------------:|
| surgical      |      349 |           111 |     0 |           0 |
| transcatheter |      100 |           165 |     0 |           0 |

Table 7: Treatment received against best-predicted treatment, every
patient

Code

``` r
knitr::kable(table(received = factor(decision$group[.sep], .levels), optimal = factor(decision$optimal[.sep], .levels)))
```

|               | surgical | transcatheter |
|:--------------|---------:|--------------:|
| surgical      |        0 |             3 |
| transcatheter |        0 |            14 |

Table 8: Treatment received against optimal treatment, the 17 patients
whose choice is separated at ~68%; 708 are not

## Save

Code

``` r
# Read by the plotting jobs in this set. `clevel`, `horizon` and `overlap`
# travel with the estimates because each changes what the numbers mean, and a
# reader of the file should not have to recover them from prose; `tau` and
# `test_level` travel with the observed-against-expected table `oe` for the
# same reason. The grid curves the figures draw are not saved: they are
# recomputed from the models in seconds.
art <- list(pred = pred, patients = patients, horizon = HORIZON, time = TIME, clevel = CLEVEL,
            models = MODELS, covariates = covariates, support = support, overlap = OVERLAP,
            oe = oe, tau = TAU, test_level = TEST_LEVEL, band = BAND,
            decision = if (exists("decision")) decision else NULL)
art <- hvtiRtemplates:::.attach_handoff_lineage(
  art,
  data = .provenance_data,
  artifacts = .provenance_artifacts,
  analysis = list(
    time = list(variable = TIME),
    event = list(variable = EVENT, event = 1L, censored = 0L)
  ),
  cohort = cc
)
saveRDS(art, set_path("estimates", "hs-concordance.rds"))
```

## About this run

| Group | Item | Value |
|:---|:---|:---|
| Run | Started | 2026-12-11 03:21:54 EST |
|  | Ended | 2026-12-11 03:21:59 EST |
|  | Duration | 5 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Job | File | hs.concordance.dead.approach.qmd |
|  | Template | hs.concordance |
|  | Subject | dead |
|  | Type | approach |
|  | hvtiRtemplates | 1.7.4 |
| Dataset `built` | Version file | built_20261211.parquet |
|  | Version date | 2026-12-11 |
|  | Source file | built.rds |
|  | Rows kept | 725 rows on 725 patients |
|  | WHERE | `!is.na(creat_pr)` |
|  | sha256 | d99147a5c095 |
|  | Manifest | current |
| Upstream | Handoff | `dead-surgical/hz.rds` (hazard-shape-model), rendered not recorded |
|  | Handoff | `dead-surgical/hm.rds` (hazard-regression-model), rendered 2026-12-11 03:21:15 -0500, data built_20261211.parquet |
|  | Handoff | `dead-transcatheter/hz.rds` (hazard-shape-model), rendered not recorded |
|  | Handoff | `dead-transcatheter/hm.rds` (hazard-regression-model), rendered 2026-12-11 03:21:41 -0500, data built_20261211.parquet |
| Reproducibility | renv | not active |
|  | Packages | TemporalHazard 1.4.1, hvtiRutilities 1.5.32, hvtiPlotR 2.8.28 |
