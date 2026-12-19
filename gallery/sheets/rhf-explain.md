# rhf-explain: Random hazard forest: explain

[← The template
gallery](https://ehrlinger.github.io/hvtiRtemplates/gallery/index.md)

# rhf-explain: Random hazard forest: explain

Run sheet

## What it does

Explains a saved hazard forest: the forest's time grid and its hazard on
each step, AUC over follow-up, predicted hazard curves and VarPro
importance over time. It never grows a forest. [See the report it
produces](https://ehrlinger.github.io/hvtiRtemplates/gallery/reports/rhf-explain.md)
on the gallery's synthetic study.

## Prerequisites

- **A study.** The job runs inside a study folder set up with
  `_study.yml`. [Start a new
  study](https://ehrlinger.github.io/hvtiRtemplates/articles/new-study.html)
  shows how.
- **The job it reads from.** Render **rhf-fit** first, in this same set:
  the same `subject` and `type` as this job, which is how it finds what
  that job saved (`rhf.rds`). For a final render, render it final too: a
  final render refuses a hand-off saved from unregistered data.
- **Packages:** `randomForestRHF` (\>= 2.1.0), `ggRandomForests` (\>=
  4.0.1), `hvtiRutilities`, `hvtiPlotR` (\>= 2.8.29). The job checks
  each floor when it starts, so an older library stops it at the top
  rather than partway through.
- **A background run.** A long job starts from the study's R console
  with `hvtiRtemplates::run_job()`, which checks it first and renders it
  in a process that outlives the session.

## Outline

These are the job's own sections, in order. The detail lives in the
template: the comments at each `EDIT:` marker say what to set and why,
and [Work a
job](https://ehrlinger.github.io/hvtiRtemplates/articles/work-a-job.html#find-what-you-have-to-change)
shows three ways to find them.

1.  **Above the first section**: 1 choice marked `EDIT:`.
2.  **Study choices**: 9 choices marked `EDIT:`.
3.  **The forest**: reads what **rhf-fit** saved (`rhf.rds`).
4.  **The forest's time grid**
5.  **Discrimination over follow-up**: fits and caches its results, so a
    later render reloads them (`REFIT <- TRUE` recomputes them).
6.  **Observed against expected**
7.  **Hazard curves**
8.  **Importance**: a long fit (the VarPro cache walks every rule of
    every tree at study size) that will not start in an interactive
    session, from the Render button or from a terminal, so the job runs
    in the background; fits and caches its results, so a later render
    reloads them (`REFIT <- TRUE` recomputes them).
9.  **Partial dependence**: a long fit (each grid value predicts the
    hazard over every interval of the sample) that will not start in an
    interactive session, from the Render button or from a terminal, so
    the job runs in the background; fits and caches its results, so a
    later render reloads them (`REFIT <- TRUE` recomputes them).

## Run it

**Run it in the background.** The fit is long (the VarPro cache walks
every rule of every tree at study size), and a fit run chunk by chunk
dies with the session. From the study's R console,
`hvtiRtemplates::run_job("30_analyses/rhf.explain.<subject>.<type>.qmd")`
(`analyses/` in an older study whose folders carry no number) checks the
job, then renders it in a background process that outlives the session;
add `final = TRUE` for the final render. `hvtiRtemplates::job_status()`
and `hvtiRtemplates::cancel_job()`, given the same path, follow it and
stop it. Once the fit is cached, its chunks run interactively and load
it.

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

Generated from the template by hvtiRtemplates, 1.7.8 · built 2026-12-19.
The template holds the details; this sheet is its outline.
