# Random hazard forest: explain

# Random hazard forest: explain

Published

2026-12-19 11:23

Explains the forest the `rhf-fit` job in this set saved: how well it
ranks patients over follow-up, their hazard curves, and which markers
drive it.

Explains the forest the `rhf-fit` job in this set saved.

An `rhf-explain` job never grows a forest. It reads `rhf.rds`, which the
fit job writes, and reports how well the forest separates patients who
have the event from those still at risk, over follow-up; the hazard it
predicts for a sample of patients; and how much each predictor matters,
at several points of follow-up. Each expensive step is cached on its
own. The importance step builds a VarPro cache, `rhf-varpro-cache`,
which later VarPro work on this forest reads instead of building again.

Code

``` r
SUBJECT <- "event"
TYPE    <- "rhf"
.in <- knitr::current_input(dir = TRUE)
suppressPackageStartupMessages({
  library(randomForestRHF)
  library(ggRandomForests)
  library(hvtiRutilities)
})
# One thread, so the VarPro cache reproduces from machine to machine; see rhf-fit.
options(rf.cores = 1L)
# The oldest versions this template works with.
if (utils::packageVersion("randomForestRHF") < "2.1.0") {
  stop("This job needs randomForestRHF >= 2.1.0; ", utils::packageVersion("randomForestRHF"),
       " is installed.\nUpdate it, then re-render.", call. = FALSE)
}
if (utils::packageVersion("ggRandomForests") < "4.0.1") {
  stop("This job needs ggRandomForests >= 4.0.1; ", utils::packageVersion("ggRandomForests"),
       " is installed.\nUpdate it, then re-render.", call. = FALSE)
}
if (utils::packageVersion("hvtiPlotR") < "2.8.29") {
  stop("This job needs hvtiPlotR >= 2.8.29 (the package floor) for the house theme; ", utils::packageVersion("hvtiPlotR"),
       " is installed.\nUpdate it, then re-render.", call. = FALSE)
}
# The study root, the guards and the run record come from .job_setup(); see rhf-fit.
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
# `rhf-explain` reads the forest `rhf-fit` wrote in this same set, and caches
# its own results beside it.
.job$notice
```

**final** · data: see About this run · rendered by gallery on gallery ·
hvtiRtemplates 1.7.8

## Study choices

Edit these values for this study before rendering. The outcome and
predictors are not here: they come from the forest.

Code

``` r
# Demo: the fit's selection is used; set any of these only to confirm it.
# NULL takes the value the fit job used.
WHERE <- NULL
ID <- NULL
KEY <- NULL

# Demo: the horizon for AUC(t), in the units of the fit job's interval columns.
# NULL takes randomForestRHF's default, the range of follow-up.
TAU <- NULL

# Demo: how many patients get hazard curves, drawn at random. The forest's
# patients are numbered 1 to n by the fit job, so a curve cannot be asked for by
# study identifier, and the plots carry no legend that could print one.
N_CURVES <- 10

# Demo: observed against expected. Patients still at risk at OE_LANDMARK, in the
# units of follow-up, are ranked by their out-of-bag hazard there and cut into
# OE_GROUPS groups of equal size, and counting starts at the landmark. 0 ranks
# every patient at the start of follow-up. A later landmark ranks on predictors
# measured after the start, but leaves out the patients who had the event or were
# censored before it. A landmark before the forest's first grid time counts from that
# time instead, for the reason the report gives. Four groups leave a few dozen deaths
# in each at study size; with fewer deaths, use three.
OE_LANDMARK <- 0
OE_GROUPS <- 4
# Demo: the edges of the follow-up bands the hazard is compared in, in the units
# of follow-up. NULL cuts OE_BANDS bands holding about equal numbers of deaths, so
# no band's observed rate rests on a handful of them; each edge then moves to the
# nearest grid time with at least 10 of every group at risk, so none is a death
# time that could point to one patient. Edges set here are used as given.
OE_EDGES <- NULL
OE_BANDS <- 5

# Demo: the VarPro cache behind importance, at randomForestRHF's defaults. It is
# the slow step at full scale, and smaller values are faster and coarser in a way
# that shows: a predictor no rule tested gets NA. On the first real study, 2,386
# patients and 35 predictors, 30 rules and 20 trees left 13 untested; 150 and 150
# left 6 to 8, and which ones depended on the seed.
MAX_RULES_TREE <- 150
MAX_TREE <- 150

# Demo: importance at this many points of follow-up. A hazard forest's
# importance changes with time, so one number per predictor would hide when it
# matters. The points are evenly spaced in the forest's grid steps, so in deaths
# rather than in time.
N_TIMES <- 5

# Demo: partial dependence for these predictors, at the importance points above.
# NULL, the default, draws none: it is the slowest step here. Each value on a
# predictor's grid predicts the hazard for PD_N patients over every interval
# they have; on the first real study, 500 trees and 172,000 intervals, that was
# about 2.7 minutes per value.
PD_VARS <- NULL
# Patients drawn from the forest's own training rows, and values per continuous
# predictor, spread from its 5th to its 95th percentile. A 0/1 predictor gets 0
# and 1, and a factor each of its levels.
PD_N <- 300
PD_GRID <- 9
# A point of follow-up is left out of the partial dependence when fewer than
# this many of the PD_N patients are still at risk there.
PD_MIN_RISK <- 20
# TRUE draws the partial dependence on a log scale, where equal gaps between two
# lines say a hazard ratio that holds over follow-up. The values a predictor is
# held at sit in order, not to scale, so do not read straightness off it.
PD_LOG <- FALSE

# Demo: seed for the sample of curves, the VarPro cache and the partial
# dependence sample. It is part of every cache key.
SEED <- 2026

# Set TRUE after changing a choice above. A cache whose inputs changed stops the
# render instead of returning the old result; TRUE recomputes only the caches
# that are out of date.
REFIT <- FALSE

# Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher);
# options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package.
# SAVE_FIGURES <- FALSE saves none; FIGURES keeps only the figures whose names
# start with one of its entries, e.g. FIGURES <- c("rhf-explain-importance").
SAVE_FIGURES <- TRUE
FIGURES <- NULL
```

## The forest

Code

``` r
.handoff <- set_path("estimates", "rhf.rds")
if (!file.exists(.handoff)) {
  stop("No forest at ", .handoff, ". Render the rhf-fit job in this set first; ",
       "this job explains that forest and never grows its own.", call. = FALSE)
}
.cfg <- study_config(start = .root, require_data = FALSE)
.forest_read <- hvtiRtemplates:::.read_handoff(.handoff, "forest", .cfg, "the rhf-fit job")
forest <- .forest_read$value
.provenance_data <- .forest_read$lineage$data
.provenance_artifacts <- c(.forest_read$lineage$artifacts, list(.forest_read$record))
if (!inherits(forest, "rhf")) {
  stop("rhf.rds does not hold a random hazard forest.", call. = FALSE)
}
CACHE_DIR <- dirname(.handoff)
# Every cache below is built from the forest's patient-level rows, so each is
# written owner-only, as rhf.rds is.
.cache_file <- function(name) file.path(CACHE_DIR, paste0(name, ".rds"))
# A forest grown on rows the fit job repaired is a draft's, and so is every
# explanation of it: a final render stops here.
cat(hvtiRtemplates:::.cp_repair_notice(unlist(.forest_read$lineage$analysis$repair)))
```

Code

``` r
# This job reads no data: the forest carries its training rows. A setting above
# that differs from the fit's stops here.
.sel <- hvtiRtemplates:::.read_upstream_job_data(
  .cfg, .forest_read$lineage, list(where = WHERE, id = ID, key = KEY), read = FALSE, source = "rhf.rds"
)$selection
knitr::kable(data.frame(step = c("ID", "KEY", "WHERE", "Rows"),
                        value = c(.sel$id, paste(.sel$key, collapse = ", "),
                                  if (length(.sel$where_shown)) paste(.sel$where_shown, collapse = "; ") else "none",
                                  .sel$rows)),
             col.names = c("Data", ""))
```

| Data  |                   |
|:------|:------------------|
| ID    | patient_id        |
| KEY   | patient_id, start |
| WHERE | none              |
| Rows  | 471               |

Table 1: The data the fit job read

## The forest’s time grid

The forest works on a grid of times taken from the death times.
randomForestRHF aims for about 50 grid times (`ntime`), with at least 10
deaths a step (`min.events.per.gap`), so a step holds 10 deaths or the
deaths over 50, whichever is more: 10 for 291 deaths, about 50 for
2,500. Tied death times, and the last step, which takes in any deaths
left over, can hold more. Its hazard is constant within a step on the
forest’s internal time scale, and nearly so in follow-up time, and every
point of follow-up in this report, for importance and for partial
dependence, is one of these grid times. The steps are cut by deaths, not
by time, so they are short where deaths come often and long where they
are rare.

Code

``` r
# Counted on every row the forest was grown on. A step runs from the grid time before it (0 for the first) to its own
# grid time; a death counts in the step it falls in. The forest's hazard in a step is the mean of its out-of-bag hazard
# over the patients it scores there, weighted by their time at risk in the step. It scores a patient in a step only if
# the patient reaches the step's end, so one who dies or leaves partway through is counted in the observed rate but not
# in that mean: the method article's right-end rule.
.grid <- forest$time.interest
.y <- data.frame(id = forest$id, forest$yvar)
# hazard.oob's rows follow ensemble.id, which holds as.integer() of the forest's id; a row that pairs with no patient
# would drop that patient's hazard from the mean without a word, so it stops instead.
.y$row <- match(as.integer(as.character(.y$id)), forest$ensemble.id)
if (anyNA(.y$row)) {
  stop("The forest's ids do not match its ensemble.id as integers, so its hazard cannot be paired with its patients.",
       call. = FALSE)
}
grid_steps <- do.call(rbind, lapply(seq_along(.grid), function(k) {
  a <- if (k == 1L) 0 else .grid[k - 1L]
  b <- .grid[k]
  overlap <- pmax(0, pmin(.y$stop, b) - pmax(.y$start, a))
  at <- overlap > 0
  e <- tapply(overlap[at], .y$row[at], sum)
  h <- forest$hazard.oob[as.integer(names(e)), k]
  ok <- !is.na(h)
  data.frame(step = k, start = a, stop = b, deaths = sum(.y$event[at] == 1 & .y$stop[at] <= b),
             patients = length(e), exposure = sum(e), scored = sum(ok), scored_exposure = sum(e[ok]),
             predicted = if (any(ok)) sum(h[ok] * e[ok]) / sum(e[ok]) else NA_real_,
             median = if (any(ok)) stats::median(h[ok]) else NA_real_)
}))
grid_steps$observed <- grid_steps$deaths / grid_steps$exposure
grid_steps$lo <- stats::qchisq(0.025, 2 * grid_steps$deaths) / 2 / grid_steps$exposure
grid_steps$hi <- stats::qchisq(0.975, 2 * (grid_steps$deaths + 1)) / 2 / grid_steps$exposure
# The same points the importance section takes, evenly spaced in steps.
grid_steps$importance <- grid_steps$step %in% unique(as.integer(round(seq.int(1L, length(.grid), length.out = N_TIMES))))
knitr::kable(transform(grid_steps[, c("step", "start", "stop", "deaths", "patients", "exposure", "scored")],
                       scored_share = 100 * grid_steps$scored_exposure / grid_steps$exposure,
                       importance = ifelse(grid_steps$importance, "yes", "")),
             digits = c(0, 3, 3, 0, 0, 2, 0, 0, 0),
             col.names = c("Step", "From", "To", "Deaths", "Patients", "Patient-time", "Scored", "Scored time (%)",
                           "Importance point"))
```

| Step | From | To | Deaths | Patients | Patient-time | Scored | Scored time (%) | Importance point |
|---:|---:|---:|---:|---:|---:|---:|---:|:---|
| 1 | 0.000 | 0.020 | 10 | 150 | 2.86 | 137 | 95 | yes |
| 2 | 0.020 | 0.029 | 10 | 136 | 1.20 | 126 | 96 |  |
| 3 | 0.029 | 0.059 | 10 | 125 | 3.58 | 116 | 98 |  |
| 4 | 0.059 | 0.079 | 10 | 115 | 2.23 | 104 | 94 | yes |
| 5 | 0.079 | 0.118 | 10 | 103 | 3.87 | 93 | 94 |  |
| 6 | 0.118 | 0.152 | 10 | 92 | 2.94 | 80 | 92 | yes |
| 7 | 0.152 | 0.189 | 10 | 79 | 2.65 | 67 | 94 |  |
| 8 | 0.189 | 0.239 | 10 | 66 | 2.97 | 55 | 92 |  |
| 9 | 0.239 | 0.269 | 10 | 54 | 1.54 | 44 | 87 | yes |
| 10 | 0.269 | 0.312 | 10 | 43 | 1.59 | 33 | 88 |  |
| 11 | 0.312 | 0.405 | 10 | 32 | 2.52 | 23 | 85 |  |
| 12 | 0.405 | 1.582 | 17 | 22 | 5.28 | 1 | 22 | yes |

Table 2: The forest’s time grid: each step’s deaths, patients and
patient-time (in the units of the fit’s interval columns), the patients
the forest scores there and their share of the patient-time, and the
steps importance is computed at

Code

``` r
# Flags counts small enough to point to one patient. It changes no number.
cat(hvtiRtemplates:::.identifiability_notice(rbind(
  hvtiRtemplates:::.identifiability_counts(grid_steps$deaths, "Deaths"),
  hvtiRtemplates:::.identifiability_counts(grid_steps$patients, "Patients", check = "at_risk"),
  hvtiRtemplates:::.identifiability_counts(grid_steps$scored, "Scored", check = "at_risk")
)))
```

WarningBefore this goes in a manuscript

A number published from this report can point to one patient: a count of
3, an age of 94, the one longest follow-up. The checks below found such
numbers here. Nothing has been changed. For each, decide whether to
publish it as it is, round or group it, or leave it out.

- 1 of the numbers at risk shown for `Scored` is under 5 patients. The
  last few patients followed can be recognized by anyone who knows how
  long they have been followed. End the table or figure where 5 or more
  remain, or decide that the count can be shown.

Code

``` r
# The dashes rest on the scored patients only, those who reach the step's end. Under 10 scored, the mean is close to
# one patient's hazard, so it is not drawn; 10 is the floor the observed-against-expected groups keep too.
.fig_grid <- ggplot2::ggplot(grid_steps) +
  ggplot2::geom_segment(data = grid_steps[!is.na(grid_steps$predicted) & grid_steps$scored >= 10L, ],
                        ggplot2::aes(x = start, xend = stop, y = predicted, yend = predicted),
                        linetype = 2, linewidth = 0.8) +
  ggplot2::geom_segment(data = grid_steps[!is.na(grid_steps$median) & grid_steps$scored >= 10L, ],
                        ggplot2::aes(x = start, xend = stop, y = median, yend = median), linetype = 3, linewidth = 0.8) +
  ggplot2::geom_pointrange(data = grid_steps[grid_steps$deaths > 0, ],
                           ggplot2::aes(x = (start + stop) / 2, y = observed, ymin = lo, ymax = hi), size = 0.3) +
  ggplot2::scale_y_log10() +
  ggplot2::labs(x = "Follow-up", y = "Deaths per unit of follow-up") +
  hvtiPlotR::theme_hv_manuscript(base_size = 12)
save_figure(.fig_grid, "rhf-explain-grid-hazard", width = 6.5, height = 4.5)
.fig_grid
```

![](assets/feccc00d26717026ba545e82bfe5aa6c.png)

Figure 1: The forest’s out-of-bag hazard in each step of its grid among
the patients it scores there, the mean weighted by time at risk (dashed)
and the median (dotted), beside the death rate among all patients in the
step (points, with approximate 95% intervals). The two rest on different
patients. Log scale.

## Discrimination over follow-up

Code

``` r
# The marker here is the out-of-bag cumulative hazard, chf.oob, which auct.rhf()
# reads from the forest, so the AUC rests on the same out-of-bag estimate the
# hazard curves draw.
auc_cum <- hvtiRtemplates:::.owner_only(.cache_file("rhf-auc-cumulative"), cache_fit(
  "rhf-auc-cumulative",
  auct.rhf(forest, marker = "cumhaz", method = "cumulative", tau = TAU, verbose = FALSE),
  seed = SEED, dir = CACHE_DIR, refit = REFIT
))
.fig <- plot(gg_auct(forest, auct_fit = auc_cum)) + hvtiPlotR::theme_hv_manuscript(base_size = 12)
save_figure(.fig, "rhf-explain-auc-cumulative")
.fig
```

![](assets/041a466106f1cd0e8178842c53091617.png)

Figure 2: Cumulative AUC(t): how well the predicted cumulative hazard
separates patients who have had the event by time t from those still at
risk. 0.5 is chance.

Code

``` r
auc_inc <- hvtiRtemplates:::.owner_only(.cache_file("rhf-auc-incident"), cache_fit(
  "rhf-auc-incident",
  auct.rhf(forest, marker = "hazard", method = "incident", riskset = "subject", tau = TAU,
           verbose = FALSE),
  seed = SEED, dir = CACHE_DIR, refit = REFIT
))
.fig <- plot(gg_auct(forest, auct_fit = auc_inc)) + hvtiPlotR::theme_hv_manuscript(base_size = 12)
save_figure(.fig, "rhf-explain-auc-incident")
.fig
```

![](assets/291ddf7ec9007b6b45bb3969f408fb60.png)

Figure 3: Incident AUC(t): how well the predicted hazard separates
patients who have the event at time t from those still at risk then. 0.5
is chance.

Code

``` r
# Uno's iAUC, not iAUC.std. In randomForestRHF 2.1.0 iAUC.std is wrong when an
# AUC(t) is NA: it drops the NA from the integral but still divides by the whole
# time range, so it reads low.
data.frame(measure = c("Cumulative", "Incident"),
           iAUC = round(c(auc_cum$iAUC.uno, auc_inc$iAUC.uno), 3))
```

         measure  iAUC
    1 Cumulative 0.751
    2   Incident 0.551

Table 3: Integrated AUC over follow-up

## Observed against expected

Discrimination says whether the forest ranks patients well. This section
says whether the hazard it predicts is the right size, and where in
follow-up it is not. Expected deaths, out-of-bag hazard times time at
risk, are set beside the deaths each group had. The comparison uses only
follow-up that happened, so it needs no predictor values from the
future; the [method
article](https://ehrlinger.github.io/hvtiRtemplates/articles/method-rhf.html)
gives the check rule by rule.

Code

``` r
# Aggregates only: counts, sums and rates by group, band and time, never a
# patient's row. See R/rhf-observed-expected.R for how each number is formed.
oe <- hvtiRtemplates:::.rhf_observed_expected(forest, landmark = OE_LANDMARK, groups = OE_GROUPS,
                                              edges = OE_EDGES, bands = OE_BANDS)
.oe_group <- function(g) {
  lab <- paste("Group", seq_len(oe$groups))
  lab[[1L]] <- paste(lab[[1L]], "(lowest)")
  lab[[oe$groups]] <- paste(lab[[oe$groups]], "(highest)")
  factor(lab[g], levels = lab)
}
.oe_colors <- ggplot2::scale_color_viridis_d(end = 0.85, direction = -1)
.oe_edges <- ggplot2::geom_vline(xintercept = oe$edges[-c(1L, length(oe$edges))], color = "gray75", linetype = 3)
# The sentences below depend on the landmark: whether counting was moved to the first grid
# time, and whether anyone at risk there had no hazard to rank on.
.oe_start <- if (oe$landmark > oe$landmark_requested) {
  paste0("Counting starts at the forest's first grid time, not at `OE_LANDMARK`. The forest gives a patient a hazard ",
         "for the first segment only if they reach its end, so every patient ranked there has survived to it, and ",
         "counting their expected deaths before it would add time in which none of them could die. ",
         oe$deaths_before_landmark, if (oe$deaths_before_landmark == 1L) " death at or before the first grid time is" else
           " deaths at or before the first grid time are", " left out of the check. The tables and figures start at ",
         "`OE_LANDMARK`; nothing is counted between it and the first grid time.")
} else {
  ""
}
.oe_unranked <- if (oe$n_unranked > 0L) {
  paste0("Of the ", oe$n_at_risk, " patients at risk at the landmark, ", oe$n_unranked, " had no out-of-bag hazard ",
         "to rank on and are in neither the observed nor the expected deaths below; ", oe$deaths_unranked,
         " of them died.")
} else {
  paste0("All ", oe$n_at_risk, " patients at risk at the landmark were ranked.")
}
```

**The stretch each patient leaves in.** The forest predicts a segment’s
hazard from the predictor values at the segment’s right end, so it gives
no hazard for the stretch a patient dies or is censored in before that
end. Scoring it zero would make expected deaths read low, so this report
scores it with the patient’s out-of-bag hazard in the segment before:
19.8% of the ranked patients’ time at risk after the landmark is scored
that way. Time the forest left without a hazard is 0.0% and adds nothing
to the expected deaths. Counting starts at the forest’s first grid time,
not at `OE_LANDMARK`. The forest gives a patient a hazard for the first
segment only if they reach its end, so every patient ranked there has
survived to it, and counting their expected deaths before it would add
time in which none of them could die. 10 deaths at or before the first
grid time are left out of the check. The tables and figures start at
`OE_LANDMARK`; nothing is counted between it and the first grid time.
All 136 patients at risk at the landmark were ranked.

Code

``` r
.d <- transform(oe$km, group = .oe_group(group))
.fig <- ggplot2::ggplot(.d, ggplot2::aes(time, survival, color = group)) +
  .oe_edges + ggplot2::geom_step(linewidth = 0.8) + .oe_colors +
  ggplot2::coord_cartesian(ylim = c(0, 1)) +
  ggplot2::labs(x = "Follow-up", y = "Survival", color = "Risk group") +
  hvtiPlotR::theme_hv_manuscript(base_size = 12) + ggplot2::theme(legend.position = "right")
save_figure(.fig, "rhf-explain-oe-survival")
.fig
```

![](assets/4ea4516d25f021a7ad0738ab26aad51f.png)

Figure 4: Observed survival (Kaplan-Meier) from the landmark for the
risk groups the forest ranked there. Data only: no curve here comes from
the forest.

Code

``` r
# Observed deaths step at the times they happened; expected deaths are summed to each grid time.
.d <- rbind(data.frame(oe$observed_steps[c("group", "time")], deaths = oe$observed_steps$observed, line = "Observed"),
            data.frame(oe$cumulative[c("group", "time")], deaths = oe$cumulative$expected, line = "Expected"))
.d$group <- .oe_group(.d$group)
.fig <- ggplot2::ggplot(.d, ggplot2::aes(time, deaths, linetype = line, color = line)) +
  .oe_edges + ggplot2::geom_step(data = .d[.d$line == "Observed", ], linewidth = 0.7) +
  ggplot2::geom_line(data = .d[.d$line == "Expected", ], linewidth = 0.7) +
  ggplot2::facet_wrap(~group, scales = "free_y") +
  ggplot2::scale_linetype_manual(values = c(Observed = 1, Expected = 2)) +
  ggplot2::scale_color_manual(values = c(Observed = "black", Expected = "firebrick")) +
  ggplot2::labs(x = "Follow-up", y = "Deaths, added up from the landmark", linetype = NULL, color = NULL) +
  hvtiPlotR::theme_hv_manuscript(base_size = 12) + ggplot2::theme(legend.position = "bottom")
save_figure(.fig, "rhf-explain-oe-cumulative", width = 6.5, height = 5.5)
.fig
```

![](assets/b559ff4cc75ffdf99abca62905764332.png)

Figure 5: Deaths observed (solid) and expected by the forest (dashed),
added up from the landmark through follow-up, one panel per risk group.
Each panel has its own scale.

Code

``` r
# Each group's point sits in its own band, offset from the band's middle so the groups do not overlap. The open
# last band ends at each group's own cutoff, so a point never lies past the time its group keeps 10 at risk.
.oe_hz <- transform(oe$bands, group = .oe_group(group), k = group)
.step <- min(0.04 * diff(range(oe$edges)), .oe_hz$hi - .oe_hz$lo) / oe$groups
.oe_hz$x <- (.oe_hz$lo + .oe_hz$hi) / 2 + (.oe_hz$k - (oe$groups + 1) / 2) * .step
.b <- .oe_hz
.fig <- ggplot2::ggplot(.b, ggplot2::aes(color = group)) +
  .oe_edges +
  ggplot2::geom_segment(data = .b[!is.na(.b$predicted_rate), ],
                        ggplot2::aes(x = lo, xend = hi, y = predicted_rate, yend = predicted_rate),
                        linetype = 2, linewidth = 0.8) +
  ggplot2::geom_pointrange(data = .b[.b$observed > 0, ],
                           ggplot2::aes(x = x, y = observed_rate, ymin = observed_lower, ymax = observed_upper),
                           size = 0.3) +
  ggplot2::scale_y_log10() + .oe_colors +
  ggplot2::labs(x = "Follow-up", y = "Deaths per unit of follow-up", color = "Risk group") +
  hvtiPlotR::theme_hv_manuscript(base_size = 12) + ggplot2::theme(legend.position = "right")
save_figure(.fig, "rhf-explain-oe-hazard", width = 6.5, height = 4.5)
.fig
```

![](assets/50fe33f9c51d72e907afad22269f1684.png)

Figure 6: The forest’s mean predicted hazard in each follow-up band
(dashed) against the observed death rate there (points, with exact 95%
intervals), by risk group. Log scale.

Code

``` r
.b <- oe$bands
knitr::kable(data.frame(group = as.character(.oe_group(.b$group)),
                        band = ifelse(.b$open, sprintf("%.3g and after", .b$lo), sprintf("%.3g to %.3g", .b$lo, .b$hi)),
                        at_risk = .b$at_risk, observed = .b$observed, expected = round(.b$expected, 1),
                        ratio = round(.b$ratio, 2), observed_rate = signif(.b$observed_rate, 3),
                        predicted_rate = signif(.b$predicted_rate, 3),
                        carried = sprintf("%.0f%%", 100 * .b$carried_time / pmax(.b$person_time, .Machine$double.eps)),
                        unscored = sprintf("%.0f%%", 100 * .b$unscored_time / pmax(.b$person_time, .Machine$double.eps))),
             col.names = c("Risk group", "Band", "At risk at start", "Observed", "Expected", "Expected / observed",
                           "Observed rate", "Predicted rate", "Time carried", "Time with no hazard"))
```

| Risk group | Band | At risk at start | Observed | Expected | Expected / observed | Observed rate | Predicted rate | Time carried | Time with no hazard |
|:---|:---|---:|---:|---:|---:|---:|---:|:---|:---|
| Group 1 (lowest) | 0 to 0.0794 | 34 | 0 | 2.1 | 2.11 | 0.00 | 1.04 | 0% | 0% |
| Group 1 (lowest) | 0.0794 and after | 34 | 26 | 30.2 | 1.16 | 2.61 | 3.04 | 22% | 0% |
| Group 2 | 0 to 0.0794 | 34 | 5 | 4.0 | 0.80 | 2.50 | 2.00 | 3% | 0% |
| Group 2 | 0.0794 and after | 29 | 28 | 27.1 | 0.97 | 4.52 | 4.38 | 31% | 0% |
| Group 3 | 0 to 0.0794 | 34 | 4 | 5.2 | 1.30 | 2.05 | 2.67 | 3% | 0% |
| Group 3 | 0.0794 and after | 29 | 23 | 24.8 | 1.08 | 4.53 | 4.88 | 16% | 0% |
| Group 4 (highest) | 0 to 0.0794 | 34 | 21 | 10.8 | 0.51 | 20.40 | 10.50 | 13% | 0% |
| Group 4 (highest) | 0.0794 and after | 11 | 10 | 9.3 | 0.93 | 4.69 | 4.37 | 37% | 0% |

Table 4: Observed and expected deaths by risk group and follow-up band

Code

``` r
# Flags counts small enough to point to one patient: deaths by band, the deaths and patients the check leaves
# out, and the numbers at risk. It changes no number.
cat(hvtiRtemplates:::.identifiability_notice(rbind(
  hvtiRtemplates:::.identifiability_counts(oe$bands$observed, "Observed"),
  hvtiRtemplates:::.identifiability_counts(oe$deaths_before_landmark, "deaths at or before the first grid time"),
  hvtiRtemplates:::.identifiability_counts(c(oe$deaths_unranked, oe$n_unranked - oe$deaths_unranked),
                                           "patients at risk but not ranked"),
  hvtiRtemplates:::.identifiability_counts(oe$bands$at_risk, "At risk at start", check = "at_risk")
)))
```

WarningBefore this goes in a manuscript

A number published from this report can point to one patient: a count of
3, an age of 94, the one longest follow-up. The checks below found such
numbers here. Nothing has been changed. For each, decide whether to
publish it as it is, round or group it, or leave it out.

- 1 cell of `Observed` holds fewer than 5 patients. A count that small
  lets a reader who knows one patient’s details find that patient in the
  table. Combine levels so each cell holds 5 or more, or decide that the
  count can be shown.

## Hazard curves

Code

``` r
# The forest's patients are numbered 1 to n, so the sample says nothing about who
# they are. gg_rhf() labels each curve with its patient. Reading forest$chf.oob
# or forest$hazard.oob directly, note that their rows follow the sorted
# ensemble.id, not the order patients first appear in the data: join by id.
# A forest grown outside this template on the study's own id keeps that id as
# given in forest$id (text, zero-padded, say), while ensemble.id, and so gg_rhf(),
# carries as.integer() of it: join back to study data on as.integer(id).
haz <- gg_rhf(forest, source = "oob")
set.seed(abs(SEED))
.curve_ids <- sort(sample(unique(haz$id), min(N_CURVES, length(unique(haz$id)))))
```

Code

``` r
.fig <- plot(haz, idx = .curve_ids, hazard.only = TRUE) +
  hvtiPlotR::theme_hv_manuscript(base_size = 12, legend.position = "none")
save_figure(.fig, "rhf-explain-hazard")
.fig
```

![](assets/d84cabbcf6be2393622333db987140fc.png)

Figure 7: Out-of-bag predicted hazard over follow-up for a random sample
of patients, one line per patient.

Code

``` r
.fig <- plot(haz, idx = .curve_ids, hazard.only = FALSE) +
  hvtiPlotR::theme_hv_manuscript(base_size = 12, legend.position = "none")
save_figure(.fig, "rhf-explain-chf")
.fig
```

![](assets/d38cd6ce48d3018b4b1da6a8295a3141.png)

Figure 8: Out-of-bag predicted cumulative hazard over follow-up for the
same patients, one line per patient.

**These paths are not calibrated probabilities.** On a real waitlist
forest, expected deaths agreed with observed within about 10% over the
first year, then ran 1.7 times observed in the second year and 2.5 times
after, while the ranking held throughout. In mid follow-up a few
patients with extreme spikes in predicted hazard carried much of the
excess. Coarser late segments or smaller trees fixed the late years only
by under-predicting early follow-up or by lowering AUC. Use the forest
for ranking and importance, and check this one under *Observed against
expected* above. Read a path as relative risk along follow-up, higher or
lower than another patient’s and when, and do not quote a survival
probability from it.

## Importance

Code

``` r
# The cache is the slow step, and its name is fixed on purpose: later VarPro
# work on this forest reads rhf-varpro-cache rather than building it again.
# The cache draws on R's generator, which rhf(seed =) does not cover. cache_fit()
# seeds it with SEED; unseeded, identical reruns on the first real study moved
# importance medians by about 3 and reordered ranks 2 to 6.
# Quoted once, so the check below and cache_fit() read the same call; a cache_fit() of a quoted
# call keys the call, so a cache built before this was quoted still loads. Refused outside
# run_job() only when it will actually be built: a current cache loads, even under REFIT.
.vp_code <- quote(varpro.cache.rhf(forest, max.rules.tree = MAX_RULES_TREE, max.tree = MAX_TREE, verbose = FALSE))
if (hvtiRutilities::cache_would_fit("rhf-varpro-cache", .vp_code, seed = SEED, dir = CACHE_DIR, refit = REFIT)) {
  hvtiRtemplates::guard_long_fit("rhf-varpro-cache", dir = CACHE_DIR,
                                 why = "the VarPro cache walks every rule of every tree at study size", refit = REFIT)
}
vp_cache <- hvtiRtemplates:::.owner_only(.cache_file("rhf-varpro-cache"),
                                         cache_fit("rhf-varpro-cache", .vp_code, seed = SEED, dir = CACHE_DIR,
                                                   refit = REFIT))
.time_index <- unique(as.integer(round(seq.int(1L, vp_cache$K, length.out = N_TIMES))))
imp <- hvtiRtemplates:::.owner_only(.cache_file("rhf-importance"), cache_fit(
  "rhf-importance",
  importance.rhf(forest, cache = vp_cache, time.index = .time_index, verbose = FALSE),
  seed = SEED, dir = CACHE_DIR, refit = REFIT
))
.fig <- plot(gg_rhf_importance(forest, importance_fit = imp)) + hvtiPlotR::theme_hv_manuscript(base_size = 12)
save_figure(.fig, "rhf-explain-importance", height = 7)
.fig
```

![](assets/c22154588980f70805c74130fb086a16.png)

Figure 9: VarPro importance of each predictor at points of follow-up
evenly spaced in the forest’s grid steps.

Code

``` r
as.data.frame(imp)
```

       variable       time time.index                   window      start
    1       xtd 0.01978419          1 (0.00000000, 0.01978419] 0.00000000
    2       x_1 0.01978419          1 (0.00000000, 0.01978419] 0.00000000
    4       x_3 0.01978419          1 (0.00000000, 0.01978419] 0.00000000
    3       x_2 0.01978419          1 (0.00000000, 0.01978419] 0.00000000
    6       x_1 0.07936124          4 (0.05925916, 0.07936124] 0.05925916
    5       xtd 0.07936124          4 (0.05925916, 0.07936124] 0.05925916
    8       x_3 0.07936124          4 (0.05925916, 0.07936124] 0.05925916
    7       x_2 0.07936124          4 (0.05925916, 0.07936124] 0.05925916
    10      x_1 0.15200539          6 (0.11833967, 0.15200539] 0.11833967
    12      x_3 0.15200539          6 (0.11833967, 0.15200539] 0.11833967
    9       xtd 0.15200539          6 (0.11833967, 0.15200539] 0.11833967
    11      x_2 0.15200539          6 (0.11833967, 0.15200539] 0.11833967
    14      x_1 0.26939733          9 (0.23891066, 0.26939733] 0.23891066
    16      x_3 0.26939733          9 (0.23891066, 0.26939733] 0.23891066
    15      x_2 0.26939733          9 (0.23891066, 0.26939733] 0.23891066
    13      xtd 0.26939733          9 (0.23891066, 0.26939733] 0.23891066
    18      x_1 1.58222842         12 (0.40479201, 1.58222842] 0.40479201
    20      x_3 1.58222842         12 (0.40479201, 1.58222842] 0.40479201
    19      x_2 1.58222842         12 (0.40479201, 1.58222842] 0.40479201
    17      xtd 1.58222842         12 (0.40479201, 1.58222842] 0.40479201
             stop    midpoint n.risk n.rules importance
    1  0.01978419 0.009892094    245    1322 3.92225755
    2  0.01978419 0.009892094    245    1322 0.79421909
    4  0.01978419 0.009892094    245    1322 0.40151470
    3  0.01978419 0.009892094    245    1322 0.20658802
    6  0.07936124 0.069310203    135     910 1.20528807
    5  0.07936124 0.069310203    135     910 0.63493654
    8  0.07936124 0.069310203    135     910 0.32888679
    7  0.07936124 0.069310203    135     910 0.11015310
    10 0.15200539 0.135172527    112     827 0.88831194
    12 0.15200539 0.135172527    112     827 0.46363143
    9  0.15200539 0.135172527    112     827 0.23812199
    11 0.15200539 0.135172527    112     827 0.22461201
    14 0.26939733 0.254153994     62     678 1.13495267
    16 0.26939733 0.254153994     62     678 0.25859276
    15 0.26939733 0.254153994     62     678 0.11387092
    13 0.26939733 0.254153994     62     678 0.02951002
    18 1.58222842 0.993510214     34     383 0.85561399
    20 1.58222842 0.993510214     34     383 0.24770238
    19 1.58222842 0.993510214     34     383 0.00000000
    17 1.58222842 0.993510214     34     383 0.00000000

Table 5: VarPro importance of each predictor at each point of follow-up

**NA means untested, not unimportant.** A predictor gets NA when no rule
in the cache split on it, and a larger cache (`MAX_RULES_TREE`,
`MAX_TREE`) tests more of them. A 0 means it was tested and had no
effect. Which predictors go untested depends on the seed, so an NA is no
evidence either way.

**Rank the top tier only once it holds across seeds.** Before a ranking
goes into a report, render this job again with two or three other `SEED`
values and keep the predictors that stay near the top in every run.

## Partial dependence

ggRandomForests has no partial dependence for a hazard forest yet, so
this job builds it from `predict()`, and only for the predictors named
in `PD_VARS`. For each value on a predictor’s grid, it sets the
predictor to that value on every interval of a sample of patients,
predicts their hazard, and averages it at each importance point over the
patients still at risk there. The hazard at a time depends only on the
interval covering that time, so setting the whole path is the same as
setting the one interval. The curves are marginal: they say nothing
about two predictors acting together.

**Count the exposure before reading a curve.** The table below gives the
patients at risk, patient-time and deaths at each importance point, and
a 0/1 or factor predictor gets each count per value. Patient-time is in
the units of the fit’s interval columns, years if they are in years. A
curve at a point with little exposure is decided by a handful of deaths:
on the first real study a rare time-varying 0/1 predictor’s hazard ratio
flipped from point to point, 13, 0.59, 74, 0.57, on 0 to 4 deaths a
point. The direction of such a predictor should come from a pooled
model, such as a `hz` job, not from these curves.

Code

``` r
# Counted on every patient the forest was grown on, not only the PD_N sample, and
# reported as counts alone: no row here describes one patient.
if (length(PD_VARS)) {
  .absent <- setdiff(PD_VARS, forest$xvar.names)
  if (length(.absent)) {
    stop("PD_VARS names a predictor the forest was not grown on: ", paste(.absent, collapse = ", "), call. = FALSE)
  }
  .train <- data.frame(id = forest$id, forest$yvar, forest$xvar)
  .windows <- imp$window.info
  .exposure <- function(k, var, value) {
    data.frame(variable = var, value = value, time.index = .windows$index, start = .windows$start,
               stop = .windows$stop, t(vapply(seq_len(nrow(.windows)), function(i) {
                 a <- .windows$start[i]
                 b <- .windows$stop[i]
                 overlap <- pmax(0, pmin(.train$stop, b) - pmax(.train$start, a))
                 at <- k & overlap > 0
                 c(patients = length(unique(.train$id[at])), patient_time = sum(overlap[at]),
                   deaths = sum(.train$event[at] == 1 & .train$stop[at] <= b))
               }, numeric(3L))), row.names = NULL)
  }
  pd_exposure <- do.call(rbind, c(
    list(.exposure(rep(TRUE, nrow(.train)), "(all)", "all")),
    lapply(PD_VARS, function(v) {
      x <- .train[[v]]
      values <- if (is.factor(x)) levels(x) else if (all(x %in% c(0, 1))) c("0", "1") else return(NULL)
      do.call(rbind, lapply(values, function(value) .exposure(as.character(x) == value, v, value)))
    })
  ))
  knitr::kable(pd_exposure, digits = c(0, 0, 0, 3, 3, 0, 2, 0))
}
```

Table 6: Exposure at each importance point: patients at risk,
patient-time (in the units of the fit’s interval columns) and deaths, by
value for a 0/1 or factor predictor

Code

``` r
if (length(PD_VARS)) {
  # Quoted once, so the check below and cache_fit() read the same call; a cache_fit() of a quoted
  # call keys the call, so curves cached before this was quoted still load.
  .pd_code <- quote(
    local({
      train <- data.frame(id = forest$id, forest$yvar, forest$xvar)
      ids <- sample(unique(train$id), min(PD_N, length(unique(train$id))))
      nd <- train[train$id %in% ids, ]
      do.call(rbind, lapply(PD_VARS, function(v) {
        x <- nd[[v]]
        # A factor keeps its levels, so a factor labeled 0 and 1 is set by level, not by its codes.
        grid <- if (is.factor(x)) levels(x) else if (all(x %in% c(0, 1))) c(0, 1) else
          unique(stats::quantile(x, seq(0.05, 0.95, length.out = PD_GRID), names = FALSE))
        do.call(rbind, lapply(grid, function(g) {
          # [] <- keeps the column's class and levels.
          nd[[v]][] <- g
          h <- predict(forest, nd)$hazard.test[, .time_index, drop = FALSE]
          data.frame(variable = v, level = if (is.factor(x)) g else format(signif(g, 3)), time.index = .time_index,
                     time = forest$time.interest[.time_index], hazard = colMeans(h, na.rm = TRUE),
                     n.risk = colSums(!is.na(h)))
        }))
      }))
    })
  )
  # predict() dispatches to randomForestRHF's method, which cache_fit() cannot see in the code, so an
  # upgrade of the package would otherwise reuse curves its old version predicted. Refused outside
  # run_job() only when the curves will actually be computed: a current cache loads, even under REFIT.
  if (hvtiRutilities::cache_would_fit("rhf-partial", .pd_code, seed = SEED, dir = CACHE_DIR, refit = REFIT,
                                      packages = "randomForestRHF")) {
    hvtiRtemplates::guard_long_fit("rhf-partial", dir = CACHE_DIR,
                                   why = "each grid value predicts the hazard over every interval of the sample",
                                   refit = REFIT)
  }
  pd <- hvtiRtemplates:::.owner_only(.cache_file("rhf-partial"),
                                     cache_fit("rhf-partial", .pd_code, seed = SEED, dir = CACHE_DIR, refit = REFIT,
                                               packages = "randomForestRHF"))
  # n.risk depends on the point of follow-up only, so a point is kept or left out whole, and the report names it.
  .pd_all <- pd
  # The sample is PD_N patients, or every patient when the forest has fewer.
  .pd_n <- min(PD_N, length(unique(forest$id)))
  .pd_dropped <- sort(unique(pd$time[pd$n.risk < PD_MIN_RISK]))
  if (length(.pd_dropped)) {
    message("Partial dependence leaves out ", length(.pd_dropped), " point", if (length(.pd_dropped) > 1L) "s",
            " of follow-up, at ", paste(sprintf("%.2f", .pd_dropped), collapse = ", "), ": fewer than PD_MIN_RISK = ",
            PD_MIN_RISK, " of the ", .pd_n, " sampled patients were still at risk there.")
  }
  pd <- pd[pd$n.risk >= PD_MIN_RISK, ]
}
# With every point left out there is nothing to draw, and the report says so instead of stopping.
if (length(PD_VARS) && !nrow(pd)) {
  message("No point of follow-up had PD_MIN_RISK = ", PD_MIN_RISK, " or more of the ", .pd_n, " sampled patients at ",
          "risk, so there is no partial dependence figure. Lower PD_MIN_RISK or raise PD_N.")
} else if (length(PD_VARS)) {
  pd$point <- factor(sprintf("%.2f", pd$time), levels = sprintf("%.2f", sort(unique(pd$time))))
  # Each predictor's values in grid order on a discrete axis, keyed by predictor so two predictors sharing a
  # label do not share a place.
  .key <- paste(pd$variable, pd$level, sep = "\r")
  pd$at <- factor(.key, levels = unique(.key))
  .fig <- ggplot2::ggplot(pd, ggplot2::aes(at, hazard, color = point, group = point)) +
    ggplot2::geom_line() +
    ggplot2::geom_point(size = 1) +
    ggplot2::scale_x_discrete(labels = function(b) sub("^.*\r", "", b)) +
    ggplot2::facet_wrap(~variable, scales = "free_x") +
    ggplot2::labs(x = "Value held fixed across follow-up",
                  y = if (isTRUE(PD_LOG)) "Mean predicted hazard (log scale)" else "Mean predicted hazard", color = "Time") +
    hvtiPlotR::theme_hv_manuscript(base_size = 12, legend.position = "top", legend.title = ggplot2::element_text())
  if (isTRUE(PD_LOG)) .fig <- .fig + ggplot2::scale_y_log10()
  save_figure(.fig, "rhf-explain-partial")
  .fig
}
```

## About this run

| Group | Item | Value |
|:---|:---|:---|
| Run | Started | 2026-12-19 11:23:34 EST |
|  | Ended | 2026-12-19 11:23:38 EST |
|  | Duration | 4 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Identifiability | at_risk: `Scored` | 1 |
|  | small: `Observed` | 1 |
| Job | File | rhf.explain.event.rhf.qmd |
|  | Template | rhf.explain |
|  | Subject | event |
|  | Type | rhf |
|  | hvtiRtemplates | 1.7.8 |
| Dataset `intervals` | Version file | intervals_20261219.parquet |
|  | Version date | 2026-12-19 |
|  | Source file | intervals.rds |
|  | sha256 | beb287931ea4 |
|  | Manifest | current |
| Upstream | Handoff | `event-rhf/rhf.rds` (forest), rendered 2026-12-19 11:23:26 -0500, data intervals_20261219.parquet |
| Reproducibility | Seed | 2026 |
|  | renv | not active |
|  | Packages | randomForestRHF 2.1.0, ggRandomForests 4.1.0, hvtiRutilities 1.5.33, hvtiPlotR 2.8.29 |
