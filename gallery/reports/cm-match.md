# Propensity match

# Propensity match

Published

2026-12-19 11:00

Matches each treated patient to one control, or up to `RATIO` controls,
on the propensity score an `lm-propensity_binary` job saved, adds
inverse-probability weights, and writes the cohort with five new
columns: `ps` and `ps_logit` (the score the match used), `match`,
`pair_id` and `weight`. A match with more than one control per treated
patient adds a sixth, `match_wt`, which every matched analysis of it
must use. Patients the propensity model could not score (a missing
predictor or treatment) can be neither matched nor weighted, so they are
left out of the written set, and the report counts them.

The match is a job of its own because the balance table (`dc-stddiff`)
and the mirrored histogram (`lp-mirror`) need the matched set before any
outcome model runs. Made inside the outcome job, every balance check
would wait on that model or repeat the match. Here it runs once, and
every job reads the same match.

The result is registered as the dataset `match_set`, so the jobs that
read it can render final reports: an unregistered file is read as a
draft, and a final render downstream refuses one. It is registered only
after a draft has been read (`REGISTER` below), so the match registered
is the match someone checked. Point `dc-stddiff` and `lp-mirror` at it
with `DATASET <- "match_set"` and `MATCH <- "match"`, set
`WEIGHT <- "weight"` in `dc-stddiff`, and in both add
`MATCH_WEIGHT <- "match_wt"` when `RATIO` is above 1. The set also
carries `pair_id`, the match set each patient belongs to, because the
outcome model, `cm-cox`, must account for the matching.

**More.** The package site’s article on the propensity templates steps
through the score, its overlap, the caliper match and the standardized
difference on a worked example, and says what each section of this
report shows, including how an unmatched treated patient changes what
the match estimates:
<https://ehrlinger.github.io/hvtiRtemplates/articles/method-ps.html>

Code

``` r
# unnumbered: setup, and the box under the title
SUBJECT <- "approach"
TYPE    <- "propensity"
.in <- knitr::current_input(dir = TRUE)
.provenance_artifacts <- list()
suppressPackageStartupMessages({
  library(hvtiRutilities)
})
# ps_match()'s caliper_sd and scale arguments need hvtiRpropensity 0.2.3 or later.
if (utils::packageVersion("hvtiRpropensity") < "0.2.8") {
  stop("This job needs hvtiRpropensity >= 0.2.8, which has ps_match()'s ratio and ps_weight()'s ATM and ATO; ",
       utils::packageVersion("hvtiRpropensity"), " is installed.", call. = FALSE)
}
# The study root is the nearest directory above this file holding _study.yml,
# so the job renders the same from the Render button, quarto render, or
# render_job(), at any depth, with no path in this document to edit.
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

**final** · data: see About this run · rendered by gallery on gallery ·
hvtiRtemplates 1.7.8

## Study choices

Code

``` r
# Optional, and needs no edit: the saved score. NULL in MODEL_SET is this job's
# own set, where the score is when SUBJECT and TYPE match the
# lm-propensity_binary job's. Matching needs two groups, so only a binary
# propensity score is accepted; for an ordered or nominal treatment there is no
# pair to make, and ps_weight() is binary too, so weighting is no route either:
# a balancing-score job is.
MODEL_FILE <- "lm-propensity_binary.rds"
MODEL_SET <- NULL

# Demo: the caliper, the widest score difference a pair may have. The group's
# usual caliper is 0.2 times the standard deviation of the logit of the
# propensity score (Austin PC, Pharm Stat 2011;10(2):150-161,
# doi:10.1002/pst.433), which CALIPER_SD <- 0.2 gives. Older jobs used an
# absolute 0.1 on the probability scale: to reproduce one, set CALIPER <- 0.1
# and CALIPER_SD <- NULL. Set one, never both. A wider caliper matches more
# patients and leaves more imbalance; the report shows both.
CALIPER_SD <- 0.2
CALIPER <- NULL

# Demo: the most controls matched to each treated patient. 1 is a 1:1 match.
# Above 1, the controls are taken in rounds, as the SAS greedy macros take them:
# every treated patient, in the seeded order, takes its nearest control inside
# the caliper before any takes a second. A treated patient that finds fewer
# keeps the ones it found, and the report counts them. The matched set then
# carries match_wt, 1 for a treated patient and 1/m for each of the m controls
# in its set, so each set's controls count as one patient; dc-stddiff, lp-mirror
# and cm-cox use it. More controls match more of the control group and narrow the interval,
# and the later controls in a set sit further from their treated patient.
RATIO <- 1L

# Demo: any whole number, written once and left alone. The match takes treated
# patients in a random order, so a different order can give different pairs;
# the seed makes this job's match the same every render.
SEED <- 20261130

# Demo: the question the weights answer. "ATT" weights for the effect on the
# treated, as a 1:1 match does, but ATT weights describe
# every scored treated patient and the match only the treated patients the caliper kept, so
# the populations differ when treated patients go unmatched. If every scored treated
# patient is matched, both target the same treated patients, though the control
# sets and the estimates can still differ.
# "ATM" gives the matching weights (Li and Greene 2013),
# the SAS mt_wt: the weighting analogue of a 1:1 match, which keeps every
# scored patient where a caliper drops some. Choose it for the weighted
# analysis the matched one is set beside. "ATO" gives overlap weights, which
# describe the patients either treatment could have gone to. "ATC" asks for
# the effect on the controls. "ATE" asks for the effect in every scored
# patient, treated and control (its weights are stabilized); choose it only
# when that is the question the study asks.
ESTIMAND <- "ATT"

# Demo: NULL, or a number below 0.5, such as 0.01. Trimming caps the most
# extreme weights at the TRIM and 1 - TRIM quantiles (for ATT, the controls'
# weights only). No patient is dropped, but capping changes what the weighted
# estimate describes, so it is a reviewed choice. The report counts the
# weights capped.
TRIM <- NULL

# FALSE writes the matched set and registers nothing. Render with FALSE first and
# read the report, then set TRUE and render again: TRUE registers the file only
# if the draft report beside this job names its bytes.
REGISTER <- FALSE
```

Code

``` r
.one_number <- function(x) is.numeric(x) && length(x) == 1L && !is.na(x) && x > 0
if (!is.null(CALIPER_SD) && !is.null(CALIPER)) {
  stop("Set CALIPER_SD or CALIPER, not both: CALIPER_SD is on the logit scale, CALIPER on the probability scale.",
       call. = FALSE)
}
if (is.null(CALIPER_SD) && is.null(CALIPER)) {
  stop("Set CALIPER_SD or CALIPER: a match with no caliper pairs patients however far apart their scores are.",
       call. = FALSE)
}
if (!.one_number(if (is.null(CALIPER)) CALIPER_SD else CALIPER)) {
  stop("The caliper must be one positive number.", call. = FALSE)
}
.scale <- if (is.null(CALIPER)) "logit" else "probability"
if (!is.numeric(SEED) || length(SEED) != 1L || is.na(SEED) || SEED != round(SEED)) {
  stop("SEED must be one whole number.", call. = FALSE)
}
if (!is.numeric(RATIO) || length(RATIO) != 1L || !is.finite(RATIO) || RATIO < 1 || RATIO != round(RATIO)) {
  stop("RATIO must be one whole number of at least 1, the most controls per treated patient.", call. = FALSE)
}
if (!isTRUE(ESTIMAND %in% c("ATT", "ATM", "ATO", "ATE", "ATC"))) {
  stop("ESTIMAND must be \"ATT\", \"ATM\", \"ATO\", \"ATE\" or \"ATC\".", call. = FALSE)
}
if (!is.null(TRIM) && !(is.numeric(TRIM) && length(TRIM) == 1L && TRIM > 0 && TRIM < 0.5)) {
  stop("TRIM must be NULL or one number between 0 and 0.5.", call. = FALSE)
}
if (!is.logical(REGISTER) || length(REGISTER) != 1L || is.na(REGISTER)) stop("REGISTER must be TRUE or FALSE.", call. = FALSE)
```

## The data

The data the propensity job read, read again and checked against the
saved model’s rows, patients and IDs, so the match is made on the cohort
the score came from.

Code

``` r
# MODEL_FILE is a file name and MODEL_SET a set name, so neither can reach
# outside the study's estimates.
MODEL_PATH <- hvtiRtemplates:::.handoff_path(MODEL_FILE, MODEL_SET, .root, function(file) set_path("estimates", file),
                                             upstream = "lm-propensity_binary", set_example = "treatment-propensity")
.cfg <- study_config(start = .root, require_data = FALSE)
# A bundle without its lineage stops here with the job to render again.
.model_read <- hvtiRtemplates:::.read_handoff(MODEL_PATH, "propensity-model", .cfg, "the lm-propensity_binary job")
bundle <- .model_read$value
.meta <- bundle$meta
.cols <- c(.meta$id_col, .meta$treatment_col, .meta$score_col)
if (!inherits(bundle, "ps_logistic") || length(.cols) != 3L || !all(.cols %in% names(bundle$data))) {
  stop("The saved bundle is not a binary propensity model with its patients, treatment and score. Matching needs two groups: ",
       "for an ordered or nominal treatment, use a balancing-score job. Otherwise rebuild it by rendering the ",
       "lm-propensity_binary job with the current template.", call. = FALSE)
}
.provenance_data <- .model_read$lineage$data
.provenance_artifacts <- c(.model_read$lineage$artifacts, list(.model_read$record))
```

Code

``` r
# The data are read again as the propensity job read them. The rebuilt read must
# have the same rows, the same patients and the same hash of the study-keyed IDs
# (the same patients) as the bundle's lineage, and the manifest must verify.
hvtiRutilities::verify_manifest(file.path(.root, "manifest.yaml"))
.up <- hvtiRtemplates:::.read_upstream_job_data(
  .cfg, .model_read$lineage, list(), source = MODEL_FILE,
  rerun = "Render the lm-propensity_binary job again with the current template, then this one."
)
job_data <- .up$job_data
.provenance_data <- c(.provenance_data, list(job_data$provenance),
                      if (!is.null(job_data$provenance_join)) list(job_data$provenance_join))
knitr::kable(job_data$record, col.names = c("Data", ""))
```

| Data                |                                          |
|:--------------------|:-----------------------------------------|
| Source              | dataset `study` (built_20261219.parquet) |
| Rows read           | 800                                      |
| ID                  | `patient_id`                             |
| Identifiers dropped | none                                     |
| Rows kept           | 800 rows on 800 patients                 |

Table 1: The data the propensity job read, read again

Code

``` r
# The score is joined onto the cohort by a digest of the patient ID under the
# study key, the digest the bundle holds, so this job prints no identifier. The
# cohort keeps its identifiers: the matched set is a study dataset.
.id <- attr(job_data$record, "selection")$id
d <- job_data$data
# Matching pairs rows, so a patient on several rows (stacked imputations, say) could be paired with
# themselves or twice. The count only: no identifier reaches the report.
.n_repeated <- sum(duplicated(d[[.id]]))
if (.n_repeated > 0) {
  stop(.n_repeated, ngettext(.n_repeated, " row repeats", " rows repeat"), " a patient already on an earlier row. ",
       "Matching needs one row per patient: render the lm-propensity_binary job on a patient-level input, ",
       "such as one imputation or a reduced join, then this one.", call. = FALSE)
}
# The match adds these five columns, and match_wt when RATIO is above 1; one already in the cohort would be
# overwritten, and a predictor among them would have the balance table read the generated column instead of the study's.
.added <- c("ps", "ps_logit", "match", "pair_id", "weight", if (RATIO > 1) "match_wt")
.clash <- intersect(.added, names(d))
if (length(.clash)) {
  stop("The cohort already has ", ngettext(length(.clash), "a column", "columns"), " named ", toString(.clash),
       ", which this job adds. Rename ", ngettext(length(.clash), "it", "them"), " in the dataset build so the match ",
       "does not overwrite ", ngettext(length(.clash), "it", "them"), ".", call. = FALSE)
}
.at <- match(hvtiRtemplates:::.bundle_ids(bundle, d[[.id]], .root), bundle$data[[.meta$id_col]], incomparables = NA)
if (sum(!is.na(.at)) < nrow(bundle$data) / 2) {
  stop("Only ", sum(!is.na(.at)), " of the ", nrow(bundle$data), " scored patients are in the data read: it is not ",
       "the cohort the scores came from, or its ID does not identify patients as the propensity job's did. ",
       "Check DATASET and ID in the lm-propensity_binary job.", call. = FALSE)
}
d$ps <- bundle$data[[.meta$score_col]][.at]
# ps_match measures distances and the caliper on the scale of its score column,
# so a logit caliper needs the logit, not the probability.
d$ps_logit <- stats::qlogis(d$ps)
# A score of exactly 0 or 1 stops the job on either scale: its logit is infinite,
# which ps_match() cannot use on the logit scale, and ps_weight() gives it a zero
# or infinite weight and, if it stops, lists patient identifiers in its error.
# Counting, not naming, keeps identifiers out of the message.
.n_extreme <- sum(d$ps %in% c(0, 1))
if (.n_extreme > 0) {
  stop(.n_extreme, ngettext(.n_extreme, " patient has", " patients have"),
       " a propensity score of exactly 0 or 1, whose logit is infinite, ",
       "so they cannot be matched or weighted. The propensity model separates them completely: ",
       "review it in the lm-propensity_binary job.", call. = FALSE)
}
# The predictors are the terms of the propensity formula, the columns the match
# is checked for balance on.
.predictors <- all.vars(stats::delete.response(stats::terms(.meta$formula)))
```

## The match

Treated patients matched and unmatched, patients left out for having no
score, the caliper and its scale, the seed, and the weights’ estimand
and how many were trimmed; with `RATIO` above 1, the sets left short of
it. Read the unmatched treated patients first: each one left out changes
whom the match describes. Then read the caliper in score units.

Code

``` r
# Up to RATIO controls for each treated patient, the nearest within the
# caliper, taken in rounds. A treated patient with no control that close stays
# unmatched and is counted. pair_id is kept because the outcome model must
# account for the matching: cm-cox clusters its variance on the match set.
m <- hvtiRpropensity::ps_match(
  d, treatment_col = .meta$treatment_col, score_col = if (.scale == "logit") "ps_logit" else "ps", id_col = .id,
  treated_level = .meta$treated_level, scale = .scale,
  caliper = if (.scale == "probability") CALIPER else NULL,
  caliper_sd = if (.scale == "logit") CALIPER_SD else NULL,
  covariate_cols = .predictors, match_col = "match", ratio = RATIO, seed = SEED
)
```

Code

``` r
w <- hvtiRpropensity::ps_weight(
  m$data, treatment_col = .meta$treatment_col, score_col = "ps", estimand = ESTIMAND,
  trim = TRIM, weight_col = "weight", treated_level = .meta$treated_level, id_col = .id,
  covariate_cols = .predictors
)
matched_set <- w$data
matched_set$match <- as.integer(matched_set$match)
# A patient the propensity fit dropped (a missing predictor or treatment) has no
# score, so ps_weight() leaves the weight missing. Such a patient can be neither
# matched nor weighted, and a missing weight would make dc-stddiff refuse the
# whole column, so the written set holds only patients with a weight. The report
# counts the rest.
.n_left_out <- sum(is.na(matched_set$weight))
matched_set <- matched_set[!is.na(matched_set$weight), , drop = FALSE]
```

Code

``` r
.checks_required <- c("check-match")
if (m$meta$n_matched == 0L) {
  stop("No treated patient was matched: no control is within the caliper of any treated patient. Widen CALIPER_SD ",
       "(or CALIPER), and check that the propensity model separates the groups less than completely.", call. = FALSE)
}
.n_treated <- m$meta$n_matched + m$meta$n_unmatched
if (m$meta$n_unmatched > .n_treated / 2) {
  warning(m$meta$n_unmatched, " of ", .n_treated, " treated patients have no match within the caliper. The matched ",
          "set no longer describes the treated population; a wider caliper, or weighting instead, may suit the study.",
          call. = FALSE)
}
.checks_ran <- "check-match"
```

Code

``` r
# ps_weight() reports the trim value but not how many weights it cut, so the
# count is the weights that differ from an untrimmed run.
.n_trimmed <- if (is.null(TRIM)) {
  0L
} else {
  .untrimmed <- hvtiRpropensity::ps_weight(
    m$data, treatment_col = .meta$treatment_col, score_col = "ps", estimand = ESTIMAND,
    trim = NULL, weight_col = "weight", treated_level = .meta$treated_level, id_col = .id,
    covariate_cols = .predictors
  )
  sum(w$data$weight != .untrimmed$data$weight, na.rm = TRUE)
}
match_counts <- data.frame(
  item = c("Treated patients matched", "Treated patients unmatched", "Patients left out (no score, so no match or weight)",
           "Caliper", "Scale", "Seed", "Weights", "Weights trimmed"),
  value = c(m$meta$n_matched, m$meta$n_unmatched, as.integer(.n_left_out), signif(m$meta$caliper, 3), .scale, SEED,
            ESTIMAND, if (is.null(TRIM)) "none" else paste0(.n_trimmed, " (trim ", TRIM, ")"))
)
# A 1:1 report keeps its eight rows; a 1:k one adds the ratio and the sets left short of it.
if (RATIO > 1) {
  match_counts <- rbind(match_counts, data.frame(
    item = c("Most controls per treated patient (RATIO)", "Treated patients matched to fewer than RATIO controls"),
    value = c(RATIO, m$meta$n_short)
  ))
}
knitr::kable(match_counts, col.names = c("", ""))
```

|                                                     |          |
|:----------------------------------------------------|:---------|
| Treated patients matched                            | 215      |
| Treated patients unmatched                          | 71       |
| Patients left out (no score, so no match or weight) | 0        |
| Caliper                                             | 0.214    |
| Scale                                               | logit    |
| Seed                                                | 20261130 |
| Weights                                             | ATT      |
| Weights trimmed                                     | none     |

Table 2: The match: treated patients matched and unmatched, the caliper
and the seed

## Balance

Standardized differences of the propensity model’s terms before matching
and in the matched set, weighted by `match_wt` when `RATIO` is above 1.
Look for differences that fall in the matched set; one that stays large
is a covariate the match did not balance.

Code

``` r
.bal <- merge(
  m$tables$smd_before[, c("variable", "smd")], m$tables$smd_after[, c("variable", "smd")],
  by = "variable", suffixes = c("_before", "_after")
)
knitr::kable(.bal, digits = 3, col.names = c("Variable", "Before", "Matched"))
```

| Variable | Before | Matched |
|:---------|-------:|--------:|
| age      |  0.845 |   0.050 |
| bmi      | -0.092 |   0.040 |
| female   | -0.066 |   0.038 |
| hx_chf   |  0.439 |  -0.029 |
| hx_dm    |  0.045 |  -0.011 |
| lvef     | -0.343 |   0.042 |

Table 3: Standardized differences before and after matching, weighted by
match_wt when RATIO \> 1. The full table is dc-stddiff’s

## The written set

The SHA-256 of `match_set.rds`, or why this draft cannot serve as the
review. Registration later checks this hash, so the set registered is
the set this report describes.

Code

``` r
# saveRDS records the R version, so a draft and a registering render under
# different R versions write different bytes, and the registration refuses.
.out <- file.path(hvtiRutilities::study_dir("datasets", .root), "match_set.rds")
# The bundle that made this match, by file name and SHA-256 of the bytes read, as a dataset-level attribute: cm-cox
# checks its bundle by this digest, because patient IDs cannot show which model made a match (two models score the
# same patients). It holds no patient-level value, and survives registration's conversion to parquet. The estimand the
# weights carry rides with it, so cm-cox names it in its captions rather than guessing it from the weights.
attr(matched_set, "ps_bundle") <- list(file = basename(MODEL_PATH), sha256 = .model_read$record$sha256, estimand = ESTIMAND)
saveRDS(matched_set, .out)
.out_sha256 <- digest::digest(.out, algo = "sha256", file = TRUE)
# Only a full render whose required checks all ran can serve as the review, as in
# bd: a partial draft shows no balance table, and a hash printed there could be
# registered as a match nobody read.
.partial <- !is.null(.in) && length(hvtiRtemplates:::.partial_state$points) > 0L
.checks_required <- c("check-match")
.checks_missing <- setdiff(.checks_required, if (exists(".checks_ran", inherits = FALSE)) .checks_ran else character())
.unreviewable <- .partial || (!is.null(.in) && length(.checks_missing) > 0L)
if (.unreviewable) {
  cat("The matched set was written, but this draft cannot serve as the review: ",
      if (.partial) "it is a partial render" else paste0("these checks did not run (", toString(.checks_missing), ")"),
      ". Render every chunk to get a review hash.\n", sep = "")
} else {
  cat("The matched set was written with SHA-256 ", .out_sha256, ".\n", sep = "")
}
```

The matched set was written with SHA-256
80b496344bd2de6888ef5b3a52ef1e00d8948fd2ec7ba1b7b1021f44822b88a6.

## Registration

What was registered as `match_set`, or that nothing was. Register only
after reading this report as a draft: the jobs downstream treat a
registered set as one someone checked.

Code

``` r
# A study author can switch a check chunk off, which leaves .checks_ran undefined. Read it tolerantly, so the
# gate refuses by naming the check that did not run instead of failing on a missing object.
.checks_required <- c("check-match")  # must list every check chunk that sets .checks_ran
.checks_ran <- if (exists(".checks_ran", inherits = FALSE)) .checks_ran else character()
.register_step <- "Matched set written: nothing registered"
if (REGISTER) {
  # The datasets this one derives from are the ones the job actually read: the cohort's dataset and any joined
  # one. A fixed "study" would record the wrong lineage for a named DATASET or a JOIN.
  .sel <- attr(job_data$record, "selection")
  .register_step <- hvtiRtemplates:::.register_reviewed(
    .out, "match_set", in_path = .in, partial = length(hvtiRtemplates:::.partial_state$points) > 0L,
    checks_missing = setdiff(.checks_required, .checks_ran), sha256 = .out_sha256, root = .root,
    parents = unique(c(.sel$dataset, .sel$join))
  )
}
cat("Registration: ", .register_step, ".\n", sep = "")
```

Registration: Matched set written: nothing registered.

## About this run

| Group | Item | Value |
|:---|:---|:---|
| Run | Started | 2026-12-19 11:00:16 EST |
|  | Ended | 2026-12-19 11:00:17 EST |
|  | Duration | 0 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Job | File | cm.match.approach.propensity.qmd |
|  | Template | cm.match |
|  | Subject | approach |
|  | Type | propensity |
|  | hvtiRtemplates | 1.7.8 |
| Dataset `built` | Version file | built_20261219.parquet |
|  | Version date | 2026-12-19 |
|  | Source file | built.rds |
|  | Rows kept | 800 rows on 800 patients |
|  | WHERE | none |
|  | sha256 | d99147a5c095 |
|  | Manifest | current |
| Upstream | Handoff | `approach-propensity/lm-propensity_binary.rds` (propensity-model), rendered 2026-12-19 10:59:58 -0500, data built_20261219.parquet |
| Reproducibility | Seed | 20261130 |
|  | renv | not active |
|  | Packages | hvtiRutilities 1.5.33, hvtiRpropensity 1.0.0 |
