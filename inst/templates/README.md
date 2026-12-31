# Supported R job templates

Files in this directory are **supported and runnable**: they render, they are
tested, and they are the intended starting point for a new analysis job. Copy
one with `add_job()` rather than by hand, which names the file consistently and
refuses to overwrite an existing job.

## What is here

| template | job type | a job scaffolds into |
|---|---|---|
| `00_datasets/bd.qmd` | study dataset build: master snapshot to a registered dated version, with checks before registering (counts in the report, rows in the console) (in flight) | `00_datasets/` or `datasets/` |
| `00_datasets/mi.qmd` | imputation after the study's vars pieces: mean fill (`imputed_mean`) or `M` chained-equations or random-forest draws (`imputed_mi`, stacked in `.imp`), outcome-informed and never imputing the outcome, registered after a draft is read (in flight) | `00_datasets/` or `datasets/` |
| `20_distributions/ac.qmd` | Kaplan-Meier life tables, numbers at risk, strata tests and survival figures; the cohort is `ac_data`, and the Exploration section after the figures is for curves that are not part of the standard analysis, which ship switched off, and render and save nothing once turned on; `CASE_WEIGHT` weights every patient, as a matching weight does, and leaves the strata untested | `20_distributions/` or `distributions/` |
| `20_distributions/ac-short.qmd` | The same life table with the code in view: `survfit()` overall and by one group, the cumulative-hazard views, the log-rank test and one figure; it saves the `ac.rds` `hp` reads unless the set has a full `ac` job (in flight) | `20_distributions/` or `distributions/` |
| `20_distributions/hz.qmd` | multiphase parametric hazard fit | `20_distributions/` or `distributions/` |
| `40_graphs/hp.qmd` | nomogram and hazard figures | `40_graphs/` or `graphs/` |
| `40_graphs/hs-setup.qmd` | patient-level predictions and expected survival | `40_graphs/` or `graphs/` |
| `40_graphs/hs-concordance.qmd` | every patient through every treatment group's model, observed against expected deaths with a test, and an optional best-treatment table | `40_graphs/` or `graphs/` |
| `40_graphs/hs-score.qmd` | each start/stop segment scored at its own start with a time-varying model | `40_graphs/` or `graphs/` |
| `40_graphs/lp-mirror.qmd` | mirrored histogram of a saved propensity score: all patients, under the matching weights, and matched | `40_graphs/` or `graphs/` |
| `30_analyses/cm-cox.qmd` | the Cox model on `match_set`: crude, matched (robust on the pair) and weighted hazard ratios, Kaplan-Meier curves and the proportional hazards check (in flight) | `30_analyses/` or `analyses/` |
| `30_analyses/cm-match.qmd` | the propensity match, 1:1 or 1:k (`RATIO`), and its weights, registered as the dataset `match_set` (in flight) | `30_analyses/` or `analyses/` |
| `10_descriptive/dc-tables.qmd` | every `dc` template reads its cohort into `dc_data`. CORR Word tables and optional correlations: the statistician's formatted table, not the data check (that is `dc-eda`); its Exploration section tabulates a subset or a new grouping, ships switched off, and renders and saves nothing once turned on | `10_descriptive/` or `descriptive/` |
| `10_descriptive/dc-gfup.qmd` | follow-up interval checks, potential follow-up and the goodness-of-follow-up figure, optionally summarized and drawn by a `GROUP` column, and, when `ECHO_TIME` names an echo interval, an echo follow-up section | `10_descriptive/` or `descriptive/` |
| `10_descriptive/dc-general.qmd` | general descriptive checks (base procedures); its Exploration section holds crosstabs and summaries by group for a subset, switched off and saved nowhere | `10_descriptive/` or `descriptive/` |
| `10_descriptive/dc-stddiff.qmd` | balance table: standardized differences between two groups, unadjusted, matched and weighted | `10_descriptive/` or `descriptive/` |
| `10_descriptive/dc-eda.qmd` | the whole EDA report: overview, follow-up, then the continuous, percent and count sections, each with its table; the data check the SAS ODS tables were. Its Exploration section draws a subset's pages, switched off and saved nowhere | `10_descriptive/` or `descriptive/` |
| `10_descriptive/dc-trends.qmd` | trends over operation year (EDA) | `10_descriptive/` or `descriptive/` |
| `10_descriptive/lg.qmd` | logit calibration: an event's group rates against six scales of a covariate, and the scale chosen for an `lm` job | `10_descriptive/` or `descriptive/` |
| `30_analyses/hm.qmd` | multivariable hazard model | `30_analyses/` or `analyses/` |
| `30_analyses/bl.qmd` | bootstrap variable selection, logistic | `30_analyses/` or `analyses/` |
| `30_analyses/br.qmd` | bootstrap variable selection, linear | `30_analyses/` or `analyses/` |
| `30_analyses/bc.qmd` | bootstrap variable selection, Cox | `30_analyses/` or `analyses/` |
| `30_analyses/bh.qmd` | bootstrap variable selection | `30_analyses/` or `analyses/` |
| `30_analyses/mm.qmd` | linear mixed model of a repeated continuous response, with its population-average course over time | `30_analyses/` or `analyses/` |
| `30_analyses/nm.qmd` | cumulative-logit model of a repeated ordinal grade `0..K`, with a patient random intercept and the early-phase shape of `%decompos` over time, as `PROC NLMIXED` with `general(ll)` fits it, and the population-average probability of each grade or worse over time (in flight) | `30_analyses/` or `analyses/` |
| `30_analyses/rfs-fit.qmd` | random survival forest, grown and checked | `30_analyses/` or `analyses/` |
| `30_analyses/rfs-explain.qmd` | importance and dependence for an `rfs` forest | `30_analyses/` or `analyses/` |
| `30_analyses/rfc-fit.qmd` | classification forest, grown and checked | `30_analyses/` or `analyses/` |
| `30_analyses/rfc-explain.qmd` | importance and dependence for an `rfc` forest | `30_analyses/` or `analyses/` |
| `30_analyses/rfr-fit.qmd` | regression forest, grown and checked | `30_analyses/` or `analyses/` |
| `30_analyses/rfr-explain.qmd` | importance and dependence for an `rfr` forest | `30_analyses/` or `analyses/` |
| `30_analyses/vp-fit.qmd` | VarPro screen: coverage, a noise bar by kind and stability across subsamples (in flight) | `30_analyses/` or `analyses/` |
| `30_analyses/vp-explain.qmd` | VarPro partial dependence for the variables a `vp-fit` screen selected (in flight) | `30_analyses/` or `analyses/` |
| `30_analyses/vp-dependence.qmd` | Unsupervised VarPro: a dependence graph whose edges beat permuted noise, checked across subsamples (in flight) | `30_analyses/` or `analyses/` |
| `30_analyses/vp-individual.qmd` | Each patient's VarPro gradient for each predictor, from a `vp-fit` screen (in flight) | `30_analyses/` or `analyses/` |
| `30_analyses/sid-fit.qmd` | SID clustering forest on the clustering variables, after mice or forest imputation pooled over M, or on data completed upstream (`IMPUTE = "none"`), with further `sidClustering()` arguments in `SID_ARGS` (in flight) | `30_analyses/` or `analyses/` |
| `30_analyses/sid-clusters.qmd` | PAM over K on a `sid-fit` distance, or a complete-linkage tree of it cut at each K: K metrics, letters stable across K or matched to an earlier `REFERENCE` assignment, Sankey, registered assignments (in flight) | `30_analyses/` or `analyses/` |
| `30_analyses/sid-stability.qmd` | SID refits over many seeds on `sid-fit`'s imputed data: agreement with the `sid-clusters` groups, how often each is found, where a lost group goes, co-association and PAC, an optional tracked share, refits without named variables, patient subsamples, other groupings of the clusters, size-free refits and refits on new imputations (in flight) | `30_analyses/` or `analyses/` |
| `30_analyses/vt-eligibility.qmd` | virtual twins: which patients each arm can speak for, by Gower distance, SID distance, an isolation forest, impute.ood and outpro combined by a stated rule, before any outcome is read; propensity common support and the matching caliper beside them for comparison; figures of the judgment, an eligibility set for vt-survival_fit and, on request, the verdicts mapped back to study IDs (in flight) | `30_analyses/` or `analyses/` |
| `30_analyses/vt-survival_fit.qmd` | virtual twins: one survival forest per arm, out-of-bag own-arm and swapped-arm curves, a per-patient RMST difference and each arm's deaths against the other arm's forest with a test, for the patients a vt-eligibility set judged eligible (in flight) | `30_analyses/` or `analyses/` |
| `30_analyses/vt-survival_explain.qmd` | the virtual-twins contrast by arm, eligibility rule and stratum, standardized betas and who might benefit (in flight) | `30_analyses/` or `analyses/` |
| `30_analyses/rhf-fit.qmd` | random hazard forest on counting-process rows with time-varying predictors: the rows checked, tree size tuned, forest grown (in flight) | `30_analyses/` or `analyses/` |
| `30_analyses/rhf-explain.qmd` | the forest's time grid and its hazard on each step, AUC over follow-up, hazard curves and VarPro importance over time for an `rhf` forest (in flight) | `30_analyses/` or `analyses/` |
| `30_analyses/nb-boostmtree_fit.qmd` | boosted multivariate trees for a response measured at each visit: the fit, with shadow covariates and optional refits, its error path and plateau, saved for the explain job | `30_analyses/` or `analyses/` |
| `30_analyses/nb-boostmtree_explain.qmd` | importance pooled over repeated runs against shadow covariates, partial effects and trajectories for an `nb-boostmtree_fit` fit; never fits | `30_analyses/` or `analyses/` |
| `50_documents/ar.qmd` | analysis report: one research question answered from finished jobs, as numbered items with Methods, Results and Interpretation for researchers to choose from (in flight) | `50_documents/` or `documents/` |

`dc-eda` and `dc-trends` were `dp-eda` and `dp-trends` until 2026-10-10, and
`dc-trends` then moved from `40_graphs/` to `10_descriptive/`, so a new
`dc-trends` job is written to the study's descriptive folder rather than its
graphs folder. Its figures are still saved under
`graphs/<subject>-<type>/`. The old names, `dp.eda` and `dp.trends`, worked
with a warning for the releases after the rename and are now an error in
`add_job()`, `open_job()`, `template_path()` and `migrate_job()` that names the
new one. A legacy SAS source named `dp.trends.sas` still migrates into
`dc-trends`, since that name is the corpus's. The renames are listed under `renamed` in
`inst/extdata/templates.json`. A job already scaffolded under an old name keeps
that name and keeps rendering; `add_job()` refuses to write a second copy of it
under the new name, and `open_job()` opens it.

`vt-survival_fit` and `vt-survival_explain` were `vt-fit` and `vt-explain` until 2026-12-03.
`vt` now holds several methods, each with a fit and an explain job, so the qualifier names the
method and then the stage, as `nb-boostmtree_fit` does; `vt-eligibility` judges eligibility for
any of them and keeps its name. The old names are an error in `add_job()`, `open_job()` and
`template_path()` that names the new one, and they are listed under `renamed` too. A job
scaffolded as `vt.fit` or `vt.explain` keeps rendering, and `upgrade_job()` moves it to the new
name, splitting out a `vt-eligibility` job first when it predates that one. What the jobs write
keeps the old names: the handoff is still `estimates/vt.rds`, and the forests' cache files and the
figures still start `vt-fit-` and `vt-explain-`, so a study's saved forests are reused, its
explain job finds the fit and a `FIGURES` choice still matches.

`dp-gfup`, deprecated in favor of `dc-gfup` in 1.3.0, is removed:
`add_job("dc.gfup", subject, type)` draws the same panels beside the
follow-up tables. `dp-postage`, deprecated in favor of `dp-eda` (now `dc-eda`)
in 1.2.3, was removed after 1.3.0. A `dc-eda` job, `add_job("dc.eda", subject,
type)`, with `SECTIONS <- c("continuous", "percent", "count")` draws the pages
it drew.

The taxonomy keeps its `dp` row, "Descriptive plot", because legacy study jobs
are named `dp.*` and the census counts them; no template uses `dp` now.

A template is named `<prefix>.qmd`, or `<prefix>-<qualifier>.qmd` where one
prefix carries several job types, and lives in a numbered directory named for
the taxonomy folder it scaffolds into:

```
00_datasets   10_descriptive   20_distributions   30_analyses
40_graphs     50_documents                        90_estimates
```

The name is the authority: `template_list()` reads the prefix and qualifier
from it and the folder from the directory, stripping the ordering digits.
The placement test requires the job catalog and skips when it is absent.
Its internal lookup helper uses the catalog's `(prefix, qualifier)` row and
falls back to `hvti_taxonomy()` when the catalog or matching row is absent.
The catalog places `dc-variable` in `distributions/` and `dc-boxplot` in
`graphs/`, both still queued, where the prefix-wide taxonomy places every `dc`
job in `descriptive/`. A separate test checks
that every template directory names a taxonomy folder even without the catalog.

⚠️ **The digits are ASSIGNED, not derived.** `estimates` is 90 though it is
fifth in the taxonomy, because it holds saved output rather than jobs. The
decade gaps are room to insert without renumbering.

The qualifier exists because one prefix can name several jobs. The current
qualified templates are `ac-short`, `dc-general`, `dc-tables`, `dc-gfup`, `dc-stddiff`, `dc-trends`,
`dc-eda`, `hs-setup`, `hs-concordance`, `hs-score`, `lp-mirror`, `cm-match`, `cm-cox`, the paired `rfs`/`rfc`/`rfr`, `rhf` and `vp` fit and explain jobs, `vp-dependence`, `vp-individual`, `sid-fit`, `sid-clusters`, `sid-stability`, the `vt` fit
and explain jobs, the two `rm` jobs and the eight `lm` jobs described below. `hs-setup` was `hs` until a second `hs` job, `hs-concordance`, was added;
jobs scaffolded under the old name keep it. `open_job("hs", ..., qualifier = "setup")` looks for the new name, so
in a study that already has `<subject>-<type>-hs.qmd` (or `hs.<subject>.<type>.qmd`) it scaffolds a fresh `hs-setup` job beside it: open the
existing job by its file. Use `hs-setup` for one model's predictions against the matched population, and
`hs-concordance` when each treatment group has its own `hm` model and every patient is to be predicted through
each of them, or when one cohort is scored through a single model fitted on another (`GROUP <- NULL`). It also
sets the deaths each group had against the deaths each model expects for it, and tests them, the one-sample
log-rank, for a model the author confirms in `INDEPENDENT` was fitted on other patients. `hs-score` is for an `hm` model fitted on start/stop segments, which `hs-setup` refuses:
it scores each segment at its own start, as the SAS jobs for a time-varying model do. The `nb` templates are qualified from the start, because `nb` will also hold a BoostMLR job,
`nb-boostmlr`, which is still to come. The stage goes after the package, `nb-boostmtree_fit` and `nb-boostmtree_explain`, because the qualifier already names the package; `-` cannot appear in a qualifier, so the stage is joined by `_`.
`lp` is qualified from its first template, `lp-mirror`, so a later `lp` shape, such as calibration, arrives as a
qualifier of its own. The other prefixes here remain unqualified. A
prefix may also hold one unqualified template, its standard job: `ac` is the full
actuarial job, and `ac.short` the short one.

### Logistic-model jobs

The `lm` family separates outcome models from propensity and validation jobs:

| qualifier | purpose | engine |
|---|---|---|
| `binary` | binary outcome model | `fit_logistic()` |
| `ordinal` | proportional-odds outcome model | `fit_logistic()` |
| `nominal` | generalized-logit outcome model | `fit_logistic()` |
| `propensity_binary` | binary-treatment propensity score | `ps_logistic()` |
| `propensity_ordinal` | ordered-treatment propensity score | `ps_ordinal()` |
| `propensity_nominal` | nominal-treatment propensity score | `ps_nominal()` |
| `checkpred` | validate a saved binary bundle without refitting | `validate_logistic()` |
| `balancing_count` | Poisson or negative-binomial count balancing score | `bs_count()` |

All eight retain fitted models and display coefficient and covariance output;
stacked-imputation jobs also display Rubin-pooled inference. Scaffold one with
its qualifier, for example
`add_job("lm", "mortality", "analysis", qualifier = "binary")`.

### Regression-model jobs

The `rm` family fits ordinary least-squares models, for a continuous outcome
or a continuous exposure:

| qualifier | purpose | engine |
|---|---|---|
| `balancing_continuous` | balancing score for a continuous exposure | `bs_continuous()` |
| `linear` | continuous outcome model | `fit_linear()` |

Both keep their fitted models and pool stacked imputations with Rubin's rules.
`RESPONSE_SCALE` models the response untransformed or on the log scale, and
the report states the formula it fitted and how to read the coefficients on that
scale.
`rm-linear` withholds R-squared for imputed data, where the pooling rules define
none. Its figures are `rm-linear-residuals` and `rm-linear-qq`. Mixed models
are `mm`, and the model of a repeated ordinal grade is `nm`; generalized mixed models
belong to `gm`, still to come. Scaffold one
with its qualifier, for example
`add_job("rm", "los", "analysis", qualifier = "linear")`.

### Random forest jobs

The random forest templates come in pairs. The `fit` job grows the forest and
saves it as `<prefix>.rds` in its set's estimates folder; the `explain` job
reads that file and never grows its own, so every explanation describes the
forest that was checked. Scaffold both into the same set, for example
`add_job("rfs", "dead", "rfs", qualifier = "fit")` and
`add_job("rfs", "dead", "rfs", qualifier = "explain")`, and render the fit job
first.

**Confidence bands.** Set `BANDS_B` in an explain job to draw 95% intervals on the importance and pointwise
bands on the partial plots. Each band regrows the forest on `BANDS_B` subsamples of the patients, so at study
size the job runs for hours: start it with `hvtiRtemplates::run_job()`, and the console refuses it until
the bands are cached. 100 is right for a report and 25 to 50 for a first look. Leave `SUBRATIO` at `NULL`
unless the job warns that a subsample holds fewer than 100 events or of the smallest class. `BAND_STYLE` and
`BAND_AT` change only the drawing, and redraw from the cache.

Older studies name these jobs `rfsrc.*` or `rf.*`, whatever the outcome. They
map by the outcome in the job's fit call, not by the name:

| old job | outcome | template |
|---|---|---|
| `rfsrc.*`, `rf.*` | survival | `rfs` |
| `rfsrc.*`, `rf.*` | classification or binary | `rfc` |
| `rfsrc.*`, `rf.*` | continuous | `rfr` |

## Where a scaffolded job lands

`add_job("ac", "death", "hz")` writes
`20_distributions/ac.death.hz.qmd` in a new study. Three fields, `.`
separated: **prefix, subject, type**, so a study's jobs sort by template, then
subject, then type. The subject groups a job set. It names a
statistical endpoint only when the job analyses one; an endpoint-free job can
instead use a topic such as `cohort`, `treatment`, or `labs`.

The study layout decides the folder. New studies use the numbered taxonomy;
an adopted legacy study with bare folders keeps `distributions/`. A study that
contains both schemes is ambiguous, so job creation stops instead of splitting
the estate across two spellings of one folder.

A job scaffolded from a qualified template carries the qualifier as a fourth
field after the prefix, so `add_job("dc", "cohort", "eda", qualifier = "trends")` writes
`10_descriptive/dc.trends.cohort.eda.qmd` in a new study. A filename that drops the qualifier says
only "some `dc` job", which is what splitting the templates exists to fix.
The template's own name says the same thing in one argument:
`add_job("dc.trends", "cohort", "eda")` is the same call, and so is the
dash spelling of the template's file, `"dc-trends"`. A bare qualifier is
not accepted, because `fit` and `explain` each name several templates.
An EDA job's set key is `(subject, eda)`: the subject names what is described,
and the type is always `eda`.

**Jobs scaffolded before 2026-10 are named the other way round,**
`<subject>-<type>-<prefix>[-<qualifier>].qmd`, such as `death-hz-ac.qmd`. They
keep that name and keep rendering: every template's name check reads both
spellings. `add_job()` refuses to write a second copy of such a job under the
new name, and `open_job()` opens it. Results folders are the same
`<subject>-<type>/` under either spelling.

⭐ **The ordinal was dropped in 1.1.0.** A job named
`dead_pa-hz-03.01-ac.qmd` is from before that change; `03.01` was the taxonomy
folder's position and a per-folder key, and both are gone. See
`dev/specs/2026-09-03-template-identity-design.md`.

The layout rule is one sentence, and it holds in every folder:

> **Authored files sit flat. Generated artifacts sit under `<subject>-<type>/`.**

```
<study_root>/
├── distributions/  ac.dead.hz.qmd     ac.dead.rfs.qmd
├── estimates/                         dead-hz/ac.rds
└── graphs/         hp.dead.hz.qmd     dead-hz/hp-fig1.png
```

**A set is keyed on `(subject, analysis type)`, not on the subject alone.**
One subject can be analyzed by several methods, and those chains share their
upstream: a death-hazard set and a death random-forest-survival set both begin
from the same life table. Keyed on the subject alone, both would be written to
`ac.death.qmd`. The cost of carrying the type on every job is that the shared
upstream runs once per set rather than once per subject; the benefit is that a
set is self-contained and uniformly named.

The full design, including what was rejected and why, is in
`dev/specs/2026-08-21-template-set-layout-design.md`.

## What is not here yet, and why

The five job types
[#8](https://github.com/ehrlinger/hvtiRtemplates/issues/8) offered as candidate
content all ship now, `bh` last: `hz` in 1.0.6, `hp` in 1.0.7, `hm` in 1.0.8,
`hs` in 1.0.12 and `bh` in 1.0.13. The bootstrap family joined it in 1.0.20:
`bl`, `br` and `bc`. What is still untemplated is the rest of the taxonomy, and the roadmap ledger, not this file, is the authority on which
prefix is scheduled when:
[`dev/specs/2026-08-29-template-conversion-roadmap.md`](../../dev/specs/2026-08-29-template-conversion-roadmap.md).

**The four bootstrap reports' runners ship with the package.** A bootstrap
report reads a bag; its runner, a job of its own that runs first, screens and
saves that bag. `add_job()` writes the runner beside the report, from
`inst/runners/<prefix>-runner.R`, as `<prefix>.<subject>.<type>.runner.R`,
with the same `SUBJECT` and `TYPE` substitution, and refuses to overwrite one.
Its study choices carry `EDIT:` markers. The `bl`, `br` and `bc` runners read
their rows with `hvtiRtemplates::read_job_data()`; `bh`'s reads `hz`'s rows
and shapes from `hz.rds` and the candidates from `hm-selection.rds`, so it
runs after `hz` and `hm`'s selection runner. Each saves the selection its rows
were read with in the bag's lineage; the report prints that selection and
stops on a bag without one.

`bh`'s runner is chunked: the screen is days of compute and `hzr_bootstrap()`
writes nothing until its final replicate, so the runner is run once per chunk
and the report pools what the chunks wrote. `bl`, `br` and `bc`'s runner calls
`hvtiRbootstrap::boot_select()` with the fitter for its model and converts the
result with `boot_bag()`. It supplies the four facts the screen cannot know:
which terms are the base model, how many candidates were offered before any
were dropped, the dataset manifest, and what was dropped.

**`hm`'s selection runner ships too.** `add_job("hm", ...)` writes
`hm.<subject>.<type>.runner.R` beside the report. It runs after the `hz` job
and before the `hm` report: it reads the rows and shapes `hz.rds` records, holds
the shapes at `hz`'s estimates as SAS does while it screens, runs
`TemporalHazard::hzr_stepwise()` over the candidates named for each phase, and
saves `hm-selection.rds`. That file holds the path, the settings and, for each
step, the two tables PROC HAZARD prints, the variables in the model and the
variables not in it, and no row of data. It needs TemporalHazard 1.3.2.

**Run a runner from a terminal on the server, not with `source()` in RStudio.**
Every runner is a long job: one `hm` selection over 42 candidates took five
hours, and a `bh` screen is days of compute, run in chunks. A runner started
with `source()` in an RStudio or Posit Workbench console lives only as long as
that session, so a session time limit, a dropped connection or a closed browser
tab ends it, and no result file is written. Start it in the background instead,
where it keeps running after you log out. From an R console in the study:

```r
hvtiRtemplates::submit_job("<folder>/<prefix>.<subject>.<type>.runner.R")
```

`submit_job()` returns at once. It starts the runner detached, as a child
`Rscript` of the R that called it, from the study root, so the study's
`.Rprofile` activates its packages. Follow it with `job_status()` on the same
path, which reads `running`, `finished` or `failed` and names its log,
`<folder>/<prefix>.<subject>.<type>@runner.run.log`; stop it with
`cancel_job()`, and that run saves nothing. `run_job()` does the same after
checking the R version, the study's packages and that the runner is not already
running. While a runner is running, its own report is refused by `run_job()`,
`submit_job()` and `render_job()`, because the report reads what the runner
saves, and while the report is rendering the runner is refused, because it
would replace what the report reads; every other report in the study renders as usual. A runner prints little
while it works, so a quiet log is not a stalled one. Once `job_status()` reads
`finished`, render the report with `run_job()`. Run each `bh` chunk the same
way, one after another. `render_job()` refuses a runner: rendering is the one
thing a runner is not.

Where `submit_job()` is not available, start the runner from a terminal on the
server:

```sh
cd <study root>
nohup env -u R_HOME /opt/R/<version>/bin/Rscript <folder>/<prefix>.<subject>.<type>.runner.R \
  > <folder>/<prefix>.<subject>.<type>.runner.log 2>&1 &
```

Three parts of that line matter, and each fails quietly or confusingly if left
out. `submit_job()` takes care of all three:

- **Start in the study root.** `Rscript` reads the `.Rprofile` of the directory
  it starts in, and the study root's `.Rprofile` is what activates the study's
  renv library. Started from the job's folder, the runner loads whatever
  packages the user library holds. The runner finds the study root itself, so
  the path to its file is all it needs.
- **Name the R the study's library was built for, by its full path.** On lri
  the `Rscript` first on the `PATH` is an older R than the study libraries were
  built for, and it fails loading them. `env -u R_HOME` is needed because the
  shell exports an `R_HOME` that would point `Rscript` back at that R.
- **`nohup` and the trailing `&`** detach it from the terminal, and the
  redirect keeps its messages in a log beside the job.

A runner started this way is invisible to `job_status()` and `cancel_job()`,
because nothing records a status file for it. Follow it with
`tail -f <folder>/<prefix>.<subject>.<type>.runner.log`, which Ctrl-C leaves
without stopping the run, and check it is alive with `ps -p <pid>`, the number
the shell printed when it started; stop it with `kill <pid>`. It is done when
its result file in the set's estimates folder has a new time stamp.
[Running a job that takes hours](https://ehrlinger.github.io/hvtiRtemplates/articles/long-running-jobs.html)
has a table of which to use when: the Render button or `render_job()` for a
short report, `run_job()` for a long one, and `submit_job()` for a runner.

**A job scaffolded before its runner shipped has no runner; `upgrade_job()` adds
one.** The `bh`, `bl`, `br` and `bc` runners first shipped in 1.2.4, after
their templates, and `hm`'s in 1.7.0. Since 1.7.4, `upgrade_job()` on such a job
writes the template's runner beside it, as `add_job()` would, with `SUBJECT` and
`TYPE` set; its report's Runner section says so; work its `EDIT:` markers as for a
new runner. With an install older than 1.7.4, which adds no runner, and as `add_job()`
refuses to overwrite the job, copy the runner by hand, from the study's folder for that job:

```r
file.copy(system.file("runners", "hm-runner.R", package = "hvtiRtemplates"),
          "hm.<subject>.<type>.runner.R")
```

Then set its `SUBJECT` and `TYPE` to the job's, which `add_job()` would have
substituted, and work its `EDIT:` markers as for a new runner. Use the prefix
of the job in place of `hm` for a bootstrap runner. Install the release, or
`main`, that ships the runner first: `system.file()` returns `""` when the
installed package does not have it.

⚠️ **None of `bl`, `br` and `bc` has been rendered against a screen a study ran.** No R
job in the corpus calls `boot_select()` yet, so all three were gated on a
screen run against a real built dataset for the purpose. That covers real
variable names and a real correlation structure; it does not cover the
candidate pool and the dropped set a study author chooses, which is where
`bh`'s one shipped defect lived. `bc` has the least behind it: it ships because
`fit_cox()` exists, not because a study has run one, and of the 16 studies with
a `bc` job none has an R exemplar. Read the first real output of any of the
three against your own expectations, not as a checked path.

`hz` and `hp` were each extracted from three R exemplars, `preserve_root`,
`maze/atricure/gender` and `lv_function/survival`. **`hm` had only one R
exemplar**, so its second was the SAS job at
`cardiac/ischemic/cabg/diabetes/surg_factors/dm_nodm`, which is enough for the
purpose: the gate exists to stop one study's choices being encoded as general,
and a SAS job states those choices as plainly as an R one. It earned its place
immediately: it carries a `%deciles` calibration step the R exemplar has no
equivalent for, and without it the template would have shipped a
model-selection job that never asks whether the model calibrates.

⚠️ **Two different questions get called "the gate", and they have different
answers.** The corpus census below counts **SAS** jobs, which answers *will a
template serve more than one study*: yes, everywhere. The gate's stated reason
is the other one: *are there two R implementations to generalise from*, since a
template extracted from a single example encodes that study's choices as though
they were general. Filtering the same census to its 1,144 `.qmd` rows answers
that one:

| prefix | studies with an R job |
|---|---|
| `ac` | 4 |
| `hz` | 3 |
| `hp` | 3 |
| `bh` | 2 |
| `hm` | **1** |
| `hs` | 1 |

That count is a lower bound: the census sees `.qmd` only, so a job written as
`.R` or `.Rmd` is invisible to it, and the error direction is undercounting.

`hz` was worth extracting on those three because they **disagree**, and the
disagreements are the template: two seed `theta` from SAS's converged estimates
while the third seeds neutral shapes with a data-derived time scale, and each is
correct for its own case. Extracted from either alone, the template would have
made the other case silently wrong.

`hm`, `hs` and `bh` are **not** blocked by the two-studies gate. An earlier
version of this paragraph said each existed in only one study. That was read
off a comparison of two directories, `preserve_root` and
`maze/atricure/gender`, and stated as though it held for the corpus.

A corpus census (`hvtiRutilities::job_census()`, 2026-08-27) over the whole of
`/studies`, **2,240,570 files**, across all four top-level trees:

| prefix | claimed | measured |
|---|---|---|
| `hm` | 1 study | **383 studies** |
| `bh` | 1 study | **322 studies** |
| `hs` | 1 study | **144 studies** |

**No taxonomy prefix anywhere in the corpus sits at one study.** The whole
"BLOCKED" list is empty. The smallest are `bq` at 2 studies and `cp`/`pm` at 5,
both still past the gate. The two-studies gate is open for every prefix the
taxonomy documents, and nothing is waiting on a second exemplar.

The two-directory counts were accurate about those two directories; the
inference from them was not. **Do not quote a per-study count as a gate
answer**: run `job-census.R /studies` server-side, which is what the gate
question is for. `hs` was missing from this list before it was corrected, and
its absence read as "templated".

## Figures, tables and color

Every figure and table a job shows carries a number, so a reader can cite
"Figure 2.1" or "Table 3.2" and find it. Quarto numbers a figure only when its
chunk label starts with `fig-` and the chunk has `fig-cap`, and a table only
with a `tbl-` label and `tbl-cap`. A caption passed as
`knitr::kable(caption = )` prints, but without a number, so table captions go
in `tbl-cap`. Captions keep Quarto's positions: a table's title above it, a
figure's legend below, as the journals print them.

- **One output, one chunk.** A chunk that shows a table and a figure is split
  in two. A chunk whose `kable()` calls are alternatives (an `if`/`else`)
  still shows one table and keeps one label.
- **A figure per item is a chunk per item.** A loop that draws one figure or
  table per variable emits each as its own child chunk with
  `knitr::knit_child()`, each with its own `fig-`/`tbl-` label and caption, so
  every item is numbered and citable.
- **Choices and output stay apart.** `EDIT:` markers live in `edit-` chunks
  (see below); a chunk that shows a figure or table holds none.
- **A chunk that only defines helpers** says so with a comment
  `# unnumbered: <reason>`.

Color follows the house rule of the hvtiGraphics recipes book: categorical
groups take `hvtiPlotR::hv_palette()` (the Okabe-Ito colors) through
`scale_*_manual()`, the groups compared in an outcome curve take
`hvtiPlotR::hv_group_palette()` (black for one curve; two to five groups take
red, blue, teal, magenta and cyan, and six or seven all switch to Paul Tol's
muted colors), and ordered or diverging scales take `"RdBu"`. ColorBrewer
`"Set1"`, `"Set2"`, `"Dark2"` and `"RdYlGn"` are retired. Color is never the
only channel: groups also differ by line type or point shape, so a figure
survives a grayscale printer and a color-blind reader. Box plots in these
jobs are percentile boxes (hinges at the 15th and 85th percentiles, whiskers at
the 5th and 95th), as in the recipes book's box-plot chapter, and their
captions say so.

`test-template-numbering.R` enforces the numbering and the palette rule for
every template. The recipes book chapter
[Numbering figures and tables](https://ehrlinger.github.io/hvtiGraphics/numbering.html)
sets out the rule with examples, including the `knitr::knit_child()` pattern.

## Saved figures

Every figure a job saves goes to `graphs/<subject>-<type>/` as a PNG, to
place in a Word draft, and a PDF of the same name, for the illustrator and
the publisher's high-resolution submission. A journal that asks for a TIFF
gets one under `options(hvtiRtemplates.figure_tiff = TRUE)`, set in the job or
in the study's `.Rprofile`; it is off by default, because a second raster copy
of every figure doubles what a folder synced to SharePoint carries.
Word converts an inserted PDF into a large EMF, which is why the files are
kept apart. In a job's study choices, `SAVE_FIGURES <- FALSE` saves none of
them, and `FIGURES` keeps only the figures
whose names start with one of its entries, such as
`FIGURES <- c("hp-survival", "hp-hazard")`. A PNG the report itself shows is
written either way, so the report never carries a broken image. These two
choices carry no `EDIT:` marker: they have working defaults, and a marker
would hold a finished job as a draft.

PNGs and TIFFs are written at 300 dpi. A TIFF is LZW-compressed through
`ragg::agg_tiff()`, because `grDevices::tiff()` cannot compress on a Mac
without XQuartz; without the ragg package an asked-for TIFF is skipped, with a
message once a session. A PDF embeds its fonts through `cairo_pdf()` where the cairo
device opens, and falls back to the default `pdf()` device where it does not,
as on a Mac without XQuartz.

| template | figure names |
|---|---|
| ac | `ac-survival`, and `ac-survival-<stratum variable>` for each variable in `STRATA` |
| ac-short | `km-<GROUP>`, a PNG and a PDF saved by the job's own `ggsave()`, so `SAVE_FIGURES`, `FIGURES` and the TIFF option do not apply |
| dc-gfup | `dc-gfup-<panel>`, and `dc-gfup-<panel>-by-group` when `GROUP` is set |
| dc-stddiff | `dc-stddiff-balance-page-<NN>` |
| dc-tables | `dc-tables-correlation-matrix` (in `descriptive/`) |
| dc-eda | `dc-eda-gfup-<panel>`, `dc-eda-<section>-page-<NN>` |
| dc-trends | `dc-trends-<trend>-<subgroup>` |
| hz | `hz-fit` |
| hm | `hm-calibration` |
| hp | `hp-survival`, `hp-hazard`, `hp-phases` |
| hs-setup | `hs-setup-expected` |
| hs-concordance | `hs-concordance-expected-km`, `hs-concordance-spaghetti` |
| lg | `lg-<covariate>`, one for each covariate in `VARIABLES`, such as `lg-age` |
| cm-cox | `cm-cox-km-matched`, `cm-cox-km-weighted`, `cm-cox-schoenfeld` |
| lp-mirror | `lp-mirror-unmatched`, `lp-mirror-weighted`, and `lp-mirror-matched` when `MATCH` is set |
| bc, bh, bl, br | `<prefix>-frequencies` |
| nb-boostmtree_fit | `nb-boostmtree_fit-error`, `-path`, `-calibration` |
| nb-boostmtree_explain | `nb-boostmtree_explain-importance`, `-effects-<kind>-page-<NN>`, `-traces` |
| rfc-, rfr-, rfs-explain | `<template>-importance`, `-dependence-marginal-page-<NN>`, `-dependence-partial-page-<NN>`, and with `BANDS_B` above 0 `-importance-intervals` and `-dependence-partial-bands-page-<NN>` |
| rfc-fit | `rfc-fit-diagnostics-error`, `-roc`; `rfc-fit-learning-stability`, `-error` |
| rfr-fit | `rfr-fit-diagnostics-error`, `-predicted`; `rfr-fit-learning-stability`, `-error` |
| rfs-fit | `rfs-fit-diagnostics-error`, `-survival`, `-brier`; `rfs-fit-learning-stability`, `-error` |
| rhf-fit | `rhf-fit-tuning` |
| rhf-explain | `rhf-explain-auc-cumulative`, `-auc-incident`, `-hazard`, `-chf`, `-importance`, and with `PD_VARS` set `-partial` |
| vp-fit | `vp-fit-coverage`, `-varpro`, `-screened` |
| vp-explain | `vp-explain-dependence-varpro-page-<NN>` |
| vp-dependence | `vp-dependence-graph`, `-heatmap` |
| vp-individual | `vp-individual-beeswarm`, `vp-individual-gradient-page-<NN>` |
| sid-clusters | `sid-clusters-metrics`, `-sankey`, `-silhouette`, `-mds` |
| sid-stability | `sid-stability-agreement`, `-coassociation` |
| vt-eligibility | `vt-eligibility-ranked`, `-gower-density`, `-isolation-density`, `-gower-isolation`, `-distance-strip`, `-mds`, `-propensity`, `-key-vars`, `-key-levels` |
| vt-survival_fit | `vt-fit-km`, `-calibration`, `-curves`, `-expected-km`, `-spaghetti` |
| vt-survival_explain | `vt-explain-contrast`, `-ranking`, `-twin-curves`, `-received-best`, `-components`, `-distance`, `-stratum`, `-stratum-curves`, `-betas` |
| rm-linear | `rm-linear-residuals`, `rm-linear-qq` |

A plot method that returns several plots saves them as `<name>-1`, `<name>-2`
and so on. Sizes are the template's own, or 6 x 4 in where a figure was not
saved before. The report draws each figure half as large again, 9 x 6 in for
the 6 x 4 standard, at the same 12 pt type; the saved copy keeps the page
size. Figure sizes, axis labels and confidence-interval style are team
standards still to be settled.

## Editing a scaffolded job

`migrate_job()` can prefill `dc-tables`, `dc-gfup`, `dc-trends`, `dc-eda`, `dc-general`, `dc-stddiff`,
`ac`, `hz`, `hm`, `hp`, `hs-setup`, `bd`, the six `lm` model templates, the two `rm` templates, `mm`, `lg`, `bl`, `br`, `bc`,
`bh` and `mi` from their supported legacy source shapes. `bc` reads a `PROC=PHREG` `%BOOTREG` call's `MODEL <time>*<event>(0) = ...` into the runner's `TIME`, `EVENT` and `POOL`, as `bl` and `br` read theirs, and leaves `BASE` marked. `dc-general` reads the
`/* banner */`-grouped lists of the job's `PROC FREQ`, `PROC UNIVARIATE` and `PROC CORR` into
`CATEGORICAL`, `CONTINUOUS` and `CORR_VARS`, each only when its PROC ran, `dc-stddiff` reads the
group, the variable lists and the matched, weighted and permutation choices from the job's
`%std_dif`, `%stddiff`, `%stddiffci` or `%summarytable` calls and leaves the data choices marked, `ac` reads the job's
`%KAPLAN` calls, `hz` reads a single covariate-free PROC HAZARD block through
TemporalHazard's `hzr_translate_sas()` and lists a `%hazpred` nomogram after it as ignored, with its times for
`HORIZONS`, `hm` finds the one `SELECTION` screen through
the same translator and points the job at its file and macro, `hp` reads the
prediction grids of a PROC HAZPRED job through the same translator, and `hs-setup` reads
the population matching from the job's `%USMATCHD` call, `bd` reads the
`if ... then delete` statements of the master's DATA step into `EXCLUDE`, `lm` reads
one `PROC LOGISTIC` for the response, `IMPUTATION` and, when exact, `PREDICTORS`, `rm` the same from
`PROC REG` or `PROC GLM`, with a response made as `log()` of a column read as `RESPONSE_SCALE` `"log"`, `mm` the
same from `PROC MIXED` with its time terms, structure, visit, slope and method, and `lg`
reads the covariates, event and link from the job's `%LOGIT` and `%LOGITGR` calls, and `bl` reads the
model and screen settings of the job's `%BOOTREG` call into its runner (`br` the same for `PROC=REG`), and `bh` reads its `%HAZBOOT` call
the same way and lists `%HMMODEL`'s candidates for review, since its runner reads the model from `hz` and `hm`, and
`mi` reads one `PROC MI` step, usually `%mult_imput`'s, into `DATASET`, `M`, `SEED`, `GROUP_BY` and, for `FCS`,
`METHOD` and `MAXIT`, splitting its `VAR` list into `IMPUTE` and `PREDICTORS` by the registered dataset. A template
with a runner gets the runner too, as from `add_job()`. It writes a report
beside the job with evidence checksums, source lines, translated values, and
unresolved choices, and prints one line on what it carried: the items translated and unresolved, the `EDIT:`
markers left and the report to read. The existing source and evidence files remain in place.
Only deterministic extraction can remove a marker. Review inferred values,
unsupported cleaning, and presentation choices against the source and study
protocol before removing their `EDIT:` markers.

The table job writes an editable CORR DOCX under
`documents/<subject>-<type>/`, replacing the SAS RTF output. Its
`hv_tbl_summary()` -> `hv_man_table()` -> `hv_man_table_save()` ->
`hv_check_docx()` path stops on document-format findings. Compare its numerical
and presentation choices with the RTF reference yourself. Follow-up checks use
the job's declared intervals; they do not establish completeness against a close date.
Trend figures and numbered EDA PNG pages go under
`graphs/<subject>-<type>/`, including when the EDA job itself lives in
`descriptive/`.

`vignette("study-setup", package = "hvtiRtemplates")` shows new-study setup,
recoverable cleanup and adoption, study and named-dataset registration, the
EDA analysis set, all five pre-analysis jobs, migration, marker review, and
rendering in disposable synthetic studies.

Every line a study must change is marked `EDIT:`. Work through them in order;
the markers are placed so that a job which still contains one has not been
finished. **Every chunk holding a marker is labeled `edit-`**, so the
editor's chunk outline lists the work to do: `edit-study-choices` first, then
any others such as `edit-derive`. Markers in prose, outside a chunk, are found
by searching for `EDIT:`, and the guard below lists them all.

A chunk labeled `optional-`, such as `ac`'s `optional-derive` or `hz`'s
`optional-alt-model-choices`, works as shipped and holds no marker: change it
only when the study needs to. So search for `EDIT:` to find what you must
change, and for `optional-` to find the sections you may. The comments around
the markers record why a choice matters, not merely what to type. Several exist because the alternative fails quietly rather than
loudly.

**That property is enforced, not merely stated.** Each template's
single `setup` chunk runs a guard that scans the rendering file for markers and
lists the ones it found. Until 1.0.5 it was a convention only, and an unedited `ac` template
rendered green over a meaningless stratification: the `derive` chunk, now `edit-derive`, indexed a
placeholder column, and when a column is absent `!is.na(d$<col>)` is
`logical(0)`, which makes the assignment a **silent no-op** rather than an
error ([#27](https://github.com/ehrlinger/hvtiRtemplates/issues/27)).

**A job with markers left renders as a draft.** The guard warns, and the
report opens with a DRAFT banner naming the unresolved markers, so the author
renders as they work and the banner goes when the last marker does. The guard
only stops blocking: a section still holding a template placeholder, such as a
column the study does not have, stops with its own error, so a fresh job
renders as far as the markers already worked. It is deliberate: a draft render that
looks like a finished one is the same defect with an extra step, and the
`.html` is what gets sent to someone.

`open_job()` and `render_job()` are the intended way to scaffold and render a
job from R, from anywhere inside the study:

```r
job <- open_job("ac", "dead", "hz")      # creates the job with add_job(), or
                                         # opens it unchanged if it exists
render_job(job)                          # draft, as far as the markers worked
render_job(job, final = TRUE)            # the accepted result: stops instead
                                          # of drafting if a marker remains
```

Rendering outside R with a bare `quarto render` also works, and drafts by
default; to make it stop on an unfinished job instead, set the same variable
`render_job()` sets for you:

```sh
HVTI_TEMPLATE_STRICT=1 quarto render ac.<subject>.<type>.qmd
```

Unset, `0`, `false` and `no` leave the job rendering as a draft, case-insensitively.
**Any other value stops**, `1`, `true` and `yes` included, so a mistyped value
fails toward the stop and the author sees it rather than getting a quiet draft.

`add_job()` installs the study's Quarto provenance hooks without replacing
existing project settings or hooks. A managed job captures the registered data
it actually reads and embeds the runtime payload in its HTML; after Quarto has
finished the output, the post-render hook publishes the matching
`.provenance.json` beside that actual output. Rendering a copied job outside
its configured study stops with a setup message instead of writing a sidecar
directly. A failed render preserves the prior sidecar while its output stays
unchanged. If publication fails after the output changes, the hooks withhold a
prior sidecar whose recorded hash no longer matches and report the retained
recovery backup.

The guard does not catch a marker that was worked *wrongly*: a placeholder
replaced with a mistyped column name leaves nothing to scan for. That case is
covered separately, by assertions in `derive_cats()` and against `DERIVED`,
which fail when a named column is not in the data.

### A subset: WHERE first, an analysis set once it goes forward

A job reads its rows from `DATASET`, then `ANALYSIS_SET`, then `WHERE`. Both
of the last two choose a subset, such as the CABG patients alone, and they are
for different stages of the work.

**Explore with `WHERE`, in a job named as an experiment.** A first look at a
subset is one job, such as `ac.experiments.dead`, with the subset in its
`WHERE`. Nothing outside the job changes, so a look that leads nowhere costs one
file. The name keeps it from being read as part of the analysis.

**Register the subset once the work goes forward.** When the experiment is
taken into an analysis report, or a second job needs the same patients, save
the subset with `hvtiRdatabuild::write_analysis_set()` and name it in each
job's `ANALYSIS_SET`. A `WHERE` copied into several jobs can drift, one edit at
a time, until two results in one report describe different patients. An
analysis set is defined once, and every report that reads it names it, so
two reports on the same set are on the same patients.

## Long-running jobs

A fit that runs for hours does not survive a Workbench session that times out,
and a chunk run in the console dies with the session. Run such a job in the
background instead, with `run_job()` (see "Running a long job" below):

    hvtiRtemplates::run_job("analyses/nb.boostmtree_fit.lvef.boost.qmd")
    hvtiRtemplates::job_status("analyses/nb.boostmtree_fit.lvef.boost.qmd")

`run_job()` checks the job, then hands it to `submit_job()`, which renders it
detached from the session;
`<job>.run.log` holds the output and `<job>.run.yml` the state. A template whose
fit is long calls `guard_long_fit()` once `hvtiRutilities::cache_would_fit()` says the fit will be
computed. It refuses that fit anywhere but a `run_job()` render (the console, the
Render button, or a `quarto render` in the Workbench Terminal, `nohup` or not, all
die with the session) and names the `run_job()` call to use. Once the fit is cached,
the Render button and its chunks work again and load it.

A render records how far it has got in `<job>.run.progress`, beside the job: the chunk
running, the step within it where a template reports steps, and how long each finished
chunk took. Every job records its chunks; steps appear only for a chunk that reports them. `job_status()` prints
it, with an estimate of the time left in the current chunk, and says when nothing has moved
for half an hour or more. The render log gets a line as each chunk starts and ends, and,
within a chunk that reports steps, a line at most every ten minutes:
`options(hvtiRtemplates.progress_every = 5)` makes that five. A render started from a
terminal without `submit_job()` records progress too.

**A template with a loop that can run for more than a few minutes reports its steps.** A loop
over refits, seeds, bootstrap replicates or imputations in template code takes
`tick <- .job$progress("<unit>")` before it starts and calls `tick(done, total)` after each step
that did work, skipping steps read from a cache so they do not make the estimate look fast.
`tick` is `NULL` outside a render. `sid-stability`'s `run_refits()` is the example; a loop
inside another package's function needs a `progress` argument there, as boostmtree has.

### Running a long job

`run_job()` is `submit_job()` with the checks done first. A long fit that fails usually fails
for a reason that was knowable before it started: the session is on a different R from the one
the study was built with, a package is missing, another job is already rendering. Each of those
used to surface minutes or hours in, or not as a reason at all. `run_job()` looks for them
first, lists every one it finds together, and starts nothing until they are cleared.

From the study's R console:

    hvtiRtemplates::run_job("analyses/nb.boostmtree_fit.lvef.boost.qmd")
    hvtiRtemplates::run_job("analyses/nb.boostmtree_fit.lvef.boost.qmd", final = TRUE)
    hvtiRtemplates::job_status("analyses/nb.boostmtree_fit.lvef.boost.qmd")
    hvtiRtemplates::cancel_job("analyses/nb.boostmtree_fit.lvef.boost.qmd")

`final = TRUE` is the same as in `render_job()`. The render runs in a process that outlives the
session, so you can close RStudio and come back to it with `job_status()`.

The `hvti` shell command (`install_hvti("~/bin")`) does the same from a terminal, on the R the
study's `renv.lock` records. It is there for the one case the console cannot handle: a
session started on the wrong R. Run `install_hvti("~/bin")` again after updating the
package; `run_job()` warns when the copy on your `PATH` is older.

There are seven checks. Each is named, and the name starts the refusal, so you can quote it
in a message to the team.

| check | what it asks, and why |
|---|---|
| `r_version` | Is this session on the R the study's `renv.lock` records? Packages are built per R version, so a different R finds none of the study's packages. |
| `packages` | Are the packages the job loads installed at the locked versions? A missing one otherwise stops the render partway. |
| `quarto` | Can Quarto be found? A detached render has no console to say it cannot. |
| `run_state` | Is this job already running, or did an earlier run leave a state file behind? Two renders of one job overwrite each other. |
| `study_render` | Is another job already rendering in this study? A study renders one job at a time, and a second one fails after the first has done its work. |
| `render_r` | Inside the render: did it start on the R that was checked above? A detached job can pick up a different R than the one your session has. |
| `memory` | Inside the render, for a job that calls `guard_memory()`: does the fit's expected memory fit the session's limit? A fit that outgrows the limit is killed without a message. |

The first five run before anything is submitted. `render_r` and `memory` can only run inside
the render, so `run_job()` waits up to five minutes for them to report and prints the answer here
rather than leaving it in a log.

A refusal has two lines, what is wrong and a `fix:` line. **The `fix:` line is the thing to
do.** Where a command fixes it, such as `renv::restore(packages = "quarto")`, that is the
command to run; where it needs a decision, such as which session to start, it says what to
change. Fix everything listed and run the job again.

`guard_memory()` names the Workbench profile that would hold the fit and, for a fit that runs
on several cores, the largest core count that fits the session you are in. Its estimate for
`nb-boostmtree_fit` is set so that it refuses the two fits measured being killed, COMMENCE in a
Default session and an ordinal fit in a Medium one. It is not verified between them or above
them: nothing shows, for instance, that a Small session cannot hold COMMENCE, so the profile it
names may be larger than the fit needs, and a fit it passes can still fail. Its coefficients are
provisional until they are reviewed against more runs.

When a run fails anyway, `job_status()` says why, in a sentence, with a fix, for the causes
we know: out of memory, a package missing on the R the render used, or the chunk and lines
where the job stopped. When none match it prints the end of the log. While the job runs it
shows the memory in use against the session's limit, and after it ends the peak, so a fit that
came close is visible.

A job scaffolded before the setup consolidation has no in-render checks to wait for.
`run_job()` runs the first five, says the rest are missing and names `upgrade_job()`, which
adds them.

## What every report says about its run

A template opens with one `setup` chunk, where it used to open with four
(`setup`, `guard-edits`, `guard-partial` and `set`). The chunk declares
`SUBJECT` and `TYPE`, attaches the template's packages and calls
`hvtiRtemplates:::.job_setup()`, which finds the study root, sources the study's
`R/`, runs the guards, checks the file name against `SUBJECT` and `TYPE` and
starts the run record. The report therefore opens with one "Code" fold. A job
scaffolded before 1.3.1 keeps its four chunks and renders as it did, without the
run information below.

Every report says four things about the run that made it.

- **The render date**, in the title block (`date: now` in the template's own
  front matter, shown as `YYYY-MM-DD HH:mm`).
- **A one-line box under the title:** whether the report is final or a draft
  (with the count of open `EDIT:` markers and skipped chunks), the dataset and
  its dated version file with the version's date, who rendered the report and
  on which host, and the hvtiRtemplates version. The version's date is its
  extract date: the source file's modification date, or the date given when it
  was registered. It is not the day the version was registered, which the
  manifest does not record, so a version registered on the 23rd from a file
  dated the 21st reads `dated 2026-10-21`. The box is printed
  before the job reads its data, so its dataset is the one the job's file
  declares (`DATASET <- "name"` or `ANALYSIS_SET <- "name"`); when the file
  does not settle it, the box says so and points to the table below, which is
  the record of what was read. On a working read (`HVTI_DATA=working`, or a
  build with no dated version, allowed in a draft only) the box names the
  working source file, such as `built.csv`, and says it is a working read, not
  a registered version.
- **An "About this run" table as the last section,** unnumbered so it moves no
  figure or table number: the run (start and end with time zone, duration,
  status, user, host), the job (file, template, subject, type, hvtiRtemplates
  version), each dataset read (registered name, version file, version date,
  source file, rows and patients kept, `WHERE`, the first 12 characters of the
  sha256, and whether a newer source file is waiting), each upstream handoff
  (the set it was saved in, its role, when it was saved and the dataset version
  it was built from), the seed when the job sets `SEED`, whether renv is
  active with the first 12 characters of `renv.lock`'s sha256, and the version
  of each package the job's `setup` chunk attaches, checks for or sets a floor
  on (a package a later chunk calls with `::` is not listed). It holds names,
  dates, counts and hashes, never a patient identifier or a data value.
- **The same facts in the provenance JSON,** under `run`. A dataset's version
  date is saved there as `registered`, the key it has carried since 1.3.1, so
  reports rendered before and after the label changed can be read alike.

A draft may read a build that is not registered yet, and says so in its data table
and in 'About this run'. A final render (`render_job(final = TRUE)`) reads
registered data only. Register the build with `hvtiRutilities::update_manifest()`
first.

The user and host are the person's login name and the machine's name, and a
report shared outside the group carries them. `HVTI_RUN_USER` and
`HVTI_RUN_HOST` replace the two (the template gallery sets both to `gallery`,
so the published reports name no one).

A login the group's people file names is shown as the person's name with the
login, as `Pat Example (pexample)`, in the box under the title and in the
table. The file is YAML, one line per person under `people:`, and lives on the
server at `/studies/general/administrative/hvti_people.yml`; `HVTI_PEOPLE`
names another. The names live in that file and never in this package. A login
the file does not list, or no file, shows the login alone. The provenance JSON
keeps the login under `user` and adds the name under `user_name`.

```yaml
people:
  pexample: Pat Example
```

## Reading notes

Each figure and table in a guided template is followed by a collapsed note, "How to read this", in up to four parts:
why it is in the report, what to look for, the warning signs, and, for the machine learning figures, how it is
computed. The notes are in `rhf-fit` and `rhf-explain` so far; other families follow.

A study chooses when they appear with one key in `_study.yml`:

- `report_guide: draft`, the default: in drafts, left out of a final render.
- `report_guide: always`: in every report, for readers who want them in the final one too.
- `report_guide: never`: in none.

A note that is off is left out of the report, not hidden in it. Jobs scaffolded before the notes existed render as
before; a study gets them when it next scaffolds a job. `upgrade_job()` also brings the notes into an existing job. An
upgrade replaces a note the study has edited; the old text stays in the archived `.pre-upgrade` copy.
