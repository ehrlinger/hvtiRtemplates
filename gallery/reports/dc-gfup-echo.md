# Goodness of follow-up

# Goodness of follow-up

Published

2026-12-19 10:48

Replaces `descriptive/dc.gfup`.

A `dc-gfup` job checks follow-up before time-related analyses. We
summarize the full cohort and the event and censored subsets, review
missing, negative and zero intervals, then draw the
goodness-of-follow-up figure. Follow-up units must be years. The
potential follow-up, how much follow-up the close date allows, is
computed here from the operation year and the close date.

The tables describe recorded follow-up. The figure measures it against a
close date: every patient is one point, the year of operation across and
the follow-up recorded for them up, blue while alive and red once dead.
The dashed diagonal is the follow-up a patient **could** have had, from
their operation to the close date. A censored patient far below the
diagonal is someone whose follow-up stopped early, and a band of them is
a follow-up problem to settle before any time-related analysis.

The figure is `hvtiPlotR::hv_followup_panels()`, which the EDA report
also calls, so its follow-up panels are these. It was the separate
`dp-gfup` job, since removed in favor of this one.

Code

``` r
# unnumbered: setup, and the box under the title
SUBJECT <- "cohort"
TYPE    <- "echo"
.in <- knitr::current_input(dir = TRUE)
suppressPackageStartupMessages({
  library(hvtiRutilities)
  library(hvtiPlotR)
  library(ggplot2)
})
if (utils::packageVersion("hvtiRutilities") < "1.5.27") {
  stop("This job needs hvtiRutilities >= 1.5.27 for followup_check()'s 15th and 85th percentiles and the *_col(s) names; ",
       utils::packageVersion("hvtiRutilities"), " is installed.", call. = FALSE)
}
if (utils::packageVersion("hvtiPlotR") < "2.8.29") {
  stop("This job needs hvtiPlotR >= 2.8.29 (the package floor) for hv_followup_panels()'s echo follow-up (echo, id_col, echo_by), ",
       "its competing events, and the red and blue its captions name; ", utils::packageVersion("hvtiPlotR"),
       " is installed.", call. = FALSE)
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
# The draft banners, if any, and the box under the title, after all the code above.
.job$notice
```

**final** · data `built` `built_20261219.parquet`, dated 2026-12-19 ·
rendered by gallery on gallery · hvtiRtemplates 1.7.8

## Study choices

Set the values in this chunk before rendering.

Code

``` r
# Demo: the dataset this job reads, by the name _study.yml registers it under.
# "built" is the study's built dataset, whatever its file is called. A file name
# with its extension, such as "match_set.rds", reads an unregistered file from
# the study's datasets folder, and marks the report a draft.
# MIGRATE-BEGIN: dc-gfup-data
DATASET <- "built"
# MIGRATE-END: dc-gfup-data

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
#     breaks it. This job needs one row per
#     patient, so a long JOIN without REDUCE stops here.
#   JOIN_KEY: overrides the joined dataset's registered key.
JOIN <- NULL
JOIN_VARS <- NULL
REDUCE <- NULL
JOIN_KEY <- NULL

# MIGRATE-BEGIN: dc-gfup-config
EVENT <- "dead"       # Demo: binary event indicator, 1=event and 0=censored
FOLLOWUP <- "iv_dead" # Demo: follow-up interval(s) this job checks, in years
IDENTIFIER <- NULL    # Demo: a column to list suspicious rows with on the console, never in the report
MAX_REVIEW_ROWS <- 25 # the most suspicious rows the review table lists, in source order
# MIGRATE-END: dc-gfup-config
# Demo: NULL, or a column to summarize follow-up by, such as an era, a procedure or a
# treatment arm. The report adds a table with a row per interval and group, and a
# figure per panel with a facet for each group the panel function can draw; one it
# refuses, such as a group with no operation years, is named under the figure.
# Patients with no value for it are a
# group of their own, "(missing)", so the groups add up to the cohort. A column that
# identifies patients is refused, and so is a KEY column, each with its reason.
GROUP <- NULL
# Demo: optional event-coding cross-tabs, each a vector of column names.
# Missing values are shown. Use list() when no additional checks are needed.
CHECKS <- list()

# The figure. These are dc-eda's follow-up choices, and mean what they mean there.
# Demo: the years-since-origin interval to the operation. The origin it counts
# from differs between studies, and a wrong one slides every point along the
# x-axis without any other symptom, which is why the operation years are
# checked and printed below.
OPYRS <- "iv_opyrs"
# Demo: the operation date column. Each patient's date less OPYRS gives the
# origin, so ORIGIN_YEAR <- NULL reads it from the data, and every patient with
# a date is checked against it; those without one are counted as unchecked.
# Set ORIGIN_YEAR to a calendar year, such as 1990, and it is checked against
# the data instead, stopping on a disagreement. Only with OPDATE <- NULL, for a
# study that has no operation date, is ORIGIN_YEAR used unchecked.
OPDATE <- "dt_surg"
ORIGIN_YEAR <- NULL

# Demo: the close date of follow-up, as.Date("YYYY-MM-DD"). NULL estimates it
# as the latest operation date plus follow-up in the data, or plus an echo
# interval when ECHO or ECHO_TIME is set, which is the date follow-up is known
# to reach, not the date it was closed; the report says which one it drew.
CLOSE_DATE <- as.Date("2025-12-31")

# Demo: one entry per death panel. `status` is the 1/0 death indicator and
# `time` its follow-up in years; the default draws the same columns as the
# EVENT and FOLLOWUP defaults above. A study that ascertains deaths two ways draws both,
# for example
#   systematic = list(status = "deads", time = "iv_deads", title = "Systematic deaths")
# A non-fatal event drawn on its own, without death, is a panel too; `levels`
# names its two groups, censored first, in place of Alive and Dead:
#   reop = list(status = "ev_reop", time = "iv_reop", title = "Reoperation",
#               levels = c("No reoperation", "Reoperation"))
# EVENT above must be drawn by one entry here or in EVENTS below, or the
# report's table and its figures describe different events.
PANELS <- list(
  all = list(status = "dead", time = "iv_dead", title = "All deaths")
)

# Demo: optional event panels, one entry per panel. `event` and `time` are the
# event's indicator and interval; `death` and `death_time` the death it
# competes with. A flagged event counts only when it comes strictly before
# death, so ties go to death. list() draws none. For example
#   reop = list(event = "ev_reop", time = "iv_reop", death = "dead",
#               death_time = "iv_dead", label = "Reoperation")
# Competing non-fatal events share one panel when `event`, `time` and `label`
# are vectors, one element per event and at most four; `death` and
# `death_time` stay single. Each patient shows the earliest event before death,
# and a tie between two events goes to the one listed first, so list the event
# that should win a tie first:
#   nonfatal = list(event = c("ev_reop", "ev_stroke"), time = c("iv_reop", "iv_stroke"),
#                   death = "dead", death_time = "iv_dead", label = c("Reoperation", "Stroke"))
EVENTS <- list(reop = list(event = "reop", time = "iv_reop", death = "dead", death_time = "iv_dead", label = "Reoperation"))

# Demo: NULL draws no echoes. Name the column holding each patient's echo
# interval in years, such as "iv_echo" from a JOIN reduced to one echo per
# patient, to mark it on every panel with a gray tick. A patient with no echo
# (NA) gets no tick. ECHO_TIME below draws the ticks too; set one, not both.
# With hvtiPlotR 2.8.29 this per-patient route also builds the echo table, which
# can warn of echoes after death or negative intervals, and with no CLOSE_DATE
# the latest echo now extends the estimated close date, which moves the diagonal
# and the window and potential tables.
ECHO <- NULL

# Demo: NULL, or the echo dataset _study.yml registers, one row per echo. It is
# read on its own, so the cohort above stays one row per patient, and it gives
# the echo follow-up section every echo rather than the last. It carries the same
# ID column as the cohort, at the same unit (patient or operation): an echo is
# matched to its patient through it.
ECHO_DATA <- "echo"
# Demo: with ECHO_DATA, rows of it to keep, dplyr::filter() style, such as the
# transthoracic echoes alone, or NULL for all. An echo type the analysis will
# not use makes echo follow-up look better than it is. Written as WHERE is:
#   ECHO_WHERE <- quote(echo_type == "TTE")
#   ECHO_WHERE <- rlang::exprs(echo_type == "TTE", iv_echo > 0)
# A condition on the ID column is refused, as in WHERE.
ECHO_WHERE <- NULL
# Demo: the echo interval in years from the operation: a column of ECHO_DATA
# when it is set, otherwise of the cohort (each patient's last echo). NULL
# draws no echo follow-up section. Read from the cohort, it needs one row per
# ID, so a cohort with two rows for one patient stops.
ECHO_TIME <- "iv_echo"
# Demo: with ECHO_DATA, the columns that identify one echo in it. NULL means ID
# with ECHO_TIME, which holds unless a patient has two echoes on the same day (a
# transthoracic and a transesophageal echo, say); then add the column that
# tells them apart, such as the echo type or its record number. An echo with a
# missing or infinite interval is dropped before the key is checked, since it
# cannot be placed.
ECHO_KEY <- NULL
# Demo: with no ECHO_DATA, the cohort column holding each patient's echo count,
# for the echoes-per-patient figure; NULL draws no count figure. Ignored with
# ECHO_DATA, where the count is derived.
ECHO_COUNT <- NULL
# Demo: NULL, or the name of one EVENTS entry, such as "reop". Its outcome
# colors the echo figures, and an echo after that event is dropped, because it
# measures the new valve; an echo on the event day is kept. With one echo per
# patient (no ECHO_DATA) there is no other echo to keep, so a patient whose last
# echo is after the event leaves the echo section whole.
ECHO_BY <- "reop"
# Demo: TRUE draws each patient's percentage of potential follow-up, per panel
# and for echo: for patients alive at last follow-up on a death panel, alive with
# no event on an event panel.
POTENTIAL <- TRUE

# Demo: point transparency. 0.5 lets a dense cohort read as a distribution
# rather than a blob; raise it for a small one.
ALPHA <- 0.5

# Demo: the years between ticks, on the year-of-operation axis (X_TICK_BY) and the
# follow-up axis (Y_TICK_BY), such as 2 for a ten-year study or 5 or 10 for a long
# one. NULL leaves ggplot's own choice. Each tick falls on a multiple of the step.
X_TICK_BY <- NULL
Y_TICK_BY <- NULL

# Demo: TRUE draws a legend naming the marks, in the corner above the diagonal
# where no patient can be. FALSE leaves the key to the caption, which names the
# marks either way.
LEGEND <- FALSE

# Demo: NULL draws the house colors through hvtiPlotR::scale_color_hv(): dead
# red, alive blue and non-fatal events green, then reddish purple, olive
# and black, all colorblind safe. Name alive, dead and event to choose your own;
# c(alive = "#377EB8", dead = "#E41A1C", event = "#4DAF4A") is ColorBrewer
# Set1, what these jobs drew before 1.2.3. For competing events, repeat event,
# one color per event in the order EVENTS lists them, as many as the largest
# panel has: c(alive = ..., dead = ..., event = ..., event = ...).
# Each figure caption names these colors, so choosing your own means naming them
# in the caption key too, where the figures are drawn.
COLORS <- NULL

# Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher);
# options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package.
# SAVE_FIGURES <- FALSE saves none; FIGURES keeps only the figures whose names
# start with one of its entries, e.g. FIGURES <- c("dc-gfup"). The names are the
# file names, listed for each template in the templates README.
SAVE_FIGURES <- TRUE
FIGURES <- NULL
```

## Data

Code

``` r
hvtiRutilities::verify_manifest(file.path(.root, "manifest.yaml"))
.cfg <- study_config(start = .root, require_data = hvtiRtemplates:::.needs_study_dataset(DATASET, ANALYSIS_SET))
job_data <- hvtiRtemplates::read_job_data(.cfg, dataset = DATASET, analysis_set = ANALYSIS_SET,
                                          where = WHERE, id_col = ID, key_cols = KEY, join = JOIN, join_cols = JOIN_VARS,
                                          reduce = REDUCE, join_key_cols = JOIN_KEY, one_row_per_patient = TRUE)
# The cohort is dc_data, not d: the name stays put when chunks from another job run in
# the same R session, so the console can always ask of it, e.g. table(dc_data$female).
dc_data <- job_data$data
.provenance_data <- c(if (exists(".provenance_data")) .provenance_data else list(), list(job_data$provenance),
                      if (!is.null(job_data$provenance_join)) list(job_data$provenance_join))
knitr::kable(job_data$record, col.names = c("Data", ""))
```

| Data                |                                          |
|:--------------------|:-----------------------------------------|
| Source              | dataset `built` (built_20261219.parquet) |
| Rows read           | 800                                      |
| ID                  | `patient_id`                             |
| Identifiers dropped | none                                     |
| Rows kept           | 800 rows on 800 patients                 |

Table 1: The data this job read

Code

``` r
# unnumbered: reads the echo dataset; the echo follow-up section reports it
# Read on its own and long, one row per echo; hv_followup_panels() matches each
# echo to its patient through ID. ECHO_TIME then names a column of the echo
# dataset; without ECHO_DATA it names a cohort column, the per-patient route.
echo_data <- echo_counts <- NULL
echo_infinite <- 0L
if (!is.null(ECHO_DATA)) {
  if (is.null(ECHO_TIME)) stop("ECHO_DATA is set; name its echo interval column in ECHO_TIME.", call. = FALSE)
  # An echo with no interval, or an infinite one, cannot be placed, and two of them for one patient would repeat
  # the key; it is dropped first, and the data record counts it among the rows WHERE removed.
  .echo_where <- c(list(rlang::expr(is.finite(!!rlang::sym(ECHO_TIME)))),
                   if (is.call(ECHO_WHERE) || is.name(ECHO_WHERE)) list(ECHO_WHERE) else ECHO_WHERE)
  # read_job_data() words its key errors for the cohort's KEY, but the echoes are keyed by ECHO_KEY, the choice to
  # edit here, and two echoes on one day need the column that tells them apart, not a visit time.
  echo_job <- tryCatch(
    hvtiRtemplates::read_job_data(.cfg, dataset = ECHO_DATA, where = .echo_where, id_col = ID,
                                  key_cols = if (is.null(ECHO_KEY)) c(ID, ECHO_TIME) else ECHO_KEY),
    error = function(e) {
      msg <- sub("for repeated measures add the visit time or date, for example KEY <- c(ID, \"iv_echo\").",
                 paste("two echoes on one day need the column that tells them apart, for example",
                       "ECHO_KEY <- c(ID, ECHO_TIME, \"echo_type\")."),
                 conditionMessage(e), fixed = TRUE)
      # The condition itself is raised again, so its class (an ECHO_WHERE refusal, say) still reaches a handler.
      e$message <- gsub("\\bKEY\\b", "ECHO_KEY", msg, perl = TRUE)
      stop(e)
    }
  )
  # The record names the rows read and, step by step, those each condition removed: the first condition is the
  # interval filter above, the rest are ECHO_WHERE's. The echo section reports them, so none leaves unseen.
  .rec <- echo_job$record
  .removed <- as.integer(sub("^removed ([0-9]+).*$", "\\1", .rec$value[grepl("^removed ", .rec$value)]))
  if (length(.removed) != length(.echo_where)) stop("The echo data record does not list every ECHO_WHERE step.", call. = FALSE)
  echo_data <- echo_job$data
  # Echoes of patients outside the cohort (WHERE or ANALYSIS_SET removed them) match no patient here and are
  # left out, as the group loop leaves them out of a group.
  .in_cohort <- echo_data[[ID]] %in% dc_data[[ID]]
  # An ID held as text in one dataset and as a number in the other ("002" against 2) matches nothing, and its
  # echoes count as outside the cohort. The count says so only when one of them would have matched as text, its
  # spaces and leading zeros aside, so a genuine outsider beside a factor or text ID raises no false hint.
  .kind <- function(x) if (is.numeric(x)) "numeric" else class(x)[1L]
  .as_text <- function(x) sub("^0+(?=.)", "", trimws(as.character(x)), perl = TRUE)
  .would_match <- any(.as_text(echo_data[[ID]][!.in_cohort]) %in% .as_text(dc_data[[ID]]))
  .id_note <- if (.kind(dc_data[[ID]]) != .kind(echo_data[[ID]]) && .would_match) {
    paste0(" (", ID, " is ", .kind(dc_data[[ID]]), " in the cohort and ", .kind(echo_data[[ID]]),
           " in ECHO_DATA, so an ID such as \"002\" does not match 2)")
  }
  echo_data <- echo_data[.in_cohort, , drop = FALSE]
  if (!nrow(echo_data)) {
    stop("No echo in ECHO_DATA belongs to a patient of this cohort", .id_note, ". Check ECHO_DATA and ECHO_WHERE ",
         "against the cohort that WHERE and ANALYSIS_SET leave.", call. = FALSE)
  }
  echo_counts <- list(read = as.integer(gsub("[^0-9]", "", .rec$value[.rec$step == "Rows read"])),
                      no_interval = .removed[1L], where = sum(.removed[-1L]), outside = sum(!.in_cohort))
  attr(echo_counts, "id_note") <- .id_note
  .provenance_data <- c(.provenance_data, list(echo_job$provenance))
}
echo_given <- !is.null(ECHO_TIME)
# With no ECHO_DATA each patient's echo and echo count are read from their own cohort row, so two rows for one ID
# would give the count to the first row alone.
if (echo_given && is.null(ECHO_DATA)) {
  .repeats <- sum(duplicated(dc_data[[ID]]))
  if (.repeats) {
    stop(.repeats, if (.repeats == 1L) " value of ID repeats" else " values of ID repeat", " in the cohort. With no ",
         "ECHO_DATA each patient's echo is read from their one cohort row, so the cohort must hold one row per ID: ",
         "read the echoes from ECHO_DATA instead, or give each patient one row.", call. = FALSE)
  }
  # An infinite interval cannot be placed, as on the long route, where it is dropped with the missing ones; here it
  # is set missing, which draws no echo for that patient, and the echo summary counts it.
  if (ECHO_TIME %in% names(dc_data) && is.numeric(dc_data[[ECHO_TIME]])) {
    .infinite <- is.infinite(dc_data[[ECHO_TIME]])
    echo_infinite <- sum(.infinite)
    dc_data[[ECHO_TIME]][.infinite] <- NA
  }
}
```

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

## Follow-up checks

One row per follow-up interval and patient group: every patient, those
with the event and those censored. A patient with no event status counts
among all patients only, and the report says how many there are. The
15th, 75th, 85th and 90th percentiles and the median are SAS
`QNTLDEF=5`, as `proc_means()` computes them, and `total` is the group’s
follow-up summed, in patient-years, the figure a paper reports as total
follow-up. Suspicious rows have missing event status or at least one
missing, negative or zero interval. The local review prints at most
`MAX_REVIEW_ROWS` of them, in source order, with only the selected
fields. Identifiers stay out until you select one; check the output
before sharing a report that contains an identifier.

Code

``` r
# The statistics the follow-up table shows, total follow-up (sum) included, in
# patient-years; dc-eda carries the same line.
.followup_stats <- c("n", "nmiss", "mean", "std", "min", "p15", "median", "p75", "p85", "p90", "max", "sum")
# The checks are hvtiRutilities::followup_check(), the function the EDA report
# calls too, so the two reports cannot disagree. It checks every choice above
# before computing anything, and names every missing column at once.
fc <- hvtiRutilities::followup_check(dc_data, time_cols = FOLLOWUP, event_col = EVENT, id_col = IDENTIFIER,
                                     max_rows = MAX_REVIEW_ROWS, stats = .followup_stats)
cohort_counts <- fc$cohort
review_rows <- fc$review
# The report shows no identifier. Named here, it goes with its rows to the console,
# on stderr(), which knitr does not collect.
if (!is.null(IDENTIFIER)) {
  utils::write.table(review_rows, stderr(), row.names = FALSE, quote = FALSE)
  review_rows <- review_rows[setdiff(names(review_rows), setdiff(IDENTIFIER, c(EVENT, FOLLOWUP)))]
}
# followup_check() returns the group counts (one row), the interval checks for all
# patients, a proc_means() table for each group, and the suspicious rows. This
# is the means as one table, a row per interval and group. The counts are each group's n, the
# negative and zero checks are counted within each group, and the summaries are
# proc_means()'s alone, so there is one quantile definition, not two. dc-eda
# carries the same function; test-dc-eda.R keeps the two from drifting.
.followup_table <- function(fc, d, event) {
  ev <- d[[event]]
  groups <- c(full = "All patients", event = "Event", censored = "Censored")
  rows <- lapply(names(groups), function(g) {
    m <- fc$means[[g]]
    keep <- switch(g, full = rep(TRUE, nrow(d)), event = !is.na(ev) & ev == 1, censored = !is.na(ev) & ev == 0)
    count <- function(test) vapply(m$variable, function(v) sum(test(d[[v]][keep]), na.rm = TRUE), integer(1L))
    data.frame(interval = m$variable, patients = groups[[g]], n = m$n, missing = m$nmiss,
               negative = count(function(x) x < 0), zero = count(function(x) x == 0),
               mean = m$mean, sd = m$std, min = m$min, p15 = m$p15, median = m$median,
               p75 = m$p75, p85 = m$p85, p90 = m$p90, max = m$max, total = m$sum, row.names = NULL)
  })
  out <- do.call(rbind, rows)
  out[order(match(out$interval, unique(out$interval))), , drop = FALSE]
}
followup_table <- .followup_table(fc, dc_data, EVENT)
```

Code

``` r
knitr::kable(followup_table, row.names = FALSE, digits = 3)
```

| interval | patients | n | missing | negative | zero | mean | sd | min | p15 | median | p75 | p85 | p90 | max | total |
|:---|:---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| iv_dead | All patients | 800 | 0 | 0 | 0 | 9.479 | 8.087 | 0 | 1.538 | 7.137 | 14.286 | 18.964 | 22.244 | 34.604 | 7583.503 |
| iv_dead | Event | 445 | 0 | 0 | 0 | 7.064 | 6.403 | 0 | 0.957 | 5.022 | 11.120 | 14.135 | 17.266 | 26.513 | 3143.312 |
| iv_dead | Censored | 355 | 0 | 0 | 0 | 12.508 | 8.926 | 0 | 2.987 | 10.221 | 18.923 | 24.694 | 25.908 | 34.604 | 4440.190 |

Table 2: Follow-up by interval and patient group: missing, negative and
zero values, and the distribution (years)

Code

``` r
# unnumbered: two sentences, printed only when they have something to say
if (cohort_counts$missing_event > 0L) {
  cat(cohort_counts$missing_event, " patient(s) have no event status, so they count among all patients ",
      "but neither the event nor the censored group.\n\n", sep = "")
}
.n_suspicious <- attr(fc, "n_suspicious")
if (.n_suspicious == 0L) {
  cat("No suspicious rows: every patient has an event status, and every interval is present and positive.\n\n")
} else if (.n_suspicious > nrow(review_rows)) {
  cat(.n_suspicious, " suspicious rows; the table shows the first ", nrow(review_rows), ".\n\n", sep = "")
}
```

No suspicious rows: every patient has an event status, and every
interval is present and positive.

When `GROUP` names a column, the follow-up of every patient is also
summarized within each of its groups, with the same statistics and
percentiles as the table above. The event and censored split stays in
that table.

The migration report preserves legacy sort orders, date arithmetic and
includes for review; none establishes an equivalent follow-up definition
by itself.

## Operation years and the close date

Code

``` r
# unnumbered: computes the follow-up window; the table chunk below shows it
# hvtiPlotR::hv_followup_panels() checks every panel and event against the data,
# names every missing column at once, refuses a name used twice and the
# wrong-origin mistake, and works out the window the panels share: from
# 1 January of the origin year, where hv_followup() draws its diagonal, to the last
# operation. The EDA report calls the same function, so its panels are these.
# A refusal does not stop a draft: the tables above are the follow-up check and
# do not depend on the figure, so the refusal is reported where the figure would
# be, and the render carries on. It is also raised as a warning, so a console
# render says so too.
# A hard stop, unlike the refusals below: two choices that draw the same ticks are a mistake in the
# choices, not a figure the data refuses, and a draft would carry the ambiguity.
if (!is.null(ECHO) && !is.null(ECHO_TIME)) {
  stop("Set ECHO for the gray ticks alone, or ECHO_TIME for the echo follow-up section, which draws them too; ",
       "not both.", call. = FALSE)
}
if (!is.null(ECHO_BY) && is.null(ECHO_TIME)) {
  stop("ECHO_BY needs ECHO_TIME: it splits the echo follow-up section, which ECHO alone does not draw. ",
       "Name the echo interval in ECHO_TIME (and leave ECHO NULL).", call. = FALSE)
}
panel_counts <- list()
fp <- tryCatch(
  hvtiPlotR::hv_followup_panels(dc_data, opyrs_col = OPYRS, origin_year = ORIGIN_YEAR, opdate_col = OPDATE,
                                panels = PANELS, events = EVENTS, close_date = CLOSE_DATE,
                                echo = echo_data, echo_time_col = if (echo_given) ECHO_TIME else ECHO,
                                id_col = if (echo_given) ID else NULL, echo_by = ECHO_BY,
                                echo_count_col = if (is.null(echo_data)) ECHO_COUNT else NULL),
  error = function(e) e
)
figure_drawn <- !inherits(fp, "error")
if (figure_drawn) {
  # The origin the panels used, read from OPDATE when ORIGIN_YEAR is NULL; the
  # code below, each GROUP's panels and the run record take it from here.
  .origin_year <- fp$meta$origin_year
  close_date <- fp$meta$close_date
  # Name the edit point a reader can find in this file, not the function's argument. With an echo choice the
  # latest echo counts as follow-up too, which hvtiPlotR's own wording does not say, so the reader is told.
  close_source <- if (!is.null(CLOSE_DATE)) {
    "set in CLOSE_DATE"
  } else if (!is.null(ECHO) || echo_given) {
    "estimated: the latest operation plus follow-up or echo interval in the data, so the latest echo can set it"
  } else {
    fp$meta$close_source
  }
  # A patient with an operation year but no operation date is drawn at the origin above,
  # which nothing about that patient confirms. Count them, so the window table and a
  # warning say how many points rest on an unchecked origin.
  .unchecked <- if (is.null(OPDATE)) NULL else sum(!is.na(dc_data[[OPYRS]]) & is.na(dc_data[[OPDATE]]))
  if (isTRUE(.unchecked > 0)) {
    warning(.unchecked, " patient(s) have ", OPYRS, " but no ", OPDATE, ", so their origin is not ",
            "checked against the operation date.", call. = FALSE)
  }
} else {
  # A final render (render_job(final = TRUE), which sets HVTI_TEMPLATE_STRICT)
  # is the accepted result, and an accepted follow-up report has its figure.
  if (!tolower(Sys.getenv("HVTI_TEMPLATE_STRICT")) %in% c("", "0", "false", "no")) {
    stop("The goodness-of-follow-up figure was not drawn: ", conditionMessage(fp),
         "\nThis render stops because HVTI_TEMPLATE_STRICT is set; a draft render reports it and carries on.",
         call. = FALSE)
  }
  warning("The goodness-of-follow-up figure was not drawn: ", conditionMessage(fp), call. = FALSE)
  # The box under the title was printed before this was known; the end table says draft.
  hvtiRtemplates:::.run_mark_draft("the goodness-of-follow-up figure was not drawn")
  close_date <- NA
  close_source <- paste("not drawn:", conditionMessage(fp))
}
# GROUP: every group's panels drawn on their own, against the cohort's close date and
# origin so each facet's diagonal is the cohort's. The cohort call above already checked
# every patient with an operation date against that origin, so a group is not asked to
# derive it again, and a group whose operation dates are all missing still gets its facet.
# A group the panel function refuses is left out of the facets and named under them; the
# cohort figure is unaffected.
group_panels <- list()
group_refused <- character()
if (figure_drawn && !is.null(GROUP)) {
  for (.lv in levels(group_values)) {
    # Only the group's own echoes, or every other group's would count as matching no patient.
    .group_echo <- NULL
    if (!is.null(echo_data)) {
      .group_echo <- echo_data[echo_data[[ID]] %in% dc_data[[ID]][group_values == .lv], , drop = FALSE]
    }
    .gp <- tryCatch(hvtiPlotR::hv_followup_panels(dc_data[group_values == .lv, , drop = FALSE], opyrs_col = OPYRS,
                                                  origin_year = .origin_year, opdate_col = NULL, panels = PANELS, events = EVENTS,
                                                  close_date = close_date,
                                                  echo = .group_echo, echo_time_col = if (echo_given) ECHO_TIME else ECHO,
                                                  id_col = if (echo_given) ID else NULL, echo_by = ECHO_BY,
                                                  echo_count_col = if (is.null(echo_data)) ECHO_COUNT else NULL),
                    error = function(e) e)
    if (inherits(.gp, "error")) group_refused <- c(group_refused, .lv) else group_panels[[.lv]] <- .gp
  }
}
```

Code

``` r
# unnumbered: computes the potential follow-up; the potential table shows it, and the main notice checks it
# The operation date is the origin's 1 January plus OPYRS years of 365.2425
# days, the arithmetic hv_followup() draws its diagonal with, so the table and
# the diagonal agree.
.potential_row <- function(title, status, time) {
  op <- as.Date(paste0(.origin_year, "-01-01")) + dc_data[[OPYRS]] * 365.2425
  calendar <- pmax(as.numeric(close_date - op) / 365.2425, 0)
  st <- dc_data[[status]]
  observed <- dc_data[[time]]
  keep <- !is.na(st) & !is.na(observed) & !is.na(calendar)
  st <- st[keep]
  observed <- observed[keep]
  calendar <- calendar[keep]
  # Follow-up counts up to the close date, an event's included: one recorded
  # after it is past the close like any other, and complete only up to it.
  recorded <- pmin(observed, calendar)
  possible <- ifelse(st == 1, recorded, calendar)
  past_close <- sum(observed > calendar)
  # No patient with all three columns leaves nothing to sum; the row says so.
  if (!length(observed)) observed <- recorded <- possible <- NA_real_
  row <- data.frame(panel = title, patients = sum(keep), recorded = sum(recorded), possible = sum(possible),
                    percent = 100 * sum(recorded) / sum(possible), max_recorded = max(observed),
                    max_possible = max(possible), past_close = past_close, row.names = NULL)
  # The two maxima are each one patient's; the check below reads the values they are the largest of.
  attr(row, "values") <- data.frame(max_recorded = observed, max_possible = possible)
  row
}
.potential_rows <- if (figure_drawn) {
  lapply(names(PANELS), function(nm) {
    p <- PANELS[[nm]]
    .potential_row(if (is.null(p$title)) nm else p$title, p$status, p$time)
  })
}
potential_table <- if (figure_drawn) do.call(rbind, .potential_rows)
```

Code

``` r
# unnumbered: checks the potential follow-up table below; the findings go in the main notice that follows
# The potential table prints, per panel, how many patients record follow-up past the close date. That is this
# template's own count over PANELS, not hvtiPlotR's patient-panel count in the window table, so it is checked
# here too, as a count.
# Its max_recorded and max_possible are each panel's longest follow-up, in the panel's own time column, which need
# not be FOLLOWUP, and the longest possible, which is the earliest operation's still alive: checked as extremes,
# upper only, as only the maximum is shown. A panel of so few patients that the outlier rule cannot fire still
# shows their own values, so each panel's patients are checked as well, flagged whether or not a maximum is.
.potential_checks <- if (figure_drawn) {
  .maxima <- lapply(seq_along(.potential_rows), function(k) {
    .v <- attr(.potential_rows[[k]], "values")
    .title <- potential_table$panel[[k]]
    .name <- function(col) {
      paste0("Potential follow-up: ", col, ", ", .title, if (col == "max_recorded") paste0(" (", PANELS[[k]]$time, ")"))
    }
    names(.v) <- vapply(names(.v), .name, "")
    hvtiRtemplates:::.identifiability_check(.v, extremes = names(.v), upper_only = TRUE)
  })
  do.call(rbind, c(
    list(hvtiRtemplates:::.identifiability_counts(potential_table$past_close, "Potential follow-up: past_close",
                                                  check = "count")),
    lapply(seq_along(potential_table$patients), function(k) {
      hvtiRtemplates:::.identifiability_counts(potential_table$patients[[k]],
                                               paste0("Potential follow-up, ", potential_table$panel[[k]]),
                                               check = "quantile")
    }),
    .maxima
  ))
}
```

Code

``` r
# unnumbered: a callout, with no figure or table of its own
# Flags what a reader could learn about one patient, by column and count. It changes no number.
# The tables show the longest follow-up, split by EVENT, and CHECKS prints its cross-tabs.
# The figure draws each patient at a decimal operation year, which is a date to within a point's
# width. That position is the figure's whole purpose, so "show the year only" cannot apply to it,
# and warning on every patient would warn on every report. A point in a crowded year cannot be
# told from its neighbors; one in a year of few patients can, so those are the ones counted, panel
# by panel over the points it draws, by the date hv_followup() places each one at.
.positions <- if (figure_drawn) lapply(names(fp$tables$panels), function(nm) {
  .panel <- fp$tables$panels[[nm]]
  .drawn <- if (fp$data$type[match(nm, fp$data$panel)] == "event") .panel$tables$event_data else .panel$data
  .x <- .drawn$operation_year
  .op <- as.Date(paste0(.origin_year, "-01-01")) + (.x - .origin_year) * 365.2425
  .years <- stats::setNames(data.frame(as.numeric(format(.op, "%Y"))), paste0(OPYRS, ", ", nm))
  hvtiRtemplates:::.identifiability_check(.years, sparse = names(.years))
})
# With no CLOSE_DATE the latest echo can set the close date the window table shows, so an outlying echo
# interval is checked there as FOLLOWUP is, over the echoes hvtiPlotR keeps: one after the ECHO_BY event sets no
# date, and counted here it could hide an outlier that does. With no echo table, the echoes read, or the cohort's
# column for one per patient.
.echo_col <- if (is.null(ECHO_TIME)) ECHO else ECHO_TIME
.echo_close <- if (is.null(CLOSE_DATE) && !is.null(.echo_col)) {
  .kept <- if (figure_drawn && !is.null(fp$tables$echo_points)) {
    stats::setNames(data.frame(fp$tables$echo_points$echo_time), .echo_col)
  } else if (is.null(echo_data)) {
    dc_data
  } else {
    echo_data
  }
  hvtiRtemplates:::.identifiability_check(.kept, extremes = .echo_col)
}
# The window table prints how many patient-panels record follow-up past the close date.
.past_close <- if (figure_drawn) {
  hvtiRtemplates:::.identifiability_counts(fp$meta$n_potential_over, "follow-up past the close date (patient-panels)",
                                           check = "count")
}
# Each by-group figure draws a group in a facet of its own, so a year the cohort fills can hold one patient of a
# group: the same check, facet by facet, over the points each group's panels draw, which are the facets' points.
.facets <- if (!is.null(GROUP)) lapply(names(group_panels), function(lv) {
  .gfp <- group_panels[[lv]]
  lapply(names(.gfp$tables$panels), function(nm) {
    .panel <- .gfp$tables$panels[[nm]]
    .drawn <- if (.gfp$data$type[match(nm, .gfp$data$panel)] == "event") .panel$tables$event_data else .panel$data
    .op <- as.Date(paste0(.origin_year, "-01-01")) + (.drawn$operation_year - .origin_year) * 365.2425
    .years <- stats::setNames(data.frame(as.numeric(format(.op, "%Y"))), paste0(OPYRS, ", ", nm, ", ", GROUP, ": ", lv))
    hvtiRtemplates:::.identifiability_check(.years, sparse = names(.years))
  })
})
# The GROUP table prints each group's size and its follow-up's minimum and maximum, with no value as a group of its own.
# A row of the follow-up and GROUP tables prints its own n, the patients with that interval, and its minimum,
# maximum and percentiles are theirs alone; a group of many patients with few intervals shows those few patients'
# own values. So each row is checked by the n it prints, not the size of its group. The missing, negative and zero
# counts each row prints are patients with a data defect, and a count that small narrows a reader to the few behind
# it, so they are checked as counts too, per interval and column, as the window table's counts are below.
.thin_rows <- function(n, rows) {
  lapply(seq_along(n), function(i) hvtiRtemplates:::.identifiability_counts(n[[i]], rows[[i]], check = "quantile"))
}
.defect_counts <- function(tab, cols, suffix = "") {
  unlist(lapply(unique(tab$interval), function(v) {
    lapply(intersect(cols, names(tab)), function(col) {
      hvtiRtemplates:::.identifiability_counts(tab[[col]][tab$interval == v], paste0(v, ", ", col, suffix),
                                               check = "count")
    })
  }), recursive = FALSE)
}
.followup_rows <- c(.thin_rows(followup_table$n, paste0(followup_table$interval, ", ", followup_table$patients)),
                    .defect_counts(followup_table, c("missing", "negative", "zero")))
.groups <- if (!is.null(GROUP)) {
  .gd <- dc_data
  .gd[[GROUP]] <- group_values
  do.call(rbind, c(list(hvtiRtemplates:::.identifiability_check(.gd, by = GROUP, extremes = FOLLOWUP, within = GROUP)),
                   .thin_rows(group_table$n, paste0(group_table$interval, ", ", GROUP, ": ", group_table[[2L]])),
                   .defect_counts(group_table, "missing", paste0(" by ", GROUP))))
}
# The window table prints the cohort's patients and how many have no operation year, an unchecked origin or an
# operation before the origin: counts of patients, checked as counts.
.window_counts <- if (figure_drawn) {
  .counted <- list(patients = fp$meta$n_obs, `operation year missing` = fp$meta$n_opyrs_missing,
                   `origin not checked (no operation date)` = .unchecked,
                   `operation before origin` = fp$meta$n_opyrs_negative)
  lapply(names(.counted), function(nm) {
    hvtiRtemplates:::.identifiability_counts(.counted[[nm]], paste0("window table: ", nm), check = "count")
  })
}
# The window table prints the first and last operation as dates, and each is one patient's. The table keeps them, as
# the span the figures' x-axis covers, and they are flagged here as the dates they are.
.window <- if (figure_drawn) {
  hvtiRtemplates:::.identifiability_check(data.frame(`first and last operation` = c(fp$meta$first_operation,
                                                                                    fp$meta$study_end),
                                                     check.names = FALSE), dates = "first and last operation")
}
# With no CLOSE_DATE the close date it prints is estimated from the data, one patient's operation and follow-up
# (or echo), and is flagged as that patient's date; one the analyst set is the study's.
.close <- if (figure_drawn && is.null(CLOSE_DATE)) {
  hvtiRtemplates:::.identifiability_check(data.frame(`close date (estimated)` = close_date, check.names = FALSE),
                                          dates = "close date (estimated)")
}
cat(hvtiRtemplates:::.identifiability_notice(do.call(rbind, c(
  list(hvtiRtemplates:::.identifiability_check(dc_data, by = EVENT, extremes = FOLLOWUP, within = EVENT, tables = CHECKS)),
  .followup_rows, list(.groups), .window_counts, .positions, unlist(.facets, recursive = FALSE),
  list(.window, .close, .echo_close, .past_close, .potential_checks)
))))
```

WarningBefore this goes in a manuscript

A number published from this report can point to one patient: a count of
3, an age of 94, the one longest follow-up. The checks below found such
numbers here. Nothing has been changed. For each, decide whether to
publish it as it is, round or group it, or leave it out.

- `first and last operation` holds an exact date for 2 patients, and a
  date finer than the year is an identifier under HIPAA. Show the year
  only.

Code

``` r
# Operations before the origin are drawn, left of the diagonal, by an
# hvtiPlotR that counts them in meta$n_opyrs_negative; this row says how many,
# because a build counting from a later origin is a problem to fix there. An
# older hvtiPlotR refuses them instead, so the field is absent and so is the row.
.before <- fp$meta$n_opyrs_negative
# hvtiPlotR warns of follow-up recorded past the close date, over every panel and echo; the row keeps that count
# in the report rather than in a warning alone.
.over <- fp$meta$n_potential_over
knitr::kable(data.frame(
  quantity = c("origin", "patients", "operation year missing",
               if (!is.null(.unchecked)) "origin not checked (no operation date)",
               if (!is.null(.before)) "operation before origin",
               "first operation", "last operation", "close date", "close date is",
               if (!is.null(.over)) "follow-up past the close date (patient-panels)"),
  value = c(paste0(fp$meta$origin_year, ", ", fp$meta$origin_source),
            fp$meta$n_obs, fp$meta$n_opyrs_missing, .unchecked, .before, format(fp$meta$first_operation),
            format(fp$meta$study_end), format(close_date), close_source, .over)
))
```

| quantity | value |
|:---|:---|
| origin | 1990, read from `dt_surg` less `iv_opyrs` |
| patients | 800 |
| operation year missing | 0 |
| origin not checked (no operation date) | 0 |
| operation before origin | 0 |
| first operation | 1990-01-25 |
| last operation | 2024-12-10 |
| close date | 2025-12-31 |
| close date is | set in CLOSE_DATE |
| follow-up past the close date (patient-panels) | 0 |

Table 3: Operation years and the close date

## Potential follow-up

A patient’s potential follow-up runs from their operation to the close
date: the dashed diagonal in the figures below. A patient who reached
the panel’s event is followed completely, so their potential is the
follow-up recorded. Each panel’s **percent of potential** is the
follow-up recorded over the follow-up possible, summed over its
patients, the “follow-up was 92% complete” a paper reports. Follow-up
recorded past the close date counts only up to it, and the table says
how many patients have any.

Code

``` r
knitr::kable(potential_table, row.names = FALSE, digits = 1)
```

| panel | patients | recorded | possible | percent | max_recorded | max_possible | past_close |
|:---|---:|---:|---:|---:|---:|---:|---:|
| All deaths | 800 | 7583.5 | 8334.3 | 91 | 34.6 | 35.7 | 0 |

Table 4: Follow-up recorded against follow-up possible by the close
date, per panel (patient-years)

## Goodness of follow-up

A point below the diagonal is follow-up short of what the close date
allows. A dead patient’s point is where the death was recorded, so it is
expected below the line; it is the **blue** points drifting below it
that need an explanation. When `ECHO` names a column, a gray tick marks
each patient’s echo, so a patient followed by echo but not by the
follow-up record shows as a tick above their point.

Code

``` r
# unnumbered: each child chunk below carries its own label and caption
# This document sits in descriptive/ and its figures are written to graphs/
# through set_path(), so the image link is the figure's path relative to this
# document, worked out at render time, as dc-eda's is.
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
if (!figure_drawn) {
  cat("\n::: {.callout-warning title=\"The figure was not drawn\"}\n",
      conditionMessage(fp), "\n\nThe tables above do not depend on it. Fix the choice the ",
      "message names, usually `OPYRS`, `OPDATE` or `ORIGIN_YEAR`, and render again.\n:::\n\n", sep = "")
}
figure_link <- function(file) {
  xfun::relative_path(file, if (exists(".in") && !is.null(.in)) dirname(.in) else getwd(), error = FALSE)
}
if (exists("COLOURS", inherits = FALSE)) stop("COLOURS is now COLORS: rename it in edit-study-choices ",
                                              "(study-choices in a job made before that rename).", call. = FALSE)
if (!is.null(COLORS) && !(is.character(COLORS) && !anyNA(COLORS) && all(names(COLORS) %in% c("alive", "dead", "event")) &&
                            sum(names(COLORS) == "alive") == 1L && sum(names(COLORS) == "dead") == 1L &&
                            any(names(COLORS) == "event"))) {
  stop("COLORS must be NULL, or name alive and dead once each and event once per competing event.", call. = FALSE)
}
# A panel draws at most four competing events: each needs a shape of its own,
# and the house palette names its colors only up to four.
.n_events <- vapply(EVENTS, function(e) if (is.list(e)) length(e$event) else 0L, integer(1L))
if (any(.n_events > 4L)) {
  stop("An EVENTS entry lists ", max(.n_events), " events; a panel draws at most four.", call. = FALSE)
}
if (!is.null(COLORS) && any(.n_events > sum(names(COLORS) == "event"))) {
  stop("COLORS names ", sum(names(COLORS) == "event"), " event color(s), and an EVENTS entry lists ",
       max(.n_events), " events. Repeat event in COLORS, one color per event.", call. = FALSE)
}
# Dead or Death is the event and Alive or No event the censored level, so
# non-fatal events take the house rule's next colors, green first. With COLORS
# set, the event colors are taken in order, one per event in the panel.
status_colors <- function(levels, labels = stats::setNames(levels, levels)) {
  if (is.null(COLORS)) return(scale_color_hv(event = c("Dead", "Death"), censored = c("Alive", "No event"), labels = labels))
  events <- unname(COLORS[names(COLORS) == "event"])[seq_len(length(levels) - 2L)]
  scale_color_manual(values = stats::setNames(c(COLORS[["alive"]], events, COLORS[["dead"]]), levels), labels = labels)
}
# A panel's optional `levels` names its two groups, censored first, for a panel
# whose 1/0 status is not a death.
for (nm in names(PANELS)) {
  lv <- PANELS[[nm]]$levels
  if (!is.null(lv) && !(is.character(lv) && length(lv) == 2L && !anyNA(lv) && all(nzchar(lv)) && !anyDuplicated(lv))) {
    stop("PANELS entry ", nm, ": `levels` must be two distinct names, censored first, such as ",
         "c(\"No reoperation\", \"Reoperation\").", call. = FALSE)
  }
}
# The table above checks EVENT and the figures draw PANELS and EVENTS, set
# apart, so a job can check one event and draw another without a sign of it:
# a reoperation table beside a death figure. The figures must draw EVENT too.
# An EVENTS panel draws its competing death as well as its event.
.drawn_events <- unique(unlist(lapply(EVENTS, function(e) c(e$event, e$death))))
.drawn <- c(unlist(lapply(PANELS, `[[`, "status")), .drawn_events)
if (!EVENT %in% .drawn) {
  .why <- paste0("EVENT is ", EVENT, ", which no figure draws: PANELS draws ",
                 paste(unique(unlist(lapply(PANELS, `[[`, "status"))), collapse = ", "),
                 if (length(EVENTS)) paste0(" and EVENTS ", paste(.drawn_events, collapse = ", ")) else " and EVENTS none",
                 ". Add an EVENTS entry for a non-fatal event, or a PANELS entry, with `levels`, for its two groups.")
  if (!tolower(Sys.getenv("HVTI_TEMPLATE_STRICT")) %in% c("", "0", "false", "no")) {
    stop("The follow-up table and the figures describe different events. ", .why,
         "\nThis render stops because HVTI_TEMPLATE_STRICT is set; a draft render reports it and carries on.",
         call. = FALSE)
  }
  warning("The follow-up table and the figures describe different events. ", .why, call. = FALSE)
  hvtiRtemplates:::.run_mark_draft("the follow-up table and the figures describe different events")
  cat("\n::: {.callout-warning title=\"The table and the figures describe different events\"}\n",
      .why, "\n:::\n\n", sep = "")
}
plots <- if (figure_drawn) plot(fp, alpha = ALPHA) else list()
# X_TICK_BY, Y_TICK_BY and LEGEND, added to every figure after the house theme. A
# breaks function chooses where the ticks fall and leaves the axis limits to ggplot.
for (.nm in c("X_TICK_BY", "Y_TICK_BY")) {
  .by <- get(.nm)
  if (!is.null(.by) && !(is.numeric(.by) && length(.by) == 1L && is.finite(.by) && .by > 0)) {
    stop(.nm, " must be NULL or one positive number of years, such as 5.", call. = FALSE)
  }
}
if (!isTRUE(LEGEND) && !isFALSE(LEGEND)) stop("LEGEND must be TRUE or FALSE.", call. = FALSE)
# Follow-up ticks start at 0: a negative interval is a data error, drawn but not labeled.
# A step longer than the axis leaves it with no ticks rather than stopping the report.
.ticks <- function(by, from = -Inf) {
  function(limits) {
    first <- ceiling(max(limits[[1L]], from) / by) * by
    if (first > limits[[2L]]) numeric(0) else seq(first, limits[[2L]], by = by)
  }
}
# A step too small for the axis would print its labels over one another; those that
# would overlap are left out instead, and every tick mark is still drawn.
.x_axis <- if (!is.null(X_TICK_BY)) list(scale_x_continuous(breaks = .ticks(X_TICK_BY), guide = guide_axis(check.overlap = TRUE)))
.y_axis <- if (!is.null(Y_TICK_BY)) {
  list(scale_y_continuous(breaks = .ticks(Y_TICK_BY, from = 0), guide = guide_axis(check.overlap = TRUE)))
}
.legend <- if (LEGEND) list(theme(legend.position = "inside", legend.position.inside = c(0.98, 0.98),
                                  legend.justification = c(1, 1)))
.axes_and_legend <- c(.x_axis, .y_axis, .legend)
# The y step is for follow-up years: the echo count and percent-of-potential figures leave it off.
.x_axis_and_legend <- c(.x_axis, .legend)
# GROUP: each group's panels, worked out with the window above so the notice can check the points each facet draws.
group_plots <- lapply(group_panels, plot, alpha = ALPHA)
# The cohort figure `p` of panel `nm`, faceted by GROUP: it keeps p's scales, labels and
# theme, and its data and every layer that carries its own, the diagonal included, become
# the groups' own, stacked with the group they came from, so no facet shows another
# group's points or the cohort's.
.facet_groups <- function(p, nm) {
  ps <- lapply(group_plots, `[[`, nm)
  stack <- function(get) {
    out <- do.call(rbind, Map(function(q, lv) cbind(get(q), .gfup_group = rep(lv, nrow(get(q)))), ps, names(ps)))
    out$.gfup_group <- factor(out$.gfup_group, levels = levels(group_values))
    out
  }
  p$data <- stack(function(q) q$data)
  for (k in seq_along(p$layers)) {
    if (is.data.frame(p$layers[[k]]$data)) p$layers[[k]]$data <- stack(function(q) q$layers[[k]]$data)
  }
  # The strips name the column, and the years are angled so narrow facets do not run them together.
  # This guide replaces the scale's, so it keeps the scale's overlap check.
  p + facet_wrap(~.gfup_group, labeller = as_labeller(function(x) paste0(GROUP, ": ", x))) +
    guides(x = guide_axis(angle = 45, check.overlap = TRUE))
}
for (i in seq_len(if (figure_drawn) nrow(fp$data) else 0L)) {
  row <- fp$data[i, ]
  nm <- row$panel
  panel_counts[[nm]] <- list(drawn = row$n_drawn, excluded = row$n_excluded)
  cat("\n### ", row$title, "\n\n", row$n_drawn, " patients drawn; ", row$n_excluded,
      " missing a column this panel needs.", sep = "")
  # Read from an echo dataset, the panel counts echoes, several to a patient; from a cohort column, patients.
  .pm <- fp$tables$panels[[nm]]$meta
  if (!is.null(ECHO) || echo_given) {
    cat(" ", .pm$n_echo, if (identical(.pm$echo_source, "echo")) " echoes marked." else " with an echo marked.", sep = "")
  }
  cat("\n\n")
  # The caption key names the house colors that COLORS <- NULL draws and the
  # shapes set here, so a study that sets COLORS renames them in .key below.
  if (row$type == "followup") {
    # The plot's groups are Alive and Dead whatever the status; `levels` renames them.
    .lv <- stats::setNames(if (is.null(PANELS[[nm]]$levels)) c("Alive", "Dead") else PANELS[[nm]]$levels,
                           c("Alive", "Dead"))
    p <- plots[[nm]] +
      status_colors(c("Alive", "Dead"), .lv) +
      scale_shape_manual(values = c(Alive = 1, Dead = 4), labels = .lv)
    .key <- if (is.null(PANELS[[nm]]$levels)) {
      "Blue open circles mark patients alive and red crosses patients who died"
    } else {
      paste0("Blue open circles mark ", .lv[["Alive"]], " and red crosses ", .lv[["Dead"]])
    }
  } else {
    # The levels are the panel's own: "No event", one per event in the order
    # EVENTS lists them, and "Death".
    levels <- fp$tables$panels[[nm]]$meta$event_levels
    k <- length(levels) - 2L
    p <- plots[[nm]] +
      status_colors(levels) +
      scale_shape_manual(values = stats::setNames(c(1, c(2, 0, 5, 6)[seq_len(k)], 4), levels))
    .with <- if (k == 1L) "patients with the event" else paste("patients whose first event was", levels[1L + seq_len(k)])
    .key <- paste0("Blue open circles mark patients without ", if (k == 1L) "the event" else "an event", ", ",
                   paste(c("green", "reddish purple", "olive", "black")[seq_len(k)],
                         c("open triangles", "open squares", "open diamonds", "open inverted triangles")[seq_len(k)],
                         .with, collapse = ", "),
                   ", and red crosses patients who died")
  }
  if (!is.null(ECHO) || echo_given) {
    .key <- paste0(.key, ", gray ticks the follow-up at each patient's echo",
                   if (!is.null(ECHO_BY)) " before any `ECHO_BY` event", ",")
  }
  p <- p + labs(x = "Year of operation", y = "Follow-up (years)", color = NULL, shape = NULL) +
    theme_hv_manuscript(base_size = 12) + .axes_and_legend
  file <- save_figure(p, paste0("dc-gfup-", nm), linked = TRUE)
  .link <- figure_link(file)
  .child(paste("fig gfup", nm),
         paste0("Follow-up against year of operation, ", row$title, ". ", .key, " and the dashed orange diagonal ",
                "the longest follow-up possible for each year of operation."),
         "knitr::include_graphics(.link, error = FALSE)")
  if (length(group_plots)) {
    file <- save_figure(.facet_groups(p, nm), paste0("dc-gfup-", nm, "-by-group"), linked = TRUE)
    .link <- figure_link(file)
    .child(paste("fig gfup", nm, "by group"),
           paste0("Follow-up against year of operation, ", row$title, ". One panel per ", GROUP, " group; ",
                  "patients with no value for it have a panel of their own. The marks are those of the figure above, and ",
                  "each diagonal is the longest follow-up the cohort's close date allows."),
           "knitr::include_graphics(.link, error = FALSE)")
  }
}
```

### All deaths

800 patients drawn; 0 missing a column this panel needs. 1043 echoes
marked.

Code

``` r
knitr::include_graphics(.link, error = FALSE)
```

![](assets/5d58bbe9e9ce558d3c99d6daa1337992.png)

Figure 1: Follow-up against year of operation, All deaths. Blue open
circles mark patients alive and red crosses patients who died, gray
ticks the follow-up at each patient’s echo before any `ECHO_BY` event,
and the dashed orange diagonal the longest follow-up possible for each
year of operation.

### Reoperation

800 patients drawn; 0 missing a column this panel needs. 1043 echoes
marked.

Code

``` r
knitr::include_graphics(.link, error = FALSE)
```

![](assets/47384865af881f74b128dbad43e7a0fc.png)

Figure 2: Follow-up against year of operation, Reoperation. Blue open
circles mark patients without the event, green open triangles patients
with the event, and red crosses patients who died, gray ticks the
follow-up at each patient’s echo before any `ECHO_BY` event, and the
dashed orange diagonal the longest follow-up possible for each year of
operation.

Code

``` r
if (length(group_refused)) {
  cat("No ", GROUP, " facet was drawn for ", toString(group_refused), ": the panel function refused ",
      if (length(group_refused) == 1L) "that group" else "those groups", ".\n\n", sep = "")
}
```

Code

``` r
# unnumbered: the figures below, built once and styled the way the panel figures are
# The figures hvtiPlotR draws beyond the panels: the echo triangle and counts when the echo table is
# built, and, under POTENTIAL, a percent-of-potential figure per panel and for echo.
eplots <- if (figure_drawn && (echo_given || POTENTIAL)) plot(fp, alpha = ALPHA, potential = POTENTIAL) else list()
# A manual scale on an aesthetic the plot does not map warns when the plot is built, so each scale is
# added only where the plot maps that aesthetic. hvtiPlotR decides which that is, and the plot says so.
.maps <- function(p, aes) {
  any(vapply(c(list(p$mapping), lapply(p$layers, `[[`, "mapping")), function(m) any(aes %in% names(m)), logical(1L)))
}
.outcome_scales <- function(p) {
  if (is.null(ECHO_BY)) return(NULL)
  .ev <- fp$tables$panels[[ECHO_BY]]$meta$event_levels
  .k <- length(.ev) - 2L
  # One shape per level: open circle, a shape per competing event (the panels draw at most four), cross.
  .shapes <- c(1, c(2, 0, 5, 6)[seq_len(.k)], 4)
  # ggplot2 stores aes(color =) under its own standard name, so the check asks ggplot2 for that name.
  c(if (.maps(p, c(ggplot2::standardise_aes_names("color"), "color"))) list(status_colors(.ev)),
    # A patient with no outcome (a missing event time) keeps a point, a solid dot, in the scale's missing gray:
    # a shape scale that drops the NA level warns of removed rows when the figure is drawn.
    if (.maps(p, "shape")) list(scale_shape_manual(values = stats::setNames(.shapes, .ev), na.value = 16)))
}
# The y axis of the count and percent figures is not follow-up years, so Y_TICK_BY stays off them.
.draw <- function(name, file, caption, y, axes = .x_axis_and_legend) {
  p <- eplots[[name]]
  p <- p + .outcome_scales(p) + labs(x = "Year of operation", y = y, color = NULL, shape = NULL) +
    theme_hv_manuscript(base_size = 12) + axes
  .link <- figure_link(save_figure(p, file, linked = TRUE))
  .child(paste("fig", file), caption, "knitr::include_graphics(.link, error = FALSE)")
}
.draw_potential <- function(nm) {
  # Who is censored differs by panel: a death panel counts patients alive at last follow-up, an event
  # panel those alive with no event, and echo those with no ECHO_BY event (the living with no ECHO_BY).
  .panel <- sub("^potential_", "", nm)
  .event_based <- if (.panel == "echo") !is.null(ECHO_BY) else fp$data$type[fp$data$panel == .panel] == "event"
  .draw(nm, paste0("dc-gfup-", gsub("_", "-", nm)),
        paste0("Percentage of potential follow-up, ", .panel,
               if (.event_based) ", for patients alive with no event." else ", for patients alive at last follow-up."),
        "Potential follow-up (%)")
}
```

Code

``` r
# unnumbered: each child chunk below carries its own label and caption
# POTENTIAL draws a figure per panel, with or without echo; the echo one is drawn with the echo section.
.potential_panels <- setdiff(grep("^potential_", names(eplots), value = TRUE), "potential_echo")
if (figure_drawn && POTENTIAL && length(.potential_panels)) {
  cat("\n## Percent of potential follow-up\n\nEach point is one patient: the percentage of the follow-up the close date allows ",
      "that the patient has recorded, against year of operation. Only censored patients are plotted, those alive (or alive ",
      "with no event, on an event panel): unlike the Potential follow-up table above, which counts a patient who died or ",
      "had the event as fully followed.\n\n", sep = "")
  for (nm in .potential_panels) .draw_potential(nm)
}
```

## Percent of potential follow-up

Each point is one patient: the percentage of the follow-up the close
date allows that the patient has recorded, against year of operation.
Only censored patients are plotted, those alive (or alive with no event,
on an event panel): unlike the Potential follow-up table above, which
counts a patient who died or had the event as fully followed.

Code

``` r
knitr::include_graphics(.link, error = FALSE)
```

![](assets/e24638324fa80da75f6615a9ec3e57f0.png)

Figure 3: Percentage of potential follow-up, all, for patients alive at
last follow-up.

Code

``` r
knitr::include_graphics(.link, error = FALSE)
```

![](assets/71b2aeff3b6232f37ac25974d0f2d926.png)

Figure 4: Percentage of potential follow-up, reop, for patients alive
with no event.

Code

``` r
# unnumbered: the echo section's heading and intro, and the summary and frequency the tables below show
# A job with no echo choice prints nothing here: no heading, no sentence, no table.
echo_summary <- echo_frequency <- echo_summary_counts <- NULL
echo_count_missing <- 0L
if (echo_given) {
  cat("\n## Echo follow-up\n\nEach patient's last echo is how far echo follow-up reaches.",
      if (!is.null(ECHO_BY) && !is.null(echo_counts)) " An echo after the `ECHO_BY` event is not counted: it measures the new valve.",
      if (!is.null(ECHO_BY) && is.null(echo_counts)) {
        paste0(" With one echo per patient, a patient whose last echo is after the `ECHO_BY` event is left out of this section ",
               "altogether: that echo measures the new valve.")
      },
      "\n\n", sep = "")
}
```

## Echo follow-up

Each patient’s last echo is how far echo follow-up reaches. An echo
after the `ECHO_BY` event is not counted: it measures the new valve.

Code

``` r
if (echo_given && !figure_drawn) cat("The echo follow-up needs the figure above, which was not drawn.\n\n")
if (echo_given && figure_drawn) {
  et <- fp$tables$echo
  n <- nrow(dc_data)
  m <- fp$meta
  .n <- function(x) if (is.null(x)) 0L else as.integer(x)
  # One echo per patient (no echo dataset): what hvtiPlotR drops is a patient, not an echo, and its counts are patients.
  .by_patient <- is.null(echo_counts)
  # The counts the table prints, by row; the echo checks below read them by name. Echoes matching no patient are
  # not a row: the echo read leaves out every echo outside the cohort first, so none is left to count.
  echo_summary_counts <- c(
    "Patients with an echo" = nrow(et),
    if (.by_patient) c("Patients whose echo interval is infinite, left out" = echo_infinite),
    if (!is.null(echo_counts)) {
      c("Echoes read" = echo_counts$read, "Echoes with a missing or infinite interval, left out" = echo_counts$no_interval,
        "Echoes left out by ECHO_WHERE" = echo_counts$where, "Echoes of patients outside this cohort" = echo_counts$outside)
    },
    stats::setNames(.n(m$n_echo_after_event),
                    if (.by_patient) "Patients whose last echo is after the event, left out" else "Echoes dropped after the event"),
    stats::setNames(.n(m$n_echo_after_death), if (.by_patient) "Patients whose last echo is after death" else "Echoes after death"),
    stats::setNames(.n(m$n_echo_negative),
                    if (.by_patient) "Patients whose echo has a negative interval" else "Echoes with a negative interval"),
    stats::setNames(.n(m$n_echo_opyrs_missing), if (.by_patient) "Patients with an echo but no operation interval" else
                      "Echoes of patients with no operation interval")
  )
  .values <- as.character(echo_summary_counts)
  .values[1L] <- sprintf("%d of %d (%.0f%%)", nrow(et), n, 100 * nrow(et) / n)
  .outside <- names(echo_summary_counts) == "Echoes of patients outside this cohort"
  if (any(.outside) && echo_counts$outside > 0L) .values[.outside] <- paste0(.values[.outside], attr(echo_counts, "id_note"))
  .items <- names(echo_summary_counts)
  # A median of no echoes is NA, so with none counted the quantile row gives way to a sentence.
  if (nrow(et)) {
    q <- stats::quantile(et$last_echo, c(0.5, 0.15, 0.85), names = FALSE)
    .items <- append(.items, "Last echo, years: median (15th, 85th percentile)", after = 1L)
    .values <- append(.values, sprintf("%.1f (%.1f, %.1f)", q[1], q[2], q[3]), after = 1L)
  } else {
    cat("No patient has an echo counted, so the last echo has no median or percentiles.\n\n")
  }
  echo_summary <- data.frame(item = .items, value = .values)
  if (any(!is.na(et$n_echo))) {
    # A patient with no echo is not in et; they count in the 0 row, under the
    # outcome ECHO_BY's entry gives them, by the panels' own rules.
    count <- integer(n)
    count[match(et$id, dc_data[[ID]])] <- et$n_echo
    # With ECHO_COUNT, a patient whose count is missing falls in no row; the note under the table counts them.
    echo_count_missing <- sum(is.na(et$n_echo))
    band <- factor(pmin(count, 3L), levels = 0:3, labels = c("0", "1", "2", "3 or more"))
    echo_frequency <- data.frame(Echoes = levels(band), All = as.integer(table(band)))
    if (!is.null(ECHO_BY)) {
      ev_levels <- fp$tables$panels[[ECHO_BY]]$meta$event_levels
      # hvtiPlotR's own outcome rule for a patient, internal to it: the template calls it so the 0-echo row
      # is split exactly as the panels split their patients. Only a hvtiPlotR without the helper (a later one
      # may rename it) drops the by-outcome columns, and says so; an error inside it, from a bad EVENTS entry,
      # stops the render with its own message.
      outcome <- NULL
      if (exists(".followup_outcome", envir = asNamespace("hvtiPlotR"), inherits = FALSE)) {
        outcome <- hvtiPlotR:::.followup_outcome(dc_data, EVENTS[[ECHO_BY]], ev_levels[-c(1L, length(ev_levels))])$outcome
      } else {
        cat("The split of echoes by outcome is not available with the installed hvtiPlotR.\n\n")
      }
      if (!is.null(outcome)) {
        for (g in ev_levels) echo_frequency[[g]] <- as.integer(table(band[!is.na(outcome) & outcome == g]))
      }
    }
  }
}
```

Code

``` r
knitr::kable(echo_summary, col.names = c("", ""))
```

|                                                      |                  |
|:-----------------------------------------------------|:-----------------|
| Patients with an echo                                | 286 of 800 (36%) |
| Last echo, years: median (15th, 85th percentile)     | 5.2 (1.7, 10.3)  |
| Echoes read                                          | 1180             |
| Echoes with a missing or infinite interval, left out | 0                |
| Echoes left out by ECHO_WHERE                        | 0                |
| Echoes of patients outside this cohort               | 0                |
| Echoes dropped after the event                       | 137              |
| Echoes after death                                   | 0                |
| Echoes with a negative interval                      | 0                |
| Echoes of patients with no operation interval        | 0                |

Table 5: Echo follow-up

Code

``` r
knitr::kable(echo_frequency)
```

| Echoes    | All | No event | Reoperation | Death |
|:----------|----:|---------:|------------:|------:|
| 0         | 514 |      156 |         132 |   226 |
| 1         |  16 |        0 |          16 |     0 |
| 2         |  69 |       22 |          17 |    30 |
| 3 or more | 201 |       63 |          35 |   103 |

Table 6: Patients by number of echoes counted, for the whole cohort and
by outcome

Code

``` r
# unnumbered: what the frequency table's rows and columns leave out, printed only with the table
if (!is.null(echo_frequency)) {
  cat("\nThe 0 row holds patients with no echo counted: ",
      if (is.null(echo_counts)) {
        paste0("none; a last echo after the event, when the patient is left out, whatever their echo count; or no ",
               "operation interval, since such a patient is not drawn")
      } else {
        paste0("none; every echo after the event or with a missing or infinite interval; or no operation interval, ",
               "since such a patient is not drawn")
      }, ".\n\n", sep = "")
  if (echo_count_missing > 0L) {
    cat(hvtiRtemplates:::.n_of(echo_count_missing, "patient"),
        if (echo_count_missing == 1L) " with an echo has" else " with an echo have",
        " no `ECHO_COUNT` value, so they are in no row: All sums to ", sum(echo_frequency$All), " of ", nrow(dc_data),
        ".\n\n", sep = "")
  }
  if (ncol(echo_frequency) > 2L) {
    cat("A patient whose outcome cannot be decided, for a missing event or time, counts in All but in no outcome column, ",
        "so the outcome columns can sum to less than All.\n\n", sep = "")
  }
}
```

The 0 row holds patients with no echo counted: none; every echo after
the event or with a missing or infinite interval; or no operation
interval, since such a patient is not drawn.

A patient whose outcome cannot be decided, for a missing event or time,
counts in All but in no outcome column, so the outcome columns can sum
to less than All.

Code

``` r
# unnumbered: each child chunk below carries its own label and caption
if (echo_given && figure_drawn) {
  .draw("echo", "dc-gfup-echo",
        paste0("Last echo against year of operation", if (!is.null(ECHO_BY)) paste0(", by outcome under ", ECHO_BY),
               ". The dashed orange diagonal is the longest follow-up possible."),
        "Last echo (years)", axes = .axes_and_legend)
  if (!is.null(eplots$echo_count)) {
    .draw("echo_count", "dc-gfup-echo-count", "Echoes per patient against year of operation.", "Echoes")
  }
  if (!is.null(eplots$echo_count_by)) {
    .draw("echo_count_by", "dc-gfup-echo-count-by", "Echoes per patient against year of operation, by outcome.",
          "Echoes")
  }
  if (POTENTIAL && !is.null(eplots$potential_echo)) .draw_potential("potential_echo")
}
```

Code

``` r
knitr::include_graphics(.link, error = FALSE)
```

![](assets/7df761d015a44f700eef809dd1a71de3.png)

Figure 5: Last echo against year of operation, by outcome under reop.
The dashed orange diagonal is the longest follow-up possible.

Code

``` r
knitr::include_graphics(.link, error = FALSE)
```

![](assets/02390b6231bd2cd10d542d070513c6cd.png)

Figure 6: Echoes per patient against year of operation.

Code

``` r
knitr::include_graphics(.link, error = FALSE)
```

![](assets/07c2b10ce62cb062d4bd6f8315777db5.png)

Figure 7: Echoes per patient against year of operation, by outcome.

Code

``` r
knitr::include_graphics(.link, error = FALSE)
```

![](assets/abf320c23a569fee39c5ba4fecf7ba39.png)

Figure 8: Percentage of potential follow-up, echo, for patients alive
with no event.

Code

``` r
# unnumbered: a callout, with no figure or table of its own
# The identifiability chunk above runs before the echo section and the potential figures exist, so they are
# checked here, by the same rules: a count under 5 is flagged and never changed. A job that draws neither
# prints nothing. hvtiPlotR's warnings name the same counts (echoes after death, say); the summary table prints
# them, so they are checked from there.
if (figure_drawn && (echo_given || POTENTIAL)) {
  .found <- list()
  .drawn <- integer()
  if (!is.null(echo_summary)) {
    # Every count the summary prints, each named by its row: patients with an echo, then each read and drop count.
    # A row of echoes counts echoes, several to a patient, so it is checked as a count, not as patients in a cell.
    .found <- c(.found, lapply(names(echo_summary_counts), function(item) {
      hvtiRtemplates:::.identifiability_counts(echo_summary_counts[[item]], paste0("Echo follow-up: ", item),
                                               check = if (startsWith(item, "Echoes")) "count" else "small")
    }), list(
      # The median and the 15th and 85th percentiles of a few patients are those patients' own last echoes.
      hvtiRtemplates:::.identifiability_counts(nrow(et), "Last echo, years: median (15th, 85th percentile)",
                                               check = "quantile"),
      # The echo figure draws every last echo, so an outlying one is a single patient's.
      hvtiRtemplates:::.identifiability_check(stats::setNames(data.frame(et$last_echo), paste0(ECHO_TIME, ", last echo")),
                                              extremes = paste0(ECHO_TIME, ", last echo"))
    ))
    .drawn <- c(.drawn, echo = nrow(et), if (!is.null(eplots$echo_count)) c(echo_count = sum(!is.na(et$n_echo))))
    # The echo figures color each patient by outcome, and a small outcome can be matched to its patients.
    if (!is.null(ECHO_BY)) {
      .found <- c(.found, list(hvtiRtemplates:::.identifiability_counts(table(et$outcome), paste("outcome under", ECHO_BY),
                                                                        check = "group")))
    }
  }
  if (!is.null(echo_frequency)) {
    .found <- c(.found, list(hvtiRtemplates:::.identifiability_counts(echo_frequency$All, "Patients by number of echoes, All"),
                             # Printed in the note under that table, so named for it.
                             hvtiRtemplates:::.identifiability_counts(echo_count_missing,
                                                                      "Patients by number of echoes, note on missing ECHO_COUNT")))
    if (ncol(echo_frequency) > 2L) {
      .found <- c(.found, list(hvtiRtemplates:::.identifiability_counts(as.matrix(echo_frequency[-(1:2)]),
                                                                        "Patients by number of echoes, by outcome")))
    }
  }
  # Each potential figure draws only its censored patients, often far fewer than the cohort.
  if (POTENTIAL && !is.null(fp$tables$potential)) {
    .drawn <- c(.drawn, table(fp$tables$potential$panel[paste0("potential_", fp$tables$potential$panel) %in% names(eplots)]))
  }
  .found <- c(.found, list(hvtiRtemplates:::.identifiability_counts(.drawn, "echo and potential follow-up figures",
                                                                    check = "drawn")))
  # Each of these figures places its patients at their decimal operation year, as the panels do, and draws fewer
  # of them, so a year crowded on the panels can hold one patient here. hvtiPlotR draws the echo triangle from the
  # echo table, the count figures from its rows with a count, and each potential figure from its panel's rows, each
  # at the origin plus that patient's operation interval; the calendar years are counted over those same rows.
  .years_of <- function(opyrs, figure) {
    .op <- as.Date(paste0(fp$meta$origin_year, "-01-01")) + opyrs * 365.2425
    .years <- stats::setNames(data.frame(as.numeric(format(.op, "%Y"))), paste0(fp$meta$opyrs_col, ", ", figure))
    hvtiRtemplates:::.identifiability_check(.years, sparse = names(.years))
  }
  .et <- fp$tables$echo
  if (!is.null(eplots$echo) && !is.null(.et)) .found <- c(.found, list(.years_of(.et$opyrs, "echo triangle")))
  if (!is.null(eplots$echo_count) && !is.null(.et)) {
    .found <- c(.found, list(.years_of(.et$opyrs[!is.na(.et$n_echo)], "echo count")))
  }
  for (.nm in grep("^potential_", names(eplots), value = TRUE)) {
    .panel <- sub("^potential_", "", .nm)
    .pt <- fp$tables$potential
    .found <- c(.found, list(.years_of(.pt$opyrs[.pt$panel == .panel], paste0("potential, ", .panel))))
  }
  cat(hvtiRtemplates:::.identifiability_notice(do.call(rbind, .found)))
}
```

WarningBefore this goes in a manuscript

A number published from this report can point to one patient: a count of
3, an age of 94, the one longest follow-up. The checks below found such
numbers here. Nothing has been changed. For each, decide whether to
publish it as it is, round or group it, or leave it out.

- 10 patients in `iv_opyrs, echo triangle` had their operation in a
  calendar year of fewer than 5 patients, so the follow-up figure’s
  point can be read as that patient’s operation date and follow-up.
  Leave those years off the published figure, or decide that it can be
  shown.
- 10 patients in `iv_opyrs, echo count` had their operation in a
  calendar year of fewer than 5 patients, so the follow-up figure’s
  point can be read as that patient’s operation date and follow-up.
  Leave those years off the published figure, or decide that it can be
  shown.
- 21 patients in `iv_opyrs, potential, all` had their operation in a
  calendar year of fewer than 5 patients, so the follow-up figure’s
  point can be read as that patient’s operation date and follow-up.
  Leave those years off the published figure, or decide that it can be
  shown.
- 41 patients in `iv_opyrs, potential, reop` had their operation in a
  calendar year of fewer than 5 patients, so the follow-up figure’s
  point can be read as that patient’s operation date and follow-up.
  Leave those years off the published figure, or decide that it can be
  shown.
- 38 patients in `iv_opyrs, potential, echo` had their operation in a
  calendar year of fewer than 5 patients, so the follow-up figure’s
  point can be read as that patient’s operation date and follow-up.
  Leave those years off the published figure, or decide that it can be
  shown.

## Event-coding consistency

Code

``` r
# unnumbered: each child chunk below carries its own label and caption
.selection <- attr(job_data$record, "selection")
.no_values <- hvtiRtemplates:::.no_values(dc_data, .selection$id, .selection$key)
hvtiRtemplates:::.refuse_display(CHECKS, .no_values, "CHECKS")
unknown_checks <- setdiff(unlist(CHECKS, use.names = FALSE), names(dc_data))
if (length(unknown_checks)) {
  stop("Unknown event-check column(s): ", paste(unknown_checks, collapse = ", "), ".",
       hvtiRtemplates:::.column_case_hint(unknown_checks, names(dc_data)), call. = FALSE)
}
.fence <- strrep("`", 3)
.seen <- new.env()
.child <- function(kind, key, caption, code) {
  label <- paste(kind, "checks", gsub("(^-+|-+$)", "", gsub("[^a-z0-9]+", "-", tolower(key))), sep = "-")
  if (!is.null(.seen[[label]])) stop("Two outputs would share the label ", label, ".", call. = FALSE)
  .seen[[label]] <- TRUE
  cat(knitr::knit_child(text = c(paste0(.fence, "{r}"), paste0("#| label: ", label),
                                 paste0("#| ", kind, "-cap: ", encodeString(caption, quote = "\"")), code, .fence),
                        envir = parent.frame(), quiet = TRUE), sep = "\n")
}
for (cc in CHECKS) {
  .check <- as.data.frame(table(dc_data[cc], useNA = "ifany"))
  .child("tbl", paste(cc, collapse = " by "), paste(cc, collapse = " by "), "knitr::kable(.check)")
  cat("\n")
}
```

## About this run

| Group | Item | Value |
|:---|:---|:---|
| Run | Started | 2026-12-19 10:47:58 EST |
|  | Ended | 2026-12-19 10:48:01 EST |
|  | Duration | 2 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Identifiability | date: `first and last operation` | 2 |
|  | position: `iv_opyrs, echo triangle` | 10 |
|  | position: `iv_opyrs, echo count` | 10 |
|  | position: `iv_opyrs, potential, all` | 21 |
|  | position: `iv_opyrs, potential, reop` | 41 |
|  | position: `iv_opyrs, potential, echo` | 38 |
| Job | File | dc.gfup.cohort.echo.qmd |
|  | Template | dc.gfup |
|  | Subject | cohort |
|  | Type | echo |
|  | hvtiRtemplates | 1.7.8 |
| Dataset `built` | Version file | built_20261219.parquet |
|  | Version date | 2026-12-19 |
|  | Source file | built.rds |
|  | Rows kept | 800 rows on 800 patients |
|  | WHERE | none |
|  | sha256 | d99147a5c095 |
|  | Manifest | current |
| Dataset `echo` | Version file | echo_20261219.parquet |
|  | Version date | 2026-12-19 |
|  | Source file | echo.rds |
|  | Rows kept | 1,180 rows on 300 patients |
|  | WHERE | `is.finite(iv_echo)` |
|  | sha256 | 96a19e865571 |
|  | Manifest | current |
| Reproducibility | renv | not active |
|  | Packages | hvtiRutilities 1.5.33, hvtiPlotR 2.8.29, ggplot2 4.0.3 |
