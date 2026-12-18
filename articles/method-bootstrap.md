# Bootstrap variable selection: what the bl, br, bc and bh templates do

Four templates report a bootstrap variable selection screen, the R port
of SAS `%bootreg` and `%hazboot` with the `%sumboot` and `%cluster`
summaries. `bl` screens over a logistic model, `br` a linear one, `bc` a
Cox model and `bh` the multiphase hazard model of the `hm` workflow.
Each screen draws the cohort’s patients with replacement many times,
runs stepwise selection on every draw, and counts how often each
candidate was kept. **None of the four reports runs the screen, and none
fits the final model.** A companion runner,
`<prefix>.<subject>.<type>.runner.R`, which
[`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md)
writes beside the report, runs the screen with
[`hvtiRbootstrap::boot_select()`](https://ehrlinger.github.io/hvtiRbootstrap/reference/boot_select.html)
(or TemporalHazard’s `hzr_bootstrap()` for `bh`) and saves a bag of
replicates; the report reads the bag. All four are marked shipped in the
template catalog.

## The mechanism in five steps

One stepwise fit on the cohort gives one answer: each candidate is in or
out. Draw the patients again with replacement and the answer can change,
because which candidates clear the entry and stay levels depends on
which patients happen to be in the sample. The bootstrap repeats the
draw and the selection many times, and the share of draws that kept a
candidate is its selection frequency: how reliably the data choose it.
Step through a real screen on 200 made-up patients, with five
candidates, `age`, `ln_age` (the log of age), heart failure `hf`, a
laboratory value `cr` and a column of pure `noise`. The replicate grid
is the output of `boot_select()` with `fit_logistic()`, 40 replicates,
`sle = 0.10` and `sls = 0.05`; every frequency and error in the steps is
computed from that grid by the page.

![](data:image/svg+xml;base64,PHN2ZyBpZD0iYnR4LXBsb3QiIHZpZXdib3g9IjAgMCA3MjAgNDIwIiByb2xlPSJpbWciIGFyaWEtbGFiZWw9IkZpdmUgY2FuZGlkYXRlcyBzZWxlY3RlZCBvciBub3QgYnkgb25lIHN0ZXB3aXNlIGZpdC4iPjwvc3ZnPg==)

The stepped diagram needs JavaScript. Its five steps are one stepwise
logistic fit on the 200 patients, which keeps age, hf and cr and leaves
out ln_age and noise; 40 bootstrap replicates, each a stepwise fit on
the patients drawn with replacement; the selection frequencies, hf 85.0%
and cr 87.5%, well above a 50% cutoff, age 57.5% and ln_age 40.0%, each
within two Monte-Carlo errors of it (7.8 and 7.7 points), and noise
5.0%; the age concept, chosen in 95.0% of replicates by one form or the
other and by both in only 2.5%, so the concept is reliable where neither
form is; and the error a frequency carries, 7.8 points at 57.5% over 40
replicates against 2.2 over 500 and 1.6 over 1000, so from 250
replicates on, the band about a frequency of 57.5% sits clear of the
cutoff; one nearer 50% needs more.

The toy is an illustration, not a study’s screen. Three things differ,
and three carry over:

- **A real pool is large.** A study offers tens or hundreds of
  candidates, every transformed form included, and a real screen runs
  500 or 1000 replicates. The near-threshold band is narrower; the
  splitting between forms is not.
- **`bh` screens each phase.** A multiphase hazard model offers a
  candidate to each phase separately, so `early.age` and `const.age` are
  two screening decisions, reported on two rows.
- **`bc` has no intercept to anchor the base model,** as its section
  below says.
- **The frequencies carry over.** `boot_frequencies()` reports `pct`,
  `mc_error` and `near_threshold` exactly as the page computes them:
  `near_threshold` marks a frequency within two Monte-Carlo errors of
  `RETAIN_PCT`.
- **The concept row carries over.** It is counted from the replicates,
  never from the summary: two forms at 30% each are anywhere from 30% to
  60% of replicates together, depending on how often one replicate took
  both.
- **Failed replicates.** `boot_select()` redraws a replicate whose fit
  fails, so in the toy, as in `bl`, `br` and `bc`, `n_boot` counts valid
  models. `bh`’s engine does not redraw, as the cautions below say.

## The runner and the report

The runner reads its rows with
[`hvtiRtemplates::read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md),
as any job does, screens, and saves the bag under the set’s estimates as
`<prefix>.rds`, with the selection that call recorded. The report reads
only the bag, prints that selection, and stops on a bag that carries
none: a bag written before the data contract has none, and its runner
must be rerun. Setting `WHERE`, `ID` or `KEY` in the report only
confirms the runner’s choice, and a difference stops the render.

The runner’s settings come from the SAS call it replaces, which the
report asks to have pasted at its top:

- **`POOL`** is every form offered, before any is dropped (`bl`, `br`,
  `bc`). `bh` takes its candidates, phase by phase, from `hm`’s
  selection runner (`hm-selection.rds`), and its rows and phase shapes
  from `hz.rds`.
- **`N_REP`** is `resampl=`, the number of valid models wanted. In `bh`,
  `N_BOOT` is the replicates drawn per chunk, and a failed one is lost
  rather than redrawn.
- **`SLE` and `SLS`** are `sle=` and `sls=` (`SLENTRY` and `SLSTAY` in
  `bh`), the stepwise entry and stay levels. The logistic and linear
  fitters test entry and removal as their SAS procedures do; the Cox
  fitter differs on entry, as the last section says. `boot_select()`
  defaults to 1000, 0.10 and 0.05, but real jobs set their own: the two
  studies `bh` was extracted from used 500, 0.07, 0.05 and 1000, 0.12,
  0.10.
- **`SEED`** makes the run reproducible. `bh`’s runner adds the chunk
  number to it, so every chunk draws its own replicates.

`bh` is slow enough to run in chunks: the runner is launched once per
chunk with its own `CHUNK`, and the report pools the chunks named by
`BOOT_PREFIX`. `boot_pool_chunks()` refuses chunks that disagree on
their settings or share a seed, since two chunks with one seed hold the
same replicates: pooling them would count each twice and report an error
smaller, by a factor of √2, than the run has.

**`EXPECT_BOOT` (and `EXPECT_CHUNKS` in `bh`) say what the run was
launched as.** Nothing in the bag knows how many replicates were wanted,
so a render against a run that stopped early computes every frequency
correctly over the wrong denominator. When fewer replicates or chunks
are present than expected, the report opens with a callout saying the
pool is provisional, and the run record marks the render a draft.

## What each section shows

The sections are those of `bl`; the others differ where noted.

| Section | What it shows | What to look for |
|----|----|----|
| The data | The rows the runner screened, as its [`read_job_data()`](https://ehrlinger.github.io/hvtiRtemplates/reference/read_job_data.md) call recorded them | The patients you meant |
| Provenance | The bag’s settings checked by `boot_validate()`, the run’s settings, version, commit and CPU time, and the seed of each chunk | The entry and stay levels; a seed shared by two chunks |
| Candidates that were never screened | Counts by reason, then the list, of candidates offered that no replicate could consider | A whole class of variable missing |
| Did the screen actually run? | `boot_health()`: replicates wanted, kept and failed, the distinct candidates ever selected, and the spread of a base parameter | A failure rate over 5%; the report stops on the two silent failures |
| Summary of results | `%sumboot`’s table: each candidate selected at least once, with N, PCT and its coefficient’s MIN, MAX, MEAN and STD over the replicates that kept it | A coefficient that changes sign, or a STD as large as its MEAN |
| What a selection frequency is | Each candidate’s frequency, Monte-Carlo error and near-threshold flag, then the retained set | Retained candidates flagged near the threshold |
| Concepts | Forms grouped by name into concepts: each concept’s frequency of keeping any form beside its best single form, and concepts with several forms retained | A concept far above its best form |
| Correlation clusters | `%cluster`’s table for each declared cluster (`CLUSTERS`), then candidate pairs correlated at `COLLINEAR_R` or above | A cluster kept in most replicates whose members are each unreliable |
| Carried forward (`bl` only) | What goes forward to `mi` and `lm-propensity_binary`, with each variable’s reason | A warning naming a cluster the screen kept that `CARRY` leaves out |
| Figure | Each candidate’s frequency with ±1 Monte-Carlo error against `RETAIN_PCT` | Candidates whose bar crosses the line |
| Save | Code only: the frequencies and, in `bl`, `bl-selection.rds` | Nothing to read |

**A selection frequency is an estimate.** Its Monte-Carlo error is about
`sqrt(p(1-p)/n_boot)`, largest at 50% and smallest near 0 and 100%, so
the report gives it per candidate: a single figure for the table would
overstate it at the top and understate it in the middle, where the
retention decision is made. At 50% over 500 replicates it is about 2.2
percentage points. `near_threshold` marks a candidate within two errors
of the cutoff, whose retention a rerun with other seeds could reverse. A
near-threshold candidate is not a weak risk factor; it is one whose
selection is unstable, which is a different claim.

**`RETAIN_PCT` is a reporting decision.** The entry and stay levels
decided what each replicate selected; neither says how often a candidate
must survive to be carried forward. 50% is the usual cutoff, and the
report applies whatever the study sets. The base model, the terms every
replicate carries by construction such as the intercept, is left out of
every frequency, since reporting it at 100% would invite reading it as
the screen’s surest finding.

**The two failures that look healthy stop the render.** A screen that
selected nothing has every replicate counted a success and a frequency
table that reads as no risk factors; the usual causes are
`select = "none"`, an entry level far too strict for the pool, or a
`base_params` that names the whole model. A bootstrap that resampled
nothing returns the same fit every time, so the first free base
parameter has a standard deviation of exactly zero and every frequency
reads 100%. `boot_health()` reports both, and the report stops on either
rather than leaving them as a table cell.

**The frequencies are conditional on estimability.** Either way, they
describe the replicates on which the model could be fitted, and more
than 5% failed draws is flagged in the health table. The two engines
differ in what a failure costs. In `bl`, `br` and `bc`, `boot_select()`
redraws a replicate whose fit fails, as `%bootreg` redraws on its return
code, and warns above 5%; a cap of ten draws per replicate wanted, in
all, stops a model that fails everywhere, where `%bootreg` would loop
forever. In `bh`, TemporalHazard’s `hzr_bootstrap()` counts a failed
replicate in `n_failed` and does not redraw it, and the runner saves
only the fits that succeeded. A 20-replicate chunk with two failures
holds 18, so a pool with failures falls short of `EXPECT_BOOT` and the
report marks it provisional.

**The frequencies are conditional on the pool.** Every candidate
competes with the others for a place in each replicate’s model, so
adding or removing candidates moves everyone’s frequency. On the study
`bl` came from, rerunning with 226 candidates instead of 189 moved one
variable from 26.6% to 95.2% and another from 93.8% to 20.2%, with the
same data and the same seeds. Quote a frequency with the pool it came
from.

**Screen every form; group only when reading.** A pool that keeps
`zexp`, `ln_zexp` and `in_zexp` splits the replicates among them, so
each form’s own frequency understates the concept’s, as the toy’s age
does: 57.5% and 40.0% for the forms, 95.0% for the concept. Pruning the
forms before screening is not the cure: on the hazard study this
template family came from, 16 of the 57 forms pruning removed correlated
with the form kept at \|r\| \< 0.9, and `in_zexp`, which is `1/zexp`,
correlated with `zexp` at only -0.195 in a cohort where `zexp` spans a
4000-fold range; how weakly a value and its reciprocal correlate depends
on how the value is distributed, and the two give a model different
shapes. That study’s published model uses `zexp` and `in_zexp` together.
The report reads the forms three ways: by name (the Concepts section,
from the naming convention’s affixes), by declaration (`CLUSTERS`, the
clinician’s grouping, such as creatinine, GFR and dialysis as Renal,
which share no stem) and by the data (`COLLINEAR_R`). A name says two
variables are related, a declaration that a clinician treats them as one
thing, and a correlation that the pool cannot tell them apart.

**A collinear pair is not a license to prune.** It says two candidates
are indistinguishable in this cohort at this threshold, not that the
concepts are one. `pool_collinear_pairs()` sees numeric, non-constant
columns only, so a binary coded as a factor is invisible to it. The
correlations are computed from the rows read at render time; when those
are not the rows the screen ran on, the report warns, since only that
table is then stale.

**The summary table follows `%sumboot`.** N is the replicates that kept
the candidate and PCT that as a percent of all of them. MIN, MAX, MEAN
and STD summarize its coefficient over the replicates that kept it, so a
coefficient that changes sign, or a STD as large as its MEAN, marks a
term the screen took for different reasons in different replicates.
`%sumboot` also printed the model’s log-likelihood, which the R screen
does not record per replicate.

**The cluster table follows `%cluster`.** For each declared cluster, it
counts the replicates that kept none of its members, one, two and so on.
`pctclust`, on each cluster’s first row, is the percent that kept at
least one, the cluster’s own frequency: SAS printed it only on the none
row, so a cluster every replicate reached showed a blank, and here reads
100.

## bl: logistic, and what it carries forward

`bl` is the first step of the propensity matching path. Its Carried
forward section lists every candidate retained at `RETAIN_PCT` that
belongs to no declared cluster, the members `CARRY` chooses for each
cluster, and the variables `FORCE` carries regardless, and saves the
list as `bl-selection.rds`. The `mi` and `lm-propensity_binary` jobs in
the same set print it beside the columns they impute and model. The list
informs those jobs and does not set them: each fits what its own study
choices name, and its report says where the two differ. The screen says
how often a replicate kept any of a cluster’s forms, not which form the
model should carry, so `CARRY` is the study’s choice, and a cluster the
screen kept that `CARRY` leaves out is named in a warning when the
report renders. A member chosen from a cluster can sit below the cutoff
on its own; its reason then gives the cluster’s frequency, which is what
carried it.

## br: linear

`br` and the `rm` model job are **parallel analyses, not a pipeline**,
as `%bootreg` and the model job were in SAS: do not describe its
retained set as what `rm` fits. A linear screen’s frequencies depend on
the outcome’s transform, not its units: a p-value is unchanged when the
outcome is rescaled, but the log of an outcome changes the residuals and
the linearity the tests see. A screen on a raw outcome and one on its
log are different screens.

## bc: Cox

The taxonomy has no Cox-model prefix (`cm` is Cox *matching*), so `bc`
names no companion, and whatever job fits the final model is a parallel
analysis, not a downstream step. A Cox model has no intercept, so the
base model is whatever the runner names in `BASE`; `boot_bag()` refuses
`"(Intercept)"` copied from a logistic runner, which would exclude
nothing. Neither `boot_select()` nor `fit_cox()` can force a term into a
Cox model, so the runner names one screened candidate, `age` by default,
as `BASE`: the stepwise fit still chooses it or drops it, but it leaves
every frequency table, and the standard-deviation check watches it. Pick
a candidate whose frequency you do not need. With `BASE` empty, the
check reports `NA` and is not running.

## bh: the multiphase hazard screen

`bh` is a step of the hazard workflow: `ac`, `hz`, then `hm`’s first
pass on the mean-imputed data with its selection runner; then `bh` on
the same data and `hz`’s phase shapes; then `hm`’s check pass on the
covariates the analyst chose with this ranking in hand; then multiple
imputation and `hm`’s final pass. The ranking informs that choice and
does not make it: do not describe the retained set as the model `hm`
fits unless `hm`’s `COVARIATES` are that set.

Each candidate is offered to each phase, and terms are named
`<phase>.<variable>`, so `PHASE_OF` splits a term at its first dot and
every table carries a phase column. The phase shapes are held at `hz`’s
estimates, and only the covariates are selected. `CLUSTERS` is empty by
default, because a cluster may name only terms some replicate carried;
declare them, as `<phase>.<variable>`, once the frequency table shows
which appeared. A `bh` screen that selected nothing is usually a formula
that did not survive `hzr_bootstrap()`’s rewrite for each replicate: the
refit errors, the error is caught, and the step reports nothing accepted
with `n_failed = 0`.

## Where R and SAS differ

- **`fraction`** is applied. `%bootreg` documents `fraction=` but always
  draws the whole cohort; `fraction = 1`, the default, matches it.
- **Interactions.** `fit_logistic()` and `fit_cox()` drop terms by a
  Wald test that does not respect marginality, so a screen can keep an
  interaction without its main effects, which `PROC LOGISTIC`’s default
  `HIERARCHY=SINGLE` would not allow. `fit_linear()` respects it.
- **Cox entry.** `PROC PHREG` enters a term on its score chi-square.
  `fit_cox()` enters a term on the likelihood-ratio test and removes one
  on the Wald test, a choice of the package; the two entry tests agree
  in large samples.
- **A model that fails everywhere** stops `boot_select()` after ten
  draws per replicate wanted, where `%bootreg` loops forever.
- **No log-likelihood** is kept per replicate, so the summary table has
  no `-2 Log L` row.

## Reading a new screen

1.  The callout at the top: a provisional pool is a draft.
2.  The data and provenance: the rows, the entry and stay levels, the
    replicates and the seeds.
3.  The candidates never screened, before any frequency is read.
4.  The health table: failures, and that the screen selected something.
5.  The frequencies with their errors and near-threshold flags, then the
    retained set.
6.  Concepts and clusters: a concept or cluster reliable where its forms
    are not.
7.  In `bl`, the carried-forward list, and any warning naming a cluster
    `CARRY` leaves out.
8.  The figure, for the candidates whose error bar crosses the cutoff.

## The settings

Read from the templates when this site was built, so the defaults here
are the ones that ship. The runners’ settings (`POOL`, `N_REP`, `SLE`,
`SLS`, `SEED`) are in each runner, described above.

### bl

| Setting | Default | About |
|:---|:---|:---|
| `EXPECT_BOOT` | `1000` | %bootreg(resampl=) – valid models wanted |
| `BOOT_PREFIX` | `"bl"` | The file-name prefix your runner wrote its screen under. |
| `WHERE`, `ID`, `KEY` | `NULL`, `NULL`, `NULL` | The bag’s recorded selection is used; set any of these only to confirm it. |
| `RETAIN_PCT` | `50` | From YOUR .sas %bootreg call. Its documented defaults are resampl=1000, sle=0.10, sls=0.05, but real jobs override them – and the entry and stay levels decide what each replicate selected, so a report quoting the defaults when the run used something else is describing a different screen. |
| `PHASE_OF` | `NULL` | A logistic screen has no phases: a candidate is offered once, so one term is one screening decision and there is nothing to split a term name on. |
| `CLUSTERS` | `list( Age = c("age", "ln_age") )` | Concept groups to report. |
| `CARRY` | [`list()`](https://rdrr.io/r/base/list.html) | What goes forward to the imputation (mi) and the propensity model (lm-propensity_binary). |
| `FORCE` | [`character()`](https://rdrr.io/r/base/character.html) | Variables carried forward whatever the screen did: the common demographics and anything the group always considers, such as “female”. |
| `COLLINEAR_R` | `0.99` | Correlation cutoff for near-duplicate candidates. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |

### br

| Setting | Default | About |
|:---|:---|:---|
| `EXPECT_BOOT` | `1000` | %bootreg(resampl=) – valid models wanted |
| `BOOT_PREFIX` | `"br"` | The file-name prefix your runner wrote its screen under. |
| `WHERE`, `ID`, `KEY` | `NULL`, `NULL`, `NULL` | The bag’s recorded selection is used; set any of these only to confirm it. |
| `RETAIN_PCT` | `50` | From YOUR .sas %bootreg call. Its documented defaults are resampl=1000, sle=0.10, sls=0.05, but real jobs override them – and the entry and stay levels decide what each replicate selected, so a report quoting the defaults when the run used something else is describing a different screen. |
| `PHASE_OF` | `NULL` | A linear screen has no phases: a candidate is offered once, so one term is one screening decision and there is nothing to split a term name on. |
| `CLUSTERS` | `list( Age = c("age", "ln_age") )` | Concept groups to report. |
| `COLLINEAR_R` | `0.99` | Correlation cutoff for near-duplicate candidates. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |

### bc

| Setting | Default | About |
|:---|:---|:---|
| `EXPECT_BOOT` | `1000` | %bootreg(resampl=) – valid models wanted |
| `BOOT_PREFIX` | `"bc"` | The file-name prefix your runner wrote its screen under. |
| `WHERE`, `ID`, `KEY` | `NULL`, `NULL`, `NULL` | The bag’s recorded selection is used; set any of these only to confirm it. |
| `RETAIN_PCT` | `50` | From YOUR .sas %bootreg call. Its documented defaults are resampl=1000, sle=0.10, sls=0.05, but real jobs override them – and the entry and stay levels decide what each replicate selected, so a report quoting the defaults when the run used something else is describing a different screen. |
| `PHASE_OF` | `NULL` | A Cox screen has no phases: a candidate is offered once, so one term is one screening decision and there is nothing to split a term name on. |
| `CLUSTERS` | `list( Age = c("age", "ln_age") )` | Concept groups to report. |
| `COLLINEAR_R` | `0.99` | Correlation cutoff for near-duplicate candidates. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |

### bh

| Setting | Default | About |
|:---|:---|:---|
| `EXPECT_CHUNKS` | `25` | How many chunks you launched |
| `EXPECT_BOOT` | `500` | %hazboot(resampl=) – total replicates wanted |
| `BOOT_PREFIX` | `"bh"` | The file-name prefix your runner wrote its chunks under. |
| `WHERE`, `ID`, `KEY` | `NULL`, `NULL`, `NULL` | The bag’s recorded selection is used; set any of these only to confirm it. |
| `RETAIN_PCT` | `50` | From YOUR .sas %hazboot call. The two studies this template was extracted from disagree – 500/0.07/0.05 and 1000/0.12/0.1 – so there is no default here to fall back on. |
| `PHASE_OF` | `function(term) sub("[.].*$", "", term)` | How a term’s name splits into phase and variable. Terms are named `<phase>.<variable>`, so one variable offered to two phases is two independent screening decisions and must not be pooled into one row. |
| `CLUSTERS` | [`list()`](https://rdrr.io/r/base/list.html) | Concept groups to report. Empty by default, because a cluster may name only terms some replicate carried, and which rare terms a small run reaches cannot be known in advance. |
| `COLLINEAR_R` | `0.99` | Correlation cutoff for near-duplicate candidates. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |
