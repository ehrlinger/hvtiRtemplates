# The fit and explain pipeline: grow once, explain what was checked

The forest and boosting templates come in pairs. A `fit` job grows the
model, checks it and saves it. An `explain` job reads that file and
draws importance, dependence and effects from it. It never grows a
replacement for that model. Every explanation therefore describes the
model the fit report judged, not a second model grown from the same data
on another day. The one exception is deliberate: in the `rfs`, `rfc` and
`rfr` explain jobs, `BANDS_B` grows subsample forests, but only to put
intervals around what the saved forest shows, never in its place.

This article covers the order to run them in, what passes from one to
the other, and how each report records where its results came from. That
record is the provenance, and the last half of the article is about it,
because the record is what lets an explain report say which fit it read
and from which version of the data.

## The pairs

![](data:image/svg+xml;base64,PHN2ZyB2aWV3Ym94PSIwIDAgNjYwIDE1MCIgcm9sZT0iaW1nIiBhcmlhLWxhYmVsbGVkYnk9ImZlLWNoYWluLXRpdGxlIiBzdHlsZT0id2lkdGg6IDEwMCU7IGhlaWdodDogYXV0bzsgY29sb3I6IGluaGVyaXQ7IiB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIGZvbnQtZmFtaWx5PSJzeXN0ZW0tdWksIHNhbnMtc2VyaWYiIGZvbnQtc2l6ZT0iMTMiPjx0aXRsZSBpZD0iZmUtY2hhaW4tdGl0bGUiPkEgZml0IGpvYiByZWFkcyB0aGUgZGF0YXNldCBhbmQgc2F2ZXMgb25lIGZpbGU7IHRoZSBleHBsYWluIGpvYiByZWFkcyB0aGF0IGZpbGUgYW5kCiAgICBubyBkYXRhPC90aXRsZT4KPGRlZnM+PG1hcmtlciBpZD0iZmUtYXJyb3ciIHZpZXdib3g9IjAgMCAxMCAxMCIgcmVmeD0iOSIgcmVmeT0iNSIgbWFya2Vyd2lkdGg9IjciIG1hcmtlcmhlaWdodD0iNyIgb3JpZW50PSJhdXRvIj48cGF0aCBkPSJNMCwwIEwxMCw1IEwwLDEwIHoiIGZpbGw9ImN1cnJlbnRDb2xvciIgLz48L21hcmtlcj48L2RlZnM+PGcgZmlsbD0ibm9uZSIgc3Ryb2tlPSJjdXJyZW50Q29sb3IiIHN0cm9rZS13aWR0aD0iMS41Ij48cmVjdCB4PSIxMCIgeT0iNTAiIHdpZHRoPSIxNTAiIGhlaWdodD0iNDYiIHJ4PSI2IiBzdHJva2UtZGFzaGFycmF5PSI0IDMiIC8+PHJlY3QgeD0iMjU1IiB5PSI1MCIgd2lkdGg9IjE1MCIgaGVpZ2h0PSI0NiIgcng9IjYiIC8+PHJlY3QgeD0iNTAwIiB5PSI1MCIgd2lkdGg9IjE1MCIgaGVpZ2h0PSI0NiIgcng9IjYiIC8+PC9nPjxnIGZpbGw9Im5vbmUiIHN0cm9rZT0iY3VycmVudENvbG9yIiBzdHJva2Utd2lkdGg9IjEuMiIgbWFya2VyLWVuZD0idXJsKCNmZS1hcnJvdykiPjxsaW5lIHgxPSIxNjAiIHkxPSI3MyIgeDI9IjI1MyIgeTI9IjczIj48L2xpbmU+PGxpbmUgeDE9IjQwNSIgeTE9IjczIiB4Mj0iNDk4IiB5Mj0iNzMiPjwvbGluZT48L2c+PGcgZmlsbD0iY3VycmVudENvbG9yIiB0ZXh0LWFuY2hvcj0ibWlkZGxlIj48dGV4dCB4PSI4NSIgeT0iNzAiIGZvbnQtd2VpZ2h0PSI2MDAiPmRhdGFzZXQ8L3RleHQ+PHRleHQgeD0iODUiIHk9Ijg3Ij5hIHJlZ2lzdGVyZWQgdmVyc2lvbjwvdGV4dD48dGV4dCB4PSIzMzAiIHk9IjcwIiBmb250LXdlaWdodD0iNjAwIj5maXQ8L3RleHQ+PHRleHQgeD0iMzMwIiB5PSI4NyI+Z3Jvd3MgYW5kIGNoZWNrczwvdGV4dD48dGV4dCB4PSI1NzUiIHk9IjcwIiBmb250LXdlaWdodD0iNjAwIj5leHBsYWluPC90ZXh0Pjx0ZXh0IHg9IjU3NSIgeT0iODciPmltcG9ydGFuY2UsIGVmZmVjdHM8L3RleHQ+PHRleHQgeD0iMjA3IiB5PSI2NSIgZm9udC1zaXplPSIxMSI+cmVhZCwgaGFzaGVkPC90ZXh0Pjx0ZXh0IHg9IjQ1MiIgeT0iNjUiIGZvbnQtc2l6ZT0iMTEiPiZsdDtwcmVmaXgmZ3Q7LnJkczwvdGV4dD48dGV4dCB4PSI0NTIiIHk9IjEyMCIgZm9udC1zaXplPSIxMSI+dGhlIG1vZGVsLCBjYXJyeWluZyBpdHMgbGluZWFnZTwvdGV4dD48L2c+PC9zdmc+)

The explain job reads no dataset. Its rows are the fit's, taken from the
model file and the record attached to it.

| fit | saves | read by | what the explain job draws |
|----|----|----|----|
| `rfs-fit` | `rfs.rds`, a survival forest | `rfs-explain` | importance, marginal and partial dependence at `TIMES` |
| `rfc-fit` | `rfc.rds`, a classification forest | `rfc-explain` | importance, marginal and partial dependence |
| `rfr-fit` | `rfr.rds`, a regression forest | `rfr-explain` | importance, marginal and partial dependence |
| `rhf-fit` | `rhf.rds`, a hazard forest on start/stop rows | `rhf-explain` | AUC over follow-up, hazard curves, importance over time |
| `vp-fit` | `vp.rds`, a VarPro screen and its selected set | `vp-explain`, `vp-individual` | partial dependence; each patient’s gradient |
| `nb-boostmtree_fit` | `nb-boostmtree_fit.rds`, boosted trees for a repeated response | `nb-boostmtree_explain` | importance against shadow covariates, partial effects, trajectories |

Every file is saved in the set’s own `estimates` folder, and the explain
job looks for it there. For what a pair’s reports show and how to read
them, see the method articles, starting with [Random hazard
forests](https://ehrlinger.github.io/hvtiRtemplates/articles/method-rhf.md).

Two jobs in the same family stand outside the pattern. `vp-dependence`
needs no outcome and no fit job: it grows its own unsupervised forest
and saves `dependence.rds`. `vt-survival_fit` can take its predictors
from a `vp-fit` screen in **another** set, named in `VP_SET`, and checks
that the screen never saw the treatment arm.

## Scaffold the jobs

A fit and its explain job find each other by their set,
`<subject>-<type>`, so both take the same pair:

``` r

library(hvtiRtemplates)
add_job("rfs", subject = "dead", type = "rfs", qualifier = "fit")
add_job("rfs", subject = "dead", type = "rfs", qualifier = "explain")
```

A second outcome is a second set, such as
`add_job("rfs", "reop", "rfs", qualifier = "fit")`. Because each set has
its own `estimates` folder, two forests in a study never write over each
other, and an explanation cannot be filed against a set whose forest it
did not read.

Older studies name these jobs `rfsrc.*` or `rf.*`, whatever the outcome.
Choose `rfs`, `rfc` or `rfr` by the outcome in the old job’s fit call,
not by its name.

## Run them in order

### 1. Grow and check: the fit job

The fit job is the only one that chooses data. Set `DATASET`,
`ANALYSIS_SET`, `WHERE`, `ID` and `KEY`, the outcome (`TIME` and `EVENT`
for a survival forest), the `PREDICTORS`, and the forest’s size and
splitting rules. Its report asks whether the forest works. For `rfs-fit`
that is the out-of-bag error by number of trees, each patient’s
out-of-bag survival, the Brier score over follow-up, and a learning
curve that asks whether the cohort is large enough for the forest to
settle.

The expensive steps are cached, and a few are too slow for the console.
The learning curve refits the forest dozens of times, so it runs through
[`hvtiRtemplates::run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md),
which checks the job, starts the render in the background and waits for
the render’s own checks. Once it is cached, the Render button loads it.

### 2. Explain: the explain job

The explain job has no outcome or predictor settings: they come from the
model. Its data settings, `WHERE`, `ID` and `KEY`, are `NULL`, and
`NULL` means *the value the fit used*. Set one only to confirm it. One
that differs stops the job, rather than describe rows the forest was not
grown on.

What it does need is how much to draw, and each explain template has its
own controls. For the `rfs`, `rfc` and `rfr` explain jobs:

``` r

TOP_K        <- 8            # dependence plots for the top 8 by importance
PARTIAL_VARS <- NULL         # or name them yourself
TIMES        <- c(1, 5, 10)  # rfs only: survival horizons, in the fit's time units
BANDS_B      <- 0            # subsample forests for intervals; 0 draws none
```

`BANDS_B` above 0 draws 95% intervals on the importance and bands on the
partial plots. Each band regrows the forest on `BANDS_B` subsamples, so
at study size the job runs for hours. Start it with
[`run_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/run_job.md);
the console refuses it until the bands are cached. 25 to 50 is enough
for a first look, and 100 for a report.

The other explain jobs have no `BANDS_B`, and name their variables
differently:

- `rhf-explain`: `TAU`, the horizon for the AUC over follow-up;
  `N_CURVES`, the patients given hazard curves; `N_TIMES`, the points of
  follow-up importance is computed at; and `PD_VARS`, for partial plots,
  which it draws only when set.
- `vp-explain`: `PARTIAL_VARS`, which defaults to the screen’s selected
  set, with `SCALE` and `HORIZON`. `vp-individual`: `SHOW`, `SCALE` and
  `TARGET`.
- `nb-boostmtree_explain`: `N_VIMP`, the importance runs on each saved
  fit, and `EFFECT_VARIABLES` for the partial effects. Left `NULL`, it
  draws the `N_EFFECTS` (six by default) predictors whose main effect or
  interaction with time cleared its noise band in the most runs, so a
  predictor whose only signal is its change over time is not left out.
  Its importance permutes the predictors of the saved fits; it refits
  nothing.

Each template’s `edit-study-choices` chunk explains its own.

## Provenance: how each report knows where it came from

A report built from a saved file is only as trustworthy as the file.
Four mechanisms connect each number to the data that produced it, and
none of them needs a setting.

### The dataset read

The fit job reads a registered dataset version, named in the study’s
`manifest.yaml`. The manifest’s checksums are verified before anything
is read, and the file’s SHA-256 is taken again before and after the
read. A file that changes during the read stops the render. The record
kept from the read holds the dataset’s name, its version file, the
version date, the rows kept and the `WHERE` that kept them.

A draft may read the working build instead of a registered version
(`HVTI_DATA=working`). The report then says so in the box under its
title, and a final render refuses it.

### The handoff file

When the fit job saves `rfs.rds`, it attaches a lineage to the forest:
the dataset records above, the outcome definition, the cohort counts
(patients, events, censored), the selection (`ID`, `KEY`, `WHERE`, rows)
and when the render began. The lineage travels inside the file, so it
survives a copy or a rename, and a later reader does not depend on the
file’s modification time.

The explain job reads the file through `.read_handoff()`, which does
four things:

- Hashes the file before and after reading it, and stops if the two
  differ.
- Stops if the lineage is missing or incomplete, naming the fit job to
  rerender. A forest saved by hand with
  [`saveRDS()`](https://rdrr.io/r/base/readRDS.html), or by a template
  from before the lineage existed, cannot be explained.
- Stops a final render whose handoff was built from the working data,
  not a registered version, and says how to register it. A draft goes
  on, marked as a draft.
- Records the handoff for the report: its hash, the dataset versions it
  was built from and when it was rendered.

The selection in the lineage is what the explain job’s `NULL` data
settings fall back to, and what a non-`NULL` setting is checked against.

### The caches

Both jobs cache their expensive steps with
[`hvtiRutilities::cache_fit()`](https://ehrlinger.github.io/hvtiRutilities/reference/cache_fit.html).
A cache is keyed on its code, every outside value that code reads, the
versions of the packages it calls and the seed. In the explain job the
forest is one of those outside values. When the fit is rerendered and
the forest changes, the explain job’s importance and partial caches no
longer match, and
[`cache_fit()`](https://ehrlinger.github.io/hvtiRutilities/reference/cache_fit.html)
stops and lists what changed instead of loading results from the old
forest. Set `REFIT <- TRUE` to recompute them; a cache that still
matches loads whatever `REFIT` says.

### The report

Every report then says where it came from, in three places:

- **The box under the title**: final or draft, who rendered it, on which
  host, and the hvtiRtemplates version. A fit report’s box also names
  the dataset and its dated version, read from its `DATASET` setting. An
  explain job declares no `DATASET`, so its box says “data: see About
  this run” instead: the dataset version is in the handoff row of that
  table.
- **The “About this run” table**, the last section: the run’s start, end
  and status; the job and its template; each dataset read, with its
  version, rows, `WHERE` and the first 12 characters of its SHA-256;
  **each upstream handoff, with the set it was saved in, its role, when
  it was saved and the dataset version it was built from**; the seed;
  renv; and the version of each package the job attaches. In an explain
  report, the handoff row is how a reader confirms which fit it read.
- **The provenance JSON**: the same facts, embedded in the HTML and
  written beside it as `<job>.provenance.json`.

The JSON file is written by the study’s Quarto hooks, which
[`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
installs (or
[`install_provenance_hooks()`](https://ehrlinger.github.io/hvtiRtemplates/reference/install_provenance_hooks.md),
for a study whose jobs came from elsewhere). The pre-render hook takes a
render lock for the study and notes which jobs are rendering. The
post-render hook checks that each report carries exactly one provenance
record, from this render, before it writes the JSON file in place of the
old one. A report that lost its record, or still carries one from an
earlier render, stops there and is never published with the wrong
record.

None of this holds a patient identifier or a data value: names, dates,
counts and hashes only.

## When something upstream changes

A change to the data, or to the fit’s settings, changes the model.
Rerender the fit with `REFIT <- TRUE` if a setting changed, then the
explain job. The explain job’s caches stop on the new forest, so set
`REFIT <- TRUE` there too. Each report’s “About this run” table then
names the new handoff, and the two reports agree on the dataset version
they describe.
