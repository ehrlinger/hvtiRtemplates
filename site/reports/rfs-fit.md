# Random forest survival: fit

# Random forest survival: fit

Published

2026-12-11 15:32

Gallery job on the synthetic cohort: survival after operation (iv_dead,
dead) on nine preoperative predictors.

An `rfs-fit` job grows a random survival forest and checks that it
learned something: out-of-bag error by number of trees, predicted
survival, the Brier score over follow-up, and a learning curve that asks
whether the cohort is large enough. **Importance and dependence plots
are not here.** They are the `rfs-explain` job in this same set, which
reads the forest this job saves instead of growing its own, so the
explanations always describe this forest.

Old `rfsrc.*` and `rf.*` jobs map onto three prefixes by outcome, read
from the job’s fit call and not from its name: a survival outcome is
`rfs`, a classification or binary outcome `rfc`, a continuous outcome
`rfr`.

Code

``` r
SUBJECT <- "dead"
TYPE    <- "rf"
.in <- knitr::current_input(dir = TRUE)
suppressPackageStartupMessages({
  library(randomForestSRC)
  library(ggRandomForests)
  library(hvtiRutilities)
})
# One thread, so a forest reproduces from machine to machine. Left unset,
# randomForestSRC runs on every core its OpenMP build can see, and on a
# multi-core server a varPro cross-validated cutoff changed with the thread
# count with every seed held fixed. Raise it for speed on a large forest, at the
# cost of that guarantee: a cached fit records its seed, data and package
# versions, never the threads it ran on.
options(rf.cores = 1L)
# The oldest versions this template works with.
# Below them a call here can fail or change meaning, and the message would
# arrive mid-render rather than here.
if (utils::packageVersion("randomForestSRC") < "3.7.0") {
  stop("This job needs randomForestSRC >= 3.7.0; ", utils::packageVersion("randomForestSRC"),
       " is installed.\nUpdate it, then re-render.", call. = FALSE)
}
# 4.0.1 is the first release with gg_learning() and learning_subsample(), for the
# learning curve.
if (utils::packageVersion("ggRandomForests") < "4.0.1") {
  stop("This job needs ggRandomForests >= 4.0.1; ", utils::packageVersion("ggRandomForests"),
       " is installed.\nUpdate it, then re-render.", call. = FALSE)
}
if (utils::packageVersion("hvtiPlotR") < "2.8.26") {
  stop("This job needs hvtiPlotR >= 2.8.26 for the red and blue its captions name; ", utils::packageVersion("hvtiPlotR"),
       " is installed.\nUpdate it, then re-render.", call. = FALSE)
}
# The study root is the nearest directory above this file holding _study.yml,
# so the job renders the same from the Render button, quarto render, or
# render_job(), at any depth, with no path in this document to edit.
# Without the guard in .job_setup(), an unedited job renders green over a
# meaningless analysis. Here that is a forest grown on the template's
# placeholder outcome, predictors and tree count, whose error curve and survival
# plots look exactly like a result.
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

# `rfs-fit` writes the forest through set_path() and `rfs-explain` reads it back,
# both by set, so an explanation can never be filed against a different set
# than the forest it explains. The write is the `save` chunk at the foot of
# this file.
# The draft banners, if any, and the box under the title, after all the code above.
.job$notice
```

**final** · data `built` `built_20261211.parquet`, dated 2026-12-11 ·
rendered by gallery on gallery · hvtiRtemplates 1.7.5

## Study choices

Edit these values for this study before rendering.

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

# Demo: follow-up time and the event indicator, coded 1 = event, 0 = censored.
TIME   <- "iv_dead"
EVENT  <- "dead"

# Demo: the candidate predictors. Name them rather than taking every column: a
# built dataset carries identifiers, dates and derived outcomes, and a forest
# will split on a date that quietly encodes follow-up.
PREDICTORS <- c("age", "female", "bmi", "hx_chf", "hx_dm", "nyha_pr", "lvef", "plvmassi", "creat_pr")
# Demo: the fewest events per candidate predictor before the report is marked
# draft (a final render stops). 20 is a guess, the low end of a 20 to 30 rule of
# thumb with no study behind it; 0 reports the ratio only. The learning curve
# under "Does the forest work?" measures what this ratio only guesses at, on
# this cohort.
MIN_EVENTS_PER_FEATURE <- 20

# Demo: forest size and seed. The error-by-trees plot below says whether NTREE
# was enough: a curve still falling at its right edge was not. SEED makes the
# forest reproducible and is part of its cache key. It is used twice, on
# purpose: cache_fit() seeds R's generator with it, and rfsrc() is handed it
# as `seed =`, negated as randomForestSRC documents. Without that
# argument rfsrc() draws a seed from R's generator, so the forest would depend
# on whatever ran before it.
NTREE <- 300
SEED  <- 2026

# Demo: how the trees split, sized for the events this cohort has. A survival
# split is decided by events, not patients, so a leaf needs a few events to say
# anything. NULL sizes a leaf for about 2 events, nodesize = 2 * n / events, and
# never below randomForestSRC's survival default of 15: about 60 for 60 events
# in 1,900 patients, about 160 for 150 in 12,000, and 15 for a cohort where
# events are common. A number overrides it.
NODESIZE <- NULL
# randomForestSRC's own defaults, written out so the report says what was used:
# 10 random split points per variable, sqrt(predictors) tried at each split
# (MTRY <- NULL), and log-rank splitting.
NSPLIT    <- 10
MTRY      <- NULL
SPLITRULE <- "logrank"

# Demo: TRUE searches for the leaf size with randomForestSRC::tune.nodesize()
# instead, and the forest uses the size it picks. Off by default: each grid
# value grows a 100-tree forest. The search here differs from that function's
# defaults in two ways, both for sparse events. It grows each forest on 63.2% of
# patients; the default, min(0.632 n, max(150, n^0.8)), keeps about 420 of
# 1,900 patients and 1,830 of 12,000, which is about 13 and 23 events at the
# event rates above, too few to tell one leaf size from another. And its grid
# reaches twice the 2-event size rather than stopping at 150, which a large
# sparse cohort needs. The search always drops patients missing a predictor,
# so with NA_ACTION <- "na.impute" it tunes on the complete cases only.
TUNE_NODESIZE <- FALSE

# The learning curve: is the cohort large enough? It refits the forest on
# subsamples of LEARNING_FRACTIONS of the patients, LEARNING_B times each, plus
# a bootstrap of the whole cohort, and tracks two things against the number of
# events: the out-of-bag error, and whether the top LEARNING_TOP_K variables by
# importance agree from one refit to the next (the top one fewer than there are
# predictors, when that is smaller). The second is the bar for
# rfs-explain, and it needs far more events than the first. The refits use a
# forest of their own, LEARNING_NTREE trees with the leaf size above, because
# the curve needs agreement between forests rather than one precise forest,
# and NTREE trees each would multiply the cost by NTREE / LEARNING_NTREE.
# Three fractions and the whole-cohort bootstrap, 20 refits each, is 80
# forests; it is cached and run by run_job().
LEARNING_FRACTIONS <- c(0.125, 0.25, 0.5)
LEARNING_B         <- 20
LEARNING_TOP_K     <- 5
LEARNING_NTREE     <- 250

# Demo: the recommendation printed under the learning curve. LEARNING_AGREEMENT is
# the agreement, Jaccard and Kendall tau both, that the top variables must reach at
# the rightmost point to call the cohort large enough. 0.8 is a cautious start, not
# evidence: with the top 5, a mean Jaccard of 0.8 needs most refits to share all
# five. MIN_PREDICTORS is the fewest candidate predictors for which a forest is
# worth fitting over a regression model. Both are advice; the job never stops on them.
LEARNING_AGREEMENT <- 0.8
MIN_PREDICTORS     <- 10

# Demo: "na.omit" drops a patient missing any predictor; "na.impute" keeps them
# and imputes inside the forest. The classification and regression exemplars
# imputed. Dropping is simpler to report and can shrink the cohort a great deal.
NA_ACTION <- "na.omit"

# Set TRUE after changing a choice above. A cache whose inputs changed stops the
# render instead of returning the old forest; TRUE recomputes only the caches
# that are out of date, so it is safe to leave on while iterating.
REFIT <- FALSE

# Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher);
# options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package.
# SAVE_FIGURES <- FALSE saves none; FIGURES keeps only the figures whose names
# start with one of its entries, e.g. FIGURES <- c("rfs-fit-diagnostics"). The names are the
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
job_data <- hvtiRtemplates::read_job_data(.cfg, dataset = DATASET, analysis_set = ANALYSIS_SET,
                                          where = WHERE, id_col = ID, key_cols = KEY, join = JOIN, join_cols = JOIN_VARS,
                                          reduce = REDUCE, join_key_cols = JOIN_KEY, one_row_per_patient = TRUE)
d <- job_data$data
.provenance_data <- c(if (exists(".provenance_data")) .provenance_data else list(), list(job_data$provenance),
                      if (!is.null(job_data$provenance_join)) list(job_data$provenance_join))
knitr::kable(job_data$record, col.names = c("Data", ""))
.outcomes <- intersect(c(TIME, EVENT), PREDICTORS)
if (length(.outcomes)) {
  stop("Do not include outcome variable(s) in PREDICTORS: ", paste(.outcomes, collapse = ", "), ".", call. = FALSE)
}
.duplicated <- unique(PREDICTORS[duplicated(PREDICTORS)])
if (length(.duplicated)) {
  stop("PREDICTORS names a variable more than once: ", paste(.duplicated, collapse = ", "), ".", call. = FALSE)
}
# A forest must not be trained on an identifier. It would split on who a
# patient is, not on what is true of them, and the saved forest keeps its
# training columns, so the identifier would be written into rfs.rds.
.selection <- attr(job_data$record, "selection")
.identifiers <- PREDICTORS[tolower(PREDICTORS) %in% tolower(c(.selection$id, .selection$key))]
if (length(.identifiers)) {
  stop("Do not include the patient identifier or a KEY column in PREDICTORS: ",
       paste(.identifiers, collapse = ", "), ".", call. = FALSE)
}
# Nor may the identifier be the outcome: the forest keeps its outcome column
# too. A KEY column that is not the ID, a visit time say, may be one.
if (any(tolower(c(TIME, EVENT)) == tolower(.selection$id))) {
  stop("The patient identifier (", .selection$id, ") cannot be an outcome of this job.", call. = FALSE)
}
.missing <- setdiff(c(TIME, EVENT, PREDICTORS), names(d))
if (length(.missing)) {
  stop("Not in the data this job read: ", paste(.missing, collapse = ", "), ".",
       hvtiRtemplates:::.column_case_hint(.missing, names(d)),
       call. = FALSE)
}
d <- d[, c(TIME, EVENT, PREDICTORS), drop = FALSE]

# A forest cannot learn from a patient with no outcome, and na.impute would
# impute one, inventing follow-up. So the outcome is required whatever
# NA_ACTION says.
.no_outcome <- is.na(d[[TIME]]) | is.na(d[[EVENT]])
if (any(.no_outcome)) {
  stop(sum(.no_outcome), " patient(s) have no time or status. Resolve them in the ",
       "dataset build; the forest will not.", call. = FALSE)
}

# randomForestSRC reads a status above 1 as a competing event, so a 1/2 coding,
# which survival::Surv() accepts, would grow a competing-risks forest without
# a word. Refuse it here instead.
if (!all(d[[EVENT]] %in% c(0, 1))) {
  stop(EVENT, " must be coded 0 and 1 (1 = event); found ",
       paste(sort(unique(d[[EVENT]])), collapse = ", "), ".", call. = FALSE)
}

# A forest splits a text column only as a factor, so text predictors are
# converted here, and named, rather than left for the fit to refuse or coerce.
.chr <- PREDICTORS[vapply(d[PREDICTORS], is.character, logical(1L))]
if (length(.chr)) {
  d[.chr] <- lapply(d[.chr], factor)
  cat("Text predictors converted to factors: ", paste(.chr, collapse = ", "), "\n", sep = "")
}
```

| Data                |                                          |
|:--------------------|:-----------------------------------------|
| Source              | dataset `built` (built_20261211.parquet) |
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
# na.omit drops a patient missing any predictor and na.impute keeps them, so the
# cohort the forest is grown on is said here, before it is.
# randomForestSRC discards a predictor with no values at all and keeps every
# row, so such a column would leave the forest without a word and the table
# below would count every row as dropped. Stop on it instead.
.empty <- PREDICTORS[vapply(d[PREDICTORS], function(x) all(is.na(x)), logical(1L))]
if (length(.empty)) {
  stop("PREDICTORS names a column with no values: ", paste(.empty, collapse = ", "),
       ". Remove it from PREDICTORS.", call. = FALSE)
}
.na_handling <- if (NA_ACTION == "na.impute") "impute" else "drop"
.missing_values <- hvtiRtemplates:::.missing_cases(d, TIME = TIME, EVENT = EVENT, PREDICTORS = PREDICTORS, action = .na_handling)
knitr::kable(.missing_values)
```

| Variable       | Setting    | Missing                              |
|:---------------|:-----------|:-------------------------------------|
| creat_pr       | PREDICTORS | 75                                   |
| Complete cases |            | 725 of 800 rows analyzed; 75 dropped |

Table 2: Missing values in the model’s variables

## Forest

Code

``` r
# cache_fit() writes <dir>/<name>.rds and its default dir is the study's
# estimates folder, not this set's, so every call here names the set's.
CACHE_DIR <- dirname(set_path("estimates", "rfs.rds"))
model <- stats::as.formula(paste0("Surv(", TIME, ", ", EVENT, ") ~ ."))
# The saved forest keeps this formula, and a formula keeps the environment it
# was made in. That is the global environment in a render, which a saved file
# only refers to; set it, so a job run anywhere else does not write every
# object beside the formula, `job_data` and its patient IDs included, into
# the forest.
environment(model) <- globalenv()
# The leaf size for about 2 events per leaf, counted on the patients the forest
# will be grown on: na.omit drops a patient missing any predictor.
.grown <- if (NA_ACTION == "na.omit") stats::complete.cases(d) else rep(TRUE, nrow(d))
.events <- sum(d[[EVENT]][.grown] == 1)
.nodesize_rule <- max(15L, as.integer(ceiling(2 * sum(.grown) / max(.events, 1L))))
.epf <- hvtiRtemplates:::.check_events_per_feature(c(cohort = .events), length(PREDICTORS), MIN_EVENTS_PER_FEATURE)
if (isTRUE(TUNE_NODESIZE)) {
  # Quoted once, so the check below and cache_fit() read the same call; a cache_fit() of a quoted
  # call keys the call, so a search cached before this was quoted still loads.
  .tune_code <- quote(
    tune.nodesize(model, d, nodesize.try = c(1:9, seq(10, max(150L, 2L * .nodesize_rule), by = 5)),
                  sampsize = function(x) x * 0.632, nsplit = NSPLIT, mtry = MTRY, splitrule = SPLITRULE,
                  na.action = NA_ACTION, trace = FALSE, seed = abs(SEED))
  )
  # Refused outside run_job() only when the search will actually run: a current cache loads, even under REFIT.
  if (hvtiRutilities::cache_would_fit("rfs-nodesize", .tune_code, seed = SEED, dir = CACHE_DIR, refit = REFIT)) {
    hvtiRtemplates::guard_long_fit("rfs-nodesize", dir = CACHE_DIR,
                                   why = "the leaf-size search grows a 100-tree forest at each grid value", refit = REFIT)
  }
  tuned <- cache_fit("rfs-nodesize", .tune_code, seed = SEED, dir = CACHE_DIR, refit = REFIT)
  .nodesize <- tuned$nsize.opt
  if (is.na(.nodesize)) {
    stop("tune.nodesize() found no leaf size: every grid value failed. Set NODESIZE instead.", call. = FALSE)
  }
} else {
  .nodesize <- if (is.null(NODESIZE)) .nodesize_rule else NODESIZE
}
cat(sprintf("%d patients, %d events: nodesize %d (%s), about %.1f events per leaf.\n", sum(.grown), .events,
            as.integer(.nodesize),
            if (isTRUE(TUNE_NODESIZE)) "tuned" else if (is.null(NODESIZE)) "2 events per leaf" else "set",
            .nodesize * .events / sum(.grown)))
```

    725 patients, 406 events: nodesize 15 (2 events per leaf), about 8.4 events per leaf.

Code

``` r
cat(sprintf("%.1f events per candidate predictor (%d predictors).\n", .epf$events_per_feature, length(PREDICTORS)))
```

    45.1 events per candidate predictor (9 predictors).

Code

``` r
forest <- cache_fit(
  "rfs-forest",
  rfsrc(model, data = d, ntree = NTREE, nodesize = .nodesize, nsplit = NSPLIT, mtry = MTRY, splitrule = SPLITRULE,
        na.action = NA_ACTION, importance = "none", block.size = 1, seed = -abs(SEED)),
  seed = SEED, dir = CACHE_DIR, refit = REFIT
)
forest
```

                             Sample size: 725
                        Number of deaths: 406
                         Number of trees: 300
               Forest terminal node size: 15
           Average no. of terminal nodes: 35.8033
    No. of variables tried at each split: 3
                  Total no. of variables: 9
           Resampling used to grow trees: swor
        Resample size used to grow trees: 458
                                Analysis: RSF
                                  Family: surv
                          Splitting rule: logrank *random*
           Number of random split points: 10
                              (OOB) CRPS: 4.64026879
                 (OOB) standardized CRPS: 0.17501862
       (OOB) Requested performance error: 0.32486021

**With few events, expect noise in importance.** At 60 or 150 events a
predictor carrying no signal can get a VIMP of 0 or below in
`rfs-explain`. That is the expected reading for noise, not a defect;
`rfs-explain` says how to read it.

`importance = "none"` is deliberate. Importance is the explain job’s
work, and cached there on its own, so it can be recomputed without
regrowing the forest.

`block.size = 1` is deliberate too. With importance off, randomForestSRC
records the out-of-bag error only at the last tree, and the error plot
below would be one point. One block per tree gives the curve that shows
whether `NTREE` was large enough.

## Does the forest work?

Code

``` r
# Out-of-bag error by number of trees.
err <- gg_error(forest)
.fig <- plot(err) + hvtiPlotR::theme_hv_manuscript(base_size = 12)
save_figure(.fig, "rfs-fit-diagnostics-error")
.fig
```

![](assets/8d71d534f094b98c02a6983dd17f7dbb.png)

Figure 1: Out-of-bag error by number of trees. The black solid line is
the out-of-bag error after each additional tree.

Code

``` r
# Out-of-bag predicted survival, one curve per patient.
surv <- gg_rfsrc(forest)
# The manuscript theme hides the legend and its title, so the caption names the colors.
# Red for the event and blue for censored, as in every house figure: ggRandomForests sets no
# scale, and ggplot's default would draw the censored patients red.
.fig <- plot(surv) +
  hvtiPlotR::scale_color_hv(event = "TRUE", censored = "FALSE", labels = c(`FALSE` = "Censored", `TRUE` = "Event")) +
  hvtiPlotR::theme_hv_manuscript(base_size = 12, legend.position = "top", legend.title = ggplot2::element_text())
save_figure(.fig, "rfs-fit-diagnostics-survival")
.fig
```

![](assets/8420901f0c7f23bdc135b189e2f2ea23.png)

Figure 2: Out-of-bag predicted survival, one curve per patient. Each
step line is one patient’s predicted survival over follow-up, red for
patients who had the event and blue for those censored.

Code

``` r
# Brier score over follow-up. Lower is better, and 0.25 is what a coin flip
# scores.
brier <- gg_brier(forest)
.fig <- plot(brier) + hvtiPlotR::theme_hv_manuscript(base_size = 12)
save_figure(.fig, "rfs-fit-diagnostics-brier")
.fig
```

![](assets/beb9bc3e81eb2a68bf24b1981f926c3a.png)

Figure 3: Brier score over follow-up. The black solid line is the
out-of-bag Brier score at each time, lower being better.

Code

``` r
# The survival counterpart of variance explained. A patient no tree left out
# has no out-of-bag prediction, and randomForestSRC leaves them out.
.oob <- stats::complete.cases(forest$survival.oob)
.brier <- randomForestSRC::get.brier.survival(forest, cens.model = "km")
# The baseline: the cohort's Kaplan-Meier survival given to every patient,
# scored by the same function, so it has the same censoring weights, times and
# patients as the forest. It is swapped into a copy of the forest only for the
# rows that have an out-of-bag prediction, so the patients stay the same.
.km <- survival::survfit(survival::Surv(forest$yvar[, 1], forest$yvar[, 2]) ~ 1)
.km_surv <- summary(.km, times = forest$time.interest, extend = TRUE)$surv
.reference <- forest
.reference$survival.oob[.oob, ] <- matrix(.km_surv, sum(.oob), length(.km_surv), byrow = TRUE)
.brier_ref <- randomForestSRC::get.brier.survival(.reference, cens.model = "km")
# Harrell's C from the out-of-bag mortality, on the same patients. get.cindex()
# returns the concordance error, one minus C. The error curve's last point is
# not used: randomForestSRC 3.10.0 records a value there that differs from
# get.cindex() and survival::concordance() by about 0.007 on the veteran data.
.cindex <- 1 - randomForestSRC::get.cindex(forest$yvar[.oob, 1], forest$yvar[.oob, 2], forest$predicted.oob[.oob])
knitr::kable(data.frame(
  measure = c("Patients with an out-of-bag prediction", "Integrated out-of-bag Brier score",
              "Integrated Brier score of Kaplan-Meier", "Integrated Brier skill score", "Harrell's C"),
  value = c(paste(sum(.oob), "of", length(.oob)),
            format(signif(c(.brier$crps.std, .brier_ref$crps.std, 1 - .brier$crps.std / .brier_ref$crps.std, .cindex), 3)))
))
```

| measure                                | value      |
|:---------------------------------------|:-----------|
| Patients with an out-of-bag prediction | 725 of 725 |
| Integrated out-of-bag Brier score      | 0.175      |
| Integrated Brier score of Kaplan-Meier | 0.210      |
| Integrated Brier skill score           | 0.165      |
| Harrell’s C                            | 0.671      |

Table 3: Integrated Brier skill score. How many patients have an
out-of-bag prediction, the forest’s out-of-bag Brier score averaged over
follow-up, the same for the Kaplan-Meier curve given to every patient,
and the forest’s skill, one minus their ratio, then the forest’s
out-of-bag Harrell’s C.

The five rows, in order:

- **Patients with an out-of-bag prediction.** A patient gets one only
  from a tree grown without them. Each tree leaves out about a third of
  the patients, so after *b* trees a patient has none with a chance of
  roughly 0.63 to the power *b*. Both scores below rest on these
  patients alone. When this row is short of the whole cohort, the forest
  has too few trees; raise `NTREE`.
- **Integrated out-of-bag Brier score.** The curve in the Brier figure
  above, averaged over follow-up: the area under it divided by the
  length of follow-up. At each time the Brier score is the mean squared
  difference between a patient’s predicted survival and whether they
  were still alive, with censored patients handled by weighting the
  others by the chance of still being under observation (the
  Kaplan-Meier estimate of censoring). 0 is perfect.
- **Integrated Brier score of Kaplan-Meier.** The same score for the
  simplest prediction there is: every patient given the cohort’s
  Kaplan-Meier curve. It needs no predictors, so it is the baseline the
  forest must beat. It is computed with the same function, censoring
  weights, times and patients as the forest’s, so the two differ only in
  the predictions.
- **Integrated Brier skill score.** One minus the second row over the
  third: the share of the Kaplan-Meier curve’s error the forest removes,
  sometimes called R squared for survival. It reads like variance
  explained, 1 perfect and 0 no better than Kaplan-Meier, and it is out
  of bag, so it is not inflated by scoring the patients the forest was
  fit to. It can fall below 0, and when it does the forest predicts
  survival worse than the cohort’s curve. Late in follow-up few patients
  remain at risk and the censoring weights grow large, so a long thin
  tail can move this score; read it with the Brier figure.
- **Harrell’s C.** Over every pair of patients whose order of events is
  known, the share in which the forest gave the patient with the earlier
  event the higher risk. 0.5 is a coin flip and 1 a perfect ordering. It
  is computed from the out-of-bag predictions and is close to, though
  not exactly, one minus the last point of the error curve above, which
  randomForestSRC records its own way. C measures discrimination, the
  order, and the rows above measure accuracy, the probabilities: a
  forest whose predicted survival is off by the same amount for everyone
  keeps its C and loses Brier skill. Read the two together.

### Is the cohort large enough?

Code

``` r
# One randomForestSRC::subsample() result per fraction and the whole-cohort
# bootstrap last. Each subsample keeps the share of events of the cohort
# (stratify = TRUE), and learning_subsample() records that, so the events in each
# subsample refit are exact. The bootstrap draws with replacement, so its events
# vary from draw to draw: the count shown for it is the cohort's, the expected
# number in each draw, not an exact one.
# randomForestSRC 3.10.0 crashes R when it double-bootstraps a forest that imputed missing values (na.impute on
# data with any NA); the plain subsamples are safe. So the learning curve first fills the gaps, once, with the main
# forest's imputed values, and its own forests then have nothing to impute. Those values came from the whole cohort,
# outcomes included, so each refit has seen part of the patients it leaves out, and every fraction may be
# optimistic; the table, captions and reading text say so. If the gaps cannot be filled (the forest dropped rows),
# the whole-cohort bootstrap is left out instead and the curve stops at the largest fraction.
.learning_filled <- NA_ACTION == "na.impute" && length(forest$imputed.indv) > 0L && nrow(forest$xvar) == nrow(d)
.d_learn <- d
if (.learning_filled) {
  .d_learn[forest$imputed.indv, names(forest$imputed.data)] <- forest$imputed.data
  message(sprintf(paste0("The learning curve fills the gaps in %d rows once, with the main forest's imputed values. ",
                         "Those were estimated from the whole cohort, so every fraction may be optimistic."),
                  length(forest$imputed.indv)))
}
.learning_boot <- !(NA_ACTION == "na.impute" && anyNA(.d_learn))
if (!.learning_boot) {
  message("The whole-cohort bootstrap is left out: the forest imputes missing values, and randomForestSRC cannot ",
          "double-bootstrap such a forest. The curve stops at the largest fraction.")
}
# Quoted once, so the check below and cache_fit() read the same call.
.learning_code <- quote({
  .lf <- rfsrc(model, data = .d_learn, ntree = LEARNING_NTREE, nodesize = .nodesize, nsplit = NSPLIT, mtry = MTRY,
               splitrule = SPLITRULE, na.action = NA_ACTION, importance = "permute", seed = -abs(SEED))
  learning_subsample(.lf, fractions = LEARNING_FRACTIONS, replicates = LEARNING_B, bootstrap = .learning_boot)
})
# Refused outside run_job() only when the refits will actually run: a current cache loads, even under REFIT.
if (hvtiRutilities::cache_would_fit("rfs-learning", .learning_code, seed = SEED, dir = CACHE_DIR, refit = REFIT)) {
  hvtiRtemplates::guard_long_fit("rfs-learning", dir = CACHE_DIR,
                                 why = sprintf("the learning curve grows %d forests of %d trees",
                                               (length(LEARNING_FRACTIONS) + .learning_boot) * LEARNING_B, LEARNING_NTREE),
                                 refit = REFIT)
}
learning_fits <- cache_fit("rfs-learning", .learning_code, seed = SEED, dir = CACHE_DIR, refit = REFIT)
# The top-k set must leave at least one predictor out. With k equal to the number
# of predictors every refit has the same set, and the Jaccard agreement is 1 however
# the ranking moves. With a single predictor there is no ranking to agree on, and
# both measures say nothing.
.learning_k <- max(1L, min(as.integer(LEARNING_TOP_K), length(PREDICTORS) - 1L))
if (length(PREDICTORS) < 2L) {
  message("One predictor: there is no importance ranking, so the agreement measures are not informative. ",
          "Read the error curve only.")
}
# With one predictor gg_learning() warns that top_k covers every predictor and leaves the Jaccard agreement NA. The
# message above already says so, and its advice to lower top_k cannot apply, so that one warning is muffled.
learning <- withCallingHandlers(
  gg_learning(learning_fits, top_k = .learning_k, min_events = 50),
  warning = function(w) {
    if (length(PREDICTORS) < 2L && grepl("'top_k'", conditionMessage(w), fixed = TRUE)) invokeRestart("muffleWarning")
  }
)
# The captions and the reading note follow what ran. Without the bootstrap the rightmost point is the largest
# subsample, not the whole cohort; with filled gaps every fraction may be optimistic, not only those above one half.
# In a saved report or an exported figure the console messages above are gone, so this is where a reader learns it.
if (.learning_filled) {
  .learning_note <- paste0("Missing values were filled in once with the forest's imputed values, which were ",
                           "estimated from the whole cohort, outcomes included. Every refit has therefore ",
                           "seen part of the patients it leaves out, so its error and agreement may be ",
                           "optimistic at every fraction, not only above one half.")
} else if (!.learning_boot) {
  .learning_note <- paste0("The whole-cohort bootstrap was left out: the forest imputes missing values that ",
                           "could not be filled in, and randomForestSRC cannot double-bootstrap such a ",
                           "forest. The curve stops at the largest fraction, a subsample.")
} else {
  .learning_note <- ""
}
.learning_right <- if (.learning_boot) paste0(" (for the rightmost point, the whole-cohort bootstrap, drawn ",
                                              "as a square, the cohort's events: the expected number in each ",
                                              "draw)") else ""
.learning_caps <- list(
  tbl = paste(paste0("Learning curve. Error is the mean out-of-bag error (1 - C-index) of the refits at each",
                     " fraction; agreement is between the refits' top variables by importance."),
              if (.learning_boot) paste0("Fraction 1 is a bootstrap of the whole cohort: its events are the ",
                                         "cohort's, the number expected in each draw, which varies because ",
                                         "the bootstrap draws with replacement."),
              .learning_note),
  stability = paste(sprintf(paste0("Agreement of the top variables by importance between refits, by the ",
                                   "number of events in each refit%s. A line that is still rising at the ",
                                   "rightmost point means the importance ranking would change with more ",
                                   "patients. Open markers have fewer than 50 events; triangles are ",
                                   "fractions above one half, where agreement is optimistic."), .learning_right),
                    paste0("Jaccard runs from 0, no top variable shared, to 1, the same set; Kendall tau ",
                           "from -1, the order reversed, through 0, no relation, to 1, the same order. The dashed line marks 0."),
                    .learning_note),
  error = paste(sprintf(paste0("Out-of-bag error (1 - C-index) by the number of events in each refit%s. Gray",
                               " points are single refits and the black line their mean, each mean drawn in ",
                               "its fraction's marker. Boxes span the 15th to 85th percentile of the refits, ",
                               "with a line at the median. Open markers have fewer than 50 events, too few for ",
                               "their error to be trusted."), .learning_right),
                .learning_note)
)
```

**What the agreement measures.** Every refit ranks the predictors by
importance, and each pair of refits at a fraction is compared on its top
5 variables. The table and figure show the mean over all pairs. Both
measures are 1 when two refits agree exactly and share the figure’s
axis, but they do not share a floor.

- **Jaccard** asks whether two refits pick the same top variables, in
  any order: the number they share divided by the number in either. It
  runs from 0, no variable in common, to 1, the same set. With the top
  5, a pair sharing 4 of them scores 0.67, 3 scores 0.43, 2 scores 0.25,
  1 scores 0.11.
- **Kendall tau** asks whether two refits put those variables in the
  same order. It is taken over every variable in either top set, ranked
  by each refit’s full importance, so a variable in one top set and not
  the other counts against it. It runs from -1, the order reversed,
  through 0, no relation, to 1, the same order. A tau of 0.6 means about
  80% of pairs of variables fall in the same order in both refits; at or
  below 0 the order is no better than chance.

Code

``` r
.lt <- summary(learning)
# Exact for a stratified subsample; for the bootstrap, and any unstratified draw, the count is the expected one.
.lt_deaths <- ifelse(.lt$counts == "exact", format(.lt$events), paste(format(.lt$events), "(expected)"))
.lt_caution <- ifelse(.lt$low_events, "few events", ifelse(.lt$optimistic, "optimistic", ""))
# Filled gaps make every fraction optimistic, so every row says so; the caption says why.
if (.learning_filled) .lt_caution <- ifelse(nzchar(.lt_caution), paste0(.lt_caution, ", imputed"), "imputed")
knitr::kable(
  data.frame(Fraction = .lt$fraction, Patients = .lt$n, Events = .lt_deaths, Refits = .lt$B,
             Error = sprintf("%.3f (SD %.3f)", .lt$error_mean, .lt$error_sd),
             Jaccard = sprintf("%.2f", .lt$jaccard), `Kendall tau` = sprintf("%.2f", .lt$kendall),
             Caution = .lt_caution,
             check.names = FALSE),
  align = "rrrrrrrl"
)
```

| Fraction | Patients | Events | Refits | Error | Jaccard | Kendall tau | Caution |
|---:|---:|---:|---:|---:|---:|---:|:---|
| 0.125 | 89 | 50 | 20 | 0.369 (SD 0.044) | 0.57 | 0.26 |  |
| 0.250 | 180 | 101 | 20 | 0.344 (SD 0.028) | 0.63 | 0.42 |  |
| 0.500 | 362 | 203 | 20 | 0.333 (SD 0.016) | 0.64 | 0.61 |  |
| 1.000 | 725 | 406 (expected) | 20 | 0.339 (SD 0.014) | 0.77 | 0.72 |  |

Table 4: Learning curve. Error is the mean out-of-bag error (1 -
C-index) of the refits at each fraction; agreement is between the
refits’ top variables by importance. Fraction 1 is a bootstrap of the
whole cohort: its events are the cohort’s, the number expected in each
draw, which varies because the bootstrap draws with replacement.

Code

``` r
# The dashed line marks 0, Kendall tau's no relation between two orders, and the floor of Jaccard.
.fig <- plot(learning) +
  ggplot2::geom_hline(yintercept = 0, linetype = "dashed") +
  # Two legends, the measures and the markers: side by side they run past a 6.5 inch figure, so they stack.
  hvtiPlotR::theme_hv_manuscript(base_size = 12, legend.position = "top", legend.box = "vertical")
save_figure(.fig, "rfs-fit-learning-stability")
.fig
```

![](assets/62beac31b8b211c68ae8b661218fa6c8.png)

Figure 4: Agreement of the top variables by importance between refits,
by the number of events in each refit (for the rightmost point, the
whole-cohort bootstrap, drawn as a square, the cohort’s events: the
expected number in each draw). A line that is still rising at the
rightmost point means the importance ranking would change with more
patients. Open markers have fewer than 50 events; triangles are
fractions above one half, where agreement is optimistic. Jaccard runs
from 0, no top variable shared, to 1, the same set; Kendall tau from -1,
the order reversed, through 0, no relation, to 1, the same order. The
dashed line marks 0.

Code

``` r
# A box per fraction, from the 15th to the 85th percentile of its refits, with a line at the median.
.fig <- plot(learning, panel = "error") +
  hvtiRtemplates:::.learning_error_box(learning) +
  hvtiPlotR::theme_hv_manuscript(base_size = 12, legend.position = "top")
save_figure(.fig, "rfs-fit-learning-error")
.fig
```

![](assets/1a92cda21bd90f7a2e7657c91f1702fc.png)

Figure 5: Out-of-bag error (1 - C-index) by the number of events in each
refit (for the rightmost point, the whole-cohort bootstrap, drawn as a
square, the cohort’s events: the expected number in each draw). Gray
points are single refits and the black line their mean, each mean drawn
in its fraction’s marker. Boxes span the 15th to 85th percentile of the
refits, with a line at the median. Open markers have fewer than 50
events, too few for their error to be trusted.

**Reading the curve.** The error usually levels off long before the
importance ranking does. A cohort whose error has flattened can still
give a ranking that a second cohort of the same size would not
reproduce. Read the agreement at the whole cohort, and whether the line
is still rising there. How many events a stable ranking needs depends on
the signal: the weaker the predictors, the more events it takes to reach
an agreement of 0.8. That 0.8 is a reference point, not a threshold this
job enforces. Agreement at a fraction above one half is optimistic,
because refits that large share most of their patients, and the
whole-cohort point is a bootstrap for that reason. Its events are the
cohort’s: a bootstrap draws with replacement, so each draw has about
that many, some more and some fewer. The agreement is between the top
variables, so it needs predictors left out: with 5 or fewer predictors
the job compares the top one fewer than there are.

WarningRecommendation

**Cohort size: not yet.** At the rightmost point, 406 events, the top-5
Jaccard is 0.77 and Kendall tau 0.72, against 0.80 (LEARNING_AGREEMENT),
and agreement was still rising, by 0.13 since the previous point. The
top variables change from refit to refit at this cohort size. The forest
may still predict (see the error curve), but its importance ranking and
the partial plots drawn from it are not yet reproducible.

**Predictors: few.** 9 predictors, under 10 (MIN_PREDICTORS). With this
few, a Cox model on the same predictors is likely as informative and
simpler to report; fit one alongside before relying on the forest.

Both thresholds are study choices, set under `EDIT:`, not rules.

Code

``` r
# The product of this job, and what rfs-explain reads. It is separate from the
# cache on purpose: cache_fit() stores a keyed record rather than the bare
# forest, so the cache is this job's internals and this file is its interface.
# The price is the forest on disk twice.
.forest_event <- forest$yvar[[EVENT]]
.forest_cohort <- list(
  n = as.integer(nrow(forest$yvar)),
  n_events = as.integer(sum(.forest_event == 1)),
  n_censored = as.integer(sum(.forest_event == 0))
)
forest <- hvtiRtemplates:::.attach_handoff_lineage(
  forest,
  data = .provenance_data,
  analysis = list(
    time = list(variable = TIME),
    event = list(variable = EVENT, event = 1L, censored = 0L)
  ),
  cohort = .forest_cohort,
  # rfs-explain takes the rows, ID and KEY of this fit from this record.
  selection = attr(job_data$record, "selection")
)
saveRDS(forest, set_path("estimates", "rfs.rds"))
```

## About this run

| Group | Item | Value |
|:---|:---|:---|
| Run | Started | 2026-12-11 15:32:23 EST |
|  | Ended | 2026-12-11 15:32:50 EST |
|  | Duration | 27 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Job | File | rfs.fit.dead.rf.qmd |
|  | Template | rfs.fit |
|  | Subject | dead |
|  | Type | rf |
|  | hvtiRtemplates | 1.7.5 |
| Dataset `built` | Version file | built_20261211.parquet |
|  | Version date | 2026-12-11 |
|  | Source file | built.rds |
|  | Rows kept | 800 rows on 800 patients |
|  | WHERE | none |
|  | sha256 | d99147a5c095 |
|  | Manifest | current |
| Reproducibility | Seed | 2026 |
|  | renv | not active |
|  | Packages | randomForestSRC 3.10.0, ggRandomForests 4.0.1, hvtiRutilities 1.5.32, hvtiPlotR 2.8.28 |
