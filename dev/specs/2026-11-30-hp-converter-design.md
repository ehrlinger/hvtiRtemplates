# Design: the `hp` converter for `migrate_job()`

2026-11-30. Third in the hazard-chain converter series, after `hz`
([#668](https://github.com/ehrlinger/hvtiRtemplates/pull/668)) and `ac`
([#669](https://github.com/ehrlinger/hvtiRtemplates/pull/669)). The series plan is
`dev/specs/2026-11-30-hazard-chain-converters-plan.md` on #668's branch; `hp` has 541 SAS
studies.

## What the SAS says, and what `hp` takes from it

An `hp` job's SAS predecessor builds one or two prediction grids in DATA steps and runs
PROC HAZPRED over each, reading a fit by `INHAZ=`. Most of what the template asks is not in
that SAS, by design: `hp` reads `DATASET`, `TIME` and `EVENT` from the `hz` job it plots
(they stay `NULL`), and its figures' units and scales are a choice the template asks the
author to state. What the SAS does say is the **two grids**, which the template's own
comment calls the place where "a wrong grid does not error -- it produces a plausible
nomogram":

| `hp.qmd` | from | translated when |
|---|---|---|
| `years` (reporting grid) | the grid whose times are not log-spaced | every such grid agrees |
| `t_max` (plotting horizon) | the log-spaced grid's upper bound, `exp(max)` | every such grid agrees and its bound reads as a number |

Each value is written in the fit's time units, which is what HAZPRED's `TIME` is and what
`years` and `t_max` are. `years` keeps the SAS expression (`c(30/365.2425, 3/12, ...)`)
when the grid's time column is that list itself, and the values otherwise.

## Parse with TemporalHazard

`TemporalHazard::hzr_translate_sas()` (1.3.1) already turns each HAZPRED's grid DATA step
into a `grid`, `grid_2`, ... call building a data frame with a `time` column, and refuses a
grid it cannot build (a macro variable in `max=`, a `SET` of a dataset the job does not
build) by emitting `stop()` in the `pred*` chunk and a row in `$untranslated`. The converter
evaluates each grid call in an environment holding only the base functions the translator
emits (`data.frame`, `rep`, `seq`, `with`, `exp`, `log`, arithmetic and indexing), so a
grid that needs anything else fails to evaluate and is left Unresolved rather than run.

A grid is the **plotting** grid when it has at least 100 points evenly spaced in log time;
any other grid is a **reporting** grid. The plotting horizon is read from the upper bound
of the grid's `seq()`, not from its largest time: SAS steps by `(max-min)/999.9`, so the
last point falls short of `max`. That bound is the horizon only when the grid's times are
`exp()` of the sequence; a grid that rescales them, `months = exp(ln_t) * 12`, leaves `t_max`
for review rather than write it in the wrong units. A lower bound other than -8 is noted, since the template's
plotting grid starts at `exp(-8)`.

The DESCRIPTION floor on TemporalHazard moves to 1.3.1, as in #668, so the family-floors
job runs these tests rather than skipping them.

## What it leaves

- **`FIT_NAME`, `KM_NAME`.** `INHAZ=` names a SAS dataset, not an `hz` artifact; the
  converter writes the member it read into the job beside the marker. More than one
  distinct `INHAZ=` is a stratified job, which reads per-stratum fits, and is reported.
- **`CLEVEL=` or `CLIMITS=` on HAZPRED.** The translator does not read `CLEVEL=`, and
  carries `CLIMITS=` into `predict()`'s level. Either way the template keeps ±1 SD (John's
  decision, 2026-12-01): the job's `CLEVEL` gets an `EDIT:` marker and the report a row.
- A HAZPRED inside the `%HAZPRED( ... );` wrapper, on the PROC's line or alone above it, is
  read like a bare one, and its block ends at the wrapper's closing `);`. A PROC header
  continued onto later lines is read to its semicolon to find the `DATA=` it reads.
- **Every line outside a grid DATA step and a HAZPRED block**: the figure code and any
  other DATA step. `LIBNAME` is Ignored: `hp` reads `hz`'s estimates by set.
- The opening prose and the display-units comment keep their markers.

Refused whole, with every marker kept: no TemporalHazard 1.3.1, a translator error, or no
PROC HAZPRED block.

## Report privacy

As in `hz`: the report's reasons are the converter's own sentences, and the translator's
own reasons, which can quote the source, go into the job. Comments and string literals are
masked across lines before any line reaches the report.

## Tests

Synthetic SAS only: the reporting and plotting grids from the template's own comment, a
months-based grid, two HAZPRED blocks over one grid, grids that disagree, a macro-variable
horizon, a `SET` grid, `CLEVEL=`, two `INHAZ=` members, a job with no HAZPRED, and the
masking sentinels. A mutation check on each mapping goes in the pull request.
