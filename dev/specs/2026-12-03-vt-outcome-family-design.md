# Design: the `vt` outcome family, twins for every outcome a study has

2026-12-03. Status: **draft for the maintainer's review. No template code is written until it is
reviewed.** Sections 1 to 8 are proposals; section 9 lists the questions only the maintainer (and, for
the boostmtree twin, Andrew Toth) can settle.

Builds on `dev/specs/2026-12-02-vt-eligibility-design.md` and its "As built" section
([#717](https://github.com/ehrlinger/hvtiRtemplates/pull/717), open when this was written; this branch
starts from its head, `feat/vt-fit-eligibility-figures`).

## Why

`vt-eligibility` now judges which patients each arm can speak for and saves that judgment as
`<set>/elig.rds`. One template reads it: `vt-fit`, which grows a **survival forest** per arm and
contrasts RMST. The studies that need twins do not all have that outcome:

- **AVSD (ST1264/1267).** Survival, composite death or transplant. The UVR arm has 50 patients and 12
  of the forest's events; its out-of-bag C-index is 0.53, an interval spanning chance. A forest is the
  wrong tool for that arm, and nothing in the family offers another.
- **COMMENCE (ST1375).** A **longitudinal** response (mean aortic valve gradient over visits), modelled
  by Andrew Toth with boostmtree. Eligibility came from a standalone notebook; the outcome model is a
  study notebook (`nb.boostmtree.avmngrad.jvt.*`), not a template.
- **ST1319, achalasia (Heller against POEM).** Eligibility from `vt-eligibility` (703 patients, matched
  the old `vt-fit` on every one). Outcomes are longitudinal and Toth is rerunning them with boostmtree
  in place of his LMM. Today they reach him as `eligibility-ids.csv`, and the twin model lives in his
  code.

The maintainer decided (2026-12-02/03) that the boostmtree twin runs are done **jointly with Toth while
the templates are still in development**. That makes the longitudinal twin the first member to build,
and COMMENCE and ST1319 its two exemplars.

## 1. What every twin job does, whatever the outcome

The method is `vt-fit`'s four steps, and only step 3 depends on the outcome:

1. **Predictors**: a treatment-blind screen (`vp-fit`) or a named set.
2. **Eligibility**: read from a `vt-eligibility` set, never recomputed (`ELIG_SET`).
3. **Arm models and twin predictions**: one model per arm; each patient predicted under the arm received
   (out of sample where the engine allows) and under the other arm.
4. **The contrast**: one number per patient, first arm minus second, summarized by `vt-explain`.

So the family is one eligibility job, one explain job, and **one fit job per outcome type**. Each fit
job differs in its engine, its per-patient contrast and its calibration check; everything around them
(reading the set, the key, lineage and arm checks, the age cap, the propensity model for the betas, the
handoff) is shared and is moved, not rewritten.

| outcome | engine | per-patient contrast (first arm minus second) | own-arm prediction |
|---|---|---|---|
| survival, enough events | `randomForestSRC::rfsrc` per arm (`vt-fit`, unchanged) | RMST to `HORIZON`; risk ratio at `HORIZON` | out of bag |
| survival, few events | `TemporalHazard::hazard()` (section 3) | RMST to `HORIZON`; risk ratio at `HORIZON` | in sample (stated) |
| binary | `rfsrc` classification per arm (`rfc-fit`'s code) | risk difference; log risk ratio | out of bag |
| continuous | `rfsrc` regression per arm (`rfr-fit`'s code) | mean difference | out of bag |
| longitudinal | `boostmtree` per arm (`nb-boostmtree_fit`'s code) | restricted mean response difference over `[0, HORIZON]`; difference at `HORIZON` | cross-validated if the engine gives it, else in sample (Q6) |

The **restricted mean response difference** is the longitudinal analogue of RMST: the area between a
patient's two predicted trajectories from time zero to `HORIZON`, divided by `HORIZON`, so it reads in
the response's units ("on average over four years, 3.1 mmHg lower under POEM"). The difference at
`HORIZON` is reported beside it, because a reader asks for it, but it rests on the sparsest visits.

## 2. Names: siblings of `vt-fit`, not a choice inside it

**Proposed: four new sibling templates; `vt-fit` keeps its name and its job.**

| template file | qualifier | job name | outcome | ledger status at first merge |
|---|---|---|---|---|
| `vt-fit.qmd` | `fit` | `vt.fit.<subject>.<type>.qmd` | survival, forest | in-flight (unchanged) |
| `vt-fit_hazard.qmd` | `fit_hazard` | `vt.fit_hazard.…` | survival, parametric | queued, then in-flight (Q3) |
| `vt-fit_binary.qmd` | `fit_binary` | `vt.fit_binary.…` | binary | **queued** (no exemplar, Q2) |
| `vt-fit_continuous.qmd` | `fit_continuous` | `vt.fit_continuous.…` | continuous | **queued** (no exemplar, Q2) |
| `vt-fit_longitudinal.qmd` | `fit_longitudinal` | `vt.fit_longitudinal.…` | repeated measures | in-flight, built first |

Why siblings and not `OUTCOME <- "survival" | "binary" | …` inside `vt-fit`:

- **The template is the product, and a study author reads it.** `vt-fit` is 1,151 lines for one outcome.
  Four outcomes in one file would put three dead branches in front of every reader, and the `EDIT:`
  markers of the branches not taken would make every job unfinished by the package's own rule.
- **Each engine has its own run discipline.** A boostmtree fit takes hours and needs `run_job()`,
  `guard_long_fit()` and `guard_memory()`; a classification forest takes minutes. One file would carry
  every guard for every case.
- **The ledger gates a template, not a branch.** The two-exemplar rule and the `in-flight`/`shipped`
  status are per row. Siblings let the longitudinal twin ship on COMMENCE and ST1319 while the binary
  twin waits for a study, which one file cannot express.
- **No job is renamed.** AVSD's and ST1319's `vt.fit.*` jobs stay what they are; `upgrade_job()` needs
  no rename alias (section 7).

The qualifier is `fit_<outcome>` rather than `<outcome>` so `template_list()` sorts the fit jobs
together and a reader of `vt.fit_binary.dead30.vt.qmd` sees at once that it is a fit. It follows
`nb-boostmtree_fit`'s underscore, the one separator a qualifier may hold. The survival forest stays
`fit` (not `fit_survival`), since renaming it would buy symmetry at the price of every existing job. The
alternative, naming by engine (`fit_rfc`, `fit_boostmtree`), matches the code reused but not the
question the study author starts from ("my outcome is binary"); it is Q1.

`vt-explain` stays **one** template (section 5).

## 3. Survival: forest or parametric, by events per arm

### The rule

Count, **per arm**, events against candidate predictors, as `vt-fit` already does with
`.check_events_per_feature()` (R/events-per-feature.R):

| smallest arm's events per candidate predictor | model | why |
|---|---|---|
| at least `MIN_EVENTS_PER_FEATURE` (default 20) | per-arm survival forest, `vt-fit` | a forest learns interactions only where its leaves hold events; `vt-fit` sizes leaves at about two events, so 20 per feature leaves room for splits on most of them |
| at least 10 per **model parameter**, but under the forest's floor | parametric hazard, `vt-fit_hazard` | a model whose shape is fixed in advance spends events only on coefficients; 10 events per parameter is the conventional floor for a regression on a time-to-event outcome (Peduzzi et al. 1995; Riley et al. 2020 for a fuller sample-size calculation) |
| under 10 per parameter even with few covariates | neither | report eligibility and the observed outcome by arm (Kaplan-Meier); state that no twin model is supported |

**Justification, from the studies.** AVSD's UVR arm, 12 events and 24 screened predictors (0.5 per
feature), gave an out-of-bag C-index of 0.53 (95% interval 0.44 to 0.74): the forest has learned nothing
an interval can tell from chance, and every UVR twin curve is that forest. The BVR arm, with most of the
cohort's 67 events, reached 0.67. The floor is the same number `vt-fit` warns at today, so the rule adds
no new threshold to the forest side; it adds a destination for the patients it already warns about.

**Choice, not a switch (Q4).** Proposed: the rule is computed and printed in both survival templates,
and each says when the study is on the other side of it, naming the sibling. Neither template changes
engine on its own: a model that changes when one more event is recorded is a model a reader cannot
reproduce from the report.

### `vt-fit_hazard`

- **Shape from an `hz` job.** The phases (early, constant, late) are fitted once on the pooled cohort by
  an `hz` job and read by `HZ_SET`, as `hm` reads its shape. An arm with 12 events cannot identify a
  multiphase shape on its own; the pooled cohort can, and the shape is a description of the follow-up
  time, not of the treatment.
- **One model, arm-specific covariate effects (Q3).** Covariates enter each phase with an arm main
  effect and arm-by-covariate interactions for a short, clinically chosen list (`PREDICTORS`, checked
  against 10 per parameter in the smaller arm). A patient's twin is the same model with the arm swapped.
  This borrows the larger arm's information about the shape while letting each covariate act
  differently by arm, which is what a twin contrast is. Two separate per-arm hazard fits are the
  alternative; they reproduce `vt-fit`'s design exactly but ask the small arm to identify its own phases.
- **Reuses**: `hz`'s phase specification and `hazard()` call; `hm`'s covariate entry; `vt-fit`'s
  `vt_rmst()`, observed-against-expected test (the cumulative hazard comes from `predict()`), calibration
  table and KM figure, all moved unchanged.
- **Own-arm predictions are in sample**, and the report says so beside the calibration: a parametric
  model with few parameters is less optimistic than a forest, but no out-of-bag counterpart exists.

## 4. What each fit job reads and saves

### Reads from `elig.rds`

Every fit job reads the set exactly as `vt-fit`'s `elig-read` chunk does today, and the chunk moves to an
internal helper (`.vt_read_elig()`, R/vt-elig.R) so the five templates call one implementation:

| element | used for |
|---|---|
| `settings$id_key` | refuse a set digested under another study key |
| lineage `data` | refuse a set judged on other data (changed, below) |
| `decision` | `elig`, `elig_<method>`, `elig_propensity`, `elig_caliper` joined to every patient |
| `arm` | refuse a patient in another arm here than there |
| `age_cap` | cap the same age column the same way |
| `outside_range`, `variables` | the outside-range table for the predictors eligibility did not judge |
| `methods`, `combine`, `gower_reference`, `sid_set`, `isolation`, `ordinal`, `sid_variables` | copied to the handoff for `vt-explain` |

**The lineage check changes direction (all five templates).** `vt-fit` today refuses unless every
dataset it reads was read by the set (`setdiff(.sha_now, .sha_set)` empty). That forbids reading an
outcome dataset the set never saw, which is the normal case for a longitudinal outcome (visits in one
file, baseline in another) and was the ST1319 case for survival too (`built_vt` has no time or status).
Proposed: **every dataset the set judged must be read here**, by `DATASET` or `JOIN`; this job may read
more. The patients are still tied by the key fingerprint and every modelled patient must be in the set
in the same arm (decision B of the eligibility spec, unchanged). A test asserts both directions.

### Longitudinal specifics

- `DATASET` is the visit-level data (`KEY <- c(ID, TIME)`, as in `nb-boostmtree_fit`); the baseline
  dataset the set judged is read by `JOIN`. Eligibility is per patient; it is joined to every visit by
  the patient's digest.
- **Predictors must be constant within a patient.** A time-varying covariate measured after treatment
  is on the path from treatment to outcome, and swapping the arm cannot say what it would have been.
  The job stops and names any predictor that varies, the check `nb-boostmtree_fit` already makes for
  shadows.
- The twin is predicted on a common grid of `GRID_N` times from zero to `HORIZON`, for every patient
  under both arms. Only these small frames are kept: COMMENCE learned that a whole `predict()` object is
  9.4 GB.
- `HIGHER_IS_BETTER` (study choice, no default, `EDIT:`): whether a larger response is a better outcome
  (ejection fraction) or a worse one (gradient, dysphagia score). `vt-explain`'s "received the better
  arm" and "who might benefit" read it. Survival sets it to `TRUE` (more RMST is better), binary to
  `FALSE` (the event is the bad outcome) unless the study says otherwise.

### Saves `vt.rds`, one contract for every outcome

Today `vt.rds` is survival-shaped (`rmst`, `curves` with `surv`, `settings$time`/`status`). Proposed: an
outcome-neutral core that every fit job writes, plus its own detail.

| element | content | survival forest | hazard | binary | continuous | longitudinal |
|---|---|---|---|---|---|---|
| `outcome` | `type`, `engine`, `measure`, `units`, `horizon`, `higher_is_better`, `label` | yes | yes | yes | yes | yes |
| `effect` | per patient: `ID`, `arm`, `no_arm`, `pred_<arm1>`, `pred_<arm2>`, `diff`, `log_ratio` (or `NA`), the `elig*` columns | yes | yes | yes | yes | yes |
| `curves` | `ID`, `arm_of_curve`, `time`, `value` | survival | survival | `NULL` | `NULL` | trajectory |
| `rmst` | as today | yes (kept for old readers) | yes | no | no | no |
| `fits` | the arm models, when small enough | forests | hazard fit | forests | forests | `NULL`: cache names and versions only |
| `oe`, `settings$performance`, `settings$calibration` | the fit checks | as today | as today | AUC, Brier, calibration | OOB R², calibration | CV error, observed against fitted |
| `eligibility` | as `vt.rds` today, `ps` included | yes | yes | yes | yes | yes |
| `predictors`, `settings` | as today, `settings$read` the same | yes | yes | yes | yes | yes |

`log_ratio` is what the standardized betas regress on today (`log_rr`, the log of the first arm's risk
over the second's at `HORIZON`). For a continuous or longitudinal outcome there is no ratio, so the betas
regress on `diff` instead and their caption says so (Q7).

The boostmtree fits stay in their caches, not in `vt.rds`: at COMMENCE's size a fit is 6.8 GB in memory
and 19 GB on disk. `vt-explain` never needs them, because it reads predictions, not models (checked:
nothing in `vt-explain.qmd` reads `forests`).

## 5. `vt-explain`: one template, reading the contract

`vt-explain` already summarizes one number per patient. Proposed: it reads `effect` and `outcome`, and
branches only where the outcome changes the picture.

- **Unchanged in shape**: contrast by arm, ranking, sensitivity by eligibility rule, the difference
  against the distance to the other arm, strata, overlap-weighted betas, who might benefit. Axis labels
  and captions come from `outcome$measure` and `outcome$units` ("RMST difference (years)", "Risk
  difference", "Restricted mean gradient difference (mmHg)").
- **`GAIN_MIN`** is in the contrast's units, read from `outcome$units`, and its sign from
  `outcome$higher_is_better`.
- **Twin curves**: survival curves for the survival twins, trajectories for the longitudinal twin, and
  no figure (one line) for binary and continuous.
- **Old `vt.rds`** (no `outcome`): read as survival, `effect` built from `rmst`. A rerender of `vt-fit`
  writes the new contract; no upgrade is needed.
- The stale eligibility-only refusal in the `handoff` chunk (`settings$eligibility_only`) goes; that mode
  was retired by the split.

Why not a `vt-explain_<outcome>` per fit: the explanations are the same analysis of a per-patient
number, and five copies would drift. The fit jobs differ in engines; the explain job differs only in
labels and one figure.

Engine-specific explanation (boostmtree importance against shadows, partial effects over time) is
**not** `vt-explain`'s job. A study that wants it renders `nb-boostmtree_explain` on the arm fits; how
that job finds a `vt-fit_longitudinal` fit is Q8.

## 6. Code reused, and where it moves

| source | what | goes to |
|---|---|---|
| `vt-fit` `elig-read`, age cap, `predictors` leak and arm checks | read and check the set | `R/vt-elig.R` (`.vt_read_elig()`, `.vt_predictors()`), tested once, called by every fit |
| `vt-fit` `vt_rmst()`, `oe`, calibration, KM | survival contrast and checks | `vt-fit` and `vt-fit_hazard` (chunks copied; moving them to R/ waits for `hvtiRforests`, as the vt design of 2026-10-22 records) |
| `vt-fit` `save` | the handoff | `R/vt-handoff.R` (`.vt_handoff()`), so the five templates cannot write five shapes |
| `rfc-fit` | class-imbalance switch to RFQ, Brier, AUC, ROC | `vt-fit_binary`, per arm |
| `rfr-fit` | OOB error, predicted against observed | `vt-fit_continuous`, per arm |
| `nb-boostmtree_fit` | the quoted fit call, digest of the patient ID, knot guard, `guard_long_fit()`, `guard_memory()`, `cache_fit()` with `packages = "randomForestSRC"`, versions table, observed against fitted | `vt-fit_longitudinal`, called once per arm (shadows: Q6) |
| `hz` | phase specification, `hazard()` | `vt-fit_hazard`, read through `HZ_SET` |
| `hm` | covariates entered into phases | `vt-fit_hazard` |
| `vt-fit` `ps_forest()` | the propensity model on the model's predictors (`eligibility$ps`) | every fit, unchanged |

The boostmtree and ggBoostedTrees install lines and pins are `nb-boostmtree_fit`'s, and
`dev/check-boostmtree-pin.py` reads every `nb-boostmtree*` template; it must read
`vt-fit_longitudinal` too, or a pin move passes CI and breaks the twin.

## 7. Catalog, ledger, `upgrade_job()`, lint, README

- **`inst/extdata/templates.json`** (the roadmap ledger is this file's `templates` array;
  `dev/specs/artifacts/check-roadmap-counts.py` checks it against `inst/templates/` both ways). Four new
  rows under `vt`, the prefix already wholly qualified:
  - `(vt, fit_longitudinal)`, `in-flight` when its template lands; upstream `vt-eligibility`, `vp-fit`;
    `uses` `boostmtree::boostmtree`; note naming COMMENCE and ST1319 as the two exemplars and Toth as
    co-developer.
  - `(vt, fit_hazard)`, `queued` until Q3 names its exemplars; upstream `vt-eligibility`, `hz`, `vp-fit`.
  - `(vt, fit_binary)`, `(vt, fit_continuous)`, `queued`, `blocked_on` null, note "no study has run this
    shape; built when one does".
  - `vt-explain`'s upstream gains the four fits; `vt-eligibility`'s downstream lists all five.
  - A `queued` row asserts no file, so the check passes with the rows added before the templates.
- **`upgrade_job()`**: **no change for this family.** No template is renamed, so no `renamed` alias and
  no split. `vt-fit` jobs upgrade as any job does; the `vt.rds` contract change is internal to its save
  chunk. The new templates have no old jobs. `dev/template-history/build.R` picks the new texts up at
  the next bump, as it does every template.
- **`R/upgrade-vt-split.R`** is untouched; it splits pre-2026-12-02 `vt-fit` jobs and still targets
  `vt-fit`.
- **`.lintr`**: one file key per new template, with `vt-fit`'s per-linter list.
- **`inst/templates/README.md`**: a row per new template, its figure names, and `vt-explain`'s row
  saying it explains any `vt-fit*` job.
- **`hvti_taxonomy()`**: no change; `vt` is a prefix already.
- **Pipeline figure** (eligibility spec, "The pipeline after the split") gains the fit siblings.

## 8. Build order and tests

1. **The contract first, with no new template**: `.vt_read_elig()`, `.vt_handoff()`, the lineage check's
   new direction, `vt-fit` writing `outcome` and `effect`, `vt-explain` reading them (old `vt.rds` still
   read). Tests: the existing `vt` suite unchanged in result; an old-shape `vt.rds` fixture explained; a
   set whose dataset this job does not read is refused, and a job that reads one dataset more is not.
2. **`vt-fit_longitudinal`, with Toth**, on a simulated visit-level fixture in the tests (`vt_data()`
   extended with visits) and then on COMMENCE and ST1319 on lri. Tests: every chunk through `rf_run()`
   at a tiny `M`; a varying predictor refused; the restricted mean difference against a hand-computed
   one on two known trajectories; the boostmtree pin check reading the template. Renders run on lri, by
   the maintainer, never from the Mac.
3. **`vt-fit_hazard`**, once Q3 names a study (AVSD's UVR arm is the candidate).
4. **`vt-fit_binary`, `vt-fit_continuous`**: when a study needs them. Their contrast and check code is
   `rfc-fit`'s and `rfr-fit`'s, so they are short when they come.

Each step is its own pull request, with a `news/` fragment and no version bump.

## 9. Open questions for the maintainer

1. **Names.** `fit_<outcome>` (`fit_binary`, `fit_longitudinal`) as proposed, or `fit_<engine>`
   (`fit_rfc`, `fit_boostmtree`)? And `fit` stays the survival forest rather than becoming
   `fit_survival`?
2. **The two-exemplar rule for binary and continuous.** No study known to this repo has run a binary or
   continuous twin. Proposed: ledger rows `queued`, no template. The alternative is to build them now
   `in-flight`, as `vt-fit` was built from one study on 2026-10-22 by your decision; here it would be
   zero. A `job_census()` run on lri for binary or continuous outcome twins would settle whether a study
   exists.
3. **The parametric survival twin.** One pooled hazard model with arm-by-covariate terms and an `hz`
   shape (proposed), or two per-arm hazard fits as `vt-fit` grows two forests? And is AVSD's UVR arm its
   first exemplar?
4. **Choosing by events.** Advisory, with each survival template naming the other when the study is on
   the wrong side of the floor (proposed), or a stop?
5. **How Toth's boostmtree twins are built.** The COMMENCE fit (`boost.avmngrad_CC.jvt.M500`) is a single
   fit across both arms, as far as the vault records. If it carries the arm as a predictor and swaps it at
   prediction, it is a pooled design, and AVSD's design check found a pooled forest lost the treatment
   difference; a boosted model has no way to force the arm into its trees either. Proposed: **per-arm
   fits**, matching `vt-fit`, with the pooled design as a comparison in one study, decided with Toth
   before the template is written.
6. **Out-of-sample own-arm predictions for boostmtree, and shadows.** Whether boostmtree's
   cross-validation returns per-patient out-of-fold fitted trajectories (to be read from the installed
   help before the plan, not assumed), and whether the twin fit carries shadow covariates (proposed: no;
   they serve importance, which is `nb-boostmtree_explain`'s, and cost about 17% more fit time).
7. **The betas for a non-ratio outcome.** Regress the standardized betas on the difference for
   continuous and longitudinal twins (proposed), or on a ratio of predicted means where the response is
   positive?
8. **Engine explanation of the twin fits.** Should `nb-boostmtree_explain` read a `vt-fit_longitudinal`
   arm fit (it would need the arm's cache name and the patient subset), or is importance per arm out of
   scope for the twin paper?
9. **`HORIZON` for ST1319 and COMMENCE**, and the response's direction (`HIGHER_IS_BETTER`) for each: a
   study decision, needed before the first render.

## Not in scope

- `impute.ood()` as an eligibility method (trialled on COMMENCE and AVSD first).
- Moving the twin helpers into `hvtiRforests`.
- BoostMLR (`nb-boostmlr` is queued) as a second longitudinal engine.
- A version bump.
