# EDA report

# EDA report

Published

2026-12-18 14:43

Replaces an older EDA report.

A `dc-eda` job is the whole data-checking report over a new build, in
one render: an overview of every column, goodness of follow-up, then
continuous variables, categorical variables as percentages and
categorical variables as counts, each with its table. It is written for
the biostatistician choosing variables for an analysis set, not for a
manuscript. When someone asks for “the tables” on a new build, this is
the job they mean: it is what the SAS ODS tables (dc.tables.ods.sas)
were, a first look at every variable for outliers and errors, and by
default it draws the same ODS list. The formatted table for an analysis
report or a manuscript is `dc-tables`.

Each section draws through a package function. The follow-up section is
`dc-gfup`, a job of its own: its figure
(`hvtiPlotR::hv_followup_panels()`) and its tables
(`hvtiRutilities::followup_check()`). Given the same choices it is the
same figure as the standalone job, so this report and that job cannot
disagree about the data. The other three sections draw their pages
through `hvtiPlotR::hv_eda_pages()`.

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
if (utils::packageVersion("hvtiPlotR") < "2.8.29") {
  stop("This job needs hvtiPlotR >= 2.8.29 (the package floor) for hv_eda_pages(var_cols =), hv_followup_panels() ",
       "and the red and blue its captions name; ",
       utils::packageVersion("hvtiPlotR"), " is installed.", call. = FALSE)
}
if (utils::packageVersion("hvtiRutilities") < "1.5.27") {
  stop("This job needs hvtiRutilities >= 1.5.27 for followup_check()'s 15th and 85th percentiles and the *_col(s) names ",
       "and study_abbreviations(); ",
       utils::packageVersion("hvtiRutilities"), " is installed.", call. = FALSE)
}
if (!requireNamespace("patchwork", quietly = TRUE)) {
  stop("This job needs the patchwork package. Install it, then re-render.", call. = FALSE)
}
# Checked by what it has, not its version: the release that adds the house
# variable sets and the one before it can carry the same number until the next bump.
if (!exists(".variable_sets", envir = asNamespace("hvtiRtemplates"), inherits = FALSE)) {
  stop("This job needs an hvtiRtemplates with the house variable sets, newer than the ",
       utils::packageVersion("hvtiRtemplates"), " installed. Run hvtiR::update(force = TRUE), then re-render.",
       call. = FALSE)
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

**final** · data `built` `built_20261218.parquet`, dated 2026-12-18 ·
rendered by gallery on gallery · hvtiRtemplates 1.7.7

## Study choices

Set the values in this chunk before rendering. Left as they are, they
draw the all-deaths follow-up panel and the study dataset’s columns on
the house ODS list, the variables the SAS ODS tables report.
`VARIABLE_SET` stacks other sets after it, the house modules or the
study’s own, and `VARIABLE_SET <- "all"` draws every column instead.
Either way only the plain form of each variable is drawn, not the log or
square a data build adds beside it, unless `TRANSFORMS <- TRUE`. The
report is a data check: its tables and figures may show ranges, so they
are not manuscript figures, and they do not go in a paper as saved.

Code

``` r
# Demo: the dataset this job reads, by the name _study.yml registers it under.
# "built" is the study's built dataset, whatever its file is called. A file name
# with its extension, such as "match_set.rds", reads an unregistered file from
# the study's datasets folder, and marks the report a draft.
# MIGRATE-BEGIN: dc-eda-data
DATASET <- "built"
# MIGRATE-END: dc-eda-data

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
# No KEY column is drawn, so do not key on the date X_VAR names below.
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

# Follow-up. These are dc-gfup's choices, and mean what they mean there.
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
# as the latest operation date plus follow-up in the data, which is the date
# follow-up is known to reach, not the date it was closed; the report says
# which one it drew.
CLOSE_DATE <- as.Date("2025-12-31")

# Demo: one entry per death panel. `status` is the 1/0 death indicator and
# `time` its follow-up in years. Each panel also gets dc-gfup's tables, over
# the same two columns. A study that ascertains deaths two ways draws both,
# for example
#   systematic = list(status = "deads", time = "iv_deads", title = "Systematic deaths")
PANELS <- list(
  all = list(status = "dead", time = "iv_dead", title = "All deaths")
)

# Demo: optional event panels, one entry per panel. `event` and `time` are the
# event's indicator and interval; `death` and `death_time` the death it
# competes with. A flagged event counts only when it comes strictly before
# death, so ties go to death. Each event also gets dc-gfup's follow-up table
# over its `event` and `time`, as a death panel does. list() draws none. For example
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

# Variables.
# X_VAR is the reference date or year every panel is drawn against, and
# X_LABEL titles that axis. A date column, such as dt_surg, is drawn in the
# X_UNIT below. In years it is a decimal calendar year: whole years for the
# percent and count bars, the point in the year for the continuous panels. In
# months the bars are calendar months and the continuous panels a date axis.
# Any other column is drawn as it is, so an age or an interval from an index
# event works too, and JOIN above can bring one in from an ancillary dataset.
# Set both when time 0 is not an operation, such as an enrollment date.
# X_VAR <- NULL is for a build with no date and no such column: each
# continuous variable is drawn as the spread of its values over the whole
# cohort, each categorical one as a single bar, and the follow-up section,
# which draws follow-up against the operation date, is left out with a note,
# even if OPYRS and OPDATE are columns of the data.
# VARIABLES is NULL to draw the VARIABLE_SET below, or the columns to draw, in page
# order. NULL leaves out X_VAR, EXCLUDE and any column that looks like an
# identifier or a date, and the report lists what it left out; name such a
# column here to draw it anyway. The job's ID is never drawn, even when named
# here. Nor is a KEY column, such as a visit time: it is left out of NULL and
# stops the job if named here, since no report shows a KEY column's values. A
# measure's course over visits is a spaghetti plot, drawn by hvtiPlotR::hv_spaghetti,
# not a page here.
# The follow-up columns are drawn too, like any other column, but the ODS list
# carries only dead and iv_dead: name an event's columns here to draw them.
# A named column that is not in the data stops the render, and the error
# lists every missing name at once. Column names are read in lowercase, so
# name them that way: D_recovered in a CSV is d_recovered here.
# GRID_NCOL by GRID_NROW panels make a page, and a page is drawn on the printed
# page, 6.5 by 9 in: two panels across keep each one's title and year axis
# readable at 8 pt, and more than two crowd them.
# SECTIONS is any of "followup", "continuous", "percent" and "count". The
# report keeps this order whatever order they are named in, so the report
# reads the same across studies.
# ALPHA is point transparency, for the follow-up figures and the continuous
# panels: 0.5 lets a dense cohort read as a distribution rather than a blob.
# MIGRATE-BEGIN: dc-eda-variables
X_VAR <- "dt_surg"                 # Demo: the reference date or year column
VARIABLES <- NULL                  # Demo: NULL draws VARIABLE_SET, or name them
EXCLUDE <- character(0)
GRID_NCOL <- 2
GRID_NROW <- 4
UNIQUE_LIMIT <- 6
SECTIONS <- c("followup", "continuous", "percent", "count")
ALPHA <- 0.5
# MIGRATE-END: dc-eda-variables
# Demo: TRUE gives the percent and count pages hover labels in HTML, so a
# reader can hover a bar for its category, reference value and count. Each bar
# segment becomes its own element in the page, so a large cohort drawn by month
# makes a slow render and a heavy report; FALSE shows the saved image instead,
# the same figure without the labels.
HOVER <- TRUE
# Demo: what VARIABLES = NULL draws: one variable set, or several stacked, in the
# order named, such as c("ods", "mitral", "redcap"). Each column is drawn once, at
# its first set's place. "ods" is the house descriptive list, every variable the
# SAS ODS tables (dc.tables.ods.sas) report, in their section order: a built
# dataset carries far more columns than anyone wants a page for. The house modules
# are the blocks the SAS ODS template carries commented out: "ie" (the infectious
# endocarditis REDCap fields and organisms), "pericardiectomy", "cabg" and "valve".
# A study adds its own under variable_sets: in _study.yml, a list of columns or
# sections each listing columns, named with letters, digits and _, and not after a
# house set or "all":
#   variable_sets:
#     mitral:
#       Mitral repair: [mv_ring, mv_lflt]
#       Mitral echo: [mr_grade]
#     redcap: [rc_status, rc_score]
# A REDCap project's fields come from its data dictionary export; this prints
# the line to paste. The export can open with a byte-order mark, which hides the
# header unless the encoding is named, and a checkbox field exports as name___1,
# name___2, so list those names rather than the dictionary's. Each name is
# quoted because YAML reads a bare no, on or yes as true or false, not a column:
#   dict <- read.csv("<project>_DataDictionary.csv", check.names = FALSE, fileEncoding = "UTF-8-BOM")
#   cat("  redcap: [", toString(dQuote(tolower(dict[["Variable / Field Name"]]), FALSE)), "]\n", sep = "")
# Only the listed columns this dataset has are drawn, and the report counts them
# set by set. It also lists this dataset's columns left out, so a study's own
# variables are one name away in VARIABLES. "all", on its own, takes every column,
# as dc-eda did before this choice existed, and then leaves out what any set does:
# X_VAR, EXCLUDE, identifiers and dates, and transforms unless TRANSFORMS is TRUE.
# The house sets ship with the package,
# in extdata/ods-variables.csv and extdata/variable-sets.csv, so a study declares
# a set rather than editing them. To read them all, inside the job once its data
# are read: hvtiRtemplates:::.variable_sets(.cfg).
# dc-tables carries the ODS list as its commented GROUPS example.
VARIABLE_SET <- "ods"
# Demo: FALSE draws one form of each variable the set reaches, the plain one, and
# leaves out the transforms a data build adds beside it, such as ln_age, in_age
# and age2: a first EDA checks the values as measured, each transform is a page of
# its own, and on "all" they made the 2026-11-11 training's report take six minutes.
# A column is left out only when its values are a log, inverse, square, root or exp
# of the plain form, never for its name alone, and the report lists each with the
# transform it matched. TRUE draws every form. A column named in VARIABLES is drawn
# either way.
TRANSFORMS <- FALSE
X_LABEL <- "Year of operation"     # Demo: the x-axis label, e.g. "Year of enrollment" when time 0 is not an operation
# What a date X_VAR is drawn in: "year", "month", or "auto", which draws months
# when the dates span less than three years. A six-month cohort drawn in years
# is one bar and an axis from 2026.0 to 2026.5; in months it is six bars. While
# X_LABEL is still "Year of operation", a monthly axis reads "Month of
# operation". A column that is not a date is drawn as it is, whatever this says.
X_UNIT <- "auto"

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

# Demo: the longest label the figure pages and their captions show, in
# characters. Longer labels are shortened so that two labels that differ never
# read the same: a shared heading is abbreviated, then the label is cut and
# marked. Inf shows every label whole. Tables keep full labels, so a reader can
# look up what a shortened one stands for.
LABEL_MAX <- 40

# Demo: this job's own abbreviations, beyond the study's list, as
# c("Phrase" = "Abbrev"); NA drops one the study or group list supplies. NULL
# uses the study's list alone. The study's list is the abbreviations: block in
# _study.yml, over the group default shipped in hvtiRutilities.
ABBREVIATIONS <- NULL

# Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher);
# options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package.
# SAVE_FIGURES <- FALSE saves none; FIGURES keeps only the figures whose names
# start with one of its entries, e.g. FIGURES <- c("dc-eda-gfup"). The names are the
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
# unnumbered: checks the choices and defines helpers only; its tables and figures are child chunks elsewhere
# The follow-up choices are checked by hv_followup_panels() below; these
# check the variable choices.
column_names <- function(x) is.character(x) && !anyNA(x) && all(nzchar(x)) && !anyDuplicated(x)
if (!is.null(X_VAR) && (!column_names(X_VAR) || length(X_VAR) != 1L)) {
  stop("X_VAR must name one column, or be NULL for a build with no reference date.", call. = FALSE)
}
if (!is.character(X_LABEL) || length(X_LABEL) != 1L || is.na(X_LABEL) || !nzchar(X_LABEL)) {
  stop("X_LABEL must be one piece of text, the x-axis label.", call. = FALSE)
}
if (!is.character(X_UNIT) || length(X_UNIT) != 1L || !X_UNIT %in% c("auto", "year", "month")) {
  stop("X_UNIT must be \"auto\", \"year\" or \"month\".", call. = FALSE)
}
if (!is.null(VARIABLES) && (!column_names(VARIABLES) || !length(VARIABLES))) {
  stop("VARIABLES must be NULL or name distinct columns.", call. = FALSE)
}
if (!column_names(EXCLUDE)) stop("EXCLUDE must name distinct columns.", call. = FALSE)
if (!isTRUE(TRANSFORMS) && !isFALSE(TRANSFORMS)) stop("TRANSFORMS must be TRUE or FALSE.", call. = FALSE)
# The sets are read, and the study's checked, only where a page draws from them
# (below): a job that names its VARIABLES, or draws only follow-up, does not stop
# over a study set it never uses.
variable_set_error <- function(sets) {
  stop("VARIABLE_SET must be \"all\", or one or more of: ", paste(sets, collapse = ", "),
       ". Use \"all\" on its own. A study declares its own under variable_sets: in _study.yml.", call. = FALSE)
}
if (!is.character(VARIABLE_SET) || !length(VARIABLE_SET) || anyNA(VARIABLE_SET) || anyDuplicated(VARIABLE_SET) ||
      ("all" %in% VARIABLE_SET && length(VARIABLE_SET) > 1L)) {
  variable_set_error(names(hvtiRtemplates:::.variable_sets(.cfg)))
}
positive_whole <- function(x) is.numeric(x) && length(x) == 1L && !is.na(x) && is.finite(x) && x > 0 && x == floor(x)
for (value in list(GRID_NCOL, GRID_NROW, UNIQUE_LIMIT)) {
  if (!positive_whole(value)) stop("Grid dimensions and UNIQUE_LIMIT must be positive whole numbers.", call. = FALSE)
}
all_sections <- c("followup", "continuous", "percent", "count")
if (!column_names(SECTIONS) || !length(SECTIONS) || !all(SECTIONS %in% all_sections)) {
  stop("SECTIONS must be one or more of \"followup\", \"continuous\", \"percent\" and \"count\".", call. = FALSE)
}
if (!is.numeric(ALPHA) || length(ALPHA) != 1L || is.na(ALPHA) || ALPHA < 0 || ALPHA > 1) {
  stop("ALPHA must be one number from 0 to 1.", call. = FALSE)
}
if (!isTRUE(HOVER) && !isFALSE(HOVER)) stop("HOVER must be TRUE or FALSE.", call. = FALSE)
if (!is.numeric(LABEL_MAX) || length(LABEL_MAX) != 1L || is.na(LABEL_MAX) || LABEL_MAX < 4) {
  stop("LABEL_MAX must be one number, at least 4, or Inf to show every label whole.", call. = FALSE)
}
if (!is.null(ABBREVIATIONS) && (!(is.character(ABBREVIATIONS) || is.list(ABBREVIATIONS)) ||
                                  (length(ABBREVIATIONS) && is.null(names(ABBREVIATIONS))))) {
  stop('ABBREVIATIONS must be NULL or name each abbreviation by its phrase, c("Phrase" = "Abbrev").', call. = FALSE)
}
unknown <- setdiff(c(X_VAR, VARIABLES, EXCLUDE), names(dc_data))
if (length(unknown)) {
  stop("Unknown EDA column(s): ", paste(unknown, collapse = ", "), ".", hvtiRtemplates:::.column_case_hint(unknown, names(dc_data)),
       if (isTRUE(X_VAR %in% unknown)) " Set X_VAR in the study choices to the study's reference date or year column.",
       call. = FALSE)
}
# No identifier is drawn or summarized: the job's ID and KEY columns, which are the
# columns the data step used, so a ccfid, or the MRN it fell back to, is caught
# whatever its case, and any other column .no_values() names. Left out by default,
# they stop the job when named in VARIABLES.
# Direct identifiers (MRN, SSNs, names, contact details) are dropped at read, unless one is the ID. The name rules
# catch other identifier columns and dates: an id or identifier token, such as
# hosp_id, a date token or a _dt suffix, and the names ccfid and patientid,
# which have no "_" before "id"; a bare "id$" would also take carotid and
# steroid. The data rule catches columns that should not be drawn under a name
# nobody listed: dates, and text in which every value differs, once there are
# ten or more of them.
.job_selection <- attr(job_data$record, "selection")
.no_values <- hvtiRtemplates:::.no_values(dc_data, .job_selection$id, .job_selection$key)
if (!is.null(X_VAR)) hvtiRtemplates:::.refuse_display(X_VAR, .no_values, "X_VAR")
looks_like_id <- function(v) {
  !(v %in% hvtiRtemplates:::.displayable(v, .no_values)$keep) |
    grepl("(^|_)(id|identifier|date|datetime)($|_)|_dt$", v, ignore.case = TRUE) |
    grepl("^(ccf|pat|patient|study|subject|record|case)_?(id|num|no)$|^e?mrn$", v, ignore.case = TRUE) |
    vapply(dc_data[v], function(x) {
      seen <- x[!is.na(x)]
      inherits(x, c("Date", "POSIXt")) ||
        ((is.character(x) || is.factor(x)) && length(seen) >= 10L && !anyDuplicated(seen))
    }, logical(1L))
}
if (is.null(VARIABLES)) {
  candidates <- setdiff(names(dc_data), c(X_VAR, EXCLUDE))
  # The sets choose the continuous, percent and count pages; a follow-up-only
  # report draws none of them, so it neither needs nor checks them.
  if (!identical(VARIABLE_SET, "all") && any(SECTIONS != "followup")) {
    .variable_sets <- hvtiRtemplates:::.variable_sets(.cfg)
    if (!all(VARIABLE_SET %in% names(.variable_sets))) variable_set_error(names(.variable_sets))
    # The sets in the order named, each in its section order, are the page order;
    # a column on two sets keeps its place on the first.
    .chosen <- lapply(.variable_sets[VARIABLE_SET], unlist, use.names = FALSE)
    listed <- unique(unlist(.chosen, use.names = FALSE))
    # Matched whatever the case: a joined dataset's names need not be lowercase.
    on_list <- tolower(candidates) %in% listed
    outside <- candidates[!on_list]
    candidates <- candidates[on_list]
    candidates <- candidates[order(match(tolower(candidates), listed))]
    if (!length(candidates)) {
      stop("None of the columns in the variable set", if (length(VARIABLE_SET) > 1L) "s", " ",
           paste(VARIABLE_SET, collapse = ", "), " is in this dataset. Set VARIABLE_SET <- \"all\", or name the ",
           "columns in VARIABLES.", call. = FALSE)
    }
    for (.set in VARIABLE_SET) {
      cat(sum(tolower(candidates) %in% .chosen[[.set]]), "of the", length(.chosen[[.set]]), "columns in the", .set,
          "variable set are in this dataset.\n")
    }
    if (length(outside)) {
      cat("Not drawn, as columns outside the variable sets (name them in VARIABLES, or set VARIABLE_SET <- \"all\"):",
          paste(outside, collapse = ", "), "\n")
    }
  }
  left_out <- candidates[looks_like_id(candidates)]
  VARIABLES <- setdiff(candidates, left_out)
  if (length(left_out)) {
    cat("Left out as identifier or date columns (name a date in VARIABLES to draw it; an identifier is never drawn):",
        paste(left_out, collapse = ", "), "\n")
  }
  # One form per variable. hvtiRutilities::concept_map(), the rule the bootstrap screens
  # use, groups ln_age, in_age and age2 with age by name, but a name proves nothing here:
  # bmi2 can be a second measurement as easily as a square. So a form is left out only
  # when its values are an exact transform of the form drawn, and the grouping runs on
  # the displayable columns, so a plain form that is a KEY does not take its transforms
  # with it. A transform not listed here is drawn, a page too many rather than one lost.
  if (!TRANSFORMS && length(VARIABLES)) {
    .transforms <- list("log(%s)" = log, "log10(%s)" = log10, "log2(%s)" = log2, "1/%s" = function(v) 1 / v,
                        "%s^2" = function(v) v^2, "sqrt(%s)" = sqrt, "exp(%s)" = exp)
    .transform_of <- function(x, base) {
      if (!is.numeric(x) || !is.numeric(base)) return(NA_character_)
      for (form in names(.transforms)) {
        y <- suppressWarnings(.transforms[[form]](base))
        ok <- is.finite(x) & is.finite(y)
        if (sum(ok) >= 2L && identical(is.finite(x), is.finite(y)) &&
              isTRUE(all.equal(x[ok], y[ok], tolerance = 1e-6, check.attributes = FALSE))) return(form)
      }
      NA_character_
    }
    .forms <- hvtiRutilities::concept_map(VARIABLES)
    .plain <- stats::setNames(.forms$variable[.forms$representative], .forms$concept[.forms$representative])
    # In the dataset's order, which concept_map() does not keep.
    .forms <- .forms[!.forms$representative, , drop = FALSE]
    .forms <- .forms[order(match(.forms$variable, VARIABLES)), , drop = FALSE]
    .as <- vapply(seq_len(nrow(.forms)), function(i) {
      .transform_of(dc_data[[.forms$variable[[i]]]], dc_data[[.plain[[.forms$concept[[i]]]]]])
    }, character(1L))
    .dropped <- !is.na(.as)
    if (any(.dropped)) {
      .base <- .plain[.forms$concept[.dropped]]
      VARIABLES <- setdiff(VARIABLES, .forms$variable[.dropped])
      cat("Not drawn, as transforms of a variable drawn here, checked by their values (set TRANSFORMS <- TRUE to draw them):",
          paste(paste(.forms$variable[.dropped], "=", sprintf(.as[.dropped], .base)), collapse = ", "), "\n")
    }
  }
} else {
  VARIABLES <- setdiff(VARIABLES, EXCLUDE)
  hvtiRtemplates:::.refuse_display(VARIABLES, .no_values, "VARIABLES")
  suspect <- looks_like_id(VARIABLES)
  if (any(suspect)) {
    warning("Selected likely identifier or date field(s): ", paste(VARIABLES[suspect], collapse = ", "), call. = FALSE)
  }
}
```

    11 of the 239 columns in the ods variable set are in this dataset.
    Not drawn, as columns outside the variable sets (name them in VARIABLES, or set VARIABLE_SET <- "all"): patient_id, hx_dm, lvef, reop, iv_reop, vent, icu_hours, male, nonwhite, stroke, mr_grade, discharge, approach, valve_size, valve_type, prior_ops, match_pair, complication, los, log_los, cpb_time, lvedd, lvesd, la_diam, rvsp, e_e, mv_procedure, reint, iv_reint 

Code

``` r
if (!length(VARIABLES)) stop("No EDA variables remain after exclusions.", call. = FALSE)

# The column the pages draw against, named X_LABEL so the axis reads in the
# study's words, in a copy of the data the pages draw from (`dc_data` is left as it
# was read); X_VAR itself is never drawn as a variable. A date drawn in years
# becomes a decimal calendar year, the year plus the share of it gone by:
# hv_eda_pages() floors a number to whole years for the percent and count
# bars, and the continuous panels keep the decimal. A date drawn in months is
# a date for the continuous panels, and its calendar month, in order, for the
# bars, which .d_eda_bars carries. Any other column is drawn as it is.
# With no X_VAR, every patient shares one reference value, "All patients", so a
# continuous panel is the spread of a variable's values and a categorical panel
# a single bar. The template's default label is about operations, so it becomes
# "Cohort"; a label the study chose is kept.
.x <- if (is.null(X_VAR)) rep("All patients", nrow(dc_data)) else dc_data[[X_VAR]]
if (is.null(X_VAR) && identical(X_LABEL, "Year of operation")) X_LABEL <- "Cohort"
.x_bars <- NULL
.is_date <- inherits(.x, c("Date", "POSIXt"))
# A date-time is read as the day it fell on where it was recorded: as.Date()
# on a date-time takes the UTC day, which moves a late-evening operation in
# New York into the next day, and on the last of a month into the next month.
.as_day <- function(x) if (inherits(x, "POSIXt")) as.Date(format(x, "%Y-%m-%d")) else as.Date(x)
.x_unit <- if (!.is_date) "as is" else X_UNIT
if (identical(.x_unit, "auto")) {
  .span <- suppressWarnings(range(.as_day(.x), na.rm = TRUE))
  .x_unit <- if (all(is.finite(.span)) && as.numeric(diff(.span)) < 3 * 365.25) "month" else "year"
}
if (identical(.x_unit, "year")) {
  .lt <- as.POSIXlt(.x)
  .year <- .lt$year + 1900
  .days <- ifelse((.year %% 4 == 0 & .year %% 100 != 0) | .year %% 400 == 0, 366, 365)
  .x <- .year + .lt$yday / .days
} else if (identical(.x_unit, "month")) {
  .x <- .as_day(.x)
  .first <- as.Date(format(.x, "%Y-%m-01"))
  .months <- as.Date(character(0))
  if (!all(is.na(.first))) .months <- seq(min(.first, na.rm = TRUE), max(.first, na.rm = TRUE), by = "month")
  .x_bars <- factor(format(.first, "%b %Y"), levels = format(.months, "%b %Y"))
  if (identical(X_LABEL, "Year of operation")) X_LABEL <- "Month of operation"
}
if (X_LABEL %in% setdiff(names(dc_data), X_VAR)) {
  stop("X_LABEL, \"", X_LABEL, "\", is already a column of the data; choose another label.", call. = FALSE)
}
VARIABLES <- setdiff(VARIABLES, X_VAR)
.d_eda <- dc_data
.d_eda[[X_LABEL]] <- .x
.d_eda_bars <- .d_eda
if (!is.null(.x_bars)) .d_eda_bars[[X_LABEL]] <- .x_bars

# Labels come from the dataset; a variable without one is shown by its name.
# Shortened labels stay distinct, using the job's, the study's and the group's
# abbreviations, merged and checked by study_abbreviations().
.abbreviations <- hvtiRutilities::study_abbreviations(.cfg, extra = ABBREVIATIONS)
.labels <- label_map(dc_data, label_max = LABEL_MAX, abbreviations = .abbreviations)
labels <- stats::setNames(.labels$label, .labels$key)
# The abbreviations these variables' labels show, as a key in the caption of the
# page that shows them; a key printed once after a section's last page was not
# found (2026-11-11 training). "" when the page shortened nothing.
# label_map() records which abbreviation each variable's final label shows, so
# a label that says "SP" in its own words and is only cut is not counted as
# using the key's SP; searching the label text could not tell the two apart.
abbreviation_key <- function(vars) {
  used <- attr(.labels, "abbreviations")
  by_key <- attr(.labels, "abbreviations_by_key")
  hit <- used$abbreviation %in% by_key$abbreviation[by_key$key %in% vars]
  if (!any(hit)) return("")
  paste0(" Abbreviations: ", paste(used$abbreviation[hit], used$expansion[hit], sep = " = ", collapse = "; "), ".")
}

# Every table and figure below is a chunk of its own, emitted with knit_child(),
# so Quarto numbers it: a loop over panels or pages cannot give one chunk several
# labels. A label is a kind and a key, such as "tbl gfup all cohort".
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
# Link each saved figure relative to wherever this document sits. Quarto
# rewrites an absolute path into a broken relative one and then cannot embed
# the image, and a fixed "../graphs" would break for a job kept in a subfolder.
# error = FALSE returns the path unchanged when no relative path exists (two
# Windows drives), so the figure is still saved rather than the render stopping.
figure_link <- function(file) {
  xfun::relative_path(file, if (exists(".in") && !is.null(.in)) dirname(.in) else getwd(), error = FALSE)
}
figure_files <- character(0)
```

## Overview

Every column of the data this report read, in alphabetical order, with
its type, label and share missing. A column the sections below leave out
is still listed here, unless it looks like an identifier: those are
named below the table and not described.

Code

``` r
# unnumbered: its child chunk carries its own label and caption
# The same rule the sections use, applied whatever VARIABLES says, less its date
# half: a date's share missing is worth seeing, an identifier's is not.
is_date <- vapply(dc_data, inherits, logical(1L), c("Date", "POSIXt")) |
  grepl("(^|_)(date|datetime)($|_)|_dt$", names(dc_data), ignore.case = TRUE)
id_cols <- names(dc_data)[looks_like_id(names(dc_data)) & !is_date]
# Alphabetical, as PROC CONTENTS lists them; order = "varnum" lists them in dataset order.
contents <- hvtiRutilities::proc_contents(dc_data, order = "alpha")
shown <- contents$variables[!contents$variables$variable %in% id_cols, ]
.shown <- shown[, c("variable", "type", "label", "n_unique", "pct_missing")]
.child("tbl overview contents", paste0("Contents: ", nrow(dc_data), " rows, ", ncol(dc_data), " columns"),
       "knitr::kable(.shown, row.names = FALSE)")
```

Code

``` r
knitr::kable(.shown, row.names = FALSE)
```

| variable | type | label | n_unique | pct_missing |
|:---|:---|:---|---:|---:|
| age | Num | Age at operation (years) | 65 | 0.0 |
| approach | Char | Surgical or transcatheter replacement | 2 | 0.0 |
| bmi | Num | Body mass index (kg/m2) | 190 | 0.0 |
| complication | Num | Major postoperative complication | 2 | 0.0 |
| cpb_time | Num | Cardiopulmonary bypass time (minutes) | 120 | 0.0 |
| creat_pr | Num | Creatinine (mg/dL) | 147 | 9.4 |
| dead | Num | Death | 2 | 0.0 |
| discharge | Char | Discharge destination | 3 | 0.0 |
| dt_surg | Num | Date of operation | 766 | 0.0 |
| e_e | Num | Mitral E/e’ ratio | 188 | 5.4 |
| female | Num | Female | 2 | 0.0 |
| hx_chf | Num | History of heart failure | 2 | 0.0 |
| hx_dm | Num | Diabetes | 2 | 0.0 |
| icu_hours | Num | Hours in intensive care | 82 | 0.0 |
| iv_dead | Num | Follow-up to death or censoring (years) | 777 | 0.0 |
| iv_opyrs | Num | Years from 1 January 1990 to operation | 787 | 0.0 |
| iv_reint | Num | Follow-up to reintervention, death or censoring (years) | 775 | 0.0 |
| iv_reop | Num | Follow-up to reoperation (years) | 774 | 0.0 |
| la_diam | Num | Left atrial diameter (cm) | 32 | 5.8 |
| log_los | Num | Postoperative length of stay (log days) | 19 | 0.0 |
| los | Num | Postoperative length of stay (days) | 19 | 0.0 |
| lvedd | Num | LV end-diastolic dimension (cm) | 36 | 5.4 |
| lvef | Num | LV ejection fraction (%) | 53 | 0.0 |
| lvesd | Num | LV end-systolic dimension (cm) | 40 | 4.6 |
| male | Num | Male | 2 | 0.0 |
| match_pair | Num | In a matched pair (simulated) | 2 | 0.0 |
| mr_grade | Char | Postoperative mitral regurgitation grade | 4 | 0.0 |
| mv_procedure | Char | Mitral repair or replacement | 2 | 0.0 |
| nonwhite | Num | Non-white race | 2 | 0.0 |
| nyha_pr | Num | NYHA functional class | 4 | 0.0 |
| plvmassi | Num | LV mass index (g/m2) | 141 | 0.0 |
| prior_ops | Num | Number of prior cardiac operations | 4 | 0.0 |
| race_grp | Char | Race | 3 | 0.0 |
| reint | Num | Reintervention | 2 | 0.0 |
| reop | Num | Reoperation | 2 | 0.0 |
| rvsp | Num | RV systolic pressure (mmHg) | 58 | 4.2 |
| stroke | Char | Postoperative stroke | 2 | 0.0 |
| valve_size | Char | Prosthesis size | 3 | 0.0 |
| valve_type | Char | Prosthesis type | 3 | 0.0 |
| vent | Num | Prolonged ventilation | 2 | 0.0 |

Table 2: Contents: 800 rows, 41 columns

Code

``` r
if (length(id_cols)) cat("Identifier columns, not described:", paste(id_cols, collapse = ", "), "\n")
```

Identifier columns, not described: patient_id

Code

``` r
cat("\n::: {.callout-note}\nX_VAR is NULL, so the goodness of follow-up section is left out: X_VAR <- NULL marks a",
    "build with no operation date to draw follow-up against. If this build has one, set X_VAR to it to draw the",
    "section; otherwise leave \"followup\" out of SECTIONS to drop this note.\n:::\n")
```

Code

``` r
cat("\n## Goodness of follow-up\n\n")
```

## Goodness of follow-up

Code

``` r
cat("A point below the diagonal is follow-up short of what the close date allows. ",
    "A dead patient's point is where the death was recorded, so it is expected below ",
    "the line; it is the **blue** points drifting below it that need an explanation.\n\n", sep = "")
```

A point below the diagonal is follow-up short of what the close date
allows. A dead patient’s point is where the death was recorded, so it is
expected below the line; it is the **blue** points drifting below it
that need an explanation.

Code

``` r
# unnumbered: its child chunk carries its own label and caption
# hvtiPlotR::hv_followup_panels() checks every panel and event against the data,
# names every missing column at once, refuses a name used twice and the
# wrong-origin mistake, and works out the window the panels share. dc-gfup
# calls it with the same arguments, so these are that job's panels.
fp <- hvtiPlotR::hv_followup_panels(dc_data, opyrs_col = OPYRS, origin_year = ORIGIN_YEAR, opdate_col = OPDATE,
                                    panels = PANELS, events = EVENTS, close_date = CLOSE_DATE)
# The origin the panels used, read from OPDATE when ORIGIN_YEAR is NULL; the
# run record takes it from here.
.origin_year <- fp$meta$origin_year
close_date <- fp$meta$close_date
# Name the edit point a reader can find in this file, not the function's argument.
close_source <- if (is.null(CLOSE_DATE)) fp$meta$close_source else "set in CLOSE_DATE"
# A patient with an operation year but no operation date is drawn at the origin above,
# which nothing about that patient confirms. Count them, so the window table and a
# warning say how many points rest on an unchecked origin.
.unchecked <- if (is.null(OPDATE)) NULL else sum(!is.na(dc_data[[OPYRS]]) & is.na(dc_data[[OPDATE]]))
if (isTRUE(.unchecked > 0)) {
  warning(.unchecked, " patient(s) have ", OPYRS, " but no ", OPDATE, ", so their origin is not ",
          "checked against the operation date.", call. = FALSE)
}
# Operations before the origin are drawn, left of the diagonal, by an
# hvtiPlotR that counts them in meta$n_opyrs_negative; this row says how many,
# because a build counting from a later origin is a problem to fix there. An
# older hvtiPlotR refuses them instead, so the field is absent and so is the row.
.before <- fp$meta$n_opyrs_negative
.window <- data.frame(
  quantity = c("origin", "patients", "operation year missing",
               if (!is.null(.unchecked)) "origin not checked (no operation date)",
               if (!is.null(.before)) "operation before origin",
               "first operation", "last operation", "close date", "close date is"),
  value = c(paste0(fp$meta$origin_year, ", ", fp$meta$origin_source),
            fp$meta$n_obs, fp$meta$n_opyrs_missing, .unchecked, .before, format(fp$meta$first_operation),
            format(fp$meta$study_end), format(close_date), close_source)
)
.child("tbl gfup window", "Operation years and the close date", "knitr::kable(.window, row.names = FALSE)")
```

Code

``` r
knitr::kable(.window, row.names = FALSE)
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

Table 3: Operation years and the close date

Code

``` r
# unnumbered: each child chunk below carries its own label and caption
# Each death panel, and each event in an event panel, gets dc-gfup's follow-up
# table over its own two columns, through hvtiRutilities::followup_check(), the function dc-gfup calls. No identifier is
# selected, so the report carries no patient-level column; run dc-gfup to review
# the suspicious rows themselves.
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
# The statistics dc-gfup's follow-up table shows, total follow-up (sum) included.
.followup_stats <- c("n", "nmiss", "mean", "std", "min", "p15", "median", "p75", "p85", "p90", "max", "sum")
# dc-gfup's follow-up table, one row per interval and patient group, so a panel
# here shows the table that job shows. test-dc-eda.R keeps the two copies equal.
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
plots <- plot(fp, alpha = ALPHA)
panel_counts <- list()
for (i in seq_len(nrow(fp$data))) {
  row <- fp$data[i, ]
  nm <- row$panel
  panel_counts[[nm]] <- list(drawn = row$n_drawn, excluded = row$n_excluded)
  cat("\n### ", row$title, "\n\n", row$n_drawn, " patients drawn; ", row$n_excluded,
      " missing a column this panel needs.\n\n", sep = "")
  # The caption key names the house colors that COLORS <- NULL draws and the
  # shapes set here, so a study that sets COLORS renames them in .key below.
  if (row$type == "followup") {
    fc <- hvtiRutilities::followup_check(dc_data, time_cols = PANELS[[nm]]$time, event_col = PANELS[[nm]]$status,
                                         stats = .followup_stats)
    .followup <- .followup_table(fc, dc_data, PANELS[[nm]]$status)
    .child(paste("tbl gfup", nm, "followup"),
           paste0("Follow-up, ", row$title, ", by patient group: missing, negative and zero values, ",
                  "and the distribution (years)"),
           "knitr::kable(.followup, row.names = FALSE, digits = 3)")
    p <- plots[[nm]] +
      status_colors(c("Alive", "Dead")) +
      scale_shape_manual(values = c(Alive = 1, Dead = 4))
    .key <- "Blue open circles mark patients alive and red crosses patients who died"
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
  # Each event gets the follow-up table a death panel gets, over its own
  # indicator and interval and named as the figure names it. It sits outside
  # the branch above, which test-dc-eda.R keeps equal to dc-gfup's.
  if (row$type != "followup") {
    for (j in seq_len(k)) {
      .ev <- EVENTS[[nm]]$event[[j]]
      fc <- hvtiRutilities::followup_check(dc_data, time_cols = EVENTS[[nm]]$time[[j]], event_col = .ev,
                                           stats = .followup_stats)
      .followup <- .followup_table(fc, dc_data, .ev)
      # By the event's place in the panel, not its column name: .child() cleans
      # a label to lowercase letters, digits and hyphens, so ev_x and ev.x
      # would become one label and stop the render.
      .child(paste("tbl gfup", nm, "event", j, "followup"),
             paste0("Follow-up, ", levels[[1L + j]], ", by patient group: missing, negative and zero values, ",
                    "and the distribution (years)"),
             "knitr::kable(.followup, row.names = FALSE, digits = 3)")
    }
  }
  p <- p + labs(x = "Year of operation", y = "Follow-up (years)", color = NULL, shape = NULL) +
    theme_hv_manuscript(base_size = 12)
  file <- save_figure(p, paste0("dc-eda-gfup-", nm), linked = TRUE)
  .link <- figure_link(file)
  .child(paste("fig gfup", nm),
         paste0("Follow-up against year of operation, ", row$title, ". ", .key, " and the dashed orange diagonal ",
                "the longest follow-up possible for each year of operation."),
         "knitr::include_graphics(.link, error = FALSE)")
  figure_files <- c(figure_files, file)
}
```

### All deaths

800 patients drawn; 0 missing a column this panel needs.

Code

``` r
knitr::kable(.followup, row.names = FALSE, digits = 3)
```

| interval | patients | n | missing | negative | zero | mean | sd | min | p15 | median | p75 | p85 | p90 | max | total |
|:---|:---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| iv_dead | All patients | 800 | 0 | 0 | 0 | 9.479 | 8.087 | 0 | 1.538 | 7.137 | 14.286 | 18.964 | 22.244 | 34.604 | 7583.503 |
| iv_dead | Event | 445 | 0 | 0 | 0 | 7.064 | 6.403 | 0 | 0.957 | 5.022 | 11.120 | 14.135 | 17.266 | 26.513 | 3143.312 |
| iv_dead | Censored | 355 | 0 | 0 | 0 | 12.508 | 8.926 | 0 | 2.987 | 10.221 | 18.923 | 24.694 | 25.908 | 34.604 | 4440.190 |

Table 4: Follow-up, All deaths, by patient group: missing, negative and
zero values, and the distribution (years)

Code

``` r
knitr::include_graphics(.link, error = FALSE)
```

![](assets/38fa5e3bd8e6bc017e87ff2461284981.png)

Figure 1: Follow-up against year of operation, All deaths. Blue open
circles mark patients alive and red crosses patients who died and the
dashed orange diagonal the longest follow-up possible for each year of
operation.

### Reoperation

800 patients drawn; 0 missing a column this panel needs.

Code

``` r
knitr::kable(.followup, row.names = FALSE, digits = 3)
```

| interval | patients | n | missing | negative | zero | mean | sd | min | p15 | median | p75 | p85 | p90 | max | total |
|:---|:---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| iv_reop | All patients | 800 | 0 | 0 | 7 | 7.320 | 6.663 | 0.000 | 1.167 | 5.399 | 10.794 | 13.800 | 16.658 | 33.934 | 5855.969 |
| iv_reop | Event | 200 | 0 | 0 | 0 | 6.983 | 5.864 | 0.111 | 1.347 | 5.548 | 9.953 | 13.126 | 15.316 | 25.828 | 1396.657 |
| iv_reop | Censored | 600 | 0 | 0 | 7 | 7.432 | 6.909 | 0.000 | 1.114 | 5.314 | 11.261 | 14.299 | 17.688 | 33.934 | 4459.312 |

Table 5: Follow-up, Reoperation, by patient group: missing, negative and
zero values, and the distribution (years)

Code

``` r
knitr::include_graphics(.link, error = FALSE)
```

![](assets/0a748c50859ad49e2b9c579dd9b7c1f0.png)

Figure 2: Follow-up against year of operation, Reoperation. Blue open
circles mark patients without the event, green open triangles patients
with the event, and red crosses patients who died and the dashed orange
diagonal the longest follow-up possible for each year of operation.

Code

``` r
# unnumbered: defines the section helper only; its tables and figures are child chunks
# One section of hv_eda_pages() pages with its table. One categorical table
# serves the percent and the count sections, shown under whichever comes
# first, because a table can carry both columns where a figure needs two.
# Missing values are counted as a level, so a percentage is out of every
# patient, not only those with a value.
titles <- c(continuous = "Continuous variables", percent = "Categorical variables, percent",
            count = "Categorical variables, counts")
# What each panel draws, for the caption: a continuous page has no legend to read it from.
.eda_key <- c(continuous = paste0("Black filled circles mark patients, the solid blue line a LOESS smooth where a variable has ",
                                  "enough distinct values, and gray ticks along the bottom the patients missing the variable."),
              percent = paste("Stacked bars give the share of patients at each reference value, one house color per",
                              "category. The categories are told apart by color alone; the categorical frequency",
                              "table above names them."),
              count = paste("Stacked bars give the number of patients at each reference value, one house color per",
                            "category. The categories are told apart by color alone; the categorical frequency",
                            "table above names them."))
# With no X_VAR there is no reference value and nothing to smooth over: one column of points, one bar.
if (is.null(X_VAR)) {
  .eda_key[] <- c(paste("Black filled circles mark each patient's value, all patients in one column, and gray ticks",
                        "along the bottom the patients missing the variable."),
                  paste("Stacked bars give the share of patients in each category, one house color per category.",
                        "The categories are told apart by color alone; the categorical frequency table above names them."),
                  paste("Stacked bars give the number of patients in each category, one house color per category.",
                        "The categories are told apart by color alone; the categorical frequency table above names them."))
}
freq_section <- intersect(c("percent", "count"), SECTIONS)[1L]
draw_section <- function(section) {
  sec <- hvtiPlotR::hv_eda_pages(if (section == "continuous") .d_eda else .d_eda_bars, x_col = X_LABEL,
                                 section = section, var_cols = VARIABLES,
                                 labels = labels, unique_limit = UNIQUE_LIMIT)
  cat("\n## ", titles[[section]], " (", sec$meta$n_vars, ")\n\n", sep = "")
  if (!sec$meta$n_vars) {
    cat("No selected variable belongs to this section.\n\n")
    return(invisible(character(0)))
  }
  vars <- sec$data$variable
  if (section == "continuous") {
    stats <- hvtiRutilities::proc_means(dc_data, var_cols = vars, stats = c("n", "nmiss", "mean", "std", "min",
                                                                            "p15", "median", "p85", "max"))
    .child(paste("tbl eda", section, "summary"), "Continuous variables",
           "knitr::kable(stats, digits = 2, row.names = FALSE)")
  } else if (identical(section, freq_section)) {
    freq <- do.call(rbind, lapply(vars, function(v) {
      f <- hvtiRutilities::proc_freq(dc_data, v, missing = TRUE)
      level <- as.character(f[[1L]])
      data.frame(variable = v, level = ifelse(is.na(level), "(missing)", level),
                 n = f$Frequency, percent = round(f$Percent, 1))
    }))
    .child(paste("tbl eda", section, "frequencies"), "Categorical variables, missing counted",
           "knitr::kable(freq, row.names = FALSE)")
  }
  # With HOVER, the bars carry hover labels in HTML: a page names no categories, so a reader
  # hovers a bar for its category, reference value and count. The saved figure is the same either way.
  hover <- HOVER && section != "continuous" && knitr::is_html_output() && requireNamespace("ggiraph", quietly = TRUE) &&
    "hv_girafe" %in% getNamespaceExports("hvtiPlotR")
  pages <- plot(sec, ncol = GRID_NCOL, nrow = GRID_NROW, alpha = ALPHA, interactive = hover)
  files <- character(0)
  for (i in seq_along(pages)) {
    # A page of its own, the printed page, 6.5 by 9 in: a grid of GRID_NCOL by GRID_NROW panels.
    # 8 pt, not 12, because panels share a row: at 12 a long title and the year labels run
    # past a 3.25 in panel. No legend and no category names, so the bars fill the panel;
    # the frequency table above names the categories.
    # Every calendar month from the first to the last, an empty one included:
    # the bars re-factor the month, which would drop it and close the gap.
    .panels <- pages[[i]]
    if (section != "continuous" && !is.null(.x_bars)) .panels <- .panels & scale_x_discrete(limits = levels(.x_bars))
    .page <- hvtiRtemplates:::.eda_page_panels(.panels & scale_fill_hv() & theme_hv_manuscript(base_size = 8))
    file <- save_figure(.page,
                        sprintf("dc-eda-%s-page-%02d", section, i), width = 6.5, height = 9, linked = TRUE)
    on_page <- attr(pages[[i]], "variables")
    cat("\n### ", titles[[section]], ", page ", i, "\n\n", sep = "")
    .link <- figure_link(file)
    .child(paste("fig eda", section, "page", i),
           # Each label with its column name, so a reader knows which column to check.
           paste0(titles[[section]], ", page ", i, ": ", paste0(labels[on_page], " (", on_page, ")", collapse = ", "), ". ",
                  .eda_key[[section]], abbreviation_key(on_page)),
           if (hover) "hvtiPlotR::hv_girafe(.page, width = 6.5, height = 9)" else
             "knitr::include_graphics(.link, error = FALSE)")
    files <- c(files, file)
  }
  invisible(files)
}

# What an Exploration pair checks before it draws a subset: no column it draws may identify a
# patient, a column that looks like one is named as the standard sections name it, and the notice
# names what its tables let a reader learn about one patient. `cells` are counted by level with
# missing values, as its frequency table counts them; `extremes` are summarized, minimum and maximum included.
explore_check <- function(data, cells = NULL, extremes = NULL) {
  hvtiRtemplates:::.refuse_display(c(cells, extremes), .no_values, ".vars")
  suspect <- looks_like_id(c(cells, extremes))
  if (any(suspect)) {
    warning("Selected likely identifier or date field(s): ", paste(c(cells, extremes)[suspect], collapse = ", "), call. = FALSE)
  }
  hvtiRtemplates:::.identifiability_notice(hvtiRtemplates:::.identifiability_check(
    data, c(cells, extremes), extremes = extremes, tables = lapply(cells, identity)
  ))
}
```

Code

``` r
figure_files <- c(figure_files, draw_section("continuous"))
```

## Continuous variables (6)

Code

``` r
knitr::kable(stats, digits = 2, row.names = FALSE)
```

| variable | label | n | nmiss | mean | std | min | p15 | median | p85 | max |
|:---|:---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| age | Age at operation (years) | 800 | 0 | 62.38 | 12.18 | 32.00 | 49.00 | 63.00 | 75.00 | 100.00 |
| bmi | Body mass index (kg/m2) | 800 | 0 | 27.90 | 4.46 | 15.10 | 23.20 | 27.80 | 32.35 | 44.80 |
| plvmassi | LV mass index (g/m2) | 800 | 0 | 121.03 | 29.41 | 28.00 | 91.00 | 121.00 | 152.00 | 207.00 |
| creat_pr | Creatinine (mg/dL) | 725 | 75 | 1.09 | 0.36 | 0.43 | 0.75 | 1.02 | 1.43 | 2.76 |
| iv_opyrs | Years from 1 January 1990 to operation | 800 | 0 | 17.43 | 9.83 | 0.07 | 5.80 | 17.38 | 29.02 | 34.94 |
| iv_dead | Follow-up to death or censoring (years) | 800 | 0 | 9.48 | 8.09 | 0.00 | 1.54 | 7.14 | 18.96 | 34.60 |

Table 6: Continuous variables

### Continuous variables, page 1

Code

``` r
knitr::include_graphics(.link, error = FALSE)
```

![](assets/5bc24cd8b80812dbefe6834b713a4fff.png)

Figure 3: Continuous variables, page 1: Age at operation (years) (age),
Body mass index (kg/m2) (bmi), LV mass index (g/m2) (plvmassi),
Creatinine (mg/dL) (creat_pr), Years from 1 January 1990 to operation
(iv_opyrs), Follow-up to death or censoring (years) (iv_dead). Black
filled circles mark patients, the solid blue line a LOESS smooth where a
variable has enough distinct values, and gray ticks along the bottom the
patients missing the variable.

Code

``` r
figure_files <- c(figure_files, draw_section("percent"))
```

## Categorical variables, percent (5)

Code

``` r
knitr::kable(freq, row.names = FALSE)
```

| variable | level |   n | percent |
|:---------|:------|----:|--------:|
| female   | 0     | 501 |    62.6 |
| female   | 1     | 299 |    37.4 |
| race_grp | Black | 111 |    13.9 |
| race_grp | Other |  58 |     7.2 |
| race_grp | White | 631 |    78.9 |
| nyha_pr  | 1     | 129 |    16.1 |
| nyha_pr  | 2     | 360 |    45.0 |
| nyha_pr  | 3     | 275 |    34.4 |
| nyha_pr  | 4     |  36 |     4.5 |
| hx_chf   | 0     | 557 |    69.6 |
| hx_chf   | 1     | 243 |    30.4 |
| dead     | 0     | 355 |    44.4 |
| dead     | 1     | 445 |    55.6 |

Table 7: Categorical variables, missing counted

### Categorical variables, percent, page 1

Code

``` r
hvtiPlotR::hv_girafe(.page, width = 6.5, height = 9)
```

Figure 4: Categorical variables, percent, page 1: Female (female), Race
(race_grp), NYHA functional class (nyha_pr), History of heart failure
(hx_chf), Death (dead). Stacked bars give the share of patients at each
reference value, one house color per category. The categories are told
apart by color alone; the categorical frequency table above names them.

Code

``` r
figure_files <- c(figure_files, draw_section("count"))
```

## Categorical variables, counts (5)

### Categorical variables, counts, page 1

Code

``` r
hvtiPlotR::hv_girafe(.page, width = 6.5, height = 9)
```

Figure 5: Categorical variables, counts, page 1: Female (female), Race
(race_grp), NYHA functional class (nyha_pr), History of heart failure
(hx_chf), Death (dead). Stacked bars give the number of patients at each
reference value, one house color per category. The categories are told
apart by color alone; the categorical frequency table above names them.

## Exploration

NoteNot part of the standard analysis

The pages below are a place to look at the data: a subgroup, a few
columns the sections above draw among many. All six chunks ship with
`#| eval: false`, so an untouched report shows only their folded code.
Turn a pair on by removing that line from both its chunks (the second
reads the first’s `.x` and `.drawn`); it then renders with the report
and is saved nowhere, so none can reach a manuscript without a decision.
A subgroup you will report gets its own job, with its WHERE; ask the
questions here first.

Code

``` r
# Change the rows to look at: TRUE or FALSE for each row of dc_data, the job's cohort after WHERE.
#   .rows <- dc_data$age >= 70
.rows <- rep(TRUE, nrow(dc_data))
# Change the columns to draw, against X_LABEL as the pages above draw them.
.vars <- utils::head(VARIABLES, 4L)
.x <- .d_eda[.rows %in% TRUE, , drop = FALSE]
.xb <- .d_eda_bars[.rows %in% TRUE, , drop = FALSE]
# Which columns are continuous and which categorical, as hv_eda_pages() decides.
.drawn <- lapply(c(continuous = "continuous", percent = "percent"), function(section) {
  hvtiPlotR::hv_eda_pages(if (section == "continuous") .x else .xb, x_col = X_LABEL, section = section,
                          var_cols = .vars, labels = labels, unique_limit = UNIQUE_LIMIT)
})
# Refuses an identifier, and finds what the subset lets a reader learn about one patient.
cat(explore_check(.x, cells = .drawn$percent$data$variable, extremes = .drawn$continuous$data$variable))
# Each page drawn as the sections above draw theirs, months and house colors included, and printed, not saved.
for (.section in names(.drawn)) {
  if (!.drawn[[.section]]$meta$n_vars) next
  for (.page in plot(.drawn[[.section]], ncol = GRID_NCOL, nrow = GRID_NROW, alpha = ALPHA)) {
    if (.section != "continuous" && !is.null(.x_bars)) .page <- .page & scale_x_discrete(limits = levels(.x_bars))
    print(hvtiRtemplates:::.eda_page_panels(.page & scale_fill_hv() & theme_hv_manuscript(base_size = 8)))
  }
}
```

Code

``` r
# The columns drawn above, summarized as the sections above summarize them, missing values counted.
if (.drawn$continuous$meta$n_vars) {
  print(knitr::kable(hvtiRutilities::proc_means(.x, var_cols = .drawn$continuous$data$variable,
                                                stats = c("n", "nmiss", "mean", "std", "min", "p15", "median", "p85", "max")),
                     digits = 2, row.names = FALSE))
}
for (.v in .drawn$percent$data$variable) print(knitr::kable(hvtiRutilities::proc_freq(.x, .v, missing = TRUE), digits = 1))
```

Code

``` r
# Change the rows to look at: TRUE or FALSE for each row of dc_data, the job's cohort after WHERE.
#   .rows <- dc_data$age >= 70
.rows <- rep(TRUE, nrow(dc_data))
# Change the columns to draw, against X_LABEL as the pages above draw them.
.vars <- utils::head(VARIABLES, 4L)
.x <- .d_eda[.rows %in% TRUE, , drop = FALSE]
.xb <- .d_eda_bars[.rows %in% TRUE, , drop = FALSE]
# Which columns are continuous and which categorical, as hv_eda_pages() decides.
.drawn <- lapply(c(continuous = "continuous", percent = "percent"), function(section) {
  hvtiPlotR::hv_eda_pages(if (section == "continuous") .x else .xb, x_col = X_LABEL, section = section,
                          var_cols = .vars, labels = labels, unique_limit = UNIQUE_LIMIT)
})
# Refuses an identifier, and finds what the subset lets a reader learn about one patient.
cat(explore_check(.x, cells = .drawn$percent$data$variable, extremes = .drawn$continuous$data$variable))
# Each page drawn as the sections above draw theirs, months and house colors included, and printed, not saved.
for (.section in names(.drawn)) {
  if (!.drawn[[.section]]$meta$n_vars) next
  for (.page in plot(.drawn[[.section]], ncol = GRID_NCOL, nrow = GRID_NROW, alpha = ALPHA)) {
    if (.section != "continuous" && !is.null(.x_bars)) .page <- .page & scale_x_discrete(limits = levels(.x_bars))
    print(hvtiRtemplates:::.eda_page_panels(.page & scale_fill_hv() & theme_hv_manuscript(base_size = 8)))
  }
}
```

Code

``` r
# The columns drawn above, summarized as the sections above summarize them, missing values counted.
if (.drawn$continuous$meta$n_vars) {
  print(knitr::kable(hvtiRutilities::proc_means(.x, var_cols = .drawn$continuous$data$variable,
                                                stats = c("n", "nmiss", "mean", "std", "min", "p15", "median", "p85", "max")),
                     digits = 2, row.names = FALSE))
}
for (.v in .drawn$percent$data$variable) print(knitr::kable(hvtiRutilities::proc_freq(.x, .v, missing = TRUE), digits = 1))
```

Code

``` r
# Change the rows to look at: TRUE or FALSE for each row of dc_data, the job's cohort after WHERE.
#   .rows <- dc_data$age >= 70
.rows <- rep(TRUE, nrow(dc_data))
# Change the columns to draw, against X_LABEL as the pages above draw them.
.vars <- utils::head(VARIABLES, 4L)
.x <- .d_eda[.rows %in% TRUE, , drop = FALSE]
.xb <- .d_eda_bars[.rows %in% TRUE, , drop = FALSE]
# Which columns are continuous and which categorical, as hv_eda_pages() decides.
.drawn <- lapply(c(continuous = "continuous", percent = "percent"), function(section) {
  hvtiPlotR::hv_eda_pages(if (section == "continuous") .x else .xb, x_col = X_LABEL, section = section,
                          var_cols = .vars, labels = labels, unique_limit = UNIQUE_LIMIT)
})
# Refuses an identifier, and finds what the subset lets a reader learn about one patient.
cat(explore_check(.x, cells = .drawn$percent$data$variable, extremes = .drawn$continuous$data$variable))
# Each page drawn as the sections above draw theirs, months and house colors included, and printed, not saved.
for (.section in names(.drawn)) {
  if (!.drawn[[.section]]$meta$n_vars) next
  for (.page in plot(.drawn[[.section]], ncol = GRID_NCOL, nrow = GRID_NROW, alpha = ALPHA)) {
    if (.section != "continuous" && !is.null(.x_bars)) .page <- .page & scale_x_discrete(limits = levels(.x_bars))
    print(hvtiRtemplates:::.eda_page_panels(.page & scale_fill_hv() & theme_hv_manuscript(base_size = 8)))
  }
}
```

Code

``` r
# The columns drawn above, summarized as the sections above summarize them, missing values counted.
if (.drawn$continuous$meta$n_vars) {
  print(knitr::kable(hvtiRutilities::proc_means(.x, var_cols = .drawn$continuous$data$variable,
                                                stats = c("n", "nmiss", "mean", "std", "min", "p15", "median", "p85", "max")),
                     digits = 2, row.names = FALSE))
}
for (.v in .drawn$percent$data$variable) print(knitr::kable(hvtiRutilities::proc_freq(.x, .v, missing = TRUE), digits = 1))
```

## About this run

| Group | Item | Value |
|:---|:---|:---|
| Run | Started | 2026-12-18 14:43:03 EST |
|  | Ended | 2026-12-18 14:43:09 EST |
|  | Duration | 5 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Job | File | dc.eda.cohort.eda.qmd |
|  | Template | dc.eda |
|  | Subject | cohort |
|  | Type | eda |
|  | hvtiRtemplates | 1.7.7 |
| Dataset `built` | Version file | built_20261218.parquet |
|  | Version date | 2026-12-18 |
|  | Source file | built.rds |
|  | Rows kept | 800 rows on 800 patients |
|  | WHERE | none |
|  | sha256 | d99147a5c095 |
|  | Manifest | current |
| Reproducibility | renv | not active |
|  | Packages | hvtiRutilities 1.5.33, hvtiPlotR 2.8.29, ggplot2 4.0.3, patchwork 1.3.2 |
