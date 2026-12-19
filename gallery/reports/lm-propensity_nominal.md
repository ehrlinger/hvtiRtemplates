# Nominal-treatment propensity model

# Nominal-treatment propensity model

Published

2026-12-19 11:00

Fits a generalized-logit propensity model for a nominal treatment with
an explicit reference level.

**More.** The package site’s article on the propensity templates says
what the score for a treatment with more than two levels estimates and
what each section of this report shows:
<https://ehrlinger.github.io/hvtiRtemplates/articles/method-ps.html>

Code

``` r
SUBJECT <- "valvetype"
TYPE    <- "propensity"
.in <- knitr::current_input(dir = TRUE)
suppressPackageStartupMessages({
  library(hvtiRpropensity)
  library(hvtiRutilities)
})
if (utils::packageVersion("hvtiRpropensity") < "0.2.8") stop("This template needs hvtiRpropensity >= 0.2.8.", call. = FALSE)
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

Code

``` r
# Demo: the dataset this job reads, by the name _study.yml registers it under.
# "built" is the study's built dataset, whatever its file is called. A file name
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

# MIGRATE-BEGIN: lm-model
TREATMENT <- "valve_type"
PREDICTORS <- c("age", "female", "hx_chf", "hx_dm", "lvef", "bmi")
TREATMENT_LEVELS <- c("mechanical", "bioprosthetic", "homograft")
REFERENCE_LEVEL <- "mechanical"
IMPUTATION <- NULL
# MIGRATE-END: lm-model
# Stacked imputations repeat each patient once per imputation.
if (!is.null(IMPUTATION)) KEY <- unique(c(KEY, IMPUTATION))
```

## The data

The data read, and with `ANALYSIS_SET` its exclusions in order. Check
that these are the patients you meant before reading any model below.

Code

``` r
# The checksum of every dataset in manifest.yaml is checked before anything is
# read, so a result can name the data that produced it. It stops on a mismatch.
hvtiRutilities::verify_manifest(file.path(.root, "manifest.yaml"))
.cfg <- study_config(start = .root, require_data = hvtiRtemplates:::.needs_study_dataset(DATASET, ANALYSIS_SET))
job_data <- hvtiRtemplates::read_job_data(.cfg, dataset = DATASET, analysis_set = ANALYSIS_SET,
                                          where = WHERE, id_col = ID, key_cols = KEY, join = JOIN, join_cols = JOIN_VARS,
                                          reduce = REDUCE, join_key_cols = JOIN_KEY, one_row_per_patient = TRUE,
                                          imputation_col = IMPUTATION)
# This job's data are the model's training data, which lm-checkpred tells from its validation data.
job_data$provenance$role <- "training"
if (!is.null(job_data$provenance_join)) job_data$provenance_join$role <- "training"
d <- job_data$data
.provenance_data <- c(if (exists(".provenance_data")) .provenance_data else list(), list(job_data$provenance),
                      if (!is.null(job_data$provenance_join)) list(job_data$provenance_join))
# The identifier column read_job_data() used: MRN or eMRN when there is no ccfid.
.id <- attr(job_data$record, "selection")$id
# The imputation column read_job_data() matched, in the data's own spelling.
IMPUTATION <- attr(job_data$record, "selection")$imputation
knitr::kable(job_data$record, col.names = c("Data", ""))
# A column the study choices name that the data lack stops here, naming the setting to change.
hvtiRtemplates:::.check_job_columns(d, TREATMENT = TREATMENT, PREDICTORS = PREDICTORS)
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

## Missing values

Missing values in the treatment and the model’s covariates. The fit
leaves out a patient missing any of them, so a covariate with many
missing values shrinks the cohort the score is estimated on.

Code

``` r
# The fit drops a row missing any model variable, so the cohort it uses is said here,
# counted within one imputation when the data are multiply imputed.
.missing_values <- hvtiRtemplates:::.missing_cases(d, TREATMENT = TREATMENT, PREDICTORS = PREDICTORS,
                                                   imputation = IMPUTATION)
knitr::kable(.missing_values)
```

| Variable       | Setting | Missing                                |
|:---------------|:--------|:---------------------------------------|
| Complete cases |         | 800 of 800 rows analyzed; none dropped |

Table 2: Missing values in the model’s variables

Code

``` r
model_formula <- stats::reformulate(PREDICTORS, response = TREATMENT)
fit <- hvtiRpropensity::ps_nominal(
  model_formula, d, treatment_col = TREATMENT, id_col = .id,
  imputation_col = IMPUTATION, ref_level = REFERENCE_LEVEL,
  covariate_cols = PREDICTORS, treatment_levels = TREATMENT_LEVELS
)
```

## The fitted model

Fit status, the coefficients and their covariance. Check that the fit
converged before reading a coefficient.

Code

``` r
knitr::kable(fit$tables$fit_status)
```

| imputation | converged | n_input | n_analyzed | n_excluded |
|-----------:|:----------|--------:|-----------:|-----------:|
|          1 | TRUE      |     800 |        800 |          0 |

Table 3: Fit status of the model

Code

``` r
knitr::kable(fit$tables$estimates)
```

| term | estimate | std.error | statistic | df | p.value | conf.low | conf.high | odds_ratio | odds_ratio_low | odds_ratio_high | pooled |
|:---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|:---|
| bioprosthetic:(Intercept) | -8.6635804 | 0.9887681 | -8.7619943 | Inf | 0.0000000 | -10.6015302 | -6.7256305 | 0.0001728 | 0.0000249 | 0.0011998 | FALSE |
| bioprosthetic:age | 0.1139530 | 0.0093969 | 12.1266157 | Inf | 0.0000000 | 0.0955353 | 0.1323706 | 1.1206994 | 1.1002477 | 1.1415313 | FALSE |
| bioprosthetic:female | 0.2466996 | 0.1749089 | 1.4104462 | Inf | 0.1584080 | -0.0961155 | 0.5895148 | 1.2797946 | 0.9083590 | 1.8031133 | FALSE |
| bioprosthetic:hx_chf | 0.1386562 | 0.2006480 | 0.6910420 | Inf | 0.4895391 | -0.2546067 | 0.5319191 | 1.1487291 | 0.7752214 | 1.7021958 | FALSE |
| bioprosthetic:hx_dm | 0.1015217 | 0.2047081 | 0.4959341 | Inf | 0.6199409 | -0.2996987 | 0.5027422 | 1.1068539 | 0.7410414 | 1.6532485 | FALSE |
| bioprosthetic:lvef | 0.0157275 | 0.0095006 | 1.6554182 | Inf | 0.0978397 | -0.0028934 | 0.0343484 | 1.0158519 | 0.9971108 | 1.0349452 | FALSE |
| bioprosthetic:bmi | 0.0150187 | 0.0191347 | 0.7848917 | Inf | 0.4325171 | -0.0224846 | 0.0525220 | 1.0151320 | 0.9777662 | 1.0539257 | FALSE |
| homograft:(Intercept) | -2.5560068 | 1.5772021 | -1.6205957 | Inf | 0.1051044 | -5.6472661 | 0.5352524 | 0.0776140 | 0.0035271 | 1.7078792 | FALSE |
| homograft:age | -0.0325924 | 0.0145173 | -2.2450768 | Inf | 0.0247632 | -0.0610457 | -0.0041391 | 0.9679330 | 0.9407802 | 0.9958695 | FALSE |
| homograft:female | -0.1442486 | 0.3231946 | -0.4463212 | Inf | 0.6553652 | -0.7776983 | 0.4892011 | 0.8656725 | 0.4594623 | 1.6310127 | FALSE |
| homograft:hx_chf | -0.4546833 | 0.3751969 | -1.2118523 | Inf | 0.2255689 | -1.1900557 | 0.2806892 | 0.6346489 | 0.3042043 | 1.3240420 | FALSE |
| homograft:hx_dm | 0.1944299 | 0.3577770 | 0.5434388 | Inf | 0.5868277 | -0.5068002 | 0.8956600 | 1.2146184 | 0.6024201 | 2.4489516 | FALSE |
| homograft:lvef | 0.0058556 | 0.0167346 | 0.3499076 | Inf | 0.7264080 | -0.0269436 | 0.0386547 | 1.0058727 | 0.9734161 | 1.0394115 | FALSE |
| homograft:bmi | 0.0765753 | 0.0332296 | 2.3044284 | Inf | 0.0211986 | 0.0114464 | 0.1417041 | 1.0795835 | 1.0115122 | 1.1522357 | FALSE |

Table 4: Coefficient estimates of the fitted model

Code

``` r
knitr::kable(fit$tables$covariance)
```

|  | bioprosthetic:(Intercept) | bioprosthetic:age | bioprosthetic:female | bioprosthetic:hx_chf | bioprosthetic:hx_dm | bioprosthetic:lvef | bioprosthetic:bmi | homograft:(Intercept) | homograft:age | homograft:female | homograft:hx_chf | homograft:hx_dm | homograft:lvef | homograft:bmi |
|:---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| bioprosthetic:(Intercept) | 0.9776623 | -0.0059842 | -0.0160490 | -0.0660693 | -0.0058244 | -0.0052737 | -0.0104535 | 0.2478302 | -0.0012429 | -0.0027992 | -0.0166777 | -0.0017885 | -0.0015425 | -0.0032028 |
| bioprosthetic:age | -0.0059842 | 0.0000883 | 0.0000389 | 0.0001523 | 0.0000143 | 0.0000048 | 0.0000024 | -0.0009466 | 0.0000166 | -0.0000143 | 0.0000131 | -0.0000305 | -0.0000002 | 0.0000001 |
| bioprosthetic:female | -0.0160490 | 0.0000389 | 0.0305931 | 0.0002536 | 0.0014324 | 0.0000027 | 0.0000465 | -0.0014788 | -0.0000246 | 0.0096379 | -0.0004045 | 0.0000537 | -0.0000170 | 0.0000161 |
| bioprosthetic:hx_chf | -0.0660693 | 0.0001523 | 0.0002536 | 0.0402596 | 0.0000899 | 0.0007835 | 0.0001088 | -0.0137058 | -0.0000350 | -0.0004769 | 0.0116284 | 0.0002651 | 0.0002248 | 0.0000122 |
| bioprosthetic:hx_dm | -0.0058244 | 0.0000143 | 0.0014324 | 0.0000899 | 0.0419054 | -0.0000162 | -0.0001487 | -0.0031654 | -0.0000113 | 0.0000488 | 0.0002986 | 0.0136339 | 0.0000332 | -0.0000286 |
| bioprosthetic:lvef | -0.0052737 | 0.0000048 | 0.0000027 | 0.0007835 | -0.0000162 | 0.0000903 | 0.0000022 | -0.0015923 | 0.0000010 | -0.0000133 | 0.0002285 | 0.0000284 | 0.0000276 | 0.0000017 |
| bioprosthetic:bmi | -0.0104535 | 0.0000024 | 0.0000465 | 0.0001088 | -0.0001487 | 0.0000022 | 0.0003661 | -0.0038576 | 0.0000108 | 0.0000411 | 0.0000198 | -0.0000285 | 0.0000027 | 0.0001127 |
| homograft:(Intercept) | 0.2478302 | -0.0009466 | -0.0014788 | -0.0137058 | -0.0031654 | -0.0015923 | -0.0038576 | 2.4875663 | -0.0115168 | -0.0296646 | -0.1514703 | -0.0301959 | -0.0157699 | -0.0332685 |
| homograft:age | -0.0012429 | 0.0000166 | -0.0000246 | -0.0000350 | -0.0000113 | 0.0000010 | 0.0000108 | -0.0115168 | 0.0002108 | -0.0001050 | 0.0001350 | -0.0004179 | 0.0000022 | 0.0000039 |
| homograft:female | -0.0027992 | -0.0000143 | 0.0096379 | -0.0004769 | 0.0000488 | -0.0000133 | 0.0000411 | -0.0296646 | -0.0001050 | 0.1044547 | -0.0045619 | 0.0012545 | -0.0001919 | 0.0004620 |
| homograft:hx_chf | -0.0166777 | 0.0000131 | -0.0004045 | 0.0116284 | 0.0002986 | 0.0002285 | 0.0000198 | -0.1514703 | 0.0001350 | -0.0045619 | 0.1407727 | -0.0000846 | 0.0022446 | -0.0001900 |
| homograft:hx_dm | -0.0017885 | -0.0000305 | 0.0000537 | 0.0002651 | 0.0136339 | 0.0000284 | -0.0000285 | -0.0301959 | -0.0004179 | 0.0012545 | -0.0000846 | 0.1280044 | 0.0003360 | 0.0001886 |
| homograft:lvef | -0.0015425 | -0.0000002 | -0.0000170 | 0.0002248 | 0.0000332 | 0.0000276 | 0.0000027 | -0.0157699 | 0.0000022 | -0.0001919 | 0.0022446 | 0.0003360 | 0.0002800 | 0.0000161 |
| homograft:bmi | -0.0032028 | 0.0000001 | 0.0000161 | 0.0000122 | -0.0000286 | 0.0000017 | 0.0001127 | -0.0332685 | 0.0000039 | 0.0004620 | -0.0001900 | 0.0001886 | 0.0000161 | 0.0011042 |

Table 5: Covariance matrix of the coefficient estimates

## Standardized differences

One row per covariate and level, each level against the reference level.
These are the imbalance between the levels before any adjustment.

Code

``` r
# One row per covariate and level: `level` is compared with `versus`.
knitr::kable(fit$tables$smd)
```

| variable | level         | versus     |     smd |
|:---------|:--------------|:-----------|--------:|
| age      | bioprosthetic | mechanical |  1.1656 |
| female   | bioprosthetic | mechanical |  0.1152 |
| hx_chf   | bioprosthetic | mechanical | -0.0869 |
| hx_dm    | bioprosthetic | mechanical |  0.0562 |
| lvef     | bioprosthetic | mechanical |  0.1322 |
| bmi      | bioprosthetic | mechanical |  0.0639 |
| age      | homograft     | mechanical | -0.3438 |
| female   | homograft     | mechanical | -0.0931 |
| hx_chf   | homograft     | mechanical | -0.2183 |
| hx_dm    | homograft     | mechanical |  0.0582 |
| lvef     | homograft     | mechanical |  0.1187 |
| bmi      | homograft     | mechanical |  0.3478 |

Table 6: Standardized mean differences, each treatment level against the
reference level

## Group counts

Patients in each level. A small level gives the model little to estimate
from.

Code

``` r
knitr::kable(fit$tables$group_counts)
```

| group         |   n |
|:--------------|----:|
| mechanical    | 387 |
| bioprosthetic | 361 |
| homograft     |  52 |

Table 7: Patients in each group

## How well the model fits

These are the tables SAS `PROC LOGISTIC` printed for a fit, the ones an
analyst reads before trusting the coefficients above. With imputed data
each appears once per imputation, and the global and Type 3 Wald tests
add a `pooled` row: an F test that combines the imputations (`df_den` is
its denominator degrees of freedom), which is the test to quote.

Code

``` r
# The drop in -2 Log L, AIC or SC from `intercept_only` to `intercept_and_covariates` is what the
# predictors buy. `intercept_only` is NA where the package cannot compute it: see the "Fit tables"
# section of ?hvtiRpropensity::fit_logistic.
knitr::kable(fit$tables$fit_statistics)
```

| imputation | criterion | intercept_only | intercept_and_covariates |
|:-----------|:----------|---------------:|-------------------------:|
| 1          | AIC       |       1424.859 |                 1184.172 |
| 1          | SC        |       1434.228 |                 1249.757 |
| 1          | -2 Log L  |       1420.859 |                 1156.172 |

Table 8: Model fit statistics: the intercept-only model against the
fitted model

Code

``` r
knitr::kable(fit$tables$global_tests)
```

| imputation | test             | statistic |  df | df_den | p.value |
|:-----------|:-----------------|----------:|----:|-------:|--------:|
| 1          | Likelihood Ratio |  264.6865 |  12 |     NA |       0 |
| 1          | Wald             |  171.8736 |  12 |     NA |       0 |

Table 9: Tests that every slope is zero

Code

``` r
# Each effect tested as a whole: a factor on all its levels at once, and in a nominal model across
# every response level. This is the table to read when deciding whether a variable stays in.
knitr::kable(fit$tables$type3)
```

| effect | imputation | test |   statistic |  df | df_den |   p.value |
|:-------|:-----------|:-----|------------:|----:|-------:|----------:|
| age    | 1          | Wald | 161.1203718 |   2 |     NA | 0.0000000 |
| female | 1          | Wald |   2.4751654 |   2 |     NA | 0.2900846 |
| hx_chf | 1          | Wald |   2.2587225 |   2 |     NA | 0.3232397 |
| hx_dm  | 1          | Wald |   0.4567642 |   2 |     NA | 0.7958201 |
| lvef   | 1          | Wald |   2.7444486 |   2 |     NA | 0.2535424 |
| bmi    | 1          | Wald |   5.4566817 |   2 |     NA | 0.0653276 |

Table 10: Type 3 tests, one per effect

## Handoff

Code only: the saved model, which the jobs downstream read. Nothing to
read here.

Code

``` r
MODEL_PATH <- set_path("estimates", "lm-propensity_nominal.rds")
.fit_provenance <- hvtiRtemplates:::.lm_fit_provenance(fit)
fit <- hvtiRtemplates:::.attach_handoff_lineage(
  fit, data = if (exists(".provenance_data")) .provenance_data else list(),
  analysis = .fit_provenance$analysis, cohort = .fit_provenance$cohort,
  selection = attr(job_data$record, "selection")
)
# The saved copy holds a study-keyed digest of each patient ID, never the ID, so the file names no
# patient. A later job reattaches its own data by digesting its IDs with the same key: see lm-checkpred.
saveRDS(hvtiRtemplates:::.digest_bundle_ids(fit, .root), MODEL_PATH)
```

## About this run

| Group | Item | Value |
|:---|:---|:---|
| Run | Started | 2026-12-19 11:00:33 EST |
|  | Ended | 2026-12-19 11:00:34 EST |
|  | Duration | 0 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Job | File | lm.propensity_nominal.valvetype.propensity.qmd |
|  | Template | lm.propensity_nominal |
|  | Subject | valvetype |
|  | Type | propensity |
|  | hvtiRtemplates | 1.7.8 |
| Dataset `built` | Version file | built_20261219.parquet |
|  | Version date | 2026-12-19 |
|  | Source file | built.rds |
|  | Rows kept | 800 rows on 800 patients |
|  | WHERE | none |
|  | sha256 | d99147a5c095 |
|  | Manifest | current |
| Reproducibility | renv | not active |
|  | Packages | hvtiRpropensity 1.0.0, hvtiRutilities 1.5.33 |
