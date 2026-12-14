# Plan: `migrate_job()` converters for the hazard chain, then the rest

2026-11-30. Status: **approved 2026-11-30; `hz` built on `feat/migrate-hz`.**

As built, against the decisions at the end: the branch is cut from `origin/main` and
rebases after `fix/hz-fixed-from-phases`; `ICENSOR` responses are left Unresolved until
Shape B fits with `objective = "sas"` in a PR of its own; `hz` ships alone in its PR.
`bd`'s place in the order is still open. Two changes from the plan below: the regions
also take the `EDIT:` comment above each value, so a translated value leaves no marker
behind, and two regions sit inside the HTML comments above `edit-start` and
`edit-response`, whose "choose ONE shape" instruction the SAS does answer. `theta0` keeps
one marker, since `PARMS` holds starting values and the converged estimates are in the
listing.

## The problem

`migrate_job()` has a converter for four templates, all `dc-*`
(`.migration_adapters()` in `R/migrate-job.R`). Every other template falls through to
`.migrate_no_converter()`: the job is scaffolded with every `EDIT:` marker open, and the
evidence report says no adapter exists. So a legacy PROC HAZARD job migrated to `hz` today
arrives with its phases, fixed set, starting values, time and event all still to be typed
in by hand from the `.sas` file. That is exactly the transcription a converter exists to
remove, and the place a fixed shape or a log-scale position is most easily got wrong.

## The series, and its order

Ordered by how much of the corpus each converter serves: the number of studies with a SAS
job under that prefix, from the 2026-09-02 census (`dev/specs/artifacts/2026-09-02-job-census-summary.json`,
`sas_breadth_jobs`). The hazard chain comes first, as asked, with `hz` leading because
`hm`, `hp` and `hs` read its fit.

### Phase 1, the hazard chain

| order | template | SAS studies | what the SAS says that the converter can fill |
|---|---|---|---|
| 1 | `hz` | 574 | PROC HAZARD: phases, fixed set, PARMS values, `TIME`, `EVENT`, `LCENSOR`, `ICENSOR`, `DATA=` |
| 2 | `ac` | 745 | `%kaplan`/PROC LIFETEST: time, event, strata, the reporting times |
| 3 | `hp` | 541 | PROC HAZPRED: the prediction grid, `INHAZ=` (names the `hz` job it reads) |
| 4 | `hm` | 373 | PROC HAZARD with phase covariates: per-phase variable lists, `SELECTION` |
| 5 | `hs` | 140 | the `hs-setup`/`-score`/`-concordance` split; its SAS shape is to be read first |

`ac` covers more studies than `hz`, and goes second rather than first only because the task
puts `hz` first and nothing in `ac` depends on it. `hm` is a PROC HAZARD job too, so it
reuses most of the `hz` converter (the phase walk below) plus the covariate lists. `hs` is
last: three templates, and I have not yet read what its SAS predecessors look like.

### Phase 2, the other templates with no converter

Same ordering rule. These are the templated prefixes; a prefix with no template cannot
have a converter, so `vars` (912), `dp` (515), `dt` (503), `nd`, `np`, `cd` and the rest are
out of this series until they are templated.

| order | template(s) | SAS studies |
|---|---|---|
| 6 | `bd` | 1,094 |
| 7 | `lm-*` (eight templates) | 469 |
| 8 | `lg` | 362 |
| 9 | `bl` | 352 |
| 10 | `bh` | 320 |
| 11 | `lp-mirror` | 310; **1** draws what it draws, see below |
| 12 | `rm-*` | 170 |
| 13 | `br` | 103 |
| 14 | `mm` | 56 |
| 15 | `bc` | 16 |

`bd` has the broadest corpus of all and sits first in phase 2 rather than ahead of the
hazard chain only because the task orders the chain first; say if you want it moved.
**Not in the series:** `ar`, `nb-*`, `rf*`, `rhf`, `sid`, `vp`, `vt`. Their corpus is R
(`r_studies` equals `sas_breadth_jobs` for `ar`, `nb`, `rfc`, `rfs`), so there is no SAS
job to convert, and an R-to-template converter is a different problem. `dc-general`,
`dc-stddiff` and `lm`'s `checkpred` are worth a separate look once the census is re-read
per qualifier, since the 2026-09-02 numbers are per prefix.

**`lp-mirror` has no converter, decided 2026-12-03.** Its 310 are SAS `lp` jobs of any kind. An lp shape
census (`dev/specs/artifacts/2026-12-02-lp-shape-census.py`, run on the server; counts in its `.json`) read
803 SAS `lp` programs in 215 studies. It flags as a mirror candidate any job that names a mirror or negates a
variable and draws bars, needles, a histogram or a `%PLOT`, and each candidate was read: of the two, **one**
draws a mirrored propensity histogram (one arm's `_FREQ_` negated, drawn as needles in `PROC GPLOT`), and the
other negates a time axis. 571 programs, in 152 studies, are the taxonomy's logistic plot, predictions from the
library's `%LOGISTC`, `%ORD_CI` or `%LGT_NOM` drawn with `%PLOT`. The mirrored histogram is an R shape (203 jobs in
114 studies), and an R-to-template converter is the different problem named above. One SAS job in one study
would not pay for a converter, which would have little to fill anyway: `lp-mirror` reads its scores, groups
and weights from the `lm-propensity_binary` bundle and leaves only `BINWIDTH` and `MATCH` to the study author.
The logistic plot is untemplated, so it has no converter either. A first run of the census matched only
`count = -x` and its kin, found none, and was corrected on review.

**`cm-match` and `cm-cox` have no converter, decided 2026-12-14.** The census's 35 SAS `cm` studies are
SAS jobs named `cm`, and the taxonomy's name for the prefix, Cox with propensity matching, is not what
they hold. A corpus survey (`/studies/general/_development/cm-survey/scan.sh`, run on lri) read 107 SAS
`cm` programs in 37 study folders. 99 run `PROC PHREG`, almost all of them a multivariable Cox model on
the study's covariates; 18 fit start/stop intervals, and some fit one model per imputation. **None calls a
matching macro** (`%MATCH`, `%GMATCH`, `%VMATCH`, the greedy `%GREEDMTCH`) or `PROC PSMATCH`, so no SAS
job feeds `cm-match`. Twelve programs in five studies stratify or weight a fit, and about four, in two
studies, are `cm-cox`'s shape: a treatment compared on a matched set (`STRATA matchto`) or under matching
weights. The rest stratify on propensity quintiles or clusters. A converter for four jobs that refused
the other hundred would not pay for itself, as with `lp-mirror` above, and filling `cm-cox` from a general
Cox model would put a covariate model into a template built for a matched comparison. **The general
multivariable Cox model, about a hundred SAS jobs, has no template**; that is a gap in the templates,
not in this series, and needs the two-studies rule before it gets one.

**`lm-checkpred` and `lm-balancing_count` have no converter, decided 2026-12-14.** The 469 `lm` studies above
are the prefix's. A per-qualifier survey (`/studies/general/_development/lm-qualifier-survey/scan.sh`, run on
lri) read 1,906 SAS `lm` programs in 499 study folders; 1,853 fit `PROC LOGISTIC`, the shape the `lm`
converter already reads. `%DECILES` appears in 1,295 programs in 420 studies, and is not `checkpred`: 1,275 of
those programs fit their own model in the same job, so the deciles table is the fit's in-sample calibration,
which `lm-binary` reports. `lm-checkpred` applies a **saved** model to a separate validation cohort, and the
corpus does that in one study (`INEST=` on a validation dataset); the other matches for "valid" are a split
sample (`if valid=0`) or a cross-validation inside the fit. The 14 programs, in five studies, that fit a
Poisson or negative-binomial `PROC GENMOD` all model a count **outcome** on the treatment group (blood products
by group, for one), which is an outcome regression; `lm-balancing_count` models a count **exposure** on the
covariates to balance on, and no SAS job does. With no SAS job of either shape worth a converter, phase 2's
SAS converters end with `bc`.

**`mi` gets a converter, decided 2026-12-14.** A survey (`/studies/general/_development/mi-survey/scan.sh`, run
on lri) matched 4,567 SAS programs, of which 934 do multiple imputation; the rest matched only `%vars(...,
missing=1)`, `vars.sas`'s single imputation. 226 programs run `PROC MI`, in about 140 study folders, and 223 of
those sit in one house macro, `%mult_imput(in_im=, out_im=, numimput=5)`, defined in a study's
`datasets/mult_imput.sas` and called from the analysis jobs, 711 of which pool their fits with `PROC
MIANALYZE`. 91 steps draw by `FCS`, chained equations as `mice` draws, and 80 by `MCMC` with `EM` starting
values. The converter reads the one `PROC MI` step: `DATA=`, `SEED=`, `NIMPUTE=`, `FCS NBITER=`, a single `BY`
column, and the `VAR` list, split by the registered dataset into `IMPUTE` and `PREDICTORS`. A value read from
`%mult_imput`'s own defaults keeps its marker, since a call can pass another; an `MCMC` step keeps `METHOD`'s,
since `mice` is a different model. Pooling stays with the analysis jobs.

The two-studies rule in `AGENTS.md` governs adding a **template**. A converter adds none,
so the rule is not engaged; every template in this series already passed it.

## `hz` in detail

### Parse with TemporalHazard, do not write a second parser

`TemporalHazard::hzr_translate_sas(path)` (1.3.1 installed) returns `$calls$fit`, the
`hazard()` call as an R **language object**, not text. On a synthetic three-phase job with
`lcensor` it returns:

```r
fit <- hazard(data = BUILT, time = IV_DEAD, status = .hzr_status, time_lower = IV_START,
  fit = TRUE, dist = "multiphase",
  phases = list(hzr_phase("cdf", t_half = 0.25, nu = 1.2, m = 0, fixed = "m"),
                hzr_phase("constant"),
                hzr_phase("g3", tau = 1, gamma = 1, alpha = 1, eta = 2.5,
                          fixed = c("tau", "gamma", "alpha"))),
  theta = c(log(0.05), log(0.25), 1.2, 0, log(0.002), log(1e-04), log(1), 1, 1, 2.5),
  weights = ifelse(DEAD > 0, DEAD, 1), control = list(conserve = TRUE))
```

That already carries every hard part: the fixed sets, the SAS values of the fixed shapes,
and `theta` with `log()` on exactly the `log_mu`, `log_t_half` and `log_tau` positions. The
converter walks this call; it never reads PARMS text itself. `$untranslated` goes straight
into the report's Unresolved section.

TemporalHazard stays in `Suggests`. With it absent, or older than the version whose
`$calls$fit` shape the tests pin, the converter returns the no-converter result and the
report says why, so `migrate_job()` never fails on a missing optional package.

### What it fills

New `# MIGRATE-BEGIN: <name>` / `# MIGRATE-END: <name>` pairs in `hz.qmd`, the mechanism
the `dc-*` converters use (`.replace_regions()`):

| region | filled from | left as `EDIT:` when |
|---|---|---|
| `hz-data` | `DATA=` through `.dc_tables_dataset()`, as `dc-trends` does | the dataset is not registered |
| `hz-phases` | `phases` from the walked call; each phase named by type: `cdf` to `early`, `constant` to `constant`, `g3` to `late` | two phases of one type, or a type the template does not name |
| `hz-theta0` | `theta` from the call, one value per line with its `theta_names` position as a comment | never, if phases translated |
| `hz-response` | `TIME`, `EVENT`; `START` from `time_lower` (`LCENSOR`) | `TIME` or `EVENT` absent |
| `edit-response` Shape B | for `ICENSOR flag=lower`, Shape B uncommented with the flag, lower and upper names, and Shape A removed | the translator refused the job |

Names are lower-cased, as the `dc-*` converters do; the translator upper-cases them.
`EXPECTED` stays `NA`. The template says the NA counts stop an unedited job until it is
reconciled, and the converter must not reconcile on the author's behalf. The opening prose
and the `## Model` prose keep their `EDIT:` markers: what the job is for is not in the SAS.

The fixed values go into `phases`, not only into `theta0`. Branch `fix/hz-fixed-from-phases`
makes the template fill `theta0`'s fixed positions from `phases`
(TemporalHazard#743), so `phases` is where a fixed value has to be right. The converter
writes both, and they agree.

### What it refuses, recorded in the report

Each of these leaves the affected region's `EDIT:` marker in place and adds a row to
Unresolved, rather than translating a guess:

- **More than one PROC HAZARD block** (`fit_2` in `$calls`). Which fit this job is, is the
  author's call.
- **A `refusal` chunk**, where the translator emits a `stop()` instead of a fit (an
  `LCENSOR` with `ICENSOR`, a `SELECTION` option it will not translate).
- **`SELECTION`** at all. An `hz` job has no covariates; a job that screens is an `hm` job,
  and the report says so.
- **`ALPHA` fixed at 1 with `GAMMA` and `ETA` both free**, the one case where PROC HAZARD
  fits one parameter fewer than `hazard()` (recorded in `$untranslated` by the translator).
- **An `EVENT` count other than 0/1.** The translator passes `weights = ifelse(E > 0, E, 1)`;
  the template's Shape A asserts `status %in% c(0, 1)`. The converter cannot tell from the
  SAS whether a count above 1 occurs, so it notes the weighting and leaves it to the author.
- **Phase-statement covariates**, same reason as `SELECTION`.

Options with no `hz` equivalent (`CONSERVE`, `QUASI`, `CONDITION=`, `OUTHAZ=`) go to
Ignored with the translator's own reason.

### Tests

`tests/testthat/test-migrate-hz.R`, on synthetic SAS written in the test, no study names or
data:

- cdf + constant + g3 with `lcensor`; cdf + g3 with `icensor flag=lower`; a single-phase job;
  an `ALPHA=1` job with `ETA` fixed (the product case), each asserting the exact `phases`,
  `theta0`, `TIME`, `EVENT`, `START` lines and that the job parses.
- Each refusal above leaves its `EDIT:` marker and reports one Unresolved row.
- An end-to-end check that `theta0` evaluates to the same numbers as the translator's `theta`
  and that `length(theta0) == length(hzr_theta_names(phases))` in the written job.
- The no-TemporalHazard path, by mocking `requireNamespace()`.
- **Mutation check:** drop the `log()` wrapping, swap `cdf`/`g3` naming, and drop the
  `fixed` set, one at a time, confirming each turns a test red. Recorded in the PR body.

Definition of done is `AGENTS.md`'s: `devtools::test()` passes, `devtools::check()` is
0/0/0, `devtools::document()` run, a `news/feat-migrate-hz.md` fragment, no version bump.
The `migrate_job()` help's `@details` gains `hz` in its converter list.

## A SAS-parity job, noted, not built

A parity job compares the `hz` fit against the SAS fit it replaces. What it would need:

- **Reference estimates from `hzr_read_outhaz()`**, the `OUTHAZ=` dataset, which holds the
  estimates and covariance at full precision where the `.lst` prints about seven figures.
  The converter can record the `OUTHAZ=` member name in the report so the parity job finds it.
- **The log-likelihood from the `.lst`**, since `OUTHAZ=` does not carry it.
  `migrate_job()` already reads the listing (`.listing_facts()`); extracting the objective
  is new parsing.
- **The `g3` product rule:** with `ALPHA` fixed at 1, compare `gamma * eta`, not each, and
  expect `TAU` at 1. The `fix/hz-fixed-from-phases` branch already reports `ETA` as that
  product.
- **`ICENSOR` jobs fit with `objective = "sas"`**, as the translator emits, where the
  reported value is PROC HAZARD's objective rather than a log-likelihood.

## Decisions for you

1. **Sequencing with `fix/hz-fixed-from-phases`.** Both branches edit `hz.qmd`, in different
   chunks (that branch: the end of `edit-start` and the estimates table; this one: markers
   in `edit-study-choices` and `edit-response`). I would build on `origin/main` and rebase
   once that branch merges, so the tests here run against the fixed-value fill.
2. **`ICENSOR` and the template's Shape B.** The translator fits `ICENSOR` with
   `objective = "sas"` and resolves degenerate intervals as PROC HAZARD does; the template's
   Shape B does neither. A converter that fills Shape B faithfully therefore writes a job
   that will not reproduce the SAS fit. Either Shape B gains `objective = "sas"` (a template
   change, its own PR first), or the converter leaves `ICENSOR` jobs as Unresolved for now.
   I lean to the first.
3. **`bd` ahead of the hazard chain?** It has the broadest SAS corpus of any template.
4. One converter per pull request, starting with `hz`. Confirm.
