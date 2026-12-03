# Design: the `mi` template, multiple imputation as a dataset job

2026-12-02. Decided with the maintainer the same day, after Andrew's review of the propensity
templates. Implementation follows on its own branch and pull request, after this spec is
approved.

## Why

A parsimonious model, a propensity model and above all a multivariable hazard model need a
multiply imputed dataset, and no template makes one. `bd` leaves imputation out on purpose
(it belongs to "a vars job or later"), yet `lm-*` and `rm-linear` already take stacked
imputations through `IMPUTATION <- "<column>"` and pool them with Rubin's rules
(`read_job_data(imputation_col =)` in `R/job-data.R`). The consumers exist; the producer does
not.

`mi` is an upstream dataset job. The propensity workflow stays a chain of four jobs
(`lm-propensity_binary` → `cm-match` → `dc-stddiff` + `lp-mirror`, decided 2026-12-02), and
`mi` feeds the first of them, as it feeds `lm-*`, `rm-linear` and, once it pools, `hm`.

The roadmap ledger lists `mi` as `queued` in `datasets`, blocked on `hvtiRimputation`. That
block is cleared: `impute_multiple()` has shipped since hvtiRimputation 0.1.1, and 0.1.5 makes
its `predictors` argument required.

## The two-exemplar gate

AGENTS.md admits a template only once two studies have exercised the shape, and allows the
second to be SAS. Both exemplars were read, not run, from the Mac on 2026-12-02.

| | avsd morphology (R and SAS) | post-infarction VSD (SAS) |
|---|---|---|
| engine | `mice`, `pmm` | `PROC MI`, EM then MCMC (multivariate normal) |
| M | 1 for clustering, 5 for the hazard models | 5 |
| iterations | `maxit = 50` | EM 2000, MCMC from EM |
| seed | 1024 | 62196 |
| outcome in the imputation model | **no**: `dead`, `iv_dead`, `reop`, `iv_reop` dropped | **no**: not in `VAR` |
| after imputing | `mids` object cached in `estimates/` by hand | every 0/1 and ordinal clamped back into range |
| output | stacked `imput.xlsx`, `imput` = 1..5 | stacked `built_mulimp_*`, `_Imputation_` |
| consumer | SAS `hm`, one fit per imputation, `PROC MIANALYZE` | SAS models per population |
| jobs per study | per analysis | one per population (`deadsrg`, `nonsurg`, `st_dead`) |

avsd's SAS `hm` header names the VSD study as the job it was copied from, so the two are one
lineage seen at two ages. They agree on the shape this template keeps: **one imputation job
per analysis, writing M completed datasets stacked long with an index column, read by a model
job that fits each and pools.** They also agree on two things this template deliberately does
not copy, both covered below: neither puts the outcome in the imputation model, and each
patches around its engine.

## Decisions

### 1. The outcome is required in the imputation model

`PREDICTORS` must name the outcome. `character(0)` is accepted only with
`PREDICTION_MODEL <- TRUE`, a study choice the job checks, saying the job feeds a prediction
model. (A comment, the first draft of this decision, cannot be checked by code.)

Leaving the outcome out of the imputation model draws every filled value as though it had no
relationship to the outcome, so the estimated association is a blend of the real one (from
observed rows) and zero (from imputed rows), biased toward the null in proportion to what was
filled. Moons et al. (2006) showed this by simulation for missing predictors and recommended
using the outcome; Sterne et al. (2009) list omitting it among the main pitfalls of multiple
imputation in clinical research; White, Royston and Wood (2011) state it as standard guidance.
Both exemplars omitted it, which is why this is a decision and not a default carried over.
hvtiRimputation 0.1.5 already refuses a call without `predictors`; the template makes the
choice visible at the job, where a reviewer reads it.

### 2. One `mi` job per analysis

`SUBJECT` names the analysis (`mi.dead.imputed`, `mi.reop.imputed`), any subset is cut
**before** imputing, and each job registers its own dataset.

Decision 1 makes the imputed values outcome-specific, so one imputation per study would have
to carry every outcome as a predictor for every other outcome's analysis. Meng (1994) shows
that inference from multiple imputation is valid when the imputation model is congenial with
the analysis model, which means it contains at least the analysis's variables and structure;
White, Royston and Wood (2011) recommend imputing separately within groups when an analysis
is restricted to, or interacts with, a subgroup. One job per analysis is the plain way to
honor both, and it is the shape the VSD exemplar already has.

### 3. Methods are `mice`'s per-column defaults, with named overrides

`impute_multiple()` dispatches per column through `mice::make.method()`: `pmm` for numeric,
`logreg` for a two-level factor, `polyreg` for an unordered factor, `polr` for an ordered one
(van Buuren and Groothuis-Oudshoorn 2011). `METHOD` takes named overrides only; there is no
single method string. Column types are whatever `bd` and `hvtiRutilities::r_data_types()`
decided; `mi` does not guess them again.

This retires both exemplars' workarounds. The VSD job draws 0/1 and ordinal columns from a
multivariate normal model and then clamps them back into range; Horton, Lipsitz and Kleinman
(2003) showed that rounding normal-model draws for binary variables biases the estimates, and
fully conditional specification with a model per column type avoids it (White, Royston and
Wood 2011). Predictive mean matching fills each gap with a value observed in a similar
patient, so it cannot produce a negative creatinine or a 0.37 for a yes/no column, and it is
robust to the skew that the VSD job handled with `log()` transforms (Morris, White and
Royston 2014). No transform and no clamp step is needed.

### 4. M follows the fraction of incomplete cases, never below 5

`M <- NULL` by default, and the job sets
`M = max(5, ceiling(100 * <proportion of rows in the subset with any VARS value missing>))`.
A number typed in is honored, and the run record says it was set by hand. The report states
the proportion and the M it gave.

Rubin's (1987) efficiency argument, which made 5 the habit, concerns the point estimate.
Standard errors, confidence intervals and p-values need more imputations to be reproducible
(Bodner 2008), and White, Royston and Wood (2011) give the rule of thumb that M should be at
least the percentage of incomplete cases. von Hippel (2018) refines this with a two-stage
quadratic rule; it is not adopted here because it needs a pilot imputation, and the simpler
rule is the one the guidance states. **There is no cap.** A study imputing 80 columns may get
M in the dozens, and every downstream fit runs M times, so the report says how many model
fits each downstream job will run, for `guard_long_fit()` to weigh.

### 5. `maxit = 20`, with convergence shown

`MAXIT <- 20 # EDIT:`. The report plots the mean and standard deviation of each imputed
column by iteration, one line per imputation, which is the convergence diagnostic for chained
equations (van Buuren and Groothuis-Oudshoorn 2011): the streams should mix and show no trend.
If they have not settled, the reader raises `MAXIT`.

avsd's 50 was never shown to be needed, since nothing in its jobs plots convergence. Chained
equations with `pmm` usually converge in few iterations (van Buuren and Groothuis-Oudshoorn
2011; the "5 to 20" range is from memory, and its page is to be confirmed before the
implementation merges); slow convergence comes from heavily missing, strongly related columns,
and the plots are what reveal it. Showing the plots is what lets the template choose fewer
iterations and still defend them.

The chain the plots draw is mice's `chainMean` and `chainVar`, which `impute_multiple()` did not
keep as of 0.1.5: its result holds the completed data and the provenance, not the `mids`
object. Decided 2026-12-02: **hvtiRimputation keeps it.** A patch release, 0.1.6, stores the
two arrays and exposes them through an accessor, `imputation_chain()`, and `mi` needs
`hvtiRimputation (>= 0.1.6)`. Calling `mice` directly from the template was rejected, because
it would bypass the seed handling, the dropped-column reporting and the provenance the wrapper
exists for.

### 6. A survival outcome enters as its status and the Nelson-Aalen cumulative hazard

When `TIME` and `STATUS` are set, the job computes `mice::nelsonaalen(d, TIME, STATUS)` into
a private column and passes `STATUS` and that column as predictors. The column is not saved
in the output. For a binary or continuous outcome, `PREDICTORS` names the outcome column.

White and Royston (2009) derived the imputation model for a covariate in a Cox analysis and
showed it should include the event indicator and the cumulative baseline hazard, which the
Nelson-Aalen estimate approximates without fitting a model first. Raw follow-up time enters a
linear or logistic imputation model with the wrong shape. `mice` ships `nelsonaalen()` for
this purpose.

### 7. The seed is a literal, as in the other templates

`SEED <- 20261202 # EDIT: any whole number; change it per study.` It passes to
`impute_multiple(seed =)`, which pins the RNG kind and restores the caller's stream, and it
is recorded in the run record. This follows `cm-match`, `dc-stddiff`, the `rf*` and `vp-*`
templates, which ship literal seeds. A seed drawn per job by `add_job()` was considered so
that two studies never share a stream by copying, and is **not in this change**: `add_job()`
substitutes only `SUBJECT` and `TYPE`, and giving it a third substitution affects every
template.

## Study choices

```r
DATASET    <- "study"      # EDIT: the bd dataset to impute
SUBSET     <- NULL         # EDIT: e.g. quote(surgery == 1); cut before imputing (decision 2)
VARS       <- c()          # EDIT: the covariates the analysis will use (decision 2)
TIME       <- NULL         # EDIT: survival outcome: follow-up time column (decision 6)
STATUS     <- NULL         # EDIT: survival outcome: event indicator column
PREDICTORS <- c()          # EDIT: a non-survival outcome (decision 1)
PREDICTION_MODEL <- FALSE  # TRUE only when no outcome informs the draws, for a prediction model
METHOD     <- NULL         # named overrides only, e.g. c(lvef = "norm") (decision 3)
M          <- NULL         # NULL: percentage of incomplete cases, floor 5 (decision 4)
MAXIT      <- 20           # EDIT: raise it if the convergence plots have not settled (decision 5)
SEED       <- 20261202     # EDIT: change per study (decision 7)
```

The job stops if `VARS` is empty, if neither `TIME`/`STATUS` nor `PREDICTORS` names an
outcome and `PREDICTION_MODEL` is not `TRUE`, or if a predictor has a missing value
(hvtiRimputation refuses that too, but the job names the column in the study's terms).

## What the report shows

1. **Missingness**: per column, count and percentage missing in the subset; the proportion of
   incomplete rows; the M it gave (decision 4) and the number of fits each downstream job will
   run.
2. **The imputation model**: the method per column, overrides marked; the predictors, with
   `STATUS` and the Nelson-Aalen column named when used.
3. **What `mice` dropped**: any `vars` column or predictor `mice` removed as constant or
   collinear, and every logged event, from `imputation_provenance()$logged_events`.
4. **Convergence**: mean and SD by iteration, per imputed column (decision 5).
5. **Imputed against observed**: densities for continuous columns and proportions for
   categorical ones, observed beside each imputation (Abayomi, Gelman and Levy 2008). A
   difference is not by itself an error, since data missing at random can differ from the
   observed; a reader looks for implausible values and shapes.
6. **About this run**: seed, M and how it was set, maxit, package versions, and the dataset
   version imputed.

## Output contract

- One file, `imputed_data(x, imputation = "long")`: M completed datasets stacked long, one row
  per patient per imputation, with `mice`'s `.imp` column numbered 1 to M. `mice`'s `.id` row
  number is dropped; the patient ID column is already present. The incomplete data are not
  repeated as imputation 0; they are `bd`'s dataset.
- Only the subset's rows and the columns downstream jobs need: the ID, `VARS`, the outcome
  columns and `.imp`. The Nelson-Aalen column is not written.
- Downstream, a job sets `DATASET <- "<SUBJECT>_imputed"` and `IMPUTATION <- ".imp"`.
  `read_job_data()` already checks one row per patient within each imputation; nothing in
  `R/job-data.R` changes.

## Registration

`hvtiRutilities::register_data(file, dataset = "<SUBJECT>_imputed", role = "named",
kind = "combined", parents = "study", key_cols = c(<id>, ".imp"))`, and `update_manifest()`
for a later version, as `bd` does.

- `kind = "combined"` is a slight mislabel (documented as "built by joining others"); there
  is no `imputed` kind. It is chosen because it records the parent's version, so **a rebuild
  of `bd` marks the imputed dataset out of date** until `mi` runs again. An imputation drawn
  from last month's build and fed to this month's model is otherwise a silent mismatch.
  Two things are unverified and the plan must test them: `register_data()`'s help says a
  combined dataset records its parents' versions "only once its source has been rebuilt, and
  reads as out of date until then", so a fresh `mi` registration may read as stale at once
  and need `update_manifest()` after it; and whether a downstream final render refuses an
  out-of-date dataset or only reports it.
- `key_cols` including `.imp` makes registration itself check the stacked shape: a patient
  repeated within one imputation fails at `register_data()`.
- Registering stays a separate step, `REGISTER = TRUE`, as in `bd`, and a partial render
  registers nothing.

## Downstream: `hm` does not pool yet

`hm.qmd` takes no `IMPUTATION` today; it documents SAS's `%vars(missing=1, impute=1)` mean
imputation with `ms_*` indicators. That method is biased in general (Knol et al. 2010;
Groenwold et al. 2012), so a hazard model on `mi`'s output needs `hm` to fit each imputation
and pool by Rubin's rules (Rubin 1987; Barnard and Rubin 1999 for the small-sample degrees of
freedom), as the avsd SAS jobs did with `PROC MIANALYZE`. **That is a separate change to
`hm`, not part of `mi`**, and `hm`'s ledger row should gain `mi` upstream when it lands.
`lm-*` and `rm-linear` pool already.

## Downstream: which templates can read `mi`'s output

Surveyed from `inst/templates/` and `R/job-data.R` on `origin/main`, 2026-12-02. The reviewer
who prompted this asked about hazard models (`hz`, `hm`) and the bootstrap screen; both fall in
the last two groups.

1. **Pool by Rubin's rules through `IMPUTATION`:** `lm-binary`, `lm-nominal`, `lm-ordinal`,
   `lm-propensity_binary`, `lm-propensity_nominal`, `lm-propensity_ordinal`,
   `lm-balancing_count`, `rm-linear` and `rm-balancing_continuous`.
2. **Have the setting but do not pool:** `vt-fit` keeps one imputation
   (`IMPUTATION_USE <- 1`); `mm` says its `IMPUTATION` "must stay NULL".
3. **Fill missing values themselves, not from `mi`:** `sid-fit` (`IMPUTE <- "mice"`),
   `vp-fit` (`NA_ACTION` `na.impute`), `rfs-fit`, `rfc-fit` and `rfr-fit` (`NA_ACTION`).
4. **No imputation support, and stacked data is refused:** every template that calls
   `read_job_data()` with `one_row_per_patient = TRUE`, such as `ac`, `lg`, `dc-gfup`,
   `dc-stddiff`, `lm-checkpred`, `cm-cox`, `hs-concordance` and `lp-mirror`, and `hz` without
   `START`. Without `IMPUTATION`, that check counts rows against patients and refuses the
   stack **even when the author adds `.imp` to `KEY`**. `hm` reads its data through `hz`'s
   selection, so it inherits the refusal. `cm-match` refuses repeated patients itself.
5. **No imputation support, and nothing refuses stacked data:** `bd`, `dc-eda`, `dc-general`,
   `dc-tables`, `dc-trends`, the bootstrap reports `bl`, `bh`, `br` and `bc`, `mm`,
   `nb-boostmtree`, `nb-boostmtree_fit`, `rhf-fit` and `sid-clusters` (none sets
   `one_row_per_patient`), and `hz` with `START`, whose start-stop rows repeat a patient by
   design. A job here whose author writes `KEY <- c(ID, ".imp")` passes the key check and
   treats the M copies of each patient as M patients: n is inflated M-fold and every standard
   error shrinks. Nothing warns. **This change adds a guard** (below).

Whether the bootstrap runners (`inst/runners/*-runner.R`, `boot_select()`) can screen imputed
data was not checked; with the guard they are refused it, which is the safe default.

### The guard: stacked imputations need `IMPUTATION`

`read_job_data()` refuses data carrying an `.imp` column with more than one distinct value,
after `WHERE`, when the job names no `imputation_col`. The message says to set `IMPUTATION`
in a template that pools, or to keep one imputation with `WHERE` (`.imp == 1`), which is what
`vt-fit` does. The test is on the column name `.imp`, the name `mi`'s output contract fixes,
so a stack written another way is not caught; that is stated in the help rather than guessed
at. It lives in `read_job_data()` rather than in each template, so the fourteen templates in
group 5, and any added later, are covered without edits.

### Propensity matching is out of scope for the first cut

Decided by the maintainer, 2026-12-02.

`lm-propensity_binary` pools its coefficients over `IMPUTATION`, but `cm-match` refuses a patient
on more than one row (`cm-match.qmd`, chunk `join`), because matching stacked rows could pair a
patient with themselves. So a score fitted on `mi`'s output cannot be matched today. Three
routes were weighed:

- **Across:** average each patient's score over the imputations and match once. No change to
  `cm-match`. Mitra and Reiter (2016) found it the less biased of the two in their simulations;
  Leyrat et al. (2019) and Granger, Sergeant and Lunt (2019) found it can be biased, and favor
  the within approach.
- **Within:** match within each imputation and pool the outcome estimates by Rubin's rules.
  The approach Leyrat et al. and Granger et al. recommend; it needs changes to `cm-match` and
  `cm-cox`.
- **Out of scope for the first cut.** Chosen.

The literature does not settle between the two, so `mi` does not pick one by building it.
**The within approach is the planned follow-up**, in its own pull request against `cm-match`
and `cm-cox`; nothing in `cm-match` changes in this one. Until then the `mi` template says its
output feeds the `lm-*` jobs but cannot be matched, and that matching means fitting the score on
a single imputation (`WHERE .imp == 1`). The pipeline article (#706,
`vignettes/articles/pipeline-propensity.qmd`) already tells readers to fit a score on one row
per patient if it will be matched, so it stands as written; it gains a pointer to the follow-up
when that lands.

The three references are checked against Crossref (DOIs below). The summaries of their findings
are from the abstracts as remembered, not reread for this spec; the follow-up's design reads
them in full before choosing its pooling.

## Ledger and records

- `inst/extdata/templates.json`, row `mi`: `status` to `in-flight` when the template merges;
  `spec` to this file; `r_exemplars` 1 (avsd); `blocked_on` to `null`; `uses` to
  `hvtiRimputation::impute_multiple`, `hvtiRimputation::imputed_data`,
  `hvtiRimputation::imputation_provenance`, `hvtiRutilities::register_data`; `downstream` to
  the `lm` and `rm` rows. The `note` keeps its counts and drops "no template calls it yet".
- `DESCRIPTION`: `hvtiRimputation (>= 0.1.6)` and `mice (>= 3.19.0)` in `Suggests`, as the
  study's dependencies, not this package's. 0.1.6 is the release that keeps the chain
  (decision 5), and 0.1.5 the one that made `predictors` required; 3.19.0 matches the floor `sid-fit` already checks. A floor move in a feature PR
  needs the maintainer's yes.
- `.lintr`: a file key for `inst/templates/00_datasets/mi.qmd`.
- `inst/templates/README.md`: the new template.
- `news/<branch>.md`.

## Tests

- Scaffold: `add_job("mi", "dead", "imputed")` writes a job; `SUBJECT`/`TYPE` lines are unique.
- Run the chunks on a small synthetic cohort with planted missingness (no study data):
  - M rule: 23% incomplete gives M = 23; 2% gives M = 5; a typed M is kept and recorded.
  - The output has one row per patient per imputation, `.imp` in 1..M, no `.id`, no
    Nelson-Aalen column, and no missing value in `VARS`.
  - With `TIME`/`STATUS`, the predictors passed are `STATUS` and the cumulative hazard
    (mutation: pass raw time and the test goes red).
  - An empty `PREDICTORS` without `TIME`/`STATUS` stops; with the prediction-model comment it
    runs.
  - Same seed, same output; a different seed, different output.
  - The written file read by `read_job_data(imputation_col = ".imp")` passes its checks.
- Registration against a temporary study: registered as `<SUBJECT>_imputed`, kind
  `combined`, parent `study`; rebuilding the parent marks it out of date.
- One end-to-end render, `skip_on_cran()`.

## Not in this change

- Pooling in `hm` (above).
- An `imputed` dataset kind in hvtiRutilities.
- A seed drawn per job by `add_job()`.
- von Hippel's two-stage M.
- Imputing outcomes, or multilevel imputation for repeated measures.

## References

- Abayomi K, Gelman A, Levy M. Diagnostics for multivariate imputations. *J R Stat Soc C*
  2008;57(3):273-291. doi:10.1111/j.1467-9876.2007.00613.x
- Barnard J, Rubin DB. Small-sample degrees of freedom with multiple imputation. *Biometrika*
  1999;86(4):948-955. doi:10.1093/biomet/86.4.948
- Bodner TE. What improves with increased missing data imputations? *Struct Equ Modeling*
  2008;15(4):651-675. doi:10.1080/10705510802339072
- Granger E, Sergeant JC, Lunt M. Avoiding pitfalls when combining multiple imputation and
  propensity scores. *Stat Med* 2019;38(26):5120-5132. doi:10.1002/sim.8355
- Groenwold RHH, White IR, Donders ART, Carpenter JR, Altman DG, Moons KGM. Missing covariate
  data in clinical research: when and when not to use the missing-indicator method for
  analysis. *CMAJ* 2012;184(11):1265-1269. doi:10.1503/cmaj.110977
- Horton NJ, Lipsitz SR, Kleinman KP. A potential for bias when rounding in multiple
  imputation. *Am Stat* 2003;57(4):229-232. doi:10.1198/0003130032314
- Knol MJ, Janssen KJM, Donders ART, et al. Unpredictable bias when using the missing
  indicator method or complete case analysis for missing confounder values: an empirical
  example. *J Clin Epidemiol* 2010;63(7):728-736. doi:10.1016/j.jclinepi.2009.08.028
- Leyrat C, Seaman SR, White IR, et al. Propensity score analysis with partially observed
  covariates: how should multiple imputation be used? *Stat Methods Med Res*
  2019;28(1):3-19. doi:10.1177/0962280217713032
- Meng XL. Multiple-imputation inferences with uncongenial sources of input. *Stat Sci*
  1994;9(4):538-558. doi:10.1214/ss/1177010269
- Mitra R, Reiter JP. A comparison of two methods of estimating propensity scores after
  multiple imputation. *Stat Methods Med Res* 2016;25(1):188-204.
  doi:10.1177/0962280212445945
- Moons KGM, Donders RART, Stijnen T, Harrell FE Jr. Using the outcome for imputation of
  missing predictor values was preferred. *J Clin Epidemiol* 2006;59(10):1092-1101.
  doi:10.1016/j.jclinepi.2006.01.009
- Morris TP, White IR, Royston P. Tuning multiple imputation by predictive mean matching and
  local residual draws. *BMC Med Res Methodol* 2014;14:75. doi:10.1186/1471-2288-14-75
- Rubin DB. *Multiple Imputation for Nonresponse in Surveys*. New York: Wiley; 1987.
- Sterne JAC, White IR, Carlin JB, et al. Multiple imputation for missing data in
  epidemiological and clinical research: potential and pitfalls. *BMJ* 2009;338:b2393.
  doi:10.1136/bmj.b2393
- van Buuren S, Groothuis-Oudshoorn K. mice: Multivariate Imputation by Chained Equations in
  R. *J Stat Softw* 2011;45(3):1-67. doi:10.18637/jss.v045.i03
- von Hippel PT. How many imputations do you need? A two-stage calculation using a quadratic
  rule. *Sociol Methods Res* 2020;49(3):699-718. doi:10.1177/0049124117747303
- White IR, Royston P. Imputing missing covariate values for the Cox model. *Stat Med*
  2009;28(15):1982-1998. doi:10.1002/sim.3618
- White IR, Royston P, Wood AM. Multiple imputation using chained equations: issues and
  guidance for practice. *Stat Med* 2011;30(4):377-399. doi:10.1002/sim.4067

Every DOI above was resolved against Crossref on 2026-12-02.
