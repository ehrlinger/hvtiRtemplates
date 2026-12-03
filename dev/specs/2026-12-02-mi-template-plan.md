# mi template Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship `inst/templates/00_datasets/mi.qmd`, a dataset job that writes M stacked
multiple imputations for one analysis and registers them, as designed in
`dev/specs/2026-12-02-mi-template-design.md` (the spec; read it first).

**Architecture:** Two pull requests in order. Part A, in `hvtiRimputation`, keeps mice's
convergence chain in `impute_multiple()`'s result and releases 0.1.6. Part B, here, adds three
internal helpers in `R/mi.R` (unit-tested), the template that calls them, and the ledger,
lint, README and news records. The template follows `rm-linear.qmd`'s chunk layout
(`setup`, `edit-study-choices`, `tbl-data`, ...) and `bd.qmd`'s registration step.

**Tech Stack:** R, Quarto, testthat 3e, mice (>= 3.19.0), hvtiRimputation (>= 0.1.6),
hvtiRutilities (`register_data()`, `update_manifest()`, `study_dir()`).

## Global Constraints

- Never push to `main`. Part A branch `feat/imputation-chain` in `hvtiRimputation`; Part B
  branch `feat/mi-template` here, cut from `origin/main` **after** #703 merges.
- Patch bumps only, and only in a separate bump commit; a PR adds a `news/<branch>.md`
  fragment (`/` replaced by `-`) and does not touch `Version:` or `NEWS.md`.
- Template: one `^SUBJECT\s+<- ` and one `^TYPE\s+<- ` line; opens with one `setup` chunk that
  calls `hvtiRtemplates:::.job_setup()`; every study-specific line marked `EDIT:`; carries its
  own `format:` block; no study identifiers (no `/studies/`, study names or dataset filenames).
- `.lintr` gets a FILE key for `inst/templates/00_datasets/mi.qmd`, never a directory key.
- Roxygen is markdown; write `%` bare. Lines up to 135 characters.
- `DESCRIPTION` `Suggests`: `hvtiRimputation (>= 0.1.6)`, `mice (>= 3.19.0)`. A floor move in a
  feature PR needs the maintainer's yes: ask in the PR before merging.
- Render tests use a private library (`R CMD INSTALL -l <lib>` + `R_LIBS=<lib>`), because
  concurrent sessions overwrite the installed hvtiRtemplates.
- Run nothing against `/Volumes/qhsstudies`. No study data in tests: synthetic cohorts only.
- Definition of done: `devtools::test()` passes in full (not only touched files),
  `devtools::check()` 0/0/0, `devtools::document()` committed, the US-spelling script clean,
  the three `dev/specs/artifacts/check-*-counts.py` pass, the template renders.
- No em-dashes in anything written.

---

## Part A: hvtiRimputation 0.1.6 keeps the chain

Repository `~/Documents/GitHub/hvtiRimputation`. `git fetch && git checkout -b
feat/imputation-chain origin/main` (local `main` is behind; never build on it).

### Task A1: store `chainMean`/`chainVar` and add `imputation_chain()`

**Files:**
- Modify: `R/impute-multiple.R` (the `new_hvti_imputation_multi(` call near line 410)
- Modify: `R/imputation-multi-class.R` (constructor near line 55, and its `@section` list)
- Create: `R/imputation-chain.R`
- Test: `tests/testthat/test-imputation-chain.R`
- Create: `news/feat-imputation-chain.md`

**Interfaces:**
- Produces: `imputation_chain(x)`, exported. For an `hvti_imputation_multi`, a data frame with
  columns `variable` (character), `iteration` (integer, 1..maxit), `imputation` (integer,
  1..m), `mean` (double), `sd` (double), one row per imputed variable x iteration x
  imputation; only variables in `vars` that had a missing value. Any other class: error of
  class `hvtiRimputation_invalid_input`.

- [ ] **Step 1: Write the failing test**

```r
test_that("imputation_chain() returns mice's chain, one row per variable x iteration x imputation", {
  withr::local_seed(1)
  d <- data.frame(a = stats::rnorm(40), b = factor(sample(c("x", "y"), 40, TRUE)),
                  t = stats::rexp(40), s = stats::rbinom(40, 1, 0.5))
  d$a[1:6] <- NA
  d$b[7:9] <- NA
  x <- impute_multiple(d, vars = c("a", "b"), m = 2, predictors = c("t", "s"), seed = 1, maxit = 3)
  ch <- imputation_chain(x)
  expect_named(ch, c("variable", "iteration", "imputation", "mean", "sd"))
  expect_setequal(unique(ch$variable), c("a", "b"))
  expect_equal(nrow(ch), 2L * 3L * 2L)
  expect_true(all(is.finite(ch$mean[ch$variable == "a"])))
  expect_true(all(ch$sd[ch$variable == "a"] >= 0))
})

test_that("imputation_chain() is reproducible and refuses other objects", {
  d <- data.frame(a = c(NA, stats::rnorm(29)), t = stats::rexp(30))
  one <- imputation_chain(impute_multiple(d, vars = "a", m = 2, predictors = "t", seed = 9, maxit = 2))
  two <- imputation_chain(impute_multiple(d, vars = "a", m = 2, predictors = "t", seed = 9, maxit = 2))
  expect_identical(one, two)
  expect_error(imputation_chain(d), class = "hvtiRimputation_invalid_input")
})
```

- [ ] **Step 2: Run it to see it fail**

Run: `Rscript -e 'devtools::test(filter = "imputation-chain")'`
Expected: FAIL, `could not find function "imputation_chain"`.

- [ ] **Step 3: Keep the chain in the object**

In `R/impute-multiple.R`, pass the two arrays to the constructor (`mice_fit` is the `mids`):

```r
  new_hvti_imputation_multi(
    data_long = data_long,
    matrix = record,
    complete_case_pass = cc_pre,
    analysis_pass = cc_post,
    chain = list(mean = mice_fit$chainMean, var = mice_fit$chainVar),
    provenance = c(
```

In `R/imputation-multi-class.R`:

```r
new_hvti_imputation_multi <- function(data_long, matrix, complete_case_pass,
                                      analysis_pass, chain, provenance) {
  structure(
    list(
      data_long = data_long,
      matrix = matrix,
      complete_case_pass = complete_case_pass,
      analysis_pass = analysis_pass,
      chain = chain,
      provenance = provenance
    ),
    class = "hvti_imputation_multi"
  )
}
```

and add to the class's `\describe` list, after `analysis_pass`:

```r
#'   \item{`chain`}{mice's `chainMean` and `chainVar` arrays (variable x
#'     iteration x imputation), via [imputation_chain()]}
```

- [ ] **Step 4: Write the accessor** in `R/imputation-chain.R`

```r
#' The convergence chain of a multiple imputation
#'
#' The mean and standard deviation of each imputed variable's filled values
#' at every iteration of every imputation, as `mice` recorded them. Plotted
#' against `iteration`, one line per `imputation`, the streams should mix and
#' show no trend; if they have not settled, raise `maxit`. This is the
#' convergence diagnostic for chained equations (van Buuren and
#' Groothuis-Oudshoorn 2011, doi:10.18637/jss.v045.i03).
#'
#' @param x An `hvti_imputation_multi` from [impute_multiple()].
#' @return A data frame with columns `variable`, `iteration`, `imputation`,
#'   `mean` and `sd`, one row per imputed variable, iteration and
#'   imputation. A variable in `vars` with nothing to fill has no rows.
#' @export
imputation_chain <- function(x) {
  if (!inherits(x, "hvti_imputation_multi")) {
    abort("`x` must be an hvti_imputation_multi from impute_multiple(), not a ",
          class(x)[[1L]], ".", class = "hvtiRimputation_invalid_input", call. = FALSE)
  }
  mean_arr <- x$chain$mean
  sd_arr <- sqrt(x$chain$var)
  grid <- expand.grid(variable = dimnames(mean_arr)[[1L]], iteration = seq_len(dim(mean_arr)[[2L]]),
                      imputation = seq_len(dim(mean_arr)[[3L]]), stringsAsFactors = FALSE)
  out <- data.frame(grid, mean = as.vector(mean_arr), sd = as.vector(sd_arr))
  out <- out[out$variable %in% x$provenance$vars & !is.na(out$mean), , drop = FALSE]
  rownames(out) <- NULL
  out
}
```

`abort()` is the package's existing condition helper in `R/conditions.R`; check its signature
there before use and match it (it may not take `call.`). `as.vector()` on an array runs the
first dimension fastest, which is the order `expand.grid()` builds.

- [ ] **Step 5: Run the tests**

Run: `Rscript -e 'devtools::document(); devtools::test()'`
Expected: all pass, including the two new tests. Then the package's own definition of done
from its `AGENTS.md` (check 0/0/0, lint).

- [ ] **Step 6: News fragment and commit**

`news/feat-imputation-chain.md`:

```markdown
* **`impute_multiple()` keeps mice's convergence chain**, and the new
  `imputation_chain()` returns it as a data frame of the mean and standard
  deviation of each imputed variable by iteration and imputation, for the
  trace plots that show whether `maxit` was enough.
```

```bash
git add R/ man/ NAMESPACE tests/testthat/test-imputation-chain.R news/feat-imputation-chain.md
git commit -m "Keep mice's convergence chain; add imputation_chain()"
```

Open the PR. After it merges, the maintainer approves the 0.1.6 bump; the bump commit runs
`python3 .github/scripts/news.py collect`, is tagged `v0.1.6`, and gets a GitHub release
marked Latest with the NEWS section as notes.

---

## Part B: the `mi` template in hvtiRtemplates

Install hvtiRimputation 0.1.6 (from its tag) and hvtiRtemplates from this branch into a
private library before any test that runs template chunks:

```bash
LIB=$(mktemp -d); gh api repos/ehrlinger/hvtiRimputation/tarball/v0.1.6 > "$LIB/hi.tgz" && R CMD INSTALL -l "$LIB" "$LIB/hi.tgz" && R CMD INSTALL -l "$LIB" . && echo "R_LIBS=$LIB"
```

### Task B1: the helpers in `R/mi.R`

**Files:**
- Create: `R/mi.R`
- Create: `tests/testthat/helper-mi.R` (holds `mi_cohort()`; Task B2 adds to it)
- Test: `tests/testthat/test-mi-helpers.R`

**Interfaces:**
- Produces (all internal, called as `hvtiRtemplates:::name`):
  - `.mi_m(d, vars, m = NULL)` returns `list(m = <integer>, incomplete = <double, proportion of
    rows with any vars missing>, by_hand = <logical>)`.
  - `.mi_predictors(d, time = NULL, status = NULL, predictors = character(0),
    prediction_model = FALSE)` returns `list(data = <d, plus ".mi_cumhaz" when time/status
    given>, predictors = <character>, hazard_col = <".mi_cumhaz" or NULL>)`.
  - `.mi_output(long, id_col, keep_cols)` returns the stacked data frame to write: columns
    `id_col`, `keep_cols` (in that order, duplicates removed), then `.imp`; `.id` and
    `.mi_cumhaz` never present.

- [ ] **Step 1: Write the failing tests**

In `helper-mi.R`:

```r
mi_cohort <- function(n = 100L, missing_rows = 23L) {
  withr::local_seed(20261202)
  d <- data.frame(ccfid = seq_len(n), age = stats::rnorm(n, 60, 10),
                  hx_chf = factor(stats::rbinom(n, 1L, 0.3)),
                  iv_dead = stats::rexp(n, 0.2), dead = stats::rbinom(n, 1L, 0.4))
  d$age[seq_len(missing_rows)] <- NA
  d
}
```

In `test-mi-helpers.R`:

```r
test_that(".mi_m() sets M to the percentage of incomplete rows, never below 5", {
  expect_equal(hvtiRtemplates:::.mi_m(mi_cohort(missing_rows = 23L), c("age", "hx_chf"))$m, 23L)
  low <- hvtiRtemplates:::.mi_m(mi_cohort(missing_rows = 2L), c("age", "hx_chf"))
  expect_equal(low$m, 5L)
  expect_equal(low$incomplete, 0.02)
  expect_false(low$by_hand)
  hand <- hvtiRtemplates:::.mi_m(mi_cohort(), "age", m = 7)
  expect_equal(hand$m, 7L)
  expect_true(hand$by_hand)
  expect_error(hvtiRtemplates:::.mi_m(mi_cohort(), "age", m = 0), "M must be")
})

test_that(".mi_predictors() turns a survival outcome into status plus the Nelson-Aalen hazard", {
  d <- mi_cohort()
  p <- hvtiRtemplates:::.mi_predictors(d, time = "iv_dead", status = "dead")
  expect_identical(p$predictors, c("dead", ".mi_cumhaz"))
  expect_identical(p$hazard_col, ".mi_cumhaz")
  expect_equal(p$data$.mi_cumhaz, mice::nelsonaalen(d, iv_dead, dead))
  expect_false("iv_dead" %in% p$predictors)
})

test_that(".mi_predictors() requires an outcome unless PREDICTION_MODEL is TRUE", {
  d <- mi_cohort()
  expect_error(hvtiRtemplates:::.mi_predictors(d), "PREDICTION_MODEL")
  expect_identical(hvtiRtemplates:::.mi_predictors(d, prediction_model = TRUE)$predictors, character(0))
  expect_identical(hvtiRtemplates:::.mi_predictors(d, predictors = "dead")$predictors, "dead")
  expect_error(hvtiRtemplates:::.mi_predictors(d, time = "iv_dead"), "TIME and STATUS")
})

test_that(".mi_predictors() names a predictor with a missing value", {
  d <- mi_cohort()
  d$dead[[3]] <- NA
  expect_error(hvtiRtemplates:::.mi_predictors(d, predictors = "dead"), "dead.*missing")
})

test_that(".mi_output() keeps the ID, the chosen columns and .imp, and drops .id and the hazard", {
  long <- data.frame(.imp = rep(1:2, each = 3), .id = rep(1:3, 2), ccfid = rep(11:13, 2),
                     age = 1:6, dead = 0L, .mi_cumhaz = 0.1, other = "x")
  out <- hvtiRtemplates:::.mi_output(long, "ccfid", c("age", "dead"))
  expect_named(out, c("ccfid", "age", "dead", ".imp"))
  expect_equal(nrow(out), 6L)
})
```

- [ ] **Step 2: Run them to see them fail**

Run: `R_LIBS=$LIB Rscript -e 'devtools::test(filter = "mi-helpers")'`
Expected: FAIL, `object '.mi_m' not found`.

- [ ] **Step 3: Write `R/mi.R`**

```r
# Helpers for the mi template (dev/specs/2026-12-02-mi-template-design.md).
# They hold the decisions a study author should not re-derive in each job.

# M follows the share of incomplete rows, never below 5: M >= the percentage of
# incomplete cases (White, Royston and Wood 2011, doi:10.1002/sim.4067).
.mi_m <- function(d, vars, m = NULL) {
  incomplete <- mean(!stats::complete.cases(d[vars]))
  if (!is.null(m)) {
    if (length(m) != 1L || is.na(m) || m < 1 || m != round(m)) {
      stop("M must be NULL or a single whole number of at least 1.", call. = FALSE)
    }
    return(list(m = as.integer(m), incomplete = incomplete, by_hand = TRUE))
  }
  list(m = max(5L, as.integer(ceiling(100 * incomplete))), incomplete = incomplete, by_hand = FALSE)
}

# The columns that inform the draws. A survival outcome enters as its status and
# the Nelson-Aalen cumulative hazard (White and Royston 2009, doi:10.1002/sim.3618);
# an analysis without the outcome in the imputation model biases associations
# toward the null (Moons et al. 2006), so one is required unless the job says it
# feeds a prediction model.
.mi_predictors <- function(d, time = NULL, status = NULL, predictors = character(0), prediction_model = FALSE) {
  if (xor(is.null(time), is.null(status))) {
    stop("Set both TIME and STATUS for a survival outcome, or neither.", call. = FALSE)
  }
  hazard_col <- NULL
  if (!is.null(time)) {
    d$.mi_cumhaz <- mice::nelsonaalen(d, !!rlang::sym(time), !!rlang::sym(status))
    predictors <- unique(c(status, ".mi_cumhaz", predictors))
    hazard_col <- ".mi_cumhaz"
  }
  if (!length(predictors) && !isTRUE(prediction_model)) {
    stop("No outcome informs the imputation. Name it in TIME and STATUS or in PREDICTORS, ",
         "or set PREDICTION_MODEL <- TRUE if this job feeds a prediction model.", call. = FALSE)
  }
  gaps <- predictors[vapply(predictors, function(p) anyNA(d[[p]]), logical(1))]
  if (length(gaps)) {
    stop("A predictor must be complete, and these have missing values: ", toString(gaps),
         ". Drop those rows in SUBSET, or impute the column in VARS instead.", call. = FALSE)
  }
  list(data = d, predictors = predictors, hazard_col = hazard_col)
}

# The stacked file: the ID, the columns downstream jobs read, and the imputation index.
# mice's .id is a row number, and the hazard column is private to the imputation model.
.mi_output <- function(long, id_col, keep_cols) {
  cols <- unique(c(id_col, keep_cols, ".imp"))
  out <- long[cols]
  rownames(out) <- NULL
  out
}
```

Before Step 4, read `mice::nelsonaalen`'s help (`Rscript -e
'tools::Rd2txt(utils:::.getHelpFile(help("nelsonaalen", package = "mice")))'`): its
`timevar`/`statusvar` arguments are unquoted names. If `!!rlang::sym()` is not honored there,
call it as `do.call(mice::nelsonaalen, list(d, as.name(time), as.name(status)))` and keep the
test's expected value unchanged. `rlang` and `mice` must be namespaces this package can
reach: `mice` is in `Suggests` (Task B3), so guard the call with
`if (!requireNamespace("mice", quietly = TRUE)) stop(...)`, and confirm `rlang` is in
`Imports` (`grep -n rlang DESCRIPTION`); if it is not, use the `do.call()` form.

- [ ] **Step 4: Run the tests**

Run: `R_LIBS=$LIB Rscript -e 'devtools::test(filter = "mi-helpers")'`
Expected: PASS, 5 tests. Mutation check: change `max(5L, ...)` to `max(1L, ...)` and confirm
the first test goes red; change the hazard predictors to `c(time, status)` and confirm the
second goes red; revert both.

- [ ] **Step 5: Commit**

```bash
git add R/mi.R tests/testthat/helper-mi.R tests/testthat/test-mi-helpers.R
git commit -m "mi: helpers for M, the outcome predictors and the stacked output"
```

### Task B2: the template `inst/templates/00_datasets/mi.qmd`

**Files:**
- Create: `inst/templates/00_datasets/mi.qmd`
- Modify: `.lintr` (add a file key beside `bd.qmd`'s, copying its linter list)
- Test: `tests/testthat/test-mi-template.R`, `tests/testthat/helper-mi.R`

**Interfaces:**
- Consumes: `.mi_m()`, `.mi_predictors()`, `.mi_output()` (Task B1);
  `hvtiRimputation::impute_multiple()`, `imputed_data(x, imputation = "long")`,
  `imputation_provenance()`, `imputation_chain()` (Part A); `read_job_data()`;
  `.job_setup()`; `hvtiRutilities::study_dir()`, `register_data()`, `update_manifest()`.
- Produces: a job that writes `<SUBJECT>_imputed.rds` in the study's datasets folder and,
  with `REGISTER <- TRUE`, registers it as dataset `<SUBJECT>_imputed`.

- [ ] **Step 1: Write the failing test** (append to `helper-mi.R`; create `test-mi-template.R`)

```r
# helper-mi.R: run mi's chunks by label in one environment, as helper-hazard.R does.
mi_run <- function(labels, env, choices = list()) {
  hazard_run("mi", labels, env, choices = choices)  # nolint: object_usage_linter.
}

mi_study <- function(data, .local_envir = parent.frame()) {
  root <- withr::local_tempdir(.local_envir = .local_envir)
  suppressMessages(hvtiRutilities::study_setup(root, study = "Synthetic mi study", study_tracker_id = 42L, renv = FALSE))
  utils::write.csv(data, file.path(root, "00_datasets", "built.csv"), row.names = FALSE)
  suppressMessages(hvtiRutilities::register_data(root = root, file = "built.csv", role = "study",
                                                 population = "Synthetic cohort", key_cols = "ccfid"))
  root
}
```

```r
# test-mi-template.R
mi_choices <- function(...) {
  utils::modifyList(list(DATASET = "built", ID = "ccfid", VARS = c("age", "hx_chf"),
                         TIME = "iv_dead", STATUS = "dead", PREDICTORS = character(0),
                         PREDICTION_MODEL = FALSE, METHOD = NULL, M = NULL, MAXIT = 3,
                         SEED = 20261202, REGISTER = FALSE), list(...))
}

test_that("mi writes one row per patient per imputation with no gaps in VARS", {
  skip_if_not_installed("hvtiRimputation", "0.1.6")
  skip_if_not_installed("mice", "3.19.0")
  d <- mi_cohort()
  root <- mi_study(d)
  env <- hazard_env(root)  # nolint: object_usage_linter.
  mi_run(c("setup", "edit-study-choices", "tbl-data", "tbl-missing", "impute", "write"), env, mi_choices())
  out <- readRDS(env$.mi_file)
  expect_equal(env$.mi$m, 23L)
  expect_named(out, c("ccfid", "age", "hx_chf", "iv_dead", "dead", ".imp"))
  expect_equal(nrow(out), nrow(d) * 23L)
  expect_false(anyNA(out[c("age", "hx_chf")]))
  expect_false(anyDuplicated(out[c("ccfid", ".imp")]) > 0)
})

test_that("mi refuses a job with no outcome and no PREDICTION_MODEL", {
  skip_if_not_installed("hvtiRimputation", "0.1.6")
  root <- mi_study(mi_cohort())
  env <- hazard_env(root)  # nolint: object_usage_linter.
  expect_error(mi_run(c("setup", "edit-study-choices", "tbl-data", "tbl-missing", "impute"), env,
                      mi_choices(TIME = NULL, STATUS = NULL)), "PREDICTION_MODEL")
})

test_that("the same seed gives the same imputations", {
  skip_if_not_installed("hvtiRimputation", "0.1.6")
  run <- function() {
    root <- mi_study(mi_cohort())
    env <- hazard_env(root)  # nolint: object_usage_linter.
    mi_run(c("setup", "edit-study-choices", "tbl-data", "tbl-missing", "impute", "write"), env, mi_choices(M = 2))
    readRDS(env$.mi_file)
  }
  expect_identical(run(), run())
})

test_that("read_job_data() accepts mi's output as stacked imputations", {
  skip_if_not_installed("hvtiRimputation", "0.1.6")
  root <- mi_study(mi_cohort())
  env <- hazard_env(root)  # nolint: object_usage_linter.
  mi_run(c("setup", "edit-study-choices", "tbl-data", "tbl-missing", "impute", "write"), env, mi_choices(M = 2))
  jd <- read_job_data(hvtiRutilities::study_config(start = root), dataset = basename(env$.mi_file),
                      id_col = "ccfid", key_cols = c("ccfid", ".imp"), one_row_per_patient = TRUE,
                      imputation_col = ".imp")
  expect_identical(attr(jd$record, "selection")$imputation, ".imp")
})
```

`hazard_env(root)` (helper-hazard.R) builds the environment a chunk run needs; read it first
and confirm it fits a datasets-folder job; if it sets anything analysis-specific, write a
`mi_env()` beside `mi_run()` copying only what `setup` needs.

- [ ] **Step 2: Run it to see it fail**

Run: `R_LIBS=$LIB Rscript -e 'devtools::test(filter = "mi-template")'`
Expected: FAIL, `template 'mi' found 0 times`.

- [ ] **Step 3: Write the template.** Front matter and `setup` copy `rm-linear.qmd`'s,
  with these differences: title `"Multiple imputation"`; `SUBJECT <- "outcome"` and
  `TYPE <- "imputed"`; packages `hvtiRimputation`, `mice`, `hvtiRutilities`, `ggplot2`; floors
  checked as `rm-linear.qmd` checks its own:

```r
if (utils::packageVersion("hvtiRimputation") < "0.1.6") {
  stop("This template needs hvtiRimputation >= 0.1.6 for imputation_chain().", call. = FALSE)
}
if (utils::packageVersion("mice") < "3.19.0") stop("This template needs mice >= 3.19.0.", call. = FALSE)
```

Opening prose, above `setup` (house voice; a study author reads it while adapting):

```markdown
<!-- EDIT: name the analysis this imputation serves, and the SAS job it replaces, if any. -->

This job fills the missing values of one analysis's covariates by multiple
imputation and writes the M completed datasets stacked, one row per patient per
imputation, numbered in `.imp`. A model job reads them with
`IMPUTATION <- ".imp"`, fits each, and pools the fits by Rubin's rules.

One imputation serves one analysis. The outcome informs the draws, so a dataset
imputed for death is not the one to model reoperation with: give each analysis
its own job, named for it.
```

Then these chunks, in order:

````markdown
## Study choices

```{r}
#| label: edit-study-choices
DATASET <- "built"           # EDIT: the dataset to impute, as _study.yml registers it.
# EDIT: rows to keep, dplyr::filter() style, or NULL. The subset is cut BEFORE imputing, so the
# imputation model is fitted on the patients the analysis uses (Meng 1994).
WHERE <- NULL
ID <- "ccfid"                # EDIT: the patient identifier.
# EDIT: the covariates the analysis will use, and nothing else. Their types are what the
# dataset says: a factor is imputed as categories, a number as a number.
VARS <- c("age", "hx_chf")
# EDIT: a survival outcome's follow-up time and event columns, or NULL for both. The draws
# are informed by the event and its Nelson-Aalen cumulative hazard (White and Royston 2009).
TIME   <- "iv_dead"
STATUS <- "dead"
# EDIT: a binary or continuous outcome column, when TIME and STATUS are NULL.
PREDICTORS <- character(0)
# TRUE only when this job feeds a prediction model and no outcome should inform the draws.
# For an association analysis that leaves the estimates biased toward the null (Moons 2006).
PREDICTION_MODEL <- FALSE
# Named overrides of mice's method for a column, e.g. c(lvef = "norm"); NULL keeps
# mice's choice per column type: pmm, logreg, polyreg, polr.
METHOD <- NULL
# NULL sets M to the percentage of patients with any VARS value missing, at least 5
# (White, Royston and Wood 2011). A number typed here is used, and the report says so.
M <- NULL
MAXIT <- 20                  # EDIT: raise it if the convergence plots below have not settled.
SEED <- 20261202             # EDIT: any whole number; change it per study.
# TRUE registers the written file as dataset "<SUBJECT>_imputed". A partial render registers nothing.
REGISTER <- FALSE
```

```{r}
#| label: tbl-data
#| tbl-cap: "The data this job read"
hvtiRutilities::verify_manifest(file.path(.root, "manifest.yaml"))
job_data <- hvtiRtemplates::read_job_data(hvtiRutilities::study_config(start = .root), dataset = DATASET,
                                          where = WHERE, id_col = ID, one_row_per_patient = TRUE)
d <- job_data$data
.provenance_data <- c(.provenance_data, list(job_data$provenance))
.id <- attr(job_data$record, "selection")$id
knitr::kable(job_data$record, col.names = c("Data", ""))
hvtiRtemplates:::.check_job_columns(d, VARS = VARS, TIME = TIME, STATUS = STATUS, PREDICTORS = PREDICTORS)
```

## Missing values

```{r}
#| label: tbl-missing
#| tbl-cap: "Missing values in the columns to impute"
.mi <- hvtiRtemplates:::.mi_m(d, VARS, M)
.n_missing <- vapply(VARS, function(v) sum(is.na(d[[v]])), integer(1))
knitr::kable(data.frame(Column = VARS, Missing = .n_missing,
                        Percent = round(100 * .n_missing / nrow(d), 1)), row.names = FALSE)
```

`r sprintf("%.1f%% of patients miss at least one value, so M is %d%s. Each model job that reads this dataset fits its model %d times.", 100 * .mi$incomplete, .mi$m, if (.mi$by_hand) ", set by hand" else " (the percentage, at least 5)", .mi$m)`

## Imputation

```{r}
#| label: impute
.pred <- hvtiRtemplates:::.mi_predictors(d, TIME, STATUS, PREDICTORS, PREDICTION_MODEL)
.imp <- hvtiRimputation::impute_multiple(.pred$data[unique(c(.id, VARS, TIME, .pred$predictors))], vars = VARS,
                                         m = .mi$m, predictors = .pred$predictors,
                                         method = METHOD, maxit = MAXIT, seed = SEED)
.prov <- hvtiRimputation::imputation_provenance(.imp)
# Columns outside vars and predictors (the ID, TIME) ride along unused, so the output can carry them.
.long <- hvtiRimputation::imputed_data(.imp, imputation = "long")
```

```{r}
#| label: tbl-methods
#| tbl-cap: "The method mice used for each column"
knitr::kable(data.frame(Column = names(.prov$method), Method = unname(.prov$method),
                        Override = names(.prov$method) %in% names(METHOD)), row.names = FALSE)
```

```{r}
#| label: tbl-events
#| tbl-cap: "Columns mice dropped, and every event it logged"
if (nrow(.prov$logged_events)) knitr::kable(.prov$logged_events) else cat("mice logged no events.\n")
```

## Convergence

```{r}
#| label: fig-convergence
#| fig-cap: "Mean and SD of the filled values by iteration, one line per imputation"
.chain <- hvtiRimputation::imputation_chain(.imp)
.chain_long <- rbind(transform(.chain, statistic = "mean", value = mean),
                     transform(.chain, statistic = "sd", value = sd))
ggplot(.chain_long, aes(iteration, value, group = imputation)) +
  geom_line(alpha = 0.5) + facet_wrap(~ variable + statistic, scales = "free_y") +
  labs(x = "Iteration", y = NULL)
```

## Imputed beside observed

```{r}
#| label: fig-imputed
#| fig-cap: "Each continuous column, observed beside the values filled in each imputation"
.filled <- hvtiRimputation::imputed_matrix(.imp)
.num <- VARS[vapply(d[VARS], is.numeric, logical(1))]
.dens <- do.call(rbind, lapply(.num, function(v) rbind(
  data.frame(variable = v, source = "observed", value = d[[v]][!is.na(d[[v]])]),
  data.frame(variable = v, source = "imputed", value = .long[[v]][rep(.filled[, v], .mi$m)]))))
if (nrow(.dens)) {
  ggplot(.dens, aes(value, colour = source)) + geom_density() + facet_wrap(~ variable, scales = "free")
}
```
````

Then a categorical table (`tbl-imputed-levels`: for each factor column in `VARS`, the share of
each level among observed rows and among filled rows across imputations) built the same way
from `.long` and `.filled`; then the `write` chunk; then `register`; then the template's
standard `provenance` chunk copied from `rm-linear.qmd` with `run = .job$run`.

Before writing `fig-imputed`, run `str(hvtiRimputation::imputed_matrix(.imp))` on the B1
cohort: the code above assumes a logical row-by-variable matrix, rows in the input's order,
and that `imputed_data(.imp, "long")` is ordered by `.imp` then row. If either differs, index
by `.id` instead of `rep()`.

````markdown
```{r}
#| label: write
.mi_file <- file.path(hvtiRutilities::study_dir("datasets", .root), paste0(SUBJECT, "_imputed.rds"))
saveRDS(hvtiRtemplates:::.mi_output(.long, .id, c(VARS, TIME, STATUS, PREDICTORS)), .mi_file)
```

```{r}
#| label: register
.partial <- !is.null(.in) && length(hvtiRtemplates:::.partial_state$points) > 0L
if (REGISTER && !.partial) {
  hvtiRutilities::register_data(file = basename(.mi_file), dataset = paste0(SUBJECT, "_imputed"),
                                role = "named", kind = "combined", parents = "study",
                                key_cols = c(.id, ".imp"), root = .root)
}
```
````

- [ ] **Step 4: Run the tests**

Run: `R_LIBS=$LIB Rscript -e 'devtools::test(filter = "mi-")'`
Expected: PASS. Then `Rscript -e 'lintr::lint("inst/templates/00_datasets/mi.qmd")'`: clean
under its new `.lintr` file key.

- [ ] **Step 5: Commit**

```bash
git add inst/templates/00_datasets/mi.qmd .lintr tests/testthat/helper-mi.R tests/testthat/test-mi-template.R tests/testthat/test-mi-helpers.R
git commit -m "mi: the multiple-imputation template"
```

### Task B3: registration, records and the ledger

**Files:**
- Modify: `inst/extdata/templates.json` (row `mi`)
- Modify: `DESCRIPTION` (`Suggests`)
- Modify: `inst/templates/README.md` (the datasets table)
- Test: `tests/testthat/test-mi-template.R` (two registration tests)
- Create: `news/feat-mi-template.md`

- [ ] **Step 1: Write the failing registration tests**

```r
test_that("REGISTER = TRUE registers <SUBJECT>_imputed as combined, parent study, keyed on ID and .imp", {
  skip_if_not_installed("hvtiRimputation", "0.1.6")
  root <- mi_study(mi_cohort())
  env <- hazard_env(root)  # nolint: object_usage_linter.
  mi_run(c("setup", "edit-study-choices", "tbl-data", "tbl-missing", "impute", "write", "register"),
         env, mi_choices(M = 2, REGISTER = TRUE))
  cfg <- hvtiRutilities::study_config(start = root)
  entry <- cfg$additional_datasets[["outcome_imputed"]]
  expect_identical(entry$kind, "combined")
  expect_identical(entry$parents, "study")
  expect_setequal(entry$key, c("ccfid", ".imp"))
})

test_that("a fresh mi registration is current, and a rebuilt study dataset marks it out of date", {
  skip_if_not_installed("hvtiRimputation", "0.1.6")
  root <- mi_study(mi_cohort())
  env <- hazard_env(root)  # nolint: object_usage_linter.
  mi_run(c("setup", "edit-study-choices", "tbl-data", "tbl-missing", "impute", "write", "register"),
         env, mi_choices(M = 2, REGISTER = TRUE))
  # Measure, do not assume: the spec records that register_data()'s help says a combined
  # dataset "reads as out of date until" its source is rebuilt.
  expect_false(hvtiRutilities::data_status(root = root)[["outcome_imputed"]]$stale)
  utils::write.csv(transform(mi_cohort(), age = age + 1), file.path(root, "00_datasets", "built.csv"), row.names = FALSE)
  suppressMessages(hvtiRutilities::update_manifest("built.csv", root = root))
  expect_true(hvtiRutilities::data_status(root = root)[["outcome_imputed"]]$stale)
})
```

`data_status()` and the field names `kind`, `parents`, `key`, `stale` are written from
`register_data()`'s help; before running, read `getNamespaceExports("hvtiRutilities")` and
the help of whichever function reports "out of date", and rename to what exists. If the
first `expect_false()` fails (a fresh combined registration reads stale), add
`hvtiRutilities::update_manifest(basename(.mi_file), root = .root, dataset = paste0(SUBJECT,
"_imputed"))` after `register_data()` in the `register` chunk, as the spec anticipates, and
rerun. Then measure the spec's other open item: render a downstream `lm-binary` job on the
stale dataset with `final = TRUE` and record in the PR whether it refuses or only reports.

- [ ] **Step 2: Run them to see the first fail or pass, and fix as above**

Run: `R_LIBS=$LIB Rscript -e 'devtools::test(filter = "mi-template")'`

- [ ] **Step 3: Records**

`DESCRIPTION` `Suggests`, alphabetical among the existing entries:

```
    hvtiRimputation (>= 0.1.6),
    mice (>= 3.19.0),
```

(`mice` may already be listed for `sid-fit`; if so, leave it.) Row `mi` in
`inst/extdata/templates.json`: set `"status": "in-flight"`, `"spec":
"dev/specs/2026-12-02-mi-template-design.md"`, `"r_exemplars": 1`, `"blocked_on": null`,
`"uses": ["hvtiRimputation::impute_multiple", "hvtiRimputation::imputed_data",
"hvtiRimputation::imputation_chain", "hvtiRutilities::register_data"]`, add `"description":
"Fills one analysis's covariates by multiple imputation, the outcome informing the draws, and
registers the M completed datasets stacked for model jobs to pool."`, and in `note` replace
"and no template calls it yet; pooling by Rubin's rules is deferred." with "and the mi
template calls it; the lm and rm templates pool by Rubin's rules, and hm does not yet." Add a
row to `inst/templates/README.md`'s datasets table matching `bd`'s row format.

`news/feat-mi-template.md`:

```markdown
* **New template `mi`**, multiple imputation for one analysis. It imputes the
  covariates with the outcome informing the draws (a survival outcome as its
  event and Nelson-Aalen cumulative hazard), sets M from the share of
  incomplete patients, shows convergence and imputed-beside-observed plots,
  and registers the M completed datasets stacked on `.imp` for `lm-*` and
  `rm-linear` to read with `IMPUTATION <- ".imp"`.
```

- [ ] **Step 4: Run the count guards**

Run: `python3 dev/specs/artifacts/check-roadmap-counts.py && python3 dev/specs/artifacts/check-spec-counts.py && python3 dev/specs/artifacts/check-flow-counts.py`
Expected: all pass. If `check-spec-counts.py` reports a stale count in a spec's prose,
regenerate the map as its message says; do not hand-edit a count.

- [ ] **Step 5: Commit**

```bash
git add DESCRIPTION inst/extdata/templates.json inst/templates/README.md news/feat-mi-template.md tests/testthat/test-mi-template.R inst/templates/00_datasets/mi.qmd
git commit -m "mi: registration, ledger row, Suggests floors and news"
```

### Task B3a: `read_job_data()` refuses stacked imputations without `IMPUTATION`

Spec, "Downstream: which templates can read `mi`'s output", group 5. Fourteen templates call
`read_job_data()` without `one_row_per_patient`, so a `KEY <- c(ID, ".imp")` there reads the M
copies of each patient as M patients, with nothing to warn. Test first.

**Files:**
- Modify: `R/job-data.R` (`read_job_data()`, right after the line that resolves
  `imputation_col <- if (!is.null(imputation)) .match_imputation(...)`; and the
  `@param imputation_col` help)
- Test: `tests/testthat/test-job-data.R` (beside the `stacked_study()` tests)
- Modify: `news/feat-mi-template.md` (one more bullet)

- [ ] **Step 1: Write the failing tests**

```r
test_that("an mi stack read without IMPUTATION is refused, whatever KEY says", {
  d <- data.frame(ccfid = rep(1:4, 2L), .imp = rep(1:2, each = 4L), age = c(50, 60, 70, 80, 51, 61, 71, 81))
  cfg <- stacked_study(d, key = c("ccfid", ".imp"))
  # The hole: no one_row_per_patient, and .imp in KEY, so the key check passes.
  expect_error(read_job_data(cfg, id_col = "ccfid", key_cols = c("ccfid", ".imp")),
               "stacked imputations.*IMPUTATION")
  # Named, it reads as before.
  expect_identical(nrow(read_job_data(cfg, id_col = "ccfid", key_cols = c("ccfid", ".imp"),
                                      imputation_col = ".imp")$data), 8L)
  # One imputation kept by WHERE is one row per patient, and passes.
  expect_identical(nrow(read_job_data(cfg, id_col = "ccfid", key_cols = c("ccfid", ".imp"),
                                      where = .imp == 1)$data), 4L)
})
```

Before running, confirm a `.imp` header survives the round trip: `stacked_study()` writes
with `utils::write.csv()`, and a reader using `check.names = TRUE` turns `.imp` into `X.imp`.
If it does, the test must say so and the guard must match what a job actually sees (the
`write` chunk of `mi.qmd` writes the real file); do not rename the column to make it pass.

- [ ] **Step 2: Run it and confirm the first `expect_error()` fails** (the read succeeds).

Run: `R_LIBS=$LIB Rscript -e 'devtools::test(filter = "job-data")'`

- [ ] **Step 3: The guard**, after `imputation_col` is resolved and before the
  `one_row_per_patient` block, so its message, not the row-count one, is what a stacked read sees:

```r
  # mi writes stacked imputations with an .imp column. A job that names no imputation column
  # would read the M copies of each patient as M patients, shrinking every standard error, and
  # a KEY of c(ID, ".imp") gets that past the key check. One imputation kept by WHERE is fine.
  if (is.null(imputation_col) && ".imp" %in% names(kept$data) &&
        length(unique(kept$data[[".imp"]][!is.na(kept$data[[".imp"]])])) > 1L) {
    stop("This dataset holds stacked imputations (an .imp column with more than one value). ",
         "Set IMPUTATION <- \".imp\" in a template that pools them, or keep one imputation ",
         "with WHERE, for example .imp == 1.", call. = FALSE)
  }
```

Add one sentence to `@param imputation_col`: data with an `.imp` column holding more than one
imputation is refused when this is `NULL`. Run `devtools::document()`.

- [ ] **Step 4: Run the job-data tests, then the whole suite**, since a template test that
  feeds stacked data without `IMPUTATION` would now fail, and that failure is the guard working:
  read it before changing anything.

- [ ] **Step 5: Commit**

```bash
git add R/job-data.R man/read_job_data.Rd tests/testthat/test-job-data.R news/feat-mi-template.md
git commit -m "read_job_data() refuses stacked imputations a job does not pool"
```

### Task B4: render, full gates, PR

- [ ] **Step 1: End-to-end render test**, `skip_on_cran()`, in `test-mi-template.R`, following
  `rm_render_fixture()` in `helper-rm.R`: scaffold with `add_job("mi", "dead", "imputed", root =
  root)`, replace `EDIT:` with `REVIEWED:`, set `MAXIT <- 3` and `M <- 2`, render with
  `quarto::quarto_render()`, and assert the HTML exists and its prose (outside `<pre>`)
  contains "M is 2, set by hand".
- [ ] **Step 2: Full gates**: `R_LIBS=$LIB Rscript -e 'devtools::document(); devtools::test()'`
  (every file, not a filter), `devtools::check()` 0/0/0, the US-spelling script,
  `lintr::lint_package()`. Restore the roxygen version stamp in `DESCRIPTION` if local
  roxygen2 rewrote it.
- [ ] **Step 3: Confirm the "5 to 20 iterations" citation** in van Buuren and
  Groothuis-Oudshoorn (2011) and replace the spec's "from memory" note with the page, or
  remove the range.
- [ ] **Step 4: Local `/code-review`**, then commit only files this plan named (never
  `git add -A`: failing runs leave `tests/testthat/_problems/`), push, and open the PR against
  `main`. The body says the local review stood in for Copilot, asks the maintainer's yes for
  the `hvtiRimputation (>= 0.1.6)` floor, and reports the stale-dataset render result from
  Task B3.

## Follow-ups, not in this plan

- `hm` pools stacked imputations by Rubin's rules (spec, "Downstream").
- Propensity matching on imputed data, out of scope here (decided 2026-12-02, spec
  "Propensity matching"): the within approach, matching in each imputation and pooling, changes
  `cm-match` and `cm-cox` in their own PR. Until then the `mi.qmd` narration says its output
  cannot be matched, and that matching means fitting the score on one imputation
  (`WHERE .imp == 1`).
- Whether the bootstrap runners (`boot_select()`) should screen imputed data, and how.
- An `imputed` dataset kind in hvtiRutilities.
- A seed drawn per job by `add_job()`.
