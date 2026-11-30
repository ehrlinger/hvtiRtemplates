# cm-match Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship `inst/templates/30_analyses/cm-match.qmd`, a job that matches 1:1 on a saved
`lm-propensity_binary` score, adds inverse-probability weights, writes the cohort with `match`,
`pair_id` and `weight`, and registers it as the named dataset `match_set` once a draft has been read.

**Architecture:** The job copies `lp-mirror`'s way of reading the score bundle (`model` and
`tbl-data` chunks) and joins the score onto the cohort through the study-keyed ID digest
(`.bundle_ids()`). It calls `hvtiRpropensity::ps_match()` then `ps_weight()`, saves
`match_set.rds` to the datasets folder, and registers it through a new internal
`.register_reviewed()` that carries `bd`'s draft-report review gate. `dc-stddiff` and `lp-mirror`
read the result unchanged.

**Tech Stack:** R, Quarto, testthat 3e, hvtiRpropensity 0.2.4, hvtiRutilities 1.5.28.

**Spec:** `dev/specs/2026-11-30-cm-match-design.md`. Read it first; this plan implements it.

## Global Constraints

- Lines ≤ 135 characters (`.lintr`). All default linters on outside `inst/templates/`.
- Template: one `setup` chunk first; exactly one `^SUBJECT\s+<- ` and one `^TYPE\s+<- ` line.
- Every study-specific line carries `EDIT:`; each comment says **why** (spec 2.5 is a requirement, not decoration).
- No study identifiers, `/studies/` paths or built-dataset filenames in the template.
- No `set.seed()` in the template: `ps_match(seed = SEED)` sets and restores the stream.
- Caliper: `CALIPER_SD <- 0.2` (logit) default; `CALIPER <- 0.1` with `CALIPER_SD <- NULL` reproduces the legacy
  probability-scale match. Both set or neither set stops. Cite Austin PC, *Pharm Stat* 2011;10(2):150–161, doi:10.1002/pst.433.
- `ESTIMAND <- "ATT"` default; `"ATE"` (stabilised) and `"ATC"` accepted.
- Output columns: `match` (0/1), `pair_id` (`NA` when unmatched), `weight`, `ps` (the joined score).
- Registered name `match_set`; file `match_set.rds` in `hvtiRutilities::study_dir("datasets", root)`.
- Tables and figures show counts only, never identifiers.
- Roxygen is markdown; write `%` bare.
- Run tests with `_R_CHECK_LIMIT_CORES_=TRUE`. Never `git add -A` (failing runs write `tests/testthat/_problems/`).
- Template renders that touch Quarto use a private library: `R CMD INSTALL -l <lib> .` then `R_LIBS=<lib>`.
- News: one fragment `news/feat-cm-match.md`. No `Version:` or `NEWS.md` edit.
- Work in the worktree `../hvtiRtemplates-cm-match`, branch `feat/cm-match` cut from `docs/cm-match-design`.
- Superseded during execution: the hvtiRpropensity floor is 0.2.3, as DESCRIPTION has it; 0.2.4 added nothing this job calls.

---

### Task 1: `.register_reviewed()`, the review gate

**Files:**
- Create: `R/register-reviewed.R`
- Test: `tests/testthat/test-register-reviewed.R`

**Interfaces:**
- Produces: `.register_reviewed(file, dataset, in_path, partial, checks_missing, sha256, root, parents = NULL)`
  → character(1), the registration step for the report. Stops with a message starting `"register: "`.

- [ ] **Step 1: Confirm the hvtiRutilities API.** Run
  `Rscript -e 'tools::Rd2txt(utils:::.getHelpFile(help("update_manifest", package = "hvtiRutilities")))'`
  and the same for `register_data`. Confirm `update_manifest(dataset = )` returns a data frame with `action` and
  `detail`, and how `parents` is written (a character vector of dataset names is assumed below). If either differs,
  change the code in Step 3 to the installed API and note it in the commit message.

  Also read where a report lands: `bd` searches beside the job **and** the project's `output-dir`
  (`bd.qmd`, the `.draft_dirs` block), and `render_job()` keeps the last report since #662. Search the same places;
  if `render_job()` writes elsewhere, add that directory and a test for it.

- [ ] **Step 2: Write the failing tests**

```r
# Each refusal is a separate test so a regression names the gate it broke.
reg_study <- function(.local_envir = parent.frame()) {
  root <- tempfile("reg-study-")
  withr::defer(unlink(root, recursive = TRUE), envir = .local_envir)
  suppressMessages(hvtiRutilities::study_setup(root, study = "Synthetic", study_tracker_id = 42L, renv = FALSE))
  d <- data.frame(ccfid = 1:4, x = c(1, 2, 3, 4))
  utils::write.csv(d, file.path(root, "00_datasets", "built.csv"), row.names = FALSE)
  suppressMessages(hvtiRutilities::register_data(root = root, file = "built.csv", role = "study"))
  f <- file.path(hvtiRutilities::study_dir("datasets", root), "match_set.rds")
  saveRDS(transform(d, match = c(1L, 1L, 0L, 0L)), f)
  job <- file.path(root, "30_analyses", "cm.match.treatment.propensity.qmd")
  dir.create(dirname(job), showWarnings = FALSE)
  writeLines("", job)
  list(root = root, file = f, job = job, sha = digest::digest(f, algo = "sha256", file = TRUE))
}

reg_call <- function(s, ...) {
  args <- utils::modifyList(list(
    file = s$file, dataset = "match_set", in_path = s$job, partial = FALSE,
    checks_missing = character(), sha256 = s$sha, root = s$root, parents = "study"
  ), list(...))
  do.call(hvtiRtemplates:::.register_reviewed, args)
}

test_that("outside a Quarto render nothing is registered", {
  s <- reg_study()
  expect_error(reg_call(s, in_path = NULL), "^register: this is not a Quarto render")
})

test_that("a partial render registers nothing", {
  s <- reg_study()
  expect_error(reg_call(s, partial = TRUE), "^register: this render is partial")
})

test_that("a render whose checks did not all run registers nothing, naming them", {
  s <- reg_study()
  expect_error(reg_call(s, checks_missing = c("check-ids", "check-match")), "check-ids, check-match")
})

test_that("with no draft report beside the job nothing is registered", {
  s <- reg_study()
  expect_error(reg_call(s), "^register: no draft report was found")
})

test_that("a draft report naming other bytes registers nothing", {
  s <- reg_study()
  writeLines(paste("sha256", strrep("0", 64)), sub("[.]qmd$", ".html", s$job))
  expect_error(reg_call(s), "^register: the draft report names other bytes")
})

test_that("a file rewritten after the render registers nothing", {
  s <- reg_study()
  writeLines(s$sha, sub("[.]qmd$", ".html", s$job))
  saveRDS(data.frame(ccfid = 9L), s$file)
  expect_error(reg_call(s), "^register: the file changed after this render wrote it")
})

test_that("a reviewed file is registered once, then as a new version", {
  s <- reg_study()
  writeLines(s$sha, sub("[.]qmd$", ".html", s$job))
  expect_identical(suppressMessages(reg_call(s)), "Registered as the named dataset match_set")
  expect_true("match_set" %in% names(hvtiRutilities::study_config(s$root, require_data = FALSE)$additional_datasets))
  expect_identical(suppressMessages(reg_call(s)), "Unchanged since the version registered: nothing to do")
})
```

- [ ] **Step 3: Run to see them fail**

Run: `_R_CHECK_LIMIT_CORES_=TRUE Rscript -e 'devtools::test(filter = "register-reviewed")'`
Expected: FAIL, `.register_reviewed` not found.

- [ ] **Step 4: Write the function**

```r
#' Register a job's output only after a draft of it was read
#'
#' The review gate `bd` applies to the study dataset, for a named dataset a job
#' writes. A draft render writes the file and prints its SHA-256 in its report;
#' a registering render registers the file only when a report beside the job
#' names those bytes, so what is registered is what someone read.
#'
#' @param file Path of the file the render wrote.
#' @param dataset The named dataset to register it as.
#' @param in_path The job file, `knitr::current_input(dir = TRUE)`; `NULL` outside a render.
#' @param partial `TRUE` when a chunk was skipped or `stop_here()` was set.
#' @param checks_missing Labels of check chunks that did not run.
#' @param sha256 The SHA-256 the render recorded when it wrote `file`.
#' @param root The study root.
#' @param parents Datasets this one derives from, recorded at first registration.
#' @return The registration step, one line for the report.
#' @noRd
.register_reviewed <- function(file, dataset, in_path, partial, checks_missing, sha256, root, parents = NULL) {
  stop_reg <- function(...) stop("register: ", ..., call. = FALSE)
  if (is.null(in_path)) {
    stop_reg("this is not a Quarto render, and running chunks by hand can leave a check out. ",
             "Render the job instead: with REGISTER <- FALSE first, then with REGISTER <- TRUE.")
  }
  if (isTRUE(partial)) {
    stop_reg("this render is partial (a chunk is skipped or stop_here() is set), so its checks did not all run. ",
             "Remove each skip and stop_here(), draft again, then register.")
  }
  if (length(checks_missing)) {
    stop_reg("these check chunks did not run: ", toString(checks_missing), ". Restore each, draft again, then register.")
  }
  reports <- list.files(dirname(in_path), pattern = "[.]html$", full.names = TRUE)
  if (!length(reports)) {
    stop_reg("no draft report was found beside this job. Render with REGISTER <- FALSE, read the report, ",
             "then render again with REGISTER <- TRUE.")
  }
  now <- digest::digest(file, algo = "sha256", file = TRUE)
  if (!identical(now, sha256)) {
    stop_reg("the file changed after this render wrote it, so it was not registered. Draft again, read it, then register.")
  }
  text <- unlist(lapply(reports, readLines, warn = FALSE))
  if (!any(grepl(now, text, fixed = TRUE))) {
    stop_reg("the draft report names other bytes than this render wrote (a draft and a registering render under ",
             "different R versions always differ, since saveRDS records the version). Render with REGISTER <- FALSE, ",
             "read the report, then render again with REGISTER <- TRUE.")
  }
  registered <- names(hvtiRutilities::study_config(root, require_data = FALSE)$additional_datasets)
  if (!dataset %in% registered) {
    hvtiRutilities::register_data(file = basename(file), dataset = dataset, role = "named", parents = parents, root = root)
    return(paste("Registered as the named dataset", dataset))
  }
  owd <- setwd(root)
  on.exit(setwd(owd), add = TRUE)
  update <- hvtiRutilities::update_manifest(dataset = dataset)
  switch(update$action[[1L]],
    registered = ,
    migrated = paste("Registered as a new version of", dataset),
    unchanged = "Unchanged since the version registered: nothing to do",
    stop_reg("update_manifest() registered nothing (", update$action[[1L]], "): ", update$detail[[1L]])
  )
}
```

`setwd()` is restored by `on.exit()`, as `bd` restores it; the Cookbook objects only to a change that outlives the call.

- [ ] **Step 5: Run the tests**

Run: `_R_CHECK_LIMIT_CORES_=TRUE Rscript -e 'devtools::test(filter = "register-reviewed")'`
Expected: PASS, 7 tests. If `additional_datasets` is not the config field name, read
`str(hvtiRutilities::study_config(root, require_data = FALSE), max.level = 1)` and use the field it shows.

- [ ] **Step 6: Mutation check.** Delete the `identical(now, sha256)` block, rerun: the "file changed" test must fail.
  Restore it.

- [ ] **Step 7: Lint and commit**

```bash
Rscript -e 'lintr::lint("R/register-reviewed.R"); lintr::lint("tests/testthat/test-register-reviewed.R")'
git add R/register-reviewed.R tests/testthat/test-register-reviewed.R
git commit -m "feat: .register_reviewed(), bd's draft-report review gate for a named dataset"
```

---

### Task 2: the template skeleton and the catalog

The roadmap check fails a ledger row that names an absent template and a template no row claims, so the file,
the two `cm` rows, `.lintr` and the README land together.

**Files:**
- Create: `inst/templates/30_analyses/cm-match.qmd`
- Modify: `inst/extdata/templates.json` (the `cm` row), `.lintr`, `inst/templates/README.md`
- Regenerate: `dev/specs/2026-08-29-template-conversion-roadmap.md` (generated section)
- Test: `tests/testthat/test-cm-match.R`

**Interfaces:**
- Produces: template chunks `setup`, `edit-study-choices`, `check-choices`; variables `SUBJECT`, `TYPE`,
  `MODEL_FILE`, `MODEL_SET`, `CALIPER_SD`, `CALIPER`, `SEED`, `ESTIMAND`, `TRIM`, `REGISTER`, and `.scale`
  (`"logit"` or `"probability"`).

- [ ] **Step 1: Write the failing tests**

```r
test_that("cm-match is an analyses template that add_job() scaffolds by its full name", {
  expect_true(file.exists(template_path("cm", "match")))
  root <- tempfile("cm-")
  withr::defer(unlink(root, recursive = TRUE))
  suppressMessages(hvtiRutilities::study_setup(root, study = "Synthetic", study_tracker_id = 42L, renv = FALSE))
  job <- add_job("cm", "treatment", "propensity", root = root, qualifier = "match")
  expect_match(basename(job), "^cm[.]match[.]treatment[.]propensity[.]qmd$")
  expect_error(template_path("cm"), "match")   # cm is qualified: naming none lists the choices
})

test_that("the caliper takes its scale from the one choice set, and refuses both or neither", {
  src <- readLines(template_path("cm", "match"), warn = FALSE)
  run <- function(sd, abs) {
    env <- new.env()
    env$CALIPER_SD <- sd
    env$CALIPER <- abs
    env$ESTIMAND <- "ATT"; env$TRIM <- NULL; env$SEED <- 1L; env$REGISTER <- FALSE
    eval(parse(text = lm_chunk(src, "check-choices")), envir = env)
    env$.scale
  }
  expect_identical(run(0.2, NULL), "logit")
  expect_identical(run(NULL, 0.1), "probability")
  expect_error(run(0.2, 0.1), "Set CALIPER_SD or CALIPER, not both")
  expect_error(run(NULL, NULL), "Set CALIPER_SD or CALIPER")
})

test_that("the template explains each decision it carries (spec 2.5)", {
  txt <- paste(readLines(template_path("cm", "match"), warn = FALSE), collapse = "\n")
  for (why in c("before any outcome model", "registered", "same question", "pair_id", "two groups",
                "Austin", "0.1", "probability scale")) {
    expect_match(txt, why, fixed = TRUE, info = why)
  }
})
```

- [ ] **Step 2: Run to see them fail**

Run: `_R_CHECK_LIMIT_CORES_=TRUE Rscript -e 'devtools::test(filter = "cm-match")'`
Expected: FAIL, template not found.

- [ ] **Step 3: Write the skeleton.** Copy `inst/templates/40_graphs/lp-mirror.qmd` lines 1–75 (YAML header through the
  `setup` chunk) and change: `title: "Propensity match"`; drop the `hvtiPlotR` and `ggplot2` attaches, the
  `hvtiPlotR` floor and `save_figure()`; raise the `hvtiRpropensity` floor to `"0.2.4"` (`caliper_sd` and `scale`)
  with its message. Replace the opening prose and add the choice and check chunks:

````markdown
Matches each treated patient to one control on the propensity score an
`lm-propensity_binary` job saved, adds inverse-probability weights, and writes
the cohort with three new columns: `match`, `pair_id` and `weight`.

The match is a job of its own because the balance table (`dc-stddiff`) and the
mirrored histogram (`lp-mirror`) need the matched set before any outcome model
runs. Made inside the outcome job, every balance check would wait on that model
or repeat the match. Here it runs once, and every job reads the same match.

The result is registered as the dataset `match_set`, so the jobs that read it
can render final reports: an unregistered file is read as a draft, and a final
render downstream refuses one. It is registered only after a draft has been
read (`REGISTER` below), so the match registered is the match someone checked.
Point `dc-stddiff` and `lp-mirror` at it with `DATASET <- "match_set"`,
`MATCH <- "match"` and `WEIGHT <- "weight"`. The set also carries `pair_id`,
because the outcome model must account for the pairing.

<!-- EDIT: scaffold this job with the subject and type of the
     lm-propensity_binary job it matches on, add_job("cm.match", subject, type),
     so it finds the saved score with no path to type. -->
````

```r
#| label: edit-study-choices
# Optional, and needs no edit: the saved score. NULL in MODEL_SET is this job's
# own set, where the score is when SUBJECT and TYPE match the
# lm-propensity_binary job's. Matching needs two groups, so only a binary
# propensity score is accepted; for an ordered or nominal treatment there is no
# pair to make, and a balancing-score job is the route.
MODEL_FILE <- "lm-propensity_binary.rds"
MODEL_SET <- NULL

# EDIT: the caliper, the widest score difference a pair may have. The group's
# usual caliper is 0.2 times the standard deviation of the logit of the
# propensity score (Austin PC, Pharm Stat 2011;10(2):150-161,
# doi:10.1002/pst.433), which CALIPER_SD <- 0.2 gives. Older jobs used an
# absolute 0.1 on the probability scale: to reproduce one, set CALIPER <- 0.1
# and CALIPER_SD <- NULL. Set one, never both. A wider caliper matches more
# patients and leaves more imbalance; the report shows both.
CALIPER_SD <- 0.2
CALIPER <- NULL

# EDIT: any whole number, written once and left alone. The match takes treated
# patients in a random order, so a different order can give different pairs;
# the seed makes this job's match the same every render.
SEED <- 20261130L

# EDIT: the question the weights answer. A 1:1 match estimates the effect on
# the treated, so "ATT" keeps the weighted and the matched analyses answering
# the same question. "ATE" asks what the effect would be had every patient
# been treated (its weights are stabilised); choose it only when that is the
# question the study asks.
ESTIMAND <- "ATT"

# EDIT: NULL, or a number below 0.5, such as 0.01. Trimming drops the patients
# with the most extreme scores from the weights, which changes the population
# the weighted estimate describes, so it is a reviewed choice. The report
# counts the weights trimmed.
TRIM <- NULL

# FALSE writes the matched set and registers nothing. Render with FALSE first and
# read the report, then set TRUE and render again: TRUE registers the file only
# if the draft report beside this job names its bytes.
REGISTER <- FALSE
```

```r
#| label: check-choices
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
if (!ESTIMAND %in% c("ATT", "ATE", "ATC")) stop("ESTIMAND must be \"ATT\", \"ATE\" or \"ATC\".", call. = FALSE)
if (!is.null(TRIM) && !(is.numeric(TRIM) && length(TRIM) == 1L && TRIM > 0 && TRIM < 0.5)) {
  stop("TRIM must be NULL or one number between 0 and 0.5.", call. = FALSE)
}
if (!is.logical(REGISTER) || length(REGISTER) != 1L || is.na(REGISTER)) stop("REGISTER must be TRUE or FALSE.", call. = FALSE)
```

  Add the `provenance` chunk from `lp-mirror.qmd` (its last chunk) with `mirror = ...` replaced by
  `match = list(model_file = MODEL_FILE, caliper = if (is.null(CALIPER)) CALIPER_SD else CALIPER, scale = .scale,
  seed = SEED, estimand = ESTIMAND, trim = TRIM)`.

- [ ] **Step 4: The catalog.** In `inst/extdata/templates.json` replace the `cm` row with two rows, copying every other
  field from the old row: `"qualifier": "match", "name": "Cox matching: the propensity match", "status": "in-flight",
  "spec": "dev/specs/2026-11-30-cm-match-design.md", "uses": ["hvtiRpropensity::ps_match", "hvtiRpropensity::ps_weight"],
  "description": "The 1:1 propensity match and its weights, registered as the dataset match_set that the balance and
  outcome jobs read."` and `"qualifier": "cox", "name": "Cox matching: the outcome model", "status": "queued"`, with
  `"upstream": ["cm-match"]`. Regenerate the roadmap section with the generator named at the top of the generated block
  in `dev/specs/2026-08-29-template-conversion-roadmap.md` (`grep -n "GENERATED" -A2` shows the command).

- [ ] **Step 5: `.lintr`.** Add a file key `"inst/templates/30_analyses/cm-match.qmd"` with the same linter list as the
  `lp-mirror.qmd` key.

- [ ] **Step 6: README.** Add a row to the templates table in `inst/templates/README.md`, next to the `lp-mirror` row:
  `` | `30_analyses/cm-match.qmd` | the 1:1 propensity match and its weights, registered as the dataset `match_set` | `30_analyses/` or `analyses/` | ``

- [ ] **Step 7: Run tests and guards**

```bash
_R_CHECK_LIMIT_CORES_=TRUE Rscript -e 'devtools::test(filter = "cm-match|roadmap|taxonomy|add-job")'
for s in spec flow roadmap; do python3 dev/specs/artifacts/check-$s-counts.py || echo "$s FAIL"; done
```
Expected: PASS; no FAIL. `test-add-job.R` asserts no study identifiers in any template.

- [ ] **Step 8: Commit**

```bash
git add inst/templates/30_analyses/cm-match.qmd inst/extdata/templates.json .lintr inst/templates/README.md \
  dev/specs/2026-08-29-template-conversion-roadmap.md tests/testthat/test-cm-match.R
git commit -m "feat(cm-match): the template skeleton, its study choices, and cm split into match and cox"
```

---

### Task 3: read the score, join it, match and weight

**Files:**
- Modify: `inst/templates/30_analyses/cm-match.qmd`
- Modify: `tests/testthat/helper-lm.R` (add `cm_fixture()`)
- Test: `tests/testthat/test-cm-match.R`

**Interfaces:**
- Consumes: Task 2's variables and `.scale`.
- Produces: chunks `model`, `tbl-data`, `join`, `match`, `weight`; objects `bundle`, `.meta`, `job_data`, `.id`,
  `d` (cohort with `ps`), `m` (`ps_match` object), `w` (`ps_weight` object), `matched_set` (the data frame to write).

- [ ] **Step 1: Read the bundle's metadata.** In R, build `lp_fixture()`'s study and run
  `names(readRDS(fit$env$MODEL_PATH)$meta)`. Note the names of the treated level and the predictor columns
  (`treated_level`, `predictors` or similar). Use them in Step 4 where `<treated>` and `<predictors>` appear; do not guess.

- [ ] **Step 2: Add the fixture** to `tests/testthat/helper-lm.R` after `lp_fixture()`:

```r
cm_fixture <- function(lines = character(), data = lp_data(), .local_envir = parent.frame()) {
  fit <- lm_render_fixture("propensity_binary", data = data, render = FALSE, .local_envir = .local_envir)
  job <- add_job("cm", "outcome", "analysis", root = fit$root, qualifier = "match")
  src <- gsub("EDIT:", "REVIEWED:", readLines(job, warn = FALSE), fixed = TRUE)
  for (line in lines) {
    key <- sub(" .*", "", line)
    src[grepl(paste0("^", key, " <- "), src)] <- line
  }
  writeLines(src, job)
  list(root = fit$root, job = job, bundle = fit$env$MODEL_PATH)
}
```

- [ ] **Step 3: Write the failing tests**

```r
test_that("the job matches on the saved score without refitting, and writes the three columns", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.4")
  s <- cm_fixture()
  testthat::local_mocked_bindings(
    ps_logistic = function(...) stop("cm-match refitted the model", call. = FALSE), .package = "hvtiRpropensity"
  )
  env <- lm_eval_job(s$job)
  out <- env$matched_set
  expect_identical(nrow(out), 120L)
  expect_true(all(c("match", "pair_id", "weight", "ps") %in% names(out)))
  expect_true(all(out$match %in% c(0L, 1L)))
  expect_true(all(is.na(out$pair_id[out$match == 0L])))
  expect_true(all(table(out$pair_id) == 2L))          # 1:1: every pair holds two patients
  expect_true(all(out$weight[out$match == 1L & out$treatment == "treated"] == 1))  # ATT: treated weigh 1
})

test_that("the same SEED gives the same pairs, and the session's random stream is left alone", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.4")
  s <- cm_fixture()
  set.seed(1)
  before <- .Random.seed
  a <- lm_eval_job(s$job)$matched_set
  expect_identical(.Random.seed, before)
  b <- lm_eval_job(s$job)$matched_set
  expect_identical(a$pair_id, b$pair_id)
})

test_that("ESTIMAND = ATE changes the weights; the default is ATT", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.4")
  att <- lm_eval_job(cm_fixture()$job)
  ate <- lm_eval_job(cm_fixture("ESTIMAND <- \"ATE\"")$job)
  expect_identical(att$ESTIMAND, "ATT")
  expect_false(isTRUE(all.equal(att$matched_set$weight, ate$matched_set$weight)))
})

test_that("a dataset that is not the scored cohort stops naming DATASET and ID", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.4")
  s <- cm_fixture()
  b <- readRDS(s$bundle)
  b$data[[b$meta$id_col]] <- paste0("x", seq_len(nrow(b$data)))
  saveRDS(b, s$bundle)
  expect_error(lm_eval_job(s$job), "not the cohort the scores came from")
})
```

  If the fixture's treatment column is not `treatment` with level `"treated"`, read `lp_data()` and use its names.

- [ ] **Step 4: Write the chunks.** Copy `lp-mirror.qmd`'s `model` and `tbl-data` chunks verbatim (labels `model`,
  `tbl-data`), changing in `model` only the column check: a matching weight is not needed here, so check
  `c(.meta$id_col, .meta$treatment_col, .meta$score_col)` and `inherits(bundle, "ps_logistic")`, with the message
  "The saved bundle is not a binary propensity model with its patients, treatment and score. Matching needs two groups:
  for an ordered or nominal treatment, use a balancing-score job. Otherwise rebuild it by rendering the
  lm-propensity_binary job with the current template." Then add:

```r
#| label: join
# The score is joined onto the cohort by a digest of the patient ID under the
# study key, the digest the bundle holds, so this job prints no identifier. The
# cohort keeps its identifiers: the matched set is a study dataset.
.id <- attr(job_data$record, "selection")$id
d <- job_data$data
.at <- match(hvtiRtemplates:::.bundle_ids(bundle, d[[.id]], .root), bundle$data[[.meta$id_col]], incomparables = NA)
if (sum(!is.na(.at)) < nrow(bundle$data) / 2) {
  stop("Only ", sum(!is.na(.at)), " of the ", nrow(bundle$data), " scored patients are in the data read: it is not ",
       "the cohort the scores came from, or its ID does not identify patients as the propensity job's did. ",
       "Check DATASET and ID in the lm-propensity_binary job.", call. = FALSE)
}
d$ps <- bundle$data[[.meta$score_col]][.at]
```

```r
#| label: match
# One control for each treated patient, the nearest within the caliper. A
# treated patient with no control that close stays unmatched and is counted.
# pair_id is kept because the outcome model must account for the pairing,
# by stratifying on the pair or with a robust variance.
m <- hvtiRpropensity::ps_match(
  d, treatment_col = .meta$treatment_col, score_col = "ps", id_col = .id,
  treated_level = .meta$<treated>, scale = .scale,
  caliper = if (.scale == "probability") CALIPER else NULL,
  caliper_sd = if (.scale == "logit") CALIPER_SD else NULL,
  covariate_cols = .meta$<predictors>, match_col = "match", seed = SEED
)
```

  `scale = "logit"` with a probability score: confirm from `?ps_match` whether `score_col` must already be on the
  logit scale when `scale = "logit"`. If it must, add `d$ps_logit <- stats::qlogis(d$ps)` and pass
  `score_col = "ps_logit"` for the logit case; the test in Step 3 that checks pairs still holds.

```r
#| label: weight
w <- hvtiRpropensity::ps_weight(
  m$data, treatment_col = .meta$treatment_col, score_col = "ps", estimand = ESTIMAND,
  trim = TRIM, weight_col = "weight", treated_level = .meta$<treated>, id_col = .id,
  covariate_cols = .meta$<predictors>
)
matched_set <- w$data
matched_set$match <- as.integer(matched_set$match)
```

- [ ] **Step 5: Run the tests.** `_R_CHECK_LIMIT_CORES_=TRUE Rscript -e 'devtools::test(filter = "cm-match")'` → PASS.

- [ ] **Step 6: Mutation check.** Change `seed = SEED` to `seed = NULL`: the SEED test must fail. Restore.

- [ ] **Step 7: Commit**

```bash
git add inst/templates/30_analyses/cm-match.qmd tests/testthat/helper-lm.R tests/testthat/test-cm-match.R
git commit -m "feat(cm-match): join the saved score by ID digest, match 1:1 and weight"
```

---

### Task 4: the report, the loud failures, the write

**Files:**
- Modify: `inst/templates/30_analyses/cm-match.qmd`
- Test: `tests/testthat/test-cm-match.R`

**Interfaces:**
- Consumes: `m`, `w`, `matched_set`, `d`.
- Produces: chunks `check-match`, `tbl-match-counts`, `tbl-balance`, `write`; objects `.out` (file path),
  `.out_sha256`, `.checks_ran`, `.checks_required <- c("check-match")`.

- [ ] **Step 1: Write the failing tests**

```r
test_that("no matched patient stops; more than half the treated unmatched warns naming the caliper", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.4")
  expect_error(lm_eval_job(cm_fixture("CALIPER_SD <- 1e-9")$job), "No treated patient was matched")
  expect_warning(lm_eval_job(cm_fixture("CALIPER_SD <- 0.005")$job), "caliper")
})

test_that("the counts table holds counts only, and the file is written with its SHA-256 printed", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.4")
  s <- cm_fixture()
  env <- lm_eval_job(s$job)
  expect_true(file.exists(env$.out))
  expect_identical(basename(env$.out), "match_set.rds")
  expect_identical(env$.out_sha256, digest::digest(env$.out, algo = "sha256", file = TRUE))
  expect_false(any(as.character(lp_data()$ccfid) %in% unlist(env$match_counts)))
})
```

  Tune the two caliper values against the fixture so the first matches nobody and the second leaves more than half
  the treated unmatched; record the values you settle on in a comment in the test.

- [ ] **Step 2: Run to see them fail.**

- [ ] **Step 3: Write the chunks**

```r
#| label: check-match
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

```r
#| label: tbl-match-counts
#| tbl-cap: "The match: treated patients matched and unmatched, the caliper and the seed"
match_counts <- data.frame(
  item = c("Treated patients matched", "Treated patients unmatched", "Patients left out (no score or treatment)",
           "Caliper", "Scale", "Seed", "Weights", "Weights trimmed"),
  value = c(m$meta$n_matched, m$meta$n_unmatched, m$meta$n_excluded, signif(m$meta$caliper, 3), .scale, SEED,
            ESTIMAND, if (is.null(TRIM)) "none" else TRIM)
)
knitr::kable(match_counts, col.names = c("", ""))
```

```r
#| label: tbl-balance
#| tbl-cap: "Standardized differences before and after matching. The full table, with the weighted comparison, is dc-stddiff's"
.bal <- merge(m$tables$smd_before, m$tables$smd_after, by = "variable", suffixes = c("_before", "_after"))
knitr::kable(.bal, digits = 3, col.names = c("Variable", "Before", "Matched"))
```

```r
#| label: write
# saveRDS records the R version, so a draft and a registering render under
# different R versions write different bytes, and the registration refuses.
.out <- file.path(hvtiRutilities::study_dir("datasets", .root), "match_set.rds")
saveRDS(matched_set, .out)
.out_sha256 <- digest::digest(.out, algo = "sha256", file = TRUE)
cat("The matched set was written with SHA-256 ", .out_sha256, ".\n", sep = "")
```

  Give `write` the chunk option `#| results: asis` so the hash reaches the HTML report, which `.register_reviewed()` reads.

- [ ] **Step 4: Run the tests** → PASS. **Step 5: Commit**

```bash
git add inst/templates/30_analyses/cm-match.qmd tests/testthat/test-cm-match.R
git commit -m "feat(cm-match): report the match, fail loudly, write match_set.rds with its hash"
```

---

### Task 5: register

**Files:**
- Modify: `inst/templates/30_analyses/cm-match.qmd`
- Test: `tests/testthat/test-cm-match.R`

**Interfaces:**
- Consumes: `.register_reviewed()` (Task 1); `.out`, `.out_sha256`, `.checks_ran`, `.checks_required` (Task 4).

- [ ] **Step 1: Failing test**

```r
test_that("REGISTER = TRUE outside a render registers nothing", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.4")
  s <- cm_fixture("REGISTER <- TRUE")
  expect_error(lm_eval_job(s$job), "^register: this is not a Quarto render")
})
```

- [ ] **Step 2: The chunk**

```r
#| label: register
.register_step <- "Matched set written: nothing registered"
if (REGISTER) {
  .register_step <- hvtiRtemplates:::.register_reviewed(
    .out, "match_set", in_path = .in, partial = length(hvtiRtemplates:::.partial_state$points) > 0L,
    checks_missing = setdiff(.checks_required, .checks_ran), sha256 = .out_sha256, root = .root, parents = "study"
  )
}
cat("Registration: ", .register_step, ".\n", sep = "")
```

  With `#| results: asis`. Add `register = .register_step` to the provenance `match` list.

- [ ] **Step 3: Run** → PASS. **Step 4: Commit** `feat(cm-match): register the reviewed match as match_set`.

---

### Task 6: the readers, and the chain end to end

**Files:**
- Modify: `inst/templates/10_descriptive/dc-stddiff.qmd` (comments beside `MATCH`, `WEIGHT`, lines ~153–159)
- Modify: `inst/templates/40_graphs/lp-mirror.qmd` (comment beside `MATCH`, line ~96)
- Create: `tests/testthat/test-cm-match-chain.R`

- [ ] **Step 1: The comment lines.** In `dc-stddiff.qmd`, after the `MATCH <- NULL` comment add
  `# A cm-match job registers the match as the dataset "match_set": DATASET <- "match_set", MATCH <- "match".`
  and after the `WEIGHT` comment `# and WEIGHT <- "weight", the weights it chose (ESTIMAND in that job).`
  In `lp-mirror.qmd`, after the `MATCH` comment add
  `# A cm-match job registers its match as "match_set": DATASET <- "match_set", MATCH <- "match". The weighted`
  `# figure still draws the matching weights from the score bundle, not cm-match's weight column.`
  No code changes. Run their test files to confirm nothing moved:
  `devtools::test(filter = "dc-stddiff|lp-mirror")`.

- [ ] **Step 2: The chain test.** Pattern it on the sid→vt chain test (`git show b72b5a2 --stat` on
  `test/vt-sid-handoff` names the file) and on `lm_render_fixture(render = TRUE)`: in one study, render
  `lm-propensity_binary`, render `cm-match` twice (draft, then `REGISTER <- TRUE`), then render `dc-stddiff` with
  `DATASET <- "match_set"`, `GROUP` the treatment, `MATCH <- "match"`, `WEIGHT <- "weight"`, and `lp-mirror` with
  `DATASET <- "match_set"`, `MATCH <- "match"`. Assert: each render succeeds as **final**; `match_set` is in
  `study_config()$additional_datasets`; `lp-mirror`'s `lp-mirror-matched.png` exists. `skip_on_cran()` and
  `skip_if_not(quarto::quarto_available())` at the top.

- [ ] **Step 3: Run it against a private library**

```bash
lib=$(mktemp -d) && R CMD INSTALL -l "$lib" . >/dev/null && \
  R_LIBS="$lib" _R_CHECK_LIMIT_CORES_=TRUE NOT_CRAN=true Rscript -e 'devtools::test(filter = "cm-match-chain")'
```
Expected: PASS.

- [ ] **Step 4: Commit** `test(cm-match): lm-propensity_binary to cm-match to dc-stddiff and lp-mirror in one study`.

---

### Task 7: finish

- [ ] **Step 1: News fragment** `news/feat-cm-match.md`:

```markdown
* New template `cm-match` (`add_job("cm", subject, type, qualifier = "match")`): the 1:1 propensity match on a saved
  `lm-propensity_binary` score, with inverse-probability weights (ATT by default) and a pair identifier, registered as
  the dataset `match_set` once a draft has been read. `dc-stddiff` and `lp-mirror` read it with
  `DATASET <- "match_set"`. The `cm` prefix now carries two qualifiers, `match` and `cox`; `cox` is queued.
```

- [ ] **Step 2: Full gates**

```bash
Rscript -e 'devtools::document()'      # then restore the RoxygenNote pin if roxygen rewrote it
Rscript -e 'lintr::lint_package()'
_R_CHECK_LIMIT_CORES_=TRUE NOT_CRAN=true Rscript -e 'devtools::test()'
Rscript -e 'devtools::check()'
for s in spec flow roadmap; do python3 dev/specs/artifacts/check-$s-counts.py || echo "$s FAIL"; done
```
Expected: tests pass with only the known rf warnings; check 0/0/0; lint clean; no FAIL. Run the US-spelling script
if the repo has one (`ls dev/*spell*`).

- [ ] **Step 3:** Run `/code-review` locally; fix what it confirms. **Step 4:** Commit the fragment and any `man/`
  change; push; open the PR against `main`, saying the local review stood in for Copilot.

## Follow-ups (not this plan)

- `cm-cox`: its own spec, reading `match_set` and `pair_id`.
- Move `bd` onto `.register_reviewed()` so the gate lives in one place.
- `rp`, the other outstanding `propensity-matching` member.
