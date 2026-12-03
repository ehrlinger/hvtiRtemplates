# Design note: virtual twins on a longitudinal outcome, with boostmtree

2026-12-03. A design note, not an approved spec. It records what the current templates do
and do not cover now that a study is building virtual twins on boostmtree, and the choices
a template for it would have to make. Nothing is built from it until the maintainer
decides, and the two-study gate below says when a template is warranted at all.

## Why now

A study's virtual-twins analysis is moving from a mixed-effects model to boostmtree,
because the outcome is measured repeatedly and its course over time is nonlinear. Two
constraints came with it: boostmtree run times have reached days on a cohort of about
7,000, and the work should be reusable beyond one paper. Another virtual-twin method has
also been proposed, which this note leaves out of scope.

The question for this package is whether either shipped template carries that job, and if
not, what one would have to decide.

## What ships today

| | `vt-fit` / `vt-explain` | `nb-boostmtree_fit` / `_explain` |
|---|---|---|
| Model | `randomForestSRC::rfsrc`, one forest per arm | `boostmtree`, one fit |
| Rows | one per patient; a repeated `ID` stops the job | one per visit, `KEY <- c(ID, TIME)` |
| Outcome | time to event | a response at each visit: continuous, binary, ordinal, nominal |
| Counterfactual | each patient predicted under both arms | none |
| Effect | RMST difference to `HORIZON`, per patient | none (fit quality, VIMP, partial dependence) |
| Own-arm prediction | out of bag (`survival.oob`), keyed by `ID` | not applicable |
| Eligibility | read from a `vt-eligibility` set (`ELIG_SET`) | none |
| Status | in flight, one study (ST1267) | shipped |

Neither covers twins on a longitudinal outcome. `vt-fit` refuses the data shape;
`nb-boostmtree_fit` takes the data but predicts no one under the other arm.

One part does carry over unchanged: **eligibility is its own job.** `vt-eligibility`
(split out of `vt-fit` on 2026-12-02) judges which patients each arm can speak for, by Gower
distance, isolation forest or SID distance, before any outcome is read, and saves an
eligibility set that `vt-fit` reads through `ELIG_SET`. Eligibility is a judgment about
baseline covariates, so it needs one row per patient, which `vt-eligibility` reads already.
The longitudinal job needs only the outcome half, and reads the same set.

## The shape of the job

Two steps, with the eligibility step already shipped:

1. `vt-eligibility`, on the one-row-per-patient cohort. Its set records who is in
   distribution.
2. A longitudinal twin fit on the one-row-per-visit data: a boostmtree fit per arm, every
   patient predicted under both arms on a common time grid, and a per-patient effect
   summarized from the two predicted trajectories. It reads step 1's decision by `ID`.
   The two steps read different datasets, one row per patient and one per visit, so the job
   checks that their patients agree and stops, naming the count, when a patient is in one
   and not the other: an eligible patient with no follow-up visit, for one. Dropping them
   quietly would make the fitted cohort differ from the eligible one.

Then an explain job, as `vt-explain` is to `vt-fit`.

## Choices a template would have to make

### 1. One fit per arm, or one fit with the arm as a predictor

`vt-fit` grows one forest per arm, the original virtual-twins design (Foster, Taylor and
Ruberg 2011), and this note keeps it. Two reasons beyond consistency:

- An arm-as-predictor fit lets boosting shrink the arm's effect toward zero wherever the
  arm splits rarely, which is the effect the job exists to estimate.
- **Cost.** `nb-boostmtree_fit` records that the cross-validated fit grows with the square
  of the number of patients. Two fits on halves of the cohort cost about half of one fit
  on all of it, and each needs about a quarter of the memory per worker. Run times
  of days at this scale make this matter more than usual.

The smaller arm sets the limit. `vt-fit` already reports when one arm's side of a contrast
is too small to say much; the boosted version needs the same, and boostmtree's
cross-validation has fewer patients to choose `M` from there.

### 2. The own-arm trajectory must not be in-sample  ⚠️

This is the design's hardest problem, and the one most likely to bias the result quietly.

`vt-fit` predicts a patient's own arm **out of bag**, so no one is predicted by trees grown
on them, and the other arm with `predict()`. Both curves are then out of sample, and the
difference between them is fair. The ST1267 study had an in-bag version of this bias before
it was fixed (see `2026-10-22-vt-virtual-twins-templates-design.md`).

The CCF fork of boostmtree (2.0.13) has most of what this needs. Read from its source on
`master` and tested on a small `simLong()` fit, 2026-12-03:

- Under `cv.flag = TRUE` the fit keeps per-patient out-of-bag coefficients
  (`gamma.i.list`), and `boostmtree.finalize.fit()` sets the returned `mu` to the
  out-of-bag predictions at `m.opt`. **The fit's `mu` is out of bag, not in sample.**
  (This note's first draft said the opposite, read from `boostmtree.build.object()`, which
  only copies `mu` through.)
- `predict(fit, use.cv.flag = TRUE)` walks the boosting path with those coefficients and
  returns out-of-bag `mu` for the training patients, **at each patient's own visit times
  only**.
- It returns no out-of-bag predictions on a time grid. `predict()` builds the grid
  predictions (`muhat`, at `time.grid`) in `boostmtree.predict.extrapolate()`, and it skips
  that step whenever `use.cv.flag` is set; `muhat` comes back `NULL`. It also refuses
  `use.cv.flag` when `x` is supplied, so there is no other way to get a grid.

The twin comparison needs both arms on one grid (choice 3). The other arm's trajectory comes
from an ordinary `predict()`, which has `muhat`. The own arm's trajectory does not, unless
the job reads `mu` at the observed visits and interpolates, which predicts the visit times
and not the curve. Taking it from the ordinary `muhat` instead would fit it closer to the
patient's observed values than the other arm's, biasing the twin difference toward what the
patient actually did.

**Out of bag is not held out, in boosting.** In a random forest the trees are independent:
a tree grown without a patient carries no trace of them. In boosting each tree is grown on
the gradients of the fit so far, and that fit includes the patient. A patient therefore
shapes the early trees, and through them the later trees they are out of bag for. The
stopping iteration, `m.opt`, is also chosen from the whole cohort's out-of-bag error. An
out-of-bag boosted trajectory can depend on the patient's own outcome, and no amount of
consistency checking against `predict(use.cv.flag = TRUE)` would show it. (Raised in review
of this note, 2026-12-03, from the fork's fitting code; no leakage experiment has been run.)

The fork change already started, out-of-bag grid predictions under `use.cv.flag = TRUE`
([boostmtree_src#39](https://github.com/ehrlinger/boostmtree_src/pull/39)), stays. It gives
a cross-validated grid for checking fit, and it is not a held-out trajectory. It also
leaves open whether the per-patient scale (`y.mean.i`, `y.sd.i`) matches the grid path's
`object$y.mean` and `object$y.sd`: in the test above, `fit$mu` and
`predict(fit, use.cv.flag = TRUE)$mu` differed by up to 0.82, against 9.4 between `fit$mu`
and the in-sample `predict(fit)$mu`.

**Decided 2026-12-03 (maintainer): cross-fit the own-arm trajectory by patient.** Within
each arm, split the patients (never their visits) into folds; for each fold, fit boostmtree
on the other folds, choosing `M` by cross-validation inside those folds only, and predict
the held-out fold on the grid. Every own-arm trajectory then comes from a fit, and a
stopping iteration, that never saw the patient. The other arm's trajectory comes from that
arm's fit on all of its patients, which never saw this patient either.

The cost is about the number of folds times one arm fit, which undoes the saving in choice 1
several times over, on a fit that already runs for hours. Two ways to keep it affordable,
for the study to choose and record:

- **Fewer folds.** Five is the reference; three costs less and gives each fold's fit fewer
  patients, so its trajectories are somewhat less accurate.
- **A leakage experiment first.** On the study's data, or a simulation at its size, compare
  the out-of-bag trajectories with cross-fitted ones. If the twin differences agree within
  their own bootstrap noise, the cheaper out-of-bag path is defensible for that study, and
  the report says it was tested. Without that evidence the job cross-fits.

Using in-sample own-arm predictions and saying so in the report is not offered: it is
the kind of choice that fails quietly, which the templates exist to prevent.

### 3. The time grid

boostmtree's `predict(object, x, tm, ...)` takes the time points to predict at, so both
arms can be predicted on one grid. Choices: the grid (the union of observed visit times, or
an even grid to `HORIZON`), and `HORIZON` itself, which should stop where either arm runs
out of visits, as the RMST horizon stops where events run out. Predicting past an arm's last
visits is extrapolation of the B-spline time effect, and the report should show the visit
density per arm along the grid.

### 4. The per-patient effect

`vt-fit` reduces two survival curves to one number, the RMST difference. The longitudinal
analogue is the **mean difference between the two trajectories over `[0, HORIZON]`** (the
area between them divided by the horizon), in the response's units. Alternatives a study
may want instead or beside it: the difference at a named time (one year, five years), or
the difference in slope. `vt-explain` reads one number per patient (`GAIN_MIN` is in
`TIME`'s units today), so whichever is chosen, its units change and `vt-explain` cannot
read the new handoff as it stands.

For a binary response the trajectories are probabilities, and the effect is a difference
in probability averaged over time. An ordinal response has no single probability: each
category, and each cumulative threshold, has its own, and they can favor different arms for
the same patient. The study must name one scalar before the fit, such as one category, one
cumulative threshold (`P(Y >= k)`) or the expected score, and the handoff records it with
the effect so the explain job cannot report another. A nominal response is the same, with
categories only. A log-scale continuous response carries the
retransformation caveat `nb-boostmtree_fit` already states: the difference is on the log
scale, a ratio of geometric means once exponentiated.

### 5. Predictors

Baseline only, one value per patient. boostmtree takes time-varying `x`, but a covariate
measured after the treatment decision is a consequence of the arm, which `vt-fit`'s
`EXCLUDE` choice exists to keep out. The predictor list should be the same one eligibility
judges, read from the same `vp` set, so the two steps describe the same patients.

### 6. Observed against expected

`vt-fit` tests each arm's forest against observed deaths in patients it did not train on.
The analogue is each arm's predicted trajectory against the observed visits of held-out
patients of that arm. It must use choice 2's cross-fitted predictions; out-of-bag ones
carry the same leakage and would make each arm look better calibrated than it is.

## The two-study gate

`vt` itself is in flight on one study, ST1267. A longitudinal variant is a different job
type, and it has no exemplar until Andrew's job exists. **Building a template now would
encode one study's choices as general**, which is what the gate is there to prevent. If
Andrew's study is ST1267 again, it is not a second study for `vt-fit` either.

The useful step now is for Andrew's job to be written as the first exemplar: to follow
`vt-fit`'s structure (eligibility read from a `vt-eligibility` set, keyed by `ID`, the handoff saved under
`estimates/`) and to record its choices 1 to 6 explicitly, so a second study can be compared
against it. That also makes the work reusable beyond one paper.

Naming, decided 2026-12-03: `vt` qualifiers name the method and the stage, as
`nb-boostmtree_fit` does. This job is `vt-boostmtree_fit`, queued in the ledger, with a
`vt-boostmtree_explain` row added when it is designed. The other queued paths are
`vt-hazard_fit`, `vt-mixed_model_fit`, `vt-categorical_fit` and `vt-regression_fit`, and
`vt-fit`/`vt-explain` are renamed `vt-survival_fit`/`vt-survival_explain` in their own pull
request.

## Out of scope

- The newly proposed virtual-twin method. The line is drawn here; it can be compared
  against this design once a result exists.
- Joint models of two longitudinal outcomes. A joint model is not a twin fit.
- Pooling across multiple imputations, out of scope for `vt-fit` too.

## Open questions for the maintainer

1. ~~Add out-of-bag predictions to the boostmtree fork, or cross-fit?~~ Cross-fit by
   patient, decided 2026-12-03 after review showed boosting's out of bag is not held out
   (choice 2). The fork's grid predictions stay, for checking fit.
2. Which per-patient effect does Andrew's study need: the mean difference over the window,
   the difference at fixed times, or both?
3. Which study is Andrew's, so the gate can be read correctly?
