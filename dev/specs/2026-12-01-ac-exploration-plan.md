# ac Exploration and `ac_data` Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `ac` reads its cohort into `ac_data`, `km_figure()` draws any data and grouping, and an
Exploration section after the standard figures holds three starter Kaplan-Meier chunks.

**Architecture:** All template changes are in `inst/templates/20_distributions/ac.qmd`. Tests run
the template chunk by chunk through `tests/testthat/helper-hazard.R`'s `hazard_run()`. Spec:
`dev/specs/2026-12-01-ac-exploration-design.md`.

**Tech Stack:** R, Quarto, testthat 3e, hvtiPlotR, ggplot2.

## Global Constraints

- Branch `feat/ac-exploration`; never push to `main`.
- Only `ac.qmd` renames `d`. Every other template keeps `d`.
- `.d_read` and the local `dd` in `km_figure()` keep their names.
- Exploration chunks call no `save_figure()` and no `hvtiRtemplates:::.record_exhibit()`.
- Lines at most 135 characters; `lintr::lint_package()` clean.
- `news/feat-ac-exploration.md` fragment; no `Version:` bump, no `NEWS.md` edit.
- Run the full `devtools::test()` before the PR. Render tests use a private library:
  `R CMD INSTALL -l <lib>` and `R_LIBS=<lib>`.
- Never `git add -A`: failing runs write `tests/testthat/_problems/`.

---

### Task 1: Rename `d` to `ac_data` in `ac.qmd` and its tests

**Files:**
- Modify: `inst/templates/20_distributions/ac.qmd`: every `d` that names the cohort (lines 325,
  331-332, 359-360, 444-447, 462, 555-560, 576, 592, 606, 630-654, 1006-1008, and the reads
  inside `km_figure()` at 784, 791 and 898; Task 2 turns those three into `data`, so rename
  them to `ac_data` here)
- Modify: `tests/testthat/test-ac-template.R`, `tests/testthat/test-identifiability.R`,
  `tests/testthat/test-template-data-routes.R`

**Interfaces:**
- Produces: the global `ac_data` (data frame) in an `ac` run env, used by Tasks 2-3.

- [ ] **Step 1: Write the failing guard test** at the end of `test-ac-template.R`:

```r
test_that("ac names its cohort ac_data, not d", {
  src <- readLines(hazard_template("ac"), warn = FALSE)
  # A bare d, assigned or read, would bring back the name analysts cannot trust at the console.
  expect_false(any(grepl("(^|[^.A-Za-z0-9_])d(\\$|\\[\\[| <- )", src)), info = "a bare d in ac.qmd")
  expect_true(any(grepl("^ac_data <- job_data\\$data$", src)))
})
```

- [ ] **Step 2: Run it, expect FAIL**

Run: `Rscript -e 'devtools::load_all(); testthat::test_file("tests/testthat/test-ac-template.R")' 2>&1 | grep -E "FAIL|names its cohort"`
Expected: the new test fails on the first expectation.

- [ ] **Step 3: Rename in the template.** Replace `d <- job_data$data` with:

```r
# The cohort is ac_data, not d: the name stays put when chunks from another job run in
# the same R session, so the console can always ask of it, e.g.
# table(ac_data$female, ac_data[[EVENT]]).
ac_data <- job_data$data
```

Then rename every remaining cohort `d` (including `d[[TIME]]`, `.d_read <- ... else d`, and the
commented derive example, `#   ac_data$lvef_grp <- 3` and its siblings). Do not touch `.d_read`,
`dd`, or words such as `data` or `id`. Check with:

Run: `grep -nE '(^|[^.A-Za-z0-9_])d(\$|\[\[| <- |,|\))' inst/templates/20_distributions/ac.qmd`
Expected: no output.

- [ ] **Step 4: Rename in tests.**
  - `test-ac-template.R`: rename the file's helper `ac_data <- function()` to
    `ac_cohort <- function()` (and its callers), so it is not mistaken for the env's data;
    then every `env$d` becomes `env$ac_data`.
  - `test-identifiability.R:181`: `env$d$age[[50L]]` becomes `env$ac_data$age[[50L]]`
    if that test runs `ac`; if it runs another template, leave it.
  - `test-template-data-routes.R`: add near the top

```r
# The name a template reads its data into. ac moved to <prefix>_data first (2026-12-01);
# the rest still use d until the family follows.
data_name <- function(template) if (basename(template) == "ac.qmd") "ac_data" else "d"
```

    and replace `env$d` at lines 72, 135 and 217 with `env[[data_name(template)]]`. Lines
    303-307 loop over `10_descriptive` only; leave them.

- [ ] **Step 5: Run, expect PASS**

Run: `Rscript -e 'devtools::load_all(); for (f in c("ac-template","identifiability","template-data-routes")) testthat::test_file(file.path("tests/testthat", paste0("test-", f, ".R")))' 2>&1 | grep -E "FAIL [0-9]+"`
Expected: `FAIL 0` in each summary.

- [ ] **Step 6: Commit**

```bash
git add inst/templates/20_distributions/ac.qmd tests/testthat/test-ac-template.R tests/testthat/test-identifiability.R tests/testthat/test-template-data-routes.R
git commit -m "ac: read the cohort into ac_data, not d"
```

### Task 2: `km_figure(strata = NULL, data = ac_data)`

**Files:**
- Modify: `inst/templates/20_distributions/ac.qmd` (`km_figure` definition, near line 783)
- Test: `tests/testthat/test-ac-template.R`

**Interfaces:**
- Consumes: `ac_data`, `strata_fits`, `plot_max`, `TIME`, `EVENT`, `CLEVEL`.
- Produces: `km_figure(strata = NULL, data = ac_data)`, returning the same patchwork as now;
  `[[1]]` is the curve.

- [ ] **Step 1: Write the failing test**

```r
test_that("km_figure draws the data it is given, and a grouping STRATA does not name", {
  skip_ac()
  env <- ac_run(ac_cohort(), list(STRATA = NULL))
  sub <- env$ac_data[env$ac_data$age >= stats::median(env$ac_data$age), ]
  sub$older <- ifelse(sub$age >= stats::quantile(sub$age, 0.75), "top", "rest")
  # A subset changes the curve: the function reads data, not the job's cohort.
  whole <- built_layers(env$km_figure()[[1]])$GeomLine
  part <- built_layers(env$km_figure(data = sub)[[1]])$GeomLine
  expect_false(identical(whole$y, part$y))
  # A grouping made here, absent from strata_fits, still draws, one curve per level.
  layers <- built_layers(env$km_figure("older", data = sub)[[1]])
  expect_setequal(unique(layers$GeomLine$group), 1:2)
  # Without data the figure is the job's own.
  expect_identical(built_layers(env$km_figure()[[1]])$GeomLine,
                   built_layers(env$km_figure(data = env$ac_data)[[1]])$GeomLine)
})
```

- [ ] **Step 2: Run, expect FAIL** with `unused argument (data = sub)`.

- [ ] **Step 3: Implement.** The head of `km_figure` becomes:

```r
km_figure <- function(strata = NULL, data = ac_data) {
  dd <- data[hvtiRtemplates::life_table_keep(data, TIME, EVENT, strata), , drop = FALSE]
  dd[[EVENT]] <- as.numeric(dd[[EVENT]])
  # The strata in the order the tables list them; a grouping made in Exploration has
  # no table above, so its own life table gives the order.
  if (!is.null(strata)) {
    .fit <- if (!is.null(strata_fits[[strata]])) strata_fits[[strata]] else
      hvtiRtemplates::life_table(data, TIME, EVENT, strata_col = strata, conf_level = CLEVEL)
    dd[[strata]] <- factor(as.character(dd[[strata]]), levels = attr(.fit, "counts")$stratum)
  }
```

and the two remaining cohort reads inside the function, `life_table_at(ac_data, ...)` for
`risk` and for `ci`, become `life_table_at(data, ...)`.

- [ ] **Step 4: Run, expect PASS**, with the whole file at `FAIL 0`.

- [ ] **Step 5: Mutation check.** Temporarily point the `dd` and `risk` reads back at
  `ac_data`; rerun; the first expectation must go red. Restore.

- [ ] **Step 6: Commit**

```bash
git add inst/templates/20_distributions/ac.qmd tests/testthat/test-ac-template.R
git commit -m "ac: km_figure() takes the data it draws"
```

### Task 3: The Exploration section and the WHERE comment

**Files:**
- Modify: `inst/templates/20_distributions/ac.qmd` (after the `km-strata-figures` chunk, before
  `methods`; the WHERE comment near line 135)
- Test: `tests/testthat/test-ac-template.R`

- [ ] **Step 1: Write the failing test**

```r
test_that("ac's Exploration chunks run and save nothing", {
  skip_ac()
  env <- ac_run(ac_cohort())
  before <- list.files(env$.root, recursive = TRUE)
  utils::capture.output(hazard_run("ac", c(rbind(paste0("explore-", 1:3), paste0("tbl-explore-", 1:3))), env))
  expect_identical(list.files(env$.root, recursive = TRUE), before)
  src <- readLines(hazard_template("ac"), warn = FALSE)
  from <- grep("^## Exploration", src)
  expect_length(from, 1L)
  to <- grep("#\\| label: methods", src)
  expect_false(any(grepl("save_figure\\(|record_exhibit\\(", src[from:to])))
})
```

- [ ] **Step 2: Run, expect FAIL** with `chunk 'explore-1' found 0 times`.

- [ ] **Step 3: Add the section** after `km-strata-figures`:

````markdown
## Exploration

::: {.callout-note}
## Not part of the standard analysis
The curves below are a place to look at the data: a subgroup, a grouping the study
choices do not name, a cutpoint to try. They render with the report and are saved
nowhere, so none can reach a manuscript without a decision. Leave one out of the
report with `#| eval: false`, or delete it. A subgroup you will report gets its own
job, with its WHERE; ask the questions here first.
:::

```{r}
#| label: explore-1
#| fig-height: 7.5
# EDIT: the rows to look at; ac_data is the job's cohort, after WHERE and Derived strata.
.x <- ac_data
# EDIT: a grouping column, made here if the data lacks it, or NULL for one curve:
#   .x$older <- ifelse(.x$age >= 70, "70 and older", "under 70"); .by <- "older"
.by <- NULL
km_figure(.by, data = .x)
```

```{r}
#| label: tbl-explore-1
# The horizons for the curve above, read from the same life table.
as_percent(hvtiRtemplates::life_table_at(.x, TIME, EVENT, times = grid, labels = labs,
                                         strata_col = .by, conf_level = CLEVEL))
```
````

Repeat the pair as `explore-2`/`tbl-explore-2` and `explore-3`/`tbl-explore-3`, identical apart
from the labels. Then extend the WHERE comment:

```r
# WHERE applies to the whole job, every table and figure. To report a subgroup
# beside the whole cohort, add a second job named for it, such as subject
# "cabg", and give that job the WHERE. For a quick look at a subgroup, use the
# Exploration section at the end instead.
```

- [ ] **Step 4: Run, expect PASS**, with the whole file at `FAIL 0`.

- [ ] **Step 5: Lint**

Run: `Rscript -e 'print(lintr::lint("inst/templates/20_distributions/ac.qmd"))'`
Expected: no lints.

- [ ] **Step 6: Commit**

```bash
git add inst/templates/20_distributions/ac.qmd tests/testthat/test-ac-template.R
git commit -m "ac: an Exploration section after the standard figures"
```

### Task 4: Records, upgrade check, full suite, render

**Files:**
- Create: `news/feat-ac-exploration.md`
- Modify: `inst/templates/README.md` (the `ac` entry)

- [ ] **Step 1: NEWS fragment**

```markdown
* The `ac` template reads its cohort into `ac_data` rather than `d`, so the name stays put
  when another job's chunks run in the same session and a console crosstab can rely on it.
  `km_figure()` takes the data it draws, and a new Exploration section after the figures
  holds three starter Kaplan-Meier chunks for a subgroup or a grouping the study choices do
  not name; they render and save nothing. Upgrading an `ac` job may conflict where the study
  edited a line that read `d`: rename `d` to `ac_data` there.
```

- [ ] **Step 2: README.** Add a sentence to the `ac` entry: the cohort is `ac_data`, and the
  Exploration section is for curves that are not part of the standard analysis.

- [ ] **Step 3: Upgrade check.** In a temp dir, scaffold an `ac` job from the latest released
  `ac` text in `inst/extdata/template-history.rds`, edit its `derive` chunk (`d$x <- 1`), and run
  `upgrade_job()` on it. Record in the PR body what the analyst sees (conflict markers or a
  clean merge). No code change expected.

- [ ] **Step 4: Full suite and lint**

Run: `Rscript -e 'devtools::document(); devtools::test()' 2>&1 | tail -5` and
`Rscript -e 'lintr::lint_package()'`
Expected: `FAIL 0`; no lints; `git status` shows no `man/` or `NAMESPACE` change.

- [ ] **Step 5: Render once** against a private library with the synthetic study the render
  tests use; check the Exploration heading appears once, after the stratified figures, and the
  "About this run" block does not sit under it in the table of contents. If it does, move the
  section after `provenance`.

- [ ] **Step 6: Commit and PR**

```bash
git add news/feat-ac-exploration.md inst/templates/README.md
git commit -m "ac: NEWS and README for ac_data and Exploration"
```

Run the local `/code-review` before opening the PR, and say in the body that it stood in for
the Copilot review.
