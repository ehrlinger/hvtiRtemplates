# hz's Shape C start (#832): MUE, THALF and the later slope read off the
# Nelson-Aalen cumulative hazard, as the PROC HAZARD "Systematic Method of
# Proceedure" reads them by eye with a straight edge.

# Event times drawn from a cumulative hazard `cum_haz` by inversion, censored uniformly
# on (0, 120). A fixed seed, so each case is the same draw every run.
sim_cumhaz <- function(n, cum_haz, seed) {
  withr::local_seed(seed)
  u <- stats::runif(n)
  t <- vapply(u, function(x) stats::uniroot(function(t) cum_haz(t) + log(x), c(0, 1e6))$root, numeric(1L))
  cens <- stats::runif(n, 0, 120)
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
  expect_gt(r$values[["MUL_rising"]], 0)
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
  r <- list(shape = "two", values = c(MUE = 0.2, THALF = 0.1, slope = 0.0005, MUL_rising = NA))
  early <- TemporalHazard::hzr_phase("cdf", t_half = 1, nu = 1, m = 1)
  const <- list(early = early, constant = TemporalHazard::hzr_phase("constant"))
  g3 <- TemporalHazard::hzr_phase("g3", tau = 1, gamma = 1, alpha = 1, eta = 1, fixed = c("tau", "gamma", "alpha"))
  late <- list(early = early, late = g3)
  expect_identical(hvtiRtemplates:::.hz_curve_theta(r, const), list(MUE = 0.2, THALF = 0.1, MUC = 0.0005))
  # With no constant phase, the slope seeds the late phase, linear at eta = 1.
  expect_identical(hvtiRtemplates:::.hz_curve_theta(r, late), list(MUE = 0.2, THALF = 0.1, MUL = 0.0005))
  # A rising reading seeds a late phase from its own estimate, and the constant phase from the slope.
  rr <- list(shape = "rising", values = c(MUE = 0.1, THALF = 0.2, slope = 0.002, MUL_rising = 1e-6))
  three <- c(const, list(late = TemporalHazard::hzr_phase("g3", tau = 1, gamma = 1, alpha = 1, eta = 2, fixed = "shapes")))
  expect_identical(hvtiRtemplates:::.hz_curve_theta(rr, three), list(MUE = 0.1, THALF = 0.2, MUC = 0.002, MUL = 1e-6))
  # No early phase in the curve: refused while the model has one, read as the later rate when it has not.
  ne <- list(shape = "no_early", values = c(MUE = NA, THALF = NA, slope = 0.01, MUL_rising = NA))
  # With an early phase in the model it warns and seeds that phase at hazard()'s neutral rate, not hz_theta()'s 1.
  expect_warning(args <- hvtiRtemplates:::.hz_curve_theta(ne, const), "no early phase")
  expect_identical(args, list(MUE = 0.1, MUC = 0.01))
  expect_identical(hvtiRtemplates:::.hz_curve_theta(ne, const["constant"]), list(MUC = 0.01))
  # Two phases of one kind need their values named by phase, which the reading cannot choose.
  two_early <- c(const, list(early2 = early))
  expect_error(hvtiRtemplates:::.hz_curve_theta(r, two_early), "more than one")
  # It goes through hz_theta() as written.
  th <- do.call(hvtiRtemplates::hz_theta, c(list(const), hvtiRtemplates:::.hz_curve_theta(r, const)))
  expect_equal(exp(th[["early.log_mu"]]), 0.2)
  expect_equal(exp(th[["constant.log_mu"]]), 0.0005)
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
  env <- hz_fit_run("start-curve-read", choices = list(WEIGHT = "dead"))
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
