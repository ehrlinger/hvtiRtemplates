# hp's survival and hazard figures: the manuscript style drawn through hvtiPlotR,
# and the study choices that change what they show.

hp_fit_cache <- new.env()

# Skips what cannot run, and attaches what the template's chunks call, once per test.
hp_skip <- function(.local_envir = parent.frame()) {
  testthat::skip_on_cran()
  testthat::skip_if_not_installed("ragg")
  testthat::skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  testthat::skip_if_not_installed("hvtiPlotR", minimum_version = "2.8.25")
  withr::local_package("TemporalHazard", .local_envir = .local_envir)
  withr::local_package("hvtiRutilities", .local_envir = .local_envir)
}

# Run hp from its choices through both figures, on a two-phase fit made once per file.
# The hazard helpers it calls live in helper-hazard.R, which the linter does not see.
# nolint start: object_usage_linter.
hp_figures <- function(choices = list(), .local_envir = parent.frame()) {
  if (is.null(hp_fit_cache$fit)) hp_fit_cache$fit <- hz_fit_run("fit-deterministic")$fit_det
  data <- hazard_data()
  env <- hazard_env(hazard_study(data, .local_envir = .local_envir))
  # Reporting horizons inside follow-up, unless a test asks otherwise: the gate warns past it.
  hazard_run("hp", c("set", "edit-study-choices"), env, utils::modifyList(list(years = c(1, 2, 5)), choices))
  env$fit <- hp_fit_cache$fit
  env$d <- data
  env$TIME <- "iv_dead"
  env$EVENT <- "dead"
  env$km <- life_table(data, "iv_dead", "dead", conf_level = 0.68268948)
  withr::local_pdf(NULL, .local_envir = .local_envir)
  # Only the gate's extrapolation warning is expected, from a test that draws past follow-up.
  withCallingHandlers(
    utils::capture.output(
      hazard_run("hp", c("grid", "tbl-followup-gate", "predict", "figure-setup", "fig-survival", "fig-hazard"), env)
    ),
    warning = function(w) if (grepl("extrapolation from the fitted shape", conditionMessage(w))) invokeRestart("muffleWarning")
  )
  env
}
# nolint end

layer_of <- function(p, geom) {
  i <- which(vapply(p$layers, function(l) class(l$geom)[1L], "") == geom)
  if (!length(i)) return(NULL)
  ggplot2::ggplot_build(p)$data[i]
}

test_that("the survival figure draws the curve solid, its limits dashed and the estimate as open circles", {
  hp_skip()
  env <- hp_figures()
  lines <- layer_of(env$fig_survival, "GeomLine")
  expect_length(lines, 3L)
  expect_identical(vapply(lines[1:2], function(l) unique(l$linetype), ""), c("dashed", "dashed"))
  expect_equal(lines[[3]]$y, env$surv_curve$estimate)
  points <- layer_of(env$fig_survival, "GeomPoint")[[1]]
  expect_equal(points$x, env$km$time[env$km$time <= 3])
  expect_equal(unique(points$shape), 1)
  expect_null(layer_of(env$fig_survival, "GeomStep"))
  # No CI_TIMES, no error bars.
  expect_null(layer_of(env$fig_survival, "GeomErrorbar"))
})

test_that("STEPS draws the Kaplan-Meier steps from 100% at time zero instead of points", {
  hp_skip()
  env <- hp_figures(list(STEPS = TRUE))
  steps <- layer_of(env$fig_survival, "GeomStep")[[1]]
  expect_equal(steps$x[1], 0)
  expect_equal(steps$y[1], 100)
  expect_null(layer_of(env$fig_survival, "GeomPoint"))
  # On an axis that ends before follow-up does, the steps run flat to its end.
  env <- hp_figures(list(STEPS = TRUE, X_MAX = 2))
  steps <- layer_of(env$fig_survival, "GeomStep")[[1]]
  expect_equal(max(steps$x), 2)
  # ... at the estimate in force at 2, not one from an event past the axis.
  fitted <- env$d[!is.na(env$d$iv_dead) & !is.na(env$d$dead), ]
  expect_equal(steps$y[which.max(steps$x)], 100 * life_table_at(fitted, "iv_dead", "dead", times = 2)$survival)
})

test_that("CI_TIMES puts an error bar at each time, spanning ac's limits there, and none past follow-up", {
  hp_skip()
  env <- hp_figures(list(CI_TIMES = c(0.25, 1, 2.5, 20)))
  bars <- layer_of(env$fig_survival, "GeomErrorbar")
  expect_length(bars, 1L)
  at <- life_table_at(env$d, "iv_dead", "dead", times = c(0.25, 1, 2.5), conf_level = 0.68268948)
  expect_equal(bars[[1]]$x, c(0.25, 1, 2.5))
  expect_equal(bars[[1]]$ymin, 100 * at$cl_lower)
  expect_equal(bars[[1]]$ymax, 100 * at$cl_upper)
  # A time before the first event has no limits, and draws no bar.
  env <- hp_figures(list(CI_TIMES = c(0.001, 1)))
  expect_equal(layer_of(env$fig_survival, "GeomErrorbar")[[1]]$x, 1)
  # Under steps the bars still draw.
  env <- hp_figures(list(CI_TIMES = 1, STEPS = TRUE))
  expect_equal(layer_of(env$fig_survival, "GeomErrorbar")[[1]]$x, 1)
})

test_that("PLOT_UNIT converts the time axis and the hazard's denominator from DATA_UNIT", {
  hp_skip()
  years <- hp_figures()
  months <- hp_figures(list(PLOT_UNIT = "month"))
  expect_identical(months$fig_survival$labels$x, "Months")
  expect_identical(months$fig_hazard$labels$y, "Death (%/month)")
  expect_identical(years$fig_hazard$labels$y, "Death (%/year)")
  expect_equal(months$fig_survival$coordinates$limits$x, c(0, 36))
  expect_equal(months$haz_curve$time, 12 * years$haz_curve$time)
  # A rate per year is twelve times the same rate per month.
  expect_equal(months$haz_curve$estimate, years$haz_curve$estimate / 12)
  expect_error(hp_figures(list(PLOT_UNIT = "week")), "\"day\", \"month\" or \"year\"")
})

test_that("X_MAX and X_BREAKS set the time axis, and nothing is drawn past its end", {
  hp_skip()
  env <- hp_figures(list(X_MAX = 2, X_BREAKS = c(0, 0.5, 1, 2)))
  for (fig in list(env$fig_survival, env$fig_hazard)) {
    expect_equal(fig$coordinates$limits$x, c(0, 2))
    built <- ggplot2::ggplot_build(fig)
    expect_true(all(unlist(lapply(built$data, `[[`, "x")) <= 2))
    expect_equal(built$layout$panel_params[[1]]$x$breaks, c(0, 0.5, 1, 2))
  }
  # The axes cross at the origin, unpadded.
  expect_equal(ggplot2::ggplot_build(env$fig_survival)$layout$panel_params[[1]]$y.range, c(0, 100))
})

test_that("the follow-up table counts the patients still followed at each longest horizon", {
  hp_skip()
  env <- hp_figures(list(years = 10, t_max = 20))
  fitted <- env$d[!is.na(env$d$iv_dead) & !is.na(env$d$dead), ]
  expect_equal(env$horizons$n_at_risk,
               life_table_at(fitted, "iv_dead", "dead", times = c(10, 20))$n_risk)
  expect_equal(env$horizons$n_at_risk, c(0L, 0L))
  env <- hp_figures(list(t_max = 1))
  expect_identical(env$horizons$n_at_risk[2], sum(fitted$iv_dead > 1))
})

test_that("both figures are recorded as exhibits an ar report can show", {
  hp_skip()
  env <- hp_figures()
  rec <- hvtiRtemplates:::.run_state$exhibits
  expect_true(all(c("fig-survival", "fig-hazard") %in% names(rec)))
  expect_identical(rec[["fig-hazard"]]$kind, "figure")
  expect_match(rec[["fig-survival"]]$file, "hp-survival[.]png$")
})

test_that("a fit with no usable limits stops the figures, which promise dashed limits", {
  hp_skip()
  env <- hp_figures()
  env$fit$fit$vcov[] <- NA_real_
  # TemporalHazard warns that the limits will be NA; the figure must then refuse to draw.
  expect_error(expect_warning(evalq(.curve("survival", conf.type = "logit"), env), "no variance"), "no finite confidence limits")
  expect_error(expect_warning(evalq(.curve("hazard"), env), "no variance"), "no finite confidence limits")
})
