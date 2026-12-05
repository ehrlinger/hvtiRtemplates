# vt-survival_fit: Virtual twins: survival fit

[← The template
gallery](https://ehrlinger.github.io/hvtiRtemplates/gallery/index.md)

# vt-survival_fit: Virtual twins: survival fit

Run sheet

## What it does

Per-arm survival forests, swapped-arm twin curves and a per-patient RMST
difference, for the patients a vt-eligibility set judged eligible. [See
the report it
produces](https://ehrlinger.github.io/hvtiRtemplates/gallery/reports/vt-survival_fit.md)
on the gallery's synthetic study.

## Prerequisites

- **A study.** The job runs inside a study folder set up with
  `_study.yml`. [Start a new
  study](https://ehrlinger.github.io/hvtiRtemplates/articles/new-study.html)
  shows how.
- **The study's data.** `DATASET` names the registered dataset it reads
  (`"study"` unless you change it). A draft can read a build that is not
  registered yet, so you can start before the build is final, and the
  report then says it is a draft. A final render reads registered data
  only: register the build with `hvtiRutilities::update_manifest()`
  first.
- **The job it reads from.** Render **vt-eligibility** first; its
  choices marked `EDIT:` name the file it saved and the set it sits in.
  For a final render, render it final too: a final render refuses a
  hand-off saved from unregistered data.
- **Optional: the job it can read from.** Some of its choices read a
  saved result from **vp-fit**. Left as the template sets them, the job
  runs without one. A choice that names one needs that job rendered
  first, in the set the choice names. For a final render, render it
  final too: a final render refuses a hand-off saved from unregistered
  data.
- **Packages:** `randomForestSRC`, `hvtiRpropensity`, `hvtiPlotR` (\>=
  2.8.26), `hvtiRutilities`. The job checks each floor when it starts,
  so an older library stops it at the top rather than partway through.

## Outline

These are the job's own sections, in order. The detail lives in the
template: the comments at each `EDIT:` marker say what to set and why,
and [Work a
job](https://ehrlinger.github.io/hvtiRtemplates/articles/work-a-job.html#find-what-you-have-to-change)
shows three ways to find them.

1.  **Above the first section**: 1 choice marked `EDIT:`.
2.  **Study choices**: 20 choices marked `EDIT:`.
3.  **Cohort**: reads the study data; reads a saved result from the job
    its choices name.
4.  **Predictors**: reads a saved result from the job its choices name,
    when they name one.
5.  **The observed outcome**
6.  **Eligibility**
    - **Eligible, with a predictor value the arm does not cover**
7.  **The arm forests**: fits and caches its results, so a later render
    reloads them (`REFIT <- TRUE` recomputes them).
8.  **Twin curves**
9.  **The difference in restricted mean survival time**
10. **Observed against expected**
    - **The average expected curve**
11. **Handoff**: saves `vt.rds`, which **vt-survival_explain** reads.

## Run it

**Render a draft as you go.** `render_job(job)` runs the whole job in a
clean R session and writes the report beside it. Render early and often:
while any `EDIT:` marker is left, the report opens with a DRAFT banner
listing them, and its numbers are not a result. [Work a
job](https://ehrlinger.github.io/hvtiRtemplates/articles/work-a-job.html#render-as-you-go)
explains why to render rather than run chunks by hand.

**Then the final.** Once no marker is left,
`render_job(job, final = TRUE)` renders the accepted result. It refuses
an open marker, a skipped chunk, `stop_here()` and unregistered data,
and it records the job's provenance beside the report.

## Where to go next

- **vt-survival_explain** reads what this job saves (`vt.rds`). Add it
  to the same set, with this job's `subject` and `type`, because that
  shared pair is how it finds the file:
  `add_job("vt.survival_explain", subject = "<subject>", type = "<type>")`.

Generated from the template by hvtiRtemplates, 1.7.1 · built 2026-12-05.
The template holds the details; this sheet is its outline.
