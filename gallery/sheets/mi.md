# mi: Multiple imputation

[← The template
gallery](https://ehrlinger.github.io/hvtiRtemplates/gallery/index.md)

# mi: Multiple imputation

Run sheet

## What it does

Fills missing values after the study's vars pieces have made its
transformed columns: the mean, or M completed datasets by chained
equations or random forests, informed by the outcome and never imputing
it. Leaves out a column past MAX_MISSING, checks every observed value is
kept, and registers the completed data as imputed_mean or imputed_mi
after a draft is read. [See the report it
produces](https://ehrlinger.github.io/hvtiRtemplates/gallery/reports/mi.md)
on the gallery's synthetic study.

## Prerequisites

- **A study.** The job runs inside a study folder set up with
  `_study.yml`. [Start a new
  study](https://ehrlinger.github.io/hvtiRtemplates/articles/new-study.html)
  shows how.
- **The study's data.** `DATASET` names the registered dataset it reads
  (`"built"` unless you change it). A draft can read a build that is not
  registered yet, so you can start before the build is final, and the
  report then says it is a draft. A final render reads registered data
  only: register the build with `hvtiRutilities::update_manifest()`
  first.
- **Optional: the job it can read from.** Some of its choices read a
  saved result from **bl**. Left as the template sets them, the job runs
  without one. A choice that names one needs that job rendered first, in
  the set the choice names. For a final render, render it final too: a
  final render refuses a hand-off saved from unregistered data.
- **Packages:** `hvtiRutilities`, `hvtiRimputation` (\>= 0.1.6),
  `hvtiPlotR`. The job checks each floor when it starts, so an older
  library stops it at the top rather than partway through.

## Outline

These are the job's own sections, in order. The detail lives in the
template: the comments at each `EDIT:` marker say what to set and why,
and [Work a
job](https://ehrlinger.github.io/hvtiRtemplates/articles/work-a-job.html#find-what-you-have-to-change)
shows three ways to find them.

1.  **Above the first section**: 1 choice marked `EDIT:`.
2.  **Study choices**: 17 choices marked `EDIT:`; reads the study data.
3.  **What is imputed**
4.  **`bl`'s list beside IMPUTE**: reads a saved result from the job its
    choices name, when they name one.
5.  **Imputation**
6.  **The completed data**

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

Generated from the template by hvtiRtemplates, 1.7.4 · built 2026-12-11.
The template holds the details; this sheet is its outline.
