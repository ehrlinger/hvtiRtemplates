# Analysis report

# Analysis report

Published

2026-12-11 03:20

Code

``` r
SUBJECT <- "dead"
TYPE    <- "question"
.in <- knitr::current_input(dir = TRUE)
suppressPackageStartupMessages(library(hvtiRutilities))
# The study root is the nearest directory above this file holding _study.yml, so
# the report renders the same from the Render button, quarto render, or
# render_job(). The guards in .job_setup() put an unfinished render in a callout,
# so a draft report cannot pass for a final one, and an item whose source job is
# itself a draft carries its own callout.
.job <- hvtiRtemplates:::.job_setup(SUBJECT, TYPE, envir = environment())
.root <- .job$root
set_path <- .job$set_path
.provenance_data <- list()
# The draft banners, if any, and the box under the title, after all the code above.
.job$notice
```

**final** · data: see About this run · rendered by gallery on gallery ·
hvtiRtemplates 1.7.4

## Question

Code

``` r
# Demo: paste the research question from the protocol, word for word. The
# report is judged against this sentence, so do not paraphrase it.
QUESTION <- "Does the early hazard of death differ from the late hazard?"
cat("> ", QUESTION, "\n", sep = "")
```

> Does the early hazard of death differ from the late hazard?

## Item 1: Survival from the parametric fit

Code

``` r
# Demo: name the exhibit as "<job>#<label>".
hvtiRtemplates::ar_item("hz.dead.hz#fig-fit")
```

**Item 1** · `hz.dead.hz#fig-fit`

![](assets/c2965a220f88b884d095fe3f62bb1503.png)

[Download the figure
(PNG)](https://ehrlinger.github.io/hvtiRtemplates/gallery/reports/assets/c2965a220f88b884d095fe3f62bb1503.png)

[The full report of `hz.dead.hz`, in the study
folder](https://ehrlinger.github.io/hvtiRtemplates/gallery/20_distributions/hz.dead.hz.md)

The hazard of the event recorded in dead was modeled as a parametric
multiphase hazard with 2 phases (TemporalHazard 1.4.1), fitted by
maximum likelihood to 800 patients with 445 events.

## Item 2: Parameter estimates

Code

``` r
# Demo: name the exhibit as "<job>#<label>".
hvtiRtemplates::ar_item("hz.dead.hz#tbl-estimates")
```

**Item 2** · `hz.dead.hz#tbl-estimates`

| Phase  | Parameter | Fixed? | Estimate  |
|:-------|:----------|:-------|:----------|
| Early: | DELTA     | Yes    | 0         |
|        | THALF     | No     | 0.0214917 |
|        | NU        | No     | 4.011364  |
|        | M         | No     | -0.305412 |
|        | MUE       |        | 0.038614  |
| Late:  | TAU       | Yes    | 1         |
|        | GAMMA     | Yes    | 1         |
|        | ALPHA     | Yes    | 1         |
|        | ETA       | No     | 0.9073644 |
|        | MUL       |        | 0.070299  |

[The full report of `hz.dead.hz`, in the study
folder](https://ehrlinger.github.io/hvtiRtemplates/gallery/20_distributions/hz.dead.hz.md)

As in Item 1.

## About this run

## About this run

| Group           | Item           | Value                   |
|:----------------|:---------------|:------------------------|
| Run             | Started        | 2026-12-11 03:20:51 EST |
|                 | Ended          | 2026-12-11 03:20:51 EST |
|                 | Duration       | 0 s                     |
|                 | Status         | final                   |
|                 | Rendered by    | gallery                 |
|                 | Host           | gallery                 |
| Job             | File           | ar.dead.question.qmd    |
|                 | Template       | ar                      |
|                 | Subject        | dead                    |
|                 | Type           | question                |
|                 | hvtiRtemplates | 1.7.4                   |
| Reproducibility | renv           | not active              |
|                 | Packages       | hvtiRutilities 1.5.32   |
