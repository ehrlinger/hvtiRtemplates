# vt-eligibility: Virtual twins: eligibility

[← The template
gallery](https://ehrlinger.github.io/hvtiRtemplates/gallery/index.md)

# vt-eligibility: Virtual twins: eligibility

Run sheet

## What it does

Which patients each arm can speak for, judged by Gower distance, SID
distance, an isolation forest, impute.ood or outpro, combined by a
stated rule, before any outcome is read, with figures of the judgment
and an eligibility set for vt-survival_fit. [See the report it
produces](https://ehrlinger.github.io/hvtiRtemplates/gallery/reports/vt-eligibility.md)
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
- **Optional: the jobs it can read from.** Some of its choices read a
  saved result from **sid-fit** or **vp-fit**. Left as the template sets
  them, the job runs without one. A choice that names one needs that job
  rendered first, in the set the choice names. For a final render,
  render them final too: a final render refuses a hand-off saved from
  unregistered data.
- **Packages:** `randomForestSRC`, `cluster`, `hvtiRpropensity`,
  `hvtiPlotR` (\>= 2.8.29), `hvtiRutilities`. The job checks each floor
  when it starts, so an older library stops it at the top rather than
  partway through.

## Outline

These are the job's own sections, in order. The detail lives in the
template: the comments at each `EDIT:` marker say what to set and why,
and [Work a
job](https://ehrlinger.github.io/hvtiRtemplates/articles/work-a-job.html#find-what-you-have-to-change)
shows three ways to find them.

1.  **Above the first section**: 1 choice marked `EDIT:`.
2.  **Study choices**: 24 choices marked `EDIT:`.
3.  **Cohort**: reads the study data.
4.  **The variables judged on**: reads a saved result from the job its
    choices name, when they name one.
5.  **Eligibility**: reads a saved result from the job its choices name,
    when they name one.
    - **Who is out of distribution**
    - **Eligible, with a value the arm does not cover**
    - **How far the rules overlap**
    - **The judgment, drawn**
6.  **Handoff**: saves `elig.rds`, which **vt-survival_fit** can read.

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

- **vt-survival_fit** can read what this job saves; its choices marked
  `EDIT:` name the file and its set. Add it with
  `add_job("vt.survival_fit", subject = "<subject>", type = "<type>")`.

Generated from the template by hvtiRtemplates, 1.7.8 · built 2026-12-19.
The template holds the details; this sheet is its outline.
