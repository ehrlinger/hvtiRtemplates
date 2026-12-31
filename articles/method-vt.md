# Virtual twins: what vt-eligibility, vt-survival_fit and vt-survival_explain do

Three templates estimate each patient’s effect of one treatment against
another on survival, by virtual twins. `vt-eligibility` judges, for each
patient, whether the other arm holds patients like them; it reads no
outcome. `vt-survival_fit` grows a survival forest on each arm alone,
predicts every patient under both arms and takes the difference in
restricted mean survival time (RMST) to `HORIZON`. `vt-survival_explain`
reads that fit, `vt.rds`, and shows the difference by arm, ranked, under
each eligibility rule, by stratum, against the patients’
characteristics, and for the patients whose twin favors the arm they did
not receive. Run them in that order, after an optional `vp-fit` screen
that chooses the forests’ predictors
([VarPro](https://ehrlinger.github.io/hvtiRtemplates/articles/method-vp.md)).
All three are **in flight**. `vt-eligibility` “was split out of
`vt-survival_fit`, where it ran in two studies”; `vt-survival_fit` “is
built from one study, and a second study running it through to
`vt-survival_explain` is what moves it to shipped”;
`vt-survival_explain` moves with it. The forests are randomForestSRC
survival forests: [random
forests](https://ehrlinger.github.io/hvtiRtemplates/articles/method-rf.md)
covers how they grow and what out of bag means, and [the fit and explain
pipeline](https://ehrlinger.github.io/hvtiRtemplates/articles/pipeline-fit-explain.md)
what the pair shares with the other fit and explain pairs.

## The mechanism in six steps

A patient received one arm. The twin is the same patient predicted under
the other arm, by a model fitted on the patients who received it. Step
through it on ten made-up patients in two arms, A and B, measured on one
variable, `x`, with a made-up survival curve for each arm and a horizon
of 5 years. Every number in the steps is computed from those values by
the page.

![](data:image/svg+xml;base64,PHN2ZyBpZD0idnR4LXBsb3QiIHZpZXdib3g9IjAgMCA3MjAgNDIwIiByb2xlPSJpbWciIGFyaWEtbGFiZWw9IlRlbiBtYWRlLXVwIHBhdGllbnRzIGluIHR3byBhcm1zLCBieSB4LiI+PC9zdmc+)

The stepped diagram needs JavaScript. Its six steps are ten patients, A1
to A5 at x = 2 to 6 and B1 to B5 at x = 3.5, 4.5, 5.5, 6.5 and 9.5; one
survival curve per arm, where at 5 years arm B is ahead at x = 3 (0.65
against 0.61) and arm A at x = 8 (0.37 against 0.31); patient B4's own
curve under B and twin curve under A; the RMST to 5 years, the area
under each curve, 3.23 under B and 3.37 under A, a difference of 0.14
favoring A; eligibility, where B5's nearest patient in A is 0.47 away
against A's line of 0.13, so B5 is out of distribution, while B5 sets
B's own line at 0.40, inside which A1, 0.20 from B1, falls; and the
ranked differences, from -0.25 to 0.28, with a median of 0.00 over the
nine patients in distribution and 0.02 with B5.

The toy is an illustration, not the templates’ computation. Two things
differ, and two carry over:

- **The curves are forests, not formulas.** `vt-survival_fit` grows a
  survival forest on each arm’s treated patients. A patient’s own-arm
  curve is that forest’s out-of-bag prediction; the other arm’s comes
  from [`predict()`](https://rdrr.io/r/stats/predict.html) on the other
  forest. Each curve is a step function, and the RMST is the area under
  the steps.
- **Eligibility is judged before any outcome, on its own variables.**
  `vt-eligibility` runs first and reads no outcome. It judges on
  `ELIGIBILITY_VARS`, which need not be the forests’ predictors, by one
  or more methods: Gower distance, the default, a SID distance, an
  isolation forest, `impute.ood` or `outpro`. The toy’s rule is the
  Gower rule with `GOWER_REFERENCE <- "max"`, on one variable.
- **Flagged, not dropped.** Each forest learns from every patient in its
  arm, flagged or not, as the toy’s curves do. The flags decide which
  patients the summaries describe, and the explain job shows the
  difference under each rule.
- **The difference is taken one way, as in the toy.** `diff` is the RMST
  under `ARMS[1]` minus the RMST under `ARMS[2]`, whatever the patient
  received, so a positive difference favors `ARMS[1]`, as A here.

## vt-eligibility: who has comparable patients in the other arm

| Section | What it shows | What to look for |
|----|----|----|
| Cohort | The data read, and patients by arm, including those with no arm | The patients you meant: at least 2 in each arm, and 3 for the isolation forest, `impute.ood` or `outpro` |
| The variables judged on | The eligibility variables, after `EXCLUDE`, and any ages capped by `AGE_CAP` | Variables chosen for what the treatment acts on, none measured after it |
| Eligibility | How each method judges, then the code: each method’s judgment and the comparison propensity rules | Which methods ran, and on what |
| Who is out of distribution | Counts by method and arm judged against, the ranked distance figure with each arm’s line, and the cutoff sensitivity tables | Few patients past the line; counts that do not swing between the quantiles beside the cutoff |
| Eligible, with a value the arm does not cover | Eligible patients with a value outside the range or levels of the arm judged against | Values to check against the chart |
| How far the rules overlap | Patients by the exact set of rules that flag them, and each pair’s agreement with Cohen’s kappa | Rules that flag the same patients |
| The judgment, drawn | Gower and isolation densities and scatter, the distance strip, a map of the cohort, the propensity comparison, `KEY_VARS` by arm, each with its counts, and the identifiability notice | Where the flagged patients sit, and where the arms differ |
| Handoff | Code only: `elig.rds`, and with `EXPORT_IDS` the ID file | Nothing to read |

**It does not decide who belongs in the study.** Whether a patient could
have received either treatment is a clinical judgment, made from written
criteria before this job runs, and [the propensity
article](https://ehrlinger.github.io/hvtiRtemplates/articles/method-ps.md)
says how to settle it. This job starts from that cohort and asks a
narrower question: does the other arm hold patients like this one? A
patient can pass it and never have been a candidate for the other
treatment, when the reason is not among `ELIGIBILITY_VARS`. The patients
it flags are worth describing: they passed the study’s criteria, yet by
the rule in use the other arm holds no one close enough to them.

**It reads no outcome, so it can be settled first.** The judgment is
made before any outcome is analyzed, and any outcome model can read it:
`vt-survival_fit` by `ELIG_SET`, or a collaborator’s model through the
ID file. The template calls a clinically chosen `ELIGIBILITY_VARS` “the
better practice”, because it keeps the judgment apart from the outcome.
With `ELIGIBILITY_VARS <- NULL` it judges on a `vp-fit` screen’s
selection, `VP_SET`, which was chosen by an outcome; the job stops if
that screen saw the arm.

**The rule is a line set by the arm itself.** Each patient’s nearest
patient in the other arm, never themself, is set against that arm’s
largest nearest-neighbor gap among its own patients. Farther, strictly,
and a model fitted on that arm would be extrapolating. A patient with no
arm is judged against both and must pass both. A distance Gower cannot
compute, two patients with no observed variable in common, counts as
infinitely far, so every patient gets a verdict.

**One isolated patient loosens an arm’s line.** The largest gap is the
rule with no tuning, and an arm’s most isolated patient sets it, as B5
does in the toy. `GOWER_REFERENCE` set to a number in (0, 1) uses that
quantile of the gaps instead and flags more patients. The isolation
forest, `impute.ood` and `outpro` draw their line at a quantile of the
arm’s own scores, 0.99 by default (`ISOLATION_CUTOFF`,
`IMPUTE_OOD_CUTOFF`, `OUTPRO_CUTOFF`), with the 95th and 99.5th
percentiles reported beside it. The isolation forest and `impute.ood`
score the arm’s own patients cross-fitted in five folds, because a
forest isolates a patient it was grown on more easily.

**The methods catch different kinds of unusual,** and
`COMBINE <- "any"`, the default, flags a patient any method flags. Where
rules flag different patients, the effect estimated on the patients kept
depends on which were chosen; the overlap table shows how much. Its two
propensity rules, common support and the matching caliper (no one in the
other arm within 0.2 pooled standard deviations of the logit of the
score), are for comparison only and never enter the combined rule.

**How the other methods score.** The isolation forest grows random trees
on one arm, each split on one variable at a random cut, until a patient
stands alone; a patient the arm rarely produces stands alone after few
cuts and scores high. `impute.ood` grows, on one arm, a forest for each
eligibility variable that predicts it from the rest (randomForestSRC’s
`impute.learn()`), and scores a patient by how far the predictions miss
their values, each miss calibrated against the arm’s own out-of-bag
misses; a patient whose values the arm never sees together scores high
even when each value alone is common, and a missing value is left out.
`outpro` (varPro’s `outpro()`) averages the distance to a patient’s
nearest patients in the arm, every variable standardized by the arm’s
spread; it needs every value, so a missing one stops the job. A patient
with a level the arm never shows moves the score only through that
variable’s columns that vary in the arm. When the arm shows only one of
the variable’s levels, every one of its columns is constant there and
the variable drops out entirely; that always happens to a two-level
variable with an unseen level, which has one column, and can happen with
three or more levels. `outpro` has no flag for an unseen level, which
`impute.ood` scores and the table of values outside the arm’s range
lists. The isolation forest and `impute.ood` score the arm’s own
patients cross-fitted in five folds, or as many as the arm has patients
if fewer, each by a forest grown on the others, and a judged patient is
dealt a fold and scored the same way. An isolation forest isolates a
patient it was grown on more easily, so an in-sample line would sit too
high. Each of the three needs at least 3 patients in an arm. Each line
is the method’s `*_CUTOFF`, a quantile of the arm’s own scores.

**One extreme value can hide in the distance,** which folds every
eligibility variable into one number. Eligible patients with a value the
arm never shows are counted for review; such a value is often a data
error or a unit mix-up.

**The report counts; the rows stay in `elig.rds`,** under a study-keyed
digest of each ID. `EXPORT_IDS <- TRUE` writes real study IDs for an
outside model, and is refused when `ID` is a medical record number. Both
this job and the fit use one completed dataset, `IMPUTATION_USE`, when
the data stack imputations, and pool nothing.

## vt-survival_fit: the twins and the difference

| Section | What it shows | What to look for |
|----|----|----|
| Cohort | The data read, patients and events by arm, and the eligibility set read from `ELIG_SET` | The set’s methods and variables; patients it judged that this job does not model |
| Predictors | The forests’ predictors, any ages capped by the set’s `AGE_CAP`, and events per candidate feature in each arm | At least `MIN_EVENTS_PER_FEATURE` in each arm |
| The observed outcome | Kaplan-Meier by arm with 70% limits, last follow-up and numbers at risk at `HORIZON` | Patients still at risk in each arm at the horizon |
| Eligibility | Eligible and flagged patients by arm, under the set’s combined rule | The counts the eligibility report gave |
| Eligible, with a predictor value the arm does not cover | Eligible patients with a value of a predictor the set did not judge on outside the arm’s range or levels | Predictors the forests extrapolate on |
| The arm forests | Each forest’s out-of-bag C-index with an interval, calibration in fifths at `HORIZON` with the mean error, and the identifiability notice | An interval clear of 0.5; fifths near the diagonal |
| Twin curves | Code only: each patient’s curve under each arm | Nothing to read |
| The difference in restricted mean survival time | Mean predicted survival under each forest by arm received, patients in distribution, with the area to the horizon shaded | Where the curves part before the horizon |
| Observed against expected | Observed deaths against each forest’s expected deaths to `TAU`, by forest and arm received: O/E, its interval and the one-sample log-rank test | O/E near 1 in the own-arm cells; how far the cross-arm cells depart |
| The average expected curve | Each forest’s mean expected curve against Kaplan-Meier of the same patients, with the spread of predictions, and each patient’s curve | Expected and observed curves together; a spread that is not a confidence band |
| Handoff | Code only: `vt.rds`, holding the forests, curves, differences, eligibility and a propensity model | Nothing to read |

**The twin is an extrapolation from other patients.** A patient’s curve
under the arm they did not receive comes from a forest that never saw
them, grown on the patients who did receive it. Where no such patients
resemble them, the prediction says nothing, which is why the eligibility
set is read first. The job refuses a set judged on other data, under
another study key, on another imputation, or with any patient in another
arm.

**The difference is a model estimate, not an observed outcome.** No
patient was observed under both arms. The arms are compared through the
forests’ predictors alone: nothing in the fit accounts for a reason for
treatment that is not among them. Keeping out a variable measured after
the treatment decision is the analyst’s job: the fit drops what
`EXCLUDE` lists, which is empty by default, and has no record of when a
variable was measured, so a post-treatment variable in `PREDICTORS` or
in a `vp-fit` selection stays in the forests unless it is listed there.

**`HORIZON` must sit inside both arms’ follow-up,** in `TIME`’s units.
Past the last follow-up every curve is cut at the same place and the
difference means nothing, so the job stops; a horizon in days on a fit
in years once gave identical curves. An arm with few at risk at
`HORIZON` gives a twin curve there that rests on little data.

**Thin arms are flagged, and ranking is not level.**
`MIN_EVENTS_PER_FEATURE`, 20 by default, is “a guess, the low end of a
20 to 30 rule of thumb with no study behind it”; below it a final render
stops. An arm whose C-index interval includes 0.5 makes its half of
every contrast exploratory. The C-index says whether a forest ranks
patients, but the RMST difference is a difference of levels, which the
calibration fifths check: a small arm can rank well and be far off.

**What observed against expected can and cannot show.** The test is the
one-sample log-rank (Breslow 1975; Finkelstein, Muzikansky and
Schoenfeld 2003): observed deaths against a fixed benchmark. A patient’s
expected deaths are the forest’s cumulative hazard at that patient’s own
follow-up, and E is their sum. Against the other arm’s forest, the
patients tested did not train it (its training rows are disjoint from
them, though that cannot show their deaths were unused upstream), and
the test asks whether one arm’s deaths match what the other arm’s forest
predicts for them. A departure can come from a treatment difference or
from that forest being miscalibrated for patients unlike the ones it
learned from, so the p-value alone does not establish a treatment
effect. With `VP_SET`, though, nothing requires the screen to have been
trained on this cohort or outcome: it may have used another cohort or a
narrower `WHERE`. When it was trained on the outcomes being tested, the
tested deaths have already shaped what the forest sees, and the
cross-arm p-value is exploratory; prespecified `PREDICTORS`, or a screen
that never saw the tested outcomes, avoid that reuse. Against its own
arm it is out of bag and its p-value is approximate, a calibration
check, marked `tested, out of bag`. It counts patients in distribution
only, follows them to `TAU` and no further (by default the shorter arm’s
longest follow-up), and treats the forest’s expectation as fixed, so the
forest’s own uncertainty is not in it. A large p-value is not evidence
of agreement: an arm with few deaths rarely rejects even a poorly
calibrated forest. The band around the expected curve is the 15th to
85th percentiles of the patients’ predictions, not a confidence
interval.

## vt-survival_explain: what the difference says

| Section | What it shows | What to look for |
|----|----|----|
| The fit | Code only: `vt.rds`, and the data re-read with the fit’s own settings | Nothing to read; the job stops if the data or study key changed |
| The contrast | The difference by arm received, the ranking, the mean twin curves, the share whose own arm is predicted better, and own against twin RMST | Which arm the bulk favors; whether one forest carries the difference |
| Eligibility rules | Patients kept, the median difference with 15th and 85th percentiles, and the share favoring `ARMS[1]`, under each rule | A contrast that holds across rules |
| The difference against the distance to the other arm | Each treated patient’s difference against the distance to the other arm, by method, with the line and the median gap, and the rank correlation | A difference that grows toward the line |
| Strata | With `STRATIFY`, the difference by stratum and arm received, and mean twin curves by stratum | Cells of at least 5; strata that differ beyond the spread |
| What goes with the difference | Standardized, overlap-weighted betas of each characteristic with the log relative risk, with bootstrap intervals | Wide intervals; many unestimable resamples |
| Who might benefit from the other arm | Patients whose twin favors the other arm by more than `GAIN_MIN`, their characteristics beside the rest of their arm, and patients with no arm by the arm favored | Counts, read as the model’s, not as outcomes |
| Reading the result | How to read the flags, a weak forest, the estimate, the design-based check, observed against expected, the betas and the imputation | Nothing new: a summary of what to read |

**It never grows a forest, and summarizes only patients in
distribution.** The medians, boxes and counts use the combined rule; the
distance and stratum figures ring the flagged patients, and the rules
table shows how far it matters.

**Read the components before the difference.** A cloud spread along one
axis and flat along the other means one forest gives almost everyone the
same prediction, and the difference follows the other forest alone.

**Check the twins before the subgroups.** Nothing in the report adjusts
for how many strata, rules or characteristics are looked at. A
stratifier, a column or a `sid-clusters` set, is never a model
covariate, and a stratum median needs 5 patients in its cell.
[`hvtiRpropensity::ps_rmst()`](https://ehrlinger.github.io/hvtiRpropensity/reference/ps_rmst.html),
a design-based contrast from the observed outcomes and the propensity
score, does not depend on the forests. No template runs it: run it
yourself and compare the overall difference with it “before reading more
into a subgroup”, as the template says.

**The betas are associations, not causes.** The log relative risk is the
log of the risk of the event by `HORIZON` under `ARMS[1]` over the risk
under `ARMS[2]`. Scaled by its standard deviation, it is regressed on
each characteristic one at a time, with overlap weights (Ishwaran and
Blackstone, 2025; Li, Morgan and Zaslavsky 2018) from the fit’s
propensity forest on the predictors. A positive beta means the
characteristic goes with a higher predicted risk ratio of `ARMS[1]` to
`ARMS[2]` at `HORIZON`; it says nothing about whether that ratio is
above 1. Read it on its own, not against `diff`: `diff` is the area
between the two survival curves to `HORIZON`, so where the curves cross,
the risk at `HORIZON` can be higher under `ARMS[1]` while `diff` still
favors it. A factor compares its most common non-reference level with
its reference alone. The bootstrap, `BOOT` resamples, 1000 by default,
resamples patients with the forests fixed, so the forests’ uncertainty
is not in the interval; an interval resting on many fewer than `BOOT`
resamples is unreliable. A patient with a risk of 0 under an arm has no
relative risk and is left out, counted.

**“Might benefit” describes the model.** The count of twins favoring the
other arm by more than `GAIN_MIN` says what the forests predict, not
what would have happened.

## Reading a new fit

1.  The cohort’s exclusions, in `bd`: check that they remove everyone
    who had only one option.
2.  In `vt-eligibility`, the variables judged on: chosen for what the
    treatment acts on, none measured after it.
3.  The patients out of distribution by method and arm, and how the
    counts move between the quantiles beside each cutoff.
4.  The overlap table: whether the rules flag the same patients, and the
    eligible patients with a value the arm lacks.
5.  In `vt-survival_fit`, the Kaplan-Meier at `HORIZON`: patients at
    risk in both arms.
6.  Events per feature in each arm, then each forest’s C-index interval
    and its calibration fifths.
7.  Observed against expected: O/E near 1 for each forest on its own
    arm, read beside its calibration fifths, since O/E is agreement in
    aggregate and subgroup errors can cancel, and since the two count
    different patients over different times (the fifths every training
    patient with an out-of-bag prediction, at `HORIZON`; O/E patients in
    distribution, to `TAU`); then the cross-arm cells.
8.  In `vt-survival_explain`, the components figure, then the contrast
    and the ranking.
9.  The eligibility rules table and the distance figure: a contrast that
    holds across rules and away from the line.
10. The overall difference beside a `ps_rmst()` you run yourself, before
    any stratum, beta or “might benefit” count.

## The settings

Read from the templates when this site was built, so the defaults here
are the ones that ship.

### vt-eligibility

| Setting | Default | About |
|:---|:---|:---|
| `DATASET` | `"study"` | The dataset this job reads, by the name \_study.yml registers it under. |
| `ANALYSIS_SET` | `NULL` | A named subset of the study dataset, such as the CABG patients alone, saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole. |
| `WHERE` | `NULL` | Rows to keep, dplyr::filter() style, or NULL to keep every row. |
| `ID` | `"ccfid"` | The identifier of the unit this job counts, one column. |
| `KEY` | `NULL` | What makes a row unique. NULL takes the key registered for DATASET, or ID when none is; this job judges one row per ID, so a repeated ID stops it. |
| `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY` | `NULL`, `NULL`, `NULL`, `NULL` | Optional, and needs no edit: NULL reads the cohort alone. |
| `ARM` | `"treatment"` | The treatment arm. |
| `ARMS` | `c("arm1", "arm2")` | The two arms, in the order the outcome jobs take the difference: vt-survival_fit’s positive diff favors ARMS\[1\], and the propensity score is the chance of ARMS\[1\]. |
| `NO_ARM` | `NULL` | Rows that received neither arm are judged against both, and must pass both. |
| `ELIGIBILITY_VARS` | `c("age", "sex")` | The variables eligibility is judged on. Eligibility asks whether an arm holds patients like this one in what the treatment acts on, which need not be what predicts the outcome: a repair chosen by anatomy can be judged on the anatomy alone, while the outcome models still adjust for everything else. |
| `VP_SET` | `NULL` | A vp-fit set (“\<subject\>-\<type\>”) whose selected set is judged on, used only when ELIGIBILITY_VARS is NULL. |
| `EXCLUDE` | [`character()`](https://rdrr.io/r/base/character.html) | Anything measured after the treatment decision. A screen does not know when a variable was measured, and a later procedure flag tells the arms apart because it is part of the path from one of them. |
| `ELIGIBILITY` | `"gower"` | Eligibility methods, one or more of “gower”, “sid”, “isolation”, “impute.ood” and “outpro”. |
| `COMBINE` | `"any"` | “any” flags a patient any method flags, so with two methods a patient is eligible only when both keep them; “all” flags only when every method does. |
| `GOWER_REFERENCE` | `"max"` | The Gower line. “max” is the arm’s own largest nearest-neighbor gap, the rule with no tuning. |
| `SID_SET` | `NULL` | A sid set (“\<subject\>-\<type\>”) when ELIGIBILITY has “sid”. |
| `ISOLATION_CUTOFF` | `0.99` | The isolation-forest cutoff, a quantile of the arm’s own cross-fitted scores. |
| `IMPUTE_OOD_CUTOFF`, `OUTPRO_CUTOFF` | `0.99`, `0.99` | The impute.ood and outpro cutoffs, each a quantile of the arm’s own scores, as ISOLATION_CUTOFF is; impute.ood’s are cross-fitted. |
| `AGE_CAP` | `NULL` | When one arm’s ages were capped for de-identification (HIPAA caps at 90), the age column and the cap, as one named number: c(age = 90). |
| `ORDINAL` | [`character()`](https://rdrr.io/r/base/character.html) | Graded predictors coded as numbers (a 0 to 3 degree, say). |
| `IMPUTATION`, `IMPUTATION_USE` | `NULL`, `1` | For stacked multiple imputations, the column numbering them. |
| `PS_NTREE` | `1000` | Trees in the propensity forest the comparison uses. |
| `KEY_VARS` | `NULL` | Covariates drawn by arm, one density each (bars for a factor), so a reader sees where the arms differ in what matters clinically. |
| `EXPORT_IDS` | `FALSE` | TRUE also writes eligibility-ids.csv beside the set: each judged patient’s study ID, arm and verdicts, for a collaborator’s own outcome model. |
| `SEED` | `1024` | Seeds the isolation, impute.ood and propensity forests. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |

### vt-survival_fit

| Setting | Default | About |
|:---|:---|:---|
| `DATASET` | `"study"` | The dataset this job reads, by the name \_study.yml registers it under. |
| `ANALYSIS_SET` | `NULL` | A named subset of the study dataset, such as the CABG patients alone, saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole. |
| `WHERE` | `NULL` | Rows to keep, dplyr::filter() style, or NULL to keep every row. |
| `ID` | `"ccfid"` | The identifier of the unit this job counts, one column. |
| `KEY` | `NULL` | What makes a row unique. NULL takes the key registered for DATASET, or ID when none is; this job models one row per ID, so a repeated ID stops it. |
| `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY` | `NULL`, `NULL`, `NULL`, `NULL` | Optional, and needs no edit: NULL reads the cohort alone. |
| `TIME`, `STATUS` | `"iv_dead"`, `"dead"` | The outcome, follow-up time and its 0/1 event. A cohort with no outcome yet, or whose outcomes someone else will model, needs the vt-eligibility job alone. |
| `ARM` | `"treatment"` | The treatment arm. |
| `ARMS` | `c("arm1", "arm2")` | The two arms, in the order the difference is taken: a positive diff favors ARMS\[1\]. |
| `NO_ARM` | `NULL` | Rows that received neither arm are predicted under both and fit by neither. |
| `VP_SET` | `NULL` | A vp-fit set (“\<subject\>-\<type\>”) whose selected set the forests use, or NULL to use PREDICTORS. |
| `PREDICTORS` | `c("age", "sex")` | Used when VP_SET is NULL. |
| `EXCLUDE` | [`character()`](https://rdrr.io/r/base/character.html) | Anything measured after the treatment decision. Only what is listed here is dropped: neither a screen nor this job knows when a variable was measured, and a later procedure flag predicts the outcome because it is part of the path to it. |
| `ELIG_SET` | `"eligible-vt"` | The vt-eligibility set (“\<subject\>-\<type\>”) that judged these patients. |
| `MIN_EVENTS_PER_FEATURE` | `20` | The fewest events per candidate feature an arm’s forest may have before the report is marked draft (a final render stops). |
| `NA_ACTION` | `"na.impute"` | “na.impute” imputes missing predictors inside each forest; “na.omit” drops the patient. |
| `IMPUTATION`, `IMPUTATION_USE` | `NULL`, `1` | For stacked multiple imputations, the column numbering them. |
| `HORIZON` | `4` | The RMST horizon, in TIME’s units. Keep it inside the follow-up of both arms; past the last follow-up every curve is cut at the same place and the difference means nothing. |
| `TAU` | `NULL` | The observed-against-expected test follows each patient to TAU at most. |
| `TEST_LEVEL` | `0.95` | The level of the observed-against-expected interval. |
| `SPAGHETTI_N` | `200` | How many patients’ curves the spaghetti figure draws per panel. |
| `NTREE` | `1000` | Trees per arm forest. |
| `NSPLIT` | `8` | Random split points tried per variable; 0 tries every value. |
| `SEED` | `1024` | Part of every cache key. |
| `REFIT` | `FALSE` | Set TRUE after changing a choice above. A cache whose inputs changed stops the render instead of returning the old result; TRUE recomputes only the caches that are out of date. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |

### vt-survival_explain

| Setting | Default | About |
|:---|:---|:---|
| `STRATIFY` | `NULL` | NULL, a column of the data, or list(set = “\<subject\>-\<type\>”) naming a sid-clusters set whose clusters stratify the result (add column = “group” for its collapsed groups). |
| `BOOT` | `1000` | Bootstraps for the standardized betas; 0 skips the intervals. |
| `GAIN_MIN` | `0` | A twin must favor the other arm by more than this, in TIME’s units. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |
