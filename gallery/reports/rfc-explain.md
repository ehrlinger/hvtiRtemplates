# Random forest classification: explain

# Random forest classification: explain

Published

2026-12-18 15:00

Explains the forest the `rfc-fit` job in this set saved: which
predictors drive it, and how.

An `rfc-explain` job never grows a forest. It reads `rfc.rds`, which the
fit job writes. VIMP, minimal depth and the partial-dependence plots all
describe that saved forest and no other. Each expensive step is cached
on its own: changing how many variables get dependence plots recomputes
the partials and nothing else. For a variable screen and VarPro
partials, use the `vp-fit` and `vp-explain` jobs.

**More.** The package site’s article on random forests explains
importance with a worked example, which class the partial plots show,
and the order to read the fit and explain reports in:
<https://ehrlinger.github.io/hvtiRtemplates/articles/method-rf.html>

Code

``` r
SUBJECT <- "complication"
TYPE    <- "rf"
.in <- knitr::current_input(dir = TRUE)
suppressPackageStartupMessages({
  library(randomForestSRC)
  library(ggRandomForests)
  library(hvtiRutilities)
})
# One thread, so a forest reproduces from machine to machine. Left unset,
# randomForestSRC runs on every core its OpenMP build can see, and on a
# multi-core server a varPro cross-validated cutoff changed with the thread
# count with every seed held fixed. Raise it for speed on a large forest, at the
# cost of that guarantee: a cached fit records its seed, data and package
# versions, never the threads it ran on.
options(rf.cores = 1L)
# The oldest versions this template works with.
# Below them a call here can fail or change meaning, and the message would
# arrive mid-render rather than here.
if (utils::packageVersion("randomForestSRC") < "3.7.0") {
  stop("This job needs randomForestSRC >= 3.7.0; ", utils::packageVersion("randomForestSRC"),
       " is installed.\nUpdate it, then re-render.", call. = FALSE)
}
if (utils::packageVersion("ggRandomForests") < "4.0.1") {
  stop("This job needs ggRandomForests >= 4.0.1; ", utils::packageVersion("ggRandomForests"),
       " is installed.\nUpdate it, then re-render.", call. = FALSE)
}
# The study root is the nearest directory above this file holding _study.yml,
# so the job renders the same from the Render button, quarto render, or
# render_job(), at any depth, with no path in this document to edit.
# Without the guard in .job_setup(), an unedited job renders green over a
# meaningless analysis. Here that is dependence plots for a placeholder number
# of variables, which look exactly like a result.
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

# `rfc-explain` reads the forest `rfc-fit` wrote in this same set, and caches
# its own work beside it.
# The draft banners, if any, and the box under the title, after all the code above.
.job$notice
```

**final** · data: see About this run · rendered by gallery on gallery ·
hvtiRtemplates 1.7.7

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

# Demo: how many variables get dependence plots, ranked by VIMP. The partials
# are the expensive step, so keep this small.
# With BANDS_B above 0, a bigger TOP_K computes bands only for the new variables, but
# still regrows all BANDS_B subsample forests to do it.
TOP_K <- 4

# Demo: the variables to draw, named in place of the TOP_K ranking. NULL takes
# the top TOP_K by VIMP.
PARTIAL_VARS <- NULL

# Demo: seed for VIMP and the partials. It is part of every cache key.
# cache_fit() seeds R's generator with it before each call, and vimp() is also
# handed it as `seed =`, negated as randomForestSRC documents.
SEED <- 2026

# Demo: subsample forests for the confidence intervals on importance and the
# bands on the partial plots. 0 draws neither.
#   25-50 for a first look at a draft; the bands are rough but show their shape.
#   100 for a report. It is randomForestSRC's default, and enough because the
#   intervals are estimate +/- 1.96 SE: they need a stable SE, not stable tail
#   percentiles, which would take several hundred.
#   200 or more only for 99% intervals, or when a rerun with another SEED moves
#   the band edges by more than you would accept in a figure.
# Cost is about BANDS_B x SUBRATIO fits of the full forest. Submit the job to
# compute them; job_status() shows how many forests are grown and the time left.
BANDS_B <- 0

# Demo: fraction of patients in each subsample. NULL takes randomForestSRC's
# default, exp(-1) (0.37) up to 1000 patients and exp(-1) * sqrt(1000 / n) above,
# so a larger cohort gets a smaller fraction. Leave it NULL unless the check
# below warns.
#   Raise it when a subsample would hold too few of the smallest class: the job
#   warns below 100. Small subsamples grow shallow
#   forests whose curves are flatter than the full forest's.
#   Keep it at or below 0.5. Subsampling estimates the spread only while each
#   subsample is a small part of the cohort; near 1 every subsample forest is
#   nearly the full forest, and the bands shrink to the forest's own tree-to-tree
#   noise, far narrower than the real uncertainty.
SUBRATIO <- NULL

# Demo: how the partial plots draw their bands. "ribbon" shades a band around
# each continuous curve; "bars" draws an error bar at each grid point instead,
# which reads better in black and white. Categorical predictors always get error bars.
BAND_STYLE <- "ribbon"

# Demo: with BAND_STYLE <- "bars", where to draw the bars, as a named list of
# values per continuous predictor, e.g. list(age = c(50, 60, 70, 80), lvef = c(30, 50)).
# NULL, or a predictor left out, draws a bar at every grid point. The values
# must lie inside the range of the predictor's partial plot, which can be
# narrower than its observed range; the job stops before growing anything if one
# does not. Changing them only redraws: each subsample curve is read off at
# these values the way the plotted line is drawn, straight between grid points,
# so no forest is regrown.
BAND_AT <- NULL

# Set TRUE after changing a choice above. A cache whose inputs changed stops the
# render instead of returning the old result; TRUE recomputes only the caches
# that are out of date.
REFIT <- FALSE

# Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher);
# options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package.
# SAVE_FIGURES <- FALSE saves none; FIGURES keeps only the figures whose names
# start with one of its entries, e.g. FIGURES <- c("rfc-explain-importance"). The names are the
# file names, listed for each template in the templates README.
SAVE_FIGURES <- TRUE
FIGURES <- NULL
```

## The forest

Code

``` r
.handoff <- set_path("estimates", "rfc.rds")
if (!file.exists(.handoff)) {
  stop("No forest at ", .handoff, ". Render the rfc-fit job in this set first; ",
       "this job explains that forest and never grows its own.", call. = FALSE)
}
.cfg <- study_config(start = .root, require_data = FALSE)
.forest_read <- hvtiRtemplates:::.read_handoff(.handoff, "forest", .cfg, "the rfc-fit job")
forest <- .forest_read$value
.provenance_data <- .forest_read$lineage$data
.provenance_artifacts <- c(.forest_read$lineage$artifacts, list(.forest_read$record))
if (!identical(forest$family, "class")) {
  stop("rfc.rds holds a '", forest$family, "' forest, not a classification forest.", call. = FALSE)
}
CACHE_DIR <- dirname(.handoff)
```

Code

``` r
# This job reads no data: the forest carries its training rows. The fit job
# recorded how it chose them, and a setting above that differs from the fit's
# stops here rather than describe rows the forest was not grown on.
.sel <- hvtiRtemplates:::.read_upstream_job_data(
  .cfg, .forest_read$lineage, list(where = WHERE, id = ID, key = KEY), read = FALSE, source = "rfc.rds"
)$selection
knitr::kable(data.frame(step = c("ID", "KEY", "WHERE", "Rows"),
                        value = c(.sel$id, paste(.sel$key, collapse = ", "),
                                  if (length(.sel$where_shown)) paste(.sel$where_shown, collapse = "; ") else "none",
                                  .sel$rows)),
             col.names = c("Data", ""))
```

| Data  |            |
|:------|:-----------|
| ID    | patient_id |
| KEY   | patient_id |
| WHERE | none       |
| Rows  | 800        |

Table 1: The data the fit job read

## Importance

Code

``` r
vi <- cache_fit("rfc-vimp", vimp(forest, seed = -abs(SEED)), seed = SEED, dir = CACHE_DIR, refit = REFIT)
# Free size: one row per predictor, and one panel per class, at the 6.5 in page width
# drawn half as large again in the report.
# The manuscript theme hides the legend and its title, and the caption reads the colors from the legend.
.fig <- plot(gg_vimp(vi)) +
  hvtiPlotR::theme_hv_manuscript(base_size = 12, legend.position = "top", legend.title = ggplot2::element_text())
save_figure(.fig, "rfc-explain-importance", width = 6.5, height = 7)
.fig
```

![](assets/b49247d95a432e690d71f99d06ceee4f.png)

Figure 1: VIMP (anti-split importance) of each predictor, overall and
for each class. Horizontal bars give the importance of each predictor,
one panel for the overall forest and one for each class, in one color
where the importance is positive and another where it is not, as in the
legend.

Code

``` r
# A classification forest reports importance per class as well as overall;
# the ranking uses the overall column, so no variable is counted twice.
#
# Minimal depth ranks by how near the root a variable first splits, a second
# opinion that needs no VIMP calculation. Cheap, so not cached.
imp <- vi$importance[, "all"]
ranked <- names(sort(imp, decreasing = TRUE))
depth <- max.subtree(forest)$order[, 1]
data.frame(variable = ranked,
           vimp = round(imp[ranked], 4),
           min_depth = round(depth[ranked], 2),
           row.names = NULL)
```

      variable    vimp min_depth
    1 creat_pr  0.1240      1.66
    2   hx_chf  0.0923      1.40
    3      age  0.0617      1.50
    4     lvef  0.0578      1.50
    5 plvmassi  0.0189      2.16
    6    hx_dm  0.0164      3.75
    7  nyha_pr  0.0079      3.20
    8   female  0.0021      3.61
    9      bmi -0.0022      2.66

Table 2: VIMP (anti-split importance) and minimal depth of each
predictor, in order of importance

Code

``` r
if (is.null(PARTIAL_VARS)) {
  sel <- head(ranked, TOP_K)
} else {
  # A misspelt name would otherwise fail deep inside the partial call, or be
  # dropped from a plot without a word.
  .unknown <- setdiff(PARTIAL_VARS, forest$xvar.names)
  if (length(.unknown)) {
    stop("PARTIAL_VARS names variable(s) the forest was not grown on: ",
         paste(.unknown, collapse = ", "), call. = FALSE)
  }
  sel <- PARTIAL_VARS
}
# Each dependence figure is drawn a page at a time, panels in a grid no larger
# than the printed page (6.5 by 9 in), and each page is a child chunk of its
# own so Quarto numbers it, as dc-eda's pages are. A study's TOP_K or
# PARTIAL_VARS sets how many pages there are; nothing here refuses a count.
.fence <- strrep("`", 3)
.page_child <- function(kind, i, pages, vars, caption) {
  page <- pages[[i]]
  if (length(pages) > 1L) {
    caption <- paste0(caption, " Page ", i, " of ", length(pages), ": ",
                      paste(vars[page$index], collapse = ", "), ".")
  }
  code <- c(paste0(.fence, "{r}"), paste0("#| label: fig-", kind, "-", i),
            paste0("#| fig-cap: ", encodeString(caption, quote = "\"")),
            sprintf("#| fig-width: %g", hvtiRtemplates:::.report_size(page$width)),
            sprintf("#| fig-height: %g", hvtiRtemplates:::.report_size(page$height)), ".fig", .fence)
  cat(knitr::knit_child(text = code, envir = parent.frame(), quiet = TRUE), sep = "\n")
  cat("\n")
}
```

## Dependence

Code

``` r
# unnumbered: each page below is a child chunk with its own label and caption
# Marginal: predicted class probability against each variable, as observed.
.gv <- gg_variable(forest)
# plot() reads a factor outcome whose levels are "0" and "1" as TRUE and FALSE
# with as.logical(), which turns the labels into missing values, and ggplot2
# then removes every point. Naming the levels after the outcome avoids that.
.gv$yvar <- factor(.gv$yvar, levels = levels(.gv$yvar), labels = paste0(forest$yvar.names, " = ", levels(.gv$yvar)))
# A loess smooth needs more than a handful of distinct values, so a predictor
# with fewer than six, such as a stage or a grade, is drawn as points alone.
.panels <- lapply(sel, function(v) {
  plot(.gv, xvar = v, smooth = length(unique(stats::na.omit(.gv[[v]]))) > 5) +
    hvtiPlotR::theme_hv_manuscript(base_size = 12, legend.position = "top", legend.title = ggplot2::element_text())
})
# The manuscript theme hides the legend and its title, and the caption reads the points from the legend.
# One legend for the stack: every panel shares the same outcome levels.
.cap <- paste("Predicted class probability against each selected predictor, as observed, one panel per",
              "predictor. With two outcome levels it is the second level's probability, class 1 for a 0/1",
              "outcome, the opposite class to the partial plots below. Points are individual patients, one",
              "color and shape per observed outcome level as",
              "in the legend; the blue line is a loess smooth with its gray band, drawn for predictors with",
              "more than five distinct values, and for a categorical predictor the points are jittered over",
              "a gray box plot.")
# Free size, paged: one panel per predictor.
.pages <- hvtiRtemplates:::.figure_pages(length(sel), panel_width = 3.25, panel_height = 2.5)
for (.i in seq_along(.pages)) {
  .fig <- patchwork::wrap_plots(.panels[.pages[[.i]]$index], ncol = .pages[[.i]]$ncol) +
    patchwork::plot_layout(guides = "collect") &
    ggplot2::theme(legend.position = "top")
  save_figure(.fig, sprintf("rfc-explain-dependence-marginal-page-%02d", .i),
              width = .pages[[.i]]$width, height = .pages[[.i]]$height)
  .page_child("dependence-marginal", .i, .pages, sel, .cap)
}
```

    `geom_smooth()` using method = 'loess' and formula = 'y ~ x'

    Warning: Removed 75 rows containing non-finite outside the scale range
    (`stat_smooth()`).

    Warning: Removed 75 rows containing missing values or values outside the scale range
    (`geom_point()`).

    `geom_smooth()` using method = 'loess' and formula = 'y ~ x'
    `geom_smooth()` using method = 'loess' and formula = 'y ~ x'
    `geom_smooth()` using method = 'loess' and formula = 'y ~ x'

    Warning: Removed 75 rows containing non-finite outside the scale range
    (`stat_smooth()`).
    Removed 75 rows containing missing values or values outside the scale range
    (`geom_point()`).

    `geom_smooth()` using method = 'loess' and formula = 'y ~ x'
    `geom_smooth()` using method = 'loess' and formula = 'y ~ x'

Code

``` r
.fig
```

    `geom_smooth()` using method = 'loess' and formula = 'y ~ x'

    Warning: Removed 75 rows containing non-finite outside the scale range
    (`stat_smooth()`).

    Warning: Removed 75 rows containing missing values or values outside the scale range
    (`geom_point()`).

    `geom_smooth()` using method = 'loess' and formula = 'y ~ x'
    `geom_smooth()` using method = 'loess' and formula = 'y ~ x'

![](assets/5367c47f60feef29da2a91198ba2fc0f.png)

Figure 2: Predicted class probability against each selected predictor,
as observed, one panel per predictor. With two outcome levels it is the
second level’s probability, class 1 for a 0/1 outcome, the opposite
class to the partial plots below. Points are individual patients, one
color and shape per observed outcome level as in the legend; the blue
line is a loess smooth with its gray band, drawn for predictors with
more than five distinct values, and for a categorical predictor the
points are jittered over a gray box plot.

Code

``` r
# unnumbered: each page below is a child chunk with its own label and caption
# Partial: the forest's prediction with every other variable held at its
# observed values.
pd <- cache_fit("rfc-partial", gg_partial_rfsrc(forest, xvar.names = sel),
                seed = SEED, dir = CACHE_DIR, refit = REFIT,
                packages = "randomForestSRC")
.cap <- paste("Partial dependence of the forest's prediction on each selected predictor, one panel per",
              "predictor. Lines trace the predicted probability of the first outcome level, class 0 for a",
              "0/1 outcome, across a continuous predictor, and box plots give it at each level of a",
              "categorical one.")
# Free size, paged: one facet per predictor, two by two.
.pages <- hvtiRtemplates:::.figure_pages(length(sel), panel_width = 3.25, panel_height = 3, page_height = 6)
for (.i in seq_along(.pages)) {
  .vars <- sel[.pages[[.i]]$index]
  .fig <- plot(hvtiRtemplates:::.partial_subset(pd, .vars)) &
    hvtiPlotR::theme_hv_manuscript(base_size = 12)
  save_figure(.fig, sprintf("rfc-explain-dependence-partial-page-%02d", .i),
              width = .pages[[.i]]$width, height = .pages[[.i]]$height)
  .page_child("dependence-partial", .i, .pages, sel, .cap)
}
```

Code

``` r
.fig
```

![](assets/9f6348ef0982554ac8956a623171cf0a.png)

Figure 3: Partial dependence of the forest’s prediction on each selected
predictor, one panel per predictor. Lines trace the predicted
probability of the first outcome level, class 0 for a 0/1 outcome,
across a continuous predictor, and box plots give it at each level of a
categorical one.

## About this run

| Group | Item | Value |
|:---|:---|:---|
| Run | Started | 2026-12-18 14:59:57 EST |
|  | Ended | 2026-12-18 15:00:03 EST |
|  | Duration | 6 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Job | File | rfc.explain.complication.rf.qmd |
|  | Template | rfc.explain |
|  | Subject | complication |
|  | Type | rf |
|  | hvtiRtemplates | 1.7.7 |
| Dataset `built` | Version file | built_20261218.parquet |
|  | Version date | 2026-12-18 |
|  | Source file | built.rds |
|  | sha256 | d99147a5c095 |
|  | Manifest | current |
| Upstream | Handoff | `complication-rf/rfc.rds` (forest), rendered 2026-12-18 14:59:41 -0500, data built_20261218.parquet |
| Reproducibility | Seed | 2026 |
|  | renv | not active |
|  | Packages | randomForestSRC 3.10.0, ggRandomForests 4.1.0, hvtiRutilities 1.5.33 |
