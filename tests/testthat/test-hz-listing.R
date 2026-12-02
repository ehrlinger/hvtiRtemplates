# The tables a PROC HAZARD listing printed after its estimates, which hz now
# reproduces: the Parameter Estimate Summary on SAS's fitting scale, and the
# asymptotic covariance and correlation matrices on the same scale.

test_that("hz prints the free parameters, covariance and correlation on PROC HAZARD's scale", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  env <- hz_fit_run("noconserve")
  utils::capture.output(suppressWarnings(hazard_run(
    "hz", c("tbl-conservation-binding", "edit-estimates", "tbl-estimates", "estimates-warning", "tbl-estimates-theta",
            "tbl-covariance", "tbl-correlation"),
    env
  )))
  th <- env$theta_sas
  vv <- env$V
  cf <- env$cf
  free <- names(cf)[is.finite(diag(vv))]
  # One row per FREE parameter: a held one has no standard error and is not estimated.
  expect_identical(th$parameter, free)
  expect_true(all(is.finite(th$se) & th$se > 0))
  expect_equal(th$p, 2 * stats::pnorm(-abs(th$estimate / th$se)))
  # A log-scale parameter is reported as fitted; nu, m and eta move to ln(|x|), and
  # their standard errors by the Jacobian, as PROC HAZARD's E3, E4 and L4 are.
  for (i in seq_along(free)) {
    par <- sub("^[^.]*\\.", "", free[[i]])
    if (par %in% c("nu", "m", "eta")) {
      expect_equal(th$estimate[[i]], log(abs(cf[[free[[i]]]])))
      expect_equal(th$se[[i]], sqrt(vv[free[[i]], free[[i]]]) / abs(cf[[free[[i]]]]))
    } else {
      expect_equal(th$estimate[[i]], unname(cf[[free[[i]]]]))
    }
  }
  expect_true("E0" %in% th$sas)
  # The matrices: the covariance carries the table's variances, the correlation is its scaling.
  expect_equal(unname(diag(env$V_sas)), th$se^2)
  expect_equal(unname(env$R_sas), unname(stats::cov2cor(env$V_sas)))
  expect_equal(unname(diag(env$R_sas)), rep(1, length(free)))
  expect_true(isSymmetric(unname(env$V_sas)))
})

test_that("hz prints the nomogram at each horizon within follow-up, with limits that bracket it", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  env <- hz_fit_run("noconserve")
  max_t <- max(env$d[[env$TIME]])
  env$HORIZONS <- c(30 / 365.2425, 1, max_t / 2, max_t + 1)
  utils::capture.output(suppressWarnings(hazard_run("hz", c("edit-estimates", "tbl-nomogram", "nomogram-note"), env)))
  nm <- env$nomogram
  # The horizon past the last follow-up is left out, and the note names it.
  expect_identical(nm$time, c(30 / 365.2425, 1, max_t / 2))
  expect_identical(env$.dropped, max_t + 1)
  expect_equal(nm$survival_pct, 100 * unname(predict(env$fit_det, newdata = data.frame(time = nm$time),
                                                     type = "survival")))
  expect_true(all(diff(nm$survival_pct) < 0))
  expect_true(all(nm$surv_lower <= nm$survival_pct & nm$survival_pct <= nm$surv_upper))
  expect_true(all(nm$haz_lower <= nm$hazard_pct & nm$hazard_pct <= nm$haz_upper))
  expect_true(file.exists(env$set_path("documents", "tbl-nomogram.rds")))
})

test_that("hz says so, rather than stopping, when the Hessian gives no standard errors", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  env <- hz_fit_run("noconserve")
  utils::capture.output(suppressWarnings(hazard_run("hz", "edit-estimates", env)))
  # As a degenerate fit leaves them: vcov() a scalar NA, not a matrix.
  env$se_available <- FALSE
  env$V <- NA
  utils::capture.output(hazard_run("hz", c("tbl-estimates-theta", "tbl-covariance", "tbl-correlation", "tbl-nomogram"),
                                   env))
  expect_identical(nrow(env$theta_sas), 0L)
  # The nomogram keeps its estimates and has no limits to give.
  expect_true(all(is.finite(env$nomogram$survival_pct)))
  expect_true(all(is.na(env$nomogram$surv_lower)))
  expect_identical(dim(env$V_sas), c(0L, 0L))
  expect_identical(dim(env$R_sas), c(0L, 0L))
})

test_that("hz gives an empty nomogram and a note, rather than stopping, when no horizon remains (#696 review)", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  env <- hz_fit_run("noconserve")
  utils::capture.output(suppressWarnings(hazard_run("hz", "edit-estimates", env)))
  max_t <- max(env$d[[env$TIME]])
  for (se in c(TRUE, FALSE)) {
    env$se_available <- se
    for (h in list(NULL, max_t + 1:2)) {
      env$HORIZONS <- h
      # Each pass records tbl-nomogram again, as one render never does.
      run_state <- hvtiRtemplates:::.run_state
      run_state$exhibits <- NULL
      out <- utils::capture.output(hazard_run("hz", c("tbl-nomogram", "nomogram-note"), env))
      expect_identical(nrow(env$nomogram), 0L)
      expect_true(any(grepl("No horizon to report", out, fixed = TRUE)))
    }
  }
})

test_that("hz labels its figures in the unit ONE_DAY names, not always years (#696 review)", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  env <- hz_fit_run("tbl-data")
  # The default horizons are 30 days, 3 and 6 months and whole years, in TIME's unit.
  expect_equal(env$HORIZONS, c(30 / 365.2425, 0.25, 0.5, 1:10))
  labels <- list(c(1 / 365.2425, "Years", "%/year"), c(12 / 365.2425, "Months", "%/month"), c(1, "Days", "%/day"),
                 c(7, "Time", "% per unit of time"))
  for (l in labels) {
    env$ONE_DAY <- as.numeric(l[[1L]])
    utils::capture.output(suppressWarnings(hazard_run("hz", "tbl-cohort", env)))
    expect_identical(c(env$.time_lab, env$.rate_lab), l[2:3])
  }
})
