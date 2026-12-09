# The figures hz, hm and hs-setup draw inside their own jobs (figure sweep,
# 2026-10-21). Each figure chunk runs after the chunks it reads from, as a
# render runs it, and must raise no warning and save its PNG and PDF.

# Run `labels` of template `prefix` in `env`, returning every warning's message.
figure_warnings <- function(prefix, labels, env) {
  warned <- character(0)
  withCallingHandlers(
    utils::capture.output(hazard_run(prefix, labels, env)),  # nolint: object_usage_linter.
    warning = function(w) {
      warned <<- c(warned, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  warned
}

figure_files <- function(env, name) {
  file.exists(env$set_path("graphs", paste0(name, c(".png", ".pdf"))))
}

test_that("hz draws its fit over the Kaplan-Meier estimate, with no warning", {
  skip_on_cran()
  skip_if_not_installed("ragg")
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  env <- hz_fit_run("noconserve")
  expect_identical(figure_warnings("hz", c("tbl-conservation-binding", "estimates", "tbl-estimates", "fig-fit"), env),
                   character(0))
  expect_true(all(figure_files(env, "hz-fit")))
  # The figure draws the step function from every analyzed row, and the curve to the last time.
  expect_identical(nrow(env$.km), length(unique(env$resp$time)) + 1L)
  expect_identical(max(env$.grid$time), max(env$resp$time))
  expect_identical(grDevices::dev.cur(), c("null device" = 1L))
})

test_that("hz draws the hazard and the cumulative hazard by phase, as the SAS listing plots them", {
  skip_on_cran()
  skip_if_not_installed("ragg")
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  env <- hz_fit_run("noconserve")
  expect_identical(figure_warnings("hz", c("tbl-conservation-binding", "estimates", "tbl-estimates", "fig-fit",
                                           "fig-hazard"), env),
                   character(0))
  fig_hazard <- env$.fig
  expect_identical(figure_warnings("hz", c("fig-cumhaz", "fig-cumhaz-phases"), env), character(0))
  expect_true(all(figure_files(env, "hz-hazard")))
  expect_true(all(figure_files(env, "hz-cumhaz")))
  expect_true(all(figure_files(env, "hz-cumhaz-phases")))
  # The hazard is drawn past time zero, where a falling early phase is unbounded, and from close to it.
  expect_gt(min(env$.haz$time), 0)
  expect_lte(min(env$.haz$time), 1e-3 * max(env$.grid$time))
  expect_true(all(is.finite(env$.haz$hazard)))
  # The y axis is not cut: every point of the curve is inside it (decided 2026-12-09).
  .built <- ggplot2::ggplot_build(fig_hazard)
  expect_gte(max(.built$layout$panel_params[[1]]$y.range), max(env$.haz$hazard))
  expect_identical(min(.built$layout$panel_params[[1]]$y.range), 0)
  # The phases on their own figure, one curve each, adding up to the total on the figure before.
  expect_setequal(unique(env$.cum$component), names(env$phases))
  .wide <- tapply(env$.cum$cumhaz, list(env$.cum$time, env$.cum$component), sum)
  expect_equal(unname(rowSums(.wide[, names(env$phases), drop = FALSE])), env$.dec$total, tolerance = 1e-8)
  # The total carries 68% limits that bracket it past time zero.
  .cl <- env$.cum_cl
  .in <- .cl$time > 0
  expect_true(all(is.finite(.cl$lower[.in]) & is.finite(.cl$upper[.in])))
  expect_true(all(.cl$lower[.in] <= env$.dec$total[.in] + 1e-12 & env$.dec$total[.in] <= .cl$upper[.in] + 1e-12))
  # The Nelson-Aalen step is drawn from the same rows as the Kaplan-Meier estimate.
  expect_identical(nrow(env$.km), length(unique(env$resp$time)) + 1L)
  expect_true(all(diff(env$.km$cumhaz) >= 0))
  expect_identical(grDevices::dev.cur(), c("null device" = 1L))
})

test_that("hz draws the log-scale and per-phase plots %hazplot drew with ploti and pdetail", {
  skip_on_cran()
  skip_if_not_installed("ragg")
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  env <- hz_fit_run("noconserve")
  labels <- c("tbl-conservation-binding", "estimates", "tbl-estimates", "fig-fit", "fig-cumhaz-log",
              "fig-hazard-log", "fig-phase-hazard", "fig-phase-components")
  expect_identical(figure_warnings("hz", labels, env), character(0))
  for (f in c("hz-cumhaz-log", "hz-hazard-log", "hz-phase-hazard", "hz-phase-components")) {
    expect_true(all(figure_files(env, f)), label = f)
  }
  # The log grid runs from the first positive time to the last, where a log axis can draw.
  expect_gt(min(env$.lgrid$time), 0)
  expect_equal(max(env$.lgrid$time), max(env$resp$time))
  # Each phase's hazard is the slope of its cumulative hazard, and they add up to the fit's hazard.
  ph <- env$.phase_h
  expect_setequal(unique(ph$component), c(names(env$phases), "total"))
  wide <- tapply(ph$hazard, list(ph$time, ph$component), sum)
  total <- 100 * unname(predict(env$fit_det, newdata = data.frame(time = as.numeric(rownames(wide))), type = "hazard"))
  expect_equal(unname(rowSums(wide[, names(env$phases), drop = FALSE])), total, tolerance = 1e-4)
  expect_equal(unname(wide[, "total"]), total, tolerance = 1e-4)
  # Each phase's nonparametric component is the Nelson-Aalen estimate less the other phases.
  pc <- env$.phase_np
  expect_setequal(unique(pc$phase), names(env$phases))
  expect_true(all(pc$time > 0))
  expect_identical(grDevices::dev.cur(), c("null device" = 1L))
})

# A log-log plot of the cumulative hazard is read by its slopes, so it is drawn with
# a decade the same length on both axes and a dashed slope-1 line laid on the fit.
unit_slope_line <- function(fig) {
  geom <- vapply(fig$layers, function(l) class(l$geom)[[1L]], character(1))
  if (!any(geom == "GeomAbline")) return(NULL)
  fig$layers[[which(geom == "GeomAbline")[[1L]]]]
}

test_that("hz draws its cumulative hazard log-log plots to one scale, with a slope-1 line on the fit", {
  skip_on_cran()
  skip_if_not_installed("ragg")
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  env <- hz_fit_run("noconserve")
  expect_identical(figure_warnings("hz", c("tbl-conservation-binding", "estimates", "tbl-estimates", "fig-fit",
                                           "fig-cumhaz-log"), env),
                   character(0))
  expect_identical(env$.fig$coordinates$ratio, 1)
  line <- unit_slope_line(env$.fig)
  expect_false(is.null(line))
  expect_identical(line$aes_params$linetype, "dashed")
  # The line passes through the fit at the point it was laid on.
  expect_equal(line$data$slope, 1)
  expect_equal(line$data$intercept + log10(env$.mid$time), log10(env$.mid$fit))
  expect_true(env$.mid$time > min(env$.lcum$time) && env$.mid$time < max(env$.lcum$time))
  # The y range is the fit's and the points', not the far tail of the 68% lower limit.
  expect_identical(env$.fig$coordinates$limits$y, env$.ylim)
  expect_gte(env$.ylim[[1L]], min(env$.lcum$fit[env$.lcum$fit > 0], env$.km$cumhaz[env$.km$cumhaz > 0]))

  # Every log-log figure is drawn to equal decades (John, 2026-12-09): the hazard ones too.
  for (label in c("fig-hazard-log", "fig-phase-hazard")) {
    expect_identical(figure_warnings("hz", label, env), character(0))
    expect_identical(env$.fig$coordinates$ratio, 1)
  }
  # The loop above drew the other two in this env; an exhibit is recorded once a run.
  expect_identical(figure_warnings("hz", "fig-phase-components", env), character(0))
  expect_identical(env$.fig$coordinates$ratio, 1)
  line <- unit_slope_line(env$.fig)
  expect_false(is.null(line))
  # One line per phase panel, each through the middle of that phase's own curve.
  expect_setequal(env$.phase_mid$phase, unique(env$.phase_fit$phase))
  expect_true(all(env$.phase_mid$cumhaz > 0))
  expect_identical(grDevices::dev.cur(), c("null device" = 1L))
})

test_that("hz reports observed against expected events, in total and by phase, as %hazplot did", {
  skip_on_cran()
  skip_if_not_installed("ragg")
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  env <- hz_fit_run("noconserve")
  expect_identical(figure_warnings("hz", c("tbl-conservation-binding", "tbl-expected-events", "fig-conservation"), env),
                   character(0))
  ee <- env$expected_events
  expect_identical(ee$count[ee$quantity == "observed"], as.numeric(sum(env$resp$status)))
  # The phases add up to the total, and a conserved fit expects as many events as were observed.
  .phase_rows <- ee$quantity %in% paste("expected,", names(env$phases))
  expect_identical(sum(.phase_rows), length(env$phases))
  expect_equal(sum(ee$count[.phase_rows]), ee$count[ee$quantity == "expected, all phases"], tolerance = 1e-8)
  expect_equal(ee$count[ee$quantity == "expected, all phases"], ee$count[ee$quantity == "observed"], tolerance = 1e-3)
  # The running count: one point per distinct event time, ending where the totals do.
  .run <- env$.running
  expect_identical(nrow(.run), length(unique(env$resp$time[env$resp$status == 1])))
  expect_identical(.run$observed[nrow(.run)], ee$count[ee$quantity == "observed"])
  expect_true(all(figure_files(env, "hz-conservation")))
  expect_identical(grDevices::dev.cur(), c("null device" = 1L))

  # Beside it, the same two counts against each other on one scale, with the line of agreement.
  expect_identical(figure_warnings("hz", "fig-observed-expected", env), character(0))
  expect_true(all(figure_files(env, "hz-observed-expected")))
  expect_identical(env$.fig$coordinates$ratio, 1)
  expect_identical(env$.fig$labels$x, "Expected events")
  expect_identical(env$.fig$labels$y, "Observed events")
  expect_false(is.null(unit_slope_line(env$.fig)))
  expect_gte(env$.lim[[2]], max(env$.running$expected, env$.running$observed))
  # The path starts at the origin, before the first event.
  expect_identical(unlist(env$.fig$data[1L, c("expected", "observed")], use.names = FALSE), c(0, 0))
  expect_identical(grDevices::dev.cur(), c("null device" = 1L))
})

test_that("hm and hs-setup draw calibration and expected survival, with no warning", {
  skip_on_cran()
  skip_if_not_installed("ragg")
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("hvtiRlifetables", minimum_version = "0.1.2")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  withr::local_package("hvtiRlifetables")
  data <- hazard_data()
  hm_env <- hazard_chain_run(hazard_study(data), data)

  expect_identical(figure_warnings("hm", "fig-calibration", hm_env), character(0))
  expect_true(all(figure_files(hm_env, "hm-calibration")))

  env <- globalenv()
  expect_identical(figure_warnings("hs-setup", "fig-expected", env), character(0))
  expect_true(all(figure_files(env, "hs-setup-expected")))
  # The grid recomputes the table's numbers: at each horizon on it, the curves
  # pass through the table's points.
  at <- match(get("model_vs_population", envir = env)$horizon, get(".curves", envir = env)$time)
  expect_false(anyNA(at))
  curves <- get(".curves", envir = env)
  points <- get(".points", envir = env)
  expect_equal(curves$survival[curves$curve == "model"][at], points$survival[points$curve == "model"])
  expect_equal(curves$survival[curves$curve == "population"][at], points$survival[points$curve == "population"])
  expect_identical(grDevices::dev.cur(), c("null device" = 1L))

  # The table and the saved file name the curves as the figure does: model and population.
  art <- readRDS(get("set_path", envir = env)("estimates", "hs.rds"))
  expect_true(all(c("population", "model_vs_population") %in% names(art)))
  expect_false(any(c("expected", "obs_vs_exp") %in% names(art)))
  expect_identical(names(art$model_vs_population), c("horizon", "model", "population", "ratio"))
  # The prediction table carries the mean beside the median and the 15th and 85th percentiles.
  tbl <- get("summary_tbl", envir = env)
  expect_identical(names(tbl), c("horizon", "n", "mean", "q15", "median", "q85", "min", "max"))
  fit <- art$pred$fit[art$pred$horizon == tbl$horizon[[1L]]]
  expect_equal(c(tbl$mean[[1L]], tbl$q15[[1L]], tbl$q85[[1L]]), c(mean(fit), unname(stats::quantile(fit, c(0.15, 0.85)))))
  # A table that no longer matches the curve the figure draws stops the figure.
  mvp <- get("model_vs_population", envir = env)
  assign("model_vs_population", transform(mvp, model = model / 2), envir = env)
  withr::defer(assign("model_vs_population", mvp, envir = env))
  expect_error(utils::capture.output(hazard_run("hs-setup", "fig-expected", env)), "all.equal")
})

test_that("hs-setup's grid keeps a horizon that seq() lands a rounding error away from (#381 review)", {
  skip_on_cran()
  skip_if_not_installed("ragg")
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("hvtiRlifetables", minimum_version = "0.1.2")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  withr::local_package("hvtiRlifetables")
  # seq(0, 5, length.out = 51) holds 0.6000000000000001 beside the horizon 0.6:
  # kept as two times, they were averaged as one, and the figure stopped.
  horizons <- c(0.6, 1, 5)
  expect_false(0.6 %in% seq(0, 5, length.out = 51L))
  data <- hazard_data()
  hazard_chain_run(hazard_study(data), data, hs_choices = list(HORIZONS = horizons))
  env <- globalenv()
  expect_identical(figure_warnings("hs-setup", "fig-expected", env), character(0))
  grid <- get(".grid", envir = env)
  expect_true(all(horizons %in% grid))
  expect_false(any(diff(grid) < 1e-8 * max(horizons)))
  curves <- get(".curves", envir = env)
  expect_identical(nrow(curves), 2L * (length(grid) + 1L))
})
