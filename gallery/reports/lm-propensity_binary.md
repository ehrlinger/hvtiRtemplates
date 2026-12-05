# Binary-treatment propensity model

# Binary-treatment propensity model

Published

2026-12-05 09:07

Fits a binary-treatment propensity model, including pooled inference for
stacked imputations and the scored columns used by matching and
weighting jobs.

This job scores the patients and stops there. It does not match, and its
table of standardized differences is the balance before any adjustment.
The rest of the propensity analysis is three more jobs, none of which
refits the model. Scaffold `cm-match` and `lp-mirror` with this job’s
subject and type, so they find the saved score with no path to type:

- `cm-match`, `add_job("cm", subject, type, qualifier = "match")`: the
  1:1 greedy match within a caliper, the matching weights, and the
  cohort written with the score, a match flag, the pair and the weight,
  registered as the dataset `match_set` once its draft has been read.
- `dc-stddiff`, `add_job("dc", subject, type, qualifier = "stddiff")`:
  the balance table, standardized differences before matching, within
  the matched set and under the weights. It reads the built dataset and
  reports the unadjusted differences alone until, once `match_set` is
  registered, it is given `DATASET <- "match_set"`, `MATCH <- "match"`
  and `WEIGHT <- "weight"`.
- `lp-mirror`, `add_job("lp", subject, type, qualifier = "mirror")`: the
  mirrored histogram of the score, for all patients and under the
  weights. The matched figure needs `DATASET <- "match_set"` and
  `MATCH <- "match"`, set once `match_set` is registered; with the
  defaults it is not drawn.

The match is a job of its own so it can be read before anything depends
on it: `cm-match` registers `match_set` only after a draft report has
been checked.

Code

``` r
SUBJECT <- "approach"
TYPE    <- "propensity"
.in <- knitr::current_input(dir = TRUE)
suppressPackageStartupMessages({
  library(hvtiRpropensity)
  library(hvtiRutilities)
})
if (utils::packageVersion("hvtiRpropensity") < "0.2.7") {
  stop("This template needs hvtiRpropensity >= 0.2.7.", call. = FALSE)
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

**final** · data `built` `built_20261205.parquet`, dated 2026-12-05 ·
rendered by gallery on gallery · hvtiRtemplates 1.7.1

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
TREATMENT <- "approach"
PREDICTORS <- c("age", "female", "hx_chf", "hx_dm", "lvef", "bmi")
TREATMENT_LEVELS <- c("surgical", "transcatheter")
TREATED_LEVEL <- "transcatheter"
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
.cfg <- study_config(start = .root)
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
| Source              | dataset `built` (built_20261205.parquet) |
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
fit <- hvtiRpropensity::ps_logistic(
  model_formula, d, treatment_col = TREATMENT, id_col = .id,
  imputation_col = IMPUTATION, covariate_cols = PREDICTORS,
  treatment_levels = TREATMENT_LEVELS, treated_level = TREATED_LEVEL
)
```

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
| (Intercept) | -4.4144100 | 0.8833955 | -4.9970939 | Inf | 0.0000006 | -6.1458333 | -2.6829868 | 0.0121017 | 0.0021424 | 0.0683587 | FALSE |
| age | 0.0859845 | 0.0082538 | 10.4176104 | Inf | 0.0000000 | 0.0698074 | 0.1021616 | 1.0897895 | 1.0723017 | 1.1075624 | FALSE |
| female | -0.2280664 | 0.1729966 | -1.3183289 | Inf | 0.1873936 | -0.5671335 | 0.1110007 | 0.7960714 | 0.5671489 | 1.1173957 | FALSE |
| hx_chf | 1.0893223 | 0.1952936 | 5.5778689 | Inf | 0.0000000 | 0.7065538 | 1.4720908 | 2.9722592 | 2.0269938 | 4.3583381 | FALSE |
| hx_dm | 0.1208708 | 0.1980184 | 0.6104018 | Inf | 0.5415957 | -0.2672381 | 0.5089797 | 1.1284791 | 0.7654908 | 1.6635930 | FALSE |
| lvef | -0.0252926 | 0.0093520 | -2.7045057 | Inf | 0.0068406 | -0.0436223 | -0.0069630 | 0.9750245 | 0.9573155 | 0.9930612 | FALSE |
| bmi | -0.0239989 | 0.0187276 | -1.2814727 | Inf | 0.2000277 | -0.0607043 | 0.0127065 | 0.9762868 | 0.9411015 | 1.0127876 | FALSE |

Table 4: Coefficient estimates of the fitted model

Code

``` r
knitr::kable(fit$tables$covariance)
```

|  | (Intercept) | age | female | hx_chf | hx_dm | lvef | bmi |
|:---|---:|---:|---:|---:|---:|---:|---:|
| (Intercept) | 0.7803875 | -0.0040721 | -0.0074753 | -0.0700837 | -0.0024740 | -0.0042977 | -0.0094316 |
| age | -0.0040721 | 0.0000681 | -0.0000754 | 0.0003480 | -0.0000012 | -0.0000062 | -0.0000046 |
| female | -0.0074753 | -0.0000754 | 0.0299278 | -0.0007026 | 0.0007122 | 0.0000056 | 0.0000398 |
| hx_chf | -0.0700837 | 0.0003480 | -0.0007026 | 0.0381396 | 0.0006987 | 0.0006687 | 0.0000078 |
| hx_dm | -0.0024740 | -0.0000012 | 0.0007122 | 0.0006987 | 0.0392113 | -0.0000329 | -0.0001929 |
| lvef | -0.0042977 | -0.0000062 | 0.0000056 | 0.0006687 | -0.0000329 | 0.0000875 | 0.0000005 |
| bmi | -0.0094316 | -0.0000046 | 0.0000398 | 0.0000078 | -0.0001929 | 0.0000005 | 0.0003507 |

Table 5: Covariance matrix of the coefficient estimates

Code

``` r
knitr::kable(fit$tables$smd)
```

| variable |     smd |
|:---------|--------:|
| age      |  0.8446 |
| female   | -0.0665 |
| hx_chf   |  0.4391 |
| hx_dm    |  0.0451 |
| lvef     | -0.3432 |
| bmi      | -0.0920 |

Table 6: Standardized mean differences between the treatment groups

Code

``` r
knitr::kable(fit$tables$group_counts)
```

| group         | treated |   n |
|:--------------|:--------|----:|
| surgical      | FALSE   | 514 |
| transcatheter | TRUE    | 286 |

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
| 1          | AIC       |       1045.146 |                 871.1761 |
| 1          | SC        |       1049.831 |                 903.9684 |
| 1          | -2 Log L  |       1043.146 |                 857.1761 |

Table 8: Model fit statistics: the intercept-only model against the
fitted model

Code

``` r
knitr::kable(fit$tables$global_tests)
```

| imputation | test             | statistic |  df | df_den | p.value |
|:-----------|:-----------------|----------:|----:|-------:|--------:|
| 1          | Likelihood Ratio |  185.9698 |   6 |     NA |       0 |
| 1          | Wald             |  134.0751 |   6 |     NA |       0 |

Table 9: Tests that every slope is zero

Code

``` r
# Each effect tested as a whole: a factor on all its levels at once, and in a nominal model across
# every response level. This is the table to read when deciding whether a variable stays in.
knitr::kable(fit$tables$type3)
```

| effect | imputation | test |   statistic |  df | df_den |   p.value |
|:-------|:-----------|:-----|------------:|----:|-------:|----------:|
| age    | 1          | Wald | 108.5266063 |   1 |     NA | 0.0000000 |
| female | 1          | Wald |   1.7379912 |   1 |     NA | 0.1873936 |
| hx_chf | 1          | Wald |  31.1126215 |   1 |     NA | 0.0000000 |
| hx_dm  | 1          | Wald |   0.3725904 |   1 |     NA | 0.5415957 |
| lvef   | 1          | Wald |   7.3143509 |   1 |     NA | 0.0068406 |
| bmi    | 1          | Wald |   1.6421722 |   1 |     NA | 0.2000277 |

Table 10: Type 3 tests, one per effect

Code

``` r
# `c` is the c-statistic: the share of pairs with different responses that the model orders correctly.
knitr::kable(fit$tables$association)
```

| imputation | pairs | percent_concordant | percent_discordant | percent_tied | somers_d | gamma | tau_a | c |
|:---|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 147004 | 77.42783 | 22.57217 | 0 | 0.5485565 | 0.5485565 | 0.2523154 | 0.7742783 |

Table 11: Association of predicted probabilities and observed responses

Code

``` r
# A small p-value says the predicted probabilities miss the observed event rates somewhere; the
# partition below and the decile table show where.
knitr::kable(fit$tables$hosmer_lemeshow)
```

| imputation | statistic |  df |   p.value |
|:-----------|----------:|----:|----------:|
| 1          |  8.978732 |   8 | 0.3440933 |

Table 12: Hosmer-Lemeshow goodness-of-fit test

Code

``` r
knitr::kable(fit$tables$hosmer_lemeshow_partition)
```

| imputation | group | n | events_observed | events_expected | nonevents_observed | nonevents_expected |
|:---|---:|---:|---:|---:|---:|---:|
| 1 | 1 | 80 | 5 | 4.425891 | 75 | 75.57411 |
| 1 | 2 | 80 | 14 | 9.382015 | 66 | 70.61799 |
| 1 | 3 | 80 | 8 | 13.598874 | 72 | 66.40113 |
| 1 | 4 | 80 | 23 | 18.318855 | 57 | 61.68115 |
| 1 | 5 | 80 | 19 | 23.147223 | 61 | 56.85278 |
| 1 | 6 | 80 | 28 | 28.479431 | 52 | 51.52057 |
| 1 | 7 | 80 | 34 | 34.418371 | 46 | 45.58163 |
| 1 | 8 | 80 | 39 | 41.709035 | 41 | 38.29096 |
| 1 | 9 | 80 | 53 | 49.762806 | 27 | 30.23719 |
| 1 | 10 | 80 | 63 | 62.757498 | 17 | 17.24250 |

Table 13: Hosmer-Lemeshow partition: observed and expected events by
group

Code

``` r
# The %deciles table, one per imputation. Each opens with a row, with no decile, for the whole
# cohort; `p.value` compares a group's observed events with the sum of its predicted probabilities.
knitr::kable(fit$tables$deciles)
```

| imputation | decile | cases | expected | mean_probability | observed | mean_event | abs_diff | pct_diff | p.value | min_probability | max_probability |
|:---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | NA | 800 | 286.000000 | 0.3575000 | 286 | 0.3575 | 0.0000000 | 0.0000000 | 1.0000000 | 0.0170832 | 0.9141266 |
| 1 | 0 | 80 | 4.425891 | 0.0553236 | 5 | 0.0625 | -0.5741088 | -0.0071764 | 0.7796200 | 0.0170832 | 0.0847443 |
| 1 | 1 | 80 | 9.382015 | 0.1172752 | 14 | 0.1750 | -4.6179854 | -0.0577248 | 0.1125520 | 0.0889477 | 0.1460282 |
| 1 | 2 | 80 | 13.598874 | 0.1699859 | 8 | 0.1000 | 5.5988740 | 0.0699859 | 0.0995733 | 0.1463255 | 0.2001805 |
| 1 | 3 | 80 | 18.318855 | 0.2289857 | 23 | 0.2875 | -4.6811450 | -0.0585143 | 0.2166002 | 0.2006843 | 0.2617709 |
| 1 | 4 | 80 | 23.147223 | 0.2893403 | 19 | 0.2375 | 4.1472235 | 0.0518403 | 0.3096500 | 0.2630387 | 0.3207766 |
| 1 | 5 | 80 | 28.479431 | 0.3559929 | 28 | 0.3500 | 0.4794307 | 0.0059929 | 0.9111489 | 0.3219668 | 0.3939961 |
| 1 | 6 | 80 | 34.418371 | 0.4302296 | 34 | 0.4250 | 0.4183709 | 0.0052296 | 0.9249711 | 0.3941254 | 0.4729417 |
| 1 | 7 | 80 | 41.709035 | 0.5213629 | 39 | 0.4875 | 2.7090352 | 0.0338629 | 0.5460457 | 0.4730724 | 0.5653573 |
| 1 | 8 | 80 | 49.762806 | 0.6220351 | 53 | 0.6625 | -3.2371936 | -0.0404649 | 0.4576218 | 0.5656938 | 0.6976552 |
| 1 | 9 | 80 | 62.757498 | 0.7844687 | 63 | 0.7875 | -0.2425015 | -0.0030313 | 0.9475949 | 0.6983937 | 0.9141266 |

Table 14: Observed and expected events by decile of predicted
probability

Code

``` r
MODEL_PATH <- set_path("estimates", "lm-propensity_binary.rds")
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
| Run | Started | 2026-12-05 09:07:52 EST |
|  | Ended | 2026-12-05 09:07:53 EST |
|  | Duration | 0 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Job | File | lm.propensity_binary.approach.propensity.qmd |
|  | Template | lm.propensity_binary |
|  | Subject | approach |
|  | Type | propensity |
|  | hvtiRtemplates | 1.7.1 |
| Dataset `built` | Version file | built_20261205.parquet |
|  | Version date | 2026-12-05 |
|  | Source file | built.rds |
|  | Rows kept | 800 rows on 800 patients |
|  | WHERE | none |
|  | sha256 | d99147a5c095 |
|  | Manifest | current |
| Reproducibility | renv | not active |
|  | Packages | hvtiRpropensity 0.2.7, hvtiRutilities 1.5.31 |
