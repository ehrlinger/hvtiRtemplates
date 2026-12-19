# Cox model on the propensity-matched set

# Cox model on the propensity-matched set

Published

2026-12-19 11:00

Fits the treatment’s hazard ratio for one outcome on the dataset
`match_set`, which a `cm-match` job registered: the propensity match,
its pairs and its weights. Three fits sit side by side, always: a crude
model on every scored patient, the matched model on the matched patients
(the primary result), and a weighted model on every weighted patient. A
match with more than one control per treated patient (`RATIO` above 1 in
`cm-match`) carries `match_wt`, and the matched model and its curves are
weighted by it, so each set’s controls count as one patient.
Kaplan-Meier curves by treatment, on the matched and on the weighted
patients, and the proportional hazards check follow.

The outcome model is a job of its own, after the match, because the
balance table (`dc-stddiff`) and the mirrored histogram (`lp-mirror`)
need the matched set before any outcome model runs. The match is made
once, in `cm-match`, and every job reads the same match. Balance is not
repeated here: run `dc-stddiff` with `DATASET <- "match_set"`,
`MATCH <- "match"` and `WEIGHT <- "weight"`, and
`MATCH_WEIGHT <- "match_wt"` for a 1:k match.

One outcome per job. `SUBJECT` names the outcome, so a second outcome is
a second job, scaffolded with that outcome as its subject.

**More.** The package site’s article on the propensity templates says
what each section of this report shows, including what the matched
hazard ratio estimates and why its variance is clustered on the pair:
<https://ehrlinger.github.io/hvtiRtemplates/articles/method-ps.html>

Code

``` r
# unnumbered: setup, and the box under the title
SUBJECT <- "death"
TYPE    <- "matched"
.in <- knitr::current_input(dir = TRUE)
.provenance_artifacts <- list()
suppressPackageStartupMessages({
  library(hvtiRutilities)
  library(survival)
})
# The weighted Kaplan-Meier figure needs hv_survival()'s weights_col, new in hvtiPlotR 2.8.26.
if (utils::packageVersion("hvtiPlotR") < "2.8.29") {
  stop("This job needs hvtiPlotR >= 2.8.29 (the package floor) for hv_survival()'s weights_col, which draws the weighted ",
       "Kaplan-Meier curves; ", utils::packageVersion("hvtiPlotR"), " is installed.", call. = FALSE)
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
# Saves a figure as <name>.png and .pdf in this set's graphs/ folder, under the
# SAVE_FIGURES and FIGURES study choices.
save_figure <- function(plot, name, width = 6, height = 4) {
  hvtiRtemplates:::.save_figure(plot, set_path("graphs", paste0(name, ".png")), width, height, SAVE_FIGURES, FIGURES)
}
# The draft banners, if any, and the box under the title, after all the code above.
.job$notice
```

**final** · data `match_set.rds` · rendered by gallery on gallery ·
hvtiRtemplates 1.7.8

## Study choices

Code

``` r
# The matched set a cm-match job registered. A study with two matches (two
# calipers, say) names which. Before cm-match has registered it, a draft can
# read the file it wrote, DATASET <- "match_set.rds"; a final render refuses
# an unregistered file.
DATASET <- "match_set.rds"

# Optional, and needs no edit: NULL reads the matched set alone. To bring the
# outcome in from a registered ancillary dataset, name it in JOIN. The matched
# set decides the patients, one row each; the joined records of other patients
# are dropped and counted in the data table.
#   JOIN_VARS: the matched-set columns each joined row carries; NULL carries
#     all, and a column both datasets have stops, so list only those needed.
#     This job needs ps, match, pair_id, weight and the treatment column from
#     the matched set, and match_wt for a 1:k match, and TIME and EVENT from whichever dataset holds them;
#     leaving one out stops at the next chunk, naming the column.
#   REDUCE: list(rule = "last", by = "fu_date") keeps one record per patient
#     ("first", or "nearest" with to = a cohort date column). A tie stops.
#     This job needs one row per patient, so a long JOIN without REDUCE stops here.
#   JOIN_KEY: overrides the joined dataset's registered key.
JOIN <- NULL
JOIN_VARS <- NULL
REDUCE <- NULL
JOIN_KEY <- NULL

# Demo: the lm-propensity_binary bundle the match was made on: its file, and
# its set, "<subject>-<type>" as that job was scaffolded. This job's SUBJECT
# names the outcome, not the score, so the set is never this job's own. The
# treatment, its treated level and the patient ID are read from the bundle,
# and the bundle must be the one cm-match used: two propensity models can score
# the same patients with different treatments, and their IDs would line up
# just the same. So the job checks the bundle's SHA-256 against the one
# cm-match recorded with match_set, and its scores against match_set$ps, and
# stops on either difference.
MODEL_FILE <- "lm-propensity_binary.rds"
MODEL_SET <- "approach-propensity"

# Demo: the outcome. TIME is the follow-up interval, EVENT is 1 for the event
# and 0 censored.
TIME <- "iv_dead"
EVENT <- "dead"

# Demo: the unit TIME is in, for the axis and table labels only, and the times
# the at-risk table under each Kaplan-Meier figure counts at.
TIME_UNIT <- "years"
REPORT_TIMES <- c(1, 5, 10)

# SAVE_FIGURES <- FALSE saves none; FIGURES keeps only the figures whose names
# start with one of its entries, e.g. FIGURES <- c("cm-cox-km"). NULL keeps all.
SAVE_FIGURES <- TRUE
FIGURES <- NULL
```

Code

``` r
.one_name <- function(x) is.character(x) && length(x) == 1L && !is.na(x) && nzchar(x)
for (.setting in c("DATASET", "TIME", "EVENT", "TIME_UNIT")) {
  if (!.one_name(get(.setting))) stop(.setting, " must be one name.", call. = FALSE)
}
if (identical(TIME, EVENT)) stop("TIME and EVENT name the same column.", call. = FALSE)
if (!is.numeric(REPORT_TIMES) || !length(REPORT_TIMES) || anyNA(REPORT_TIMES) || any(REPORT_TIMES < 0)) {
  stop("REPORT_TIMES must be one or more times of zero or more.", call. = FALSE)
}
```

## The data

`match_set`, checked against the saved propensity model by SHA-256 and
score by score. Nothing here should stop: the match was made on this
model.

Code

``` r
# MODEL_FILE is a file name and MODEL_SET a set name, so neither can reach
# outside the study's estimates.
MODEL_PATH <- hvtiRtemplates:::.handoff_path(MODEL_FILE, MODEL_SET, .root, function(file) set_path("estimates", file),
                                             upstream = "lm-propensity_binary", set_example = "treatment-propensity")
.cfg <- study_config(start = .root, require_data = hvtiRtemplates:::.needs_study_dataset(DATASET))
# A bundle without its lineage stops here with the job to render again.
.model_read <- hvtiRtemplates:::.read_handoff(MODEL_PATH, "propensity-model", .cfg, "the lm-propensity_binary job")
bundle <- .model_read$value
.meta <- bundle$meta
.id <- .model_read$lineage$selection$id
if (!inherits(bundle, "ps_logistic") || !all(c(.meta$id_col, .meta$treatment_col, .meta$score_col) %in% names(bundle$data)) ||
      is.null(.meta$treated_level) || is.null(.id)) {
  stop("The saved bundle is not a binary propensity model with its patients, treatment and score. Rebuild it by ",
       "rendering the lm-propensity_binary job with the current template, then cm-match, then this job.", call. = FALSE)
}
.provenance_data <- .model_read$lineage$data
.provenance_artifacts <- c(.model_read$lineage$artifacts, list(.model_read$record))
```

Code

``` r
# An unregistered match_set (cm-match rendered with REGISTER <- FALSE) is read
# as a draft: this job's draft renders, and its final render refuses it.
hvtiRutilities::verify_manifest(file.path(.root, "manifest.yaml"))
job_data <- hvtiRtemplates::read_job_data(.cfg, dataset = DATASET, id_col = .id, join = JOIN, join_cols = JOIN_VARS,
                                          reduce = REDUCE, join_key_cols = JOIN_KEY, one_row_per_patient = TRUE)
```

    Warning: DATASET `match_set.rds` is not registered, so this render is a draft.
    Register it with hvtiRutilities::register_data("match_set.rds", dataset =
    "match_set", role = "named") and set DATASET <- "match_set".

Code

``` r
d <- job_data$data
.provenance_data <- c(.provenance_data, list(job_data$provenance),
                      if (!is.null(job_data$provenance_join)) list(job_data$provenance_join))
knitr::kable(job_data$record, col.names = c("Data", ""))
```

| Data |  |
|:---|:---|
| Source | unregistered file `match_set.rds` |
| Rows read | 800 |
| ID | `patient_id` |
| Identifiers dropped | none |
| Rows kept | 800 rows on 800 patients |
| Note | **Unregistered data.** This job read match_set.rds straight from the datasets folder. It is not in \_study.yml or manifest.yaml, so nothing checks that the file is the one these numbers came from: rebuild it and the next render changes without a word. Every number here is a draft. Register it once with hvtiRutilities::register_data(“match_set.rds”, dataset = “match_set”, role = “named”), set DATASET \<- “match_set” and render again. |

Table 1: The data this job read

Code

``` r
# The columns cm-match writes. Without them this is not a matched set.
.need <- c("ps", "match", "pair_id", "weight", .meta$treatment_col)
.absent <- setdiff(.need, names(d))
if (length(.absent)) {
  stop(DATASET, " has no ", ngettext(length(.absent), "column ", "columns "), toString(.absent), ". The cm-match job ",
       "writes them: point DATASET at the set it registered.", call. = FALSE)
}
for (.col in c(TIME, EVENT)) {
  if (!.col %in% names(d)) stop(DATASET, " has no column ", .col, ". Check TIME and EVENT.", call. = FALSE)
}
# The bundle that made the match, as cm-match recorded it: its file name and the
# SHA-256 of its bytes. Patient IDs cannot show which model made a match, since
# two models score the same patients, so the bytes are compared.
.made_by <- attr(d, "ps_bundle", exact = TRUE)
if (is.null(.made_by$sha256) || is.null(.made_by$estimand)) {
  stop(DATASET, " does not record its propensity bundle and the weights' estimand: it was written by a cm-match job ",
       "copied before they were recorded. Upgrade that job with hvtiRtemplates::upgrade_job() and review the ",
       "upgrade, render it with REGISTER <- FALSE, read the draft, then render it with REGISTER <- TRUE to register ",
       "the new set.", call. = FALSE)
}
# cm-match accepts only these five, so any other value was changed after it
# wrote the record, and upgrading the job would not mend it.
if (!isTRUE(.made_by$estimand %in% c("ATT", "ATM", "ATO", "ATE", "ATC"))) {
  stop(DATASET, " records the weights' estimand as \"", toString(.made_by$estimand), "\", which is not ATT, ATM, ",
       "ATO, ATE or ATC. cm-match writes only those, so the record was changed after it was written: render the ",
       "cm-match job again to write the matched set afresh.", call. = FALSE)
}
if (!identical(.made_by$sha256, .model_read$record$sha256)) {
  stop("The match was made on ", .made_by$file, ", not on the bundle this job read (", basename(MODEL_PATH), "): ",
       "their SHA-256 digests differ. Point MODEL_FILE and MODEL_SET at the bundle cm-match read, or render ",
       "cm-match again on this one.", call. = FALSE)
}
# The scores too: joined as cm-match joins, by the study-keyed digest of the ID,
# so no identifier is printed. A refit that reproduces every score is the same
# model; anything else is not the model that made the match.
.at <- match(hvtiRtemplates:::.bundle_ids(bundle, d[[.id]], .root), bundle$data[[.meta$id_col]], incomparables = NA)
.score <- bundle$data[[.meta$score_col]][.at]
.n_differ <- sum(is.na(.score) | abs(.score - d$ps) > 1e-8)
if (.n_differ > 0) {
  stop(.n_differ, ngettext(.n_differ, " patient's", " patients'"), " score in ", DATASET, " differs from the bundle's ",
       "(or is not in it). The bundle is not the model that made the match: render cm-match again on it.",
       call. = FALSE)
}
```

Code

``` r
# The analysis frame: only the columns the fits use, with the treatment as a
# factor whose first level is the control, so the hazard ratio is treated
# versus control.
.trt <- as.character(d[[.meta$treatment_col]])
.treated <- as.character(.meta$treated_level)
.levels <- unique(stats::na.omit(.trt))
if (length(.levels) != 2L || !.treated %in% .levels) {
  stop("The treatment column ", .meta$treatment_col, " must hold two levels, one of them ", .treated, ".", call. = FALSE)
}
dd <- data.frame(
  time = d[[TIME]], event = d[[EVENT]],
  arm = factor(.trt, levels = c(setdiff(.levels, .treated), .treated)),
  match = d$match, pair_id = d$pair_id, weight = d$weight
)
# A 1:k match carries match_wt; a 1:1 match has none and needs none.
.set_weighted <- "match_wt" %in% names(d)
if (.set_weighted) dd$match_wt <- d$match_wt
if (!is.numeric(dd$time)) stop("TIME (", TIME, ") must be numeric.", call. = FALSE)
if (any(dd$time < 0, na.rm = TRUE)) stop("TIME (", TIME, ") has negative times.", call. = FALSE)
if (!all(dd$event %in% c(0, 1, NA))) stop("EVENT (", EVENT, ") must be 1 for the event and 0 censored.", call. = FALSE)
if (!all(dd$match %in% c(0, 1))) stop("The match column must be 1 for a matched patient and 0 otherwise.", call. = FALSE)
# Counted before any row is dropped: an unmatched treated patient with no
# outcome is still one the caliper left out.
.n_unmatched_treated <- sum(dd$arm == .treated & dd$match != 1, na.rm = TRUE)

# Each match set holds one treated patient and at least one control, checked
# before any row is dropped; a set with several controls needs match_wt, or the
# matched model would count every control as a whole patient. Counts only: no
# set or patient is named.
.sets <- table(dd$pair_id[dd$match == 1], dd$arm[dd$match == 1])
.n_bad <- sum(.sets[, 2L] != 1L | .sets[, 1L] < 1L) + sum(dd$match == 1 & is.na(dd$pair_id))
if (.n_bad > 0) {
  stop(.n_bad, ngettext(.n_bad, " match set does", " match sets do"), " not hold one treated patient and at least one ",
       "control. ", DATASET, " is not the match cm-match wrote: render the cm-match job again.", call. = FALSE)
}
if (any(.sets[, 1L] > 1L) && !.set_weighted) {
  stop(DATASET, " has match sets with more than one control but no match_wt column, so the matched model cannot weigh ",
       "them. Render the cm-match job again with the current template.", call. = FALSE)
}

# A patient with no time or event can be in no fit. The robust variance still
# holds for a set left with one arm only; the count says how far the matched set
# has thinned.
.missing <- is.na(dd$time) | is.na(dd$event)
.n_missing <- sum(.missing)
.kept <- dd$match == 1 & !.missing
.n_broken <- sum(tapply(dd$arm[.kept] == .treated, dd$pair_id[.kept], function(x) all(x) || !any(x)))
dd <- dd[!.missing, , drop = FALSE]
# A patient with no weight is left out of the weighted fit. cm-match writes only
# patients with a weight (TRIM caps weights and drops no one), so this counts a
# set written some other way.
.n_no_weight <- sum(is.na(dd$weight))
dm <- dd[dd$match == 1, , drop = FALSE]
dw <- dd[!is.na(dd$weight), , drop = FALSE]
for (.lev in levels(dm$arm)) {
  if (!any(dm$event[dm$arm == .lev] == 1)) {
    stop("The ", .lev, " group has no events among the matched patients, so there is no hazard ratio to estimate.",
         call. = FALSE)
  }
}
# The estimand the weights carry, as cm-match recorded it with match_set.
.estimand <- .made_by$estimand
.cap_hr <- paste0("Hazard ratio, ", .treated, " versus ", levels(dd$arm)[1L], ": crude, matched (the primary result, ",
                  if (.set_weighted) "match_wt weights, variance clustered on the match set" else "variance clustered on the pair",
                  ") and weighted (", .estimand, " weights, robust variance). Efron ties")
.cap_km_weighted <- paste0("Kaplan-Meier curves by treatment, weighted (", .estimand, " weights), with the unweighted ",
                           "numbers at risk")
```

## Hazard ratios

The crude, matched and weighted hazard ratios of treated against
control, with patients and events by group, 95% limits, p and the
variance used, then the unmatched treated patients and the patients left
out. The matched row is the primary result. Read it first, then how far
the crude and weighted rows sit from it. A difference between the crude
and matched rows may reflect covariate balance, the patients each row
describes (the matched row leaves out the unmatched treated patients),
the changed mix of patients at risk, and sampling variation. A hazard
ratio is noncollapsible, so it moves with that mix even when nothing is
confounded, and the difference cannot say how much confounding the match
removed.

Code

``` r
# The matched model estimates a MARGINAL hazard ratio, the same kind of quantity
# as the crude and weighted models, each in its own population, with a variance
# clustered on the pair to account
# for the correlation the match induces (Austin PC, Stat Med 2013;32(16):2837-2849,
# doi:10.1002/sim.5705). Stratifying on the pair instead, + strata(pair_id),
# estimates a CONDITIONAL hazard ratio, a different quantity, from within-pair
# comparisons alone: a pair whose earlier time is censored adds nothing.
#
# Many legacy fits ran a plain Cox model on the matched set and ignored the
# pairing. They give the same hazard ratio as the matched row with a
# model-based interval; when the matched variables predict the outcome, that
# interval is usually wider than the clustered one, and its p-value too large.
# Ties are Efron's, coxph()'s default; SAS PHREG's default is Breslow, so a
# legacy fit may differ, by little when few events share a time and by more
# when times are coarse (months or years).
#
# A 1:k match weighs each control by match_wt, 1/m in a set of m controls, so
# every set counts one treated and one control patient, and clusters on the set.
fits <- list(
  Crude = coxph(Surv(time, event) ~ arm, data = dd),
  Matched = if (.set_weighted) {
    coxph(Surv(time, event) ~ arm, data = dm, weights = match_wt, cluster = pair_id)
  } else {
    coxph(Surv(time, event) ~ arm, data = dm, cluster = pair_id)
  },
  Weighted = coxph(Surv(time, event) ~ arm, data = dw, weights = weight, robust = TRUE)
)
.data_of <- list(Crude = dd, Matched = dm, Weighted = dw)
```

Code

``` r
# Three rows, always, so the report reads the same in every study. The crude
# row shows what the match and the weights changed. The matched and weighted
# rows need not agree: under ATT weights the weighted row describes every
# scored treated patient, the matched row only those the caliper kept.
hr_table <- do.call(rbind, lapply(names(fits), function(nm) {
  s <- summary(fits[[nm]])
  x <- .data_of[[nm]]
  n <- table(x$arm)
  e <- tapply(x$event, x$arm, sum)
  data.frame(
    analysis = nm,
    n_control = n[[1L]], n_treated = n[[2L]], events_control = e[[1L]], events_treated = e[[2L]],
    hr = s$conf.int[1L, "exp(coef)"], lower = s$conf.int[1L, "lower .95"], upper = s$conf.int[1L, "upper .95"],
    p = s$coefficients[1L, "Pr(>|z|)"],
    variance = if (nm == "Crude") {
      "model"
    } else if (nm == "Matched") {
      if (.set_weighted) "robust, clustered on the match set, match_wt weights" else "robust, clustered on pair"
    } else {
      "robust"
    }
  )
}))
.shown <- hr_table
.shown$ci <- sprintf("%.2f to %.2f", .shown$lower, .shown$upper)
.shown$p <- hvtiRtemplates:::.format_p(.shown$p)
knitr::kable(
  .shown[, c("analysis", "n_control", "events_control", "n_treated", "events_treated", "hr", "ci", "p", "variance")],
  digits = 2, row.names = FALSE,
  col.names = c("", paste(levels(dd$arm)[1L], c("n", "events")), paste(.treated, c("n", "events")),
                "HR", "95% CI", "p", "Variance")
)
```

|  | surgical n | surgical events | transcatheter n | transcatheter events | HR | 95% CI | p | Variance |
|:---|---:|---:|---:|---:|---:|:---|:---|:---|
| Crude | 514 | 257 | 286 | 188 | 1.90 | 1.57 to 2.30 | \<.001 | model |
| Matched | 215 | 140 | 215 | 129 | 1.05 | 0.83 to 1.32 | .7 | robust, clustered on pair |
| Weighted | 514 | 257 | 286 | 188 | 1.07 | 0.86 to 1.33 | .5 | robust |

Table 2: Hazard ratio, transcatheter versus surgical: crude, matched
(the primary result, variance clustered on the pair) and weighted (ATT
weights, robust variance). Efron ties

Code

``` r
# unnumbered: the counts beside the table
cat("Counts are patients, not weighted sums. ")
```

Counts are patients, not weighted sums.

Code

``` r
if (.n_unmatched_treated > 0) {
  cat(.n_unmatched_treated, ngettext(.n_unmatched_treated, " treated patient was", " treated patients were"),
      " left unmatched by the caliper. The matched row describes the treated patients the match kept, the weighted ",
      "row every scored treated patient, so a difference between the two may reflect that and not bias. ", sep = "")
} else {
  cat("Every treated patient was matched. ")
}
```

71 treated patients were left unmatched by the caliper. The matched row
describes the treated patients the match kept, the weighted row every
scored treated patient, so a difference between the two may reflect that
and not bias.

Code

``` r
if (.n_missing > 0) {
  cat(.n_missing, ngettext(.n_missing, " patient", " patients"), " with no ", TIME, " or ", EVENT, " left out of every fit",
      if (.n_broken > 0 && !.set_weighted) paste0(", leaving ", .n_broken, ngettext(.n_broken, " pair", " pairs"), " with one member"),
      if (.n_broken > 0 && .set_weighted) paste0(", leaving ", .n_broken, ngettext(.n_broken, " match set", " match sets"),
                                                 " with one arm only"),
      ". ", sep = "")
}
if (.n_no_weight > 0) {
  cat(.n_no_weight, ngettext(.n_no_weight, " patient", " patients"), " with no weight left out of the weighted fit. ",
      sep = "")
}
cat("\n")
```

## Kaplan-Meier curves

Survival by treatment on the matched patients, weighted by `match_wt`
for a 1:k match, and on the weighted patients, each with unweighted
numbers at risk. Curves that cross say the hazard ratio is not constant
over follow-up, which the next section tests.

Code

``` r
# unnumbered: defines the drawing; the two figures below call it
# One drawing for both figures, so the matched and weighted curves look alike.
# The at-risk counts are patients under observation, unweighted, in both.
km_figure <- function(x, weights = NULL) {
  km <- hvtiPlotR::hv_survival(x, time_col = "time", event_col = "event", group_col = "arm",
                               report_times = REPORT_TIMES, weights_col = weights)
  curve <- plot(km) + hvtiPlotR::theme_hv_manuscript(base_size = 12) +
    ggplot2::labs(x = paste0("Time (", TIME_UNIT, ")"), y = "Freedom from event", color = NULL, fill = NULL) +
    ggplot2::theme(legend.position = "top")
  hvtiPlotR::hv_atrisk_compose(curve, hvtiPlotR::hv_atrisk(km))
}
```

Code

``` r
.fig <- km_figure(dm, weights = if (.set_weighted) "match_wt")
save_figure(.fig, "cm-cox-km-matched", width = 6, height = 4)
.fig
```

![](assets/cf97df9c490746825e3c2b325a9a4e6d.png)

Figure 1: Kaplan-Meier curves by treatment on the matched patients,
weighted by match_wt for a 1:k match, with the numbers at risk

Code

``` r
.fig <- km_figure(dw, weights = "weight")
save_figure(.fig, "cm-cox-km-weighted", width = 6, height = 4)
.fig
```

![](assets/69d7a29240bf1241d16f326dc31ef1ae.png)

Figure 2: Kaplan-Meier curves by treatment, weighted (ATT weights), with
the unweighted numbers at risk

## Proportional hazards

The scaled Schoenfeld test on the matched fit, a callout when its p is
below 0.05, and the residuals for treatment with a smooth. A flat smooth
says the hazard ratio holds over follow-up; one that slopes says the
matched row is an average over a ratio that changes.

Code

``` r
# A small p says the hazard ratio changes over follow-up. That changes how the
# hazard ratio is read, an average over follow-up, not whether the job can run,
# so it warns and does not stop.
zph <- cox.zph(fits$Matched)
ph_table <- data.frame(term = rownames(zph$table), chisq = zph$table[, "chisq"], df = zph$table[, "df"],
                       p = zph$table[, "p"], row.names = NULL)
knitr::kable(ph_table, digits = 3, col.names = c("", "Chi-square", "df", "p"))
```

|        | Chi-square |  df |     p |
|:-------|-----------:|----:|------:|
| arm    |      0.515 |   1 | 0.473 |
| GLOBAL |      0.515 |   1 | 0.473 |

Table 3: Proportional hazards test on the matched fit (scaled Schoenfeld
residuals, Kaplan-Meier time scale)

Code

``` r
# unnumbered: the callout, when the test fails
.ph_p <- ph_table$p[ph_table$term == "GLOBAL"]
if (isTRUE(.ph_p < 0.05)) {
  warning("The proportional hazards test on the matched fit gives p = ", signif(.ph_p, 2), ".", call. = FALSE)
  cat("::: {.callout-warning}\nThe proportional hazards test gives p = ", signif(.ph_p, 2), ". The hazard ratio ",
      "changes over follow-up, so the matched row is an average over it: read it beside the Kaplan-Meier curves.\n:::\n",
      sep = "")
}
```

Code

``` r
.res <- data.frame(x = zph$x, y = zph$y[, 1L])
.smooth <- as.data.frame(stats::lowess(.res$x, .res$y))
.fig <- ggplot2::ggplot(.res, ggplot2::aes(.data$x, .data$y)) +
  ggplot2::geom_point(alpha = 0.4) +
  ggplot2::geom_line(data = .smooth, ggplot2::aes(.data$x, .data$y)) +
  ggplot2::geom_hline(yintercept = stats::coef(fits$Matched)[[1L]], linetype = "dashed") +
  ggplot2::labs(x = "Time (Kaplan-Meier scale)", y = "Beta(t) for treatment") +
  hvtiPlotR::theme_hv_manuscript(base_size = 12)
save_figure(.fig, "cm-cox-schoenfeld", width = 6, height = 4)
.fig
```

![](assets/04b7bfb39a4b11aac354cd8f29b2dd96.png)

Figure 3: Scaled Schoenfeld residuals for treatment on the matched fit,
with a lowess smooth. Flat is a constant hazard ratio

## Handoff

Code only: `cm-cox-report.rds`, the tables and coefficients with no
patient rows. Nothing to read here.

Code

``` r
# The numbers an ar document cites, with no patient rows: the table, each fit's
# coefficient and variance, the proportional hazards test and the counts. Its
# lineage traces them to match_set and the bundle.
report <- list(
  hr = hr_table,
  coef = lapply(fits, function(f) list(coef = stats::coef(f), var = stats::vcov(f))),
  ph = ph_table,
  counts = list(missing = .n_missing, broken_pairs = .n_broken, no_weight = .n_no_weight,
                unmatched_treated = .n_unmatched_treated),
  outcome = list(time = TIME, event = EVENT, time_unit = TIME_UNIT),
  bundle = .made_by
)
report <- hvtiRtemplates:::.attach_handoff_lineage(
  report, data = .provenance_data, artifacts = .provenance_artifacts,
  analysis = .model_read$lineage$analysis, cohort = .model_read$lineage$cohort,
  selection = attr(job_data$record, "selection")
)
saveRDS(report, set_path("estimates", "cm-cox-report.rds"))
```

## About this run

ImportantThis run ended as a draft

The box under the title was printed at the start of the render and
cannot change. This report was found to be a draft while it ran: it read
match_set.rds, which is not registered.

| Group | Item | Value |
|:---|:---|:---|
| Run | Started | 2026-12-19 11:00:21 EST |
|  | Ended | 2026-12-19 11:00:23 EST |
|  | Duration | 2 s |
|  | Status | draft (it read match_set.rds, which is not registered) |
|  | Rendered by | gallery |
|  | Host | gallery |
| Job | File | cm.cox.death.matched.qmd |
|  | Template | cm.cox |
|  | Subject | death |
|  | Type | matched |
|  | hvtiRtemplates | 1.7.8 |
| Dataset `built` | Version file | built_20261219.parquet |
|  | Version date | 2026-12-19 |
|  | Source file | built.rds |
|  | sha256 | d99147a5c095 |
|  | Manifest | current |
| Dataset `match_set.rds` | Version file | match_set.rds |
|  | Rows kept | 800 rows on 800 patients |
|  | WHERE | none |
|  | sha256 | 80b496344bd2 |
|  | Manifest | not in the manifest |
| Upstream | Handoff | `approach-propensity/lm-propensity_binary.rds` (propensity-model), rendered 2026-12-19 10:59:58 -0500, data built_20261219.parquet |
| Reproducibility | renv | not active |
|  | Packages | hvtiRutilities 1.5.33, survival 3.8-13, hvtiPlotR 2.8.29 |
