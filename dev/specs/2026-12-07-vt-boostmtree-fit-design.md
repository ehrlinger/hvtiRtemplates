# Design: `vt-boostmtree_fit`, virtual twins on a repeated-measures outcome

2026-12-07. Status: **draft, and held at the two-study gate.** This is the design for the queued
`vt-boostmtree_fit` row of the conversion roadmap. Nothing is built from it until a second study
exercises the shape (see "The gate"). It extends
[`2026-12-03-vt-longitudinal-boostmtree-design.md`](2026-12-03-vt-longitudinal-boostmtree-design.md),
whose decisions stand and are not reopened here: the own-arm trajectory cross-fitted by patient,
baseline predictors only, and the mean difference over a window as the per-patient effect. One fit per
arm is **assumed, not settled**: that choice is still open with EHB, and this design takes it as given
until that decision is made.
That note asked which choices a template would have to make; this one makes them, names the study
choices, and fixes the handoff.

**Updated 2026-12-16** with exemplar 1b, the same study's boostmtree twin job (see "Exemplar 1b").
It is the first exemplar of the method, not a second study, so the gate is unchanged.

**Updated 2026-12-18** with the study's second round (see "Exemplar 1b, second round"): repeated
cross-fitting, a second outcome, the pooled one-model comparison, and an adjusted parametric check
beside the twins, recorded as a sensitivity analysis rather than validation. Still the same study, so
the gate is unchanged.

## Why now

`vt-eligibility`, `vt-survival_fit` and `vt-survival_explain` ship in 1.7.1 and cover a time-to-event
outcome. `nb-boostmtree_fit` and `nb-boostmtree_explain` fit one pooled boostmtree model and predict
no one under the other arm. A study now about to model a repeated-measures outcome per arm with
boostmtree has no template for the twin step. The maintainer decided on 2026-12-07 to write the design
now, with that study's notebook as exemplar 1, and to hold the template until a second study exists.

## Exemplar 1, and what it fits ⚠️

Exemplar 1 is the job `vt.5m_tbe_no_type_ach3.qmd`, read and never run. **It does not fit boostmtree.**
Its per-arm models are bootstrapped logistic mixed-effects models (`glmmTMB`, a random intercept and a
random slope in time for each patient). It is the first exemplar of the twin *shape* on a
repeated-measures outcome, and as much an exemplar for the queued `vt-mixed_model_fit` row as for this
one. The boostmtree version of the same analysis is what the study is about to write. So the honest
count is one exemplar of the shape and none yet of the method, and the design below takes from the
exemplar only what does not depend on the model.

Its choices, described generically:

| | exemplar 1 |
|---|---|
| Data | one row per patient for the baseline cohort, joined to one row per imaging visit |
| Outcome | binary at each visit, derived in the job itself from a continuous measurement (zero against positive) |
| Arms | two operations; one subtype of the disease is left out of the cohort |
| Eligibility | an isolation forest on the imputed baseline covariates; patients it flags are dropped |
| Missing predictors | multiple imputation by chained equations, one completed dataset (`m = 1`) |
| Per-arm model | logistic mixed model, random intercept and slope in visit time, refitted on `B = 1000` bootstrap resamples of patients within the arm |
| Own-arm trajectory | for each patient, the mean over the resamples that left them out of the fixed-effect prediction, plus the patient's median random intercept and slope over the resamples that included them |
| Other-arm trajectory | the mean over every resample of the other arm's fixed-effect prediction, plus the same random effects from the patient's own arm |
| Grid | `0` to `5` years by `0.1`, the same for every patient, whatever their follow-up |
| Scale | the averaged linear predictor, then `plogis()`, then percent |
| Effect | the trapezoid area under each trajectory over `[0, 5]`, and the difference of the areas, oriented so a positive value favors one named arm |
| Explain | the share of each arm favoring the other; a descriptive table by the sign of the difference; the difference plotted against each covariate; a regression forest and `varPro` on the difference, with partial dependence; standardized coefficients from the bootstrap fits (drafted, switched off) |

Three of these choices teach the design something, and the template does them differently:

- **The own-arm trajectory carries the patient's own outcome.** The random effects added to it are
  estimated from fits that include the patient. The fixed-effect part is out of bag; the
  patient-specific part is not. The 2026-12-03 note reached the same problem for boostmtree from the
  other side: out of bag is not held out in boosting either. The template cross-fits (below).
- **Both trajectories carry the same random effects,** so on the linear-predictor scale the twin
  difference is the difference of the fixed effects alone, and the random effects enter only through
  the nonlinear `plogis()`. A boostmtree fit has no random effects, and its trajectories are
  predictions given the baseline covariates, so this question does not arise for it. It will arise
  again for `vt-mixed_model_fit`, and is recorded here for that design.
- **The grid runs to five years for every patient**, and so predicts past an arm's last visits wherever
  follow-up is shorter. The template stops at a horizon both arms cover, as `vt-survival_fit` does
  for RMST, and shows visit density along the grid.

## Exemplar 1b, the boostmtree twin job (2026-12-16)

The study then wrote the boostmtree version, which exemplar 1 was not. It is **the same study**, so it
does not count toward the gate. It is the first job anywhere that fits boostmtree per arm and predicts
each arm's patients under the other, so it is the first evidence for the method, where exemplar 1 was
evidence for the shape only.

It is built from three jobs, not one:

- **Two `nb-boostmtree_fit` jobs**, one per arm, each selecting its arm with `WHERE`, with the same
  predictors and settings (`M = 1000`, `NU = 0.05`, `K = 5`, `N_KNOTS = 10`, `MTRY = NULL`,
  `K_SHADOW = 5`). Each has its own `nb-boostmtree_explain` job.
- **One twin job**, written by the study, which reads the two saved fits and does the rest.

What the twin job does, and where it departs from this design:

| | exemplar 1b | this design |
|---|---|---|
| Full fits | made by the two `nb-boostmtree_fit` jobs and read from their saved `.rds` | made by this job |
| Training cohort | each arm's `WHERE` cohort, every patient | the arm's eligible patients only |
| Eligibility | limits only who is sent through the other arm's model, from a CSV of IDs | read from a `vt-eligibility` set, and limits the fits too |
| Own-arm values | first out of bag (`predict(use.cv.flag = TRUE)`); cross-fitted since 2026-12-16 | cross-fitted |
| Cross-fits | `FOLDS = 5` refits per arm, grown from the training rows the saved fit keeps, shadows included, each cached on its own; repeated over `REPEATS = 3` fold splits and averaged since 2026-12-16 | `FOLDS` fits per arm from the data |
| Missing predictors | filled once with `randomForestSRC::impute()`, seeded, before fitting; every run in the second round used this. Runs before 2026-12-16 left them to `na.impute` (see gate question 8) | imputed once upstream (answered 2026-12-10, gate question 8) |
| Shadows | carried in from the fits; a patient sent through the other model brings their own arm's shuffled shadow values | none (`K_SHADOW` dropped) |
| Horizon | default: the smaller of the two arms' 90th percentiles of visit time | inside both arms' visit times; no default |
| Grid | 201 points over `[0, HORIZON]` | `GRID_STEP` |
| Effect | per patient, the area between own-arm and twin curves over `[0, HORIZON]`, and that area over `HORIZON`; per visit, observed minus twin and own-arm minus twin, each modeled with a linear mixed model (natural spline in time, random intercept and slope by patient), reported time-averaged and at named times | area and mean difference per patient |

Three things it teaches the design:

- **Composing from `nb-boostmtree_fit` is a real alternative to fitting inside the twin job.** It
  reuses the fit, its checks and its explain job unchanged, and leaves the twin job only the cross-fits
  and the comparison. Its cost is that the fit cohort is the `WHERE` cohort rather than the eligible
  one, and that the settings the refits need must agree with the full fits. The saved boostmtree
  object keeps `M`, `nu` and `k` but not `n.knots` or `mtry` (boostmtree 2.0.15); the study's job
  restates those two by hand. A template should read all five from the `nb-boostmtree_fit` lineage,
  which records them (`analysis$M`, `nu`, `k`, `n_knots`, `mtry`),
  mapping a recorded `mtry` of `"all"` back to `NULL` before passing it to `boostmtree()`.
- **Out of bag reached a study before cross-fitting did,** as the 2026-12-03 note warned it would. The
  job used `predict(use.cv.flag = TRUE)` for its own-arm values and flagged the in-bag problem itself;
  the cross-fits were added to the study's job on 2026-12-16.
- **Observed minus twin at each visit** is an effect this design does not offer: it compares the twin
  with the data rather than with a second model, so no own-arm model's error is in it. It answers part
  of gate question 2, below.

The cross-fitted run finished on 2026-12-16; its cost and its stopping iterations are under gate
question 5. Its own-arm values, cross-fitted, agreed with the observed outcomes to within about three
percentage points in both arms, time-averaged.

## Exemplar 1b, second round (2026-12-16 to 18)

The study ran four more analyses on the same jobs. None of them is a second study. The repeated
cross-fitting ran on the evening of 2026-12-16, after that day's first cross-fitted run; the other
three ran on 2026-12-17 and 18.

- **Repeated cross-fitting.** The twin job now draws `REPEATS = 3` fold splits of `FOLDS = 5` and
  averages each patient's held-out predictions over them, 30 refits in all, to steady the erratic
  stopping iterations gate question 5 records for the smaller arm. It triples the refit cost.
- **A second outcome.** The same twin shape on a second binary response, symptomatic success at each
  postoperative symptom score, with its own fit, explain, eligibility and twin jobs. Same family,
  so `TARGET` and the log-scale caveat are still unexercised (gate question 3).
- **The pooled one-model comparison** (gate question 9), cross-fitted as that question requires.
- **An adjusted parametric check.** Three separate logistic mixed models of the response, each with
  the arm, a natural spline in time and a random intercept per patient: one with nothing else, one
  adding the predictors the arm fits' importance runs found, and one adding every predictor. Each
  model gives its own risk difference: each patient's prediction under their own arm minus under the
  other, with their own random intercept, averaged over each arm's visits. All three run in minutes.
  **It is a sensitivity analysis, not the twins' estimand.** The random intercept is estimated from
  the patient's own observed outcomes, so both of its predictions condition on information after
  treatment, and the intercept does not cancel after the inverse logit (the same issue "Exemplar 1"
  records for its shared random effects). Averaging over observed visits weights each patient by their
  visit count, where the twins' effect is a per-patient mean over a common window (see "The difference
  over the window"). Sharing percentage-point units does not make the two comparable. Before agreement
  or disagreement with it is used to judge the twin design, the comparison has to be standardized to
  the same eligible patients, time grid and weights, with the random effects integrated out.

What the round teaches the design:

- **Per-arm boosting fits may carry much of the unadjusted arm difference.** Both arm fits stopped
  early, and their importance runs found few predictors above the noise band. A model that learns
  little predicts close to its arm's average for everyone, so the twin difference can come out near
  the crude difference between the arms. On the first outcome the twins gave about +18 and -14 points
  (cross-fitted own minus twin); the mixed models gave +17.6 unadjusted and about +10 with the two
  kept predictors, the spline and all-predictor versions agreeing. That is descriptive, not a finding
  that the twins under-adjust: the estimands differ (above), and agreement between the selected and
  all-predictor versions cannot establish exchangeability or a correct specification. The template
  cannot show this from the twins alone.
- **A pooled model can learn none of it.** The pooled fit, with the arm as a predictor, left the arm
  at the floor of its importance runs: flipping it moved predictions by 0.3 points, and its fitted
  means by arm were 0.484 and 0.476 against observed 0.528 and 0.384. Descriptively, the two boosting
  designs bracket the mixed models' adjusted estimate rather than agreeing with it; for the reasons
  above that is not evidence of which is right. Gate question 9 is answered below.
- **Observed minus twin includes the own-arm model's residual.** On the same visits and weights,
  observed minus twin = (own minus twin) + (observed minus own). On the second outcome the held-out
  own-arm fits predicted about 5 points below their arm's observed rate (fitted means 0.873 and 0.840
  against observed 0.921 and 0.896), so the second term was about +5 in both directions: observed
  minus twin read +8.9 and -0.1 where own minus twin read +3.9 and -5.0. That residual is the own-arm
  model's; it says nothing about the twin model's calibration, which the unobserved alternative
  outcome cannot establish. The study's fitted and observed means were taken over every patient's
  visits, while the contrast covered eligible patients within the horizon, so the identity held only
  roughly. The report should state the identity and print both terms, with the fitted and observed
  means taken over the same held-out patients, visits and weights as the contrast.
- **Colour is the arm, linetype the role.** The maintainer decided on 2026-12-17 that each arm keeps
  one colour in every figure, with a patient's own-arm curve solid and the twin dashed, so a reader
  never has to relearn which colour means which model between panels. The template's twin figures
  are to follow it.
- **Composing from saved fits needs the fits pinned.** Once a study has a second outcome, a search for
  an arm's saved fit by set name alone finds one per outcome. A template that composes from
  `nb-boostmtree_fit` must find the fit by subject and type together, or take its path.

## The shape of the job

Two inputs and one product, as for `vt-survival_fit`:

1. A `vt-eligibility` set, named by `ELIG_SET` and read from `estimates/<set>/elig.rds`, unchanged.
   Eligibility is a judgment about baseline covariates on one row per patient, so this job never
   recomputes it.
2. The repeated-measures data: the same cohort the eligibility job read, joined to the visits.
   `DATASET`, `ANALYSIS_SET` and `WHERE` name the patient-level cohort as the eligibility job named it,
   and `JOIN` names the visits dataset with `REDUCE <- NULL`, so the rows are one per visit and
   `KEY <- c(ID, TIME)`. This keeps the cohort's data hash the one the eligibility set recorded
   (see "The eligibility read").
3. The product, `estimates/vt-boostmtree_fit.rds`, read by `vt-boostmtree_explain`.

### Sections

The report follows `vt-survival_fit` section for section where the outcome allows:

| `vt-survival_fit` | `vt-boostmtree_fit` |
|---|---|
| `setup` | `setup`, `SUBJECT`/`TYPE` as every template |
| Study choices | Study choices (below) |
| Cohort (`tbl-data`, arm counts) | Cohort: patients and visits by arm, visits per patient, the longest follow-up per arm |
| `elig-read` | `elig-read`, with the hash check changed (below) |
| Predictors | Predictors, the same rules, and the constant-within-patient check from `nb-boostmtree_fit` |
| The observed outcome (Kaplan-Meier) | The observed outcome: each arm's observed values over visit time with a smooth, and a visit-density strip per arm |
| Eligibility, and the outside-range table | the same tables, read from the set |
| The arm forests | The arm fits: a full fit and `FOLDS` cross-fits per arm |
| `tbl-performance` (C-index) | Fit checks per arm: Best M, cross-validated error, whether the error was still falling at `M` (as `nb-boostmtree_fit`) |
| Calibration fifths | Folded into observed against expected |
| `identifiability` | `identifiability`, counting visits as well as patients |
| Twin curves | Twin trajectories |
| The difference in RMST | The difference over the window |
| Observed against expected | Observed against expected, on held-out patients' observed visits |
| `fig-spaghetti` | `fig-spaghetti`, one line per patient and arm, thinned by `SPAGHETTI_N` as now |
| Handoff | Handoff |

## Study choices

Carried from `nb-boostmtree_fit`, with its comments and its reasons: `DATASET`, `ANALYSIS_SET`,
`WHERE`, `ID`, `TIME`, `KEY`, `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY`, `RESPONSE`, `FAMILY`, `M`,
`NU`, `K`, `N_KNOTS`, `MTRY`, `CORES`, `SEED`, `REFIT`, `SAVE_FIGURES` and `FIGURES`. `M`, `NU`, `K`,
`N_KNOTS` and `MTRY` apply to every fit of both arms; a study that needs different settings per arm has
not been seen yet and is left to the second exemplar.

Carried from `vt-survival_fit`, with the same meaning: `ARM`, `ARMS`, `NO_ARM`, `VP_SET`, `PREDICTORS`,
`EXCLUDE`, `ELIG_SET`, `IMPUTATION`, `IMPUTATION_USE`, `HORIZON`, `TEST_LEVEL` and `SPAGHETTI_N`.

Changed:

- **`PREDICTORS` must be named, or come from `VP_SET`.** `nb-boostmtree_fit` accepts `NULL` for
  every other column. Here that would take visit-level columns and anything measured after the
  treatment decision, which `EXCLUDE` exists to keep out, so `NULL` stops the job.
- **`HORIZON`** is in `TIME`'s units, as now, and must not pass the last visit time of either arm.
  The job stops if it does, naming each arm's last visit.

New:

| choice | default | meaning |
|---|---|---|
| `GRID_STEP` | `0.1` | spacing of the common prediction grid, `seq(0, HORIZON, by = GRID_STEP)` with `HORIZON` appended when the step does not reach it, so the area always covers `[0, HORIZON]`; in `TIME`'s units. Exemplar 1 used `0.1` years |
| `FOLDS` | `5` | cross-fitting folds per arm, by patient. The 2026-12-03 note names five as the reference and three as the cheaper choice a study may record |
| `BETTER` | `"higher"` | whether a higher response is the better outcome. It orients the effect, so a positive difference always favors `ARMS[1]` |
| `TARGET` | `NULL` | for an ordinal or nominal `RESPONSE`, the one scalar the trajectories are drawn on: a category, a cumulative threshold, or the expected score. Required for those families, and refused for the others (2026-12-03, choice 4) |

Dropped, with the reason:

- `STATUS`, `TAU`, `NTREE`, `NSPLIT`: survival and forest settings with no counterpart.
- `MIN_EVENTS_PER_FEATURE`: a time-to-event rule of thumb. Its place is taken by a report of patients
  and visits per arm, with a draft mark when the smaller arm has fewer patients than a floor to be set
  from the second exemplar. No number is proposed from one study.
- `NA_ACTION`: `vt-survival_fit` passes it to `rfsrc`. Whether boostmtree imputes predictors inside the
  fit is to be read from the installed documentation at implementation, not assumed. Until then the
  design requires complete baseline predictors, imputed upstream as exemplar 1 did, and read through
  `IMPUTATION` and `IMPUTATION_USE` as the eligibility set was.
- `K_SHADOW`, `N_REFITS`, `SENSITIVITY`: they serve `nb-boostmtree_explain`'s importance noise band and
  its seed check. The twin explain step ranks covariates against the difference, not against the arm
  fits, so these would multiply an already expensive fit for nothing the companion reads.

## The eligibility read

`elig-read` is `vt-survival_fit`'s chunk with one change. That chunk stops when any data hash this job
read is not one the eligibility set recorded. With visits joined, this job reads one dataset more than
the eligibility job did, so the check would always stop. The template turns the comparison around:
every hash the set recorded must be among this job's (`setdiff(.sha_set, .sha_now)` empty), and this
job may read one more, the visits. A set judged on a cohort, or a joined covariate dataset, that has
since been rebuilt is still refused. Every other
check stays as written: the study key fingerprint, the imputation, every modeled patient present in
the set and in the same arm.

The patient check runs on the unique patients of the long data. An eligible patient with no visit
stops the job, which names the count, because the fitted cohort would then differ from the eligible one
(2026-12-03, "The shape of the job"). The study fixes it upstream, in the cohort both jobs read.

## The arm fits

Per arm, on that arm's eligible patients:

- **One full fit**, as `nb-boostmtree_fit` fits: `cv.flag = TRUE`, `mod.grad = TRUE`, the patient
  passed through `id` as the study-keyed digest of `ID`, never the ID itself. It predicts the patients
  of the *other* arm, none of whom it saw.
- **`FOLDS` fold fits**, the arm's patients split into folds by patient (never by visit), each fold
  predicted by a fit on the remaining folds whose `M` is chosen by cross-validation inside those folds
  alone. Every own-arm trajectory then comes from a fit, and a stopping iteration, that never saw the
  patient (2026-12-03, choice 2).

That is `2 * (1 + FOLDS)` fits, twelve at the reference. Each is cached on its own,
`vt-boostmtree_fit-<arm>-full` and `vt-boostmtree_fit-<arm>-fold<k>`, so raising `FOLDS` or refitting
one arm costs only the fits that changed. The fold assignment is drawn under `SEED`, saved in the
handoff, and part of each fold fit's cache key.

The guards are `nb-boostmtree_fit`'s, applied per fit: `cache_would_fit()` decides which fits will run,
`guard_long_fit()` refuses a fit that would run from the console, and `guard_memory()` checks the
largest single fit, the larger arm's full fit, against `.boostmtree_need_gib()` at that arm's patient and visit
counts. The fits run one after another.

Cost, from `nb-boostmtree_fit`'s measurements: a fit's cost grows with the square of the patients, so
each arm's full fit costs about a quarter of a pooled fit when the arms are even, and each fold fit
about `((FOLDS - 1) / FOLDS)^2` of its arm's full fit. At five folds and even arms the whole job is
about `2 * 0.25 * (1 + 5 * 0.64)`, roughly twice one pooled fit. The report prints the counts the
estimate rests on; no run time is promised from one study. Exemplar 1b does not bear out the square:
its arms of about 211 and 112 patients, a squared ratio near 3.5, took about 1.5 to 1.6 times as
long per fit, nearer linear. Treat this estimate as a floor (gate question 5).

The cheaper out-of-bag path is not offered. `predict(use.cv.flag = TRUE)` returns no grid
(`muhat` is `NULL` under it in boostmtree 2.0.13), and out of bag is not held out in boosting. If
[boostmtree_src#39](https://github.com/ehrlinger/boostmtree_src/pull/39) lands, its grid is for
checking fit, as the 2026-12-03 note says.

## Twin trajectories

Every eligible patient is predicted on the common grid under both arms:

- own arm: the fold fit that held the patient out;
- other arm: the other arm's full fit.

`predict(object, x, tm, id, ...)` is boostmtree's signature in 2.0.13. `x` is the patient's one
baseline row, `tm` the grid. Patients who received neither arm (`NO_ARM`) are predicted under both
full fits, as `vt-survival_fit` predicts them under both forests. Before implementation, confirm from
the installed help that a binary or ordinal fit's grid prediction is on the probability scale, not the
link; the effect is defined on the response scale.

The trajectories are saved long: `ID`, `arm_of_curve`, `time`, `yhat`, and `source` (`"fold"` or
`"full"`), so the explain job can draw them without refitting.

## The difference over the window

For patient `i`, with `y1` and `y2` their trajectories under `ARMS[1]` and `ARMS[2]`:

- `area_i`, the trapezoid area of `y1 - y2` over `[0, HORIZON]`, in response units times `TIME`'s
  units. This is exemplar 1's quantity.
- `mean_i = area_i / HORIZON`, in the response's units: the mean difference over the window, the
  2026-12-03 choice. The report leads with it because a reader can read it against the response itself.

Both are multiplied by `-1` when `BETTER` is `"lower"`, so a positive value favors `ARMS[1]` in either
case, as a positive RMST difference does in `vt-survival_fit`. The report shows the distribution of
`mean_i` by arm received and the share of each arm whose twin favors the other arm.

For a log-scale continuous response, `mean_i` is on the log scale, and the report carries
`nb-boostmtree_fit`'s retransformation caveat.

## Observed against expected

`vt-survival_fit` tests each forest against the events of patients it did not train on. Here each arm's
fold predictions are compared with the observed response of the held-out patients at their own visit
times, which the fold fits predict as well as the grid. Visits are grouped into time bands along the
window; within each band the report gives the mean observed and mean predicted response per arm, with
an interval at `TEST_LEVEL`. For a binary response that is the observed proportion against the mean
predicted probability. The fold predictions are used, never the full fits', which saw every patient of
their arm (2026-12-03, choice 6).

## The handoff

One file, `estimates/vt-boostmtree_fit.rds`, built by `.attach_handoff_lineage()` as `vt-survival_fit`
builds `vt.rds`:

| element | contents |
|---|---|
| `effect` | per patient: `ID`, arm received, `area`, `mean` |
| `trajectories` | long: `ID`, `arm_of_curve`, `time`, `yhat`, `source` |
| `folds` | per patient: `ID`, arm, fold |
| `oe` | the observed-against-expected table |
| `eligibility` | as `vt-survival_fit` saves it, read from the set: `decision`, `methods`, `combine`, `variables`, `ps`, `outside_range`, `elig_set` and the rest |
| `predictors` | `names`, `vp_set` |
| `settings` | `arms`, `better`, `target`, `horizon`, `grid_step`, `folds`, `response`, `family`, `M`, `nu`, `k`, `n_knots`, `mtry`, `seed`, `test_level`, `time`, `id`, `id_key`, `arm`, `imputation`, `imputation_use`, `performance` (Best M and error per fit), `versions`, and `read`, everything `read_job_data()` was given |

Lineage: `data` is `.provenance_data` with the eligibility set's data appended, `artifacts` the
eligibility (and `vp`, when used) records, and `analysis` names the response, time and family as
`nb-boostmtree_fit` does.

**The fits are not in the handoff.** `vt.rds` keeps its forests so the explain job grows none.
`vt-boostmtree_explain` needs trajectories and effects, not fits, and twelve boostmtree fits would make
the file the size of the caches. They stay in the caches, which the handoff names. This is the one
place the saved-object contract departs from `vt-survival_fit` by choice rather than by outcome.

## The companion: a new `vt-boostmtree_explain`

**Decided here: a new template, not an extension of `vt-survival_explain`.**

- `vt-survival_explain` is written in RMST throughout: `GAIN_MIN` is in `TIME`'s units, `HORIZON`
  bounds an RMST, its twin-curve and received-best figures draw survival, and its stop messages name
  `vt-survival_fit`. Branching each of those on the outcome would make one template carry two
  vocabularies, the shape the `<method>_fit` naming (2026-12-03) set out to avoid.
- `nb-boostmtree_explain` is no better a base: it explains one fit's importance, and the twin explain
  step explains the difference.
- The two explain templates share most of their analysis: the contrast and its ranking, the eligibility
  sensitivity, strata, the standardized betas of the difference with overlap weights, and the table of
  who might benefit. When `vt-boostmtree_explain` is built, that shared part moves into internal
  helpers both templates call, rather than being copied. Moving it is a refactor of
  `vt-survival_explain` and is its own pull request, made before the new template.

What `vt-boostmtree_explain` adds over its sibling: trajectories drawn by arm in place of survival
curves, `GAIN_MIN` in the response's units, and the regression forest and `varPro` on the difference
that exemplar 1 ran, which `vp-fit` already covers as a pattern. Its ledger row is added when its design
is written.

## What does not carry over

| `vt-survival_fit` | here | why |
|---|---|---|
| one row per patient; a repeated `ID` stops the job | one row per visit, `KEY <- c(ID, TIME)` | the outcome is measured repeatedly |
| own arm out of bag | own arm cross-fitted | out of bag is not held out in boosting |
| survival curve per patient | trajectory per patient on a common grid | |
| RMST difference to `HORIZON` | mean difference over `[0, HORIZON]` | the analogue for a response measured over time |
| `HORIZON` inside both arms' follow-up | inside both arms' visit times | the same rule, read from visits |
| `TAU` | none | no cumulative hazard to hold |
| Kaplan-Meier of the observed outcome | observed values with a smooth and visit density | |
| C-index | Best M and cross-validated error | boostmtree's own measures, as `nb-boostmtree_fit` reports |
| events per feature | patients and visits per arm | no events |
| forests in the handoff | fits left in the caches | size, and the explain step does not need them |
| any data hash outside the set stops | every hash in the set must be read here; the visits may be extra | the visits are a second dataset |

## The gate

**One study is known, with two exemplars: exemplar 1 of the shape and exemplar 1b of the method.**
Both are the same study, so the gate is where it was. `AGENTS.md` adds a
template only once two studies have exercised the shape. The template is held until a second study runs
a per-arm twin analysis on a repeated-measures outcome, and, for this row, preferably with boostmtree.
The `vt-boostmtree_fit` row stays `queued` in the ledger.

What the second exemplar should settle:

1. **The model.** Does it fit boostmtree per arm? If both exemplars fit mixed models, the shape belongs
   to `vt-mixed_model_fit` first, and this design waits on a boostmtree study. The `vt-eligibility`
   design lists a study whose outcomes are modeled in boostmtree on another server; whether it models
   them per arm is not known from here.
2. **The effect.** Mean difference over the window, area, the difference at named times, or a slope?
   Exemplar 1 used the area. The handoff saves area and mean; a second study asking for differences at
   named times would add a column, not change the contract.
   *Exemplar 1b (2026-12-16):* the area and its mean over the window, and also observed minus twin at
   each visit, modeled over time. The second is the one to watch for in a second study.
   *Exemplar 1b, second round (2026-12-18):* observed minus twin = (own minus twin) + (observed minus
   own) on the same visits and weights, so it moves with the held-out own-arm model's residual, not
   with the twin model's calibration, which no observed outcome can check. On the second outcome that
   residual was about +5 points in both arms, and observed minus twin read one-sided where own minus
   twin did not. Offer observed minus twin beside own minus twin, never alone, with the residual term
   computed on the same held-out patients, visits and weights.
3. **The family.** Exemplar 1 is binary. A continuous or ordinal second exemplar tests `TARGET` and the
   log-scale caveat, which nothing exercises yet.
4. **The grid and the horizon.** Is a common grid to a horizon both arms cover what the second study
   needs, or does it want each patient predicted only within their own follow-up?
5. **The cross-fitting cost.** At the second study's size, does `FOLDS = 5` fit the session sizes the
   servers offer, or does the study need three, and does it record a leakage experiment?
   *Exemplar 1b (2026-12-16):* runs `FOLDS = 5`. Its full-fit jobs took about 11 and 17 minutes
   per arm, by their file times, which include rendering the report. The ten fold fits took about
   1 h 55 min, one after another, from the render's start to the last fold fit: 13 to 15 minutes
   each in the larger arm (about 169 patients per fit) and 9 in the smaller (about 90), loading and
   prediction included. A fold fit took most of what its arm's whole fit job did, well above the
   `((FOLDS - 1) / FOLDS)^2`, about 0.64 of a full fit, this design estimates, so treat that
   estimate as a floor.
   Each fold fit's cross-validated stopping iteration differed from its full fit's. In the larger
   arm it was 16 to 59, every one below the full fit's 80, which reads as a shift with fewer patients
   rather than noise. In the smaller arm it was 13 to 314 against the full fit's 100: at about 90
   patients per fold fit, cross-validation chooses M erratically. The fit-checks section should print each fold fit's Best M
   beside its arm's full fit; whether to warn on a wide spread, and below what arm size, is for the
   second exemplar.
6. **Per-arm settings.** Does either study need `M`, `NU` or `K` to differ between arms?
   *Exemplar 1b (2026-12-16):* no; both arms share every setting.
7. **A minimum arm size.** The floor for the draft mark, set from two studies rather than one.
8. **Predictors with missing values.** Imputed upstream, as exemplar 1 did, or left to the fit, which
   depends on what boostmtree supports.
   *Answered 2026-12-10:* boostmtree's `na.impute` imputes inside each tree and again at every
   `predict()` (boostmtree 2.0.15 docs), so a twin's trajectories would change between calls. Follow
   `nb-boostmtree_fit`: fill missing baseline predictors once with `randomForestSRC::impute()`,
   seeded, with `mi.qmd` through `IMPUTATION` and `IMPUTATION_USE` as the opt-in. Do not leave them
   to the fit.
   *Exemplar 1b (2026-12-16)* left them to `na.impute` with a fixed seed per `predict()` call, the
   practice the answer above advises against. Its fit jobs were upgraded the same day to the
   `nb-boostmtree_fit` version that fills them once, and every run since fills once.
9. **One model or two.** Exemplar 1b fits one model per arm, as this design assumes. The study plans
   to compare it with one pooled `nb-boostmtree_fit` with the arm as a predictor, each patient predicted
   with the arm flipped. Agreement would say the per-patient differences do not depend on the choice;
   disagreement, with the pooled model's differences smaller, would point to its shrinking the arm
   effect. The pooled version needs cross-fitting too, since both of a patient's predictions would come
   from a model that saw them.
   *Exemplar 1b, second round (2026-12-18):* they disagree, the pooled differences far smaller: about 0.3
   points either way against the per-arm +18 and -14. The arm sat at the floor of the pooled fit's
   importance runs. The study's mixed models put an adjusted estimate at about +10 and -10, between
   the two, but that is a descriptive bracket: the mixed models are an outcome-conditioned,
   visit-weighted sensitivity analysis, not an adjudicator of the arm effect. Their adjustment set
   came from within-arm importance runs, which do not establish a confounder set, and an additive arm
   term with a common time spline imposes one arm log-odds ratio even where the arms' trajectories
   differ. If the design adds a parametric check beside the twins, it should use a baseline adjustment
   set declared in advance, assess arm-by-time interaction, and be compared with the twins on matched
   populations and weights, with random effects integrated out, before any discrepancy is attributed
   to shrinkage or to too little adjustment. Whether to add one is for the second exemplar to confirm.

## Out of scope

- Pooling across multiple imputations, out of scope for `vt-survival_fit` too.
- Time-varying predictors. Baseline only (2026-12-03, choice 5).
- The template, its tests and its `.lintr` entry, which wait on the gate.
- `vt-mixed_model_fit`, for which exemplar 1 is also evidence. The two observations above on random
  effects belong in its design.
