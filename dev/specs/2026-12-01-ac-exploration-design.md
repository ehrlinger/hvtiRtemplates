# Design: an Exploration section in `ac`, and the data named `ac_data`

2026-12-01. From the maintainer's meetings of 2026-11-30 about how analysts use `ac`.

## Why

Most exploration of a time-to-event endpoint happens in `ac` jobs and the descriptives. The
`ac` life tables guide the parametric shape an `hz` job fits, but no values pass between the
two by hand. The SAS templates left room after the standard `%KAPLAN` calls for experiments:
a few more Kaplan-Meier curves on a subset or an ad hoc grouping. The R template has no such
room. Its only advice for a subgroup is to add a second job named for it, which is right for
a subgroup that will be reported and too heavy for a quick look ("does the curve split by age
over 70?").

Analysts also step through a job's chunks interactively and then query the data in the
console, crosstabs especially. The cohort is read into `d`, which any other job's chunks run in
the same session overwrite, and which is too short a name to find or to trust.

## Decisions

1. **The cohort is `ac_data` in `ac`.** Every use of `d` in `ac.qmd` moves to `ac_data`,
   including the commented `derive` example. The private `.d_read` and the local `dd` inside
   `km_figure()` keep their names: nobody types them at the console. A comment at the read
   says why the name is prefixed: it stays put when chunks from another job run in the same
   session, e.g. `table(ac_data$female, ac_data[[EVENT]])`.
   The other templates keep `d` for now. Moving them to `<prefix>_data` is a follow-up,
   once `ac` has shown the convention works; doing it across the family in one change would
   put upgrade conflicts on every job at once.
2. **`km_figure(strata = NULL, data = ac_data)`.** Every read of the cohort inside the
   function (the kept rows, the at-risk row, the `CI_TIMES` bars) reads `data`. The strata's
   level order comes from `strata_fits[[strata]]` when the grouping is one of `STRATA`, and
   otherwise from `life_table(data, TIME, EVENT, strata_col = strata)`. The x-axis end stays
   the job's `plot_max`, so an exploration curve lines up with the standard figures. Called
   without `data`, the function draws exactly what it drew before.
3. **An `## Exploration` section**, after the stratified figures and before `methods`:
   - a callout saying these results are not part of the standard analysis and are not saved,
     and that `#| eval: false`, or deleting the chunk, leaves one out of the report;
   - three starter chunks, `explore-1` to `explore-3`, each with a subset line, a
     `km_figure()` call and a `life_table_at()` table at `grid`, marked `EDIT:`. They default
     to the whole of `ac_data` with no grouping, so an untouched job renders;
   - no `save_figure()` and no `.record_exhibit()`: nothing from Exploration reaches
     `graphs/` or `estimates/`, so it cannot become a manuscript figure without a decision.
   They ship with `#| eval: false` and render once turned on (maintainer's call, 2026-12-01).
4. **The `WHERE` comment** adds: a subgroup to be reported gets its own job; a quick look goes
   in Exploration.

## Tests

- `test-ac-template.R` and `test-identifiability.R` read `env$ac_data`.
- `test-template-data-routes.R` loops over every template reading `env$d`; it takes the data's
  name from a small lookup, `ac_data` for `ac` and `d` otherwise, which becomes the convention
  itself when the family moves.
- New, in `test-ac-template.R`:
  - the `explore-*` chunks run on the synthetic cohort and write nothing under `graphs/` or
    `estimates/`;
  - `km_figure("grp", data = <a subset>)` draws a grouping that `STRATA` does not name;
  - `km_figure()` without `data` gives the same plot data as before; proved by mutation;
  - no line of the template assigns a bare `d <-`.

## Upgrades

`upgrade_job()` merges a job against its base from `template-history.rds`. A study's edits on
lines that now say `ac_data`, the `derive` chunk most often, conflict once. The NEWS entry says
what to do: rename `d` to `ac_data` in those edits. The plan runs `upgrade_job()` on an older
`ac` job to see what an analyst meets.

## Records

A `news/feat-ac-exploration.md` fragment; `inst/templates/README.md` names the Exploration
section and `ac_data`. No version bump. `.lintr` already keys `ac.qmd` by file.

## Not in this change

- `<prefix>_data` in the other templates.
- An Exploration section in the `dc-*` templates, where the maintainer says most exploration
  happens; offered once `ac` has proved the shape.
