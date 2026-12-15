# theta0 <- NULL in hz's study choices lets hazard() choose the start, as a study
# job did by deleting `theta = theta0` from fit-deterministic (measured
# 2026-12-14). The job writes that start out, so every fit below it starts there
# and the report records what was used.

test_that("the start hz writes for theta0 <- NULL is the one hazard() builds given no theta", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.4.1")
  d <- hazard_data()
  phases <- list(
    early = TemporalHazard::hzr_phase("cdf", t_half = 0.5, nu = 1, m = 1, fixed = c("nu", "m")),
    late  = TemporalHazard::hzr_phase("g3", tau = 1, gamma = 1, alpha = 1, eta = 1,
                                      fixed = c("tau", "gamma", "alpha"))
  )
  start <- hvtiRtemplates:::.hm_model_start(phases)[TemporalHazard::hzr_theta_names(phases)]
  # The start itself, as hazard() assembles it given no theta. Two starts in one
  # basin converge to the same estimates, so the fits below alone would not see a
  # change to TemporalHazard's default rate.
  own <- unlist(lapply(phases, TemporalHazard:::.hzr_phase_start), use.names = FALSE)
  expect_equal(unname(start), own)
  fit <- function(theta) {
    suppressWarnings(TemporalHazard::hazard(survival::Surv(iv_dead, dead) ~ 1, data = d, dist = "multiphase",
                                            phases = phases, theta = theta, fit = TRUE,
                                            control = list(conserve = TRUE, n_starts = 1, maxit = 2000)))
  }
  expect_equal(stats::coef(fit(start)), stats::coef(fit(NULL)), tolerance = 1e-8)
})

test_that("hz renders with theta0 <- NULL, starting every fit from hazard()'s own start", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.4.1")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  env <- hz_fit_run("fit-deterministic", choices = list(theta0 = NULL))
  expect_identical(names(env$theta0), env$theta_names)
  expect_equal(env$theta0_specified,
               hvtiRtemplates:::.hm_model_start(env$phases)[env$theta_names])
  expect_true(all(is.finite(stats::coef(env$fit_det))))
})

test_that("theta0 <- NULL starts two phases of one type, each from its own declared shapes", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.4.1")
  phases <- list(
    early  = TemporalHazard::hzr_phase("cdf", t_half = 0.5, nu = 1, m = 1),
    early2 = TemporalHazard::hzr_phase("cdf", t_half = 3, nu = 2, m = 0, fixed = "m"),
    late   = TemporalHazard::hzr_phase("g3", tau = 1, gamma = 1, alpha = 1, eta = 1,
                                       fixed = c("tau", "gamma", "alpha"))
  )
  start <- hvtiRtemplates:::.hm_model_start(phases)[TemporalHazard::hzr_theta_names(phases)]
  own <- unlist(lapply(phases, TemporalHazard:::.hzr_phase_start), use.names = FALSE)
  expect_false(anyNA(start))
  expect_equal(unname(start), own)
})
