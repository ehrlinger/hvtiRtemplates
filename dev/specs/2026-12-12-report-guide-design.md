# Reader guidance in the analysis templates

Date: 2026-12-12. Decisions by John on 2026-12-12; the rest settled from the code.

## Problem

A rendered job says what each figure and table computes, but not why it is there or how to read it. The guidance the
templates do carry is caveats: `rhf-explain` warns that NA importance means untested, that hazard paths are not
calibrated, and that a ranking needs two or three seeds. Nothing says what a good tuning curve looks like, what iAUC
to expect, or when a partial dependence curve has too few deaths behind it.

This matters most in the machine learning templates, where a new analyst has no habit to fall back on, and where an
experienced one reading a VarPro importance table or a hazard forest's partial dependence for the first time is new
too. It came up reading the Hsich waitlist forests (2026-12-11 and 12): the reading had to be worked out each time.

## What changes

Each figure and table in a guided template is followed by a note in four labelled parts. The notes appear in a draft
render and are dropped from a final one, unless the study says otherwise.

### Audience and switch (decided)

The notes serve both analysts and collaborators. They are on by default in drafts and off in a final render; one
`_study.yml` key overrides that for the whole study.

    report_guide: draft    # default, also when the key is absent
    report_guide: always   # notes in final reports too, e.g. for a clinician reader
    report_guide: never    # a team that knows the templates

Any other value stops the render with an error naming the three.

### Where the decision is made (decided)

Inside the job, not in `render_job()`. A job already decides whether it is final itself, from `HVTI_TEMPLATE_STRICT`,
so a render from the editor's Render button, from bare Quarto and from `render_job()` cannot disagree. Quarto
metadata passed by `render_job()` would break that: the Render button would never see it.

A new exported helper returns the decision:

    hvtiRtemplates::show_guide(root)   # TRUE or FALSE

`root` is the study root. `show_guide()` reads `report_guide` from `_study.yml` there with `yaml::read_yaml()`, not
through `study_config()`, so a study whose config fails an unrelated check still gets an answer, and reads strict from
`HVTI_TEMPLATE_STRICT` with `.strict_render()`, the rule `stop_here()` uses. `draft` gives `!strict`; `always` gives
`TRUE`; `never` gives `FALSE`. A study root with no `_study.yml` gets `draft`.

`.job_setup()`, which every template's setup chunk already calls, adds `show_guide = show_guide(root)` to the list it
returns, so a template reads `.job$show_guide` and its setup chunk does not change.

### What a note looks like (decided)

A knitr `asis` chunk directly after the figure or table chunk:

    ```{asis, echo = isTRUE(.job$show_guide)}
    ::: {.callout-tip collapse="true" title="How to read this"}
    **Why it's here.** One sentence.

    **What to look for.** What a good result looks like, with typical values where they help.

    **Warning signs.** What means stop and check.

    **Method.** What the figure computes, for a reader new to the method. Optional.
    :::
    ```

The `asis` engine writes its body into the document as markdown when `echo` is `TRUE` and writes nothing when it is
`FALSE`. The text is dropped, not hidden, and stays plain markdown in the source. The callout is collapsed, so a
shown note costs one line until it is opened.

`isTRUE()` reads a `.job` with no `show_guide`, from an older installed package, as off rather than failing. A note
for an exhibit that is drawn only some of the time adds the same condition the exhibit's chunk tests, as
`echo = isTRUE(.job$show_guide) && length(PD_VARS) > 0`, so a draft shows no note for a figure it did not draw.

Why it's here, What to look for and Warning signs are required. Method is for the machine learning figures; a
Kaplan-Meier or hazard figure seldom needs it.

### Where the text lives (decided)

Inline in each template. A copied job carries everything it needs, as every template's header says, so a report's
notes match the template version it came from and a study can adjust a note for its own data. Sibling families
(`rfs`/`rfc`/`rfr`; `bh`/`bl`/`bc`/`br`) repeat text; the coverage test below keeps every copy complete.

Rejected: a central guide file in the package, inserted at render (a job's report would change when the package
updates, without the job changing), and shared `{{< include >}}` snippets (a copied job would depend on files
outside itself).

### What stays as it is

The caveats already in the templates (NA importance, uncalibrated hazard paths, ranking across seeds, exposure before
a partial dependence curve) stay visible prose. They matter in a final report too, so they do not move behind the
switch. A note points back to them rather than repeating them.

Jobs copied before this change do not call `show_guide()` and render as before. A study gets the notes when it next
scaffolds a job.

## Rollout

One PR per family. This spec covers the first.

1. **`rhf-fit`, `rhf-explain`** (this PR), with `show_guide()`, the `_study.yml` key and the coverage test.
2. `rfs`, `rfc`, `rfr` fit and explain.
3. `vp-*`, `vt-*`, `sid-*`, `nb-boostmtree_*`.
4. `hz`, `hm`, `bh`, `bl`, `bc`, `br`, `hp`.
5. Descriptive and dataset templates, if still wanted.

## The `rhf` notes (this PR)

Fourteen notes. The outline below is what each says; the text is written in John's voice (`ehrlinger-writing`).

| Chunk | Why it's here | What to look for | Warning signs | Method |
|---|---|---|---|---|
| fit `tbl-data` | Confirms the rows the forest is grown on | Patients, intervals and events match the source model | Counts that differ from the upstream model, unexplained | none |
| fit `tbl-cohort` | The cleanup before the fit | Few rows dropped, none carrying an event | A dropped row with an event; a patient vanishing | none |
| fit `tbl-lookahead` | A value that changes on a final interval leaks the future into the fit | 0 in both rows | Any count above 0 | How a final interval is checked |
| fit `fig-tuning` | Tree size is the setting a hazard forest is most sensitive to | A clear minimum inside the searched range | Minimum at the edge of the search; a flat curve | Out-of-bag risk; what `tune.treesize.rhf()` searches |
| explain `tbl-data` | The explain job reads the forest the fit made | Same counts as the fit | Any mismatch | none |
| `fig-auc-cumulative`, `fig-auc-incident` | Discrimination over follow-up | Above 0.5 throughout; incident AUC answers "who dies now" | Dips late, where few remain at risk | Cumulative against incident AUC(t) |
| `tbl-auc` | One-number summary | Typical values for the study | A difference between models smaller than the seed-to-seed spread | Uno's iAUC, and why not `iAUC.std` |
| `fig-hazard`, `fig-chf` | What the forest predicts along a patient's path | Relative risk: whose path rises, and when | Reading a path as a survival probability (see the calibration caveat) | none |
| `fig-importance`, `tbl-importance` | Which predictors matter, and when | A top tier that holds across windows and seeds | Ranks below the top few; NA read as unimportant | How VarPro builds importance from rules |
| `tbl-pd-exposure` | Whether a curve has data behind it | Deaths at each importance point | Points with few deaths | none |
| `fig-partial` | The shape of a predictor's effect | Flat, threshold or monotone; which window it appears in | Shape at the grid's ends; a marginal effect read as joint | Partial dependence built from `predict()` |

Typical values come from the first real use (Hsich waitlist, 2,325 patients, 291 deaths): cumulative iAUC near 0.92,
incident 0.78 to 0.83 across three seeds. They are given as one study's values, not as thresholds.

## Tests

- **`show_guide()`**: strict on and off, crossed with `draft`, `always`, `never` and an absent key; a bad value
  errors and names the three.
- **Coverage**: for each template on an opt-in list (`rhf-fit`, `rhf-explain` in this PR), every chunk labelled
  `fig-*` or `tbl-*` is followed, before the next code chunk or heading, by an `asis` chunk with `echo = .job$show_guide`
  whose body has the three required labels. The list grows with each rollout PR.
- **Both modes**: a scaffolded `rhf` pair on a small simulated data set, rendered once as a draft (notes present) and
  once strict (notes absent). If the render is too slow for the suite, the test runs the setup and one guided chunk
  through knitr rather than the whole job.

## Housekeeping

- A `news/feat-report-guide.md` fragment. No `Version:` bump and no template-history rebuild in this PR: both happen
  in the next bump commit, as `AGENTS.md` sets out.
- `show_guide()` gets markdown roxygen with `@return` and an example; `devtools::document()` is run and `man/` and
  `NAMESPACE` committed. pkgdown indexes it automatically (no `reference:` section).
- The two templates already have `.lintr` file keys; the `asis` chunks add no R code to lint.
- `inst/templates/README.md` gets a short section on the notes and the `report_guide` key.

## Open

- Whether the always-on caveats should later take the same four-part form inside a separate, never-switched
  callout. Not in this PR.
