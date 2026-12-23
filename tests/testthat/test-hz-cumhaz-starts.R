# hz's Shape C start (#832): MUE, THALF and the later slope read off the
# Nelson-Aalen cumulative hazard, as the PROC HAZARD "Systematic Method of
# Proceedure" reads them by eye with a straight edge.

# Event times drawn from a cumulative hazard `cum_haz` by inversion, censored uniformly
# on (0, cmax). A fixed seed, so each case is the same draw every run.
sim_cumhaz <- function(n, cum_haz, seed, cmax = 120) {
  withr::local_seed(seed)
  u <- stats::runif(n)
  t <- vapply(u, function(x) stats::uniroot(function(t) cum_haz(t) + log(x), c(0, 1e6))$root, numeric(1L))
  cens <- stats::runif(n, 0, cmax)
  list(time = pmin(t, cens), event = as.integer(t <= cens))
}

test_that("on avc the reading lands on the notes' own annotated AV-canal values", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.4.1")
  avc <- TemporalHazard::avc
  r <- hvtiRtemplates:::.hz_cumhaz_starts(avc$int_dead, avc$dead)
  # The notes read MUE 0.22 and a slope of about 0.0007 by eye from a 1994
  # printout. The reading need not match that exactly; it must be in its range.
  expect_identical(r$shape, "two")
  expect_equal(r$values[["MUE"]], 0.22, tolerance = 0.1)
  expect_gt(r$values[["slope"]], 0.0003)
  expect_lt(r$values[["slope"]], 0.0010)
  # THALF is the first time the curve reaches MUE / 2: a few days, in months.
  expect_true(r$values[["THALF"]] > 0 && r$values[["THALF"]] < 0.5)
  # The tail with under 10% of the cohort at risk is left out: avc's last point has 1 at risk.
  expect_true(all(r$curve$n_risk >= 0.1 * nrow(avc)))
})

test_that("an early phase plus a constant one recovers both rates", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.4.1")
  s <- sim_cumhaz(800, function(t) 0.15 * stats::pgamma(t, 1, 2) + 0.004 * t, seed = 832)
  r <- hvtiRtemplates:::.hz_cumhaz_starts(s$time, s$event)
  expect_identical(r$shape, "two")
  # Over ten draws of this model MUE read 0.125 to 0.171: a start, read off noise.
  expect_equal(r$values[["MUE"]], 0.15, tolerance = 0.2)
  expect_equal(r$values[["slope"]], 0.004, tolerance = 0.2)
})

test_that("a constant hazard alone reads as no early phase", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.4.1")
  s <- sim_cumhaz(800, function(t) 0.01 * t, seed = 833)
  r <- hvtiRtemplates:::.hz_cumhaz_starts(s$time, s$event)
  expect_identical(r$shape, "no_early")
  expect_true(is.na(r$values[["MUE"]]) && is.na(r$values[["THALF"]]))
  expect_equal(r$values[["slope"]], 0.01, tolerance = 0.15)
})

test_that("a rising third phase is flagged and read from the three-segment fit", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.4.1")
  s <- sim_cumhaz(800, function(t) 0.10 * stats::pgamma(t, 1, 2) + 0.002 * t + (t / 150)^3, seed = 834)
  r <- hvtiRtemplates:::.hz_cumhaz_starts(s$time, s$event)
  expect_identical(r$shape, "rising")
  # The two-segment line is pulled down by the rise, or breaks on the rise
  # itself and reads a negative MUE; the three-segment reading is the one reported.
  # Over ten draws the three-segment MUE read 0.069 to 0.111.
  expect_equal(r$values[["MUE"]], 0.10, tolerance = 0.35)
  expect_gt(r$values[["late_excess"]], 0)
})

test_that("cabgkul, the three-phase CABG example, reads as rising", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.4.1")
  cabg <- TemporalHazard::cabgkul
  r <- hvtiRtemplates:::.hz_cumhaz_starts(cabg$int_dead, cabg$dead)
  expect_identical(r$shape, "rising")
  expect_gt(r$values[["MUE"]], 0)
})

test_that("the readings vary with the data: two different curves never read the same", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.4.1")
  a <- hvtiRtemplates:::.hz_cumhaz_starts(TemporalHazard::avc$int_dead, TemporalHazard::avc$dead)
  s <- sim_cumhaz(800, function(t) 0.15 * stats::pgamma(t, 1, 2) + 0.004 * t, seed = 832)
  b <- hvtiRtemplates:::.hz_cumhaz_starts(s$time, s$event)
  expect_false(isTRUE(all.equal(a$values, b$values)))
})

test_that("a curve with no rise after the early phase is refused with its own message", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.4.1")
  # Every event in the first weeks, follow-up to five years: the later line is flat.
  withr::local_seed(835)
  time <- c(stats::runif(60, 0, 0.1), stats::runif(240, 1, 60))
  event <- rep(c(1L, 0L), c(60, 240))
  expect_error(hvtiRtemplates:::.hz_cumhaz_starts(time, event), "no rising later portion")
})

test_that("a flat middle and late segment do not stop the shape rule on 0 / 0", {
  fit <- function(slopes, sse) list(slopes = slopes, sse = sse, intercept = 0.1, knots = c(1, 5))
  expect_identical(hvtiRtemplates:::.hz_curve_shape(fit(c(0.1, 0), 1), fit(c(0.1, 0, 0), 0.01), 60), "two")
})

test_that("too few events, or a missing time, is refused rather than read", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.4.1")
  expect_error(hvtiRtemplates:::.hz_cumhaz_starts(c(1, 2, 3, 4), c(1, 0, 1, 0)), "too few")
  expect_error(hvtiRtemplates:::.hz_cumhaz_starts(c(1, NA, 3), c(1, 0, 1)), "missing")
  expect_error(hvtiRtemplates:::.hz_cumhaz_starts(c(1, 2, 3), c(1, 2, 0)), "0 or 1")
})

test_that("the reading becomes hz_theta() arguments named for the model's phases", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.4.1")
  args_of <- function(reading, phases) hvtiRtemplates:::.hz_curve_theta(reading, phases)
  bare <- function(x) {
    attr(x, "neutral") <- NULL
    x
  }
  reading <- function(shape, mue, thalf, slope, excess = NA, t_end = 100) {
    list(shape = shape, values = c(MUE = mue, THALF = thalf, slope = slope, late_excess = excess, t_end = t_end))
  }
  r <- reading("two", 0.2, 0.1, 0.0005)
  early <- TemporalHazard::hzr_phase("cdf", t_half = 1, nu = 1, m = 1)
  const <- list(early = early, constant = TemporalHazard::hzr_phase("constant"))
  g3 <- TemporalHazard::hzr_phase("g3", tau = 1, gamma = 1, alpha = 1, eta = 1, fixed = c("tau", "gamma", "alpha"))
  late <- list(early = early, late = g3)
  expect_identical(bare(args_of(r, const)), list(MUE = 0.2, THALF = 0.1, MUC = 0.0005))
  expect_identical(attr(args_of(r, const), "neutral"), character(0))
  # With no constant phase, the late phase carries the whole later line: at eta = 1 its MUL is the slope.
  expect_equal(bare(args_of(r, late)), list(MUE = 0.2, THALF = 0.1, MUL = 0.0005))
  # No early phase in the curve: it warns while the model has one and seeds it at hazard()'s neutral 0.1.
  ne <- reading("no_early", NA, NA, 0.01)
  expect_warning(args <- args_of(ne, const), "no early phase")
  expect_identical(bare(args), list(MUE = 0.1, MUC = 0.01))
  expect_identical(attr(args, "neutral"), "MUE")
  expect_identical(bare(args_of(ne, const["constant"])), list(MUC = 0.01))
  # It goes through hz_theta() as written.
  th <- do.call(hvtiRtemplates::hz_theta, c(list(const), args_of(r, const)))
  expect_equal(exp(th[["early.log_mu"]]), 0.2)
  expect_equal(exp(th[["constant.log_mu"]]), 0.0005)
})

test_that("a late phase's MUL carries the late rise for that phase's own shape (#843)", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.4.1")
  early <- TemporalHazard::hzr_phase("cdf", t_half = 1, nu = 1, m = 1)
  const <- list(early = early, constant = TemporalHazard::hzr_phase("constant"))
  rr <- list(shape = "rising", values = c(MUE = 0.1, THALF = 0.2, slope = 0.002, late_excess = 0.05, t_end = 100))
  for (shape in list(c(gamma = 1, eta = 1), c(gamma = 1, eta = 2), c(gamma = 3, eta = 1))) {
    late <- TemporalHazard::hzr_phase("g3", tau = 1, gamma = shape[["gamma"]], alpha = 1, eta = shape[["eta"]],
                                      fixed = c("tau", "gamma", "alpha"))
    mul <- hvtiRtemplates:::.hz_curve_theta(rr, c(const, list(late = late)))$MUL
    # MUL * G3(t_end) is the excess, whatever gamma * eta is; it was MUL = excess / t_end^2 for every shape.
    g3 <- TemporalHazard::hzr_decompos_g3(100, tau = 1, gamma = shape[["gamma"]], alpha = 1, eta = shape[["eta"]])$G3
    expect_equal(mul * g3, 0.05)
  }
})

test_that("a late phase with nothing to read starts at hazard()'s 0.1, not hz_theta()'s 1 (#843)", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.4.1")
  early <- TemporalHazard::hzr_phase("cdf", t_half = 1, nu = 1, m = 1)
  three <- list(early = early, constant = TemporalHazard::hzr_phase("constant"),
                late = TemporalHazard::hzr_phase("g3", tau = 1, gamma = 1, alpha = 1, eta = 1,
                                                 fixed = c("tau", "gamma", "alpha")))
  # A two-phase reading: no late rise to give the late phase.
  r <- list(shape = "two", values = c(MUE = 0.2, THALF = 0.1, slope = 0.0005, late_excess = NA, t_end = 100))
  args <- hvtiRtemplates:::.hz_curve_theta(r, three)
  expect_identical(args$MUL, 0.1)
  expect_identical(attr(args, "neutral"), "MUL")
  th <- do.call(hvtiRtemplates::hz_theta, c(list(three), args))
  expect_equal(exp(th[["late.log_mu"]]), 0.1)
})

test_that("only a curve the reading cannot serve is a fallback; any other error is not (#843)", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.4.1")
  unreadable <- function(expr) inherits(tryCatch(expr, error = identity), "hz_curve_unreadable")
  expect_true(unreadable(hvtiRtemplates:::.hz_cumhaz_starts(c(1, NA, 3), c(1, 0, 1))))
  expect_true(unreadable(hvtiRtemplates:::.hz_cumhaz_starts(c(1, 2, 3), c(1, 2, 0))))
  expect_true(unreadable(hvtiRtemplates:::.hz_cumhaz_starts(1:5, rep(1, 5))))
  early <- TemporalHazard::hzr_phase("cdf", t_half = 1, nu = 1, m = 1)
  r <- list(shape = "two", values = c(MUE = 0.2, THALF = 0.1, slope = 0.0005, late_excess = NA, t_end = 100))
  # Two phases of one kind: the reading cannot choose, so it is a fallback.
  expect_true(unreadable(hvtiRtemplates:::.hz_curve_theta(r, list(early = early, early2 = early))))
  # A malformed phases object is a mistake, and must not be hidden behind the neutral start.
  expect_error(hvtiRtemplates:::.hz_curve_theta(r, list(early = "cdf")))
  expect_false(unreadable(hvtiRtemplates:::.hz_curve_theta(r, list(early = "cdf"))))
})

test_that("a flat tail at small n is not read as an early phase (#843)", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.4.1")
  # The re-review's cases: a constant hazard, n = 200, censored on (0, 120).
  # The bend rule alone read each as two phases, with the knot past half the window.
  for (seed in c(1006, 1015, 1027)) {
    s <- sim_cumhaz(200, function(t) 0.01 * t, seed = seed)
    r <- hvtiRtemplates:::.hz_cumhaz_starts(s$time, s$event)
    expect_identical(r$shape, "no_early")
  }
})

test_that("a late phase whose G3 overflows starts at the neutral 0.1, not MUL = 0 (#843)", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.4.1")
  early <- TemporalHazard::hzr_phase("cdf", t_half = 1, nu = 1, m = 1)
  late <- TemporalHazard::hzr_phase("g3", tau = 1, gamma = 1, alpha = 0, eta = 1, fixed = c("tau", "gamma", "alpha"))
  phases <- list(early = early, constant = TemporalHazard::hzr_phase("constant"), late = late)
  rr <- list(shape = "rising", values = c(MUE = 0.1, THALF = 0.2, slope = 0.002, late_excess = 0.05, t_end = 800))
  args <- hvtiRtemplates:::.hz_curve_theta(rr, phases)
  expect_identical(args$MUL, 0.1)
  expect_true("MUL" %in% attr(args, "neutral"))
  expect_no_error(do.call(hvtiRtemplates::hz_theta, c(list(phases), args)))
})

test_that("a slow early phase still reads as an early phase (#843)", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.4.1")
  # The review's case: THALF 0.5 on follow-up censored on (0, 10). The knot sat
  # past a tenth of the window, and the old rule read no early phase, with a
  # later rate of 0.072 against the true 0.02, on 3 of 3 seeds.
  for (seed in 1:3) {
    s <- sim_cumhaz(800, function(t) 0.3 * stats::pexp(t, log(2) / 0.5) + 0.02 * t, seed = seed, cmax = 10)
    r <- hvtiRtemplates:::.hz_cumhaz_starts(s$time, s$event)
    expect_identical(r$shape, "two")
    expect_equal(r$values[["slope"]], 0.02, tolerance = 0.5)
    expect_equal(r$values[["MUE"]], 0.3, tolerance = 0.5)
  }
})

test_that("hz's default theta0 <- \"curve\" seeds the fit from the reading and reports it", {
  skip_on_cran()
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  env <- hz_fit_run("fit-deterministic")
  r <- env$start_reading
  expect_false(is.null(r))
  expect_identical(names(env$theta0), env$theta_names)
  # The start came from the reading, not from a neutral default: the early rate is MUE.
  expect_false(is.na(r$values[["MUE"]]))
  expect_equal(exp(env$theta0_specified[["early.log_mu"]]), r$values[["MUE"]])
  expect_true(all(is.finite(stats::coef(env$fit_det))))
  # The figure and the line to paste: the line parses, and gives back the start the job used.
  # The figure prints, so the run gets a null device of its own (#494).
  withr::local_pdf(NULL)
  out <- utils::capture.output(hazard_run("hz", c("fig-start-curve", "tbl-start-reading", "start-curve-line"), env))
  line <- grep("^theta0 <- hvtiRtemplates::hz_theta\\(phases, ", out, value = TRUE)
  expect_length(line, 1L)
  pasted <- local({
    phases <- env$phases
    eval(parse(text = line))
    theta0
  })
  expect_equal(pasted, env$theta0_specified, tolerance = 1e-3)
})

test_that("theta0 <- \"curve\" falls back to the neutral start, with a warning, for a weighted job", {
  skip_on_cran()
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  run <- function() hz_fit_run("start-curve-read", choices = list(WEIGHT = "dead"))
  if (weight_engine_too_old()) {
    expect_error(run(), "needs TemporalHazard 1.4.3")
    return(invisible())
  }
  env <- run()
  expect_true(any(grepl("START, WEIGHT or CASE_WEIGHT set", env$.warnings)))
  expect_null(env$start_reading)
  expect_identical(env$theta0_specified, hvtiRtemplates:::.hm_model_start(env$phases)[env$theta_names])
})

test_that("theta0 <- \"curve\" falls back when the reading cannot become a theta0 for these phases (#843)", {
  skip_on_cran()
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  # Two early phases pass tbl-phases, but a reading has one MUE and cannot choose between them.
  phases <- list(early = hzr_phase("cdf", t_half = 0.2, nu = 1, m = 1),
                 early2 = hzr_phase("cdf", t_half = 2, nu = 1, m = 1),
                 constant = hzr_phase("constant"))
  env <- hz_fit_run("start-curve-read", choices = list(phases = phases))
  expect_true(any(grepl("more than one early phase.*neutral start", env$.warnings)))
  expect_null(env$start_reading)
  expect_identical(env$theta0_specified, hvtiRtemplates:::.hm_model_start(env$phases)[env$theta_names])
})

test_that("theta0 <- \"curve\" reads no curve when events at a time of zero make the response interval-censored (#843)", {
  skip_on_cran()
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  # The reviewer's case: the first 16 observed events moved to a time of zero, fitted on (0, ONE_DAY] by default.
  data <- hazard_data()
  data$iv_dead[which(data$dead == 1)[1:16]] <- 0
  # hz_fit_run() counts the cohort itself, and cohort_counts() flags the zero times, as it should.
  expect_warning(env <- hz_fit_run("start-curve-read", data = data), "zero value")
  expect_true(all(c("lo", "hi") %in% names(env$resp)))
  expect_true(any(grepl("interval-censored.*neutral start", env$.warnings)))
  expect_null(env$start_reading)
  expect_identical(env$theta0_specified, hvtiRtemplates:::.hm_model_start(env$phases)[env$theta_names])
  # One such event is enough.
  data <- hazard_data()
  data$iv_dead[which(data$dead == 1)[1]] <- 0
  expect_warning(env <- hz_fit_run("start-curve-read", data = data), "zero value")
  expect_null(env$start_reading)
})

test_that("the reading's table shows the start the fits use, neutral values marked (#843)", {
  skip_on_cran()
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  # A constant hazard: the curve shows no early phase, and hz's default phases declare one.
  data <- hazard_data()
  s <- sim_cumhaz(nrow(data), function(t) 0.1 * t, seed = 843, cmax = 10)
  data$iv_dead <- s$time
  data$dead <- s$event
  env <- hz_fit_run("start-curve-read", data = data)
  expect_identical(env$start_reading$shape, "no_early")
  expect_true(any(grepl("no early phase", env$.warnings)))
  withr::local_pdf(NULL)
  # The chunk's value is the table; evaluated here, as knitr would print it.
  code <- lm_chunk(readLines(hazard_template("hz"), warn = FALSE), "tbl-start-reading")
  out <- paste(utils::capture.output(print(eval(parse(text = code), envir = env))), collapse = "\n")
  # The early rate the fits start from is 0.1, shown as such, not as the reading's NA.
  expect_match(out, "MUE +\\| *0\\.1 +\\| *neutral")
  expect_no_match(out, "NA")
  expect_no_match(out, "ETA = 2")
  expect_equal(exp(env$theta0_specified[["early.log_mu"]]), 0.1)
})

test_that("with no early phase, the figure draws one line through the origin and no knot (#843)", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.4.1")
  skip_if_not_installed("hvtiPlotR")
  # The re-review's case: constant hazard, seed 833. The two-segment fit put its
  # break at 63.6 of about 95, drawn as the early rise's knot, and labeled the
  # through-origin slope 0.0105 on a drawn segment of 0.0091.
  s <- sim_cumhaz(800, function(t) 0.01 * t, seed = 833)
  env <- new.env(parent = globalenv())
  env$start_reading <- hvtiRtemplates:::.hz_cumhaz_starts(s$time, s$event)
  env$.time_lab <- "Months"
  expect_identical(env$start_reading$shape, "no_early")
  withr::local_pdf(NULL)
  code <- lm_chunk(readLines(hazard_template("hz"), warn = FALSE), "fig-start-curve")
  utils::capture.output(eval(parse(text = code), envir = env))
  slope <- env$start_reading$values[["slope"]]
  expect_equal(env$.grid$edge, slope * env$.grid$time)
  geoms <- vapply(env$.fig$layers, function(l) class(l$geom)[[1L]], "")
  expect_false("GeomPoint" %in% geoms)
  labels <- unname(unlist(lapply(env$.fig$layers, function(l) l$aes_params$label)))
  expect_identical(labels, paste("slope", signif(slope, 3)))
})
