# Multiphase parametric hazard fit

# Multiphase parametric hazard fit

Published

2026-12-04 22:24

An `hz` job produces a parametric fit and persists it. The life table it
is read against is an `ac` job, the figures over it are `hp`, and the
covariate model built on its shape parameters is `hm`; none of those
belong here. **Nor does SAS parity**, which is a job of its own.

**This job chooses the shape.** A shape held fixed here takes a
canonical value only: `nu` or `m` at -1, 0 or 1, and `eta` at 1. The
estimates it saves are what `hm` then holds the shapes at while it tests
covariate transforms, so `hm` is where a fixed value can be any number.

Code

``` r
SUBJECT <- "dead_segments"
TYPE    <- "hz"
.in <- knitr::current_input(dir = TRUE)
suppressPackageStartupMessages({
  library(TemporalHazard)
  library(hvtiRutilities)
})
# numDeriv is a Suggests of TemporalHazard, not a hard dependency. Without it,
# interval- or left-censored multiphase fits SILENTLY produce no standard
# errors: the fit succeeds, `converged` is TRUE, and vcov() is simply absent.
# A model reported without uncertainty is not a smaller result, it is a
# different one -- so this is a hard stop rather than a warning.
if (!requireNamespace("numDeriv", quietly = TRUE)) {
  stop("numDeriv is not installed. Interval-censored multiphase fits will ",
       "produce no standard errors, and will not tell you so. Install it ",
       "before reading anything below.", call. = FALSE)
}
# The study root is the nearest directory above this file holding _study.yml,
# so the job renders the same from the Render button, quarto render, or
# render_job(), at any depth, with no path in this document to edit.
# Without the guard in .job_setup(), an unedited job renders green over a
# meaningless analysis. In THIS file the unedited `theta0` is a vector of
# neutral 1s and the unedited `phases` are all-neutral shapes: that is a
# well-formed model, so it fits, converges, reports standard errors and saves an
# .rds for `hp` and `hm` to read. Nothing errors, and nothing in the output says
# the numbers describe no study.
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
# An `hz` job ALWAYS persists: `hp` plots what it writes and `hm` fixes its
# shape parameters at these converged values, both by set. The write itself is
# in the `save` chunk at the foot of this file, not here.
# The draft banners, if any, and the box under the title, after all the code above.
.job$notice
```

**final** · data `segments` `segments_20261204.parquet`, dated
2026-12-04 · rendered by gallery on gallery · hvtiRtemplates 1.7.0

## Study choices

Edit these values for this study before rendering.

Code

``` r
# MIGRATE-BEGIN: hz-data
# Demo: the dataset this job reads, by the name _study.yml registers it under.
# "built" is the study's built dataset, whatever its file is called. A file name
# with its extension, such as "match_set.rds", reads an unregistered file from
# the study's datasets folder, and marks the report a draft.
DATASET <- "segments"
# MIGRATE-END: hz-data

# Demo: a named subset of the study dataset, such as the CABG patients alone,
# saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole.
# Only the study dataset has analysis sets, so any other DATASET needs NULL
# here. WHERE then filters the set's rows further. A subset that several jobs
# share belongs in an analysis set, so each reads the same patients; WHERE
# suits a subset only this job uses, or a first look.
ANALYSIS_SET <- NULL

# Demo: rows to keep, dplyr::filter() style, or NULL to keep every row:
#   WHERE <- quote(age >= 18)
#   WHERE <- rlang::exprs(age >= 18, hx_chf == 1)
# WHERE applies to the whole job, every table and figure. To report a subgroup
# beside the whole cohort, add a second job named for it, such as subject
# "cabg", and give that job the WHERE.
WHERE <- quote(!is.na(creat_pr))

# Demo: the identifier of the unit this job counts, one column. Usually the patient, "ccfid".
# Where a patient enters the study once per operation, name the study's "ccfidu" (the ccfid and
# operation date together), so each operation is its own unit. If the data has no "ccfid" column,
# the job uses MRN, then eMRN; name another column, such as "randid", if the study uses one.
ID <- "patient_id"

# Demo: the column or columns that make each row unique, checked as the data are read.
# KEY <- ID means one row per ID. Repeated measures add the visit's time or date,
# for example KEY <- c(ID, "iv_echo"): ID still names the patient or operation, KEY the row.
KEY <- c(ID, "iv_start")

# Optional, and needs no edit: NULL reads the cohort alone. To join one
# registered ancillary dataset (echoes, labs), name it in JOIN. The cohort
# above decides the patients, one row each; the joined records of other
# patients are dropped and counted in the data table.
#   JOIN_VARS: the cohort columns each joined row carries; NULL carries all,
#     and a column both datasets have stops, so list only those the job needs.
#   REDUCE: NULL keeps a row per joined record, keyed on that dataset's key;
#     list(rule = "first", by = "echo_date") keeps one row per patient ("last",
#     or "nearest" with to = a cohort date column). WHERE on a joined column
#     filters the records first, so "last" with WHERE echo_type == "TTE"
#     keeps each patient's last TTE. A tie stops: picking one record
#     silently would be a hidden choice; by = c("echo_date", "echo_seq")
#     breaks it. This job models one row per
#     patient, so a long JOIN without REDUCE stops here.
#   JOIN_KEY: overrides the joined dataset's registered key.
JOIN <- NULL
JOIN_VARS <- NULL
REDUCE <- NULL
JOIN_KEY <- NULL

# This job CHOOSES the shape, so a shape is held here only at a canonical value:
# `nu` or `m` at -1, 0 or 1, and `eta` at 1, as SAS's FIXNU, FIXM and FIXETA do.
# In R that is the value plus its name in `fixed`, e.g.
#   hzr_phase("cdf", t_half = 1, nu = 1, m = 0, fixed = "nu")
# Fit the candidates and keep the one the data support. Any other held value is
# an hm job's: hm holds each shape at the estimate this job saves (nu = 1.438631,
# say). TemporalHazard checks neither, because it cannot see which job it is in.
# MIGRATE-BEGIN: hz-model
# Model phases and fixed parameters.
# Demo: phases and the fixed set on each.
phases <- list(
  early = hzr_phase("cdf", t_half = 0.04, nu = 1, m = 1),
  late  = hzr_phase("g3", tau = 1, gamma = 1, alpha = 1, eta = 1,
                    fixed = c("tau", "gamma", "alpha"))
)

# Starting values in the order returned by hzr_theta_names(phases).
# Demo: starting values from the SAS estimates.
theta0 <- c(log(0.05), log(0.04), 1, 1,
            log(0.035), log(1), 1, 1, 1)
# MIGRATE-END: hz-model

# MIGRATE-BEGIN: hz-response
# Demo: time and event for the rows this job analyses.
TIME   <- "iv_dead"

EVENT  <- "dead"

# Optional: the SAS job's WEIGHT variable, NULL for none. It is applied as PROC
# HAZARD applies it, as the value of an event: an event row weighs its WEIGHT,
# and a censored row weighs 1 whatever its WEIGHT. That is not a case weight,
# which would weight the censored rows too and fit a different model.
WEIGHT <- NULL
# MIGRATE-END: hz-response

# Demo: one day in TIME's unit: 1 / 365.2425 in years, 12 / 365.2425 in months,
# 1 in days. An event at a time of zero, a death on the day of operation, is
# fitted as interval-censored between 0 and ONE_DAY; hazard() would drop it.
ONE_DAY <- 1 / 365.2425

# Demo: the death indicator and its time. When EVENT is not death (reoperation,
# say), a death ends that event's follow-up, and the cohort section counts how
# many censored patients the death censored. Ignored when EVENT is DEATH.
DEATH      <- "dead"
DEATH_TIME <- "iv_dead"

# Optional: NULL for one row per patient. For SAS `lcensor <start>; time <stop>;`,
# the time-varying covariate layout, name the start here and the stop as TIME:
# each row is one segment of a patient's follow-up, and the fit takes
# Surv(START, TIME, EVENT). KEY must then include START, and EXPECTED counts
# rows (segments), as SAS counts observations. hm, hp and hs take START from
# this job. Pointing TIME at the stop and leaving START NULL fits every
# segment from time zero: a different model, which converges without complaint.
# MIGRATE-BEGIN: hz-start
START  <- "iv_start"
# MIGRATE-END: hz-start

# Optional, as in ac: the counts of the SAS reference, to have the job stop when
# the rows it reads differ, e.g. list(n = 69, n_events = 50, n_censored = 19).
# NULL reports the counts the job finds and checks them against nothing.
EXPECTED <- list(n = 1823L, n_events = 406L, n_censored = 1417L)

# Optional: the times, in TIME's unit, at which the nomogram below gives survival
# and hazard with their limits, as a SAS job's %hazpred step printed them. The
# default is 30 days, 3 and 6 months, then yearly to 10 years, written in days
# and multiplied by ONE_DAY, so it holds whatever TIME's unit is. A time past the
# longest follow-up is left out, because the fit has no data there to speak for it.
HORIZONS <- c(30, 365.2425 / 4, 365.2425 / 2, 365.2425 * 1:10) * ONE_DAY

# Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher);
# options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package.
# SAVE_FIGURES <- FALSE saves none; FIGURES keeps only the figures whose names
# start with one of its entries, e.g. FIGURES <- c("hz-fit").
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
# With START, a patient has a row per segment and KEY must say so.
hvtiRtemplates:::.check_start_settings(START, KEY, JOIN, REDUCE)
job_data <- hvtiRtemplates::read_job_data(.cfg, dataset = DATASET, analysis_set = ANALYSIS_SET,
                                          where = WHERE, id_col = ID, key_cols = KEY, join = JOIN, join_cols = JOIN_VARS,
                                          reduce = REDUCE, join_key_cols = JOIN_KEY,
                                          one_row_per_patient = is.null(START))
d <- job_data$data
.provenance_data <- c(if (exists(".provenance_data")) .provenance_data else list(), list(job_data$provenance),
                      if (!is.null(job_data$provenance_join)) list(job_data$provenance_join))
knitr::kable(job_data$record, col.names = c("Data", ""))
```

| Data                |                                                |
|:--------------------|:-----------------------------------------------|
| Source              | dataset `segments` (segments_20261204.parquet) |
| Rows read           | 2,014                                          |
| ID                  | `patient_id`                                   |
| Identifiers dropped | none                                           |
| `!is.na(creat_pr)`  | removed 191                                    |
| Rows kept           | 1,823 rows on 725 patients                     |

Table 1: The data this job read

Code

``` r
# unnumbered: its child chunk carries its own label and caption
if (!is.null(job_data$attrition)) {
  .fence <- strrep("`", 3)
  cat(knitr::knit_child(text = c(
    paste0(.fence, "{r}"), "#| label: tbl-data-attrition",
    paste0("#| tbl-cap: ", encodeString(paste0("Analysis set `", ANALYSIS_SET, "`: exclusions, in order"), quote = "\"")),
    "knitr::kable(job_data$attrition)", .fence
  ), envir = environment(), quiet = TRUE), sep = "\n")
}
```

Code

``` r
cc <- cohort_counts(d, time_col = TIME, event_col = EVENT)
if (!is.null(EXPECTED)) assert_cohort(d, expected = EXPECTED, time_col = TIME, event_col = EVENT)

# An EVENT at a time of zero, a death on the day of operation, is kept: the
# response below fits it as interval-censored between 0 and ONE_DAY, because
# hazard() drops a time of zero, as PROC HAZARD does, and the early hazard would
# lose every such death. The data are left as read.
# A censored time of zero (no follow-up) and a negative time are errors in the
# data. Their fix belongs in the dataset build, not here: a job reshapes data and
# never corrects it, and every job reading the cohort must see the same follow-up.
# Only rows the cohort counts are checked: a row with no EVENT is not analyzed.
.zero <- hvtiRtemplates:::.zero_time_events(d, TIME, EVENT)
# The unit the figures label time and hazard with, read from ONE_DAY so it cannot
# disagree with it: a fit in days must not be drawn as though it were in years.
.unit <- c(years = 1 / 365.2425, months = 12 / 365.2425, days = 1)
.unit <- names(.unit)[abs(ONE_DAY / .unit - 1) < 0.01]
.time_lab <- if (length(.unit)) tools::toTitleCase(.unit) else "Time"
.rate_lab <- if (length(.unit)) paste0("%/", sub("s$", "", .unit)) else "% per unit of time"
.t <- as.numeric(d[[TIME]])[!is.na(d[[EVENT]])]
.n_zero <- sum(.t == 0, na.rm = TRUE) - sum(.zero)
.n_neg  <- sum(.t < 0, na.rm = TRUE)
if (.n_zero + .n_neg > 0) {
  stop(TIME, " has ", .n_zero, " censored time(s) of exactly zero and ", .n_neg, " negative time(s). ",
       "Correct them in the dataset build, not in this job. A censored time of zero is a patient with no ",
       "follow-up; a negative time is an error in the data: trace each to its source.",
       call. = FALSE)
}
if (any(.zero)) {
  if (!is.null(START)) {
    stop(sum(.zero), " event(s) at a ", TIME, " of zero, and START is set: this template does not combine ",
         "interval censoring with start/stop rows. Correct them in the dataset build.", call. = FALSE)
  }
  hvtiRtemplates:::.zero_time_warning(sum(.zero), TIME, ONE_DAY)
}

knitr::kable(data.frame(
  quantity = c("n_analysable", "n_events", "n_censored"),
  n        = c(cc$n, cc$n_events, cc$n_censored)
))
```

| quantity     |    n |
|:-------------|-----:|
| n_analysable | 1823 |
| n_events     |  406 |
| n_censored   | 1417 |

Table 2: Analysable patients, events and censored patients

Code

``` r
# unnumbered: its child chunk carries its own label and caption
# When EVENT is not death, why each censored patient was censored. A death ends
# follow-up for a reoperation, so a reader of the fit needs to know how much of
# the censoring is death rather than the close of follow-up. Nothing when EVENT is death.
.death_cens <- hvtiRtemplates:::.death_censoring(d, TIME, EVENT, DEATH, DEATH_TIME, ONE_DAY)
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
anyway: a gate that passes silently tells the reader nothing about what
it passed on.

**An event flag that is 0/1 in SAS may arrive as `logical`**, because
`read_clinical_data()` infers binary columns as logical while `Surv()`
requires a numeric status. The `as.numeric()` coercions below are not
decoration.

Code

``` r
# Flags what a reader could learn about one patient, by column and count. It changes no number.
# The table above counts events and censored patients, over the rows fitted, and the figure's
# axis and its last Kaplan-Meier steps end at the longest follow-up.
cat(hvtiRtemplates:::.identifiability_notice(
  hvtiRtemplates:::.identifiability_check(d[!is.na(d[[TIME]]) & !is.na(d[[EVENT]]), , drop = FALSE], cells = EVENT, extremes = TIME,
                                          upper_only = TRUE)
))
```

WarningBefore this goes in a manuscript

A number published from this report can point to one patient: a count of
3, an age of 94, the one longest follow-up. The checks below found such
numbers here. Nothing has been changed. For each, decide whether to
publish it as it is, round or group it, or leave it out.

- This report shows the smallest or largest value of `iv_dead`, and 137
  patients lie far beyond the rest (more than 3 interquartile ranges
  past the quartiles), so the value shown is likely one patient’s own.
  Round it, or report it as a bound such as “more than”, before it is
  published.

## Model

⚠️ **A SAS hazard fit is always three-phase.** An absent phase sits in
the model at zero rather than being removed, so classify from the sums
table, never from the parameter block, because a phase that contributed
nothing still prints nothing.

Code

``` r
# your phases, and the `fixed` set on each.

# The names, IN ORDER, that theta must supply. Read from the package rather
# than written as a literal: the count and the order are properties of the
# phase specification above, and a hand-written vector silently mis-assigns
# every value if the specification changes.
#
# hzr_theta_names() is exported from TemporalHazard 1.2.8 on. This job once
# reached the internal it replaced, which later changed shape and stopped every
# render here, so the floor is checked with a sentence a study author can act on.
if (utils::packageVersion("TemporalHazard") < "1.3.2") {
  stop("This job needs TemporalHazard 1.3.2 or later for hzr_theta_names(), ",
       "which states the order and count of `theta` below. Installed: ",
       utils::packageVersion("TemporalHazard"), ".", call. = FALSE)
}
theta_names <- hzr_theta_names(phases)
theta_table <- data.frame(
  position  = seq_along(theta_names),
  parameter = theta_names
)
knitr::kable(theta_table)
```

| position | parameter        |
|---------:|:-----------------|
|        1 | early.log_mu     |
|        2 | early.log_t_half |
|        3 | early.nu         |
|        4 | early.m          |
|        5 | late.log_mu      |
|        6 | late.log_tau     |
|        7 | late.gamma       |
|        8 | late.alpha       |
|        9 | late.eta         |

Table 3: Position and name of each parameter in theta

⚠️ **`theta` is positional, and the scales are not uniform.** For an
`early` + `late` pair the order is

    early.log_mu, early.log_t_half, early.nu, early.m,
    late.log_mu,  late.log_tau,     late.gamma, late.alpha, late.eta

Note the asymmetry: the late phase logs `mu` and `tau` but carries
`gamma`, `alpha` and `eta` on the natural scale. Wrapping the wrong
element in `log()` produces a fit, not an error.

## Starting values

Code

``` r
# unnumbered: ships no output; the table in the commented Shape B is a diagnostic only
# ---- Shape A: seed from the SAS job's converged estimates -------------------
# your SAS estimates, on their NATURAL scale, wrapped per `theta_names`
# above -- log() for the log-scale positions, bare for the rest.

# MIGRATE-BEGIN: hz-seed-b
# ---- Shape B: neutral shapes, data-derived time scale -----------------------
# Demo: delete Shape A above and uncomment this.
#
# ev_times <- sort(as.numeric(d[[TIME]][as.numeric(d[[EVENT]]) == 1]))
# t_half_0 <- as.numeric(stats::quantile(ev_times, 0.25))
# theta0   <- c(log(1), log(t_half_0), 1, 1,
#               log(1), log(1), 1, 1, 1)
# knitr::kable(data.frame(
#   n_events_used = length(ev_times), t_half_start = t_half_0,
#   note = "derived from the data; shapes start neutral at 1"))
# MIGRATE-END: hz-seed-b

if (length(theta0) != length(theta_names)) {
  stop("theta0 has ", length(theta0), " values but the phase specification ",
       "needs ", length(theta_names), ": ",
       paste(theta_names, collapse = ", "), call. = FALSE)
}

# A FIXED parameter is held at the value its phase declares. hazard() takes a
# fixed value from theta whenever theta is given, and ignores the phase's
# (TemporalHazard#743), so a value edited in `phases` alone changed nothing.
# Each fixed position of theta0 is therefore filled from its phase here, and
# theta0 supplies only mu and the starting values of the free parameters.
# The table below shows what is held, and what theta0 had said. The
# alternative-model check below fills its own theta the same way.
fill_fixed <- function(theta, phases) {
  names_ <- hzr_theta_names(phases)
  if (length(theta) != length(names_)) {
    stop("theta has ", length(theta), " values but its phases need ", length(names_), ": ",
         paste(names_, collapse = ", "), call. = FALSE)
  }
  rows <- list()
  for (nm in names(phases)) {
    for (p in phases[[nm]]$fixed) {
      is_log <- paste0(nm, ".log_", p) %in% names_
      at <- match(paste0(nm, if (is_log) ".log_" else ".", p), names_)
      if (is.na(at)) next
      value <- phases[[nm]][[p]]
      rows[[length(rows) + 1L]] <- data.frame(parameter = names_[at], held_at = value,
                                              theta0_had = if (is_log) exp(theta[[at]]) else theta[[at]])
      theta[at] <- if (is_log) log(value) else value
    }
  }
  list(theta = theta, held = do.call(rbind, rows))
}
.filled <- fill_fixed(theta0, phases)
theta0 <- .filled$theta
held_values <- .filled$held
```

Code

``` r
if (is.null(held_values)) {
  knitr::kable(data.frame(note = "No parameter is fixed: every value in theta0 is a starting value."))
} else {
  knitr::kable(held_values, digits = 6, row.names = FALSE)
}
```

| parameter    | held_at | theta0_had |
|:-------------|--------:|-----------:|
| late.log_tau |       1 |          1 |
| late.gamma   |       1 |          1 |
| late.alpha   |       1 |          1 |

Table 4: Fixed parameters, held at the values their phases declare, on
the natural scale

## Response

Code

``` r
# unnumbered: ships no output; the table in the commented Shape B is a diagnostic only
# ---- Shape A: no interval censoring -----------------------------------------
# SAS `time <t>; event <e>;` maps straight onto Surv(time, status). Nothing
# below needs the interval machinery and `objective = "sas"` does not apply.
# MIGRATE-BEGIN: hz-response-a
# Demo: your time and status variables.
# MIGRATE-END: hz-response-a
resp <- data.frame(time   = as.numeric(d[[TIME]]),
                   status = as.numeric(d[[EVENT]]))
stopifnot(all(resp$status %in% c(0, 1)), !anyNA(resp$time))

# ---- Shape C: start/stop, for time-varying covariates -----------------------
# No edit here: START in the study choices turns it on. SAS
# `lcensor <start>; time <stop>; event <e>;` maps onto Surv(start, time, status),
# and each row contributes H(stop) - H(start). Shape A's time is the stop.
if (!is.null(START)) {
  resp$start <- as.numeric(d[[START]])
  hvtiRtemplates:::.check_start_stop(resp$start, resp$time, START, TIME)
}

# MIGRATE-BEGIN: hz-response-b
# ---- Shape B: interval-censored ---------------------------------------------
# Demo: delete Shape A above and uncomment this, from SAS's
#   time <upper>; icensor <flag>=<lower>;
# Expressed as Surv(type = "interval2"): an exact event is (t, t), a
# right-censored row is (t, NA), an interval-censored row is (lo, hi).
#
# ⚠️ Do NOT pass the bounds through time_lower/time_upper. time_lower is an
# ENTRY time for left truncation, not an interval bound, and using it that way
# fits a different model without complaining.
#
# status_sas <- ifelse(!is.na(d$<flag>) & d$<flag> == 1, 2,
#               ifelse(d$<event> == 1, 1, 0))
# lo   <- ifelse(status_sas == 2, d$<lower>, d$<upper>)
# hi   <- ifelse(status_sas == 0, NA,        d$<upper>)
# resp <- data.frame(lo = lo, hi = hi)
# knitr::kable(as.data.frame(table(`SAS status` = status_sas)))
# MIGRATE-END: hz-response-b

# No edit here: an event at a time of zero, counted in the cohort section, is
# fitted as interval-censored on (0, ONE_DAY]. Every other row stays exact or
# right-censored. time and status keep the right-censored reading, with these
# events at ONE_DAY, for the counts and the Kaplan-Meier overlay below.
# Shape B builds its own interval response, and would make each of these an
# exact event at zero, which hazard() drops: code them there as (0, ONE_DAY].
if (any(.zero) && !"status" %in% names(resp)) {
  if (!isTRUE(all(resp$hi[.zero] > 0))) {
    stop(sum(.zero), " event(s) at a ", TIME, " of zero, and Shape B replaced the response with an upper bound ",
         "of zero for some, which hazard() drops. Code each as lo = 0, hi = ONE_DAY in Shape B.", call. = FALSE)
  }
} else if (any(.zero)) {
  resp$lo <- ifelse(.zero, 0, resp$time)
  resp$hi <- ifelse(.zero, ONE_DAY, ifelse(resp$status == 1, resp$time, NA))
  resp$time[.zero] <- ONE_DAY
}

# ONE source of truth for the response formula. Every hazard() call below uses
# it, so the Shape A / Shape B choice above is made once and only once. Three
# literal formulas would be three chances to edit two of them -- and while the
# mismatched call usually errors on a missing column, an author who edits all
# three INCONSISTENTLY gets no such warning.
surv_formula <- if (all(c("lo", "hi") %in% names(resp))) {
  if (!is.null(START)) stop("START is set and Shape B replaced the response: this template does not combine ",
                            "interval censoring with start/stop rows.", call. = FALSE)
  if (!"status" %in% names(resp) && !is.null(WEIGHT)) {
    stop("WEIGHT is set and Shape B replaced the response: PROC HAZARD weights an interval-censored row too, ",
         "and this template reads the weight from EVENT alone. Port the weighting by hand.", call. = FALSE)
  }
  Surv(lo, hi, type = "interval2") ~ 1
} else if (!is.null(START)) {
  Surv(start, time, status) ~ 1
} else {
  Surv(time, status) ~ 1
}

# No edit here: WEIGHT, as PROC HAZARD applies it. NULL without one, and every
# hazard() call below then fits unit weights. An event at a time of zero is an
# event, so it keeps its weight on (0, ONE_DAY].
wts <- hvtiRtemplates:::.sas_event_weights(d, EVENT, WEIGHT)
```

Code

``` r
# The response build is the step that fails SILENTLY. Get it wrong -- mark an
# interval-censored death as right-censored at its upper bound, the opposite
# claim -- and the fit still converges, on a number that is simply wrong.
#
# So the two event counts are compared here rather than left for the reader to
# compare. A WARNING, not a stop: the cohort gate is defined on its own
# variables, and a study where those legitimately differ from the fitted pair
# should say so here rather than be blocked.
n_fitted <- if ("status" %in% names(resp)) {
  sum(resp$status == 1, na.rm = TRUE)
} else {
  sum(!is.na(resp$hi), na.rm = TRUE)
}
knitr::kable(data.frame(
  source = c("cohort gate", "response as built"),
  n_events = c(cc$n_events, n_fitted)
))
if (!identical(as.integer(n_fitted), as.integer(cc$n_events))) {
  warning("The response carries ", n_fitted, " events but the cohort gate ",
          "counted ", cc$n_events, ". Reconcile before reading the fit.",
          call. = FALSE)
}
```

| source            | n_events |
|:------------------|---------:|
| cohort gate       |      406 |
| response as built |      406 |

Table 5: Events in the cohort gate against events in the response as
built

Code

``` r
# The objective is a log-likelihood. A positive one is impossible: it signals a
# response that was mis-specified rather than a fit. Assert it, instead of
# reporting a plateau as a result.
check_fit <- function(f, label) {
  o <- f$fit$objective
  if (!is.finite(o) || o > 0) {
    stop(label, ": objective is ", o, ", which is not a log-likelihood.",
         call. = FALSE)
  }
  invisible(f)
}

# A Quarto callout, for the verdicts below that say what a result means and
# what to do about it.
callout <- function(type, title, body) {
  cat("\n::: {.callout-", type, " title=\"", title, "\"}\n", paste(body, collapse = "\n\n"), "\n:::\n\n", sep = "")
}
```

## Fit

### Fit 1 — deterministic

The reported fit. One start, from `theta0`, so the result is
reproducible from the file alone.

Code

``` r
# No `condition` in control: SAS's CONDITION= option has no equivalent in
# hazard(), which ignores the element with a warning in the report. The fit
# reports the conditioning of its Hessian afterwards instead, as rcond below.
fit_det <- hazard(surv_formula, data = resp, weights = wts, dist = "multiphase",
                  phases = phases, theta = theta0, fit = TRUE,
                  control = list(conserve = TRUE,
                                 n_starts = 1, maxit = 2000))
check_fit(fit_det, "deterministic")
summary(fit_det)
```

    Multiphase hazard model (2 phases)
      observations: 1823 
      predictors:   0 
      dist:         multiphase 
      phase 1:      early - cdf (early risk)
      phase 2:      late - g3 (late risk)
      engine:       native-r-m2 
      converged:    TRUE 
      gradient:     relative 3.33e-06 (SAS/C requires <= 6.06e-06; met)
      log-lik:      -1503.29 
      Limit check: none
      Not done in this run: none
      evaluations: fn=6, gr=1

    Coefficients (internal scale):

      Phase: early (cdf)
                   estimate std_error     z_stat      p_value
      log_mu     -3.5475335 0.6503545 -5.4547689 4.903658e-08
      log_t_half -5.4139983 2.4642231 -2.1970406 2.801755e-02
      nu          2.6936482 2.3449563  1.1486987 2.506803e-01
      m          -0.2197872 0.4695844 -0.4680462 6.397515e-01

      Phase: late (g3)
                estimate  std_error    z_stat      p_value
      log_mu  -2.5663963 0.17126260 -14.98515 9.181351e-51
      log_tau  0.0000000         NA        NA           NA
      gamma    1.0000000         NA        NA           NA
      alpha    1.0000000         NA        NA           NA
      eta      0.8800072 0.05681756  15.48830 4.161762e-54

Code

``` r
# There is no logLik() method for class "hazard": the log-likelihood is
# fit$fit$objective.
#
# rcond and pd are read OFF THE FIT rather than recomputed from vcov(): vcov()
# includes every FIXED parameter as an all-NA row and column, and rcond()
# cannot take an NA matrix. The fit's own values are computed on the free
# parameters, which is also what SAS's condition number refers to.
#
# A multiphase fit reports how many times the optimizer evaluated the function
# and its gradient, not an iteration count. Each value is read through .one(),
# so a field a fit does not carry shows as "not reported" rather than changing
# the number of rows and stopping the render.
.one <- function(x, ...) if (length(x) == 1L && !is.na(x)) format(x, ...) else "not reported"
knitr::kable(data.frame(
  quantity = c("log-likelihood", "converged", "function evaluations", "gradient evaluations", "rcond", "pd"),
  value    = c(.one(fit_det$fit$objective, digits = 10), .one(fit_det$fit$converged),
               .one(fit_det$fit$counts["function"]), .one(fit_det$fit$counts["gradient"]),
               .one(fit_det$fit$rcond, digits = 6), .one(fit_det$fit$pd))
))
```

| quantity             | value        |
|:---------------------|:-------------|
| log-likelihood       | -1503.288163 |
| converged            | TRUE         |
| function evaluations | 6            |
| gradient evaluations | 1            |
| rcond                | 1.70357e-05  |
| pd                   | TRUE         |

Table 6: Convergence quantities of the reported fit

### Fit 2 — did the starting point matter?

Code

``` r
# The probes run at n_starts = 1 ON PURPOSE. Multi-start is what makes the
# reported fit robust -- it perturbs around its start until it escapes small
# basins -- which is exactly what would HIDE a second basin from this check. A
# single start goes where its starting point leads, so it is the thing that
# actually finds another optimum if one is there.
#
# Only the FREE positions move. hazard() holds a fixed parameter at the value
# theta gives it, so a probe that moved one would fit a different model, and
# could beat the reported fit without the reported fit being in the wrong
# basin. The held positions are each phase's `fixed` set, plus the shape a g3
# `constraint` derives from the others, which hazard() would replace anyway.
held <- unlist(lapply(names(phases), function(nm) {
  ph <- phases[[nm]]
  derived <- switch(if (is.null(ph$constraint)) "none" else ph$constraint,
                    alpha_gamma_eta = "alpha", eta_gamma = "eta", character(0))
  p <- c(ph$fixed, derived)
  paste0(nm, ".", c(p, paste0("log_", p)))
}))
free <- !(theta_names %in% held)

# Demo: widen or add probes if your model has more phases or free parameters.
# Every row must differ from every other row: a duplicated start is a fit that
# costs time and tests nothing. Move only positions where `free` is TRUE.
probes <- rbind(theta0, theta0 + 0.5 * free, theta0 - 0.5 * free)
if (anyDuplicated(probes)) {
  stop("Two probe rows are identical: that fit costs time and tests nothing.",
       call. = FALSE)
}
.moved <- theta_names[!free][colSums(probes[, !free, drop = FALSE] != rep(theta0[!free], each = nrow(probes))) > 0]
if (length(.moved)) {
  stop("A probe moves a fixed parameter (", paste(.moved, collapse = ", "), "), so it fits a different ",
       "model and its log-likelihood cannot be compared with the reported fit's.", call. = FALSE)
}
```

Code

``` r
# The fits are kept, not only their log-likelihoods: a probe that beats the
# reported fit is where the next theta0 comes from.
probe_fits <- lapply(seq_len(nrow(probes)), function(i) {
  f <- try(hazard(surv_formula, data = resp, weights = wts, dist = "multiphase",
                  phases = phases, theta = probes[i, ], fit = TRUE,
                  control = list(conserve = TRUE,
                                 n_starts = 1, maxit = 2000)), silent = TRUE)
  if (inherits(f, "try-error")) NULL else f
})
```

    Warning in .hzr_safe_solve(hess_result * ss): Hessian is not positive-definite
    at the optimum; standard errors may be unreliable

    Warning in .hzr_safe_solve(hess_result * ss): Non-positive variance estimates;
    the optimum may not be a proper maximum

    Warning in .hzr_safe_solve(hess_result * ss): Hessian is not positive-definite
    at the optimum; standard errors may be unreliable

    Warning in .hzr_safe_solve(hess_result * ss): Non-positive variance estimates;
    the optimum may not be a proper maximum

Code

``` r
probe_ll <- vapply(probe_fits, function(f) if (is.null(f)) NA_real_ else f$fit$objective, numeric(1))

probe_table <- data.frame(
  probe       = seq_len(nrow(probes)),
  logLik      = probe_ll,
  vs_reported = probe_ll - fit_det$fit$objective,
  converged   = vapply(probe_fits, function(f) if (is.null(f)) NA else isTRUE(f$fit$converged), logical(1))
)
knitr::kable(probe_table, digits = 6)
```

| probe |    logLik | vs_reported | converged |
|------:|----------:|------------:|:----------|
|     1 | -1503.288 |       0e+00 | TRUE      |
|     2 | -1503.288 |      -1e-06 | TRUE      |
|     3 | -1503.288 |       0e+00 | TRUE      |

Table 7: Log-likelihood of each single-start probe fit against the
reported fit

Code

``` r
# unnumbered: a callout, not a table
# What the probes say, and what to do about it. Two log-likelihoods within
# `tol` are the same optimum: optimizer noise is far smaller, and a real
# second basin is far larger.
tol <- 1e-3
gap <- probe_table$vs_reported
fitted <- !is.na(gap)
conv <- fitted & probe_table$converged %in% TRUE
reported_conv <- isTRUE(fit_det$fit$converged)
# A probe that beat the reported fit is a restart to try whether or not it
# converged. A lower or tying probe says something only if it converged: one
# that stopped early has established no optimum.
better <- which(fitted & gap > tol)
worse <- which(conv & gap < -tol)
unconv <- which(fitted & !conv & !(gap > tol))
failed <- which(!fitted)
if (length(better)) {
  best <- better[which.max(gap[better])]
  new_theta <- coef(probe_fits[[best]])
  values <- format(unname(new_theta), digits = 8)
  commas <- c(rep(",", length(values) - 1L), " ")
  callout("warning", "The reported fit is not the best optimum found", c(
    sprintf(paste("Probe %d reached a log-likelihood %.4g higher than the reported fit, so the reported fit sits",
                  "in a lower basin and nothing below should be read yet."), best, gap[best]),
    if (!conv[[best]]) {
      paste("That probe did not converge either, so its estimates are a better place to start, not an optimum:",
            "the re-seeded fit is what settles it.")
    },
    paste("**Re-seed `theta0` from that probe** in the study choices, and render again. Its estimates, in",
          "`theta0`'s order and on its scales:"),
    paste0("```r\ntheta0 <- c(\n", paste0("  ", values, commas, "  # ", names(new_theta), collapse = "\n"), "\n)\n```"),
    paste("Once the reported fit ties every probe, the start no longer matters. If a re-seeded fit is beaten",
          "again, the surface has several optima: try more probes in `edit-multistart`, and say in the Model",
          "section which one is reported and why.")
  ))
} else if (length(worse)) {
  callout("note", "The reported fit is the best optimum found, and it is not the only one", c(
    sprintf("Probe%s %s converged at a lower log-likelihood (by up to %.4g).",
            if (length(worse) > 1L) "s" else "", paste(worse, collapse = ", "), -min(gap[worse])),
    paste("Nothing needs to change: the reported fit beats them. Record in the Model section that the likelihood",
          "has more than one optimum, and that the reported fit is the highest of those found.")
  ))
} else if (any(conv) && !length(unconv) && reported_conv) {
  callout("tip", "The starting values did not matter",
          sprintf(paste("Every probe that fitted converged to the reported log-likelihood within %g, so the result",
                        "does not depend on where the search began."), tol))
}
```

TipThe starting values did not matter

Every probe that fitted converged to the reported log-likelihood within
0.001, so the result does not depend on where the search began.

Code

``` r
if (!reported_conv) {
  callout("caution", "The reported fit did not converge",
          paste("Its log-likelihood is where the optimizer stopped, not an optimum, so no probe can be compared",
                "with it. Raise `maxit` in `fit-deterministic`, or re-seed `theta0`, and render again."))
}
if (length(unconv)) {
  callout("caution", sprintf("%d of %d probes did not converge", length(unconv), nrow(probe_table)),
          paste(sprintf("Probe%s %s stopped without converging, so %s nothing about the starting values.",
                        if (length(unconv) > 1L) "s" else "", paste(unconv, collapse = ", "),
                        if (length(unconv) > 1L) "they establish" else "it establishes"),
                "Raise `maxit` in `tbl-multistart`, or narrow the step in `edit-multistart`."))
}
if (length(failed)) {
  callout("caution", sprintf("%d of %d probes did not fit", length(failed), nrow(probe_table)), c(
    sprintf("Probe%s %s raised an error.", if (length(failed) > 1L) "s" else "", paste(failed, collapse = ", ")),
    paste("A probe half a unit away on the fitting scale can leave the region where the likelihood is",
          "defined, usually on a shape such as `nu` or `m`. Narrow the step in `edit-multistart` (for example",
          "`0.25 * free`) so the check tests something.",
          if (length(failed) == nrow(probe_table)) "**No probe fitted, so this check has tested nothing.**")
  ))
}
```

### Is every phase used?

Code

``` r
# A phase that carries almost none of the hazard anywhere has left the model:
# its mu sits at the boundary of zero, the Hessian turns near-singular there,
# and the standard errors of the OTHER phases degrade with it, while the fitted
# curve looks fine. SAS keeps an absent phase in the model at zero; here it is
# better removed.
# Optional, and needs no edit: the share below which a phase is reported as unused.
SHARE_MIN <- 0.01
# A fit that could not compute the shares, or one from a TemporalHazard that did
# not report them, has none; the table then says so rather than stopping.
phase_share <- fit_det$fit$phase_share
if (is.null(phase_share)) phase_share <- data.frame(phase = names(phases), share = NA_real_)
knitr::kable(phase_share[c("phase", "share")], digits = 4, row.names = FALSE)
```

| phase |  share |
|:------|-------:|
| early | 0.9820 |
| late  | 0.9841 |

Table 8: The largest share of the cumulative hazard each phase carries
at any observed time

Code

``` r
# unnumbered: a callout, not a table
unused <- phase_share$phase[is.finite(phase_share$share) & phase_share$share < SHARE_MIN]
if (length(unused)) {
  several <- length(unused) > 1L
  title <- sprintf("Phase%s %s carr%s almost none of the hazard", if (several) "s" else "",
                   paste0("`", unused, "`", collapse = ", "), if (several) "y" else "ies")
  callout("warning", title, c(
    sprintf("Nowhere in follow-up does %s carry more than %g of the cumulative hazard.",
            if (several) "any of them" else "it", SHARE_MIN),
    paste("**Refit without it**: remove it from `phases` and its positions from `theta0`, and compare the two",
          "in the alternative-model check below. A phase at zero is not harmless here as it is in SAS. Its mu",
          "sits on a boundary, `rcond` above drops, and the standard errors of the other phases are no longer",
          "reliable.")
  ))
} else if (!any(is.finite(phase_share$share))) {
  callout("caution", "The fit reported no phase shares",
          "Whether every phase is used cannot be told from this fit; read the figure under *Fit against the data*.")
} else {
  callout("tip", "Every phase carries part of the hazard",
          sprintf("Each phase carries at least %g of the cumulative hazard at some observed time.", SHARE_MIN))
}
```

TipEvery phase carries part of the hazard

Each phase carries at least 0.01 of the cumulative hazard at some
observed time.

Code

``` r
# What TemporalHazard changed or found at a boundary: the alpha = 1 rewrite of a
# g3 phase, a conserved phase that vanished, a shape at a corner. Each record
# says what was held and why; the fit is right, but a number in the estimates
# below may sit under another name than the SAS listing uses.
held <- fit_det$fit$held
if (length(held)) {
  callout("note", "What the fit held or rewrote", vapply(held, function(h) {
    paste0("**", h$mechanism, "**: ", if (is.null(h$detail)) "no detail recorded" else h$detail)
  }, character(1)))
}
```

### Would another phase help, or one fewer?

A phase the model lacks is the failure no check above catches: the fit
converges and spreads the hazard over the phases it has. It shows in the
figure under *Fit against the data*, as a curve that leaves the
Kaplan-Meier band, late for a missing constant phase or early for a
missing early one. To test it, fit the alternative here.

Code

``` r
# Optional, and needs no edit: NULL skips the check. To compare a model with a
# phase added or removed, name its phases and starting values here, in the
# order hzr_theta_names(ALT_PHASES) gives, for example a constant phase added:
#   ALT_PHASES <- c(phases, list(constant = hzr_phase("constant")))
#   ALT_THETA  <- c(theta0, log(0.01))  # theta0 already holds the fixed values
ALT_PHASES <- NULL
ALT_THETA  <- NULL
```

Code

``` r
# unnumbered: its child chunk carries its own label and caption
if (!is.null(ALT_PHASES)) {
  # Held at the values ALT_PHASES declares, as theta0 is at those of `phases`, so
  # the model compared here is the one that adopting it would fit.
  alt_theta <- if (is.null(ALT_THETA)) NULL else fill_fixed(ALT_THETA, ALT_PHASES)$theta
  fit_alt <- hazard(surv_formula, data = resp, weights = wts, dist = "multiphase",
                    phases = ALT_PHASES, theta = alt_theta, fit = TRUE,
                    control = list(conserve = TRUE, n_starts = 1, maxit = 2000))
  check_fit(fit_alt, "alternative")
  # fixed_mask is reported from TemporalHazard 1.2.13 on; without it the count would be 0.
  n_free <- function(f) {
    if (is.null(f$fit$fixed_mask)) stop("The alternative-model check needs TemporalHazard 1.2.13 or later.", call. = FALSE)
    sum(!f$fit$fixed_mask)
  }
  alt <- data.frame(
    model  = c("reported", "alternative"),
    phases = c(length(phases), length(ALT_PHASES)),
    free   = c(n_free(fit_det), n_free(fit_alt)),
    logLik = c(fit_det$fit$objective, fit_alt$fit$objective),
    converged = c(isTRUE(fit_det$fit$converged), isTRUE(fit_alt$fit$converged))
  )
  alt$AIC <- -2 * alt$logLik + 2 * alt$free
  .fence <- strrep("`", 3)
  cat(knitr::knit_child(text = c(
    paste0(.fence, "{r}"), "#| label: tbl-alt-model",
    "#| tbl-cap: \"The reported model against the alternative\"", "knitr::kable(alt, digits = 4)", .fence
  ), envir = environment(), quiet = TRUE), sep = "\n")
}
```

Code

``` r
# unnumbered: a callout, not a table
# The two models are nested by one mu only when the larger is the smaller plus
# one constant phase, and every phase they share has the same type, fixed set
# and fixed values. Only then is the smaller the larger with that mu at zero.
same_phase <- function(a, b) {
  identical(a$type, b$type) && setequal(a$fixed, b$fixed) &&
    all(vapply(a$fixed, function(p) isTRUE(all.equal(a[[p]], b[[p]])), logical(1)))
}
nested_by_mu <- function(big, small) {
  extra <- setdiff(names(big), names(small))
  length(extra) == 1L && all(names(small) %in% names(big)) && identical(big[[extra]]$type, "constant") &&
    all(vapply(names(small), function(nm) same_phase(big[[nm]], small[[nm]]), logical(1)))
}
if (!is.null(ALT_PHASES) && !all(alt$converged)) {
  callout("caution", "The comparison is inconclusive", paste(
    "The", paste(alt$model[!alt$converged], collapse = " and "), "fit did not converge, so its log-likelihood",
    "is where the optimizer stopped and no model can be chosen from it. Raise `maxit`, or start the alternative",
    "nearer its optimum with `ALT_THETA`, and render again."
  ))
} else if (!is.null(ALT_PHASES)) {
  big <- which.max(alt$free)
  small <- 3L - big
  model_phases <- list(phases, ALT_PHASES)
  df <- alt$free[big] - alt$free[small]
  lr <- 2 * (alt$logLik[big] - alt$logLik[small])
  # Nested by one mu, the smaller model holds it at zero, the boundary of its
  # range, so the reference is a 50:50 mixture of chi-square on 0 and on 1 df:
  # half the usual p. Otherwise no chi-square applies, and AIC decides.
  p <- if (df == 1L && nested_by_mu(model_phases[[big]], model_phases[[small]])) {
    stats::pchisq(lr, 1, lower.tail = FALSE) / 2
  }
  keep <- if (!is.null(p)) {
    if (p < 0.05) alt$model[big] else alt$model[small]
  } else {
    alt$model[which.min(alt$AIC)]
  }
  callout("note", sprintf("The %s model is preferred", keep), c(
    sprintf("Likelihood ratio %.4g on %d free parameter%s between them.", lr, df, if (df == 1L) "" else "s"),
    if (!is.null(p)) {
      sprintf(paste("p = %.4g, half the chi-square p on 1 df, because the smaller model holds the extra constant",
                    "phase's mu at zero, the boundary of its range."), p)
    } else {
      paste("The two are not the same model but for one constant phase's mu, with every shared phase held alike,",
            "so no chi-square applies; the choice is by AIC.")
    },
    if (keep == "alternative") {
      paste("**Make it the reported model**: copy `ALT_PHASES` and `ALT_THETA` into `phases` and `theta0` in the",
            "study choices, set both back to NULL, render again, and say in the Model section why the phase was",
            "added or removed.")
    } else {
      "Keep the reported model, and say in the Model section that the alternative was fitted and not chosen."
    }
  ))
}
```

### Fit 3 — `noconserve` sensitivity

⚠️ **This is a sensitivity, never a parity number.** A SAS `noconserve`
fit is only a conservation reference if it changes conservation *and
nothing else*, and in practice these fits often add a covariate at the
same time, which confounds the two changes.

Code

``` r
fit_nc <- hazard(surv_formula, data = resp, weights = wts, dist = "multiphase",
                 phases = phases, theta = theta0, fit = TRUE,
                 control = list(conserve = FALSE,
                                n_starts = 1, maxit = 2000))
check_fit(fit_nc, "noconserve")
```

Code

``` r
# Sum_i Lambda(t_i) is what `conserve` pins to the event count. Reporting it
# under BOTH settings is the only way a reader can tell "the control did
# nothing" from "the control had almost nothing to do" -- the two are identical
# in the likelihood column and mean opposite things.
# An interval-censored row counts at its upper bound when it is an event and at
# its lower bound when it is censored, as resp$time holds the events at time zero
# (at ONE_DAY). predict() without newdata reads every row at its lower bound, 0
# for an event at time zero. A Shape B response has no time column, so its
# bounds give the time.
.at_time <- if ("time" %in% names(resp)) resp$time else ifelse(is.na(resp$hi), resp$lo, resp$hi)
.at <- if (any(.zero) || !"status" %in% names(resp)) list(newdata = data.frame(time = .at_time)) else list()
sum_lambda <- c(
  sum(do.call(predict, c(list(fit_det, type = "cumulative_hazard"), .at))),
  sum(do.call(predict, c(list(fit_nc, type = "cumulative_hazard"), .at)))
)
# Whether conservation was APPLIED, not only asked for, which TemporalHazard
# records only in the fit's control record. From 1.3.2, which this template
# requires, it conserves interval- and left-censored rows too (TemporalHazard#750),
# each as one event (its WEIGHT, when set) at its upper bound, as HAZARD counts an ICENSOR row, so the
# events at a time of zero no longer turn it off. Under hazard()'s default
# objective such a conserved fit is constrained, a little below the likelihood's
# maximum, as in HAZARD. It is still off for a single-phase model or no events.
.applied <- function(f) {
  a <- f$spec$control$conserve_applied
  if (is.null(a)) isTRUE(f$spec$control$conserve) else isTRUE(a)
}
conservation <- data.frame(
  conserve   = c(TRUE, FALSE),
  applied    = c(.applied(fit_det), .applied(fit_nc)),
  sum_lambda = sum_lambda,
  events     = cc$n_events
)
# The fit conserves each row's hazard over the time it was at risk, as the
# expected-events table below counts it. With START a row enters at its start,
# so it adds H(stop) - H(start), not H(stop). With WEIGHT the fit conserves
# weighted events, so both sides carry the weights: sum(w * (H(stop) - H(start)))
# against sum(w * status), which need not be whole numbers.
if (!is.null(wts) || !is.null(START)) {
  .cw <- if (is.null(wts)) rep(1, nrow(resp)) else wts
  .exposure <- function(f) {
    .h <- function(t) unname(predict(f, newdata = data.frame(time = t), type = "cumulative_hazard"))
    .h(.at_time) - (if (is.null(START)) 0 else .h(resp$start))
  }
  conservation$sum_lambda <- c(sum(.cw * .exposure(fit_det)), sum(.cw * .exposure(fit_nc)))
  if (!is.null(wts)) conservation$events <- sum(wts * resp$status)
}
conservation$excess <- conservation$sum_lambda - conservation$events
knitr::kable(conservation, digits = 6)
if (!conservation$applied[[1L]]) {
  warning("Conservation of Events was asked for and NOT applied to the reported fit (TemporalHazard: ",
          fit_det$spec$control$conserve_disabled_reason, "). ",
          "The fit is not the conserved fit a SAS reference makes, and the noconserve row above is no contrast.",
          call. = FALSE)
}
```

| conserve | applied | sum_lambda | events |    excess |
|:---------|:--------|-----------:|-------:|----------:|
| TRUE     | TRUE    |    406.000 |    406 |  0.000000 |
| FALSE    | FALSE   |    405.996 |    406 | -0.004028 |

Table 9: Sum of the cumulative hazard against the event count, with and
without conservation

Code

``` r
# The table %hazplot printed (PROC MEANS SUM, PLOTG=1): each row's cumulative
# hazard over the time it was at risk, summed over the rows, is the number of
# events the model expects. Conservation pins the total to the observed count,
# so the total row checks the fit and the phase rows say how many events each
# phase accounts for. A phase expecting almost none has left the model.
# With START each row is at risk from its start, so it adds H(stop) - H(start).
# An interval-censored response (Shape B) has no observed event times to count,
# as %hazplot ran for no weighted or repeated-event fit; the table says so.
# With WEIGHT both sides carry each row's weight, as the fit conserves them:
# the observed count is the weighted events, so it need not be a whole number.
.cum_at <- function(t) {
  .d <- predict(fit_det, newdata = data.frame(time = t), type = "cumulative_hazard", decompose = TRUE)
  .d[setdiff(names(.d), "time")]
}
.w <- if (is.null(wts)) rep(1, nrow(resp)) else wts
if ("status" %in% names(resp)) {
  .stop <- .cum_at(resp$time)
  .start <- if (is.null(START)) 0 * .stop else .cum_at(resp$start)
  .expected <- colSums(.w * (.stop - .start))
  .ph <- setdiff(names(.expected), "total")
  expected_events <- data.frame(
    quantity = c("observed", "expected, all phases", paste("expected,", .ph)),
    count = c(sum(.w * resp$status), .expected[["total"]], unname(.expected[.ph]))
  )
  expected_events$share <- expected_events$count / .expected[["total"]]
  expected_events$share[1L] <- NA_real_
} else {
  expected_events <- data.frame(quantity = "not computed", count = NA_real_,
                                share = NA_real_)
}
knitr::kable(expected_events, digits = c(0, 2, 4), row.names = FALSE)
```

| quantity             |  count |  share |
|:---------------------|-------:|-------:|
| observed             | 406.00 |     NA |
| expected, all phases | 406.00 | 1.0000 |
| expected, early      |  19.54 | 0.0481 |
| expected, late       | 386.46 | 0.9519 |

Table 10: Observed events against the events the reported fit expects,
in total and by phase

Code

``` r
# unnumbered: a callout, not a table
# An event at time zero is fitted on (0, ONE_DAY], and this table and the
# expected-minus-observed figure below count it as an exact event at ONE_DAY,
# as a SAS job counts it at the small positive time it gives it. That is close
# to the fitted likelihood, not the same, so the report says so beside them.
if (any(.zero) && "status" %in% names(resp)) {
  .day <- format(ONE_DAY, digits = 4)
  .unconserved <- if (conservation$applied[[1L]]) "" else
    " Conservation was not applied to this fit, so the expected total need not equal the observed count."
  callout("note", "Events at time zero are counted at one day", paste0(
    "The ", sum(.zero), " event(s) at a time of zero were fitted as interval-censored on (0, ", .day, "], and this ",
    "table and the expected-minus-observed figure count them as exact events at ", .day, ", the upper bound of ",
    "that interval. The counts approximate the fitted likelihood rather than reproduce it.", .unconserved
  ))
}
```

## Estimates

Code

``` r
cf <- coef(fit_det)

# vcov() returns a scalar NA rather than a matrix when the Hessian could not be
# inverted, so diag() on it errors. That is a result ABOUT the fit, not a bug
# to route around: report it and carry on with what does not need curvature.
V <- vcov(fit_det)
se_available <- is.matrix(V) && nrow(V) == length(cf) && any(is.finite(diag(V)))

# NOTE the brace. At top level `if (a) x` <newline> `else y` is a PARSE ERROR:
# `else` must not start a line outside a block. knitr captures that error into
# the document and carries on, so the chunk "runs" and silently emits nothing.
se <- if (se_available) {
  setNames(sqrt(diag(V)), names(cf))
} else {
  setNames(rep(NA_real_, length(cf)), names(cf))
}

# A g3 phase with alpha held at 1 is G3 = (t/tau)^(gamma * eta): gamma and eta
# are one parameter. TemporalHazard fits it with tau at 1 and the product in ONE
# of the two, as PROC HAZARD does, and records that in fit$held. Which one
# depends on the fixed set: a fixed eta of 1.24 comes back as gamma = 1.24 and
# eta = 1, so `late.eta` alone would report 1. ETA below is the product, and its
# standard error is that of whichever of the two was estimated (the other is
# held, with no standard error).
late_product <- any(vapply(fit_det$fit$held, function(h) {
  identical(h$mechanism, "g3_alpha_one") && identical(h$phase, "late")
}, logical(1)))
eta_late <- if (late_product) cf[["late.gamma"]] * cf[["late.eta"]] else cf[["late.eta"]]
eta_late_se <- if (late_product) {
  s <- se[c("late.gamma", "late.eta")]
  if (any(is.finite(s))) s[is.finite(s)][[1L]] else NA_real_
} else {
  se[["late.eta"]]
}

# Demo: map your coefficients to their natural scale, and to the SAS names a
# reader will be comparing against. exp() where R reports a log, identity where
# it already reports the natural value.
est <- data.frame(
  parameter     = c("MUE", "THALF", "NU", "M", "MUL", "ETA"),
  estimate      = c(exp(cf[["early.log_mu"]]), exp(cf[["early.log_t_half"]]),
                    cf[["early.nu"]], cf[["early.m"]],
                    exp(cf[["late.log_mu"]]), eta_late),
  se_on_r_scale = c(se[["early.log_mu"]], se[["early.log_t_half"]],
                    se[["early.nu"]], se[["early.m"]],
                    se[["late.log_mu"]], eta_late_se),
  r_scale       = c("log", "log", "natural", "natural", "log", "natural"),
  row.names     = NULL
)
```

Code

``` r
# Saved as a data frame for an ar analysis report; the report formats it.
hvtiRtemplates:::.save_exhibit(as.data.frame(est), "table", set_path("documents", "tbl-estimates.rds"))
knitr::kable(est, digits = 6)
```

| parameter |  estimate | se_on_r_scale | r_scale |
|:----------|----------:|--------------:|:--------|
| MUE       |  0.028796 |      0.650354 | log     |
| THALF     |  0.004454 |      2.464223 | log     |
| NU        |  2.693648 |      2.344956 | natural |
| M         | -0.219787 |      0.469584 | natural |
| MUL       |  0.076812 |      0.171263 | log     |
| ETA       |  0.880007 |      0.056818 | natural |

Table 11: Parameter estimates on the natural scale, with standard errors
on the fitting scale

Code

``` r
# unnumbered: its child chunk carries its own label and caption
if (!se_available) {
  no_se <- data.frame(
    warning = "The Hessian could not be inverted: NO standard errors are available."
  )
  .fence <- strrep("`", 3)
  cat(knitr::knit_child(text = c(
    paste0(.fence, "{r}"), "#| label: tbl-estimates-no-se",
    "#| tbl-cap: \"Standard errors could not be computed\"", "knitr::kable(no_se)", .fence
  ), envir = environment(), quiet = TRUE), sep = "\n")
}
```

### As the SAS listing prints them

Code

``` r
# PROC HAZARD prints its tests on its own fitting scale: E0 = ln(muE),
# E2 = ln(THALF), E3 = ln(|NU|), E4 = ln(|M|), L0 = ln(muL), L4 = ln(ETA).
# TemporalHazard logs mu, t_half and tau too, but fits nu, m and eta as they
# are. At the optimum the scales describe one fit, and the standard errors carry
# across exactly by the Jacobian, so nu, m and eta are moved onto SAS's scale
# here. A free gamma or alpha stays on R's scale: no listing read so far shows
# how SAS prints one. `scale` names
# what each row is. A Z unlike the listing's is then a different fit, not a
# different scale. Only free parameters appear: a held one is not estimated.
.sas_letter <- c(early = "E", constant = "C", late = "L")
.sas_index <- c(log_mu = "0", log_t_half = "2", nu = "3", m = "4", log_tau = "1", gamma = "2", alpha = "3",
                eta = "4")
.free <- if (se_available) names(cf)[is.finite(diag(V))] else character(0)
.phase <- sub("\\..*$", "", .free)
.par <- sub("^[^.]*\\.", "", .free)
.to_log <- .par %in% c("nu", "m", "eta")
.jac <- ifelse(.to_log, 1 / cf[.free], 1)
theta_sas <- data.frame(
  parameter = .free,
  sas = ifelse(is.na(.sas_letter[.phase]) | is.na(.sas_index[.par]), "",
               paste0(.sas_letter[.phase], .sas_index[.par])),
  scale = ifelse(.to_log, paste0("ln(|", .par, "|)"),
                 ifelse(startsWith(.par, "log_"), paste0("ln(", sub("^log_", "", .par), ")"), .par)),
  estimate = unname(ifelse(.to_log, log(abs(cf[.free])), cf[.free])),
  se = if (length(.free)) unname(abs(.jac) * sqrt(diag(V)[.free])) else numeric(0)
)
theta_sas$z <- theta_sas$estimate / theta_sas$se
theta_sas$p <- 2 * stats::pnorm(-abs(theta_sas$z))
if (nrow(theta_sas)) {
  knitr::kable(theta_sas, digits = c(0, 0, 0, 6, 6, 3, 4), row.names = FALSE)
} else {
  knitr::kable(data.frame(note = "The Hessian could not be inverted: no standard errors, so no tests."))
}
```

| parameter        | sas | scale       |  estimate |       se |       z |      p |
|:-----------------|:----|:------------|----------:|---------:|--------:|-------:|
| early.log_mu     | E0  | ln(mu)      | -3.547533 | 0.650354 |  -5.455 | 0.0000 |
| early.log_t_half | E2  | ln(t_half)  | -5.413998 | 2.464223 |  -2.197 | 0.0280 |
| early.nu         | E3  | ln(\|nu\|)  |  0.990896 | 0.870550 |   1.138 | 0.2550 |
| early.m          | E4  | ln(\|m\|)   | -1.515095 | 2.136541 |  -0.709 | 0.4782 |
| late.log_mu      | L0  | ln(mu)      | -2.566396 | 0.171263 | -14.985 | 0.0000 |
| late.eta         | L4  | ln(\|eta\|) | -0.127825 | 0.064565 |  -1.980 | 0.0477 |

Table 12: Free parameters on the scale PROC HAZARD estimates them, with
Wald Z and p, as its Parameter Estimate Summary prints them

Code

``` r
# The listing's Asymptotic Variance-Covariance Matrix, J V J with J the
# Jacobian above, labeled by the SAS names where a parameter has one.
# Built only when there are standard errors: vcov() is a scalar NA otherwise,
# and cannot be indexed as a matrix.
V_sas <- matrix(numeric(0), 0L, 0L)
if (nrow(theta_sas)) {
  .lab <- ifelse(theta_sas$sas == "", theta_sas$parameter, theta_sas$sas)
  V_sas <- V[.free, .free, drop = FALSE] * outer(.jac, .jac)
  dimnames(V_sas) <- list(.lab, .lab)
}
if (nrow(theta_sas)) {
  knitr::kable(V_sas, digits = 6)
} else {
  knitr::kable(data.frame(note = "The Hessian could not be inverted: no standard errors, so no covariance."))
}
```

|     |        E0 |        E2 |        E3 |        E4 |        L0 |        L4 |
|:----|----------:|----------:|----------:|----------:|----------:|----------:|
| E0  |  0.422961 |  1.438820 |  0.488924 |  0.692979 | -0.078156 |  0.028321 |
| E2  |  1.438820 |  6.072396 |  2.024176 |  2.766006 | -0.288070 |  0.103799 |
| E3  |  0.488924 |  2.024176 |  0.757858 |  1.340053 | -0.094547 |  0.033929 |
| E4  |  0.692979 |  2.766006 |  1.340053 |  4.564808 | -0.123377 |  0.043852 |
| L0  | -0.078156 | -0.288070 | -0.094547 | -0.123377 |  0.029331 | -0.010507 |
| L4  |  0.028321 |  0.103799 |  0.033929 |  0.043852 | -0.010507 |  0.004169 |

Table 13: Asymptotic variance-covariance matrix of the free parameters,
on the scale of the table above

Code

``` r
# The listing's Asymptotic Correlation Matrix. Read it before holding a
# parameter: two estimates correlated near +1 or -1 are one quantity the data
# cannot separate, as a late phase's mu and eta often are, and holding one of
# them is the usual remedy. It is also why the standard errors of each alone
# can be large while the curve is tight.
R_sas <- if (nrow(theta_sas)) stats::cov2cor(V_sas) else V_sas
if (nrow(theta_sas)) {
  knitr::kable(R_sas, digits = 4)
} else {
  knitr::kable(data.frame(note = "The Hessian could not be inverted: no standard errors, so no correlation."))
}
```

|     |      E0 |      E2 |      E3 |      E4 |      L0 |      L4 |
|:----|--------:|--------:|--------:|--------:|--------:|--------:|
| E0  |  1.0000 |  0.8978 |  0.8636 |  0.4987 | -0.7017 |  0.6745 |
| E2  |  0.8978 |  1.0000 |  0.9436 |  0.5254 | -0.6826 |  0.6524 |
| E3  |  0.8636 |  0.9436 |  1.0000 |  0.7205 | -0.6341 |  0.6036 |
| E4  |  0.4987 |  0.5254 |  0.7205 |  1.0000 | -0.3372 |  0.3179 |
| L0  | -0.7017 | -0.6826 | -0.6341 | -0.3372 |  1.0000 | -0.9502 |
| L4  |  0.6745 |  0.6524 |  0.6036 |  0.3179 | -0.9502 |  1.0000 |

Table 14: Asymptotic correlation matrix of the free parameters

**A caveat that must travel with these standard errors.** Under a
near-singular Hessian (check `rcond` above) the marginal standard errors
on weakly identified shape parameters are unstable while the fitted
curve is not. The data can pin the survival function tightly and still
leave individual shape parameters loose, because `se(S(t))² = gᵀVg` can
be well determined when the diagonal of `V` is not.

So report per-parameter standard errors with that caveat attached, and
treat the survival curve and its band, computed in the companion `hp`
job, as the quantity that actually reaches a clinician.

## Fit against the data

Code

``` r
# The check to make before hp or hm reads this fit: the curve should run through
# the step function for the whole of follow-up. A curve that leaves the band
# early or late names the phase that is misspecified, which the log-likelihood
# and the estimates above cannot. hp draws the same overlay against the ac life
# table for publication; this one is drawn from the rows fitted here.
# With WEIGHT the estimate is weighted as the fit is, an event row by its WEIGHT
# and a censored row by 1, so it estimates the model fitted rather than the
# unweighted data; its cumulative hazard, which the log-scale figures below
# draw, is the weighted Nelson-Aalen estimate. Its band is the robust one,
# by patient, since a WEIGHT is a value and not a count of patients. hp's
# life table is not weighted, and hp stops on a weighted fit.
# An interval-censored response (Shape B) has no Kaplan-Meier estimate, so its
# figure shows the parametric curve alone. Events at time zero, fitted on
# (0, ONE_DAY], are drawn in the estimate at ONE_DAY.
# The last finite time, as an interval-censored response may code an open upper bound as Inf.
.times <- unlist(resp[intersect(c("time", "lo", "hi"), names(resp))], use.names = FALSE)
.grid <- data.frame(time = seq(0, max(.times[is.finite(.times)]), length.out = 200))
.grid$survival <- 100 * unname(predict(fit_det, newdata = .grid, type = "survival"))
.fig <- ggplot2::ggplot(.grid, ggplot2::aes(x = .data$time, y = .data$survival))
if ("status" %in% names(resp)) {
  # 68%, one standard error either side, as hp and the SAS plots draw it.
  # With START, the product-limit estimate over the segments' risk sets, so
  # each row is at risk from its start and not from zero.
  .km_w <- wts
  .km_id <- if (is.null(wts)) NULL else d[[ID]]
  .km <- if (!is.null(START)) {
    survival::survfit(survival::Surv(start, time, status) ~ 1, data = resp, weights = .km_w, id = .km_id,
                      robust = !is.null(wts), conf.int = 0.68268948)
  } else {
    survival::survfit(survival::Surv(time, status) ~ 1, data = resp, weights = .km_w, id = .km_id,
                      robust = !is.null(wts), conf.int = 0.68268948)
  }
  .km <- data.frame(time = c(0, .km$time), survival = 100 * c(1, .km$surv),
                    lower = 100 * c(1, .km$lower), upper = 100 * c(1, .km$upper),
                    cumhaz = c(0, .km$cumhaz))
  .fig <- .fig +
    ggplot2::geom_step(data = .km, ggplot2::aes(y = .data$lower), linetype = "dotted", na.rm = TRUE) +
    ggplot2::geom_step(data = .km, ggplot2::aes(y = .data$upper), linetype = "dotted", na.rm = TRUE) +
    ggplot2::geom_step(data = .km, linetype = "dashed")
}
.fig <- .fig +
  ggplot2::geom_line() +
  ggplot2::scale_y_continuous(limits = c(0, 100)) +
  ggplot2::labs(x = .time_lab, y = "Survival (%)") +
  hvtiPlotR::theme_hv_manuscript(base_size = 12)
save_figure(.fig, "hz-fit")
hvtiRtemplates:::.record_exhibit(set_path("graphs", "hz-fit.png"), "figure")
.fig
```

![](assets/9699fa3726e0aa0c53e06d2d2fec6238.png)

Figure 1: Parametric survival from the reported fit (solid) over the
Kaplan-Meier estimate (dashed) and its 68% band (dotted). With WEIGHT,
the estimate carries the fit’s weights.

Code

``` r
# The shape the phases add up to, as the SAS listing plots it: an early phase
# falling from the operation, a late phase rising, and the constant between.
# A hazard falling from time zero is unbounded there, so the curve starts at
# the first grid point past zero, and the top of the axis is read past the
# first 5% of follow-up so that peak does not flatten the rest.
.haz <- .grid[.grid$time > 0, "time", drop = FALSE]
.haz$hazard <- 100 * unname(predict(fit_det, newdata = .haz, type = "hazard"))
.late <- .haz$hazard[.haz$time >= 0.05 * max(.haz$time)]
.top <- max(pretty(c(0, max(if (length(.late)) .late else .haz$hazard))))
.fig <- ggplot2::ggplot(.haz, ggplot2::aes(x = .data$time, y = .data$hazard)) +
  ggplot2::geom_line() +
  ggplot2::coord_cartesian(ylim = c(0, .top)) +
  ggplot2::labs(x = .time_lab, y = paste0("Hazard (", .rate_lab, ")")) +
  hvtiPlotR::theme_hv_manuscript(base_size = 12)
save_figure(.fig, "hz-hazard")
hvtiRtemplates:::.record_exhibit(set_path("graphs", "hz-hazard.png"), "figure")
.fig
```

![](assets/38b77dad7bcb05cd7002f400ebf8aabf.png)

Figure 2: Hazard of the reported fit, in percent per unit of time.

Code

``` r
# The figure to read when the survival overlay above leaves its band: the
# phase whose curve rises where the Nelson-Aalen step pulls away from the total
# is the one misspecified. Decomposition is supported on the CUMULATIVE hazard
# only, and the phases add up to the total, which is checked here.
.dec <- predict(fit_det, newdata = .grid["time"], type = "cumulative_hazard", decompose = TRUE)
.parts <- setdiff(names(.dec), c("time", "total"))
if (max(abs(rowSums(.dec[, .parts, drop = FALSE]) - .dec$total)) > 1e-8) {
  stop("The phase components do not sum to the total: that is not a decomposition.", call. = FALSE)
}
.cum <- do.call(rbind, lapply(c(.parts, "total"), function(p) {
  data.frame(time = .grid$time, component = p, cumhaz = .dec[[p]])
}))
.fig <- ggplot2::ggplot(.cum, ggplot2::aes(x = .data$time, y = .data$cumhaz, color = .data$component,
                                           linetype = .data$component == "total")) +
  ggplot2::geom_line() +
  ggplot2::scale_linetype_manual(values = c(`TRUE` = "solid", `FALSE` = "dashed"), guide = "none")
# The total's limits, 68% as %hazplot drew them. A fit whose Hessian could not
# be inverted has none: the Estimates section says so, and the curve is drawn alone.
.cum_cl <- NULL
if (se_available) {
  .pr <- predict(fit_det, newdata = .grid["time"], type = "cumulative_hazard", se.fit = TRUE, level = 0.68268948)
  .cum_cl <- data.frame(time = .grid$time, lower = .pr$lower, upper = .pr$upper)
  .fig <- .fig +
    ggplot2::geom_line(data = .cum_cl, ggplot2::aes(x = .data$time, y = .data$lower), inherit.aes = FALSE,
                       linetype = "dotted", na.rm = TRUE) +
    ggplot2::geom_line(data = .cum_cl, ggplot2::aes(x = .data$time, y = .data$upper), inherit.aes = FALSE,
                       linetype = "dotted", na.rm = TRUE)
}
# An interval-censored response (Shape B) has no Nelson-Aalen estimate.
if ("status" %in% names(resp)) {
  .fig <- .fig + ggplot2::geom_step(data = .km, ggplot2::aes(x = .data$time, y = .data$cumhaz),
                                    inherit.aes = FALSE, color = "gray40")
}
.fig <- .fig +
  ggplot2::labs(x = .time_lab, y = "Cumulative hazard", color = NULL) +
  hvtiPlotR::theme_hv_manuscript(base_size = 12) +
  # The manuscript theme hides the legend; the phases need it to be read.
  ggplot2::theme(legend.position = "bottom")
save_figure(.fig, "hz-cumhaz")
hvtiRtemplates:::.record_exhibit(set_path("graphs", "hz-cumhaz.png"), "figure")
.fig
```

![](assets/57ff419a51284baa9d59f0ebef684a2c.png)

Figure 3: Cumulative hazard of the reported fit (solid) with its 68%
confidence limits (dotted), and each phase’s share of it (dashed, one
color per phase), over the Nelson-Aalen estimate (stepped).

### On logarithmic scales, and phase by phase

Code

``` r
# %hazplot's log-log plot, the one to read when choosing phases. A Weibull phase
# is a straight line here, its slope the shape, so the bends in the points say
# how many phases the data carry and where each takes over. The curve should
# follow the points from the first event to the last; on linear axes the early
# months are a few pixels wide.
# A log axis cannot draw zero, so the grid runs from the first positive time.
.tt <- unlist(resp[intersect(c("time", "lo", "hi"), names(resp))], use.names = FALSE)
.tt <- .tt[is.finite(.tt) & .tt > 0]
.lgrid <- data.frame(time = exp(seq(log(min(.tt)), log(max(.tt)), length.out = 200)))
.lgrid$time[nrow(.lgrid)] <- max(.tt)
# A curve and its 68% limits; a fit with no usable Hessian has no limits.
.band <- function(newd, type, ...) {
  if (se_available) {
    p <- predict(fit_det, newdata = newd, type = type, se.fit = TRUE, level = 0.68268948, ...)
    data.frame(time = newd$time, fit = p$fit, lower = p$lower, upper = p$upper)
  } else {
    data.frame(time = newd$time, fit = unname(predict(fit_det, newdata = newd, type = type)),
               lower = NA_real_, upper = NA_real_)
  }
}
.lcum <- .band(.lgrid, "cumulative_hazard")
.fig <- ggplot2::ggplot(.lcum, ggplot2::aes(x = .data$time)) +
  ggplot2::geom_line(ggplot2::aes(y = .data$lower), linetype = "dotted", na.rm = TRUE) +
  ggplot2::geom_line(ggplot2::aes(y = .data$upper), linetype = "dotted", na.rm = TRUE) +
  ggplot2::geom_line(ggplot2::aes(y = .data$fit))
# An interval-censored response (Shape B) has no Nelson-Aalen estimate.
if ("status" %in% names(resp)) {
  .fig <- .fig + ggplot2::geom_point(data = .km[.km$time > 0 & .km$cumhaz > 0, ],
                                     ggplot2::aes(x = .data$time, y = .data$cumhaz), shape = 1)
}
.fig <- .fig +
  ggplot2::scale_x_log10() +
  ggplot2::scale_y_log10() +
  ggplot2::labs(x = paste(.time_lab, "(log scale)"), y = "Cumulative hazard (log scale)") +
  hvtiPlotR::theme_hv_manuscript(base_size = 12)
save_figure(.fig, "hz-cumhaz-log")
hvtiRtemplates:::.record_exhibit(set_path("graphs", "hz-cumhaz-log.png"), "figure")
.fig
```

![](assets/77bc159ce803a6d54199b15cba94241a.png)

Figure 4: Cumulative hazard of the reported fit (solid) with its 68%
limits (dotted), over the Nelson-Aalen estimate (points), both axes
logarithmic. With WEIGHT, the estimate carries the fit’s weights.

Code

``` r
# The hazard above, where the early phase's fall from the operation and the
# late phase's rise both show as straight runs rather than a spike and a
# flat line. %hazplot drew it on log time and log hazard both.
.lhaz <- .band(.lgrid, "hazard")
.lhaz[c("fit", "lower", "upper")] <- 100 * .lhaz[c("fit", "lower", "upper")]
.fig <- ggplot2::ggplot(.lhaz, ggplot2::aes(x = .data$time)) +
  ggplot2::geom_line(ggplot2::aes(y = .data$lower), linetype = "dotted", na.rm = TRUE) +
  ggplot2::geom_line(ggplot2::aes(y = .data$upper), linetype = "dotted", na.rm = TRUE) +
  ggplot2::geom_line(ggplot2::aes(y = .data$fit)) +
  ggplot2::scale_x_log10() +
  ggplot2::scale_y_log10() +
  ggplot2::labs(x = paste(.time_lab, "(log scale)"), y = paste0("Hazard (", .rate_lab, ", log scale)")) +
  hvtiPlotR::theme_hv_manuscript(base_size = 12)
save_figure(.fig, "hz-hazard-log")
hvtiRtemplates:::.record_exhibit(set_path("graphs", "hz-hazard-log.png"), "figure")
.fig
```

![](assets/49f259cbe241d52d6978a40c42533071.png)

Figure 5: Hazard of the reported fit, in percent per unit of time, with
its 68% limits (dotted), both axes logarithmic.

Code

``` r
# %hazplot's E, C and L plot: what each phase contributes, moment by moment.
# TemporalHazard splits only the cumulative hazard by phase, so each phase's
# hazard is taken as its slope, by a central difference on the log grid. The
# phases must add up to the fit's own hazard, which is checked.
.cum_dec <- function(t) {
  .d <- predict(fit_det, newdata = data.frame(time = t), type = "cumulative_hazard", decompose = TRUE)
  .d[setdiff(names(.d), "time")]
}
.eps <- 1e-5
.slope <- (.cum_dec(.lgrid$time * (1 + .eps)) - .cum_dec(.lgrid$time * (1 - .eps))) / (2 * .eps * .lgrid$time)
.total_h <- unname(predict(fit_det, newdata = .lgrid, type = "hazard"))
# Compared where the hazard is positive: one that underflows to zero at the
# first time has no relative error to take.
.pos <- is.finite(.total_h) & .total_h > 0
if (any(abs(.slope$total[.pos] - .total_h[.pos]) / .total_h[.pos] > 1e-4)) {
  stop("Each phase's hazard, taken as the slope of its cumulative hazard, does not add up to the fit's hazard.",
       call. = FALSE)
}
.phase_h <- do.call(rbind, lapply(names(.slope), function(p) {
  data.frame(time = .lgrid$time, component = p, hazard = 100 * .slope[[p]])
}))
.fig <- ggplot2::ggplot(.phase_h[.phase_h$hazard > 0, ],
                        ggplot2::aes(x = .data$time, y = .data$hazard, color = .data$component,
                                     linetype = .data$component == "total")) +
  ggplot2::geom_line() +
  ggplot2::scale_linetype_manual(values = c(`TRUE` = "solid", `FALSE` = "dashed"), guide = "none") +
  ggplot2::scale_x_log10() +
  ggplot2::scale_y_log10() +
  ggplot2::labs(x = paste(.time_lab, "(log scale)"), y = paste0("Hazard (", .rate_lab, ", log scale)"),
                color = NULL) +
  hvtiPlotR::theme_hv_manuscript(base_size = 12) +
  ggplot2::theme(legend.position = "bottom")
save_figure(.fig, "hz-phase-hazard")
hvtiRtemplates:::.record_exhibit(set_path("graphs", "hz-phase-hazard.png"), "figure")
.fig
```

![](assets/e4b6104852736c77ef121e385a137e4c.png)

Figure 6: Hazard of each phase (dashed, one color per phase) and their
total (solid), in percent per unit of time, both axes logarithmic.

Code

``` r
# %hazplot's phase-by-phase check (PLOTI, PDETAIL): subtract the other phases'
# fitted cumulative hazard from the Nelson-Aalen estimate, and what is left is
# what the data say this phase must carry. A phase whose line misses its points
# is misspecified, and the panel says which. A component at or below zero
# cannot be drawn on a log axis and is left out.
# Needs the Nelson-Aalen estimate, so none for an interval-censored response (Shape B).
if ("status" %in% names(resp)) {
  .na <- .km[.km$time > 0, c("time", "cumhaz")]
  .dec_na <- .cum_dec(.na$time)
  .ph <- setdiff(names(.dec_na), "total")
  .phase_np <- do.call(rbind, lapply(.ph, function(p) {
    data.frame(time = .na$time, phase = p, component = .na$cumhaz - (.dec_na$total - .dec_na[[p]]))
  }))
  .phase_np <- .phase_np[.phase_np$component > 0, ]
  .dec_l <- .cum_dec(.lgrid$time)
  .phase_fit <- do.call(rbind, lapply(.ph, function(p) {
    data.frame(time = .lgrid$time, phase = p, cumhaz = .dec_l[[p]])
  }))
  .phase_fit <- .phase_fit[.phase_fit$cumhaz > 0, ]
  .fig <- ggplot2::ggplot(.phase_fit, ggplot2::aes(x = .data$time, y = .data$cumhaz)) +
    ggplot2::geom_line() +
    ggplot2::geom_point(data = .phase_np, ggplot2::aes(y = .data$component), shape = 1) +
    ggplot2::facet_wrap(~phase, scales = "free_y") +
    ggplot2::scale_x_log10() +
    ggplot2::scale_y_log10() +
    ggplot2::labs(x = paste(.time_lab, "(log scale)"), y = "Cumulative hazard (log scale)") +
    hvtiPlotR::theme_hv_manuscript(base_size = 12)
  save_figure(.fig, "hz-phase-components")
  hvtiRtemplates:::.record_exhibit(set_path("graphs", "hz-phase-components.png"), "figure")
  .fig
}
```

![](assets/5a846f4c44171d580006c794c6bd8379.png)

Figure 7: Each phase’s cumulative hazard (line) against its
nonparametric component, the Nelson-Aalen estimate less the other phases
(points), both axes logarithmic. With WEIGHT, the estimate carries the
fit’s weights.

Code

``` r
# The goodness-of-fit plot %hazplot drew from Conservation of Events: by time
# tau, the rows have accrued sum_i H(min(t_i, tau)) expected events against the
# observed count to tau. Conservation makes the two agree at the end of
# follow-up; between, a run above zero is a stretch where the model expects too
# many events, a run below one where it expects too few, and either names the
# phase to revisit. The total uses the fit's cumulative hazard alone, so
# the curve reads the same whatever the phases are called.
# Needs observed event times, so none for an interval-censored response (Shape B).
if ("status" %in% names(resp)) {
  .start_t <- if (is.null(START)) rep(0, nrow(resp)) else resp$start
  .tau <- sort(unique(resp$time[resp$status == 1]))
  .times_at <- sort(unique(c(0, resp$time, .start_t, .tau)))
  .h <- unname(predict(fit_det, newdata = data.frame(time = .times_at), type = "cumulative_hazard"))
  .h[.times_at == 0] <- 0
  .H <- function(t) .h[match(t, .times_at)]
  .running <- data.frame(
    time = .tau,
    expected = vapply(.tau, function(tau) sum(.w * (.H(pmin(resp$time, tau)) - .H(pmin(.start_t, tau)))), numeric(1)),
    observed = vapply(.tau, function(tau) sum((.w * resp$status)[resp$time <= tau]), numeric(1))
  )
  .fig <- ggplot2::ggplot(.running, ggplot2::aes(x = .data$time, y = .data$expected - .data$observed)) +
    ggplot2::geom_hline(yintercept = 0, linetype = "dashed") +
    ggplot2::geom_step() +
    ggplot2::labs(x = .time_lab, y = "Expected minus observed events") +
    hvtiPlotR::theme_hv_manuscript(base_size = 12)
  save_figure(.fig, "hz-conservation")
  hvtiRtemplates:::.record_exhibit(set_path("graphs", "hz-conservation.png"), "figure")
  .fig
}
```

![](assets/11596f73abc5b0713c52f76f975114df.png)

Figure 8: Expected minus observed events, accumulated to each event
time. The dashed line is perfect agreement.

## Nomogram

Code

``` r
# The table a SAS job printed from %hazpred after its fit, and the numbers an
# analyst checks the fit against: survival at 30 days or 5 years is what a
# reader will quote. The limits are 68%, the SAS convention, so label them
# wherever they are published; a 95% band is about twice as wide. hp draws
# these over the ac life table for publication.
.max_t <- max(as.numeric(d[[TIME]]), na.rm = TRUE)
.horizons <- HORIZONS[HORIZONS > 0 & HORIZONS <= .max_t]
.dropped <- setdiff(HORIZONS, .horizons)
.newd <- data.frame(time = .horizons)
# A fit whose Hessian could not be inverted gives estimates with no limits; no
# horizon at all (HORIZONS NULL, or every one past follow-up) gives an empty table.
.limits <- function(type, ...) {
  if (!length(.horizons)) {
    data.frame(fit = numeric(0), lower = numeric(0), upper = numeric(0))
  } else if (se_available) {
    predict(fit_det, newdata = .newd, type = type, se.fit = TRUE, level = 0.68268948, ...)
  } else {
    data.frame(fit = unname(predict(fit_det, newdata = .newd, type = type)), lower = NA_real_, upper = NA_real_)
  }
}
.s <- .limits("survival", conf.type = "logit")
.h <- .limits("hazard")
nomogram <- data.frame(
  time         = .horizons,
  survival_pct = 100 * .s$fit,
  surv_lower   = 100 * .s$lower,
  surv_upper   = 100 * .s$upper,
  hazard_pct   = 100 * .h$fit,
  haz_lower    = 100 * .h$lower,
  haz_upper    = 100 * .h$upper
)
hvtiRtemplates:::.save_exhibit(nomogram, "table", set_path("documents", "tbl-nomogram.rds"))
knitr::kable(nomogram, digits = c(4, 1, 1, 1, 2, 2, 2), row.names = FALSE)
```

|    time | survival_pct | surv_lower | surv_upper | hazard_pct | haz_lower | haz_upper |
|--------:|-------------:|-----------:|-----------:|-----------:|----------:|----------:|
|  0.0821 |         96.9 |       96.2 |       97.5 |      11.51 |      9.58 |     13.82 |
|  0.2500 |         95.4 |       94.6 |       96.0 |       8.53 |      7.54 |      9.66 |
|  0.5000 |         93.5 |       92.6 |       94.2 |       7.56 |      6.76 |      8.46 |
|  1.0000 |         90.2 |       89.2 |       91.1 |       6.85 |      6.23 |      7.52 |
|  2.0000 |         84.5 |       83.3 |       85.7 |       6.25 |      5.82 |      6.72 |
|  3.0000 |         79.5 |       78.1 |       80.9 |       5.94 |      5.60 |      6.31 |
|  4.0000 |         75.0 |       73.5 |       76.5 |       5.74 |      5.43 |      6.06 |
|  5.0000 |         70.9 |       69.3 |       72.4 |       5.58 |      5.30 |      5.88 |
|  6.0000 |         67.1 |       65.5 |       68.7 |       5.46 |      5.18 |      5.76 |
|  7.0000 |         63.6 |       61.9 |       65.2 |       5.36 |      5.07 |      5.66 |
|  8.0000 |         60.3 |       58.6 |       61.9 |       5.27 |      4.98 |      5.58 |
|  9.0000 |         57.2 |       55.5 |       58.9 |       5.20 |      4.89 |      5.52 |
| 10.0000 |         54.3 |       52.6 |       56.0 |       5.13 |      4.82 |      5.46 |

Table 15: Survival and hazard of the reported fit at each horizon, with
68% confidence limits (plus or minus 1 SD), not 95%

Code

``` r
# unnumbered: a callout, not a table
if (!length(.horizons)) {
  callout("note", "No horizon to report", if (length(HORIZONS)) sprintf(
    "The longest follow-up is %s, and every horizon in `HORIZONS` lies past it, so the nomogram is empty.",
    format(.max_t, digits = 4)
  ) else "`HORIZONS` is NULL, so the nomogram is empty.")
} else if (length(.dropped)) {
  callout("note", "Horizons past the end of follow-up are left out", sprintf(
    "The longest follow-up is %s, so %s of the horizons in `HORIZONS` (%s) would be extrapolation and are not shown.",
    format(.max_t, digits = 4), length(.dropped), paste(format(.dropped, digits = 4), collapse = ", ")
  ))
}
```

## Save

Code

``` r
# `hp` plots what this writes and `hm` fixes its shape parameters at these
# values, both by set. A job that persists nothing cannot be chained from.
# censoring: hm fits events at time zero on (0, one_day] as this job did, and
# counts the deaths that censored EVENT from the same columns.
hz_art <- list(deterministic = fit_det, noconserve = fit_nc,
               phases = phases, theta0 = theta0,
               censoring = list(one_day = ONE_DAY, death = DEATH, death_time = DEATH_TIME))
hz_art <- hvtiRtemplates:::.attach_handoff_lineage(
  hz_art,
  data = .provenance_data,
  analysis = list(
    time = list(variable = TIME),
    event = list(variable = EVENT, event = 1L, censored = 0L)
  ),
  cohort = cc,
  # hm, hp and hs rebuild exactly these rows from this record, and take TIME
  # and EVENT from it, so the chain cannot drift from the fit it builds on.
  # START and WEIGHT only when set: a selection without them compares identical to ac's.
  selection = c(attr(job_data$record, "selection"), list(time = TIME, event = EVENT),
                if (!is.null(START)) list(start = START), if (!is.null(WEIGHT)) list(weight = WEIGHT))
)
saveRDS(hz_art, set_path("estimates", "hz.rds"))
```

Code

``` r
# The paragraph an ar analysis report pastes into its Methods slot, filled from
# this job's own choices. A report whose pasted copy no longer matches it says so.
# Reword it here when the template's method changes, not in each study.
# Patients are distinct IDs, not rows: with START a patient has a row per
# segment, and nrow() would report segments as patients. resp is built row for
# row from d and fitted whole, so d's IDs are the fitted patients.
stopifnot(nrow(resp) == nrow(d))
.n <- length(unique(d[[ID]]))
.segments <- nrow(resp)
# n_fitted, from the event-count check above, also counts interval-censored events.
.events <- n_fitted
hvtiRtemplates:::.save_exhibit(list(n = .n, segments = .segments, events = .events, phases = length(phases)), "value",
                               set_path("estimates", "hz-methods.rds"))
hvtiRtemplates:::.methods_text(sprintf(
  paste("The hazard of the event recorded in %s was modeled as a parametric multiphase hazard with %d phase%s",
        "(TemporalHazard %s), fitted by maximum likelihood to %d patients%s%s%s."),
  EVENT, length(phases), if (length(phases) == 1L) "" else "s",
  as.character(utils::packageVersion("TemporalHazard")), .n,
  if (is.null(START)) "" else sprintf(" (%d follow-up segments)", .segments),
  sprintf(" with %d events", .events),
  if (is.null(WEIGHT)) "" else sprintf(", each event weighted by its value of %s", WEIGHT)
))
```

## About this run

| Group | Item | Value |
|:---|:---|:---|
| Run | Started | 2026-12-04 22:23:46 EST |
|  | Ended | 2026-12-04 22:24:12 EST |
|  | Duration | 26 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Identifiability | extreme: `iv_dead` | 137 |
| Job | File | hz.dead_segments.hz.qmd |
|  | Template | hz |
|  | Subject | dead_segments |
|  | Type | hz |
|  | hvtiRtemplates | 1.7.0 |
| Dataset `segments` | Version file | segments_20261204.parquet |
|  | Version date | 2026-12-04 |
|  | Source file | segments.rds |
|  | Rows kept | 1,823 rows on 725 patients |
|  | WHERE | `!is.na(creat_pr)` |
|  | sha256 | bdbfaba0795e |
|  | Manifest | current |
| Reproducibility | renv | not active |
|  | Packages | TemporalHazard 1.3.2, hvtiRutilities 1.5.31, numDeriv 2016.8-1.1, hvtiPlotR 2.8.26 |
