# Ordinal logistic model

# Ordinal logistic model

Published

2026-12-19 10:59

Fits a proportional-odds cumulative-logit model. The complete outcome
order is declared rather than inferred, and thresholds remain distinct
from coefficients.

**More.** The package site’s article on the regression templates says
what each section of this report shows, including the cumulative
direction and the proportional-odds test:
<https://ehrlinger.github.io/hvtiRtemplates/articles/method-regression.html>

Code

``` r
SUBJECT <- "mr"
TYPE    <- "model"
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
OUTCOME <- "mr_grade"
PREDICTORS <- c("age", "female", "hx_chf", "hx_dm", "lvef", "bmi")
OUTCOME_LEVELS <- c("none", "mild", "moderate", "severe")
IMPUTATION <- NULL
# MIGRATE-END: lm-model
# Stacked imputations repeat each patient once per imputation.
if (!is.null(IMPUTATION)) KEY <- unique(c(KEY, IMPUTATION))
```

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
hvtiRtemplates:::.check_job_columns(d, OUTCOME = OUTCOME, PREDICTORS = PREDICTORS)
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

Code

``` r
# The fit drops a row missing any model variable, so the cohort it uses is said here,
# counted within one imputation when the data are multiply imputed.
.missing_values <- hvtiRtemplates:::.missing_cases(d, OUTCOME = OUTCOME, PREDICTORS = PREDICTORS,
                                                   imputation = IMPUTATION)
knitr::kable(.missing_values)
```

| Variable       | Setting | Missing                                |
|:---------------|:--------|:---------------------------------------|
| Complete cases |         | 800 of 800 rows analyzed; none dropped |

Table 2: Missing values in the model’s variables

Code

``` r
model_formula <- stats::reformulate(PREDICTORS, response = OUTCOME)
fit <- hvtiRpropensity::fit_logistic(
  model_formula, d, family = "ordinal", outcome_col = OUTCOME, id_col = .id,
  imputation_col = IMPUTATION, outcome_levels = OUTCOME_LEVELS,
  prediction_prefix = "predicted"
)
```

Code

``` r
cat("Cumulative direction:", fit$meta$cumulative_direction, "\n")
```

    Cumulative direction: P(Y <= level) = logistic(threshold - linear predictor) 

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
| age | 0.0697923 | 0.0064324 | 10.8501761 | Inf | 0.0000000 | 0.0571851 | 0.0823995 | 1.0722854 | 1.0588518 | 1.0858895 | FALSE |
| female | 0.3811403 | 0.1436094 | 2.6540061 | Inf | 0.0079542 | 0.0996710 | 0.6626096 | 1.4639530 | 1.1048074 | 1.9398479 | FALSE |
| hx_chf | 0.4114847 | 0.1640920 | 2.5076468 | Inf | 0.0121538 | 0.0898704 | 0.7330990 | 1.5090566 | 1.0940324 | 2.0815212 | FALSE |
| hx_dm | 0.0096598 | 0.1682791 | 0.0574034 | Inf | 0.9542239 | -0.3201612 | 0.3394808 | 1.0097066 | 0.7260320 | 1.4042183 | FALSE |
| lvef | -0.0414856 | 0.0079526 | -5.2166013 | Inf | 0.0000002 | -0.0570724 | -0.0258987 | 0.9593632 | 0.9445257 | 0.9744337 | FALSE |
| bmi | 0.0190263 | 0.0157074 | 1.2112991 | Inf | 0.2257808 | -0.0117596 | 0.0498122 | 1.0192085 | 0.9883093 | 1.0510737 | FALSE |
| threshold:none\|mild | 3.1007034 | 0.7299245 | 4.2479786 | Inf | 0.0000216 | 1.6700778 | 4.5313291 | NA | NA | NA | FALSE |
| threshold:mild\|moderate | 4.3393275 | 0.7382512 | 5.8778466 | Inf | 0.0000000 | 2.8923817 | 5.7862733 | NA | NA | NA | FALSE |
| threshold:moderate\|severe | 5.7865939 | 0.7517419 | 7.6975803 | Inf | 0.0000000 | 4.3132068 | 7.2599810 | NA | NA | NA | FALSE |

Table 4: Coefficient estimates of the fitted model

Code

``` r
knitr::kable(fit$tables$covariance)
```

|  | age | female | hx_chf | hx_dm | lvef | bmi | threshold:none\|mild | threshold:mild\|moderate | threshold:moderate\|severe |
|:---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| age | 0.0000414 | 0.0000225 | 0.0001257 | -0.0000054 | -0.0000046 | 0.0000021 | 0.0024929 | 0.0026061 | 0.0027079 |
| female | 0.0000225 | 0.0206237 | -0.0000353 | 0.0004932 | -0.0000385 | 0.0000481 | 0.0087683 | 0.0094017 | 0.0099698 |
| hx_chf | 0.0001257 | -0.0000353 | 0.0269262 | 0.0004430 | 0.0005052 | 0.0000471 | 0.0438316 | 0.0445029 | 0.0451153 |
| hx_dm | -0.0000054 | 0.0004932 | 0.0004430 | 0.0283179 | -0.0000065 | -0.0000805 | 0.0037374 | 0.0037384 | 0.0036385 |
| lvef | -0.0000046 | -0.0000385 | 0.0005052 | -0.0000065 | 0.0000632 | -0.0000018 | 0.0030560 | 0.0029873 | 0.0029232 |
| bmi | 0.0000021 | 0.0000481 | 0.0000471 | -0.0000805 | -0.0000018 | 0.0002467 | 0.0069406 | 0.0069754 | 0.0070125 |
| threshold:none\|mild | 0.0024929 | 0.0087683 | 0.0438316 | 0.0037374 | 0.0030560 | 0.0069406 | 0.5327897 | 0.5354436 | 0.5390296 |
| threshold:mild\|moderate | 0.0026061 | 0.0094017 | 0.0445029 | 0.0037384 | 0.0029873 | 0.0069754 | 0.5354436 | 0.5450149 | 0.5478020 |
| threshold:moderate\|severe | 0.0027079 | 0.0099698 | 0.0451153 | 0.0036385 | 0.0029232 | 0.0070125 | 0.5390296 | 0.5478020 | 0.5651159 |

Table 5: Covariance matrix of the coefficient estimates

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
| 1          | AIC       |       1896.819 |                 1731.718 |
| 1          | SC        |       1910.873 |                 1773.880 |
| 1          | -2 Log L  |       1890.819 |                 1713.718 |

Table 6: Model fit statistics: the intercept-only model against the
fitted model

Code

``` r
knitr::kable(fit$tables$global_tests)
```

| imputation | test             | statistic |  df | df_den | p.value |
|:-----------|:-----------------|----------:|----:|-------:|--------:|
| 1          | Likelihood Ratio |  177.1013 |   6 |     NA |       0 |
| 1          | Wald             |  151.8311 |   6 |     NA |       0 |

Table 7: Tests that every slope is zero

Code

``` r
# Each effect tested as a whole: a factor on all its levels at once, and in a nominal model across
# every response level. This is the table to read when deciding whether a variable stays in.
knitr::kable(fit$tables$type3)
```

| effect | imputation | test |   statistic |  df | df_den |   p.value |
|:-------|:-----------|:-----|------------:|----:|-------:|----------:|
| age    | 1          | Wald | 117.7263225 |   1 |     NA | 0.0000000 |
| female | 1          | Wald |   7.0437486 |   1 |     NA | 0.0079542 |
| hx_chf | 1          | Wald |   6.2882927 |   1 |     NA | 0.0121538 |
| hx_dm  | 1          | Wald |   0.0032952 |   1 |     NA | 0.9542239 |
| lvef   | 1          | Wald |  27.2129288 |   1 |     NA | 0.0000002 |
| bmi    | 1          | Wald |   1.4672455 |   1 |     NA | 0.2257808 |

Table 8: Type 3 tests, one per effect

Code

``` r
# `c` is the c-statistic: the share of pairs with different responses that the model orders correctly.
knitr::kable(fit$tables$association)
```

| imputation | pairs | percent_concordant | percent_discordant | percent_tied | somers_d | gamma | tau_a | c |
|:---|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 205063 | 71.65603 | 28.34397 | 0 | 0.4331206 | 0.4331206 | 0.2779005 | 0.7165603 |

Table 9: Association of predicted probabilities and observed responses

Code

``` r
# A small p-value says the predictors do not shift every cumulative logit by the same amount, so one
# odds ratio per predictor misdescribes them. A two-level response, or a model with no slopes, has
# no such assumption to test.
if (is.null(fit$tables$proportional_odds)) {
  cat("This model has no proportional-odds assumption to test: a two-level response, or no slopes.\n")
} else {
  knitr::kable(fit$tables$proportional_odds)
}
```

| imputation | statistic |  df |   p.value |
|:-----------|----------:|----:|----------:|
| 1          |  14.19683 |  12 | 0.2883163 |

Table 10: Score test of the proportional-odds assumption

Code

``` r
MODEL_PATH <- set_path("estimates", "lm-ordinal.rds")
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
| Run | Started | 2026-12-19 10:59:48 EST |
|  | Ended | 2026-12-19 10:59:48 EST |
|  | Duration | 0 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Job | File | lm.ordinal.mr.model.qmd |
|  | Template | lm.ordinal |
|  | Subject | mr |
|  | Type | model |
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
