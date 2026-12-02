# Exploration in the descriptives, and `dc_data`: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement
> this plan task by task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rename the dc templates' cohort `d` to `dc_data`, and add a switched-off
Exploration section to dc-eda, dc-general and dc-tables, as the design
`dev/specs/2026-12-02-dc-exploration-design.md` decides.

**Architecture:** Template edits in `inst/templates/10_descriptive/`, one converter line in
`R/migrate-dc-trends.R`, the data-name map in `tests/testthat/helper-data-name.R`, and a new
`tests/testthat/test-dc-exploration.R` that runs the explore chunks through `hazard_run()`.

**Tech stack:** R, Quarto templates, testthat 3e, hvtiRutilities (`proc_means`, `proc_freq`),
hvtiPlotR (`hv_eda_pages`), hvtiRtables (`hv_tbl_summary`, `hv_man_table`).

## Global constraints

- No version bump; a `news/feat-dc-exploration.md` fragment only.
- Explore chunks: `#| eval: false`; labels `explore-N` and `explore-N-table`, never
  `tbl-`/`fig-`; "Change ..." comments, never `EDIT:`; no `save_figure()` or
  `.record_exhibit()`.
- `d_table`, `.d_eda`, `.d_eda_bars` keep their names.
- Lines up to 135 characters; `lintr::lint_package()` clean.
- Never `git add -A`; add files by name.

---

### Task 1: the rename

**Files:** the six `inst/templates/10_descriptive/dc-*.qmd`; `R/migrate-dc-trends.R:40-55`;
`tests/testthat/helper-data-name.R`; tests that read a dc template's `env$d` or `d` (found by
running them); `tests/testthat/test-migrate-dc-trends.R`.

- [ ] Change `helper-data-name.R` to map `ac` to `ac_data`, `dc-*` to `dc_data`, else `d`:

```r
data_name <- function(template) {
  stem <- sub("[.]qmd$", "", basename(template))
  if (identical(stem, "ac")) "ac_data" else if (startsWith(stem, "dc-")) "dc_data" else "d"
}
```

- [ ] Run `test-template-data-routes.R` and `test-templates.R`: they fail on the dc templates.
- [ ] In each dc template, replace the word `d` used as the cohort (`d <- job_data$data`,
  `d$`, `d[[`, `d[`, `(d,`, `` `d` `` in prose and comments) with `dc_data`, by a reviewed
  regex `\bd\b` pass per file, checking every hit; leave `d_table`, `.d_eda*` alone.
  At the read, a comment says why the name is prefixed, as `ac`'s does.
- [ ] `R/migrate-dc-trends.R`: emitted `d$year <- ...` and `floor(d$...)` become
  `dc_data$...`; check the other `R/migrate-dc-*.R` for emitted `d` (grep string literals).
- [ ] Update the converter tests and every dc test that reads `env$d` or seeds `d`.
- [ ] Add to `test-templates.R`'s family checks: no dc template assigns a bare `d <-`.
- [ ] Run the dc, migrate-dc, data-routes, templates, identifiability and lineage tests; green.
- [ ] Commit.

### Task 2: dc-general Exploration

**Files:** `inst/templates/10_descriptive/dc-general.qmd`; `tests/testthat/test-dc-exploration.R`.

- [ ] Delete `## Other investigations` and its `EDIT:` comment.
- [ ] Add `explore_check(data, vars, by = NULL)` at the end of the `derive` chunk:

```r
explore_check <- function(data, vars, by = NULL) {
  hvtiRtemplates:::.refuse_display(c(vars, by), .no_values, ".vars or .by")
  hvtiRtemplates:::.identifiability_notice(
    hvtiRtemplates:::.identifiability_check(data, vars, by = by, cells = c(vars, by))
  )
}
```

- [ ] Add `## Exploration` before `provenance`, the callout, and three pairs:

```r
#| label: explore-1
#| eval: false
#| results: asis
# Change the rows to look at; dc_data is the job's cohort.
.x <- dc_data
# Change the column to count, and the grouping: made here if the data lacks it, or NULL for none.
.var <- "female"
.by <- NULL
.note <- explore_check(.x, .var, .by)
cat(.note)
knitr::kable(as.data.frame.matrix(table(.x[[.var]], if (is.null(.by)) rep("all", nrow(.x)) else .x[[.by]],
                                        useNA = "ifany")))
```

```r
#| label: explore-1-table
#| eval: false
# Change the continuous columns to summarize, by the grouping above.
.vars <- "age"
explore_check(.x, .vars, .by)
hvtiRutilities::proc_means(.x, var_cols = .vars, by = .by)
```

  (exact `proc_means()` grouping argument and the row-percent crosstab read from the installed
  help before writing).
- [ ] Tests: the six chunks are `eval: false`, unlabeled `tbl-`/`fig-`, free of `EDIT:`,
  `save_figure`, `record_exhibit`; switched on they run and write nothing; `ccfid` as `.by`
  is refused; a group of three is flagged. Mutation: drop the `.refuse_display` line, see red.
- [ ] Commit.

### Task 3: dc-eda Exploration

Same shape. `explore-N` sets `.x <- .d_eda` (dc_data with the reference column `X_LABEL`)
subset by rows, `.vars`, and prints `plot(hv_eda_pages(.x, x_col = X_LABEL, section = ...,
var_cols = .vars, labels = labels, unique_limit = UNIQUE_LIMIT), ...)` pages, not saved.
`explore-N-table` prints `proc_means()` and `proc_freq()` as `draw_section()` does.
`explore_check()` uses the spec chunk's `.no_values` and warns through `looks_like_id()`.
Tests as Task 2. Commit.

### Task 4: dc-tables Exploration

`explore-N` sets `.x <- d_table`-equivalent from `dc_data`, `.rows`, `.by`, and prints
`explore_check()`'s notice, built as the `identifiability` chunk builds its own.
`explore-N-table` builds `hv_tbl_summary(.x, by = .by, groups = list(Explore = .rows), ...)`
from `classify_buckets(.x, .rows, OVERRIDES)` and shows it with `hv_man_table()` and
`hv_man_table_display()`. Tests as Task 2. Commit.

### Task 5: records and gates

- [ ] `inst/templates/README.md`: dc rows name `dc_data` and the Exploration sections.
- [ ] `news/feat-dc-exploration.md`: the rename, the sections, and the upgrade note.
- [ ] `NOT_CRAN=true` full `devtools::test()`; `lintr::lint_package()`; US-spelling script.
- [ ] Local `/code-review`; fix; commit; push; PR against `main` saying the local review
  stood in for Copilot.
