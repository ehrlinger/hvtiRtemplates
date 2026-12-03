# Design note: virtual twins on a longitudinal outcome, with boostmtree

2026-12-03. A design note, not an approved spec. It records what the current templates do
and do not cover now that a study is building virtual twins on boostmtree, and the choices
a template for it would have to make. Nothing is built from it until the maintainer
decides, and the two-study gate below says when a template is warranted at all.

## Why now

At the 2026-12-02 weekly meeting (Stitzel, Toth, Blackstone) Andrew said the virtual-twins
analysis will move from the mixed-effects model he fitted about nine months ago to
boostmtree, because the outcome is measured repeatedly and its course over time is
nonlinear. He starts from the eligibility material the maintainer sent him and expects
figures within a week. Blackstone cautioned that boostmtree run times have reached days on
a cohort of about 7,000. He also noted that Mahmoud had just proposed another virtual-twin
method, and Henry asked that the work be reusable beyond one paper.

The question for this package is whether either shipped template carries that job, and if
not, what one would have to decide.

## What ships today

| | `vt-fit` / `vt-explain` | `nb-boostmtree_fit` / `_explain` |
|---|---|---|
| Model | `randomForestSRC::rfsrc`, one forest per arm | `boostmtree`, one fit |
| Rows | one per patient; a repeated `ID` stops the job | one per visit, `KEY <- c(ID, TIME)` |
| Outcome | time to event (or eligibility only) | a response at each visit: continuous, binary, ordinal, nominal |
| Counterfactual | each patient predicted under both arms | none |
| Effect | RMST difference to `HORIZON`, per patient | none (fit quality, VIMP, partial dependence) |
| Own-arm prediction | out of bag (`survival.oob`), keyed by `ID` | not applicable |
| Eligibility | Gower, SID, isolation forest, `COMBINE` | none |
| Status | in flight, one study (ST1267) | shipped |

Neither covers twins on a longitudinal outcome. `vt-fit` refuses the data shape;
`nb-boostmtree_fit` takes the data but predicts no one under the other arm.

One part does carry over unchanged: **`vt-fit` already runs eligibility alone.** With the
outcome set to `NULL` it saves the eligibility decision for every patient (`decision`,
`elig`, `elig_<rule>`) and leaves every outcome part of the handoff `NULL`. Eligibility is a
judgment about baseline covariates, so it needs one row per patient, which `vt-fit` reads
already. The longitudinal job needs only the outcome half.

## The shape of the job

Two steps, with the eligibility step already shipped:

1. `vt-fit`, eligibility only, on the one-row-per-patient cohort. Its handoff records who is
   in distribution.
2. A longitudinal twin fit on the one-row-per-visit data: a boostmtree fit per arm, every
   patient predicted under both arms on a common time grid, and a per-patient effect
   summarized from the two predicted trajectories. It reads step 1's decision by `ID`.

Then an explain job, as `vt-explain` is to `vt-fit`.

## Choices a template would have to make

### 1. One fit per arm, or one fit with the arm as a predictor

`vt-fit` grows one forest per arm, the original virtual-twins design (Foster, Taylor and
Ruberg 2011), and this note keeps it. Two reasons beyond consistency:

- An arm-as-predictor fit lets boosting shrink the arm's effect toward zero wherever the
  arm splits rarely, which is the effect the job exists to estimate.
- **Cost.** `nb-boostmtree_fit` records that the cross-validated fit grows with the square
  of the number of patients. Two fits on halves of the cohort cost about half of one fit
  on all of it, and each needs about a quarter of the memory per worker. Blackstone's
  run-time warning makes this matter more than usual.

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

**Decided 2026-12-03 (maintainer): add the missing branch to the fork.** That is, let
`boostmtree.predict.extrapolate()` run under `use.cv.flag = TRUE`, taking each patient's
coefficients from `gamma.i.list`, the way `predict()`'s `accumulate()` already does for the
visit times. Points the change has to settle:

- the scale. Under cross-validation each patient is standardized by the mean and SD of the
  others' responses (`y.mean.i`, `y.sd.i`); the grid path uses `object$y.mean` and
  `object$y.sd`. In the test above, `fit$mu` and `predict(fit, use.cv.flag = TRUE)$mu`
  differed by up to 0.82, against 9.4 between `fit$mu` and the in-sample
  `predict(fit)$mu`, so check which scale each uses
  before matching them;
- a test that the out-of-bag `muhat`, evaluated at a patient's own visit times, equals
  `predict(fit, use.cv.flag = TRUE)$mu`, and differs from the ordinary `muhat`;
- the pin: a new fork tag moves the `boostmtree=` pin, which `dev/check-boostmtree-pin.py`
  holds to `ggBoostedTrees` and the `nb-boostmtree*` install lines, in one pull request.

Cross-fitting (splitting each arm into folds and predicting the held-out fold) was the
alternative. It is out of sample by construction, but costs about the number of folds times
as much, which undoes the saving in choice 1 several times over.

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

For a binary or ordinal response the trajectories are probabilities, and the effect is a
difference in probability averaged over time. A log-scale continuous response carries the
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
patients of that arm, which choice 2's out-of-bag predictions supply directly.

## The two-study gate

`vt` itself is in flight on one study, ST1267. A longitudinal variant is a different job
type, and it has no exemplar until Andrew's job exists. **Building a template now would
encode one study's choices as general**, which is what the gate is there to prevent. If
Andrew's study is ST1267 again, it is not a second study for `vt-fit` either.

The useful step now is for Andrew's job to be written as the first exemplar: to follow
`vt-fit`'s structure (eligibility from step 1, keyed by `ID`, the handoff saved under
`estimates/`) and to record its choices 1 to 6 explicitly, so a second study can be compared
against it. That also answers Henry's request that the work outlast one paper.

Naming, when it comes: `vt` is wholly qualified (`fit`, `explain`), so a new pair stays
qualified, for example `vt-boostmtree_fit` and `vt-boostmtree_explain`, matching
`nb-boostmtree_fit`.

## Out of scope

- Mahmoud's newly proposed virtual-twin method. Blackstone's and Henry's point at the
  meeting was to draw a line; it can be compared against this design once a result exists.
- Henry's joint model of 10-minute TBE and post-operative echo scores, the other item on
  Andrew's list. A joint model is not a twin fit.
- Pooling across multiple imputations, out of scope for `vt-fit` too.

## Open questions for the maintainer

1. ~~Add out-of-bag predictions to the boostmtree fork, or cross-fit?~~ The fork, decided
   2026-12-03 (choice 2).
2. Which per-patient effect does Andrew's study need: the mean difference over the window,
   the difference at fixed times, or both?
3. Which study is Andrew's, so the gate can be read correctly?
