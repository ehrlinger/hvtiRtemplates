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

![](data:image/svg+xml;base64,PHN2ZyB2aWV3Ym94PSIwIDAgNjYwIDMwMCIgcm9sZT0iaW1nIiBhcmlhLWxhYmVsbGVkYnk9Imh6LWNoYWluLXRpdGxlIiBzdHlsZT0id2lkdGg6IDEwMCU7IGhlaWdodDogYXV0bzsgY29sb3I6IGluaGVyaXQ7IiB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIGZvbnQtZmFtaWx5PSJzeXN0ZW0tdWksIHNhbnMtc2VyaWYiIGZvbnQtc2l6ZT0iMTMiPjx0aXRsZSBpZD0iaHotY2hhaW4tdGl0bGUiPlRoZSBoYXphcmQgY2hhaW46IGFjIGFuZCBoeiBmZWVkIGhwOyBoeiBmZWVkcyBobTsgaG0gZmVlZHMgdGhlIGhzIGpvYnM7IGJoIHJhbmtzCiAgICB0aGUgY2FuZGlkYXRlcyBiZXR3ZWVuIGhtJiMzOTtzIGZpcnN0IHBhc3MgYW5kIGl0cyBjaGVjayBwYXNzPC90aXRsZT4KPGRlZnM+PG1hcmtlciBpZD0iaHotYXJyb3ciIHZpZXdib3g9IjAgMCAxMCAxMCIgcmVmeD0iOSIgcmVmeT0iNSIgbWFya2Vyd2lkdGg9IjciIG1hcmtlcmhlaWdodD0iNyIgb3JpZW50PSJhdXRvIj48cGF0aCBkPSJNMCwwIEwxMCw1IEwwLDEwIHoiIGZpbGw9ImN1cnJlbnRDb2xvciIgLz48L21hcmtlcj48L2RlZnM+PGcgZmlsbD0ibm9uZSIgc3Ryb2tlPSJjdXJyZW50Q29sb3IiIHN0cm9rZS13aWR0aD0iMS41Ij48cmVjdCB4PSIxMCIgeT0iMjAiIHdpZHRoPSIxNTAiIGhlaWdodD0iNDYiIHJ4PSI2IiAvPjxyZWN0IHg9IjEwIiB5PSIxMjAiIHdpZHRoPSIxNTAiIGhlaWdodD0iNDYiIHJ4PSI2IiAvPjxyZWN0IHg9IjI1NSIgeT0iMjAiIHdpZHRoPSIxNTAiIGhlaWdodD0iNDYiIHJ4PSI2IiAvPjxyZWN0IHg9IjI1NSIgeT0iMTIwIiB3aWR0aD0iMTUwIiBoZWlnaHQ9IjQ2IiByeD0iNiIgLz48cmVjdCB4PSI1MDAiIHk9IjEyMCIgd2lkdGg9IjE1MCIgaGVpZ2h0PSI0NiIgcng9IjYiIC8+PHJlY3QgeD0iNTAwIiB5PSIxOTAiIHdpZHRoPSIxNTAiIGhlaWdodD0iNDYiIHJ4PSI2IiAvPjxyZWN0IHg9IjUwMCIgeT0iMjUwIiB3aWR0aD0iMTUwIiBoZWlnaHQ9IjQ2IiByeD0iNiIgLz48cmVjdCB4PSIyNTUiIHk9IjIzMCIgd2lkdGg9IjE1MCIgaGVpZ2h0PSI0NiIgcng9IjYiIHN0cm9rZS1kYXNoYXJyYXk9IjQgMyIgLz48L2c+PGcgZmlsbD0ibm9uZSIgc3Ryb2tlPSJjdXJyZW50Q29sb3IiIHN0cm9rZS13aWR0aD0iMS4yIiBtYXJrZXItZW5kPSJ1cmwoI2h6LWFycm93KSI+PGxpbmUgeDE9IjE2MCIgeTE9IjQzIiB4Mj0iMjUzIiB5Mj0iNDMiPjwvbGluZT48bGluZSB4MT0iMTYwIiB5MT0iMTM1IiB4Mj0iMjUzIiB5Mj0iNTUiPjwvbGluZT48bGluZSB4MT0iMTYwIiB5MT0iMTQzIiB4Mj0iMjUzIiB5Mj0iMTQzIj48L2xpbmU+PGxpbmUgeDE9IjQwNSIgeTE9IjE0MyIgeDI9IjQ5OCIgeTI9IjE0MyI+PC9saW5lPjxsaW5lIHgxPSI0MDUiIHkxPSIxNTAiIHgyPSI0OTgiIHkyPSIyMTAiPjwvbGluZT48bGluZSB4MT0iNDA1IiB5MT0iMTU4IiB4Mj0iNDk4IiB5Mj0iMjY4Ij48L2xpbmU+PC9nPjxnIGZpbGw9ImN1cnJlbnRDb2xvciIgdGV4dC1hbmNob3I9Im1pZGRsZSI+PHRleHQgeD0iODUiIHk9IjQwIiBmb250LXdlaWdodD0iNjAwIj5hYzwvdGV4dD48dGV4dCB4PSI4NSIgeT0iNTciPmxpZmUgdGFibGU8L3RleHQ+PHRleHQgeD0iODUiIHk9IjE0MCIgZm9udC13ZWlnaHQ9IjYwMCI+aHo8L3RleHQ+PHRleHQgeD0iODUiIHk9IjE1NyI+c2hhcGUgb2YgdGhlIGhhemFyZDwvdGV4dD48dGV4dCB4PSIzMzAiIHk9IjQwIiBmb250LXdlaWdodD0iNjAwIj5ocDwvdGV4dD48dGV4dCB4PSIzMzAiIHk9IjU3Ij5maXQgb3ZlciBsaWZlIHRhYmxlPC90ZXh0Pjx0ZXh0IHg9IjMzMCIgeT0iMTQwIiBmb250LXdlaWdodD0iNjAwIj5obTwvdGV4dD48dGV4dCB4PSIzMzAiIHk9IjE1NyI+cmlzayBmYWN0b3JzPC90ZXh0Pjx0ZXh0IHg9IjU3NSIgeT0iMTQwIiBmb250LXdlaWdodD0iNjAwIj5ocy1zZXR1cDwvdGV4dD48dGV4dCB4PSI1NzUiIHk9IjE1NyI+cGF0aWVudCBwcmVkaWN0aW9uczwvdGV4dD48dGV4dCB4PSI1NzUiIHk9IjIxMCIgZm9udC13ZWlnaHQ9IjYwMCI+aHMtc2NvcmU8L3RleHQ+PHRleHQgeD0iNTc1IiB5PSIyMjciPnN0YXJ0L3N0b3Agc2NvcmVzPC90ZXh0Pjx0ZXh0IHg9IjU3NSIgeT0iMjcwIiBmb250LXdlaWdodD0iNjAwIj5ocy1jb25jb3JkYW5jZTwvdGV4dD48dGV4dCB4PSI1NzUiIHk9IjI4NyI+YWNyb3NzIGdyb3VwczwvdGV4dD48dGV4dCB4PSIzMzAiIHk9IjI1MCIgZm9udC13ZWlnaHQ9IjYwMCI+Ymg8L3RleHQ+PHRleHQgeD0iMzMwIiB5PSIyNjciPmJvb3RzdHJhcCBzY3JlZW48L3RleHQ+PHRleHQgeD0iMjA1IiB5PSIzNiIgZm9udC1zaXplPSIxMSI+YWMucmRzPC90ZXh0Pjx0ZXh0IHg9IjIwNSIgeT0iMTM3IiBmb250LXNpemU9IjExIj5oei5yZHM8L3RleHQ+PHRleHQgeD0iNDUwIiB5PSIxMzciIGZvbnQtc2l6ZT0iMTEiPmhtLnJkczwvdGV4dD48L2c+PC9zdmc+)

Each arrow is a file one job saves and another reads, in the set's own
folder. `bh` is dashed because no file passes from it: the analyst
carries its ranking from `hm`'s first pass to its check pass.

| job | reads | writes |
|----|----|----|
| `ac` or `ac.short` | the built dataset | `ac.rds`, the actuarial life table |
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

`add_job("ac.short", subject = "death", type = "hz")` starts the chain
from the short life table job instead; a set needs only one of the two.
When it has both, the full `ac` saves `ac.rds`. Use the full `ac` when
`hz` reads an `ANALYSIS_SET` or joined data: `ac.short` has neither
setting, and `hp` stops when the two jobs read different data.

A second endpoint is a second chain:
`add_job("hz", subject = "reop", type = "hz")` and the rest. A second
method on the same endpoint, a random survival forest say, takes a
different type, so the two never write over each other’s life table.

## Run them in order

### 1. The life table and the shape: `ac`, then `hz`

These are the only two jobs that choose their data. Set `DATASET`,
`ANALYSIS_SET`, `WHERE`, `ID`, `TIME` and `EVENT` in each, and set them
**the same way in both**: `hp` stops when `ac` and `hz` were built from
different data, with a message naming the job to rerun. The one
exception is `DATASET`: `hz` names `imputed_mean`, the mean-imputed data
an `mi` job made from the built data, while `ac` reads the built data
itself. Mean imputation keeps every row and fills no outcome.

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

`hm` is one job rendered in passes, chosen by its study choice `PASS`:
`"first"`, the default, on the mean-imputed data with the selection
runner’s screen; `"check"`, after `bh`, with `COVARIATES` revised
against its ranking, as often as it takes; and `"final"`, the model the
`hs` jobs read. Each pass saves its own file, `hm-first.rds`,
`hm-check.rds` or `hm.rds`, and only the final pass writes the `hm.rds`
the jobs below read.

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
indicator (`%vars(missing=1, impute=1)`). The `mi` job now writes both:
`imputed_mean`, one row per patient with an `ms_` flag per filled
column, which the chain reads as it reads the study dataset, and
`imputed_mi`, the stacked imputations. Pooling those in `hm` is still to
come.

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

### Between two `hm` renders: the bootstrap screen, `bh`

`bh` reports how often each candidate survived stepwise selection across
bootstrap resamples. It reads a screen its runner saved,
`bh.<subject>.<type>.runner.R`, which
[`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
writes beside the report. The candidate pool and the entry and stay
levels are set in the runner.

The order, as the group builds a model: `hm`’s first pass on the
mean-imputed data, with its runner’s stepwise screen; then `bh` on the
same mean-imputed data and `hz`’s shapes, which ranks the candidates by
how often the screen selects them; then `hm`’s check pass, with
`COVARIATES` revised against that ranking, which can repeat; then
multiple imputation, and `hm`’s final pass on the imputed data. `bh`
saves its ranking as `bh-ranking.rds`, and `hm`’s check pass prints it
beside the covariates it fits, after checking that `bh` screened the
data `hz` fitted.

⚠️ **The ranking informs the choice; it does not make it.** `bh`’s
retained set is not what `hm` fits unless `hm`’s `COVARIATES` are that
set. A reader told the `hm` model was screened by `bh` when it was not
would assume a reliability screen that never ran.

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
same source data, by dataset, file, size and SHA-256, or `hz`‘s dataset
must be registered as made from the one `ac` read, as an `mi` job
registers `imputed_mean`. In that case `hp` reads both jobs’ rows again
and checks they hold the same patients with the same `TIME` and `EVENT`.
A life table and a fit built from different data stop `hp` before it
draws one over the other.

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
