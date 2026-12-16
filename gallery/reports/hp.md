# Nomogram and hazard figures

# Nomogram and hazard figures

Published

2026-12-16 10:34

An `hp` job **reads** its inputs and does not recompute them: the
actuarial life table from the `ac` job and the parametric fit from the
`hz` job, both by set. A job that recomputes its upstream can silently
disagree with it.

Neither the life table nor the fit belongs here, and **nor does SAS
parity**, which is a job of its own.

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
# The survival and hazard figures draw with hvtiPlotR, which carries the dashed
# limits, the bars at chosen times and the axes crossing at the origin.
if (!requireNamespace("hvtiPlotR", quietly = TRUE) || utils::packageVersion("hvtiPlotR") < "2.8.26") {
  stop("This job needs hvtiPlotR >= 2.8.26 for hv_hazard(bars =) and hv_axes_origin().", call. = FALSE)
}
# The study root is the nearest directory above this file holding _study.yml,
# so the job renders the same from the Render button, quarto render, or
# render_job(), at any depth, with no path in this document to edit.
# Without the guard in .job_setup(), an unedited job renders green over a
# meaningless analysis. In THIS file the unedited reporting grid is a plausible
# one and the unedited figure titles are generic: every number and every curve
# renders, at the wrong horizons and under someone else's labels. A nomogram is
# a table of plausible numbers whether or not its grid is yours -- which is
# exactly why a wrong grid is dangerous rather than merely untidy.
# To render a job you have not finished, leave a chunk out with the chunk
# option skip, giving the reason in quotes, or call hvtiRtemplates::stop_here()
# in a chunk to leave out everything below it. A draft lists each one in a
# callout; a final render refuses them, as it refuses an unresolved marker.
# ?stop_here has more.
.job <- hvtiRtemplates:::.job_setup(SUBJECT, TYPE, envir = environment())
.root <- .job$root
set_path <- .job$set_path
.provenance_data <- list()
# Saves a figure as <name>.png and .pdf in this set's graphs/ folder (or `kind`'s),
# under the SAVE_FIGURES and FIGURES study choices.
save_figure <- function(plot, name, width = 6, height = 4, kind = "graphs", linked = FALSE) {
  hvtiRtemplates:::.save_figure(plot, set_path(kind, paste0(name, ".png")), width, height,
                                SAVE_FIGURES, FIGURES, linked)
}

# `hp` both READS and WRITES through this: the upstream `ac.rds` and `hz.rds`
# come from set_path("estimates", ...), and the figures go to
# set_path("graphs", ...). Same key, so a figure can never be filed against a
# different set than the fit it was drawn from.
# The draft banners, if any, and the box under the title, after all the code above.
.job$notice
```

**final** · data: see About this run · rendered by gallery on gallery ·
hvtiRtemplates 1.7.6

## Study choices

Edit these values for this study before rendering.

Code

``` r
# MIGRATE-BEGIN: hp-upstream
# Upstream fit and actuarial estimate to plot.
# Demo: upstream fit and actuarial estimate to plot.
# MIGRATE-END: hp-upstream
FIT_NAME <- "deterministic"
KM_NAME <- "overall"

# MIGRATE-BEGIN: hp-horizons
# Table horizons and curve limit.
# Demo: reporting and plotting horizons.
years <- c(30 / 365.2425, 3 / 12, 6 / 12, 1:10)   # reporting: the table

t_max <- 10
# MIGRATE-END: hp-horizons

# The survival and hazard figures, drawn for a manuscript and an ar report: the
# parametric curve solid, its CLEVEL limits dashed, the axes crossing at (0, 0).
#
# Demo: the unit TIME is recorded in, and the unit the figures show, each "day",
# "month" or "year". The time axis and the hazard's denominator follow
# PLOT_UNIT, e.g. "Death (%/month)". A wrong DATA_UNIT does not error: it
# rescales every curve by the factor between the two units.
DATA_UNIT <- "year"
PLOT_UNIT <- "year"

# MIGRATE-BEGIN: hp-x-axis
# Demo: the time axis, in PLOT_UNIT: where it ends and its ticks, e.g.
# X_MAX <- 5 and X_BREAKS <- 0:5. NULL ends it at t_max and lets R choose the
# ticks. A curve or point past the end is left off rather than drawn outside.
X_MAX <- NULL
X_BREAKS <- NULL
# MIGRATE-END: hp-x-axis

# MIGRATE-BEGIN: hp-haz-y-max
# Demo: the top of the hazard axis, in percent per PLOT_UNIT. NULL takes the
# largest estimate after the first 5% of the axis: a hazard falling from time
# zero is unbounded there, and an axis scaled to it flattens the rest.
HAZ_Y_MAX <- NULL
# MIGRATE-END: hp-haz-y-max

# Demo: the event, as the axis titles name it: "Survival (%)" and
# "Death (%/year)". For reoperation, say, "Freedom from reoperation" and
# "Reoperation".
SURV_LABEL <- "Survival"
HAZ_LABEL <- "Death"

# How the survival figure shows the Kaplan-Meier estimate from ac. FALSE draws
# an open circle at each event; TRUE draws the step function.
STEPS <- FALSE

# Demo: the times, in DATA_UNIT, at which the Kaplan-Meier estimate carries an
# error bar across its CLEVEL limits, as the SAS figures locate the confidence
# bands, e.g. c(0.25, 0.33, 0.9, 4.7). Each bar spans the limits ac's horizon
# tables report at that time. NULL draws none; a time past the end of follow-up
# has no estimate and draws no bar.
CI_TIMES <- NULL

# The data, rows, identifier, time and event of the hz fit this job plots.
# NULL takes the value hz used; set it only to confirm it. A value set here
# that differs from hz's stops the job rather than plot another cohort.
DATASET <- NULL
ANALYSIS_SET <- NULL
WHERE <- NULL
ID <- NULL
KEY <- NULL
TIME <- NULL
EVENT <- NULL

# Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher);
# options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package.
# SAVE_FIGURES <- FALSE saves none; FIGURES keeps only the figures whose names
# start with one of its entries, e.g. FIGURES <- c("hp-survival"). The names are the
# file names, listed for each template in the templates README.
SAVE_FIGURES <- TRUE
FIGURES <- NULL
```

## Upstream

Code

``` r
# hp overlays the actuarial estimate with the parametric fit, so it READS both
# upstream artifacts by set rather than recomputing either. A job that
# recomputes its upstream can silently disagree with it.
#
# The checksum of every dataset in manifest.yaml is checked before anything is
# read, so a result can name the data that produced it. It stops on a mismatch.
hvtiRutilities::verify_manifest(file.path(.root, "manifest.yaml"))
.cfg <- study_config(start = .root, require_data = hvtiRtemplates:::.needs_study_dataset(DATASET, ANALYSIS_SET))
.ac_read <- hvtiRtemplates:::.read_handoff(
  set_path("estimates", "ac.rds"), "actuarial-estimate", .cfg, "the ac job"
)
.hz_read <- hvtiRtemplates:::.read_handoff(
  set_path("estimates", "hz.rds"), "hazard-model", .cfg, "the hz job"
)
# ac and hz read the same data, or ac read the built data and hz the
# mean-imputed data an mi job made from it: mean imputation keeps every row and
# never fills the outcome. In that case the data chunk below checks that hz's
# rows hold ac's patients with ac's TIME and EVENT.
.ac_hz_data <- hvtiRtemplates:::.hp_ac_hz_data(.cfg, .ac_read$lineage, .hz_read$lineage)
for (.field in c("analysis", "cohort")) {
  .ac_field <- .ac_read$lineage[[.field]]
  .hz_field <- .hz_read$lineage[[.field]]
  if (is.null(.ac_field) || is.null(.hz_field) || !identical(.ac_field, .hz_field)) {
    stop("The ac and hz handoffs have incompatible ", .field,
         " lineage. Rebuild both with matching analysis choices and cohort.", call. = FALSE)
  }
}
# A start/stop fit has no single covariate row per patient to predict from.
# Stopped first: its selection, carrying START, also differs from ac's.
hvtiRtemplates:::.stop_start_stop_prediction(.hz_read$lineage$selection$start, "hz.rds")
# A fit weighted by the SAS job's WEIGHT is stopped too, before the selection
# check, which its recorded weight would fail with a message about the rows.
# ac's life table counts each event once, so it does not estimate the weighted
# model, and the overlay would not check it.
if (!is.null(.hz_read$lineage$selection$weight)) {
  stop("The fit in hz.rds weights each event by WEIGHT (\"", .hz_read$lineage$selection$weight, "\"), as PROC ",
       "HAZARD's WEIGHT does. The ac life table counts each event once, so it is not an estimate of that model, ",
       "and drawing one over the other would not check the fit. hz's own figures overlay the Kaplan-Meier and ",
       "Nelson-Aalen estimates weighted as the fit is.", call. = FALSE)
}
if (!is.null(.hz_read$lineage$selection$case_weight)) {
  stop("The fit in hz.rds weights every patient by CASE_WEIGHT (\"", .hz_read$lineage$selection$case_weight,
       "\"). The ac life table is not weighted, so it is not an estimate of that model; hz's own figures overlay ",
       "the Kaplan-Meier and Nelson-Aalen estimates weighted as the fit is.", call. = FALSE)
}
# The life table and the fit must describe the same rows. The data chunk below
# rebuilds hz's rows, so an ac that chose other rows is stopped here.
if (!is.null(.hz_read$lineage$selection) && is.null(.ac_read$lineage$selection)) {
  stop("The ac job's saved output (ac.rds) carries no recorded data selection: it predates the data contract. ",
       "Rerun the ac job with the current template, then rerun this one.", call. = FALSE)
}
if (!is.null(.hz_read$lineage$selection) &&
      !identical(hvtiRtemplates:::.hp_selection(.ac_read$lineage$selection, .ac_hz_data),
                 hvtiRtemplates:::.hp_selection(.hz_read$lineage$selection, .ac_hz_data))) {
  stop("The ac and hz handoffs read different data, rows, time, event or join. Rebuild both with the same ",
       "DATASET, ANALYSIS_SET, WHERE, ID, KEY, TIME, EVENT, JOIN, JOIN_VARS, REDUCE and JOIN_KEY.", call. = FALSE)
}
ac_art <- .ac_read$value
hz_art <- .hz_read$value
.provenance_data <- c(.ac_read$lineage$data, .hz_read$lineage$data)
.provenance_artifacts <- c(
  .ac_read$lineage$artifacts, list(.ac_read$record),
  .hz_read$lineage$artifacts, list(.hz_read$record)
)

# which fit and which life table this job plots.
#
# ⚠️ A STRATIFIED hp job reads the PER-STRATUM fits and never the overall one.
# Getting that backwards does not error -- it draws a plausible figure of the
# wrong thing. Read the SAS job to see which `est.` datasets it opens.
fit <- hz_art[[FIT_NAME]]
km  <- ac_art[[KM_NAME]]

stopifnot(!is.null(fit), !is.null(km))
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
# The counts hz.rds records, from hz's EXPECTED; a mismatch names both.
hvtiRtemplates:::.check_upstream_cohort(d, .hz_read$lineage, event = EVENT, time = TIME, source = "hz.rds")
# This job draws the empirical curve from TIME and EVENT, and hz can have fitted an
# interval only for an event at time zero, unless its ZERO_EVENT_TIME moved them.
# More interval-censored rows than that means hz used Shape B: TIME is then each
# interval's upper bound, and the curve would draw every event as exact at the
# date it was found, later than it happened, without saying so. hm refuses it too.
# Fewer means hz fitted some of those events another way, by moving them in its own
# data or before it recorded how it fits them, and this job cannot tell which.
.n_interval <- sum(hz_art$deterministic$data$status == 2, na.rm = TRUE)
.n_zero <- if (is.null(hz_art$censoring$zero_event_time)) sum(hvtiRtemplates:::.zero_time_events(d, TIME, EVENT)) else 0L
if (.n_interval > .n_zero) {
  stop("hz fitted ", .n_interval, " interval-censored row(s), and ", TIME, " and ", EVENT, " account for ", .n_zero,
       ", the events at a time of zero. hz used Shape B, which this template does not carry forward: it would draw ",
       "each event as exact at its ", TIME, ", the upper bound of its interval.", call. = FALSE)
}
if (.n_interval < .n_zero) {
  stop("The data have ", .n_zero, " event(s) at a ", TIME, " of zero, and hz fitted ", .n_zero - .n_interval,
       " of them as something other than an interval on (0, one day]: it moved them in its own data, or hz.rds ",
       "predates recording how hz fits them. Set hz's ZERO_EVENT_TIME rather than editing the data, render the hz ",
       "job again, then this one.", call. = FALSE)
}
# ac read the data hz's was made from: both reads must be the data each job
# recorded, and ac's rows, rebuilt, must be hz's.
if (identical(.ac_hz_data, "derived")) {
  hvtiRtemplates:::.hp_check_read_current(job_data, .hz_read$lineage$data, "hz")
  .ac_up <- hvtiRtemplates:::.read_upstream_job_data(.cfg, .ac_read$lineage, list(), source = "ac.rds")
  hvtiRtemplates:::.hp_check_read_current(.ac_up$job_data, .ac_read$lineage$data, "ac")
  hvtiRtemplates:::.hp_check_same_rows(.ac_up$job_data$data, d, id = .up$selection$id, time = TIME, event = EVENT)
}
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

## Prediction grids

Code

``` r
t_plot <- exp(seq(-8, log(t_max), length.out = 1000))
```

Code

``` r
# A PARAMETRIC model returns a number at ANY horizon you ask for, including
# horizons no patient was observed to. That is extrapolation from the fitted
# shape, not an estimate supported by data, and nothing in the output marks it.
# So the grid is checked against the actual end of follow-up.
#
# `d` holds the rows hz read, and TIME and EVENT are the columns it fitted.
# BOTH are needed: the bound must be computed over the SAME rows the fit used.
# `hz` drops rows missing either one, so max() over all non-missing times would
# include patients the fit never saw and could OVERSTATE follow-up -- which
# weakens this guard in the one direction that matters, by making it under-warn.
fitted_rows <- !is.na(d[[TIME]]) & !is.na(d[[EVENT]])
cc <- cohort_counts(d, time_col = TIME, event_col = EVENT)
maxfup <- max(as.numeric(d[[TIME]][fitted_rows]))

# BOTH horizons are checked. A curve drawn past the end of follow-up is the
# worse of the two: a table row can be read and discounted one row at a time,
# while a line looks continuous and supported for its whole length.
horizons <- data.frame(
  grid             = c("reporting (table)", "plotting (curves)"),
  max_horizon      = c(max(years), t_max),
  end_of_follow_up = maxfup
)
# How many patients the estimate at each longest horizon rests on: those still
# followed past it, counted as ac's horizon tables count them. A curve drawn to a
# horizon two patients reach is read as though it were as sure as the rest.
horizons$n_at_risk <- hvtiRtemplates::life_table_at(d[fitted_rows, , drop = FALSE], TIME, EVENT,
                                                    times = horizons$max_horizon)$n_risk
horizons$extrapolating <- horizons$max_horizon > maxfup
knitr::kable(horizons)
# A warning, not a stop: reporting past follow-up is sometimes the deliberate
# point of a figure. The reader needs to be told, not blocked.
for (i in which(horizons$extrapolating)) {
  warning("The ", horizons$grid[i], " grid extends to ",
          format(horizons$max_horizon[i], digits = 4),
          " but follow-up ends at ", format(maxfup, digits = 4),
          ". Points beyond that are extrapolation from the fitted shape, ",
          "not estimates supported by data.", call. = FALSE)
}
```

| grid              | max_horizon | end_of_follow_up | n_at_risk | extrapolating |
|:------------------|------------:|-----------------:|----------:|:--------------|
| reporting (table) |          10 |           34.604 |       307 | FALSE         |
| plotting (curves) |          10 |           34.604 |       307 | FALSE         |

Table 2: End of follow-up against the longest horizon on each grid

Code

``` r
# Flags what a reader could learn about one patient, by column and count. It changes no number.
# The table above prints the longest follow-up, over the rows fitted, and the patients still
# followed at each longest horizon; the Kaplan-Meier estimate is drawn to the end of follow-up.
# The nomogram and the curves are model estimates at chosen times.
cat(hvtiRtemplates:::.identifiability_notice(rbind(
  hvtiRtemplates:::.identifiability_check(d[fitted_rows, , drop = FALSE], extremes = TIME, upper_only = TRUE),
  hvtiRtemplates:::.identifiability_counts(horizons$n_at_risk, "the longest horizons", check = "at_risk")
)))
```

## Predictions

Two settings must be right or every number below is wrong. Both were
decoded from the SAS `HAZPRED` source during parity work rather than
guessed, and **neither errors when wrong**.

- **`CLEVEL` defaults to `0.68268948`**, which is one standard
  deviation, *not* 95%. It is exactly `pnorm(1) - pnorm(-1)`. The
  published papers say so: *“Uncertainty is expressed by 68% confidence
  limits equivalent to ±1 standard error.”*
- **Survival confidence limits are formed on the `logit` scale.**
  `predict.hazard()` defaults to `"log-log"`, the `survfit` standard, so
  `conf.type = "logit"` must be passed explicitly. Omitting it does not
  error; it silently shifts every confidence limit.

⚠️ **`%kaplan` uses the same ±1 SE convention**: its `T_ALPHA` is `1`,
so the `CL_LOWER`/`CL_UPPER` in the `ac` life table are also a ~68%
band. That matters most in *this* job, because this is where both bands
are drawn on one figure.

The figure is internally consistent: both bands are ~68%. But a reader
who takes either for a 95% interval is reading one **roughly half as
wide as they think**, and that is measured rather than rhetorical: on
the same fit and the same grid, the 95% band is **1.97× the width** of
the SAS-default band.

**Label the coverage wherever these numbers are published.** A default
that is right and unlabeled is one citation away from being wrong.

Code

``` r
# MIGRATE-BEGIN: hp-clevel
CLEVEL <- 0.68268948   # SAS convention, not a study choice. ±1 SD, NOT 95%.
# MIGRATE-END: hp-clevel
newd   <- data.frame(time = years)

pred_surv <- predict(fit, newdata = newd, type = "survival",
                     se.fit = TRUE, level = CLEVEL, conf.type = "logit")
pred_haz  <- predict(fit, newdata = newd, type = "hazard",
                     se.fit = TRUE, level = CLEVEL)

stopifnot(nrow(pred_surv) == length(years), nrow(pred_haz) == length(years))
```

## Nomogram

The deliverable of this job: survival and hazard with confidence limits
over the reporting grid.

Code

``` r
nomogram <- data.frame(
  years    = years,
  survival = pred_surv$fit,
  surv_lo  = pred_surv$lower,
  surv_hi  = pred_surv$upper,
  hazard   = pred_haz$fit,
  haz_lo   = pred_haz$lower,
  haz_hi   = pred_haz$upper
)
knitr::kable(nomogram, digits = 6)
```

|     years | survival |  surv_lo |  surv_hi |   hazard |   haz_lo |   haz_hi |
|----------:|---------:|---------:|---------:|---------:|---------:|---------:|
|  0.082137 | 0.969331 | 0.962772 | 0.974765 | 0.117928 | 0.098241 | 0.141559 |
|  0.250000 | 0.954104 | 0.946680 | 0.960538 | 0.082706 | 0.073545 | 0.093008 |
|  0.500000 | 0.936006 | 0.927950 | 0.943216 | 0.072479 | 0.065345 | 0.080392 |
|  1.000000 | 0.904478 | 0.895214 | 0.913003 | 0.065729 | 0.060145 | 0.071832 |
|  2.000000 | 0.849416 | 0.837930 | 0.860223 | 0.060660 | 0.056588 | 0.065026 |
|  3.000000 | 0.800519 | 0.787423 | 0.812999 | 0.058128 | 0.054815 | 0.061642 |
|  4.000000 | 0.755978 | 0.741795 | 0.769624 | 0.056462 | 0.053543 | 0.059539 |
|  5.000000 | 0.714937 | 0.700031 | 0.729389 | 0.055228 | 0.052491 | 0.058107 |
|  6.000000 | 0.676865 | 0.661475 | 0.691881 | 0.054252 | 0.051568 | 0.057076 |
|  7.000000 | 0.641388 | 0.625665 | 0.656812 | 0.053448 | 0.050739 | 0.056303 |
|  8.000000 | 0.608219 | 0.592253 | 0.623957 | 0.052766 | 0.049987 | 0.055700 |
|  9.000000 | 0.577133 | 0.560970 | 0.593132 | 0.052174 | 0.049301 | 0.055214 |
| 10.000000 | 0.547939 | 0.531599 | 0.564176 | 0.051652 | 0.048674 | 0.054813 |

Table 3: Survival, hazard and their confidence limits at each horizon

Code

``` r
nomogram_pct <- data.frame(
  years        = years,
  survival_pct = round(100 * pred_surv$fit, 1),
  cl_lower_pct = round(100 * pred_surv$lower, 1),
  cl_upper_pct = round(100 * pred_surv$upper, 1)
)
knitr::kable(nomogram_pct)
```

|      years | survival_pct | cl_lower_pct | cl_upper_pct |
|-----------:|-------------:|-------------:|-------------:|
|  0.0821372 |         96.9 |         96.3 |         97.5 |
|  0.2500000 |         95.4 |         94.7 |         96.1 |
|  0.5000000 |         93.6 |         92.8 |         94.3 |
|  1.0000000 |         90.4 |         89.5 |         91.3 |
|  2.0000000 |         84.9 |         83.8 |         86.0 |
|  3.0000000 |         80.1 |         78.7 |         81.3 |
|  4.0000000 |         75.6 |         74.2 |         77.0 |
|  5.0000000 |         71.5 |         70.0 |         72.9 |
|  6.0000000 |         67.7 |         66.1 |         69.2 |
|  7.0000000 |         64.1 |         62.6 |         65.7 |
|  8.0000000 |         60.8 |         59.2 |         62.4 |
|  9.0000000 |         57.7 |         56.1 |         59.3 |
| 10.0000000 |         54.8 |         53.2 |         56.4 |

Table 4: Survival (%) with 68% confidence limits (plus or minus 1 SD),
not 95%

### What these confidence limits are worth

The `hz` fit runs against a **near-singular Hessian** (check its `rcond`
in the `hz` report). That makes the *marginal* standard errors on weakly
identified shape parameters unstable; in parity work they differed from
SAS by 1.25× to 5.1×.

The confidence limits here nevertheless agreed with SAS to within
0.2%–5% across every grid point, computed from that same covariance
matrix.

Both hold at once because `se(S(t))² = gᵀVg` for the gradient `g` of
survival with respect to the parameters. The marginal variances on the
diagonal of `V` can differ substantially while that quadratic form
agrees, if the two matrices carry compensating correlations, which is
exactly what a near-singular problem produces.

**So the survival band is the trustworthy output of this pipeline, and
the per-parameter standard errors in the `hz` report are not.** State
that wherever these numbers are used.

## Figures

The survival and hazard figures are drawn for a manuscript and for an
`ar` report, which shows them by their labels, `fig-survival` and
`fig-hazard`. Both draw the parametric estimate solid and its `CLEVEL`
limits dashed: ±1 standard error, as the SAS figures draw them, not 95%.
Their units, axes and labels are study choices, above.

Code

``` r
# Years per unit. The time axis is TIME times .scale, and a rate per DATA_UNIT
# divided by .scale is a rate per PLOT_UNIT.
.per <- c(day = 365.2425, month = 12, year = 1)
for (.u in c(DATA_UNIT = DATA_UNIT, PLOT_UNIT = PLOT_UNIT)) {
  if (!.u %in% names(.per)) stop("DATA_UNIT and PLOT_UNIT are each \"day\", \"month\" or \"year\"; got \"", .u, "\".",
                                 call. = FALSE)
}
.scale <- .per[[PLOT_UNIT]] / .per[[DATA_UNIT]]
.time_title <- c(day = "Days", month = "Months", year = "Years")[[PLOT_UNIT]]
x_max <- if (is.null(X_MAX)) t_max * .scale else X_MAX
.x_scale <- ggplot2::scale_x_continuous(breaks = if (is.null(X_BREAKS)) ggplot2::waiver() else X_BREAKS)

# The estimate and its limits over the plotting grid, in percent, on the figures' time axis.
# Rows past the axis are dropped: the axes are not clipped, so they would draw beyond it.
.curve <- function(type, ...) {
  pr <- predict(fit, newdata = data.frame(time = t_plot), type = type, se.fit = TRUE, level = CLEVEL, ...)
  out <- data.frame(time = t_plot * .scale, estimate = 100 * pr$fit, lower = 100 * pr$lower, upper = 100 * pr$upper)
  out <- out[out$time <= x_max, , drop = FALSE]
  # A fit whose covariance is unusable gives estimates with no limits, and the figure would draw
  # the curve alone under a caption promising dashed limits. A missing limit here and there, where
  # survival is 0 or 1, is expected; none at all is not.
  if (!any(is.finite(out$lower) & is.finite(out$upper))) {
    stop("The ", type, " curve has no finite confidence limits on the figure's axis, so its dashed limits cannot be ",
         "drawn. The hz fit's covariance is unusable: check vcov(fit) and the Hessian's rcond in the hz report ",
         "before publishing this figure.", call. = FALSE)
  }
  out
}
```

Code

``` r
surv_curve <- .curve("survival", conf.type = "logit")
# The Kaplan-Meier estimate at each event. Drawn as steps, it starts at 100% at
# time zero and runs flat to the end of follow-up.
# Its limits ride along, because hv_hazard() reads the bars' columns from it;
# with bars given, they draw only at CI_TIMES.
km_points <- data.frame(time = km$time * .scale, estimate = 100 * km$survival,
                        lower = 100 * km$cl_lower, upper = 100 * km$cl_upper)
if (isTRUE(STEPS)) {
  km_points <- rbind(data.frame(time = 0, estimate = 100, lower = 100, upper = 100), km_points)
  # The last step carries the estimate in force at the end, not a later event's, when the axis ends first.
  .end <- min(maxfup * .scale, x_max)
  km_points <- rbind(km_points, transform(utils::tail(km_points[km_points$time <= .end, ], 1L), time = .end))
}
km_points <- km_points[km_points$time <= x_max, , drop = FALSE]
# The error bars: ac's limits at each time in CI_TIMES, as its horizon tables report them.
km_bars <- NULL
if (length(CI_TIMES)) {
  .at <- hvtiRtemplates::life_table_at(d[fitted_rows, , drop = FALSE], TIME, EVENT, times = CI_TIMES, conf_level = CLEVEL)
  # Before the first event, and past the end of follow-up, there are no limits and no bar.
  .at <- .at[.at$time <= maxfup & .at$time * .scale <= x_max & !is.na(.at$cl_lower) & !is.na(.at$cl_upper), ]
  km_bars <- data.frame(time = .at$time * .scale, lower = 100 * .at$cl_lower, upper = 100 * .at$cl_upper)
  if (!nrow(km_bars)) km_bars <- NULL
}
p <- plot(hvtiPlotR::hv_hazard(surv_curve, estimate_col = "estimate", lower_col = "lower", upper_col = "upper",
                               empirical = km_points, emp_geom = if (isTRUE(STEPS)) "step" else "point",
                               emp_lower_col = if (!is.null(km_bars)) "lower",
                               emp_upper_col = if (!is.null(km_bars)) "upper",
                               bars = km_bars),
          ci_geom = "line") +
  .x_scale +
  ggplot2::scale_y_continuous(breaks = seq(0, 100, 20)) +
  ggplot2::labs(x = .time_title, y = paste0(SURV_LABEL, " (%)")) +
  hvtiPlotR::theme_hv_manuscript(base_size = 12)
fig_survival <- hvtiPlotR::hv_axes_origin(p, x_max = x_max, y_max = 100)
.png <- save_figure(fig_survival, "hp-survival", linked = TRUE)
hvtiRtemplates:::.record_exhibit(.png, "figure")
knitr::include_graphics(.png)
```

![](assets/7dc68e3ebe407cda1c8604ebe7c1aabd.png)

Figure 1: Parametric survival after the operation. The solid line is the
parametric (hz) estimate and the dashed lines its 68% confidence limits;
the circles, or the steps, are the Kaplan-Meier (ac) estimate at each
event, with error bars at the times chosen in CI_TIMES.

Code

``` r
haz_curve <- .curve("hazard")
haz_curve[c("estimate", "lower", "upper")] <- haz_curve[c("estimate", "lower", "upper")] / .scale
# A hazard falling from time zero is unbounded there, so the top of the axis is
# read past the first 5% of it, unless HAZ_Y_MAX sets it.
haz_y_max <- if (is.null(HAZ_Y_MAX)) {
  .late <- haz_curve$estimate[haz_curve$time >= 0.05 * x_max]
  .top <- if (any(.late > 0, na.rm = TRUE)) max(.late, na.rm = TRUE) else max(haz_curve$estimate, na.rm = TRUE)
  if (!is.finite(.top) || .top <= 0) stop("The hazard has no positive estimate on the axis; set HAZ_Y_MAX.", call. = FALSE)
  max(pretty(c(0, .top)))
} else {
  HAZ_Y_MAX
}
p <- plot(hvtiPlotR::hv_hazard(haz_curve, estimate_col = "estimate", lower_col = "lower", upper_col = "upper"),
          ci_geom = "line") +
  .x_scale +
  ggplot2::labs(x = .time_title, y = paste0(HAZ_LABEL, " (%/", PLOT_UNIT, ")")) +
  hvtiPlotR::theme_hv_manuscript(base_size = 12)
fig_hazard <- hvtiPlotR::hv_axes_origin(p, x_max = x_max, y_max = haz_y_max)
# The curve and its limits run above the axis near time zero; clipped at the
# panel, they stop at its top edge rather than run over the title.
fig_hazard$coordinates$clip <- "on"
.png <- save_figure(fig_hazard, "hp-hazard", linked = TRUE)
hvtiRtemplates:::.record_exhibit(.png, "figure")
knitr::include_graphics(.png)
```

![](assets/b6ab4ae9f3c4187b68a5b28f70e1cbfe.png)

Figure 2: Hazard of the parametric model after the operation. The solid
line is the parametric hazard, in percent per unit of time, and the
dashed lines its 68% confidence limits.

### Phase decomposition

`decompose = TRUE` works on the **cumulative** hazard only. Per-phase
survival is not additive, and decomposition is not supported for
`type = "hazard"`. The SAS figure overlays `_earlyh` and `_lateh`, which
are *instantaneous*; this is the nearest supported equivalent, and the
difference is worth stating rather than papering over.

Code

``` r
# predict() returns the decomposition WIDE -- one column per phase plus
# `total` -- so it is reshaped here rather than assumed to arrive long.
dec <- predict(fit, newdata = data.frame(time = t_plot),
               type = "cumulative_hazard", decompose = TRUE)

# Every column except `time` is a component. Derived from what came back rather
# than naming early/late, so a three-phase model needs no edit here.
comp <- setdiff(names(dec), "time")

# The components must sum to `total`, or it is not a decomposition.
if ("total" %in% comp) {
  parts <- setdiff(comp, "total")
  max_gap <- max(abs(rowSums(dec[, parts, drop = FALSE]) - dec$total))
  if (max_gap > 1e-8) {
    stop("The phase components do not sum to the total (largest gap ",
         format(max_gap, digits = 4), "). That is not a decomposition.",
         call. = FALSE)
  }
}

draw <- function() {
  plot(NA, xlim = range(t_plot), ylim = range(unlist(dec[comp])),
       xlab = "Years after operation", ylab = "Cumulative hazard",
       main = "Phase decomposition of the cumulative hazard")
  for (i in seq_along(comp)) {
    lines(dec$time, dec[[comp[i]]], col = i,
          lty = if (comp[i] == "total") 1 else 2)
  }
  legend("topleft", comp, col = seq_along(comp),
         lty = ifelse(comp == "total", 1, 2), bty = "n")
}
knitr::include_graphics(save_figure(draw, "hp-phases", linked = TRUE))
```

![](assets/b636acdce046df900e21af2eb7f8aec9.png)

Figure 3: Phase decomposition of the cumulative hazard. The solid line
is the total and each dashed line one phase, one color per curve, as in
the legend.

## Save

Code

``` r
# The nomogram is the deliverable, so it is written as CSV as well as printed:
# a table in an HTML report cannot be joined against anything.
write.csv(nomogram, set_path("estimates", "hp-nomogram.csv"), row.names = FALSE)
```

## About this run

| Group | Item | Value |
|:---|:---|:---|
| Run | Started | 2026-12-16 10:33:58 EST |
|  | Ended | 2026-12-16 10:34:00 EST |
|  | Duration | 2 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Job | File | hp.dead.hz.qmd |
|  | Template | hp |
|  | Subject | dead |
|  | Type | hz |
|  | hvtiRtemplates | 1.7.6 |
| Dataset `built` | Version file | built_20261216.parquet |
|  | Version date | 2026-12-16 |
|  | Source file | built.rds |
|  | Rows kept | 800 rows on 800 patients |
|  | WHERE | none |
|  | sha256 | d99147a5c095 |
|  | Manifest | current |
| Dataset `imputed_mean` | Version file | imputed_mean_20261216.parquet |
|  | Version date | 2026-12-16 |
|  | Source file | imputed_mean.rds |
|  | Rows kept | 800 rows on 800 patients |
|  | WHERE | none |
|  | sha256 | 9e9d7197162e |
|  | Manifest | current |
| Upstream | Handoff | `dead-hz/ac.rds` (actuarial-estimate), rendered 2026-12-16 10:20:15 -0500, data built_20261216.parquet |
|  | Handoff | `dead-hz/hz.rds` (hazard-model), rendered 2026-12-16 10:20:50 -0500, data imputed_mean_20261216.parquet |
| Reproducibility | renv | not active |
|  | Packages | TemporalHazard 1.4.2, hvtiRutilities 1.5.33, hvtiPlotR 2.8.29 |
