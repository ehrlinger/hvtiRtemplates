# Binary logistic model

# Binary logistic model

Published

2026-12-19 10:59

Fits a binary outcome model and preserves the fitted model, predictions,
and pooled inference. For stacked imputations, coefficients and
covariance use Rubin pooling while patient predictions are averaged
across imputations.

**More.** The package site’s article on the regression templates steps
through a logistic model, its c-statistic and its calibration on a
worked example, and says what each section of this report shows,
including how to read the pooled rows and the decile table:
<https://ehrlinger.github.io/hvtiRtemplates/articles/method-regression.html>

Code

``` r
SUBJECT <- "stroke"
TYPE    <- "model"
.in <- knitr::current_input(dir = TRUE)
suppressPackageStartupMessages({
  library(hvtiRpropensity)
  library(hvtiRutilities)
})
if (utils::packageVersion("hvtiRpropensity") < "0.2.8") {
  stop("This template needs hvtiRpropensity >= 0.2.8.", call. = FALSE)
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
WHERE <- quote(as.integer(format(dt_surg, "%Y")) < 2015)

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
OUTCOME <- "stroke"
PREDICTORS <- c("age", "female", "hx_chf", "hx_dm", "lvef", "bmi")
OUTCOME_LEVELS <- c("no", "yes")
EVENT_LEVEL <- "yes"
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

| Data |  |
|:---|:---|
| Source | dataset `built` (built_20261219.parquet) |
| Rows read | 800 |
| ID | `patient_id` |
| Identifiers dropped | none |
| `as.integer(format(dt_surg, "%Y")) < 2015` | removed 228 |
| Rows kept | 572 rows on 572 patients |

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
| Complete cases |         | 572 of 572 rows analyzed; none dropped |

Table 2: Missing values in the model’s variables

Code

``` r
model_formula <- stats::reformulate(PREDICTORS, response = OUTCOME)
fit <- hvtiRpropensity::fit_logistic(
  model_formula, d, family = "binary", outcome_col = OUTCOME, id_col = .id,
  imputation_col = IMPUTATION, outcome_levels = OUTCOME_LEVELS,
  event_level = EVENT_LEVEL, prediction_prefix = "predicted"
)
```

## Fit health and pooled inference

Code

``` r
knitr::kable(fit$tables$fit_status)
```

| imputation | converged | n_input | n_analyzed | n_excluded |
|-----------:|:----------|--------:|-----------:|-----------:|
|          1 | TRUE      |     572 |        572 |          0 |

Table 3: Fit status of the model

Code

``` r
knitr::kable(fit$tables$estimates)
```

| term | estimate | std.error | statistic | df | p.value | conf.low | conf.high | odds_ratio | odds_ratio_low | odds_ratio_high | pooled |
|:---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|:---|
| (Intercept) | -6.9627630 | 1.5661092 | -4.4458988 | Inf | 0.0000088 | -10.0322807 | -3.8932454 | 0.0009465 | 0.0000440 | 0.0203791 | FALSE |
| age | 0.0333576 | 0.0132053 | 2.5260777 | Inf | 0.0115344 | 0.0074757 | 0.0592395 | 1.0339202 | 1.0075037 | 1.0610293 | FALSE |
| female | 0.1167967 | 0.3035057 | 0.3848255 | Inf | 0.7003667 | -0.4780635 | 0.7116569 | 1.1238910 | 0.6199829 | 2.0373642 | FALSE |
| hx_chf | 0.9986454 | 0.3343592 | 2.9867438 | Inf | 0.0028197 | 0.3433133 | 1.6539775 | 2.7146021 | 1.4096104 | 5.2277317 | FALSE |
| hx_dm | 0.7204236 | 0.3298090 | 2.1843660 | Inf | 0.0289354 | 0.0740098 | 1.3668373 | 2.0553036 | 1.0768174 | 3.9229241 | FALSE |
| lvef | 0.0233691 | 0.0161888 | 1.4435356 | Inf | 0.1488696 | -0.0083604 | 0.0550986 | 1.0236443 | 0.9916745 | 1.0566448 | FALSE |
| bmi | 0.0257726 | 0.0340383 | 0.7571652 | Inf | 0.4489509 | -0.0409413 | 0.0924865 | 1.0261076 | 0.9598855 | 1.0968984 | FALSE |

Table 4: Coefficient estimates of the fitted model

Code

``` r
knitr::kable(fit$tables$covariance)
```

|  | (Intercept) | age | female | hx_chf | hx_dm | lvef | bmi |
|:---|---:|---:|---:|---:|---:|---:|---:|
| (Intercept) | 2.4526981 | -0.0108224 | -0.0393345 | -0.2067321 | -0.0187573 | -0.0144078 | -0.0306945 |
| age | -0.0108224 | 0.0001744 | -0.0001376 | 0.0004809 | -0.0000053 | -0.0000008 | -0.0000194 |
| female | -0.0393345 | -0.0001376 | 0.0921157 | 0.0030835 | 0.0048186 | 0.0000022 | 0.0002907 |
| hx_chf | -0.2067321 | 0.0004809 | 0.0030835 | 0.1117961 | 0.0081627 | 0.0023809 | -0.0001803 |
| hx_dm | -0.0187573 | -0.0000053 | 0.0048186 | 0.0081627 | 0.1087740 | 0.0000865 | -0.0008009 |
| lvef | -0.0144078 | -0.0000008 | 0.0000022 | 0.0023809 | 0.0000865 | 0.0002621 | -0.0000104 |
| bmi | -0.0306945 | -0.0000194 | 0.0002907 | -0.0001803 | -0.0008009 | -0.0000104 | 0.0011586 |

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
| 1          | AIC       |       350.5037 |                 342.5439 |
| 1          | SC        |       354.8528 |                 372.9879 |
| 1          | -2 Log L  |       348.5037 |                 328.5439 |

Table 6: Model fit statistics: the intercept-only model against the
fitted model

Code

``` r
knitr::kable(fit$tables$global_tests)
```

| imputation | test             | statistic |  df | df_den |   p.value |
|:-----------|:-----------------|----------:|----:|-------:|----------:|
| 1          | Likelihood Ratio |  19.95978 |   6 |     NA | 0.0028154 |
| 1          | Wald             |  19.04025 |   6 |     NA | 0.0040962 |

Table 7: Tests that every slope is zero

Code

``` r
# Each effect tested as a whole: a factor on all its levels at once, and in a nominal model across
# every response level. This is the table to read when deciding whether a variable stays in.
knitr::kable(fit$tables$type3)
```

| effect | imputation | test | statistic |  df | df_den |   p.value |
|:-------|:-----------|:-----|----------:|----:|-------:|----------:|
| age    | 1          | Wald | 6.3810684 |   1 |     NA | 0.0115344 |
| female | 1          | Wald | 0.1480907 |   1 |     NA | 0.7003667 |
| hx_chf | 1          | Wald | 8.9206387 |   1 |     NA | 0.0028197 |
| hx_dm  | 1          | Wald | 4.7714547 |   1 |     NA | 0.0289354 |
| lvef   | 1          | Wald | 2.0837951 |   1 |     NA | 0.1488696 |
| bmi    | 1          | Wald | 0.5732991 |   1 |     NA | 0.4489509 |

Table 8: Type 3 tests, one per effect

Code

``` r
# `c` is the c-statistic: the share of pairs with different responses that the model orders correctly.
knitr::kable(fit$tables$association)
```

| imputation | pairs | percent_concordant | percent_discordant | percent_tied | somers_d | gamma | tau_a | c |
|:---|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 27040 | 66.72707 | 33.27293 | 0 | 0.3345414 | 0.3345414 | 0.0553929 | 0.6672707 |

Table 9: Association of predicted probabilities and observed responses

Code

``` r
# A small p-value says the predicted probabilities miss the observed event rates somewhere; the
# partition below and the decile table show where.
knitr::kable(fit$tables$hosmer_lemeshow)
```

| imputation | statistic |  df |   p.value |
|:-----------|----------:|----:|----------:|
| 1          |  11.22931 |   8 | 0.1890415 |

Table 10: Hosmer-Lemeshow goodness-of-fit test

Code

``` r
knitr::kable(fit$tables$hosmer_lemeshow_partition)
```

| imputation | group | n | events_observed | events_expected | nonevents_observed | nonevents_expected |
|:---|---:|---:|---:|---:|---:|---:|
| 1 | 1 | 57 | 3 | 1.620418 | 54 | 55.37958 |
| 1 | 2 | 57 | 2 | 2.325697 | 55 | 54.67430 |
| 1 | 3 | 57 | 0 | 2.803347 | 57 | 54.19665 |
| 1 | 4 | 57 | 7 | 3.396016 | 50 | 53.60398 |
| 1 | 5 | 57 | 4 | 4.022435 | 53 | 52.97757 |
| 1 | 6 | 57 | 4 | 4.669770 | 53 | 52.33023 |
| 1 | 7 | 57 | 2 | 5.456244 | 55 | 51.54376 |
| 1 | 8 | 57 | 7 | 6.624146 | 50 | 50.37585 |
| 1 | 9 | 57 | 10 | 8.310104 | 47 | 48.68990 |
| 1 | 10 | 59 | 13 | 12.771823 | 46 | 46.22818 |

Table 11: Hosmer-Lemeshow partition: observed and expected events by
group

Code

``` r
# The %deciles table, one per imputation. Each opens with a row, with no decile, for the whole
# cohort; `p.value` compares a group's observed events with the sum of its predicted probabilities.
knitr::kable(fit$tables$deciles)
```

| imputation | decile | cases | expected | mean_probability | observed | mean_event | abs_diff | pct_diff | p.value | min_probability | max_probability |
|:---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | NA | 572 | 52.000000 | 0.0909091 | 52 | 0.0909091 | 0.0000001 | 0.0000000 | 1.0000000 | 0.0149094 | 0.3810065 |
| 1 | 0 | 57 | 1.620418 | 0.0284284 | 3 | 0.0526316 | -1.3795817 | -0.0242032 | 0.2762531 | 0.0149094 | 0.0357588 |
| 1 | 1 | 57 | 2.325697 | 0.0408017 | 2 | 0.0350877 | 0.3256969 | 0.0057140 | 0.8281724 | 0.0358124 | 0.0452431 |
| 1 | 2 | 57 | 2.803347 | 0.0491815 | 0 | 0.0000000 | 2.8033466 | 0.0491815 | 0.0914918 | 0.0459177 | 0.0539783 |
| 1 | 3 | 58 | 3.461604 | 0.0596828 | 8 | 0.1379310 | -4.5383964 | -0.0782482 | 0.0147287 | 0.0541748 | 0.0655872 |
| 1 | 4 | 57 | 4.032155 | 0.0707396 | 3 | 0.0526316 | 1.0321548 | 0.0181080 | 0.5959904 | 0.0656442 | 0.0753071 |
| 1 | 5 | 57 | 4.683650 | 0.0821693 | 4 | 0.0701754 | 0.6836501 | 0.0119939 | 0.7428331 | 0.0760467 | 0.0891875 |
| 1 | 6 | 58 | 5.575196 | 0.0961241 | 3 | 0.0517241 | 2.5751959 | 0.0443999 | 0.2561060 | 0.0892748 | 0.1041489 |
| 1 | 7 | 57 | 6.671542 | 0.1170446 | 8 | 0.1403509 | -1.3284583 | -0.0233063 | 0.5863129 | 0.1044614 | 0.1278326 |
| 1 | 8 | 57 | 8.382754 | 0.1470659 | 8 | 0.1403509 | 0.3827544 | 0.0067150 | 0.8866913 | 0.1279263 | 0.1649474 |
| 1 | 9 | 57 | 12.443638 | 0.2183094 | 13 | 0.2280702 | -0.5563622 | -0.0097607 | 0.8590618 | 0.1675559 | 0.3810065 |

Table 12: Observed and expected events by decile of predicted
probability

Code

``` r
MODEL_PATH <- set_path("estimates", "lm-binary.rds")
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
| Run | Started | 2026-12-19 10:59:38 EST |
|  | Ended | 2026-12-19 10:59:38 EST |
|  | Duration | 0 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Job | File | lm.binary.stroke.model.qmd |
|  | Template | lm.binary |
|  | Subject | stroke |
|  | Type | model |
|  | hvtiRtemplates | 1.7.8 |
| Dataset `built` | Version file | built_20261219.parquet |
|  | Version date | 2026-12-19 |
|  | Source file | built.rds |
|  | Rows kept | 572 rows on 572 patients |
|  | WHERE | `as.integer(format(dt_surg, "%Y")) < 2015` |
|  | sha256 | d99147a5c095 |
|  | Manifest | current |
| Reproducibility | renv | not active |
|  | Packages | hvtiRpropensity 1.0.0, hvtiRutilities 1.5.33 |
