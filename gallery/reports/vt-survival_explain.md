# Virtual twins: explain

# Virtual twins: explain

Published

2026-12-19 11:25

Explains the `vt-survival_fit` job in this set: which patients the twins
say repair suits, stratified by the echo-phenotype clusters.

A `vt-survival_explain` job reads the virtual twins a `vt-survival_fit`
job in this set saved and shows what they say. Each patient has two
predicted survival curves, one per arm, and the difference in restricted
mean survival time (RMST) between them at `HORIZON` is the patient’s
estimated effect of the treatment. This job shows that difference by
arm, ranks the patients by it, and counts how many patients each
eligibility rule keeps.

A `vt-survival_explain` job never grows a forest. It reads `vt.rds`, so
every figure describes exactly the forests the fit job judged. The
difference is a model estimate for each patient, not an observed
outcome.

**More.** The package site’s article on virtual twins steps through
twins, the RMST difference and eligibility on a worked example, and says
what each section of this report shows, including how to read the betas
and the strata:
<https://ehrlinger.github.io/hvtiRtemplates/articles/method-vt.html>

This template is **in flight**, with `vt-survival_fit`.

Code

``` r
SUBJECT <- "reint"
TYPE    <- "vt"
.in <- knitr::current_input(dir = TRUE)
suppressPackageStartupMessages({
  library(hvtiPlotR)
  library(hvtiRpropensity)
  library(hvtiRutilities)
  library(ggplot2)
})
# One thread, so a bootstrap reproduces from machine to machine.
options(rf.cores = 1L, mc.cores = 1L)
# The floors hvtiRtemplates declares for these packages. Below them a
# call here can fail or change meaning, and the message would arrive mid-render
# rather than here.
for (.floor in list(c("hvtiRpropensity", "0.2.8"), c("hvtiPlotR", "2.8.29"))) {
  if (utils::packageVersion(.floor[1]) < .floor[2]) {
    stop("This job needs ", .floor[1], " >= ", .floor[2], "; ", utils::packageVersion(.floor[1]),
         " is installed.\nUpdate it, then re-render.", call. = FALSE)
  }
}
# The study root is the nearest directory above this file holding _study.yml,
# so the job renders the same from the Render button, quarto render, or
# render_job(), at any depth, with no path in this document to edit.
# Without the guard in .job_setup(), an unedited job renders green over a
# meaningless analysis.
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

# `vt-survival_explain` reads the fit `vt-survival_fit` wrote in this same set.
# The draft banners, if any, and the box under the title, after all the code above.
.job$notice
```

**final** · data: see About this run · rendered by gallery on gallery ·
hvtiRtemplates 1.7.8

## Study choices

Edit these values for this study before rendering. The arms, outcome and
horizon are not here: they come from the fit.

Code

``` r
# Demo: NULL, a column of the data, or list(set = "<subject>-<type>") naming a
# sid-clusters set whose clusters stratify the result (add column = "group" for
# its collapsed groups). Strata are never a model
# covariate: they are built from what the forests already use.
STRATIFY <- list(set = "echo-sid")
BOOT <- 200
GAIN_MIN <- 0                               # Demo: a twin must favor the other arm by more than this, in TIME's units.

# Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher);
# options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package.
# SAVE_FIGURES <- FALSE saves none; FIGURES keeps only the figures whose names
# start with one of its entries, e.g. FIGURES <- c("vt-explain-contrast"). The names are the
# file names, listed for each template in the templates README.
SAVE_FIGURES <- TRUE
FIGURES <- NULL
```

## The fit

Code

``` r
.handoff <- set_path("estimates", "vt.rds")
if (!file.exists(.handoff)) {
  stop("No fit at ", .handoff, ". Render the vt-survival_fit job in this set first; this job explains that fit and ",
       "never grows its own.", call. = FALSE)
}
.cfg <- study_config(start = .root, require_data = FALSE)
.vt_read <- hvtiRtemplates:::.read_handoff(.handoff, "twins", .cfg, "the vt-survival_fit job")
.vt <- .vt_read$value
if (isTRUE(.vt$settings$eligibility_only)) {
  stop("The fit at ", .handoff, " is eligibility only (TIME <- NULL in vt-survival_fit): it has no forests or twin curves ",
       "to explain. Name the outcome in vt-survival_fit and render it again.", call. = FALSE)
}
.provenance_data <- .vt_read$lineage$data
.provenance_artifacts <- c(.vt_read$lineage$artifacts, list(.vt_read$record))
ARMS <- .vt$settings$arms
HORIZON <- .vt$settings$horizon
# The sign of a beta: log_rr is the log of the risk under the first arm over the risk under the second.
.beta_sign <- paste0("A positive beta: the characteristic goes with a higher relative risk of the event by ", HORIZON,
                     " under ", ARMS[1], " than under ", ARMS[2], ".")
.beta_cap_tbl <- paste("Standardized beta for each characteristic.", .beta_sign,
                       "unestimable: bootstrap resamples in which the characteristic did not vary.")
.beta_cap_fig <- paste("Standardized association of each characteristic with the estimated effect, by overlap-weighted",
                       "regression.", .beta_sign, "Bars, where drawn, are the 2.5th to 97.5th percentile over bootstrap",
                       "resamples of patients.")
r <- .vt$rmst
# A patient who received neither arm has no_arm TRUE and arm NA. `received` is the label figures
# and tables group by, so an arm that is really named "none" stays apart from them.
r$received <- ifelse(r$no_arm, "No arm", r$arm)
.no_elig_note <- "No patient is in distribution under the combined rule; see the eligibility tables."
# Named `.eligible`, never `.in`: `.in` is setup's source path, which the provenance chunk needs.
.eligible <- r$elig
```

Code

``` r
# The one read of patient data in this job. It repeats the fit's own
# read_job_data() call from the settings vt-survival_fit saved, so a named dataset,
# analysis set, filter, join or stacked imputation gives the same patients and
# values the forests saw.
.s <- .vt$settings
# The study key is checked first, so a mismatch stops this job before any read.
.id_key <- hvtiRtemplates:::.study_id_key(.root, create = FALSE)
if (!identical(.s$id_key, hvtiRtemplates:::.id_key_fingerprint(.id_key))) {
  stop("vt.rds was digested under a different study key. Re-render vt-survival_fit.", call. = FALSE)
}
# The checksum of every dataset in manifest.yaml is checked before anything is read.
hvtiRutilities::verify_manifest(file.path(.root, "manifest.yaml"))
.jd <- hvtiRtemplates::read_job_data(.cfg, dataset = .s$read$dataset, analysis_set = .s$read$analysis_set,
                                     where = .s$read$where, id_col = .s$id, key_cols = .s$read$key, join = .s$read$join,
                                     join_cols = .s$read$join_vars, reduce = .s$read$reduce,
                                     join_key_cols = .s$read$join_key, one_row_per_patient = TRUE,
                                     imputation_col = .s$imputation)
.d_all <- .jd$data
if (!is.null(.s$imputation)) .d_all <- .d_all[.d_all[[.s$imputation]] == .s$imputation_use, , drop = FALSE]
.provenance_data <- c(.provenance_data, list(.jd$provenance), if (!is.null(.jd$provenance_join)) list(.jd$provenance_join))
# The datasets read now must be the ones vt-survival_fit recorded: their checksums are in its lineage.
.sha_now <- c(.jd$provenance$sha256, .jd$provenance_join$sha256)
.sha_fit <- unlist(lapply(.vt_read$lineage$data, function(x) x$sha256))
if (length(setdiff(.sha_now, .sha_fit))) {
  stop("The dataset changed since vt-survival_fit ran. Re-render vt-survival_fit.", call. = FALSE)
}
# vt.rds holds ID digests, so the data are digested with the same study key.
.d_all[[.s$id]] <- hvtiRtemplates:::.id_digest(.d_all[[.s$id]], .id_key)
.d_all <- .d_all[.d_all[[.s$id]] %in% r$ID, , drop = FALSE]
# vt-survival_fit capped an age column when AGE_CAP was set; the forests saw the capped
# values, so the betas and strata here must too.
.age_cap <- .vt$eligibility$age_cap
if (!is.null(.age_cap)) .d_all[[names(.age_cap)]] <- pmin(.d_all[[names(.age_cap)]], unname(.age_cap))
```

## The contrast

Patients in distribution, under the combined eligibility rule. A
positive difference favors the first arm.

Code

``` r
.pct <- function(x) {
  q <- stats::quantile(x, c(0.05, 0.15, 0.5, 0.85, 0.95), names = FALSE)
  data.frame(ymin = q[1], lower = q[2], middle = q[3], upper = q[4], ymax = q[5])
}
.e <- r[.eligible, ]
if (!nrow(.e)) {
  cat(.no_elig_note, "\n")
} else {
  .fig <- ggplot(.e, aes(x = received, y = diff)) +
    stat_summary(fun.data = .pct, geom = "boxplot", width = 0.5) +
    geom_hline(yintercept = 0, linetype = "dashed") +
    labs(x = "Arm received", y = paste0("RMST difference (", ARMS[1], " minus ", ARMS[2], ")"))
  save_figure(.fig, "vt-explain-contrast")
  .fig
}
```

![](assets/700b26673a12ced49544187d888c6e34.png)

Figure 1: The estimated RMST difference by the arm patients received.
Box: 15th to 85th percentile; whiskers: 5th to 95th; line: median. A
positive difference favors the first arm.

Code

``` r
if (!nrow(.e)) {
  cat(.no_elig_note, "\n")
} else {
  .rk <- .e[order(.e$diff), ]
  .rk$rank <- seq_len(nrow(.rk))
  .fig <- ggplot(.rk, aes(x = rank, y = diff, color = received)) +
    geom_point(size = 1) +
    geom_hline(yintercept = 0, linetype = "dashed") +
    labs(x = "Patients, ranked by difference", y = paste0("RMST difference (", ARMS[1], " minus ", ARMS[2], ")"),
         color = "Arm received")
  save_figure(.fig, "vt-explain-ranking")
  .fig
}
```

![](assets/67155d222bc7c4e1a7af23e15cad358f.png)

Figure 2: Every patient in distribution, ranked by the estimated RMST
difference and colored by the arm received.

Code

``` r
.mc <- .vt$curves[.vt$curves$ID %in% r$ID[.eligible], ]
if (!nrow(.mc)) {
  cat(.no_elig_note, "\n")
} else {
  .mc$received <- r$received[match(.mc$ID, r$ID)]
  .mc <- stats::aggregate(surv ~ received + arm_of_curve + time, data = .mc, FUN = mean)
  # hv_rmst_curves() wants right-continuous steps that start at time 0 with surv 1.
  .mc <- do.call(base::rbind, lapply(split(.mc, list(.mc$received, .mc$arm_of_curve), drop = TRUE), function(x) {
    base::rbind(data.frame(received = x$received[1L], arm_of_curve = x$arm_of_curve[1L], time = 0, surv = 1), x[order(x$time), ])
  }))
  .mc$facet <- paste("Received", .mc$received)
  .mc$arm <- .mc$arm_of_curve
  .fig <- plot(hvtiPlotR::hv_rmst_curves(.mc, tau = HORIZON, facet_col = "facet", arm_col = "arm")) +
    labs(x = "Time", y = "Mean predicted survival", color = "Curve under", fill = "Curve under")
  save_figure(.fig, "vt-explain-twin-curves")
  .fig
}
```

![](assets/eea848a91911f7464a734e24a803130d.png)

Figure 3: Mean predicted survival under each arm’s forest, for patients
in distribution, by the arm they received. The shaded area to the
horizon is the restricted mean survival time.

Code

``` r
.rb <- r[.eligible & !r$no_arm, ]
.own <- ifelse(.rb$arm == ARMS[1], .rb[[paste0("rmst_", ARMS[1])]], .rb[[paste0("rmst_", ARMS[2])]])
.alt <- ifelse(.rb$arm == ARMS[1], .rb[[paste0("rmst_", ARMS[2])]], .rb[[paste0("rmst_", ARMS[1])]])
.rb$best <- ifelse(.own >= .alt, "Received best", "Alternative best")
# An arm whose forest does not discriminate (C-index interval including 0.5)
# makes its half of every contrast exploratory; say so on the figure.
# The out-of-bag C-index vt-survival_fit computed and saved, not recomputed here.
.weak <- .vt$settings$performance
.weak <- .weak[which(.weak$lower <= 0.5), ]
.note <- if (nrow(.weak)) {
  paste0("The C-index interval includes 0.5 for ", paste0(.weak$arm, " (", .weak$events, " events)", collapse = ", "),
         ": that arm's half of the contrast is exploratory.")
}
if (!nrow(.rb)) {
  cat(.no_elig_note, "\n")
} else {
  .fig <- ggplot(.rb, aes(x = arm, fill = best)) +
    geom_bar(position = "fill") +
    scale_y_continuous(labels = scales::percent) +
    labs(x = "Arm received", y = "Share of patients", fill = NULL, caption = .note)
  save_figure(.fig, "vt-explain-received-best")
  .fig
}
```

![](assets/e39440d738eb10ff9381e993d3e0f37e.png)

Figure 4: In each arm, the share of patients in distribution whose own
arm’s predicted RMST is the larger.

The difference is two predictions, and either can carry it. Set side by
side, they show which: a cloud spread along one axis and flat along the
other means one forest gives almost everyone the same prediction, so the
difference follows the other forest alone.

Code

``` r
.cp <- r[.eligible & !r$no_arm, ]
if (!nrow(.cp)) {
  cat(.no_elig_note, "\n")
} else {
  .first <- .cp$arm == ARMS[1]
  .cp$own <- ifelse(.first, .cp[[paste0("rmst_", ARMS[1])]], .cp[[paste0("rmst_", ARMS[2])]])
  .cp$twin <- ifelse(.first, .cp[[paste0("rmst_", ARMS[2])]], .cp[[paste0("rmst_", ARMS[1])]])
  .cp$panel <- paste("Received", .cp$arm)
  .fig <- ggplot(.cp, aes(x = own, y = twin)) +
    geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "gray40") +
    geom_point(alpha = 0.6, size = 1.4) +
    facet_wrap(~ panel) +
    coord_equal() +
    labs(x = "Predicted RMST under the arm received", y = "Predicted RMST under the other arm")
  save_figure(.fig, "vt-explain-components")
  .fig
}
```

![](assets/62e939504eca64f1963b41a84129d901.png)

Figure 5: Each treated patient in distribution: predicted RMST under the
arm received (own) against under the other arm (twin). On the dashed
line the two are equal.

## Eligibility rules

How the contrast changes with the rule that decides which patients it
summarizes. The combined rule is the one used above.

Code

``` r
.rules <- c(sub("^elig_", "", grep("^elig_", names(r), value = TRUE)))
.sens <- do.call(base::rbind, lapply(c("combined", .rules), function(rule) {
  keep <- if (rule == "combined") r$elig else r[[paste0("elig_", rule)]]
  do.call(base::rbind, lapply(split(r[keep, ], r$received[keep]), function(x) {
    q <- stats::quantile(x$diff, c(0.15, 0.5, 0.85), names = FALSE)
    data.frame(rule = rule, arm = x$received[1L], kept = nrow(x), p15 = q[1], median = q[2], p85 = q[3],
               favor_first = mean(x$diff > 0))
  }))
}))
knitr::kable(.sens, digits = 2, row.names = FALSE)
```

| rule       | arm     | kept |   p15 | median |  p85 | favor_first |
|:-----------|:--------|-----:|------:|-------:|-----:|------------:|
| combined   | repair  |  412 | -1.18 |   0.00 | 0.30 |        0.50 |
| combined   | replace |  388 | -1.21 |  -0.15 | 0.23 |        0.39 |
| gower      | repair  |  412 | -1.18 |   0.00 | 0.30 |        0.50 |
| gower      | replace |  388 | -1.21 |  -0.15 | 0.23 |        0.39 |
| sid        | repair  |  412 | -1.18 |   0.00 | 0.30 |        0.50 |
| sid        | replace |  388 | -1.21 |  -0.15 | 0.23 |        0.39 |
| propensity | repair  |  411 | -1.18 |   0.00 | 0.30 |        0.50 |
| propensity | replace |  387 | -1.22 |  -0.14 | 0.23 |        0.40 |
| caliper    | repair  |  412 | -1.18 |   0.00 | 0.30 |        0.50 |
| caliper    | replace |  388 | -1.21 |  -0.15 | 0.23 |        0.39 |
| none       | repair  |  412 | -1.18 |   0.00 | 0.30 |        0.50 |
| none       | replace |  388 | -1.21 |  -0.15 | 0.23 |        0.39 |

Table 1: The RMST difference under each eligibility rule: patients kept,
median with 15th and 85th percentiles, and the share favoring the first
arm

### The difference against the distance to the other arm

Eligibility is a line; this shows what lies near it. Each treated
patient’s difference is set against their distance to the nearest
patient of the other arm, the arm whose forest gives their twin. A
difference that grows as patients approach the line is borrowing from
the edge of what the other arm covers. For the isolation forest the
distance is the patient’s score under the other arm’s forest, and the
line is that arm’s `ISOLATION_CUTOFF` quantile of its own scores.

Code

``` r
.dd <- merge(r[!r$no_arm, c("ID", "received", "diff")],
             .vt$eligibility$rows[, c("ID", "method", "arm", "distance", "reference", "ratio", "in_distribution")],
             by = "ID")
.dd_none <- sum(!is.finite(.dd$distance))
.dd <- .dd[is.finite(.dd$distance), , drop = FALSE]
if (.dd_none) cat(.dd_none, "patient-by-method distance(s) are unavailable (no predictor in common) and not drawn.\n\n")
if (!nrow(.dd)) {
  cat("No treated patient has a distance to draw.\n")
} else {
  # The median gap is not saved; ratio is distance over it, so any row with a positive ratio recovers it.
  .lines <- do.call(base::rbind, lapply(split(.dd, list(.dd$method, .dd$arm), drop = TRUE), function(x) {
    k <- which(is.finite(x$ratio) & x$ratio > 0)[1L]
    data.frame(method = x$method[1L], arm = x$arm[1L], reference = x$reference[1L],
               median = if (is.na(k)) NA_real_ else x$distance[k] / x$ratio[k])
  }))
  # Keys, not arm names: an arm may itself be called "neither". The scale below puts the names back.
  .dd$favors <- factor(ifelse(.dd$diff > 0, "first", ifelse(.dd$diff < 0, "second", "tie")),
                       levels = c("first", "second", "tie"))
  .dd$panel <- paste("Received", .dd$received)
  # A treated patient is judged against the other arm, so that arm's lines belong in the panel of the arm received.
  .lines$panel <- paste("Received", ifelse(.lines$arm == ARMS[1], ARMS[2], ARMS[1]))
  .fig <- ggplot(.dd, aes(x = distance, y = diff)) +
    geom_hline(yintercept = 0, color = "gray40") +
    geom_vline(data = .lines, aes(xintercept = reference), linetype = "dashed") +
    geom_vline(data = .lines[!is.na(.lines$median), , drop = FALSE], aes(xintercept = median), linetype = "dotted") +
    geom_point(aes(color = favors), alpha = 0.7, size = 1.4) +
    geom_point(data = .dd[!.dd$in_distribution, , drop = FALSE], shape = 1, size = 3.4, stroke = 0.9,
               color = "#B2182B") +
    facet_grid(method ~ panel, scales = "free_x") +
    labs(x = "Distance to the nearest patient of the other arm, or isolation score",
         y = paste0("RMST difference (", ARMS[1], " minus ", ARMS[2], ")"), color = "Favors") +
    scale_color_discrete(breaks = c("first", "second", "tie"), labels = c(ARMS, "neither")) +
    theme(legend.position = "bottom")
  save_figure(.fig, "vt-explain-distance")
  .fig
}
```

![](assets/2db3425f743e077a557f54f797afa54b.png)

Figure 6: Each treated patient’s RMST difference against their distance
to the nearest patient of the other arm (for the isolation forest, their
score). Dashed: that arm’s eligibility line, its largest own gap or the
isolation cutoff; dotted: its typical (median) gap or score. Ringed: out
of distribution.

Code

``` r
if (nrow(.dd)) {
  .dist_tab <- do.call(base::rbind, lapply(split(.dd, list(.dd$method, .dd$received), drop = TRUE), function(x) {
    data.frame(method = x$method[1L], received = x$received[1L], patients = nrow(x),
               out_of_distribution = sum(!x$in_distribution),
               # A column that does not vary has no rank correlation; NA, not a warning.
               spearman = if (nrow(x) > 2L && stats::sd(x$diff) > 0 && stats::sd(x$distance) > 0) {
                 stats::cor(x$diff, x$distance, method = "spearman")
               } else {
                 NA_real_
               })
  }))
  knitr::kable(.dist_tab, digits = 2, row.names = FALSE)
}
```

| method | received | patients | out_of_distribution | spearman |
|:-------|:---------|---------:|--------------------:|---------:|
| gower  | repair   |      412 |                   0 |     0.05 |
| sid    | repair   |      412 |                   0 |    -0.01 |
| gower  | replace  |      388 |                   0 |    -0.06 |
| sid    | replace  |      388 |                   0 |    -0.16 |

Table 2: Treated patients by arm received and method: how many, how many
are out of distribution, and the rank correlation of the RMST difference
with the distance to the other arm

## Strata

Whether the contrast differs between groups of patients the forests did
not see as groups. A stratifier is never a model covariate; it only
splits the result.

Code

``` r
.strata <- NULL
# The sid clusters are read through this function so a test can supply its own.
if (!exists(".vt_read_sid")) {
  .vt_read_sid <- function(p) hvtiRtemplates:::.read_handoff(p, "SID clusters", .cfg, "the sid job")
}
if (is.list(STRATIFY)) {
  .sid_path <- file.path(dirname(dirname(.handoff)), STRATIFY$set, "sid-clusters.rds")
  if (!file.exists(.sid_path)) stop("No sid clusters at ", .sid_path, ". Render sid-clusters first.", call. = FALSE)
  .sid_strata <- .vt_read_sid(.sid_path)
  if (!identical(.sid_strata$value$id_key, .vt$settings$id_key)) {
    stop("The sid clusters at ", .sid_path, " were digested under a different study key from vt.rds.", call. = FALSE)
  }
  .cl <- .sid_strata$value$clusters
  if (is.null(.cl)) stop("The sid set has no clusters yet: set K in sid-clusters and render it.", call. = FALSE)
  # "cluster" (the letter at the chosen K) unless STRATIFY names "group", the
  # collapsed groups sid-clusters writes when COLLAPSE is set.
  .col <- if (is.null(STRATIFY$column)) "cluster" else STRATIFY$column
  if (!.col %in% names(.cl)) {
    stop("The sid clusters have no column \"", .col, "\" (they have ", paste(names(.cl), collapse = ", "), ").", call. = FALSE)
  }
  .strata <- data.frame(ID = as.character(.cl$id), stratum = as.character(.cl[[.col]]))
  # The clustering defines the strata, so the report names it and its data.
  .provenance_data <- c(.provenance_data, .sid_strata$lineage$data)
  .provenance_artifacts <- c(.provenance_artifacts, .sid_strata$lineage$artifacts, list(.sid_strata$record))
} else if (is.character(STRATIFY)) {
  if (!STRATIFY %in% names(.d_all)) stop(STRATIFY, " is not in the data the fit read.", call. = FALSE)
  hvtiRtemplates:::.refuse_display(STRATIFY, hvtiRtemplates:::.no_values(.d_all, .vt$settings$id, attr(.jd$record, "selection")$key),
                                   "STRATIFY")
  .strata <- data.frame(ID = .d_all[[.vt$settings$id]], stratum = as.character(.d_all[[STRATIFY]]))
}
# A missing stratum value is no stratum. Dropping it here keeps the table, both figures and their captions
# agreeing: the table and the curves' aggregate() would drop it anyway, without counting it.
if (!is.null(.strata)) .strata <- .strata[!is.na(.strata$stratum), , drop = FALSE]
# A patient with no stratum is left out of both figures below, and a figure read on its own must say so.
# Each figure draws its own patients, so each counts its own; the counts are made here because a
# caption is read before its chunk runs.
.no_stratum <- function(ids) {
  n <- if (is.null(.strata)) 0L else sum(!unique(ids) %in% .strata$ID)
  if (n == 0L) return("")
  paste0(" ", n, if (n == 1L) " patient has no stratum and is not shown." else " patients have no stratum and are not shown.")
}
.cap_stratum <- paste0("The RMST difference by stratum, one panel per arm received. Box: 15th to 85th percentile of the ",
                       "patients in distribution, whiskers 5th to 95th, drawn where a cell holds at least 5; every patient ",
                       "is a point, and the ringed ones are out of distribution.", .no_stratum(r$ID[!r$no_arm]))
.cap_stratum_curves <- paste0("Mean predicted survival under each arm's forest, patients in distribution, one panel per ",
                              "stratum. The shaded area to the horizon is the restricted mean survival time.",
                              .no_stratum(r$ID[.eligible]))
```

Code

``` r
if (is.null(.strata)) {
  cat("No stratifier chosen (STRATIFY is NULL).\n")
} else if (!any(.eligible)) {
  cat(.no_elig_note, "\n")
} else {
  .sr0 <- r[.eligible & !r$no_arm, c("ID", "arm", "diff")]
  .sr <- merge(.sr0, .strata, by = "ID")
  if (nrow(.sr) < nrow(.sr0)) cat(nrow(.sr0) - nrow(.sr), "eligible patients have no stratum and are not shown.\n\n")
  cat("Patients by stratum and arm received:\n\n")
  print(knitr::kable(as.data.frame.matrix(table(.sr$stratum, .sr$arm))))
  .cells <- split(.sr, list(.sr$stratum, .sr$arm), drop = TRUE)
  .st <- do.call(base::rbind, lapply(.cells, function(x) {
    data.frame(stratum = x$stratum[1L], arm = x$arm[1L], n = nrow(x),
               median = if (nrow(x) >= 5L) stats::median(x$diff) else NA_real_,
               favor_first = mean(x$diff > 0))
  }))
  rownames(.st) <- NULL
  knitr::kable(.st, digits = 2, row.names = FALSE)
}
```

Patients by stratum and arm received:

|     | repair | replace |
|:----|-------:|--------:|
| A   |    202 |     198 |
| B   |    119 |     127 |
| C   |     91 |      63 |

| stratum | arm     |   n | median | favor_first |
|:--------|:--------|----:|-------:|------------:|
| A       | repair  | 202 |   0.10 |        0.62 |
| B       | repair  | 119 |  -1.23 |        0.00 |
| C       | repair  |  91 |   0.25 |        0.89 |
| A       | replace | 198 |  -0.02 |        0.48 |
| B       | replace | 127 |  -1.13 |        0.02 |
| C       | replace |  63 |   0.24 |        0.89 |

Table 3: The RMST difference by stratum and arm received, patients in
distribution. A median is shown only where a cell holds at least 5
patients.

Code

``` r
.sa <- if (!is.null(.strata)) merge(r[!r$no_arm, c("ID", "arm", "diff", "elig")], .strata, by = "ID")
if (!is.null(.sa) && !nrow(.sa)) cat("No treated patient is in the stratifier's set; there is nothing to draw.\n")
if (!is.null(.sa) && nrow(.sa)) {
  .sa$panel <- paste("Received", .sa$arm)
  .box <- .sa[.sa$elig, , drop = FALSE]
  .box <- .box[stats::ave(.box$diff, .box$stratum, .box$arm, FUN = length) >= 5, , drop = FALSE]
  # The rings reuse every row with the points' jitter seed, so each lands on its point; rows in
  # distribution are drawn invisible.
  .jit <- position_jitter(width = 0.15, height = 0, seed = 1)
  .fig <- ggplot(.sa, aes(x = stratum, y = diff)) +
    geom_hline(yintercept = 0, linetype = "dashed", color = "gray40") +
    stat_summary(data = .box, fun.data = function(x) {
      q <- stats::quantile(x, c(0.05, 0.15, 0.5, 0.85, 0.95), names = FALSE)
      data.frame(ymin = q[1], lower = q[2], middle = q[3], upper = q[4], ymax = q[5])
    }, geom = "boxplot", width = 0.6, fill = NA) +
    geom_point(position = .jit, alpha = 0.6, size = 1.2) +
    geom_point(aes(alpha = !elig), position = .jit, shape = 1, size = 3.4, stroke = 0.9, color = "#B2182B",
               show.legend = FALSE) +
    scale_alpha_manual(values = c(`TRUE` = 1, `FALSE` = 0), guide = "none") +
    facet_wrap(~ panel) +
    labs(x = "Stratum", y = paste0("RMST difference (", ARMS[1], " minus ", ARMS[2], ")"))
  save_figure(.fig, "vt-explain-stratum")
  .fig
}
```

![](assets/8d746d3152764a00f589dcf99a10b634.png)

Figure 7: The RMST difference by stratum, one panel per arm received.
Box: 15th to 85th percentile of the patients in distribution, whiskers
5th to 95th, drawn where a cell holds at least 5; every patient is a
point, and the ringed ones are out of distribution.

Code

``` r
.sc <- if (!is.null(.strata)) merge(.vt$curves[.vt$curves$ID %in% r$ID[.eligible], ], .strata, by = "ID")
if (!is.null(.sc) && nrow(.sc)) {
  # Each arm's curves come from one forest and share its time grid, so a mean at each time is a mean curve.
  .sc <- stats::aggregate(surv ~ stratum + arm_of_curve + time, data = .sc, FUN = mean)
  # hv_rmst_curves() wants right-continuous steps that start at time 0 with surv 1.
  .sc <- do.call(base::rbind, lapply(split(.sc, list(.sc$stratum, .sc$arm_of_curve), drop = TRUE), function(x) {
    base::rbind(data.frame(stratum = x$stratum[1L], arm_of_curve = x$arm_of_curve[1L], time = 0, surv = 1),
                x[order(x$time), ])
  }))
  .sc$arm <- .sc$arm_of_curve
  .fig <- plot(hvtiPlotR::hv_rmst_curves(.sc, tau = HORIZON, facet_col = "stratum", arm_col = "arm")) +
    labs(x = "Time", y = "Mean predicted survival", color = "Curve under", fill = "Curve under")
  save_figure(.fig, "vt-explain-stratum-curves")
  .fig
}
```

![](assets/ba64794f12d5eaa67258747394d14b9e.png)

Figure 8: Mean predicted survival under each arm’s forest, patients in
distribution, one panel per stratum. The shaded area to the horizon is
the restricted mean survival time.

## What goes with the difference

Code

``` r
vt_overlap_weights <- function(ps_data, ids, id, arm, arms, score = "prob_t") {
  at <- match(ids, as.character(ps_data[[id]]))
  e <- ps_data[[score]][at]
  ifelse(ps_data[[arm]][at] == arms[1], 1 - e, e)
}
```

Code

``` r
# Each patient's log relative risk at HORIZON, scaled by its SD, regressed on one
# characteristic at a time with overlap weights (Ishwaran and Blackstone, 2025).
# The forests are fixed; only patients are resampled.
.lr <- r[.eligible & !r$no_arm, c("ID", "log_rr")]
.lr_dropped <- sum(!is.finite(.lr$log_rr))
if (.lr_dropped) {
  cat(.lr_dropped, " eligible patient(s) have a risk of 0 under an arm, so no relative risk, and are left out of the betas.\n\n",
      sep = "")
}
.bx <- merge(.lr[is.finite(.lr$log_rr), ],
             .d_all[c(.vt$settings$id, .vt$predictors$names)], by.x = "ID", by.y = .vt$settings$id)
.ps <- .vt$eligibility$ps
# Overlap (ATO) weights, computed here: ps_forest()'s own weight column is the
# Li-Greene MATCHING weight, which targets a different estimand (ATM). With e
# the out-of-bag probability of ARMS[1], a patient on ARMS[1] weighs 1 - e and
# one on ARMS[2] weighs e (Li, Morgan and Zaslavsky 2018).
.bx$w <- vt_overlap_weights(.ps$data, .bx$ID, .vt$settings$id, .vt$settings$arm, ARMS)
# A patient the fit could not score (no predictor observed) has no propensity weight; like a
# nonfinite log_rr, they are dropped and counted, never a stop.
.no_w <- is.na(.bx$w)
if (any(.no_w)) {
  cat(sum(.no_w), " eligible patient(s) have no propensity weight, and are left out of the betas.\n\n", sep = "")
  .bx <- .bx[!.no_w, , drop = FALSE]
}
# A response that does not vary cannot be associated with anything, and dividing by its SD would
# fill every beta with NaN. Say so and let the betas read NA.
.sd_y <- if (nrow(.bx) > 1L) stats::sd(.bx$log_rr) else NA_real_
.beta_fit <- is.finite(.sd_y) && .sd_y > 1e-8
if (!nrow(.bx)) {
  cat(.no_elig_note, "\n\n")
} else if (!.beta_fit) {
  cat("The estimated effect does not vary across patients, so no association can be estimated.\n\n")
}
.bx$y <- if (.beta_fit) .bx$log_rr / .sd_y else rep(NA_real_, nrow(.bx))
# Each characteristic becomes ONE numeric column, fixed on the full sample before
# any resampling: a number is standardized with the full-sample mean and SD; a
# factor becomes 1 for its most common non-reference level, 0 for the reference
# (its first level) and NA for every other level, so the regression compares
# those two levels alone and drops the rest as missing. A resample then regresses on the same
# column, so the coefficient means the same thing in every resample, and a
# resample in which that column does not vary is unestimable: it gives NA and
# is counted, never an error.
.design <- lapply(.vt$predictors$names, function(v) {
  xv <- .bx[[v]]
  if (is.numeric(xv)) return(list(x = (xv - mean(xv, na.rm = TRUE)) / stats::sd(xv, na.rm = TRUE), label = v))
  # The fit's own levels, kept even when no patient here carries one, so the
  # column is the same whatever this sample happens to hold.
  if (!is.factor(xv)) xv <- factor(xv)
  ref <- levels(xv)[1L]
  cnt <- table(xv)[levels(xv)[-1L]]
  lev <- names(cnt)[order(-as.numeric(cnt), seq_along(cnt))][1L]
  list(x = ifelse(xv == lev, 1, ifelse(xv == ref, 0, NA_real_)), label = paste0(v, ": ", lev, " vs ", ref))
})
.beta_one <- function(y, x, w) {
  ok <- !is.na(x) & !is.na(y)
  if (length(unique(x[ok])) < 2L) return(NA_real_)
  unname(stats::coef(stats::lm(y[ok] ~ x[ok], weights = w[ok]))[2L])
}
.betas <- data.frame(variable = vapply(.design, `[[`, "", "label"),
                     beta = vapply(.design, function(z) .beta_one(.bx$y, z$x, .bx$w), numeric(1L)),
                     lower = NA_real_, upper = NA_real_, unestimable = NA_integer_)
if (BOOT > 0 && .beta_fit) {
  set.seed(.vt$settings$seed)
  .boot <- replicate(BOOT, {
    i <- sample.int(nrow(.bx), replace = TRUE)
    vapply(.design, function(z) .beta_one(.bx$y[i], z$x[i], .bx$w[i]), numeric(1L))
  })
  .boot <- matrix(.boot, nrow = length(.design))
  .betas$lower <- apply(.boot, 1L, stats::quantile, 0.025, na.rm = TRUE)
  .betas$upper <- apply(.boot, 1L, stats::quantile, 0.975, na.rm = TRUE)
  .betas$unestimable <- rowSums(is.na(.boot))
}
print(knitr::kable(.betas, digits = 2, row.names = FALSE))
```

| variable |  beta | lower | upper | unestimable |
|:---------|------:|------:|------:|------------:|
| age      |  0.27 |  0.20 |  0.36 |           0 |
| female   |  0.06 | -0.01 |  0.13 |           0 |
| bmi      |  0.00 | -0.08 |  0.07 |           0 |
| hx_chf   | -0.05 | -0.13 |  0.02 |           0 |
| hx_dm    |  0.00 | -0.05 |  0.08 |           0 |
| nyha_pr  |  0.04 | -0.03 |  0.11 |           0 |
| lvef     | -0.05 | -0.12 |  0.01 |           0 |
| creat_pr |  0.00 | -0.07 |  0.08 |           0 |
| lvedd    |  0.84 |  0.81 |  0.88 |           0 |
| lvesd    |  0.86 |  0.82 |  0.89 |           0 |
| la_diam  |  0.18 |  0.11 |  0.24 |           0 |
| rvsp     |  0.16 |  0.10 |  0.23 |           0 |
| e_e      |  0.09 |  0.03 |  0.16 |           0 |

Table 4: Standardized beta for each characteristic. A positive beta: the
characteristic goes with a higher relative risk of the event by 8 under
repair than under replace. unestimable: bootstrap resamples in which the
characteristic did not vary.

Code

``` r
.bp <- .betas[is.finite(.betas$beta), ]
if (!nrow(.bp)) {
  cat("No beta could be estimated, so there is nothing to draw.\n")
} else {
  .bp$variable <- factor(.bp$variable, levels = .bp$variable[order(.bp$beta)])
  .fig <- ggplot(.bp, aes(x = beta, y = variable)) +
    geom_vline(xintercept = 0, linetype = "dashed") +
    geom_point()
  if (BOOT > 0) .fig <- .fig + geom_errorbar(aes(xmin = lower, xmax = upper), width = 0.2, orientation = "y")
  .fig <- .fig + labs(x = paste0("Standardized beta (positive: higher relative risk under ", ARMS[1], ")"), y = NULL)
  save_figure(.fig, "vt-explain-betas")
  .fig
}
```

![](assets/99fd54326cb56ab5fa2a2d9161ae778b.png)

Figure 9: Standardized association of each characteristic with the
estimated effect, by overlap-weighted regression. A positive beta: the
characteristic goes with a higher relative risk of the event by 8 under
repair than under replace. Bars, where drawn, are the 2.5th to 97.5th
percentile over bootstrap resamples of patients.

## Who might benefit from the other arm

Code

``` r
if (!any(.eligible)) cat(.no_elig_note, "\n\n")
.gain <- ifelse(r$arm %in% ARMS[1], -r$diff, ifelse(r$arm %in% ARMS[2], r$diff, NA))
.is_ben <- .eligible & !r$no_arm & (.gain > GAIN_MIN) %in% TRUE
.benefit <- r[.is_ben, ]
.future <- r[.eligible & r$no_arm, ]
# An exact tie (diff == 0) favors neither arm; it must not fall to ARMS[2].
.future$favors <- ifelse(.future$diff > 0, ARMS[1], ifelse(.future$diff < 0, ARMS[2], "neither"))
cat("Patients whose twin favors the other arm:\n\n")
```

Code

``` r
print(knitr::kable(as.data.frame(table(received = .benefit$arm))))
```

Code

``` r
# Their characteristics beside the rest of their arm: median (IQR) for a number, percent for a factor.
# Factor levels come from the whole cohort, so a level absent from one group reads 0%.
.sumry <- function(x) {
  do.call(base::rbind, lapply(.vt$predictors$names, function(v) {
    xv <- x[[v]]
    if (is.numeric(xv)) {
      q <- stats::quantile(xv, c(0.25, 0.5, 0.75), na.rm = TRUE, names = FALSE)
      data.frame(variable = v, value = sprintf("%.2f (%.2f to %.2f)", q[2], q[1], q[3]))
    } else {
      lv <- levels(factor(.d_all[[v]]))
      tb <- 100 * prop.table(table(factor(xv, levels = lv)))
      data.frame(variable = paste0(v, ": ", names(tb)), value = sprintf("%.0f%%", tb))
    }
  }))
}
.ben_tab <- do.call(base::rbind, lapply(ARMS, function(a) {
  ids <- r$ID[r$arm %in% a & .eligible]
  hit <- ids %in% .benefit$ID
  if (!any(hit)) return(NULL)
  dd <- .d_all[match(ids, .d_all[[.vt$settings$id]]), , drop = FALSE]
  s1 <- .sumry(dd[hit, , drop = FALSE])
  s0 <- .sumry(dd[!hit, , drop = FALSE])
  data.frame(arm = a, variable = s1$variable, other_arm_favored = s1$value, rest = s0$value[match(s1$variable, s0$variable)])
}))
if (!is.null(.ben_tab)) {
  cat("Characteristics of those patients beside the rest of the arm:\n\n")
  print(knitr::kable(.ben_tab, row.names = FALSE))
}
```

Code

``` r
cat("Patients with no arm, by the arm their twin favors:\n\n")
```

Code

``` r
print(knitr::kable(as.data.frame(table(favors = .future$favors))))
```

Patients whose twin favors the other arm:

| received | Freq |
|:---------|-----:|
| repair   |  206 |
| replace  |  153 |

Characteristics of those patients beside the rest of the arm:

| arm     | variable | other_arm_favored      | rest                   |
|:--------|:---------|:-----------------------|:-----------------------|
| repair  | age      | 65.00 (55.00 to 73.00) | 56.50 (49.00 to 62.00) |
| repair  | female   | 0.00 (0.00 to 1.00)    | 0.00 (0.00 to 1.00)    |
| repair  | bmi      | 28.30 (24.63 to 31.37) | 27.50 (24.70 to 30.67) |
| repair  | hx_chf   | 0.00 (0.00 to 0.00)    | 0.00 (0.00 to 1.00)    |
| repair  | hx_dm    | 0.00 (0.00 to 0.00)    | 0.00 (0.00 to 0.00)    |
| repair  | nyha_pr  | 2.00 (2.00 to 3.00)    | 2.00 (2.00 to 3.00)    |
| repair  | lvef     | 52.00 (45.00 to 59.00) | 51.00 (43.25 to 60.00) |
| repair  | creat_pr | 1.01 (0.85 to 1.30)    | 1.03 (0.83 to 1.33)    |
| repair  | lvedd    | 6.10 (5.20 to 6.50)    | 4.80 (4.50 to 5.00)    |
| repair  | lvesd    | 4.80 (3.30 to 5.20)    | 3.00 (2.70 to 3.20)    |
| repair  | la_diam  | 4.40 (3.90 to 4.70)    | 4.10 (3.77 to 4.90)    |
| repair  | rvsp     | 40.00 (31.00 to 47.00) | 35.00 (27.75 to 50.00) |
| repair  | e_e      | 12.45 (9.50 to 14.70)  | 11.50 (8.57 to 16.80)  |
| replace | age      | 61.00 (55.00 to 65.00) | 69.00 (60.00 to 75.50) |
| replace | female   | 0.00 (0.00 to 1.00)    | 0.00 (0.00 to 1.00)    |
| replace | bmi      | 28.00 (25.30 to 30.90) | 27.80 (25.00 to 30.25) |
| replace | hx_chf   | 0.00 (0.00 to 1.00)    | 0.00 (0.00 to 1.00)    |
| replace | hx_dm    | 0.00 (0.00 to 0.00)    | 0.00 (0.00 to 1.00)    |
| replace | nyha_pr  | 2.00 (2.00 to 3.00)    | 2.00 (2.00 to 3.00)    |
| replace | lvef     | 52.00 (46.00 to 59.00) | 52.00 (45.00 to 59.00) |
| replace | creat_pr | 0.96 (0.81 to 1.22)    | 1.07 (0.86 to 1.26)    |
| replace | lvedd    | 4.85 (4.50 to 5.10)    | 5.90 (5.10 to 6.40)    |
| replace | lvesd    | 3.00 (2.80 to 3.30)    | 4.55 (3.20 to 5.10)    |
| replace | la_diam  | 4.10 (3.70 to 4.85)    | 4.30 (3.80 to 4.70)    |
| replace | rvsp     | 35.00 (27.50 to 50.00) | 37.00 (31.00 to 46.00) |
| replace | e_e      | 11.20 (8.78 to 17.33)  | 11.50 (8.55 to 14.10)  |

Patients with no arm, by the arm their twin favors:

| Freq |
|------|

Table 5: Patients in distribution whose twin favors the arm they did not
receive, by more than GAIN_MIN

Code

``` r
# Flags what a reader could learn about one patient, by column and count. It changes no number.
# Every patient-level point here is a prediction, which no reader can look up, so what is counted is
# what the tables count, and what their counts give by subtraction or a share. The characteristics
# beside the patients a twin favors are quartiles, which hide a patient unless few values lie behind
# them, and percents, which are counts. tbl-stratum and tbl-distance count only when they had rows.
.ben_groups <- unlist(lapply(ARMS, function(a) {
  .ids <- r$ID[r$arm %in% a & .eligible]
  if (!any(.ids %in% .benefit$ID)) return(NULL)
  split(.d_all[match(.ids, .d_all[[.vt$settings$id]]), , drop = FALSE], .ids %in% .benefit$ID)
}), recursive = FALSE)
.shown_names <- intersect(.vt$predictors$names, names(.d_all))
.value_counts <- unlist(lapply(.ben_groups, function(g) {
  lapply(g[.shown_names], function(x) if (is.numeric(x)) sum(!is.na(x)) else table(x))
}))
# An age is shown only when a quartile of it passes 89; the check then counts the patients who do.
.ben_ages <- lapply(.ben_groups, function(g) {
  .v <- Filter(function(n) {
    is.numeric(g[[n]]) && any(stats::quantile(g[[n]], c(0.25, 0.5, 0.75), na.rm = TRUE) > 89)
  }, grep(hvtiRtemplates:::.identifiability_age_pattern, .shown_names, ignore.case = TRUE, value = TRUE))
  hvtiRtemplates:::.identifiability_check(g, .v)
})
.kept_favored <- round(.sens$kept * .sens$favor_first)
cat(hvtiRtemplates:::.identifiability_notice(do.call(rbind, c(list(
  hvtiRtemplates:::.identifiability_counts(c(.sens$kept, .kept_favored, .sens$kept - .kept_favored), "patients kept, by rule and arm"),
  if (nrow(.dd)) {
    .ood <- .dist_tab$out_of_distribution
    hvtiRtemplates:::.identifiability_counts(c(.dist_tab$patients, .ood, .dist_tab$patients - .ood), "patients by arm and method")
  },
  if (exists(".sr", inherits = FALSE)) {
    .by_stratum <- c(table(.sr$stratum, .sr$arm), table(.sr$stratum, .sr$arm, .sr$diff > 0))
    hvtiRtemplates:::.identifiability_counts(.by_stratum, "patients by stratum and arm")
  },
  hvtiRtemplates:::.identifiability_counts(table(.benefit$arm), "patients whose twin favors the other arm"),
  hvtiRtemplates:::.identifiability_counts(table(.future$favors), "patients with no arm, by the arm their twin favors"),
  hvtiRtemplates:::.identifiability_counts(.value_counts, "characteristics, beside those patients")
), .ben_ages))))
```

WarningBefore this goes in a manuscript

A number published from this report can point to one patient: a count of
3, an age of 94, the one longest follow-up. The checks below found such
numbers here. Nothing has been changed. For each, decide whether to
publish it as it is, round or group it, or leave it out.

- 1 cell of `patients by stratum and arm` holds fewer than 5 patients. A
  count that small lets a reader who knows one patient’s details find
  that patient in the table. Combine levels so each cell holds 5 or
  more, or decide that the count can be shown.

## Reading the result

- **Out of distribution.** A patient far from every patient on the arm a
  twin borrows its curve from gets a prediction the forest has no data
  to support. Those patients are flagged by the fit’s eligibility rules
  and left out of the medians, boxes and counts here. The distance and
  stratum figures draw them ringed, and the sensitivity table shows how
  much the choice moves the answer.
- **An arm whose interval includes 0.5.** Where the C-index interval of
  an arm’s forest includes 0.5, that forest does not rank patients
  better than chance, so its half of every difference is exploratory.
  The received-best figure says so when it applies.
- **A model estimate, not an observed outcome.** The difference is a
  prediction for each patient from two forests; no patient was observed
  on both arms. A stratum or a “might benefit” count describes the
  model, not what would have happened.
- **The check.** A design-based contrast, `hvtiRpropensity::ps_rmst()`,
  uses the observed outcomes and the propensity score and does not
  depend on the forests. Compare the twins’ overall difference against
  it before reading more into a subgroup.
- **Observed against expected.** `vt-survival_fit` sets the deaths each
  arm had against the deaths the other arm’s forest expects for the same
  patients, the one-sample log-rank, and tests each forest against its
  own arm out of bag, as a calibration. It draws the average expected
  curve with the spread of the patients’ predictions and each patient’s
  curve. The test is in `vt.rds` as `oe`. The method article’s
  `vt-survival_fit` section says what it can and cannot show.
- **The standardized betas** are one-at-a-time, overlap-weighted
  associations with the estimated effect. They say which characteristics
  the twins’ effect tracks, not which cause it. A positive beta: the
  characteristic goes with a higher relative risk of the event by 8
  under repair than under replace. An interval resting on many fewer
  than `BOOT` resamples (see `unestimable`) is unreliable.
- **Imputation.** The fit stacked no imputations.

## About this run

| Group | Item | Value |
|:---|:---|:---|
| Run | Started | 2026-12-19 11:25:26 EST |
|  | Ended | 2026-12-19 11:25:31 EST |
|  | Duration | 5 s |
|  | Status | final |
|  | Rendered by | gallery |
|  | Host | gallery |
| Identifiability | small: `patients by stratum and arm` | 1 |
| Job | File | vt.survival_explain.reint.vt.qmd |
|  | Template | vt.survival_explain |
|  | Subject | reint |
|  | Type | vt |
|  | hvtiRtemplates | 1.7.8 |
| Dataset `built` | Version file | built_20261219.parquet |
|  | Version date | 2026-12-19 |
|  | Source file | built.rds |
|  | Rows kept | 800 rows on 800 patients |
|  | WHERE | none |
|  | sha256 | d99147a5c095 |
|  | Manifest | current |
| Upstream | Handoff | `echo-sid/sid.rds` (SID fit), rendered not recorded |
|  | Handoff | `eligible-vt/elig.rds` (eligibility), rendered not recorded |
|  | Handoff | `reint-vt/vt.rds` (twins), rendered 2026-12-19 11:25:11 -0500, data built_20261219.parquet |
|  | Handoff | `echo-sid/sid-clusters.rds` (SID clusters), rendered 2026-12-19 11:24:05 -0500, data built_20261219.parquet |
| Reproducibility | renv | not active |
|  | Packages | hvtiPlotR 2.8.29, hvtiRpropensity 1.0.0, hvtiRutilities 1.5.33, ggplot2 4.0.3 |
