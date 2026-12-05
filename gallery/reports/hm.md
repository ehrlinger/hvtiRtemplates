# Multivariable hazard model

# Multivariable hazard model

Published

2026-12-05 09:04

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
hvtiRtemplates 1.7.1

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

## Cohort

Code

``` r
# The checksum of every dataset in manifest.yaml is checked before anything is
# read, so a result can name the data that produced it. It stops on a mismatch.
hvtiRutilities::verify_manifest(file.path(.root, "manifest.yaml"))
.cfg <- study_config(start = .root)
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
# Start/stop calibration needs an hzr_deciles() that subtracts H(start).
hvtiRtemplates:::.check_start_engine(START)
.provenance_data <- c(if (exists(".provenance_data")) .provenance_data else list(), list(job_data$provenance),
                      if (!is.null(job_data$provenance_join)) list(job_data$provenance_join))
knitr::kable(job_data$record, col.names = c("Data", ""))
```

| Data                |                                          |
|:--------------------|:-----------------------------------------|
| Source              | dataset `study` (built_20261205.parquet) |
| Rows read           | 800                                      |
| ID                  | `patient_id`                             |
| Identifiers dropped | none                                     |
| `!is.na(creat_pr)`  | removed 75                               |
| Rows kept           | 725 rows on 725 patients                 |

Table 1: The data this job read, as hz read it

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
.censoring <- hz_art$censoring
.n_zero <- sum(hvtiRtemplates:::.zero_time_events(d, TIME, EVENT))
# This job rebuilds its response from TIME and EVENT, and can rebuild an interval
# only for an event at time zero. An hz fit with any other interval-censored row
# used Shape B, whose bounds are not in TIME and EVENT: a fit here would be on a
# different response, and would converge without saying so.
.hz_status <- hz_art$deterministic$data$status
.n_interval <- sum(.hz_status == 2, na.rm = TRUE)
if (.n_interval != .n_zero) {
  stop("hz fitted ", .n_interval, " interval-censored row(s), and this job can rebuild ", .n_zero, " from ", TIME,
       " and ", EVENT, ", the events at a time of zero. hz used Shape B, which this template does not carry ",
       "forward: it fits Surv(", TIME, ", ", EVENT, ") and would fit a different response.", call. = FALSE)
}
if (.n_zero > 0) {
  if (is.null(.censoring)) {
    stop("The data have events at a ", TIME, " of zero, and hz.rds does not record how hz fitted them. ",
         "Render the hz job again with this version of hvtiRtemplates, then this one.", call. = FALSE)
  }
  hvtiRtemplates:::.zero_time_warning(.n_zero, TIME, .censoring$one_day)
}
```

| quantity     |   n |
|:-------------|----:|
| n_analysable | 725 |
| n_events     | 406 |
| n_censored   | 319 |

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
marking the rows it filled. Those `ms_*` flags are themselves covariates
here. It also means a yes/no variable can show a third value: 0, 1, or
the mean. One real column reads `0.714`, the share of the cohort with
hypertension, not any one patient’s status. That is expected, not a data
error.

What changes in R is how these columns are read. In SAS they are numbers
and enter the model as numbers. R can read them as factors instead, and
it treats a factor as a set of categories (R calls this dummy-coding).
That turns “this value was imputed” into its own category with its own
coefficient, which is a different model from the SAS one, and nothing in
the output would say so. The chunk below converts the model’s columns
back to plain numbers, so the fit matches the SAS job.

Code

``` r
audit <- covariate_audit(d, unlist(COVARIATES))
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

| variable | storage | n_levels | noninteger_levels | action          |
|:---------|:--------|---------:|:------------------|:----------------|
| age      | numeric |       63 | NA                | left as numeric |
| creat_pr | numeric |      147 | NA                | left as numeric |
| hx_chf   | integer |        2 |                   | left as numeric |
| lvef     | numeric |       53 | NA                | left as numeric |
| hx_dm    | integer |        2 |                   | left as numeric |

Table 4: Covariate storage and the conversion applied

One column can be genuinely categorical, and there a factor is the right
call. The `action` column records what was done to each one. Read it
before you read any coefficient.

Code

``` r
# What concept grouping structurally CANNOT catch. Grouping works on
# transformations; two candidates that are the same information under unrelated
# names share no affix relationship and are invisible to it.
#
# `male` and `female` are the case that got through a real screen: exact
# complements, both offered, and 101 of 500 replicates selected BOTH. A design
# holding both is singular, and nothing in the output said so.
collinear <- pool_collinear_pairs(dd, unlist(COVARIATES))
if (nrow(collinear)) {
  knitr::kable(collinear, row.names = FALSE, digits = 4)
} else {
  knitr::kable(data.frame(result = "no candidate pair reaches |r| = 0.99"))
}
```

| result                                 |
|:---------------------------------------|
| no candidate pair reaches \|r\| = 0.99 |

Table 5: Candidate pairs at \|r\| \>= 0.99

An exact `complement` is a coding duplicate and one of the pair should
simply not be a candidate. A high correlation between genuinely
different measurements is a judgment call about what the model can
identify — make it here, not after reading a coefficient.

## Phases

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
knitr::kable(data.frame(
  parameter = names(coef(hz_fit)),
  from_hz   = unname(coef(hz_fit))
), digits = 6)
```

| parameter        |   from_hz |
|:-----------------|----------:|
| early.log_mu     | -3.547533 |
| early.log_t_half | -5.413998 |
| early.nu         |  2.693648 |
| early.m          | -0.219787 |
| late.log_mu      | -2.566396 |
| late.log_tau     |  0.000000 |
| late.gamma       |  1.000000 |
| late.alpha       |  1.000000 |
| late.eta         |  0.880007 |

Table 6: Shape parameters inherited from the hz job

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
| 1: shapes fixed at hz | TRUE | -1412.830 | 6.56e-06 | TRUE | 9 | 0 |
| 2: shapes freed from stage 1 | TRUE | -1408.074 | 7.65e-11 | FALSE | 13 | 2 |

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
| 4.756088 | 0.41348 | 4 |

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
reported <- stage1   # Demo: stage2 if the table above favors it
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
knitr::kable(est[order(-abs(est$estimate)), ], digits = 6, row.names = FALSE)
```

| parameter      |  estimate |       se |   iqr | hr_per_iqr |
|:---------------|----------:|---------:|------:|-----------:|
| early.creat_pr |  0.797222 | 0.780562 |  0.45 |   1.431539 |
| late.hx_chf    |  0.711495 | 0.115123 |  1.00 |   2.037033 |
| late.hx_dm     |  0.434981 | 0.117121 |  0.00 |         NA |
| early.hx_chf   |  0.272520 | 0.683040 |  1.00 |   1.313270 |
| early.age      |  0.085236 | 0.023592 | 17.00 |   4.258914 |
| late.age       |  0.039221 | 0.004663 | 17.00 |   1.947903 |
| late.lvef      | -0.019301 | 0.005406 | 14.00 |   0.763219 |

Table 9: Covariate estimates with standard errors and hazard ratios per
interquartile range, largest first

### As the SAS listing prints them

The three tables a `%final` step’s listing printed for the final model:
its Parameter Estimate Summary, then the asymptotic covariance and
correlation matrices. They are how a fit is checked against the SAS one,
parameter by parameter, and the correlations say which estimates the
data cannot separate.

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
.sas_letter <- c(early = "E", constant = "C", late = "L")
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
knitr::kable(theta_sas, digits = c(0, 0, 0, 0, 6, 6, 3, 4), row.names = FALSE)
```

| phase | parameter | label | scale       |   estimate |       se |       z |      p |
|:------|:----------|:------|:------------|-----------:|---------:|--------:|-------:|
| early | E0        |       | ln(mu)      | -10.390540 | 2.147614 |  -4.838 | 0.0000 |
| early | age       |       | coefficient |   0.085236 | 0.023592 |   3.613 | 0.0003 |
| early | creat_pr  |       | coefficient |   0.797222 | 0.780562 |   1.021 | 0.3071 |
| early | hx_chf    |       | coefficient |   0.272520 | 0.683040 |   0.399 | 0.6899 |
| late  | L0        |       | ln(mu)      |  -4.327136 | 0.421164 | -10.274 | 0.0000 |
| late  | age       |       | coefficient |   0.039221 | 0.004663 |   8.411 | 0.0000 |
| late  | hx_chf    |       | coefficient |   0.711495 | 0.115123 |   6.180 | 0.0000 |
| late  | lvef      |       | coefficient |  -0.019301 | 0.005406 |  -3.570 | 0.0004 |
| late  | hx_dm     |       | coefficient |   0.434981 | 0.117121 |   3.714 | 0.0002 |

Table 10: Free parameters of the reported fit, by phase, on the scale
PROC HAZARD estimates them, with Wald Z and p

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
| early.E0 | 4.612246 | -0.045143 | -0.925764 | -0.463015 | -0.039021 | 0.000523 | 0.004988 | 0.000039 | 0.002691 |
| early.age | -0.045143 | 0.000557 | 0.002632 | 0.003243 | 0.000489 | -0.000007 | -0.000019 | 0.000000 | -0.000020 |
| early.creat_pr | -0.925764 | 0.002632 | 0.609277 | 0.098837 | 0.003815 | -0.000034 | -0.001903 | -0.000014 | -0.001200 |
| early.hx_chf | -0.463015 | 0.003243 | 0.098837 | 0.466544 | 0.009157 | -0.000079 | -0.006527 | -0.000055 | 0.001377 |
| late.L0 | -0.039021 | 0.000489 | 0.003815 | 0.009157 | 0.177379 | -0.001385 | -0.021427 | -0.001544 | -0.002947 |
| late.age | 0.000523 | -0.000007 | -0.000034 | -0.000079 | -0.001385 | 0.000022 | 0.000035 | 0.000000 | -0.000004 |
| late.hx_chf | 0.004988 | -0.000019 | -0.001903 | -0.006527 | -0.021427 | 0.000035 | 0.013253 | 0.000272 | -0.000277 |
| late.lvef | 0.000039 | 0.000000 | -0.000014 | -0.000055 | -0.001544 | 0.000000 | 0.000272 | 0.000029 | -0.000004 |
| late.hx_dm | 0.002691 | -0.000020 | -0.001200 | 0.001377 | -0.002947 | -0.000004 | -0.000277 | -0.000004 | 0.013717 |

Table 11: Asymptotic variance-covariance matrix of the free parameters,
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
| early.E0 | 1.0000 | -0.8910 | -0.5523 | -0.3156 | -0.0431 | 0.0522 | 0.0202 | 0.0034 | 0.0107 |
| early.age | -0.8910 | 1.0000 | 0.1429 | 0.2013 | 0.0492 | -0.0658 | -0.0069 | -0.0015 | -0.0074 |
| early.creat_pr | -0.5523 | 0.1429 | 1.0000 | 0.1854 | 0.0116 | -0.0093 | -0.0212 | -0.0034 | -0.0131 |
| early.hx_chf | -0.3156 | 0.2013 | 0.1854 | 1.0000 | 0.0318 | -0.0250 | -0.0830 | -0.0148 | 0.0172 |
| late.L0 | -0.0431 | 0.0492 | 0.0116 | 0.0318 | 1.0000 | -0.7053 | -0.4419 | -0.6783 | -0.0598 |
| late.age | 0.0522 | -0.0658 | -0.0093 | -0.0250 | -0.7053 | 1.0000 | 0.0649 | -0.0115 | -0.0072 |
| late.hx_chf | 0.0202 | -0.0069 | -0.0212 | -0.0830 | -0.4419 | 0.0649 | 1.0000 | 0.4366 | -0.0205 |
| late.lvef | 0.0034 | -0.0015 | -0.0034 | -0.0148 | -0.6783 | -0.0115 | 0.4366 | 1.0000 | -0.0063 |
| late.hx_dm | 0.0107 | -0.0074 | -0.0131 | 0.0172 | -0.0598 | -0.0072 | -0.0205 | -0.0063 | 1.0000 |

Table 12: Asymptotic correlation matrix of the free parameters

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
  stop("CANDIDATES names columns the cohort does not have: ", paste(.unknown, collapse = ", "), ".", call. = FALSE)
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
  not_in_model <- hzr_score_candidates(reported, scope = .scope, data = .data)
  not_in_model$p_value <- hvtiRtemplates:::.format_p(not_in_model$p_value)
}
knitr::kable(not_in_model, digits = 6, row.names = FALSE)
```

| phase | variable | estimate | std_error | z_stat | p_value | q_stat | reason |
|:---|:---|---:|---:|---:|:---|---:|:---|
| early | iv_opyrs | -0.046751 | 0.030228 | -1.546616 | .12 | 2.392020 | NA |
| early | female | -0.100791 | 0.583057 | -0.172866 | .9 | 0.029883 | NA |
| early | bmi | -0.118674 | 0.068356 | -1.736126 | .083 | 3.014135 | NA |
| early | hx_dm | -0.720923 | 0.668039 | -1.079164 | .3 | 1.164594 | NA |
| early | nyha_pr | -0.146093 | 0.373022 | -0.391648 | .7 | 0.153388 | NA |
| early | lvef | -0.011752 | 0.030071 | -0.390787 | .7 | 0.152715 | NA |
| early | plvmassi | -0.007881 | 0.009746 | -0.808615 | .4 | 0.653859 | NA |
| early | reop | -1.429519 | 0.686225 | -2.083163 | .037 | 4.339569 | NA |
| early | iv_reop | -0.378946 | 0.062115 | -6.100762 | \<.001 | 37.219301 | NA |
| early | vent | 0.747022 | 0.617200 | 1.210339 | .2 | 1.464922 | NA |
| early | icu_hours | 0.019591 | 0.014355 | 1.364751 | .2 | 1.862544 | NA |
| early | male | 0.100791 | 0.583057 | 0.172866 | .9 | 0.029883 | NA |
| early | nonwhite | 0.407624 | 0.671207 | 0.607299 | .5 | 0.368812 | NA |
| early | prior_ops | -0.367026 | 0.377822 | -0.971426 | .3 | 0.943669 | NA |
| early | match_pair | 0.715612 | 0.577094 | 1.240026 | .2 | 1.537664 | NA |
| early | complication | -0.189875 | 0.659755 | -0.287796 | .8 | 0.082827 | NA |
| early | los | -0.030737 | 0.112066 | -0.274272 | .8 | 0.075225 | NA |
| early | log_los | -0.275529 | 0.859037 | -0.320741 | .7 | 0.102875 | NA |
| early | cpb_time | 0.001640 | 0.013339 | 0.122956 | \>.9 | 0.015118 | NA |
| early | lvedd | NA | NA | NA | NA | NA | missing_values |
| early | lvesd | NA | NA | NA | NA | NA | missing_values |
| early | la_diam | NA | NA | NA | NA | NA | missing_values |
| early | rvsp | NA | NA | NA | NA | NA | missing_values |
| early | e_e | NA | NA | NA | NA | NA | missing_values |
| early | reint | -1.258696 | 0.723777 | -1.739066 | .082 | 3.024349 | NA |
| early | iv_reint | -0.336990 | 0.056117 | -6.005080 | \<.001 | 36.060985 | NA |
| late | iv_opyrs | -0.005376 | 0.006127 | -0.877333 | .4 | 0.769714 | NA |
| late | female | -0.074408 | 0.105743 | -0.703670 | .5 | 0.495152 | NA |
| late | bmi | 0.001990 | 0.011440 | 0.173931 | .9 | 0.030252 | NA |
| late | nyha_pr | -0.013881 | 0.064659 | -0.214682 | .8 | 0.046088 | NA |
| late | plvmassi | 0.002269 | 0.001841 | 1.232780 | .2 | 1.519748 | NA |
| late | creat_pr | 0.226812 | 0.153717 | 1.475518 | .14 | 2.177154 | NA |
| late | reop | -0.638585 | 0.111502 | -5.727113 | \<.001 | 32.799825 | NA |
| late | iv_reop | -0.093992 | 0.007617 | -12.339286 | \<.001 | 152.257984 | NA |
| late | vent | 0.085478 | 0.116622 | 0.732950 | .5 | 0.537216 | NA |
| late | icu_hours | -0.005296 | 0.003021 | -1.753163 | .080 | 3.073582 | NA |
| late | male | 0.074408 | 0.105743 | 0.703672 | .5 | 0.495154 | NA |
| late | nonwhite | 0.017006 | 0.126713 | 0.134207 | .9 | 0.018011 | NA |
| late | prior_ops | -0.044848 | 0.076395 | -0.587045 | .6 | 0.344622 | NA |
| late | match_pair | 0.140708 | 0.105366 | 1.335422 | .2 | 1.783353 | NA |
| late | complication | 0.096324 | 0.127248 | 0.756980 | .4 | 0.573018 | NA |
| late | los | 0.014731 | 0.021783 | 0.676228 | .5 | 0.457284 | NA |
| late | log_los | 0.126360 | 0.152723 | 0.827376 | .4 | 0.684551 | NA |
| late | cpb_time | -0.002582 | 0.002347 | -1.099956 | .3 | 1.209904 | NA |
| late | lvedd | NA | NA | NA | NA | NA | missing_values |
| late | lvesd | NA | NA | NA | NA | NA | missing_values |
| late | la_diam | NA | NA | NA | NA | NA | missing_values |
| late | rvsp | NA | NA | NA | NA | NA | missing_values |
| late | e_e | NA | NA | NA | NA | NA | missing_values |
| late | reint | -0.543084 | 0.124094 | -4.376388 | \<.001 | 19.152769 | NA |
| late | iv_reint | -0.101667 | 0.007185 | -14.150537 | \<.001 | 200.237699 | NA |

Table 13: Variables not in the final model, scored against it by phase,
with Q statistics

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

if (!file.exists(sel_rds)) {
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
    sel_rds, "selection", hvtiRutilities::study_config(start = .root), "the companion hm selection runner"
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
knitr::kable(not_run)
```

| selection | how | slentry | slstay | max_steps |
|:---|:---|---:|---:|---:|
| not run | Run hm.dead.hz.runner.R, the companion selection runner, which writes hm-selection.rds | 0.1 | 0.07 | 50 |

Table 14: Selection has not been run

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
if (file.exists(sel_rds)) {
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
if (file.exists(sel_rds)) {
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
dec <- hzr_deciles(hvtiRtemplates:::.right_censored_fit(reported), time = DECILE_TIME, groups = 10)

# print(), NOT knitr::kable(). The print method carries the OVERALL chi-square,
# its degrees of freedom and its p value -- the one number that answers "does
# this model calibrate" -- and kable() renders only the per-group data frame,
# dropping it silently.
print(dec)
```

    Decile-of-risk calibration (risk grouped at time = 10 )
    725 subjects, all included.
    10 groups, 406 observed events, 406 expected

     group  n events expected observed_rate expected_rate chi_sq p_value
         1 73     13     20.6         0.178         0.282 2.7800  0.0957
         2 72     24     26.9         0.333         0.373 0.3040  0.5810
         3 73     28     26.3         0.384         0.360 0.1110  0.7400
         4 72     31     37.1         0.431         0.516 1.0200  0.3140
         5 73     45     35.1         0.616         0.481 2.8000  0.0945
         6 72     42     40.7         0.583         0.566 0.0394  0.8430
         7 73     54     40.5         0.740         0.554 4.5400  0.0331
         8 72     48     46.3         0.667         0.643 0.0634  0.8010
         9 73     61     65.0         0.836         0.890 0.2450  0.6210
        10 72     60     67.6         0.833         0.939 0.8540  0.3550
     mean_survival mean_cumhaz
             0.824       0.282
             0.746       0.373
             0.684       0.360
             0.634       0.516
             0.583       0.481
             0.526       0.566
             0.466       0.554
             0.392       0.643
             0.291       0.890
             0.151       0.939

    Overall: chi-sq = 12.7 on 9 df, p = 0.175 

Table 15: Observed against expected events in ten groups of predicted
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

![](assets/365f6950369feb518261d6cb7faa6e1e.png)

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
gof <- hzr_gof(hvtiRtemplates:::.right_censored_fit(reported))
knitr::kable(utils::tail(gof[, intersect(c("time", "km_surv", "par_surv",
                                           "cum_observed", "cum_expected",
                                           "residual"), names(gof))], 10),
             row.names = FALSE, digits = 5)
```

|   time | km_surv | par_surv | cum_observed | cum_expected | residual |
|-------:|--------:|---------:|-------------:|-------------:|---------:|
| 30.215 | 0.23065 |  0.21448 |          406 |     398.1513 | -7.84872 |
| 30.547 | 0.23065 |  0.21135 |          406 |     398.7981 | -7.20194 |
| 30.669 | 0.23065 |  0.21021 |          406 |     399.3141 | -6.68592 |
| 30.877 | 0.23065 |  0.20828 |          406 |     401.6213 | -4.37866 |
| 32.110 | 0.23065 |  0.19724 |          406 |     402.1162 | -3.88375 |
| 32.279 | 0.23065 |  0.19578 |          406 |     402.5654 | -3.43462 |
| 32.352 | 0.23065 |  0.19515 |          406 |     403.9055 | -2.09446 |
| 32.362 | 0.23065 |  0.19506 |          406 |     404.3658 | -1.63416 |
| 34.426 | 0.23065 |  0.17818 |          406 |     405.0066 | -0.99341 |
| 34.604 | 0.23065 |  0.17680 |          406 |     406.0000 | -0.00002 |

Table 16: Observed vs parametric, last ten event times

## Save

Code

``` r
# `hs` builds patient-level predictions from this model and `bh` bootstraps
# this screen, both by set.
hm_art <- list(reported = reported, stage1 = stage1, stage2 = stage2,
               covariates = COVARIATES, audit = audit, deciles = dec)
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
saveRDS(hm_art, set_path("estimates", "hm.rds"))
```

## About this run

| Group | Item | Value |
|:---|:---|:---|
| Run | Started | 2026-12-05 09:04:28 EST |
|  | Ended | 2026-12-05 09:04:47 EST |
|  | Duration | 19 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Job | File | hm.dead.hz.qmd |
|  | Template | hm |
|  | Subject | dead |
|  | Type | hz |
|  | hvtiRtemplates | 1.7.1 |
| Dataset `built` | Version file | built_20261205.parquet |
|  | Version date | 2026-12-05 |
|  | Source file | built.rds |
|  | Rows kept | 725 rows on 725 patients |
|  | WHERE | `!is.na(creat_pr)` |
|  | sha256 | d99147a5c095 |
|  | Manifest | current |
| Upstream | Handoff | `dead-hz/hz.rds` (hazard-shape-model), rendered 2026-12-05 09:04:08 -0500, data built_20261205.parquet |
| Reproducibility | renv | not active |
|  | Packages | TemporalHazard 1.3.2, hvtiRutilities 1.5.31, numDeriv 2016.8-1.1, hvtiPlotR 2.8.26 |
