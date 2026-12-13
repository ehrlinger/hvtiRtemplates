# Reader guidance notes: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a switchable "How to read this" note after every figure and table in `rhf-fit` and `rhf-explain`,
with `show_guide()`, the `report_guide` study key and a coverage test that later families reuse.

**Architecture:** `show_guide(root)` decides from `_study.yml`'s `report_guide` and `HVTI_TEMPLATE_STRICT`.
`.job_setup()` returns that decision as `.job$show_guide`. Each note is a knitr `asis` chunk,
`echo = .job$show_guide`, holding a collapsed Quarto callout, so a final render drops the text entirely. A test
parses each guided template and fails on a figure or table with no complete note.

**Tech Stack:** R, knitr `asis` engine, Quarto callouts, testthat 3e, yaml.

Spec: `dev/specs/2026-12-12-report-guide-design.md`.

## Global Constraints

- Branch `feat/report-guide`; never push to `main`; one PR against `main`.
- No `Version:` bump, no `NEWS.md` edit, no template-history rebuild. The release note is `news/feat-report-guide.md`.
- Lines at most 135 characters (`.lintr`).
- Roxygen is markdown; write `%` bare.
- Templates carry no study identifiers: no study name, `/studies/` path or built-dataset filename in a note.
- A note must not contain the marker word that `.job_setup()` counts (`EDIT` followed by a colon).
- No em-dashes in anything written (a hook refuses them); en dash for ranges is fine.
- Prose in the notes follows the house voice (`ehrlinger-writing` skill): plain, specific, says why.
- Definition of done (`AGENTS.md`): `devtools::test()` passes, `devtools::check()` 0/0/0, `devtools::document()`
  run with `man/` and `NAMESPACE` committed.
- Runs here are local package work under `~/Documents/GitHub`, allowed on the Mac. Nothing touches a study share.

---

### Task 1: `show_guide()`

**Files:**
- Create: `R/show-guide.R`
- Create: `tests/testthat/test-show-guide.R`
- Modify (generated): `NAMESPACE`, `man/show_guide.Rd`

**Interfaces:**
- Consumes: `.strict_render()` in `R/partial-render.R` (returns `TRUE` unless `HVTI_TEMPLATE_STRICT` is unset, `""`,
  `"0"`, `"false"` or `"no"`).
- Produces: exported `show_guide(root)`, `root` a single path, returns `TRUE` or `FALSE`; stops on a bad value.

- [ ] **Step 1: Write the failing tests**

`tests/testthat/test-show-guide.R`:

```r
# show_guide() decides whether a job's "How to read this" notes appear. The
# design is dev/specs/2026-12-12-report-guide-design.md.

guide_root <- function(lines = NULL, .local_envir = parent.frame()) {
  root <- withr::local_tempdir(.local_envir = .local_envir)
  writeLines(c("study_name: synthetic", lines), file.path(root, "_study.yml"))
  root
}

test_that("draft, and no key at all, follow the render: shown in a draft, dropped in a final render", {
  for (lines in list(NULL, "report_guide: draft")) {
    root <- guide_root(lines)
    withr::with_envvar(c(HVTI_TEMPLATE_STRICT = NA), expect_true(show_guide(root)))
    withr::with_envvar(c(HVTI_TEMPLATE_STRICT = "1"), expect_false(show_guide(root)))
    withr::with_envvar(c(HVTI_TEMPLATE_STRICT = "false"), expect_true(show_guide(root)))
  }
})

test_that("always and never override the render", {
  always <- guide_root("report_guide: always")
  never <- guide_root("report_guide: never")
  for (strict in c(NA, "1")) {
    withr::with_envvar(c(HVTI_TEMPLATE_STRICT = strict), {
      expect_true(show_guide(always))
      expect_false(show_guide(never))
    })
  }
})

test_that("a value other than draft, always or never stops and names the three", {
  expect_error(show_guide(guide_root("report_guide: sometimes")), "draft, always or never")
  # YAML reads a bare no as FALSE; that is not one of the three either.
  expect_error(show_guide(guide_root("report_guide: no")), "draft, always or never")
  expect_error(show_guide(guide_root(c("report_guide:", "  - draft", "  - never"))), "draft, always or never")
})

test_that("a root with no _study.yml gets the draft default", {
  root <- withr::local_tempdir()
  withr::with_envvar(c(HVTI_TEMPLATE_STRICT = NA), expect_true(show_guide(root)))
  withr::with_envvar(c(HVTI_TEMPLATE_STRICT = "1"), expect_false(show_guide(root)))
})

test_that("root must be one path", {
  expect_error(show_guide(c("a", "b")), "one path")
  expect_error(show_guide(NA_character_), "one path")
  expect_error(show_guide(1), "one path")
})
```

- [ ] **Step 2: Run them to confirm they fail**

Run: `Rscript -e 'devtools::load_all(); testthat::test_file("tests/testthat/test-show-guide.R")'`
Expected: FAIL, `could not find function "show_guide"`.

- [ ] **Step 3: Implement**

`R/show-guide.R`:

```r
#' Show the reading notes in a job's report
#'
#' @description
#' Decides whether the "How to read this" notes that follow each figure and
#' table appear in a job's report. A template reads the answer from its setup
#' chunk as `.job$show_guide` and uses it as the `echo` of each note's `asis`
#' chunk, so a note that is off is left out of the report, not hidden in it.
#'
#' @details
#' The study chooses with one key in `_study.yml`:
#'
#' * `report_guide: draft`, the default and what a study without the key gets:
#'   the notes appear in a draft and are left out of a final render
#'   ([render_job()] with `final = TRUE`, or any render with
#'   `HVTI_TEMPLATE_STRICT` set).
#' * `report_guide: always`: in every report, final ones included, for a study
#'   whose readers want them.
#' * `report_guide: never`: in none.
#'
#' The key is read from `_study.yml` directly, not through
#' [hvtiRutilities::study_config()], so the answer does not depend on the rest
#' of the file passing its checks.
#'
#' @param root The study root, the folder that holds `_study.yml`.
#' @return `TRUE` when the notes appear, `FALSE` when they do not. Any
#'   `report_guide` other than `draft`, `always` or `never` is an error.
#' @examples
#' root <- tempfile("study")
#' dir.create(root)
#' writeLines("report_guide: always", file.path(root, "_study.yml"))
#' show_guide(root)
#' unlink(root, recursive = TRUE)
#' @export
show_guide <- function(root) {
  if (!is.character(root) || length(root) != 1L || is.na(root)) {
    stop("show_guide(): `root` must be the study root, one path.", call. = FALSE)
  }
  file <- file.path(root, "_study.yml")
  mode <- if (file.exists(file)) yaml::read_yaml(file)$report_guide else NULL
  if (is.null(mode)) mode <- "draft"
  if (!is.character(mode) || length(mode) != 1L || !mode %in% c("draft", "always", "never")) {
    stop("show_guide(): report_guide in ", file, " must be draft, always or never, not ",
         paste(format(mode), collapse = ", "), ".", call. = FALSE)
  }
  switch(mode, draft = !.strict_render(), always = TRUE, never = FALSE)
}
```

- [ ] **Step 4: Document, then run the tests**

Run: `Rscript -e 'devtools::document(); devtools::load_all(); testthat::test_file("tests/testthat/test-show-guide.R")'`
Expected: `NAMESPACE` gains `export(show_guide)`, `man/show_guide.Rd` is written, all tests PASS.

- [ ] **Step 5: Commit**

```bash
git add R/show-guide.R tests/testthat/test-show-guide.R NAMESPACE man/show_guide.Rd
git commit -m "show_guide(): report_guide decides whether a job's reading notes appear"
```

### Task 2: `.job_setup()` returns `show_guide`, and an `asis` note obeys it

**Files:**
- Modify: `R/job-setup.R` (the `list(...)` that ends `.job_setup()`, line 79 at `79c0c2a`)
- Modify: `tests/testthat/test-job-setup.R` (the `expect_named()` in the first test)
- Create: `tests/testthat/test-guide-notes.R`

**Interfaces:**
- Consumes: `show_guide(root)` from Task 1.
- Produces: `.job$show_guide`, a single logical, in every job's setup result. Tasks 4 and 5 write
  `` ```{asis, echo = .job$show_guide} ``.

- [ ] **Step 1: Write the failing tests**

In `tests/testthat/test-job-setup.R`, change the first test's names check to:

```r
  expect_named(r$job, c("root", "set_path", "run", "notice", "progress", "show_guide"))
```

and add at the end of the file:

```r
test_that(".job_setup() returns show_guide(), on in a draft and off in a final render", {
  setup_fixture()
  withr::with_envvar(c(HVTI_TEMPLATE_STRICT = NA), expect_true(run_setup()$job$show_guide))
  withr::with_envvar(c(HVTI_TEMPLATE_STRICT = "1"), expect_false(run_setup()$job$show_guide))
})
```

`tests/testthat/test-guide-notes.R`:

```r
# A note is a knitr asis chunk whose echo is .job$show_guide. The asis engine
# writes its body when echo is TRUE and nothing when it is FALSE, so a final
# report carries no trace of the note. The design is
# dev/specs/2026-12-12-report-guide-design.md.

test_that("an asis note is written when show_guide is TRUE and left out when it is FALSE", {
  note <- c("```{asis, echo = .job$show_guide}",
            "::: {.callout-tip collapse=\"true\" title=\"How to read this\"}",
            "**Why it's here.** a-marker-only-the-note-has", ":::", "```")
  for (shown in c(TRUE, FALSE)) {
    env <- new.env()
    env$.job <- list(show_guide = shown)
    out <- knitr::knit(text = note, envir = env, quiet = TRUE)
    expect_identical(grepl("a-marker-only-the-note-has", out, fixed = TRUE), shown)
  }
})
```

- [ ] **Step 2: Run them to confirm the setup tests fail**

Run: `Rscript -e 'devtools::load_all(); testthat::test_file("tests/testthat/test-job-setup.R"); testthat::test_file("tests/testthat/test-guide-notes.R")'`
Expected: the two `.job_setup()` tests FAIL (no `show_guide` element). `test-guide-notes.R` PASSES already: it pins
knitr's behaviour, which the design depends on.

- [ ] **Step 3: Implement**

In `R/job-setup.R`, replace the last line of `.job_setup()`:

```r
  list(root = root, set_path = set_path, run = run, notice = knitr::asis_output(notice), progress = progress)
```

with:

```r
  # Whether the reading notes after each figure and table appear: each note's asis chunk takes this as its echo.
  list(root = root, set_path = set_path, run = run, notice = knitr::asis_output(notice), progress = progress,
       show_guide = show_guide(root))
```

- [ ] **Step 4: Run the tests**

Run: `Rscript -e 'devtools::load_all(); testthat::test_file("tests/testthat/test-job-setup.R"); testthat::test_file("tests/testthat/test-guide-notes.R")'`
Expected: all PASS.

- [ ] **Step 5: Commit**

```bash
git add R/job-setup.R tests/testthat/test-job-setup.R tests/testthat/test-guide-notes.R
git commit -m ".job_setup() returns show_guide, the echo of every reading note"
```

### Task 3: The coverage check

**Files:**
- Create: `tests/testthat/helper-guide.R`
- Modify: `tests/testthat/test-guide-notes.R`

**Interfaces:**
- Produces: `guide_note_gaps(lines)`, a character vector, one entry per figure or table chunk without a complete note,
  empty when every one has one; and `GUIDED_TEMPLATES`, a list of `c(prefix, qualifier)` pairs. Tasks 4 and 5 add to
  `GUIDED_TEMPLATES`.

- [ ] **Step 1: Write the failing tests**

Append to `tests/testthat/test-guide-notes.R`:

```r
test_that("guide_note_gaps() passes a figure followed by a complete note", {
  lines <- c("## A section", "```{r}", "#| label: fig-one", "plot(1)", "```", "",
             "Some prose may sit between them.", "",
             "```{asis, echo = .job$show_guide}",
             "::: {.callout-tip collapse=\"true\" title=\"How to read this\"}",
             "**Why it's here.** a", "", "**What to look for.** b", "", "**Warning signs.** c", ":::", "```")
  expect_identical(guide_note_gaps(lines), character())
})

test_that("guide_note_gaps() names a table with no note, a note past a heading, and a note missing a part", {
  no_note <- c("```{r}", "#| label: tbl-one", "1", "```", "```{r}", "#| label: other", "2", "```")
  expect_match(guide_note_gaps(no_note), "tbl-one")
  past_heading <- c("```{r}", "#| label: fig-one", "1", "```", "## Next",
                    "```{asis, echo = .job$show_guide}", "**Why it's here.** a", "**What to look for.** b",
                    "**Warning signs.** c", "```")
  expect_match(guide_note_gaps(past_heading), "fig-one")
  missing_part <- c("```{r}", "#| label: fig-one", "1", "```",
                    "```{asis, echo = .job$show_guide}", "**Why it's here.** a", "**Warning signs.** c", "```")
  expect_match(guide_note_gaps(missing_part), "What to look for")
  last_chunk <- c("```{r}", "#| label: fig-last", "1", "```")
  expect_match(guide_note_gaps(last_chunk), "fig-last")
})

test_that("every figure and table in a guided template has a complete note", {
  for (t in GUIDED_TEMPLATES) {
    path <- template_path(t[[1L]], qualifier = t[[2L]])
    expect_identical(guide_note_gaps(readLines(path, warn = FALSE)), character(), info = basename(path))
  }
})
```

- [ ] **Step 2: Run them to confirm they fail**

Run: `Rscript -e 'devtools::load_all(); testthat::test_file("tests/testthat/test-guide-notes.R")'`
Expected: FAIL, `could not find function "guide_note_gaps"`.

- [ ] **Step 3: Implement**

`tests/testthat/helper-guide.R`:

```r
# The coverage check for the reading notes (dev/specs/2026-12-12-report-guide-design.md).
# A template is added to GUIDED_TEMPLATES in the pull request that writes its notes.

GUIDED_TEMPLATES <- list()

GUIDE_PARTS <- c("**Why it's here.**", "**What to look for.**", "**Warning signs.**")

# One entry per figure or table chunk that is not followed, before the next
# chunk or heading, by an asis note with echo = .job$show_guide holding the three
# required parts. Empty when every one has its note.
guide_note_gaps <- function(lines) {
  starts <- grep("^```\\{", lines)
  fences <- grep("^```\\s*$", lines)
  ends <- vapply(starts, function(s) {
    e <- fences[fences > s]
    if (length(e)) e[[1L]] else length(lines)
  }, numeric(1L))
  labels <- vapply(seq_along(starts), function(i) {
    hit <- regmatches(lines[starts[[i]]:ends[[i]]],
                      regexpr("(?<=^#\\| label: )\\S+", lines[starts[[i]]:ends[[i]]], perl = TRUE))
    if (length(hit)) hit[[1L]] else NA_character_
  }, character(1L))
  gaps <- character()
  for (i in which(grepl("^(fig|tbl)-", labels))) {
    label <- labels[[i]]
    if (i == length(starts)) {
      gaps <- c(gaps, paste0(label, ": no note follows it"))
      next
    }
    between <- if (starts[[i + 1L]] - ends[[i]] > 1L) lines[(ends[[i]] + 1L):(starts[[i + 1L]] - 1L)] else character()
    if (any(grepl("^#{1,6} ", between))) {
      gaps <- c(gaps, paste0(label, ": a heading comes before its note"))
      next
    }
    if (!grepl("^```\\{asis, echo = \\.job\\$show_guide\\}\\s*$", lines[[starts[[i + 1L]]]])) {
      gaps <- c(gaps, paste0(label, ": the next chunk is not its note"))
      next
    }
    body <- lines[starts[[i + 1L]]:ends[[i + 1L]]]
    missing <- GUIDE_PARTS[!vapply(GUIDE_PARTS, function(p) any(grepl(p, body, fixed = TRUE)), logical(1L))]
    if (length(missing)) gaps <- c(gaps, paste0(label, ": its note lacks ", paste(missing, collapse = ", ")))
  }
  gaps
}
```

- [ ] **Step 4: Run the tests**

Run: `Rscript -e 'devtools::load_all(); testthat::test_file("tests/testthat/test-guide-notes.R")'`
Expected: all PASS. The template test passes vacuously while `GUIDED_TEMPLATES` is empty.

- [ ] **Step 5: Prove the check by mutation**

Temporarily change `GUIDE_PARTS`' second entry to `"**Not a real part.**"` and rerun. Expected: the first
`guide_note_gaps()` test FAILS. Revert.

- [ ] **Step 6: Commit**

```bash
git add tests/testthat/helper-guide.R tests/testthat/test-guide-notes.R
git commit -m "Test: every figure and table in a guided template has a complete reading note"
```

### Task 4: Notes in `rhf-fit`

**Files:**
- Modify: `inst/templates/30_analyses/rhf-fit.qmd` (after the chunks labelled `tbl-data`, `tbl-cohort`,
  `tbl-lookahead`, `fig-tuning`)
- Modify: `tests/testthat/helper-guide.R` (`GUIDED_TEMPLATES`)

**Interfaces:**
- Consumes: `.job$show_guide` (Task 2), `guide_note_gaps()` and `GUIDED_TEMPLATES` (Task 3).

- [ ] **Step 1: Opt the template in, and confirm the test fails**

In `tests/testthat/helper-guide.R`:

```r
GUIDED_TEMPLATES <- list(c("rhf", "fit"))
```

Run: `Rscript -e 'devtools::load_all(); testthat::test_file("tests/testthat/test-guide-notes.R")'`
Expected: FAIL listing `tbl-data`, `tbl-cohort`, `tbl-lookahead`, `fig-tuning`.

- [ ] **Step 2: Add the four notes**

Insert each note on the lines directly after the closing fence of its chunk, with one blank line before it. The
`repair` chunk sits between `tbl-cohort` and `tbl-lookahead`; the `tbl-cohort` note goes before `repair`, directly
after `tbl-cohort`.

After `tbl-data`:

````markdown
```{asis, echo = .job$show_guide}
::: {.callout-tip collapse="true" title="How to read this"}
**Why it's here.** It records which data this job read and how many rows and patients came through.

**What to look for.** Rows and patients that match the model this forest is compared with. If a HAZARD
or Cox model on the same dataset reports its rows, the counts here should agree with it, or differ by rows you can
name.

**Warning signs.** A count that differs from the comparison model with no reason you can give. Find the reason before
reading anything further down: every later number rests on these rows.
:::
```
````

After `tbl-cohort`:

````markdown
```{asis, echo = .job$show_guide}
::: {.callout-tip collapse="true" title="How to read this"}
**Why it's here.** A hazard forest needs clean counting-process rows: no overlaps, no interval of zero length, an event
only on a patient's last interval. This table counts what the checks found and what `REPAIR` changed.

**What to look for.** Nothing repaired, or a few rows, none of them carrying an event. Gaps between intervals are
allowed and only counted.

**Warning signs.** A repair that touches an event row, or many repairs. Those are problems in the dataset build, and
belong fixed there; a repair is a draft's, and a final render refuses it.
:::
```
````

After `tbl-lookahead`:

````markdown
```{asis, echo = .job$show_guide}
::: {.callout-tip collapse="true" title="How to read this"}
**Why it's here.** A predictor that changes on a patient's final interval may have been measured after the interval
began. If it was measured because the patient was deteriorating, the forest learns from the future, and the event
looks easier to predict than it is.

**What to look for.** Similar proportions among events and among the censored. Some change is expected when values
are carried forward and a new measurement starts the last interval.

**Warning signs.** Far more change among events than among the censored, above all in the predictors named above the
table. Check when those values became available before trusting the fit. `LOOKAHEAD = "reset"` grows the forest without those late
changes, as a sensitivity check beside this one, not as a correction.

**Method.** A final interval is the last row of a patient with more than one. It counts as changed when any predictor
differs from the row before. `LOOKAHEAD_INTERVAL`, when set, keeps only final intervals of about that length.
:::
```
````

After `fig-tuning`:

````markdown
```{asis, echo = .job$show_guide}
::: {.callout-tip collapse="true" title="How to read this"}
**Why it's here.** Tree size, the number of terminal nodes, is the setting a hazard forest is most sensitive to. This
figure is the evidence for the size the forest was grown at.

**What to look for.** A curve that falls to a clear minimum inside the range searched and rises or flattens after it.
The chosen size sits at the minimum.

**Warning signs.** A minimum at either end of the range. This template passes no bounds, and the upper end is limited by
the number of events, so a minimum there may mean a larger forest would do better. Set `TREESIZE` to a number by hand
and compare. A flat curve: tree size hardly matters here, and the forest may be finding little signal.

**Method.** `tune.treesize.rhf()` runs a golden-section search for the tree size, from a lower bound up to an upper
bound set by the number of events. It scores each size it tries by out-of-bag risk, the loss on the patients each tree
did not see. Lower is better. When `TREESIZE` is a number the search is skipped and this figure is not drawn.
:::
```
````

If `fig-tuning`'s chunk does not draw when `TREESIZE` is a number, its note still renders; that is expected.

- [ ] **Step 3: Run the tests**

Run: `Rscript -e 'devtools::load_all(); testthat::test_file("tests/testthat/test-guide-notes.R"); testthat::test_file("tests/testthat/test-rhf-templates.R"); testthat::test_file("tests/testthat/test-add-job.R")'`
Expected: all PASS (the rhf template tests run its chunks by label and skip the asis chunks; `test-add-job.R` scans
for study identifiers and marker words).

- [ ] **Step 4: Lint**

Run: `Rscript -e 'lintr::lint("inst/templates/30_analyses/rhf-fit.qmd")'`
Expected: no new lints.

- [ ] **Step 5: Commit**

```bash
git add inst/templates/30_analyses/rhf-fit.qmd tests/testthat/helper-guide.R
git commit -m "rhf-fit: a reading note after each table and the tuning figure"
```

### Task 5: Notes in `rhf-explain`

**Files:**
- Modify: `inst/templates/30_analyses/rhf-explain.qmd` (after `tbl-data`, `fig-auc-cumulative`, `fig-auc-incident`,
  `tbl-auc`, `fig-hazard`, `fig-chf`, `fig-importance`, `tbl-importance`, `tbl-pd-exposure`, `fig-partial`)
- Modify: `tests/testthat/helper-guide.R`

**Interfaces:**
- Consumes: as Task 4.

- [ ] **Step 1: Opt the template in, and confirm the test fails**

```r
GUIDED_TEMPLATES <- list(c("rhf", "fit"), c("rhf", "explain"))
```

Run: `Rscript -e 'devtools::load_all(); testthat::test_file("tests/testthat/test-guide-notes.R")'`
Expected: FAIL listing the ten labels above.

- [ ] **Step 2: Add the ten notes**

Each directly after its chunk's closing fence, with one blank line before it. Where the template already has a
caveat paragraph (hazard curves, importance, partial dependence), it stays where it is; the notes refer to it.

After `tbl-data`:

````markdown
```{asis, echo = .job$show_guide}
::: {.callout-tip collapse="true" title="How to read this"}
**Why it's here.** This job reads the forest the fit job saved; it grows nothing. The table shows which data it was grown on.

**What to look for.** The same identifier, selection and rows as the fit job's report.

**Warning signs.** Any difference from the fit job's report: the forest on disk is not the one you think it is.
Render the fit job again before reading on.
:::
```
````

After `fig-auc-cumulative`:

````markdown
```{asis, echo = .job$show_guide}
::: {.callout-tip collapse="true" title="How to read this"}
**Why it's here.** It shows how well the forest ranks the patients who have had the event by a time above those who
have not, across follow-up.

**What to look for.** A curve well above 0.5, chance, throughout. Cumulative AUC usually runs high, because by a late
time it compares patients who died long ago with those still alive.

**Warning signs.** A curve that falls late is usually noise from the few patients left at risk. It needs attention only
if the fall starts while many patients are still at risk.

**Method.** AUC(t) is the probability that a patient with the event by time t was given a higher predicted risk than
one without it. The cumulative version counts every event up to t.
:::
```
````

After `fig-auc-incident`:

````markdown
```{asis, echo = .job$show_guide}
::: {.callout-tip collapse="true" title="How to read this"}
**Why it's here.** It asks the sharper question: among the patients still at risk at time t, does the forest rank the
one who has the event then above the rest?

**What to look for.** A curve above 0.5, often below the cumulative one. It is the better guide to how useful the
forest is for a patient being followed now.

**Warning signs.** A curve near 0.5 over a stretch of follow-up: the forest cannot tell who is about to have the event
there, whatever the cumulative curve says. Values late in follow-up are noisy, as above.

**Method.** The incident version compares the patients with an event at t with those still at risk at t, rather than
counting every event up to t.
:::
```
````

After `tbl-auc`:

````markdown
```{asis, echo = .job$show_guide}
::: {.callout-tip collapse="true" title="How to read this"}
**Why it's here.** It averages each curve over follow-up into one number, for comparing forests.

**What to look for.** Values to set beside the curves, not in place of them. In one waitlist study (2,325 patients,
291 deaths) cumulative iAUC was about 0.92 and incident 0.78 to 0.83, depending on the seed and the predictors.

**Warning signs.** A difference between two forests smaller than the spread between seeds of one forest. In that
study the incident value of one forest moved by up to 0.03 with the seed alone. The spread between seeds of one forest
is found by re-running the fit job, and this job, with two or three fit `SEED` values, before preferring one forest to
another on this number.

**Method.** Uno's integrated AUC, weighted over follow-up. Not `iAUC.std`, which reads low when an AUC(t) is missing
(see the chunk's comment).
:::
```
````

After `fig-hazard`:

````markdown
```{asis, echo = .job$show_guide}
::: {.callout-tip collapse="true" title="How to read this"}
**Why it's here.** It shows what the forest predicts along each sampled patient's path through follow-up, as their
predictors change.

**What to look for.** Which patients' hazard rises, and when, against the others. A rise may follow a change in a
predictor on that patient's path.

**Warning signs.** Reading a height on this figure as an absolute risk. The paths are not calibrated; see the warning
below these figures.
:::
```
````

After `fig-chf`:

````markdown
```{asis, echo = .job$show_guide}
::: {.callout-tip collapse="true" title="How to read this"}
**Why it's here.** The same patients' paths, summed: the cumulative hazard each has gathered by each time.

**What to look for.** The order of the patients, and where their curves pull apart. Steep stretches are where the
forest puts the risk.

**Warning signs.** Turning a curve into a survival probability. The calibration warning below applies here too.
:::
```
````

After `fig-importance`:

````markdown
```{asis, echo = .job$show_guide}
::: {.callout-tip collapse="true" title="How to read this"}
**Why it's here.** It shows which predictors the forest relies on, and whether that changes over follow-up.

**What to look for.** A small top tier that stays near the top in every window. A predictor that matters early and
fades, or the reverse, is a finding about timing.

**Warning signs.** Reading the order below the first few predictors; it moves with the seed. Reading a missing value
as unimportant; see the note on NA below the table.

**Method.** VarPro importance. The forest's splits are turned into rules; for each predictor, the rules that split on
it are released, and the importance is how much the hazard estimate in those regions changes. It is computed
separately at each point of follow-up.
:::
```
````

After `tbl-importance`:

````markdown
```{asis, echo = .job$show_guide}
::: {.callout-tip collapse="true" title="How to read this"}
**Why it's here.** The numbers behind the figure, by predictor and point of follow-up, for a report or for comparing
renders.

**What to look for.** The same top tier as the figure, holding across seeds.

**Warning signs.** A ranking quoted from one seed. Before a ranking goes into a report, render with two or three
`SEED` values and keep what holds in all of them.
:::
```
````

After `tbl-pd-exposure`:

````markdown
```{asis, echo = .job$show_guide}
::: {.callout-tip collapse="true" title="How to read this"}
**Why it's here.** When `PD_VARS` is set, this table counts the forest's patients at risk, and their deaths, in each
importance window. That is an upper bound on what the sampled curve rests on: the curve uses only `PD_N` patients, and
`PD_MIN_RISK` drops a point of it when fewer of those are at risk.

**What to look for.** Enough deaths in each window for the curve there to mean something. A few dozen is a rough floor,
not a tested threshold, and it counts deaths, where `PD_MIN_RISK` counts patients at risk.

**Warning signs.** A window with few deaths. Its curve can take almost any shape; do not read it.
:::
```
````

After `fig-partial`:

````markdown
```{asis, echo = .job$show_guide}
::: {.callout-tip collapse="true" title="How to read this"}
**Why it's here.** When `PD_VARS` is set, it shows the shape of each named predictor's effect on the predicted hazard,
at several points of follow-up.

**What to look for.** The shape: flat, a threshold, or a steady rise or fall, and the window where it shows. A flat
stretch followed by a sharp rise is a threshold, which a single linear term in a parametric model will miss.

**Warning signs.** Shape at the ends of the grid, where few patients have such values. A predictor that is strongly
correlated with another in the forest: its curve can understate that predictor's effect, so drop one and refit
before calling an effect absent. Windows with few deaths (the table above).

**Method.** Each grid value is set on every interval of a sample of patients, the forest predicts their hazard, and
the predictions are averaged at each point of follow-up over the patients at risk there. The curve is marginal: it
says nothing about two predictors acting together.
:::
```
````

- [ ] **Step 3: Run the tests**

Run: `Rscript -e 'devtools::load_all(); testthat::test_file("tests/testthat/test-guide-notes.R"); testthat::test_file("tests/testthat/test-rhf-templates.R"); testthat::test_file("tests/testthat/test-add-job.R")'`
Expected: all PASS.

- [ ] **Step 4: Lint**

Run: `Rscript -e 'lintr::lint("inst/templates/30_analyses/rhf-explain.qmd")'`
Expected: no new lints.

- [ ] **Step 5: Commit**

```bash
git add inst/templates/30_analyses/rhf-explain.qmd tests/testthat/helper-guide.R
git commit -m "rhf-explain: a reading note after each figure and table"
```

### Task 6: A render in both modes, the README, the news fragment, and the gates

**Files:**
- Modify: `tests/testthat/test-guide-notes.R`
- Modify: `inst/templates/README.md`
- Create: `news/feat-report-guide.md`

**Interfaces:**
- Consumes: everything above.

- [ ] **Step 1: Write the render test**

Append to `tests/testthat/test-guide-notes.R`. It renders a minimal job through Quarto, so it carries `skip_on_cran()`
as the other end-to-end renders do:

```r
test_that("a Quarto render shows the note in a draft and leaves it out of a final render", {
  skip_on_cran()
  skip_if_not(nzchar(Sys.which("quarto")), "Quarto is not installed")
  root <- withr::local_tempdir()
  writeLines("study_name: synthetic", file.path(root, "_study.yml"))
  job <- file.path(root, "note.qmd")
  writeLines(c("---", "format: html", "---", "",
               "```{r}", ".job <- list(show_guide = hvtiRtemplates::show_guide(dirname(knitr::current_input(TRUE))))",
               "```", "",
               "```{asis, echo = .job$show_guide}",
               "::: {.callout-tip collapse=\"true\" title=\"How to read this\"}",
               "**Why it's here.** a-marker-only-the-note-has", ":::", "```"), job)
  for (strict in c(NA, "1")) {
    withr::with_envvar(c(HVTI_TEMPLATE_STRICT = strict), quarto::quarto_render(job, quiet = TRUE))
    html <- paste(readLines(file.path(root, "note.html"), warn = FALSE), collapse = "\n")
    expect_identical(grepl("a-marker-only-the-note-has", html, fixed = TRUE), is.na(strict), info = strict)
  }
})
```

- [ ] **Step 2: Run it**

Run: `Rscript -e 'devtools::load_all(); Sys.setenv(NOT_CRAN = "true"); testthat::test_file("tests/testthat/test-guide-notes.R")'`
Expected: PASS. If `quarto_render()` cannot find `hvtiRtemplates` because the package is not installed, run
`devtools::install()` first; the render's R loads the installed package, not `load_all()`.

- [ ] **Step 3: README section**

In `inst/templates/README.md`, add after the section "What every report says about its run" (keep its heading level):

```markdown
## Reading notes

Each figure and table in a guided template is followed by a collapsed note, "How to read this", in up to four parts:
why it is in the report, what to look for, the warning signs, and, for the machine learning figures, how it is
computed. The notes are in `rhf-fit` and `rhf-explain` so far; other families follow.

A study chooses when they appear with one key in `_study.yml`:

- `report_guide: draft`, the default: in drafts, left out of a final render.
- `report_guide: always`: in every report, for readers who want them in the final one too.
- `report_guide: never`: in none.

A note that is off is left out of the report, not hidden in it. Jobs scaffolded before the notes existed render as
before; a study gets them when it next scaffolds a job.
```

- [ ] **Step 4: News fragment**

`news/feat-report-guide.md`:

```markdown
* `rhf-fit` and `rhf-explain` follow each figure and table with a collapsed "How to read this" note: why it is
  there, what to look for, the warning signs, and how the figure is computed. A new `report_guide` key in
  `_study.yml` (`draft`, the default; `always`; `never`) chooses whether the notes appear, read by the new
  `show_guide()`; by default they appear in drafts and are left out of a final render.
```

- [ ] **Step 5: Run every gate**

```bash
Rscript -e 'devtools::document()'
git status --short man NAMESPACE
Rscript -e 'devtools::test()'
Rscript -e 'devtools::check()'
Rscript -e 'lintr::lint_package()'
python3 .github/scripts/news.py check
python3 dev/check-spec-counts.py 2>/dev/null || ls .github/scripts dev | grep -i count
```

Expected: `document()` changes nothing new; `test()` has no failures; `check()` is 0 errors, 0 warnings, 0 notes;
no lints; the news check passes; the spec-count checks pass. Find the spec-count scripts' exact paths from
`.github/workflows/spec-counts.yaml` if the last line lists them instead.

- [ ] **Step 6: Commit**

```bash
git add tests/testthat/test-guide-notes.R inst/templates/README.md news/feat-report-guide.md
git commit -m "Reading notes: a render test in both modes, the README section and the news fragment"
```

- [ ] **Step 7: Review and open the PR**

Run `/code-review` locally on the branch, fix what it finds, then:

```bash
git push -u origin feat/report-guide
gh pr create --base main --title "Reading notes after each figure and table, piloted in rhf-fit and rhf-explain" \
  --body "Spec: dev/specs/2026-12-12-report-guide-design.md. Plan: dev/plans/2026-12-12-report-guide-plan.md. A local /code-review stood in for the Copilot review."
```

Do not merge.
