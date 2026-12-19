# Imputation

# Imputation

Published

2026-12-19 10:46

This job fills the missing values of the columns named in `IMPUTE` and
writes the completed data as a dataset of their own, which the analysis
jobs then read in place of the study dataset. It is a step of the vars
pipeline: the study’s vars pieces run first, so a transformed column
such as `age_ln` is imputed itself and never recomputed from an imputed
`age` afterwards (transform, then impute: von Hippel 2009,
doi:10.1111/j.1467-9531.2009.01217.x).

`METHOD` chooses one of three:

- `"mean"` fills each missing value with its column’s mean, as
  `%vars(missing=1, impute=1)` and `PROC STANDARD ... REPLACE` did. It
  writes `imputed_mean`, one row per patient. It is for the first cuts
  of a model, not for its final estimates: every filled value is the
  same number, so it understates the uncertainty.
- `"mice"` draws `M` completed datasets by chained equations, `mice`’s
  default method for each column, as `PROC MI` did in `%mult_imput`. It
  writes `imputed_mi`, the `M` copies stacked and numbered in `.imp`.
- `"rf"` draws them the same way, with random forests in place of each
  column’s regression, which follows interactions and curves that a
  regression is not told about.

The outcome is never imputed. Patients without it are left out of the
written data, and the report counts them. With `"mice"` and `"rf"` the
outcome informs the draws: the event indicator and the Nelson-Aalen
cumulative hazard, which White and Royston (2009, doi:10.1002/sim.3618)
recommend over the raw follow-up time. Imputing without the outcome
pulls every association with it toward zero.

Each dataset is written as a file and registered only after a draft has
been read (`REGISTER` below), so the data registered are the data
someone checked. A job reads them with `DATASET <- "imputed_mean"`, or
with `DATASET <- "imputed_mi"` and `KEY <- c(ID, ".imp")`, one
imputation at a time.

Code

``` r
# unnumbered: setup, and the box under the title
# add_job() writes SUBJECT and TYPE from the file's name.
SUBJECT <- "study"
TYPE    <- "imputation"
.in <- knitr::current_input(dir = TRUE)
suppressPackageStartupMessages({
  library(hvtiRutilities)
  library(hvtiRimputation)
  library(hvtiPlotR)
})
# impute_multiple() requires predictors from 0.1.5, so no draw can leave the outcome out by accident, and
# imputation_chain(), which the convergence figure draws, arrived in 0.1.6.
if (utils::packageVersion("hvtiRimputation") < "0.1.6") {
  stop("This job needs hvtiRimputation >= 0.1.6, for imputation_chain() and predictors in impute_multiple(); ",
       utils::packageVersion("hvtiRimputation"), " is installed.", call. = FALSE)
}
# To render a job you have not finished, leave a chunk out with the chunk
# option skip, giving the reason in quotes, or call hvtiRtemplates::stop_here()
# in a chunk to leave out everything below it. A draft lists each one in a
# callout; a final render refuses them, as it refuses an unresolved marker.
# ?stop_here has more.
.job <- hvtiRtemplates:::.job_setup(SUBJECT, TYPE, envir = environment())
.root <- .job$root
set_path <- .job$set_path
.provenance_data <- list()
# The draft banners, if any, and the box under the title, after all the code above.
.job$notice
```

**final** · data `built` `built_20261219.parquet`, dated 2026-12-19 ·
rendered by gallery on gallery · hvtiRtemplates 1.7.8

## Study choices

Code

``` r
# MIGRATE-BEGIN: mi-data
# Demo: the dataset this job reads, by the name _study.yml registers it under.
# "built" is the study dataset, which is what this job is for: it imputes the
# whole cohort once, and every analysis reads the result.
DATASET <- "built"
# MIGRATE-END: mi-data

# Demo: NULL, to impute the whole dataset, or a named analysis set, such as the CABG
# patients alone, saved by hvtiRdatabuild::write_analysis_set(). The draws use only
# the rows read, so a subset imputed on its own is filled from its own patients.
ANALYSIS_SET <- NULL

# Demo: rows to keep, dplyr::filter() style, or NULL to keep every row:
#   WHERE <- quote(age >= 18)
WHERE <- NULL

# Demo: the identifier of the unit this job counts, one column. Usually the patient, "ccfid".
ID <- "patient_id"

# Demo: the column or columns that make each row unique, checked as the data are read.
KEY <- ID

# Optional, and needs no edit: NULL reads the cohort alone. To join one
# registered ancillary dataset (echoes, labs), name it in JOIN. The cohort
# above decides the patients, one row each; the joined records of other
# patients are dropped and counted in the data table.
#   JOIN_VARS: the cohort columns each joined row carries; NULL carries all,
#     and a column both datasets have stops, so list only those the job needs.
#   REDUCE: list(rule = "first", by = "echo_date") keeps one row per patient
#     ("last", or "nearest" with to = a cohort date column). A tie stops.
#     The imputation models treat rows as patients, so a long JOIN without REDUCE stops here.
#   JOIN_KEY: overrides the joined dataset's registered key.
JOIN <- NULL
JOIN_VARS <- NULL
REDUCE <- NULL
JOIN_KEY <- NULL

# Demo: the study's vars pieces to run first, functions in its R/vars.R, such as
# VARS <- "vars_transforms". add_vars() writes that file. They make the transformed
# columns before anything is imputed, so a log or a square is imputed as a column of
# its own; computing it again from an imputed value afterwards is passive imputation,
# which bends the relationships the model will estimate. NULL runs none.
VARS <- NULL

# MIGRATE-BEGIN: mi-impute
# Demo: the columns to fill, transformed columns by their own names, such as "age_ln".
# Never the outcome. A column with more than MAX_MISSING of its values missing is
# left out and keeps its missing values; the report lists it.
IMPUTE <- "creat_pr"
# MIGRATE-END: mi-impute

# Demo: the largest share of a column that may be missing for it to be imputed.
# The group leaves out a variable missing in more than about 30% of patients: past
# that, most of what the model would see of it is the imputation model's guess.
MAX_MISSING <- 0.30

# Demo: columns to impute although more than MAX_MISSING of them is missing, each a
# decision the report states, such as a variable the study exists to examine.
KEEP_SPARSE <- character()

# Demo: the outcome, never imputed: follow-up time and event indicator (0 or 1).
# A patient missing either is left out of the written data, and counted. Set both
# to NULL for data without a time-to-event outcome; the draws are then informed by
# PREDICTORS alone, which suits a prediction model and biases an association study.
TIME  <- "iv_dead"
EVENT <- "dead"

# MIGRATE-BEGIN: mi-predictors
# Demo: fully observed columns that inform the draws without being filled, beside the
# outcome: a second outcome, or the treatment, say. character() adds none.
PREDICTORS <- c("age", "female", "hx_chf", "hx_dm", "lvef")
# MIGRATE-END: mi-predictors

# Demo: the set ("<subject>-<type>") of the bl screen whose carried-forward list
# this report prints beside IMPUTE, such as "treatment-propensity". NULL looks in
# this job's own set and prints nothing when the list is not there. A set is
# named rather than assumed because the matching path can hold more than one
# imputation: mean imputation for the bootstrap screen, then multiple
# imputation for the model, and only the second reads bl's list.
BL_SET <- NULL

# MIGRATE-BEGIN: mi-method
# Demo: "mean", "mice" or "rf"; see the top of this report.
METHOD <- "mice"

# Demo: the number of completed datasets ("mice" and "rf"). The group uses 5.
M <- 5L

# Demo: chained-equations iterations per dataset. Raise it when the convergence
# figure shows the streams still drifting at the last iteration.
MAXIT <- 10L

# Demo: any whole number, written once and left alone. The draws are random; the
# seed makes this job's completed data the same every render.
SEED <- 20261208

# Demo: NULL, or a fully observed column whose levels are imputed separately, such
# as the event indicator: each group's values are then drawn from its own patients,
# so a relationship that differs between the groups is kept. Each group must be
# large enough to fit the imputation models on its own.
GROUP_BY <- NULL
# MIGRATE-END: mi-method

# FALSE writes the completed data and registers nothing. Render with FALSE first and
# read the report, then set TRUE and render again: TRUE registers the file only if
# the draft report beside this job names its bytes.
REGISTER <- TRUE
```

Code

``` r
if (!is.character(IMPUTE) || !length(IMPUTE) || anyNA(IMPUTE) || anyDuplicated(IMPUTE)) {
  stop("IMPUTE must name one or more columns, each once.", call. = FALSE)
}
if (!is.numeric(MAX_MISSING) || length(MAX_MISSING) != 1L || is.na(MAX_MISSING) || MAX_MISSING <= 0 || MAX_MISSING > 1) {
  stop("MAX_MISSING must be one number above 0 and at most 1, such as 0.30.", call. = FALSE)
}
if (!is.character(KEEP_SPARSE) || length(setdiff(KEEP_SPARSE, IMPUTE))) {
  stop("KEEP_SPARSE may name only columns in IMPUTE.", call. = FALSE)
}
if (is.null(TIME) != is.null(EVENT)) stop("Set TIME and EVENT together, or both to NULL.", call. = FALSE)
.outcome <- c(TIME, EVENT)
if (length(intersect(.outcome, IMPUTE))) stop("IMPUTE names the outcome, which is never imputed.", call. = FALSE)
if (!is.character(PREDICTORS) || length(intersect(PREDICTORS, c(IMPUTE, .outcome)))) {
  stop("PREDICTORS may not name a column in IMPUTE, TIME or EVENT.", call. = FALSE)
}
if (!is.character(METHOD) || length(METHOD) != 1L || !METHOD %in% c("mean", "mice", "rf")) {
  stop("METHOD must be \"mean\", \"mice\" or \"rf\".", call. = FALSE)
}
if (identical(METHOD, "rf") && !requireNamespace("ranger", quietly = TRUE)) {
  stop("METHOD \"rf\" needs the ranger package, which mice's random forest method uses: install.packages(\"ranger\").",
       call. = FALSE)
}
.whole <- function(x, low) is.numeric(x) && length(x) == 1L && !is.na(x) && x == round(x) && x >= low
if (!.whole(M, 2)) stop("M must be one whole number of at least 2.", call. = FALSE)
if (!.whole(MAXIT, 1)) stop("MAXIT must be one whole number of at least 1.", call. = FALSE)
if (!.whole(SEED, -.Machine$integer.max)) stop("SEED must be one whole number.", call. = FALSE)
if (!is.null(GROUP_BY) && (!is.character(GROUP_BY) || length(GROUP_BY) != 1L || GROUP_BY %in% IMPUTE)) {
  stop("GROUP_BY must be NULL or one column that is not in IMPUTE.", call. = FALSE)
}
if (!is.logical(REGISTER) || length(REGISTER) != 1L || is.na(REGISTER)) stop("REGISTER must be TRUE or FALSE.", call. = FALSE)
# The dataset this job writes: mean imputation and multiple imputation are kept apart, so a job reading one
# can never take it for the other.
.multi <- !identical(METHOD, "mean")
OUTPUT <- if (.multi) "imputed_mi" else "imputed_mean"
```

Code

``` r
# The checksum of every dataset in manifest.yaml is checked before anything is
# read, so a result can name the data that produced it. It stops on a mismatch.
hvtiRutilities::verify_manifest(file.path(.root, "manifest.yaml"))
.cfg <- study_config(start = .root, require_data = hvtiRtemplates:::.needs_study_dataset(DATASET, ANALYSIS_SET))
# The vars pieces run on the whole study dataset before WHERE, so a transform is the one every job sees.
job_data <- hvtiRtemplates::read_job_data(.cfg, dataset = DATASET, analysis_set = ANALYSIS_SET, where = WHERE,
                                          id_col = ID, key_cols = KEY, join = JOIN, join_cols = JOIN_VARS, reduce = REDUCE,
                                          join_key_cols = JOIN_KEY, one_row_per_patient = TRUE, vars = VARS)
d <- job_data$data
.provenance_data <- c(if (exists(".provenance_data")) .provenance_data else list(), list(job_data$provenance),
                      if (!is.null(job_data$provenance_join)) list(job_data$provenance_join))
.sel <- attr(job_data$record, "selection")
.id <- .sel$id
knitr::kable(job_data$record, col.names = c("Data", ""))
# A column the study choices name that the data lack stops here, naming the setting to change.
hvtiRtemplates:::.check_job_columns(d, IMPUTE = IMPUTE, TIME = TIME, EVENT = EVENT, PREDICTORS = if (length(PREDICTORS)) PREDICTORS,
                                    GROUP_BY = GROUP_BY)
```

| Data                |                                          |
|:--------------------|:-----------------------------------------|
| Source              | dataset `built` (built_20261219.parquet) |
| Rows read           | 800                                      |
| ID                  | `patient_id`                             |
| Identifiers dropped | none                                     |
| Rows kept           | 800 rows on 800 patients                 |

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

## What is imputed

Code

``` r
# The outcome is never imputed, so a patient missing it cannot be analyzed and is left out. Counted, never named.
.n_read <- nrow(d)
.no_outcome <- if (length(.outcome)) !stats::complete.cases(d[.outcome]) else rep(FALSE, nrow(d))
d <- d[!.no_outcome, , drop = FALSE]
rownames(d) <- NULL
for (.col in c(PREDICTORS, GROUP_BY)) {
  if (anyNA(d[[.col]])) {
    stop("`", .col, "` has missing values. A predictor or GROUP_BY column must be fully observed: fill it in the ",
         "build, or add it to IMPUTE.", call. = FALSE)
  }
}
.predictors <- PREDICTORS
.added_hazard <- FALSE
if (length(.outcome)) {
  if (!all(d[[EVENT]] %in% c(0, 1))) stop("EVENT must be coded 0 or 1 (or FALSE and TRUE).", call. = FALSE)
  # The cumulative hazard at each patient's own follow-up time, and the event indicator, inform the draws; the raw
  # time does not, as White and Royston advise. The column is the job's own and is not written.
  if ("na_hazard" %in% names(d)) stop("The data already have a column named na_hazard, which this job adds.", call. = FALSE)
  d$na_hazard <- hvtiRtemplates:::.nelson_aalen(d[[TIME]], d[[EVENT]] == 1)
  .added_hazard <- TRUE
  .predictors <- c(EVENT, "na_hazard", PREDICTORS)
}
```

Code

``` r
.screen <- hvtiRtemplates:::.mi_screen(d, IMPUTE, MAX_MISSING, KEEP_SPARSE)
.imputed <- .screen$variable[.screen$decision != "left out"]
knitr::kable(.screen, col.names = c("Column", "Missing", "Missing (%)", "Decision"))
```

| Column   | Missing | Missing (%) | Decision |
|:---------|--------:|------------:|:---------|
| creat_pr |      75 |         9.4 | imputed  |

Table 2: Missing values of each column named in IMPUTE, and whether it
is filled

Code

``` r
knitr::kable(data.frame(
  item = c("Rows read", "Left out: no outcome", "Rows imputed", "Method", "Completed datasets", "Grouped by", "Seed"),
  value = c(.n_read, sum(.no_outcome), nrow(d), METHOD, if (.multi) M else 1L,
            if (is.null(GROUP_BY)) "none" else GROUP_BY, if (.multi) SEED else "none")
), col.names = c("", ""))
```

|                      |          |
|:---------------------|:---------|
| Rows read            | 800      |
| Left out: no outcome | 0        |
| Rows imputed         | 800      |
| Method               | mice     |
| Completed datasets   | 5        |
| Grouped by           | none     |
| Seed                 | 20261208 |

Table 3: Patients read and written

Code

``` r
# A transformed column whose input is imputed is imputed too, never recomputed from the filled input.
.checks_required <- c("check-transforms", "check-imputation")
hvtiRtemplates:::.mi_check_transforms(.sel$vars$actions, d, .imputed)
.checks_ran <- "check-transforms"
```

## `bl`’s list beside IMPUTE

In the matching path a `bl` screen comes first and saves what it carries
forward, `bl-selection.rds`. When that file is in the set `BL_SET`
names, or in this job’s own set when `BL_SET` is `NULL`, it is printed
below, one row per carried variable, with a column saying whether
`IMPUTE` holds it. It informs the choice and does not make it: this job
imputes only what `IMPUTE` names, and a variable in `IMPUTE` that the
screen did not carry is listed too, marked so.

Code

``` r
# unnumbered: the table is a child chunk with its own label and caption
.provenance_artifacts <- if (exists(".provenance_artifacts")) .provenance_artifacts else list()
.bl_path <- hvtiRtemplates:::.bl_selection_path(BL_SET, .root, SUBJECT, TYPE)
if (!file.exists(.bl_path)) {
  cat("There is no `bl-selection.rds` in this set, so no screen's list is printed. In the matching path, render ",
      "the `bl` job first, and set `BL_SET` to its set when it is not this one.\n\n", sep = "")
} else {
  .bl_read <- hvtiRtemplates:::.read_handoff(.bl_path, "bootstrap-selection", .cfg, "the bl job")
  .provenance_artifacts <- c(.provenance_artifacts, .bl_read$lineage$artifacts, list(.bl_read$record))
  bl_selection <- hvtiRtemplates:::.bl_selection_beside(.bl_read$value$selection, IMPUTE)
  bl_selection$pct <- round(bl_selection$pct, 1)
  names(bl_selection) <- c("Variable", "Reason", "Selected (%)", "In IMPUTE")
  if (!isTRUE(.bl_read$value$complete)) {
    cat("::: {.callout-warning}\n`bl`'s pool was incomplete when it was rendered: this list is provisional.\n:::\n\n")
  }
  # A list screened on other rows than this job read is still printed, with the difference said.
  .bl_drift <- hvtiRtemplates:::.bl_selection_drift(.bl_read$lineage, .provenance_data, .sel)
  if (length(.bl_drift)) {
    cat("::: {.callout-warning title=\"bl screened other data than this job read\"}\n",
        paste(.bl_drift, collapse = "\n\n"), "\n:::\n\n", sep = "")
  }
  if (length(.bl_read$value$unpicked)) {
    cat("`bl` left out the ", paste(.bl_read$value$unpicked, collapse = ", "), " cluster, which its screen kept.\n\n",
        sep = "")
  }
  .bl_cap <- paste0("bl's carried-forward list over ", .bl_read$value$n_boot, " replicates, retained at ",
                    .bl_read$value$retain_pct, "%, beside IMPUTE")
  .fence <- strrep("`", 3)
  cat(knitr::knit_child(text = c(paste0(.fence, "{r}"), "#| label: tbl-bl-selection",
                                 paste0("#| tbl-cap: ", encodeString(.bl_cap, quote = "\"")),
                                 "knitr::kable(bl_selection, row.names = FALSE)", .fence),
                        envir = environment(), quiet = TRUE), sep = "\n")
}
```

There is no `bl-selection.rds` in this set, so no screen’s list is
printed. In the matching path, render the `bl` job first, and set
`BL_SET` to its set when it is not this one.

## Imputation

Code

``` r
# hvtiRimputation's impute_mean() or impute_multiple(), once for the whole cohort or once per GROUP_BY level, with
# an ms_ column per imputed variable, TRUE where its value was filled.
.mi <- hvtiRtemplates:::.mi_impute(d, .imputed, METHOD, m = M, maxit = MAXIT, seed = SEED, predictors = .predictors,
                                   group = GROUP_BY)
completed <- .mi$data
# Only the column this job added: a study column of that name, in a job with no outcome, is the study's.
if (.added_hazard) completed$na_hazard <- NULL
```

Code

``` r
# Every observed value kept, every missing one filled, in each of the M datasets.
hvtiRtemplates:::.mi_check_completed(d, completed, .imputed, m = if (.multi) M else 1L)
.checks_ran <- c(.checks_ran, "check-imputation")
```

Code

``` r
.filled <- do.call(rbind, lapply(seq_along(.mi$fits), function(i) {
  s <- summary(.mi$fits[[i]])
  if (!is.null(GROUP_BY)) s <- cbind(group = levels(factor(d[[GROUP_BY]]))[[i]], s)
  s
}))
knitr::kable(.filled, digits = 3, row.names = FALSE)
```

| variable | method | n_imputed | prop_imputed | fill_value |
|:---------|:-------|----------:|-------------:|-----------:|
| creat_pr | pmm    |        75 |        0.094 |         NA |

Table 4: Values filled in each column, by the method mice chose for it,
or the mean

Code

``` r
# Mean imputation has no chain to draw, so the figure is drawn only for "mice" and "rf".
if (.multi) {
  .chain <- do.call(rbind, lapply(seq_along(.mi$fits), function(i) {
    ch <- hvtiRimputation::imputation_chain(.mi$fits[[i]])
    ch$panel <- if (is.null(GROUP_BY)) ch$variable else paste0(ch$variable, " (", GROUP_BY, " ", i, ")")
    ch
  }))
  print(ggplot2::ggplot(.chain, ggplot2::aes(iteration, mean, group = imputation)) +
          ggplot2::geom_line(color = "gray35") +
          ggplot2::facet_wrap(ggplot2::vars(panel), scales = "free_y") +
          ggplot2::labs(x = "Iteration", y = "Mean of the filled values") +
          hvtiPlotR::theme_hv_manuscript(base_size = 12))
}
```

![](assets/b68450e4e3f1f401bfbd23fda2018270.png)

Figure 1: Convergence: mean of each column’s filled values by iteration,
one line per imputation. They should mix, with no trend

## The completed data

Code

``` r
# The completed data carry an ms_ column for each imputed variable, TRUE where the value was filled, so a model
# can tell an observed value from a filled one. saveRDS records the R version, so a draft and a registering render
# under different R versions write different bytes, and the registration refuses.
.out <- file.path(hvtiRutilities::study_dir("datasets", .root), paste0(OUTPUT, ".rds"))
saveRDS(completed, .out)
.out_sha256 <- digest::digest(.out, algo = "sha256", file = TRUE)
# Only a full render whose checks all ran can serve as the review, as in bd.
.partial <- !is.null(.in) && length(hvtiRtemplates:::.partial_state$points) > 0L
.checks_missing <- setdiff(.checks_required, if (exists(".checks_ran", inherits = FALSE)) .checks_ran else character())
.unreviewable <- .partial || (!is.null(.in) && length(.checks_missing) > 0L)
if (.unreviewable) {
  cat("The completed data were written, but this draft cannot serve as the review: ",
      if (.partial) "it is a partial render" else paste0("these checks did not run (", toString(.checks_missing), ")"),
      ". Render every chunk to get a review hash.\n", sep = "")
} else {
  cat("The completed data were written to ", basename(.out), " with SHA-256 ", .out_sha256, ".\n", sep = "")
}
```

The completed data were written to imputed_mi.rds with SHA-256
dcb3fe68808454ea4dfb9c685ec5488901ca36b621523d7db283bfe346fe1772.

Code

``` r
# A study author can switch a check chunk off, which leaves .checks_ran short. Read it tolerantly, so the
# gate refuses by naming the check that did not run instead of failing on a missing object.
.checks_required <- c("check-transforms", "check-imputation")  # must list every check chunk that sets .checks_ran
.checks_ran <- if (exists(".checks_ran", inherits = FALSE)) .checks_ran else character()
.register_step <- "Completed data written: nothing registered"
if (REGISTER) {
  .register_step <- hvtiRtemplates:::.register_reviewed(
    .out, OUTPUT, in_path = .in, partial = length(hvtiRtemplates:::.partial_state$points) > 0L,
    checks_missing = setdiff(.checks_required, .checks_ran), sha256 = .out_sha256, root = .root,
    # Every registered dataset read, the JOIN included, so a change to either marks this one stale.
    parents = unique(c(.sel$dataset, .sel$join))
  )
}
cat("Registration: ", .register_step, ".\n", sep = "")
```

Registration: Registered as the named dataset imputed_mi.

## About this run

| Group | Item | Value |
|:---|:---|:---|
| Run | Started | 2026-12-19 10:46:25 EST |
|  | Ended | 2026-12-19 10:46:28 EST |
|  | Duration | 3 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Job | File | mi.study.imputation.qmd |
|  | Template | mi |
|  | Subject | study |
|  | Type | imputation |
|  | hvtiRtemplates | 1.7.8 |
| Dataset `built` | Version file | built_20261219.parquet |
|  | Version date | 2026-12-19 |
|  | Source file | built.rds |
|  | Rows kept | 800 rows on 800 patients |
|  | WHERE | none |
|  | sha256 | d99147a5c095 |
|  | Manifest | current |
| Reproducibility | Seed | 20261208 |
|  | renv | not active |
|  | Packages | hvtiRutilities 1.5.33, hvtiRimputation 0.1.6, hvtiPlotR 2.8.29 |
