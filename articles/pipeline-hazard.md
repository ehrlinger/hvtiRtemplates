# The hazard pipeline: life table, shape, risk factors, predictions

A parametric hazard analysis is a chain of jobs around one fit. `ac`
builds the life table, `hz` fits the shape of the hazard, and `hp` draws
one over the other. `hm` then builds the risk-factor model on the shape
`hz` chose, and the `hs` jobs turn that model into predictions for
patients.

[Start a new
study](https://ehrlinger.github.io/hvtiRtemplates/articles/new-study.md)
walks through the first three. This article covers the whole chain: the
order, what each job reads, and the one rule that holds it together.
**Every job after `hz` analyzes the patients `hz` analyzed.** They do
not choose their own data. They read the choice `hz` saved, and stop if
asked to analyze anything else.

## The chain

![](data:image/svg+xml;base64,PHN2ZyB2aWV3Ym94PSIwIDAgNjYwIDMwMCIgcm9sZT0iaW1nIiBhcmlhLWxhYmVsbGVkYnk9Imh6LWNoYWluLXRpdGxlIiBzdHlsZT0id2lkdGg6IDEwMCU7IGhlaWdodDogYXV0bzsgY29sb3I6IGluaGVyaXQ7IiB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIGZvbnQtZmFtaWx5PSJzeXN0ZW0tdWksIHNhbnMtc2VyaWYiIGZvbnQtc2l6ZT0iMTMiPjx0aXRsZSBpZD0iaHotY2hhaW4tdGl0bGUiPlRoZSBoYXphcmQgY2hhaW46IGFjIGFuZCBoeiBmZWVkIGhwOyBoeiBmZWVkcyBobTsgaG0gZmVlZHMgdGhlIGhzIGpvYnM7IGJoIHJ1bnMKICAgIGJlc2lkZSBobTwvdGl0bGU+CjxkZWZzPjxtYXJrZXIgaWQ9Imh6LWFycm93IiB2aWV3Ym94PSIwIDAgMTAgMTAiIHJlZng9IjkiIHJlZnk9IjUiIG1hcmtlcndpZHRoPSI3IiBtYXJrZXJoZWlnaHQ9IjciIG9yaWVudD0iYXV0byI+PHBhdGggZD0iTTAsMCBMMTAsNSBMMCwxMCB6IiBmaWxsPSJjdXJyZW50Q29sb3IiIC8+PC9tYXJrZXI+PC9kZWZzPjxnIGZpbGw9Im5vbmUiIHN0cm9rZT0iY3VycmVudENvbG9yIiBzdHJva2Utd2lkdGg9IjEuNSI+PHJlY3QgeD0iMTAiIHk9IjIwIiB3aWR0aD0iMTUwIiBoZWlnaHQ9IjQ2IiByeD0iNiIgLz48cmVjdCB4PSIxMCIgeT0iMTIwIiB3aWR0aD0iMTUwIiBoZWlnaHQ9IjQ2IiByeD0iNiIgLz48cmVjdCB4PSIyNTUiIHk9IjIwIiB3aWR0aD0iMTUwIiBoZWlnaHQ9IjQ2IiByeD0iNiIgLz48cmVjdCB4PSIyNTUiIHk9IjEyMCIgd2lkdGg9IjE1MCIgaGVpZ2h0PSI0NiIgcng9IjYiIC8+PHJlY3QgeD0iNTAwIiB5PSIxMjAiIHdpZHRoPSIxNTAiIGhlaWdodD0iNDYiIHJ4PSI2IiAvPjxyZWN0IHg9IjUwMCIgeT0iMTkwIiB3aWR0aD0iMTUwIiBoZWlnaHQ9IjQ2IiByeD0iNiIgLz48cmVjdCB4PSI1MDAiIHk9IjI1MCIgd2lkdGg9IjE1MCIgaGVpZ2h0PSI0NiIgcng9IjYiIC8+PHJlY3QgeD0iMjU1IiB5PSIyMzAiIHdpZHRoPSIxNTAiIGhlaWdodD0iNDYiIHJ4PSI2IiBzdHJva2UtZGFzaGFycmF5PSI0IDMiIC8+PC9nPjxnIGZpbGw9Im5vbmUiIHN0cm9rZT0iY3VycmVudENvbG9yIiBzdHJva2Utd2lkdGg9IjEuMiIgbWFya2VyLWVuZD0idXJsKCNoei1hcnJvdykiPjxsaW5lIHgxPSIxNjAiIHkxPSI0MyIgeDI9IjI1MyIgeTI9IjQzIj48L2xpbmU+PGxpbmUgeDE9IjE2MCIgeTE9IjEzNSIgeDI9IjI1MyIgeTI9IjU1Ij48L2xpbmU+PGxpbmUgeDE9IjE2MCIgeTE9IjE0MyIgeDI9IjI1MyIgeTI9IjE0MyI+PC9saW5lPjxsaW5lIHgxPSI0MDUiIHkxPSIxNDMiIHgyPSI0OTgiIHkyPSIxNDMiPjwvbGluZT48bGluZSB4MT0iNDA1IiB5MT0iMTUwIiB4Mj0iNDk4IiB5Mj0iMjEwIj48L2xpbmU+PGxpbmUgeDE9IjQwNSIgeTE9IjE1OCIgeDI9IjQ5OCIgeTI9IjI2OCI+PC9saW5lPjwvZz48ZyBmaWxsPSJjdXJyZW50Q29sb3IiIHRleHQtYW5jaG9yPSJtaWRkbGUiPjx0ZXh0IHg9Ijg1IiB5PSI0MCIgZm9udC13ZWlnaHQ9IjYwMCI+YWM8L3RleHQ+PHRleHQgeD0iODUiIHk9IjU3Ij5saWZlIHRhYmxlPC90ZXh0Pjx0ZXh0IHg9Ijg1IiB5PSIxNDAiIGZvbnQtd2VpZ2h0PSI2MDAiPmh6PC90ZXh0Pjx0ZXh0IHg9Ijg1IiB5PSIxNTciPnNoYXBlIG9mIHRoZSBoYXphcmQ8L3RleHQ+PHRleHQgeD0iMzMwIiB5PSI0MCIgZm9udC13ZWlnaHQ9IjYwMCI+aHA8L3RleHQ+PHRleHQgeD0iMzMwIiB5PSI1NyI+Zml0IG92ZXIgbGlmZSB0YWJsZTwvdGV4dD48dGV4dCB4PSIzMzAiIHk9IjE0MCIgZm9udC13ZWlnaHQ9IjYwMCI+aG08L3RleHQ+PHRleHQgeD0iMzMwIiB5PSIxNTciPnJpc2sgZmFjdG9yczwvdGV4dD48dGV4dCB4PSI1NzUiIHk9IjE0MCIgZm9udC13ZWlnaHQ9IjYwMCI+aHMtc2V0dXA8L3RleHQ+PHRleHQgeD0iNTc1IiB5PSIxNTciPnBhdGllbnQgcHJlZGljdGlvbnM8L3RleHQ+PHRleHQgeD0iNTc1IiB5PSIyMTAiIGZvbnQtd2VpZ2h0PSI2MDAiPmhzLXNjb3JlPC90ZXh0Pjx0ZXh0IHg9IjU3NSIgeT0iMjI3Ij5zdGFydC9zdG9wIHNjb3JlczwvdGV4dD48dGV4dCB4PSI1NzUiIHk9IjI3MCIgZm9udC13ZWlnaHQ9IjYwMCI+aHMtY29uY29yZGFuY2U8L3RleHQ+PHRleHQgeD0iNTc1IiB5PSIyODciPmFjcm9zcyBncm91cHM8L3RleHQ+PHRleHQgeD0iMzMwIiB5PSIyNTAiIGZvbnQtd2VpZ2h0PSI2MDAiPmJoPC90ZXh0Pjx0ZXh0IHg9IjMzMCIgeT0iMjY3Ij5ib290c3RyYXAgc2NyZWVuPC90ZXh0Pjx0ZXh0IHg9IjIwNSIgeT0iMzYiIGZvbnQtc2l6ZT0iMTEiPmFjLnJkczwvdGV4dD48dGV4dCB4PSIyMDUiIHk9IjEzNyIgZm9udC1zaXplPSIxMSI+aHoucmRzPC90ZXh0Pjx0ZXh0IHg9IjQ1MCIgeT0iMTM3IiBmb250LXNpemU9IjExIj5obS5yZHM8L3RleHQ+PC9nPjwvc3ZnPg==)

Each arrow is a file one job saves and another reads, in the set's own
folder. `bh` is dashed because it runs beside `hm`, not before it.

| job | reads | writes |
|----|----|----|
| `ac` | the built dataset | `ac.rds`, the actuarial life table |
| `hz` | the built dataset | `hz.rds`: the fit, its shape estimates, and the data choice every later job reuses |
| `hp` | `ac.rds` and `hz.rds` | the survival and hazard figures |
| `hm` | `hz.rds`, the data `hz` read, and `hm-selection.rds` from its runner | `hm.rds`, the risk-factor model |
| `hs-setup` | `hm.rds` | each patient’s predicted survival at fixed horizons, against the general population |
| `hs-score` | `hm.rds` from a start/stop fit | each segment’s score at its own start |
| `hs-concordance` | the `hm.rds` of each treatment group’s set | every patient predicted through every group’s model |
| `bh` | its runner’s bootstrap screen | how often each candidate survived selection |

## Scaffold the jobs

The jobs find each other’s files by their set, `<subject>-<type>`, so
every job in one chain takes the same pair. The subject is the endpoint;
the type names the method.

``` r

library(hvtiRtemplates)
add_job("ac", subject = "death", type = "hz")
add_job("hz", subject = "death", type = "hz")
add_job("hp", subject = "death", type = "hz")
add_job("hm", subject = "death", type = "hz")
add_job("hs", subject = "death", type = "hz", qualifier = "setup")
```

A second endpoint is a second chain:
`add_job("hz", subject = "reop", type = "hz")` and the rest. A second
method on the same endpoint, a random survival forest say, takes a
different type, so the two never write over each other’s life table.

## Run them in order

### 1. The life table and the shape: `ac`, then `hz`

These are the only two jobs that choose their data. Set `DATASET`,
`ANALYSIS_SET`, `WHERE`, `ID`, `TIME` and `EVENT` in each, and set them
**the same way in both**: `hp` stops when `ac` and `hz` were built from
different data, with a message naming the job to rerun.

`hz` chooses the shape of the hazard: which phases, and which shape
parameters are free. A shape held fixed in `hz` takes a canonical value
only: `nu` or `m` at -1, 0 or 1, and `eta` at 1. The expected counts the
cohort check compares against are typed once, here, and saved in
`hz.rds` for every later job to check against.

If the cohort is in start/stop rows (one row per stretch of follow-up
during which the covariates hold), `hz` is where that is decided. The
start column is saved with the fit and read from it downstream; no later
job has a setting for it.

### 2. The figures: `hp`

`hp` reads `ac.rds` and `hz.rds` and recomputes neither. `FIT_NAME` and
`KM_NAME` name the fit and the life table to draw. A stratified `hp`
reads the per-stratum fits, never the overall one; getting that
backwards draws a plausible figure of the wrong thing. `hp` draws curves
at fixed times, so it stops on a start/stop fit.

### 3. The risk factors: `hm`

`hm` builds the multivariable model **on top of** the shape `hz` fitted,
in two stages, as the SAS job does. Stage 1 holds each shape parameter
at the estimate `hz` reached, whatever number that is, and spends its
fits on the covariates: which transform of each candidate enters, and
whether it is significant. Stage 2 frees the shapes again, starting from
stage 1, for the final fit.

The report sets the two stages side by side, and `reported` chooses
which one is the model. Prefer stage 2 when every free parameter has a
standard error and its covariance is positive definite. Report stage 1
only when freeing the shapes gains nothing and costs the covariance, and
say so, because the SAS `%final` frees them. Either way the shapes start
from `hz`; neither stage fits them from scratch.

Its data settings, `DATASET` through `EVENT`, are `NULL`, and `NULL`
means *the value `hz` used*. Leave them that way. A value set here only
confirms `hz`’s, and one that differs stops the job, because a
risk-factor model on other patients would sit on a shape fitted to
someone else.

What `hm` does need:

- `SHAPE_PARAMS`, the names of the phase shape and scale parameters in
  the `hz` fit.
- The covariates for each phase. A study converting a SAS job points
  `SAS_JOB` and `SAS_MACRO` at it and the blocks are read from the
  `%macro model` there. Without a SAS job, set `SAS_JOB <- NULL` and
  list `COVARIATES` per phase in the `edit-covariates` chunk.
- `SLENTRY`, `SLSTAY` and `MAX_STEPS`, the selection settings, from the
  SAS job’s `sle=`, `sls=` and `maxsteps=` when there is one.
- Optionally `CANDIDATES`: the variables to score against the final
  model, the SAS `%check` step.

**`hm`’s selection runs from its own runner.** The SAS `%model` macro
derives the covariates by selection, which is a long job, so `hm` does
not run it inline. `add_job("hm", ...)` writes a companion runner beside
the report, `hm.<subject>.<type>.runner.R`, which runs after `hz` and
before the `hm` report. It reads the rows and shapes from `hz.rds`,
holds the shapes as stage 1 does, runs
[`TemporalHazard::hzr_stepwise()`](https://ehrlinger.github.io/TemporalHazard/reference/hzr_stepwise.html)
over the candidates it names for each phase, and saves
`hm-selection.rds` in the set’s estimates folder. The report prints that
file’s selection path and, step by step, the variables in the model and
those not in it. Until the runner has run, the report’s selection
section says so and names the runner.

⚠️ **Start the runner in the background, not with
[`source()`](https://rdrr.io/r/base/source.html) in RStudio.** A
selection over 42 candidates took five hours, and a sourced run ends
with the RStudio or Posit Workbench session that started it, at a time
limit or a dropped connection, and that run saves nothing. Submit it
from the console instead:

``` r

hvtiRtemplates::submit_job("<folder>/hm.<subject>.<type>.runner.R")
```

It runs detached, as a child `Rscript` of your session’s R, from the
study root, so the study’s `.Rprofile` activates its packages. Follow it
with
[`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
on the same path and stop it with
[`cancel_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/cancel_job.md).
While it runs, the `hm` report is refused, because it reads
`hm-selection.rds`; render it once
[`job_status()`](https://ehrlinger.github.io/hvtiRtemplates/reference/job_status.md)
reads `finished`. Where
[`submit_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/submit_job.md)
is not available, the templates README, “Run a runner from a terminal on
the server”, gives the terminal command and how to follow that run.
`bh`’s runner is started the same way.

Set the runner’s `CANDIDATES`, the pool the selection draws from, and
its `SLENTRY`, `SLSTAY`, `MAX_STEPS` and `DIRECTION`, from the SAS
`selection` statement. The report’s own `CANDIDATES`, above, is a
different setting: the variables scored against the final model.
`hzr_stepwise()`’s own defaults are not SAS’s, and accepting them runs a
different screen without an error. The report warns when the runner’s
levels differ from its own, and when the covariates the runner selected
differ from the `COVARIATES` it fits.

⚠️ **`hm-selection.rds` comes from `hm`’s runner and nothing else.**
`bh`’s runner also screens candidates by stepwise selection, but it
saves bootstrap chunks for the `bh` report, and pointing `hm` at one of
those files does not give it a selection.

⚠️ **The hazard chain does not use multiply imputed data yet.** Neither
`hz` nor `hm` pools stacked imputations, and with the default one row
per patient (`KEY <- ID` in `hz`) a stacked dataset stops at `hz`. The
SAS jobs filled missing values by mean imputation with a missingness
indicator (`%vars(missing=1, impute=1)`); `hm` documents that but does
not reproduce it. Pooling is planned after the `mi` template ships.

### 4. Predictions: the `hs` jobs

All three read a saved `hm.rds` and refit nothing. Their data settings
are `NULL` for the same reason as `hm`’s: they predict for the patients
the model was fitted on, as `hm.rds` records them.

- **`hs-setup`** predicts each patient’s survival at `HORIZONS` and sets
  it against the survival the general population would have had. The
  life-table settings (`AGE_COL`, `MALE_COL`, `OTHER_COL`, `TABLE`) say
  how to match each patient to that population. It stops on a start/stop
  model.
- **`hs-score`** is the start/stop counterpart: it scores each segment
  at its own start, with the segment’s own covariates. It stops on a
  model that is not start/stop.
- **`hs-concordance`** predicts every patient through every treatment
  group’s model, and is the one job that reads models from other sets on
  purpose. Fit one `hm` per group, each in its own set, then name them
  in `MODELS`, the group label mapped to the set that fitted it, and the
  treatment received in `GROUP`. With a single model and
  `GROUP <- NULL`, it scores a cohort through a model fitted on another
  one.

### Beside `hm`: the bootstrap screen, `bh`

`bh` reports how often each candidate survived stepwise selection across
bootstrap resamples. It reads a screen its runner saved,
`bh.<subject>.<type>.runner.R`, which
[`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
writes beside the report. The candidate pool and the entry and stay
levels are set in the runner.

⚠️ `bh` and `hm` are **parallel analyses, not a pipeline.** The SAS
`%hazboot` and `%model` jobs ran side by side, and these jobs reproduce
that. `bh`’s retained set is not what `hm` fits, and nothing passes from
one to the other. A reader told otherwise would assume the `hm` model
was screened for reliability first, and it was not.

## Provenance: how the chain holds to `hz`’s patients

The rule at the top of this article, that every job after `hz` analyzes
the patients `hz` analyzed, is enforced through provenance. The
mechanisms every job shares, the dataset read, the lineage carried in a
saved file, the cache keys and the report’s “About this run” table, are
described in [the fit and explain
pipeline](https://ehrlinger.github.io/hvtiRtemplates/articles/pipeline-fit-explain.html#provenance-how-each-report-knows-where-it-came-from).
This chain uses them as follows.

**`ac.rds`, `hz.rds` and `hm.rds` carry their lineage.** Each saving job
attaches the dataset version it read, its cohort counts and its
selection of rows (`DATASET` through `EVENT`, and the start column of a
start/stop fit). Every later job reads these files through the same
checked reader: hashed before and after, refused without a lineage, and
refused in a final render if built from unregistered data.

**`hp` compares its two inputs.** `ac.rds` and `hz.rds` must name the
same source data, by dataset, file, size and SHA-256. A life table and a
fit built from different data stop `hp` before it draws one over the
other.

**`hm` and the `hs` jobs read the data again.** Their `NULL` data
settings take the selection from the lineage of the file they read, and
the data are read again by that selection. The rows, the patients and a
hash of the kept `KEY` values must match the record, so a dataset
rebuilt or re-cut since `hz` ran stops the job rather than fitting or
predicting on other patients. A setting given explicitly is checked
against the record the same way.

**`hs-concordance` reads several models on purpose.** Each set named in
`MODELS` is read through the checked reader, so each group’s model
brings its own lineage into the report.

In each report’s “About this run” table, every file read appears as an
upstream handoff, with the set it was saved in, its role, when it was
saved and the dataset version it was built from. An `hs` report
therefore names the `hm` fit it predicted from, and through it the data
`hz` read.

## When something upstream changes

A change to the data or the shape changes everything after it. Rerender
`ac` and `hz`, then `hp` and `hm`, then the `hs` jobs. Each saved file
records the data it was built from, and each job that reads one checks
its own rows against that record. A mismatch stops the job with a
message naming the job to rerun, rather than drawing or predicting from
a fit on other patients.
