# The ac template, run chunk by chunk as a render would, after the biostats team
# review of 2026-10-21: numbers at risk, the censored-row option, the strata
# tests, the follow-up summary, missing strata dropped as %KAPLAN drops them,
# optional expected counts, and the figures.

ac_chunks <- c("tbl-data", "tbl-cohort", "tbl-event-freq", "tbl-followup", "optional-derive", "tbl-derive-check", "km-helpers",
               "tbl-km-overall", "weighted-note", "tbl-horizons", "km-strata", "km-figures", "fig-km-views", "fig-km-survival",
               "km-strata-figures")

# The helpers below call the test helpers and testthat, which lintr cannot see from here.
# nolint start: object_usage_linter.
ac_cohort <- function() {
  d <- hazard_data()
  d$grp <- rep(c("a", "b"), length.out = nrow(d))
  d$grp[1:5] <- NA
  d$male[6:8] <- 0.6
  d
}

ac_run <- function(data, choices = list(), labels = ac_chunks, .local_envir = parent.frame()) {
  root <- hazard_study(data, .local_envir = .local_envir)
  env <- hazard_env(root)
  warned <- character(0)
  withCallingHandlers(
    utils::capture.output({
      hazard_run("ac", c("set", "edit-study-choices"), env, choices)
      hazard_run("ac", labels, env)
    }),
    warning = function(w) {
      warned <<- c(warned, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  env$.warnings <- warned
  env
}

# The setup chunk's library(hvtiRutilities) does not run under hazard_run(), so it is attached here.
skip_ac <- function(env = parent.frame()) {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.12")
  skip_if_not_installed("hvtiPlotR", minimum_version = "2.7.0")
  skip_if_not_installed("patchwork")
  withr::local_package("hvtiRutilities", .local_envir = env)
}

# Built layers of the manuscript figure's curve, by geom, from ggplot_build().
# A layer drawn solid: ggplot2 4 reports the theme's default line type as 1, an explicit one as "solid".
expect_solid <- function(linetype) expect_true(all(linetype %in% c("solid", "1", 1)), info = toString(unique(linetype)))

built_layers <- function(curve) {
  b <- ggplot2::ggplot_build(curve)
  stats::setNames(b$data, vapply(curve$layers, function(l) class(l$geom)[[1]], ""))
}

test_that("ac records its horizons table, its survival figure and its Methods paragraph", {
  skip_ac()
  env <- ac_run(ac_cohort(), labels = c(ac_chunks, "methods"))
  ex <- hvtiRtemplates:::.run_state$exhibits
  expect_true(all(c("tbl-horizons", "fig-km-survival", "methods") %in% names(ex)))
  expect_s3_class(readRDS(file.path(env$.root, ex[["tbl-horizons"]]$file)), "data.frame")
  expect_match(hvtiRtemplates:::.run_state$methods$text, "Kaplan-Meier")
})

# nolint end

test_that("an ac job runs unedited but for its strata, with no warning, and saves its figures", {
  skip_ac()
  local_child_chunks()
  env <- ac_run(ac_cohort(), list(STRATA = c("male", "grp")))
  expect_identical(env$.warnings, character(0))
  # EXPECTED is optional: NULL checks the counts against nothing.
  expect_null(env$EXPECTED)
  expect_identical(env$cc$n, 160L)
  expect_named(env$strata_fits, c("male", "grp"))
  expect_identical(attr(env$strata_fits$male, "dropped")$n, 3L)
  expect_identical(attr(env$strata_fits$grp, "dropped")$value, "NA")
  graphs <- file.path(hvtiRutilities::study_dir("graphs", env$.root), "dead-hz")
  for (name in c("ac-survival", "ac-survival-male", "ac-survival-grp")) {
    expect_true(file.exists(file.path(graphs, paste0(name, ".png"))), info = name)
    expect_true(file.exists(file.path(graphs, paste0(name, ".pdf"))), info = name)
  }
  # hp reads the overall life table by set, as the event rows.
  saved <- readRDS(hazard_set_path(env$.root, "ac.rds"))
  expect_true(all(saved$overall$n_event > 0))
})

test_that("ac reports survival and the number at risk at each horizon", {
  skip_ac()
  env <- ac_run(hazard_data(), labels = c("tbl-data", "tbl-cohort"))
  at <- life_table_at(env$ac_data, env$TIME, env$EVENT, times = env$grid, labels = env$labs)
  expect_identical(at$horizon[1:3], c("0.08214", "0.5", "1"))
  expect_identical(at$n_risk, vapply(env$grid, function(g) sum(env$ac_data$iv_dead > g), integer(1)))
})

test_that("ac's life tables end each stratum on a row totalling its events", {
  skip_ac()
  env <- ac_run(ac_cohort(), labels = c("tbl-data", "tbl-cohort", "km-helpers"))
  overall <- env$with_event_totals(life_table(env$ac_data, env$TIME, env$EVENT))
  last <- overall[nrow(overall), ]
  expect_identical(last$time, "Total")
  expect_identical(last$n_event, as.character(env$cc$n_events))
  # Only the events are totalled: every other cell of the total row is blank.
  expect_true(all(unlist(last[setdiff(names(last), c("time", "n_event"))]) == ""))
  # Ordinary cells keep four decimals however large the value, and never go scientific.
  cells <- env$with_event_totals(data.frame(time = c(12345.67891, 0.0001), n_event = c(1L, 1234567L)))
  expect_identical(cells$time, c("12345.6789", "0.0001", "Total"))
  expect_identical(cells$n_event, c("1", "1234567", "1234568"))
  # A table with no events still ends on its total, of 0.
  quiet <- env$ac_data
  quiet[[env$EVENT]] <- 0
  none <- env$with_event_totals(life_table(quiet, env$TIME, env$EVENT))
  expect_identical(none$time, "Total")
  expect_identical(none$n_event, "0")
  # Stratified with no events, each stratum still ends on its total of 0.
  none_by <- env$with_event_totals(life_table(quiet, env$TIME, env$EVENT, strata_col = "grp"))
  expect_identical(none_by$time, c("Total", "Total"))
  expect_identical(none_by$n_event, c("0", "0"))
  # Stratified, each stratum's rows end on that stratum's total, before the next begins.
  lt <- life_table(env$ac_data, env$TIME, env$EVENT, strata_col = "grp")
  by_grp <- env$with_event_totals(lt)
  totals <- which(by_grp$time == "Total")
  expect_identical(by_grp$stratum[totals], unique(lt$stratum))
  expect_identical(totals[[length(totals)]], nrow(by_grp))
  expect_identical(by_grp$stratum[totals[[1]] + 1L], unique(lt$stratum)[[2]])
  counts <- attr(lt, "counts")
  expect_identical(by_grp$n_event[totals], as.character(counts$n_events[match(unique(lt$stratum), counts$stratum)]))
})

test_that("ac's expected counts, when given, still stop an unreconciled cohort", {
  skip_ac()
  bad <- list(EXPECTED = list(n = 1L, n_events = 1L, n_censored = 0L))
  expect_error(ac_run(hazard_data(), bad, labels = c("tbl-data", "tbl-cohort")), "cohort gate")
})

test_that("ac's derivation check reads each derived category against its source", {
  skip_ac()
  env <- ac_run(hazard_data(), labels = c("tbl-data", "tbl-cohort", "optional-derive"))
  env$ac_data$age_grp <- 2L
  env$ac_data$age_grp[which(env$ac_data$age < 50)] <- 1L
  env$DERIVED <- c(age_grp = "age")
  utils::capture.output(hazard_run("ac", "tbl-derive-check", env))
  rows <- env$derived_rows("age_grp")
  expect_identical(rows$level, c(1L, 2L))
  expect_identical(sum(rows$n), 160L)
  expect_lt(rows$src_max[[1]], rows$src_min[[2]])
  env$DERIVED <- c(nope = "age")
  expect_error(hazard_run("ac", "tbl-derive-check", env), "DERIVED names column\\(s\\) not in the data: nope")
})

test_that("ac's follow-up summary uses SAS's percentile definition", {
  skip_ac()
  env <- ac_run(hazard_data(), labels = c("tbl-data", "tbl-cohort", "tbl-followup"))
  row <- env$fu_row("all", c(1, 2, 3, 4))
  # PCTLDEF=5 takes the mean of the two middle values at an even split.
  expect_identical(row$median, 2.5)
  expect_identical(row$p75, 3.5)
  expect_identical(row$p15, 1)
  # The percentiles decided on 2026-12-07: the 15th, then the upper tail.
  expect_named(row, c("patients", "n", "mean", "sd", "min", "p15", "median", "p75", "p85", "p90", "p95", "max"))
})

test_that("ac's follow-up table has rows for all patients, those with the event and those censored", {
  skip_ac()
  env <- ac_run(hazard_data(), labels = c("tbl-data", "tbl-cohort", "tbl-followup"))
  src <- readLines(hazard_template("ac"), warn = FALSE)
  expect_true(any(grepl('fu_row(paste0("event (", EVENT, ")"), .fu_t[!.censored])', src, fixed = TRUE)))
  expect_identical(sum(!env$.censored) + sum(env$.censored), length(env$.fu_t))
})

test_that("an ac job completes when one stratum is all censored", {
  skip_ac()
  local_child_chunks()
  d <- hazard_data()
  d$grp <- ifelse(seq_len(nrow(d)) <= 20, "b", "a")
  d$dead[d$grp == "b"] <- 0L
  env <- ac_run(d, list(STRATA = "grp"))
  expect_identical(env$.warnings, character(0))
  counts <- attr(env$strata_fits$grp, "counts")
  expect_identical(counts$n[counts$stratum == "b"], 20L)
  expect_identical(counts$n_events[counts$stratum == "b"], 0L)
  graphs <- file.path(hvtiRutilities::study_dir("graphs", env$.root), "dead-hz")
  expect_true(file.exists(file.path(graphs, "ac-survival-grp.png")))
  # The views draw it too, flat at 100% to the end of its follow-up.
  surv <- env$km_views(env$strata_fits$grp)[[1]]$data
  b <- surv[surv$stratum == "b", ]
  expect_identical(unique(b$survival), 1)
  expect_identical(max(b$time), counts$max_fup[counts$stratum == "b"])
  # The manuscript figure's straight line runs flat for it too, with no event point.
  layers <- built_layers(env$km_figure("grp")[[1]])
  b_group <- match("b", counts$stratum)
  line_b <- layers$GeomLine[layers$GeomLine$group == b_group, ]
  expect_identical(unique(line_b$y), 100)
  expect_identical(max(line_b$x), counts$max_fup[counts$stratum == "b"])
  expect_false(b_group %in% layers$GeomPoint$group)
})

test_that("an ac job completes when no patient has the event", {
  skip_ac()
  local_child_chunks()
  d <- hazard_data()
  d$dead <- 0L
  env <- ac_run(d)
  expect_identical(env$.warnings, character(0))
  expect_identical(env$cc$n_events, 0L)
  expect_identical(nrow(env$km), 0L)
  surv <- env$km_views(env$km)[[1]]$data
  expect_identical(unique(surv$survival), 1)
  # The cumulative-hazard panels are empty. The scale's warnings arrive only when the patchwork is
  # drawn, not when it is built, so it is drawn.
  withr::local_pdf(NULL)
  expect_no_warning(print(env$km_views(env$km)))
  graphs <- file.path(hvtiRutilities::study_dir("graphs", env$.root), "dead-hz")
  expect_true(file.exists(file.path(graphs, "ac-survival.png")))
})

test_that("CI_TIMES draws confidence bars at those times, with the tables' limits", {
  skip_ac()
  local_child_chunks()
  geoms <- function(p) vapply(p$layers, function(l) class(l$geom)[[1]], "")
  # 0.005 years is before the first event (follow-up starts at 0.01) and 50 is past follow-up:
  # neither has limits to draw.
  # On the steps a bar stands at the time asked for; the straight lines are the next test.
  env <- ac_run(ac_cohort(), list(STRATA = "grp", CI_TIMES = c(0.005, 1, 3, 50), CI_BAND = FALSE, STEPS = TRUE))
  expect_identical(env$.warnings, character(0))
  curve <- env$km_figure("grp")[[1]]
  # CI_BAND = FALSE with CI_TIMES set: the SAS figure's bars alone.
  expect_true("GeomErrorbar" %in% geoms(curve))
  expect_false("GeomRibbon" %in% geoms(curve))
  bars <- curve$layers[[match("GeomErrorbar", geoms(curve))]]$data
  at <- life_table_at(env$ac_data, env$TIME, env$EVENT, times = c(1, 3), strata_col = "grp", conf_level = env$CLEVEL)
  expect_identical(nrow(bars), 4L)
  expect_identical(sort(unique(bars$time)), c(1, 3))
  expect_equal(bars$cl_lower, at$cl_lower)
  expect_equal(bars$cl_upper, at$cl_upper)
  expect_identical(levels(bars$strata), c("a", "b"))
  layer <- curve$layers[[match("GeomErrorbar", geoms(curve))]]
  expect_s3_class(layer$position, "PositionDodge")
  expect_false(isTRUE(layer$show.legend))
  # Checked when the figures chunk runs, before the reading page reads CI_TIMES too.
  expect_error(ac_run(ac_cohort(), list(STRATA = "grp", CI_TIMES = c(1, NA))), "CI_TIMES must be NULL or nonnegative times")
  env$CI_TIMES <- c(1, 3, 50)
  # The overall figure gets them too.
  expect_true("GeomErrorbar" %in% geoms(env$km_figure()[[1]]))
  # With the band left on, the figure carries both.
  env$CI_BAND <- TRUE
  expect_true(all(c("GeomRibbon", "GeomErrorbar") %in% geoms(env$km_figure("grp")[[1]])))
  # And with neither, no limits are drawn at all.
  env$CI_BAND <- FALSE
  env$CI_TIMES <- NULL
  expect_false(any(c("GeomRibbon", "GeomErrorbar") %in% geoms(env$km_figure("grp")[[1]])))
})

test_that("X_TICK_LABELS labels the manuscript figure's ticks, and NULL rounds them", {
  skip_ac()
  local_child_chunks()
  ticks <- function(env) ggplot2::ggplot_build(env$km_figure()[[1]])$layout$panel_params[[1]]$x$get_labels()
  # 30 days in years: by default the tick reads 0.08, and the others carry no trailing digits.
  env <- ac_run(ac_cohort(), list(RISK_TIMES = c(0, 30 / 365.2425, 1, 2, 3), PLOT_MAX = 3))
  expect_identical(env$.warnings, character(0))
  expect_identical(ticks(env), c("0", "0.08", "1", "2", "3"))
  # A time under 0.01 keeps one significant digit rather than rounding to 0.
  env$RISK_TIMES <- c(0, 1 / 365.2425, 1, 2, 3)
  expect_identical(ticks(env), c("0", "0.003", "1", "2", "3"))
  # Times that would round alike take a digit more, all of them, so no two ticks read the same.
  env$RISK_TIMES <- c(0, 0.011, 0.014, 1, 2, 3)
  expect_identical(ticks(env), c("0", "0.011", "0.014", "1", "2", "3"))
  env$RISK_TIMES <- c(0, 30 / 365.2425, 1, 2, 3)
  # Named labels follow their times, and a time past PLOT_MAX drops its label with it.
  env$X_TICK_LABELS <- c(0, "30 d", 1, 2, 3)
  # The figures chunk computed plot_max from PLOT_MAX; the figure reads it.
  env$plot_max <- 2
  expect_identical(ticks(env), c("0", "30 d", "1", "2"))
  expect_error(ac_run(ac_cohort(), list(RISK_TIMES = 0:3, X_TICK_LABELS = c("0", "1"))),
               "X_TICK_LABELS must be NULL or one label per RISK_TIMES time")
  expect_error(ac_run(ac_cohort(), list(X_TICK_LABELS = c("0", "1"))), "one label per RISK_TIMES time")
  # Under X_BREAKS the labels name its ticks instead.
  expect_error(ac_run(ac_cohort(), list(RISK_TIMES = c(0, 5), X_BREAKS = 0:5, X_TICK_LABELS = c("0", "5"))),
               "X_TICK_LABELS must be NULL or one label per X_BREAKS time")
  expect_error(ac_run(ac_cohort(), list(X_BREAKS = c(0, -1))), "X_BREAKS must be NULL or nonnegative times")
})

test_that("X_BREAKS ticks the axis apart from the times the row counts at risk", {
  # Austin's request of 2026-12-08: a tick every year, a number at risk every few.
  skip_ac()
  local_child_chunks()
  env <- ac_run(ac_cohort(), list(STRATA = "grp", RISK_TIMES = c(0, 2, 4), X_BREAKS = 0:5, PLOT_MAX = 5))
  expect_identical(env$.warnings, character(0))
  for (strata in list(NULL, "grp")) {
    fig <- env$km_figure(strata)
    panel <- ggplot2::ggplot_build(fig[[1]])$layout$panel_params[[1]]
    expect_equal(panel$x$breaks[!is.na(panel$x$breaks)], 0:5)
    expect_identical(panel$x$get_labels(), as.character(0:5))
    # The row still counts at RISK_TIMES alone, under the ticks at those times.
    expect_setequal(ggplot2::ggplot_build(fig[[2]])$data[[1]]$x, c(0, 2, 4))
  }
  # Named ticks follow X_BREAKS, and a tick past PLOT_MAX drops its label with it.
  env$X_TICK_LABELS <- c("0", "", "2", "", "4", "")
  env$plot_max <- 4
  ticks <- ggplot2::ggplot_build(env$km_figure()[[1]])$layout$panel_params[[1]]$x$get_labels()
  expect_identical(ticks, c("0", "", "2", "", "4"))
})

test_that("under straight lines a bar stands at the last event before its time, on the line", {
  skip_ac()
  local_child_chunks()
  # Sparse events, as the review of #426 posed them: one death at 1 year, nine at 10.
  d <- hazard_data()[1:10, ]
  d$iv_dead <- c(1, rep(10, 9))
  d$dead <- 1L
  env <- ac_run(d, list(CI_TIMES = 9.9, CI_BAND = FALSE, CLEVEL = 0.95))
  expect_identical(env$.warnings, character(0))
  expect_false(env$STEPS)
  layers <- built_layers(env$km_figure()[[1]])
  bar <- layers$GeomErrorbar
  at <- life_table_at(env$ac_data, env$TIME, env$EVENT, times = 9.9, conf_level = 0.95)
  # At the event, 1 year, with the 9.9-year row's limits, and the line passes inside them.
  expect_equal(bar$x, 1)
  expect_equal(c(bar$ymin, bar$ymax), 100 * c(at$cl_lower, at$cl_upper))
  y <- layers$GeomLine$y[layers$GeomLine$x == 1]
  expect_true(y > bar$ymin && y < bar$ymax)
  # On the steps it stands at 9.9 years, with the same limits.
  env$STEPS <- TRUE
  bar <- built_layers(env$km_figure()[[1]])$GeomErrorbar
  expect_equal(bar$x, 9.9)
  expect_equal(c(bar$ymin, bar$ymax), 100 * c(at$cl_lower, at$cl_upper))
})

test_that("by default the manuscript figure draws the band and no bars", {
  skip_ac()
  local_child_chunks()
  geoms <- function(p) vapply(p$layers, function(l) class(l$geom)[[1]], "")
  env <- ac_run(ac_cohort())
  expect_null(env$CI_TIMES)
  expect_true(env$CI_BAND)
  curve <- env$km_figure()[[1]]
  expect_true("GeomRibbon" %in% geoms(curve))
  expect_false("GeomErrorbar" %in% geoms(curve))
})

test_that("numeric strata keep one color for curve, band and bars (1, 2, 10 sort as numbers)", {
  skip_ac()
  local_child_chunks()
  d <- hazard_data()
  d$grp3 <- rep(c(1, 2, 10), length.out = nrow(d))
  env <- ac_run(d, list(STRATA = "grp3", CI_TIMES = c(1, 3), CI_BAND = TRUE))
  expect_identical(env$.warnings, character(0))
  curve <- env$km_figure("grp3")[[1]]
  expect_no_warning(layers <- built_layers(curve))
  b <- ggplot2::ggplot_build(curve)
  # ggplot's own name for the color aesthetic and its built-data column.
  col_aes <- ggplot2::standardise_aes_names("color")
  expect_identical(b$plot$scales$get_scales(col_aes)$get_limits(), c("1", "2", "10"))
  expect_identical(b$plot$scales$get_scales("fill")$get_limits(), c("1", "2", "10"))
  by_group <- function(x, col) tapply(x[[col]], x$group, function(v) unique(v)[[1]])
  line <- by_group(layers$GeomLine, col_aes)
  band <- by_group(layers$GeomRibbon, "fill")
  bar <- by_group(layers$GeomErrorbar, col_aes)
  expect_identical(unname(line), unname(band))
  expect_identical(unname(line), unname(bar))
})

test_that("the curves join event points with straight lines by default, and STEPS draws steps", {
  skip_ac()
  local_child_chunks()
  geoms <- function(p) vapply(p$layers, function(l) class(l$geom)[[1]], "")
  env <- ac_run(ac_cohort(), list(STRATA = "grp"))
  expect_identical(env$.warnings, character(0))
  expect_false(env$STEPS)
  events <- sort(unique(env$km$time[env$km$time <= env$plot_max]))
  # The manuscript figure: a line through the events, with a point at each, and no corner at a censored time.
  curve <- env$km_figure()[[1]]
  expect_true(all(c("GeomLine", "GeomPoint") %in% geoms(curve)))
  expect_false("GeomStep" %in% geoms(curve))
  layers <- built_layers(curve)
  expect_equal(sort(unique(layers$GeomPoint$x)), events)
  expect_true(all(layers$GeomLine$x %in% c(0, events, max(layers$GeomLine$x))))
  # The reading page: the same, panel by panel.
  page <- env$km_views(env$km)
  for (i in 1:5) expect_true(all(c("GeomLine", "GeomPoint") %in% geoms(page[[i]])))
  # The log-log view, and only it, is drawn to equal units on both axes.
  expect_identical(vapply(1:5, function(i) isTRUE(page[[i]]$coordinates$ratio == 1), logical(1)),
                   c(FALSE, FALSE, FALSE, FALSE, TRUE))
  expect_equal(sort(unique(ggplot2::ggplot_build(page[[1]])$data[[2]]$x)), events)
  # STEPS = TRUE draws the Kaplan-Meier steps, and keeps the points.
  env$STEPS <- TRUE
  expect_true(all(c("GeomStep", "GeomPoint") %in% geoms(env$km_figure()[[1]])))
  expect_true(all(c("GeomStep", "GeomPoint") %in% geoms(env$km_views(env$km)[[1]])))
  # Drawn to a scoped null device, so no device is left open for the tests after this one.
  withr::local_pdf(NULL)
  expect_no_warning(print(env$km_figure("grp")))
})

test_that("the manuscript figure's axes meet at (0, 0) and tick at the numbers at risk", {
  # The 2026-11-23 training: no padding past 0, PLOT_MAX or 100%, and each number
  # at risk under a tick of its own.
  skip_ac()
  local_child_chunks()
  env <- ac_run(ac_cohort(), list(STRATA = "grp", PLOT_MAX = 3, CI_TIMES = c(1, 3)))
  expect_identical(env$.warnings, character(0))
  for (strata in list(NULL, "grp")) {
    fig <- env$km_figure(strata)
    panel <- ggplot2::ggplot_build(fig[[1]])$layout$panel_params[[1]]
    expect_equal(panel$x.range, c(0, 3))
    expect_equal(panel$y.range, c(0, 100))
    at <- env$risk_times(3)
    expect_equal(panel$x$breaks[!is.na(panel$x$breaks)], at)
    expect_equal(env$axis_times(3), at)
    # The at-risk row spans the same axis, so each count stands under its tick.
    expect_equal(ggplot2::ggplot_build(fig[[2]])$layout$panel_params[[1]]$x.range, c(0, 3))
    # The curve is clipped: follow-up runs past PLOT_MAX = 3, and nothing may be
    # drawn beyond the axis.
    expect_identical(fig[[1]]$coordinates$clip, "on")
    # The counts at 0 and PLOT_MAX stand on the row's ends, and are drawn whole.
    expect_identical(fig[[2]]$coordinates$clip, "off")
    # The row is titled "NO. at risk", as the room asked on 2026-12-09.
    expect_identical(fig[[2]]$labels$title, "NO. at risk")
  }
  withr::local_pdf(NULL)
  expect_no_warning(print(env$km_figure("grp")))
})

test_that("COMPLEMENT draws the manuscript figure as 100% minus survival, limits flipped", {
  # The 2026-11-23 training: a reoperation or readmission figure rises from 0.
  skip_ac()
  local_child_chunks()
  choices <- list(STRATA = "grp", CI_TIMES = c(1, 3))
  surv <- ac_run(ac_cohort(), choices)
  inc <- ac_run(ac_cohort(), c(choices, list(COMPLEMENT = TRUE)))
  expect_identical(inc$.warnings, character(0))
  for (strata in list(NULL, "grp")) {
    s <- built_layers(surv$km_figure(strata)[[1]])
    i <- built_layers(inc$km_figure(strata)[[1]])
    expect_equal(i$GeomLine$y, 100 - s$GeomLine$y)
    expect_equal(i$GeomPoint$y, 100 - s$GeomPoint$y)
    # The band and the bars swap ends: the upper survival limit is the lower incidence limit.
    expect_equal(i$GeomRibbon$ymin, 100 - s$GeomRibbon$ymax)
    expect_equal(i$GeomRibbon$ymax, 100 - s$GeomRibbon$ymin)
    expect_equal(i$GeomErrorbar$ymin, 100 - s$GeomErrorbar$ymax)
    expect_equal(i$GeomErrorbar$ymax, 100 - s$GeomErrorbar$ymin)
  }
  expect_identical(surv$km_figure()[[1]]$labels$y, "Survival (%)")
  expect_identical(inc$km_figure()[[1]]$labels$y, "1 - Kaplan-Meier (%)")
  # The manuscript figures' captions follow the curve; both chunks read them.
  expect_identical(surv$.cap_km_survival, "Overall survival, with patients at risk")
  expect_identical(inc$.cap_km_survival, "Overall 1 - Kaplan-Meier, with patients at risk")
  expect_identical(surv$.cap_km_survival_by("grp"), "Survival by grp, with patients at risk")
  expect_identical(inc$.cap_km_survival_by("grp"), "1 - Kaplan-Meier by grp, with patients at risk")
  ac_src <- readLines(system.file("templates", "20_distributions", "ac.qmd", package = "hvtiRtemplates"))
  expect_true("#| fig-cap: !expr .cap_km_survival" %in% ac_src)
  expect_true(any(grepl('.child(paste("fig km survival", v), .cap_km_survival_by(v)', ac_src, fixed = TRUE)))
  inc$Y_LABEL <- "Reoperation (%)"
  expect_identical(inc$km_figure()[[1]]$labels$y, "Reoperation (%)")
  # The numbers at risk do not change with the curve.
  expect_identical(ggplot2::ggplot_build(inc$km_figure()[[2]])$data[[1]]$label,
                   ggplot2::ggplot_build(surv$km_figure()[[2]])$data[[1]]$label)
  withr::local_pdf(NULL)
  expect_no_warning(print(inc$km_figure("grp")))
})

test_that("OUTCOME names the curve in labels and captions, and the overall at-risk row is unlabeled", {
  # The 2026-12-09 training: a curve for an event other than death is named as the paper names it,
  # and the overall curve's at-risk row carries no "All".
  skip_ac()
  local_child_chunks()
  choices <- list(STRATA = "grp", CI_TIMES = c(1, 3))
  surv <- ac_run(ac_cohort(), choices)
  reop <- ac_run(ac_cohort(), c(choices, list(OUTCOME = "Freedom from reoperation")))
  expect_identical(reop$.warnings, character(0))
  expect_identical(surv$.outcome, "Survival")
  expect_identical(reop$km_figure()[[1]]$labels$y, "Freedom from reoperation (%)")
  expect_identical(reop$.cap_km_survival, "Overall freedom from reoperation, with patients at risk")
  expect_error(ac_run(ac_cohort(), c(choices, list(OUTCOME = c("a", "b")))), "OUTCOME must be")
  y_labels <- function(p) ggplot2::ggplot_build(p)$layout$panel_params[[1]]$y$get_labels()
  expect_identical(unname(y_labels(surv$km_figure()[[2]])), "")
  expect_false(any(y_labels(surv$km_figure("grp")[[2]]) == ""))
})

test_that('COMPLEMENT = "both" stacks survival over its complement, with one at-risk row beneath', {
  # The 2026-11-24 ask drew both curves on one figure; the 2026-12-07 meeting found that a mess and
  # asked for a panel each, stacked so the numbers at risk stay under both.
  skip_ac()
  local_child_chunks()
  choices <- list(STRATA = "grp", CI_TIMES = c(1, 3))
  surv <- ac_run(ac_cohort(), choices)
  inc <- ac_run(ac_cohort(), c(choices, list(COMPLEMENT = TRUE)))
  both <- ac_run(ac_cohort(), c(choices, list(COMPLEMENT = "both")))
  expect_identical(both$.warnings, character(0))
  for (strata in list(NULL, "grp")) {
    fig <- both$km_figure(strata)
    expect_length(fig, 3L)
    upper <- built_layers(fig[[1]])
    lower <- built_layers(fig[[2]])
    s <- built_layers(surv$km_figure(strata)[[1]])
    i <- built_layers(inc$km_figure(strata)[[1]])
    # The upper panel is the survival figure and the lower its complement: never one set of axes.
    expect_equal(upper$GeomLine$y, s$GeomLine$y)
    expect_equal(lower$GeomLine$y, i$GeomLine$y)
    expect_equal(lower$GeomPoint$y, i$GeomPoint$y)
    expect_equal(lower$GeomRibbon$ymin, i$GeomRibbon$ymin)
    expect_equal(sort(lower$GeomErrorbar$ymin), sort(i$GeomErrorbar$ymin))
    # One row of patients at risk, at the bottom, the same as the survival figure's.
    expect_identical(ggplot2::ggplot_build(fig[[3]])$data[[1]]$label,
                     ggplot2::ggplot_build(surv$km_figure(strata)[[2]])$data[[1]]$label)
  }
  expect_identical(both$km_figure()[[1]]$labels$y, "Survival (%)")
  expect_identical(both$km_figure()[[2]]$labels$y, "1 - Kaplan-Meier (%)")
  # The upper panel's x-axis title gives way to the lower one's.
  expect_s3_class(both$km_figure()[[1]]$theme$axis.title.x, "element_blank")
  expect_identical(both$.cap_km_survival, "Overall survival and 1 - Kaplan-Meier, with patients at risk")
  expect_identical(both$.cap_km_survival_by("grp"), "Survival and 1 - Kaplan-Meier by grp, with patients at risk")
  # Two y titles under "both", survival's first; one is refused.
  both$Y_LABEL <- c("Survival (%)", "Mortality (%)")
  expect_identical(both$km_figure()[[2]]$labels$y, "Mortality (%)")
  expect_error(ac_run(ac_cohort(), c(choices, list(COMPLEMENT = "both", Y_LABEL = "Mortality (%)"))), "two titles")
  expect_error(ac_run(ac_cohort(), c(choices, list(COMPLEMENT = "yes"))), "COMPLEMENT must be")
  withr::local_pdf(NULL)
  both$Y_LABEL <- NULL
  expect_no_warning(print(both$km_figure("grp")))
})

test_that("STRATA_LABELS names the strata on the curves and titles the figure", {
  skip_ac()
  local_child_chunks()
  d <- hazard_data()
  d$sex <- rep(c(0, 1), length.out = nrow(d))
  d$htn <- rep(c(1, 0, 0), length.out = nrow(d))
  labels <- list(sex = c("0" = "Male", "1" = "Female"),
                 htn = list(label = "History of hypertension", levels = c("0" = "No", "1" = "Yes")))
  env <- ac_run(d, list(STRATA = c("sex", "htn"), STRATA_LABELS = labels))
  expect_identical(env$.warnings, character(0))
  sex <- env$km_figure("sex")[[1]]
  expect_setequal(built_layers(sex)$GeomText$label, c("Male", "Female"))
  # Levels alone need no title: Male and Female say what the variable is.
  expect_null(sex$labels$title)
  htn <- env$km_figure("htn")[[1]]
  expect_setequal(built_layers(htn)$GeomText$label, c("No", "Yes"))
  expect_identical(htn$labels$title, "History of hypertension")
  # A variable STRATA_LABELS does not name keeps its values, under its own name as the title.
  env$STRATA_LABELS <- NULL
  plain <- env$km_figure("sex")[[1]]
  expect_setequal(built_layers(plain)$GeomText$label, c("0", "1"))
  expect_identical(plain$labels$title, "sex")
  # The tables keep the data's own values.
  expect_setequal(as.character(attr(env$strata_fits$sex, "counts")$stratum), c("0", "1"))
  expect_error(ac_run(d, list(STRATA = "sex", STRATA_LABELS = list(sex = c("2" = "Other")))),
               "STRATA_LABELS\\$sex labels values sex does not take: 2")
  expect_error(ac_run(d, list(STRATA = "sex", STRATA_LABELS = list(sex = c("Male", "Female")))),
               "level labels named by value")
  expect_error(ac_run(d, list(STRATA = "sex", STRATA_LABELS = c(sex = "Male"))), "a list named by stratification variable")
  withr::local_pdf(NULL)
  env$STRATA_LABELS <- labels
  expect_no_warning(print(env$km_figure("htn")))
})

test_that("the cumulative-hazard views leave off the point where survival is zero", {
  # life_table() gives Inf there. Through 1.7.8 it gave 708.4, so a job run on an older package needs the point left off too.
  skip_ac()
  local_child_chunks()
  # The fixture's last patient in follow-up died.
  env <- ac_run(ac_cohort())
  end <- env$km[nrow(env$km), ]
  expect_identical(end$survival, 0)
  drawn <- env$km$survival > 0
  for (cap in c(Inf, 708.4)) {
    km <- env$km
    km$cumhaz[!drawn] <- cap
    page <- env$km_views(km)
    expect_identical(min(page[[1]]$data$survival), 0)
    expect_equal(page[[2]]$data$cumhaz, km$cumhaz[drawn])
    for (i in 2:5) expect_lt(max(page[[i]]$data$cumhaz), 10)
  }
})

test_that("the life tables and ac.rds give an infinite cumulative hazard as Inf", {
  skip_ac()
  local_child_chunks()
  env <- ac_run(ac_cohort(), list(STRATA = "male"))
  # The last row is the total.
  printed <- env$.km_print$cumhaz[seq_len(nrow(env$km))]
  zero <- env$km$survival == 0
  expect_identical(sum(zero), 1L)
  expect_identical(trimws(printed[zero]), "Inf")
  expect_false(any(grepl("Inf", printed[!zero], fixed = TRUE)))
  expect_false(any(grepl("708", env$.km_print$cumhaz, fixed = TRUE)))
  by_group <- env$with_event_totals(env$as_percent(env$strata_fits$male))
  expect_identical(sum(trimws(by_group$cumhaz) == "Inf"), sum(env$strata_fits$male$survival == 0))
  saved <- readRDS(file.path(hvtiRutilities::study_dir("estimates", env$.root), "dead-hz", "ac.rds"))
  expect_identical(saved$overall$cumhaz[zero], Inf)
})

test_that("the reading page has one legend when a stratum has nothing on the hazard views", {
  skip_ac()
  local_child_chunks()
  d <- ac_cohort()
  # "one": its only event is its last patient's, so survival goes straight to 0. "none": no event at all.
  few <- order(d$iv_dead)[1:5]
  legends <- function(events) {
    d$g <- "many"
    d$g[few] <- "few"
    d$dead[few] <- events
    page <- patchwork::patchworkGrob(ac_run(d, list(STRATA = "g"))$km_views(life_table(d, "iv_dead", "dead", "g")))
    guides <- page$grobs[[grep("guide-box", page$layout$name)[1L]]]
    sum(grepl("guides", guides$layout$name))
  }
  withr::local_pdf(NULL)
  expect_identical(legends(c(0L, 0L, 0L, 0L, 1L)), 1L)
  expect_identical(legends(integer(5L)), 1L)
})

test_that("the reading page runs to the end of follow-up, on natural-log scales", {
  # Decided 2026-12-07: PLOT_MAX sets the manuscript figure alone, and the logs are SAS's natural logs.
  skip_ac()
  local_child_chunks()
  env <- ac_run(ac_cohort(), list(PLOT_MAX = 3))
  page <- env$km_views(env$km)
  expect_equal(max(page[[1]]$data$time), max(attr(env$km, "counts")$max_fup))
  expect_gt(max(page[[2]]$data$time), 3)
  haz <- page[[2]]$data
  expect_equal(page[[3]]$data$time, log(haz$time[haz$time > 0]))
  expect_equal(page[[4]]$data$cumhaz, log(haz$cumhaz))
  expect_equal(page[[5]]$data$cumhaz, log(haz$cumhaz[haz$time > 0]))
  expect_identical(vapply(1:5, function(i) page[[i]]$labels$y, ""),
                   c("Survival (%)", "Cumulative hazard", "Cumulative hazard", "ln(Cumulative hazard)", "ln(Cumulative hazard)"))
  # The lines are faded so the points along them read apart.
  expect_equal(page[[2]]$layers[[1]]$aes_params$alpha, 0.5)
  # The manuscript figure still stops at PLOT_MAX.
  expect_equal(ggplot2::ggplot_build(env$km_figure()[[1]])$layout$panel_params[[1]]$x.range, c(0, 3))
})

test_that("one curve is black, and strata take the group palette led by red and blue", {
  skip_ac()
  skip_if_not_installed("hvtiPlotR", "2.8.20")
  local_child_chunks()
  col_aes <- ggplot2::standardise_aes_names("color")
  d <- hazard_data()
  d$grp3 <- rep(c(1, 2, 10), length.out = nrow(d))
  env <- ac_run(d, list(STRATA = "grp3"))
  one <- unique(built_layers(env$km_figure()[[1]])$GeomLine[[col_aes]])
  expect_identical(one, "#000000")
  expect_identical(unique(ggplot2::ggplot_build(env$km_views(env$km)[[1]])$data[[1]][[col_aes]]), "#000000")
  three <- unique(built_layers(env$km_figure("grp3")[[1]])$GeomLine[[col_aes]])
  expect_length(three, 3L)
  # Red and blue carry no role in an outcome curve (decided 2026-10-29).
  expect_setequal(toupper(three), toupper(unname(hvtiPlotR::hv_group_palette(c("1", "2", "10")))))
  views <- unique(ggplot2::ggplot_build(env$km_views(env$strata_fits$grp3)[[1]])$data[[1]][[col_aes]])
  expect_identical(sort(views), sort(three))
})

test_that("strata differ by point shape as well as color, and every curve is solid", {
  # The 2026-12-08 review: the second stratum's curve was dashed, and a curve is always solid.
  skip_ac()
  local_child_chunks()
  d <- hazard_data()
  d$grp3 <- rep(c(1, 2, 10), length.out = nrow(d))
  env <- ac_run(d, list(STRATA = "grp3"))
  # The manuscript figure: hv_survival()'s own curve layer and the event points.
  curve <- env$km_figure("grp3")[[1]]
  layers <- built_layers(curve)
  expect_length(unique(layers$GeomLine$group), 3L)
  expect_solid(layers$GeomLine$linetype)
  expect_length(unique(layers$GeomPoint$shape), 3L)
  # Each curve is named at its end, and the figure has no legend (decided 2026-12-07).
  expect_setequal(layers$GeomText$label, c("1", "2", "10"))
  expect_identical(curve$theme$legend.position, "none")
  # The page of views: its curves and points.
  views <- ggplot2::ggplot_build(env$km_views(env$strata_fits$grp3)[[1]])$data
  expect_solid(views[[1]]$linetype)
  expect_length(unique(views[[2]]$shape), 3L)
  # A single curve is solid.
  expect_solid(built_layers(env$km_figure()[[1]])$GeomLine$linetype)
  expect_solid(ggplot2::ggplot_build(env$km_views(env$km)[[1]])$data[[1]]$linetype)
})

test_that("seven strata each take their own shape, on solid curves", {
  skip_ac()
  local_child_chunks()
  d <- hazard_data()
  d$grp7 <- rep(1:7, length.out = nrow(d))
  env <- ac_run(d, list(STRATA = "grp7"))
  curve <- env$km_figure("grp7")[[1]]
  layers <- built_layers(curve)
  expect_solid(layers$GeomLine$linetype)
  expect_length(unique(layers$GeomPoint$shape), 7L)
  expect_identical(nrow(ggplot2::get_guide_data(curve, "shape")), 7L)
})

test_that("bars at close early times on a long axis stay at their own time and after zero", {
  skip_ac()
  local_child_chunks()
  d <- hazard_data()
  d$grp3 <- rep(c(1, 2, 10), length.out = nrow(d))
  early <- c(30, 90) / 365.2425
  env <- ac_run(d, list(STRATA = "grp3", CI_TIMES = early, CI_BAND = FALSE, PLOT_MAX = 20, STEPS = TRUE))
  expect_identical(env$.warnings, character(0))
  curve <- env$km_figure("grp3")[[1]]
  expect_no_warning(layers <- built_layers(curve))
  bars <- layers$GeomErrorbar
  expect_true(all(bars$xmin >= 0))
  # Each bar sits nearer its own time than the other one, so 30- and 90-day bars never interleave.
  own <- early[apply(abs(outer(bars$x, early, "-")), 1, which.min)]
  expect_identical(sort(unique(own)), early)
  expect_lt(max(bars$xmax[own == early[[1]]]), min(bars$xmin[own == early[[2]]]))
})

# The 2026-11-30 template training: an x-axis title beside Y_LABEL, time shown in
# another unit, a lighter figure for many events, and the curve's start and tail.

# The built data of the layer at position `i` of the manuscript curve, and the
# positions of the layers whose geom is `geom`.
layer_data <- function(curve, i) ggplot2::ggplot_build(curve)$data[[i]]
layers_of <- function(curve, geom) which(vapply(curve$layers, function(l) inherits(l$geom, geom), logical(1)))

test_that("a curve's label stands on the curve at PLOT_MAX when follow-up runs past it", {
  # The 2026-12-08 review of #753: the label took the stratum's final survival and only its
  # time moved back to PLOT_MAX, so an event past PLOT_MAX put it beside another curve.
  skip_ac()
  local_child_chunks()
  env <- ac_run(ac_cohort(), list(STRATA = "grp", PLOT_MAX = 3))
  counts <- attr(env$strata_fits$grp, "counts")
  expect_true(all(counts$max_fup > 3))
  for (steps in c(TRUE, FALSE)) {
    env$STEPS <- steps
    curve <- env$km_figure("grp")[[1]]
    labels <- built_layers(curve)$GeomText
    expect_equal(labels$x, rep(3, 2L), info = steps)
    lines <- layer_data(curve, layers_of(curve, c("GeomLine", "GeomStep"))[[1]])
    groups <- unique(labels$group)
    on_curve <- vapply(groups, function(g) {
      path <- lines[lines$group == g, ]
      path <- path[order(path$x), ]
      if (steps) path$y[max(which(path$x <= 3))] else stats::approx(path$x, path$y, xout = 3, ties = "ordered")$y
    }, numeric(1))
    # The label stands a line off its point, above it or below it near 100%, spread from the other.
    expected <- .spread_labels(on_curve + ifelse(on_curve > 90, -4, 4), gap = 6, lower = 3, upper = 97, by = on_curve)
    expect_equal(labels$y[match(groups, labels$group)], expected, info = steps)
  }
  # The anchor on the steps is the life table's survival at 3, which the final survival is not.
  env$STEPS <- TRUE
  curve <- env$km_figure("grp")[[1]]
  on_steps <- 100 * curve$layers[[layers_of(curve, "GeomText")]]$data$surv
  at <- life_table_at(env$ac_data, env$TIME, env$EVENT, times = 3, strata_col = "grp", conf_level = env$CLEVEL)
  expect_equal(sort(on_steps), sort(100 * at$survival))
  last <- tapply(env$strata_fits$grp$survival, env$strata_fits$grp$stratum, function(v) v[length(v)])
  expect_false(isTRUE(all.equal(sort(on_steps), sort(100 * unname(last)))))
})

test_that("X_LABEL titles the x-axis of the manuscript figure and the reading page", {
  skip_ac()
  local_child_chunks()
  env <- ac_run(ac_cohort(), list(X_LABEL = "Months"))
  expect_identical(env$km_figure()[[1]]$labels$x, "Months")
  page <- env$km_views(env$km)
  expect_identical(vapply(1:5, function(i) page[[i]]$labels$x, ""),
                   c("Months", "Months", "ln(Months)", "Months", "ln(Months)"))
})

test_that("TIME_SCALE shows time in another unit, and hp's life table stays in TIME's own", {
  skip_ac()
  local_child_chunks()
  raw <- ac_cohort()
  env <- ac_run(raw, list(TIME_SCALE = 12, X_LABEL = "Months", grid = c(6, 12, 60), PLOT_MAX = 120))
  expect_identical(env$.warnings, character(0))
  expect_equal(env$ac_data$iv_dead, 12 * raw$iv_dead)
  # Rescaling time moves the times and nothing else.
  expect_equal(env$km$time, 12 * env$.km_read$time)
  expect_equal(env$km$survival, env$.km_read$survival)
  at <- life_table_at(env$ac_data, env$TIME, env$EVENT, times = 12)
  expect_equal(at$survival, life_table_at(raw, env$TIME, env$EVENT, times = 1)$survival)
  saved <- readRDS(hazard_set_path(env$.root, "ac.rds"))
  expect_equal(saved$overall$time, life_table(raw, env$TIME, env$EVENT, conf_level = env$CLEVEL)$time)
  expect_equal(ggplot2::ggplot_build(env$km_figure()[[1]])$layout$panel_params[[1]]$x.range, c(0, 120))
  expect_error(ac_run(raw, list(TIME_SCALE = 0)), "TIME_SCALE must be one positive number")
})

test_that('POINTS = "none" draws no points, and "ci" draws one on the curve at each bar', {
  skip_ac()
  local_child_chunks()
  env <- ac_run(ac_cohort(), list(STRATA = "grp", POINTS = "none", CI_TIMES = c(1, 3)))
  expect_identical(env$.warnings, character(0))
  expect_length(layers_of(env$km_figure()[[1]], "GeomPoint"), 0L)
  expect_length(layers_of(env$km_figure("grp")[[1]], "GeomPoint"), 0L)
  expect_equal(nrow(ggplot2::ggplot_build(env$km_views(env$km)[[1]])$data[[2]]), 0L)
  env$POINTS <- "ci"
  for (steps in c(FALSE, TRUE)) {
    env$STEPS <- steps
    for (strata in list(NULL, "grp")) {
      curve <- env$km_figure(strata)[[1]]
      pts <- layer_data(curve, layers_of(curve, "GeomPoint"))
      bars <- layer_data(curve, layers_of(curve, "GeomErrorbar"))
      expect_equal(pts$x, bars$x, info = paste(steps, strata))
      expect_true(all(pts$y >= bars$ymin & pts$y <= bars$ymax), info = paste(steps, strata))
    }
  }
  # The reading page's survival panel marks the event each bar stands at under straight lines.
  env$STEPS <- FALSE
  page_pts <- ggplot2::ggplot_build(env$km_views(env$km)[[1]])$data[[2]]
  curve <- env$km_figure()[[1]]
  expect_equal(sort(page_pts$x), sort(layer_data(curve, layers_of(curve, "GeomErrorbar"))$x))
  # "ci" with no CI_TIMES draws no points; the chunk says so in a message.
  env <- ac_run(ac_cohort(), list(POINTS = "ci"))
  expect_length(layers_of(env$km_figure()[[1]], "GeomPoint"), 0L)
  withr::local_pdf(NULL)
  expect_no_message(print(env$km_figure()))
  expect_error(ac_run(ac_cohort(), list(POINTS = "bars")), "POINTS must be")
})

test_that('START = "flat" holds 100% until the first event and drops there', {
  skip_ac()
  local_child_chunks()
  env <- ac_run(ac_cohort(), list(START = "flat"))
  expect_identical(env$.warnings, character(0))
  first <- min(env$km$time)
  curve <- env$km_figure()[[1]]
  line <- layer_data(curve, layers_of(curve, "GeomLine")[[1]])
  expect_equal(line$x[1:3], c(0, first, first))
  expect_equal(line$y[1:2], c(100, 100))
  expect_lt(line$y[[3]], 100)
  # The default joins time zero straight to the first event.
  env$START <- "line"
  curve <- env$km_figure()[[1]]
  line <- layer_data(curve, layers_of(curve, "GeomLine")[[1]])
  expect_equal(line$x[1:2], c(0, first))
  expect_lt(line$y[[2]], 100)
})

test_that("EXTEND ends the curve at the last event and carries its estimate on, dashed, to the last time", {
  skip_ac()
  local_child_chunks()
  d <- ac_cohort()
  env <- ac_run(d, list(STRATA = "grp", EXTEND = TRUE, PLOT_MAX = 20))
  expect_identical(env$.warnings, character(0))
  for (steps in c(FALSE, TRUE)) {
    env$STEPS <- steps
    curve <- env$km_figure()[[1]]
    last <- max(env$km$time)
    lines <- layers_of(curve, c("GeomLine", "GeomStep"))
    expect_length(lines, 2L)
    expect_equal(max(layer_data(curve, lines[[1]])$x), last)
    tail <- layer_data(curve, lines[[2]])
    expect_equal(tail$x, c(last, 20))
    expect_equal(tail$y, rep(100 * env$km$survival[nrow(env$km)], 2))
    # Dashed, and as opaque and wide as the curve: the 2026-12-08 review found the faded one hard to see.
    expect_identical(unique(tail$linetype), "dashed")
    expect_equal(unique(tail$alpha), 0.8)
    expect_equal(unique(tail$linewidth), unique(layer_data(curve, lines[[1]])$linewidth))
    # Each stratum's tail starts at its own last event, dashed, and its curve stays solid.
    curve <- env$km_figure("grp")[[1]]
    tail <- layer_data(curve, layers_of(curve, c("GeomLine", "GeomStep"))[[2]])
    fits <- env$strata_fits$grp
    expect_equal(sort(tail$x[tail$x < 20]), sort(tapply(fits$time, fits$stratum, max)), ignore_attr = TRUE)
    expect_identical(unique(tail$linetype), "dashed")
    expect_solid(layer_data(curve, layers_of(curve, c("GeomLine", "GeomStep"))[[1]])$linetype)
  }
  # Under COMPLEMENT = "both" each panel carries its own tail, the lower one flipped.
  env$COMPLEMENT <- "both"
  env$.both <- TRUE
  fig <- env$km_figure()
  tail_of <- function(p) {
    i <- which(vapply(p$layers, function(l) identical(l$aes_params$linetype, "dashed"), logical(1)))
    expect_length(i, 1L)
    layer_data(p, i)
  }
  expect_equal(tail_of(fig[[2]])$y, 100 - tail_of(fig[[1]])$y)
  withr::local_pdf(NULL)
  expect_no_warning(print(env$km_figure("grp")))
})

test_that("EXTEND draws a stratum with no event as a dashed line at 100% from time zero", {
  # The 2026-12-08 review: an all-censored stratum (unroofing) showed no line at all.
  skip_ac()
  local_child_chunks()
  d <- hazard_data()
  d$grp <- ifelse(seq_len(nrow(d)) <= 20, "b", "a")
  d$dead[d$grp == "b"] <- 0L
  env <- ac_run(d, list(STRATA = "grp", EXTEND = TRUE, PLOT_MAX = 6))
  expect_identical(env$.warnings, character(0))
  curve <- env$km_figure("grp")[[1]]
  lines <- layers_of(curve, c("GeomLine", "GeomStep"))
  tail <- layer_data(curve, lines[[2]])
  b_group <- match("b", attr(env$strata_fits$grp, "counts")$stratum)
  b <- tail[tail$group == b_group, ]
  expect_equal(b$x, c(0, 6))
  expect_equal(b$y, c(100, 100))
  expect_identical(unique(b$linetype), "dashed")
  # Its name stands below the line, inside the panel.
  labels <- built_layers(curve)$GeomText
  expect_lt(labels$y[labels$group == b_group], 100)
})

test_that("curve names that would print over each other are spread apart", {
  # Austin's request of 2026-12-08. Two strata of the same patients draw the same curve.
  skip_ac()
  local_child_chunks()
  d <- hazard_data()
  twin <- d
  twin$ccfid <- twin$ccfid + 1000L
  d$grp <- "a"
  twin$grp <- "b"
  env <- ac_run(rbind(d, twin), list(STRATA = "grp", PLOT_MAX = 5))
  expect_identical(env$.warnings, character(0))
  labels <- built_layers(env$km_figure("grp")[[1]])$GeomText
  expect_setequal(labels$label, c("a", "b"))
  expect_equal(abs(diff(labels$y)), 6)
  expect_true(all(labels$y >= 3 & labels$y <= 97))
})

test_that("ac names its cohort ac_data, not d", {
  src <- readLines(hazard_template("ac"), warn = FALSE)
  # A bare d, assigned or read, would bring back the name analysts cannot trust at the console.
  expect_false(any(grepl("(^|[^.A-Za-z0-9_])d(\\$|\\[\\[| <- |,|\\))", src)), info = "a bare d in ac.qmd")
  expect_true(any(grepl("^ac_data <- job_data\\$data$", src)))
})

test_that("km_figure draws the data it is given, and a grouping STRATA does not name", {
  skip_ac()
  env <- ac_run(ac_cohort(), list(STRATA = NULL))
  sub <- env$ac_data[env$ac_data$age >= stats::median(env$ac_data$age), ]
  sub$older <- ifelse(sub$age >= stats::quantile(sub$age, 0.75), "top", "rest")
  # A subset changes the curve: the function reads data, not the job's cohort.
  whole <- built_layers(env$km_figure()[[1]])$GeomLine
  part <- built_layers(env$km_figure(data = sub)[[1]])$GeomLine
  expect_false(identical(whole$y, part$y))
  # A grouping made here, absent from strata_fits, still draws, one curve per level.
  layers <- built_layers(env$km_figure("older", data = sub)[[1]])
  expect_setequal(unique(layers$GeomLine$group), 1:2)
  # The curves keep the order the life table lists the strata in, which sorts "2" before "10",
  # not the alphabetical order a bare factor would take.
  sub$band <- ifelse(sub$age >= stats::quantile(sub$age, 0.75), "10", "2")
  .levels <- levels(env$km_figure("band", data = sub)[[1]]$data$strata)
  .lt <- hvtiRtemplates::life_table(sub, env$TIME, env$EVENT, strata_col = "band")
  expect_identical(.levels, c("2", "10"))
  expect_identical(.levels, as.character(attr(.lt, "counts")$stratum))
  # Without data the figure is the job's own.
  expect_identical(built_layers(env$km_figure()[[1]])$GeomLine,
                   built_layers(env$km_figure(data = env$ac_data)[[1]])$GeomLine)
})

test_that("km_figure takes a recoded STRATA column's levels from the data, not the job's table", {
  skip_ac()
  local_child_chunks()
  env <- ac_run(ac_cohort(), list(STRATA = "grp"))
  # Exploration recodes grp; the standard table's levels ("a", "b") no longer name its values.
  sub <- env$ac_data
  sub$grp <- ifelse(sub$grp == "a", "first", "second")
  curve <- env$km_figure("grp", data = sub)[[1]]
  expect_setequal(levels(curve$data$strata), c("first", "second"))
  expect_false(anyNA(curve$data$strata))
  # A subset that keeps the coding still takes the table's order, so its colors match the standard figure.
  kept <- env$ac_data[-seq_len(20L), ]
  expect_identical(levels(env$km_figure("grp", data = kept)[[1]]$data$strata),
                   as.character(attr(env$strata_fits$grp, "counts")$stratum))
})

test_that("km_figure draws one curve, and says so, when the grouping has one level left", {
  skip_ac()
  env <- ac_run(ac_cohort(), list(STRATA = NULL))
  # grp alternates a and b by row, so its even rows hold b alone (and the first five none).
  one <- env$ac_data[seq_len(nrow(env$ac_data)) %% 2L == 0L, ]
  expect_message(curve <- env$km_figure("grp", data = one)[[1]], "'grp' has one level here, b")
  expect_identical(built_layers(curve)$GeomLine,
                   built_layers(env$km_figure(data = one[!is.na(one$grp), ])[[1]])$GeomLine)
  # The pair's table and its identifiability check take the same grouping.
  expect_no_error(env$explore_check(one, "grp"))
  expect_no_error(hvtiRtemplates::life_table_at(one, env$TIME, env$EVENT, times = env$grid, strata_col = "grp"))
})

test_that("km_figure names a grouping that is not in the data it was given", {
  skip_ac()
  env <- ac_run(ac_cohort(), list(STRATA = NULL))
  expect_error(env$km_figure("no_such_column", data = env$ac_data), "'no_such_column' is not a column")
  none <- env$ac_data
  none$empty <- NA_character_
  expect_error(env$km_figure("empty", data = none), "'empty' is not a column")
})

test_that("an Exploration pair refuses an identifier grouping and flags a small subgroup", {
  skip_ac()
  env <- ac_run(ac_cohort(), list(STRATA = NULL))
  expect_error(env$explore_check(env$ac_data, "ccfid"), "identifies patients")
  # A subset of three in one group lets a reader find those patients.
  sub <- env$ac_data[seq_len(40L), ]
  sub$older <- ifelse(seq_len(nrow(sub)) <= 3L, "few", "many")
  note <- env$explore_check(sub, "older")
  expect_match(note, "Before this goes in a manuscript", fixed = TRUE)
  expect_match(note, "`older`", fixed = TRUE)
  expect_match(note, "fewer than 5 patients", fixed = TRUE)
  # A large subgroup and no grouping say nothing about the groups, and the notice is silent.
  expect_no_match(env$explore_check(env$ac_data, NULL), "`older`", fixed = TRUE)
  # The chunks hand the notice from the curve to the table, and the table prints it first.
  src <- readLines(hazard_template("ac"), warn = FALSE)
  from <- grep("^## Exploration", src)
  to <- grep("#\\| label: methods", src)
  expect_equal(sum(grepl("^\\.note <- explore_check\\(\\.x, \\.by\\)$", src[from:to])), 3L)
  expect_equal(sum(grepl("^cat\\(\\.note\\)$", src[from:to])), 3L)
})

test_that("ac's Exploration chunks run and save nothing", {
  skip_ac()
  env <- ac_run(ac_cohort())
  before <- list.files(env$.root, recursive = TRUE)
  utils::capture.output(hazard_run("ac", c(rbind(paste0("explore-", 1:3), paste0("explore-", 1:3, "-table"))), env))
  expect_identical(list.files(env$.root, recursive = TRUE), before)
  src <- readLines(hazard_template("ac"), warn = FALSE)
  from <- grep("^## Exploration", src)
  expect_length(from, 1L)
  to <- grep("#\\| label: methods", src)
  expect_false(any(grepl("save_figure\\(|record_exhibit\\(", src[from:to])))
  # They ship switched off, so an untouched report renders no exploration; hazard_run() ignores the option.
  for (lab in c(paste0("explore-", 1:3), paste0("explore-", 1:3, "-table"))) {
    at <- grep(paste0("^#\\| label: ", lab, "$"), src)
    expect_length(at, 1L)
    expect_identical(src[at + 1L], "#| eval: false", info = lab)
  }
})

test_that("CASE_WEIGHT weights the life tables, skips the strata tests and gives the band the tables' limits", {
  skip_ac()
  local_child_chunks()
  d <- ac_cohort()
  d$w <- rep(c(0.5, 1.5, 1, 2), length.out = nrow(d))
  # The fractional-weight warning comes once a session; verbose, it comes at every call, and is the only one.
  env <- withr::with_options(list(rlib_warning_verbosity = "verbose"),
                             ac_run(d, list(STRATA = "grp", CASE_WEIGHT = "w"), labels = c(ac_chunks, "methods")))
  withr::local_options(rlib_warning_verbosity = "quiet")
  expect_gt(length(env$.warnings), 0L)
  expect_true(all(grepl("fractional case weights", env$.warnings, fixed = TRUE)))
  # The report says what the weighted columns count, the totals say they are weighted, and Methods says what the
  # limits assume.
  out <- utils::capture.output(hazard_run("ac", "weighted-note", env))
  expect_true(any(grepl("each table's weighted total does not match the patient counts", out, fixed = TRUE)))
  expect_identical(env$with_event_totals(env$km)$time[[nrow(env$km) + 1L]], "Weighted total")
  expect_match(hvtiRtemplates:::.run_state$methods$text, "the limits read each weight as that many patients", fixed = TRUE)
  weighted <- life_table(env$ac_data, env$TIME, env$EVENT, weight_col = "w", conf_level = env$CLEVEL)
  expect_equal(env$km, weighted)
  expect_false(isTRUE(all.equal(env$km$survival, life_table(env$ac_data, env$TIME, env$EVENT)$survival)))
  # The strata tests count patients, so a weighted job does not run them.
  expect_false(exists(".tests", envir = env, inherits = FALSE))
  expect_match(hvtiRtemplates:::.run_state$methods$text, "each patient weighted by w", fixed = TRUE)
  # The hand-off records the weight, so hp does not draw this life table over an unweighted model.
  expect_identical(attr(readRDS(hazard_set_path(env$.root, "ac.rds")), "hvti_provenance")$selection$case_weight, "w")
  # A number at risk counts patients, weighted or not: the small-count check and the figure read it so.
  expect_identical(life_table_at(env$ac_data, env$TIME, env$EVENT, times = 1, weight_col = "w")$n_risk,
                   sum(env$ac_data[[env$TIME]] > 1, na.rm = TRUE))
  # The band is the tables' own, %KAPLAN's limits on the weighted counts, not hv_survival()'s robust ones.
  band <- env$km_figure()[[1]]$data
  lt <- life_table(env$ac_data, env$TIME, env$EVENT, weight_col = "w", conf_level = env$CLEVEL, event_only = FALSE)
  at <- match(signif(band$time, 12), signif(lt$time, 12))
  expect_gt(sum(!is.na(at)), 100L)
  expect_equal(band$lower[!is.na(at)], lt$cl_lower[at[!is.na(at)]])
  expect_equal(band$upper[!is.na(at)], lt$cl_upper[at[!is.na(at)]])
})

test_that("a weighted band starts at [1, 1] when an event falls at time zero, and holds its curve", {
  # Post-merge review of #844: the curve's time-0 start row matched the life table's time-0 row, whose limits are
  # after the time-0 event, so the band before that event did not contain its own curve.
  skip_ac()
  local_child_chunks()
  withr::local_options(rlib_warning_verbosity = "quiet")
  d <- ac_cohort()
  d$w <- 1
  env <- ac_run(d, list(CASE_WEIGHT = "w"))
  d[[1L, env$TIME]] <- 0
  d[[1L, env$EVENT]] <- 1
  env <- ac_run(d, list(CASE_WEIGHT = "w"))
  band <- env$km_figure()[[1]]$data
  start <- band$time == 0 & band$surv == 1
  expect_true(any(band$time == 0 & band$surv < 1))
  expect_identical(sum(start), 1L)
  expect_identical(c(band$lower[start], band$upper[start]), c(1, 1))
  expect_true(all(band$lower <= band$surv + 1e-12 & band$surv <= band$upper + 1e-12))
})

test_that("a weighted job says the patients of weight 0 are left out of the analysis counts", {
  skip_ac()
  local_child_chunks()
  withr::local_options(rlib_warning_verbosity = "quiet")
  # Review of #844 at 2082d780: the cohort and follow-up tables count every patient, the analysis does not.
  d <- ac_cohort()
  d$w <- 1
  d$w[1:3] <- 0
  env <- ac_run(d, list(CASE_WEIGHT = "w"), labels = c(ac_chunks, "methods"))
  note <- utils::capture.output(hazard_run("ac", "weighted-note", env))
  expect_true(any(grepl("the 3 with a weight of 0 count for nothing", note, fixed = TRUE)))
  analyzed <- !is.na(d$iv_dead) & !is.na(d$dead)
  expect_match(hvtiRtemplates:::.run_state$methods$text, paste("from", sum(analyzed & d$w > 0), "patients"), fixed = TRUE)
  # Without a zero weight the note says nothing of it.
  d$w <- 1
  env <- ac_run(d, list(CASE_WEIGHT = "w"), labels = c(ac_chunks, "methods"))
  expect_false(any(grepl("weight of 0", utils::capture.output(hazard_run("ac", "weighted-note", env)), fixed = TRUE)))
})
