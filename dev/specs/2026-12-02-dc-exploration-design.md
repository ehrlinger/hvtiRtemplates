# Design: Exploration in the descriptives, and the data named `dc_data`

2026-12-02. The follow-up to [#689](https://github.com/ehrlinger/hvtiRtemplates/pull/689)
(`ac`'s Exploration section and `ac_data`), decided with the maintainer the same day.

## Why

The maintainer says most exploration happens in the descriptives. As with `ac`, the SAS
descriptive jobs left room after the standard procedures for a quick crosstab or a summary on
a subset, and the R templates have none: dc-general's only room is an `EDIT:` comment that a
final render refuses until it is deleted. Analysts also query the data in the console after
stepping through a job's chunks, and `d` is overwritten by any other job run in the same
session.

## Decisions

1. **The cohort is `dc_data` in all six `dc-*` templates** (`dc-eda`, `dc-general`,
   `dc-gfup`, `dc-stddiff`, `dc-tables`, `dc-trends`). One name for the prefix, following
   `ac`'s `<prefix>_data`. Every use of `d` moves, comments included. Derived and private
   names keep theirs: `d_table` in dc-tables, `.d_eda` and `.d_eda_bars` in dc-eda. Nobody
   types them at the console, and renaming them widens the upgrade conflicts for nothing.
   Two dc jobs run in one session share `dc_data`; the last one read wins, as in SAS `WORK`.
2. **Exploration goes in dc-eda, dc-general and dc-tables only.** dc-gfup, dc-stddiff and
   dc-trends are focused checks and figures where a playground adds little.
3. **Each pair uses its template's own tools**, so exploration looks like the report:
   - **dc-eda.** `explore-N` sets `.x`, `.vars` and the reference column (`X_VAR` by
     default) and prints `hv_eda_pages()` pages, plotted and not saved. `explore-N-table`
     prints `proc_means()` for the continuous variables and the missing-counted
     `proc_freq()` for the categorical ones, as the standard sections do.
   - **dc-general.** `explore-N` sets `.x`, `.var` and `.by` and prints a two-way crosstab of
     `.var` by `.by`, missing counted, with row percents. `explore-N-table` prints
     `proc_means()` of `.vars` by `.by`, or overall when `.by` is `NULL`.
   - **dc-tables.** `explore-N` sets `.x`, `.rows` and `.by`. `explore-N-table` builds
     `hvtiRtables::hv_tbl_summary(.x, by = .by, groups = list(Explore = .rows), ...)` with
     buckets from `classify_buckets()` and the job's `COMPARE`, `PERCENTILES` and
     `CONTINUOUS_STAT`, and shows it through `hv_man_table()` and `hv_man_table_display()`.
4. **Three pairs per template**, `explore-1` to `explore-3`, each two chunks, as in `ac`.
5. **Carried over from `ac`:**
   - an `## Exploration` heading near the end, before `provenance` and `methods`, opening
     with the "Not part of the standard analysis" callout;
   - every chunk ships `#| eval: false`, so an untouched report shows only folded code;
   - switched on, a pair renders and saves nothing: no `save_figure()`, no
     `.record_exhibit()`, so nothing reaches `graphs/` or `estimates/`;
   - study-specific lines say "Change ...", never `EDIT:` (the AGENTS.md exception for
     switched-off optional chunks);
   - no chunk is labeled `tbl-` or `fig-`, since a switched-off `tbl-` chunk still prints an
     empty numbered caption;
   - every pair starts from the cohort: `dc_data` in dc-general; in dc-eda, the rows of
     `.d_eda` (`dc_data` with the reference column the pages draw against) a `.rows` test
     keeps; in dc-tables, `d_table` (`dc_data` with the table's labels and levels).
     Amended during implementation, 2026-12-02: the drawing and the table read those copies.
6. **dc-general's `## Other investigations` slot is removed.** Exploration replaces it as the
   one place for ad hoc work, and a finished job no longer has to delete a marker it never
   used.
7. **A guard in each of the three templates, `explore_check(data, vars, by = NULL)`.** It
   refuses an identifier among `vars` or `by` through `.refuse_display()` and the job's
   `.no_values()`, then returns `.identifiability_notice()` of `.identifiability_check()` on
   the subset, with `vars` and `by` as cells, for the table chunk to `cat()`. dc-tables
   follows its standard `identifiability` chunk's call; dc-eda keeps its `looks_like_id()`
   warning. A pair that calls it shows a subset under the same checks as the standard
   tables.

## Converters

`migrate_job()`'s dc-trends converter emits `d$year <- ...` (`R/migrate-dc-trends.R`); it
emits `dc_data$year <- ...` instead, and its tests follow. Every other dc converter is
checked for emitted code that names `d`; the `d` inside `R/migrate-dc-tables.R` is the
converter's own local variable and stays.

## Tests

- `tests/testthat/helper-data-name.R` maps `ac` to `ac_data`, any `dc-*` to `dc_data`, and
  everything else to `d`. `test-template-data-routes.R` and every test that reads a dc
  template's `env$d` follow it.
- A new `test-dc-exploration.R`, over the three templates:
  - six `explore-*` chunks, each `eval: false`, none carrying `EDIT:`, `save_figure` or
    `.record_exhibit`, none labeled `tbl-` or `fig-`;
  - every pair switched on runs on the synthetic cohort and writes nothing under `graphs/`
    or `estimates/`;
  - an identifier as `.by` (or among the variables) is refused;
  - a small cell in a subset produces a notice.
  The refusal and the notice are proved by mutation: remove the guard's line, see the test
  go red.
- No dc template assigns a bare `d <-`.

## Upgrades

`upgrade_job()` takes non-study-choice chunks from the template, so a study's edit to a
chunk that read `d` is dropped: the upgrade report lists it and `_archive` keeps the edited
copy. A study's edits to its study-choice chunks that name `d` (a `derive` function, say)
conflict once; rename `d` to `dc_data` there. The NEWS fragment says both, as #689's did.

## Records

A `news/feat-dc-exploration.md` fragment; `inst/templates/README.md` names the dc
Exploration sections and `dc_data`. No version bump. `.lintr` already keys each dc
template by file.

## Not in this change

- `<prefix>_data` beyond `ac` and `dc`.
- Exploration in dc-gfup, dc-stddiff and dc-trends.
