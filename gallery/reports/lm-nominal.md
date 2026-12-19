# Nominal logistic model

# Nominal logistic model

Published

2026-12-19 10:59

Fits a generalized-logit outcome model with a declared level set and
reference.

**More.** The package site’s article on the regression templates says
what each section of this report shows, including how to read a
coefficient against the reference level:
<https://ehrlinger.github.io/hvtiRtemplates/articles/method-regression.html>

Code

``` r
SUBJECT <- "discharge"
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
OUTCOME <- "discharge"
PREDICTORS <- c("age", "female", "hx_chf", "hx_dm", "lvef", "bmi")
OUTCOME_LEVELS <- c("home", "rehab", "nursing")
REFERENCE_LEVEL <- "home"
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
  model_formula, d, family = "nominal", outcome_col = OUTCOME, id_col = .id,
  imputation_col = IMPUTATION, outcome_levels = OUTCOME_LEVELS,
  reference_level = REFERENCE_LEVEL, prediction_prefix = "predicted"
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
| rehab:(Intercept) | -4.5824763 | 0.9465660 | -4.8411586 | Inf | 0.0000013 | -6.4377117 | -2.7272410 | 0.0102295 | 0.0016001 | 0.0653995 | FALSE |
| rehab:age | 0.0704471 | 0.0085524 | 8.2371056 | Inf | 0.0000000 | 0.0536847 | 0.0872095 | 1.0729878 | 1.0551518 | 1.0911253 | FALSE |
| rehab:female | 0.1952436 | 0.1813405 | 1.0766688 | Inf | 0.2816283 | -0.1601772 | 0.5506644 | 1.2156071 | 0.8519928 | 1.7344050 | FALSE |
| rehab:hx_chf | -0.0766726 | 0.2137793 | -0.3586529 | Inf | 0.7198548 | -0.4956723 | 0.3423271 | 0.9261931 | 0.6091613 | 1.4082209 | FALSE |
| rehab:hx_dm | -0.0312094 | 0.2134788 | -0.1461944 | Inf | 0.8837679 | -0.4496201 | 0.3872013 | 0.9692726 | 0.6378704 | 1.4728529 | FALSE |
| rehab:lvef | -0.0130036 | 0.0099166 | -1.3112950 | Inf | 0.1897581 | -0.0324398 | 0.0064326 | 0.9870806 | 0.9680808 | 1.0064533 | FALSE |
| rehab:bmi | -0.0080165 | 0.0200035 | -0.4007553 | Inf | 0.6886003 | -0.0472226 | 0.0311896 | 0.9920155 | 0.9538751 | 1.0316811 | FALSE |
| nursing:(Intercept) | -8.8058369 | 1.3951253 | -6.3118607 | Inf | 0.0000000 | -11.5402324 | -6.0714415 | 0.0001499 | 0.0000097 | 0.0023078 | FALSE |
| nursing:age | 0.1195316 | 0.0127432 | 9.3800444 | Inf | 0.0000000 | 0.0945554 | 0.1445077 | 1.1269688 | 1.0991701 | 1.1554706 | FALSE |
| nursing:female | -0.0845704 | 0.2632366 | -0.3212714 | Inf | 0.7480048 | -0.6005046 | 0.4313639 | 0.9189070 | 0.5485348 | 1.5393556 | FALSE |
| nursing:hx_chf | 0.2269806 | 0.3032672 | 0.7484508 | Inf | 0.4541883 | -0.3674122 | 0.8213733 | 1.2548055 | 0.6925241 | 2.2736201 | FALSE |
| nursing:hx_dm | -0.0819168 | 0.3073893 | -0.2664920 | Inf | 0.7898603 | -0.6843887 | 0.5205551 | 0.9213486 | 0.5043985 | 1.6829616 | FALSE |
| nursing:lvef | -0.0120947 | 0.0142546 | -0.8484774 | Inf | 0.3961722 | -0.0400331 | 0.0158437 | 0.9879782 | 0.9607577 | 1.0159699 | FALSE |
| nursing:bmi | -0.0098824 | 0.0285192 | -0.3465164 | Inf | 0.7289547 | -0.0657789 | 0.0460142 | 0.9901663 | 0.9363378 | 1.0470893 | FALSE |

Table 4: Coefficient estimates of the fitted model

Code

``` r
knitr::kable(fit$tables$covariance)
```

|  | rehab:(Intercept) | rehab:age | rehab:female | rehab:hx_chf | rehab:hx_dm | rehab:lvef | rehab:bmi | nursing:(Intercept) | nursing:age | nursing:female | nursing:hx_chf | nursing:hx_dm | nursing:lvef | nursing:bmi |
|:---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| rehab:(Intercept) | 0.8959873 | -0.0045228 | -0.0120318 | -0.0687748 | -0.0040554 | -0.0051172 | -0.0109791 | 0.3776656 | -0.0021897 | -0.0049098 | -0.0259103 | 0.0002233 | -0.0020092 | -0.0044412 |
| rehab:age | -0.0045228 | 0.0000731 | -0.0000209 | 0.0001218 | -0.0000289 | -0.0000030 | -0.0000028 | -0.0021881 | 0.0000379 | -0.0000086 | 0.0000083 | -0.0000298 | -0.0000029 | -0.0000015 |
| rehab:female | -0.0120318 | -0.0000209 | 0.0328844 | -0.0002818 | 0.0010139 | -0.0000243 | 0.0000464 | -0.0023037 | -0.0000503 | 0.0137066 | 0.0001012 | 0.0007014 | -0.0000049 | 0.0000245 |
| rehab:hx_chf | -0.0687748 | 0.0001218 | -0.0002818 | 0.0457016 | 0.0005135 | 0.0008696 | 0.0000886 | -0.0273881 | 0.0000325 | 0.0001822 | 0.0175047 | -0.0002188 | 0.0003364 | 0.0000895 |
| rehab:hx_dm | -0.0040554 | -0.0000289 | 0.0010139 | 0.0005135 | 0.0455732 | -0.0000277 | -0.0001222 | 0.0005832 | -0.0000371 | 0.0006970 | -0.0001497 | 0.0181792 | -0.0000023 | -0.0000837 |
| rehab:lvef | -0.0051172 | -0.0000030 | -0.0000243 | 0.0008696 | -0.0000277 | 0.0000983 | 0.0000003 | -0.0020639 | -0.0000019 | -0.0000102 | 0.0003405 | -0.0000044 | 0.0000393 | 0.0000019 |
| rehab:bmi | -0.0109791 | -0.0000028 | 0.0000464 | 0.0000886 | -0.0001222 | 0.0000003 | 0.0004001 | -0.0044820 | -0.0000008 | 0.0000222 | 0.0000887 | -0.0000867 | 0.0000020 | 0.0001585 |
| nursing:(Intercept) | 0.3776656 | -0.0021881 | -0.0023037 | -0.0273881 | 0.0005832 | -0.0020639 | -0.0044820 | 1.9463747 | -0.0107015 | -0.0257755 | -0.1569208 | -0.0103720 | -0.0103279 | -0.0211917 |
| nursing:age | -0.0021897 | 0.0000379 | -0.0000503 | 0.0000325 | -0.0000371 | -0.0000019 | -0.0000008 | -0.0107015 | 0.0001624 | -0.0000076 | 0.0004776 | 0.0000431 | -0.0000071 | -0.0000157 |
| nursing:female | -0.0049098 | -0.0000086 | 0.0137066 | 0.0001822 | 0.0006970 | -0.0000102 | 0.0000222 | -0.0257755 | -0.0000076 | 0.0692935 | -0.0005173 | 0.0005035 | -0.0000082 | 0.0000648 |
| nursing:hx_chf | -0.0259103 | 0.0000083 | 0.0001012 | 0.0175047 | -0.0001497 | 0.0003405 | 0.0000887 | -0.1569208 | 0.0004776 | -0.0005173 | 0.0919710 | 0.0023615 | 0.0018399 | -0.0000416 |
| nursing:hx_dm | 0.0002233 | -0.0000298 | 0.0007014 | -0.0002188 | 0.0181792 | -0.0000044 | -0.0000867 | -0.0103720 | 0.0000431 | 0.0005035 | 0.0023615 | 0.0944882 | -0.0001711 | -0.0001956 |
| nursing:lvef | -0.0020092 | -0.0000029 | -0.0000049 | 0.0003364 | -0.0000023 | 0.0000393 | 0.0000020 | -0.0103279 | -0.0000071 | -0.0000082 | 0.0018399 | -0.0001711 | 0.0002032 | -0.0000059 |
| nursing:bmi | -0.0044412 | -0.0000015 | 0.0000245 | 0.0000895 | -0.0000837 | 0.0000019 | 0.0001585 | -0.0211917 | -0.0000157 | 0.0000648 | -0.0000416 | -0.0001956 | -0.0000059 | 0.0008133 |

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
| 1          | AIC       |       1385.320 |                 1248.115 |
| 1          | SC        |       1394.689 |                 1313.699 |
| 1          | -2 Log L  |       1381.320 |                 1220.115 |

Table 6: Model fit statistics: the intercept-only model against the
fitted model

Code

``` r
knitr::kable(fit$tables$global_tests)
```

| imputation | test             | statistic |  df | df_den | p.value |
|:-----------|:-----------------|----------:|----:|-------:|--------:|
| 1          | Likelihood Ratio |  161.2053 |  12 |     NA |       0 |
| 1          | Wald             |  119.7578 |  12 |     NA |       0 |

Table 7: Tests that every slope is zero

Code

``` r
# Each effect tested as a whole: a factor on all its levels at once, and in a nominal model across
# every response level. This is the table to read when deciding whether a variable stays in.
knitr::kable(fit$tables$type3)
```

| effect | imputation | test |   statistic |  df | df_den |   p.value |
|:-------|:-----------|:-----|------------:|----:|-------:|----------:|
| age    | 1          | Wald | 116.1596887 |   2 |     NA | 0.0000000 |
| female | 1          | Wald |   1.5923602 |   2 |     NA | 0.4510486 |
| hx_chf | 1          | Wald |   0.8993258 |   2 |     NA | 0.6378431 |
| hx_dm  | 1          | Wald |   0.0766904 |   2 |     NA | 0.9623807 |
| lvef   | 1          | Wald |   1.9733298 |   2 |     NA | 0.3728180 |
| bmi    | 1          | Wald |   0.2205256 |   2 |     NA | 0.8955987 |

Table 8: Type 3 tests, one per effect

Code

``` r
MODEL_PATH <- set_path("estimates", "lm-nominal.rds")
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
| Run | Started | 2026-12-19 10:59:53 EST |
|  | Ended | 2026-12-19 10:59:53 EST |
|  | Duration | 0 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Job | File | lm.nominal.discharge.model.qmd |
|  | Template | lm.nominal |
|  | Subject | discharge |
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
