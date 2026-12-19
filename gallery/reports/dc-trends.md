# Trends over operation year

# Trends over operation year

Published

2026-12-19 10:47

A `dc-trends` job shows how the cohort changed over the years of
operation: the share of patients with a characteristic, or the level of
a measurement, year by year, with a smooth through it. It **describes**
the cohort. It fits no model and tests nothing, so a trend here is a
prompt for an analysis, not a result.

The engine is `hvtiPlotR::hv_trends()`. It takes one row per patient and
computes the per-year summary itself, so this job never aggregates by
hand. The `group_by()`/`summarize()` blocks and the per-series
`smooth.spline()` calls that older trends jobs carry are exactly what it
replaces.

Two neighbors are **not** this job, and neither has a template yet.
Procedure volume per year is `dp-procs`, and the distribution of a
single variable is `dc-variable`.

Code

``` r
# unnumbered: setup, and the box under the title
SUBJECT <- "cohort"
TYPE    <- "eda"
.in <- knitr::current_input(dir = TRUE)
suppressPackageStartupMessages({
  library(hvtiRutilities)
  library(hvtiPlotR)
  library(ggplot2)
})

# 2.7.7, not 2.7.6. This job reports how many rows each figure could not draw,
# and hv_trends() only counts them (meta$n_missing) from part-way through 2.7.6:
# the field arrived without a version bump, so a package reporting 2.7.6 may or
# may not have it. 2.7.7 is the first version that certainly does.
if (utils::packageVersion("hvtiPlotR") < "2.8.29") {
  stop("This job needs hvtiPlotR >= 2.8.29 (the package floor); ", utils::packageVersion("hvtiPlotR"),
       " is installed. Update it, then re-render.", call. = FALSE)
}
# The study root is the nearest directory above this file holding _study.yml,
# so the job renders the same from the Render button, quarto render, or
# render_job(), at any depth, with no path in this document to edit.
# Without the guard in .job_setup(), an unedited trends job would render green
# over the placeholder columns and the placeholder year origin below.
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
# MIGRATE-BEGIN: dc-trends-data
DATASET <- "built"
# MIGRATE-END: dc-trends-data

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
# WHERE runs as the data are read, before `year` is derived below, so filter on
# the date column rather than on `year`.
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
#     a cohort patient with no record is left out, and counted in the text,
#     unless the join is keyed on the ID alone, which keeps them;
#     list(rule = "first", by = "echo_date") keeps one row per patient ("last",
#     or "nearest" with to = a cohort date column). WHERE on a joined column
#     filters the records first, so "last" with WHERE echo_type == "TTE"
#     keeps each patient's last TTE. A tie stops: picking one record
#     silently would be a hidden choice; by = c("echo_date", "echo_seq")
#     breaks it. A job that counts or models
#     patients, one row each, needs REDUCE: NULL would count every record.
#   JOIN_KEY: overrides the joined dataset's registered key.
JOIN <- NULL
JOIN_VARS <- NULL
REDUCE <- NULL
JOIN_KEY <- NULL

# Demo: one entry per figure. `cols` are the columns drawn together: several
# columns become several series in one figure, which is how a set of 0/1
# indicators such as NYHA class I to IV is shown. `kind` says how to read them:
#   "percent"     0/1 or logical, drawn as the percent of patients with it
#   "continuous"  a measurement, drawn on its own scale
# `labels` names the series in the legend (default: the column names). Fixing
# `ylim` and `ybreaks` keeps figures for different subgroups comparable; either
# may be set alone, and `ylim` zooms without dropping any patient.
# `ylim` is drawn with coord_cartesian(), never as scale_y_continuous(limits =).
# A scale limit removes whatever falls outside it. For a percent trend every
# patient's 0 or 100 is inside c(0, 100), so what goes is the smooth itself
# wherever it dips below 0 or tops 100: the line stops short at the ends of
# the year range instead of showing the overshoot. A limit narrower than the
# data is worse, because it drops patients and the smooth is refitted without
# them. Leave a little room instead, c(-3, 103) say, so the points clear the
# axis. A smooth that overshoots is not proof of thin data, since loess can
# overshoot a steep trend near the ends; if the end years are thin, widen the
# year bins in the data, or give the plot call where the figures are drawn a
# smaller `span` (0.75, ggplot2's default, is used now).
# `summary` is the per-year point drawn under the smooth. Percent trends must
# use "mean" (the default); continuous trends may use "mean" or "median".
# MIGRATE-BEGIN: dc-trends-trends
TRENDS <- list(
  chf = list(cols = "hx_chf", kind = "percent", labels = "Heart failure",
             ylab = "Patients (%)", ylim = c(0, 100), ybreaks = seq(0, 100, 20)),
  lvmass = list(cols = "plvmassi", kind = "continuous", labels = "LV mass index",
                ylab = "LV mass index", ylim = NULL, ybreaks = NULL)
)
# MIGRATE-END: dc-trends-trends

# Demo: optional. x-axis breaks shared by every figure, e.g. seq(1985, 2025, 5).
# NULL lets ggplot choose.
# MIGRATE-BEGIN: dc-trends-xbreaks
XBREAKS <- NULL
# MIGRATE-END: dc-trends-xbreaks

# Demo: optional. Each entry is a filter, given as a function of the data that
# returns TRUE for the rows to keep. Every trend is drawn once per entry with
# the same axes, so the figures can be read side by side. The default draws the
# whole cohort only. A second entry might be
#   complex = function(d) d$complex == 1
# MIGRATE-BEGIN: dc-trends-subgroups
SUBGROUPS <- list(all = function(d) rep(TRUE, nrow(d)), diabetic = function(d) d$hx_dm == 1)
# MIGRATE-END: dc-trends-subgroups

# Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher);
# options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package.
# SAVE_FIGURES <- FALSE saves none; FIGURES keeps only the figures whose names
# start with one of its entries, e.g. FIGURES <- c("dc-trends"). The names are the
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
                                          reduce = REDUCE, join_key_cols = JOIN_KEY)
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
# Demo: the calendar year of operation, as a WHOLE year. hv_trends puts one
# summary point at every distinct value of x, so x must be the year itself.
# Years since an origin are an interval, fractional like every iv_ column, and
# origin plus a fractional interval would give one "annual" point per patient.
# Older jobs kept the two apart for this reason: they smoothed on the interval
# and averaged on an integer year column. If the dataset carries the calendar
# year, use that column; otherwise take the whole years of the interval and add
# the origin. The origin differs between studies, 1985 in one and 2000 in
# another, and a wrong one moves every figure along the x-axis, which is why
# the range is checked and printed below.
# MIGRATE-BEGIN: dc-trends-year
dc_data$year <- floor(dc_data$iv_opyrs) + 1990
# MIGRATE-END: dc-trends-year
```

Code

``` r
if (!is.numeric(dc_data$year)) {
  stop("`year` is not numeric (", class(dc_data$year)[1L], "). Build it from a ",
       "numeric column, such as years since an origin plus that origin.",
       call. = FALSE)
}
if (all(is.na(dc_data$year))) {
  stop("`year` is missing for every patient, so there is nothing to plot. ",
       "Check the column it is built from.", call. = FALSE)
}
if (any(dc_data$year != round(dc_data$year), na.rm = TRUE)) {
  stop("`year` must be a whole calendar year. hv_trends draws one summary ",
       "point per distinct value, so a fractional year draws one point per ",
       "patient. Use floor() on a years-since-origin interval, or a ",
       "calendar-year column.", call. = FALSE)
}
# A plausible window, not a precise one. Its job is to catch the wrong-origin
# mistake, which lands decades or centuries out, not to police real data.
.this_year <- as.integer(format(Sys.Date(), "%Y"))
.out <- which(dc_data$year < 1900 | dc_data$year > .this_year + 1)
if (length(.out)) {
  stop(length(.out), " patient(s) have an operation year outside 1900 to ",
       .this_year + 1, " (for example ", dc_data$year[.out[1L]], "). Check the ",
       "origin added to the years-since-origin column.", call. = FALSE)
}

knitr::kable(data.frame(
  quantity = c("patients", "year missing", "first year", "last year"),
  value    = c(nrow(dc_data), sum(is.na(dc_data$year)),
               min(dc_data$year, na.rm = TRUE), max(dc_data$year, na.rm = TRUE))
))
```

| quantity     | value |
|:-------------|------:|
| patients     |   800 |
| year missing |     0 |
| first year   |  1990 |
| last year    |  2024 |

Table 2: Operation years: patients, missing years, and the first and
last year

Code

``` r
# unnumbered: defines helpers only
# One row per patient per series: the shape hv_trends() takes. Several columns
# become several series through `series`, which hv_trends() groups on.
trend_long <- function(d, spec) {
  absent <- setdiff(spec$cols, names(d))
  if (length(absent)) {
    stop("TRENDS names column(s) not in the data: ",
         paste(absent, collapse = ", "), ".", hvtiRtemplates:::.column_case_hint(absent, names(d)), call. = FALSE)
  }
  labels <- if (is.null(spec$labels)) spec$cols else spec$labels
  if (length(labels) != length(spec$cols)) {
    stop("TRENDS entry has ", length(spec$cols), " column(s) but ",
         length(labels), " label(s).", call. = FALSE)
  }
  if (!spec$kind %in% c("percent", "continuous")) {
    stop("TRENDS `kind` must be \"percent\" or \"continuous\", not \"",
         spec$kind, "\".", call. = FALSE)
  }
  summary_fn <- if (is.null(spec$summary)) "mean" else spec$summary
  if (identical(spec$kind, "percent") && !identical(summary_fn, "mean")) {
    stop("A percent trend must use summary = \"mean\"; a median of a 0/1 ",
         "indicator is not a prevalence.", call. = FALSE)
  }
  parts <- lapply(seq_along(spec$cols), function(i) {
    v <- d[[spec$cols[i]]]
    if (identical(spec$kind, "percent")) {
      if (is.logical(v)) v <- as.numeric(v)
      if (!is.numeric(v)) {
        stop("`", spec$cols[i], "` is kind \"percent\" but is ",
             class(v)[1L], ". A percent column must be numeric or logical ",
             "and hold only 0/1 values.", call. = FALSE)
      }
      # A 1/2 or 0/1/9 code times 100 draws a plausible and wrong figure, so
      # anything other than 0/1 stops here instead of being scaled.
      bad <- setdiff(unique(v[!is.na(v)]), c(0, 1))
      if (length(bad)) {
        stop("`", spec$cols[i], "` is kind \"percent\" but holds ",
             paste(utils::head(bad, 5L), collapse = ", "),
             ". A percent column must be 0/1 or logical.", call. = FALSE)
      }
      v <- 100 * v
    }
    data.frame(year = d$year, value = v, series = labels[i],
               stringsAsFactors = FALSE)
  })
  out <- do.call(rbind, parts)
  out$series <- factor(out$series, levels = labels)
  out
}
```

Code

``` r
# Flags what a reader could learn about one patient, by column and count. It changes no number.
# A yearly point is the summary of that year's patients, so a year of few patients plots nearly
# their own values. Only the point is drawn, with no count beside it, so a percent trend's
# numerator cannot be read off and is not counted. The table above shows the first and last year.
.year_cells <- list()
for (sg in names(SUBGROUPS)) {
  keep <- SUBGROUPS[[sg]](dc_data)
  # The figures chunk stops on a malformed filter, with the message that says how to fix it.
  if (!is.logical(keep) || length(keep) != nrow(dc_data)) next
  for (.col in intersect(unlist(lapply(TRENDS, `[[`, "cols"), use.names = FALSE), names(dc_data))) {
    .y <- dc_data$year[keep %in% TRUE & !is.na(dc_data[[.col]]) & !is.na(dc_data$year)]
    .year_cells[[length(.year_cells) + 1L]] <- hvtiRtemplates:::.identifiability_counts(table(.y), paste0(.col, " by year, ", sg))
  }
}
cat(hvtiRtemplates:::.identifiability_notice(unique(rbind(
  hvtiRtemplates:::.identifiability_check(dc_data, extremes = "year"),
  do.call(rbind, .year_cells)
))))
```

WarningBefore this goes in a manuscript

A number published from this report can point to one patient: a count of
3, an age of 94, the one longest follow-up. The checks below found such
numbers here. Nothing has been changed. For each, decide whether to
publish it as it is, round or group it, or leave it out.

- 19 cells of `hx_chf by year, diabetic` hold fewer than 5 patients. A
  count that small lets a reader who knows one patient’s details find
  that patient in the table. Combine levels so each cell holds 5 or
  more, or decide that the count can be shown.
- 19 cells of `plvmassi by year, diabetic` hold fewer than 5 patients. A
  count that small lets a reader who knows one patient’s details find
  that patient in the table. Combine levels so each cell holds 5 or
  more, or decide that the count can be shown.

## Figures

Code

``` r
# unnumbered: each child chunk below carries its own label and caption
# This document sits in descriptive/ and its figures are written to graphs/
# through set_path(), so the image link is the figure's path relative to this
# document, worked out at render time, as dc-gfup's is.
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
figure_link <- function(file) {
  xfun::relative_path(file, if (exists(".in") && !is.null(.in)) dirname(.in) else getwd(), error = FALSE)
}
for (sg in names(SUBGROUPS)) {
  keep <- SUBGROUPS[[sg]](dc_data)
  # One logical per patient, or the filter is wrong. R would silently recycle
  # a length-1 or short vector through dc_data[keep, ] and select the wrong patients,
  # and a filter on a missing column returns logical(0).
  if (!is.logical(keep) || length(keep) != nrow(dc_data)) {
    stop("SUBGROUPS entry `", sg, "` must return one TRUE/FALSE per patient (",
         nrow(dc_data), "); it returned ", length(keep), " value(s) of type ",
         typeof(keep), ".", call. = FALSE)
  }
  keep[is.na(keep)] <- FALSE
  dd <- dc_data[keep, , drop = FALSE]
  if (nrow(dd) == 0L) {
    stop("SUBGROUPS entry `", sg, "` selects no patients.", call. = FALSE)
  }
  cat("\n### ", sg, " (n = ", nrow(dd), ")\n\n", sep = "")
  for (nm in names(TRENDS)) {
    spec <- TRENDS[[nm]]
    .selection <- attr(job_data$record, "selection")
    hvtiRtemplates:::.refuse_display(spec$cols, hvtiRtemplates:::.no_values(dc_data, .selection$id, .selection$key), "TRENDS")
    tr <- hv_trends(trend_long(dd, spec), x_col = "year", y_col = "value",
                    group_col = if (length(spec$cols) == 1L) NULL else "series",
                    summary_fn = if (is.null(spec$summary)) "mean" else spec$summary)
    # Older jobs dropped incomplete rows with na.omit() and said nothing.
    # hv_trends() counts them, and the count is reported with every figure.
    cat("**", nm, "**: ", tr$meta$n_obs - tr$meta$n_missing, " of ",
        tr$meta$n_obs, " rows drawn; ", tr$meta$n_missing,
        " missing the year or the value.\n\n", sep = "")
    p <- plot(tr) +
      labs(x = "Year of operation", y = spec$ylab, color = NULL, shape = NULL) +
      # The manuscript theme hides the legend; several series need it to be told apart.
      theme_hv_manuscript(base_size = 12, legend.position = "top")
    # Limits through coord_cartesian(), not scale limits. A scale limit DROPS
    # the patients outside it before the smooth is fitted, so the curve would
    # stop passing through the yearly points hv_trends() computed from all of
    # them, and any stretch of the fitted line past the limit would vanish.
    # Breaks and limits are applied independently: either may be set alone.
    if (!is.null(spec$ybreaks)) p <- p + scale_y_continuous(breaks = spec$ybreaks)
    if (!is.null(spec$ylim)) p <- p + coord_cartesian(ylim = spec$ylim)
    if (!is.null(XBREAKS)) p <- p + scale_x_continuous(breaks = XBREAKS)
    fname <- paste0("dc-trends-", nm, "-", sg, ".png")
    file <- save_figure(p, sub("[.]png$", "", fname), linked = TRUE)
    .link <- figure_link(file)
    .child(paste("fig trends", nm, sg),
           paste0("Trend in ", nm, " by year of operation, ", sg, ". Filled circles mark the yearly summary and the ",
                  "solid line a LOESS smooth of the patients; a single series is black circles on a blue line, ",
                  "several get one color and point shape each, as in the legend."),
           "knitr::include_graphics(.link, error = FALSE)")
  }
}
```

### all (n = 800)

**chf**: 800 of 800 rows drawn; 0 missing the year or the value.

Code

``` r
knitr::include_graphics(.link, error = FALSE)
```

![](assets/521ddb55e9b3442fb4681b3a205bf1f9.png)

Figure 1: Trend in chf by year of operation, all. Filled circles mark
the yearly summary and the solid line a LOESS smooth of the patients; a
single series is black circles on a blue line, several get one color and
point shape each, as in the legend.

**lvmass**: 800 of 800 rows drawn; 0 missing the year or the value.

Code

``` r
knitr::include_graphics(.link, error = FALSE)
```

![](assets/d03a93bdd0dc8dbaf76e879dfd34351f.png)

Figure 2: Trend in lvmass by year of operation, all. Filled circles mark
the yearly summary and the solid line a LOESS smooth of the patients; a
single series is black circles on a blue line, several get one color and
point shape each, as in the legend.

### diabetic (n = 175)

**chf**: 175 of 175 rows drawn; 0 missing the year or the value.

Code

``` r
knitr::include_graphics(.link, error = FALSE)
```

![](assets/93f1840446e2638fa2462f7acc5c346b.png)

Figure 3: Trend in chf by year of operation, diabetic. Filled circles
mark the yearly summary and the solid line a LOESS smooth of the
patients; a single series is black circles on a blue line, several get
one color and point shape each, as in the legend.

**lvmass**: 175 of 175 rows drawn; 0 missing the year or the value.

Code

``` r
knitr::include_graphics(.link, error = FALSE)
```

![](assets/9f8ff0bb65dd4dfda0654c35255ef449.png)

Figure 4: Trend in lvmass by year of operation, diabetic. Filled circles
mark the yearly summary and the solid line a LOESS smooth of the
patients; a single series is black circles on a blue line, several get
one color and point shape each, as in the legend.

The smooth is LOESS, `hv_trends()`’s default, with `span = 0.75`. Older
jobs used `smooth.spline(df = 6)`, which is not reproduced: the two
differ at the ends of the year range, where data is thinnest, so compare
against an older figure by its shape and not point by point.
`plot(tr, span = ...)` changes the smoothing.

## About this run

| Group | Item | Value |
|:---|:---|:---|
| Run | Started | 2026-12-19 10:47:22 EST |
|  | Ended | 2026-12-19 10:47:23 EST |
|  | Duration | 1 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Identifiability | small: `hx_chf by year, diabetic` | 19 |
|  | small: `plvmassi by year, diabetic` | 19 |
| Job | File | dc.trends.cohort.eda.qmd |
|  | Template | dc.trends |
|  | Subject | cohort |
|  | Type | eda |
|  | hvtiRtemplates | 1.7.8 |
| Dataset `built` | Version file | built_20261219.parquet |
|  | Version date | 2026-12-19 |
|  | Source file | built.rds |
|  | Rows kept | 800 rows on 800 patients |
|  | WHERE | none |
|  | sha256 | d99147a5c095 |
|  | Manifest | current |
| Reproducibility | renv | not active |
|  | Packages | hvtiRutilities 1.5.33, hvtiPlotR 2.8.29, ggplot2 4.0.3 |
