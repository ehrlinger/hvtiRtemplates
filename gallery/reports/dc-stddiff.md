# Standardized differences

# Standardized differences

Published

2026-12-18 14:43

A `dc-stddiff` job is the balance table: for each baseline variable, the
standardized difference between two groups, before any adjustment and,
when the study has them, within the propensity-matched set and under
matching weights. It answers whether the groups are comparable, which a
p-value cannot: a p-value shrinks as the cohort grows, while a
standardized difference is in units of standard deviation and means the
same at 200 patients as at 20,000. The formatted table of group
summaries is a `dc-tables` job; this one reports the differences and
nothing else. An optional last section compares outcomes the same three
ways, as the SAS `%summarytable` call with `MWOUTCOMES=1` did.

The numbers come from `hvtiRpropensity::ps_stddiff()`, a port of the
2019 `%stddiff` macro (Artis, from Yang and Dalton 2012), which handles
Gaussian, skewed or ordinal, binary and categorical variables. It
replaces the 2009 `%std_dif` macro, which handled continuous and binary
variables only. The optional permutation reference is
`ps_stddiff_perm()`, the port of `%stddiffci`.

Code

``` r
# unnumbered: setup, and the box under the title
SUBJECT <- "approach"
TYPE    <- "balance"
.in <- knitr::current_input(dir = TRUE)
suppressPackageStartupMessages({
  library(hvtiRutilities)
  library(hvtiRpropensity)
  library(hvtiPlotR)
  library(ggplot2)
})
if (utils::packageVersion("hvtiRpropensity") < "0.2.8") {
  stop("This job needs hvtiRpropensity >= 0.2.8, the floor hvtiRtemplates declares; ",
       utils::packageVersion("hvtiRpropensity"), " is installed.", call. = FALSE)
}
if (utils::packageVersion("hvtiPlotR") < "2.8.29") {
  stop("This job needs hvtiPlotR >= 2.8.29 (the package floor) for hv_balance() and theme_hv_manuscript(); ",
       utils::packageVersion("hvtiPlotR"), " is installed.", call. = FALSE)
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

Edit these values for this study before rendering.

Code

``` r
# Demo: the dataset this job reads, by the name _study.yml registers it under.
# "built" is the study's built dataset, whatever its file is called. A file name
# with its extension, such as "match_set.rds", reads an unregistered file from
# the study's datasets folder, and marks the report a draft.
DATASET <- "built"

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

# MIGRATE-BEGIN: dc-stddiff-group
# Demo: the column that splits the cohort into the two groups compared (the
# SAS macro's GROUP=). Each difference is group 1 minus group 0, so the sign
# says which group carries more of a variable.
GROUP <- "approach"

# Demo: NULL when GROUP is already coded 0/1 or TRUE/FALSE. Otherwise the value
# of GROUP that is group 1, such as "transcatheter"; the one other value becomes
# group 0. A study with three or more arms compares them a pair at a time, as
# every study that has done this in SAS did: keep one pair with WHERE, for
# example WHERE <- quote(arm %in% c("A", "B")), and scaffold a job per pair.
GROUP_1 <- "transcatheter"
# MIGRATE-END: dc-stddiff-group

# MIGRATE-BEGIN: dc-stddiff-variables
# Demo: the variables, by type. The type chooses the formula, so it is given
# rather than guessed: an NYHA class stored as an integer would otherwise be
# treated as Gaussian. Carry the lists across from the SAS call's GAUSSIAN=,
# NONG_ORD= (skewed or ordinal), BINARY= and CATG= arguments. BINARY columns
# must be coded 0/1 or TRUE/FALSE; CATEGORICAL columns may have any coding.
GAUSSIAN    <- c("age", "bmi", "lvef")
NONG_ORD    <- "nyha_pr"
BINARY      <- c("female", "hx_chf", "hx_dm")
CATEGORICAL <- "race_grp"
# MIGRATE-END: dc-stddiff-variables

# MIGRATE-BEGIN: dc-stddiff-match
# Demo: NULL, or a 0/1 column marking the propensity-matched rows (the SAS
# job's SUBSET=match). Adds the matched comparison.
# A cm-match job registers the match as the dataset "match_set": DATASET <- "match_set", MATCH <- "match".
MATCH <- NULL
# MIGRATE-END: dc-stddiff-match

# Demo: NULL, or the column weighting the matched comparison. A 1:1 match needs
# none. A cm-match job with RATIO above 1 matches several controls to a treated
# patient and writes match_wt, 1/m for each of a set's m controls, so the set's
# controls count as one patient: MATCH_WEIGHT <- "match_wt". Unweighted, the
# matched comparison would describe a sample no matched analysis uses.
MATCH_WEIGHT <- NULL

# MIGRATE-BEGIN: dc-stddiff-weight
# Demo: NULL, or the column of matching weights (the SAS job's WEIGHT=). Adds
# the weighted comparison. Every weight must be positive and finite.
# A cm-match job's match_set carries its weights as WEIGHT <- "weight", for the
# ESTIMAND that job chose: ESTIMAND "ATM" there gives the matching weights, the
# SAS mt_wt.
WEIGHT <- NULL
# MIGRATE-END: dc-stddiff-weight

# Demo: the absolute difference above which a variable is called imbalanced.
# 0.10 is the convention (Austin 2009); a protocol may name another.
THRESHOLD <- 0.10

# MIGRATE-BEGIN: dc-stddiff-perm
# Demo: 0 skips the permutation reference. A number, such as 1000 (the
# %stddiffci default), adds it for the unadjusted and matched comparisons;
# SEED makes the permutations repeat exactly from render to render.
N_PERM <- 200L
SEED   <- 20261006
# MIGRATE-END: dc-stddiff-perm

# MIGRATE-BEGIN: dc-stddiff-outcomes
# Demo: character() leaves out the Outcomes section. Otherwise the outcomes to
# compare between the groups (the SAS %summarytable call with MWOUTCOMES=1),
# each coded 0/1 for an event, such as hospital death, or numeric for a
# measurement, such as length of stay. They are compared unadjusted, in the
# matched set and under WEIGHT, whichever of those the job has.
OUTCOMES <- character()
# MIGRATE-END: dc-stddiff-outcomes

# Demo: bootstrap replicates for the p-values of a weighted comparison (%mw_var's
# RESAMPL=). SEED above makes them repeat exactly.
N_BOOT <- 1000

# Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher);
# options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package.
# SAVE_FIGURES <- FALSE saves none; FIGURES keeps only the figures whose names
# start with one of its entries, e.g. FIGURES <- c("dc-stddiff-balance"). The names are the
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
# Every choice is checked against the data before any difference is computed,
# so a misspelled column stops here by name rather than as an error from inside
# ps_stddiff().
.id <- attr(job_data$record, "selection")$id
.selection <- attr(job_data$record, "selection")
.no_values <- hvtiRtemplates:::.no_values(dc_data, .selection$id, .selection$key)
hvtiRtemplates:::.refuse_display(c(GROUP, GAUSSIAN, NONG_ORD, BINARY, CATEGORICAL), .no_values, "GROUP or the variable lists")
one_column <- function(x, setting) {
  if (!is.null(x) && !(is.character(x) && length(x) == 1L && !is.na(x))) {
    stop(setting, " must be NULL or a single column name.", call. = FALSE)
  }
}
one_column(GROUP, "GROUP")
if (is.null(GROUP)) stop("GROUP must name the column that splits the two groups.", call. = FALSE)
one_column(MATCH, "MATCH")
one_column(WEIGHT, "WEIGHT")
one_column(MATCH_WEIGHT, "MATCH_WEIGHT")
if (!is.null(MATCH_WEIGHT) && is.null(MATCH)) {
  stop("MATCH_WEIGHT needs MATCH: it weights the matched comparison, so name the match column too.", call. = FALSE)
}
# A cm-match set with several controls per treated patient carries match_wt; read unweighted, its matched
# comparison counts each control as a whole patient.
if (!is.null(MATCH) && is.null(MATCH_WEIGHT) && "match_wt" %in% names(dc_data)) {
  stop("The data carry match_wt, the weight of a match with several controls per treated patient. ",
       "Set MATCH_WEIGHT <- \"match_wt\" so the matched comparison uses it.", call. = FALSE)
}
if (!(is.numeric(THRESHOLD) && length(THRESHOLD) == 1L && !is.na(THRESHOLD) && THRESHOLD > 0)) {
  stop("THRESHOLD must be one positive number, such as 0.10.", call. = FALSE)
}
if (!(is.numeric(N_PERM) && length(N_PERM) == 1L && !is.na(N_PERM) && N_PERM >= 0 && N_PERM == round(N_PERM))) {
  stop("N_PERM must be 0, to skip the permutation reference, or a whole number of permutations.", call. = FALSE)
}
vars <- list(gaussian_cols = GAUSSIAN, nong_ord_cols = NONG_ORD, binary_cols = BINARY, categorical_cols = CATEGORICAL)
all_vars <- unlist(vars, use.names = FALSE)
if (!length(all_vars)) stop("Name at least one variable under GAUSSIAN, NONG_ORD, BINARY or CATEGORICAL.", call. = FALSE)
twice <- unique(all_vars[duplicated(all_vars)])
if (length(twice)) {
  stop("A variable may be listed under one type only: ", paste(twice, collapse = ", "), call. = FALSE)
}
unknown <- setdiff(unique(c(GROUP, MATCH, MATCH_WEIGHT, WEIGHT, all_vars)), names(dc_data))
if (length(unknown)) {
  stop("Unknown column(s): ", paste(unknown, collapse = ", "), ".", hvtiRtemplates:::.column_case_hint(unknown, names(dc_data)),
       call. = FALSE)
}
# The identifier, the group and the design columns describe how rows were
# chosen or weighted, not the patients, so none of them is a covariate.
design <- intersect(all_vars, c(.id, GROUP, MATCH, MATCH_WEIGHT, WEIGHT))
if (length(design)) {
  stop("Not a covariate, so not compared: ", paste(design, collapse = ", "), call. = FALSE)
}

# ps_stddiff() takes a 0/1 group. When GROUP holds two other values, GROUP_1
# says which is group 1, and the recoded column is what every comparison uses.
group_col <- GROUP
group_names <- c("0" = paste(GROUP, "= 0"), "1" = paste(GROUP, "= 1"))
if (!is.null(GROUP_1)) {
  # Shape first: a vector would reach `||` below as several logicals and stop
  # with R's own length error, which names neither GROUP_1 nor the fix.
  if (length(GROUP_1) != 1L || is.na(GROUP_1)) {
    stop("GROUP_1 must be NULL or one value of ", GROUP, ", such as \"transcatheter\".", call. = FALSE)
  }
  seen <- sort(unique(as.character(dc_data[[GROUP]][!is.na(dc_data[[GROUP]])])))
  if (length(seen) != 2L || !(as.character(GROUP_1) %in% seen)) {
    stop("GROUP_1 must be one of exactly two values of ", GROUP, "; the data hold ",
         length(seen), ": ", paste(utils::head(seen, 10L), collapse = ", "),
         ". With more than two, keep one pair with WHERE and run a job per pair.", call. = FALSE)
  }
  group_col <- ".stddiff_group"
  dc_data[[group_col]] <- as.integer(as.character(dc_data[[GROUP]]) == as.character(GROUP_1))
  group_names <- c("0" = setdiff(seen, as.character(GROUP_1)), "1" = as.character(GROUP_1))
}

# The comparisons. Unadjusted always; Matched and Weighted when the study named
# their columns. A matched row is MATCH == 1, and a missing MATCH is unmatched.
comparisons <- list(Unadjusted = list(data = dc_data, weight = NULL))
if (!is.null(MATCH)) {
  m <- dc_data[[MATCH]]
  if (!(is.logical(m) || (is.numeric(m) && all(m[!is.na(m)] %in% c(0, 1))))) {
    stop("MATCH must be a 0/1 or TRUE/FALSE column; ", MATCH, " is not.", call. = FALSE)
  }
  in_match <- !is.na(m) & m == 1
  if (!any(in_match)) stop("No row has ", MATCH, " == 1, so there is no matched set to compare.", call. = FALSE)
  comparisons$Matched <- list(data = dc_data[in_match, , drop = FALSE], weight = MATCH_WEIGHT)
}
if (!is.null(WEIGHT)) comparisons$Weighted <- list(data = dc_data, weight = WEIGHT)

run_stddiff <- function(cmp) {
  hvtiRpropensity::ps_stddiff(cmp$data, treatment_col = group_col,
                              gaussian_cols = vars$gaussian_cols, nong_ord_cols = vars$nong_ord_cols,
                              binary_cols = vars$binary_cols, categorical_cols = vars$categorical_cols,
                              weight_col = cmp$weight)
}
results <- lapply(comparisons, run_stddiff)

# One row per variable, a column per comparison. A variable's label, where the
# dataset carries one, is what a reader will recognize.
first <- results[[1L]]$tables$stddiff
balance <- data.frame(variable = first$variable,
                      label = ifelse(is.na(first$label), first$variable, first$label),
                      type = first$type)
for (nm in names(results)) balance[[nm]] <- results[[nm]]$tables$stddiff$stddiff

# The groups each comparison saw. A weighted comparison also reports the sum of
# weights, because that, not the row count, is the size of the weighted groups.
.any_weight <- !is.null(WEIGHT) || !is.null(MATCH_WEIGHT)
group_counts <- do.call(rbind, lapply(names(comparisons), function(nm) {
  cmp <- comparisons[[nm]]
  g <- cmp$data[[group_col]]
  row <- data.frame(comparison = nm,
                    n0 = sum(!is.na(g) & g == 0), n1 = sum(!is.na(g) & g == 1))
  if (.any_weight) {
    w <- if (is.null(cmp$weight)) rep(NA_real_, length(g)) else cmp$data[[cmp$weight]]
    row$w0 <- if (is.null(cmp$weight)) NA_real_ else sum(w[!is.na(g) & g == 0])
    row$w1 <- if (is.null(cmp$weight)) NA_real_ else sum(w[!is.na(g) & g == 1])
  }
  row
}))
names(group_counts)[2:3] <- paste("n,", group_names)
if (.any_weight) names(group_counts)[4:5] <- paste("sum of weights,", group_names)

summary_rows <- data.frame(
  comparison = names(results),
  variables = nrow(balance),
  above = vapply(names(results), function(nm) sum(abs(balance[[nm]]) > THRESHOLD, na.rm = TRUE), integer(1)),
  largest = vapply(names(results), function(nm) {
    x <- abs(balance[[nm]])
    if (all(is.na(x))) NA_real_ else max(x, na.rm = TRUE)
  }, numeric(1)),
  undefined = vapply(names(results), function(nm) sum(is.na(balance[[nm]])), integer(1))
)
names(summary_rows) <- c("comparison", "variables", paste("|d| >", THRESHOLD), "largest |d|", "not defined")

# The permutation reference covers the unweighted comparisons only. A matching
# weight depends on the group, so permuting the groups needs the weights refit
# on every permutation; ps_stddiff_perm() takes a reweight function for that,
# and writing one is the study's propensity model, not this job's. match_wt
# depends on the match, which a permutation would redo, so a weighted matched
# comparison has no reference either.
perm <- list()
if (N_PERM > 0) {
  for (nm in names(comparisons)[vapply(comparisons, function(cmp) is.null(cmp$weight), logical(1))]) {
    perm[[nm]] <- hvtiRpropensity::ps_stddiff_perm(
      comparisons[[nm]]$data, treatment_col = group_col,
      gaussian_cols = vars$gaussian_cols, nong_ord_cols = vars$nong_ord_cols,
      binary_cols = vars$binary_cols, categorical_cols = vars$categorical_cols,
      n_perm = as.integer(N_PERM), seed = SEED
    )$tables$stddiff_perm
    perm[[nm]]$label <- ifelse(is.na(perm[[nm]]$label), perm[[nm]]$variable, perm[[nm]]$label)
    perm[[nm]] <- perm[[nm]][c("variable", "label", "type", "observed", "p2_5", "p16", "p50", "p84", "p97_5")]
    names(perm[[nm]]) <- c("variable", "label", "type", "observed", "2.5%", "16%", "50%", "84%", "97.5%")
  }
}
```

Code

``` r
# Flags what a reader could learn about one patient, by column and count. It changes no number.
# The report shows each comparison's group sizes and differences, never a variable's levels or
# values. A weighted comparison has the unadjusted patients, so only the matched set adds a count.
cat(hvtiRtemplates:::.identifiability_notice(do.call(rbind, lapply(setdiff(names(comparisons), "Weighted"), function(nm) {
  .g <- comparisons[[nm]]$data[GROUP]
  if (nm != "Unadjusted") names(.g) <- paste0(GROUP, ", ", nm)
  hvtiRtemplates:::.identifiability_check(.g, by = names(.g))
}))))
```

## Groups compared

Group 1 is **transcatheter** and group 0 is **surgical**. Every
difference below is group 1 minus group 0, so a positive value means
group 1 has more of the variable: a higher mean, a higher rank, or a
larger proportion at the variable’s last level.

Code

``` r
.kable_na <- options(knitr.kable.NA = "")
knitr::kable(group_counts, row.names = FALSE, digits = 1)
options(.kable_na)
```

| comparison | n, surgical | n, transcatheter |
|:-----------|------------:|-----------------:|
| Unadjusted |         514 |              286 |

Table 2: The two groups, in each comparison

## Standardized differences

Code

``` r
knitr::kable(summary_rows, row.names = FALSE, digits = 3)
```

| comparison | variables | \|d\| \> 0.1 | largest \|d\| | not defined |
|:-----------|----------:|-------------:|--------------:|------------:|
| Unadjusted |         8 |            4 |         0.845 |           0 |

Table 3: Variables above the imbalance threshold, by comparison

Code

``` r
.kable_na <- options(knitr.kable.NA = "")
knitr::kable(balance, row.names = FALSE, digits = 3)
options(.kable_na)
```

| variable | label                    | type        | Unadjusted |
|:---------|:-------------------------|:------------|-----------:|
| age      | Age at operation (years) | gaussian    |      0.845 |
| bmi      | Body mass index (kg/m2)  | gaussian    |     -0.092 |
| lvef     | LV ejection fraction (%) | gaussian    |     -0.343 |
| nyha_pr  | NYHA functional class    | nong_ord    |     -0.056 |
| female   | Female                   | binary      |     -0.066 |
| hx_chf   | History of heart failure | binary      |      0.439 |
| hx_dm    | Diabetes                 | binary      |      0.045 |
| race_grp | Race                     | categorical |      0.116 |

Table 4: Standardized difference of each variable, group 1 minus group 0

The values are proportions of a standard deviation, so 0.10 is a tenth
of one. The SAS output labeled the column `(%)` without multiplying by
100, and these values match it. A Gaussian difference divides by the
square root of the average of the two groups’ variances, not a pooled
variance, so it is not Cohen’s d when the groups differ in size. A
categorical difference with more than two levels is the Mahalanobis form
and is never negative. A blank is a difference that is not defined: a
variable with no spread in either group, or with no values.
`ps_stddiff()`’s help page gives every formula.

## Balance figure

Code

``` r
# unnumbered: each page below is a child chunk with its own label and caption
# The figure keeps the table's units, proportions of a standard deviation, so
# the threshold lines sit at the THRESHOLD the summary table counts against.
long <- do.call(rbind, lapply(names(results), function(nm) {
  data.frame(variable = balance$label, comparison = nm, std_diff = balance[[nm]])
}))
long <- long[!is.na(long$std_diff), , drop = FALSE]
# The house palette for the comparisons, and a shape each, so the figure still
# reads in grayscale.
.levels <- names(results)
.cap <- paste("Standardized difference of each variable, one row per variable, for each comparison. A blue",
              "circle, vermillion triangle and green square mark the first, second and third comparison in",
              "turn, the solid vertical line zero difference, the dotted vertical lines the imbalance",
              "threshold, and the dashed horizontal lines the variable rows.")
# One row per variable, 0.25 in each under 1.5 in of axis and legend, on the
# printed page: 6.5 by 9 in holds 30 rows, and more variables go on further
# pages, each a numbered figure of its own.
# Only variables with a difference to draw: one whose difference is undefined,
# a constant say, was dropped from `long` above, and a page of nothing but
# those would hand hv_balance() no data.
.vars <- unique(balance$label[balance$label %in% long$variable])
.pages <- split(.vars, ceiling(seq_along(.vars) / 30L))
.fence <- strrep("`", 3)
for (.i in seq_along(.pages)) {
  .on <- .pages[[.i]]
  bal <- hvtiPlotR::hv_balance(long[long$variable %in% .on, , drop = FALSE], variable_col = "variable",
                               group_col = "comparison", std_diff_col = "std_diff", var_levels = rev(.on),
                               threshold = THRESHOLD)
  p <- plot(bal) +
    scale_color_manual(values = stats::setNames(hv_palette(length(.levels)), .levels)) +
    scale_shape_manual(values = stats::setNames(c(16, 17, 15)[seq_along(.levels)], .levels)) +
    labs(x = "Standardized difference (group 1 minus group 0)", y = NULL, color = NULL, shape = NULL) +
    theme_hv_manuscript(base_size = 12) +
    # The manuscript theme drops the legend; this figure needs it to say which
    # comparison each point is.
    theme(legend.position = "top")
  file <- save_figure(p, sprintf("dc-stddiff-balance-page-%02d", .i), width = 6.5,
                      height = max(3, 1.5 + 0.25 * length(.on)), linked = TRUE)
  # This document sits in descriptive/ and the figure is written to graphs/, so
  # the image link is the figure's path relative to this document.
  .link <- xfun::relative_path(file, if (!is.null(.in)) dirname(.in) else getwd(), error = FALSE)
  .caption <- if (length(.pages) > 1L) {
    paste0(.cap, " Page ", .i, " of ", length(.pages), ": ", .on[[1L]], " to ", .on[[length(.on)]], ".")
  } else {
    .cap
  }
  cat(knitr::knit_child(text = c(
    paste0(.fence, "{r}"), paste0("#| label: fig-balance-", .i),
    paste0("#| fig-cap: ", encodeString(.caption, quote = "\"")),
    "knitr::include_graphics(.link, error = FALSE)", .fence
  ), envir = environment(), quiet = TRUE), sep = "\n")
  cat("\n")
}
```

Code

``` r
knitr::include_graphics(.link, error = FALSE)
```

![](assets/eaa569acff405002b4353a255d3bb51f.png)

Figure 1: Standardized difference of each variable, one row per
variable, for each comparison. A blue circle, vermillion triangle and
green square mark the first, second and third comparison in turn, the
solid vertical line zero difference, the dotted vertical lines the
imbalance threshold, and the dashed horizontal lines the variable rows.

## Permutation reference

Code

``` r
# unnumbered: each child chunk below carries its own label and caption
if (!length(perm)) {
  cat("Not computed: `N_PERM` is 0. Set it under Study choices to add one.\n")
} else {
  .fence <- strrep("`", 3)
  for (nm in names(perm)) {
    .perm <- perm[[nm]]
    cat(knitr::knit_child(text = c(
      paste0(.fence, "{r}"), paste0("#| label: tbl-perm-", tolower(nm)),
      paste0("#| tbl-cap: ", encodeString(paste0(nm, ": observed difference and the percentiles of ",
                                                 N_PERM, " permutations of the groups"), quote = "\"")),
      "knitr::kable(.perm, row.names = FALSE, digits = 3)", .fence
    ), envir = environment(), quiet = TRUE), sep = "\n")
    cat("\n")
  }
  if (!is.null(WEIGHT)) {
    cat("The weighted comparison has no reference: its weights depend on the groups, so each",
        "permutation needs them refit. See `reweight` in `?ps_stddiff_perm`.\n")
  }
  if (!is.null(MATCH_WEIGHT)) {
    cat("The matched comparison, weighted by ", MATCH_WEIGHT, ", has no reference: its weights come from the match, ",
        "which each permutation would redo.\n", sep = "")
  }
}
```

Code

``` r
knitr::kable(.perm, row.names = FALSE, digits = 3)
```

| variable | label | type | observed | 2.5% | 16% | 50% | 84% | 97.5% |
|:---|:---|:---|---:|---:|---:|---:|---:|---:|
| age | Age at operation (years) | gaussian | 0.845 | -0.136 | -0.066 | 0.002 | 0.075 | 0.140 |
| bmi | Body mass index (kg/m2) | gaussian | -0.092 | -0.149 | -0.085 | -0.007 | 0.079 | 0.141 |
| lvef | LV ejection fraction (%) | gaussian | -0.343 | -0.135 | -0.071 | -0.001 | 0.075 | 0.126 |
| nyha_pr | NYHA functional class | nong_ord | -0.056 | -0.121 | -0.058 | 0.010 | 0.083 | 0.163 |
| female | Female | binary | -0.066 | -0.123 | -0.078 | 0.001 | 0.080 | 0.153 |
| hx_chf | History of heart failure | binary | 0.439 | -0.142 | -0.070 | 0.002 | 0.072 | 0.143 |
| hx_dm | Diabetes | binary | 0.045 | -0.155 | -0.087 | 0.006 | 0.084 | 0.149 |
| race_grp | Race | categorical | 0.116 | 0.026 | 0.048 | 0.082 | 0.145 | 0.188 |

Table 5: Unadjusted: observed difference and the percentiles of 200
permutations of the groups

The percentiles describe the difference label shuffling alone produces,
when group carries no information about a variable. They are **not** a
confidence interval for the observed value, whatever `%stddiffci`’s name
suggests. An observed difference outside the 2.5 to 97.5 range is larger
than chance assignment tends to produce; 16 to 84 is the central 68%.

## Outcomes

Code

``` r
# Each outcome in each comparison: the groups' summaries, the difference and a
# p-value. An unweighted comparison tests as %summarytable did, a chi-square (or
# Fisher's exact test when an expected count is below 5) for an event and a
# two-sample t test for a measurement. A weighted comparison has no such test,
# so it takes %mw_var's: the weighted difference, with its SD and percentiles
# over N_BOOT resamples within each group, the weights held fixed
# (hvtiRpropensity::ps_mw_var()). A 1:k matched set is weighted by MATCH_WEIGHT,
# so it is tested the weighted way too.
outcome_tables <- list()
if (length(OUTCOMES)) {
  if (!is.character(OUTCOMES) || anyNA(OUTCOMES)) stop("OUTCOMES must be character() or column names.", call. = FALSE)
  .missing <- setdiff(OUTCOMES, names(dc_data))
  if (length(.missing)) {
    stop("OUTCOMES names columns the data does not have: ", toString(.missing), ".", call. = FALSE)
  }
  .clash <- intersect(OUTCOMES, c(.id, GROUP, MATCH, MATCH_WEIGHT, WEIGHT, all_vars))
  if (length(.clash)) {
    stop("OUTCOMES names columns already used as a baseline variable or design column: ", toString(.clash), ".",
         call. = FALSE)
  }
  .binary <- vapply(OUTCOMES, function(o) {
    y <- dc_data[[o]]
    if (!is.numeric(y) && !is.logical(y)) stop("Outcome ", o, " must be numeric, or 0/1 for an event.", call. = FALSE)
    all(y[!is.na(y)] %in% c(0, 1))
  }, logical(1))
  if (!is.numeric(N_BOOT) || length(N_BOOT) != 1L || !is.finite(N_BOOT) || N_BOOT < 1 || N_BOOT != round(N_BOOT)) {
    stop("N_BOOT must be one positive whole number.", call. = FALSE)
  }
  .label <- function(o) {
    l <- attr(dc_data[[o]], "label", exact = TRUE)
    if (is.null(l) || !nzchar(l)) o else as.character(l)
  }
  .fmt <- function(x) formatC(x, digits = 3, format = "fg", flag = "#")
  .p <- function(p) ifelse(is.na(p), NA_character_, ifelse(p < 0.0001, "<.0001", sprintf("%.4f", p)))
  .unweighted <- function(dat) {
    g <- dat[[group_col]]
    do.call(rbind, lapply(OUTCOMES, function(o) {
      y <- as.numeric(dat[[o]])
      ok <- !is.na(y) & !is.na(g)
      y <- y[ok]
      gg <- g[ok]
      if (.binary[[o]]) {
        tab <- table(factor(gg, 0:1), factor(y, 0:1))
        ev <- tab[, "1"]
        n <- rowSums(tab)
        test <- if (all(n > 0) && sum(ev) > 0 && sum(ev) < sum(n)) {
          if (any(suppressWarnings(stats::chisq.test(tab, correct = FALSE)$expected) < 5)) "Fisher" else "chi-square"
        } else {
          NA_character_
        }
        p <- switch(if (is.na(test)) "none" else test, Fisher = stats::fisher.test(tab)$p.value,
                    `chi-square` = stats::chisq.test(tab, correct = FALSE)$p.value, NA_real_)
        s <- sprintf("%d of %d (%.1f%%)", ev, n, 100 * ev / n)
        dif <- ev[[2L]] / n[[2L]] - ev[[1L]] / n[[1L]]
      } else {
        n <- c(sum(gg == 0), sum(gg == 1))
        m <- c(mean(y[gg == 0]), mean(y[gg == 1]))
        sd <- c(stats::sd(y[gg == 0]), stats::sd(y[gg == 1]))
        # t.test() stops on a measurement that does not vary within either group, which would take every
        # other outcome down with it. Check its own condition first: the pooled standard error.
        se <- sqrt(((n[[1L]] - 1) * sd[[1L]]^2 + (n[[2L]] - 1) * sd[[2L]]^2) / (sum(n) - 2) * sum(1 / n))
        test <- if (!all(n > 1)) {
          NA_character_
        } else if (!is.finite(se) || se < 10 * .Machine$double.eps * max(abs(m))) {
          "none: no variation"
        } else {
          "t test"
        }
        p <- if (identical(test, "t test")) stats::t.test(y[gg == 1], y[gg == 0], var.equal = TRUE)$p.value else NA_real_
        s <- paste0(.fmt(m), " \u00b1 ", .fmt(sd), " (n = ", n, ")")
        dif <- m[[2L]] - m[[1L]]
      }
      data.frame(outcome = .label(o), g0 = s[[1L]], g1 = s[[2L]], difference = .fmt(dif), p = .p(p), test = test)
    }))
  }
  .weighted <- function(dat, w) {
    # ps_mw_var() takes numeric outcomes only, so a TRUE/FALSE event is passed as 0/1.
    dat[OUTCOMES] <- lapply(dat[OUTCOMES], function(y) if (is.logical(y)) as.numeric(y) else y)
    mw <- hvtiRpropensity::ps_mw_var(dat, treatment_col = group_col, outcome_cols = OUTCOMES, weight_col = w,
                                     n_boot = as.integer(N_BOOT), seed = SEED)$tables$mw_var
    .summ <- function(k) {
      m <- mw[[paste0("mean_", k)]]
      w <- mw[[paste0("sumwgt_", k)]]
      ifelse(.binary[mw$outcome], sprintf("%.1f of %.1f (%.1f%%)", m * w, w, 100 * m),
             paste0(.fmt(m), " \u00b1 ", .fmt(mw[[paste0("sd_", k)]])))
    }
    data.frame(outcome = vapply(mw$outcome, .label, character(1)), g0 = .summ(0), g1 = .summ(1),
               estimate = paste0(.fmt(mw$estimate), " \u00b1 ", .fmt(mw$sd)),
               p2_5 = .fmt(mw$p2_5), p16 = .fmt(mw$p16), p50 = .fmt(mw$p50), p84 = .fmt(mw$p84),
               p97_5 = .fmt(mw$p97_5), z = .fmt(mw$z), p = .p(mw$p), row.names = NULL)
  }
  for (nm in names(comparisons)) {
    cmp <- comparisons[[nm]]
    outcome_tables[[nm]] <- if (is.null(cmp$weight)) .unweighted(cmp$data) else .weighted(cmp$data, cmp$weight)
  }
}
```

Code

``` r
# unnumbered: each child chunk below carries its own label and caption
if (!length(outcome_tables)) {
  cat("Not computed: `OUTCOMES` is empty. Name the outcome columns under Study choices to add them.\n")
} else {
  .fence <- strrep("`", 3)
  for (nm in names(outcome_tables)) {
    .ot <- outcome_tables[[nm]]
    .n <- group_counts[group_counts$comparison == nm, ]
    .head <- c("Outcome", paste0(group_names[["0"]], " (n = ", .n[[2L]], ")"),
               paste0(group_names[["1"]], " (n = ", .n[[3L]], ")"))
    .head <- if ("test" %in% names(.ot)) {
      c(.head, "Difference (1 - 0)", "p-value", "Test")
    } else {
      c(.head, "Estimate \u00b1 SD (1 - 0)", "2.5th", "16th", "50th", "84th", "97.5th", "z", "p-value")
    }
    cat(knitr::knit_child(text = c(
      paste0(.fence, "{r}"), paste0("#| label: tbl-outcomes-", tolower(nm)),
      paste0("#| tbl-cap: ", encodeString(paste0("Outcomes, ", tolower(nm), ": each group and the difference, group 1 ",
                                                 "minus group 0"), quote = "\"")),
      "knitr::kable(.ot, row.names = FALSE, col.names = .head)", .fence
    ), envir = environment(), quiet = TRUE), sep = "\n")
    cat("\n")
  }
}
```

Not computed: `OUTCOMES` is empty. Name the outcome columns under Study
choices to add them.

An event is shown as the patients who had it, of those with the outcome
recorded, and its difference is in proportions, so 0.05 is five
percentage points. A measurement is its mean and standard deviation. The
unadjusted and 1:1 matched tables test without the weights or the pairs,
as `%summarytable` did; a test that accounts for the pairs belongs in
the outcome model (`cm-cox` for time to an event). A test reading “none:
no variation” could not run, because the measurement takes one value
within each group; its summaries and difference stand, and it has no
p-value. A weighted table counts weighted patients, so its counts are
not whole numbers. Its estimate is the weighted difference with the
standard deviation of that difference over 1000 bootstrap resamples, its
percentiles are those of the resampled differences, and its p-value is
from z, the estimate over that SD. The resamples keep each patient’s
weight rather than refitting the propensity model, as `%mw_var` did, so
the SD leaves out the uncertainty in the weights and can be too small.

## About this run

| Group | Item | Value |
|:---|:---|:---|
| Run | Started | 2026-12-18 14:43:22 EST |
|  | Ended | 2026-12-18 14:43:24 EST |
|  | Duration | 2 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Job | File | dc.stddiff.approach.balance.qmd |
|  | Template | dc.stddiff |
|  | Subject | approach |
|  | Type | balance |
|  | hvtiRtemplates | 1.7.7 |
| Dataset `built` | Version file | built_20261218.parquet |
|  | Version date | 2026-12-18 |
|  | Source file | built.rds |
|  | Rows kept | 800 rows on 800 patients |
|  | WHERE | none |
|  | sha256 | d99147a5c095 |
|  | Manifest | current |
| Reproducibility | Seed | 20261006 |
|  | renv | not active |
|  | Packages | hvtiRutilities 1.5.33, hvtiRpropensity 1.0.0, hvtiPlotR 2.8.29, ggplot2 4.0.3 |
