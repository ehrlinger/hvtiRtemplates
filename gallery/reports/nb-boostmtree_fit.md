# Boosted multivariate trees: boostmtree fit

# Boosted multivariate trees: boostmtree fit

Published

2026-12-19 11:01

Gallery job on the synthetic echo series: LV ejection fraction over
follow-up (iv_echo), six baseline predictors, with five shadow copies of
each.

An `nb-boostmtree_fit` job fits boosted multivariate trees to a response
measured repeatedly over follow-up, one row per visit, and reports how
well it fits: the cross-validated error path, the fitted rho, phi and
lambda, and observed against fitted values over time, and, when
SENSITIVITY is on, how much the fit moves with the learning rate and the
size of the trees. It saves the fit for the `nb-boostmtree_explain` job
in the same set, which reports importance, partial effects and patients’
trajectories and never fits.

**More.** The package site’s article on boosted multivariate trees steps
through residuals, small steps and the stopping point with a worked
example, and says what to look for in each section of this report:
<https://ehrlinger.github.io/hvtiRtemplates/articles/method-nb.html>

Code

``` r
SUBJECT <- "lvef"
TYPE    <- "boost"
.in <- knitr::current_input(dir = TRUE)
# boostmtree must be the CCF fork, 2.0.13 or later. Every study fits with
# cv.flag = TRUE, and in boostmtree 2.0.0 (the CRAN release) that flag leaves the
# in-sample fit frozen, so the stored coefficients diverge with M and every
# non-cross-validated result is wrong (kogalur/boostmtree#2, fixed by #3). 2.0.13
# is the floor because it is the release whose seed reproduces a fit: before it,
# the same SEED could grow a different fit. A seed reproduces a fit only within one
# randomForestSRC version, which is why the saved fit records that version too.
# 2.0.8 added the progress = argument and the lower worker memory this job relies on.
if (!requireNamespace("boostmtree", quietly = TRUE) || utils::packageVersion("boostmtree") < "2.0.13") {
  stop("This job needs boostmtree >= 2.0.13 from the CCF fork. Install it with\n",
       "  remotes::install_github(\"ehrlinger/boostmtree_src\", subdir = \"boostmtree\", ref = \"v2.0.15-ccf\")\n",
       "then re-render.", call. = FALSE)
}
# ggBoostedTrees 0.10.3 fixes boost_shadow(), which in 0.10.2 refused every labeled
# covariate as varying within subject: it compared columns with identical(), and
# subsetting drops the label. Data read from SAS carries labels, so under 0.10.2 this
# job stops at the fit. The explain job holds the same floor so the pair installs together.
if (!requireNamespace("ggBoostedTrees", quietly = TRUE) || utils::packageVersion("ggBoostedTrees") < "0.10.3") {
  stop("This job needs ggBoostedTrees >= 0.10.3. Install it with\n",
       "  remotes::install_github(\"ehrlinger/ggBoostedTrees@v0.10.3\")\nthen re-render.", call. = FALSE)
}
suppressPackageStartupMessages({
  library(boostmtree)
  library(ggBoostedTrees)
  library(hvtiRutilities)
})
# Without the guard in .job_setup(), an unedited job renders green over a
# meaningless analysis. Here that is a boosted fit on the template's placeholder
# response, predictors and iteration count, whose error path and fitted-value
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

# The fits are cached and the bundle saved through set_path(), by set, so a later render
# or the explain job finds this set's results and no other's.
# The draft banners, if any, and the box under the title, after all the code above.
.job$notice
```

**final** · data `echo` `echo_20261219.parquet`, dated 2026-12-19 ·
rendered by gallery on gallery · hvtiRtemplates 1.7.8

## Study choices

Edit these values for this study before rendering.

Code

``` r
# Demo: the dataset this job reads, by the name _study.yml registers it under.
# "built" is the study's built dataset, whatever its file is called. A file name
# with its extension, such as "match_set.rds", reads an unregistered file from
# the study's datasets folder, and marks the report a draft.
DATASET <- "echo"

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

# Demo: the visit time, in years. The data hold one row per visit, built
# upstream, so the time is part of what makes a row unique. With JOIN below,
# the visit time may be a column of the joined dataset alone: KEY is then
# checked on the joined rows.
TIME <- "iv_echo"

# Demo: what makes a row unique. The ID alone does not: a patient has a row per
# visit. A duplicated visit then stops the read rather than double-counting.
KEY <- c(ID, TIME)

# Optional, and needs no edit: NULL reads the cohort alone. To join one
# registered ancillary dataset (echoes, labs), name it in JOIN. The cohort
# above decides the patients, one row each; the joined records of other
# patients are dropped and counted in the data table.
#   JOIN_VARS: the cohort columns each joined row carries; NULL carries all,
#     and a column both datasets have stops, so list only those the job needs.
#   REDUCE: NULL keeps a row per joined record, keyed on that dataset's key;
#     a cohort patient with no record is left out, and counted in the text;
#     list(rule = "first", by = "echo_date") keeps one row per patient ("last",
#     or "nearest" with to = a cohort date column). WHERE on a joined column
#     filters the records first, so "last" with WHERE echo_type == "TTE"
#     keeps each patient's last TTE. A tie stops: picking one record
#     silently would be a hidden choice; by = c("echo_date", "echo_seq")
#     breaks it. A job that counts or models
#     patients, one row each, needs REDUCE: NULL would count every record.
#   JOIN_KEY: overrides the joined dataset's registered key.
JOIN <- NULL
JOIN_VARS <- NULL
REDUCE <- NULL
JOIN_KEY <- NULL

# How missing predictors are filled. With IMPUTATION NULL, the default, this job
# fills them once, before the fit, with
# randomForestSRC::impute() on one row per patient (the row boostmtree uses),
# seeded by SEED, and reports how many it filled. Left to the fit instead, each
# tree would impute them at random and every prediction, partial effect and
# importance run would impute again, so a patient's fitted trajectory would
# change between calls. The imputation uses the predictors only, not the
# response, which pulls their associations with it toward zero.
# EDIT, opt in to multiple imputation: render 00_datasets/mi.qmd (METHOD "rf"
# or "mice"; it lets the outcome inform the draws), then set DATASET <-
# "imputed_mi" with the visits in JOIN, IMPUTATION <- ".imp", and the completed
# dataset to fit in IMPUTATION_USE. One completed dataset is fitted; fits are
# not pooled across imputations. Any predictor mi.qmd left missing is filled
# as above.
IMPUTATION <- NULL
IMPUTATION_USE <- 1

# Demo: the response measured at each visit, and its kind: "continuous",
# "binary", "ordinal" or "nominal".
# A skewed continuous response (a gradient, a lab value) is a choice to make
# here, not later. "continuous" is squared-error boosting, so a fit on the raw
# scale is sensitive to its outliers. A fit on log(y) is less so, but it
# estimates the conditional mean of log(y): exponentiated, its fitted values and
# effects are geometric means on the raw scale, not arithmetic means. They are
# medians only if, given the predictors and time, the log-scale error is
# symmetric (its mean equals its median), as under a lognormal model; do not
# call them medians without saying so. Boosting has no forest weights to average
# raw y with, so getting back to arithmetic means needs a
# retransformation (Duan's smearing), whose factor usually has to change with
# time, because residual variance changes along the trajectory. This template
# does not retransform. Either fit the raw scale and accept the outlier
# sensitivity, or fit log(y) (build the column upstream) and report the
# effects as on the log scale. The method is Pande A, Li L, Rajeswaran J,
# Ehrlinger J, Kogalur UB, Blackstone EH, Ishwaran H. Boosted multivariate trees
# for longitudinal data. Machine Learning 2017;106:277-305,
# doi:10.1007/s10994-016-5597-1.
RESPONSE <- "lvef"
FAMILY   <- "continuous"

# Demo: the predictors, or NULL for every other column, which is what the
# studies this template came from all did. NULL leaves out the ID, every KEY
# column, the time, the response, and any ccfid, MRN or eMRN column; it takes
# everything else, dates included. Name the predictors when the built dataset
# carries dates or derived outcomes that should not drive the fit.
PREDICTORS <- NULL

# Demo: numeric predictors that are codes rather than quantities, to fit as
# categories, or NULL. A text column is always a category. A number is split as
# an ordered value, so a disease subtype coded 1, 2, 3 or a race code would be
# read as though 3 were more than 2; list such columns here. Leave a count or a
# score whose order means something (a symptom score, a grade) as a number.
# hvtiRutilities::r_data_types() is not run here, because it turns every numeric
# column with few distinct values into a category, scores included. A different
# FACTORS is a different fit, so it is part of the cache key.
FACTORS <- NULL

# Demo: the most boosting iterations, M, and the learning rate, NU. NU is the
# main lever: fix it, and let cross-validation choose how many of the M iterations to
# use (Best M, reported below). 0.05 is the reference; 0.01 suits small or
# noisy data, and needs about five times the M. M is a ceiling: the fit stops
# using iterations at Best M, but every one up to M is paid for. boostmtree's own
# default of 200 is too low for clinical longitudinal data. The report says when
# the error was still falling at M by enough to matter.
M  <- 200
NU <- 0.05

# Demo: terminal nodes per tree, and B-spline knots for the time effect. Both
# are boostmtree's defaults, written out so the report records them.
# K = 5 keeps the trees small, as in any boosting, allowing interactions up to
# about order 4. Vary it only as the sensitivity check below, not as a tuning
# dimension. The P-spline penalty (cubic, d = 3, third-order, pen.ord = 3, its
# lambda estimated at each iteration) does most of the smoothing, so N_KNOTS
# matters little once there are enough. The limit is the time grid: keep it well
# below the number of distinct visit times, 5 to 7 for sparse or scheduled
# visits. The fit stops if it is not below them.
K       <- 5
N_KNOTS <- 10

# Demo: TRUE refits over a grid of NU (0.01, 0.05) and K (3, 5, 8), each fit
# cross-validated with M scaled so M * NU is held fixed, and reports Best M and
# the cross-validated error for each. If they barely move, the defaults above
# are not what the result depends on; if they move, the report should say so.
# Off by default: it is five more fits, three of them five times as long.
SENSITIVITY <- FALSE

# Demo: predictors tried at each split of each tree, or NULL for every one of
# them, boostmtree's default. Fewer than all makes the trees less alike, as in a
# random forest, at the cost of a noisier single tree; set it to reproduce a
# study that fitted with a smaller mtry. NULL is the reference fit; about a
# third of the predictors adds stochastic-boosting decorrelation, which matters
# more when there are many predictors or they are highly correlated. A different
# MTRY is a different fit, so it is part of the cache key.
MTRY <- NULL

# Demo: cores for the cross-validated fit, whose cost grows with the square of
# the number of patients; about 80% of it runs in parallel, so speed levels off
# near 4 to 5 times however many cores you give it. Each core is a forked copy of
# R holding its own working data, and memory, not speed, is what limits CORES on
# a large study. The fit refuses to start, in the first minutes, when this session's
# memory cannot hold it at this CORES, and says which Workbench profile to start;
# the measurements behind that estimate are in R/fit-memory.R and ?guard_memory.
# Run times and peak memory at M = 500, NU = 0.05, K_SHADOW = 5, continuous (boostmtree 2.0.13, randomForestSRC
# 3.10.0, simulated data; the GiB are the fit and its workers together, and memory grows over the boosting steps,
# so a fit dies late rather than early). Measured, 2026-11-23, with 4 and with 24 real predictors: 0.5 to 0.8 h
# and 4 to 5 GiB at 1,000 patients on 4 cores, 1.1 to 1.6 h and 17 to 18 GiB at 2,000 on 8. Estimated from runs at
# M = 10 (2026-11-20): about 0.5 h at 1,000 on 8 and 7 h at 4,000 on 4.
# CORES should never exceed the session's CPUs; Windows cannot fork.
# Not part of the cache key: the fit is identical on any number of cores.
CORES <- if (.Platform$OS.type == "windows") 1 else 4

# Demo: seeds the fit (and each refit, under SEED + i), so the report reproduces. Part of the cache key.
SEED <- 2026

# Demo: shadow copies of every predictor, fitted beside the real ones. Each copy
# shuffles the predictors' values between patients, so it keeps their
# distribution and carries no signal; the explain job reads the largest shadow
# importance in each run as that run's noise band, and pools runs only when there
# are shadows. 0 turns them off: then no band can be drawn and the explain job
# runs importance once and cannot pool runs. Shadows need every predictor to be
# constant within a patient (a baseline value); the fit stops and names any that
# vary. Cost, measured 2026-11-20 on a laptop at 100 patients, M = 400, NU = 0.25:
# 5 shadows took the fit from 34.5 s to 40.5 s (about 17% more) and one importance
# run from 1.9 s to 6.8 s (about 3.6 times). A fit with shadows is a different
# model, so K_SHADOW is part of the cache key.
K_SHADOW <- 5

# Demo: extra fits, each grown like the main fit under seed SEED + i and cached
# on its own. Each costs one full fit. Refitting is how the job catches an
# importance verdict that moves between seeds: in a 50-seed simulation
# some predictors cleared the noise band in 14 to 46% of runs, and a refit moved
# it as much as a rerun of importance did. 0 fits once.
N_REFITS <- 0

# Set TRUE after changing a choice above. A cache whose inputs changed stops the
# render instead of returning the old fit; TRUE recomputes it.
REFIT <- FALSE

# Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher);
# options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package.
# SAVE_FIGURES <- FALSE saves none; FIGURES keeps only the figures whose names
# start with one of its entries, e.g. FIGURES <- c("nb-boostmtree_fit-error"). The names are the
# file names, listed for each template in the templates README.
SAVE_FIGURES <- TRUE
FIGURES <- NULL
```

## Cohort

The data read, any analysis set’s exclusions, and, with `IMPUTATION`
left `NULL`, the predictors’ missing values this job filled before the
fit. Check that the visits and patients are the ones you meant, and how
many values were filled: boosting fits every row it is given, so a
filled value is fitted as though it had been measured.

Code

``` r
hvtiRutilities::verify_manifest(file.path(.root, "manifest.yaml"))
.cfg <- study_config(start = .root, require_data = hvtiRtemplates:::.needs_study_dataset(DATASET, ANALYSIS_SET))
# Stacked imputations repeat each visit once per imputation, so a row is unique on KEY and the imputation.
if (!is.null(IMPUTATION)) KEY <- unique(c(KEY, IMPUTATION))
job_data <- hvtiRtemplates::read_job_data(.cfg, dataset = DATASET, analysis_set = ANALYSIS_SET,
                                          where = WHERE, id_col = ID, key_cols = KEY, join = JOIN, join_cols = JOIN_VARS,
                                          reduce = REDUCE, join_key_cols = JOIN_KEY, imputation_col = IMPUTATION)
d <- job_data$data
if (!is.null(IMPUTATION)) {
  IMPUTATION <- attr(job_data$record, "selection")$imputation
  .m <- length(unique(d[[IMPUTATION]]))
  if (!IMPUTATION_USE %in% d[[IMPUTATION]]) {
    stop("IMPUTATION_USE = ", IMPUTATION_USE, " is not an imputation in ", IMPUTATION, ".", call. = FALSE)
  }
  d <- d[d[[IMPUTATION]] == IMPUTATION_USE, setdiff(names(d), IMPUTATION), drop = FALSE]
  cat("This job fits imputation ", IMPUTATION_USE, " of ", .m, ". The fits are not pooled across imputations.\n",
      sep = "")
}
.provenance_data <- c(if (exists(".provenance_data")) .provenance_data else list(), list(job_data$provenance),
                      if (!is.null(job_data$provenance_join)) list(job_data$provenance_join))
knitr::kable(job_data$record, col.names = c("Data", ""))
.selection <- attr(job_data$record, "selection")
.id <- .selection$id
# The data's own spelling of TIME and RESPONSE, matched ignoring case as the
# ID and KEY are, so "IV_ECHO" finds iv_echo. Later chunks use these names.
.resolve <- function(x) {
  hit <- match(tolower(x), tolower(names(d)))
  ifelse(is.na(hit), x, names(d)[hit])
}
.time <- .resolve(TIME)
.response <- .resolve(RESPONSE)
# The fit groups visits by patient, so the ID, the rest of KEY and the visit
# time are its structure, not its predictors; a predictor named for any of them
# would let the model learn who a patient is or when they were seen. A known
# identifier column is never a predictor either, whatever ID names: boostmtree
# keeps its predictors, so one would reach the cache and the saved fit.
.not_predictors <- unique(c(.id, .selection$key, .time, "ccfid", hvtiRtemplates:::.job_identifier_names))
if (is.null(PREDICTORS)) {
  .identifiers <- names(d)[tolower(names(d)) %in% c("ccfid", hvtiRtemplates:::.job_identifier_names) & names(d) != .id]
  .predictors <- names(d)[!tolower(names(d)) %in% tolower(c(.not_predictors, .response))]
  if (length(.identifiers)) {
    cat("Identifier columns left out of the predictors: ", paste(.identifiers, collapse = ", "), "\n", sep = "")
  }
} else {
  .predictors <- PREDICTORS
}
.duplicated <- unique(.predictors[duplicated(.predictors)])
if (length(.duplicated)) {
  stop("PREDICTORS names a variable more than once: ", paste(.duplicated, collapse = ", "), ".", call. = FALSE)
}
.structural <- .predictors[tolower(.predictors) %in% tolower(.not_predictors)]
if (length(.structural)) {
  stop("PREDICTORS names an identifier, a KEY column or the visit time: ", paste(.structural, collapse = ", "),
       ".", call. = FALSE)
}
# The response predicting itself would fit perfectly and mean nothing.
if (tolower(.response) %in% tolower(.predictors)) {
  stop("PREDICTORS names the response (", .response, ").", call. = FALSE)
}
# Nor may an identifier be the response or the visit time: boostmtree keeps
# both, so one would reach the cache and the saved fit. That covers the ID this
# job uses and any other identifier column the data carry, such as a ccfid
# beside an ID of randid.
.identifier_cols <- c(.id, "ccfid", hvtiRtemplates:::.job_identifier_names)
if (tolower(.response) %in% tolower(.identifier_cols)) {
  stop("A patient identifier (", .response, ") cannot be the response.", call. = FALSE)
}
if (tolower(.time) %in% tolower(.identifier_cols)) {
  stop("A patient identifier (", .time, ") cannot be the visit time.", call. = FALSE)
}
.missing <- setdiff(c(.time, .response, .predictors), names(d))
if (length(.missing)) {
  stop("Not in the data this job read: ", paste(.missing, collapse = ", "), ".",
       hvtiRtemplates:::.column_case_hint(.missing, names(d)),
       call. = FALSE)
}
d <- d[, c(.id, .time, .response, .predictors), drop = FALSE]
# boostmtree imputes a missing predictor but cannot learn from a visit with no
# response, so those visits are dropped here, and counted.
.no_response <- is.na(d[[.response]])
if (any(.no_response)) {
  cat(sum(.no_response), " visit(s) have no ", .response, " and are left out.\n", sep = "")
  d <- d[!.no_response, , drop = FALSE]
}
.chr <- .predictors[vapply(d[.predictors], is.character, logical(1L))]
if (length(.chr)) {
  d[.chr] <- lapply(d[.chr], factor)
  cat("Text predictors converted to factors: ", paste(.chr, collapse = ", "), "\n", sep = "")
}
if (length(FACTORS)) {
  .not_predictor <- setdiff(FACTORS, .predictors)
  if (length(.not_predictor)) {
    stop("FACTORS names a column that is not a predictor: ", paste(.not_predictor, collapse = ", "), ".",
         call. = FALSE)
  }
  .not_number <- FACTORS[!vapply(d[FACTORS], function(col) is.numeric(col) || is.factor(col), logical(1L))]
  if (length(.not_number)) {
    stop("FACTORS is for numeric codes; not a number: ", paste(.not_number, collapse = ", "), ".", call. = FALSE)
  }
  .codes <- setdiff(FACTORS, names(d)[vapply(d, is.factor, logical(1L))])
  d[.codes] <- lapply(d[.codes], factor)
  cat("Predictors fitted as categories (FACTORS): ", paste(FACTORS, collapse = ", "), "\n", sep = "")
}
# Missing predictors are filled once here (see IMPUTATION above). boostmtree
# reads each patient's first visit, so that row is imputed, one per patient,
# and each patient's imputed values fill only that patient's missing cells. A
# column missing for every patient is left alone: boostmtree drops it. A
# patient missing every other predictor has nothing to impute from, and
# boostmtree drops such a patient too, so they are left out here, and counted.
# randomForestSRC::impute() leaves a date column unfilled, so dates are
# imputed as numbers and turned back into dates. It also drops a row with no
# value at all, so imputed values are looked up by patient, never by position.
.used <- .predictors[vapply(.predictors, function(v) !all(is.na(d[[v]][!duplicated(d[[.id]])])), logical(1L))]
.first <- !duplicated(d[[.id]])
.no_predictor <- d[[.id]][.first][rowSums(!is.na(d[.first, .used, drop = FALSE])) == 0L]
# With no usable predictor at all, boostmtree's own error says so; nothing is dropped here.
if (length(.used) && length(.no_predictor)) {
  cat(length(.no_predictor), " patient(s) have no value for any predictor and are left out.\n", sep = "")
  d <- d[!d[[.id]] %in% .no_predictor, , drop = FALSE]
  .first <- !duplicated(d[[.id]])
}
.fill <- .used[vapply(.used, function(v) anyNA(d[[v]][.first]), logical(1L))]
.imputed_counts <- NULL
if (length(.fill)) {
  .x <- d[.first, .used, drop = FALSE]
  rownames(.x) <- as.character(d[[.id]][.first])
  .dates <- names(.x)[vapply(.x, function(col) inherits(col, c("Date", "POSIXt")), logical(1L))]
  .classes <- lapply(.x[.dates], function(col) col[0])
  .x[.dates] <- lapply(.x[.dates], as.numeric)
  .x <- withr::with_seed(SEED, randomForestSRC::impute(data = .x, verbose = FALSE))
  for (v in .dates) .x[[v]] <- `attributes<-`(.x[[v]], attributes(.classes[[v]]))
  .row <- match(as.character(d[[.id]]), rownames(.x))
  if (anyNA(.row) || anyNA(.x[.fill])) {
    stop("randomForestSRC::impute() did not return a complete row for every patient (",
         sum(is.na(match(as.character(d[[.id]][.first]), rownames(.x)))), " missing; values left missing in: ",
         paste(.fill[vapply(.x[.fill], anyNA, logical(1L))], collapse = ", "), ").", call. = FALSE)
  }
  .imputed_counts <- data.frame(predictor = .fill,
                                patients = vapply(.fill, function(v) sum(is.na(d[[v]][.first])), integer(1L)),
                                row.names = NULL)
  .n_imputed <- sum(!stats::complete.cases(d[.first, .fill, drop = FALSE]))
  for (v in .fill) {
    .na <- is.na(d[[v]])
    d[[v]][.na] <- .x[[v]][.row[.na]]
  }
  cat("Missing predictor values filled once by randomForestSRC::impute() (seed ", SEED, "), for ",
      .n_imputed, " of ", sum(.first), " patients: ",
      paste0(.imputed_counts$predictor, " ", .imputed_counts$patients, collapse = ", "), ".\n", sep = "")
}
```

| Data                |                                        |
|:--------------------|:---------------------------------------|
| Source              | dataset `echo` (echo_20261219.parquet) |
| Rows read           | 1,180                                  |
| ID                  | `patient_id`                           |
| Identifiers dropped | none                                   |
| Rows kept           | 1,180 rows on 300 patients             |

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

## Fit

Code only: the call to `boostmtree()` and the guards that stop a fit
that cannot finish, on spline knots, memory and run time. Before the
real fit, render once as a smoke test, with `M` at 100 or fewer and no
refits, to check the data and predictors in minutes rather than hours.

Code

``` r
# The fit groups visits by patient through `id`. It is given the study-keyed
# digest of each patient's ID, not the ID: a boostmtree fit stores the ID in
# several places, its base learners included, and every one of them is saved
# with it. A digest still groups the visits; it cannot be read back.
CACHE_DIR <- dirname(set_path("estimates", "nb-boostmtree_fit.rds"))
# A spline with as many knots as there are visit times has nothing left for the
# penalty to smooth: stopped here, before hours of fitting, not after.
.n_times <- length(unique(d[[.time]]))
if (N_KNOTS >= .n_times) {
  stop("N_KNOTS (", N_KNOTS, ") must be below the number of distinct visit times (", .n_times, "), ",
       "and well below it for sparse visits.", call. = FALSE)
}
.patient <- hvtiRtemplates:::.id_digest(d[[.id]], hvtiRtemplates:::.study_id_key(.root))
# A shadow shuffles values between patients, so each predictor needs one value per
# patient. boost_shadow() refuses one that varies; asked here, it stops in seconds,
# before the guards below and before any fit, and says what to do.
if (K_SHADOW > 0) {
  .varying <- .predictors[vapply(.predictors, function(v) {
    any(tapply(d[[v]], .patient, function(x) length(unique(x)) > 1L))
  }, logical(1L))]
  if (length(.varying)) {
    stop("Shadows need every predictor constant within a patient, and these vary between visits: ",
         paste(.varying, collapse = ", "), ". Leave them out of PREDICTORS, or set K_SHADOW <- 0 ",
         "(no noise band; nb-boostmtree_explain then runs importance once and cannot pool runs).", call. = FALSE)
  }
}
# The fit, quoted once so the memory check below and cache_fit() read the same call: a
# cache_fit() of a quoted call keys the call. The shadows are drawn inside it, so
# cache_fit() seeds them with the fit's own seed and K_SHADOW is part of the key.
.fit_code <- quote(
  boostmtree(x = if (K_SHADOW > 0) ggBoostedTrees::boost_shadow(d[.predictors], .patient, k = K_SHADOW) else d[.predictors],
             tm = d[[.time]], id = .patient, y = d[[.response]],
             family = FAMILY, M = M, nu = NU, k = K, n.knots = N_KNOTS, mtry = MTRY, mod.grad = TRUE,
             cv.flag = TRUE, verbose = FALSE,
             # get() keeps CORES out of cache_fit()'s key, which sees only the values
             # the call names directly: changing it must not mark an identical fit stale.
             control = boostmtree.control(cv.cores = get("CORES")),
             # Reports each boosting iteration to <job>.run.progress and the render log.
             # get() keeps the job's run record out of the cache key's inputs, as for
             # CORES: it changes what is reported, never what is fitted.
             # The fit keeps the reporter (boostmtree's formula environment holds it), which
             # is safe because the reporter's frame holds only `unit`: no run record is
             # saved with the fit.
             progress = get(".job")$progress("iteration"))
)
# The SEED fit and N_REFITS refits, refit i under SEED + i, each cached on its own,
# so raising N_REFITS fits only the new ones.
.fit_seeds <- SEED + c(0L, seq_len(N_REFITS))
.fit_names <- sprintf("nb-boostmtree_fit-fit%d", seq_along(.fit_seeds) - 1L)
# Refuses here, in the first minutes of the render, a fit this session's memory cannot hold, and
# names the Workbench profile to start; the numbers behind the estimate are in hvtiRtemplates'
# R/fit-memory.R. A cached fit is only loaded, so it needs nothing. Whether cache_fit() will fit
# is its own decision, asked the way it makes it: a file whose key matches loads even with REFIT
# left TRUE, and a stale file stops it before any fit unless REFIT is set. The call itself is
# unconditional, so a cached rerender still records the memory check that run_job() waits for.
# The fits run one after another, so the need is one fit's.
.need <- function(k) hvtiRtemplates:::.boostmtree_need_gib(length(unique(.patient)), nrow(d), FAMILY, k, M)
.fitting <- vapply(seq_along(.fit_seeds), function(i) {
  hvtiRutilities::cache_would_fit(.fit_names[[i]], .fit_code, seed = .fit_seeds[[i]], dir = CACHE_DIR, refit = REFIT,
                                  packages = "randomForestSRC")
}, logical(1L))
# The fit runs for hours at study size. Started from the console, the Render button or a terminal,
# it dies with the session, so a fit that will be computed is refused there: run the job with
# hvtiRtemplates::run_job() instead. Once cached, the Render button and these chunks load it.
# A smoke test, one fit (N_REFITS 0) with M at 100 or fewer, is let through: it checks the
# data and predictors before the real fit. That is minutes at a few hundred patients (M = 50
# took 4 on 379 operations); a much larger study may take longer. SENSITIVITY's grid has
# its own guard below and is not a smoke test.
for (.i in seq_along(.fit_names)) {
  if (.fitting[[.i]]) {
    hvtiRtemplates::guard_long_fit(.fit_names[[.i]], dir = CACHE_DIR,
                                   why = "a cross-validated boostmtree fit takes hours at study size", refit = REFIT,
                                   short = isTRUE(M <= 100 && N_REFITS == 0))
  }
}
hvtiRtemplates::guard_memory(if (any(.fitting)) .need(CORES) else 0,
                             sprintf("this boostmtree fit (%s patients, %s visits, %s)",
                                     format(length(unique(.patient)), big.mark = ","), format(nrow(d), big.mark = ","),
                                     FAMILY),
                             cores = CORES, cores_fit = .need)
fit <- cache_fit(.fit_names[[1L]], .fit_code, seed = .fit_seeds[[1L]], dir = CACHE_DIR, refit = REFIT,
                 packages = "randomForestSRC")
refits <- lapply(seq_len(N_REFITS), function(i) {
  cache_fit(.fit_names[[i + 1L]], .fit_code, seed = .fit_seeds[[i + 1L]], dir = CACHE_DIR, refit = REFIT,
            packages = "randomForestSRC")
})
# The versions these fits were grown with. cache_fit() keys the versions of the packages the
# fit call names (boostmtree, ggBoostedTrees) and of those passed as packages =. randomForestSRC
# runs under boostmtree and is named by neither, so every cache call passes it: a fit cached under
# another randomForestSRC is then stale, and these are the versions it was grown with.
.versions <- vapply(c("boostmtree", "randomForestSRC", "ggBoostedTrees"),
                    function(p) format(utils::packageVersion(p)), character(1L))
```

`cv.flag = TRUE` and `mod.grad = TRUE` are not settings. Every study
fitted with both, and cross-validation is how the job chooses its best
number of iterations.

## Does the fit work?

The fit’s settings and size, then Best M and its error for each response
component, the error path, the fitted rho, phi and lambda, and observed
against fitted values over follow-up. Look for an error curve that has
flattened into a plateau by its right edge, and fitted means that follow
the observed ones. A Best M near `M` is a concern only when the error is
still falling there, which the warning below checks.

Code

``` r
knitr::kable(data.frame(
  quantity = c("Family", "Iterations (M)", "Learning rate (nu)", "Terminal nodes (K)", "Spline knots",
               "Predictors per split (mtry)", "Codes fitted as categories (FACTORS)", "Shadow copies (K_SHADOW)",
               "Fits (1 + N_REFITS)", "Patients", "Visits"),
  value = c(FAMILY, M, NU, K, N_KNOTS, if (is.null(MTRY)) "all" else MTRY,
            if (length(FACTORS)) paste(FACTORS, collapse = ", ") else "none", K_SHADOW, 1L + N_REFITS,
            length(unique(.patient)), nrow(d))
), col.names = c("", ""))
```

|                                      |            |
|:-------------------------------------|:-----------|
| Family                               | continuous |
| Iterations (M)                       | 200        |
| Learning rate (nu)                   | 0.05       |
| Terminal nodes (K)                   | 5          |
| Spline knots                         | 10         |
| Predictors per split (mtry)          | all        |
| Codes fitted as categories (FACTORS) | none       |
| Shadow copies (K_SHADOW)             | 5          |
| Fits (1 + N_REFITS)                  | 1          |
| Patients                             | 300        |
| Visits                               | 1180       |

Table 2: The fit

Code

``` r
# A continuous or binary fit has one response component; a nominal fit has one
# per level after the first, and an ordinal fit one per threshold between
# levels, each with its own cross-validated best
# M and error path (fit$err.rate is then a list). Read the error at the best M
# from the standardized l2 column, the scale gg_boost_error() plots.
.err <- if (is.matrix(fit$err.rate)) list(fit$err.rate) else fit$err.rate
# Each component is named by the level that defines it, which boostmtree keeps
# in fit$q.set: a threshold for an ordinal fit, a class compared against the
# reference class for a binary or nominal one. The explain job selects a
# component by the same label ("response" for a continuous fit).
.labels <- if (identical(fit$family, "continuous")) "response" else as.character(fit$q.set)
.reference <- setdiff(as.character(fit$y.levels), .labels)
# An ordinal component is a cumulative logit at its threshold, but boostmtree's
# documentation does not say which side of the threshold it models, so the
# label names the threshold only. (Its 2.0.2 source codes P(y <= k); read the
# installed package before relying on that.)
.components <- switch(fit$family,
  continuous = .response,
  binary = ,
  nominal = paste(.response, "=", .labels, "against", paste(.reference, collapse = ", ")),
  ordinal = paste(.response, "threshold", .labels)
)
# The plateau: the first to the last iteration whose cross-validated error is within 1% of the
# lowest (a curve that leaves the band and returns is spanned, not split). Best M is one draw
# on it: across 50 seeds at nu = 0.25 and M = 400 it
# ran from 156 to 400. Prediction stays at Best M; the 1% is for display and
# changes no fitted value. A rule that picks an iteration on the plateau waits
# until predictions at its two ends are compared and found to differ.
.plateau <- lapply(.err, function(e) which(e[, "l2"] <= 1.01 * min(e[, "l2"], na.rm = TRUE)))
fit_summary <- data.frame(
  component = .components,
  best_m = as.integer(fit$m.opt),
  cv_error = mapply(function(e, m) e[m, "l2"], .err, fit$m.opt),
  plateau = vapply(.plateau, function(p) paste0(min(p), " to ", max(p)), character(1L)),
  plateau_error = mapply(function(e, p) e[min(p), "l2"], .err, .plateau)
)
.cols <- c("Response component", "Best M (cross-validated)", "Cross-validated error there (standardized)",
           "Plateau (first to last iteration within 1% of the lowest error)", "Error where the plateau starts")
# With refits, the spread of Best M across fits, one column per component's row.
# Their mean is not reported: Best M piles up at M on a flat curve, so its mean
# depends on M rather than the data, and no fit was grown at it.
if (length(refits)) {
  .m_all <- matrix(vapply(c(list(fit), refits), function(f) as.integer(f$m.opt), integer(length(.components))),
                   nrow = length(.components))
  fit_summary$best_m_range <- apply(.m_all, 1L, function(m) paste0(min(m), " to ", max(m)))
  .cols <- c(.cols, sprintf("Best M across the %d fits", ncol(.m_all)))
}
knitr::kable(fit_summary, col.names = .cols)
```

|  | Response component | Best M (cross-validated) | Cross-validated error there (standardized) | Plateau (first to last iteration within 1% of the lowest error) | Error where the plateau starts |
|:---|:---|---:|---:|:---|---:|
| l2 | lvef | 108 | 0.9069561 | 51 to 189 | 0.9155749 |

Table 3: Cross-validated fit, by response component

Best M is the iteration with the lowest cross-validated error, and the
fit predicts there. On a flat error curve it is one draw from the
plateau beside it: another seed can put it anywhere on that plateau
without changing the error much. Read the plateau, not Best M alone,
when judging whether M was enough.

Code

``` r
# Two ways a fit looks finished and is not, said in the report, not left to the
# figures. Best M in the last tenth of M with the error still falling: it fell
# by more than 0.1% over that last tenth. Best M near M alone is not enough, as
# the curve flattens long before it turns: in one study fit at NU = 0.05,
# M = 500 put Best M at 498 while the error fell 0.095% over its last
# tenth and sat 0.3% above the best a longer fit found. The 0.1% is calibrated on
# that one fit. lambda at boostmtree's ceiling at Best M: the penalty estimate
# ran away, a sign of a flat trajectory or too many knots for the visit times.
.lambda_max <- formals(boostmtree::boostmtree)$lambda.max
.lambda <- as.matrix(fit$lambda)
.tenth <- max(1L, floor(0.9 * M))
.last_drop <- vapply(.err, function(e) e[.tenth, "l2"] / e[M, "l2"] - 1, numeric(1L))
fit_checks <- data.frame(
  component = fit_summary$component,
  last_tenth_drop = .last_drop,
  m_at_edge = fit_summary$best_m > 0.9 * M & .last_drop > 0.001,
  lambda_at_max = vapply(seq_along(fit$m.opt), function(j) {
    isTRUE(.lambda[fit$m.opt[[j]], min(j, ncol(.lambda))] >= .lambda_max)
  }, logical(1L))
)
.warn <- function(text) cat("::: {.callout-warning}\n", text, "\n:::\n\n", sep = "")
for (.c in fit_checks$component[fit_checks$m_at_edge]) {
  .warn(sprintf(paste("Best M for %s is in the last tenth of the %s iterations fitted, and the cross-validated error",
                      "fell %.2f%% over that tenth, so it was still falling. Raise M and refit."),
                .c, M, 100 * fit_checks$last_tenth_drop[fit_checks$component == .c]))
}
for (.c in fit_checks$component[fit_checks$lambda_at_max]) {
  .warn(sprintf(paste("The smoothing parameter lambda for %s reached boostmtree's ceiling (%g) at Best M. The",
                      "trajectory over time may be flat, or N_KNOTS (%s) too many for the visit times."),
                .c, .lambda_max, N_KNOTS))
}
```

Code

``` r
# The cross-validated error by iteration; the next figure draws the fitted rho, phi and lambda.
# Best M at the right edge means M was too small. With refits, the mean CURVE across
# fits is drawn, never a mean Best M: see the summary table above.
p_error <- plot(gg_boost_error(fit))
if (length(refits)) {
  .curves <- do.call(rbind, lapply(c(list(fit), refits), gg_boost_error))
  .mean_curve <- stats::aggregate(value ~ iteration + response, data = .curves, FUN = mean)
  p_error <- p_error + ggplot2::geom_line(data = .mean_curve, ggplot2::aes(x = .data[["iteration"]], y = .data[["value"]]),
                                          linetype = "dotted", inherit.aes = FALSE)
}
p_error <- p_error + hvtiPlotR::theme_hv_manuscript(base_size = 12)
save_figure(p_error, "nb-boostmtree_fit-error")
p_error
```

![](assets/118649d6c581154e48daf58c85b86103.png)

Figure 1: Cross-validated error by boosting iteration. The black solid
line is the error after each iteration, and the black dashed vertical
line marks the iteration with the lowest error, Best M. When the job
refits, a black dotted line gives the mean error across fits at each
iteration.

Code

``` r
# Free size: three stacked panels, one per parameter.
p_path <- plot(gg_boost_path(fit)) + hvtiPlotR::theme_hv_manuscript(base_size = 12)
save_figure(p_path, "nb-boostmtree_fit-path", height = 8)
p_path
```

![](assets/c204d824b80d458b0b881858d12b99f9.png)

Figure 2: Fitted rho, phi and lambda by boosting iteration, one panel
per parameter. Each black solid line is the parameter’s fitted value
after each iteration.

Code

``` r
# Observed against fitted values over follow-up, in time bins.
# The manuscript theme hides the legend and its title, and the caption reads the shapes from the legend.
p_calibration <- plot(gg_boost_calibration(fit)) +
  hvtiPlotR::theme_hv_manuscript(base_size = 12, legend.position = "top", legend.title = ggplot2::element_text())
save_figure(p_calibration, "nb-boostmtree_fit-calibration")
p_calibration
```

![](assets/b6297731193cd54d2c8e6a461bad97cb.png)

Figure 3: Observed against fitted values over follow-up, in time bins.
Each gray horizontal segment spans a time bin at its observed mean, with
a vertical black bar for the interval around it; black circles mark the
observed means, black triangles the fitted means, and the black dashed
line joins the fitted means over time.

Code

``` r
# unnumbered: its child chunk carries its own label and caption
# The fit above at NU and K, beside fits over NU in {0.01, 0.05} and K in
# {3, 5, 8}. Each fit's M is scaled so M * NU matches this job's, the same
# boosting budget at every learning rate. Each is the fit above with M, NU and K
# rebound, cached under its own name and keyed as the fit is, so a re-render
# loads them and a changed choice stops until REFIT.
sensitivity <- NULL
if (isTRUE(SENSITIVITY)) {
  .grid <- unique(rbind(data.frame(nu = NU, k = K), expand.grid(nu = c(0.01, 0.05), k = c(3, 5, 8))))
  # Rounded first: 4 * 0.05 / 0.01 is 20.000000000000004, and ceiling() would make it 21.
  .grid$m <- as.integer(ceiling(round(M * NU / .grid$nu, 6)))
  .grid$name <- sprintf("nb-boostmtree_fit-sensitivity-nu%s-k%s", .grid$nu, .grid$k)
  .is_base <- .grid$nu == NU & .grid$k == K
  # The fit's code with M, NU and K rebound to row i of the grid, evaluated in this
  # frame: fitted (or loaded) when `fit` is TRUE, else asked whether it would fit.
  .at_cell <- function(i, fit) {
    M <- .grid$m[[i]]
    NU <- .grid$nu[[i]]
    K <- .grid$k[[i]]
    if (fit) {
      return(cache_fit(.grid$name[[i]], .fit_code, seed = SEED, dir = CACHE_DIR, refit = REFIT,
                       packages = "randomForestSRC"))
    }
    hvtiRutilities::cache_would_fit(.grid$name[[i]], .fit_code, seed = SEED, dir = CACHE_DIR, refit = REFIT,
                                    packages = "randomForestSRC")
  }
  .grid$fitting <- !.is_base & vapply(seq_len(nrow(.grid)), .at_cell, logical(1L), fit = FALSE)
  # Refused from the console and checked against this session's memory before
  # the first fit, as the fit above is, at the largest M still to fit.
  for (.i in seq_len(nrow(.grid))) {
    if (.grid$fitting[[.i]]) {
      hvtiRtemplates::guard_long_fit(.grid$name[[.i]], dir = CACHE_DIR, why = "the sensitivity grid refits boostmtree",
                                     refit = REFIT)
    }
  }
  .m_need <- max(c(0L, .grid$m[.grid$fitting]))
  .need_grid <- function(k) {
    hvtiRtemplates:::.boostmtree_need_gib(length(unique(.patient)), nrow(d), FAMILY, k, .m_need)
  }
  hvtiRtemplates::guard_memory(if (any(.grid$fitting)) .need_grid(CORES) else 0,
                               sprintf("the sensitivity fits (largest M = %s)", .m_need),
                               cores = CORES, cores_fit = .need_grid)
  sensitivity <- do.call(rbind, lapply(seq_len(nrow(.grid)), function(i) {
    f <- if (.is_base[[i]]) fit else .at_cell(i, fit = TRUE)
    e <- if (is.matrix(f$err.rate)) list(f$err.rate) else f$err.rate
    data.frame(nu = .grid$nu[[i]], k = .grid$k[[i]], m = .grid$m[[i]], component = .components,
               best_m = as.integer(f$m.opt), budget = as.integer(f$m.opt) * .grid$nu[[i]],
               cv_error = mapply(function(x, m) x[m, "l2"], e, f$m.opt),
               at_edge = as.integer(f$m.opt) > 0.9 * .grid$m[[i]])
  }))
  # How far each fit's error is from this job's, by component: the number the
  # verdict rests on. The budget, Best M * nu, is Best M on a scale comparable
  # across learning rates.
  .base_err <- sensitivity$cv_error[sensitivity$nu == NU & sensitivity$k == K]
  sensitivity$change <- sensitivity$cv_error / .base_err[match(sensitivity$component, .components)] - 1
  .fence <- strrep("`", 3)
  cat("## Sensitivity to NU and K\n\n")
  cat(knitr::knit_child(text = c(
    paste0(.fence, "{r}"), "#| label: tbl-sensitivity",
    "#| tbl-cap: \"Cross-validated fit over the learning rate (nu) and terminal nodes (K), M scaled to hold M * nu\"",
    paste("knitr::kable(transform(sensitivity, cv_error = signif(cv_error, 4), change = sprintf('%+.1f%%', 100 * change)),",
          "col.names = c('nu', 'K', 'M', 'Response component', 'Best M', 'Best M * nu', 'CV error',",
          "'Best M at edge', 'Change from this fit'))"),
    .fence
  ), envir = environment(), quiet = TRUE), sep = "\n")
  .spread <- max(abs(sensitivity$change))
  cat(sprintf(paste0("\nThe cross-validated error moves by at most %.1f%% across the grid",
                     "%s. Best M * nu runs from %.1f to %.1f.\n\n"),
              100 * .spread,
              if (any(sensitivity$at_edge)) ", but at least one fit stopped at its edge, so its error is an upper bound" else "",
              min(sensitivity$budget), max(sensitivity$budget)))
}
```

## Package versions

A seed reproduces a boostmtree fit only within one randomForestSRC
version: in the 2026-11-20 seed study, none of 50 seeds grew the same
fit under randomForestSRC 3.9.0 and 3.10.0, though the fits agreed in
distribution. The saved fit records the versions it was grown with, and
the explain job warns when it runs under others.

Code

``` r
knitr::kable(data.frame(package = names(.versions), version = unname(.versions)), col.names = c("Package", "Version"))
```

| Package         | Version |
|:----------------|:--------|
| boostmtree      | 2.0.15  |
| randomForestSRC | 3.10.0  |
| ggBoostedTrees  | 0.10.6  |

Table 4: Package versions the fit was grown with

Code

``` r
# The product of this job, and what nb-boostmtree_explain reads. It is separate
# from the caches on purpose: they are this job's internals and this file its
# interface. The lineage goes on the outer list, the object the explain job reads
# and validates; on the inner fit it would fail that check.
nb_fit <- list(fit = fit, refits = refits, versions = .versions, k_shadow = K_SHADOW, seed = SEED)
nb_fit <- hvtiRtemplates:::.attach_handoff_lineage(
  nb_fit,
  data = .provenance_data,
  analysis = list(response = .response, time = .time, family = FAMILY, M = M, nu = NU, k = K, n_knots = N_KNOTS,
                  mtry = if (is.null(MTRY)) "all" else MTRY, k_shadow = K_SHADOW, n_refits = N_REFITS,
                  factors = if (length(FACTORS)) FACTORS else "none"),
  cohort = list(n_patients = length(unique(.patient)), n_visits = nrow(d)),
  selection = attr(job_data$record, "selection")
)
saveRDS(nb_fit, set_path("estimates", "nb-boostmtree_fit.rds"))
```

## About this run

| Group | Item | Value |
|:---|:---|:---|
| Run | Started | 2026-12-19 11:00:49 EST |
|  | Ended | 2026-12-19 11:01:43 EST |
|  | Duration | 54 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Job | File | nb.boostmtree_fit.lvef.boost.qmd |
|  | Template | nb.boostmtree_fit |
|  | Subject | lvef |
|  | Type | boost |
|  | hvtiRtemplates | 1.7.8 |
| Dataset `echo` | Version file | echo_20261219.parquet |
|  | Version date | 2026-12-19 |
|  | Source file | echo.rds |
|  | Rows kept | 1,180 rows on 300 patients |
|  | WHERE | none |
|  | sha256 | 96a19e865571 |
|  | Manifest | current |
| Reproducibility | Seed | 2026 |
|  | renv | not active |
|  | Packages | boostmtree 2.0.15, ggBoostedTrees 0.10.6, hvtiRutilities 1.5.33 |
