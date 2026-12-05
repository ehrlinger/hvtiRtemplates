# VarPro: individual

# VarPro: individual

Published

2026-12-04 22:33

Describes the `vp-fit` screen in this set patient by patient: each
selected predictor’s local gradient.

Draws each patient’s VarPro gradient for each predictor the `vp-fit` job
in this set selected: how steeply the screen’s prediction changes with
that predictor near that patient (`varPro::ivarpro()`).

A `vp-individual` job never fits VarPro. It reads `vp.rds`, which the
fit job writes, so the gradients describe exactly the screen that report
judged. A predictor with no gradient for any patient, or one the fit cut
before any rule was built, is listed and not drawn. The gradients are
the expensive step and are cached.

This template is **in flight**, with `vp-fit`.

Code

``` r
SUBJECT <- "dead"
TYPE    <- "vp"
.in <- knitr::current_input(dir = TRUE)
suppressPackageStartupMessages({
  library(varPro)
  library(ggRandomForests)
  library(hvtiRutilities)
})
# One thread, so the gradients reproduce from machine to machine: each is
# computed from VarPro's forests. ivarpro() takes no cores argument; mc.cores
# reaches its workers.
options(rf.cores = 1L, mc.cores = 1L)
# The oldest versions this template works with.
if (utils::packageVersion("randomForestSRC") < "3.7.0") {
  stop("This job needs randomForestSRC >= 3.7.0; ", utils::packageVersion("randomForestSRC"),
       " is installed.\nUpdate it, then re-render.", call. = FALSE)
}
# 3.3.0 fixes ivarpro()'s scale = "global"/"none" and its multiclass targets,
# both study choices here, and records the encoded-column map (xvar.map) the
# coverage table reads.
if (utils::packageVersion("varPro") < "3.3.0") {
  stop("This job needs varPro >= 3.3.0; ", utils::packageVersion("varPro"),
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
# meaningless analysis. Here that is gradients for a placeholder set of
# variables, which look exactly like a result.
# To render a job you have not finished, leave a chunk out with the chunk
# option skip, giving the reason in quotes, or call hvtiRtemplates::stop_here()
# in a chunk to leave out everything below it. ?stop_here has more.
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

# `vp-individual` reads the screen `vp-fit` wrote in this same set, caches its
# own work beside it, and writes individual.rds.
# The draft banners, if any, and the box under the title, after all the code above.
.job$notice
```

**final** · data: see About this run · rendered by gallery on gallery ·
hvtiRtemplates 1.7.0

## Study choices

Edit these values for this study before rendering. The outcome and
candidates are not here: they come from the screen.

Code

``` r
# Demo: the screen's selection is used; set any of these only to confirm it.
# NULL takes the value the fit job used.
WHERE <- NULL
ID <- NULL
KEY <- NULL

# Demo: or name the variables yourself. NULL takes the screen's selected set.
# A variable with no gradient for any patient is listed below and not drawn.
SHOW <- NULL

# Demo: the gradient scale. "local" measures each slope over the spread of the
# patients near it; "global" over the predictor's spread in the whole cohort;
# "none" per unit of the predictor.
SCALE <- "local"

# Demo: when the fit explains several targets (a multiclass outcome), the one
# to draw, by name. Ignored when there is one.
TARGET <- NULL

# Demo: the seed. It is set before ivarpro() and is part of its cache key.
SEED <- 2026

# Set TRUE after changing a choice above. A cache whose inputs changed stops the
# render instead of returning the old result; TRUE recomputes only the caches
# that are out of date.
REFIT <- FALSE

# Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher);
# options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package.
# SAVE_FIGURES <- FALSE saves none; FIGURES keeps only the figures whose names
# start with one of its entries, e.g. FIGURES <- c("vp-individual-beeswarm"). The names are the
# file names, listed for each template in the templates README.
SAVE_FIGURES <- TRUE
FIGURES <- NULL
```

## The screen

Code

``` r
.handoff <- set_path("estimates", "vp.rds")
if (!file.exists(.handoff)) {
  stop("No screen at ", .handoff, ". Render the vp-fit job in this set first; ",
       "this job explains that screen and never fits its own.", call. = FALSE)
}
.cfg <- study_config(start = .root)
.vp_read <- hvtiRtemplates:::.read_handoff(.handoff, "screen", .cfg, "the vp-fit job")
fit <- .vp_read$value$fit
cov <- .vp_read$value$coverage
selected <- .vp_read$value$selected
.provenance_data <- .vp_read$lineage$data
.provenance_artifacts <- c(.vp_read$lineage$artifacts, list(.vp_read$record))
CACHE_DIR <- dirname(.handoff)
.vp_cohort <- .vp_read$lineage$cohort
# A screen saved before NA_ACTION existed records only n.
if (!is.null(.vp_cohort$na_action)) {
  cat("The screen used ", .vp_cohort$n, " of ", .vp_cohort$n_supplied, " patients supplied (NA_ACTION = \"",
      .vp_cohort$na_action, "\"; ", sum(.vp_cohort$n_imputed), " value(s) imputed, ", .vp_cohort$n_outcome_missing,
      " missing the outcome dropped, ", .vp_cohort$n_dropped, " dropped for a missing predictor).\n", sep = "")
}
```

    The screen used 800 of 800 patients supplied (NA_ACTION = "na.impute"; 75 value(s) imputed, 0 missing the outcome dropped, 0 dropped for a missing predictor).

Code

``` r
# This job reads no data: the screen carries its rows. The fit job recorded how
# it chose them, and a setting above that differs from the fit's stops here.
.sel <- hvtiRtemplates:::.read_upstream_job_data(
  .cfg, .vp_read$lineage, list(where = WHERE, id = ID, key = KEY), read = FALSE, source = "vp.rds"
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

Code

``` r
# The encoded-column map, read from the fit as vp-dependence reads it.
vpi_parent <- function(fit) {
  map <- attr(fit$x, "xvar.map")
  if (is.null(map)) {
    stop("This varPro fit records no xvar.map. Update varPro to 3.3.0 or later and re-render the vp-fit job.", call. = FALSE)
  }
  map
}
# One row per processed predictor the screen was given, taken from the map and
# not from the gradient table: ivarpro() returns columns only for the
# predictors the fit kept, so one cut by split weights or NVAR has no column at
# all, and would otherwise vanish from the table instead of being listed.
# `unexamined` names the variables the judge that made the selection did not examine: vp-fit's refits, when their
# vote made it. A variable the full fit tested but too few refits did is then not examined, not "not selected".
vpi_coverage <- function(grad, parent, screen, selected = screen$variable[screen$selected %in% TRUE],
                         unexamined = character()) {
  terms <- names(parent)
  have <- terms %in% names(grad)
  col_of <- function(t) if (t %in% names(grad)) grad[[t]] else NA_real_
  out <- data.frame(
    term = terms, variable = unname(parent),
    share_na = vapply(terms, function(t) mean(is.na(col_of(t))), numeric(1L)),
    median_abs = vapply(terms, function(t) {
      g <- col_of(t)
      if (all(is.na(g))) NA_real_ else stats::median(abs(g), na.rm = TRUE)
    }, numeric(1L)),
    row.names = NULL
  )
  out$gradients <- ifelse(!have, "removed before gradients", ifelse(out$share_na == 1, "none for any patient", "computed"))
  m <- match(out$variable, screen$variable)
  out$noise <- screen$noise[m] %in% TRUE
  out$tested <- screen$tested[m] %in% TRUE
  # The handoff's selection, which can be vp-fit's refit vote, not the full fit's own judgment.
  out$selected <- out$variable %in% selected
  out$state <- ifelse(out$selected, "selected",
                      ifelse(out$tested & !(out$variable %in% unexamined), "examined, not selected", "not examined"))
  out$drawn <- out$share_na < 1
  out
}
# The noise reference: the 95th percentile of the noise columns' absolute
# gradients, when the rules released any noise column. With guided split
# weights they usually did not, and the report says so rather than invent one.
vpi_noise_ref <- function(cov, grad = NULL) {
  nz <- cov$term[cov$noise & cov$drawn]
  if (!length(nz) || is.null(grad)) {
    return(list(value = NA_real_, text = "no noise reference: the screen's rules never released a noise column"))
  }
  v <- stats::quantile(abs(unlist(grad[nz])), 0.95, na.rm = TRUE, names = FALSE)
  list(value = v, text = sprintf("noise reference (95th percentile of |gradient| over %d noise columns): %.3g", length(nz), v))
}
```

## Gradients

Code

``` r
# save.model = FALSE: the fit is in vp.rds already. path.store.membership =
# FALSE: no figure here reads the rule memberships, the large part of the object.
set.seed(abs(SEED))
ivp_all <- cache_fit("vp-individual", ivarpro(fit, scale = SCALE, save.model = FALSE, path.store.membership = FALSE),
                     seed = SEED, dir = CACHE_DIR, refit = REFIT)
# ivarpro() attaches the predictors and targets it explained to the result as
# a whole. For a multiclass fit that is a list of one table per class, and the
# tables carry no data of their own, so the data is taken before a class is.
.idata <- attr(ivp_all, "data")
.targets <- attr(.idata, "response.names")
if (is.data.frame(ivp_all)) {
  ivp <- ivp_all
  .target_col <- unname(.targets[[1L]])
} else {
  if (is.null(TARGET) || !TARGET %in% names(ivp_all)) {
    stop("This fit explains several targets: ", paste(names(ivp_all), collapse = ", "), ". Name one in TARGET.", call. = FALSE)
  }
  ivp <- ivp_all[[TARGET]]
  .target_col <- unname(.targets[[TARGET]])
}
grad <- as.data.frame(ivp)
.parent <- vpi_parent(fit)
# What each gradient is the slope of, named in the report and on the axes. A
# two-class fit is explained through its FIRST class, which for a 0/1 outcome
# is class 0, so a gradient's sign must be read against that class.
.target <- if (is.data.frame(ivp_all)) attr(ivp_all, "target")[[1L]] else TARGET
.target_label <- switch(fit$family,
  surv = "ensemble mortality",
  class = sprintf("P(class %s)", .target),
  sprintf("predicted %s", .target)
)
```

Every predictor the screen was given, and whether it has a gradient. A
predictor is **removed before gradients** when the fit cut it before
building any rule for it, by the split weights or `NVAR`; it has **none
for any patient** when no rule released it. Neither is evidence of no
effect. A predictor is removed before gradients chiefly under `vp-fit`’s
parsimonious screen (`SPLIT_WEIGHT <- TRUE`); rerun `vp-fit` with its
default exploration setting to give every candidate rules. The `state`
column says what the screen found for each predictor: “selected”,
“examined, not selected” or “not examined”, the last no verdict either
way. When `vp-fit`’s refits made the selection, a predictor too few of
them tested is not examined, even where the full fit tested it.

Code

``` r
# A screen saved before selected_by existed handed on the full fit's selection or did not record which.
.unexamined <- if (identical(.vp_read$value$selected_by, "refits")) .vp_read$value$not_examined_refits else character()
icov <- vpi_coverage(grad, .parent, cov, selected, unexamined = .unexamined)
.ref <- vpi_noise_ref(icov, grad)
.slope_of <- switch(fit$family,
  surv = "varPro's ensemble mortality, in expected events, not a probability",
  class = sprintf("the predicted probability of class %s", .target),
  sprintf("the predicted %s, in its own units", .target)
)
.two_class <- identical(fit$family, "class") && is.data.frame(ivp_all)
cat("Each gradient is the local slope of ", .slope_of, ".",
    if (.two_class) " With two classes, the other class's gradient is this one with its sign reversed.", "\n\n", sep = "")
```

Code

``` r
cat(.ref$text, "\n\n", sep = "")
```

Code

``` r
if (is.null(SHOW)) {
  show <- icov$term[icov$variable %in% selected]
} else {
  # A misspelt name would otherwise draw nothing and say nothing.
  .unknown <- setdiff(SHOW, cov$variable[!cov$noise])
  if (length(.unknown)) {
    stop("SHOW names variable(s) the screen was not given: ", paste(.unknown, collapse = ", "), call. = FALSE)
  }
  show <- icov$term[icov$variable %in% SHOW]
}
.not_drawn <- icov[icov$term %in% show & !icov$drawn, ]
if (nrow(.not_drawn)) {
  cat("Not drawn: ", paste0(.not_drawn$term, " (", .not_drawn$gradients, ")", collapse = ", "), ".\n\n", sep = "")
}
show <- intersect(show, icov$term[icov$drawn])
if (!length(show)) {
  stop("No predictor in SHOW (or the screen's selected set, when SHOW is NULL) has a gradient for any patient. ",
       "Name predictors the table lists as computed in SHOW.", call. = FALSE)
}
# The beeswarm's rows, and its height: a row per predictor, up to the 9 in page.
.rows <- c(show, setdiff(icov$term[icov$noise & icov$drawn], show))
bee_height <- min(9, 1 + 0.4 * length(.rows))
# The saved table keeps tested and selected; the report shows the one state they give together.
knitr::kable(icov[setdiff(names(icov), c("tested", "selected"))], digits = 3, row.names = FALSE)
```

Each gradient is the local slope of varPro’s ensemble mortality, in
expected events, not a probability.

noise reference (95th percentile of \|gradient\| over 17 noise columns):
10.2

| term | variable | share_na | median_abs | gradients | noise | state | drawn |
|:---|:---|---:|---:|:---|:---|:---|:---|
| age | age | 0.562 | 4.729 | computed | FALSE | selected | TRUE |
| female | female | 0.571 | 3.508 | computed | FALSE | examined, not selected | TRUE |
| bmi | bmi | 1.000 | NA | none for any patient | FALSE | examined, not selected | FALSE |
| hx_chf | hx_chf | 0.021 | 22.713 | computed | FALSE | selected | TRUE |
| hx_dm | hx_dm | 0.248 | 4.293 | computed | FALSE | selected | TRUE |
| nyha_pr | nyha_pr | 1.000 | NA | none for any patient | FALSE | examined, not selected | FALSE |
| lvef | lvef | 0.904 | 2.424 | computed | FALSE | selected | TRUE |
| plvmassi | plvmassi | 0.881 | 4.340 | computed | FALSE | examined, not selected | TRUE |
| creat_pr | creat_pr | 0.949 | 7.329 | computed | FALSE | examined, not selected | TRUE |
| noise1_female | noise1_female | 0.556 | 3.865 | computed | TRUE | examined, not selected | TRUE |
| noise2_female | noise2_female | 0.540 | 2.700 | computed | TRUE | examined, not selected | TRUE |
| noise3_female | noise3_female | 0.708 | 3.033 | computed | TRUE | examined, not selected | TRUE |
| noise4_hx_chf | noise4_hx_chf | 0.760 | 2.462 | computed | TRUE | examined, not selected | TRUE |
| noise5_female | noise5_female | 0.797 | 2.607 | computed | TRUE | examined, not selected | TRUE |
| noise6_hx_dm | noise6_hx_dm | 0.846 | 2.288 | computed | TRUE | examined, not selected | TRUE |
| noise7_hx_dm | noise7_hx_dm | 0.681 | 2.838 | computed | TRUE | examined, not selected | TRUE |
| noise8_nyha_pr | noise8_nyha_pr | 1.000 | NA | none for any patient | TRUE | examined, not selected | FALSE |
| noise9_nyha_pr | noise9_nyha_pr | 1.000 | NA | none for any patient | TRUE | examined, not selected | FALSE |
| noise10_nyha_pr | noise10_nyha_pr | 1.000 | NA | none for any patient | TRUE | examined, not selected | FALSE |
| noise11_creat_pr | noise11_creat_pr | 0.873 | 2.454 | computed | TRUE | examined, not selected | TRUE |
| noise12_plvmassi | noise12_plvmassi | 0.983 | 4.631 | computed | TRUE | examined, not selected | TRUE |
| noise13_bmi | noise13_bmi | 0.905 | 2.194 | computed | TRUE | examined, not selected | TRUE |
| noise14_bmi | noise14_bmi | 0.973 | 9.881 | computed | TRUE | examined, not selected | TRUE |
| noise15_lvef | noise15_lvef | 0.949 | 13.731 | computed | TRUE | examined, not selected | TRUE |
| noise16_creat_pr | noise16_creat_pr | 0.970 | 3.217 | computed | TRUE | examined, not selected | TRUE |
| noise17_age | noise17_age | 0.991 | 5.139 | computed | TRUE | examined, not selected | TRUE |
| noise18_plvmassi | noise18_plvmassi | 0.860 | 6.266 | computed | TRUE | examined, not selected | TRUE |
| noise19_bmi | noise19_bmi | 0.945 | 6.505 | computed | TRUE | examined, not selected | TRUE |
| noise20_bmi | noise20_bmi | 0.954 | 1.204 | computed | TRUE | examined, not selected | TRUE |

Table 2: Local gradients for each predictor: patients without one, their
typical size, and what the screen found

Code

``` r
# Flags what a reader could learn about one patient, by column and count. It changes no number.
# Each panel below draws a patient's own value of a predictor, for the patients with a gradient.
# Noise columns are permuted, so they describe no one. A predictor of few values draws a column of
# points per value, so its levels are its cells; any other shows its extremes at the axis's ends.
.shown_values <- as.data.frame(.idata)[show]
for (.t in show) .shown_values[[.t]][!is.finite(grad[[.t]])] <- NA
.few <- vapply(.shown_values, function(x) length(unique(x[!is.na(x)])) <= 10L, logical(1L))
cat(hvtiRtemplates:::.identifiability_notice(
  hvtiRtemplates:::.identifiability_check(.shown_values, show, cells = show[.few], extremes = show[!.few])
))
```

WarningBefore this goes in a manuscript

A number published from this report can point to one patient: a count of
3, an age of 94, the one longest follow-up. The checks below found such
numbers here. Nothing has been changed. For each, decide whether to
publish it as it is, round or group it, or leave it out.

- 1 patient in `age` is older than 89, and an age over 89 is an
  identifier under HIPAA. Wherever age is shown, report ages 90 and
  older as one group.

Code

``` r
# Noise rows are drawn beside the real ones as a visual reference, never judged.
.z <- function(x) {
  s <- stats::sd(x, na.rm = TRUE)
  if (is.finite(s) && s > 0) (x - mean(x, na.rm = TRUE)) / s else x * 0
}
.bee <- do.call(rbind, lapply(.rows, function(t) {
  data.frame(term = t, gradient = grad[[t]], value = .z(as.numeric(.idata[[t]])), noise = icov$noise[icov$term == t])
}))
# A patient with no local estimate has no point to draw.
.bee <- .bee[is.finite(.bee$gradient), ]
.lab <- stats::setNames(sprintf("%s (%.0f%%)", icov$term, 100 * (1 - icov$share_na)), icov$term)
.bee$label <- factor(.lab[.bee$term], levels = rev(.lab[.rows]))
.jitter <- ggplot2::position_jitter(width = 0, height = 0.3, seed = abs(SEED))
.fig <- ggplot2::ggplot(.bee, ggplot2::aes(gradient, label)) +
  ggplot2::geom_vline(xintercept = 0, linetype = "dashed") +
  ggplot2::geom_point(data = .bee[!.bee$noise, ], ggplot2::aes(color = value), position = .jitter, size = 0.8) +
  ggplot2::geom_point(data = .bee[.bee$noise, ], color = "gray60", position = .jitter, size = 0.8) +
  ggplot2::scale_color_gradient2(low = "steelblue4", mid = "gray85", high = "firebrick", name = "Value (z)") +
  ggplot2::labs(x = paste("Local gradient of", .target_label), y = NULL) +
  hvtiPlotR::theme_hv_manuscript(base_size = 12, legend.position = "right", legend.title = ggplot2::element_text())
save_figure(.fig, "vp-individual-beeswarm", width = 6.5, height = bee_height)
.fig
```

![](assets/94a7b4e538cf62c56225299b4457be91.png)

Figure 1: Each patient’s local gradient for each drawn predictor, one
row per predictor, colored by the patient’s standardized value of that
predictor; permuted noise columns, when the rules released any, are
gray. The dashed line is no change, and each label gives the share of
patients with a gradient. The axis names what the gradient is the slope
of.

## Gradient against value

Code

``` r
# unnumbered: each page below is a child chunk with its own label and caption
# Each figure is drawn a page at a time, panels in a grid no larger than the
# printed page (6.5 by 6 in here), and each page is a child chunk of its own so
# Quarto numbers it.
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
.cap <- paste("Each patient's local gradient against their value of the predictor, one panel per drawn predictor.",
              "Each point is a patient, and its height the local slope of the prediction against the predictor;",
              "the dashed line is no change.")
.pages <- hvtiRtemplates:::.figure_pages(length(show), panel_width = 3.25, panel_height = 3, page_height = 6)
for (.i in seq_along(.pages)) {
  .vars <- show[.pages[[.i]]$index]
  .long <- do.call(rbind, lapply(.vars, function(t) {
    data.frame(term = t, gradient = grad[[t]], value = as.numeric(.idata[[t]]))
  }))
  .long <- .long[is.finite(.long$gradient), ]
  .long$term <- factor(.long$term, levels = .vars)
  .fig <- ggplot2::ggplot(.long, ggplot2::aes(value, gradient)) +
    ggplot2::geom_point(alpha = 0.5) +
    ggplot2::geom_hline(yintercept = 0, linetype = "dashed") +
    ggplot2::facet_wrap(~ term, scales = "free") +
    ggplot2::labs(x = "Value", y = paste("Local gradient of", .target_label)) +
    hvtiPlotR::theme_hv_manuscript(base_size = 12)
  save_figure(.fig, sprintf("vp-individual-gradient-page-%02d", .i),
              width = .pages[[.i]]$width, height = .pages[[.i]]$height)
  .page_child("gradient", .i, .pages, show, .cap)
}
```

Code

``` r
.fig
```

![](assets/7ed1d2c3c039f779fc41facf3a3c70be.png)

Figure 2: Each patient’s local gradient against their value of the
predictor, one panel per drawn predictor. Each point is a patient, and
its height the local slope of the prediction against the predictor; the
dashed line is no change.

## Reading the result

**A gradient is the slope of the prediction, not of the outcome.** It
says how quickly the screen’s prediction changes with a predictor among
the patients like this one. For a survival screen the prediction is
varPro’s ensemble mortality, a relative risk score in units of expected
events, not a probability, so a gradient is in expected events per unit
of the predictor (or per spread of it, under `SCALE`).

**Its sign is a direction near that patient.** A positive gradient means
the prediction rises with the predictor there; a negative one, that it
falls. A predictor whose gradients change sign across patients does not
act the same way on all of them.

**No gradient is no estimate, not no effect.** A patient without a point
for a predictor had no rule that released it near them. A predictor
without gradients for anyone is listed in the table and not drawn.

**Spread is where an interaction would show, not proof of one.**
Gradients that fan out with another variable’s value suggest the
predictor’s effect depends on it. A model job is what tests that.

Code

``` r
# The product of this job: the gradients and the table that says which
# predictors have them, in one file so they cannot drift apart.
vpi_handoff <- hvtiRtemplates:::.attach_handoff_lineage(
  list(ivarpro = ivp_all, coverage = icov),
  data = .provenance_data, artifacts = .provenance_artifacts,
  analysis = .vp_read$lineage$analysis, cohort = .vp_read$lineage$cohort, selection = .vp_read$lineage$selection
)
saveRDS(vpi_handoff, set_path("estimates", "individual.rds"))
```

## About this run

| Group | Item | Value |
|:---|:---|:---|
| Run | Started | 2026-12-04 22:32:57 EST |
|  | Ended | 2026-12-04 22:33:02 EST |
|  | Duration | 5 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Identifiability | age: `age` | 1 |
| Job | File | vp.individual.dead.vp.qmd |
|  | Template | vp.individual |
|  | Subject | dead |
|  | Type | vp |
|  | hvtiRtemplates | 1.7.0 |
| Dataset `built` | Version file | built_20261204.parquet |
|  | Version date | 2026-12-04 |
|  | Source file | built.rds |
|  | sha256 | d99147a5c095 |
|  | Manifest | current |
| Upstream | Handoff | `dead-vp/vp.rds` (screen), rendered 2026-12-04 22:30:29 -0500, data built_20261204.parquet |
| Reproducibility | Seed | 2026 |
|  | renv | not active |
|  | Packages | varPro 3.3.0, ggRandomForests 4.0.1, hvtiRutilities 1.5.31, randomForestSRC 3.10.0 |
