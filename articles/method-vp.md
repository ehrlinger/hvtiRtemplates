# VarPro: what the vp templates do

Four templates use VarPro, variable priority from forest rules (the
varPro package). `vp-fit` screens a set of candidate predictors against
an outcome and saves what it selected. `vp-explain` draws VarPro’s
partial dependence for that selection, and `vp-individual` each
patient’s local gradient. `vp-dependence` stands apart: it needs no
outcome, and asks how the study’s variables depend on each other. All
four are **in flight**: each is built from one study’s analysis, and a
second study running it through moves it to shipped.

VarPro is a **screen, not a selection**. It says which candidates beat
chance in this fit, and how often they do across refits; a model job
then decides what enters a model. [The fit and explain
pipeline](https://ehrlinger.github.io/hvtiRtemplates/articles/pipeline-fit-explain.md)
covers what the pairs share: the order to run them, the handoff file and
the provenance. For forests whose importance and dependence describe one
fitted model, see [random
forests](https://ehrlinger.github.io/hvtiRtemplates/articles/method-rf.md).

## The mechanism in four steps

VarPro grows a forest, reads its branches as rules, and asks what
happens to the outcome when one condition of a rule is dropped. Step
through it on 17 made-up patients whose outcome depends on `x1` and not
on `x2`.

![](data:image/svg+xml;base64,PHN2ZyBpZD0idnB4LXBsb3QiIHZpZXdib3g9IjAgMCA3MjAgNDYwIiByb2xlPSJpbWciIGFyaWEtbGFiZWw9IlBhdGllbnRzIHBsb3R0ZWQgYnkgeDEgYW5kIHgyLCB3aXRoIGEgZm9yZXN0IHJ1bGUgYW5kIGl0cyBuZWFyLW1pc3Mgc2V0cy4iPjwvc3ZnPg==)

The stepped diagram needs JavaScript. Its four steps are a rule,
releasing x1 (mean outcome 3.06 in the rule against 6.98 in its
near-miss set), releasing x2 (3.06 against 3.10), and combining the rule
scores across trees into z, judged against permuted noise.

A regression compares mean outcomes and a classification compares class
proportions. A survival screen compares a number per patient that a
preliminary survival forest estimates, the ensemble mortality. The
varPro package’s own `varpro()` help page, under “How the comparisons
work”, is the source for these steps.

## vp-fit: what was tested, what beat noise, and whether it holds

VarPro’s own importance plot cannot say three things, and the report is
built around them.

- **Was each variable tested?** A variable is *eligible* when VarPro
  built release rules for it, and *tested* when it was scored in at
  least `TRIM` (one in ten) of the trees. A factor counts by its best
  single level. Untested is not unimportant: z = 0 at low coverage is no
  information.
- **Does it beat noise?** `NOISE_N` permuted copies of real candidates
  go in before the fit, half from categorical candidates and half from
  continuous ones. A candidate is selected when its z beats the best
  tested noise column of its own kind. varPro’s fixed cutoff, 0.79, does
  not carry from one fit to another, because z shrinks as more variables
  share each tree. Categorical noise is rarely tested, so a categorical
  bar of 0 falls back to the continuous one, the stricter: the rule errs
  toward missing a real categorical effect rather than admitting a false
  one.
- **Does the selection hold?** The screen is refitted `REPEATS` times,
  each on `SUBSAMPLE` of the patients with fresh noise, so the patients
  and the noise both move. A refit that did not test a variable has no
  vote on it.

| Section | What it shows | What to look for |
|----|----|----|
| Cohort | The data read, any analysis set’s exclusions, and missing values: supplied, imputed, used | How many patients `NA_ACTION` kept; a predictor over `MAX_MISSING` stops the job |
| Noise | Code only: the permuted copies added. The Coverage funnel counts them | Enough noise columns tested to set a bar |
| Fit | Code only: the call to `varpro()` and the bar each kind is judged by | The setting you meant: exploration or parsimonious |
| Coverage | A table of each candidate’s coverage, z, bar and verdict; the funnel from candidates to selected; z against coverage; VarPro’s importance plot with and without noise | Few untested candidates (over `MAX_UNTESTED` stops the render); selected variables clear of their bar |
| Stability | How often each candidate was tested, and selected when tested, across the refits | Selected in most refits that tested it; one selected now and then is the screen’s own noise |
| Reading the result | The cautions below, in the report |  |

Read the stability table before the coverage table. A refit votes on a
variable only if it tested it, and a variable tested in fewer than
`MIN_TESTED_SHARE` of the refits is not examined: it is neither handed
on nor rejected. When refits are run and `SELECT_SHARE` is set, the set
handed on is every examined variable that at least `SELECT_SHARE` of the
refits testing it selected. With `REPEATS <- 0` or `SELECT_SHARE <- NA`
the full fit’s selection is handed on, and the refits, if any, are a
note on its stability. `vp.rds` records which.

**Tested is not detectable.** In the simulation behind the template, a
cohort of 1,900 patients had 60 events, and a binary predictor present
in 10% of them carried a hazard ratio of 2.7. With 6 candidates tried
per split it was tested in 12% to 25% of trees and never scored z above
0.3. Count the events among the patients who have a rare predictor
before reading its z.

**A stand-in scores like the real thing.** A noise variable correlated
0.7 with a real one scored z above 0 in 15 of 16 fits, and above the
real one in 2. Permuted noise cannot catch this, so check the
correlations within the selected set.

**The exploration setting is the default.** varPro’s own defaults first
weight the candidates by a preliminary screen, keep only the ones it
favors and build no rules for the rest, which in the template’s
simulation left about 11 of 30 candidates tested. The template turns
that weighting off (`SPLIT_WEIGHT <- FALSE`) and tries
`ceiling(sqrt(p))` candidates at each split, so a binary predictor, with
one cut point against a continuous one’s hundreds, still gets split:
about 28 of 30 were tested. The parsimonious screen is in the study
choices, commented out, and may trip `MAX_UNTESTED`.

## vp-explain and vp-individual: the selected set, two ways

Both read `vp.rds` and never fit VarPro, so they describe exactly the
screen `vp-fit` judged. Each decides what to draw its own way.
`vp-explain` lists and does not draw a selected variable the full fit
did not test, since its curve would rest on almost no rules.
`vp-individual` draws any selected variable that has a gradient for at
least one patient, so a variable the refits handed on can appear there
and not in `vp-explain`.

**`vp-explain`** draws VarPro’s partial dependence: a solid line for the
nonparametric partial effect and a dashed one for the parametric fit, or
box plots by level for a categorical predictor. For a survival screen
the partials are at `HORIZON`, in the units of the fit’s time variable,
so 5 for years or 1826 for days. A horizon past the longest follow-up
stops the job rather than draw a flat curve.

**`vp-individual`** draws each patient’s gradient from
[`varPro::ivarpro()`](https://www.randomforestsrc.org/reference/ivarpro.html):
how steeply the screen’s prediction changes with a predictor near that
patient.

- A gradient is a slope of the prediction, not of the outcome. For
  survival the prediction is the ensemble mortality, a relative risk
  score in expected events, not a probability.
- The sign is a direction near that patient. Gradients that change sign
  across patients mean the predictor does not act the same way on all of
  them.
- No gradient is no estimate, not no effect: no rule released that
  predictor near that patient.
- Spread is where an interaction would show, not proof of one; a model
  job tests that.
- For a two-class outcome the first class is explained, class 0 for a
  0/1 outcome, so the other’s sign is reversed.

## vp-dependence: how the variables depend on each other

`vp-dependence` grows an unsupervised forest (`uvarpro()`) on the
variables and permuted noise copies, with no outcome. Each rule that
releases a variable picks out a group of patients and its near-miss set.
For each such rule `get.beta.entropy()` fits a logistic lasso asking
which other variables separate the rule’s patients from its near-miss
set, and the matrix entry averages those coefficients over the rules. An
edge is drawn where that strength beats the largest any noise column
reached, and refits on subsamples show which edges hold.

| Section | What it shows | What to look for |
|----|----|----|
| Data | The rows read and missing values |  |
| Noise | Code only: the noise added in proportion to the variables |  |
| Fit | Code only: the call to `uvarpro()` |  |
| Coverage | Whether the forest examined each variable | The render stops when more are unexamined than both `MAX_UNTESTED` and `MIN_UNTESTED` allow |
| The dependence matrix | The noise bar; a graph of the edges that clear it; a clustered heatmap of every pair at any strength | Edges far above the bar; the heatmap for pairs below it |
| Stability | How often each edge cleared its refit’s bar, and how often each variable was in the signal set | Edges that hold in most refits that examined their tail |
| Reading the result | The cautions below, in the report |  |

- **An edge is dependence in the data, not a cause.** The arrow reads:
  the variable at the head helps separate the contrast of the variable
  at the tail.
- **No edge is not independence.** The heatmap shows every pair at any
  strength, and an unexamined variable says nothing.
- **The bar is chance measured in this fit.** varPro’s fixed 0.25 is
  reported beside it, and used only when no noise column earned any
  weight.
- **An outcome among the variables** (`OUTCOME`) shows where it sits in
  the structure; it is not prediction.
- **`MAX_TREE` is the lever for coverage.** In the template’s
  simulations 1,000 trees gave every variable a rule at every seed; 500
  left one or two of 31 without one at 6 of 20 seeds.

## Reading a new screen

1.  *Cohort*: the patients used, and what `NA_ACTION` did with the
    missing values.
2.  The funnel: how many candidates were eligible and tested. Many
    untested means the setting, not the data, decided.
3.  *Stability*: which variables are selected in most refits that tested
    them.
4.  *Coverage*: z against coverage, and each selected variable’s margin
    over its bar.
5.  For each selected variable, ask whether a correlated variable could
    be standing in for it.
6.  For a rare binary candidate, count its events before reading its z.
7.  `vp-explain`: the shapes, at a horizon in the right units.
8.  `vp-individual`: sign changes and spread across patients, as leads
    for a model job to test.
9.  Take the stable set to a model job. The screen does not choose the
    model.

## The settings

Read from the templates when this site was built, so the defaults here
are the ones that ship.

### vp-fit

| Setting | Default | About |
|:---|:---|:---|
| `DATASET` | `"built"` | The dataset this job reads, by the name \_study.yml registers it under. |
| `ANALYSIS_SET` | `NULL` | A named subset of the study dataset, such as the CABG patients alone, saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole. |
| `WHERE` | `NULL` | Rows to keep, dplyr::filter() style, or NULL to keep every row. |
| `ID` | `"ccfid"` | The identifier of the unit this job counts, one column. |
| `KEY` | `ID` | The column or columns that make each row unique, checked as the data are read. |
| `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY` | `NULL`, `NULL`, `NULL`, `NULL` | Optional, and needs no edit: NULL reads the cohort alone. |
| `TIME`, `EVENT`, `RESPONSE` | `"iv_dead"`, `"dead"`, `NULL` | The outcome. A survival screen names TIME and EVENT (coded 1 = event, 0 = censored) and leaves RESPONSE NULL; a classification or regression screen sets TIME and EVENT to NULL and names RESPONSE. |
| `PREDICTORS` | `c("age", "female", "hx_chf")` | The candidate predictors. Name them rather than taking every column: a built dataset carries identifiers, dates and derived outcomes, and a screen will select a date that quietly encodes follow-up. |
| `NOISE_N` | `20` | How many permuted noise columns to add, split evenly between categorical and continuous candidates. |
| `TRIM` | `0.1` | The share of trees a variable must be scored in to count as tested. |
| `NA_ACTION` | `"na.impute"` | Missing predictor values. varPro removes every patient with a missing value and ignores na.action, so the choice is made here, before it runs. |
| `MAX_MISSING` | `0.4` | The largest share of patients a predictor may be missing in and still be imputed. |
| `MAX_UNTESTED` | `0.1` | The largest share of real candidates that may go untested. |
| `NTREE`, `MTRY`, `NODESIZE_EXTERNAL`, `MAX_TREE`, `MAX_RULES_TREE`, `SPLIT_WEIGHT`, `SPARSE` | `500`, `NULL`, `NULL`, `150`, `150`, `FALSE`, `FALSE` | varPro’s forest. The defaults are the exploration setting, which tests as many candidates as it can: no guided split weights, so every candidate gets release rules. |
| `NVAR` | `30` | Read only when SPLIT_WEIGHT is TRUE. |
| `REPEATS`, `SUBSAMPLE` | `20`, `0.632` | The stability check. REPEATS refits, each on SUBSAMPLE of the patients drawn without replacement and with a fresh noise draw. |
| `SELECT_SHARE` | `0.5` | The share of the refits that must select a variable for it to be handed to vp-explain and vp-individual. |
| `MIN_TESTED_SHARE` | `0.5` | The share of the refits that must have tested a variable before their vote counts. |
| `SEED` | `2026` | The seed. It is part of every cache key, seeds R’s generator before each random step, and is handed to varpro() as `seed =`, negated as randomForestSRC documents. |
| `REFIT` | `FALSE` | Set TRUE after changing a choice above. A cache whose inputs changed stops the render instead of returning the old result; TRUE recomputes only the caches that are out of date. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |

### vp-explain

| Setting | Default | About |
|:---|:---|:---|
| `WHERE`, `ID`, `KEY` | `NULL`, `NULL`, `NULL` | The screen’s selection is used; set any of these only to confirm it. |
| `PARTIAL_VARS` | `NULL` | The variables to draw, named in place of the selected set. |
| `SCALE`, `HORIZON` | `"surv"`, `5` | For a survival screen, the scale and the horizon of the partials. |
| `SEED` | `2026` | The seed for the partials. It is part of their cache key. |
| `REFIT` | `FALSE` | Set TRUE after changing a choice above. A cache whose inputs changed stops the render instead of returning the old result; TRUE recomputes only the caches that are out of date. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |

### vp-individual

| Setting | Default | About |
|:---|:---|:---|
| `WHERE`, `ID`, `KEY` | `NULL`, `NULL`, `NULL` | The screen’s selection is used; set any of these only to confirm it. |
| `SHOW` | `NULL` | The variables to draw, named in place of the selected set. |
| `SCALE` | `"local"` | The gradient scale. “local” measures each slope over the spread of the patients near it; “global” over the predictor’s spread in the whole cohort; “none” per unit of the predictor. |
| `TARGET` | `NULL` | When the fit explains several targets (a multiclass outcome), the one to draw, by name. |
| `SEED` | `2026` | The seed. It is set before ivarpro() and is part of its cache key. |
| `REFIT` | `FALSE` | Set TRUE after changing a choice above. A cache whose inputs changed stops the render instead of returning the old result; TRUE recomputes only the caches that are out of date. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |

### vp-dependence

| Setting | Default | About |
|:---|:---|:---|
| `DATASET` | `"built"` | The dataset this job reads, by the name \_study.yml registers it under. |
| `ANALYSIS_SET` | `NULL` | A named subset of the study dataset, such as the CABG patients alone, saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole. |
| `WHERE` | `NULL` | Rows to keep, dplyr::filter() style, or NULL to keep every row. |
| `ID` | `"ccfid"` | The identifier of the unit this job counts, one column. |
| `KEY` | `ID` | The column or columns that make each row unique, checked as the data are read. |
| `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY` | `NULL`, `NULL`, `NULL`, `NULL` | Optional, and needs no edit: NULL reads the cohort alone. |
| `VARIABLES` | `c("age", "female", "hx_chf")` | The variables whose dependence on each other this job studies. |
| `OUTCOME` | `NULL` | Optional outcome columns, entered as plain variables to see where the outcome sits among them. |
| `ORDINAL` | `NULL` | Graded variables to enter as numbers (a grade 0-3, a count). |
| `NOISE_N` | `20` | How many permuted noise columns to add, split between categorical and continuous variables in proportion to the variables. |
| `NTREE` | `1000` | The unsupervised forest. Below about 100 trees the noise reaches almost as high as a real link, so the bar loses its meaning. |
| `MAX_TREE`, `MAX_RULES_TREE` | `1000`, `20` | The rules uvarpro() builds. It samples MAX_TREE of the trees (all of NTREE at most) and up to MAX_RULES_TREE branches in each, and a variable is examined only through the rules that release it: too few and a variable that rarely splits gets no rule and is never looked at. |
| `MAX_UNTESTED`, `MIN_UNTESTED` | `0.1`, `1` | How many of the variables (VARIABLES and OUTCOME) may go unexamined, with no release rule in the full fit, before the render stops. |
| `THRESHOLD_FIXED` | `0.25` | The fixed edge cutoff the noise bar is reported beside, and falls back to when no noise column earned any weight. |
| `REPEATS`, `SUBSAMPLE` | `10`, `0.632` | The stability check. REPEATS refits, each on SUBSAMPLE of the patients drawn without replacement and with a fresh noise draw. |
| `NA_ACTION` | `"na.impute"` | Missing values. uvarpro() removes every patient with a missing value and ignores na.action, so the choice is made here. |
| `MAX_MISSING` | `0.4` | The largest share of patients a variable may be missing in and still be imputed. |
| `SEED` | `2026` | The seed. It is part of every cache key, seeds R’s generator before the forest and again before the lasso, and is handed to uvarpro() as `seed =`. |
| `REFIT` | `FALSE` | Set TRUE after changing a choice above. A cache whose inputs changed stops the render instead of returning the old result; TRUE recomputes only the caches that are out of date. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |
