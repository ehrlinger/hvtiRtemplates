# Boosted multivariate trees: what nb-boostmtree_fit and nb-boostmtree_explain do

Two templates model a response measured repeatedly over follow-up, such
as an ejection fraction at each echo, with boosted multivariate trees
from the boostmtree package (Pande and colleagues, *Machine Learning*
2017). The data hold one row per visit. `nb-boostmtree_fit` fits the
model, checks it and saves it. `nb-boostmtree_explain` reads that saved
fit and reports importance against noise, partial effects over time and
a sample of patients’ fitted trajectories. It never fits, so every plot
describes the model the fit report judged. [The fit and explain
pipeline](https://ehrlinger.github.io/hvtiRtemplates/articles/pipeline-fit-explain.md)
covers what the pair shares with the forest pairs: the order to run
them, the handoff file and the provenance. For one row per patient and a
single outcome, see [random
forests](https://ehrlinger.github.io/hvtiRtemplates/articles/method-rf.md).

## The mechanism in four steps

Boosting builds a model from many small trees, each fitted to what the
model so far gets wrong, each added in a small step. Step through it on
eight made-up patients measured at four yearly visits, whose response
rises when `x1` is 1 and falls when it is 0. `x2` is noise. Six patients
train the model; two are held out of every tree.

![](data:image/svg+xml;base64,PHN2ZyBpZD0ibmJ4LXBsb3QiIHZpZXdib3g9IjAgMCA3MjAgNDYwIiByb2xlPSJpbWciIGFyaWEtbGFiZWw9IlNpeCBwYXRpZW50cyYjMzk7IG1lYXN1cmVtZW50cyBhdCBmb3VyIHllYXJseSB2aXNpdHMsIHdpdGggdGhlIHRyYWluaW5nIHBhdGllbnRzJiMzOTsgbWVhbiB0cmFqZWN0b3J5LiI+PC9zdmc+)

The stepped diagram needs JavaScript. Its four steps are the first fit,
the training patients' mean at each visit (50, 51, 51.17 and 51.83); the
residuals; one tree split on x1 and a step of half its node means, which
takes the training error from 14.65 to 4.77; and 20 boosting steps,
after which the training error is 0.42 while the held-out error, lowest
at 0.43 after step 8, has risen to 0.80.

The toy is an illustration, not boostmtree’s algorithm. Three things
differ, and the boostmtree help page (version 2.0.15, the fork the
templates install) describes each:

- **The time profile is smooth.** Each terminal node’s trajectory is a
  penalized B-spline in time, not a mean at each visit. The penalty’s
  strength, lambda, is estimated as the fit goes.
- **The repeated measurements are correlated.** A working covariance
  with a within-patient correlation, rho, and a scale, phi, enters the
  update of each node’s coefficients. The fit estimates both.
- **The held-out patients change at every step.** Each step’s tree is
  grown on a subsample of the patients. Each patient’s out-of-bag
  prediction is built only from the steps that left that patient out,
  and the error at each step averages those predictions over all
  patients: the out-of-bag, cross-validated error. Best M is where it is
  lowest.

The trees split on patients, not visits: boostmtree reads each patient’s
first row of predictors, so a predictor is a baseline value. A binary,
nominal or ordinal response is boosted on the logit scale, one component
per level after the first for a binary or nominal response, or per
threshold between levels for an ordinal one.

## nb-boostmtree_fit: does the fit work?

`cv.flag = TRUE` is not a setting. Cross-validation is how the job
chooses Best M, and importance in the explain job needs the out-of-bag
path it records.

| Section | What it shows | What to look for |
|----|----|----|
| Cohort | The data read, any analysis set’s exclusions, and the missing predictors filled before the fit | The visits and patients you meant; how many values were imputed |
| Fit | Code only: the call to `boostmtree()`, the guards on knots, memory and run time | A smoke test with `M` at 100 or fewer before the real fit |
| Does the fit work? | The fit’s settings and size; Best M, its error and the plateau, by response component; the error path; rho, phi and lambda by iteration; observed against out-of-bag fitted values in time bins | A flat error at the right edge; a Best M near `M` only where the error has flattened; fitted means that follow the observed ones |
| Sensitivity to NU and K | With `SENSITIVITY <- TRUE`, Best M and the error over `NU` 0.01 and 0.05 and `K` 3, 5 and 8 | An error that barely moves across the grid |
| Package versions | The boostmtree, randomForestSRC and ggBoostedTrees versions the fit was grown with | The versions the explain job will run under |

**Read the plateau, not Best M alone.** The report gives the span of
iterations whose error is within 1% of the lowest. On a flat curve Best
M is one draw from that span: across 50 seeds at `NU` 0.25 and `M` 400
it ran from 156 to 400. With `N_REFITS` above 0 the report gives Best
M’s range across fits, not its mean, which would depend on `M`.

**Two warnings mean the fit is not finished.** Best M in the last tenth
of `M`, with the error still falling there by more than 0.1%, means `M`
was too small: raise it and refit. Lambda at boostmtree’s ceiling means
the penalty estimate ran away, a sign of a flat trajectory or more knots
than the visit times support.

**`NU` is the lever, and `M` is a ceiling.** Fix the learning rate and
let cross-validation choose how many of the `M` iterations to use. A
smaller `NU` takes smaller steps and needs more of them: 0.01 needs
about five times the `M` of 0.05. Every iteration up to `M` is paid for,
whatever Best M turns out to be.

**Rho, phi and lambda answer different questions.** Phi is how much
variation remains around the fitted trajectories; rho is how strongly a
patient’s visits move together after the fit. Lambda is the roughness
penalty on the time profile, not part of the covariance.

**Decide the scale before fitting.** A continuous response is
squared-error boosting, sensitive to outliers on the raw scale. A fit on
log(y) estimates the mean of log(y); exponentiated, its fitted values
are geometric means, not arithmetic ones, and the template does not
convert them back.

**Missing predictors are filled once, before the fit.** Left to the fit,
each tree would impute at random, and every prediction, partial effect
and importance run would impute again, so a patient’s fitted trajectory
would change from call to call. The fill uses the predictors only, which
pulls their association with the response toward zero.

**A seed reproduces a fit only within one randomForestSRC version.** In
the template’s seed study none of 50 seeds grew the same fit under
randomForestSRC 3.9.0 and 3.10.0, though the fits agreed in
distribution.

## nb-boostmtree_explain: importance, effects and trajectories

| Section | What it shows | What to look for |
|----|----|----|
| The fit | Which saved fit, a warning if this session’s boostmtree or randomForestSRC differs from the fit’s, and the rows it was grown on | No version warning; a `WHERE`, `ID` or `KEY` that differs from the fit’s stops the job |
| Importance | Each predictor’s importance, main effect and interaction with time, against its run’s noise band; a table of how often each cleared it | Predictors that clear the band in most runs, in either panel |
| Partial effects | The fit’s prediction as one predictor moves, a line or point for each follow-up time; continuous and categorical predictors in figures of their own | The shape, and whether it changes over follow-up; the second importance panel, not these curves, measures the interaction with time |
| Trajectories | Out-of-bag fitted trajectories at Best M for `N_TRACES` sampled patients, their observed values, and the cohort’s mean fitted value in ten time bins | For a continuous response, fitted lines near each patient’s points; a descriptive check, not held-out prediction. A warning that a patient was never out of bag by Best M marks a line held at the cohort mean, not a fit; a flat line alone does not, since an intercept-only time design (`d = 0`) is flat by construction |

**Importance is permutation importance on the out-of-bag path.**
`vimp.boostmtree()` permutes a predictor and measures how much the
out-of-bag prediction worsens. It reports the main effect and the
interaction with time separately, so a predictor whose only signal is
its interaction with time shows in the second panel and not the first.

**The noise band comes from shadows.** The fit carries `K_SHADOW` copies
of every predictor, each with its values shuffled between patients, so
they keep the predictors’ distributions and carry no signal. In each run
the band is the largest shadow importance, or 0 if that is negative, for
each panel and each response component, and a predictor is judged
against its own run’s band, never a pooled one. Importance, the relative
increase in out-of-bag error, has a fixed zero but no threshold of its
own, so the band is the reference.

**A share of runs is stability, not significance.** Each run permutes at
random, so a predictor near the band can land on either side of it. In a
simulation in ggBoostedTrees’ help for `boost_shadow()` (100 patients, 5
shadow copies, 50 seeds), strong effects cleared the band in 98% to 100%
of runs, true nulls in 0% to 6%, and borderline effects in 14% to 46%.
Report the share. With `K_SHADOW <- 0` there is no band, importance runs
once, and a predictor’s place in that one run is not a verdict.

**A stand-in can clear the band.** A predictor with no effect of its own
can clear it when it is correlated with one that has an effect. The
shadows cannot catch this: they carry no association with the response,
so they say nothing about a predictor that borrows its association from
another.

**The partial effects are of the SEED fit at Best M.** With
`EFFECT_VARIABLES <- NULL` the job draws the `N_EFFECTS` predictors
whose main effect or interaction cleared its band in the most runs. A
line for each follow-up time, at the deciles of the visit times, shows
whether the effect grows or fades over follow-up.

## Reading a new fit

1.  *Cohort*: the patients and visits used, and how many predictor
    values were imputed.
2.  The fit table: the settings you meant, and the patients and visits
    counted.
3.  No warning under the fit summary. If it says Best M sits at the edge
    with the error still falling, raise `M` and refit.
4.  The error path: flat at its right edge. Read the plateau, not Best M
    alone.
5.  Observed against fitted: out-of-bag fitted means at Best M that
    follow the observed ones in every time bin.
6.  With `SENSITIVITY`, an error that barely moves over `NU` and `K`.
7.  In the explain job, no version warning, then the share of runs each
    predictor cleared its band, in both panels.
8.  For each predictor that clears, ask whether a correlated predictor
    could be standing in for it.
9.  The partial effects, from the full model at Best M, for shape over
    follow-up, and the out-of-bag trajectories for fitted lines near the
    data (for a continuous response).

## The settings

Read from the templates when this site was built, so the defaults here
are the ones that ship.

### nb-boostmtree_fit

| Setting | Default | About |
|:---|:---|:---|
| `DATASET` | `"built"` | The dataset this job reads, by the name \_study.yml registers it under. |
| `ANALYSIS_SET` | `NULL` | A named subset of the study dataset, such as the CABG patients alone, saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole. |
| `WHERE` | `NULL` | Rows to keep, dplyr::filter() style, or NULL to keep every row. |
| `ID` | `"ccfid"` | The identifier of the unit this job counts, one column. |
| `TIME` | `"iv_echo"` | The visit time, in years. The data hold one row per visit, built upstream, so the time is part of what makes a row unique. |
| `KEY` | `c(ID, TIME)` | What makes a row unique. The ID alone does not: a patient has a row per visit. |
| `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY` | `NULL`, `NULL`, `NULL`, `NULL` | Optional, and needs no edit: NULL reads the cohort alone. |
| `IMPUTATION`, `IMPUTATION_USE` | `NULL`, `1` | How missing predictors are filled. With IMPUTATION NULL, the default, this job fills them once, before the fit, with randomForestSRC::impute() on one row per patient (the row boostmtree uses), seeded by SEED, and reports how many it filled. |
| `RESPONSE`, `FAMILY` | `"<response>"`, `"continuous"` | The response measured at each visit, and its kind: “continuous”, “binary”, “ordinal” or “nominal”. |
| `PREDICTORS` | `NULL` | The predictors, or NULL for every other column, which is what the studies this template came from all did. |
| `FACTORS` | `NULL` | Numeric predictors that are codes rather than quantities, to fit as categories, or NULL. |
| `M`, `NU` | `500`, `0.05` | The most boosting iterations, M, and the learning rate, NU. |
| `K`, `N_KNOTS` | `5`, `10` | Terminal nodes per tree, and B-spline knots for the time effect. |
| `SENSITIVITY` | `FALSE` | TRUE refits over a grid of NU (0.01, 0.05) and K (3, 5, 8), each fit cross-validated with M scaled so M \* NU is held fixed, and reports Best M and the cross-validated error for each. |
| `MTRY` | `NULL` | Predictors tried at each split of each tree, or NULL for every one of them, boostmtree’s default. |
| `CORES` | `if (.Platform$OS.type == "windows") 1 else 4` | Cores for the cross-validated fit, whose cost grows with the square of the number of patients; about 80% of it runs in parallel, so speed levels off near 4 to 5 times however many cores you give it. |
| `SEED` | `2026` | Seeds the fit (and each refit, under SEED + i), so the report reproduces. |
| `K_SHADOW` | `5` | Shadow copies of every predictor, fitted beside the real ones. |
| `N_REFITS` | `0` | Extra fits, each grown like the main fit under seed SEED + i and cached on its own. |
| `REFIT` | `FALSE` | Set TRUE after changing a choice above. A cache whose inputs changed stops the render instead of returning the old fit; TRUE recomputes it. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |

### nb-boostmtree_explain

| Setting | Default | About |
|:---|:---|:---|
| `WHERE`, `ID`, `KEY` | `NULL`, `NULL`, `NULL` | The fit’s selection is used; set any of these only to confirm it. |
| `N_VIMP` | `10` | Importance runs on each fit the fit job saved (the SEED fit and its N_REFITS refits), so N_VIMP \* (1 + N_REFITS) in all. |
| `CORES` | `if (.Platform$OS.type == "windows") 1 else 4` | Cores for the importance runs, one run per core. Each core is a forked copy of R holding the fit, so memory limits CORES on a large study. |
| `SEED` | `2026` | Seeds the importance runs, run j on fit i under SEED + j + 1000 \* i (the SEED fit is fit 0), so no two runs share a permutation, and the sample of patients the trajectory plot draws. |
| `EFFECT_VARIABLES`, `N_EFFECTS`, `N_TRACES` | `NULL`, `6`, `100` | The variables to draw partial effects for, or NULL for the N_EFFECTS whose main effect or interaction with time cleared its noise band in the most runs, ties broken by median importance. |
| `REFIT` | `FALSE` | Set TRUE after changing a choice above. A cache whose inputs changed stops the render instead of returning the old fit; TRUE recomputes it. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |
