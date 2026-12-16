# Multivariable hazard model

# Multivariable hazard model

Published

2026-12-16 10:23

An `hm` job builds the risk-factor model **on top of** the shape
parameters the `hz` job fitted. The shapes are not re-derived here; they
are read. Patient-level predictions from this model are an `hs` job and
the bootstrap of this screen is `bh`; neither belongs here, and **nor
does SAS parity**, which is a job of its own.

**The two jobs split the work.** `hz` chooses the shape, holding one
fixed only at a canonical value: `nu` or `m` at -1, 0 or 1, `eta` at 1.
This job holds each shape at the estimate `hz` reached, whatever number
that is, and spends its fits on the covariates: which transform of each
candidate enters, and whether it is significant.

⚠️ **Before you render this job, run its selection runner.** `add_job()`
wrote `hm.<subject>.<type>.runner.R` beside this file. The order is:

1.  `ac`, then `hz`, which saves the `hz.rds` this job and its runner
    read.
2.  The runner, which screens the candidates and saves
    `hm-selection.rds`. It is a long run: start it with `submit_job()`
    and wait for it to finish. On Windows, where `submit_job()` cannot
    start a runner, run `Rscript <folder>/hm.<subject>.<type>.runner.R`
    from a terminal at the study root and leave that window open until
    it finishes. The runner’s opening comments give both commands in
    full.
3.  This job’s first pass, `PASS <- "first"`, on the mean-imputed data.
4.  `bh`, the bootstrap of the screen, on the same mean-imputed data and
    `hz`’s shapes. It ranks the candidates by how often the screen
    selects them.
5.  This job’s check pass, `PASS <- "check"`, with `COVARIATES` revised
    against `bh`’s ranking: forced in, left out, or kept. This step can
    repeat.
6.  Multiple imputation, then this job’s final pass, `PASS <- "final"`,
    on the imputed data: the `hm.rds` that the `hs` jobs read. Each pass
    saves its own file, so none overwrites another.

The mean-imputed data is `imputed_mean`, which an `mi` job writes with
`METHOD <- "mean"` before `hz` runs. This job reads the dataset `hz`
fitted, so `hz` names `imputed_mean` as its `DATASET`, and the first and
check passes follow. `ac` reads the built data it was made from. The
Cohort section says which data each pass fits. The final pass fits the
model to each copy of the multiply imputed data, `imputed_mi`, which an
`mi` job writes with `METHOD <- "mice"` or `"rf"`, and pools the fits by
Rubin’s rules: the Pooling section says how.

Rendering before the runner has finished does not stop: the Selection
section reports “not run” and the rest of the report is built without
it, so render again once the runner is done. The check pass reads `bh`’s
ranking, `bh-ranking.rds`, and prints it beside the covariates it fits;
the analyst chooses `COVARIATES`, and the ranking does not.

Code

``` r
SUBJECT <- "dead"
TYPE    <- "hz"
.in <- knitr::current_input(dir = TRUE)
.provenance_artifacts <- list()
suppressPackageStartupMessages({
  library(TemporalHazard)
  library(hvtiRutilities)
})
# numDeriv is a Suggests of TemporalHazard, not a hard dependency. Without it,
# interval- or left-censored multiphase fits SILENTLY produce no standard
# errors: the fit succeeds, `converged` is TRUE, and vcov() is simply absent.
# A model with forty covariates and no standard errors is not a smaller result,
# it is a different one -- so this is a hard stop.
if (!requireNamespace("numDeriv", quietly = TRUE)) {
  stop("numDeriv is not installed. Interval-censored multiphase fits will ",
       "produce no standard errors, and will not tell you so. Install it ",
       "before reading anything below.", call. = FALSE)
}
# The study root is the nearest directory above this file holding _study.yml,
# so the job renders the same from the Render button, quarto render, or
# render_job(), at any depth, with no path in this document to edit.
# Without the guard in .job_setup(), an unedited job renders green over a
# meaningless analysis. In THIS file the danger is sharper than a wrong number:
# the unedited entry and stay levels are `hzr_stepwise()`'s defaults, which are
# LOOSER than the SAS job's, so an unedited screen admits variables the job
# being reproduced rejected -- and reports them as risk factors, in a table that
# looks exactly like a result.
# To render a job you have not finished, leave a chunk out with the chunk
# option skip, giving the reason in quotes, or call hvtiRtemplates::stop_here()
# in a chunk to leave out everything below it. A draft lists each one in a
# callout; a final render refuses them, as it refuses an unresolved marker.
# ?stop_here has more.
.job <- hvtiRtemplates:::.job_setup(SUBJECT, TYPE, envir = environment())
.root <- .job$root
set_path <- .job$set_path
.provenance_data <- list()
# The figures draw with hvtiPlotR. Checked here, before the fit, so a missing
# package stops the render at once rather than after the fit and before the save.
if (!requireNamespace("hvtiPlotR", quietly = TRUE)) stop("This job needs hvtiPlotR for its figures.", call. = FALSE)
# Saves a figure as <name>.png and .pdf in this set's graphs/ folder,
# under the SAVE_FIGURES and FIGURES study choices.
save_figure <- function(plot, name, width = 6, height = 4, kind = "graphs", linked = FALSE) {
  hvtiRtemplates:::.save_figure(plot, set_path(kind, paste0(name, ".png")), width, height,
                                SAVE_FIGURES, FIGURES, linked)
}
# `hm` reads the `hz` fit through set_path() and writes its own model back, both by
# set, so a model can never be filed against a different set than the shapes it
# was built on. The write is in the `save` chunk at the foot of this file.
# The draft banners, if any, and the box under the title, after all the code above.
.job$notice
```

**final** · data: see About this run · rendered by gallery on gallery ·
hvtiRtemplates 1.7.6

## Study choices

Edit these values for this study before rendering.

Code

``` r
# The data, rows, identifier, time and event of the hz fit this model builds
# on. NULL takes the value hz used; set it only to confirm it. A value set here
# that differs from hz's stops the job rather than fit another cohort.
DATASET <- NULL
ANALYSIS_SET <- NULL
WHERE <- NULL
ID <- NULL
KEY <- NULL
TIME <- NULL
EVENT <- NULL

# No expected counts here: they are typed once, in the hz job, and hz.rds
# carries them. The cohort chunk checks this job's rows against them.

# Which pass of the hm workflow this render is. "first" is the first pass, with
# the selection runner's screen; "check" is the model after bh, with COVARIATES
# revised against bh's ranking, and can repeat; "final" is the model the hs jobs
# read. Each pass saves its own file, hm-first.rds, hm-check.rds or
# hm.rds, so a later pass never overwrites an earlier one, and only "final"
# writes the hm.rds downstream jobs read. A new job starts at the first pass.
PASS <- "first"

# The multiply imputed data the final pass pools: the M copies an `mi` job with
# METHOD "mice" or "rf" registers, stacked and numbered in `.imp`. The first and
# check passes do not read it. NULL pools nothing: the final model is then the
# reported stage fit on hz's data, which suits a cohort with no missing values in
# the model, and start/stop rows, which the pool cannot take.
IMPUTED <- "imputed_mi"

# MIGRATE-BEGIN: hm-sas
# Demo: SAS job and macro holding covariate blocks. NULL for a study with no
# SAS job, which then lists COVARIATES per phase in the edit-covariates chunk.
SAS_JOB   <- c("analyses", "hm.dead.sas")

SAS_MACRO <- "^\\s*%macro\\s+model\\s*;"
# MIGRATE-END: hm-sas

# Phase shape and scale parameters.
# MIGRATE-BEGIN: hm-shape
# Demo: phase shape and scale parameter names.
SHAPE_PARAMS <- c("early.log_mu", "early.log_t_half", "early.nu", "early.m",
                  "late.log_mu", "late.log_tau", "late.gamma", "late.alpha",
                  "late.eta")
# MIGRATE-END: hm-shape

# Selection levels and maximum number of steps.
# MIGRATE-BEGIN: hm-selection
# Demo: selection settings from the SAS job.
SLENTRY   <- 0.1     # SAS sle=

SLSTAY    <- 0.07    # SAS sls=

MAX_STEPS <- 50      # SAS maxsteps=
# MIGRATE-END: hm-selection

# Calibration horizon.
# MIGRATE-BEGIN: hm-deciles
# Demo: calibration horizon.
DECILE_TIME <- 10
# MIGRATE-END: hm-deciles

# Optional: the variables the final model is checked against, as a SAS job's
# %check step scored them (selection forward with maxsteps=0, the model's
# variables forced in with /I). One entry per phase, as COVARIATES, e.g.
# list(early = c("age", "hx_chf"), late = c("age", "creat_pr")). NULL offers
# every other column of the cohort to every phase, the screen for anything the
# model missed. A variable already in a phase is not scored in that phase.
CANDIDATES <- NULL

# Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher);
# options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package.
# SAVE_FIGURES <- FALSE saves none; FIGURES keeps only the figures whose names
# start with one of its entries, e.g. FIGURES <- c("hm-calibration").
SAVE_FIGURES <- TRUE
FIGURES <- NULL
```

Code

``` r
.pass_file <- hvtiRtemplates:::.hm_pass_file(PASS)
cat("::: {.callout-note}\n## This render is ", hvtiRtemplates:::.hm_passes[[PASS]], " (`PASS <- \"", PASS, "\"`)\n\n",
    "It saves `", .pass_file, "`.",
    if (PASS == "final") " The `hs` jobs read it." else
      " The `hs` jobs read only the final pass's `hm.rds`, which this render leaves alone.",
    if (PASS == "check") " It prints `bh`'s ranking beside the covariates it fits." else "",
    if (PASS == "first") " The Selection section prints the selection runner's screen." else
      " The selection runner's screen belongs to the first pass, so the Selection section says so and prints nothing.",
    "\n:::\n", sep = "")
```

NoteThis render is the first pass (`PASS <- "first"`)

It saves `hm-first.rds`. The `hs` jobs read only the final pass’s
`hm.rds`, which this render leaves alone. The Selection section prints
the selection runner’s screen.

## Cohort

Code

``` r
# The checksum of every dataset in manifest.yaml is checked before anything is
# read, so a result can name the data that produced it. It stops on a mismatch.
hvtiRutilities::verify_manifest(file.path(.root, "manifest.yaml"))
.cfg <- study_config(start = .root, require_data = hvtiRtemplates:::.needs_study_dataset(DATASET, ANALYSIS_SET))
# The shape values come from the companion hz job, NOT from a literal. This is
# what "builds on the HZ fit" means concretely: SAS holds the shapes with
# `fixthalf fixnu fixm fixeta` while it screens covariates. A held shape here is
# an estimate, not a canonical value: the SAS reference jobs hold nu = 1.438631,
# m = -2.15596 and eta = 0.716051. Nothing here or in TemporalHazard refuses one.
.hz_read <- hvtiRtemplates:::.read_handoff(
  set_path("estimates", "hz.rds"), "hazard-shape-model", .cfg, "the hz job"
)
hz_art <- .hz_read$value
.provenance_data <- c(.hz_read$lineage$data, .provenance_data)
.provenance_artifacts <- c(.hz_read$lineage$artifacts, list(.hz_read$record))
```

Code

``` r
.up <- hvtiRtemplates:::.read_upstream_job_data(
  .cfg, .hz_read$lineage,
  list(dataset = DATASET, analysis_set = ANALYSIS_SET, where = WHERE, id = ID, key = KEY,
       time = TIME, event = EVENT),
  source = "hz.rds"
)
job_data <- .up$job_data
d <- job_data$data
TIME <- .up$selection$time
EVENT <- .up$selection$event
# NULL unless hz was fitted on start/stop rows, when it names the segment start.
START <- .up$selection$start
# NULL unless hz weighted its events by the SAS job's WEIGHT, as PROC HAZARD does;
# this job weights them the same way, so the screen and the fit stay on hz's model.
WEIGHT <- .up$selection$weight
# A case-weighted hz (CASE_WEIGHT) describes a weighted comparison, not the
# cohort a risk model is fitted to, so hm does not build on it.
if (!is.null(.up$selection$case_weight)) {
  stop("hz.rds was fitted with CASE_WEIGHT (\"", .up$selection$case_weight, "\"), a weighted comparison's hazard. ",
       "Fit hm on an unweighted hz: scaffold a second hz job without CASE_WEIGHT for the risk model.", call. = FALSE)
}
# Start/stop calibration needs an hzr_deciles() that subtracts H(start).
hvtiRtemplates:::.check_start_engine(START)
.provenance_data <- c(if (exists(".provenance_data")) .provenance_data else list(), list(job_data$provenance),
                      if (!is.null(job_data$provenance_join)) list(job_data$provenance_join))
knitr::kable(job_data$record, col.names = c("Data", ""))
```

| Data |  |
|:---|:---|
| Source | dataset `imputed_mean` (imputed_mean_20261216.parquet) |
| Rows read | 800 |
| ID | `patient_id` |
| Identifiers dropped | none |
| Rows kept | 800 rows on 800 patients |

Table 1: The data this job read, as hz read it

Code

``` r
# The data this pass fits, against the data the hm workflow means it to fit.
cat(hvtiRtemplates:::.hm_pass_dataset(PASS, .up$selection$dataset, IMPUTED))
```

NoteThis pass fits `imputed_mean`

The mean-imputed data the `mi` job wrote, as the hz job fitted it. bh
resamples the same data.

Code

``` r
# The counts hz.rds records, from hz's EXPECTED; a mismatch names both.
cc <- hvtiRtemplates:::.check_upstream_cohort(d, .hz_read$lineage, event = EVENT, time = TIME, source = "hz.rds")

knitr::kable(data.frame(
  quantity = c("n_analysable", "n_events", "n_censored"),
  n        = c(cc$n, cc$n_events, cc$n_censored)
))
# hz fitted an event at a time of zero on (0, one day], and so does this job: its
# fit is hz's model with covariates, on the same response. hz.rds records the day.
# When hz's ZERO_EVENT_TIME moved those events to a time of their own and fitted
# them as exact events, this job moves them to the same time, and they are then
# no longer at zero. A choice hz did not record leaves them where they are.
.censoring <- hz_art$censoring
.n_moved <- if (is.null(.censoring$zero_event_time)) 0L else sum(hvtiRtemplates:::.zero_time_events(d, TIME, EVENT))
d <- hvtiRtemplates:::.apply_zero_event_time(d, TIME, EVENT, .censoring$zero_event_time)
if (.n_moved > 0) {
  warning(.n_moved, " event(s) at a ", TIME, " of exactly zero are moved to ", format(.censoring$zero_event_time, digits = 4),
          " and fitted as exact events there, as the hz job's ZERO_EVENT_TIME moved them.", call. = FALSE)
}
.n_zero <- sum(hvtiRtemplates:::.zero_time_events(d, TIME, EVENT))
# This job rebuilds its response from TIME and EVENT, and can rebuild an interval
# only for an event at time zero. An hz fit with any other interval-censored row
# used Shape B, whose bounds are not in TIME and EVENT: a fit here would be on a
# different response, and would converge without saying so. Fewer interval rows
# than events at zero means hz fitted some of them another way, by moving them in
# its own data or before it recorded how it fits them: a fit here would differ too.
.hz_status <- hz_art$deterministic$data$status
.n_interval <- sum(.hz_status == 2, na.rm = TRUE)
if (.n_interval > .n_zero) {
  stop("hz fitted ", .n_interval, " interval-censored row(s), and this job can rebuild ", .n_zero, " from ", TIME,
       " and ", EVENT, ", the events at a time of zero. hz used Shape B, which this template does not carry ",
       "forward: it fits Surv(", TIME, ", ", EVENT, ") and would fit a different response.", call. = FALSE)
}
if (.n_zero > 0) {
  if (is.null(.censoring)) {
    stop("The data have events at a ", TIME, " of zero, and hz.rds does not record how hz fitted them. ",
         "Render the hz job again with this version of hvtiRtemplates, then this one.", call. = FALSE)
  }
  if (.n_interval < .n_zero) {
    stop("The data have ", .n_zero, " event(s) at a ", TIME, " of zero, and hz fitted ", .n_zero - .n_interval,
         " of them as something other than an interval on (0, one day]: it moved them in its own data. Set hz's ",
         "ZERO_EVENT_TIME rather than editing the data, render the hz job again, then this one.", call. = FALSE)
  }
  hvtiRtemplates:::.zero_time_warning(.n_zero, TIME, .censoring$one_day)
}
```

| quantity     |   n |
|:-------------|----:|
| n_analysable | 800 |
| n_events     | 445 |
| n_censored   | 355 |

Table 2: Analysable patients, events and censored patients

Code

``` r
# unnumbered: its child chunk carries its own label and caption
# When EVENT is not death, why each censored patient was censored, from the
# DEATH and DEATH_TIME the hz job named. Nothing when EVENT is death, or when
# hz.rds predates the record.
.death_cens <- if (!is.null(.censoring)) {
  hvtiRtemplates:::.death_censoring(d, TIME, EVENT, .censoring$death, .censoring$death_time, .censoring$one_day)
}
if (!is.null(.death_cens)) {
  .fence <- strrep("`", 3)
  cat(knitr::knit_child(text = c(
    paste0(.fence, "{r}"), "#| label: tbl-death-censoring",
    paste0("#| tbl-cap: ", encodeString(paste0("Why the patients censored for ", EVENT, " were censored"), quote = "\"")),
    "knitr::kable(.death_cens)", .fence
  ), envir = environment(), quiet = TRUE), sep = "\n")
}
```

A rendered report is itself evidence the gate passed. Report the counts
anyway — a gate that passes silently tells the reader nothing about what
it passed on.

**A 0/1 column may arrive as `logical` or as a factor.** `Surv()`
accepts a logical status, so the event flag is used as it is read, and
this job does not coerce it. The covariates are where the type changes
the model rather than erroring: `covariates_to_numeric()` below turns a
factor whose levels are all numeric into a numeric column, so it enters
linearly as it does in the SAS job. The covariate audit that follows
records what it did to each one.

## Covariates

The covariate blocks are **read out of the SAS job**, not transcribed. A
transcribed list drifts from the job it claims to reproduce and nothing
catches it. Only the names are taken: the `name=value` coefficients in a
block are the *other* study’s answers and must not be inherited by a
copy of it.

Code

``` r
# your time, event and interval-censoring variables -- SAS `time`,
# `event`, and the flag named by `icensor X=`.

# the SAS job to read the candidate blocks from, and the macro inside it
# that holds the model. Naming the MACRO matters: a job commonly defines
# several, and they do not agree.
#
# ⚠️ A macro can be defined and never invoked. One real job carries a `%final`
# whose variable list is another study's variables entirely, pasted in and left
# there; the `.lst` shows only the macro that ran. Read the `.sas` and check
# which macro is actually called before naming it here.
```

Code

``` r
# The covariates offered to each phase, one entry per phase of the hz fit and
# named as it names them. A SAS hazard model offers candidates per phase and the
# blocks need not be identical, so a covariate is estimated only in the phases
# whose entry names it.
#
# MIGRATE-BEGIN: hm-covariates-note
# Demo: where the lists come from. With SAS_JOB set they are read from that
# MIGRATE-END: hm-covariates-note
# job's phase blocks, by the markers below. A study with no SAS job sets
# SAS_JOB <- NULL above and lists them here, in place of the read:
#   COVARIATES <- list(early = c("age", "hx_chf"), late = c("age", "creat_pr"))
sas_lines <- if (!is.null(SAS_JOB)) readLines(do.call(sas_path, as.list(SAS_JOB)), warn = FALSE)
COVARIATES <- if (!is.null(sas_lines)) list(
  early = sas_variable_block(sas_lines, "^\\s*early\\s*$", after = SAS_MACRO,
                             what = "early covariate block"),
  late  = sas_variable_block(sas_lines, "^\\s*late\\s*$",  after = SAS_MACRO,
                             what = "late covariate block")
)
if (!is.list(COVARIATES) || !length(COVARIATES)) {
  stop("No covariates to offer. Set SAS_JOB to the SAS job holding the phase blocks, or list COVARIATES ",
       "per phase in the edit-covariates chunk.", call. = FALSE)
}
```

Code

``` r
knitr::kable(data.frame(
  phase     = names(COVARIATES),
  n         = vapply(COVARIATES, length, integer(1)),
  variables = vapply(COVARIATES, paste, character(1), collapse = ", "),
  source    = if (is.null(SAS_JOB)) "listed in this job" else paste0("SAS job ", SAS_JOB[[length(SAS_JOB)]]),
  row.names = NULL
))
```

| phase |   n | variables                | source              |
|:------|----:|:-------------------------|:--------------------|
| early |   3 | age, creat_pr, hx_chf    | SAS job hm.dead.sas |
| late  |   4 | age, hx_chf, lvef, hx_dm | SAS job hm.dead.sas |

Table 3: Number and names of the covariates in each phase, and where the
lists came from

### What these columns are, before they become covariates

`vars.sas`, called as `%vars(missing=1, impute=1)`, fills a column’s
missing values with the column mean and adds a paired `ms_*` flag
marking the rows it filled. In R the `mi` job does the same in
`imputed_mean`, with an `ms_*` column beside each variable it filled.
Those `ms_*` flags are themselves covariates here. It also means a
yes/no variable can show a third value: 0, 1, or the mean. One real
column reads `0.714`, the share of the cohort with hypertension, not any
one patient’s status. That is expected, not a data error.

What changes in R is how these columns are read. In SAS they are numbers
and enter the model as numbers. R can read them as factors instead, and
it treats a factor as a set of categories (R calls this dummy-coding).
That turns “this value was imputed” into its own category with its own
coefficient, which is a different model from the SAS one, and nothing in
the output would say so. The chunk below converts the model’s columns
back to plain numbers, so the fit matches the SAS job.

Code

``` r
# `action` is what was done; a star marks what covariates_to_numeric() below did
# without being asked. `next_step` is what should happen: None, Check (look, the
# rule cannot tell) or Remove (it cannot be a covariate).
audit <- hvtiRtemplates:::.audit_next_step(covariate_audit(d, unlist(COVARIATES)), d,
                                           response = c(START, TIME, EVENT), id = .up$selection$id)
knitr::kable(audit, row.names = FALSE)
# Fail rather than fit a model whose covariates are not what the job specifies.
if (any(grepl("^ERROR", audit$action))) {
  stop("covariate_audit() reports ERROR for: ",
       paste(audit$variable[grepl("^ERROR", audit$action)], collapse = ", "),
       ". Resolve these before fitting.", call. = FALSE)
}

# hazard() cannot take a missing value, and failed on one with "Predictor rows
# must match the length of 'time'", naming neither the column nor why. Stop
# here instead, naming each column and how many rows it is missing.
invisible(hvtiRtemplates:::.missing_cases(d, START = START, TIME = TIME, EVENT = EVENT, COVARIATES = unlist(COVARIATES),
                                          action = "stop"))

# Only the columns the model uses. A hazard() fit keeps a copy of its data,
# which is saved in hm.rds, and `d` also holds the patient identifier.
dd <- covariates_to_numeric(d[unique(c(START, TIME, EVENT, unlist(COVARIATES)))], unlist(COVARIATES))
```

| variable | storage | n_levels | noninteger_levels | action | next_step |
|:---|:---|---:|:---|:---|:---|
| age | numeric | 65 | NA | left as numeric | None: continuous. |
| creat_pr | numeric | 148 | NA | left as numeric | None: continuous. |
| hx_chf | integer | 2 |  | left as numeric | None: two values enter as one contrast, as a two-level factor would. |
| lvef | numeric | 53 | NA | left as numeric | None: continuous. |
| hx_dm | integer | 2 |  | left as numeric | None: two values enter as one contrast, as a two-level factor would. |

Table 4: Covariate storage, the conversion applied (★ automatic) and
what each column needs next

One column can be genuinely categorical, and there a factor is the right
call. The `action` column records what was done to each one, and a ★
marks an action taken automatically. The `next_step` column says what
should happen next: a `Remove` is a column that cannot be a covariate,
such as part of the response or the patient identifier, and a `Check` is
one the rule cannot decide, such as a small whole-number column that may
be a count or a set of categories. Read both before you read any
coefficient.

Code

``` r
# What concept grouping structurally CANNOT catch. Grouping works on
# transformations; two candidates that are the same information under unrelated
# names share no affix relationship and are invisible to it.
#
# `male` and `female` are the case that got through a real screen: exact
# complements, both offered, and 101 of 500 replicates selected BOTH. A design
# holding both is singular, and nothing in the output said so.
#
# Reported from 0.90, not only at 0.99: a model with room for five covariates
# spends one of them on a pair at 0.95 as surely as on a pair at 0.99, and
# neither fit can say which of the two carries the effect.
collinear <- pool_collinear_pairs(dd, unlist(COVARIATES), threshold = 0.90)
collinear$tier <- cut(abs(collinear$r), c(0.90, 0.95, 0.99, Inf), right = FALSE,
                      labels = c("0.90 to 0.95", "0.95 to 0.99", "0.99 or more"))
if (nrow(collinear)) {
  knitr::kable(collinear, row.names = FALSE, digits = 4)
} else {
  knitr::kable(data.frame(result = "no candidate pair reaches |r| = 0.90"))
}
```

| result                                 |
|:---------------------------------------|
| no candidate pair reaches \|r\| = 0.90 |

Table 5: Candidate pairs at \|r\| \>= 0.90, in three tiers

An exact `complement` is a coding duplicate and one of the pair should
simply not be a candidate. A high correlation between genuinely
different measurements is a judgment call about what the model can
identify — make it here, not after reading a coefficient. The `tier`
says how close a pair is. At 0.99 or more the two are one variable as
far as the model can tell. Below that the model can fit both, but the
data say little about how to divide the effect between them, and a
selection that keeps few covariates is the case where that matters most.

## Phases

The `hz` job’s fit, which this model builds on, printed as that job’s
Estimates for Model Parameters: each phase’s rate and shapes on their
natural scale, with `Fixed?` saying whether `hz` held them. Every shape
below enters this model at the value shown, and stage 1 holds it there.

Code

``` r
# hz_art is the hz job's saved fit, read above with the data it was fitted on.
hz_fit <- hz_art$deterministic

# the shape/scale parameter names your phase specification produces.
# Named explicitly so that anything else in coef() is a covariate -- including
# a dummy column, which would otherwise be silently counted as a shape.

# `fixed` is what makes stage 1 stage 1: shapes held, covariates free.
make_phases <- function(hold_shapes) {
  p <- hz_art$phases
  if (!hold_shapes) return(p)
  # Every shape held at hz's estimate. hz saved its phases with their STARTING
  # values, so naming a shape in `fixed` alone would hold the start. The
  # companion selection runner holds them with the same function, so the screen
  # and stage 1 fit the same model.
  hvtiRtemplates:::.hold_hz_shapes(p, coef(hz_fit))
}
knitr::kable(hvtiRtemplates:::.hz_estimates_display(hvtiRtemplates:::.hz_estimates(hz_fit)), align = "lllr",
             row.names = FALSE)
```

| Phase  | Parameter | Fixed? |  Estimate |
|:-------|:----------|:-------|----------:|
| Early: | DELTA     | Yes    |         0 |
|        | THALF     | No     | 0.0214917 |
|        | NU        | No     |  4.011364 |
|        | M         | No     | -0.305412 |
|        | MUE       |        |  0.038614 |
| Late:  | TAU       | Yes    |         1 |
|        | GAMMA     | Yes    |         1 |
|        | ALPHA     | Yes    |         1 |
|        | ETA       | No     | 0.9073644 |
|        | MUL       |        |  0.070299 |

Table 6: Shape parameters inherited from the hz job, as its Estimates
for Model Parameters

## Fitting

### Two stages, and why it is not one

Fitting the shapes and forty covariates together **from a neutral start
lands in the wrong basin, and reports `converged = TRUE` while doing
it.** The stages below mirror what the SAS job itself does: it fixes the
shapes for selection and frees them only for the final fit.

Stage 1 holds the shapes at the `hz` fit and fits the covariates. Stage
2 frees the shapes, starting from stage 1. **The comparison is reported,
not assumed.**

`n_starts > 1` perturbs its restarts randomly, so the fit is not
reproducible without a seed. The RNG state is saved and restored, so
seeding this document does not change random behavior downstream of it.

Code

``` r
old_seed <- if (exists(".Random.seed", .GlobalEnv)) .GlobalEnv$.Random.seed else NULL
set.seed(20260827)   # any fixed value; it must not change between renders

# Each phase carries its own covariates, as the SAS phase blocks do. One
# formula for the model would offer every covariate to every phase, and the
# estimates would then not be comparable with the SAS model this replaces. A
# phase with no entry in COVARIATES is offered none.
# With START, the response is hz's start/stop one, Surv(START, TIME, EVENT).
# The companion selection runner builds the same response, from the same rows.
form <- stats::as.formula(paste0("Surv(", paste(c(START, TIME, EVENT), collapse = ", "), ") ~ 1"))
# Stops on a response that drops the start hz fitted with, or names one it did not.
hvtiRtemplates:::.check_surv_start(form, START, TIME, EVENT)
# No edit here: an event at a time of zero is fitted on (0, one day], as hz fitted
# it (the cohort section says how many). hazard() would drop a time of zero.
.zero <- hvtiRtemplates:::.zero_time_events(dd, TIME, EVENT)
if (any(.zero)) {
  .t <- as.numeric(dd[[TIME]])
  dd$.ic_lo <- ifelse(.zero, 0, .t)
  dd$.ic_hi <- ifelse(.zero, .censoring$one_day, ifelse(as.numeric(dd[[EVENT]]) == 1, .t, NA))
  form <- Surv(.ic_lo, .ic_hi, type = "interval2") ~ 1
}
# Each entry names one phase, once: [[ ]] takes the first of two entries with
# one name and finds nothing in an unnamed list, so either would drop
# covariates without a word.
.names <- names(COVARIATES)
if (is.null(.names) || anyNA(.names) || !all(nzchar(.names)) || anyDuplicated(.names)) {
  stop("Name every COVARIATES entry by its phase, once each, e.g. list(early = c(\"age\"), late = c(\"age\")).",
       call. = FALSE)
}
.unknown <- setdiff(.names, names(hz_art$phases))
if (length(.unknown)) {
  stop("COVARIATES names phases the hz fit does not have: ", paste(.unknown, collapse = ", "),
       ". Its phases are ", paste(names(hz_art$phases), collapse = ", "), ".", call. = FALSE)
}
with_covariates <- function(phases) {
  for (p in names(phases)) {
    rhs <- if (length(COVARIATES[[p]])) paste(COVARIATES[[p]], collapse = " + ") else "1"
    phases[[p]]$formula <- stats::as.formula(paste("~", rhs))
  }
  phases
}

# Demo: conserve = FALSE if the SAS final model carries `noconserve`.
ctl1 <- list(n_starts = 5, maxit = 2000, conserve = FALSE)
ctl2 <- list(n_starts = 1, maxit = 5000, conserve = FALSE)
ph1 <- with_covariates(make_phases(TRUE))
ph2 <- with_covariates(make_phases(FALSE))

# The fits run in an environment holding only what they use. A saved fit keeps
# the environment of its formula and of its call, and hm.rds would then carry
# every object there, `d` and its patient IDs included, whenever these chunks
# run anywhere but the global environment.
# WEIGHT as hz applied it: an event row weighs its WEIGHT, a censored row 1. NULL
# without one. d and dd hold the same rows in the same order.
wts <- hvtiRtemplates:::.sas_event_weights(d, EVENT, WEIGHT)
fit_env <- list2env(list(dd = dd, form = form, ph1 = ph1, ph2 = ph2, ctl1 = ctl1, ctl2 = ctl2, wts = wts),
                    parent = globalenv())
environment(fit_env$form) <- fit_env
# The phase formulas too: each would otherwise keep this chunk's environment.
for (.ph in c("ph1", "ph2")) {
  for (p in names(fit_env[[.ph]])) environment(fit_env[[.ph]][[p]]$formula) <- fit_env
}
local({
  stage1 <- suppressWarnings(
    hazard(form,
           data = dd,
           weights = wts,
           dist = "multiphase",
           phases = ph1,
           fit = TRUE,
           control = ctl1)
  )

  stage2 <- suppressWarnings(
    hazard(form,
           data = dd,
           weights = wts,
           dist = "multiphase",
           phases = ph2,
           theta = stage1$fit$theta,
           fit = TRUE,
           control = ctl2)
  )
}, envir = fit_env)
stage1 <- fit_env$stage1
stage2 <- fit_env$stage2

if (!is.null(old_seed)) .GlobalEnv$.Random.seed <- old_seed
# The final pass fills these in the Pooling section: a fit to each imputation, and their pool.
imputation_fits <- NULL
pool <- NULL
```

Code

``` r
se_of <- function(f) {
  v  <- vcov(f)
  dg <- if (is.matrix(v)) diag(v) else rep(NA_real_, length(coef(f)))
  # A non-positive-definite Hessian can put NEGATIVE numbers on the diagonal.
  # sqrt() of one is NaN, which prints as a blank cell and reads as "not
  # applicable" rather than "this variance is impossible". Make it NA, and
  # count them.
  stats::setNames(sqrt(ifelse(is.finite(dg) & dg >= 0, dg, NA_real_)),
                  names(coef(f)))
}
free_of <- function(f) names(coef(f))[!as.logical(f$fit$fixed_mask)]

stages <- data.frame(
  stage       = c("1: shapes fixed at hz", "2: shapes freed from stage 1"),
  converged   = c(stage1$fit$converged, stage2$fit$converged),
  objective   = c(stage1$fit$objective, stage2$fit$objective),
  # CHARACTER, not numeric: rcond is often ~1e-6 here, and kable's `digits`
  # rounds a numeric column, so two different condition numbers both print as
  # "1e-06" and the comparison this table exists for silently disappears.
  rcond       = format(c(stage1$fit$rcond, stage2$fit$rcond),
                       digits = 3, scientific = TRUE),
  pd          = c(stage1$fit$pd, stage2$fit$pd),
  free_params = c(length(free_of(stage1)), length(free_of(stage2))),
  free_without_se = c(sum(is.na(se_of(stage1)[free_of(stage1)])),
                      sum(is.na(se_of(stage2)[free_of(stage2)])))
)
knitr::kable(stages, digits = 6)
# Named explicitly rather than left to stopifnot(), whose message is the failed
# expression. In a rendered report the reader is not looking at this source,
# and "isTRUE(stage1$fit$converged) is not TRUE" tells them nothing they can
# act on.
```

| stage | converged | objective | rcond | pd | free_params | free_without_se |
|:---|:---|---:|:---|:---|---:|---:|
| 1: shapes fixed at hz | TRUE | -1554.762 | 6.66e-06 | TRUE | 9 | 0 |
| 2: shapes freed from stage 1 | TRUE | -1549.746 | 4.59e-11 | TRUE | 13 | 0 |

Table 7: Convergence and fit of each stage

Code

``` r
failed <- stages$stage[!vapply(list(stage1, stage2),
                               function(f) isTRUE(f$fit$converged), logical(1))]
if (length(failed)) {
  stop("These stages did not converge: ", paste(failed, collapse = "; "),
       ". Every estimate below would be read off a fit that never settled. ",
       "Check the shape parameters inherited from the hz job, and whether the ",
       "covariate set is identifiable on this cohort.", call. = FALSE)
}

cov_names <- setdiff(names(coef(stage1)), SHAPE_PARAMS)
delta <- abs(coef(stage1)[cov_names] - coef(stage2)[cov_names])
knitr::kable(data.frame(
  objective_gain_from_freeing_shapes = stage2$fit$objective - stage1$fit$objective,
  max_abs_covariate_change           = max(delta),
  changed_by_more_than_0.01          = sum(delta > 0.01)
), digits = 6)
```

| objective_gain_from_freeing_shapes | max_abs_covariate_change | changed_by_more_than_0.01 |
|---:|---:|---:|
| 5.015998 | 0.325389 | 4 |

Table 8: Change in the covariate estimates when the shape parameters are
freed

**Read the two tables together before choosing which fit to report.**
Freeing the shapes can gain almost nothing in objective, move no
covariate materially, and still turn `pd` from `TRUE` to `FALSE` while
leaving shape parameters with no standard error — in which case the
shapes were already at their optimum and freeing them buys nothing and
costs the covariance.

Reporting stage 1 in that case is a **deliberate divergence** from the
SAS `%final`, which frees them. It is legitimate when the table above is
the evidence for it. If `free_without_se` is 0 for stage 2 and `pd` is
`TRUE`, prefer stage 2.

**Whichever you report, the render stops below if any of its free
parameters has no standard error**, and names the phase and covariates
involved. A fit without a variance matrix gives `hs` no limits to work
with.

Code

``` r
reported <- stage1   # Demo: stage2 if the table above favors it; the final pass pools the stage named here
```

## Pooling the imputations

The final pass fits the model once to each copy in `IMPUTED`, the data
an `mi` job filled M times, and pools the fits by Rubin’s rules. It is
one model in every copy: the stage `reported` names above, started from
that stage’s estimates. Stage 1 holds the shapes at the `hz` values, so
only covariates and each phase’s mu are pooled; stage 2 frees the
shapes, and they are pooled too. Only the covariates’ filled values
differ between the copies, so the spread of an estimate across them is
the uncertainty the filling adds, and the pooled standard error carries
it. With `IMPUTED <- NULL` nothing is pooled, this section is empty, and
the reported stage fit is the final model.

Each copy must be `hz`’s cohort as `hz` read it: the same patients and
outcome, made from the same registered datasets, and with every value
the `mi` job did not flag as filled equal to `hz`’s. The render stops on
any copy that is not.

The pool is taken on the scale the parameters are estimated on, where
each phase’s mu is a logarithm and each covariate a log hazard ratio.
The pooled model replaces the reported fit above for everything that
follows: the estimates, the calibration, and the `hm.rds` the `hs` jobs
read. The stage fits above are on the data `hz` fitted and serve as the
starting point.

`fmi`, the fraction of missing information, is the share of a
parameter’s variance that the filling contributes. A large one is an
estimate the imputation moves; read it beside the per-imputation table,
where that movement shows.

Code

``` r
if (PASS != "final") {
  cat("Not in this pass: the imputations are pooled by the final pass, `PASS <- \"final\"`.\n\n")
} else if (is.null(IMPUTED)) {
  cat("Nothing is pooled: `IMPUTED` is NULL, so the reported stage fit above is the final model.\n\n")
} else {
  .id <- attr(job_data$record, "selection")$id
  # The imputed data were made from the datasets hz's data came from.
  hvtiRtemplates:::.hm_check_imputed_parents(.cfg, .up$selection$dataset, IMPUTED, .up$selection$join)
  .stack <- hvtiRtemplates::read_job_data(.cfg, dataset = IMPUTED, id_col = .id, key_cols = c(.id, ".imp"),
                                          imputation_col = ".imp")
  .provenance_data <- c(.provenance_data, list(.stack$provenance))
  .covs <- unique(unlist(COVARIATES))
  # Each copy's rows in d's order, checked to be hz's patients with hz's outcome and observed values.
  .copies <- hvtiRtemplates:::.hm_imputations(d, .stack$data, .id, attr(.stack$record, "selection")$imputation,
                                              outcome = c(START, TIME, EVENT, WEIGHT), covariates = .covs)
  cat(hvtiRtemplates:::.hm_imputation_count(length(.copies), attr(.copies, "incomplete")), "\n\n")
  # The model the edit-reported chunk chose, refitted on each copy from that stage's estimates.
  .stage <- hvtiRtemplates:::.hm_pooled_stage(reported, stage1, stage2)
  .start <- if (.stage == "stage1") stage1 else stage2
  old_seed <- if (exists(".Random.seed", .GlobalEnv)) .GlobalEnv$.Random.seed else NULL
  set.seed(20260827)
  # Each fit runs in an environment holding only its own data, as the stage fits do, so a
  # saved fit carries no patient identifier. The response columns are fit_env$dd's.
  imputation_fits <- lapply(.copies, function(copy) {
    env <- new.env(parent = globalenv())
    env$dd <- fit_env$dd
    env$dd[.covs] <- covariates_to_numeric(copy[.covs], .covs)
    env$form <- fit_env$form
    env$phases <- if (.stage == "stage1") fit_env$ph1 else fit_env$ph2
    env$ctl <- if (.stage == "stage1") fit_env$ctl1 else fit_env$ctl2
    env$wts <- fit_env$wts
    env$theta0 <- .start$fit$theta
    environment(env$form) <- env
    for (p in names(env$phases)) environment(env$phases[[p]]$formula) <- env
    local({
      fit <- suppressWarnings(
        hazard(form, data = dd, weights = wts, dist = "multiphase", phases = phases, theta = theta0, fit = TRUE,
               control = ctl)
      )
    }, envir = env)
    env$fit
  })
  if (!is.null(old_seed)) .GlobalEnv$.Random.seed <- old_seed
  hvtiRtemplates:::.hm_check_imputation_fits(imputation_fits)
  # Barnard and Rubin's degrees of freedom, with the complete data's taken as the rows less the free parameters.
  pool <- hvtiRtemplates:::.rubin_pool(imputation_fits,
                                       dfcom = nrow(fit_env$dd) - sum(!as.logical(.start$fit$fixed_mask)))
  reported <- hvtiRtemplates:::.hm_pooled_fit(imputation_fits, pool, .stage)
}
```

Not in this pass: the imputations are pooled by the final pass,
`PASS <- "final"`.

Code

``` r
# unnumbered: each table is a child chunk with its own label and caption, shown only by the final pass
if (PASS == "final" && !is.null(pool)) {
  pooled_table <- pool$table
  pooled_table$p <- hvtiRtemplates:::.format_p(pooled_table$p)
  per_imputation <- hvtiRtemplates:::.hm_imputation_estimates(pool)
  .fence <- strrep("`", 3)
  .child <- function(label, cap, code) {
    cat(knitr::knit_child(text = c(paste0(.fence, "{r}"), paste0("#| label: ", label),
                                   paste0("#| tbl-cap: ", encodeString(cap, quote = "\"")), code, .fence),
                          envir = environment(), quiet = TRUE), sep = "\n")
  }
  .child("tbl-pooled", paste0("Free parameters pooled over ", pool$m, " imputations by Rubin's rules, with ",
                              "Barnard-Rubin degrees of freedom and the fraction of missing information"),
         "knitr::kable(pooled_table, digits = 4, row.names = FALSE)")
  .child("tbl-imputation-estimates", "Each imputation's estimate of each free parameter, beside the pooled one",
         "knitr::kable(per_imputation, digits = 4, row.names = FALSE)")
}
```

Code

``` r
# A fit can degenerate -- a phase runs off, its log_mu heading for -850 -- and
# still report converged = TRUE. It then carries no variance matrix, vcov()
# returns a scalar NA, and the only sign is a TemporalHazard warning the fits
# above suppress. Saved anyway, hm.rds fails far from the cause: hs cannot put
# limits on a prediction from it. So stop here, naming what is involved.
#
# FIXED parameters carry an all-NA row in vcov() by design; only FREE ones are
# checked. A negative variance is as unusable as a missing one.
.v <- vcov(reported)
.free <- names(coef(reported))[!as.logical(reported$fit$fixed_mask)]
.var <- if (is.matrix(.v) && nrow(.v) == length(coef(reported))) {
  stats::setNames(diag(.v), names(coef(reported)))[.free]
} else {
  stats::setNames(rep(NA_real_, length(.free)), .free)
}
.no_se <- .free[!(is.finite(.var) & .var >= 0)]
if (length(.no_se)) {
  .phase <- sub("[.].*$", "", .no_se)
  stop(if (is.matrix(.v)) "The reported fit has no finite standard error for "
       else "The reported fit has no variance matrix, so no standard error for ",
       length(.no_se), " of its ", length(.free), " free parameters. By phase: ",
       paste0(unique(.phase), " (",
              vapply(split(sub("^[^.]*[.]", "", .no_se), factor(.phase, unique(.phase))),
                     paste, character(1), collapse = ", "), ")", collapse = "; "),
       ". Covariates among them: ",
       if (length(setdiff(.no_se, SHAPE_PARAMS))) paste(setdiff(.no_se, SHAPE_PARAMS), collapse = ", ") else "none",
       ". A phase whose log_mu has run off has left the model; check its estimate. Refit with fewer ",
       "candidate covariates in that phase, or with its shapes fixed.",
       call. = FALSE)
}
```

## Estimates

### Model Specifications

The model as PROC HAZARD’s listing states it before the final fit, one
row per shape and rate of each phase, laid out as the `hz` job’s table
of the same name. `Specified` is the `hz` estimate this job takes, and
`Used` the value the reported fit is started from, with a `*` where the
two differ. Stage 1 is given no start: its shapes are held at the `hz`
estimates, and TemporalHazard starts each rate at 0.1, so the rates
carry a `*`. Stage 2 starts from stage 1’s estimates. The final pass
refits the stage it pools on each imputation from that stage’s
estimates, and `Used` shows them. `Estimated?` is `No` for a shape the
reported fit holds at its `hz` value, as SAS’s
`fixthalf fixnu fixm fixeta` do; each phase’s rate is always estimated.
With `conserve = TRUE` in the fit’s control, Conservation of Events also
rescales the rates inside the fit, which TemporalHazard does not report,
so `Used` is the start before that, without the `#` SAS adds. Of
`n_starts` restarts, `Used` is the first, the one not perturbed. The
covariates are not listed here: they appear, each in its phase, in the
Parameter Estimate Summary below.

Code

``` r
# The pooled model is the stage the edit-reported chunk named, refitted on each imputation.
.stage <- if (!is.null(reported$fit$pooled)) reported$fit$pooled$stage else
  hvtiRtemplates:::.hm_pooled_stage(reported, stage1, stage2)
.phases_reported <- if (is.null(reported$fit$phases)) reported$spec$phases else reported$fit$phases
# The start each path hands hazard(): the pool refits from the pooled stage's own estimates
# (fit-imputations), stage 2 from stage 1's (edit-fit), and stage 1, given none, from
# TemporalHazard's assembled start, its shapes held at hz's.
.theta_of <- function(f) stats::setNames(f$fit$theta, names(coef(f)))
.used <- if (!is.null(reported$fit$pooled)) {
  .theta_of(if (.stage == "stage1") stage1 else stage2)
} else if (.stage == "stage2") {
  .theta_of(stage1)
} else {
  hvtiRtemplates:::.hm_model_start(fit_env$ph1)
}
model_spec <- hvtiRtemplates:::.hz_model_spec(.phases_reported, coef(hz_fit), .used)
knitr::kable(hvtiRtemplates:::.hz_model_spec_display(model_spec), align = "llrrllr", row.names = FALSE)
```

| Phase  | Parameter | Specified |      Used | Theta        | Estimated? | Starting Value |
|:-------|:----------|----------:|----------:|:-------------|:-----------|---------------:|
| Early: | DELTA     |         0 |         0 | E1           | No         |                |
|        | THALF     | 0.0214917 | 0.0214917 | E2           | No         |                |
|        | NU        |  4.011364 |  4.011364 | E3           | No         |                |
|        | M         | -0.305412 | -0.305412 | E4           | No         |                |
|        | MUE       |  0.038614 |    0.1 \* | E0 = Ln(muE) | Yes        |      -2.302585 |
| Late:  | TAU       |         1 |         1 | L1           | No         |                |
|        | GAMMA     |         1 |         1 | L2           | No         |                |
|        | ALPHA     |         1 |         1 | L3           | No         |                |
|        | ETA       | 0.9073644 | 0.9073644 | L4           | No         |                |
|        | MUL       |  0.070299 |    0.1 \* | L0 = Ln(muL) | Yes        |      -2.302585 |

Table 9: Model Specifications. \* The value used is different from the
value specified.

### Covariate effects per interquartile range

Not a table the listing prints. Each covariate’s coefficient, its
standard error, the spread between its quartiles as fitted, and the
hazard ratio across that spread, so effects measured in different units
can be compared. Within each phase the largest effect comes first.

Code

``` r
cf <- coef(reported)
se <- se_of(reported)
cov_names <- setdiff(names(cf), SHAPE_PARAMS)

# The IQR of each covariate AS FITTED -- from dd, after conversion, so it is
# the spread of the numbers that actually entered the model rather than of the
# column as stored.
iqr_of <- function(v) {
  x <- dd[[sub("^[^.]*[.]", "", v)]]
  if (is.null(x) || !is.numeric(x)) return(NA_real_)
  unname(diff(stats::quantile(x, c(0.25, 0.75), na.rm = TRUE)))
}
iqr <- vapply(cov_names, iqr_of, numeric(1))

est <- data.frame(
  phase     = sub("[.].*$", "", cov_names),
  parameter = cov_names,
  estimate  = unname(cf[cov_names]),
  se        = unname(se[cov_names]),
  iqr       = unname(iqr),
  # NA, not 1, on a degenerate IQR: exp(0) is 1 and would read as "no effect"
  # rather than "this scaling does not apply here".
  hr_per_iqr = unname(ifelse(is.finite(iqr) & iqr > 0,
                             exp(cf[cov_names] * iqr), NA_real_)),
  row.names = NULL
)
# Each phase's covariates together, in the fit's phase order, and within a phase
# the largest effect first. Effect is the hazard ratio per IQR, either side of
# 1: a raw coefficient's size depends on its covariate's units, so a creatinine
# in mg/dL would outrank an age in years for no reason but the scale. A
# covariate with no IQR to scale by follows the rest of its phase.
est <- est[order(match(est$phase, unique(est$phase)), -abs(log(est$hr_per_iqr)), -abs(est$estimate)), ]
knitr::kable(est, digits = 6, row.names = FALSE)
```

| phase | parameter      |  estimate |       se |   iqr | hr_per_iqr |
|:------|:---------------|----------:|---------:|------:|-----------:|
| early | early.age      |  0.083132 | 0.021701 | 17.00 |   4.109253 |
| early | early.creat_pr |  0.907372 | 0.773725 |  0.39 |   1.424577 |
| early | early.hx_chf   |  0.308799 | 0.637264 |  1.00 |   1.361788 |
| late  | late.hx_chf    |  0.745870 | 0.110231 |  1.00 |   2.108276 |
| late  | late.age       |  0.039607 | 0.004383 | 17.00 |   1.960736 |
| late  | late.lvef      | -0.019872 | 0.005230 | 14.00 |   0.757144 |
| late  | late.hx_dm     |  0.364823 | 0.114710 |  0.00 |         NA |

Table 10: Covariate estimates with standard errors and hazard ratios per
interquartile range, by phase, the largest effect per IQR first

### Parameter Estimate Summary

The tables a `%final` step’s listing prints for the final model, in its
layout: this summary, the Estimates for Model Parameters, then the
asymptotic covariance and correlation matrices. They are how the fit is
checked against the SAS one, parameter by parameter.

One row per estimated parameter, each phase’s shapes and rate first,
then its covariates. A shape or rate is named by its theta, as in the
Model Specifications above, so `E0` is the logarithm of the early
phase’s rate `MUE` and `L4` of the late phase’s `ETA`; a covariate by
its column, with the column’s label where the data has one. `Estimate`
and `Std error` are on that fitted scale, `Z` is their ratio, and
`Prob>|Z|` its two-sided Wald P value. For a covariate that tests its
coefficient against zero. For a shape on a log scale it asks whether the
size of the shape differs from 1, and says whether the data determine
it. A shape held at the `hz` estimate is not estimated and does not
appear.

Code

``` r
# PROC HAZARD prints its tests on its own fitting scale: E0 = ln(muE),
# E2 = ln(THALF), E3 = ln(|NU|), E4 = ln(|M|), L0 = ln(muL), L4 = ln(ETA), and
# each covariate's coefficient as it is. TemporalHazard logs mu, t_half and tau
# too, but fits nu, m and eta as they are, so those three move onto SAS's scale
# here and their standard errors with them, exactly, by the Jacobian at the
# optimum. A free gamma or alpha stays on R's scale: no listing read so far shows
# how SAS prints one. Rows follow the listing: each phase's shapes, its 0 (mu)
# last among them, then its covariates. Only free parameters appear; a shape
# held at its hz value is not estimated, and the listing leaves it out too.
# Each phase's letter comes from its type, so a second early phase is E too.
.ph_theta <- if (is.null(reported$fit$phases)) reported$spec$phases else reported$fit$phases
.sas_letter <- hvtiRtemplates:::.hz_sas_letters(.ph_theta)
.sas_index <- c(log_mu = "0", log_t_half = "2", nu = "3", m = "4", log_tau = "1", gamma = "2", alpha = "3",
                eta = "4")
# A shape is a parameter SHAPE_PARAMS names, as tbl-estimates above reads it,
# or a phase's log_mu, which SHAPE_PARAMS may leave out for a constant phase.
# The bare name cannot say: a covariate may be called m, and a factor's
# coefficient carries its level, so COVARIATES does not list it either.
.split <- function(free) {
  phase <- sub("[.].*$", "", free)
  par <- sub("^[^.]*[.]", "", free)
  list(phase = phase, par = par, shape = free %in% SHAPE_PARAMS | par == "log_mu")
}
.free <- free_of(reported)
.s <- .split(.free)
.idx <- ifelse(.s$shape, .sas_index[.s$par], NA_character_)
.free <- .free[order(match(.s$phase, unique(.s$phase)), !.s$shape, ifelse(.idx == "0", "9", .idx))]
.s <- .split(.free)
.phase <- .s$phase
.par <- .s$par
.shape <- .s$shape
.to_log <- .shape & .par %in% c("nu", "m", "eta")
.jac <- ifelse(.to_log, 1 / cf[.free], 1)
# A covariate's label, as SAS printed it from the dataset, where the column carries one.
.label <- vapply(seq_along(.par), function(i) {
  l <- if (.shape[[i]]) NULL else attr(dd[[.par[[i]]]], "label", exact = TRUE)
  if (is.null(l)) "" else as.character(l)[[1L]]
}, character(1))
theta_sas <- data.frame(
  phase = .phase,
  parameter = ifelse(.shape & !is.na(.sas_letter[.phase]) & !is.na(.sas_index[.par]),
                     paste0(.sas_letter[.phase], .sas_index[.par]), .par),
  label = .label,
  scale = ifelse(!.shape, "coefficient",
                 ifelse(.to_log, paste0("ln(|", .par, "|)"),
                        ifelse(startsWith(.par, "log_"), paste0("ln(", sub("^log_", "", .par), ")"), .par))),
  estimate = unname(ifelse(.to_log, log(abs(cf[.free])), cf[.free])),
  se = unname(abs(.jac) * se[.free])
)
theta_sas$z <- theta_sas$estimate / theta_sas$se
theta_sas$p <- 2 * stats::pnorm(-abs(theta_sas$z))
knitr::kable(hvtiRtemplates:::.hm_summary_display(theta_sas, hvtiRtemplates:::.hz_phase_kinds(.ph_theta)),
             row.names = FALSE)
```

| Phase  | Parameter | Estimate  | Std error | Z       | Prob\>\|Z\| |
|:-------|:----------|:----------|:----------|:--------|:------------|
| Early: | E0        | -10.12465 | 2.037281  | -4.970  | \<.0001     |
|        | age       | 0.0831318 | 0.0217008 | 3.831   | 0.0001      |
|        | creat_pr  | 0.9073717 | 0.7737252 | 1.173   | 0.2409      |
|        | hx_chf    | 0.3087988 | 0.6372641 | 0.485   | 0.6280      |
| Late:  | L0        | -4.411093 | 0.4071817 | -10.833 | \<.0001     |
|        | age       | 0.0396071 | 0.004383  | 9.037   | \<.0001     |
|        | hx_chf    | 0.7458704 | 0.1102314 | 6.766   | \<.0001     |
|        | lvef      | -0.019872 | 0.0052301 | -3.799  | 0.0001      |
|        | hx_dm     | 0.3648226 | 0.1147102 | 3.180   | 0.0015      |

Table 11: Parameter Estimate Summary

### Estimates for Model Parameters

Each phase’s rate and shapes on their natural scale, as the `hz` job
prints them: `MUE`, `MUC` and `MUL` the rates, `THALF` the early phase’s
half-time in the units of TIME, with its `RHO` beneath it, and `NU`,
`M`, `TAU`, `GAMMA`, `ALPHA` and `ETA` the shapes. `Fixed?` says whether
the reported fit held the shape at its `hz` value; a rate has none, as
in the listing. Set beside the `hz` table under Phases above, the rates
show how far the covariates moved each phase’s baseline.

Code

``` r
model_est <- hvtiRtemplates:::.hz_estimates(reported)
knitr::kable(hvtiRtemplates:::.hz_estimates_display(model_est), align = "lllr", row.names = FALSE)
```

| Phase  | Parameter | Fixed? |  Estimate |
|:-------|:----------|:-------|----------:|
| Early: | DELTA     | Yes    |         0 |
|        | THALF     | Yes    | 0.0214917 |
|        | NU        | Yes    |  4.011364 |
|        | M         | Yes    | -0.305412 |
|        | MUE       |        | 4.008e-05 |
| Late:  | TAU       | Yes    |         1 |
|        | GAMMA     | Yes    | 0.9073644 |
|        | ALPHA     | Yes    |         1 |
|        | ETA       | Yes    |         1 |
|        | MUL       |        | 0.0121419 |

Table 12: Estimates for Model Parameters

### Covariance and correlation

The listing’s asymptotic covariance and correlation matrices of the
estimated parameters, on the scale and in the order of the Parameter
Estimate Summary, each labeled by its phase. Two estimates correlated
near +1 or -1 are one quantity the data cannot separate.

Code

``` r
# The listing's Asymptotic Variance-Covariance Matrix, J V J with J the Jacobian
# above, in the table's order and labeled phase.parameter, since a covariate in
# two phases is two parameters with one name. guard-variance has already stopped
# a fit with no variance for a free parameter, so V is a matrix here.
.lab <- paste(theta_sas$phase, theta_sas$parameter, sep = ".")
V_sas <- vcov(reported)[.free, .free, drop = FALSE] * outer(.jac, .jac)
dimnames(V_sas) <- list(.lab, .lab)
knitr::kable(V_sas, digits = 6)
```

|  | early.E0 | early.age | early.creat_pr | early.hx_chf | late.L0 | late.age | late.hx_chf | late.lvef | late.hx_dm |
|:---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| early.E0 | 4.150515 | -0.038906 | -0.932744 | -0.427149 | -0.039890 | 0.000528 | 0.006574 | 0.000013 | 0.002926 |
| early.age | -0.038906 | 0.000471 | 0.002788 | 0.002572 | 0.000499 | -0.000007 | -0.000014 | 0.000000 | -0.000024 |
| early.creat_pr | -0.932744 | 0.002788 | 0.598651 | 0.119807 | 0.004584 | -0.000040 | -0.003198 | -0.000011 | -0.001438 |
| early.hx_chf | -0.427149 | 0.002572 | 0.119807 | 0.406106 | 0.007766 | -0.000051 | -0.007825 | -0.000051 | 0.001466 |
| late.L0 | -0.039890 | 0.000499 | 0.004584 | 0.007766 | 0.165797 | -0.001258 | -0.020217 | -0.001477 | -0.002820 |
| late.age | 0.000528 | -0.000007 | -0.000040 | -0.000051 | -0.001258 | 0.000019 | 0.000044 | 0.000000 | -0.000009 |
| late.hx_chf | 0.006574 | -0.000014 | -0.003198 | -0.007825 | -0.020217 | 0.000044 | 0.012151 | 0.000243 | -0.000040 |
| late.lvef | 0.000013 | 0.000000 | -0.000011 | -0.000051 | -0.001477 | 0.000000 | 0.000243 | 0.000027 | 0.000004 |
| late.hx_dm | 0.002926 | -0.000024 | -0.001438 | 0.001466 | -0.002820 | -0.000009 | -0.000040 | 0.000004 | 0.013158 |

Table 13: Asymptotic variance-covariance matrix of the free parameters,
on the scale of the table above

Code

``` r
# The listing's Asymptotic Correlation Matrix. Two estimates correlated near +1
# or -1 are one quantity the data cannot separate: a phase's mu and its shapes
# often are, and so are a covariate and its transform or interaction in one
# phase. It is why each alone can have a wide standard error while the model's
# predictions are tight, and it is the table to read before dropping one of them.
R_sas <- stats::cov2cor(V_sas)
knitr::kable(R_sas, digits = 4)
```

|  | early.E0 | early.age | early.creat_pr | early.hx_chf | late.L0 | late.age | late.hx_chf | late.lvef | late.hx_dm |
|:---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| early.E0 | 1.0000 | -0.8800 | -0.5917 | -0.3290 | -0.0481 | 0.0592 | 0.0293 | 0.0012 | 0.0125 |
| early.age | -0.8800 | 1.0000 | 0.1661 | 0.1860 | 0.0564 | -0.0776 | -0.0057 | 0.0001 | -0.0097 |
| early.creat_pr | -0.5917 | 0.1661 | 1.0000 | 0.2430 | 0.0146 | -0.0117 | -0.0375 | -0.0028 | -0.0162 |
| early.hx_chf | -0.3290 | 0.1860 | 0.2430 | 1.0000 | 0.0299 | -0.0182 | -0.1114 | -0.0153 | 0.0201 |
| late.L0 | -0.0481 | 0.0564 | 0.0146 | 0.0299 | 1.0000 | -0.7048 | -0.4504 | -0.6938 | -0.0604 |
| late.age | 0.0592 | -0.0776 | -0.0117 | -0.0182 | -0.7048 | 1.0000 | 0.0907 | 0.0096 | -0.0170 |
| late.hx_chf | 0.0293 | -0.0057 | -0.0375 | -0.1114 | -0.4504 | 0.0907 | 1.0000 | 0.4209 | -0.0031 |
| late.lvef | 0.0012 | 0.0001 | -0.0028 | -0.0153 | -0.6938 | 0.0096 | 0.4209 | 1.0000 | 0.0065 |
| late.hx_dm | 0.0125 | -0.0097 | -0.0162 | 0.0201 | -0.0604 | -0.0170 | -0.0031 | 0.0065 | 1.0000 |

Table 14: Asymptotic correlation matrix of the free parameters

### Variables not in the model

The table a SAS `%check` step printed: every candidate left out of the
final model, scored against it phase by phase, as PROC HAZARD’s “Summary
of Variables not in the Model (Based on Q Statistics)”. A small p is a
variable the model may have missed. The model is not refitted for any
candidate, so the estimate is the one-step approximation of the
coefficient it would take, and Q is the square of z.

⚠️ **A candidate with a missing value is not scored here.** Its row
reads `missing_values`. SAS fits its `%check` on the rows complete in
every variable it lists, so it scores such a candidate on fewer
patients, and the two tables differ on that row. To compare them, list
in `CANDIDATES` columns the dataset build has filled, or fill them for
screening first.

Code

``` r
# hzr_score_candidates() reads each candidate from the data the model was fitted
# on, row by row, so the candidates are added to that data in its own order;
# d and fit_env$dd hold the same rows in the same order. A candidate column is
# converted as the model's own were, so a factor of numbers enters as a number.
# Read `reason` before skipping a row with no statistics: information_indefinite,
# information_nonpositive and coefficient_diverging are what a LARGE effect looks
# like at a coefficient of zero, so those rows are often the strongest on offer.
# SAS declines the same candidates, flagging them ****.
.phases <- names(hz_art$phases)
# The outcome columns are not candidates: the response, and the death hz named
# when EVENT is something else, whose time and flag would only restate it. Nor
# are the patient identifier and the key, which the read resolved. A covariate
# of one phase stays in the pool, to be scored in the phases that lack it.
.sel <- attr(job_data$record, "selection")
.pool <- setdiff(names(d), c(START, TIME, EVENT, .censoring$death, .censoring$death_time, .sel$id, .sel$key,
                             setdiff(names(fit_env$dd), unlist(COVARIATES))))
# A score is for a number. A text or date column, of which a built dataset has
# many, cannot be scored as it stands, so the default leaves it out; a column
# CANDIDATES names must be one, and the job says which is not.
.num <- covariates_to_numeric(d[.pool], .pool)
.numeric <- .pool[vapply(.num, function(x) is.numeric(x) || is.logical(x), logical(1))]
.offer <- if (is.null(CANDIDATES)) stats::setNames(rep(list(.numeric), length(.phases)), .phases) else CANDIDATES
# Each entry names one phase, once, as COVARIATES must: a misspelled phase would
# otherwise drop its candidates without a word.
.names <- names(.offer)
if (!is.list(.offer) || is.null(.names) || anyNA(.names) || !all(nzchar(.names)) || anyDuplicated(.names)) {
  stop("Name every CANDIDATES entry by its phase, once each, e.g. list(early = c(\"age\"), late = c(\"age\")).",
       call. = FALSE)
}
.unknown <- setdiff(.names, .phases)
if (length(.unknown)) {
  stop("CANDIDATES names phases the hz fit does not have: ", paste(.unknown, collapse = ", "),
       ". Its phases are ", paste(.phases, collapse = ", "), ".", call. = FALSE)
}
.unknown <- setdiff(unlist(.offer), names(d))
if (length(.unknown)) {
  stop("CANDIDATES names columns the cohort does not have: ", paste(.unknown, collapse = ", "), ".",
       hvtiRtemplates:::.column_case_hint(.unknown, names(d)), call. = FALSE)
}
.outside <- setdiff(unlist(.offer), .pool)
if (length(.outside)) {
  stop("CANDIDATES names the response, a death column, the patient identifier or the key, none of which is ",
       "a candidate: ", paste(.outside, collapse = ", "), ".", call. = FALSE)
}
.text <- setdiff(unlist(.offer), .numeric)
if (length(.text)) {
  stop("CANDIDATES names columns that are not numbers, which cannot be scored: ", paste(.text, collapse = ", "),
       ". Recode each into numeric indicators in the dataset build, and name those.", call. = FALSE)
}
.scope <- lapply(stats::setNames(nm = names(.offer)), function(p) {
  v <- setdiff(.offer[[p]], COVARIATES[[p]])
  if (length(v)) stats::as.formula(paste("~", paste0("`", v, "`", collapse = " + ")))
})
.scope <- .scope[!vapply(.scope, is.null, logical(1))]
.cand <- unique(unlist(lapply(.scope, all.vars)))
if (!exists("hzr_score_candidates", envir = asNamespace("TemporalHazard"), inherits = FALSE)) {
  not_in_model <- data.frame(note = paste("Scoring candidates needs hzr_score_candidates(), added in TemporalHazard",
                                          "1.3.2; the installed version does not have it. Update it, then rerun."))
} else if (!length(.cand)) {
  not_in_model <- data.frame(note = "No candidate is left out of the model in any phase.")
} else {
  .data <- cbind(fit_env$dd, .num[setdiff(.cand, names(fit_env$dd))])
  # The pooled model of the final pass carries the first imputation's rows, not
  # these, so the candidates are scored against the stage it pools, fitted here.
  .scored <- if (is.null(pool)) reported else if (.stage == "stage1") stage1 else stage2
  not_in_model <- hzr_score_candidates(.scored, scope = .scope, data = .data)
  not_in_model$p_value <- hvtiRtemplates:::.format_p(not_in_model$p_value)
}
knitr::kable(not_in_model, digits = 6, row.names = FALSE)
```

| phase | variable | estimate | std_error | z_stat | p_value | q_stat | reason |
|:---|:---|---:|---:|---:|:---|---:|:---|
| early | iv_opyrs | -0.045762 | 0.028821 | -1.587814 | .11 | 2.521152 | NA |
| early | female | 0.147556 | 0.560978 | 0.263034 | .8 | 0.069187 | NA |
| early | bmi | -0.097894 | 0.062153 | -1.575046 | .12 | 2.480771 | NA |
| early | hx_dm | -0.469173 | 0.650811 | -0.720906 | .5 | 0.519705 | NA |
| early | nyha_pr | -0.115320 | 0.362394 | -0.318217 | .8 | 0.101262 | NA |
| early | lvef | -0.011425 | 0.028361 | -0.402840 | .7 | 0.162280 | NA |
| early | plvmassi | -0.004734 | 0.008841 | -0.535433 | .6 | 0.286688 | NA |
| early | reop | -1.522383 | 0.627474 | -2.426209 | .015 | 5.886489 | NA |
| early | iv_reop | -0.480322 | 0.061086 | -7.863045 | \<.001 | 61.827476 | NA |
| early | vent | 0.586591 | 0.578216 | 1.014484 | .3 | 1.029177 | NA |
| early | icu_hours | 0.022236 | 0.013939 | 1.595272 | .11 | 2.544894 | NA |
| early | male | -0.147580 | 0.560978 | -0.263076 | .8 | 0.069209 | NA |
| early | nonwhite | 0.213559 | 0.605394 | 0.352760 | .7 | 0.124440 | NA |
| early | prior_ops | -0.412399 | 0.336766 | -1.224587 | .2 | 1.499613 | NA |
| early | match_pair | 0.690943 | 0.538395 | 1.283338 | .2 | 1.646955 | NA |
| early | complication | -0.199687 | 0.610359 | -0.327164 | .7 | 0.107036 | NA |
| early | los | -0.033169 | 0.104592 | -0.317131 | .8 | 0.100572 | NA |
| early | log_los | -0.320483 | 0.809138 | -0.396079 | .7 | 0.156879 | NA |
| early | cpb_time | 0.000283 | 0.012394 | 0.022817 | \>.9 | 0.000521 | NA |
| early | lvedd | NA | NA | NA | NA | NA | missing_values |
| early | lvesd | NA | NA | NA | NA | NA | missing_values |
| early | la_diam | NA | NA | NA | NA | NA | missing_values |
| early | rvsp | NA | NA | NA | NA | NA | missing_values |
| early | e_e | NA | NA | NA | NA | NA | missing_values |
| early | reint | -1.312510 | 0.630291 | -2.082386 | .037 | 4.336333 | NA |
| early | iv_reint | -0.460035 | 0.057341 | -8.022765 | \<.001 | 64.364751 | NA |
| early | ms_creat_pr | -0.719747 | 0.790580 | -0.910403 | .4 | 0.828834 | NA |
| late | iv_opyrs | -0.006734 | 0.005905 | -1.140333 | .3 | 1.300360 | NA |
| late | female | -0.071642 | 0.101509 | -0.705767 | .5 | 0.498107 | NA |
| late | bmi | -0.002987 | 0.010968 | -0.272360 | .8 | 0.074180 | NA |
| late | nyha_pr | -0.040164 | 0.063319 | -0.634318 | .5 | 0.402360 | NA |
| late | plvmassi | 0.000711 | 0.001698 | 0.419031 | .7 | 0.175587 | NA |
| late | creat_pr | 0.242741 | 0.157563 | 1.540599 | .12 | 2.373446 | NA |
| late | reop | -0.629744 | 0.107182 | -5.875474 | \<.001 | 34.521200 | NA |
| late | iv_reop | -0.091843 | 0.007200 | -12.755615 | \<.001 | 162.705711 | NA |
| late | vent | 0.151678 | 0.112238 | 1.351393 | .2 | 1.826263 | NA |
| late | icu_hours | -0.004840 | 0.002818 | -1.717698 | .086 | 2.950485 | NA |
| late | male | 0.071643 | 0.101509 | 0.705777 | .5 | 0.498122 | NA |
| late | nonwhite | -0.000468 | 0.121334 | -0.003855 | \>.9 | 0.000015 | NA |
| late | prior_ops | -0.091517 | 0.070679 | -1.294825 | .2 | 1.676573 | NA |
| late | match_pair | 0.177216 | 0.100854 | 1.757147 | .079 | 3.087566 | NA |
| late | complication | 0.085996 | 0.123318 | 0.697349 | .5 | 0.486296 | NA |
| late | los | 0.008134 | 0.021095 | 0.385584 | .7 | 0.148675 | NA |
| late | log_los | 0.077271 | 0.147029 | 0.525549 | .6 | 0.276202 | NA |
| late | cpb_time | -0.001973 | 0.002239 | -0.881385 | .4 | 0.776840 | NA |
| late | lvedd | NA | NA | NA | NA | NA | missing_values |
| late | lvesd | NA | NA | NA | NA | NA | missing_values |
| late | la_diam | NA | NA | NA | NA | NA | missing_values |
| late | rvsp | NA | NA | NA | NA | NA | missing_values |
| late | e_e | NA | NA | NA | NA | NA | missing_values |
| late | reint | -0.513851 | 0.119867 | -4.286830 | \<.001 | 18.376911 | NA |
| late | iv_reint | -0.101663 | 0.006864 | -14.812050 | \<.001 | 219.396829 | NA |
| late | ms_creat_pr | -0.154763 | 0.163156 | -0.948564 | .3 | 0.899774 | NA |

Table 15: Variables not in the final model, scored against it by phase,
with Q statistics

### `bh`’s ranking beside the model

The check pass reads the ranking `bh` saved, `bh-ranking.rds`: how often
the bootstrap screen selected each candidate, by phase, on the data `hz`
fitted. It is printed beside the covariates this pass fits so the choice
can be made with it in hand. It informs the choice and does not make it:
a candidate the screen retained is in the model only when `COVARIATES`
names it.

Code

``` r
# unnumbered: the ranking is a child chunk with its own label and caption, since the caption names the replicates
if (PASS != "check") {
  cat("Not in this pass: `bh`'s ranking is printed by the check pass, `PASS <- \"check\"`.\n\n")
} else {
  .ranking_path <- set_path("estimates", "bh-ranking.rds")
  if (!file.exists(.ranking_path)) {
    stop("The check pass prints bh's ranking, and there is no ", basename(.ranking_path), " in this set. Render the ",
         "bh job, after its runner has run, then render this pass again.", call. = FALSE)
  }
  # The file is written out, not the name above, so the job's run sheet sees that this pass reads bh's ranking.
  .ranking_read <- hvtiRtemplates:::.read_handoff(set_path("estimates", "bh-ranking.rds"), "bootstrap-ranking", .cfg,
                                                  "the bh job")
  hvtiRtemplates:::.check_ranking_data(.ranking_read$lineage, .hz_read$lineage)
  # The ranking's own lineage comes with it, so this report names the bootstrap bag and chunks behind it.
  .provenance_data <- c(.provenance_data, .ranking_read$lineage$data)
  .provenance_artifacts <- c(.provenance_artifacts, .ranking_read$lineage$artifacts, list(.ranking_read$record))
  bh_ranking <- hvtiRtemplates:::.ranking_beside_model(.ranking_read$value$ranking, COVARIATES)
  if (!.ranking_read$value$complete) {
    cat("::: {.callout-warning}\n`bh`'s pool was incomplete when it was rendered: this ranking is provisional.\n:::\n\n")
  }
  bh_ranking$pct <- round(bh_ranking$pct, 1)
  .ranking_cap <- paste0("bh's ranking over ", .ranking_read$value$n_boot, " replicates, retained at ",
                         .ranking_read$value$retain_pct, "%, beside this pass's covariates")
  .fence <- strrep("`", 3)
  cat(knitr::knit_child(text = c(paste0(.fence, "{r}"), "#| label: tbl-bh-ranking",
                                 paste0("#| tbl-cap: ", encodeString(.ranking_cap, quote = "\"")),
                                 "knitr::kable(bh_ranking, row.names = FALSE, digits = 3)", .fence),
                        envir = environment(), quiet = TRUE), sep = "\n")
}
```

Not in this pass: `bh`’s ranking is printed by the check pass,
`PASS <- "check"`.

## Selection

The covariates above were taken as given. The SAS job’s `%model` macro
derives them by selection, which is a long job and is run from the
companion runner `add_job()` wrote beside this job,
`hm.<subject>.<type>.runner.R`, rather than inline. The runner reads the
rows and shapes this job reads from `hz.rds`, holds the shapes as stage
1 does, and saves `hm-selection.rds`, which the tables below print: the
path, then at each step the two tables PROC HAZARD prints, the variables
in the model and the variables not in it with their Q statistics.

⚠️ **`hzr_stepwise()`’s defaults are not SAS’s.** `slentry = 0.3` and
`slstay = 0.2` against a typical `sle = 0.1`, `sls = 0.07`. Accepting
the R defaults runs a **different screen** from the job being
reproduced, admits more variables, and does not error. The runner sets
the levels itself; they are printed below, and must be the SAS job’s.

The runner screens on the score (Q) statistic, as PROC HAZARD does. A
candidate the score test cannot evaluate at zero, typically a strong
one, is refitted and tested by Wald instead; its row in the step’s table
reads `fallback` TRUE.

Code

``` r
# unnumbered: each child chunk below carries its own label and caption
# the levels from YOUR .sas `selection` statement, and the path your
# companion runner writes to.
.fence <- strrep("`", 3)
.seen <- new.env()
.child <- function(label, caption, code) {
  label <- gsub("(^-+|-+$)", "", gsub("[^a-z0-9]+", "-", tolower(label)))
  if (!is.null(.seen[[label]])) stop("Two outputs would share the label ", label, ".", call. = FALSE)
  .seen[[label]] <- TRUE
  .opt <- paste0("#| ", sub("-.*$", "", label), "-cap: ", encodeString(caption, quote = "\""))
  cat(knitr::knit_child(text = c(paste0(.fence, "{r}"), paste0("#| label: ", label), .opt, code, .fence),
                        envir = parent.frame(), quiet = TRUE), sep = "\n")
  cat("\n")
}
sel_rds   <- set_path("estimates", "hm-selection.rds")
# The screen belongs to the first pass. A later pass fits the COVARIATES the
# analyst chose against bh's ranking, and printing the first pass's screen
# beside them would read as though it had selected them.
.sel_used <- PASS == "first" && file.exists(sel_rds)

if (PASS != "first") {
  cat("Not in this pass: the selection runner's screen is printed by the first pass, `PASS <- \"first\"`.\n\n")
} else if (!file.exists(sel_rds)) {
  not_run <- data.frame(
    selection = "not run",
    how       = paste0("Run hm.", SUBJECT, ".", TYPE, ".runner.R, the companion selection runner, which writes ",
                       basename(sel_rds)),
    slentry   = SLENTRY,
    slstay    = SLSTAY,
    max_steps = MAX_STEPS
  )
  .child("tbl selection not run", "Selection has not been run", "knitr::kable(not_run)")
} else {
  .selection_read <- hvtiRtemplates:::.read_handoff(
    sel_rds, "selection", hvtiRutilities::study_config(start = .root, require_data = FALSE), "the companion hm selection runner"
  )
  sel <- .selection_read$value
  .provenance_data <- c(.selection_read$lineage$data, .provenance_data)
  .provenance_artifacts <- c(.provenance_artifacts, .selection_read$lineage$artifacts,
                             list(.selection_read$record))
  summary_tbl <- data.frame(
    slentry        = sel$slentry,
    slstay         = sel$slstay,
    max_steps      = sel$max_steps,
    direction      = if (is.null(sel$direction)) "not recorded" else sel$direction,
    criterion      = if (is.null(sel$criterion)) "not recorded" else sel$criterion,
    steps_taken    = nrow(sel$steps),
    stopped_on_cap = sel$hit_cap
  )
  keep <- intersect(c("step_num", "action", "variable", "phase",
                      "p_value", "logLik", "n_coef"), names(sel$steps))
  # Each table is its own child chunk: only the last expression of a block is
  # auto-printed, and a child chunk is how each table gets its own number.
  .path <- sel$steps[, keep]
  if ("p_value" %in% keep) .path$p_value <- hvtiRtemplates:::.format_p(.path$p_value)
  .child("tbl selection summary", "Selection, from the companion runner", "knitr::kable(summary_tbl)")
  # The levels this job names are the SAS job's; a screen run at others is not its screen.
  .levels <- c(slentry = SLENTRY, slstay = SLSTAY, max_steps = MAX_STEPS)
  .ran <- c(slentry = sel$slentry, slstay = sel$slstay, max_steps = sel$max_steps)
  if (!isTRUE(all.equal(.levels, .ran))) {
    warning("The selection ran at slentry ", sel$slentry, ", slstay ", sel$slstay, " and max_steps ", sel$max_steps,
            ", and this job names ", SLENTRY, ", ", SLSTAY, " and ", MAX_STEPS,
            ". Set the runner's levels to the SAS job's and run it again.", call. = FALSE)
  }
  # The model this job fits is COVARIATES, and the path below is the runner's. Where
  # the runner's final model holds other covariates in some phase, the path is not
  # this model's, and the table says where. A covariate is a parameter named
  # <phase>.<variable> whose variable the runner offered or forced in; the rest are shapes.
  if (length(sel$step_tables)) {
    .final <- sel$step_tables[[length(sel$step_tables)]]$in_model
    .offered <- unique(c(unlist(sel$candidates), unlist(sel$force_in)))
    .var <- substring(.final$parameter, nchar(.final$phase) + 2L)
    selection_differs <- do.call(rbind, lapply(union(names(COVARIATES), unique(.final$phase)), function(p) {
      chose <- sort(intersect(.var[.final$phase == p], .offered))
      fits <- sort(as.character(COVARIATES[[p]]))
      if (setequal(chose, fits)) return(NULL)
      data.frame(phase = p, selected = paste(chose, collapse = ", "), fitted = paste(fits, collapse = ", "),
                 selected_only = paste(setdiff(chose, fits), collapse = ", "),
                 fitted_only = paste(setdiff(fits, chose), collapse = ", "))
    }))
    if (!is.null(selection_differs)) {
      warning("The selection chose other covariates than COVARIATES fits, in phase(s) ",
              paste(selection_differs$phase, collapse = ", "), ": the selection path printed is not this model's. ",
              "Set COVARIATES to the selected model, or say in the report why it departs.", call. = FALSE)
      .child("tbl selection differs", "The selected model and the model this job fits differ",
             "knitr::kable(selection_differs, row.names = FALSE)")
    }
  }
  .child("tbl selection path", "Selection path", "knitr::kable(.path, row.names = FALSE, digits = 6)")
  # At each step, the two tables PROC HAZARD prints. A selection saved before the
  # runner kept them has none, and shows the path alone.
  for (.st in sel$step_tables) {
    .what <- if (identical(.st$action, "base")) "the base model" else paste(.st$variable, .st$action, "in", .st$phase)
    .in_model <- .st$in_model
    .in_model$p_value <- hvtiRtemplates:::.format_p(.in_model$p_value)
    .child(paste("tbl selection step", .st$step, "in"), paste0("Step ", .st$step, ", ", .what, ": variables in the model"),
           "knitr::kable(.in_model, row.names = FALSE, digits = 6)")
    # NULL where no forward step was scored against this model, as after the last step.
    if (!is.null(.st$not_in_model) && nrow(.st$not_in_model)) {
      # `fallback` marks a row the score test could not evaluate, refitted and
      # tested by Wald, and `stat_type` says which statistic `stat` is.
      .not_in <- .st$not_in_model[intersect(c("phase", "variable", "estimate", "std_error", "z_stat", "p_value", "stat",
                                              "stat_type", "fallback", "reason"), names(.st$not_in_model))]
      .not_in$p_value <- hvtiRtemplates:::.format_p(.not_in$p_value)
      .child(paste("tbl selection step", .st$step, "out"),
             paste0("Step ", .st$step, ", ", .what, ": variables not in the model (Q statistics)"),
             "knitr::kable(.not_in, row.names = FALSE, digits = 6)")
    }
  }
}
```

Code

``` r
knitr::kable(summary_tbl)
```

| slentry | slstay | max_steps | direction | criterion | steps_taken | stopped_on_cap |
|--------:|-------:|----------:|:----------|:----------|------------:|:---------------|
|     0.1 |   0.07 |        50 | both      | score     |           5 | FALSE          |

Table 16: Selection, from the companion runner

    Warning: The selection chose other covariates than COVARIATES fits, in phase(s)
    early: the selection path printed is not this model's. Set COVARIATES to the
    selected model, or say in the report why it departs.

Code

``` r
knitr::kable(selection_differs, row.names = FALSE)
```

| phase | selected | fitted                | selected_only | fitted_only      |
|:------|:---------|:----------------------|:--------------|:-----------------|
| early | age      | age, creat_pr, hx_chf |               | creat_pr, hx_chf |

Table 17: The selected model and the model this job fits differ

Code

``` r
knitr::kable(.path, row.names = FALSE, digits = 6)
```

| step_num | action | variable | phase | p_value |    logLik | n_coef |
|---------:|:-------|:---------|:------|:--------|----------:|-------:|
|        1 | enter  | age      | late  | \<.001  | -1614.431 |     10 |
|        2 | enter  | hx_chf   | late  | \<.001  | -1573.861 |     11 |
|        3 | enter  | age      | early | \<.001  | -1567.279 |     12 |
|        4 | enter  | lvef     | late  | \<.001  | -1560.190 |     13 |
|        5 | enter  | hx_dm    | late  | .001    | -1555.405 |     14 |

Table 18: Selection path

Code

``` r
knitr::kable(.in_model, row.names = FALSE, digits = 6)
```

| phase | parameter    |  estimate | std_error |    z_stat | p_value |
|:------|:-------------|----------:|----------:|----------:|:--------|
| early | early.log_mu | -3.254167 |  0.251748 | -12.92630 | \<.001  |
| late  | late.log_mu  | -2.654999 |  0.049776 | -53.33879 | \<.001  |

Table 19: Step 0, the base model: variables in the model

Code

``` r
knitr::kable(.not_in, row.names = FALSE, digits = 6)
```

| phase | variable | estimate | std_error | z_stat | p_value | stat | stat_type | fallback | reason |
|:---|:---|---:|---:|---:|:---|---:|:---|:---|:---|
| early | age | 0.135449 | 0.024284 | 5.577657 | \<.001 | 31.110255 | score_q | FALSE | NA |
| early | creat_pr | 0.727586 | 0.790045 | 0.920942 | .4 | 0.848135 | score_q | FALSE | NA |
| early | hx_chf | 0.670548 | 0.632080 | 1.060859 | .3 | 1.125422 | score_q | FALSE | NA |
| early | female | -0.001540 | 0.515001 | -0.002990 | \>.9 | 0.000009 | score_q | FALSE | NA |
| early | bmi | -0.083660 | 0.057965 | -1.443275 | .15 | 2.083044 | score_q | FALSE | NA |
| late | age | 0.038810 | 0.004223 | 9.189222 | \<.001 | 84.441809 | score_q | FALSE | NA |
| late | hx_chf | 1.012785 | 0.114072 | 8.878470 | \<.001 | 78.827229 | score_q | FALSE | NA |
| late | lvef | -0.035731 | 0.005140 | -6.950911 | \<.001 | 48.315167 | score_q | FALSE | NA |
| late | hx_dm | 0.474264 | 0.130360 | 3.638110 | \<.001 | 13.235843 | score_q | FALSE | NA |
| late | female | -0.021727 | 0.102022 | -0.212962 | .8 | 0.045353 | score_q | FALSE | NA |
| late | bmi | 0.007985 | 0.011185 | 0.713924 | .5 | 0.509687 | score_q | FALSE | NA |

Table 20: Step 0, the base model: variables not in the model (Q
statistics)

Code

``` r
knitr::kable(.in_model, row.names = FALSE, digits = 6)
```

| phase | parameter    |  estimate | std_error |     z_stat | p_value |
|:------|:-------------|----------:|----------:|-----------:|:--------|
| early | early.log_mu | -3.398241 |  0.273714 | -12.415285 | \<.001  |
| late  | late.log_mu  | -5.007836 |  0.273851 | -18.286747 | \<.001  |
| late  | late.age     |  0.038202 |  0.004183 |   9.133184 | \<.001  |

Table 21: Step 1, age enter in late: variables in the model

Code

``` r
knitr::kable(.not_in, row.names = FALSE, digits = 6)
```

| phase | variable | estimate | std_error | z_stat | p_value | stat | stat_type | fallback | reason |
|:---|:---|---:|---:|---:|:---|---:|:---|:---|:---|
| early | age | 0.105265 | 0.025887 | 4.066294 | \<.001 | 16.534750 | score_q | FALSE | NA |
| early | creat_pr | 0.815902 | 0.871908 | 0.935766 | .3 | 0.875658 | score_q | FALSE | NA |
| early | hx_chf | 0.841932 | 0.728187 | 1.156204 | .2 | 1.336807 | score_q | FALSE | NA |
| early | female | -0.036811 | 0.559048 | -0.065845 | \>.9 | 0.004336 | score_q | FALSE | NA |
| early | bmi | -0.102740 | 0.064958 | -1.581648 | .11 | 2.501611 | score_q | FALSE | NA |
| late | hx_chf | 1.125825 | 0.116102 | 9.696881 | \<.001 | 94.029496 | score_q | FALSE | NA |
| late | lvef | -0.035804 | 0.005015 | -7.138912 | \<.001 | 50.964063 | score_q | FALSE | NA |
| late | hx_dm | 0.415608 | 0.127545 | 3.258529 | .001 | 10.618010 | score_q | FALSE | NA |
| late | female | -0.041385 | 0.101215 | -0.408879 | .7 | 0.167182 | score_q | FALSE | NA |
| late | bmi | 0.005233 | 0.011186 | 0.467847 | .6 | 0.218881 | score_q | FALSE | NA |

Table 22: Step 1, age enter in late: variables not in the model (Q
statistics)

Code

``` r
knitr::kable(.in_model, row.names = FALSE, digits = 6)
```

| phase | parameter    |  estimate | std_error |     z_stat | p_value |
|:------|:-------------|----------:|----------:|-----------:|:--------|
| early | early.log_mu | -3.475505 |  0.283502 | -12.259207 | \<.001  |
| late  | late.log_mu  | -5.562522 |  0.290675 | -19.136553 | \<.001  |
| late  | late.age     |  0.041991 |  0.004321 |   9.718469 | \<.001  |
| late  | late.hx_chf  |  0.923689 |  0.099186 |   9.312737 | \<.001  |

Table 23: Step 2, hx_chf enter in late: variables in the model

Code

``` r
knitr::kable(.not_in, row.names = FALSE, digits = 6)
```

| phase | variable | estimate | std_error | z_stat | p_value | stat | stat_type | fallback | reason |
|:---|:---|---:|---:|---:|:---|---:|:---|:---|:---|
| early | age | 0.118885 | 0.027762 | 4.282217 | \<.001 | 18.337386 | score_q | FALSE | NA |
| early | creat_pr | 0.601091 | 0.877713 | 0.684838 | .5 | 0.469003 | score_q | FALSE | NA |
| early | hx_chf | -0.243484 | 0.669575 | -0.363639 | .7 | 0.132234 | score_q | FALSE | NA |
| early | female | 0.056055 | 0.584762 | 0.095860 | \>.9 | 0.009189 | score_q | FALSE | NA |
| early | bmi | -0.107188 | 0.068977 | -1.553957 | .12 | 2.414782 | score_q | FALSE | NA |
| late | lvef | -0.019953 | 0.005314 | -3.754790 | \<.001 | 14.098446 | score_q | FALSE | NA |
| late | hx_dm | 0.409791 | 0.127252 | 3.220309 | .001 | 10.370387 | score_q | FALSE | NA |
| late | female | -0.106575 | 0.100543 | -1.059993 | .3 | 1.123586 | score_q | FALSE | NA |
| late | bmi | -0.000792 | 0.010852 | -0.073005 | \>.9 | 0.005330 | score_q | FALSE | NA |

Table 24: Step 2, hx_chf enter in late: variables not in the model (Q
statistics)

Code

``` r
knitr::kable(.in_model, row.names = FALSE, digits = 6)
```

| phase | parameter    |  estimate | std_error |     z_stat | p_value |
|:------|:-------------|----------:|----------:|-----------:|:--------|
| early | early.log_mu | -8.712730 |  1.584572 |  -5.498476 | \<.001  |
| early | early.age    |  0.078741 |  0.021019 |   3.746191 | \<.001  |
| late  | late.log_mu  | -5.450558 |  0.290982 | -18.731575 | \<.001  |
| late  | late.age     |  0.040147 |  0.004353 |   9.223570 | \<.001  |
| late  | late.hx_chf  |  0.927175 |  0.099320 |   9.335218 | \<.001  |

Table 25: Step 3, age enter in early: variables in the model

Code

``` r
knitr::kable(.not_in, row.names = FALSE, digits = 6)
```

| phase | variable | estimate | std_error | z_stat | p_value | stat | stat_type | fallback | reason |
|:---|:---|---:|---:|---:|:---|---:|:---|:---|:---|
| early | creat_pr | 1.008335 | 0.874852 | 1.152578 | .2 | 1.328436 | score_q | FALSE | NA |
| early | hx_chf | 0.069576 | 0.668417 | 0.104091 | \>.9 | 0.010835 | score_q | FALSE | NA |
| early | female | 0.177768 | 0.551806 | 0.322156 | .7 | 0.103785 | score_q | FALSE | NA |
| early | bmi | -0.087565 | 0.060595 | -1.445102 | .15 | 2.088320 | score_q | FALSE | NA |
| late | lvef | -0.020127 | 0.005324 | -3.780489 | \<.001 | 14.292100 | score_q | FALSE | NA |
| late | hx_dm | 0.408334 | 0.127831 | 3.194332 | .001 | 10.203754 | score_q | FALSE | NA |
| late | female | -0.107852 | 0.100805 | -1.069903 | .3 | 1.144692 | score_q | FALSE | NA |
| late | bmi | -0.000565 | 0.010846 | -0.052129 | \>.9 | 0.002717 | score_q | FALSE | NA |

Table 26: Step 3, age enter in early: variables not in the model (Q
statistics)

Code

``` r
knitr::kable(.in_model, row.names = FALSE, digits = 6)
```

| phase | parameter    |  estimate | std_error |     z_stat | p_value |
|:------|:-------------|----------:|----------:|-----------:|:--------|
| early | early.log_mu | -8.753889 |  1.581232 |  -5.536118 | \<.001  |
| early | early.age    |  0.079251 |  0.020954 |   3.782084 | \<.001  |
| late  | late.log_mu  | -4.355648 |  0.409856 | -10.627253 | \<.001  |
| late  | late.age     |  0.039931 |  0.004372 |   9.134313 | \<.001  |
| late  | late.hx_chf  |  0.753476 |  0.109602 |   6.874650 | \<.001  |
| late  | late.lvef    | -0.019908 |  0.005276 |  -3.773307 | \<.001  |

Table 27: Step 4, lvef enter in late: variables in the model

Code

``` r
knitr::kable(.not_in, row.names = FALSE, digits = 6)
```

| phase | variable | estimate | std_error | z_stat | p_value | stat | stat_type | fallback | reason |
|:---|:---|---:|---:|---:|:---|---:|:---|:---|:---|
| early | creat_pr | 1.015619 | 0.868365 | 1.169577 | .2 | 1.367910 | score_q | FALSE | NA |
| early | hx_chf | 0.101057 | 0.668061 | 0.151270 | .9 | 0.022883 | score_q | FALSE | NA |
| early | female | 0.156087 | 0.555229 | 0.281122 | .8 | 0.079029 | score_q | FALSE | NA |
| early | bmi | -0.089154 | 0.061284 | -1.454760 | .15 | 2.116326 | score_q | FALSE | NA |
| late | hx_dm | 0.412097 | 0.127904 | 3.221917 | .001 | 10.380750 | score_q | FALSE | NA |
| late | female | -0.091173 | 0.101015 | -0.902568 | .4 | 0.814628 | score_q | FALSE | NA |
| late | bmi | 0.000176 | 0.010867 | 0.016170 | \>.9 | 0.000261 | score_q | FALSE | NA |

Table 28: Step 4, lvef enter in late: variables not in the model (Q
statistics)

Code

``` r
knitr::kable(.in_model, row.names = FALSE, digits = 6)
```

| phase | parameter    |  estimate | std_error |     z_stat | p_value |
|:------|:-------------|----------:|----------:|-----------:|:--------|
| early | early.log_mu | -8.737508 |  1.586744 |  -5.506563 | \<.001  |
| early | early.age    |  0.078838 |  0.021056 |   3.744219 | \<.001  |
| late  | late.log_mu  | -4.424205 |  0.406747 | -10.877046 | \<.001  |
| late  | late.age     |  0.039738 |  0.004377 |   9.078891 | \<.001  |
| late  | late.hx_chf  |  0.752643 |  0.109378 |   6.881103 | \<.001  |
| late  | late.lvef    | -0.019820 |  0.005224 |  -3.794133 | \<.001  |
| late  | late.hx_dm   |  0.366394 |  0.114473 |   3.200696 | .001    |

Table 29: Step 5, hx_dm enter in late: variables in the model

Code

``` r
knitr::kable(.not_in, row.names = FALSE, digits = 6)
```

| phase | variable | estimate | std_error | z_stat | p_value | stat | stat_type | fallback | reason |
|:---|:---|---:|---:|---:|:---|---:|:---|:---|:---|
| early | creat_pr | 0.943384 | 0.871303 | 1.082728 | .3 | 1.172300 | score_q | FALSE | NA |
| early | hx_chf | 0.156167 | 0.672893 | 0.232083 | .8 | 0.053862 | score_q | FALSE | NA |
| early | female | 0.118085 | 0.555681 | 0.212506 | .8 | 0.045159 | score_q | FALSE | NA |
| early | bmi | -0.091204 | 0.062395 | -1.461723 | .14 | 2.136634 | score_q | FALSE | NA |
| late | female | -0.072456 | 0.101374 | -0.714739 | .5 | 0.510852 | score_q | FALSE | NA |
| late | bmi | -0.003262 | 0.010956 | -0.297691 | .8 | 0.088620 | score_q | FALSE | NA |

Table 30: Step 5, hx_dm enter in late: variables not in the model (Q
statistics)

Code

``` r
# unnumbered: each child chunk below carries its own label and caption
# A forward selection cannot legitimately LOWER the log-likelihood: adding a
# term to a nested model can only improve the maximized likelihood. If it
# drops, the post-entry REFIT landed in a worse optimum than the model it
# started from -- which happens when collinear transformations of one variable
# enter in succession -- and every step after that is built on it.
#
# The screen reports p = 0.000 for those entries either way, so this is the
# only place a reader would find out.
.fence <- strrep("`", 3)
.seen <- new.env()
.child <- function(label, caption, code) {
  label <- gsub("(^-+|-+$)", "", gsub("[^a-z0-9]+", "-", tolower(label)))
  if (!is.null(.seen[[label]])) stop("Two outputs would share the label ", label, ".", call. = FALSE)
  .seen[[label]] <- TRUE
  .opt <- paste0("#| ", sub("-.*$", "", label), "-cap: ", encodeString(caption, quote = "\""))
  cat(knitr::knit_child(text = c(paste0(.fence, "{r}"), paste0("#| label: ", label), .opt, code, .fence),
                        envir = parent.frame(), quiet = TRUE), sep = "\n")
  cat("\n")
}
if (.sel_used) {
  sel <- .selection_read$value
  # A screen that admitted nothing is a real outcome, not a broken run: it says
  # no candidate cleared the entry level. Report that and skip the check, since
  # which.max() on an empty vector is integer(0) and data.frame() then fails
  # with "arguments imply differing number of rows" -- an error about the
  # REPORT, in a job whose actual finding is that nothing entered.
  if (nrow(sel$steps) == 0L) {
    .mono <- data.frame(
      steps = 0L,
      note  = paste("No variable entered the model, so there is no path to",
                    "check. Monotonicity skipped.")
    )
    .child("tbl selection monotone", "Is the selection path monotone?", "knitr::kable(.mono)")
  } else if ("logLik" %in% names(sel$steps)) {
    dropped <- c(FALSE, diff(sel$steps$logLik) < -1e-6)
    mono <- data.frame(
      steps                 = nrow(sel$steps),
      steps_lowering_loglik = sum(dropped),
      best_loglik_at_step   = which.max(sel$steps$logLik),
      loglik_at_last_step   = sel$steps$logLik[nrow(sel$steps)],
      best_loglik           = max(sel$steps$logLik)
    )
    .child("tbl selection monotone", "Is the selection path monotone?", "knitr::kable(mono, digits = 3)")
    if (any(dropped)) {
      warning("The selection path lowers the log-likelihood at step(s) ",
              paste(which(dropped), collapse = ", "),
              ". Those entries left the model worse than before them; the ",
              "variable list is not a nested improvement and must not be read ",
              "as one.", call. = FALSE)
    }
  }
}
```

Code

``` r
knitr::kable(mono, digits = 3)
```

| steps | steps_lowering_loglik | best_loglik_at_step | loglik_at_last_step | best_loglik |
|---:|---:|---:|---:|---:|
| 5 | 0 | 5 | -1555.405 | -1555.405 |

Table 31: Is the selection path monotone?

Code

``` r
# unnumbered: each child chunk below carries its own label and caption
# How much of the step budget went to a concept the model already had.
#
# The monotonicity check above catches the SYMPTOM of collinear forms entering
# in succession (a log-likelihood that drops). This reports the CAUSE, and it
# fires whether or not the likelihood misbehaved. A step budget is shared, so a
# slot spent on a second form of a concept already in the model is a slot no
# other variable could have -- and when the screen also stopped ON the cap, the
# two facts together say the model is budget-limited BY REDUNDANCY.
#
# Grouping is conservative by construction, so this is a FLOOR: a concept
# nobody listed is still counted as separate variables. It understates and
# never overstates.
.fence <- strrep("`", 3)
.seen <- new.env()
.child <- function(label, caption, code) {
  label <- gsub("(^-+|-+$)", "", gsub("[^a-z0-9]+", "-", tolower(label)))
  if (!is.null(.seen[[label]])) stop("Two outputs would share the label ", label, ".", call. = FALSE)
  .seen[[label]] <- TRUE
  .opt <- paste0("#| ", sub("-.*$", "", label), "-cap: ", encodeString(caption, quote = "\""))
  cat(knitr::knit_child(text = c(paste0(.fence, "{r}"), paste0("#| label: ", label), .opt, code, .fence),
                        envir = parent.frame(), quiet = TRUE), sep = "\n")
  cat("\n")
}
if (.sel_used) {
  sel <- .selection_read$value
  al  <- if (is.null(sel$concept_aliases)) character(0) else sel$concept_aliases
  cr  <- selection_crowding(sel$selected, aliases = al)
  redundant <- if (nrow(cr)) sum(cr$n_forms) - nrow(cr) else 0L
  crowding <- data.frame(
    selected         = length(sel$selected),
    crowded_concepts = nrow(cr),
    redundant_slots  = redundant
  )
  .child("tbl selection crowding", "Concept crowding among the selected covariates", "knitr::kable(crowding)")
  if (nrow(cr)) {
    .child("tbl selection crowding forms", "Concepts that more than one selected covariate expresses",
           "knitr::kable(cr, row.names = FALSE)")
  }
}
```

Code

``` r
knitr::kable(crowding)
```

| selected | crowded_concepts | redundant_slots |
|---------:|-----------------:|----------------:|
|        4 |                0 |               0 |

Table 32: Concept crowding among the selected covariates

## Calibration

The model’s coefficients say which factors matter. **They do not say
whether the model is right.** The SAS job answers that with `%deciles`:
group patients by predicted risk and compare observed against expected
within each group.

Code

``` r
# the horizon, in the time unit of TIME. SAS: %deciles(..., time=10).

# An event at a time of zero, fitted on (0, one day], is counted here at one day:
# hzr_deciles() and hzr_gof() take only a right-censored response. The model is not refitted.
# The final pass groups by each patient's prediction averaged over the imputations,
# on the log scale, each imputation's predicted from the pooled estimates.
dec <- if (is.null(pool)) {
  hzr_deciles(hvtiRtemplates:::.right_censored_fit(reported), time = DECILE_TIME, groups = 10)
} else {
  .at_pool <- lapply(imputation_fits, function(f) hvtiRtemplates:::.hm_pooled_fit(list(f), pool, .stage))
  hvtiRtemplates:::.hm_pooled_deciles(lapply(.at_pool, hvtiRtemplates:::.right_censored_fit), time = DECILE_TIME,
                                      groups = 10)
}

# print(), NOT knitr::kable(). The print method carries the OVERALL chi-square,
# its degrees of freedom and its p value -- the one number that answers "does
# this model calibrate" -- and kable() renders only the per-group data frame,
# dropping it silently.
print(dec)
```

    Decile-of-risk calibration (risk grouped at time = 10 )
    800 subjects, all included.
    10 groups, 445 observed events, 445 expected

     group  n events expected observed_rate expected_rate  chi_sq p_value
         1 80     13     21.8         0.162         0.272 3.52000  0.0605
         2 80     27     30.7         0.338         0.383 0.44000  0.5070
         3 80     33     27.4         0.412         0.343 1.14000  0.2860
         4 80     36     40.7         0.450         0.508 0.53600  0.4640
         5 80     44     40.0         0.550         0.500 0.40400  0.5250
         6 80     48     42.5         0.600         0.531 0.70900  0.4000
         7 80     55     43.9         0.688         0.549 2.81000  0.0935
         8 80     56     56.5         0.700         0.706 0.00466  0.9460
         9 80     67     61.4         0.838         0.768 0.51000  0.4750
        10 80     66     80.2         0.825         1.000 2.51000  0.1130
     mean_survival mean_cumhaz
             0.829       0.272
             0.750       0.383
             0.689       0.343
             0.639       0.508
             0.590       0.500
             0.531       0.531
             0.470       0.549
             0.393       0.706
             0.293       0.768
             0.155       1.000

    Overall: chi-sq = 12.6 on 9 df, p = 0.182 

Table 33: Observed against expected events in ten groups of predicted
risk

A group where observed and expected diverge is a region of risk the
model gets wrong, and it is invisible in a coefficient table.

Code

``` r
# The table above, drawn: a point above the line is a group with more events
# than the model expects. Read the pattern, not one point: a run of points on
# one side at the high-risk end is a model that under-predicts the sickest
# patients, which the overall chi-square can pass.
.lim <- c(0, 1.05 * max(dec$events, dec$expected))
.fig <- ggplot2::ggplot(dec, ggplot2::aes(x = .data$expected, y = .data$events)) +
  ggplot2::geom_abline(slope = 1, intercept = 0, linetype = "dashed") +
  ggplot2::geom_point() +
  ggplot2::geom_text(ggplot2::aes(label = .data$group), nudge_x = 0.03 * .lim[[2]], hjust = 0) +
  ggplot2::coord_equal(xlim = .lim, ylim = .lim, clip = "off") +
  ggplot2::labs(x = "Expected events", y = "Observed events") +
  hvtiPlotR::theme_hv_manuscript(base_size = 12)
save_figure(.fig, "hm-calibration")
.fig
```

![](assets/0a8a3c207a8f19b3cca7e0f7b4d2e9af.png)

Figure 1: Observed against expected events in each group of predicted
risk, numbered from the lowest risk. The dashed line is perfect
calibration.

Code

``` r
# The parametric fit against the actuarial estimate over the whole follow-up,
# rather than at one horizon. This is the nearest available equivalent to the
# SAS `%check` step, which refits with `maxsteps=0` to compute Q-statistics for
# factors the screen may have overlooked -- that statistic has no R equivalent
# yet, so this checks the FIT rather than the omitted variables. Stated, rather
# than presented as the same thing.
# In the final pass `reported` is the pooled model, and this reads it on the first imputation's rows.
gof <- hzr_gof(hvtiRtemplates:::.right_censored_fit(reported))
knitr::kable(utils::tail(gof[, intersect(c("time", "km_surv", "par_surv",
                                           "cum_observed", "cum_expected",
                                           "residual"), names(gof))], 10),
             row.names = FALSE, digits = 5)
```

|   time | km_surv | par_surv | cum_observed | cum_expected | residual |
|-------:|--------:|---------:|-------------:|-------------:|---------:|
| 30.547 | 0.23153 |  0.20788 |          445 |     436.8933 | -8.10666 |
| 30.669 | 0.23153 |  0.20671 |          445 |     437.4062 | -7.59385 |
| 30.877 | 0.23153 |  0.20474 |          445 |     439.8158 | -5.18417 |
| 32.110 | 0.23153 |  0.19345 |          445 |     440.3094 | -4.69061 |
| 32.279 | 0.23153 |  0.19196 |          445 |     440.7580 | -4.24201 |
| 32.352 | 0.23153 |  0.19132 |          445 |     442.1107 | -2.88925 |
| 32.362 | 0.23153 |  0.19123 |          445 |     442.5689 | -2.43107 |
| 33.934 | 0.23153 |  0.17796 |          445 |     443.4321 | -1.56791 |
| 34.426 | 0.23153 |  0.17400 |          445 |     444.0743 | -0.92565 |
| 34.604 | 0.23153 |  0.17260 |          445 |     445.0000 | -0.00003 |

Table 34: Observed vs parametric, last ten event times

## Save

Code

``` r
# `hs` builds patient-level predictions from this model and `bh` bootstraps
# this screen, both by set. Each pass saves its own file, named in the pass
# chunk; only the final pass writes the hm.rds the hs jobs read.
# The final pass adds the fit to each imputation and the pool: `reported` is then the pooled model.
hm_art <- list(reported = reported, stage1 = stage1, stage2 = stage2,
               covariates = COVARIATES, audit = audit, deciles = dec, pass = PASS,
               imputations = imputation_fits, pool = pool)
hm_art <- hvtiRtemplates:::.attach_handoff_lineage(
  hm_art,
  data = .provenance_data,
  artifacts = .provenance_artifacts,
  analysis = list(
    time = list(variable = TIME),
    event = list(variable = EVENT, event = 1L, censored = 0L)
  ),
  cohort = cc,
  # hz's record, which hs rebuilds its rows from.
  selection = .up$selection
)
# Each file is written out, not computed, so the job's run sheet can see which
# pass saves the hm.rds the hs jobs read.
if (PASS == "final") {
  saveRDS(hm_art, set_path("estimates", "hm.rds"))
} else if (PASS == "check") {
  saveRDS(hm_art, set_path("estimates", "hm-check.rds"))
} else {
  saveRDS(hm_art, set_path("estimates", "hm-first.rds"))
}
```

## About this run

| Group | Item | Value |
|:---|:---|:---|
| Run | Started | 2026-12-16 10:22:41 EST |
|  | Ended | 2026-12-16 10:23:15 EST |
|  | Duration | 34 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Job | File | hm.dead.hz.qmd |
|  | Template | hm |
|  | Subject | dead |
|  | Type | hz |
|  | hvtiRtemplates | 1.7.6 |
| Dataset `imputed_mean` | Version file | imputed_mean_20261216.parquet |
|  | Version date | 2026-12-16 |
|  | Source file | imputed_mean.rds |
|  | Rows kept | 800 rows on 800 patients |
|  | WHERE | none |
|  | sha256 | 9e9d7197162e |
|  | Manifest | current |
| Upstream | Handoff | `dead-hz/hz.rds` (hazard-shape-model), rendered 2026-12-16 10:20:50 -0500, data imputed_mean_20261216.parquet |
|  | Handoff | `dead-hz/hm-selection.rds` (selection), rendered not recorded, data imputed_mean_20261216.parquet |
| Reproducibility | renv | not active |
|  | Packages | TemporalHazard 1.4.2, hvtiRutilities 1.5.33, numDeriv 2016.8-1.1, hvtiPlotR 2.8.29 |
