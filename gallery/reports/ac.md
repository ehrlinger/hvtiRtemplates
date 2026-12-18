# Actuarial life table

# Actuarial life table

Published

2026-12-18 14:43

An `ac` job is the first look at an outcome: the Kaplan-Meier life
table, survival and patients at risk at the reporting horizons, the
follow-up, the strata compared, and the figures read before any hazard
model. Those are the survival curve, the cumulative-hazard views that
suggest the phases an `hz` job fits, and a manuscript figure with the
numbers at risk beneath it. The parametric fit is `hz`, and the figures
that lay that fit over these estimates are `hp`.

**More.** The package site’s article on the hazard templates steps
through how the cumulative-hazard views suggest the phases an `hz` job
fits, says what each section of this report shows, and lists the study
choices:
<https://ehrlinger.github.io/hvtiRtemplates/articles/method-hazard.html>

Code

``` r
SUBJECT <- "dead"
TYPE    <- "hz"
.in <- knitr::current_input(dir = TRUE)
suppressPackageStartupMessages(library(hvtiRutilities))
# 1.4.1 is the floor hvtiRtemplates declares; hzr_kaplan() itself needs 1.3.2.
if (utils::packageVersion("TemporalHazard") < "1.4.1") {
  stop("This job needs TemporalHazard >= 1.4.1 for hzr_kaplan(); ",
       utils::packageVersion("TemporalHazard"), " is installed.", call. = FALSE)
}
if (utils::packageVersion("hvtiPlotR") < "2.8.29") {
  stop("This job needs hvtiPlotR >= 2.8.29 (the package floor) for hv_atrisk_compose() and hv_group_palette(); ",
       utils::packageVersion("hvtiPlotR"), " is installed.", call. = FALSE)
}
if (!requireNamespace("patchwork", quietly = TRUE)) {
  stop("This job needs the patchwork package for its page of cumulative-hazard views.", call. = FALSE)
}
# The study root is the nearest directory above this file holding _study.yml,
# so the job renders the same from the Render button, quarto render, or
# render_job(), at any depth, with no path in this document to edit.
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
# The overall life table is saved after it is fitted. `hp` reads that exact
# handoff by set and refuses an older lineage-free artifact.
# The draft banners, if any, and the box under the title, after all the code above.
.job$notice
```

**final** · data `built` `built_20261218.parquet`, dated 2026-12-18 ·
rendered by gallery on gallery · hvtiRtemplates 1.7.7

## Study choices

Edit these values for this study before rendering. The life table, the
horizons, the tests and the figures are computed by
`hvtiRtemplates::life_table()` and its companions, the counterpart of
the SAS `%KAPLAN` macro; `?life_table` lists what each one does.

Code

``` r
# MIGRATE-BEGIN: ac-data
# Demo: the dataset this job reads, by the name _study.yml registers it under.
# "built" is the study's built dataset, whatever its file is called. A file name
# with its extension, such as "match_set.rds", reads an unregistered file from
# the study's datasets folder, and marks the report a draft.
# In the hazard chain (ac, hz, hm), keep "built" while hz names "imputed_mean",
# the mean-imputed data an `mi` job made from it: that keeps every row and
# fills no outcome, so this job describes the patients hz and hm fit, on the
# data as observed. hp checks that the two read the same patients, TIME and EVENT.
DATASET <- "built"
# MIGRATE-END: ac-data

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
# "cabg", and give that job the WHERE. For a quick look at a subgroup, use the
# Exploration section at the end instead.
WHERE <- NULL

# Demo: the identifier of the unit this job counts, one column. Usually the patient, "ccfid".
# Where a patient enters the study once per operation, name the study's "ccfidu" (the ccfid and
# operation date together), so each operation is its own unit. If the data has no "ccfid" column,
# the job uses MRN, then eMRN; name another column, such as "randid", if the study uses one.
ID <- "patient_id"

# Demo: the column or columns that make each row unique, checked as the data are read.
# KEY <- ID means one row per ID. Repeated measures add the visit's time or date,
# for example KEY <- c(ID, "iv_echo"): ID still names the patient or operation, KEY the row.
KEY <- ID

# Optional, and needs no edit: NULL reads the cohort alone. To join one
# registered ancillary dataset (echoes, labs, the match assignments a
# propensity job saved), name it in JOIN. The cohort above decides the
# patients, one row each; the joined records of other patients are dropped and
# counted in the data table.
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

# MIGRATE-BEGIN: ac-response
# Demo: the follow-up time and its event indicator. The horizons in grid, PLOT_MAX,
# RISK_TIMES and CI_TIMES below are all in TIME's units: years for iv_dead.
TIME   <- "iv_dead"
EVENT  <- "dead"
# MIGRATE-END: ac-response

# Optional: a case weight, NULL for none, such as "weight" in a cm-match set made
# with ESTIMAND <- "ATM". Every patient then counts as its weight, censored or
# not, as the SAS %KAPLAN jobs that set EVENT=dead*w and RCENSOR=(1-dead)*w
# counted them; EVENT stays the 0/1 indicator. The limits keep %KAPLAN's
# arithmetic on the weighted counts, which reads each weight as that many
# patients: scaling every weight down widens them and up narrows them. The strata are not
# tested: those tests count patients.
CASE_WEIGHT <- NULL

# MIGRATE-BEGIN: ac-strata
# Demo: the stratification variables, or NULL for the whole cohort only. Each
# is analyzed on its own: c("female", "tr_strat") gives a table, tests and
# figures by sex, then another set by treatment, not a cross-tab of the two.
# The whole cohort is always reported first. A grouping the dataset lacks is
# made in "Derived strata" below.
STRATA <- c("lvef_grp", "hx_chf")
# MIGRATE-END: ac-strata

# How the manuscript figures name each stratum. A figure labels each curve where it
# ends, in the curve's color, and carries no legend. NULL labels a curve with its
# value (0, 1) and titles the figure with the variable's name. Name a variable's
# levels, and optionally a title, so a reader needs no codebook:
# STRATA_LABELS <- list(female = c("0" = "Male", "1" = "Female"),
#                       hx_htn = list(label = "History of hypertension", levels = c("0" = "No", "1" = "Yes")))
# Levels alone give no title, as for female above, where Male and Female say it;
# label = "" drops the title from a variable given no levels. Only the figures change:
# the tables and tests list the values as the data holds them.
STRATA_LABELS <- NULL

# Optional, and only for a grouping made in "Derived strata" below. DERIVED does
# not make the grouping and does not stratify by it: name it in STRATA for that.
# DERIVED names each derived column with the column it was cut from, e.g.
# DERIVED <- c(lvef_grp = "lvef"), and the job then prints the source's range
# within each group, so cutpoints applied in the wrong order show before any estimate.
DERIVED <- c(lvef_grp = "lvef")

# Optional: the counts of the SAS reference, to have the job stop when the rows
# it reads differ, e.g. list(n = 69, n_events = 50, n_censored = 19).
# NULL reports the counts the job finds and checks them against nothing.
EXPECTED <- list(n = 800L, n_events = 445L, n_censored = 355L)

# The unit the report shows time in, as a multiple of TIME's own: 1 keeps it,
# 12 shows a TIME in years as months and 365.2425 as days. Every table and
# figure below is then in that unit, and so are grid, PLOT_MAX, RISK_TIMES and
# CI_TIMES; set X_LABEL to match. The life table saved for hp (estimates/ac.rds)
# stays in TIME's own unit, so the jobs downstream read the same times whatever
# this report shows.
TIME_SCALE <- 1

# Reporting horizons, in the report's unit (years here), and their labels.
# NULL labels each horizon with its value; labs <- c("30 days", "6 months",
# "1 year", paste(2:10, "years")) names them. Another grid: c(1, seq(2, 20, by = 2)).
# MIGRATE-BEGIN: ac-grid
grid <- c(30 / 365.2425, 0.5, 1:10)
# MIGRATE-END: ac-grid
labs <- NULL

# The life table's rows: TRUE prints a row for each death (SAS PEVENT=1);
# FALSE adds a row for each censored patient as well (PEVENT=0).
# MIGRATE-BEGIN: ac-event-only
EVENT_ONLY <- TRUE
# MIGRATE-END: ac-event-only

# %KAPLAN's CLEVEL default: one standard error, NOT 95%. This is a SAS
# convention rather than a study choice; change it only if your SAS job
# overrides CLEVEL, and say so in the report if you do.
# MIGRATE-BEGIN: ac-clevel
CLEVEL <- 0.68268948
# MIGRATE-END: ac-clevel

# The figures' last time. NULL draws to the end of follow-up; a manuscript
# figure usually stops where enough patients remain at risk, e.g. PLOT_MAX <- 15.
# Judge that by the number at risk, not a percentage of the cohort: the tail is
# unreliable because one event among a few patients drops the curve a long way,
# and that depends on how many are left. JTCVS asks for at least 10 at risk at the
# last time plotted; read the count from the figure's at-risk row (RISK_TIMES)
# or the horizons table, with PLOT_MAX among the times either one reports.
# MIGRATE-BEGIN: ac-plot-max
PLOT_MAX <- NULL
# MIGRATE-END: ac-plot-max

# The times the manuscript figure counts patients at risk, e.g. 0:10; NULL
# takes evenly spaced times across the axis. Times closer together than about a
# twentieth of the axis, such as 30 days beside 0, print over each other.
# MIGRATE-BEGIN: ac-risk-times
RISK_TIMES <- NULL
# MIGRATE-END: ac-risk-times

# The times the manuscript figure's x-axis ticks at. NULL ticks at RISK_TIMES, so
# each count stands under a tick of its own. Set it to tick more often than the
# counts are taken, e.g. X_BREAKS <- 0:15 with RISK_TIMES <- c(0, 5, 10, 15): every
# year carries a tick, and only every fifth a number at risk. Keep each RISK_TIMES
# time among X_BREAKS, or its count stands under no tick.
# MIGRATE-BEGIN: ac-x-breaks
X_BREAKS <- NULL
# MIGRATE-END: ac-x-breaks

# The labels under those ticks. NULL prints each time rounded to two decimals,
# so 30 / 365.2425 reads 0.08 rather than every tick carrying eight digits, and
# a time under 0.01 to one significant digit, so a day in years reads 0.003, not 0.
# Where two times would print alike, as 0.011 and 0.014 would, both get a digit more.
# Name them instead with one label per tick, in the same order: per X_BREAKS time,
# or per RISK_TIMES time when X_BREAKS is NULL, e.g.
# RISK_TIMES <- c(0, 30 / 365.2425, 1:10) with X_TICK_LABELS <- c(0, "30 d", 1:10).
# Keep the times themselves unrounded: they set where the counts are taken.
X_TICK_LABELS <- NULL

# How the manuscript figure shows the CLEVEL limits. CI_BAND draws them as a
# continuous band. CI_TIMES draws a bar at each of the times given, e.g.
# c(30 / 365.2425, 1, 5), as the SAS jobs mark chosen points; each bar spans the
# limits the horizon tables report at that time, and a time before the first
# event or past the end of follow-up has none and draws no bar. Either, both or
# neither: CI_BAND <- FALSE with CI_TIMES set gives the SAS figure's bars alone.
# Under the straight lines below (STEPS <- FALSE) a bar is drawn at the last
# event at or before its time: the table's limits hold from that event on, and
# only there does the line pass through the estimate they bracket. With sparse
# events a bar can therefore stand well left of the time asked for.
# MIGRATE-BEGIN: ac-ci-band
CI_BAND <- TRUE
# MIGRATE-END: ac-ci-band
CI_TIMES <- NULL

# How the figures join one event to the next. FALSE joins the events with
# straight lines, as the SAS %KAPLAN figures do; TRUE draws the Kaplan-Meier
# steps, flat between events and dropping at each one.
STEPS <- FALSE

# Where the survival curves carry a point. "events" puts one at each event, so a
# reader sees where the estimate moves and how often. "ci" puts one only where a
# CI_TIMES bar stands, a lighter figure for a cohort with many events; "none"
# draws no points. On the reading page, which has no bars, a "ci" point marks the
# last event at or before each CI_TIMES time; its cumulative-hazard views keep theirs.
POINTS <- "events"

# How the manuscript figure's curve begins and ends. START <- "line" joins time
# zero straight to the first event, as the SAS figures do; "flat" holds 100%
# until the first event and drops there. Under STEPS it is flat either way.
# EXTEND <- TRUE ends the solid curve at the last event and carries the last
# estimate on as a dashed line to the figure's last time (PLOT_MAX, or the
# longest follow-up of any stratum, which may lie past a stratum's own), so a
# stretch with no event does not read as one estimated throughout. A stratum
# with no event is that dashed line alone, level from time zero. The curves
# themselves are always solid: the dash marks the carried estimate and nothing
# else. Both change only the drawing: no time or estimate in the data, the
# tables or the saved life table moves.
START <- "line"
EXTEND <- FALSE

# What the manuscript figure's curve shows. FALSE draws survival, falling from
# 100%. TRUE draws its complement, 1 minus Kaplan-Meier, rising from 0; its
# limits and bars flip with it. "both" stacks the two: survival in one panel, its
# complement in a panel under it on the same time axis, and one row of patients
# at risk beneath both. The two are never drawn on one set of axes. The tables
# report survival either way.
# For all-cause death, 1 minus Kaplan-Meier IS the cumulative mortality. For an
# event death can pre-empt (reoperation, readmission), a death here is a
# censoring, and 1 minus Kaplan-Meier then overstates the event's cumulative
# incidence: it estimates the risk in a world where nobody dies. Report such an
# event with a competing-risk estimate, not with this curve under that name.
COMPLEMENT <- FALSE

# What the curve estimates, named for its figures' and tables' captions and its
# y-axis title. NULL is "Survival", right when EVENT is all-cause death. For any
# other event name it as the paper will, e.g. OUTCOME <- "Freedom from reoperation".
OUTCOME <- NULL

# The manuscript figure's y-axis title. NULL gives OUTCOME with "(%)", or
# "1 - Kaplan-Meier (%)" under COMPLEMENT; name the event for a reader,
# e.g. Y_LABEL <- "Mortality (%)" when EVENT is all-cause death. Under
# COMPLEMENT <- "both" give two titles, survival's panel first, e.g.
# Y_LABEL <- c("Survival (%)", "Mortality (%)").
# MIGRATE-BEGIN: ac-y-label
Y_LABEL <- NULL
# MIGRATE-END: ac-y-label

# The figures' x-axis title, naming the unit TIME_SCALE shows time in,
# e.g. X_LABEL <- "Months" with TIME_SCALE <- 12.
# MIGRATE-BEGIN: ac-x-label
X_LABEL <- "Years"
# MIGRATE-END: ac-x-label

# Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher);
# options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package.
# SAVE_FIGURES <- FALSE saves none; FIGURES keeps only the figures whose names
# start with one of its entries, e.g. FIGURES <- c("ac-survival"). The names are the
# file names, listed for each template in the templates README.
SAVE_FIGURES <- TRUE
FIGURES <- NULL
```

## Cohort

Code

``` r
# The checksum of every dataset in manifest.yaml is checked before anything is
# read, so a result can name the data that produced it. It stops on a mismatch.
hvtiRutilities::verify_manifest(file.path(.root, "manifest.yaml"))
.cfg <- study_config(start = .root, require_data = hvtiRtemplates:::.needs_study_dataset(DATASET, ANALYSIS_SET))
job_data <- hvtiRtemplates::read_job_data(.cfg, dataset = DATASET, analysis_set = ANALYSIS_SET,
                                          where = WHERE, id_col = ID, key_cols = KEY, join = JOIN, join_cols = JOIN_VARS,
                                          reduce = REDUCE, join_key_cols = JOIN_KEY, one_row_per_patient = TRUE)
# The cohort is ac_data, not d: the name stays put when chunks from another job run in
# the same R session, so the console can always ask of it, e.g.
# table(ac_data$female, ac_data[[EVENT]]).
ac_data <- job_data$data
.provenance_data <- c(if (exists(".provenance_data")) .provenance_data else list(), list(job_data$provenance),
                      if (!is.null(job_data$provenance_join)) list(job_data$provenance_join))
# From here on TIME is in the report's unit. hp's life table is fitted on the
# rows as read, .d_read, so it stays in TIME's own unit.
if (!is.numeric(TIME_SCALE) || length(TIME_SCALE) != 1L || !is.finite(TIME_SCALE) || TIME_SCALE <= 0) {
  stop("TIME_SCALE must be one positive number, e.g. 1, 12 or 365.2425.", call. = FALSE)
}
.d_read <- if (TIME_SCALE == 1) NULL else ac_data
ac_data[[TIME]] <- as.numeric(ac_data[[TIME]]) * TIME_SCALE
knitr::kable(job_data$record, col.names = c("Data", ""))
```

| Data                |                                          |
|:--------------------|:-----------------------------------------|
| Source              | dataset `built` (built_20261218.parquet) |
| Rows read           | 800                                      |
| ID                  | `patient_id`                             |
| Identifiers dropped | none                                     |
| Rows kept           | 800 rows on 800 patients                 |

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
cc <- cohort_counts(ac_data, time_col = TIME, event_col = EVENT)
if (!is.null(EXPECTED)) assert_cohort(ac_data, expected = EXPECTED, time_col = TIME, event_col = EVENT)

# A time of zero, a death on the day of operation, is kept: the life table
# takes it as it is, and hz fits it as interval-censored between 0 and one day.
# A negative time is an error in the data. Its fix belongs in the dataset build,
# not here: a job reshapes data and never corrects it, and every job reading the
# cohort must see the same follow-up.
# Only rows the cohort counts are checked: a row with no EVENT is not analyzed.
.n_neg <- sum(as.numeric(ac_data[[TIME]])[!is.na(ac_data[[EVENT]])] < 0, na.rm = TRUE)
if (.n_neg > 0) {
  stop(TIME, " has ", .n_neg, " negative time(s). Correct them in the dataset build, not in this job: ",
       "a negative time is an error in the data, so trace it to its source.", call. = FALSE)
}

knitr::kable(data.frame(
  quantity = c("n_analysable", "n_events", "n_censored"),
  n        = c(cc$n, cc$n_events, cc$n_censored),
  percent  = round(100 * c(cc$n, cc$n_events, cc$n_censored) / cc$n, 1)
))
```

| quantity     |   n | percent |
|:-------------|----:|--------:|
| n_analysable | 800 |   100.0 |
| n_events     | 445 |    55.6 |
| n_censored   | 355 |    44.4 |

Table 2: Analysable patients, events and censored patients

Code

``` r
# A row whose event is missing is not analyzed, and is counted here so it is seen.
.ev <- as.character(as.numeric(ac_data[[EVENT]]))
.ev[is.na(.ev)] <- "missing"
.freq <- as.data.frame(table(value = factor(.ev, levels = intersect(c("0", "1", "missing"), unique(.ev)))),
                       stringsAsFactors = FALSE)
names(.freq)[1] <- EVENT
.freq$percent <- round(100 * .freq$Freq / sum(.freq$Freq), 1)
.freq$cumulative <- cumsum(.freq$Freq)
knitr::kable(.freq, row.names = FALSE)
```

| dead | Freq | percent | cumulative |
|:-----|-----:|--------:|-----------:|
| 0    |  355 |    44.4 |        355 |
| 1    |  445 |    55.6 |        800 |

Table 3: The event over every row read, missing included (PROC FREQ with
MISSING)

These are the counts the job found, the `PROC FREQ` of the event over
every row read, missing included. With `EXPECTED` set, a rendered report
is also evidence that the analysable cohort’s counts in the table above
matched the SAS reference. A row whose event is missing is counted here
but is not part of that check.

Code

``` r
# Percentiles are SAS's PROC UNIVARIATE default definition (PCTLDEF=5), which is
# R's quantile type 2, so the median follow-up quoted in a manuscript matches.
# The upper tail is where follow-up is judged, so it is read at 75, 85, 90 and 95
# (decided 2026-12-07); the lower tail needs only the 15th.
fu_row <- function(who, t) {
  q <- stats::quantile(t, c(0.15, 0.50, 0.75, 0.85, 0.90, 0.95), type = 2, names = FALSE)
  data.frame(patients = who, n = length(t), mean = mean(t), sd = stats::sd(t), min = min(t),
             p15 = q[1], median = q[2], p75 = q[3], p85 = q[4], p90 = q[5], p95 = q[6], max = max(t))
}
.fu <- ac_data[!is.na(ac_data[[TIME]]) & !is.na(ac_data[[EVENT]]), , drop = FALSE]
.fu_t <- as.numeric(.fu[[TIME]])
.censored <- as.numeric(.fu[[EVENT]]) == 0
# All patients, those with the event and those censored, so the counts and their
# follow-up are read here without going back to dc-gfup. A group with no patient has no row.
knitr::kable(rbind(fu_row("all", .fu_t), if (any(!.censored)) fu_row(paste0("event (", EVENT, ")"), .fu_t[!.censored]),
                   if (any(.censored)) fu_row("censored", .fu_t[.censored])),
             row.names = FALSE, digits = 2)
```

| patients     |   n |  mean |   sd | min |  p15 | median |   p75 |   p85 |   p90 |   p95 |   max |
|:-------------|----:|------:|-----:|----:|-----:|-------:|------:|------:|------:|------:|------:|
| all          | 800 |  9.48 | 8.09 |   0 | 1.54 |   7.14 | 14.29 | 18.96 | 22.24 | 25.70 | 34.60 |
| event (dead) | 445 |  7.06 | 6.40 |   0 | 0.96 |   5.02 | 11.12 | 14.13 | 17.27 | 20.25 | 26.51 |
| censored     | 355 | 12.51 | 8.93 |   0 | 2.99 |  10.22 | 18.92 | 24.69 | 25.91 | 28.86 | 34.60 |

Table 4: Follow-up in Years, of all patients, of those with the event
and of those censored (event-free)

Goodness of follow-up, for a study whose patients die early or whose
follow-up is in doubt, is the `dc-gfup` job.

## Derived strata

A grouping the dataset lacks, such as ejection fraction cut into three
groups, is made here and named in `DERIVED`. A grouping that more than
one job needs belongs in the dataset build instead.

Code

``` r
# Optional: derive a grouping STRATA names that the dataset lacks, then name it
# and its source in DERIVED in the study choices, so the table below reads one
# against the other.
# The example makes three ejection-fraction groups from lvef; uncomment and
# adapt it. SAS derives categories by cumulative overwrites, each later line
# overwriting the ones before, so transcribe the ORDER from the SAS as well as
# the cutpoints. Keep a missing source missing: the patient is then dropped from
# the stratified tables, as %KAPLAN drops them, instead of joining a group.
ac_data$lvef_grp <- 3
ac_data$lvef_grp[which(ac_data$lvef < 50)] <- 2
ac_data$lvef_grp[which(ac_data$lvef < 40)] <- 1
ac_data$lvef_grp[is.na(ac_data$lvef)] <- NA
```

Code

``` r
# A cumulative-overwrite derivation fails QUIETLY: reorder the conditions and
# every patient still lands in some category, the counts still sum to the
# cohort, and every stratified estimate below is wrong while looking entirely
# plausible. So the derivation is checked against the data it came from: the
# source RANGE within each category. Correctly ordered, the ranges are disjoint
# and ascend with the category; overlapping or inverted ranges mean the
# overwrites ran in the wrong order.
if (length(DERIVED)) {
  .miss <- setdiff(c(names(DERIVED), unname(DERIVED)), names(ac_data))
  if (length(.miss)) {
    stop("DERIVED names column(s) not in the data: ", paste(.miss, collapse = ", "),
         ". Name each derived column and its source as the optional-derive chunk made them.",
         hvtiRtemplates:::.column_case_hint(.miss, names(ac_data)), call. = FALSE)
  }
  derived_rows <- function(cat) {
    src <- DERIVED[[cat]]
    lv <- ac_data[[cat]]
    do.call(rbind, lapply(c(sort(unique(lv[!is.na(lv)])), if (anyNA(lv)) NA), function(k) {
      v <- ac_data[[src]][if (is.na(k)) is.na(lv) else which(lv == k)]
      r <- if (any(!is.na(v))) range(v, na.rm = TRUE) else c(NA_real_, NA_real_)
      data.frame(category = cat, level = k, n = length(v), source = src,
                 src_min = r[1], src_max = r[2], src_missing = sum(is.na(v)))
    }))
  }
  knitr::kable(do.call(rbind, lapply(names(DERIVED), derived_rows)), row.names = FALSE, digits = 4)
}
```

| category | level |   n | source | src_min | src_max | src_missing |
|:---------|------:|----:|:-------|--------:|--------:|------------:|
| lvef_grp |     1 |  85 | lvef   |      20 |      39 |           0 |
| lvef_grp |     2 | 237 | lvef   |      40 |      49 |           0 |
| lvef_grp |     3 | 478 | lvef   |      50 |      75 |           0 |

Table 5: Each derived category against the variable it came from

When this job derives a grouping, read the ranges before reading
anything below. They must not overlap between levels of the same
category, and they must ascend with the level.

## Estimation

Code

``` r
# unnumbered: defines helpers only
# What the curve estimates, as the captions and axis titles name it: OUTCOME,
# or "Survival". Lower-cased where a caption puts it mid-sentence.
if (!is.null(OUTCOME) && !(is.character(OUTCOME) && length(OUTCOME) == 1L && nzchar(OUTCOME))) {
  stop('OUTCOME must be NULL or one name, e.g. "Freedom from reoperation".', call. = FALSE)
}
.outcome <- if (is.null(OUTCOME)) "Survival" else OUTCOME
.outcome_lc <- paste0(tolower(substring(.outcome, 1, 1)), substring(.outcome, 2))
# The times the manuscript figure counts patients at risk.
risk_times <- function(plot_max) {
  at <- if (is.null(RISK_TIMES)) pretty(c(0, plot_max)) else RISK_TIMES
  at[at <= plot_max]
}
# The times its x-axis ticks at: X_BREAKS, or the times it counts at risk.
axis_times <- function(plot_max) {
  if (is.null(X_BREAKS)) risk_times(plot_max) else X_BREAKS[X_BREAKS <= plot_max]
}
.fence <- strrep("`", 3)
.seen <- new.env()
# Prints `code` as a child chunk with its own label and caption, so each table
# and figure the loops below make is numbered and can be cited.
.child <- function(label, caption, code, opts = character()) {
  label <- gsub("(^-+|-+$)", "", gsub("[^a-z0-9]+", "-", tolower(label)))
  if (!is.null(.seen[[label]])) stop("Two outputs would share the label ", label, ".", call. = FALSE)
  .seen[[label]] <- TRUE
  .opt <- paste0("#| ", sub("-.*$", "", label), "-cap: ", encodeString(caption, quote = "\""))
  cat(knitr::knit_child(text = c(paste0(.fence, "{r}"), paste0("#| label: ", label), .opt, opts, code, .fence),
                        envir = parent.frame(), quiet = TRUE), sep = "\n")
  cat("\n")
}

# Survival and its limits as percentages, the way the tables report them.
as_percent <- function(x) {
  for (col in intersect(c("survival", "cl_lower", "cl_upper"), names(x))) x[[col]] <- round(100 * x[[col]], 1)
  x
}

# A life table for print, each stratum's rows ending on a row that totals its
# events, so the sum can be checked against the counts above; with CASE_WEIGHT the
# total is of weighted events, labeled so, and cannot be. Only the events are
# totalled: a total of n_censor would not match the censored count on a PEVENT=1
# table, which leaves out patients censored after the last event. Cells become
# text so the total row can say "Total"; kable() takes the "align" attribute.
with_event_totals <- function(x) {
  num <- vapply(x, is.numeric, logical(1))
  shown <- x
  shown[] <- lapply(x, function(col) {
    if (!is.numeric(col)) return(as.character(col))
    # Four decimals, as kable(digits = 4) printed them; digits = 15 keeps format()'s
    # default of seven significant digits from cutting a time in days short.
    vapply(round(col, 4), function(v) format(v, digits = 15, scientific = FALSE, drop0trailing = TRUE, trim = TRUE), "")
  })
  # Groups come from the strata counts, not the rows, so a stratum with no events
  # (no event rows) still ends on a total of 0; unstratified, the one group is "".
  by <- if ("stratum" %in% names(x)) x$stratum else rep("", nrow(x))
  groups <- if ("stratum" %in% names(x)) attr(x, "counts")$stratum %||% unique(by) else ""
  out <- do.call(rbind, lapply(groups, function(s) {
    total <- shown[1, , drop = FALSE]
    total[] <- ""
    if ("stratum" %in% names(x)) total$stratum <- s
    total$time <- if (is.null(CASE_WEIGHT)) "Total" else "Weighted total"
    total$n_event <- as.character(sum(x$n_event[by == s]))
    rbind(shown[by == s, , drop = FALSE], total)
  }))
  rownames(out) <- NULL
  attr(out, "align") <- ifelse(num, "r", "l")
  out
}
```

Code

``` r
# Flags what a reader could learn about one patient, by column and count. It changes no number.
# The follow-up table shows the longest follow-up, and a stratum's curve is its few patients' events.
# The life tables leave out a row missing its time or its event, so the counts here do too.
# Numbers at risk are counted where the report states them as the deliverable, the horizon tables
# and the figure's row. A life table's own rows are not: every table runs out to its last patient.
# With CASE_WEIGHT they count the patients of positive weight, as the horizon table and the figure print them.
.fu_rows <- !is.na(ac_data[[TIME]]) & !is.na(ac_data[[EVENT]])
.fu_end <- max(as.numeric(ac_data[[TIME]][.fu_rows]), 0)
.at_risk <- function(strata, column) {
  .times <- sort(unique(c(grid, risk_times(if (is.null(PLOT_MAX)) .fu_end else PLOT_MAX))))
  hvtiRtemplates:::.identifiability_counts(
    hvtiRtemplates::life_table_at(ac_data, TIME, EVENT, times = .times, strata_col = strata, weight_col = CASE_WEIGHT,
                                  conf_level = CLEVEL)$n_risk,
    column, check = "at_risk"
  )
}
# The weighted note states how many patients a weight of 0 leaves out, a count as small as any other.
.zero_w <- if (is.null(CASE_WEIGHT)) 0L else sum(ac_data[[CASE_WEIGHT]][.fu_rows] == 0)
cat(hvtiRtemplates:::.identifiability_notice(do.call(rbind, c(
  list(hvtiRtemplates:::.identifiability_check(ac_data[.fu_rows, , drop = FALSE], STRATA, cells = STRATA, extremes = TIME,
                                               within = STRATA),
       hvtiRtemplates:::.identifiability_counts(.zero_w, "patients with a weight of 0"),
       .at_risk(NULL, "all patients")),
  lapply(STRATA, function(v) .at_risk(v, v))
))))
```

WarningBefore this goes in a manuscript

A number published from this report can point to one patient: a count of
3, an age of 94, the one longest follow-up. The checks below found such
numbers here. Nothing has been changed. For each, decide whether to
publish it as it is, round or group it, or leave it out.

- 2 of the numbers at risk shown for `lvef_grp` are under 5 patients.
  The last few patients followed can be recognized by anyone who knows
  how long they have been followed. End the table or figure where 5 or
  more remain, or decide that the count can be shown.
- 1 of the numbers at risk shown for `hx_chf` is under 5 patients. The
  last few patients followed can be recognized by anyone who knows how
  long they have been followed. End the table or figure where 5 or more
  remain, or decide that the count can be shown.

## Overall

Code

``` r
km <- hvtiRtemplates::life_table(ac_data, TIME, EVENT, weight_col = CASE_WEIGHT, conf_level = CLEVEL)
# hp reads the life table in TIME's own unit, whatever TIME_SCALE shows here.
.km_read <- if (TIME_SCALE == 1) km else hvtiRtemplates::life_table(.d_read, TIME, EVENT,
                                                                    weight_col = CASE_WEIGHT, conf_level = CLEVEL)
ac_art <- hvtiRtemplates:::.attach_handoff_lineage(
  list(overall = .km_read),
  data = .provenance_data,
  analysis = list(
    time = list(variable = TIME),
    event = list(variable = EVENT, event = 1L, censored = 0L)
  ),
  cohort = cc,
  # hp checks that ac and hz read the same rows with the same TIME and EVENT.
  # A weighted life table records its weight, so hp does not draw it over an unweighted model.
  selection = c(attr(job_data$record, "selection"), list(time = TIME, event = EVENT),
                if (!is.null(CASE_WEIGHT)) list(case_weight = CASE_WEIGHT))
)
saveRDS(ac_art, set_path("estimates", "ac.rds"))
# The saved life table is always the event rows, the table hp draws over.
.km_rows <- if (EVENT_ONLY) km else hvtiRtemplates::life_table(ac_data, TIME, EVENT,
                                                               weight_col = CASE_WEIGHT, conf_level = CLEVEL, event_only = FALSE)
.km_print <- with_event_totals(as_percent(.km_rows))
knitr::kable(.km_print, row.names = FALSE, align = attr(.km_print, "align"))
```

| time | n_risk | n_event | n_censor | survival | std_err | cl_lower | cl_upper | cumhaz | hazard | density | life |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 0.0003 | 800 | 6 | 1 | 99.2 | 0.0031 | 98.9 | 99.5 | 0.0075 | 30.1131 | 30 | 0.0003 |
| 0.001 | 793 | 1 | 0 | 99.1 | 0.0033 | 98.7 | 99.4 | 0.0088 | 1.6824 | 1.6688 | 0.001 |
| 0.002 | 792 | 2 | 0 | 98.9 | 0.0037 | 98.4 | 99.2 | 0.0113 | 2.5284 | 2.5032 | 0.002 |
| 0.003 | 790 | 1 | 0 | 98.7 | 0.0039 | 98.3 | 99.1 | 0.0126 | 1.2666 | 1.2516 | 0.003 |
| 0.005 | 789 | 1 | 0 | 98.6 | 0.0041 | 98.1 | 99 | 0.0139 | 0.6341 | 0.6258 | 0.0049 |
| 0.011 | 788 | 1 | 0 | 98.5 | 0.0043 | 98 | 98.9 | 0.0151 | 0.2116 | 0.2086 | 0.0109 |
| 0.014 | 787 | 2 | 0 | 98.2 | 0.0046 | 97.7 | 98.7 | 0.0177 | 0.8482 | 0.8344 | 0.0138 |
| 0.017 | 785 | 1 | 0 | 98.1 | 0.0048 | 97.6 | 98.5 | 0.0189 | 0.4249 | 0.4172 | 0.0168 |
| 0.022 | 784 | 1 | 0 | 98 | 0.005 | 97.4 | 98.4 | 0.0202 | 0.2553 | 0.2503 | 0.0217 |
| 0.023 | 783 | 1 | 0 | 97.9 | 0.0051 | 97.3 | 98.3 | 0.0215 | 1.278 | 1.2516 | 0.0227 |
| 0.029 | 782 | 1 | 0 | 97.7 | 0.0052 | 97.2 | 98.2 | 0.0228 | 0.2133 | 0.2086 | 0.0285 |
| 0.035 | 781 | 1 | 0 | 97.6 | 0.0054 | 97 | 98.1 | 0.0241 | 0.2135 | 0.2086 | 0.0344 |
| 0.036 | 780 | 1 | 0 | 97.5 | 0.0055 | 96.9 | 98 | 0.0253 | 1.2829 | 1.2516 | 0.0354 |
| 0.037 | 779 | 1 | 0 | 97.4 | 0.0057 | 96.7 | 97.9 | 0.0266 | 1.2845 | 1.2516 | 0.0363 |
| 0.041 | 778 | 2 | 0 | 97.1 | 0.0059 | 96.5 | 97.7 | 0.0292 | 0.6435 | 0.6258 | 0.0402 |
| 0.057 | 776 | 1 | 0 | 97 | 0.006 | 96.3 | 97.5 | 0.0305 | 0.0806 | 0.0782 | 0.0558 |
| 0.082 | 775 | 1 | 0 | 96.9 | 0.0062 | 96.2 | 97.4 | 0.0318 | 0.0516 | 0.0501 | 0.08 |
| 0.088 | 774 | 1 | 0 | 96.7 | 0.0063 | 96.1 | 97.3 | 0.0331 | 0.2155 | 0.2086 | 0.0858 |
| 0.098 | 773 | 1 | 0 | 96.6 | 0.0064 | 95.9 | 97.2 | 0.0344 | 0.1294 | 0.1252 | 0.0955 |
| 0.103 | 772 | 1 | 0 | 96.5 | 0.0065 | 95.8 | 97.1 | 0.0357 | 0.2592 | 0.2503 | 0.1003 |
| 0.106 | 771 | 1 | 0 | 96.4 | 0.0066 | 95.6 | 97 | 0.037 | 0.4326 | 0.4172 | 0.1032 |
| 0.109 | 770 | 1 | 0 | 96.2 | 0.0067 | 95.5 | 96.9 | 0.0383 | 0.4332 | 0.4172 | 0.1061 |
| 0.125 | 768 | 1 | 0 | 96.1 | 0.0068 | 95.4 | 96.7 | 0.0396 | 0.1303 | 0.1253 | 0.1215 |
| 0.136 | 767 | 1 | 0 | 96 | 0.0069 | 95.2 | 96.6 | 0.0409 | 0.1186 | 0.1139 | 0.1321 |
| 0.14 | 766 | 1 | 0 | 95.9 | 0.007 | 95.1 | 96.5 | 0.0422 | 0.3266 | 0.3133 | 0.1359 |
| 0.164 | 765 | 1 | 0 | 95.7 | 0.0071 | 95 | 96.4 | 0.0435 | 0.0545 | 0.0522 | 0.159 |
| 0.195 | 764 | 1 | 0 | 95.6 | 0.0072 | 94.8 | 96.3 | 0.0448 | 0.0423 | 0.0404 | 0.1886 |
| 0.202 | 763 | 1 | 0 | 95.5 | 0.0073 | 94.7 | 96.2 | 0.0461 | 0.1874 | 0.179 | 0.1953 |
| 0.211 | 762 | 1 | 0 | 95.4 | 0.0074 | 94.6 | 96.1 | 0.0474 | 0.1459 | 0.1392 | 0.2039 |
| 0.217 | 761 | 1 | 0 | 95.2 | 0.0075 | 94.4 | 95.9 | 0.0487 | 0.2192 | 0.2089 | 0.2096 |
| 0.23 | 760 | 1 | 0 | 95.1 | 0.0076 | 94.3 | 95.8 | 0.05 | 0.1013 | 0.0964 | 0.222 |
| 0.251 | 758 | 1 | 0 | 95 | 0.0077 | 94.2 | 95.7 | 0.0514 | 0.0777 | 0.0738 | 0.242 |
| 0.258 | 757 | 1 | 0 | 94.9 | 0.0078 | 94 | 95.6 | 0.0527 | 0.1888 | 0.1793 | 0.2487 |
| 0.261 | 756 | 1 | 0 | 94.7 | 0.0079 | 93.9 | 95.5 | 0.054 | 0.4412 | 0.4183 | 0.2515 |
| 0.276 | 755 | 1 | 0 | 94.6 | 0.008 | 93.8 | 95.4 | 0.0553 | 0.0884 | 0.0837 | 0.2657 |
| 0.321 | 754 | 1 | 0 | 94.5 | 0.0081 | 93.6 | 95.2 | 0.0567 | 0.0295 | 0.0279 | 0.3083 |
| 0.35 | 753 | 1 | 0 | 94.4 | 0.0082 | 93.5 | 95.1 | 0.058 | 0.0458 | 0.0433 | 0.3357 |
| 0.483 | 751 | 1 | 0 | 94.2 | 0.0082 | 93.4 | 95 | 0.0593 | 0.036 | 0.034 | 0.4612 |
| 0.493 | 750 | 1 | 0 | 94.1 | 0.0083 | 93.2 | 94.9 | 0.0607 | 0.1334 | 0.1257 | 0.4706 |
| 0.505 | 749 | 1 | 0 | 94 | 0.0084 | 93.1 | 94.8 | 0.062 | 0.1113 | 0.1047 | 0.4819 |
| 0.534 | 747 | 1 | 0 | 93.9 | 0.0085 | 93 | 94.7 | 0.0633 | 0.0515 | 0.0484 | 0.5092 |
| 0.547 | 746 | 2 | 0 | 93.6 | 0.0087 | 92.7 | 94.4 | 0.066 | 0.2065 | 0.1936 | 0.5214 |
| 0.565 | 744 | 1 | 0 | 93.5 | 0.0087 | 92.6 | 94.3 | 0.0674 | 0.0747 | 0.0699 | 0.5382 |
| 0.575 | 743 | 1 | 0 | 93.4 | 0.0088 | 92.4 | 94.2 | 0.0687 | 0.1347 | 0.1258 | 0.5476 |
| 0.622 | 740 | 1 | 0 | 93.2 | 0.0089 | 92.3 | 94.1 | 0.0701 | 0.169 | 0.1577 | 0.5914 |
| 0.629 | 739 | 1 | 0 | 93.1 | 0.009 | 92.2 | 94 | 0.0714 | 0.1934 | 0.1802 | 0.598 |
| 0.752 | 737 | 1 | 0 | 93 | 0.009 | 92 | 93.8 | 0.0728 | 0.6789 | 0.6317 | 0.7125 |
| 0.753 | 736 | 1 | 0 | 92.9 | 0.0091 | 91.9 | 93.7 | 0.0741 | 1.3596 | 1.2633 | 0.7134 |
| 0.769 | 735 | 1 | 0 | 92.7 | 0.0092 | 91.8 | 93.6 | 0.0755 | 0.0851 | 0.079 | 0.7283 |
| 0.773 | 734 | 1 | 0 | 92.6 | 0.0093 | 91.6 | 93.5 | 0.0769 | 0.3408 | 0.3158 | 0.732 |
| 0.792 | 733 | 1 | 0 | 92.5 | 0.0093 | 91.5 | 93.4 | 0.0782 | 0.0719 | 0.0665 | 0.7496 |
| 0.808 | 732 | 1 | 0 | 92.3 | 0.0094 | 91.4 | 93.2 | 0.0796 | 0.0854 | 0.079 | 0.7644 |
| 0.832 | 730 | 1 | 0 | 92.2 | 0.0095 | 91.2 | 93.1 | 0.081 | 0.0596 | 0.055 | 0.7865 |
| 0.885 | 727 | 1 | 0 | 92.1 | 0.0096 | 91.1 | 93 | 0.0823 | 0.1147 | 0.1057 | 0.8354 |
| 0.895 | 726 | 1 | 0 | 92 | 0.0096 | 91 | 92.9 | 0.0837 | 0.1378 | 0.1269 | 0.8446 |
| 0.916 | 725 | 1 | 0 | 91.8 | 0.0097 | 90.8 | 92.8 | 0.0851 | 0.0657 | 0.0604 | 0.8639 |
| 0.934 | 723 | 1 | 0 | 91.7 | 0.0098 | 90.7 | 92.6 | 0.0865 | 0.2307 | 0.2117 | 0.8805 |
| 0.957 | 720 | 1 | 0 | 91.6 | 0.0098 | 90.6 | 92.5 | 0.0879 | 1.3899 | 1.2738 | 0.9016 |
| 1.018 | 719 | 1 | 0 | 91.5 | 0.0099 | 90.4 | 92.4 | 0.0893 | 0.0228 | 0.0209 | 0.9574 |
| 1.024 | 718 | 1 | 1 | 91.3 | 0.01 | 90.3 | 92.3 | 0.0907 | 0.2323 | 0.2123 | 0.9629 |
| 1.036 | 716 | 1 | 0 | 91.2 | 0.01 | 90.1 | 92.2 | 0.0921 | 0.1165 | 0.1063 | 0.9739 |
| 1.044 | 715 | 1 | 0 | 91.1 | 0.0101 | 90 | 92 | 0.0935 | 0.1749 | 0.1594 | 0.9812 |
| 1.056 | 714 | 1 | 0 | 91 | 0.0102 | 89.9 | 91.9 | 0.0949 | 0.1168 | 0.1063 | 0.9921 |
| 1.067 | 713 | 2 | 0 | 90.7 | 0.0103 | 89.6 | 91.7 | 0.0977 | 0.2554 | 0.2319 | 1.0021 |
| 1.08 | 711 | 1 | 0 | 90.6 | 0.0104 | 89.5 | 91.6 | 0.0991 | 0.1083 | 0.0981 | 1.0139 |
| 1.084 | 710 | 1 | 0 | 90.4 | 0.0104 | 89.3 | 91.4 | 0.1005 | 0.3524 | 0.3189 | 1.0175 |
| 1.124 | 707 | 1 | 0 | 90.3 | 0.0105 | 89.2 | 91.3 | 0.1019 | 0.0745 | 0.0673 | 1.0537 |
| 1.147 | 705 | 1 | 0 | 90.2 | 0.0106 | 89.1 | 91.2 | 0.1033 | 0.2839 | 0.2562 | 1.0745 |
| 1.175 | 703 | 1 | 0 | 90.1 | 0.0106 | 88.9 | 91.1 | 0.1047 | 0.0791 | 0.0713 | 1.0997 |
| 1.204 | 702 | 1 | 0 | 89.9 | 0.0107 | 88.8 | 90.9 | 0.1062 | 0.0492 | 0.0442 | 1.1258 |
| 1.229 | 700 | 1 | 0 | 89.8 | 0.0107 | 88.7 | 90.8 | 0.1076 | 0.7148 | 0.6423 | 1.1483 |
| 1.263 | 697 | 1 | 0 | 89.7 | 0.0108 | 88.5 | 90.7 | 0.109 | 0.2051 | 0.1841 | 1.1789 |
| 1.316 | 695 | 1 | 0 | 89.5 | 0.0109 | 88.4 | 90.6 | 0.1105 | 0.048 | 0.043 | 1.2264 |
| 1.32 | 694 | 1 | 0 | 89.4 | 0.0109 | 88.3 | 90.5 | 0.1119 | 0.3605 | 0.3226 | 1.23 |
| 1.33 | 693 | 1 | 0 | 89.3 | 0.011 | 88.1 | 90.3 | 0.1134 | 0.1444 | 0.129 | 1.2389 |
| 1.338 | 692 | 1 | 0 | 89.2 | 0.011 | 88 | 90.2 | 0.1148 | 0.1808 | 0.1613 | 1.2461 |
| 1.341 | 691 | 1 | 0 | 89 | 0.0111 | 87.9 | 90.1 | 0.1163 | 0.4827 | 0.4301 | 1.2487 |
| 1.349 | 690 | 1 | 0 | 88.9 | 0.0112 | 87.7 | 90 | 0.1177 | 0.1813 | 0.1613 | 1.2558 |
| 1.376 | 688 | 1 | 0 | 88.8 | 0.0112 | 87.6 | 89.8 | 0.1192 | 0.0909 | 0.0808 | 1.2798 |
| 1.444 | 686 | 1 | 0 | 88.6 | 0.0113 | 87.5 | 89.7 | 0.1206 | 0.0973 | 0.0863 | 1.3402 |
| 1.472 | 685 | 1 | 0 | 88.5 | 0.0113 | 87.3 | 89.6 | 0.1221 | 0.0522 | 0.0462 | 1.365 |
| 1.51 | 684 | 1 | 0 | 88.4 | 0.0114 | 87.2 | 89.5 | 0.1235 | 0.0385 | 0.0341 | 1.3987 |
| 1.512 | 683 | 1 | 0 | 88.2 | 0.0115 | 87.1 | 89.3 | 0.125 | 0.7326 | 0.647 | 1.4004 |
| 1.522 | 682 | 1 | 0 | 88.1 | 0.0115 | 86.9 | 89.2 | 0.1265 | 0.1467 | 0.1294 | 1.4093 |
| 1.53 | 681 | 1 | 0 | 88 | 0.0116 | 86.8 | 89.1 | 0.1279 | 0.1837 | 0.1617 | 1.4163 |
| 1.551 | 679 | 1 | 0 | 87.9 | 0.0116 | 86.6 | 89 | 0.1294 | 0.2456 | 0.216 | 1.4348 |
| 1.559 | 678 | 1 | 0 | 87.7 | 0.0117 | 86.5 | 88.9 | 0.1309 | 0.1845 | 0.162 | 1.4418 |
| 1.617 | 674 | 1 | 0 | 87.6 | 0.0117 | 86.4 | 88.7 | 0.1324 | 0.2475 | 0.2169 | 1.4927 |
| 1.651 | 671 | 1 | 0 | 87.5 | 0.0118 | 86.2 | 88.6 | 0.1339 | 0.2486 | 0.2176 | 1.5225 |
| 1.655 | 670 | 1 | 0 | 87.3 | 0.0118 | 86.1 | 88.5 | 0.1354 | 0.3734 | 0.3264 | 1.526 |
| 1.656 | 669 | 1 | 0 | 87.2 | 0.0119 | 86 | 88.4 | 0.1369 | 1.4959 | 1.3055 | 1.5269 |
| 1.659 | 668 | 1 | 0 | 87.1 | 0.0119 | 85.8 | 88.2 | 0.1384 | 0.4994 | 0.4352 | 1.5295 |
| 1.686 | 666 | 1 | 0 | 86.9 | 0.012 | 85.7 | 88.1 | 0.1399 | 0.2504 | 0.2179 | 1.553 |
| 1.696 | 665 | 1 | 0 | 86.8 | 0.0121 | 85.6 | 88 | 0.1414 | 0.1505 | 0.1307 | 1.5617 |
| 1.743 | 663 | 1 | 0 | 86.7 | 0.0121 | 85.4 | 87.9 | 0.1429 | 0.1509 | 0.1309 | 1.6025 |
| 1.746 | 662 | 1 | 0 | 86.6 | 0.0122 | 85.3 | 87.7 | 0.1444 | 0.5039 | 0.4365 | 1.6051 |
| 1.785 | 660 | 1 | 0 | 86.4 | 0.0122 | 85.2 | 87.6 | 0.1459 | 0.0421 | 0.0364 | 1.6388 |
| 1.8 | 659 | 1 | 0 | 86.3 | 0.0123 | 85 | 87.5 | 0.1474 | 0.1012 | 0.0874 | 1.6518 |
| 1.812 | 657 | 1 | 0 | 86.2 | 0.0123 | 84.9 | 87.3 | 0.1489 | 0.1904 | 0.1642 | 1.6622 |
| 1.849 | 653 | 1 | 0 | 86 | 0.0124 | 84.7 | 87.2 | 0.1505 | 0.1533 | 0.1319 | 1.694 |
| 1.861 | 652 | 1 | 0 | 85.9 | 0.0124 | 84.6 | 87.1 | 0.152 | 0.1279 | 0.11 | 1.7044 |
| 1.866 | 651 | 1 | 0 | 85.8 | 0.0125 | 84.5 | 87 | 0.1535 | 0.3075 | 0.2639 | 1.7087 |
| 1.892 | 649 | 1 | 0 | 85.6 | 0.0125 | 84.3 | 86.8 | 0.1551 | 0.3084 | 0.2643 | 1.731 |
| 1.912 | 647 | 1 | 0 | 85.5 | 0.0126 | 84.2 | 86.7 | 0.1566 | 0.091 | 0.0779 | 1.7481 |
| 1.92 | 646 | 1 | 0 | 85.4 | 0.0126 | 84.1 | 86.6 | 0.1582 | 0.1936 | 0.1654 | 1.7549 |
| 1.924 | 645 | 1 | 0 | 85.2 | 0.0127 | 83.9 | 86.5 | 0.1597 | 0.3879 | 0.3309 | 1.7583 |
| 1.93 | 644 | 1 | 0 | 85.1 | 0.0127 | 83.8 | 86.3 | 0.1613 | 0.259 | 0.2206 | 1.7634 |
| 1.938 | 643 | 1 | 0 | 85 | 0.0128 | 83.7 | 86.2 | 0.1628 | 0.1946 | 0.1654 | 1.7703 |
| 1.947 | 641 | 1 | 0 | 84.8 | 0.0128 | 83.5 | 86.1 | 0.1644 | 1.5613 | 1.3256 | 1.7779 |
| 1.952 | 640 | 1 | 0 | 84.7 | 0.0129 | 83.4 | 85.9 | 0.166 | 0.3127 | 0.2651 | 1.7821 |
| 1.983 | 639 | 1 | 0 | 84.6 | 0.0129 | 83.2 | 85.8 | 0.1675 | 0.0505 | 0.0428 | 1.8084 |
| 2.008 | 638 | 1 | 0 | 84.4 | 0.013 | 83.1 | 85.7 | 0.1691 | 0.0627 | 0.053 | 1.8295 |
| 2.097 | 636 | 1 | 0 | 84.3 | 0.013 | 83 | 85.6 | 0.1707 | 0.121 | 0.1021 | 1.9047 |
| 2.099 | 635 | 1 | 0 | 84.2 | 0.0131 | 82.8 | 85.4 | 0.1723 | 0.788 | 0.6638 | 1.9064 |
| 2.1 | 634 | 1 | 0 | 84 | 0.0131 | 82.7 | 85.3 | 0.1738 | 1.5785 | 1.3277 | 1.9072 |
| 2.107 | 632 | 1 | 0 | 83.9 | 0.0131 | 82.6 | 85.2 | 0.1754 | 0.3959 | 0.3324 | 1.9131 |
| 2.194 | 631 | 1 | 0 | 83.8 | 0.0132 | 82.4 | 85.1 | 0.177 | 0.0182 | 0.0153 | 1.9861 |
| 2.203 | 630 | 1 | 0 | 83.6 | 0.0132 | 82.3 | 84.9 | 0.1786 | 0.1765 | 0.1478 | 1.9937 |
| 2.205 | 629 | 1 | 0 | 83.5 | 0.0133 | 82.1 | 84.8 | 0.1802 | 0.7955 | 0.6649 | 1.9953 |
| 2.221 | 628 | 1 | 0 | 83.4 | 0.0133 | 82 | 84.7 | 0.1818 | 0.0996 | 0.0831 | 2.0087 |
| 2.237 | 627 | 1 | 0 | 83.2 | 0.0134 | 81.9 | 84.5 | 0.1834 | 0.0998 | 0.0831 | 2.022 |
| 2.281 | 624 | 1 | 0 | 83.1 | 0.0134 | 81.7 | 84.4 | 0.185 | 0.2673 | 0.2223 | 2.0587 |
| 2.3 | 623 | 1 | 0 | 83 | 0.0135 | 81.6 | 84.3 | 0.1866 | 0.0845 | 0.0702 | 2.0744 |
| 2.317 | 622 | 1 | 0 | 82.8 | 0.0135 | 81.5 | 84.2 | 0.1882 | 0.0946 | 0.0785 | 2.0886 |
| 2.332 | 621 | 1 | 0 | 82.7 | 0.0136 | 81.3 | 84 | 0.1898 | 0.1074 | 0.0889 | 2.101 |
| 2.407 | 620 | 1 | 0 | 82.6 | 0.0136 | 81.2 | 83.9 | 0.1914 | 0.0215 | 0.0178 | 2.163 |
| 2.423 | 619 | 1 | 0 | 82.4 | 0.0136 | 81 | 83.8 | 0.193 | 0.1011 | 0.0834 | 2.1762 |
| 2.429 | 618 | 1 | 0 | 82.3 | 0.0137 | 80.9 | 83.6 | 0.1947 | 0.2699 | 0.2223 | 2.1812 |
| 2.484 | 617 | 1 | 0 | 82.2 | 0.0137 | 80.8 | 83.5 | 0.1963 | 0.0295 | 0.0243 | 2.2264 |
| 2.489 | 615 | 1 | 0 | 82 | 0.0138 | 80.6 | 83.4 | 0.1979 | 0.8137 | 0.6681 | 2.2306 |
| 2.503 | 614 | 1 | 0 | 81.9 | 0.0138 | 80.5 | 83.3 | 0.1995 | 0.1164 | 0.0954 | 2.242 |
| 2.565 | 611 | 1 | 0 | 81.8 | 0.0139 | 80.4 | 83.1 | 0.2012 | 0.0862 | 0.0706 | 2.2928 |
| 2.567 | 610 | 1 | 0 | 81.6 | 0.0139 | 80.2 | 83 | 0.2028 | 0.8203 | 0.6703 | 2.2945 |
| 2.571 | 609 | 2 | 0 | 81.4 | 0.014 | 79.9 | 82.7 | 0.2061 | 0.8224 | 0.6703 | 2.2977 |
| 2.58 | 607 | 1 | 0 | 81.2 | 0.014 | 79.8 | 82.6 | 0.2078 | 0.1832 | 0.149 | 2.3051 |
| 2.666 | 605 | 1 | 0 | 81.1 | 0.0141 | 79.7 | 82.5 | 0.2094 | 0.0689 | 0.056 | 2.3749 |
| 2.682 | 604 | 1 | 0 | 81 | 0.0141 | 79.5 | 82.3 | 0.2111 | 0.1036 | 0.0839 | 2.3879 |
| 2.714 | 603 | 1 | 0 | 80.8 | 0.0141 | 79.4 | 82.2 | 0.2127 | 0.0519 | 0.042 | 2.4138 |
| 2.727 | 602 | 1 | 0 | 80.7 | 0.0142 | 79.2 | 82.1 | 0.2144 | 0.1279 | 0.1033 | 2.4243 |
| 2.744 | 601 | 1 | 0 | 80.6 | 0.0142 | 79.1 | 82 | 0.2161 | 0.098 | 0.079 | 2.438 |
| 2.79 | 600 | 1 | 0 | 80.4 | 0.0143 | 79 | 81.8 | 0.2177 | 0.0363 | 0.0292 | 2.4751 |
| 2.802 | 598 | 1 | 0 | 80.3 | 0.0143 | 78.8 | 81.7 | 0.2194 | 0.2092 | 0.1681 | 2.4847 |
| 2.81 | 597 | 1 | 0 | 80.2 | 0.0143 | 78.7 | 81.6 | 0.2211 | 0.2096 | 0.1681 | 2.4912 |
| 2.852 | 595 | 1 | 0 | 80 | 0.0144 | 78.6 | 81.4 | 0.2228 | 0.0841 | 0.0674 | 2.5248 |
| 2.863 | 594 | 1 | 0 | 79.9 | 0.0144 | 78.4 | 81.3 | 0.2244 | 0.1532 | 0.1225 | 2.5336 |
| 2.889 | 592 | 1 | 0 | 79.8 | 0.0145 | 78.3 | 81.2 | 0.2261 | 0.0768 | 0.0613 | 2.5544 |
| 2.921 | 591 | 1 | 0 | 79.6 | 0.0145 | 78.1 | 81 | 0.2278 | 0.0529 | 0.0422 | 2.5799 |
| 3.103 | 585 | 1 | 0 | 79.5 | 0.0145 | 78 | 80.9 | 0.2295 | 0.059 | 0.0469 | 2.7249 |
| 3.111 | 583 | 1 | 0 | 79.4 | 0.0146 | 77.9 | 80.8 | 0.2312 | 0.2861 | 0.2272 | 2.7312 |
| 3.15 | 582 | 1 | 0 | 79.2 | 0.0146 | 77.7 | 80.6 | 0.233 | 0.0441 | 0.035 | 2.7622 |
| 3.213 | 580 | 1 | 0 | 79.1 | 0.0146 | 77.6 | 80.5 | 0.2347 | 0.0332 | 0.0263 | 2.8121 |
| 3.285 | 578 | 1 | 0 | 78.9 | 0.0147 | 77.4 | 80.4 | 0.2364 | 0.1237 | 0.0977 | 2.869 |
| 3.308 | 577 | 1 | 0 | 78.8 | 0.0147 | 77.3 | 80.2 | 0.2382 | 0.0754 | 0.0595 | 2.8872 |
| 3.316 | 576 | 1 | 0 | 78.7 | 0.0148 | 77.2 | 80.1 | 0.2399 | 0.2172 | 0.171 | 2.8935 |
| 3.318 | 575 | 1 | 0 | 78.5 | 0.0148 | 77 | 80 | 0.2416 | 0.8703 | 0.6841 | 2.8951 |
| 3.351 | 573 | 1 | 0 | 78.4 | 0.0148 | 76.9 | 79.8 | 0.2434 | 0.5822 | 0.4569 | 2.921 |
| 3.356 | 572 | 1 | 1 | 78.3 | 0.0149 | 76.7 | 79.7 | 0.2451 | 0.35 | 0.2741 | 2.9249 |
| 3.359 | 570 | 1 | 0 | 78.1 | 0.0149 | 76.6 | 79.6 | 0.2469 | 0.5853 | 0.4577 | 2.9272 |
| 3.373 | 569 | 1 | 0 | 78 | 0.015 | 76.5 | 79.4 | 0.2487 | 0.1256 | 0.0981 | 2.9382 |
| 3.402 | 568 | 1 | 0 | 77.8 | 0.015 | 76.3 | 79.3 | 0.2504 | 0.0608 | 0.0473 | 2.9608 |
| 3.415 | 567 | 1 | 0 | 77.7 | 0.015 | 76.2 | 79.2 | 0.2522 | 0.1358 | 0.1056 | 2.9709 |
| 3.422 | 566 | 1 | 0 | 77.6 | 0.0151 | 76 | 79 | 0.2539 | 0.2526 | 0.1961 | 2.9763 |
| 3.426 | 565 | 1 | 0 | 77.4 | 0.0151 | 75.9 | 78.9 | 0.2557 | 0.4429 | 0.3432 | 2.9794 |
| 3.478 | 564 | 1 | 0 | 77.3 | 0.0151 | 75.8 | 78.8 | 0.2575 | 0.0341 | 0.0264 | 3.0197 |
| 3.522 | 563 | 1 | 0 | 77.2 | 0.0152 | 75.6 | 78.6 | 0.2593 | 0.0404 | 0.0312 | 3.0537 |
| 3.575 | 560 | 1 | 0 | 77 | 0.0152 | 75.5 | 78.5 | 0.2611 | 0.1489 | 0.1148 | 3.0946 |
| 3.587 | 559 | 1 | 0 | 76.9 | 0.0152 | 75.3 | 78.4 | 0.2628 | 0.1492 | 0.1148 | 3.1039 |
| 3.623 | 558 | 1 | 0 | 76.7 | 0.0153 | 75.2 | 78.2 | 0.2646 | 0.0498 | 0.0383 | 3.1315 |
| 3.645 | 556 | 1 | 0 | 76.6 | 0.0153 | 75 | 78.1 | 0.2664 | 0.0947 | 0.0727 | 3.1484 |
| 3.706 | 554 | 1 | 0 | 76.5 | 0.0153 | 74.9 | 78 | 0.2682 | 0.042 | 0.0322 | 3.1952 |
| 3.709 | 553 | 1 | 0 | 76.3 | 0.0154 | 74.8 | 77.8 | 0.2701 | 0.6033 | 0.461 | 3.1975 |
| 3.725 | 552 | 1 | 0 | 76.2 | 0.0154 | 74.6 | 77.7 | 0.2719 | 0.1133 | 0.0864 | 3.2097 |
| 3.728 | 551 | 1 | 0 | 76.1 | 0.0154 | 74.5 | 77.6 | 0.2737 | 0.6055 | 0.461 | 3.212 |
| 3.755 | 550 | 1 | 0 | 75.9 | 0.0155 | 74.3 | 77.4 | 0.2755 | 0.0674 | 0.0512 | 3.2325 |
| 3.785 | 549 | 1 | 0 | 75.8 | 0.0155 | 74.2 | 77.3 | 0.2773 | 0.0608 | 0.0461 | 3.2553 |
| 3.803 | 548 | 1 | 0 | 75.6 | 0.0155 | 74.1 | 77.2 | 0.2792 | 0.1015 | 0.0768 | 3.2689 |
| 3.844 | 547 | 1 | 0 | 75.5 | 0.0156 | 73.9 | 77 | 0.281 | 0.0446 | 0.0337 | 3.2999 |
| 3.915 | 544 | 1 | 0 | 75.4 | 0.0156 | 73.8 | 76.9 | 0.2828 | 0.0383 | 0.0289 | 3.3535 |
| 3.974 | 543 | 1 | 0 | 75.2 | 0.0156 | 73.6 | 76.8 | 0.2847 | 0.0312 | 0.0235 | 3.398 |
| 3.997 | 542 | 1 | 0 | 75.1 | 0.0157 | 73.5 | 76.6 | 0.2865 | 0.0803 | 0.0603 | 3.4153 |
| 4.027 | 541 | 1 | 0 | 74.9 | 0.0157 | 73.3 | 76.5 | 0.2884 | 0.0617 | 0.0463 | 3.4378 |
| 4.082 | 540 | 1 | 0 | 74.8 | 0.0157 | 73.2 | 76.4 | 0.2902 | 0.0337 | 0.0252 | 3.479 |
| 4.096 | 539 | 1 | 0 | 74.7 | 0.0158 | 73.1 | 76.2 | 0.2921 | 0.1326 | 0.0991 | 3.4895 |
| 4.114 | 537 | 1 | 0 | 74.5 | 0.0158 | 72.9 | 76.1 | 0.2939 | 0.3728 | 0.2781 | 3.503 |
| 4.116 | 536 | 1 | 0 | 74.4 | 0.0158 | 72.8 | 75.9 | 0.2958 | 0.9337 | 0.6953 | 3.5044 |
| 4.138 | 534 | 1 | 0 | 74.3 | 0.0159 | 72.6 | 75.8 | 0.2977 | 0.1704 | 0.1266 | 3.5208 |
| 4.163 | 533 | 1 | 0 | 74.1 | 0.0159 | 72.5 | 75.7 | 0.2996 | 0.0751 | 0.0557 | 3.5394 |
| 4.189 | 532 | 1 | 0 | 74 | 0.0159 | 72.4 | 75.5 | 0.3014 | 0.0724 | 0.0536 | 3.5586 |
| 4.265 | 530 | 1 | 0 | 73.8 | 0.016 | 72.2 | 75.4 | 0.3033 | 0.0899 | 0.0665 | 3.6149 |
| 4.403 | 525 | 1 | 0 | 73.7 | 0.016 | 72.1 | 75.3 | 0.3052 | 0.1733 | 0.1279 | 3.7168 |
| 4.411 | 523 | 1 | 0 | 73.6 | 0.016 | 71.9 | 75.1 | 0.3072 | 0.2734 | 0.2013 | 3.7227 |
| 4.413 | 522 | 1 | 0 | 73.4 | 0.0161 | 71.8 | 75 | 0.3091 | 0.9588 | 0.7045 | 3.7241 |
| 4.424 | 521 | 1 | 0 | 73.3 | 0.0161 | 71.6 | 74.8 | 0.311 | 0.1747 | 0.1281 | 3.7322 |
| 4.444 | 519 | 1 | 0 | 73.1 | 0.0161 | 71.5 | 74.7 | 0.3129 | 0.1753 | 0.1283 | 3.7469 |
| 4.473 | 518 | 1 | 0 | 73 | 0.0161 | 71.3 | 74.6 | 0.3149 | 0.0666 | 0.0487 | 3.7681 |
| 4.481 | 517 | 1 | 0 | 72.8 | 0.0162 | 71.2 | 74.4 | 0.3168 | 0.242 | 0.1765 | 3.7739 |
| 4.515 | 516 | 1 | 0 | 72.7 | 0.0162 | 71.1 | 74.3 | 0.3187 | 0.0571 | 0.0415 | 3.7987 |
| 4.532 | 515 | 1 | 0 | 72.6 | 0.0162 | 70.9 | 74.2 | 0.3207 | 0.1143 | 0.083 | 3.811 |
| 4.546 | 514 | 1 | 0 | 72.4 | 0.0163 | 70.8 | 74 | 0.3226 | 0.1391 | 0.1008 | 3.8212 |
| 4.601 | 512 | 1 | 0 | 72.3 | 0.0163 | 70.6 | 73.9 | 0.3246 | 0.1504 | 0.1088 | 3.861 |
| 4.622 | 511 | 1 | 0 | 72.1 | 0.0163 | 70.5 | 73.7 | 0.3265 | 0.0933 | 0.0674 | 3.8762 |
| 4.624 | 510 | 1 | 0 | 72 | 0.0164 | 70.3 | 73.6 | 0.3285 | 0.9814 | 0.7073 | 3.8776 |
| 4.647 | 508 | 1 | 0 | 71.9 | 0.0164 | 70.2 | 73.5 | 0.3305 | 0.1516 | 0.109 | 3.8942 |
| 4.711 | 505 | 1 | 0 | 71.7 | 0.0164 | 70 | 73.3 | 0.3324 | 0.0862 | 0.0619 | 3.9402 |
| 4.768 | 504 | 1 | 0 | 71.6 | 0.0164 | 69.9 | 73.2 | 0.3344 | 0.0348 | 0.025 | 3.9811 |
| 4.808 | 503 | 1 | 0 | 71.4 | 0.0165 | 69.8 | 73.1 | 0.3364 | 0.0498 | 0.0356 | 4.0097 |
| 4.833 | 501 | 1 | 0 | 71.3 | 0.0165 | 69.6 | 72.9 | 0.3384 | 0.222 | 0.1584 | 4.0276 |
| 4.863 | 500 | 1 | 0 | 71.1 | 0.0165 | 69.5 | 72.8 | 0.3404 | 0.0667 | 0.0475 | 4.049 |
| 4.92 | 498 | 1 | 0 | 71 | 0.0166 | 69.3 | 72.6 | 0.3424 | 0.0503 | 0.0357 | 4.0895 |
| 4.949 | 497 | 1 | 1 | 70.9 | 0.0166 | 69.2 | 72.5 | 0.3444 | 0.0695 | 0.0493 | 4.1101 |
| 5.012 | 495 | 1 | 0 | 70.7 | 0.0166 | 69 | 72.4 | 0.3465 | 0.0321 | 0.0227 | 4.1547 |
| 5.022 | 494 | 1 | 0 | 70.6 | 0.0166 | 68.9 | 72.2 | 0.3485 | 0.2026 | 0.1432 | 4.1618 |
| 5.025 | 493 | 1 | 0 | 70.4 | 0.0167 | 68.7 | 72.1 | 0.3505 | 0.6768 | 0.4772 | 4.1639 |
| 5.032 | 492 | 1 | 0 | 70.3 | 0.0167 | 68.6 | 71.9 | 0.3526 | 0.2907 | 0.2045 | 4.1689 |
| 5.057 | 491 | 1 | 0 | 70.1 | 0.0167 | 68.4 | 71.8 | 0.3546 | 0.0815 | 0.0573 | 4.1864 |
| 5.089 | 488 | 1 | 0 | 70 | 0.0168 | 68.3 | 71.6 | 0.3567 | 0.2564 | 0.1797 | 4.2089 |
| 5.093 | 487 | 1 | 0 | 69.9 | 0.0168 | 68.2 | 71.5 | 0.3587 | 0.5139 | 0.3594 | 4.2117 |
| 5.125 | 486 | 1 | 0 | 69.7 | 0.0168 | 68 | 71.4 | 0.3608 | 0.0644 | 0.0449 | 4.234 |
| 5.153 | 485 | 1 | 0 | 69.6 | 0.0168 | 67.9 | 71.2 | 0.3628 | 0.0737 | 0.0513 | 4.2536 |
| 5.161 | 484 | 1 | 0 | 69.4 | 0.0169 | 67.7 | 71.1 | 0.3649 | 0.2585 | 0.1797 | 4.2591 |
| 5.178 | 483 | 1 | 0 | 69.3 | 0.0169 | 67.6 | 70.9 | 0.367 | 0.1219 | 0.0846 | 4.2709 |
| 5.245 | 481 | 1 | 0 | 69.1 | 0.0169 | 67.4 | 70.8 | 0.3691 | 0.0578 | 0.04 | 4.3173 |
| 5.285 | 479 | 1 | 0 | 69 | 0.0169 | 67.3 | 70.7 | 0.3711 | 0.1742 | 0.1203 | 4.345 |
| 5.402 | 472 | 1 | 0 | 68.8 | 0.017 | 67.1 | 70.5 | 0.3733 | 1.0604 | 0.7309 | 4.4257 |
| 5.427 | 470 | 1 | 0 | 68.7 | 0.017 | 67 | 70.4 | 0.3754 | 0.5325 | 0.3662 | 4.4429 |
| 5.586 | 466 | 1 | 0 | 68.6 | 0.017 | 66.8 | 70.2 | 0.3775 | 0.2148 | 0.1474 | 4.5522 |
| 5.655 | 463 | 1 | 0 | 68.4 | 0.017 | 66.7 | 70.1 | 0.3797 | 0.5405 | 0.3702 | 4.5995 |
| 5.728 | 462 | 1 | 0 | 68.3 | 0.0171 | 66.5 | 69.9 | 0.3819 | 0.0297 | 0.0203 | 4.6494 |
| 5.853 | 459 | 1 | 0 | 68.1 | 0.0171 | 66.4 | 69.8 | 0.3841 | 0.0704 | 0.048 | 4.7347 |
| 5.945 | 455 | 1 | 0 | 68 | 0.0171 | 66.2 | 69.6 | 0.3863 | 0.44 | 0.2994 | 4.7974 |
| 5.947 | 454 | 1 | 0 | 67.8 | 0.0172 | 66.1 | 69.5 | 0.3885 | 1.1025 | 0.7485 | 4.7987 |
| 5.974 | 452 | 1 | 0 | 67.7 | 0.0172 | 65.9 | 69.4 | 0.3907 | 0.2215 | 0.15 | 4.8171 |
| 6.007 | 449 | 1 | 0 | 67.5 | 0.0172 | 65.8 | 69.2 | 0.3929 | 1.1148 | 0.7535 | 4.8394 |
| 6.016 | 448 | 1 | 0 | 67.4 | 0.0172 | 65.6 | 69.1 | 0.3951 | 0.2483 | 0.1674 | 4.8455 |
| 6.071 | 447 | 1 | 0 | 67.2 | 0.0173 | 65.5 | 68.9 | 0.3974 | 0.0407 | 0.0274 | 4.8825 |
| 6.095 | 445 | 1 | 0 | 67.1 | 0.0173 | 65.3 | 68.8 | 0.3996 | 2.2497 | 1.5103 | 4.8986 |
| 6.099 | 444 | 1 | 0 | 66.9 | 0.0173 | 65.2 | 68.6 | 0.4019 | 0.5637 | 0.3776 | 4.9013 |
| 6.114 | 442 | 1 | 0 | 66.8 | 0.0173 | 65 | 68.5 | 0.4041 | 0.5663 | 0.3784 | 4.9114 |
| 6.166 | 440 | 1 | 0 | 66.6 | 0.0174 | 64.8 | 68.3 | 0.4064 | 0.0948 | 0.0632 | 4.9461 |
| 6.3 | 437 | 1 | 0 | 66.5 | 0.0174 | 64.7 | 68.2 | 0.4087 | 0.5727 | 0.381 | 5.0353 |
| 6.333 | 435 | 1 | 0 | 66.3 | 0.0174 | 64.5 | 68 | 0.411 | 0.0719 | 0.0477 | 5.0572 |
| 6.336 | 434 | 1 | 0 | 66.1 | 0.0175 | 64.4 | 67.9 | 0.4133 | 0.7689 | 0.5092 | 5.0592 |
| 6.344 | 433 | 1 | 0 | 66 | 0.0175 | 64.2 | 67.7 | 0.4156 | 0.289 | 0.1909 | 5.0645 |
| 6.362 | 432 | 1 | 0 | 65.8 | 0.0175 | 64.1 | 67.6 | 0.418 | 0.1287 | 0.0849 | 5.0764 |
| 6.393 | 429 | 1 | 0 | 65.7 | 0.0175 | 63.9 | 67.4 | 0.4203 | 2.3337 | 1.5347 | 5.0968 |
| 6.4 | 428 | 1 | 0 | 65.5 | 0.0176 | 63.8 | 67.3 | 0.4226 | 0.3342 | 0.2192 | 5.1014 |
| 6.496 | 426 | 1 | 0 | 65.4 | 0.0176 | 63.6 | 67.1 | 0.425 | 0.025 | 0.0164 | 5.1643 |
| 6.574 | 424 | 1 | 0 | 65.2 | 0.0176 | 63.4 | 67 | 0.4273 | 0.1312 | 0.0857 | 5.2153 |
| 6.575 | 423 | 1 | 0 | 65.1 | 0.0176 | 63.3 | 66.8 | 0.4297 | 2.3669 | 1.542 | 5.216 |
| 6.594 | 422 | 1 | 0 | 64.9 | 0.0177 | 63.1 | 66.7 | 0.4321 | 0.1249 | 0.0812 | 5.2283 |
| 6.66 | 421 | 1 | 0 | 64.8 | 0.0177 | 63 | 66.5 | 0.4345 | 0.036 | 0.0234 | 5.2712 |
| 6.684 | 418 | 1 | 0 | 64.6 | 0.0177 | 62.8 | 66.4 | 0.4368 | 0.3992 | 0.2582 | 5.2867 |
| 6.695 | 417 | 1 | 0 | 64.5 | 0.0177 | 62.7 | 66.2 | 0.4392 | 0.2183 | 0.1408 | 5.2938 |
| 6.742 | 415 | 1 | 0 | 64.3 | 0.0178 | 62.5 | 66.1 | 0.4417 | 0.0754 | 0.0485 | 5.3241 |
| 6.772 | 414 | 1 | 0 | 64.1 | 0.0178 | 62.3 | 65.9 | 0.4441 | 0.0806 | 0.0518 | 5.3434 |
| 6.881 | 412 | 1 | 0 | 64 | 0.0178 | 62.2 | 65.7 | 0.4465 | 0.0565 | 0.0362 | 5.4133 |
| 6.903 | 411 | 1 | 0 | 63.8 | 0.0178 | 62 | 65.6 | 0.4489 | 0.1107 | 0.0708 | 5.4274 |
| 6.921 | 409 | 1 | 0 | 63.7 | 0.0179 | 61.9 | 65.4 | 0.4514 | 0.1632 | 0.104 | 5.4389 |
| 6.97 | 408 | 1 | 0 | 63.5 | 0.0179 | 61.7 | 65.3 | 0.4538 | 0.0501 | 0.0318 | 5.4701 |
| 7.061 | 404 | 1 | 0 | 63.4 | 0.0179 | 61.6 | 65.1 | 0.4563 | 0.0855 | 0.0542 | 5.5279 |
| 7.124 | 403 | 1 | 0 | 63.2 | 0.0179 | 61.4 | 65 | 0.4588 | 0.0394 | 0.025 | 5.5678 |
| 7.132 | 402 | 1 | 1 | 63 | 0.018 | 61.2 | 64.8 | 0.4613 | 0.3113 | 0.1965 | 5.5729 |
| 7.175 | 399 | 1 | 0 | 62.9 | 0.018 | 61.1 | 64.7 | 0.4638 | 0.076 | 0.0479 | 5.6 |
| 7.252 | 398 | 1 | 0 | 62.7 | 0.018 | 60.9 | 64.5 | 0.4663 | 0.0327 | 0.0205 | 5.6484 |
| 7.419 | 394 | 1 | 0 | 62.6 | 0.018 | 60.8 | 64.4 | 0.4689 | 0.1017 | 0.0637 | 5.7532 |
| 7.51 | 392 | 1 | 0 | 62.4 | 0.0181 | 60.6 | 64.2 | 0.4714 | 0.0301 | 0.0188 | 5.8101 |
| 7.524 | 391 | 1 | 0 | 62.3 | 0.0181 | 60.4 | 64 | 0.474 | 0.1829 | 0.114 | 5.8188 |
| 7.553 | 390 | 1 | 0 | 62.1 | 0.0181 | 60.3 | 63.9 | 0.4766 | 0.0885 | 0.055 | 5.8369 |
| 7.635 | 389 | 1 | 0 | 61.9 | 0.0181 | 60.1 | 63.7 | 0.4791 | 0.0314 | 0.0195 | 5.8878 |
| 7.671 | 387 | 1 | 1 | 61.8 | 0.0182 | 59.9 | 63.6 | 0.4817 | 0.0924 | 0.0572 | 5.9101 |
| 7.814 | 382 | 1 | 0 | 61.6 | 0.0182 | 59.8 | 63.4 | 0.4843 | 0.0282 | 0.0174 | 5.9984 |
| 7.815 | 381 | 1 | 0 | 61.4 | 0.0182 | 59.6 | 63.3 | 0.487 | 2.6281 | 1.6171 | 5.9991 |
| 7.839 | 380 | 1 | 0 | 61.3 | 0.0182 | 59.4 | 63.1 | 0.4896 | 0.1098 | 0.0674 | 6.0138 |
| 7.878 | 379 | 1 | 0 | 61.1 | 0.0183 | 59.3 | 62.9 | 0.4922 | 0.0677 | 0.0415 | 6.0377 |
| 7.906 | 378 | 1 | 0 | 61 | 0.0183 | 59.1 | 62.8 | 0.4949 | 0.0946 | 0.0578 | 6.0548 |
| 7.965 | 376 | 1 | 0 | 60.8 | 0.0183 | 59 | 62.6 | 0.4976 | 0.1775 | 0.1081 | 6.0908 |
| 8.139 | 368 | 1 | 0 | 60.6 | 0.0183 | 58.8 | 62.5 | 0.5003 | 0.5442 | 0.3304 | 6.1966 |
| 8.216 | 366 | 1 | 0 | 60.5 | 0.0183 | 58.6 | 62.3 | 0.503 | 0.5472 | 0.3313 | 6.2433 |
| 8.223 | 365 | 1 | 1 | 60.3 | 0.0184 | 58.5 | 62.1 | 0.5058 | 0.3919 | 0.2367 | 6.2475 |
| 8.328 | 362 | 1 | 0 | 60.1 | 0.0184 | 58.3 | 62 | 0.5085 | 0.0419 | 0.0252 | 6.3108 |
| 8.358 | 361 | 1 | 0 | 60 | 0.0184 | 58.1 | 61.8 | 0.5113 | 0.0925 | 0.0555 | 6.3289 |
| 8.412 | 360 | 1 | 0 | 59.8 | 0.0184 | 57.9 | 61.6 | 0.5141 | 0.0515 | 0.0308 | 6.3613 |
| 8.457 | 358 | 1 | 0 | 59.6 | 0.0185 | 57.8 | 61.5 | 0.5169 | 0.0823 | 0.0491 | 6.3882 |
| 8.486 | 357 | 1 | 0 | 59.5 | 0.0185 | 57.6 | 61.3 | 0.5197 | 0.0967 | 0.0576 | 6.4055 |
| 8.487 | 356 | 1 | 0 | 59.3 | 0.0185 | 57.4 | 61.1 | 0.5225 | 2.8129 | 1.6705 | 6.4061 |
| 8.507 | 355 | 1 | 0 | 59.1 | 0.0185 | 57.3 | 61 | 0.5253 | 0.141 | 0.0835 | 6.4179 |
| 8.527 | 354 | 1 | 0 | 59 | 0.0186 | 57.1 | 60.8 | 0.5281 | 0.1414 | 0.0835 | 6.4297 |
| 8.532 | 353 | 1 | 0 | 58.8 | 0.0186 | 56.9 | 60.6 | 0.531 | 0.5674 | 0.3341 | 6.4327 |
| 8.545 | 351 | 1 | 0 | 58.6 | 0.0186 | 56.8 | 60.5 | 0.5338 | 0.2378 | 0.1396 | 6.4403 |
| 8.639 | 348 | 1 | 0 | 58.5 | 0.0186 | 56.6 | 60.3 | 0.5367 | 0.0405 | 0.0237 | 6.4955 |
| 8.767 | 344 | 1 | 0 | 58.3 | 0.0187 | 56.4 | 60.1 | 0.5396 | 0.4159 | 0.2428 | 6.5703 |
| 8.779 | 343 | 1 | 0 | 58.1 | 0.0187 | 56.2 | 60 | 0.5425 | 0.2433 | 0.1416 | 6.5773 |
| 9.153 | 336 | 1 | 0 | 58 | 0.0187 | 56.1 | 59.8 | 0.5455 | 0.0764 | 0.0444 | 6.7947 |
| 9.289 | 334 | 1 | 0 | 57.8 | 0.0187 | 55.9 | 59.6 | 0.5485 | 0.0244 | 0.0141 | 6.8735 |
| 9.291 | 333 | 1 | 0 | 57.6 | 0.0187 | 55.7 | 59.5 | 0.5515 | 1.5038 | 0.8676 | 6.8747 |
| 9.342 | 330 | 1 | 0 | 57.4 | 0.0188 | 55.5 | 59.3 | 0.5546 | 0.1686 | 0.097 | 6.904 |
| 9.344 | 329 | 1 | 0 | 57.3 | 0.0188 | 55.4 | 59.1 | 0.5576 | 1.5221 | 0.8728 | 6.9052 |
| 9.489 | 326 | 1 | 0 | 57.1 | 0.0188 | 55.2 | 59 | 0.5607 | 0.2048 | 0.1171 | 6.9882 |
| 9.496 | 325 | 1 | 0 | 56.9 | 0.0188 | 55 | 58.8 | 0.5638 | 0.4402 | 0.2509 | 6.9922 |
| 9.51 | 324 | 1 | 0 | 56.7 | 0.0189 | 54.8 | 58.6 | 0.5668 | 0.2208 | 0.1255 | 7.0002 |
| 9.544 | 323 | 1 | 0 | 56.6 | 0.0189 | 54.7 | 58.4 | 0.5699 | 0.0912 | 0.0517 | 7.0195 |
| 9.547 | 322 | 1 | 0 | 56.4 | 0.0189 | 54.5 | 58.3 | 0.5731 | 1.0368 | 0.5855 | 7.0212 |
| 9.588 | 321 | 1 | 0 | 56.2 | 0.0189 | 54.3 | 58.1 | 0.5762 | 0.0761 | 0.0428 | 7.0443 |
| 9.669 | 318 | 1 | 0 | 56 | 0.019 | 54.1 | 57.9 | 0.5793 | 0.4499 | 0.2525 | 7.0898 |
| 9.756 | 315 | 1 | 0 | 55.8 | 0.019 | 53.9 | 57.7 | 0.5825 | 0.1272 | 0.0711 | 7.1385 |
| 9.881 | 313 | 1 | 0 | 55.7 | 0.019 | 53.8 | 57.6 | 0.5857 | 0.0296 | 0.0165 | 7.2084 |
| 9.941 | 310 | 1 | 0 | 55.5 | 0.019 | 53.6 | 57.4 | 0.5889 | 0.5385 | 0.2993 | 7.2418 |
| 9.946 | 309 | 1 | 0 | 55.3 | 0.0191 | 53.4 | 57.2 | 0.5922 | 0.6483 | 0.3592 | 7.2445 |
| 10.101 | 304 | 1 | 0 | 55.1 | 0.0191 | 53.2 | 57 | 0.5955 | 0.0998 | 0.0551 | 7.3303 |
| 10.157 | 303 | 1 | 0 | 54.9 | 0.0191 | 53 | 56.9 | 0.5988 | 0.059 | 0.0325 | 7.3611 |
| 10.261 | 301 | 1 | 0 | 54.8 | 0.0191 | 52.8 | 56.7 | 0.6021 | 0.0832 | 0.0456 | 7.4183 |
| 10.295 | 300 | 1 | 0 | 54.6 | 0.0191 | 52.7 | 56.5 | 0.6054 | 0.0982 | 0.0537 | 7.4369 |
| 10.306 | 299 | 1 | 0 | 54.4 | 0.0192 | 52.5 | 56.3 | 0.6088 | 0.3046 | 0.166 | 7.4429 |
| 10.366 | 298 | 1 | 0 | 54.2 | 0.0192 | 52.3 | 56.1 | 0.6122 | 0.056 | 0.0304 | 7.4755 |
| 10.556 | 293 | 1 | 0 | 54 | 0.0192 | 52.1 | 55.9 | 0.6156 | 0.0543 | 0.0294 | 7.5786 |
| 10.572 | 292 | 1 | 0 | 53.8 | 0.0192 | 51.9 | 55.8 | 0.619 | 0.2144 | 0.1157 | 7.5872 |
| 10.596 | 290 | 1 | 0 | 53.7 | 0.0193 | 51.7 | 55.6 | 0.6225 | 0.3454 | 0.1857 | 7.6001 |
| 10.626 | 289 | 1 | 0 | 53.5 | 0.0193 | 51.5 | 55.4 | 0.6259 | 0.1155 | 0.0619 | 7.6162 |
| 10.677 | 288 | 1 | 0 | 53.3 | 0.0193 | 51.4 | 55.2 | 0.6294 | 0.0682 | 0.0364 | 7.6435 |
| 10.755 | 287 | 1 | 0 | 53.1 | 0.0193 | 51.2 | 55 | 0.6329 | 0.0447 | 0.0238 | 7.6851 |
| 10.992 | 284 | 1 | 0 | 52.9 | 0.0194 | 51 | 54.8 | 0.6364 | 0.147 | 0.0779 | 7.8109 |
| 11.06 | 283 | 1 | 0 | 52.7 | 0.0194 | 50.8 | 54.7 | 0.64 | 0.0521 | 0.0275 | 7.8469 |
| 11.12 | 281 | 2 | 0 | 52.4 | 0.0194 | 50.4 | 54.3 | 0.6471 | 0.1253 | 0.0658 | 7.8785 |
| 11.217 | 279 | 1 | 0 | 52.2 | 0.0194 | 50.2 | 54.1 | 0.6507 | 0.037 | 0.0193 | 7.9293 |
| 11.231 | 278 | 1 | 0 | 52 | 0.0195 | 50 | 53.9 | 0.6543 | 0.2574 | 0.134 | 7.9366 |
| 11.329 | 276 | 1 | 0 | 51.8 | 0.0195 | 49.8 | 53.7 | 0.6579 | 0.0931 | 0.0483 | 7.9876 |
| 11.331 | 275 | 1 | 0 | 51.6 | 0.0195 | 49.7 | 53.6 | 0.6616 | 1.8215 | 0.9417 | 7.9886 |
| 11.351 | 274 | 1 | 0 | 51.4 | 0.0195 | 49.5 | 53.4 | 0.6652 | 0.1828 | 0.0942 | 7.9989 |
| 11.425 | 272 | 1 | 0 | 51.2 | 0.0195 | 49.3 | 53.2 | 0.6689 | 0.1315 | 0.0675 | 8.037 |
| 11.523 | 269 | 1 | 0 | 51 | 0.0196 | 49.1 | 53 | 0.6726 | 0.196 | 0.1002 | 8.0872 |
| 11.551 | 268 | 1 | 0 | 50.8 | 0.0196 | 48.9 | 52.8 | 0.6764 | 0.1335 | 0.068 | 8.1015 |
| 11.756 | 265 | 1 | 0 | 50.7 | 0.0196 | 48.7 | 52.6 | 0.6802 | 0.0255 | 0.013 | 8.2057 |
| 11.856 | 264 | 1 | 0 | 50.5 | 0.0196 | 48.5 | 52.4 | 0.684 | 0.038 | 0.0192 | 8.2564 |
| 12.174 | 260 | 1 | 0 | 50.3 | 0.0196 | 48.3 | 52.2 | 0.6878 | 1.9268 | 0.9704 | 8.4168 |
| 12.189 | 259 | 1 | 0 | 50.1 | 0.0197 | 48.1 | 52 | 0.6917 | 0.2579 | 0.1294 | 8.4244 |
| 12.204 | 258 | 1 | 0 | 49.9 | 0.0197 | 47.9 | 51.8 | 0.6956 | 0.2589 | 0.1294 | 8.4319 |
| 12.212 | 257 | 1 | 0 | 49.7 | 0.0197 | 47.7 | 51.7 | 0.6995 | 0.4873 | 0.2426 | 8.4359 |
| 12.232 | 256 | 1 | 0 | 49.5 | 0.0197 | 47.5 | 51.5 | 0.7034 | 0.1957 | 0.097 | 8.4458 |
| 12.378 | 251 | 1 | 0 | 49.3 | 0.0197 | 47.3 | 51.3 | 0.7074 | 0.499 | 0.2465 | 8.5181 |
| 12.434 | 248 | 1 | 0 | 49.1 | 0.0198 | 47.1 | 51.1 | 0.7114 | 0.1757 | 0.0864 | 8.5457 |
| 12.559 | 247 | 1 | 0 | 48.9 | 0.0198 | 46.9 | 50.9 | 0.7155 | 0.0325 | 0.0159 | 8.607 |
| 12.608 | 243 | 1 | 0 | 48.7 | 0.0198 | 46.7 | 50.7 | 0.7196 | 0.1586 | 0.0774 | 8.631 |
| 12.722 | 242 | 1 | 0 | 48.5 | 0.0198 | 46.5 | 50.5 | 0.7237 | 0.0363 | 0.0177 | 8.6865 |
| 12.747 | 240 | 1 | 0 | 48.3 | 0.0198 | 46.3 | 50.3 | 0.7279 | 0.5219 | 0.2526 | 8.6986 |
| 12.891 | 237 | 1 | 0 | 48.1 | 0.0199 | 46.1 | 50.1 | 0.7321 | 0.4228 | 0.2038 | 8.7682 |
| 12.933 | 235 | 1 | 1 | 47.9 | 0.0199 | 45.9 | 49.9 | 0.7364 | 0.2508 | 0.1204 | 8.7884 |
| 12.977 | 233 | 1 | 0 | 47.7 | 0.0199 | 45.7 | 49.7 | 0.7407 | 0.0978 | 0.0467 | 8.8094 |
| 13.028 | 232 | 1 | 0 | 47.5 | 0.0199 | 45.5 | 49.5 | 0.745 | 0.0847 | 0.0403 | 8.8338 |
| 13.083 | 230 | 1 | 0 | 47.3 | 0.0199 | 45.3 | 49.3 | 0.7494 | 0.3961 | 0.1876 | 8.8599 |
| 13.146 | 228 | 1 | 0 | 47.1 | 0.02 | 45.1 | 49.1 | 0.7538 | 0.0879 | 0.0415 | 8.8896 |
| 13.29 | 226 | 1 | 0 | 46.9 | 0.02 | 44.9 | 48.9 | 0.7582 | 1.4782 | 0.6941 | 8.9574 |
| 13.432 | 225 | 1 | 0 | 46.6 | 0.02 | 44.6 | 48.6 | 0.7627 | 0.0314 | 0.0147 | 9.0239 |
| 13.453 | 224 | 1 | 0 | 46.4 | 0.02 | 44.4 | 48.4 | 0.7671 | 0.2131 | 0.0992 | 9.0337 |
| 13.53 | 221 | 1 | 0 | 46.2 | 0.02 | 44.2 | 48.2 | 0.7717 | 1.5117 | 0.7004 | 9.0695 |
| 13.545 | 220 | 1 | 0 | 46 | 0.0201 | 44 | 48 | 0.7762 | 0.3037 | 0.1401 | 9.0764 |
| 13.566 | 219 | 1 | 0 | 45.8 | 0.0201 | 43.8 | 47.8 | 0.7808 | 0.2179 | 0.1001 | 9.0861 |
| 13.644 | 218 | 1 | 0 | 45.6 | 0.0201 | 43.6 | 47.6 | 0.7854 | 0.0589 | 0.0269 | 9.1218 |
| 13.665 | 217 | 1 | 0 | 45.4 | 0.0201 | 43.4 | 47.4 | 0.79 | 0.2199 | 0.1001 | 9.1314 |
| 13.668 | 216 | 1 | 0 | 45.2 | 0.0201 | 43.2 | 47.2 | 0.7947 | 1.5468 | 0.7004 | 9.1328 |
| 13.72 | 214 | 1 | 0 | 45 | 0.0201 | 43 | 47 | 0.7993 | 0.2036 | 0.0918 | 9.1562 |
| 13.729 | 213 | 1 | 0 | 44.8 | 0.0202 | 42.7 | 46.8 | 0.804 | 0.5229 | 0.2345 | 9.1603 |
| 13.752 | 211 | 1 | 0 | 44.5 | 0.0202 | 42.5 | 46.6 | 0.8088 | 0.3654 | 0.1631 | 9.1706 |
| 13.837 | 208 | 1 | 0 | 44.3 | 0.0202 | 42.3 | 46.4 | 0.8136 | 0.1175 | 0.0522 | 9.2084 |
| 13.852 | 207 | 1 | 0 | 44.1 | 0.0202 | 42.1 | 46.1 | 0.8185 | 0.3228 | 0.1428 | 9.2151 |
| 14.062 | 206 | 1 | 0 | 43.9 | 0.0202 | 41.9 | 45.9 | 0.8233 | 0.0232 | 0.0102 | 9.3077 |
| 14.079 | 205 | 1 | 0 | 43.7 | 0.0202 | 41.7 | 45.7 | 0.8282 | 0.2876 | 0.126 | 9.3152 |
| 14.135 | 203 | 1 | 0 | 43.5 | 0.0203 | 41.5 | 45.5 | 0.8332 | 0.2147 | 0.0936 | 9.3396 |
| 14.214 | 202 | 1 | 0 | 43.3 | 0.0203 | 41.2 | 45.3 | 0.8381 | 0.0628 | 0.0272 | 9.374 |
| 14.278 | 201 | 1 | 0 | 43 | 0.0203 | 41 | 45.1 | 0.8431 | 0.0779 | 0.0336 | 9.4017 |
| 14.294 | 200 | 1 | 0 | 42.8 | 0.0203 | 40.8 | 44.9 | 0.8481 | 0.3133 | 0.1345 | 9.4086 |
| 14.353 | 198 | 1 | 0 | 42.6 | 0.0203 | 40.6 | 44.6 | 0.8532 | 0.1489 | 0.0636 | 9.4338 |
| 14.531 | 195 | 1 | 0 | 42.4 | 0.0203 | 40.4 | 44.4 | 0.8583 | 0.0803 | 0.0341 | 9.5097 |
| 14.78 | 192 | 1 | 0 | 42.2 | 0.0203 | 40.1 | 44.2 | 0.8635 | 0.0856 | 0.0362 | 9.6152 |
| 14.863 | 191 | 1 | 0 | 41.9 | 0.0203 | 39.9 | 44 | 0.8688 | 0.0632 | 0.0266 | 9.6502 |
| 15.255 | 190 | 1 | 0 | 41.7 | 0.0204 | 39.7 | 43.8 | 0.8741 | 0.0135 | 0.0056 | 9.8146 |
| 15.633 | 183 | 1 | 0 | 41.5 | 0.0204 | 39.5 | 43.5 | 0.8795 | 0.087 | 0.0362 | 9.9723 |
| 15.645 | 182 | 1 | 0 | 41.3 | 0.0204 | 39.2 | 43.3 | 0.8851 | 0.4591 | 0.19 | 9.9773 |
| 15.762 | 177 | 1 | 1 | 41 | 0.0204 | 39 | 43.1 | 0.8907 | 0.2982 | 0.1227 | 10.0256 |
| 15.877 | 175 | 1 | 0 | 40.8 | 0.0204 | 38.8 | 42.9 | 0.8965 | 0.0498 | 0.0204 | 10.0728 |
| 16.013 | 173 | 1 | 0 | 40.6 | 0.0204 | 38.5 | 42.6 | 0.9022 | 2.8986 | 1.1792 | 10.1283 |
| 16.444 | 167 | 1 | 0 | 40.3 | 0.0205 | 38.3 | 42.4 | 0.9083 | 0.2503 | 0.1012 | 10.3031 |
| 16.519 | 165 | 1 | 0 | 40.1 | 0.0205 | 38 | 42.1 | 0.9143 | 0.1105 | 0.0444 | 10.3334 |
| 16.542 | 164 | 1 | 0 | 39.8 | 0.0205 | 37.8 | 41.9 | 0.9205 | 0.2659 | 0.1063 | 10.3426 |
| 16.578 | 162 | 1 | 0 | 39.6 | 0.0205 | 37.6 | 41.7 | 0.9266 | 0.3642 | 0.1446 | 10.3569 |
| 16.621 | 161 | 1 | 0 | 39.3 | 0.0205 | 37.3 | 41.4 | 0.9329 | 0.1449 | 0.0572 | 10.374 |
| 16.717 | 158 | 1 | 0 | 39.1 | 0.0206 | 37.1 | 41.2 | 0.9392 | 0.1245 | 0.0488 | 10.4117 |
| 16.75 | 157 | 1 | 0 | 38.8 | 0.0206 | 36.8 | 40.9 | 0.9456 | 0.1936 | 0.0755 | 10.4246 |
| 17.036 | 150 | 1 | 0 | 38.6 | 0.0206 | 36.5 | 40.7 | 0.9523 | 0.1556 | 0.0602 | 10.5357 |
| 17.266 | 147 | 1 | 0 | 38.3 | 0.0206 | 36.3 | 40.4 | 0.9591 | 0.3413 | 0.1312 | 10.6245 |
| 17.349 | 145 | 1 | 0 | 38.1 | 0.0207 | 36 | 40.1 | 0.966 | 0.1504 | 0.0575 | 10.6563 |
| 17.49 | 144 | 1 | 0 | 37.8 | 0.0207 | 35.7 | 39.9 | 0.973 | 0.0494 | 0.0187 | 10.7099 |
| 17.544 | 143 | 1 | 0 | 37.5 | 0.0207 | 35.5 | 39.6 | 0.98 | 0.13 | 0.0489 | 10.7303 |
| 17.819 | 142 | 1 | 0 | 37.3 | 0.0207 | 35.2 | 39.4 | 0.9871 | 0.0257 | 0.0096 | 10.8336 |
| 17.841 | 141 | 1 | 0 | 37 | 0.0208 | 35 | 39.1 | 0.9942 | 0.3235 | 0.1201 | 10.8418 |
| 17.85 | 140 | 1 | 0 | 36.7 | 0.0208 | 34.7 | 38.8 | 1.0014 | 0.7965 | 0.2937 | 10.8451 |
| 18.012 | 135 | 1 | 0 | 36.5 | 0.0208 | 34.4 | 38.6 | 1.0088 | 0.1403 | 0.0513 | 10.9046 |
| 18.532 | 130 | 1 | 0 | 36.2 | 0.0208 | 34.1 | 38.3 | 1.0165 | 0.594 | 0.2158 | 11.0942 |
| 18.543 | 129 | 1 | 0 | 35.9 | 0.0209 | 33.8 | 38 | 1.0243 | 0.7075 | 0.255 | 11.0982 |
| 18.551 | 128 | 1 | 0 | 35.6 | 0.0209 | 33.6 | 37.7 | 1.0322 | 0.9804 | 0.3506 | 11.1011 |
| 18.566 | 127 | 1 | 0 | 35.3 | 0.0209 | 33.3 | 37.5 | 1.0401 | 0.527 | 0.187 | 11.1064 |
| 19.076 | 119 | 1 | 0 | 35 | 0.0209 | 33 | 37.2 | 1.0485 | 0.114 | 0.0401 | 11.2867 |
| 19.146 | 118 | 1 | 0 | 34.7 | 0.021 | 32.7 | 36.9 | 1.057 | 0.1216 | 0.0424 | 11.3112 |
| 19.168 | 117 | 1 | 0 | 34.5 | 0.021 | 32.4 | 36.6 | 1.0656 | 0.3902 | 0.135 | 11.3188 |
| 19.23 | 116 | 1 | 0 | 34.2 | 0.021 | 32.1 | 36.3 | 1.0743 | 0.1396 | 0.0479 | 11.3402 |
| 19.39 | 114 | 1 | 0 | 33.9 | 0.0211 | 31.8 | 36 | 1.0831 | 0.0855 | 0.0291 | 11.3948 |
| 19.428 | 113 | 1 | 0 | 33.6 | 0.0211 | 31.5 | 35.7 | 1.092 | 0.2339 | 0.0788 | 11.4077 |
| 19.536 | 110 | 1 | 0 | 33.3 | 0.0211 | 31.2 | 35.4 | 1.1011 | 2.2831 | 0.7626 | 11.4439 |
| 19.738 | 107 | 1 | 0 | 32.9 | 0.0212 | 30.9 | 35.1 | 1.1105 | 0.0894 | 0.0296 | 11.5111 |
| 19.942 | 105 | 1 | 0 | 32.6 | 0.0212 | 30.5 | 34.8 | 1.1201 | 0.1953 | 0.064 | 11.5783 |
| 20.011 | 104 | 1 | 0 | 32.3 | 0.0212 | 30.2 | 34.5 | 1.1297 | 0.14 | 0.0455 | 11.6008 |
| 20.246 | 102 | 1 | 0 | 32 | 0.0212 | 29.9 | 34.2 | 1.1396 | 0.0624 | 0.02 | 11.6768 |
| 20.431 | 98 | 1 | 0 | 31.7 | 0.0213 | 29.6 | 33.8 | 1.1498 | 0.5128 | 0.1632 | 11.7359 |
| 20.773 | 95 | 1 | 0 | 31.3 | 0.0213 | 29.2 | 33.5 | 1.1604 | 0.147 | 0.0463 | 11.8443 |
| 20.774 | 94 | 1 | 0 | 31 | 0.0213 | 28.9 | 33.2 | 1.1711 | 10.6953 | 3.3336 | 11.8446 |
| 21.012 | 93 | 1 | 0 | 30.7 | 0.0214 | 28.6 | 32.8 | 1.1819 | 0.0454 | 0.014 | 11.9184 |
| 21.026 | 92 | 1 | 0 | 30.3 | 0.0214 | 28.2 | 32.5 | 1.1928 | 0.7806 | 0.2381 | 11.9226 |
| 21.185 | 90 | 1 | 0 | 30 | 0.0214 | 27.9 | 32.2 | 1.204 | 0.294 | 0.0887 | 11.9709 |
| 21.228 | 89 | 1 | 0 | 29.7 | 0.0215 | 27.6 | 31.9 | 1.2153 | 0.2628 | 0.0784 | 11.9838 |
| 21.358 | 88 | 1 | 0 | 29.3 | 0.0215 | 27.2 | 31.5 | 1.2267 | 0.0879 | 0.0259 | 12.0223 |
| 21.557 | 85 | 1 | 0 | 29 | 0.0215 | 26.9 | 31.2 | 1.2386 | 2.3669 | 0.69 | 12.0807 |
| 21.696 | 84 | 1 | 0 | 28.6 | 0.0215 | 26.5 | 30.8 | 1.2506 | 0.0862 | 0.0248 | 12.121 |
| 22.006 | 82 | 1 | 0 | 28.3 | 0.0215 | 26.2 | 30.5 | 1.2628 | 0.0593 | 0.0169 | 12.2097 |
| 22.418 | 78 | 1 | 0 | 27.9 | 0.0216 | 25.8 | 30.1 | 1.2757 | 0.0963 | 0.0271 | 12.3263 |
| 23.578 | 68 | 1 | 0 | 27.5 | 0.0216 | 25.4 | 29.7 | 1.2905 | 1.0582 | 0.2933 | 12.6502 |
| 23.654 | 67 | 1 | 0 | 27.1 | 0.0217 | 25 | 29.3 | 1.3056 | 0.1979 | 0.054 | 12.6711 |
| 24.094 | 66 | 1 | 0 | 26.7 | 0.0218 | 24.6 | 28.9 | 1.3209 | 0.0347 | 0.0093 | 12.7903 |
| 24.181 | 65 | 1 | 0 | 26.3 | 0.0218 | 24.2 | 28.5 | 1.3364 | 0.1782 | 0.0472 | 12.8136 |
| 24.193 | 64 | 1 | 0 | 25.9 | 0.0219 | 23.7 | 28.1 | 1.3521 | 1.3124 | 0.3422 | 12.8167 |
| 24.208 | 63 | 1 | 0 | 25.5 | 0.0219 | 23.3 | 27.7 | 1.3681 | 1.0667 | 0.2738 | 12.8206 |
| 24.686 | 58 | 1 | 0 | 25 | 0.022 | 22.9 | 27.3 | 1.3855 | 0.5115 | 0.1291 | 12.9423 |
| 24.712 | 56 | 1 | 0 | 24.6 | 0.022 | 22.4 | 26.8 | 1.4035 | 1.001 | 0.2482 | 12.9488 |
| 24.831 | 54 | 1 | 0 | 24.1 | 0.0221 | 22 | 26.4 | 1.4222 | 0.2921 | 0.0711 | 12.978 |
| 26.513 | 25 | 1 | 0 | 23.2 | 0.0232 | 20.9 | 25.6 | 1.463 | 0.2104 | 0.0497 | 13.3837 |
| Total |  | 445 |  |  |  |  |  |  |  |  |  |

Table 6: Overall life table

Code

``` r
if (!is.null(CASE_WEIGHT)) {
  .zero <- sum(ac_data[[CASE_WEIGHT]] == 0 & !is.na(ac_data[[TIME]]) & !is.na(ac_data[[EVENT]]))
  cat("Each patient is weighted by ", CASE_WEIGHT, ". In the life tables the numbers at risk, events and censorings ",
      "are weighted sums, so each table's weighted total does not match the patient counts above. The numbers at ",
      "risk at the horizons and under the figures count patients. The confidence limits read each weight as that ",
      "many patients, as SAS's %KAPLAN did.",
      if (.zero > 0) paste0(" The cohort and follow-up tables count every patient; the ", .zero, " with a weight of 0 ",
                            "count for nothing, and the life tables, horizons, figures and Methods leave them out."),
      "\n\n", sep = "")
}
```

Survival at each horizon is the last estimate at or before it. The
number at risk is the number of patients followed beyond the horizon,
the count on the first row of a `PEVENT=0` life table after it: the
estimate comes from the row before, the count from the row after. Past
the end of follow-up survival is not defined and is left blank.

Code

``` r
.horizons <- as_percent(hvtiRtemplates::life_table_at(ac_data, TIME, EVENT, times = grid, labels = labs,
                                                      weight_col = CASE_WEIGHT, conf_level = CLEVEL))
# Saved as a data frame for an ar analysis report; the report formats it.
hvtiRtemplates:::.save_exhibit(as.data.frame(.horizons), "table", set_path("documents", "tbl-horizons.rds"))
knitr::kable(.horizons, row.names = FALSE, digits = 4)
```

| horizon |    time | n_risk | survival | cl_lower | cl_upper |
|:--------|--------:|-------:|---------:|---------:|---------:|
| 0.08214 |  0.0821 |    774 |     96.9 |     96.2 |     97.4 |
| 0.5     |  0.5000 |    749 |     94.1 |     93.2 |     94.9 |
| 1       |  1.0000 |    719 |     91.6 |     90.6 |     92.5 |
| 2       |  2.0000 |    638 |     84.6 |     83.2 |     85.8 |
| 3       |  3.0000 |    586 |     79.6 |     78.1 |     81.0 |
| 4       |  4.0000 |    541 |     75.1 |     73.5 |     76.6 |
| 5       |  5.0000 |    495 |     70.9 |     69.2 |     72.5 |
| 6       |  6.0000 |    450 |     67.7 |     65.9 |     69.4 |
| 7       |  7.0000 |    405 |     63.5 |     61.7 |     65.3 |
| 8       |  8.0000 |    373 |     60.8 |     59.0 |     62.6 |
| 9       |  9.0000 |    339 |     58.1 |     56.2 |     60.0 |
| 10      | 10.0000 |    307 |     55.3 |     53.4 |     57.2 |

Table 7: Overall survival (%) and patients at risk at the reporting
horizons

## Stratified

A patient whose stratum is missing, or is a mean-imputed value rather
than an observed one, is left out of that stratification, as SAS
`%KAPLAN` leaves them out, and a table under the stratum counts says how
many.

The tests compare the strata over all follow-up: the log-rank, the
Wilcoxon, which weighs the early differences, and `-2Log(LR)`, as
`PROC LIFETEST` prints them. Where the curves cross late, on few
patients, censor the data at a horizon in this job before the tests, and
say so in the report.

Code

``` r
# unnumbered: each child chunk below carries its own label and caption
strata_fits <- list()
.selection <- attr(job_data$record, "selection")
hvtiRtemplates:::.refuse_display(STRATA, hvtiRtemplates:::.no_values(ac_data, .selection$id, .selection$key), "STRATA")
for (v in STRATA) {
  .lt <- hvtiRtemplates::life_table(ac_data, TIME, EVENT, strata_col = v, weight_col = CASE_WEIGHT, conf_level = CLEVEL)
  strata_fits[[v]] <- .lt
  .counts <- attr(.lt, "counts")
  .child(paste("tbl km counts", v), paste0("Patients, events and end of follow-up by ", v),
         "knitr::kable(.counts, row.names = FALSE, digits = 2)")
  .dropped <- attr(.lt, "dropped")
  if (!is.null(.dropped)) {
    .child(paste("tbl km dropped", v), paste0("Patients left out of the ", v, " strata, as %KAPLAN leaves them out"),
           "knitr::kable(.dropped, row.names = FALSE)")
  }
  .at <- as_percent(hvtiRtemplates::life_table_at(ac_data, TIME, EVENT, times = grid, labels = labs, strata_col = v,
                                                  weight_col = CASE_WEIGHT, conf_level = CLEVEL))
  .child(paste("tbl km horizons", v), paste0(.outcome, " (%) and patients at risk at the reporting horizons, by ", v),
         "knitr::kable(.at, row.names = FALSE, digits = 4)")
  if (nrow(.counts) > 1L && !is.null(CASE_WEIGHT)) {
    cat("\n\nThe ", v, " strata are not tested: the log-rank, Wilcoxon and -2Log(LR) tests count patients, ",
        "and these are weighted by ", CASE_WEIGHT, ".\n\n", sep = "")
  } else if (nrow(.counts) > 1L) {
    .tests <- hvtiRtemplates::life_table_tests(ac_data, TIME, EVENT, strata_col = v)
    # P values print with no leading zero (.039, <.001), as the journals print them.
    .tests$p_value <- hvtiRtemplates:::.format_p(.tests$p_value)
    .child(paste("tbl km tests", v), paste0("Tests of equal ", .outcome_lc, " across ", v),
           "knitr::kable(.tests, row.names = FALSE, digits = 4)")
  }
  .rows <- .lt
  if (!EVENT_ONLY) .rows <- hvtiRtemplates::life_table(ac_data, TIME, EVENT, strata_col = v,
                                                       weight_col = CASE_WEIGHT, conf_level = CLEVEL, event_only = FALSE)
  .rows <- with_event_totals(as_percent(.rows))
  .child(paste("tbl km life table", v), paste0("Life table by ", v),
         "knitr::kable(.rows, row.names = FALSE, align = attr(.rows, \"align\"))")
}
```

Code

``` r
knitr::kable(.counts, row.names = FALSE, digits = 2)
```

| stratum |   n | n_events | n_censored | max_fup |
|:--------|----:|---------:|-----------:|--------:|
| 1       |  85 |       66 |         19 |   25.24 |
| 2       | 237 |      160 |         77 |   32.28 |
| 3       | 478 |      219 |        259 |   34.60 |

Table 8: Patients, events and end of follow-up by lvef_grp

Code

``` r
knitr::kable(.at, row.names = FALSE, digits = 4)
```

| stratum | horizon |    time | n_risk | survival | cl_lower | cl_upper |
|:--------|:--------|--------:|-------:|---------:|---------:|---------:|
| 1       | 0.08214 |  0.0821 |     83 |     97.6 |     95.3 |     98.8 |
| 1       | 0.5     |  0.5000 |     77 |     90.6 |     86.9 |     93.3 |
| 1       | 1       |  1.0000 |     74 |     88.2 |     84.3 |     91.3 |
| 1       | 2       |  2.0000 |     65 |     80.9 |     76.2 |     84.8 |
| 1       | 3       |  3.0000 |     55 |     69.6 |     64.3 |     74.4 |
| 1       | 4       |  4.0000 |     49 |     63.2 |     57.6 |     68.4 |
| 1       | 5       |  5.0000 |     45 |     58.0 |     52.4 |     63.4 |
| 1       | 6       |  6.0000 |     41 |     54.1 |     48.4 |     59.6 |
| 1       | 7       |  7.0000 |     37 |     50.1 |     44.5 |     55.7 |
| 1       | 8       |  8.0000 |     34 |     46.0 |     40.4 |     51.7 |
| 1       | 9       |  9.0000 |     29 |     41.8 |     36.3 |     47.6 |
| 1       | 10      | 10.0000 |     26 |     38.9 |     33.4 |     44.6 |
| 2       | 0.08214 |  0.0821 |    226 |     95.4 |     93.8 |     96.5 |
| 2       | 0.5     |  0.5000 |    223 |     94.5 |     92.8 |     95.8 |
| 2       | 1       |  1.0000 |    211 |     91.5 |     89.5 |     93.2 |
| 2       | 2       |  2.0000 |    184 |     80.6 |     77.9 |     83.1 |
| 2       | 3       |  3.0000 |    167 |     74.9 |     71.9 |     77.6 |
| 2       | 4       |  4.0000 |    150 |     68.1 |     65.0 |     71.1 |
| 2       | 5       |  5.0000 |    132 |     62.6 |     59.3 |     65.7 |
| 2       | 6       |  6.0000 |    122 |     59.2 |     55.9 |     62.5 |
| 2       | 7       |  7.0000 |    108 |     54.8 |     51.4 |     58.1 |
| 2       | 8       |  8.0000 |    101 |     52.7 |     49.3 |     56.1 |
| 2       | 9       |  9.0000 |     89 |     49.0 |     45.6 |     52.4 |
| 2       | 10      | 10.0000 |     76 |     45.6 |     42.1 |     49.1 |
| 3       | 0.08214 |  0.0821 |    465 |     97.5 |     96.7 |     98.1 |
| 3       | 0.5     |  0.5000 |    449 |     94.5 |     93.4 |     95.5 |
| 3       | 1       |  1.0000 |    434 |     92.2 |     90.9 |     93.4 |
| 3       | 2       |  2.0000 |    389 |     87.2 |     85.6 |     88.7 |
| 3       | 3       |  3.0000 |    364 |     83.8 |     82.1 |     85.5 |
| 3       | 4       |  4.0000 |    342 |     80.8 |     78.9 |     82.6 |
| 3       | 5       |  5.0000 |    318 |     77.5 |     75.4 |     79.4 |
| 3       | 6       |  6.0000 |    287 |     74.5 |     72.4 |     76.5 |
| 3       | 7       |  7.0000 |    260 |     70.5 |     68.2 |     72.7 |
| 3       | 8       |  8.0000 |    238 |     67.7 |     65.4 |     70.0 |
| 3       | 9       |  9.0000 |    221 |     66.0 |     63.6 |     68.3 |
| 3       | 10      | 10.0000 |    205 |     63.5 |     61.1 |     65.9 |

Table 9: Survival (%) and patients at risk at the reporting horizons, by
lvef_grp

Code

``` r
knitr::kable(.tests, row.names = FALSE, digits = 4)
```

| test      |   chisq |  df | p_value |
|:----------|--------:|----:|:--------|
| Log-rank  | 50.6690 |   2 | \<.001  |
| Wilcoxon  | 30.7398 |   2 | \<.001  |
| -2Log(LR) | 52.5711 |   2 | \<.001  |

Table 10: Tests of equal survival across lvef_grp

Code

``` r
knitr::kable(.rows, row.names = FALSE, align = attr(.rows, "align"))
```

| stratum | time | n_risk | n_event | n_censor | survival | std_err | cl_lower | cl_upper | cumhaz | hazard | density | life |
|:---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 0.057 | 85 | 1 | 0 | 98.8 | 0.0117 | 96.8 | 99.6 | 0.0118 | 0.2076 | 0.2064 | 0.057 |
| 1 | 0.082 | 84 | 1 | 0 | 97.6 | 0.0164 | 95.3 | 98.8 | 0.0238 | 0.479 | 0.4706 | 0.0817 |
| 1 | 0.098 | 83 | 1 | 0 | 96.5 | 0.02 | 93.8 | 98 | 0.0359 | 0.7576 | 0.7353 | 0.0973 |
| 1 | 0.103 | 82 | 1 | 0 | 95.3 | 0.023 | 92.4 | 97.1 | 0.0482 | 2.454 | 2.3529 | 0.1022 |
| 1 | 0.14 | 81 | 1 | 0 | 94.1 | 0.0255 | 91 | 96.2 | 0.0606 | 0.3357 | 0.318 | 0.1374 |
| 1 | 0.202 | 80 | 1 | 0 | 92.9 | 0.0278 | 89.6 | 95.3 | 0.0732 | 0.2029 | 0.1898 | 0.1958 |
| 1 | 0.35 | 79 | 1 | 0 | 91.8 | 0.0298 | 88.2 | 94.3 | 0.0859 | 0.0861 | 0.0795 | 0.3333 |
| 1 | 0.483 | 78 | 1 | 0 | 90.6 | 0.0317 | 86.9 | 93.3 | 0.0988 | 0.097 | 0.0885 | 0.4554 |
| 1 | 0.547 | 77 | 1 | 0 | 89.4 | 0.0334 | 85.6 | 92.3 | 0.1119 | 0.2043 | 0.1838 | 0.5133 |
| 1 | 0.832 | 76 | 1 | 0 | 88.2 | 0.035 | 84.3 | 91.3 | 0.1252 | 0.0465 | 0.0413 | 0.7682 |
| 1 | 1.036 | 74 | 1 | 0 | 87 | 0.0365 | 82.9 | 90.3 | 0.1388 | 0.1701 | 0.149 | 0.9482 |
| 1 | 1.124 | 73 | 1 | 0 | 85.9 | 0.0379 | 81.6 | 89.2 | 0.1526 | 0.1567 | 0.1355 | 1.0248 |
| 1 | 1.444 | 70 | 1 | 0 | 84.6 | 0.0393 | 80.3 | 88.2 | 0.167 | 0.0911 | 0.0776 | 1.2995 |
| 1 | 1.656 | 68 | 1 | 0 | 83.4 | 0.0406 | 78.9 | 87.1 | 0.1818 | 0.3292 | 0.2765 | 1.4789 |
| 1 | 1.785 | 67 | 1 | 0 | 82.1 | 0.0419 | 77.6 | 85.9 | 0.1968 | 0.1166 | 0.0965 | 1.5864 |
| 1 | 1.947 | 66 | 1 | 0 | 80.9 | 0.0431 | 76.2 | 84.8 | 0.2121 | 0.0942 | 0.0768 | 1.7195 |
| 1 | 2.099 | 65 | 1 | 0 | 79.6 | 0.0442 | 74.9 | 83.7 | 0.2276 | 0.102 | 0.0819 | 1.8425 |
| 1 | 2.194 | 64 | 1 | 0 | 78.4 | 0.0452 | 73.5 | 82.6 | 0.2433 | 0.1658 | 0.131 | 1.9181 |
| 1 | 2.281 | 63 | 1 | 0 | 77.2 | 0.0462 | 72.2 | 81.4 | 0.2593 | 0.1839 | 0.143 | 1.9863 |
| 1 | 2.317 | 62 | 1 | 0 | 75.9 | 0.0471 | 70.9 | 80.3 | 0.2756 | 0.4517 | 0.3457 | 2.0141 |
| 1 | 2.567 | 61 | 1 | 0 | 74.7 | 0.0479 | 69.6 | 79.2 | 0.2921 | 0.0661 | 0.0498 | 2.2039 |
| 1 | 2.682 | 59 | 1 | 0 | 73.4 | 0.0488 | 68.3 | 78 | 0.3092 | 0.4274 | 0.3164 | 2.2898 |
| 1 | 2.863 | 58 | 1 | 0 | 72.1 | 0.0495 | 66.9 | 76.8 | 0.3266 | 0.0961 | 0.0699 | 2.4226 |
| 1 | 2.889 | 57 | 1 | 0 | 70.9 | 0.0503 | 65.6 | 75.6 | 0.3443 | 0.6808 | 0.4868 | 2.4414 |
| 1 | 2.921 | 56 | 1 | 0 | 69.6 | 0.051 | 64.3 | 74.4 | 0.3623 | 0.5631 | 0.3955 | 2.4641 |
| 1 | 3.415 | 54 | 1 | 0 | 68.3 | 0.0516 | 62.9 | 73.2 | 0.381 | 0.0603 | 0.0416 | 2.8079 |
| 1 | 3.426 | 53 | 1 | 0 | 67 | 0.0522 | 61.6 | 72 | 0.4001 | 1.7317 | 1.1718 | 2.8154 |
| 1 | 3.575 | 52 | 1 | 0 | 65.7 | 0.0528 | 60.3 | 70.8 | 0.4195 | 0.1303 | 0.0865 | 2.9153 |
| 1 | 3.785 | 51 | 1 | 0 | 64.5 | 0.0533 | 59 | 69.6 | 0.4393 | 0.0943 | 0.0614 | 3.0533 |
| 1 | 3.974 | 50 | 1 | 0 | 63.2 | 0.0538 | 57.6 | 68.4 | 0.4595 | 0.1069 | 0.0682 | 3.1752 |
| 1 | 4.444 | 49 | 1 | 0 | 61.9 | 0.0542 | 56.3 | 67.1 | 0.4801 | 0.0439 | 0.0274 | 3.472 |
| 1 | 4.481 | 48 | 1 | 0 | 60.6 | 0.0546 | 55 | 65.9 | 0.5012 | 0.569 | 0.3484 | 3.4949 |
| 1 | 4.647 | 47 | 1 | 0 | 59.3 | 0.055 | 53.7 | 64.7 | 0.5227 | 0.1296 | 0.0777 | 3.5955 |
| 1 | 4.92 | 46 | 1 | 0 | 58 | 0.0553 | 52.4 | 63.4 | 0.5446 | 0.0805 | 0.0472 | 3.7573 |
| 1 | 5.022 | 45 | 1 | 0 | 56.7 | 0.0556 | 51.1 | 62.2 | 0.5671 | 0.2203 | 0.1264 | 3.8165 |
| 1 | 5.945 | 43 | 1 | 0 | 55.4 | 0.0558 | 49.8 | 60.9 | 0.5906 | 0.0381 | 0.0213 | 4.34 |
| 1 | 5.947 | 42 | 1 | 0 | 54.1 | 0.0561 | 48.4 | 59.6 | 0.6147 | 12.0488 | 6.5949 | 4.3411 |
| 1 | 6.016 | 41 | 1 | 0 | 52.8 | 0.0562 | 47.1 | 58.3 | 0.6394 | 0.3579 | 0.1912 | 4.3784 |
| 1 | 6.071 | 40 | 1 | 0 | 51.4 | 0.0564 | 45.8 | 57 | 0.6648 | 0.4603 | 0.2398 | 4.4074 |
| 1 | 6.574 | 38 | 1 | 0 | 50.1 | 0.0565 | 44.5 | 55.7 | 0.6914 | 1.4816 | 0.752 | 4.6662 |
| 1 | 7.524 | 37 | 1 | 0 | 48.7 | 0.0566 | 43.1 | 54.4 | 0.7188 | 0.0288 | 0.0142 | 5.142 |
| 1 | 7.553 | 36 | 1 | 0 | 47.4 | 0.0566 | 41.8 | 53.1 | 0.747 | 0.9714 | 0.4668 | 5.1561 |
| 1 | 7.671 | 35 | 1 | 0 | 46 | 0.0566 | 40.4 | 51.7 | 0.776 | 0.2457 | 0.1147 | 5.212 |
| 1 | 8.486 | 33 | 1 | 0 | 44.6 | 0.0566 | 39.1 | 50.3 | 0.8067 | 0.085 | 0.0385 | 5.5872 |
| 1 | 8.507 | 32 | 1 | 0 | 43.2 | 0.0566 | 37.7 | 49 | 0.8385 | 1.5118 | 0.6641 | 5.5965 |
| 1 | 8.532 | 31 | 1 | 0 | 41.8 | 0.0565 | 36.3 | 47.6 | 0.8713 | 1.3116 | 0.5579 | 5.6073 |
| 1 | 9.289 | 28 | 1 | 0 | 40.3 | 0.0564 | 34.9 | 46.1 | 0.9077 | 0.2078 | 0.0854 | 5.9241 |
| 1 | 9.756 | 27 | 1 | 0 | 38.9 | 0.0563 | 33.4 | 44.6 | 0.9454 | 0.0808 | 0.032 | 6.1125 |
| 1 | 11.231 | 25 | 1 | 0 | 37.3 | 0.0562 | 31.9 | 43.1 | 0.9862 | 0.0338 | 0.0129 | 6.6856 |
| 1 | 11.351 | 24 | 1 | 0 | 35.7 | 0.056 | 30.4 | 41.5 | 1.0288 | 0.3547 | 0.1295 | 6.7303 |
| 1 | 12.747 | 21 | 1 | 0 | 34 | 0.056 | 28.7 | 39.8 | 1.0776 | 6.0988 | 2.1276 | 7.2293 |
| 1 | 13.545 | 19 | 1 | 0 | 32.3 | 0.0559 | 26.9 | 38.1 | 1.1316 | 1.7441 | 0.578 | 7.501 |
| 1 | 13.566 | 18 | 1 | 0 | 30.5 | 0.0557 | 25.2 | 36.3 | 1.1888 | 2.7218 | 0.8532 | 7.5078 |
| 1 | 13.665 | 17 | 1 | 0 | 28.7 | 0.0553 | 23.5 | 34.5 | 1.2494 | 0.6124 | 0.181 | 7.5379 |
| 1 | 14.062 | 16 | 1 | 0 | 26.9 | 0.0548 | 21.8 | 32.7 | 1.314 | 0.1626 | 0.0451 | 7.6517 |
| 1 | 14.079 | 15 | 1 | 0 | 25.1 | 0.0541 | 20.1 | 30.9 | 1.3829 | 4.0584 | 1.0539 | 7.6563 |
| 1 | 14.135 | 14 | 1 | 0 | 23.3 | 0.0532 | 18.4 | 29 | 1.4571 | 1.3234 | 0.3199 | 7.6703 |
| 1 | 15.255 | 13 | 1 | 0 | 21.5 | 0.0522 | 16.7 | 27.2 | 1.5371 | 0.0715 | 0.016 | 7.9312 |
| 1 | 15.633 | 12 | 1 | 0 | 19.7 | 0.051 | 15.1 | 25.3 | 1.6241 | 0.2302 | 0.0474 | 8.0125 |
| 1 | 17.266 | 10 | 1 | 0 | 17.7 | 0.0498 | 13.3 | 23.3 | 1.7295 | 5.268 | 0.9854 | 8.3343 |
| 1 | 17.841 | 9 | 1 | 0 | 15.8 | 0.0483 | 11.5 | 21.2 | 1.8473 | 0.2048 | 0.0343 | 8.4363 |
| 1 | 19.23 | 7 | 1 | 0 | 13.5 | 0.0468 | 9.5 | 18.9 | 2.0014 | 0.6761 | 0.0988 | 8.6553 |
| 1 | 20.431 | 6 | 1 | 0 | 11.3 | 0.0447 | 7.5 | 16.6 | 2.1837 | 0.1518 | 0.0188 | 8.8176 |
| 1 | 20.773 | 5 | 1 | 0 | 9 | 0.0418 | 5.6 | 14.2 | 2.4069 | 0.6525 | 0.0659 | 8.8561 |
| 1 | 21.358 | 4 | 1 | 0 | 6.8 | 0.038 | 3.8 | 11.7 | 2.6946 | 0.4918 | 0.0385 | 8.9088 |
| 1 | 24.193 | 3 | 1 | 0 | 4.5 | 0.033 | 2.1 | 9.2 | 3.1 | 0.143 | 0.0079 | 9.1004 |
| 1 | Total |  | 66 |  |  |  |  |  |  |  |  |  |
| 2 | 0.0003 | 237 | 2 | 0 | 99.2 | 0.0059 | 98.3 | 99.6 | 0.0085 | 33.8985 | 33.7553 | 0.0003 |
| 2 | 0.002 | 235 | 1 | 0 | 98.7 | 0.0073 | 97.8 | 99.3 | 0.0127 | 2.4368 | 2.4111 | 0.002 |
| 2 | 0.003 | 234 | 1 | 0 | 98.3 | 0.0084 | 97.2 | 99 | 0.017 | 4.2827 | 4.2194 | 0.003 |
| 2 | 0.011 | 233 | 1 | 0 | 97.9 | 0.0093 | 96.7 | 98.6 | 0.0213 | 0.5376 | 0.5274 | 0.0108 |
| 2 | 0.014 | 232 | 1 | 0 | 97.5 | 0.0102 | 96.2 | 98.3 | 0.0256 | 1.4399 | 1.4065 | 0.0138 |
| 2 | 0.017 | 231 | 1 | 0 | 97 | 0.011 | 95.7 | 98 | 0.03 | 1.4461 | 1.4065 | 0.0167 |
| 2 | 0.029 | 230 | 1 | 0 | 96.6 | 0.0117 | 95.2 | 97.6 | 0.0343 | 0.3631 | 0.3516 | 0.0283 |
| 2 | 0.035 | 229 | 1 | 0 | 96.2 | 0.0124 | 94.7 | 97.3 | 0.0387 | 0.7294 | 0.7032 | 0.0341 |
| 2 | 0.041 | 228 | 2 | 0 | 95.4 | 0.0137 | 93.8 | 96.5 | 0.0475 | 1.4684 | 1.4065 | 0.0399 |
| 2 | 0.088 | 226 | 1 | 0 | 94.9 | 0.0142 | 93.3 | 96.2 | 0.052 | 0.0944 | 0.0898 | 0.0847 |
| 2 | 0.251 | 224 | 1 | 0 | 94.5 | 0.0148 | 92.8 | 95.8 | 0.0564 | 0.0329 | 0.0312 | 0.2395 |
| 2 | 0.622 | 221 | 1 | 0 | 94.1 | 0.0153 | 92.4 | 95.4 | 0.061 | 0.1031 | 0.0972 | 0.5901 |
| 2 | 0.753 | 220 | 1 | 0 | 93.7 | 0.0159 | 91.9 | 95.1 | 0.0655 | 0.0348 | 0.0326 | 0.7134 |
| 2 | 0.792 | 219 | 1 | 0 | 93.2 | 0.0163 | 91.4 | 94.7 | 0.0701 | 0.1174 | 0.1097 | 0.7499 |
| 2 | 0.885 | 216 | 1 | 0 | 92.8 | 0.0168 | 90.9 | 94.3 | 0.0747 | 0.3867 | 0.3597 | 0.8366 |
| 2 | 0.895 | 215 | 1 | 0 | 92.4 | 0.0173 | 90.4 | 93.9 | 0.0794 | 0.4662 | 0.4316 | 0.8459 |
| 2 | 0.916 | 214 | 1 | 0 | 91.9 | 0.0177 | 90 | 93.5 | 0.0841 | 0.223 | 0.2055 | 0.8653 |
| 2 | 0.957 | 212 | 1 | 0 | 91.5 | 0.0182 | 89.5 | 93.2 | 0.0888 | 0.163 | 0.1495 | 0.903 |
| 2 | 1.024 | 211 | 1 | 0 | 91.1 | 0.0186 | 89 | 92.8 | 0.0936 | 0.0709 | 0.0647 | 0.9643 |
| 2 | 1.056 | 210 | 1 | 0 | 90.6 | 0.019 | 88.6 | 92.4 | 0.0983 | 0.1492 | 0.1355 | 0.9934 |
| 2 | 1.147 | 209 | 1 | 0 | 90.2 | 0.0194 | 88.1 | 92 | 0.1031 | 0.0527 | 0.0477 | 1.0759 |
| 2 | 1.204 | 208 | 1 | 0 | 89.8 | 0.0198 | 87.6 | 91.6 | 0.108 | 0.0845 | 0.0761 | 1.1273 |
| 2 | 1.32 | 207 | 1 | 0 | 89.3 | 0.0202 | 87.1 | 91.2 | 0.1128 | 0.0417 | 0.0374 | 1.2314 |
| 2 | 1.338 | 206 | 1 | 0 | 88.9 | 0.0205 | 86.7 | 90.8 | 0.1177 | 0.2703 | 0.2409 | 1.2475 |
| 2 | 1.341 | 205 | 1 | 0 | 88.5 | 0.0209 | 86.2 | 90.4 | 0.1226 | 1.63 | 1.4455 | 1.2502 |
| 2 | 1.472 | 204 | 1 | 0 | 88 | 0.0212 | 85.7 | 90 | 0.1275 | 0.0375 | 0.0331 | 1.3661 |
| 2 | 1.51 | 203 | 1 | 0 | 87.6 | 0.0216 | 85.3 | 89.6 | 0.1324 | 0.13 | 0.1141 | 1.3995 |
| 2 | 1.551 | 202 | 1 | 0 | 87.2 | 0.0219 | 84.8 | 89.2 | 0.1374 | 0.121 | 0.1058 | 1.4354 |
| 2 | 1.617 | 201 | 1 | 0 | 86.7 | 0.0222 | 84.3 | 88.8 | 0.1424 | 0.0756 | 0.0657 | 1.493 |
| 2 | 1.651 | 200 | 1 | 0 | 86.3 | 0.0225 | 83.9 | 88.4 | 0.1474 | 0.1474 | 0.1275 | 1.5225 |
| 2 | 1.655 | 199 | 1 | 0 | 85.9 | 0.0228 | 83.4 | 88 | 0.1524 | 1.2594 | 1.0841 | 1.5259 |
| 2 | 1.659 | 198 | 1 | 0 | 85.4 | 0.0231 | 83 | 87.6 | 0.1575 | 1.2658 | 1.0841 | 1.5294 |
| 2 | 1.686 | 197 | 1 | 0 | 85 | 0.0234 | 82.5 | 87.2 | 0.1626 | 0.1885 | 0.1606 | 1.5524 |
| 2 | 1.746 | 196 | 1 | 0 | 84.6 | 0.0237 | 82 | 86.8 | 0.1677 | 0.0853 | 0.0723 | 1.6034 |
| 2 | 1.8 | 195 | 1 | 0 | 84.1 | 0.024 | 81.6 | 86.4 | 0.1728 | 0.0952 | 0.0803 | 1.6491 |
| 2 | 1.849 | 193 | 1 | 0 | 83.7 | 0.0242 | 81.1 | 86 | 0.178 | 0.5195 | 0.4359 | 1.6903 |
| 2 | 1.861 | 192 | 1 | 0 | 83.3 | 0.0245 | 80.7 | 85.6 | 0.1832 | 0.4352 | 0.3633 | 1.7003 |
| 2 | 1.892 | 191 | 1 | 0 | 82.8 | 0.0247 | 80.2 | 85.2 | 0.1885 | 0.1693 | 0.1406 | 1.7262 |
| 2 | 1.912 | 190 | 1 | 0 | 82.4 | 0.025 | 79.7 | 84.7 | 0.1938 | 0.2639 | 0.218 | 1.7427 |
| 2 | 1.92 | 189 | 1 | 0 | 81.9 | 0.0252 | 79.3 | 84.3 | 0.1991 | 0.6631 | 0.5449 | 1.7493 |
| 2 | 1.924 | 188 | 1 | 0 | 81.5 | 0.0255 | 78.8 | 83.9 | 0.2044 | 1.3333 | 1.0898 | 1.7526 |
| 2 | 1.952 | 186 | 1 | 0 | 81.1 | 0.0257 | 78.4 | 83.5 | 0.2098 | 0.8985 | 0.7304 | 1.7754 |
| 2 | 1.983 | 185 | 1 | 0 | 80.6 | 0.0259 | 77.9 | 83.1 | 0.2152 | 0.1748 | 0.1414 | 1.8005 |
| 2 | 2.097 | 184 | 1 | 0 | 80.2 | 0.0262 | 77.5 | 82.7 | 0.2207 | 0.0478 | 0.0384 | 1.8925 |
| 2 | 2.1 | 183 | 1 | 0 | 79.8 | 0.0264 | 77 | 82.3 | 0.2261 | 1.8265 | 1.4608 | 1.8949 |
| 2 | 2.107 | 181 | 1 | 0 | 79.3 | 0.0266 | 76.5 | 81.9 | 0.2317 | 1.385 | 1.1017 | 1.9005 |
| 2 | 2.203 | 180 | 1 | 0 | 78.9 | 0.0268 | 76.1 | 81.4 | 0.2372 | 0.058 | 0.0459 | 1.9766 |
| 2 | 2.221 | 179 | 1 | 0 | 78.4 | 0.027 | 75.6 | 81 | 0.2429 | 0.3112 | 0.2448 | 1.9908 |
| 2 | 2.332 | 176 | 1 | 0 | 78 | 0.0273 | 75.1 | 80.6 | 0.2485 | 0.1 | 0.0782 | 2.0779 |
| 2 | 2.407 | 175 | 1 | 0 | 77.5 | 0.0275 | 74.7 | 80.2 | 0.2543 | 0.0764 | 0.0594 | 2.1364 |
| 2 | 2.423 | 174 | 1 | 0 | 77.1 | 0.0277 | 74.2 | 79.8 | 0.26 | 0.3602 | 0.2785 | 2.1488 |
| 2 | 2.429 | 173 | 1 | 0 | 76.7 | 0.0279 | 73.8 | 79.3 | 0.2658 | 0.9662 | 0.7428 | 2.1534 |
| 2 | 2.503 | 172 | 1 | 0 | 76.2 | 0.0281 | 73.3 | 78.9 | 0.2717 | 0.0788 | 0.0602 | 2.2101 |
| 2 | 2.666 | 171 | 1 | 0 | 75.8 | 0.0282 | 72.8 | 78.5 | 0.2775 | 0.036 | 0.0273 | 2.3344 |
| 2 | 2.727 | 170 | 1 | 0 | 75.3 | 0.0284 | 72.4 | 78.1 | 0.2834 | 0.0967 | 0.0731 | 2.3806 |
| 2 | 2.802 | 169 | 1 | 0 | 74.9 | 0.0286 | 71.9 | 77.6 | 0.2894 | 0.0791 | 0.0594 | 2.4371 |
| 2 | 3.285 | 167 | 1 | 0 | 74.4 | 0.0288 | 71.4 | 77.2 | 0.2954 | 0.0144 | 0.0107 | 2.7987 |
| 2 | 3.308 | 166 | 1 | 0 | 74 | 0.029 | 71 | 76.8 | 0.3014 | 0.2627 | 0.1949 | 2.8158 |
| 2 | 3.351 | 165 | 1 | 0 | 73.5 | 0.0291 | 70.5 | 76.3 | 0.3075 | 0.1414 | 0.1043 | 2.8476 |
| 2 | 3.359 | 164 | 1 | 0 | 73.1 | 0.0293 | 70.1 | 75.9 | 0.3136 | 0.7645 | 0.5604 | 2.8535 |
| 2 | 3.373 | 163 | 1 | 0 | 72.6 | 0.0295 | 69.6 | 75.5 | 0.3198 | 0.4396 | 0.3202 | 2.8637 |
| 2 | 3.402 | 162 | 1 | 0 | 72.2 | 0.0296 | 69.1 | 75 | 0.326 | 0.2135 | 0.1546 | 2.8848 |
| 2 | 3.422 | 161 | 1 | 0 | 71.7 | 0.0298 | 68.7 | 74.6 | 0.3322 | 0.3115 | 0.2242 | 2.8992 |
| 2 | 3.478 | 160 | 1 | 0 | 71.3 | 0.0299 | 68.2 | 74.2 | 0.3385 | 0.112 | 0.0801 | 2.9394 |
| 2 | 3.587 | 158 | 1 | 0 | 70.8 | 0.0301 | 67.7 | 73.7 | 0.3448 | 0.2646 | 0.188 | 3.0171 |
| 2 | 3.623 | 157 | 1 | 0 | 70.4 | 0.0302 | 67.3 | 73.3 | 0.3512 | 0.1775 | 0.1253 | 3.0426 |
| 2 | 3.645 | 156 | 1 | 0 | 69.9 | 0.0304 | 66.8 | 72.9 | 0.3576 | 0.2923 | 0.2051 | 3.0581 |
| 2 | 3.706 | 155 | 1 | 0 | 69.5 | 0.0305 | 66.4 | 72.4 | 0.3641 | 0.1061 | 0.074 | 3.1008 |
| 2 | 3.728 | 154 | 1 | 0 | 69 | 0.0306 | 65.9 | 72 | 0.3706 | 0.2961 | 0.2051 | 3.116 |
| 2 | 3.803 | 153 | 1 | 0 | 68.6 | 0.0308 | 65.4 | 71.6 | 0.3772 | 0.0874 | 0.0602 | 3.1678 |
| 2 | 3.997 | 151 | 1 | 0 | 68.1 | 0.0309 | 65 | 71.1 | 0.3838 | 0.0511 | 0.0349 | 3.3009 |
| 2 | 4.138 | 150 | 1 | 0 | 67.7 | 0.031 | 64.5 | 70.7 | 0.3905 | 0.0474 | 0.0322 | 3.3969 |
| 2 | 4.265 | 148 | 1 | 0 | 67.2 | 0.0311 | 64 | 70.2 | 0.3973 | 0.3228 | 0.2177 | 3.4829 |
| 2 | 4.413 | 145 | 1 | 0 | 66.8 | 0.0313 | 63.6 | 69.8 | 0.4042 | 0.1306 | 0.0875 | 3.5823 |
| 2 | 4.515 | 144 | 1 | 0 | 66.3 | 0.0314 | 63.1 | 69.4 | 0.4112 | 0.0683 | 0.0454 | 3.6504 |
| 2 | 4.532 | 143 | 1 | 0 | 65.8 | 0.0315 | 62.6 | 68.9 | 0.4182 | 0.4128 | 0.2727 | 3.6617 |
| 2 | 4.546 | 142 | 1 | 0 | 65.4 | 0.0316 | 62.1 | 68.5 | 0.4253 | 0.5048 | 0.3311 | 3.6709 |
| 2 | 4.711 | 141 | 1 | 0 | 64.9 | 0.0317 | 61.7 | 68 | 0.4324 | 0.0431 | 0.0281 | 3.7787 |
| 2 | 4.768 | 140 | 1 | 0 | 64.4 | 0.0319 | 61.2 | 67.6 | 0.4395 | 0.1258 | 0.0813 | 3.8157 |
| 2 | 4.808 | 139 | 1 | 0 | 64 | 0.032 | 60.7 | 67.1 | 0.4468 | 0.1805 | 0.1159 | 3.8415 |
| 2 | 4.833 | 137 | 1 | 0 | 63.5 | 0.0321 | 60.2 | 66.6 | 0.4541 | 0.814 | 0.5188 | 3.8575 |
| 2 | 4.863 | 136 | 1 | 0 | 63 | 0.0322 | 59.8 | 66.2 | 0.4615 | 0.246 | 0.1556 | 3.8766 |
| 2 | 4.949 | 134 | 1 | 1 | 62.6 | 0.0323 | 59.3 | 65.7 | 0.469 | 0.1086 | 0.0682 | 3.9308 |
| 2 | 5.025 | 132 | 1 | 0 | 62.1 | 0.0324 | 58.8 | 65.3 | 0.4766 | 0.1001 | 0.0624 | 3.9783 |
| 2 | 5.093 | 131 | 1 | 0 | 61.6 | 0.0325 | 58.3 | 64.8 | 0.4842 | 0.1127 | 0.0697 | 4.0205 |
| 2 | 5.125 | 130 | 1 | 0 | 61.1 | 0.0326 | 57.8 | 64.3 | 0.492 | 0.2413 | 0.1481 | 4.0403 |
| 2 | 5.153 | 129 | 1 | 0 | 60.7 | 0.0327 | 57.4 | 63.9 | 0.4997 | 0.2779 | 0.1693 | 4.0574 |
| 2 | 5.245 | 128 | 1 | 0 | 60.2 | 0.0328 | 56.9 | 63.4 | 0.5076 | 0.0853 | 0.0515 | 4.1132 |
| 2 | 5.427 | 126 | 1 | 0 | 59.7 | 0.0328 | 56.4 | 63 | 0.5155 | 0.1695 | 0.1016 | 4.2227 |
| 2 | 5.853 | 124 | 1 | 0 | 59.2 | 0.0329 | 55.9 | 62.5 | 0.5236 | 0.0835 | 0.0496 | 4.4771 |
| 2 | 6.095 | 120 | 1 | 0 | 58.7 | 0.033 | 55.4 | 62 | 0.532 | 8.3682 | 4.9363 | 4.6205 |
| 2 | 6.099 | 119 | 1 | 0 | 58.2 | 0.0331 | 54.9 | 61.5 | 0.5405 | 2.1097 | 1.2341 | 4.6228 |
| 2 | 6.114 | 118 | 1 | 0 | 57.8 | 0.0332 | 54.4 | 61 | 0.549 | 0.5674 | 0.3291 | 4.6316 |
| 2 | 6.166 | 117 | 1 | 0 | 57.3 | 0.0333 | 53.9 | 60.6 | 0.5575 | 0.1651 | 0.0949 | 4.6616 |
| 2 | 6.3 | 116 | 1 | 0 | 56.8 | 0.0334 | 53.4 | 60.1 | 0.5662 | 0.0646 | 0.0368 | 4.7383 |
| 2 | 6.393 | 114 | 1 | 0 | 56.3 | 0.0334 | 52.9 | 59.6 | 0.575 | 8.8106 | 4.9796 | 4.7911 |
| 2 | 6.496 | 112 | 1 | 0 | 55.8 | 0.0335 | 52.4 | 59.1 | 0.584 | 0.0954 | 0.0534 | 4.8491 |
| 2 | 6.881 | 111 | 1 | 0 | 55.3 | 0.0336 | 51.9 | 58.6 | 0.593 | 0.0235 | 0.013 | 5.0638 |
| 2 | 6.921 | 110 | 1 | 0 | 54.8 | 0.0337 | 51.4 | 58.1 | 0.6022 | 0.2283 | 0.1256 | 5.0859 |
| 2 | 7.132 | 108 | 1 | 0 | 54.3 | 0.0337 | 50.9 | 57.6 | 0.6115 | 0.0589 | 0.0321 | 5.2015 |
| 2 | 7.635 | 106 | 1 | 0 | 53.7 | 0.0338 | 50.4 | 57.1 | 0.6209 | 0.0369 | 0.0199 | 5.4744 |
| 2 | 7.815 | 104 | 1 | 0 | 53.2 | 0.0339 | 49.8 | 56.6 | 0.6306 | 0.0562 | 0.03 | 5.5711 |
| 2 | 7.878 | 103 | 1 | 0 | 52.7 | 0.0339 | 49.3 | 56.1 | 0.6404 | 0.1549 | 0.082 | 5.6046 |
| 2 | 8.139 | 101 | 1 | 0 | 52.2 | 0.034 | 48.8 | 55.6 | 0.6503 | 0.0686 | 0.036 | 5.7422 |
| 2 | 8.216 | 99 | 1 | 0 | 51.7 | 0.0341 | 48.3 | 55.1 | 0.6605 | 2.0305 | 1.0543 | 5.7824 |
| 2 | 8.328 | 98 | 1 | 0 | 51.1 | 0.0341 | 47.7 | 54.5 | 0.6707 | 0.0916 | 0.0471 | 5.8402 |
| 2 | 8.457 | 96 | 1 | 0 | 50.6 | 0.0342 | 47.2 | 54 | 0.6812 | 0.308 | 0.1567 | 5.9062 |
| 2 | 8.487 | 95 | 1 | 0 | 50.1 | 0.0342 | 46.6 | 53.5 | 0.6918 | 0.3527 | 0.1775 | 5.9214 |
| 2 | 8.527 | 94 | 1 | 0 | 49.5 | 0.0343 | 46.1 | 53 | 0.7025 | 0.2674 | 0.1332 | 5.9414 |
| 2 | 8.639 | 93 | 1 | 0 | 49 | 0.0343 | 45.6 | 52.4 | 0.7133 | 0.0965 | 0.0476 | 5.9969 |
| 2 | 9.153 | 89 | 1 | 0 | 48.5 | 0.0344 | 45 | 51.9 | 0.7246 | 0.0312 | 0.0152 | 6.2488 |
| 2 | 9.489 | 85 | 1 | 0 | 47.9 | 0.0345 | 44.5 | 51.3 | 0.7364 | 0.0717 | 0.0345 | 6.4116 |
| 2 | 9.544 | 84 | 1 | 0 | 47.3 | 0.0345 | 43.9 | 50.8 | 0.7484 | 0.2177 | 0.1036 | 6.4379 |
| 2 | 9.588 | 83 | 1 | 0 | 46.7 | 0.0346 | 43.3 | 50.2 | 0.7605 | 0.2755 | 0.1296 | 6.4587 |
| 2 | 9.669 | 81 | 1 | 0 | 46.2 | 0.0346 | 42.7 | 49.6 | 0.7729 | 0.2036 | 0.0946 | 6.4966 |
| 2 | 9.881 | 78 | 1 | 0 | 45.6 | 0.0347 | 42.1 | 49.1 | 0.7858 | 0.1195 | 0.0548 | 6.5945 |
| 2 | 10.295 | 75 | 1 | 0 | 45 | 0.0348 | 41.5 | 48.5 | 0.7993 | 0.0541 | 0.0245 | 6.7831 |
| 2 | 10.677 | 73 | 1 | 0 | 44.3 | 0.0348 | 40.9 | 47.9 | 0.8131 | 0.075 | 0.0335 | 6.9549 |
| 2 | 10.992 | 72 | 1 | 0 | 43.7 | 0.0349 | 40.3 | 47.2 | 0.827 | 0.0444 | 0.0196 | 7.0946 |
| 2 | 11.217 | 71 | 1 | 0 | 43.1 | 0.0349 | 39.7 | 46.6 | 0.8412 | 0.063 | 0.0274 | 7.193 |
| 2 | 11.331 | 70 | 1 | 0 | 42.5 | 0.035 | 39 | 46 | 0.8556 | 0.1262 | 0.054 | 7.2422 |
| 2 | 11.425 | 69 | 1 | 0 | 41.9 | 0.035 | 38.4 | 45.4 | 0.8702 | 0.1553 | 0.0655 | 7.2821 |
| 2 | 11.551 | 67 | 1 | 0 | 41.3 | 0.035 | 37.8 | 44.8 | 0.8853 | 0.32 | 0.133 | 7.3349 |
| 2 | 12.174 | 64 | 1 | 0 | 40.6 | 0.0351 | 37.2 | 44.2 | 0.901 | 0.0278 | 0.0114 | 7.5919 |
| 2 | 12.232 | 63 | 1 | 0 | 40 | 0.0351 | 36.5 | 43.5 | 0.917 | 0.2759 | 0.1112 | 7.6155 |
| 2 | 12.434 | 61 | 1 | 0 | 39.3 | 0.0352 | 35.9 | 42.9 | 0.9335 | 0.0875 | 0.0347 | 7.6962 |
| 2 | 12.608 | 60 | 1 | 0 | 38.7 | 0.0352 | 35.2 | 42.2 | 0.9503 | 0.0966 | 0.0377 | 7.7647 |
| 2 | 12.977 | 57 | 1 | 0 | 38 | 0.0352 | 34.5 | 41.6 | 0.968 | 0.4023 | 0.1542 | 7.9073 |
| 2 | 13.432 | 56 | 1 | 0 | 37.3 | 0.0352 | 33.9 | 40.9 | 0.9861 | 0.0396 | 0.0149 | 8.0801 |
| 2 | 13.53 | 55 | 1 | 0 | 36.6 | 0.0353 | 33.2 | 40.2 | 1.0044 | 0.1872 | 0.0692 | 8.1167 |
| 2 | 13.644 | 54 | 1 | 0 | 35.9 | 0.0353 | 32.5 | 39.5 | 1.0231 | 0.164 | 0.0595 | 8.1584 |
| 2 | 13.72 | 53 | 1 | 0 | 35.3 | 0.0352 | 31.8 | 38.9 | 1.0421 | 0.2506 | 0.0892 | 8.1858 |
| 2 | 13.729 | 52 | 1 | 0 | 34.6 | 0.0352 | 31.2 | 38.2 | 1.0616 | 2.1576 | 0.7536 | 8.1889 |
| 2 | 14.294 | 50 | 1 | 0 | 33.9 | 0.0352 | 30.5 | 37.5 | 1.0818 | 0.0406 | 0.0139 | 8.3844 |
| 2 | 14.353 | 49 | 1 | 0 | 33.2 | 0.0352 | 29.8 | 36.8 | 1.1024 | 0.3495 | 0.1173 | 8.4044 |
| 2 | 14.78 | 47 | 1 | 0 | 32.5 | 0.0351 | 29.1 | 36.1 | 1.1239 | 0.0687 | 0.0226 | 8.5462 |
| 2 | 15.645 | 43 | 1 | 0 | 31.7 | 0.0351 | 28.3 | 35.4 | 1.1474 | 0.1471 | 0.0472 | 8.8273 |
| 2 | 15.762 | 41 | 1 | 1 | 31 | 0.0351 | 27.6 | 34.6 | 1.1721 | 0.7716 | 0.242 | 8.8645 |
| 2 | 16.519 | 36 | 1 | 0 | 30.1 | 0.0352 | 26.7 | 33.7 | 1.2003 | 0.5122 | 0.1564 | 9.0989 |
| 2 | 16.542 | 35 | 1 | 0 | 29.3 | 0.0352 | 25.9 | 32.9 | 1.2293 | 1.2603 | 0.374 | 9.1058 |
| 2 | 16.717 | 33 | 1 | 0 | 28.4 | 0.0353 | 25 | 32 | 1.26 | 0.6034 | 0.1738 | 9.157 |
| 2 | 17.544 | 31 | 1 | 0 | 27.4 | 0.0353 | 24.1 | 31.1 | 1.2928 | 0.1361 | 0.038 | 9.3916 |
| 2 | 17.85 | 30 | 1 | 0 | 26.5 | 0.0353 | 23.2 | 30.2 | 1.3267 | 0.1108 | 0.0299 | 9.4756 |
| 2 | 18.532 | 27 | 1 | 0 | 25.6 | 0.0354 | 22.2 | 29.2 | 1.3645 | 0.0659 | 0.0172 | 9.6565 |
| 2 | 18.566 | 26 | 1 | 0 | 24.6 | 0.0354 | 21.2 | 28.3 | 1.4037 | 1.1536 | 0.289 | 9.6652 |
| 2 | 19.076 | 24 | 1 | 0 | 23.5 | 0.0354 | 20.2 | 27.3 | 1.4463 | 0.2782 | 0.0669 | 9.7905 |
| 2 | 19.168 | 23 | 1 | 0 | 22.5 | 0.0353 | 19.2 | 26.2 | 1.4907 | 0.4832 | 0.1113 | 9.8122 |
| 2 | 19.428 | 22 | 1 | 0 | 21.5 | 0.0352 | 18.2 | 25.2 | 1.5372 | 0.1789 | 0.0394 | 9.8708 |
| 2 | 19.536 | 21 | 1 | 0 | 20.5 | 0.035 | 17.2 | 24.2 | 1.586 | 0.4518 | 0.0948 | 9.894 |
| 2 | 19.942 | 19 | 1 | 0 | 19.4 | 0.0349 | 16.1 | 23.1 | 1.6401 | 0.1345 | 0.0268 | 9.9771 |
| 2 | 20.011 | 18 | 1 | 0 | 18.3 | 0.0346 | 15.1 | 22 | 1.6972 | 0.8284 | 0.1562 | 9.9905 |
| 2 | 20.246 | 17 | 1 | 0 | 17.2 | 0.0343 | 14.1 | 20.9 | 1.7579 | 0.258 | 0.0459 | 10.0335 |
| 2 | 20.774 | 16 | 1 | 0 | 16.2 | 0.0338 | 13.1 | 19.8 | 1.8224 | 0.1222 | 0.0204 | 10.1246 |
| 2 | 21.185 | 14 | 1 | 0 | 15 | 0.0334 | 12 | 18.7 | 1.8965 | 1.9502 | 0.3038 | 10.191 |
| 2 | 22.006 | 11 | 1 | 0 | 13.6 | 0.0332 | 10.7 | 17.3 | 1.9918 | 0.4604 | 0.0659 | 10.3142 |
| 2 | 23.654 | 10 | 1 | 0 | 12.3 | 0.0327 | 9.4 | 15.9 | 2.0972 | 0.0639 | 0.0083 | 10.5391 |
| 2 | 24.094 | 9 | 1 | 0 | 10.9 | 0.032 | 8.1 | 14.5 | 2.215 | 0.2677 | 0.031 | 10.5931 |
| 2 | 24.831 | 7 | 1 | 0 | 9.4 | 0.0313 | 6.7 | 13 | 2.3691 | 0.2631 | 0.0266 | 10.6736 |
| 2 | Total |  | 160 |  |  |  |  |  |  |  |  |  |
| 3 | 0.0003 | 478 | 4 | 1 | 99.2 | 0.0042 | 98.6 | 99.5 | 0.0084 | 33.6136 | 33.4728 | 0.0003 |
| 3 | 0.001 | 473 | 1 | 0 | 99 | 0.0047 | 98.4 | 99.3 | 0.0105 | 2.8219 | 2.7953 | 0.001 |
| 3 | 0.002 | 472 | 1 | 0 | 98.7 | 0.0051 | 98.1 | 99.2 | 0.0126 | 2.1209 | 2.0965 | 0.002 |
| 3 | 0.005 | 471 | 1 | 0 | 98.5 | 0.0055 | 97.9 | 99 | 0.0148 | 0.7085 | 0.6988 | 0.0049 |
| 3 | 0.014 | 470 | 1 | 0 | 98.3 | 0.0059 | 97.6 | 98.8 | 0.0169 | 0.2367 | 0.2329 | 0.0138 |
| 3 | 0.022 | 469 | 1 | 0 | 98.1 | 0.0062 | 97.4 | 98.6 | 0.019 | 0.2668 | 0.2621 | 0.0217 |
| 3 | 0.023 | 468 | 1 | 0 | 97.9 | 0.0066 | 97.1 | 98.5 | 0.0212 | 2.139 | 2.0965 | 0.0227 |
| 3 | 0.036 | 467 | 1 | 0 | 97.7 | 0.0069 | 96.9 | 98.3 | 0.0233 | 0.1649 | 0.1613 | 0.0354 |
| 3 | 0.037 | 466 | 1 | 0 | 97.5 | 0.0072 | 96.7 | 98.1 | 0.0255 | 2.1482 | 2.0965 | 0.0364 |
| 3 | 0.106 | 465 | 1 | 0 | 97.3 | 0.0075 | 96.4 | 97.9 | 0.0276 | 0.0312 | 0.0304 | 0.1036 |
| 3 | 0.109 | 464 | 1 | 0 | 97.1 | 0.0077 | 96.2 | 97.7 | 0.0298 | 0.7192 | 0.6988 | 0.1065 |
| 3 | 0.125 | 463 | 1 | 0 | 96.9 | 0.008 | 96 | 97.6 | 0.0319 | 0.1351 | 0.131 | 0.1221 |
| 3 | 0.136 | 462 | 1 | 0 | 96.6 | 0.0082 | 95.7 | 97.4 | 0.0341 | 0.197 | 0.1906 | 0.1327 |
| 3 | 0.164 | 461 | 1 | 0 | 96.4 | 0.0085 | 95.5 | 97.2 | 0.0363 | 0.0776 | 0.0749 | 0.1598 |
| 3 | 0.195 | 460 | 1 | 0 | 96.2 | 0.0087 | 95.3 | 97 | 0.0384 | 0.0702 | 0.0676 | 0.1897 |
| 3 | 0.211 | 459 | 1 | 0 | 96 | 0.009 | 95 | 96.8 | 0.0406 | 0.1363 | 0.131 | 0.2051 |
| 3 | 0.217 | 458 | 1 | 0 | 95.8 | 0.0092 | 94.8 | 96.6 | 0.0428 | 0.3643 | 0.3494 | 0.2108 |
| 3 | 0.23 | 457 | 1 | 0 | 95.6 | 0.0094 | 94.6 | 96.4 | 0.045 | 0.1685 | 0.1613 | 0.2233 |
| 3 | 0.258 | 455 | 1 | 0 | 95.4 | 0.0096 | 94.3 | 96.3 | 0.0472 | 0.0917 | 0.0875 | 0.2501 |
| 3 | 0.261 | 454 | 1 | 0 | 95.2 | 0.0098 | 94.1 | 96.1 | 0.0494 | 0.735 | 0.7004 | 0.2529 |
| 3 | 0.276 | 453 | 1 | 0 | 95 | 0.01 | 93.9 | 95.9 | 0.0516 | 0.1473 | 0.1401 | 0.2672 |
| 3 | 0.321 | 452 | 1 | 0 | 94.8 | 0.0102 | 93.6 | 95.7 | 0.0538 | 0.0492 | 0.0467 | 0.3099 |
| 3 | 0.493 | 450 | 1 | 0 | 94.5 | 0.0104 | 93.4 | 95.5 | 0.0561 | 0.0473 | 0.0448 | 0.4729 |
| 3 | 0.505 | 449 | 1 | 0 | 94.3 | 0.0106 | 93.2 | 95.3 | 0.0583 | 0.1858 | 0.1755 | 0.4843 |
| 3 | 0.534 | 448 | 1 | 0 | 94.1 | 0.0108 | 93 | 95.1 | 0.0605 | 0.0771 | 0.0726 | 0.5116 |
| 3 | 0.547 | 447 | 1 | 0 | 93.9 | 0.0109 | 92.7 | 94.9 | 0.0628 | 0.1723 | 0.162 | 0.5239 |
| 3 | 0.565 | 446 | 1 | 0 | 93.7 | 0.0111 | 92.5 | 94.7 | 0.065 | 0.1247 | 0.117 | 0.5408 |
| 3 | 0.575 | 445 | 1 | 0 | 93.5 | 0.0113 | 92.3 | 94.5 | 0.0673 | 0.225 | 0.2106 | 0.5501 |
| 3 | 0.629 | 443 | 1 | 0 | 93.3 | 0.0115 | 92 | 94.3 | 0.0695 | 0.1507 | 0.1407 | 0.6006 |
| 3 | 0.752 | 441 | 1 | 0 | 93.1 | 0.0116 | 91.8 | 94.1 | 0.0718 | 1.1351 | 1.0576 | 0.7154 |
| 3 | 0.769 | 440 | 1 | 0 | 92.9 | 0.0118 | 91.6 | 94 | 0.0741 | 0.1338 | 0.1244 | 0.7312 |
| 3 | 0.773 | 439 | 1 | 0 | 92.6 | 0.012 | 91.4 | 93.8 | 0.0763 | 0.5701 | 0.5288 | 0.7349 |
| 3 | 0.808 | 438 | 1 | 0 | 92.4 | 0.0121 | 91.1 | 93.6 | 0.0786 | 0.0653 | 0.0604 | 0.7673 |
| 3 | 0.934 | 436 | 1 | 0 | 92.2 | 0.0123 | 90.9 | 93.4 | 0.0809 | 0.0184 | 0.017 | 0.8838 |
| 3 | 1.018 | 434 | 1 | 0 | 92 | 0.0124 | 90.7 | 93.2 | 0.0832 | 0.0334 | 0.0308 | 0.9613 |
| 3 | 1.044 | 432 | 1 | 0 | 91.8 | 0.0126 | 90.5 | 93 | 0.0856 | 0.1159 | 0.1065 | 0.9852 |
| 3 | 1.067 | 431 | 2 | 0 | 91.4 | 0.0129 | 90 | 92.6 | 0.0902 | 0.2022 | 0.1852 | 1.0063 |
| 3 | 1.08 | 429 | 1 | 0 | 91.2 | 0.013 | 89.8 | 92.4 | 0.0925 | 0.1795 | 0.1638 | 1.0182 |
| 3 | 1.084 | 428 | 1 | 0 | 90.9 | 0.0132 | 89.5 | 92.2 | 0.0949 | 0.5848 | 0.5325 | 1.0218 |
| 3 | 1.175 | 424 | 1 | 0 | 90.7 | 0.0133 | 89.3 | 92 | 0.0972 | 0.1312 | 0.1192 | 1.1046 |
| 3 | 1.229 | 422 | 1 | 0 | 90.5 | 0.0135 | 89.1 | 91.8 | 0.0996 | 1.1862 | 1.075 | 1.1536 |
| 3 | 1.263 | 419 | 1 | 0 | 90.3 | 0.0136 | 88.9 | 91.6 | 0.102 | 0.3414 | 0.3086 | 1.1844 |
| 3 | 1.316 | 418 | 1 | 0 | 90.1 | 0.0137 | 88.6 | 91.4 | 0.1044 | 0.0452 | 0.0408 | 1.2322 |
| 3 | 1.33 | 417 | 1 | 0 | 89.9 | 0.0139 | 88.4 | 91.2 | 0.1068 | 0.1715 | 0.1543 | 1.2449 |
| 3 | 1.349 | 416 | 1 | 0 | 89.7 | 0.014 | 88.2 | 91 | 0.1092 | 0.1267 | 0.1137 | 1.2619 |
| 3 | 1.376 | 414 | 1 | 0 | 89.4 | 0.0141 | 87.9 | 90.8 | 0.1116 | 0.1511 | 0.1353 | 1.2861 |
| 3 | 1.512 | 412 | 1 | 0 | 89.2 | 0.0143 | 87.7 | 90.6 | 0.114 | 0.0293 | 0.0262 | 1.4078 |
| 3 | 1.522 | 411 | 1 | 0 | 89 | 0.0144 | 87.5 | 90.4 | 0.1165 | 0.2436 | 0.2171 | 1.4167 |
| 3 | 1.53 | 410 | 1 | 0 | 88.8 | 0.0145 | 87.3 | 90.2 | 0.1189 | 0.3053 | 0.2714 | 1.4238 |
| 3 | 1.559 | 408 | 1 | 0 | 88.6 | 0.0146 | 87 | 90 | 0.1214 | 0.1753 | 0.1554 | 1.4496 |
| 3 | 1.696 | 402 | 1 | 0 | 88.3 | 0.0148 | 86.8 | 89.7 | 0.1239 | 0.1557 | 0.1377 | 1.5709 |
| 3 | 1.743 | 400 | 1 | 0 | 88.1 | 0.0149 | 86.6 | 89.5 | 0.1264 | 0.2503 | 0.2209 | 1.6124 |
| 3 | 1.812 | 397 | 1 | 0 | 87.9 | 0.015 | 86.3 | 89.3 | 0.1289 | 0.3153 | 0.2775 | 1.6732 |
| 3 | 1.866 | 394 | 1 | 0 | 87.7 | 0.0152 | 86.1 | 89.1 | 0.1314 | 0.0605 | 0.0531 | 1.7207 |
| 3 | 1.93 | 391 | 1 | 0 | 87.5 | 0.0153 | 85.8 | 88.9 | 0.134 | 0.0732 | 0.0641 | 1.7768 |
| 3 | 1.938 | 390 | 1 | 0 | 87.2 | 0.0154 | 85.6 | 88.7 | 0.1366 | 0.3209 | 0.2803 | 1.7838 |
| 3 | 2.008 | 389 | 1 | 0 | 87 | 0.0155 | 85.4 | 88.5 | 0.1391 | 0.0368 | 0.032 | 1.8449 |
| 3 | 2.205 | 387 | 1 | 0 | 86.8 | 0.0157 | 85.1 | 88.3 | 0.1417 | 0.0214 | 0.0186 | 2.0163 |
| 3 | 2.237 | 386 | 1 | 0 | 86.6 | 0.0158 | 84.9 | 88.1 | 0.1443 | 0.0811 | 0.0703 | 2.0441 |
| 3 | 2.3 | 385 | 1 | 0 | 86.3 | 0.0159 | 84.7 | 87.8 | 0.1469 | 0.0413 | 0.0357 | 2.0986 |
| 3 | 2.484 | 384 | 1 | 0 | 86.1 | 0.016 | 84.4 | 87.6 | 0.1495 | 0.0142 | 0.0122 | 2.2575 |
| 3 | 2.489 | 382 | 1 | 0 | 85.9 | 0.0161 | 84.2 | 87.4 | 0.1522 | 1.3106 | 1.1271 | 2.2618 |
| 3 | 2.565 | 379 | 1 | 0 | 85.7 | 0.0162 | 84 | 87.2 | 0.1548 | 0.1391 | 0.1193 | 2.327 |
| 3 | 2.571 | 378 | 2 | 0 | 85.2 | 0.0165 | 83.5 | 86.8 | 0.1601 | 0.8842 | 0.7554 | 2.3322 |
| 3 | 2.58 | 376 | 1 | 0 | 85 | 0.0166 | 83.2 | 86.6 | 0.1628 | 0.2959 | 0.2518 | 2.3398 |
| 3 | 2.714 | 375 | 1 | 0 | 84.8 | 0.0167 | 83 | 86.3 | 0.1654 | 0.0199 | 0.0169 | 2.4537 |
| 3 | 2.744 | 374 | 1 | 0 | 84.5 | 0.0168 | 82.8 | 86.1 | 0.1681 | 0.0892 | 0.0755 | 2.4791 |
| 3 | 2.79 | 373 | 1 | 0 | 84.3 | 0.0169 | 82.5 | 85.9 | 0.1708 | 0.0584 | 0.0493 | 2.518 |
| 3 | 2.81 | 371 | 1 | 0 | 84.1 | 0.017 | 82.3 | 85.7 | 0.1735 | 0.1687 | 0.142 | 2.5349 |
| 3 | 2.852 | 369 | 1 | 0 | 83.8 | 0.0171 | 82.1 | 85.5 | 0.1762 | 0.1357 | 0.1139 | 2.5702 |
| 3 | 3.103 | 363 | 1 | 0 | 83.6 | 0.0172 | 81.8 | 85.3 | 0.179 | 0.0951 | 0.0796 | 2.7806 |
| 3 | 3.111 | 362 | 1 | 0 | 83.4 | 0.0173 | 81.6 | 85 | 0.1817 | 0.3458 | 0.2887 | 2.7873 |
| 3 | 3.15 | 361 | 1 | 0 | 83.2 | 0.0174 | 81.3 | 84.8 | 0.1845 | 0.0711 | 0.0592 | 2.8199 |
| 3 | 3.213 | 359 | 1 | 0 | 82.9 | 0.0175 | 81.1 | 84.6 | 0.1873 | 0.0536 | 0.0445 | 2.8722 |
| 3 | 3.316 | 357 | 1 | 0 | 82.7 | 0.0176 | 80.9 | 84.4 | 0.1901 | 0.0623 | 0.0516 | 2.9576 |
| 3 | 3.318 | 356 | 1 | 0 | 82.5 | 0.0177 | 80.6 | 84.2 | 0.1929 | 1.4065 | 1.1613 | 2.9593 |
| 3 | 3.356 | 354 | 1 | 1 | 82.2 | 0.0178 | 80.4 | 83.9 | 0.1957 | 0.3536 | 0.2912 | 2.9906 |
| 3 | 3.522 | 352 | 1 | 0 | 82 | 0.018 | 80.1 | 83.7 | 0.1986 | 0.0171 | 0.0141 | 3.1271 |
| 3 | 3.709 | 348 | 1 | 0 | 81.8 | 0.0181 | 79.9 | 83.5 | 0.2015 | 0.0626 | 0.0512 | 3.2804 |
| 3 | 3.725 | 347 | 1 | 0 | 81.5 | 0.0182 | 79.6 | 83.3 | 0.2044 | 0.1804 | 0.1473 | 3.2935 |
| 3 | 3.755 | 346 | 1 | 0 | 81.3 | 0.0183 | 79.4 | 83 | 0.2072 | 0.0965 | 0.0785 | 3.318 |
| 3 | 3.844 | 345 | 1 | 0 | 81 | 0.0184 | 79.1 | 82.8 | 0.2101 | 0.0326 | 0.0265 | 3.3903 |
| 3 | 3.915 | 343 | 1 | 0 | 80.8 | 0.0185 | 78.9 | 82.6 | 0.2131 | 0.0512 | 0.0415 | 3.4479 |
| 3 | 4.027 | 342 | 1 | 0 | 80.6 | 0.0185 | 78.7 | 82.4 | 0.216 | 0.0261 | 0.0211 | 3.5384 |
| 3 | 4.082 | 341 | 1 | 0 | 80.3 | 0.0186 | 78.4 | 82.1 | 0.2189 | 0.0534 | 0.043 | 3.5827 |
| 3 | 4.096 | 340 | 1 | 0 | 80.1 | 0.0187 | 78.2 | 81.9 | 0.2219 | 0.2104 | 0.1688 | 3.5939 |
| 3 | 4.114 | 338 | 1 | 0 | 79.9 | 0.0188 | 77.9 | 81.7 | 0.2248 | 0.5926 | 0.474 | 3.6083 |
| 3 | 4.116 | 337 | 1 | 0 | 79.6 | 0.0189 | 77.7 | 81.5 | 0.2278 | 1.4859 | 1.1849 | 3.6099 |
| 3 | 4.163 | 335 | 1 | 0 | 79.4 | 0.019 | 77.4 | 81.2 | 0.2308 | 0.083 | 0.066 | 3.6474 |
| 3 | 4.189 | 334 | 1 | 0 | 79.2 | 0.0191 | 77.2 | 81 | 0.2338 | 0.1153 | 0.0914 | 3.668 |
| 3 | 4.403 | 331 | 1 | 0 | 78.9 | 0.0192 | 76.9 | 80.8 | 0.2368 | 0.2751 | 0.2174 | 3.8374 |
| 3 | 4.411 | 329 | 1 | 0 | 78.7 | 0.0193 | 76.7 | 80.5 | 0.2399 | 0.4349 | 0.3427 | 3.8437 |
| 3 | 4.424 | 328 | 1 | 0 | 78.4 | 0.0194 | 76.4 | 80.3 | 0.2429 | 0.2349 | 0.1845 | 3.8539 |
| 3 | 4.473 | 326 | 1 | 0 | 78.2 | 0.0195 | 76.2 | 80.1 | 0.246 | 0.0768 | 0.0601 | 3.8924 |
| 3 | 4.601 | 324 | 1 | 0 | 78 | 0.0196 | 75.9 | 79.8 | 0.2491 | 0.2378 | 0.1856 | 3.9925 |
| 3 | 4.622 | 323 | 1 | 0 | 77.7 | 0.0196 | 75.7 | 79.6 | 0.2522 | 0.1477 | 0.1149 | 4.0088 |
| 3 | 4.624 | 322 | 1 | 0 | 77.5 | 0.0197 | 75.4 | 79.4 | 0.2553 | 1.5552 | 1.2067 | 4.0104 |
| 3 | 5.012 | 318 | 1 | 0 | 77.2 | 0.0198 | 75.2 | 79.1 | 0.2584 | 0.0097 | 0.0075 | 4.311 |
| 3 | 5.032 | 317 | 1 | 0 | 77 | 0.0199 | 74.9 | 78.9 | 0.2616 | 0.158 | 0.1218 | 4.3264 |
| 3 | 5.057 | 316 | 1 | 0 | 76.7 | 0.02 | 74.7 | 78.7 | 0.2648 | 0.1268 | 0.0974 | 4.3456 |
| 3 | 5.089 | 313 | 1 | 0 | 76.5 | 0.0201 | 74.4 | 78.4 | 0.268 | 0.4 | 0.3065 | 4.3702 |
| 3 | 5.161 | 312 | 1 | 0 | 76.2 | 0.0202 | 74.2 | 78.2 | 0.2712 | 0.0446 | 0.0341 | 4.4253 |
| 3 | 5.178 | 311 | 1 | 0 | 76 | 0.0202 | 73.9 | 78 | 0.2744 | 0.1894 | 0.1442 | 4.4382 |
| 3 | 5.285 | 308 | 1 | 0 | 75.8 | 0.0203 | 73.7 | 77.7 | 0.2777 | 0.271 | 0.2056 | 4.5196 |
| 3 | 5.402 | 303 | 1 | 0 | 75.5 | 0.0204 | 73.4 | 77.5 | 0.281 | 1.6529 | 1.2501 | 4.6082 |
| 3 | 5.586 | 298 | 1 | 0 | 75.3 | 0.0205 | 73.1 | 77.2 | 0.2843 | 0.3361 | 0.2534 | 4.7471 |
| 3 | 5.655 | 295 | 1 | 0 | 75 | 0.0206 | 72.9 | 77 | 0.2877 | 0.8489 | 0.6377 | 4.799 |
| 3 | 5.728 | 294 | 1 | 0 | 74.7 | 0.0207 | 72.6 | 76.8 | 0.2911 | 0.0467 | 0.0349 | 4.8538 |
| 3 | 5.974 | 289 | 1 | 0 | 74.5 | 0.0208 | 72.4 | 76.5 | 0.2946 | 0.3466 | 0.2586 | 5.0377 |
| 3 | 6.007 | 287 | 1 | 0 | 74.2 | 0.0209 | 72.1 | 76.3 | 0.2981 | 0.1396 | 0.1038 | 5.0622 |
| 3 | 6.333 | 281 | 1 | 0 | 74 | 0.021 | 71.8 | 76 | 0.3017 | 0.1114 | 0.0825 | 5.3042 |
| 3 | 6.336 | 280 | 1 | 0 | 73.7 | 0.021 | 71.5 | 75.7 | 0.3052 | 1.1926 | 0.8805 | 5.3064 |
| 3 | 6.344 | 279 | 1 | 0 | 73.4 | 0.0211 | 71.3 | 75.5 | 0.3088 | 0.4488 | 0.3302 | 5.3123 |
| 3 | 6.362 | 278 | 1 | 0 | 73.2 | 0.0212 | 71 | 75.2 | 0.3124 | 0.2002 | 0.1467 | 5.3255 |
| 3 | 6.4 | 276 | 1 | 0 | 72.9 | 0.0213 | 70.7 | 75 | 0.3161 | 0.165 | 0.1205 | 5.3533 |
| 3 | 6.575 | 275 | 1 | 0 | 72.6 | 0.0214 | 70.4 | 74.7 | 0.3197 | 0.0208 | 0.0151 | 5.4809 |
| 3 | 6.594 | 274 | 1 | 0 | 72.4 | 0.0215 | 70.2 | 74.5 | 0.3234 | 0.1924 | 0.1395 | 5.4947 |
| 3 | 6.66 | 273 | 1 | 0 | 72.1 | 0.0216 | 69.9 | 74.2 | 0.327 | 0.0556 | 0.0402 | 5.5425 |
| 3 | 6.684 | 270 | 1 | 0 | 71.8 | 0.0217 | 69.6 | 74 | 0.3307 | 0.6184 | 0.4451 | 5.5598 |
| 3 | 6.695 | 269 | 1 | 0 | 71.6 | 0.0217 | 69.3 | 73.7 | 0.3345 | 0.3386 | 0.2428 | 5.5677 |
| 3 | 6.742 | 267 | 1 | 0 | 71.3 | 0.0218 | 69.1 | 73.4 | 0.3382 | 0.1173 | 0.0838 | 5.6013 |
| 3 | 6.772 | 266 | 1 | 0 | 71 | 0.0219 | 68.8 | 73.2 | 0.342 | 0.1255 | 0.0894 | 5.6227 |
| 3 | 6.903 | 264 | 1 | 0 | 70.8 | 0.022 | 68.5 | 72.9 | 0.3458 | 0.0584 | 0.0414 | 5.7158 |
| 3 | 6.97 | 262 | 1 | 0 | 70.5 | 0.0221 | 68.2 | 72.7 | 0.3496 | 0.0598 | 0.0422 | 5.7632 |
| 3 | 7.061 | 259 | 1 | 0 | 70.2 | 0.0221 | 68 | 72.4 | 0.3535 | 0.1334 | 0.0939 | 5.8274 |
| 3 | 7.124 | 258 | 1 | 0 | 70 | 0.0222 | 67.7 | 72.1 | 0.3573 | 0.0616 | 0.0432 | 5.8716 |
| 3 | 7.175 | 255 | 1 | 0 | 69.7 | 0.0223 | 67.4 | 71.9 | 0.3613 | 0.1191 | 0.0831 | 5.9073 |
| 3 | 7.252 | 254 | 1 | 0 | 69.4 | 0.0224 | 67.1 | 71.6 | 0.3652 | 0.0512 | 0.0356 | 5.9609 |
| 3 | 7.419 | 251 | 1 | 0 | 69.1 | 0.0225 | 66.8 | 71.3 | 0.3692 | 0.1597 | 0.1106 | 6.0768 |
| 3 | 7.51 | 249 | 1 | 0 | 68.9 | 0.0226 | 66.6 | 71.1 | 0.3732 | 0.0473 | 0.0327 | 6.1397 |
| 3 | 7.814 | 244 | 1 | 0 | 68.6 | 0.0226 | 66.3 | 70.8 | 0.3773 | 0.0442 | 0.0303 | 6.349 |
| 3 | 7.839 | 243 | 1 | 0 | 68.3 | 0.0227 | 66 | 70.5 | 0.3815 | 0.1649 | 0.1129 | 6.3662 |
| 3 | 7.906 | 242 | 1 | 0 | 68 | 0.0228 | 65.7 | 70.2 | 0.3856 | 0.0618 | 0.0421 | 6.4119 |
| 3 | 7.965 | 240 | 1 | 0 | 67.7 | 0.0229 | 65.4 | 70 | 0.3898 | 0.2784 | 0.1889 | 6.4521 |
| 3 | 8.223 | 234 | 1 | 1 | 67.4 | 0.023 | 65.1 | 69.7 | 0.3941 | 0.0481 | 0.0325 | 6.6268 |
| 3 | 8.358 | 231 | 1 | 0 | 67.1 | 0.0231 | 64.8 | 69.4 | 0.3984 | 0.0452 | 0.0304 | 6.7178 |
| 3 | 8.412 | 230 | 1 | 0 | 66.8 | 0.0231 | 64.5 | 69.1 | 0.4028 | 0.0807 | 0.0541 | 6.7541 |
| 3 | 8.545 | 228 | 1 | 0 | 66.6 | 0.0232 | 64.2 | 68.8 | 0.4072 | 0.3663 | 0.2443 | 6.843 |
| 3 | 8.767 | 225 | 1 | 0 | 66.3 | 0.0233 | 63.9 | 68.5 | 0.4116 | 0.0518 | 0.0344 | 6.9907 |
| 3 | 8.779 | 224 | 1 | 0 | 66 | 0.0234 | 63.6 | 68.3 | 0.4161 | 0.3729 | 0.2465 | 6.9987 |
| 3 | 9.291 | 219 | 1 | 0 | 65.7 | 0.0235 | 63.3 | 68 | 0.4207 | 0.0193 | 0.0127 | 7.3364 |
| 3 | 9.342 | 218 | 1 | 0 | 65.4 | 0.0236 | 63 | 67.7 | 0.4253 | 0.0902 | 0.0591 | 7.3699 |
| 3 | 9.344 | 217 | 1 | 0 | 65.1 | 0.0236 | 62.7 | 67.4 | 0.4299 | 2.3095 | 1.506 | 7.3712 |
| 3 | 9.496 | 214 | 1 | 0 | 64.8 | 0.0237 | 62.3 | 67.1 | 0.4346 | 0.2129 | 0.1382 | 7.4701 |
| 3 | 9.51 | 213 | 1 | 0 | 64.5 | 0.0238 | 62 | 66.8 | 0.4393 | 0.3361 | 0.2172 | 7.4791 |
| 3 | 9.547 | 212 | 1 | 0 | 64.1 | 0.0239 | 61.7 | 66.5 | 0.444 | 0.1278 | 0.0822 | 7.503 |
| 3 | 9.941 | 208 | 1 | 0 | 63.8 | 0.024 | 61.4 | 66.2 | 0.4488 | 0.8032 | 0.514 | 7.7557 |
| 3 | 9.946 | 207 | 1 | 0 | 63.5 | 0.0241 | 61.1 | 65.9 | 0.4537 | 0.9685 | 0.6168 | 7.7589 |
| 3 | 10.101 | 204 | 1 | 0 | 63.2 | 0.0241 | 60.8 | 65.6 | 0.4586 | 0.1489 | 0.0944 | 7.8574 |
| 3 | 10.157 | 203 | 1 | 0 | 62.9 | 0.0242 | 60.5 | 65.3 | 0.4635 | 0.0882 | 0.0556 | 7.8928 |
| 3 | 10.261 | 201 | 1 | 0 | 62.6 | 0.0243 | 60.1 | 65 | 0.4685 | 0.1247 | 0.0782 | 7.9582 |
| 3 | 10.306 | 200 | 1 | 0 | 62.3 | 0.0244 | 59.8 | 64.7 | 0.4735 | 0.1114 | 0.0695 | 7.9864 |
| 3 | 10.366 | 199 | 1 | 0 | 62 | 0.0245 | 59.5 | 64.4 | 0.4786 | 0.084 | 0.0522 | 8.0238 |
| 3 | 10.556 | 195 | 1 | 0 | 61.7 | 0.0245 | 59.2 | 64.1 | 0.4837 | 0.0336 | 0.0208 | 8.1415 |
| 3 | 10.572 | 194 | 1 | 0 | 61.3 | 0.0246 | 58.8 | 63.8 | 0.4889 | 0.323 | 0.1986 | 8.1514 |
| 3 | 10.596 | 192 | 1 | 0 | 61 | 0.0247 | 58.5 | 63.5 | 0.4941 | 0.5222 | 0.3194 | 8.1661 |
| 3 | 10.626 | 191 | 1 | 0 | 60.7 | 0.0248 | 58.2 | 63.1 | 0.4993 | 0.175 | 0.1065 | 8.1844 |
| 3 | 10.755 | 190 | 1 | 0 | 60.4 | 0.0248 | 57.9 | 62.8 | 0.5046 | 0.0409 | 0.0248 | 8.2627 |
| 3 | 11.06 | 187 | 1 | 0 | 60.1 | 0.0249 | 57.5 | 62.5 | 0.51 | 0.0583 | 0.0351 | 8.4468 |
| 3 | 11.12 | 185 | 2 | 0 | 59.4 | 0.0251 | 56.9 | 61.9 | 0.5208 | 0.1907 | 0.1139 | 8.4828 |
| 3 | 11.329 | 182 | 1 | 0 | 59.1 | 0.0251 | 56.5 | 61.6 | 0.5264 | 0.1413 | 0.0837 | 8.607 |
| 3 | 11.523 | 179 | 1 | 0 | 58.7 | 0.0252 | 56.2 | 61.2 | 0.532 | 0.0667 | 0.0393 | 8.7216 |
| 3 | 11.756 | 178 | 1 | 0 | 58.4 | 0.0253 | 55.9 | 60.9 | 0.5376 | 0.0242 | 0.0142 | 8.8585 |
| 3 | 11.856 | 177 | 1 | 0 | 58.1 | 0.0254 | 55.5 | 60.6 | 0.5433 | 0.0567 | 0.033 | 8.9169 |
| 3 | 12.189 | 173 | 1 | 0 | 57.7 | 0.0254 | 55.2 | 60.3 | 0.549 | 0.341 | 0.1975 | 9.1103 |
| 3 | 12.204 | 172 | 1 | 0 | 57.4 | 0.0255 | 54.8 | 59.9 | 0.5549 | 0.3887 | 0.2238 | 9.119 |
| 3 | 12.212 | 171 | 1 | 0 | 57.1 | 0.0256 | 54.5 | 59.6 | 0.5607 | 0.7331 | 0.4197 | 9.1236 |
| 3 | 12.378 | 168 | 1 | 0 | 56.7 | 0.0257 | 54.2 | 59.3 | 0.5667 | 0.7463 | 0.4247 | 9.2183 |
| 3 | 12.559 | 165 | 1 | 0 | 56.4 | 0.0257 | 53.8 | 58.9 | 0.5728 | 0.0411 | 0.0232 | 9.321 |
| 3 | 12.722 | 161 | 1 | 0 | 56 | 0.0258 | 53.4 | 58.6 | 0.579 | 0.0445 | 0.025 | 9.4129 |
| 3 | 12.891 | 159 | 1 | 0 | 55.7 | 0.0259 | 53.1 | 58.3 | 0.5853 | 0.6309 | 0.3525 | 9.5077 |
| 3 | 12.933 | 157 | 1 | 0 | 55.3 | 0.026 | 52.7 | 57.9 | 0.5917 | 0.3759 | 0.2087 | 9.5311 |
| 3 | 13.028 | 156 | 1 | 0 | 55 | 0.026 | 52.4 | 57.6 | 0.5982 | 0.0677 | 0.0373 | 9.5836 |
| 3 | 13.083 | 154 | 1 | 0 | 54.6 | 0.0261 | 52 | 57.2 | 0.6047 | 0.5922 | 0.3246 | 9.6139 |
| 3 | 13.146 | 152 | 1 | 0 | 54.3 | 0.0262 | 51.6 | 56.9 | 0.6113 | 0.132 | 0.0719 | 9.6483 |
| 3 | 13.29 | 150 | 1 | 0 | 53.9 | 0.0263 | 51.3 | 56.5 | 0.618 | 2.2297 | 1.2059 | 9.7264 |
| 3 | 13.453 | 149 | 1 | 0 | 53.5 | 0.0263 | 50.9 | 56.2 | 0.6247 | 0.0413 | 0.0222 | 9.8143 |
| 3 | 13.668 | 147 | 1 | 0 | 53.2 | 0.0264 | 50.5 | 55.8 | 0.6315 | 0.0484 | 0.0258 | 9.9294 |
| 3 | 13.752 | 144 | 1 | 0 | 52.8 | 0.0265 | 50.2 | 55.4 | 0.6385 | 0.5361 | 0.2841 | 9.9741 |
| 3 | 13.837 | 142 | 1 | 0 | 52.4 | 0.0266 | 49.8 | 55.1 | 0.6456 | 0.1504 | 0.0791 | 10.019 |
| 3 | 13.852 | 141 | 1 | 0 | 52.1 | 0.0266 | 49.4 | 54.7 | 0.6527 | 0.4745 | 0.2479 | 10.0268 |
| 3 | 14.214 | 139 | 1 | 0 | 51.7 | 0.0267 | 49 | 54.4 | 0.6599 | 0.0708 | 0.0367 | 10.2153 |
| 3 | 14.278 | 138 | 1 | 0 | 51.3 | 0.0268 | 48.6 | 54 | 0.6672 | 0.1136 | 0.0585 | 10.2484 |
| 3 | 14.531 | 135 | 1 | 0 | 50.9 | 0.0268 | 48.3 | 53.6 | 0.6746 | 0.1078 | 0.0551 | 10.3782 |
| 3 | 14.863 | 132 | 1 | 0 | 50.6 | 0.0269 | 47.9 | 53.2 | 0.6822 | 0.0528 | 0.0268 | 10.5473 |
| 3 | 15.877 | 125 | 1 | 0 | 50.1 | 0.027 | 47.4 | 52.8 | 0.6902 | 0.0599 | 0.0302 | 11.0599 |
| 3 | 16.013 | 123 | 1 | 0 | 49.7 | 0.0271 | 47 | 52.4 | 0.6984 | 4.0817 | 2.0384 | 11.1281 |
| 3 | 16.444 | 119 | 1 | 0 | 49.3 | 0.0272 | 46.6 | 52 | 0.7068 | 0.3516 | 0.1742 | 11.3425 |
| 3 | 16.578 | 117 | 1 | 0 | 48.9 | 0.0273 | 46.2 | 51.6 | 0.7154 | 0.5049 | 0.248 | 11.4086 |
| 3 | 16.621 | 116 | 1 | 0 | 48.5 | 0.0274 | 45.7 | 51.2 | 0.7241 | 0.2014 | 0.098 | 11.4296 |
| 3 | 16.75 | 114 | 1 | 0 | 48.1 | 0.0275 | 45.3 | 50.8 | 0.7329 | 0.0816 | 0.0394 | 11.4921 |
| 3 | 17.036 | 107 | 1 | 0 | 47.6 | 0.0276 | 44.9 | 50.4 | 0.7423 | 0.2184 | 0.1044 | 11.6295 |
| 3 | 17.349 | 105 | 1 | 0 | 47.1 | 0.0277 | 44.4 | 49.9 | 0.7519 | 0.0324 | 0.0154 | 11.7785 |
| 3 | 17.49 | 104 | 1 | 0 | 46.7 | 0.0278 | 43.9 | 49.5 | 0.7615 | 0.0685 | 0.0322 | 11.845 |
| 3 | 17.819 | 103 | 1 | 0 | 46.2 | 0.0279 | 43.5 | 49 | 0.7713 | 0.0297 | 0.0138 | 11.9987 |
| 3 | 18.012 | 100 | 1 | 0 | 45.8 | 0.028 | 43 | 48.6 | 0.7813 | 0.0798 | 0.0367 | 12.0879 |
| 3 | 18.543 | 95 | 1 | 0 | 45.3 | 0.0281 | 42.5 | 48.1 | 0.7919 | 0.4409 | 0.2008 | 12.331 |
| 3 | 18.551 | 94 | 1 | 0 | 44.8 | 0.0282 | 42 | 47.7 | 0.8026 | 1.3369 | 0.6024 | 12.3346 |
| 3 | 19.146 | 88 | 1 | 0 | 44.3 | 0.0284 | 41.5 | 47.2 | 0.814 | 0.0517 | 0.023 | 12.6013 |
| 3 | 19.39 | 86 | 1 | 0 | 43.8 | 0.0285 | 41 | 46.7 | 0.8257 | 0.1136 | 0.05 | 12.7094 |
| 3 | 19.738 | 82 | 1 | 0 | 43.3 | 0.0286 | 40.4 | 46.1 | 0.838 | 0.1169 | 0.0509 | 12.8618 |
| 3 | 21.012 | 74 | 1 | 0 | 42.7 | 0.0288 | 39.8 | 45.6 | 0.8516 | 0.0437 | 0.0188 | 13.4129 |
| 3 | 21.026 | 73 | 1 | 0 | 42.1 | 0.029 | 39.2 | 45 | 0.8654 | 0.9852 | 0.4175 | 13.4189 |
| 3 | 21.228 | 72 | 1 | 0 | 41.5 | 0.0292 | 38.6 | 44.5 | 0.8794 | 0.0692 | 0.0289 | 13.5039 |
| 3 | 21.557 | 70 | 1 | 0 | 40.9 | 0.0294 | 38 | 43.9 | 0.8938 | 2.8777 | 1.1858 | 13.6404 |
| 3 | 21.696 | 69 | 1 | 0 | 40.3 | 0.0296 | 37.4 | 43.3 | 0.9084 | 0.105 | 0.0427 | 13.6973 |
| 3 | 22.418 | 65 | 1 | 0 | 39.7 | 0.0298 | 36.8 | 42.7 | 0.9239 | 0.1157 | 0.0463 | 13.9884 |
| 3 | 23.578 | 55 | 1 | 0 | 39 | 0.0301 | 36 | 42 | 0.9422 | 1.3107 | 0.5156 | 14.4489 |
| 3 | 24.181 | 54 | 1 | 0 | 38.3 | 0.0304 | 35.3 | 41.3 | 0.9609 | 0.031 | 0.012 | 14.6839 |
| 3 | 24.208 | 53 | 1 | 0 | 37.5 | 0.0307 | 34.5 | 40.6 | 0.98 | 0.7055 | 0.2673 | 14.6942 |
| 3 | 24.686 | 50 | 1 | 0 | 36.8 | 0.031 | 33.7 | 39.9 | 1.0002 | 0.5942 | 0.2208 | 14.8736 |
| 3 | 24.712 | 48 | 1 | 0 | 36 | 0.0313 | 33 | 39.2 | 1.0212 | 1.1696 | 0.4257 | 14.8832 |
| 3 | 26.513 | 21 | 1 | 0 | 34.3 | 0.0342 | 31 | 37.8 | 1.07 | 0.2515 | 0.0884 | 15.5319 |
| 3 | Total |  | 219 |  |  |  |  |  |  |  |  |  |

Table 11: Life table by lvef_grp

Code

``` r
knitr::kable(.counts, row.names = FALSE, digits = 2)
```

| stratum |   n | n_events | n_censored | max_fup |
|:--------|----:|---------:|-----------:|--------:|
| 0       | 557 |      250 |        307 |   34.60 |
| 1       | 243 |      195 |         48 |   30.88 |

Table 12: Patients, events and end of follow-up by hx_chf

Code

``` r
knitr::kable(.at, row.names = FALSE, digits = 4)
```

| stratum | horizon |    time | n_risk | survival | cl_lower | cl_upper |
|:--------|:--------|--------:|-------:|---------:|---------:|---------:|
| 0       | 0.08214 |  0.0821 |    540 |     97.1 |     96.3 |     97.8 |
| 0       | 0.5     |  0.5000 |    525 |     95.0 |     93.9 |     95.8 |
| 0       | 1       |  1.0000 |    508 |     93.0 |     91.8 |     94.0 |
| 0       | 2       |  2.0000 |    455 |     87.4 |     85.9 |     88.7 |
| 0       | 3       |  3.0000 |    421 |     83.7 |     82.0 |     85.2 |
| 0       | 4       |  4.0000 |    395 |     80.4 |     78.6 |     82.1 |
| 0       | 5       |  5.0000 |    366 |     77.3 |     75.5 |     79.1 |
| 0       | 6       |  6.0000 |    333 |     75.0 |     73.0 |     76.9 |
| 0       | 7       |  7.0000 |    302 |     71.3 |     69.2 |     73.3 |
| 0       | 8       |  8.0000 |    279 |     68.9 |     66.8 |     71.0 |
| 0       | 9       |  9.0000 |    253 |     66.6 |     64.4 |     68.7 |
| 0       | 10      | 10.0000 |    234 |     64.2 |     61.9 |     66.4 |
| 1       | 0.08214 |  0.0821 |    234 |     96.3 |     94.9 |     97.3 |
| 1       | 0.5     |  0.5000 |    224 |     92.2 |     90.3 |     93.7 |
| 1       | 1       |  1.0000 |    211 |     88.5 |     86.2 |     90.4 |
| 1       | 2       |  2.0000 |    183 |     78.3 |     75.5 |     80.8 |
| 1       | 3       |  3.0000 |    165 |     70.6 |     67.5 |     73.4 |
| 1       | 4       |  4.0000 |    146 |     63.3 |     60.1 |     66.4 |
| 1       | 5       |  5.0000 |    129 |     56.7 |     53.4 |     59.9 |
| 1       | 6       |  6.0000 |    117 |     51.9 |     48.6 |     55.1 |
| 1       | 7       |  7.0000 |    103 |     46.9 |     43.6 |     50.2 |
| 1       | 8       |  8.0000 |     94 |     43.7 |     40.4 |     47.0 |
| 1       | 9       |  9.0000 |     86 |     40.4 |     37.2 |     43.7 |
| 1       | 10      | 10.0000 |     73 |     37.0 |     33.8 |     40.3 |

Table 13: Survival (%) and patients at risk at the reporting horizons,
by hx_chf

Code

``` r
knitr::kable(.tests, row.names = FALSE, digits = 4)
```

| test      |   chisq |  df | p_value |
|:----------|--------:|----:|:--------|
| Log-rank  | 73.0062 |   1 | \<.001  |
| Wilcoxon  | 50.8178 |   1 | \<.001  |
| -2Log(LR) | 71.4348 |   1 | \<.001  |

Table 14: Tests of equal survival across hx_chf

Code

``` r
knitr::kable(.rows, row.names = FALSE, align = attr(.rows, "align"))
```

| stratum | time | n_risk | n_event | n_censor | survival | std_err | cl_lower | cl_upper | cumhaz | hazard | density | life |
|:---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | 0.0003 | 557 | 5 | 1 | 99.1 | 0.004 | 98.6 | 99.4 | 0.009 | 36.0688 | 35.9066 | 0.0003 |
| 0 | 0.001 | 551 | 1 | 0 | 98.9 | 0.0044 | 98.4 | 99.3 | 0.0108 | 2.422 | 2.3981 | 0.001 |
| 0 | 0.002 | 550 | 2 | 0 | 98.6 | 0.005 | 98 | 99 | 0.0145 | 3.643 | 3.5972 | 0.002 |
| 0 | 0.005 | 548 | 1 | 0 | 98.4 | 0.0053 | 97.8 | 98.8 | 0.0163 | 0.6088 | 0.5995 | 0.0049 |
| 0 | 0.014 | 547 | 1 | 0 | 98.2 | 0.0056 | 97.5 | 98.7 | 0.0181 | 0.2033 | 0.1998 | 0.0138 |
| 0 | 0.017 | 546 | 1 | 0 | 98 | 0.0059 | 97.3 | 98.5 | 0.02 | 0.6111 | 0.5995 | 0.0167 |
| 0 | 0.023 | 545 | 1 | 0 | 97.8 | 0.0062 | 97.1 | 98.4 | 0.0218 | 0.3061 | 0.2998 | 0.0226 |
| 0 | 0.029 | 544 | 1 | 0 | 97.7 | 0.0064 | 96.9 | 98.2 | 0.0236 | 0.3067 | 0.2998 | 0.0285 |
| 0 | 0.036 | 543 | 1 | 0 | 97.5 | 0.0066 | 96.7 | 98.1 | 0.0255 | 0.2633 | 0.2569 | 0.0353 |
| 0 | 0.037 | 542 | 1 | 0 | 97.3 | 0.0069 | 96.5 | 97.9 | 0.0273 | 1.8467 | 1.7986 | 0.0363 |
| 0 | 0.057 | 541 | 1 | 0 | 97.1 | 0.0071 | 96.3 | 97.8 | 0.0292 | 0.0925 | 0.0899 | 0.0558 |
| 0 | 0.106 | 540 | 1 | 0 | 96.9 | 0.0073 | 96.1 | 97.6 | 0.031 | 0.0378 | 0.0367 | 0.1034 |
| 0 | 0.164 | 538 | 1 | 0 | 96.8 | 0.0075 | 95.9 | 97.4 | 0.0329 | 0.038 | 0.0368 | 0.1596 |
| 0 | 0.195 | 537 | 1 | 0 | 96.6 | 0.0077 | 95.7 | 97.3 | 0.0348 | 0.0601 | 0.0581 | 0.1896 |
| 0 | 0.211 | 536 | 1 | 0 | 96.4 | 0.0079 | 95.5 | 97.1 | 0.0366 | 0.1167 | 0.1126 | 0.205 |
| 0 | 0.217 | 535 | 1 | 0 | 96.2 | 0.0081 | 95.3 | 97 | 0.0385 | 0.3118 | 0.3003 | 0.2108 |
| 0 | 0.23 | 534 | 1 | 0 | 96 | 0.0083 | 95.1 | 96.8 | 0.0404 | 0.1442 | 0.1386 | 0.2233 |
| 0 | 0.251 | 532 | 1 | 0 | 95.9 | 0.0084 | 94.9 | 96.6 | 0.0423 | 0.1107 | 0.1062 | 0.2435 |
| 0 | 0.258 | 531 | 1 | 0 | 95.7 | 0.0086 | 94.7 | 96.5 | 0.0441 | 0.2693 | 0.2579 | 0.2502 |
| 0 | 0.261 | 530 | 1 | 0 | 95.5 | 0.0088 | 94.5 | 96.3 | 0.046 | 0.6295 | 0.6018 | 0.2531 |
| 0 | 0.276 | 529 | 1 | 0 | 95.3 | 0.009 | 94.3 | 96.1 | 0.0479 | 0.1261 | 0.1204 | 0.2674 |
| 0 | 0.321 | 528 | 1 | 0 | 95.1 | 0.0091 | 94.1 | 96 | 0.0498 | 0.0421 | 0.0401 | 0.3103 |
| 0 | 0.493 | 526 | 1 | 0 | 95 | 0.0093 | 93.9 | 95.8 | 0.0517 | 0.0405 | 0.0385 | 0.4739 |
| 0 | 0.505 | 525 | 1 | 0 | 94.8 | 0.0094 | 93.7 | 95.6 | 0.0536 | 0.1589 | 0.1507 | 0.4853 |
| 0 | 0.534 | 523 | 1 | 0 | 94.6 | 0.0096 | 93.6 | 95.5 | 0.0555 | 0.0736 | 0.0697 | 0.5128 |
| 0 | 0.547 | 522 | 1 | 0 | 94.4 | 0.0097 | 93.4 | 95.3 | 0.0575 | 0.1475 | 0.1394 | 0.5251 |
| 0 | 0.565 | 521 | 1 | 0 | 94.2 | 0.0099 | 93.2 | 95.1 | 0.0594 | 0.1067 | 0.1007 | 0.5421 |
| 0 | 0.575 | 520 | 1 | 0 | 94.1 | 0.01 | 93 | 95 | 0.0613 | 0.1925 | 0.1812 | 0.5515 |
| 0 | 0.629 | 517 | 1 | 0 | 93.9 | 0.0102 | 92.8 | 94.8 | 0.0632 | 0.1291 | 0.1213 | 0.6023 |
| 0 | 0.752 | 515 | 1 | 0 | 93.7 | 0.0103 | 92.6 | 94.6 | 0.0652 | 0.9718 | 0.9114 | 0.7178 |
| 0 | 0.769 | 514 | 1 | 0 | 93.5 | 0.0105 | 92.4 | 94.5 | 0.0671 | 0.1146 | 0.1072 | 0.7337 |
| 0 | 0.773 | 513 | 1 | 0 | 93.3 | 0.0106 | 92.2 | 94.3 | 0.0691 | 0.4878 | 0.4557 | 0.7375 |
| 0 | 0.792 | 512 | 1 | 0 | 93.1 | 0.0107 | 92 | 94.1 | 0.071 | 0.1029 | 0.0959 | 0.7552 |
| 0 | 0.895 | 510 | 1 | 0 | 93 | 0.0109 | 91.8 | 94 | 0.073 | 0.0228 | 0.0212 | 0.8511 |
| 0 | 1.018 | 508 | 1 | 0 | 92.8 | 0.011 | 91.6 | 93.8 | 0.075 | 0.0286 | 0.0265 | 0.9655 |
| 0 | 1.024 | 507 | 1 | 1 | 92.6 | 0.0111 | 91.4 | 93.6 | 0.0769 | 0.3291 | 0.305 | 0.971 |
| 0 | 1.044 | 505 | 1 | 0 | 92.4 | 0.0113 | 91.2 | 93.5 | 0.0789 | 0.0991 | 0.0917 | 0.9895 |
| 0 | 1.067 | 504 | 2 | 0 | 92 | 0.0115 | 90.8 | 93.1 | 0.0829 | 0.1729 | 0.1594 | 1.0108 |
| 0 | 1.08 | 502 | 1 | 0 | 91.9 | 0.0116 | 90.6 | 93 | 0.0849 | 0.1534 | 0.141 | 1.0228 |
| 0 | 1.147 | 499 | 1 | 0 | 91.7 | 0.0118 | 90.4 | 92.8 | 0.0869 | 0.0478 | 0.0438 | 1.0843 |
| 0 | 1.175 | 497 | 1 | 0 | 91.5 | 0.0119 | 90.2 | 92.6 | 0.0889 | 0.1119 | 0.1025 | 1.11 |
| 0 | 1.316 | 493 | 1 | 0 | 91.3 | 0.012 | 90 | 92.4 | 0.0909 | 0.0338 | 0.0309 | 1.239 |
| 0 | 1.33 | 492 | 1 | 0 | 91.1 | 0.0121 | 89.8 | 92.3 | 0.093 | 0.1453 | 0.1326 | 1.2518 |
| 0 | 1.338 | 491 | 1 | 0 | 90.9 | 0.0122 | 89.6 | 92.1 | 0.095 | 0.2548 | 0.232 | 1.2591 |
| 0 | 1.349 | 490 | 1 | 0 | 90.7 | 0.0123 | 89.4 | 91.9 | 0.0971 | 0.1857 | 0.1687 | 1.2691 |
| 0 | 1.376 | 488 | 1 | 0 | 90.6 | 0.0125 | 89.2 | 91.7 | 0.0991 | 0.1282 | 0.1162 | 1.2936 |
| 0 | 1.472 | 486 | 1 | 0 | 90.4 | 0.0126 | 89 | 91.6 | 0.1012 | 0.0479 | 0.0433 | 1.3805 |
| 0 | 1.512 | 485 | 1 | 0 | 90.2 | 0.0127 | 88.8 | 91.4 | 0.1032 | 0.0516 | 0.0466 | 1.4167 |
| 0 | 1.522 | 484 | 1 | 0 | 90 | 0.0128 | 88.7 | 91.2 | 0.1053 | 0.2068 | 0.1863 | 1.4257 |
| 0 | 1.551 | 482 | 1 | 0 | 89.8 | 0.0129 | 88.5 | 91 | 0.1074 | 0.3461 | 0.3112 | 1.4518 |
| 0 | 1.559 | 481 | 1 | 0 | 89.6 | 0.013 | 88.3 | 90.9 | 0.1095 | 0.2601 | 0.2334 | 1.459 |
| 0 | 1.656 | 476 | 1 | 0 | 89.4 | 0.0131 | 88.1 | 90.7 | 0.1116 | 0.1912 | 0.1712 | 1.5459 |
| 0 | 1.686 | 475 | 1 | 0 | 89.3 | 0.0132 | 87.9 | 90.5 | 0.1137 | 0.0702 | 0.0628 | 1.5727 |
| 0 | 1.696 | 474 | 1 | 0 | 89.1 | 0.0133 | 87.7 | 90.3 | 0.1158 | 0.2112 | 0.1883 | 1.5817 |
| 0 | 1.743 | 472 | 1 | 0 | 88.9 | 0.0134 | 87.5 | 90.2 | 0.1179 | 0.2121 | 0.1887 | 1.6235 |
| 0 | 1.785 | 470 | 1 | 0 | 88.7 | 0.0135 | 87.3 | 90 | 0.12 | 0.0592 | 0.0525 | 1.6609 |
| 0 | 1.8 | 469 | 1 | 0 | 88.5 | 0.0136 | 87.1 | 89.8 | 0.1222 | 0.1423 | 0.1261 | 1.6742 |
| 0 | 1.849 | 464 | 1 | 0 | 88.3 | 0.0137 | 86.9 | 89.6 | 0.1243 | 0.2157 | 0.1907 | 1.7175 |
| 0 | 1.866 | 463 | 1 | 0 | 88.1 | 0.0138 | 86.7 | 89.4 | 0.1265 | 0.1272 | 0.1122 | 1.7325 |
| 0 | 1.912 | 460 | 1 | 0 | 87.9 | 0.0139 | 86.5 | 89.3 | 0.1287 | 0.128 | 0.1127 | 1.7731 |
| 0 | 1.92 | 459 | 1 | 0 | 87.7 | 0.014 | 86.3 | 89.1 | 0.1308 | 0.2726 | 0.2395 | 1.7801 |
| 0 | 1.93 | 458 | 1 | 0 | 87.5 | 0.0141 | 86.1 | 88.9 | 0.133 | 0.2186 | 0.1916 | 1.7889 |
| 0 | 1.938 | 457 | 1 | 0 | 87.4 | 0.0142 | 85.9 | 88.7 | 0.1352 | 0.2738 | 0.2395 | 1.7959 |
| 0 | 2.097 | 454 | 1 | 0 | 87.2 | 0.0143 | 85.7 | 88.5 | 0.1374 | 0.1696 | 0.148 | 1.9348 |
| 0 | 2.1 | 453 | 1 | 0 | 87 | 0.0144 | 85.5 | 88.3 | 0.1396 | 0.7366 | 0.6413 | 1.9374 |
| 0 | 2.107 | 451 | 1 | 0 | 86.8 | 0.0145 | 85.3 | 88.2 | 0.1419 | 0.5549 | 0.4821 | 1.9435 |
| 0 | 2.205 | 450 | 1 | 0 | 86.6 | 0.0146 | 85 | 88 | 0.1441 | 0.0227 | 0.0197 | 2.0285 |
| 0 | 2.221 | 449 | 1 | 0 | 86.4 | 0.0147 | 84.8 | 87.8 | 0.1463 | 0.1394 | 0.1205 | 2.0424 |
| 0 | 2.3 | 446 | 1 | 0 | 86.2 | 0.0148 | 84.6 | 87.6 | 0.1486 | 0.0898 | 0.0775 | 2.1106 |
| 0 | 2.332 | 445 | 1 | 0 | 86 | 0.0149 | 84.4 | 87.4 | 0.1508 | 0.0703 | 0.0605 | 2.1382 |
| 0 | 2.484 | 444 | 1 | 0 | 85.8 | 0.015 | 84.2 | 87.2 | 0.1531 | 0.0148 | 0.0127 | 2.2689 |
| 0 | 2.503 | 442 | 1 | 0 | 85.6 | 0.0151 | 84 | 87.1 | 0.1553 | 0.1416 | 0.1213 | 2.2852 |
| 0 | 2.565 | 439 | 1 | 0 | 85.4 | 0.0152 | 83.8 | 86.9 | 0.1576 | 0.12 | 0.1026 | 2.3383 |
| 0 | 2.567 | 438 | 1 | 0 | 85.2 | 0.0153 | 83.6 | 86.7 | 0.1599 | 1.1429 | 0.9751 | 2.34 |
| 0 | 2.571 | 437 | 1 | 0 | 85 | 0.0154 | 83.4 | 86.5 | 0.1622 | 0.5727 | 0.4875 | 2.3434 |
| 0 | 2.58 | 436 | 1 | 0 | 84.8 | 0.0155 | 83.2 | 86.3 | 0.1645 | 0.2551 | 0.2167 | 2.3511 |
| 0 | 2.666 | 434 | 1 | 0 | 84.6 | 0.0155 | 83 | 86.1 | 0.1668 | 0.0961 | 0.0814 | 2.424 |
| 0 | 2.682 | 433 | 1 | 0 | 84.4 | 0.0156 | 82.8 | 85.9 | 0.1691 | 0.1445 | 0.1222 | 2.4376 |
| 0 | 2.714 | 432 | 1 | 0 | 84.2 | 0.0157 | 82.6 | 85.8 | 0.1714 | 0.0724 | 0.0611 | 2.4646 |
| 0 | 2.727 | 431 | 1 | 0 | 84.1 | 0.0158 | 82.4 | 85.6 | 0.1737 | 0.1787 | 0.1504 | 2.4755 |
| 0 | 2.81 | 429 | 1 | 0 | 83.9 | 0.0159 | 82.2 | 85.4 | 0.1761 | 0.1459 | 0.1225 | 2.5453 |
| 0 | 2.852 | 427 | 1 | 0 | 83.7 | 0.016 | 82 | 85.2 | 0.1784 | 0.1172 | 0.0982 | 2.5805 |
| 0 | 3.103 | 420 | 1 | 0 | 83.5 | 0.0161 | 81.8 | 85 | 0.1808 | 0.0822 | 0.0687 | 2.7905 |
| 0 | 3.111 | 418 | 1 | 0 | 83.3 | 0.0161 | 81.6 | 84.8 | 0.1832 | 0.3992 | 0.3328 | 2.7972 |
| 0 | 3.15 | 417 | 1 | 0 | 83.1 | 0.0162 | 81.4 | 84.6 | 0.1856 | 0.0616 | 0.0512 | 2.8297 |
| 0 | 3.213 | 415 | 1 | 0 | 82.9 | 0.0163 | 81.2 | 84.4 | 0.188 | 0.0464 | 0.0385 | 2.882 |
| 0 | 3.285 | 413 | 1 | 0 | 82.7 | 0.0164 | 81 | 84.2 | 0.1904 | 0.1732 | 0.1433 | 2.9416 |
| 0 | 3.308 | 412 | 1 | 0 | 82.5 | 0.0165 | 80.8 | 84 | 0.1929 | 0.1057 | 0.0872 | 2.9607 |
| 0 | 3.356 | 410 | 1 | 1 | 82.3 | 0.0166 | 80.5 | 83.9 | 0.1953 | 0.3053 | 0.2514 | 3.0002 |
| 0 | 3.359 | 408 | 1 | 0 | 82.1 | 0.0166 | 80.3 | 83.7 | 0.1978 | 0.818 | 0.672 | 3.0027 |
| 0 | 3.426 | 407 | 1 | 0 | 81.9 | 0.0167 | 80.1 | 83.5 | 0.2002 | 0.0367 | 0.0301 | 3.0577 |
| 0 | 3.522 | 406 | 1 | 0 | 81.7 | 0.0168 | 79.9 | 83.3 | 0.2027 | 0.0257 | 0.021 | 3.1363 |
| 0 | 3.575 | 403 | 1 | 0 | 81.5 | 0.0169 | 79.7 | 83.1 | 0.2052 | 0.207 | 0.1688 | 3.1795 |
| 0 | 3.623 | 402 | 1 | 0 | 81.2 | 0.017 | 79.5 | 82.9 | 0.2077 | 0.0519 | 0.0422 | 3.2186 |
| 0 | 3.725 | 399 | 1 | 0 | 81 | 0.017 | 79.3 | 82.7 | 0.2102 | 0.0405 | 0.0328 | 3.3015 |
| 0 | 3.755 | 398 | 1 | 0 | 80.8 | 0.0171 | 79.1 | 82.5 | 0.2127 | 0.0839 | 0.0679 | 3.3258 |
| 0 | 3.803 | 397 | 1 | 0 | 80.6 | 0.0172 | 78.9 | 82.3 | 0.2152 | 0.0525 | 0.0424 | 3.3646 |
| 0 | 3.915 | 396 | 1 | 0 | 80.4 | 0.0173 | 78.6 | 82.1 | 0.2177 | 0.0226 | 0.0182 | 3.4549 |
| 0 | 4.027 | 395 | 1 | 0 | 80.2 | 0.0173 | 78.4 | 81.9 | 0.2203 | 0.0226 | 0.0182 | 3.545 |
| 0 | 4.082 | 394 | 1 | 0 | 80 | 0.0174 | 78.2 | 81.7 | 0.2228 | 0.0462 | 0.037 | 3.5891 |
| 0 | 4.096 | 393 | 1 | 0 | 79.8 | 0.0175 | 78 | 81.5 | 0.2254 | 0.182 | 0.1454 | 3.6004 |
| 0 | 4.114 | 391 | 1 | 0 | 79.6 | 0.0176 | 77.8 | 81.3 | 0.2279 | 0.5122 | 0.4083 | 3.6147 |
| 0 | 4.138 | 389 | 1 | 0 | 79.4 | 0.0176 | 77.6 | 81.1 | 0.2305 | 0.234 | 0.1861 | 3.6338 |
| 0 | 4.163 | 388 | 1 | 0 | 79.2 | 0.0177 | 77.4 | 80.9 | 0.2331 | 0.1032 | 0.0819 | 3.6537 |
| 0 | 4.189 | 387 | 1 | 0 | 79 | 0.0178 | 77.2 | 80.7 | 0.2357 | 0.0995 | 0.0787 | 3.6743 |
| 0 | 4.403 | 382 | 1 | 0 | 78.8 | 0.0179 | 77 | 80.5 | 0.2383 | 0.2383 | 0.188 | 3.8433 |
| 0 | 4.411 | 381 | 1 | 0 | 78.6 | 0.0179 | 76.7 | 80.3 | 0.2409 | 0.3285 | 0.2585 | 3.8497 |
| 0 | 4.424 | 380 | 1 | 0 | 78.4 | 0.018 | 76.5 | 80.1 | 0.2436 | 0.2027 | 0.1591 | 3.8599 |
| 0 | 4.473 | 378 | 1 | 0 | 78.2 | 0.0181 | 76.3 | 79.9 | 0.2462 | 0.0662 | 0.0518 | 3.8983 |
| 0 | 4.546 | 377 | 1 | 0 | 78 | 0.0181 | 76.1 | 79.7 | 0.2489 | 0.0364 | 0.0284 | 3.9553 |
| 0 | 4.601 | 375 | 1 | 0 | 77.8 | 0.0182 | 75.9 | 79.5 | 0.2515 | 0.2054 | 0.1599 | 3.9982 |
| 0 | 4.622 | 374 | 1 | 0 | 77.6 | 0.0183 | 75.7 | 79.3 | 0.2542 | 0.1275 | 0.099 | 4.0146 |
| 0 | 4.624 | 373 | 1 | 0 | 77.3 | 0.0184 | 75.5 | 79.1 | 0.2569 | 1.3423 | 1.0396 | 4.0161 |
| 0 | 5.012 | 366 | 1 | 0 | 77.1 | 0.0184 | 75.2 | 78.9 | 0.2596 | 0.0434 | 0.0335 | 4.3162 |
| 0 | 5.032 | 365 | 1 | 0 | 76.9 | 0.0185 | 75 | 78.7 | 0.2624 | 0.1372 | 0.1057 | 4.3316 |
| 0 | 5.057 | 364 | 1 | 0 | 76.7 | 0.0186 | 74.8 | 78.5 | 0.2651 | 0.11 | 0.0845 | 4.3509 |
| 0 | 5.093 | 361 | 1 | 0 | 76.5 | 0.0186 | 74.6 | 78.3 | 0.2679 | 0.2312 | 0.1771 | 4.3785 |
| 0 | 5.153 | 360 | 1 | 0 | 76.3 | 0.0187 | 74.4 | 78.1 | 0.2707 | 0.0464 | 0.0354 | 4.4244 |
| 0 | 5.178 | 359 | 1 | 0 | 76.1 | 0.0188 | 74.1 | 77.9 | 0.2735 | 0.1116 | 0.085 | 4.4435 |
| 0 | 5.245 | 357 | 1 | 0 | 75.9 | 0.0188 | 73.9 | 77.7 | 0.2763 | 0.0779 | 0.0592 | 4.4944 |
| 0 | 5.285 | 355 | 1 | 0 | 75.6 | 0.0189 | 73.7 | 77.5 | 0.2791 | 0.2351 | 0.1781 | 4.5248 |
| 0 | 5.402 | 349 | 1 | 0 | 75.4 | 0.019 | 73.5 | 77.3 | 0.282 | 1.4347 | 1.0838 | 4.6133 |
| 0 | 5.655 | 342 | 1 | 0 | 75.2 | 0.0191 | 73.3 | 77.1 | 0.2849 | 0.7321 | 0.5514 | 4.8041 |
| 0 | 5.728 | 341 | 1 | 0 | 75 | 0.0191 | 73 | 76.9 | 0.2878 | 0.0402 | 0.0302 | 4.859 |
| 0 | 6.007 | 332 | 1 | 0 | 74.8 | 0.0192 | 72.8 | 76.6 | 0.2908 | 1.5083 | 1.1294 | 5.0682 |
| 0 | 6.071 | 331 | 1 | 0 | 74.5 | 0.0193 | 72.6 | 76.4 | 0.2939 | 0.0473 | 0.0353 | 5.1161 |
| 0 | 6.099 | 330 | 1 | 0 | 74.3 | 0.0193 | 72.3 | 76.2 | 0.2969 | 0.1084 | 0.0807 | 5.137 |
| 0 | 6.166 | 327 | 1 | 0 | 74.1 | 0.0194 | 72.1 | 76 | 0.3 | 0.1276 | 0.0947 | 5.1867 |
| 0 | 6.3 | 324 | 1 | 0 | 73.9 | 0.0195 | 71.9 | 75.8 | 0.3031 | 0.7728 | 0.5716 | 5.286 |
| 0 | 6.333 | 322 | 1 | 0 | 73.6 | 0.0196 | 71.6 | 75.5 | 0.3062 | 0.0972 | 0.0717 | 5.3104 |
| 0 | 6.336 | 321 | 1 | 0 | 73.4 | 0.0196 | 71.4 | 75.3 | 0.3093 | 1.04 | 0.7646 | 5.3126 |
| 0 | 6.344 | 320 | 1 | 0 | 73.2 | 0.0197 | 71.2 | 75.1 | 0.3124 | 0.3912 | 0.2867 | 5.3185 |
| 0 | 6.4 | 317 | 1 | 0 | 72.9 | 0.0198 | 70.9 | 74.9 | 0.3156 | 0.3949 | 0.2885 | 5.3594 |
| 0 | 6.575 | 315 | 1 | 0 | 72.7 | 0.0199 | 70.7 | 74.6 | 0.3188 | 0.1674 | 0.1219 | 5.4871 |
| 0 | 6.594 | 314 | 1 | 0 | 72.5 | 0.0199 | 70.4 | 74.4 | 0.3219 | 0.1679 | 0.1219 | 5.5009 |
| 0 | 6.66 | 313 | 1 | 0 | 72.2 | 0.02 | 70.2 | 74.2 | 0.3251 | 0.0485 | 0.0351 | 5.5487 |
| 0 | 6.695 | 311 | 1 | 0 | 72 | 0.0201 | 70 | 74 | 0.3284 | 0.1894 | 0.1366 | 5.574 |
| 0 | 6.772 | 309 | 1 | 0 | 71.8 | 0.0201 | 69.7 | 73.7 | 0.3316 | 0.0523 | 0.0376 | 5.6295 |
| 0 | 6.921 | 306 | 1 | 0 | 71.5 | 0.0202 | 69.5 | 73.5 | 0.3349 | 0.2182 | 0.1564 | 5.7364 |
| 0 | 6.97 | 305 | 1 | 0 | 71.3 | 0.0203 | 69.2 | 73.3 | 0.3382 | 0.067 | 0.0479 | 5.7715 |
| 0 | 7.061 | 301 | 1 | 0 | 71.1 | 0.0204 | 69 | 73.1 | 0.3415 | 0.1148 | 0.0817 | 5.8364 |
| 0 | 7.124 | 300 | 1 | 0 | 70.8 | 0.0204 | 68.8 | 72.8 | 0.3448 | 0.053 | 0.0376 | 5.8811 |
| 0 | 7.175 | 297 | 1 | 0 | 70.6 | 0.0205 | 68.5 | 72.6 | 0.3482 | 0.1022 | 0.0723 | 5.9173 |
| 0 | 7.252 | 296 | 1 | 0 | 70.4 | 0.0206 | 68.3 | 72.4 | 0.3516 | 0.0439 | 0.031 | 5.9716 |
| 0 | 7.419 | 293 | 1 | 0 | 70.1 | 0.0206 | 68 | 72.1 | 0.355 | 0.1368 | 0.0961 | 6.0891 |
| 0 | 7.51 | 291 | 1 | 0 | 69.9 | 0.0207 | 67.8 | 71.9 | 0.3584 | 0.0405 | 0.0283 | 6.1529 |
| 0 | 7.635 | 290 | 1 | 0 | 69.6 | 0.0208 | 67.5 | 71.7 | 0.3619 | 0.0276 | 0.0193 | 6.2403 |
| 0 | 7.815 | 284 | 1 | 0 | 69.4 | 0.0208 | 67.3 | 71.4 | 0.3654 | 0.0375 | 0.0261 | 6.3656 |
| 0 | 7.839 | 283 | 1 | 0 | 69.1 | 0.0209 | 67 | 71.2 | 0.369 | 0.1475 | 0.1022 | 6.3823 |
| 0 | 7.965 | 281 | 1 | 0 | 68.9 | 0.021 | 66.8 | 71 | 0.3725 | 0.2377 | 0.164 | 6.4694 |
| 0 | 8.139 | 274 | 1 | 0 | 68.6 | 0.0211 | 66.5 | 70.7 | 0.3762 | 0.7313 | 0.5029 | 6.5893 |
| 0 | 8.223 | 272 | 1 | 1 | 68.4 | 0.0211 | 66.2 | 70.5 | 0.3799 | 0.3069 | 0.2103 | 6.6469 |
| 0 | 8.358 | 269 | 1 | 0 | 68.1 | 0.0212 | 66 | 70.2 | 0.3836 | 0.0388 | 0.0265 | 6.7393 |
| 0 | 8.486 | 267 | 1 | 0 | 67.9 | 0.0213 | 65.7 | 70 | 0.3874 | 0.0596 | 0.0405 | 6.8265 |
| 0 | 8.487 | 266 | 1 | 0 | 67.6 | 0.0213 | 65.5 | 69.7 | 0.3911 | 3.7665 | 2.5521 | 6.8272 |
| 0 | 8.527 | 265 | 1 | 0 | 67.4 | 0.0214 | 65.2 | 69.5 | 0.3949 | 0.0945 | 0.0638 | 6.8542 |
| 0 | 8.545 | 263 | 1 | 0 | 67.1 | 0.0215 | 64.9 | 69.2 | 0.3987 | 0.3175 | 0.2135 | 6.8663 |
| 0 | 8.767 | 258 | 1 | 0 | 66.9 | 0.0216 | 64.7 | 69 | 0.4026 | 0.0452 | 0.0302 | 7.0153 |
| 0 | 8.779 | 257 | 1 | 0 | 66.6 | 0.0216 | 64.4 | 68.7 | 0.4065 | 0.3249 | 0.2168 | 7.0234 |
| 0 | 9.153 | 251 | 1 | 0 | 66.3 | 0.0217 | 64.1 | 68.5 | 0.4105 | 0.0403 | 0.0268 | 7.2724 |
| 0 | 9.291 | 249 | 1 | 0 | 66.1 | 0.0218 | 63.9 | 68.2 | 0.4145 | 0.0322 | 0.0213 | 7.364 |
| 0 | 9.344 | 247 | 1 | 0 | 65.8 | 0.0219 | 63.6 | 68 | 0.4186 | 0.2028 | 0.1337 | 7.399 |
| 0 | 9.489 | 245 | 1 | 0 | 65.5 | 0.0219 | 63.3 | 67.7 | 0.4227 | 0.2727 | 0.179 | 7.4944 |
| 0 | 9.544 | 244 | 1 | 0 | 65.3 | 0.022 | 63 | 67.4 | 0.4268 | 0.0747 | 0.0488 | 7.5304 |
| 0 | 9.547 | 243 | 1 | 0 | 65 | 0.0221 | 62.8 | 67.2 | 0.4309 | 1.3746 | 0.8952 | 7.5324 |
| 0 | 9.669 | 240 | 1 | 0 | 64.7 | 0.0222 | 62.5 | 66.9 | 0.4351 | 0.5965 | 0.3869 | 7.6117 |
| 0 | 9.881 | 238 | 1 | 0 | 64.5 | 0.0222 | 62.2 | 66.6 | 0.4393 | 0.0217 | 0.014 | 7.7489 |
| 0 | 9.941 | 236 | 1 | 0 | 64.2 | 0.0223 | 61.9 | 66.4 | 0.4435 | 0.7077 | 0.4552 | 7.7876 |
| 0 | 10.157 | 231 | 1 | 0 | 63.9 | 0.0224 | 61.6 | 66.1 | 0.4479 | 0.0487 | 0.0312 | 7.9262 |
| 0 | 10.261 | 230 | 1 | 0 | 63.6 | 0.0225 | 61.3 | 65.8 | 0.4522 | 0.0419 | 0.0267 | 7.9927 |
| 0 | 10.306 | 229 | 1 | 0 | 63.3 | 0.0225 | 61.1 | 65.6 | 0.4566 | 0.0973 | 0.0617 | 8.0213 |
| 0 | 10.366 | 228 | 1 | 0 | 63.1 | 0.0226 | 60.8 | 65.3 | 0.461 | 0.0733 | 0.0463 | 8.0593 |
| 0 | 10.556 | 223 | 1 | 0 | 62.8 | 0.0227 | 60.5 | 65 | 0.4655 | 0.0713 | 0.0449 | 8.1791 |
| 0 | 10.572 | 222 | 1 | 0 | 62.5 | 0.0228 | 60.2 | 64.7 | 0.47 | 0.2822 | 0.1768 | 8.1892 |
| 0 | 10.596 | 220 | 1 | 0 | 62.2 | 0.0228 | 59.9 | 64.5 | 0.4745 | 0.4556 | 0.2841 | 8.2042 |
| 0 | 10.626 | 219 | 1 | 0 | 61.9 | 0.0229 | 59.6 | 64.2 | 0.4791 | 0.1526 | 0.0947 | 8.2228 |
| 0 | 10.755 | 218 | 1 | 0 | 61.6 | 0.023 | 59.3 | 63.9 | 0.4837 | 0.0356 | 0.022 | 8.3027 |
| 0 | 10.992 | 215 | 1 | 0 | 61.4 | 0.023 | 59 | 63.6 | 0.4884 | 0.1943 | 0.1195 | 8.4488 |
| 0 | 11.06 | 214 | 1 | 0 | 61.1 | 0.0231 | 58.7 | 63.4 | 0.4931 | 0.0689 | 0.0422 | 8.4906 |
| 0 | 11.12 | 212 | 1 | 0 | 60.8 | 0.0232 | 58.4 | 63.1 | 0.4978 | 0.0829 | 0.0505 | 8.5272 |
| 0 | 11.217 | 211 | 1 | 0 | 60.5 | 0.0232 | 58.2 | 62.8 | 0.5025 | 0.049 | 0.0297 | 8.5862 |
| 0 | 11.329 | 209 | 1 | 0 | 60.2 | 0.0233 | 57.9 | 62.5 | 0.5073 | 0.123 | 0.0742 | 8.6539 |
| 0 | 11.331 | 208 | 1 | 0 | 59.9 | 0.0234 | 57.6 | 62.2 | 0.5122 | 2.4096 | 1.4473 | 8.6551 |
| 0 | 11.425 | 206 | 1 | 0 | 59.6 | 0.0235 | 57.3 | 62 | 0.517 | 0.1738 | 0.1039 | 8.7115 |
| 0 | 11.756 | 202 | 1 | 0 | 59.3 | 0.0235 | 57 | 61.7 | 0.522 | 0.0335 | 0.0199 | 8.9088 |
| 0 | 11.856 | 201 | 1 | 0 | 59 | 0.0236 | 56.7 | 61.4 | 0.527 | 0.0499 | 0.0295 | 8.9682 |
| 0 | 12.189 | 197 | 1 | 0 | 58.7 | 0.0237 | 56.4 | 61.1 | 0.5321 | 0.2994 | 0.1763 | 9.1648 |
| 0 | 12.204 | 196 | 1 | 0 | 58.4 | 0.0237 | 56 | 60.8 | 0.5372 | 0.341 | 0.1998 | 9.1736 |
| 0 | 12.232 | 195 | 1 | 0 | 58.1 | 0.0238 | 55.7 | 60.5 | 0.5423 | 0.1836 | 0.107 | 9.1899 |
| 0 | 12.434 | 189 | 1 | 0 | 57.8 | 0.0239 | 55.4 | 60.2 | 0.5476 | 0.2307 | 0.1337 | 9.3074 |
| 0 | 12.559 | 188 | 1 | 0 | 57.5 | 0.0239 | 55.1 | 59.9 | 0.553 | 0.0427 | 0.0246 | 9.3797 |
| 0 | 12.608 | 184 | 1 | 0 | 57.2 | 0.024 | 54.8 | 59.6 | 0.5584 | 0.2096 | 0.1202 | 9.4078 |
| 0 | 12.722 | 183 | 1 | 0 | 56.9 | 0.0241 | 54.5 | 59.3 | 0.5639 | 0.0481 | 0.0274 | 9.4731 |
| 0 | 12.977 | 178 | 1 | 0 | 56.6 | 0.0242 | 54.1 | 59 | 0.5695 | 0.128 | 0.0726 | 9.6182 |
| 0 | 13.083 | 176 | 1 | 0 | 56.3 | 0.0242 | 53.8 | 58.7 | 0.5752 | 0.518 | 0.2922 | 9.6781 |
| 0 | 13.29 | 173 | 1 | 0 | 55.9 | 0.0243 | 53.5 | 58.3 | 0.581 | 1.9324 | 1.084 | 9.7946 |
| 0 | 13.432 | 172 | 1 | 0 | 55.6 | 0.0244 | 53.2 | 58 | 0.5869 | 0.0411 | 0.0229 | 9.874 |
| 0 | 13.53 | 170 | 1 | 0 | 55.3 | 0.0245 | 52.8 | 57.7 | 0.5928 | 1.9666 | 1.0903 | 9.9285 |
| 0 | 13.566 | 169 | 1 | 0 | 55 | 0.0245 | 52.5 | 57.4 | 0.5987 | 0.1649 | 0.0909 | 9.9484 |
| 0 | 13.644 | 168 | 1 | 0 | 54.6 | 0.0246 | 52.2 | 57.1 | 0.6047 | 0.0765 | 0.0419 | 9.9913 |
| 0 | 13.668 | 167 | 1 | 0 | 54.3 | 0.0247 | 51.8 | 56.8 | 0.6107 | 0.2503 | 0.1363 | 10.0044 |
| 0 | 13.72 | 165 | 1 | 0 | 54 | 0.0247 | 51.5 | 56.4 | 0.6167 | 0.2643 | 0.1431 | 10.0326 |
| 0 | 13.729 | 164 | 1 | 0 | 53.6 | 0.0248 | 51.2 | 56.1 | 0.6229 | 0.6796 | 0.3657 | 10.0375 |
| 0 | 13.752 | 162 | 1 | 0 | 53.3 | 0.0249 | 50.8 | 55.8 | 0.6291 | 0.4763 | 0.2547 | 10.0498 |
| 0 | 13.837 | 159 | 1 | 0 | 53 | 0.025 | 50.5 | 55.5 | 0.6354 | 0.1539 | 0.0818 | 10.0951 |
| 0 | 13.852 | 158 | 1 | 0 | 52.6 | 0.025 | 50.1 | 55.1 | 0.6417 | 0.4233 | 0.2235 | 10.1031 |
| 0 | 14.214 | 156 | 1 | 0 | 52.3 | 0.0251 | 49.8 | 54.8 | 0.6481 | 0.063 | 0.0331 | 10.2936 |
| 0 | 14.278 | 155 | 1 | 0 | 52 | 0.0251 | 49.4 | 54.5 | 0.6546 | 0.1011 | 0.0527 | 10.3271 |
| 0 | 14.863 | 149 | 1 | 0 | 51.6 | 0.0252 | 49.1 | 54.1 | 0.6613 | 0.0468 | 0.0242 | 10.6311 |
| 0 | 15.645 | 143 | 1 | 0 | 51.3 | 0.0253 | 48.7 | 53.8 | 0.6684 | 0.0936 | 0.0481 | 11.0347 |
| 0 | 15.877 | 138 | 1 | 0 | 50.9 | 0.0254 | 48.3 | 53.4 | 0.6756 | 0.0632 | 0.0323 | 11.1536 |
| 0 | 16.013 | 136 | 1 | 0 | 50.5 | 0.0255 | 48 | 53.1 | 0.683 | 3.6901 | 1.8707 | 11.2228 |
| 0 | 16.444 | 130 | 1 | 0 | 50.1 | 0.0256 | 47.6 | 52.7 | 0.6907 | 0.3218 | 0.1619 | 11.4405 |
| 0 | 16.519 | 128 | 1 | 0 | 49.7 | 0.0257 | 47.2 | 52.3 | 0.6986 | 0.1426 | 0.0712 | 11.4781 |
| 0 | 16.542 | 127 | 1 | 0 | 49.3 | 0.0258 | 46.8 | 51.9 | 0.7065 | 0.3437 | 0.1702 | 11.4896 |
| 0 | 16.578 | 125 | 1 | 0 | 48.9 | 0.0259 | 46.4 | 51.5 | 0.7145 | 0.4725 | 0.2322 | 11.5073 |
| 0 | 16.717 | 122 | 1 | 0 | 48.5 | 0.026 | 46 | 51.1 | 0.7228 | 0.1614 | 0.0787 | 11.5754 |
| 0 | 16.75 | 121 | 1 | 0 | 48.1 | 0.0261 | 45.5 | 50.7 | 0.731 | 0.2515 | 0.1216 | 11.5914 |
| 0 | 17.349 | 112 | 1 | 0 | 47.7 | 0.0262 | 45.1 | 50.3 | 0.74 | 0.195 | 0.0934 | 11.8797 |
| 0 | 17.49 | 111 | 1 | 0 | 47.3 | 0.0263 | 44.7 | 49.9 | 0.7491 | 0.0642 | 0.0305 | 11.947 |
| 0 | 17.819 | 110 | 1 | 0 | 46.9 | 0.0264 | 44.2 | 49.5 | 0.7582 | 0.0278 | 0.0131 | 12.1026 |
| 0 | 17.85 | 109 | 1 | 0 | 46.4 | 0.0265 | 43.8 | 49.1 | 0.7674 | 0.2973 | 0.1387 | 12.1171 |
| 0 | 18.543 | 102 | 1 | 0 | 46 | 0.0266 | 43.3 | 48.6 | 0.7773 | 0.4105 | 0.1896 | 12.4388 |
| 0 | 18.551 | 101 | 1 | 0 | 45.5 | 0.0268 | 42.8 | 48.2 | 0.7872 | 1.2438 | 0.5689 | 12.4425 |
| 0 | 19.076 | 94 | 1 | 0 | 45 | 0.0269 | 42.4 | 47.7 | 0.7979 | 0.0708 | 0.0321 | 12.6814 |
| 0 | 19.146 | 93 | 1 | 0 | 44.5 | 0.0271 | 41.9 | 47.3 | 0.8087 | 0.1544 | 0.0692 | 12.7129 |
| 0 | 19.168 | 92 | 1 | 0 | 44.1 | 0.0272 | 41.4 | 46.8 | 0.8197 | 0.4968 | 0.2201 | 12.7227 |
| 0 | 19.39 | 90 | 1 | 0 | 43.6 | 0.0273 | 40.9 | 46.3 | 0.8308 | 0.1085 | 0.0475 | 12.8205 |
| 0 | 19.428 | 89 | 1 | 0 | 43.1 | 0.0275 | 40.4 | 45.8 | 0.8421 | 0.2974 | 0.1288 | 12.8371 |
| 0 | 19.536 | 87 | 1 | 0 | 42.6 | 0.0276 | 39.9 | 45.4 | 0.8537 | 0.1806 | 0.0774 | 12.8836 |
| 0 | 20.011 | 83 | 1 | 0 | 42.1 | 0.0277 | 39.3 | 44.9 | 0.8658 | 0.1027 | 0.0435 | 13.0859 |
| 0 | 20.246 | 82 | 1 | 0 | 41.6 | 0.0279 | 38.8 | 44.4 | 0.8781 | 0.0522 | 0.0218 | 13.1847 |
| 0 | 20.431 | 78 | 1 | 0 | 41 | 0.028 | 38.3 | 43.9 | 0.891 | 0.6452 | 0.2664 | 13.2616 |
| 0 | 21.026 | 75 | 1 | 0 | 40.5 | 0.0282 | 37.7 | 43.3 | 0.9044 | 0.0413 | 0.0168 | 13.5057 |
| 0 | 21.696 | 72 | 1 | 0 | 39.9 | 0.0283 | 37.1 | 42.8 | 0.9184 | 0.0481 | 0.0193 | 13.7769 |
| 0 | 22.006 | 70 | 1 | 0 | 39.3 | 0.0285 | 36.5 | 42.2 | 0.9328 | 0.0695 | 0.0275 | 13.9007 |
| 0 | 23.654 | 58 | 1 | 0 | 38.7 | 0.0288 | 35.8 | 41.6 | 0.9502 | 0.1932 | 0.0754 | 14.5491 |
| 0 | 24.094 | 57 | 1 | 0 | 38 | 0.0291 | 35.1 | 40.9 | 0.9679 | 0.0402 | 0.0154 | 14.7192 |
| 0 | 24.181 | 56 | 1 | 0 | 37.3 | 0.0294 | 34.4 | 40.3 | 0.9859 | 0.2071 | 0.078 | 14.7523 |
| 0 | 24.193 | 55 | 1 | 0 | 36.6 | 0.0296 | 33.7 | 39.6 | 1.0042 | 1.5291 | 0.5653 | 14.7567 |
| 0 | 24.208 | 54 | 1 | 0 | 36 | 0.0298 | 33 | 39 | 1.0229 | 1.2461 | 0.4523 | 14.7622 |
| 0 | 24.712 | 50 | 1 | 0 | 35.2 | 0.0301 | 32.3 | 38.3 | 1.0431 | 0.3367 | 0.1198 | 14.9435 |
| 0 | 24.831 | 48 | 1 | 0 | 34.5 | 0.0304 | 31.5 | 37.6 | 1.0642 | 0.329 | 0.1147 | 14.9854 |
| 0 | 26.513 | 22 | 1 | 0 | 32.9 | 0.0328 | 29.7 | 36.3 | 1.1107 | 0.2398 | 0.0808 | 15.5657 |
| 0 | Total |  | 250 |  |  |  |  |  |  |  |  |  |
| 1 | 0.0003 | 243 | 1 | 0 | 99.6 | 0.0041 | 98.9 | 99.8 | 0.0041 | 16.4949 | 16.4609 | 0.0003 |
| 1 | 0.003 | 242 | 1 | 0 | 99.2 | 0.0058 | 98.3 | 99.6 | 0.0083 | 1.5057 | 1.4964 | 0.003 |
| 1 | 0.011 | 241 | 1 | 0 | 98.8 | 0.0071 | 97.8 | 99.3 | 0.0124 | 0.5198 | 0.5144 | 0.0109 |
| 1 | 0.014 | 240 | 1 | 0 | 98.4 | 0.0082 | 97.3 | 99 | 0.0166 | 1.3918 | 1.3717 | 0.0139 |
| 1 | 0.022 | 239 | 1 | 0 | 97.9 | 0.0091 | 96.8 | 98.7 | 0.0208 | 0.5241 | 0.5144 | 0.0218 |
| 1 | 0.035 | 238 | 1 | 0 | 97.5 | 0.01 | 96.3 | 98.4 | 0.025 | 0.3239 | 0.3166 | 0.0345 |
| 1 | 0.041 | 237 | 2 | 0 | 96.7 | 0.0114 | 95.3 | 97.7 | 0.0335 | 1.4124 | 1.3717 | 0.0403 |
| 1 | 0.082 | 235 | 1 | 0 | 96.3 | 0.0121 | 94.9 | 97.3 | 0.0377 | 0.104 | 0.1004 | 0.08 |
| 1 | 0.088 | 234 | 1 | 0 | 95.9 | 0.0127 | 94.4 | 97 | 0.042 | 0.7138 | 0.6859 | 0.0858 |
| 1 | 0.098 | 233 | 1 | 0 | 95.5 | 0.0133 | 93.9 | 96.6 | 0.0463 | 0.4301 | 0.4115 | 0.0954 |
| 1 | 0.103 | 232 | 1 | 0 | 95.1 | 0.0139 | 93.5 | 96.3 | 0.0506 | 0.8639 | 0.823 | 0.1001 |
| 1 | 0.109 | 231 | 1 | 0 | 94.7 | 0.0144 | 93 | 95.9 | 0.055 | 0.7231 | 0.6859 | 0.1058 |
| 1 | 0.125 | 230 | 1 | 0 | 94.2 | 0.0149 | 92.5 | 95.6 | 0.0593 | 0.2723 | 0.2572 | 0.121 |
| 1 | 0.136 | 229 | 1 | 0 | 93.8 | 0.0154 | 92.1 | 95.2 | 0.0637 | 0.3979 | 0.3741 | 0.1313 |
| 1 | 0.14 | 228 | 1 | 0 | 93.4 | 0.0159 | 91.6 | 94.8 | 0.0681 | 1.0989 | 1.0288 | 0.1351 |
| 1 | 0.202 | 227 | 1 | 0 | 93 | 0.0164 | 91.2 | 94.5 | 0.0725 | 0.0712 | 0.0664 | 0.193 |
| 1 | 0.35 | 226 | 1 | 0 | 92.6 | 0.0168 | 90.7 | 94.1 | 0.077 | 0.03 | 0.0278 | 0.3307 |
| 1 | 0.483 | 225 | 1 | 0 | 92.2 | 0.0172 | 90.3 | 93.7 | 0.0814 | 0.0335 | 0.0309 | 0.4538 |
| 1 | 0.547 | 224 | 1 | 0 | 91.8 | 0.0176 | 89.8 | 93.4 | 0.0859 | 0.0699 | 0.0643 | 0.5128 |
| 1 | 0.622 | 223 | 1 | 0 | 91.4 | 0.018 | 89.4 | 93 | 0.0904 | 0.0599 | 0.0549 | 0.5816 |
| 1 | 0.753 | 222 | 1 | 0 | 90.9 | 0.0184 | 88.9 | 92.6 | 0.0949 | 0.0345 | 0.0314 | 0.7013 |
| 1 | 0.808 | 221 | 1 | 0 | 90.5 | 0.0188 | 88.5 | 92.3 | 0.0994 | 0.0825 | 0.0748 | 0.7513 |
| 1 | 0.832 | 220 | 1 | 0 | 90.1 | 0.0191 | 88 | 91.9 | 0.104 | 0.1898 | 0.1715 | 0.7731 |
| 1 | 0.885 | 217 | 1 | 0 | 89.7 | 0.0195 | 87.6 | 91.5 | 0.1086 | 0.3849 | 0.3461 | 0.8208 |
| 1 | 0.916 | 216 | 1 | 0 | 89.3 | 0.0198 | 87.1 | 91.1 | 0.1132 | 0.1497 | 0.134 | 0.8486 |
| 1 | 0.934 | 214 | 1 | 0 | 88.9 | 0.0202 | 86.7 | 90.7 | 0.1179 | 0.7806 | 0.6954 | 0.8647 |
| 1 | 0.957 | 212 | 1 | 0 | 88.5 | 0.0205 | 86.2 | 90.4 | 0.1227 | 4.7281 | 4.1922 | 0.8851 |
| 1 | 1.036 | 211 | 1 | 0 | 88 | 0.0208 | 85.8 | 90 | 0.1274 | 0.0601 | 0.0531 | 0.955 |
| 1 | 1.056 | 210 | 1 | 0 | 87.6 | 0.0212 | 85.3 | 89.6 | 0.1322 | 0.2387 | 0.2096 | 0.9726 |
| 1 | 1.084 | 209 | 1 | 0 | 87.2 | 0.0215 | 84.9 | 89.2 | 0.137 | 0.1713 | 0.1497 | 0.9972 |
| 1 | 1.124 | 208 | 1 | 0 | 86.8 | 0.0218 | 84.4 | 88.8 | 0.1418 | 0.1205 | 0.1048 | 1.032 |
| 1 | 1.204 | 206 | 1 | 0 | 86.4 | 0.0221 | 84 | 88.4 | 0.1467 | 0.0785 | 0.0679 | 1.1015 |
| 1 | 1.229 | 205 | 1 | 0 | 85.9 | 0.0224 | 83.5 | 88 | 0.1516 | 0.1956 | 0.1685 | 1.1231 |
| 1 | 1.263 | 204 | 1 | 0 | 85.5 | 0.0227 | 83.1 | 87.6 | 0.1565 | 0.1445 | 0.1239 | 1.1523 |
| 1 | 1.32 | 202 | 1 | 0 | 85.1 | 0.0229 | 82.7 | 87.2 | 0.1614 | 0.146 | 0.1245 | 1.201 |
| 1 | 1.341 | 201 | 1 | 0 | 84.7 | 0.0232 | 82.2 | 86.8 | 0.1664 | 0.2375 | 0.2016 | 1.2189 |
| 1 | 1.444 | 200 | 1 | 0 | 84.2 | 0.0235 | 81.8 | 86.5 | 0.1714 | 0.0487 | 0.0411 | 1.3061 |
| 1 | 1.51 | 199 | 1 | 0 | 83.8 | 0.0237 | 81.3 | 86.1 | 0.1765 | 0.0763 | 0.0641 | 1.3617 |
| 1 | 1.53 | 198 | 1 | 0 | 83.4 | 0.024 | 80.9 | 85.7 | 0.1815 | 0.2532 | 0.2117 | 1.3785 |
| 1 | 1.617 | 197 | 1 | 0 | 83 | 0.0242 | 80.4 | 85.3 | 0.1866 | 0.0585 | 0.0487 | 1.451 |
| 1 | 1.651 | 195 | 1 | 0 | 82.6 | 0.0245 | 80 | 84.9 | 0.1918 | 0.2057 | 0.1702 | 1.4792 |
| 1 | 1.655 | 194 | 1 | 0 | 82.1 | 0.0247 | 79.5 | 84.5 | 0.1969 | 1.292 | 1.0638 | 1.4825 |
| 1 | 1.659 | 193 | 1 | 0 | 81.7 | 0.025 | 79.1 | 84.1 | 0.2021 | 1.2987 | 1.0638 | 1.4858 |
| 1 | 1.746 | 191 | 1 | 0 | 81.3 | 0.0252 | 78.6 | 83.7 | 0.2074 | 0.0795 | 0.0648 | 1.5569 |
| 1 | 1.812 | 190 | 1 | 0 | 80.8 | 0.0254 | 78.2 | 83.3 | 0.2127 | 0.08 | 0.0648 | 1.6105 |
| 1 | 1.861 | 189 | 1 | 0 | 80.4 | 0.0256 | 77.7 | 82.9 | 0.218 | 0.1083 | 0.0873 | 1.6502 |
| 1 | 1.892 | 188 | 1 | 0 | 80 | 0.0259 | 77.3 | 82.4 | 0.2233 | 0.172 | 0.138 | 1.6751 |
| 1 | 1.924 | 187 | 1 | 0 | 79.6 | 0.0261 | 76.8 | 82 | 0.2287 | 0.1676 | 0.1337 | 1.7007 |
| 1 | 1.947 | 186 | 1 | 0 | 79.1 | 0.0263 | 76.4 | 81.6 | 0.234 | 0.2344 | 0.186 | 1.719 |
| 1 | 1.952 | 185 | 1 | 0 | 78.7 | 0.0265 | 75.9 | 81.2 | 0.2395 | 1.084 | 0.8555 | 1.7229 |
| 1 | 1.983 | 184 | 1 | 0 | 78.3 | 0.0267 | 75.5 | 80.8 | 0.2449 | 0.1758 | 0.138 | 1.7473 |
| 1 | 2.008 | 183 | 1 | 0 | 77.8 | 0.0269 | 75 | 80.4 | 0.2504 | 0.2192 | 0.1711 | 1.7669 |
| 1 | 2.099 | 182 | 1 | 0 | 77.4 | 0.0271 | 74.6 | 80 | 0.2559 | 0.0605 | 0.047 | 1.8377 |
| 1 | 2.194 | 181 | 1 | 0 | 77 | 0.0273 | 74.2 | 79.6 | 0.2614 | 0.0583 | 0.045 | 1.9113 |
| 1 | 2.203 | 180 | 1 | 0 | 76.6 | 0.0274 | 73.7 | 79.2 | 0.267 | 0.619 | 0.4753 | 1.9182 |
| 1 | 2.237 | 179 | 1 | 0 | 76.1 | 0.0276 | 73.3 | 78.8 | 0.2726 | 0.1648 | 0.1258 | 1.9443 |
| 1 | 2.281 | 178 | 1 | 0 | 75.7 | 0.0278 | 72.8 | 78.4 | 0.2783 | 0.128 | 0.0972 | 1.9778 |
| 1 | 2.317 | 177 | 1 | 0 | 75.3 | 0.028 | 72.4 | 78 | 0.2839 | 0.1574 | 0.1188 | 2.005 |
| 1 | 2.407 | 176 | 1 | 0 | 74.9 | 0.0281 | 71.9 | 77.6 | 0.2896 | 0.0633 | 0.0475 | 2.0728 |
| 1 | 2.423 | 175 | 1 | 0 | 74.4 | 0.0283 | 71.5 | 77.2 | 0.2953 | 0.3582 | 0.2673 | 2.0847 |
| 1 | 2.429 | 174 | 1 | 0 | 74 | 0.0285 | 71.1 | 76.7 | 0.3011 | 0.9606 | 0.7129 | 2.0892 |
| 1 | 2.489 | 173 | 1 | 0 | 73.6 | 0.0286 | 70.6 | 76.3 | 0.3069 | 0.0966 | 0.0713 | 2.1336 |
| 1 | 2.571 | 172 | 1 | 0 | 73.1 | 0.0288 | 70.2 | 75.9 | 0.3127 | 0.0711 | 0.0522 | 2.1939 |
| 1 | 2.744 | 171 | 1 | 0 | 72.7 | 0.0289 | 69.7 | 75.5 | 0.3186 | 0.0339 | 0.0247 | 2.3205 |
| 1 | 2.79 | 170 | 1 | 0 | 72.3 | 0.0291 | 69.3 | 75.1 | 0.3245 | 0.1283 | 0.093 | 2.3539 |
| 1 | 2.802 | 169 | 1 | 0 | 71.9 | 0.0292 | 68.9 | 74.7 | 0.3304 | 0.4946 | 0.3565 | 2.3626 |
| 1 | 2.863 | 168 | 1 | 0 | 71.4 | 0.0293 | 68.4 | 74.3 | 0.3364 | 0.0979 | 0.0701 | 2.4064 |
| 1 | 2.889 | 167 | 1 | 0 | 71 | 0.0295 | 68 | 73.9 | 0.3424 | 0.231 | 0.1645 | 2.425 |
| 1 | 2.921 | 166 | 1 | 0 | 70.6 | 0.0296 | 67.5 | 73.4 | 0.3485 | 0.1888 | 0.1337 | 2.4477 |
| 1 | 3.316 | 165 | 1 | 0 | 70.1 | 0.0297 | 67.1 | 73 | 0.3545 | 0.0154 | 0.0108 | 2.7265 |
| 1 | 3.318 | 164 | 1 | 0 | 69.7 | 0.0299 | 66.7 | 72.6 | 0.3607 | 3.0581 | 2.1387 | 2.7279 |
| 1 | 3.351 | 163 | 1 | 0 | 69.3 | 0.03 | 66.2 | 72.2 | 0.3668 | 0.1865 | 0.1296 | 2.7509 |
| 1 | 3.373 | 162 | 1 | 0 | 68.9 | 0.0301 | 65.8 | 71.8 | 0.373 | 0.2815 | 0.1944 | 2.7662 |
| 1 | 3.402 | 161 | 1 | 0 | 68.4 | 0.0302 | 65.3 | 71.4 | 0.3792 | 0.2148 | 0.1475 | 2.7861 |
| 1 | 3.415 | 160 | 1 | 0 | 68 | 0.0303 | 64.9 | 71 | 0.3855 | 0.4823 | 0.329 | 2.795 |
| 1 | 3.422 | 159 | 1 | 0 | 67.6 | 0.0304 | 64.5 | 70.6 | 0.3918 | 0.9013 | 0.6111 | 2.7998 |
| 1 | 3.478 | 158 | 1 | 0 | 67.2 | 0.0305 | 64 | 70.1 | 0.3982 | 0.1134 | 0.0764 | 2.8376 |
| 1 | 3.587 | 157 | 1 | 0 | 66.7 | 0.0307 | 63.6 | 69.7 | 0.4045 | 0.0586 | 0.0392 | 2.9108 |
| 1 | 3.645 | 156 | 1 | 0 | 66.3 | 0.0308 | 63.2 | 69.3 | 0.411 | 0.1109 | 0.0737 | 2.9496 |
| 1 | 3.706 | 155 | 1 | 0 | 65.9 | 0.0309 | 62.7 | 68.9 | 0.4174 | 0.1061 | 0.0701 | 2.99 |
| 1 | 3.709 | 154 | 1 | 0 | 65.4 | 0.0309 | 62.3 | 68.5 | 0.424 | 2.1716 | 1.4258 | 2.992 |
| 1 | 3.728 | 153 | 1 | 0 | 65 | 0.031 | 61.9 | 68.1 | 0.4305 | 0.3451 | 0.2251 | 3.0044 |
| 1 | 3.785 | 152 | 1 | 0 | 64.6 | 0.0311 | 61.4 | 67.6 | 0.4371 | 0.1158 | 0.075 | 3.0415 |
| 1 | 3.844 | 151 | 1 | 0 | 64.2 | 0.0312 | 61 | 67.2 | 0.4438 | 0.1126 | 0.0725 | 3.0796 |
| 1 | 3.974 | 148 | 1 | 0 | 63.7 | 0.0313 | 60.5 | 66.8 | 0.4505 | 0.0634 | 0.0405 | 3.163 |
| 1 | 3.997 | 147 | 1 | 0 | 63.3 | 0.0314 | 60.1 | 66.4 | 0.4574 | 0.2968 | 0.1885 | 3.1776 |
| 1 | 4.116 | 146 | 1 | 0 | 62.9 | 0.0315 | 59.7 | 66 | 0.4642 | 0.0578 | 0.0364 | 3.253 |
| 1 | 4.265 | 145 | 1 | 0 | 62.4 | 0.0316 | 59.2 | 65.5 | 0.4712 | 0.0464 | 0.0291 | 3.3466 |
| 1 | 4.413 | 142 | 1 | 0 | 62 | 0.0316 | 58.8 | 65.1 | 0.4782 | 0.7852 | 0.4885 | 3.439 |
| 1 | 4.444 | 141 | 1 | 0 | 61.5 | 0.0317 | 58.3 | 64.7 | 0.4853 | 0.2296 | 0.1418 | 3.4582 |
| 1 | 4.481 | 140 | 1 | 0 | 61.1 | 0.0318 | 57.9 | 64.2 | 0.4925 | 0.1937 | 0.1188 | 3.481 |
| 1 | 4.515 | 139 | 1 | 0 | 60.7 | 0.0319 | 57.4 | 63.8 | 0.4997 | 0.2124 | 0.1293 | 3.5018 |
| 1 | 4.532 | 138 | 1 | 0 | 60.2 | 0.0319 | 57 | 63.4 | 0.507 | 0.4278 | 0.2586 | 3.5121 |
| 1 | 4.647 | 137 | 1 | 0 | 59.8 | 0.032 | 56.6 | 62.9 | 0.5143 | 0.0637 | 0.0382 | 3.5814 |
| 1 | 4.711 | 136 | 1 | 0 | 59.4 | 0.0321 | 56.1 | 62.5 | 0.5217 | 0.1153 | 0.0687 | 3.6196 |
| 1 | 4.768 | 135 | 1 | 0 | 58.9 | 0.0321 | 55.7 | 62.1 | 0.5292 | 0.1304 | 0.0771 | 3.6535 |
| 1 | 4.808 | 134 | 1 | 0 | 58.5 | 0.0322 | 55.2 | 61.7 | 0.5366 | 0.1873 | 0.1099 | 3.677 |
| 1 | 4.833 | 133 | 1 | 0 | 58 | 0.0323 | 54.8 | 61.2 | 0.5442 | 0.3019 | 0.1759 | 3.6916 |
| 1 | 4.863 | 132 | 1 | 0 | 57.6 | 0.0323 | 54.3 | 60.8 | 0.5518 | 0.2535 | 0.1465 | 3.709 |
| 1 | 4.92 | 131 | 1 | 0 | 57.2 | 0.0324 | 53.9 | 60.4 | 0.5595 | 0.1344 | 0.0771 | 3.7419 |
| 1 | 4.949 | 130 | 1 | 0 | 56.7 | 0.0324 | 53.4 | 59.9 | 0.5672 | 0.2663 | 0.1516 | 3.7584 |
| 1 | 5.022 | 129 | 1 | 0 | 56.3 | 0.0325 | 53 | 59.5 | 0.575 | 0.1066 | 0.0602 | 3.7998 |
| 1 | 5.025 | 128 | 1 | 0 | 55.8 | 0.0325 | 52.6 | 59.1 | 0.5828 | 2.6144 | 1.4654 | 3.8015 |
| 1 | 5.089 | 127 | 1 | 0 | 55.4 | 0.0325 | 52.1 | 58.6 | 0.5907 | 0.1235 | 0.0687 | 3.8373 |
| 1 | 5.125 | 126 | 1 | 0 | 55 | 0.0326 | 51.7 | 58.2 | 0.5987 | 0.2213 | 0.1221 | 3.8572 |
| 1 | 5.161 | 125 | 1 | 0 | 54.5 | 0.0326 | 51.2 | 57.8 | 0.6067 | 0.2231 | 0.1221 | 3.877 |
| 1 | 5.427 | 123 | 1 | 0 | 54.1 | 0.0327 | 50.8 | 57.3 | 0.6149 | 0.0816 | 0.0443 | 4.022 |
| 1 | 5.586 | 122 | 1 | 0 | 53.6 | 0.0327 | 50.3 | 56.9 | 0.6231 | 0.0518 | 0.0279 | 4.108 |
| 1 | 5.853 | 121 | 1 | 0 | 53.2 | 0.0327 | 49.9 | 56.4 | 0.6314 | 0.0311 | 0.0166 | 4.2512 |
| 1 | 5.945 | 120 | 1 | 0 | 52.7 | 0.0327 | 49.5 | 56 | 0.6398 | 0.091 | 0.0482 | 4.3001 |
| 1 | 5.947 | 119 | 1 | 0 | 52.3 | 0.0328 | 49 | 55.6 | 0.6482 | 4.2194 | 2.216 | 4.3011 |
| 1 | 5.974 | 118 | 1 | 0 | 51.9 | 0.0328 | 48.6 | 55.1 | 0.6567 | 0.3152 | 0.1641 | 4.3153 |
| 1 | 6.016 | 117 | 1 | 0 | 51.4 | 0.0328 | 48.1 | 54.7 | 0.6653 | 0.2044 | 0.1055 | 4.337 |
| 1 | 6.095 | 115 | 1 | 0 | 51 | 0.0328 | 47.7 | 54.2 | 0.674 | 8.7337 | 4.4706 | 4.3777 |
| 1 | 6.114 | 114 | 1 | 0 | 50.5 | 0.0328 | 47.2 | 53.8 | 0.6828 | 0.4637 | 0.2353 | 4.3873 |
| 1 | 6.362 | 113 | 1 | 0 | 50.1 | 0.0329 | 46.8 | 53.4 | 0.6917 | 0.0358 | 0.018 | 4.5126 |
| 1 | 6.393 | 112 | 1 | 0 | 49.6 | 0.0329 | 46.3 | 52.9 | 0.7007 | 0.2893 | 0.1442 | 4.5281 |
| 1 | 6.496 | 110 | 1 | 0 | 49.2 | 0.0329 | 45.9 | 52.5 | 0.7098 | 0.0972 | 0.048 | 4.5793 |
| 1 | 6.574 | 109 | 1 | 0 | 48.7 | 0.0329 | 45.4 | 52 | 0.7191 | 0.1182 | 0.0578 | 4.6176 |
| 1 | 6.684 | 107 | 1 | 0 | 48.3 | 0.0329 | 45 | 51.6 | 0.7284 | 1.565 | 0.7589 | 4.6712 |
| 1 | 6.742 | 106 | 1 | 0 | 47.8 | 0.0329 | 44.5 | 51.1 | 0.7379 | 0.1634 | 0.0785 | 4.6992 |
| 1 | 6.881 | 105 | 1 | 0 | 47.4 | 0.0329 | 44.1 | 50.7 | 0.7475 | 0.0688 | 0.0328 | 4.7657 |
| 1 | 6.903 | 104 | 1 | 0 | 46.9 | 0.0329 | 43.6 | 50.2 | 0.7572 | 0.4392 | 0.207 | 4.7761 |
| 1 | 7.132 | 103 | 1 | 0 | 46.4 | 0.0329 | 43.2 | 49.7 | 0.7669 | 0.0426 | 0.0199 | 4.8835 |
| 1 | 7.524 | 101 | 1 | 0 | 46 | 0.0329 | 42.7 | 49.3 | 0.7769 | 0.0427 | 0.0197 | 5.0655 |
| 1 | 7.553 | 100 | 1 | 0 | 45.5 | 0.0329 | 42.3 | 48.8 | 0.7869 | 0.3466 | 0.1586 | 5.0789 |
| 1 | 7.671 | 99 | 1 | 0 | 45.1 | 0.0329 | 41.8 | 48.4 | 0.7971 | 0.086 | 0.039 | 5.1326 |
| 1 | 7.814 | 98 | 1 | 0 | 44.6 | 0.0329 | 41.3 | 47.9 | 0.8073 | 0.0717 | 0.0322 | 5.197 |
| 1 | 7.878 | 97 | 1 | 0 | 44.1 | 0.0328 | 40.9 | 47.5 | 0.8177 | 0.1619 | 0.0719 | 5.2256 |
| 1 | 7.906 | 96 | 1 | 0 | 43.7 | 0.0328 | 40.4 | 47 | 0.8282 | 0.374 | 0.1642 | 5.2379 |
| 1 | 8.216 | 94 | 1 | 0 | 43.2 | 0.0328 | 40 | 46.5 | 0.8389 | 0.0482 | 0.0209 | 5.3734 |
| 1 | 8.328 | 93 | 1 | 0 | 42.8 | 0.0328 | 39.5 | 46.1 | 0.8497 | 0.0965 | 0.0415 | 5.4218 |
| 1 | 8.412 | 92 | 1 | 0 | 42.3 | 0.0328 | 39.1 | 45.6 | 0.8606 | 0.1301 | 0.0553 | 5.4577 |
| 1 | 8.457 | 91 | 1 | 0 | 41.8 | 0.0327 | 38.6 | 45.1 | 0.8716 | 0.2456 | 0.1033 | 5.4767 |
| 1 | 8.507 | 90 | 1 | 0 | 41.4 | 0.0327 | 38.1 | 44.7 | 0.8828 | 0.2235 | 0.0929 | 5.4976 |
| 1 | 8.532 | 89 | 1 | 0 | 40.9 | 0.0327 | 37.7 | 44.2 | 0.8941 | 0.452 | 0.1859 | 5.508 |
| 1 | 8.639 | 88 | 1 | 0 | 40.4 | 0.0326 | 37.2 | 43.7 | 0.9055 | 0.1068 | 0.0434 | 5.5517 |
| 1 | 9.289 | 85 | 1 | 0 | 40 | 0.0326 | 36.7 | 43.3 | 0.9174 | 0.0676 | 0.0272 | 5.8145 |
| 1 | 9.342 | 83 | 1 | 0 | 39.5 | 0.0325 | 36.3 | 42.8 | 0.9295 | 0.404 | 0.1605 | 5.8357 |
| 1 | 9.496 | 81 | 1 | 0 | 39 | 0.0325 | 35.8 | 42.3 | 0.9419 | 0.3357 | 0.1317 | 5.8965 |
| 1 | 9.51 | 80 | 1 | 0 | 38.5 | 0.0325 | 35.3 | 41.8 | 0.9545 | 0.8985 | 0.3481 | 5.902 |
| 1 | 9.588 | 79 | 1 | 0 | 38 | 0.0324 | 34.8 | 41.3 | 0.9672 | 0.1633 | 0.0625 | 5.932 |
| 1 | 9.756 | 77 | 1 | 0 | 37.5 | 0.0324 | 34.3 | 40.8 | 0.9803 | 0.5229 | 0.1975 | 5.9959 |
| 1 | 9.946 | 74 | 1 | 0 | 37 | 0.0323 | 33.8 | 40.3 | 0.9939 | 0.4389 | 0.1636 | 6.0672 |
| 1 | 10.101 | 73 | 1 | 0 | 36.5 | 0.0323 | 33.3 | 39.8 | 1.0077 | 0.089 | 0.0327 | 6.1245 |
| 1 | 10.295 | 71 | 1 | 0 | 36 | 0.0322 | 32.8 | 39.3 | 1.0219 | 0.1917 | 0.0695 | 6.1953 |
| 1 | 10.677 | 70 | 1 | 0 | 35.5 | 0.0322 | 32.3 | 38.8 | 1.0363 | 0.0377 | 0.0135 | 6.3328 |
| 1 | 11.12 | 69 | 1 | 0 | 35 | 0.0321 | 31.8 | 38.2 | 1.0509 | 0.033 | 0.0116 | 6.49 |
| 1 | 11.231 | 68 | 1 | 0 | 34.4 | 0.0321 | 31.3 | 37.7 | 1.0657 | 0.1335 | 0.0463 | 6.5288 |
| 1 | 11.351 | 67 | 1 | 0 | 33.9 | 0.032 | 30.8 | 37.2 | 1.0807 | 0.1253 | 0.0428 | 6.5701 |
| 1 | 11.523 | 65 | 1 | 0 | 33.4 | 0.0319 | 30.3 | 36.7 | 1.0962 | 0.816 | 0.2748 | 6.6285 |
| 1 | 11.551 | 64 | 1 | 0 | 32.9 | 0.0319 | 29.8 | 36.2 | 1.112 | 0.5624 | 0.1865 | 6.6379 |
| 1 | 12.174 | 63 | 1 | 0 | 32.4 | 0.0318 | 29.3 | 35.6 | 1.128 | 0.0257 | 0.0084 | 6.8428 |
| 1 | 12.212 | 62 | 1 | 0 | 31.8 | 0.0317 | 28.8 | 35.1 | 1.1442 | 0.4279 | 0.1374 | 6.8551 |
| 1 | 12.378 | 60 | 1 | 0 | 31.3 | 0.0316 | 28.2 | 34.6 | 1.1611 | 0.8003 | 0.2527 | 6.9079 |
| 1 | 12.747 | 59 | 1 | 0 | 30.8 | 0.0315 | 27.7 | 34 | 1.1781 | 0.0463 | 0.0144 | 7.0235 |
| 1 | 12.891 | 57 | 1 | 0 | 30.2 | 0.0315 | 27.2 | 33.5 | 1.1958 | 1.77 | 0.5401 | 7.0678 |
| 1 | 12.933 | 56 | 1 | 0 | 29.7 | 0.0314 | 26.7 | 32.9 | 1.2139 | 0.429 | 0.1286 | 7.0805 |
| 1 | 13.028 | 55 | 1 | 0 | 29.2 | 0.0313 | 26.1 | 32.4 | 1.2322 | 0.1931 | 0.0569 | 7.1087 |
| 1 | 13.146 | 54 | 1 | 0 | 28.6 | 0.0311 | 25.6 | 31.8 | 1.2509 | 0.1584 | 0.0458 | 7.1432 |
| 1 | 13.453 | 53 | 1 | 0 | 28.1 | 0.031 | 25.1 | 31.3 | 1.27 | 0.062 | 0.0176 | 7.231 |
| 1 | 13.545 | 51 | 1 | 0 | 27.5 | 0.0309 | 24.6 | 30.7 | 1.2898 | 0.6388 | 0.1776 | 7.2569 |
| 1 | 13.665 | 50 | 1 | 0 | 27 | 0.0308 | 24 | 30.2 | 1.31 | 0.1684 | 0.0459 | 7.2899 |
| 1 | 14.062 | 49 | 1 | 0 | 26.4 | 0.0306 | 23.5 | 29.6 | 1.3306 | 0.0519 | 0.0139 | 7.397 |
| 1 | 14.079 | 48 | 1 | 0 | 25.9 | 0.0305 | 22.9 | 29 | 1.3516 | 1.2384 | 0.3239 | 7.4015 |
| 1 | 14.135 | 47 | 1 | 0 | 25.3 | 0.0304 | 22.4 | 28.5 | 1.3731 | 0.384 | 0.0983 | 7.416 |
| 1 | 14.294 | 46 | 1 | 0 | 24.8 | 0.0302 | 21.9 | 27.9 | 1.3951 | 0.1382 | 0.0346 | 7.4563 |
| 1 | 14.353 | 45 | 1 | 0 | 24.2 | 0.03 | 21.4 | 27.4 | 1.4176 | 0.3809 | 0.0933 | 7.4709 |
| 1 | 14.531 | 44 | 1 | 0 | 23.7 | 0.0299 | 20.8 | 26.8 | 1.4406 | 0.1292 | 0.0309 | 7.514 |
| 1 | 14.78 | 43 | 1 | 0 | 23.1 | 0.0297 | 20.3 | 26.2 | 1.4641 | 0.0945 | 0.0221 | 7.573 |
| 1 | 15.255 | 42 | 1 | 0 | 22.6 | 0.0295 | 19.8 | 25.7 | 1.4882 | 0.0507 | 0.0116 | 7.6829 |
| 1 | 15.633 | 40 | 1 | 0 | 22 | 0.0293 | 19.2 | 25.1 | 1.5135 | 0.1711 | 0.0381 | 7.7682 |
| 1 | 15.762 | 38 | 1 | 0 | 21.4 | 0.0291 | 18.7 | 24.5 | 1.5402 | 0.8334 | 0.181 | 7.7966 |
| 1 | 16.621 | 37 | 1 | 0 | 20.9 | 0.0289 | 18.1 | 23.9 | 1.5676 | 0.0319 | 0.0067 | 7.9807 |
| 1 | 17.036 | 35 | 1 | 0 | 20.3 | 0.0287 | 17.5 | 23.3 | 1.5966 | 0.1234 | 0.0254 | 8.0673 |
| 1 | 17.266 | 34 | 1 | 0 | 19.7 | 0.0285 | 17 | 22.7 | 1.6264 | 0.1298 | 0.0259 | 8.1139 |
| 1 | 17.544 | 33 | 1 | 0 | 19.1 | 0.0282 | 16.4 | 22.1 | 1.6572 | 0.1107 | 0.0214 | 8.1685 |
| 1 | 17.841 | 32 | 1 | 0 | 18.5 | 0.028 | 15.8 | 21.4 | 1.689 | 0.1069 | 0.0201 | 8.2252 |
| 1 | 18.012 | 29 | 1 | 0 | 17.8 | 0.0278 | 15.2 | 20.8 | 1.724 | 0.6621 | 0.1202 | 8.2567 |
| 1 | 18.532 | 28 | 1 | 0 | 17.2 | 0.0275 | 14.6 | 20.1 | 1.7604 | 0.0699 | 0.0122 | 8.3495 |
| 1 | 18.566 | 27 | 1 | 0 | 16.6 | 0.0272 | 14 | 19.5 | 1.7982 | 1.11 | 0.1873 | 8.3553 |
| 1 | 19.23 | 25 | 1 | 0 | 15.9 | 0.027 | 13.4 | 18.8 | 1.839 | 0.179 | 0.0291 | 8.4653 |
| 1 | 19.738 | 23 | 1 | 0 | 15.2 | 0.0267 | 12.7 | 18.1 | 1.8834 | 0.2158 | 0.0336 | 8.5461 |
| 1 | 19.942 | 22 | 1 | 0 | 14.5 | 0.0264 | 12.1 | 17.4 | 1.9299 | 0.228 | 0.0339 | 8.5771 |
| 1 | 20.773 | 20 | 1 | 0 | 13.8 | 0.0261 | 11.4 | 16.6 | 1.9812 | 0.0749 | 0.0106 | 8.6977 |
| 1 | 20.774 | 19 | 1 | 0 | 13.1 | 0.0257 | 10.7 | 15.9 | 2.0353 | 54.0672 | 7.2578 | 8.6978 |
| 1 | 21.012 | 18 | 1 | 0 | 12.3 | 0.0253 | 10 | 15.1 | 2.0925 | 0.2402 | 0.0305 | 8.7289 |
| 1 | 21.185 | 17 | 1 | 0 | 11.6 | 0.0249 | 9.3 | 14.3 | 2.1531 | 0.3504 | 0.042 | 8.7503 |
| 1 | 21.228 | 16 | 1 | 0 | 10.9 | 0.0244 | 8.7 | 13.6 | 2.2176 | 1.5009 | 0.1688 | 8.7553 |
| 1 | 21.358 | 15 | 1 | 0 | 10.2 | 0.0239 | 8 | 12.8 | 2.2866 | 0.5307 | 0.0558 | 8.7694 |
| 1 | 21.557 | 13 | 1 | 0 | 9.4 | 0.0234 | 7.3 | 12 | 2.3667 | 16.0085 | 1.5632 | 8.7896 |
| 1 | 22.418 | 12 | 1 | 0 | 8.6 | 0.0228 | 6.6 | 11.2 | 2.4537 | 0.1011 | 0.0091 | 8.8704 |
| 1 | 23.578 | 10 | 1 | 0 | 7.7 | 0.0222 | 5.8 | 10.3 | 2.559 | 0.1088 | 0.0089 | 8.9701 |
| 1 | 24.686 | 8 | 1 | 0 | 6.8 | 0.0216 | 4.9 | 9.3 | 2.6926 | 2.1195 | 0.1535 | 9.0559 |
| 1 | Total |  | 195 |  |  |  |  |  |  |  |  |  |

Table 15: Life table by hx_chf

For one stratification within the levels of another, run a second `ac`
job, in a set of its own, whose `WHERE` keeps one level of the outer
variable.

## Figures

Each figure below is drawn from the life tables above, so it shows
exactly the patients they count. The first page is for reading, not for
publication: the survival curve and four views of the cumulative hazard.
Read the bends in the views for where an `hz` job’s early and late
phases meet; the method article explains the views. The last figure is
the manuscript copy, in the house theme with the numbers at risk, and is
saved to `graphs/`.

Code

``` r
# unnumbered: defines the figures; the chunks below draw them
plot_max <- if (is.null(PLOT_MAX)) max(attr(km, "counts")$max_fup) else PLOT_MAX
# The manuscript figures' captions name what their curves show. The reading page
# and the tables stay survival under COMPLEMENT, and so do their captions.
if (!(isFALSE(COMPLEMENT) || isTRUE(COMPLEMENT) || identical(COMPLEMENT, "both"))) {
  stop('COMPLEMENT must be FALSE, TRUE or "both".', call. = FALSE)
}
.both <- identical(COMPLEMENT, "both")
if (!is.null(Y_LABEL) && !(is.character(Y_LABEL) && length(Y_LABEL) == (if (.both) 2L else 1L))) {
  .msg <- "Y_LABEL must be NULL or one title."
  if (.both) .msg <- 'Under COMPLEMENT <- "both", Y_LABEL must be NULL or two titles, survival\'s first.'
  stop(.msg, call. = FALSE)
}
if (!is.null(STRATA_LABELS) && (!is.list(STRATA_LABELS) || is.null(names(STRATA_LABELS)) || !all(nzchar(names(STRATA_LABELS))))) {
  stop("STRATA_LABELS must be NULL or a list named by stratification variable.", call. = FALSE)
}
for (.v in names(STRATA_LABELS)) {
  .spec <- STRATA_LABELS[[.v]]
  .lv <- if (is.character(.spec)) .spec else if (is.list(.spec)) .spec$levels
  if (!(is.character(.spec) || is.list(.spec)) || (length(.lv) && (!is.character(.lv) || is.null(names(.lv))))) {
    stop("STRATA_LABELS$", .v, ' must be level labels named by value, e.g. c("0" = "Male", "1" = "Female"), ',
         "or a list(label = , levels = ) holding them.", call. = FALSE)
  }
  .unknown <- if (.v %in% names(ac_data)) setdiff(names(.lv), as.character(unique(ac_data[[.v]])))
  if (length(.unknown)) {
    stop("STRATA_LABELS$", .v, " labels values ", .v, " does not take: ", toString(.unknown), ".", call. = FALSE)
  }
}
# How a figure names the strata of `v` whose values are `values`: a label for each,
# its value where STRATA_LABELS gives none, and the figure's title, or NULL for none.
.strata_display <- function(v, values) {
  spec <- STRATA_LABELS[[v]]
  if (is.character(spec)) spec <- list(levels = spec)
  values <- as.character(values)
  labels <- stats::setNames(values, values)
  given <- spec$levels[intersect(names(spec$levels), values)]
  labels[names(given)] <- given
  heading <- if (identical(spec$label, "")) NULL else spec$label %||% if (!length(spec$levels)) v
  list(levels = labels, heading = heading)
}
if (!(is.character(POINTS) && length(POINTS) == 1L && POINTS %in% c("events", "ci", "none"))) {
  stop('POINTS must be "events", "ci" or "none".', call. = FALSE)
}
if (identical(POINTS, "ci") && is.null(CI_TIMES)) message('POINTS is "ci" and CI_TIMES is NULL, so the curves carry no points.')
if (!(is.character(START) && length(START) == 1L && START %in% c("line", "flat"))) {
  stop('START must be "line" or "flat".', call. = FALSE)
}
if (!(isTRUE(EXTEND) || isFALSE(EXTEND))) stop("EXTEND must be TRUE or FALSE.", call. = FALSE)
if (!is.null(CI_TIMES) && (!is.numeric(CI_TIMES) || anyNA(CI_TIMES) || any(CI_TIMES < 0))) {
  stop("CI_TIMES must be NULL or nonnegative times, in the report's unit.", call. = FALSE)
}
if (!is.null(X_BREAKS) && (!is.numeric(X_BREAKS) || anyNA(X_BREAKS) || any(X_BREAKS < 0))) {
  stop("X_BREAKS must be NULL or nonnegative times, in the report's unit.", call. = FALSE)
}
# The times X_TICK_LABELS names, one label each.
.ticks_given <- if (is.null(X_BREAKS)) RISK_TIMES else X_BREAKS
if (!is.null(X_TICK_LABELS) && (is.null(.ticks_given) || length(X_TICK_LABELS) != length(.ticks_given))) {
  stop(if (is.null(X_BREAKS)) "X_TICK_LABELS must be NULL or one label per RISK_TIMES time." else
         "X_TICK_LABELS must be NULL or one label per X_BREAKS time.", call. = FALSE)
}
# The tick labels for the times `at`, which axis_times() kept from X_BREAKS or RISK_TIMES.
.x_tick_labels <- function(at) {
  if (is.null(X_TICK_LABELS)) {
    .label <- function(digits) {
      format(ifelse(at != 0 & abs(at) < 0.01, signif(at, digits - 1), round(at, digits)),
             trim = TRUE, drop0trailing = TRUE, scientific = FALSE)
    }
    # A digit more until no two ticks share a label, so each count's tick reads apart.
    digits <- 2
    while (anyDuplicated(.label(digits)) > 0 && digits < 8) digits <- digits + 1
    return(.label(digits))
  }
  as.character(X_TICK_LABELS)[match(at, .ticks_given)]
}
# The reading page's survival rows that carry a point under POINTS: each event,
# none, or under "ci" the last event at or before each CI_TIMES time in each
# stratum, where the manuscript figure's bar stands under straight lines. The
# manuscript figure takes its "ci" points from its bars.
.point_rows <- function(time, stratum, event, to = plot_max) {
  if (identical(POINTS, "events")) return(event)
  keep <- rep(FALSE, length(time))
  if (identical(POINTS, "none")) return(keep)
  for (t in CI_TIMES[CI_TIMES <= to]) {
    for (s in unique(as.character(stratum))) {
      i <- which(event & as.character(stratum) == s & time <= t)
      if (length(i)) keep[i[which.max(time[i])]] <- TRUE
    }
  }
  keep
}
.curve_name <- if (.both) paste(.outcome_lc, "and 1 - Kaplan-Meier") else if (isTRUE(COMPLEMENT)) "1 - Kaplan-Meier" else
  .outcome_lc
.cap_km_survival <- paste0("Overall ", .curve_name, ", with patients at risk")
.cap_km_survival_by <- function(v) {
  paste0(toupper(substring(.curve_name, 1, 1)), substring(.curve_name, 2), " by ", v, ", with patients at risk")
}
# The complement flips the curve and swaps its limits, so the band reads the
# same limits from the other side.
.flip_km <- function(x) {
  .upper <- x$upper
  x$surv <- 1 - x$surv
  x$upper <- 1 - x$lower
  x$lower <- 1 - .upper
  x
}

# The survival curve and the four cumulative-hazard views SAS's %KAPLAN plots
# (PLOTS, PLOTC and their log scales), one page, colored by stratum.
km_views <- function(fit) {
  # The strata come from the counts, not the event rows: a stratum with no event,
  # or a cohort with none, has no rows, and would otherwise vanish from the page.
  counts <- attr(fit, "counts")
  if (is.null(fit$stratum)) fit$stratum <- rep("All", nrow(fit))
  # The reading page always runs to the end of follow-up, whatever PLOT_MAX says
  # (decided 2026-12-07): its views are for reading the hazard's shape, and the
  # late stretch is part of it. PLOT_MAX sets the manuscript figure alone.
  # Each stratum runs from 100% at time 0 to the end of its own follow-up.
  last <- vapply(counts$stratum, function(s) {
    v <- fit$survival[fit$stratum == s]
    if (length(v)) v[length(v)] else 1
  }, numeric(1))
  # Only the event rows carry a point; time zero and the end of follow-up do not.
  surv <- rbind(data.frame(stratum = counts$stratum, time = 0, survival = 1, event = FALSE),
                data.frame(fit[, c("stratum", "time", "survival")], event = rep(TRUE, nrow(fit))),
                data.frame(stratum = counts$stratum, time = counts$max_fup, survival = last, event = FALSE))
  surv$stratum <- factor(surv$stratum, levels = counts$stratum)
  surv$point <- .point_rows(surv$time, surv$stratum, surv$event, to = max(counts$max_fup))
  # The cumulative hazard is infinite once survival reaches zero; it is left off a figure.
  haz <- fit[is.finite(fit$cumhaz) & fit$cumhaz > 0, , drop = FALSE]
  haz$event <- rep(TRUE, nrow(haz))
  haz$point <- haz$event
  haz$stratum <- factor(haz$stratum, levels = counts$stratum)
  # One curve is black; two to five strata take red, blue, teal, magenta and cyan, in level
  # order, and six or seven all take Paul Tol's muted colors.
  # Red and blue mean the event and censored only in figures that color by outcome.
  cols <- hvtiRtemplates:::.group_colors(counts$stratum)
  # Color is never the only channel: each stratum also has its own point shape, so
  # the curves still read apart printed in grayscale. The curves are always solid
  # (decided 2026-12-08); a dash on the manuscript figure means a carried estimate.
  shps <- hvtiRtemplates:::.group_shapes(counts$stratum)
  view <- function(data, y, ylab) {
    ggplot2::ggplot(data, ggplot2::aes(x = .data$time, y = .data[[y]], color = .data$stratum,
                                       shape = .data$stratum)) +
      # The line is faded so the points along it, where the estimate moves, read apart.
      (if (isTRUE(STEPS)) ggplot2::geom_step(alpha = 0.5) else ggplot2::geom_line(alpha = 0.5)) +
      ggplot2::geom_point(data = data[data$point, , drop = FALSE], size = 1.2) +
      # The limits keep an empty panel (no events, so no cumulative hazard) from warning.
      ggplot2::scale_color_manual(values = cols, limits = names(cols)) +
      ggplot2::scale_shape_manual(values = shps, limits = names(shps)) +
      ggplot2::labs(x = X_LABEL, y = ylab, color = NULL, shape = NULL) +
      hvtiPlotR::theme_hv_manuscript(base_size = 12)
  }
  # The log views are natural logs, as SAS's %KAPLAN takes them (decided 2026-12-07),
  # and the axes print the logs themselves: ln of a time under 1 is negative. Time zero
  # has no log, so a death on the day of operation is left off the log-time views.
  ln_t <- haz[haz$time > 0, , drop = FALSE]
  ln_t$time <- log(ln_t$time)
  ln_h <- haz
  ln_h$cumhaz <- log(ln_h$cumhaz)
  ln_th <- ln_t
  ln_th$cumhaz <- log(ln_th$cumhaz)
  ln_x <- paste0("ln(", X_LABEL, ")")
  patchwork::wrap_plots(
    view(surv, "survival", paste0(.outcome, " (%)")) + ggplot2::scale_y_continuous(labels = function(p) 100 * p),
    view(haz, "cumhaz", "Cumulative hazard"),
    view(ln_t, "cumhaz", "Cumulative hazard") + ggplot2::labs(x = ln_x),
    view(ln_h, "cumhaz", "ln(Cumulative hazard)"),
    # The log-log view is drawn to equal units on both axes, as every log-log figure is
    # (decided 2026-12-09), so a Weibull stretch's slope reads as its shape.
    view(ln_th, "cumhaz", "ln(Cumulative hazard)") + ggplot2::labs(x = ln_x) + ggplot2::coord_fixed(),
    ncol = 2, guides = "collect"
  ) & ggplot2::theme(legend.position = "bottom")
}

# The manuscript figure: the curve in the house theme, with patients at risk beneath it.
# `complement` and `y_label` default to the study choices; `heading` FALSE leaves the
# strata's title off, for the lower panel of a stacked pair.
km_figure <- function(strata = NULL, data = ac_data, complement = COMPLEMENT, y_label = Y_LABEL, heading = TRUE) {
  if (!is.null(strata) && (!strata %in% names(data) || all(is.na(data[[strata]])))) {
    stop("km_figure(): the grouping '", strata, "' is not a column of the data it was given.", call. = FALSE)
  }
  # "both" stacks survival over its complement, each in a panel of its own on one time
  # axis, with one row of patients at risk beneath the two: the curves are never drawn
  # on the same axes (decided 2026-12-07). The row stays at the bottom, under both.
  if (identical(complement, "both")) {
    titles <- if (length(y_label) == 2L) as.list(y_label) else list(NULL, NULL)
    upper <- km_figure(strata, data, complement = FALSE, y_label = titles[[1]])
    lower <- km_figure(strata, data, complement = TRUE, y_label = titles[[2]], heading = FALSE)
    return(patchwork::wrap_plots(upper[[1]] + ggplot2::theme(axis.title.x = ggplot2::element_blank()),
                                 lower[[1]], upper[[2]], ncol = 1) +
             patchwork::plot_layout(heights = c(3, 3, 1)))
  }
  dd <- data[hvtiRtemplates::life_table_keep(data, TIME, EVENT, strata), , drop = FALSE]
  # A subset can leave a grouping with one level, which is one curve; drawn as strata it
  # fails inside the survival fit. The patients with no level are left out, as a grouping leaves them.
  .left <- if (is.null(strata)) NULL else unique(as.character(dd[[strata]]))
  if (length(.left) == 1L) {
    message("km_figure(): the grouping '", strata, "' has one level here, ", .left, ", so it is drawn as one curve.")
    data <- dd
    strata <- NULL
  }
  dd[[EVENT]] <- as.numeric(dd[[EVENT]])
  # The strata in the order the tables list them. A grouping made in Exploration has no
  # table above, and one recoded there has values the table does not list, which as its
  # levels would turn into NA and drop those patients; either takes its own life table's order.
  if (!is.null(strata)) {
    .levels <- attr(strata_fits[[strata]], "counts")$stratum
    .values <- unique(as.character(dd[[strata]]))
    if (is.null(.levels) || !all(.values[!is.na(.values)] %in% as.character(.levels))) {
      .levels <- attr(hvtiRtemplates::life_table(data, TIME, EVENT, strata_col = strata,
                                                 weight_col = CASE_WEIGHT, conf_level = CLEVEL), "counts")$stratum
    }
    dd[[strata]] <- factor(as.character(dd[[strata]]), levels = .levels)
  }
  at <- risk_times(plot_max)
  ticks <- axis_times(plot_max)
  # The numbers at risk are the horizon table's own, patients counted after each time, so the figure
  # and that table agree where a patient is followed to exactly that time. Weighted, the life tables'
  # n_risk is a weighted sum and differs.
  risk <- hvtiRtemplates::life_table_at(data, TIME, EVENT, times = at, strata_col = strata,
                                        weight_col = CASE_WEIGHT, conf_level = CLEVEL)
  risk <- data.frame(strata = if (is.null(strata)) "All" else factor(risk$stratum, levels = levels(dd[[strata]])),
                     report_time = risk$time, n.risk = risk$n_risk)
  # The at-risk rows name the strata as the curves do.
  .lab <- if (!is.null(strata)) .strata_display(strata, levels(dd[[strata]]))
  if (!is.null(strata)) levels(risk$strata) <- unname(.lab$levels)
  hv <- hvtiPlotR::hv_survival(dd, time_col = TIME, event_col = EVENT, group_col = strata,
                               weights_col = CASE_WEIGHT, conf_level = CLEVEL, report_times = at)
  # Weighted, hv_survival() draws robust limits; the band takes the tables' own, %KAPLAN's, so the
  # figure and the tables agree. Its rows are survfit()'s times on the same data, matched by stratum.
  if (!is.null(CASE_WEIGHT)) {
    .lt <- hvtiRtemplates::life_table(dd, TIME, EVENT, strata_col = strata, weight_col = CASE_WEIGHT,
                                      conf_level = CLEVEL, event_only = FALSE)
    .key <- function(s, t) paste(if (is.null(strata)) "All" else as.character(s), sprintf("%.15g", t))
    .m <- match(.key(hv$data$strata, hv$data$time), .key(.lt$stratum, .lt$time))
    if (anyNA(.m[hv$data$time > 0])) stop("km_figure(): the weighted band does not line up with the life table.", call. = FALSE)
    # The curve's start, time 0 at survival 1, is before any event, so its limits are [1, 1]. The life table's
    # time-0 row is after an event at time 0, and only the curve's time-0 event row takes its limits.
    .start <- hv$data$time == 0 & hv$data$surv == 1
    .has <- !is.na(.m) & !.start
    hv$data$lower[.has] <- .lt$cl_lower[.m[.has]]
    hv$data$upper[.has] <- .lt$cl_upper[.m[.has]]
    hv$data$lower[.start] <- 1
    hv$data$upper[.start] <- 1
  }
  # The logit limits are undefined where survival reaches zero, and the band would
  # warn and drop that row; zero is known there, so the band closes on it.
  .zero <- hv$data$surv == 0
  hv$data$lower[.zero] <- 0
  hv$data$upper[.zero] <- 0
  # Under COMPLEMENT every layer drawn from hv$data, the line, the band and the
  # event points, follows the flipped curve.
  if (isTRUE(complement)) hv$data <- .flip_km(hv$data)
  # Straight lines join the events alone, from time zero to the end of follow-up:
  # a censored row between two events would put a corner where survival did not change.
  if (!isTRUE(STEPS)) {
    .last <- !duplicated(hv$data$strata, fromLast = TRUE)
    hv$data <- hv$data[hv$data$time == 0 | hv$data$n.event > 0 | .last, , drop = FALSE]
  }
  # hv_survival() returns the strata as text, which the color and fill scales would
  # sort as text ("1", "10", "2"). The curve, band, bars and at-risk rows all use the
  # tables' order instead, so each stratum keeps one color throughout.
  if (!is.null(strata)) hv$data$strata <- factor(as.character(hv$data$strata), levels = levels(dd[[strata]]))
  # START = "flat": a row at the first event repeating time zero's, so the line
  # holds level until the first event and drops there. Steps are flat already.
  if (identical(START, "flat") && !isTRUE(STEPS)) {
    hv$data <- do.call(rbind, lapply(split(hv$data, hv$data$strata, drop = TRUE), function(x) {
      ev <- which(x$n.event > 0)
      if (!length(ev)) return(x)
      hold <- x[x$time == 0, , drop = FALSE][1, , drop = FALSE]
      hold$time <- x$time[ev[[1]]]
      rbind(x[seq_len(ev[[1]] - 1L), , drop = FALSE], hold, x[ev[[1]]:nrow(x), , drop = FALSE])
    }))
  }
  # EXTEND: each stratum's curve stops at its last event, and `tail` carries that
  # estimate on to the figure's last time. A stratum with no event carries 100% from zero.
  tail <- NULL
  if (isTRUE(EXTEND)) {
    .ends <- lapply(split(hv$data, hv$data$strata, drop = TRUE), function(x) {
      ev <- which(x$n.event > 0)
      x[seq_len(if (length(ev)) max(ev) else 1L), , drop = FALSE]
    })
    hv$data <- do.call(rbind, .ends)
    tail <- do.call(rbind, lapply(.ends, function(x) {
      x <- x[c(nrow(x), nrow(x)), c("time", "surv", "strata"), drop = FALSE]
      x$time[[2]] <- max(plot_max, x$time[[1]])
      x
    }))
  }
  rownames(hv$data) <- NULL
  # The same colors as the page above: black for one curve, red and blue for the first two strata.
  cols <- hvtiRtemplates:::.group_colors(if (is.null(strata)) "All" else levels(dd[[strata]]))
  shps <- hvtiRtemplates:::.group_shapes(names(cols))
  # The curves are solid, every one (decided 2026-12-08): the strata read apart by
  # color, by the shape of their event points and by the label at each curve's end.
  curve <- plot(hv, conf_int = isTRUE(CI_BAND)) +
    ggplot2::scale_color_manual(values = cols) +
    ggplot2::scale_fill_manual(values = cols) +
    # The limits keep a cohort with no event, so no event points, from warning.
    ggplot2::scale_shape_manual(values = shps, limits = names(shps)) +
    # A tick at each X_BREAKS time, or at each time the row beneath counts patients
    # at risk, so every count stands under a tick of its own.
    ggplot2::scale_x_continuous(breaks = ticks, labels = .x_tick_labels(ticks)) +
    # The axes meet at (0, 0) and stop at PLOT_MAX and 100%, with no padding past
    # them. The panel stays clipped: the curve runs on past a PLOT_MAX shorter than
    # follow-up, and only the clip stops it there, at the cost of halving a point
    # that sits on an axis.
    ggplot2::coord_cartesian(xlim = c(0, plot_max), ylim = c(0, 100), expand = FALSE) +
    ggplot2::labs(x = X_LABEL, y = y_label %||% if (isTRUE(complement)) "1 - Kaplan-Meier (%)" else paste0(.outcome, " (%)")) +
    hvtiPlotR::theme_hv_manuscript(base_size = 12)
  # hv_survival()'s plot draws steps; its curve is redrawn as a line. A layer is
  # changed in place, and an hvtiPlotR that draws no step layer is left as it draws.
  if (!isTRUE(STEPS)) for (.l in curve$layers) if (inherits(.l$geom, "GeomStep")) .l$geom <- ggplot2::GeomLine
  # A point at each event under POINTS = "events", so a reader sees where the
  # estimate moves and how often. The "ci" points are drawn with the bars below.
  .pts <- function(x) {
    if (identical(POINTS, "events")) {
      ggplot2::geom_point(ggplot2::aes(shape = .data$strata), data = x[x$n.event > 0, , drop = FALSE], size = 1.2)
    }
  }
  curve <- curve + .pts(hv$data)
  # The carried-on estimate, dashed in each stratum's own color, as opaque as the curve
  # and as wide, the theme's line width for both, so it reads at a glance (the 2026-12-08 review found the faded one
  # hard to see). The dash is what tells it from the curve.
  .tail_layer <- function(x) {
    ggplot2::geom_line(data = x, ggplot2::aes(x = .data$time, y = 100 * .data$surv, color = .data$strata,
                                              group = .data$strata),
                       linetype = "dashed", alpha = 0.8, inherit.aes = FALSE, show.legend = FALSE)
  }
  if (!is.null(tail)) curve <- curve + .tail_layer(tail)
  # Bars at the chosen times, from the same life table as the horizon tables, so a
  # bar and the table row for its time give the same limits.
  bars <- CI_TIMES[CI_TIMES <= plot_max]
  if (length(bars)) {
    ci <- hvtiRtemplates::life_table_at(data, TIME, EVENT, times = bars, strata_col = strata,
                                        weight_col = CASE_WEIGHT, conf_level = CLEVEL)
    ci <- ci[!is.na(ci$cl_lower), , drop = FALSE]
    ci$strata <- if (is.null(strata)) rep("All", nrow(ci)) else factor(ci$stratum, levels = levels(dd[[strata]]))
    # The time asked for, which sets the bars' width below.
    ci$at <- ci$time
    # A straight line between two events leaves the estimate the bar brackets, so
    # the bar moves back to the last event at or before its time, where the line
    # passes through that estimate. Its limits are unchanged: the table's.
    if (!isTRUE(STEPS) && nrow(ci)) {
      ev <- hv$data[hv$data$n.event > 0, , drop = FALSE]
      ci$time <- mapply(function(t, s) {
        v <- ev$time[as.character(ev$strata) == s & ev$time <= t]
        if (length(v)) max(v) else NA_real_
      }, ci$time, as.character(ci$strata))
      ci <- ci[!is.na(ci$time) & !duplicated(ci[c("strata", "time")]), , drop = FALSE]
    }
  }
  if (length(bars) && nrow(ci)) {
    # The table's limits, flipped with the curve under COMPLEMENT.
    ci$bar_lower <- if (isTRUE(complement)) 1 - ci$cl_upper else ci$cl_lower
    ci$bar_upper <- if (isTRUE(complement)) 1 - ci$cl_lower else ci$cl_upper
    ci$bar_estimate <- if (isTRUE(complement)) 1 - ci$survival else ci$survival
    # The strata's bars at one time are dodged apart, across a width that must stay
    # inside the gap to the next chosen time and the distance to zero, or bars for
    # neighboring times interleave and one is drawn before time zero. A fortieth of
    # the axis is the most it takes; close early times take less.
    times <- sort(unique(ci$at))
    span <- min(plot_max / 40, 0.8 * min(c(diff(times), 2 * times[[1]])))
    curve <- curve + ggplot2::geom_errorbar(
      data = ci, ggplot2::aes(x = .data$time, ymin = 100 * .data$bar_lower, ymax = 100 * .data$bar_upper, color = .data$strata),
      # Under straight lines each stratum's bars stand at its own events, not at a
      # shared time, so there is nothing to dodge apart.
      width = span, position = if (isTRUE(STEPS)) ggplot2::position_dodge(width = span) else "identity",
      inherit.aes = FALSE, show.legend = FALSE
    )
    # POINTS = "ci": a point on the curve at each bar, the estimate the bar brackets.
    if (identical(POINTS, "ci")) {
      curve <- curve + ggplot2::geom_point(
        data = ci, ggplot2::aes(x = .data$time, y = 100 * .data$bar_estimate, color = .data$strata, shape = .data$strata),
        size = 1.2, position = if (isTRUE(STEPS)) ggplot2::position_dodge(width = span) else "identity",
        inherit.aes = FALSE
      )
    }
  }
  # Each curve is named where it ends, in its own color, and the figure carries no
  # legend (decided 2026-12-07): a reader finds a stratum on its curve, not in a key.
  # The label stands where the drawn curve leaves the panel: at the stratum's last time,
  # or at PLOT_MAX when follow-up runs past it, at the curve's value there and not at its
  # final one, which an event past PLOT_MAX would put beside another curve. It sits above
  # that point, or below it near 100%, and labels that would overlap are spread apart
  # along the y-axis, in the order of their curves, as few points as it takes.
  if (!is.null(strata)) {
    .path <- rbind(hv$data[c("time", "surv", "strata")], if (!is.null(tail)) tail[c("time", "surv", "strata")])
    .ends <- do.call(rbind, lapply(split(.path, .path$strata, drop = TRUE), function(x) {
      x <- x[order(x$time), , drop = FALSE]
      at <- min(max(x$time), plot_max)
      # Steps hold their level until the next time; straight lines are read between their ends.
      y <- if (nrow(x) == 1L || isTRUE(STEPS)) {
        x$surv[max(which(x$time <= at))]
      } else {
        stats::approx(x$time, x$surv, xout = at, ties = "ordered")$y
      }
      data.frame(time = at, surv = y, strata = x$strata[[1]])
    }))
    .ends$label <- unname(.lab$levels[as.character(.ends$strata)])
    # A label's center, on the 0 to 100 axis: about one line of text above its point,
    # or below it near 100%, then spread to a line and a half apart inside the panel, in
    # the order the curves end: one above 90% and one below would otherwise swap names.
    .ends$label_y <- hvtiRtemplates:::.spread_labels(100 * .ends$surv + ifelse(.ends$surv > 0.9, -4, 4),
                                                     gap = 6, lower = 3, upper = 97, by = .ends$surv)
    curve <- curve +
      ggplot2::geom_text(data = .ends, ggplot2::aes(x = .data$time, y = .data$label_y, label = .data$label,
                                                    color = .data$strata),
                         hjust = 1, size = 3.5, inherit.aes = FALSE, show.legend = FALSE) +
      ggplot2::theme(legend.position = "none")
    if (isTRUE(heading) && !is.null(.lab$heading)) {
      curve <- curve + ggplot2::labs(title = .lab$heading) +
        ggplot2::theme(plot.title = ggplot2::element_text(size = 11))
    }
  }
  # The overall curve's row carries no label (decided 2026-12-09): with one curve
  # there is nothing to tell apart, and "All" beside the counts reads as a stratum.
  out <- hvtiPlotR::hv_atrisk_compose(curve, hvtiPlotR::hv_atrisk(risk, strata_labels = if (is.null(strata)) c(All = "")))
  # The row ends exactly at 0 and PLOT_MAX, like the curve, so the counts there
  # would be cut in half; it is drawn unclipped, keeping the coordinates the
  # composition set to line it up under the curve. hv_atrisk_compose() makes that
  # coordinate system for this row alone, so setting clip on it touches nothing else.
  out[[2]]$coordinates$clip <- "off"
  # The count at 0 is centered on the axis, so the row's labels stand clear of it.
  out[[2]] <- out[[2]] + ggplot2::theme(axis.text.y.left = ggplot2::element_text(margin = ggplot2::margin(r = 14)))
  # The row is titled, as a journal figure titles it, so a reader knows the counts
  # are patients still at risk at each tick and not events. "NO. at risk", as the
  # room asked on 2026-12-09.
  out[[2]] <- out[[2]] + ggplot2::labs(title = "NO. at risk") +
    ggplot2::theme(plot.title = ggplot2::element_text(size = 11), plot.title.position = "plot")
  out
}

# What an Exploration pair checks before it shows a subset: the grouping may not be an identifier,
# and the notice names what the subset's table and figure let a reader learn about one patient, as
# the standard sections do. It returns the notice for the pair's table chunk to print.
explore_check <- function(data, by = NULL) {
  .selection <- attr(job_data$record, "selection")
  hvtiRtemplates:::.refuse_display(by, hvtiRtemplates:::.no_values(ac_data, .selection$id, .selection$key), ".by")
  .rows <- !is.na(data[[TIME]]) & !is.na(data[[EVENT]])
  .times <- sort(unique(c(grid, risk_times(plot_max))))
  .at_risk <- function(strata, column) {
    hvtiRtemplates:::.identifiability_counts(
      hvtiRtemplates::life_table_at(data, TIME, EVENT, times = .times, strata_col = strata, weight_col = CASE_WEIGHT,
                                    conf_level = CLEVEL)$n_risk,
      column, check = "at_risk"
    )
  }
  hvtiRtemplates:::.identifiability_notice(do.call(rbind, c(
    list(hvtiRtemplates:::.identifiability_check(data[.rows, , drop = FALSE], by, cells = by, extremes = TIME, within = by),
         .at_risk(NULL, "all patients")),
    lapply(by, function(v) .at_risk(v, v))
  )))
}
```

Code

``` r
km_views(km)
```

![](assets/3ab3e4c8fa643b8a4f54e804d63a4368.png)

Figure 1: Overall: survival and the cumulative hazard on four scales

Code

``` r
.fig <- km_figure()
save_figure(.fig, "ac-survival", width = 6, height = if (.both) 8.5 else 5)
hvtiRtemplates:::.record_exhibit(set_path("graphs", "ac-survival.png"), "figure")
.fig
```

![](assets/c4163b74df3a197d77662f777349a5c6.png)

Figure 2: Overall survival, with patients at risk

Code

``` r
# unnumbered: each child chunk below carries its own label and caption
for (v in names(strata_fits)) {
  .views <- km_views(strata_fits[[v]])
  .child(paste("fig km views", v), paste0("By ", v, ": ", .outcome_lc, " and the cumulative hazard on four scales"),
         ".views", opts = c("#| fig-width: 9.75", "#| fig-height: 12"))
  .fig <- km_figure(v)
  save_figure(.fig, paste0("ac-survival-", v), width = 6, height = if (.both) 8.5 else 5)
  .child(paste("fig km survival", v), .cap_km_survival_by(v), ".fig",
         opts = paste("#| fig-height:", if (.both) 11 else 7.5))
}
```

Code

``` r
.views
```

![](assets/0b5c4ffed8bf0df0e2758ef5b8a98fd7.png)

Figure 3: By lvef_grp: survival and the cumulative hazard on four scales

Code

``` r
.fig
```

![](assets/3cc63ebbad6d7e2c32653a5973faaec5.png)

Figure 4: Survival by lvef_grp, with patients at risk

Code

``` r
.views
```

![](assets/c9d950f78bf12a3922e0efcd3232fdfb.png)

Figure 5: By hx_chf: survival and the cumulative hazard on four scales

Code

``` r
.fig
```

![](assets/122928742b1461920413214dd9a33cd9.png)

Figure 6: Survival by hx_chf, with patients at risk

## Exploration

NoteNot part of the standard analysis

The curves below are a place to look at the data: a subgroup, a grouping
the study choices do not name, a cutpoint to try. All six chunks ship
with `#| eval: false`, so an untouched report shows only their folded
code. Turn a pair on by removing that line from both its chunks (the
table reads the curve chunk’s `.x` and `.by`); it then renders with the
report and is saved nowhere, so none can reach a manuscript without a
decision. A subgroup you will report gets its own job, with its WHERE;
ask the questions here first.

Code

``` r
# Change the rows to look at; ac_data is the job's cohort, after WHERE and Derived strata.
.x <- ac_data
# Change the grouping column: made here if the data lacks it, or NULL for one curve.
#   .x$older <- ifelse(.x$age >= 70, "70 and older", "under 70"); .by <- "older"
.by <- NULL
# Refuses an identifier grouping, and finds what the subset lets a reader learn about one patient.
.note <- explore_check(.x, .by)
km_figure(.by, data = .x)
```

Code

``` r
# The identifiability notice for the curve above, then its horizons, read from the same life table.
cat(.note)
knitr::kable(as_percent(hvtiRtemplates::life_table_at(.x, TIME, EVENT, times = grid, labels = labs,
                                                      strata_col = .by,
                                                      weight_col = CASE_WEIGHT, conf_level = CLEVEL)), row.names = FALSE, digits = 4)
```

Code

``` r
# Change the rows to look at; ac_data is the job's cohort, after WHERE and Derived strata.
.x <- ac_data
# Change the grouping column: made here if the data lacks it, or NULL for one curve.
#   .x$older <- ifelse(.x$age >= 70, "70 and older", "under 70"); .by <- "older"
.by <- NULL
# Refuses an identifier grouping, and finds what the subset lets a reader learn about one patient.
.note <- explore_check(.x, .by)
km_figure(.by, data = .x)
```

Code

``` r
# The identifiability notice for the curve above, then its horizons, read from the same life table.
cat(.note)
knitr::kable(as_percent(hvtiRtemplates::life_table_at(.x, TIME, EVENT, times = grid, labels = labs,
                                                      strata_col = .by,
                                                      weight_col = CASE_WEIGHT, conf_level = CLEVEL)), row.names = FALSE, digits = 4)
```

Code

``` r
# Change the rows to look at; ac_data is the job's cohort, after WHERE and Derived strata.
.x <- ac_data
# Change the grouping column: made here if the data lacks it, or NULL for one curve.
#   .x$older <- ifelse(.x$age >= 70, "70 and older", "under 70"); .by <- "older"
.by <- NULL
# Refuses an identifier grouping, and finds what the subset lets a reader learn about one patient.
.note <- explore_check(.x, .by)
km_figure(.by, data = .x)
```

Code

``` r
# The identifiability notice for the curve above, then its horizons, read from the same life table.
cat(.note)
knitr::kable(as_percent(hvtiRtemplates::life_table_at(.x, TIME, EVENT, times = grid, labels = labs,
                                                      strata_col = .by,
                                                      weight_col = CASE_WEIGHT, conf_level = CLEVEL)), row.names = FALSE, digits = 4)
```

Code

``` r
# The paragraph an ar analysis report pastes into its Methods slot, filled from
# this job's own choices. A report whose pasted copy no longer matches it says so.
# Reword it here when the template's method changes, not in each study.
# Counted over the rows analyzed: a row missing its time or event is not.
.analyzed <- !is.na(ac_data[[TIME]]) & !is.na(ac_data[[EVENT]])
# Weighted, a patient of weight zero counts for nothing, as in the life tables.
if (!is.null(CASE_WEIGHT)) .analyzed <- .analyzed & ac_data[[CASE_WEIGHT]] > 0
.n <- sum(.analyzed)
.events <- sum(as.numeric(ac_data[[EVENT]][.analyzed]) == 1)
hvtiRtemplates:::.save_exhibit(list(n = .n, events = .events), "value", set_path("estimates", "ac-methods.rds"))
hvtiRtemplates:::.methods_text(sprintf(
  "%s was estimated by the Kaplan-Meier method%s, with %s%% confidence limits, from %d patients with %d events.",
  .outcome,
  if (is.null(CASE_WEIGHT)) "" else sprintf(", each patient weighted by %s (the limits read each weight as that many patients)",
                                            CASE_WEIGHT),
  format(round(100 * CLEVEL, 1)), .n, .events
))
```

## About this run

| Group | Item | Value |
|:---|:---|:---|
| Run | Started | 2026-12-18 14:43:48 EST |
|  | Ended | 2026-12-18 14:43:54 EST |
|  | Duration | 6 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Identifiability | at_risk: `lvef_grp` | 2 |
|  | at_risk: `hx_chf` | 1 |
| Job | File | ac.dead.hz.qmd |
|  | Template | ac |
|  | Subject | dead |
|  | Type | hz |
|  | hvtiRtemplates | 1.7.7 |
| Dataset `built` | Version file | built_20261218.parquet |
|  | Version date | 2026-12-18 |
|  | Source file | built.rds |
|  | Rows kept | 800 rows on 800 patients |
|  | WHERE | none |
|  | sha256 | d99147a5c095 |
|  | Manifest | current |
| Reproducibility | renv | not active |
|  | Packages | hvtiRutilities 1.5.33, patchwork 1.3.2, TemporalHazard 1.4.2, hvtiPlotR 2.8.29 |
