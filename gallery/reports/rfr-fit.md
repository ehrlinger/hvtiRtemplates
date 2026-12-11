# Random forest regression: fit

# Random forest regression: fit

Published

2026-12-11 03:28

Gallery job on the synthetic cohort: postoperative length of stay,
logged (log_los).

An `rfr-fit` job grows a regression forest and checks that it learned
something: out-of-bag error by number of trees, the out-of-bag
predictions, and a learning curve that asks whether the cohort is large
enough. **Importance and dependence plots are not here.** They are the
`rfr-explain` job in this same set, which reads the forest this job
saves instead of growing its own, so the explanations always describe
this forest.

Every regression exemplar tuned the forest (`tune.rfsrc()`) before
fitting. This template does not: tuning is a study’s choice, added above
the `fit` chunk when the error curve says the defaults are not enough.

Old `rfsrc.*` and `rf.*` jobs map onto three prefixes by outcome, read
from the job’s fit call and not from its name: a survival outcome is
`rfs`, a classification or binary outcome `rfc`, a continuous outcome
`rfr`.

Code

``` r
SUBJECT <- "los"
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
# The study root is the nearest directory above this file holding _study.yml,
# so the job renders the same from the Render button, quarto render, or
# render_job(), at any depth, with no path in this document to edit.
# Without the guard in .job_setup(), an unedited job renders green over a
# meaningless analysis. Here that is a forest grown on the template's
# placeholder outcome, predictors and tree count, whose error curve and
# predicted-against-observed plot look exactly like a result.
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

# `rfr-fit` writes the forest through set_path() and `rfr-explain` reads it back,
# both by set, so an explanation can never be filed against a different set
# than the forest it explains. The write is the `save` chunk at the foot of
# this file.
# The draft banners, if any, and the box under the title, after all the code above.
.job$notice
```

**final** · data `built` `built_20261211.parquet`, dated 2026-12-11 ·
rendered by gallery on gallery · hvtiRtemplates 1.7.4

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

# Demo: the continuous outcome. Transform it first if its distribution calls
# for it (a length of stay is usually logged); the forest predicts on the
# scale given here.
RESPONSE <- "log_los"

# Demo: the candidate predictors. Name them rather than taking every column: a
# built dataset carries identifiers, dates and derived outcomes, and a forest
# will split on a date that quietly encodes follow-up.
PREDICTORS <- c("age", "female", "bmi", "hx_chf", "hx_dm", "nyha_pr", "lvef", "plvmassi", "creat_pr")

# Demo: forest size and seed. The error-by-trees plot below says whether NTREE
# was enough: a curve still falling at its right edge was not. SEED makes the
# forest reproducible and is part of its cache key. It is used twice, on
# purpose: cache_fit() seeds R's generator with it, and rfsrc() is handed it
# as `seed =`, negated as randomForestSRC documents. Without that
# argument rfsrc() draws a seed from R's generator, so the forest would depend
# on whatever ran before it.
NTREE <- 300
SEED  <- 2026

# The learning curve: is the cohort large enough? It refits the forest on
# subsamples of LEARNING_FRACTIONS of the patients, LEARNING_B times each, plus
# a bootstrap of the whole cohort, and tracks two things against the number of
# patients: the out-of-bag error, and whether the top LEARNING_TOP_K variables
# by importance agree from one refit to the next (the top one fewer than there are
# predictors, when that is smaller). The second is the bar for rfr-explain, and
# it needs far more patients than the first. The refits use a forest of
# their own, LEARNING_NTREE trees, because the curve needs agreement between
# forests rather than one precise forest, and NTREE trees each would multiply the
# cost by NTREE / LEARNING_NTREE. Three fractions and the whole-cohort
# bootstrap, 20 refits each, is 80 forests; it is cached and run by run_job().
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
NA_ACTION <- "na.impute"

# Set TRUE after changing a choice above. A cache whose inputs changed stops the
# render instead of returning the old forest; TRUE recomputes only the caches
# that are out of date, so it is safe to leave on while iterating.
REFIT <- FALSE

# Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher);
# options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package.
# SAVE_FIGURES <- FALSE saves none; FIGURES keeps only the figures whose names
# start with one of its entries, e.g. FIGURES <- c("rfr-fit-diagnostics"). The names are the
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
.outcomes <- intersect(RESPONSE, PREDICTORS)
if (length(.outcomes)) {
  stop("Do not include the outcome variable in PREDICTORS: ", .outcomes, ".", call. = FALSE)
}
.duplicated <- unique(PREDICTORS[duplicated(PREDICTORS)])
if (length(.duplicated)) {
  stop("PREDICTORS names a variable more than once: ", paste(.duplicated, collapse = ", "), ".", call. = FALSE)
}
# A forest must not be trained on an identifier. It would split on who a
# patient is, not on what is true of them, and the saved forest keeps its
# training columns, so the identifier would be written into rfr.rds.
.selection <- attr(job_data$record, "selection")
.identifiers <- PREDICTORS[tolower(PREDICTORS) %in% tolower(c(.selection$id, .selection$key))]
if (length(.identifiers)) {
  stop("Do not include the patient identifier or a KEY column in PREDICTORS: ",
       paste(.identifiers, collapse = ", "), ".", call. = FALSE)
}
# Nor may the identifier be the outcome: the forest keeps its outcome column
# too. A KEY column that is not the ID, a visit time say, may be one.
if (any(tolower(RESPONSE) == tolower(.selection$id))) {
  stop("The patient identifier (", .selection$id, ") cannot be an outcome of this job.", call. = FALSE)
}
.missing <- setdiff(c(RESPONSE, PREDICTORS), names(d))
if (length(.missing)) {
  stop("Not in the data this job read: ", paste(.missing, collapse = ", "), ".",
       hvtiRtemplates:::.column_case_hint(.missing, names(d)),
       call. = FALSE)
}
d <- d[, c(RESPONSE, PREDICTORS), drop = FALSE]

# A forest cannot learn from a patient with no outcome, and na.impute would
# impute one. So the outcome is required whatever NA_ACTION says.
.no_outcome <- is.na(d[[RESPONSE]])
if (any(.no_outcome)) {
  stop(sum(.no_outcome), " patient(s) have no ", RESPONSE, ". Resolve them in the ",
       "dataset build; the forest will not.", call. = FALSE)
}

# A factor or character outcome grows a CLASSIFICATION forest, one class per
# distinct value. Nothing warns.
if (!is.numeric(d[[RESPONSE]])) {
  stop(RESPONSE, " must be numeric for a regression forest; it is ",
       class(d[[RESPONSE]])[1L], ".", call. = FALSE)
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
.missing_values <- hvtiRtemplates:::.missing_cases(d, RESPONSE = RESPONSE, PREDICTORS = PREDICTORS, action = .na_handling)
knitr::kable(.missing_values)
```

| Variable | Setting | Missing |
|:---|:---|:---|
| creat_pr | PREDICTORS | 75 |
| Complete cases |  | 800 of 800 rows analyzed; 75 with a missing value imputed |

Table 2: Missing values in the model’s variables

## Forest

Code

``` r
# cache_fit() writes <dir>/<name>.rds and its default dir is the study's
# estimates folder, not this set's, so every call here names the set's.
CACHE_DIR <- dirname(set_path("estimates", "rfr.rds"))
model <- stats::reformulate(".", response = RESPONSE)
# The saved forest keeps this formula, and a formula keeps the environment it
# was made in. That is the global environment in a render, which a saved file
# only refers to; set it, so a job run anywhere else does not write every
# object beside the formula, `job_data` and its patient IDs included, into
# the forest.
environment(model) <- globalenv()
forest <- cache_fit(
  "rfr-forest",
  rfsrc(model, data = d, ntree = NTREE, na.action = NA_ACTION, importance = "none", block.size = 1, seed = -abs(SEED)),
  seed = SEED, dir = CACHE_DIR, refit = REFIT
)
forest
```

                             Sample size: 800
                        Was data imputed: yes
                         Number of trees: 300
               Forest terminal node size: 5
           Average no. of terminal nodes: 105.7333
    No. of variables tried at each split: 3
                  Total no. of variables: 9
           Resampling used to grow trees: swor
        Resample size used to grow trees: 506
                                Analysis: RF-R
                                  Family: regr
                          Splitting rule: mse *random*
           Number of random split points: 10
                         (OOB) R squared: 0.2767984
       (OOB) Requested performance error: 0.11762027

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
save_figure(.fig, "rfr-fit-diagnostics-error")
.fig
```

![](assets/2e0d908b8a8832473c5cec716effee74.png)

Figure 1: Out-of-bag error by number of trees. The black solid line is
the out-of-bag error after each additional tree.

Code

``` r
# Out-of-bag predicted values, each patient a point over a notched box plot.
pred <- gg_rfsrc(forest)
.fig <- plot(pred) + hvtiPlotR::theme_hv_manuscript(base_size = 12)
save_figure(.fig, "rfr-fit-diagnostics-predicted")
.fig
```

![](assets/99b27ede82245a582e9181bc813769b2.png)

Figure 2: Out-of-bag predicted values. Black circles, jittered sideways,
mark the individual predictions, and the unfilled notched box plot marks
their median and quartiles.

`gg_brier()` is not here: it supports survival forests only.

Code

``` r
# The R squared randomForestSRC prints with the forest, written out so the
# report shows where it comes from. Out of bag, so no holdout is needed.
# A patient no tree left out has no out-of-bag prediction, and the error
# leaves them out, so the table counts who it rests on.
.oob_mse <- utils::tail(stats::na.omit(forest$err.rate), 1)
.var_y <- stats::var(forest$yvar)
.oob_n <- sum(!is.na(forest$predicted.oob))
knitr::kable(data.frame(
  measure = c("Patients with an out-of-bag prediction", "Out-of-bag mean squared error", "Variance of the outcome",
              "Variance explained (R squared)"),
  value = c(paste(.oob_n, "of", length(forest$yvar)),
            format(signif(c(.oob_mse, .var_y, 1 - .oob_mse / .var_y), 3)))
))
```

| measure                                | value      |
|:---------------------------------------|:-----------|
| Patients with an out-of-bag prediction | 800 of 800 |
| Out-of-bag mean squared error          | 0.118      |
| Variance of the outcome                | 0.163      |
| Variance explained (R squared)         | 0.277      |

Table 3: Variance explained. How many patients have an out-of-bag
prediction, the out-of-bag mean squared error after the last tree, the
variance of the outcome, and the share of that variance the forest
explains, one minus their ratio.

The four rows, in order:

- **Patients with an out-of-bag prediction.** A patient gets one only
  from a tree grown without them. Each tree leaves out about a third of
  the patients, so after *b* trees a patient has none with a chance of
  roughly 0.63 to the power *b*: most of the cohort after one tree,
  about 1 in 100 after ten. The error below is computed on these
  patients alone. When this row is short of the whole cohort, the forest
  has too few trees; raise `NTREE`.
- **Out-of-bag mean squared error.** Each patient is predicted only by
  the trees grown without them, the out-of-bag trees, and the error is
  the mean of the squared differences between those predictions and the
  observed outcomes. It is in the outcome’s units squared. It is the
  last point of the error curve above, which is not an average of each
  tree’s error: the point at tree *b* is the error of the forest made of
  the first *b* trees. In the first few trees many patients have no
  out-of-bag prediction yet, so the curve’s left end is high and noisy.
  The table reads the last tree, and it is trustworthy once that curve
  has levelled off and the first row counts the whole cohort; if either
  falls short, raise `NTREE`.
- **Variance of the outcome.** The sample variance of the observed
  outcome about its mean, in the same squared units, and the baseline
  the forest must beat. It divides by the number of patients less one,
  as randomForestSRC’s R squared does, so it is a shade larger than the
  mean squared error of the simplest prediction there is, the mean
  outcome for every patient, which divides by the number of patients.
- **Variance explained (R squared).** One minus the second row over the
  third: the share of the outcome’s variance the forest’s predictions
  account for. It reads like the R squared of a linear model, 1 perfect
  and near 0 no better than the mean, but it is out of bag, so it is not
  inflated by fitting the same patients it scores. Because of the
  divisor above, predicting the mean for every patient scores 1 over the
  number of patients rather than exactly 0, so a score that small is no
  better than the mean. It can fall below 0, and when it does the forest
  predicts worse than the mean outcome.

### Is the cohort large enough?

Code

``` r
# One randomForestSRC::subsample() result per fraction and the whole-cohort
# bootstrap last. A regression subsample takes that fraction of the patients, rounded
# down, so the count of patients in each subsample refit is exact. The
# bootstrap draws as many patients as the cohort, with replacement, so some appear
# more than once and others not at all.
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
```

    The learning curve fills the gaps in 75 rows once, with the main forest's imputed values. Those were estimated from the whole cohort, so every fraction may be optimistic.

Code

``` r
.learning_boot <- !(NA_ACTION == "na.impute" && anyNA(.d_learn))
if (!.learning_boot) {
  message("The whole-cohort bootstrap is left out: the forest imputes missing values, and randomForestSRC cannot ",
          "double-bootstrap such a forest. The curve stops at the largest fraction.")
}
# Quoted once, so the check below and cache_fit() read the same call.
.learning_code <- quote({
  .lf <- rfsrc(model, data = .d_learn, ntree = LEARNING_NTREE, na.action = NA_ACTION, importance = "permute", seed = -abs(SEED))
  learning_subsample(.lf, fractions = LEARNING_FRACTIONS, replicates = LEARNING_B, bootstrap = .learning_boot)
})
# Refused outside run_job() only when the refits will actually run: a current cache loads, even under REFIT.
if (hvtiRutilities::cache_would_fit("rfr-learning", .learning_code, seed = SEED, dir = CACHE_DIR, refit = REFIT)) {
  hvtiRtemplates::guard_long_fit("rfr-learning", dir = CACHE_DIR,
                                 why = sprintf("the learning curve grows %d forests of %d trees",
                                               (length(LEARNING_FRACTIONS) + .learning_boot) * LEARNING_B, LEARNING_NTREE),
                                 refit = REFIT)
}
learning_fits <- cache_fit("rfr-learning", .learning_code, seed = SEED, dir = CACHE_DIR, refit = REFIT)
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
                                              "as a square)") else ""
.learning_caps <- list(
  tbl = paste(paste0("Learning curve. Error is the mean out-of-bag mean squared error of the refits at each ",
                     "fraction; agreement is between the refits' top variables by importance."),
              if (.learning_boot) paste0("Fraction 1 is a bootstrap of the whole cohort, which draws as many",
                                         " patients as the cohort with replacement."),
              .learning_note),
  stability = paste(sprintf(paste0("Agreement of the top variables by importance between refits, by the ",
                                   "number of patients in each refit%s. A line that is still rising at the ",
                                   "rightmost point means the importance ranking would change with more ",
                                   "patients. Open markers have fewer than 50 patients; triangles are ",
                                   "fractions above one half, where agreement is optimistic."), .learning_right),
                    paste0("Jaccard runs from 0, no top variable shared, to 1, the same set; Kendall tau ",
                           "from -1, the order reversed, through 0, no relation, to 1, the same order. The dashed line marks 0."),
                    .learning_note),
  error = paste(sprintf(paste0("Out-of-bag mean squared error by the number of patients in each refit%s. ",
                               "Gray points are single refits and the black line their mean, each mean drawn",
                               " in its fraction's marker. Boxes span the 15th to 85th percentile of the ",
                               "refits, with a line at the median. Open markers have fewer than 50 patients, too few",
                               " for their error to be trusted."), .learning_right),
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
.lt_caution <- ifelse(.lt$low_events, "few patients", ifelse(.lt$optimistic, "optimistic", ""))
# Filled gaps make every fraction optimistic, so every row says so; the caption says why.
if (.learning_filled) .lt_caution <- ifelse(nzchar(.lt_caution), paste0(.lt_caution, ", imputed"), "imputed")
knitr::kable(
  data.frame(Fraction = .lt$fraction, Patients = .lt$n, Refits = .lt$B,
             Error = sprintf("%.3f (SD %.3f)", .lt$error_mean, .lt$error_sd),
             Jaccard = sprintf("%.2f", .lt$jaccard), `Kendall tau` = sprintf("%.2f", .lt$kendall),
             Caution = .lt_caution,
             check.names = FALSE),
  align = "rrrrrrl"
)
```

| Fraction | Patients | Refits |            Error | Jaccard | Kendall tau | Caution |
|---------:|---------:|-------:|-----------------:|--------:|------------:|:--------|
|    0.125 |      100 |     20 | 0.131 (SD 0.022) |    0.53 |        0.20 | imputed |
|    0.250 |      200 |     20 | 0.130 (SD 0.011) |    0.61 |        0.41 | imputed |
|    0.500 |      400 |     20 | 0.122 (SD 0.006) |    0.73 |        0.60 | imputed |
|    1.000 |      800 |     20 | 0.126 (SD 0.006) |    0.73 |        0.66 | imputed |

Table 4: Learning curve. Error is the mean out-of-bag mean squared error
of the refits at each fraction; agreement is between the refits’ top
variables by importance. Fraction 1 is a bootstrap of the whole cohort,
which draws as many patients as the cohort with replacement. Missing
values were filled in once with the forest’s imputed values, which were
estimated from the whole cohort, outcomes included. Every refit has
therefore seen part of the patients it leaves out, so its error and
agreement may be optimistic at every fraction, not only above one half.

Code

``` r
# The dashed line marks 0, Kendall tau's no relation between two orders, and the floor of Jaccard.
.fig <- plot(learning) +
  ggplot2::geom_hline(yintercept = 0, linetype = "dashed") +
  # Two legends, the measures and the markers: side by side they run past a 6.5 inch figure, so they stack.
  hvtiPlotR::theme_hv_manuscript(base_size = 12, legend.position = "top", legend.box = "vertical")
save_figure(.fig, "rfr-fit-learning-stability")
.fig
```

![](assets/30a6c418c59323feaa7856f752ba8930.png)

Figure 3: Agreement of the top variables by importance between refits,
by the number of patients in each refit (for the rightmost point, the
whole-cohort bootstrap, drawn as a square). A line that is still rising
at the rightmost point means the importance ranking would change with
more patients. Open markers have fewer than 50 patients; triangles are
fractions above one half, where agreement is optimistic. Jaccard runs
from 0, no top variable shared, to 1, the same set; Kendall tau from -1,
the order reversed, through 0, no relation, to 1, the same order. The
dashed line marks 0. Missing values were filled in once with the
forest’s imputed values, which were estimated from the whole cohort,
outcomes included. Every refit has therefore seen part of the patients
it leaves out, so its error and agreement may be optimistic at every
fraction, not only above one half.

Code

``` r
# A box per fraction, from the 15th to the 85th percentile of its refits, with a line at the median.
.fig <- plot(learning, panel = "error") +
  hvtiRtemplates:::.learning_error_box(learning) +
  hvtiPlotR::theme_hv_manuscript(base_size = 12, legend.position = "top")
save_figure(.fig, "rfr-fit-learning-error")
.fig
```

![](assets/938903ef3055c72af6611009b5395f35.png)

Figure 4: Out-of-bag mean squared error by the number of patients in
each refit (for the rightmost point, the whole-cohort bootstrap, drawn
as a square). Gray points are single refits and the black line their
mean, each mean drawn in its fraction’s marker. Boxes span the 15th to
85th percentile of the refits, with a line at the median. Open markers
have fewer than 50 patients, too few for their error to be trusted.
Missing values were filled in once with the forest’s imputed values,
which were estimated from the whole cohort, outcomes included. Every
refit has therefore seen part of the patients it leaves out, so its
error and agreement may be optimistic at every fraction, not only above
one half.

**Reading the curve.** The error usually levels off long before the
importance ranking does. A cohort whose error has flattened can still
give a ranking that a second cohort of the same size would not
reproduce. Read the agreement at the whole cohort, and whether the line
is still rising there. How many patients a stable ranking needs depends
on the signal: the weaker the predictors, the more patients it takes to
reach an agreement of 0.8. That 0.8 is a reference point, not a
threshold this job enforces. Agreement at a fraction above one half is
optimistic, because refits that large share most of their patients, and
the whole-cohort point is a bootstrap for that reason. Missing values
were filled in once with the forest’s imputed values, which were
estimated from the whole cohort, outcomes included. Every refit has
therefore seen part of the patients it leaves out, so its error and
agreement may be optimistic at every fraction, not only above one half.
The agreement is between the top variables, so it needs predictors left
out: with 5 or fewer predictors the job compares the top one fewer than
there are.

WarningRecommendation

**Cohort size: not yet.** At the rightmost point, 800 patients, the
top-5 Jaccard is 0.73 and Kendall tau 0.66, against 0.80
(LEARNING_AGREEMENT), and agreement was still rising, by 0.05 since the
previous point. The top variables change from refit to refit at this
cohort size. The forest may still predict (see the error curve), but its
importance ranking and the partial plots drawn from it are not yet
reproducible.

**Predictors: few.** 9 predictors, under 10 (MIN_PREDICTORS). With this
few, a linear model on the same predictors is likely as informative and
simpler to report; fit one alongside before relying on the forest.

Both thresholds are study choices, set under `EDIT:`, not rules. Missing
values were filled in once with the forest’s imputed values, which were
estimated from the whole cohort, outcomes included. Every refit has
therefore seen part of the patients it leaves out, so its error and
agreement may be optimistic at every fraction, not only above one half.

Code

``` r
# The product of this job, and what rfr-explain reads. It is separate from the
# cache on purpose: cache_fit() stores a keyed record rather than the bare
# forest, so the cache is this job's internals and this file is its interface.
# The price is the forest on disk twice.
forest <- hvtiRtemplates:::.attach_handoff_lineage(
  forest,
  data = .provenance_data,
  analysis = list(outcome = list(variable = RESPONSE, kind = "continuous")),
  cohort = list(n = as.integer(length(forest$yvar))),
  # rfr-explain takes the rows, ID and KEY of this fit from this record.
  selection = attr(job_data$record, "selection")
)
saveRDS(forest, set_path("estimates", "rfr.rds"))
```

## About this run

| Group | Item | Value |
|:---|:---|:---|
| Run | Started | 2026-12-11 03:27:57 EST |
|  | Ended | 2026-12-11 03:28:07 EST |
|  | Duration | 10 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Job | File | rfr.fit.los.rf.qmd |
|  | Template | rfr.fit |
|  | Subject | los |
|  | Type | rf |
|  | hvtiRtemplates | 1.7.4 |
| Dataset `built` | Version file | built_20261211.parquet |
|  | Version date | 2026-12-11 |
|  | Source file | built.rds |
|  | Rows kept | 800 rows on 800 patients |
|  | WHERE | none |
|  | sha256 | d99147a5c095 |
|  | Manifest | current |
| Reproducibility | Seed | 2026 |
|  | renv | not active |
|  | Packages | randomForestSRC 3.10.0, ggRandomForests 4.0.1, hvtiRutilities 1.5.32 |
