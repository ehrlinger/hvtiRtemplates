# hm prints the final model's Parameter Estimate Summary, covariance and
# correlation as a SAS %final listing prints them.

test_that("hm prints its free parameters by phase on PROC HAZARD's scale, with covariance and correlation", {
  skip_on_cran()
  skip_concordance()
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  concordance_estate()
  env <- globalenv()
  utils::capture.output(suppressWarnings(
    hazard_run("hm", c("tbl-stages", "tbl-estimates", "tbl-estimates-theta", "tbl-covariance", "tbl-correlation"), env)
  ))
  fit <- env$reported
  ts <- env$theta_sas
  # Shapes held at hz are not estimated and are left out; each phase lists its 0 (mu) before its covariates.
  expect_identical(paste(ts$phase, ts$parameter), c("early E0", "early x1", "late L0", "late x1", "late age"))
  expect_identical(ts$scale, c("ln(mu)", "coefficient", "ln(mu)", "coefficient", "coefficient"))
  free <- paste(ts$phase, sub("^[EL]0$", "log_mu", ts$parameter), sep = ".")
  expect_setequal(free, names(coef(fit))[!as.logical(fit$fit$fixed_mask)])
  expect_equal(ts$estimate, unname(coef(fit)[free]))
  expect_equal(ts$se, unname(sqrt(diag(vcov(fit))[free])))
  expect_equal(ts$z, ts$estimate / ts$se)
  expect_true(all(ts$p > 0 & ts$p <= 1))
  # The matrices follow the table's order, labeled phase.parameter, and agree with its standard errors.
  lab <- paste(ts$phase, ts$parameter, sep = ".")
  expect_identical(dimnames(env$V_sas), list(lab, lab))
  expect_equal(unname(sqrt(diag(env$V_sas))), ts$se)
  expect_equal(env$R_sas, stats::cov2cor(env$V_sas))
  expect_equal(unname(diag(env$R_sas)), rep(1, nrow(ts)))
})

test_that("hm moves a free nu, m or eta onto SAS's ln(|x|) scale by the Jacobian", {
  skip_on_cran()
  skip_concordance()
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  concordance_estate()
  env <- globalenv()
  utils::capture.output(suppressWarnings(hazard_run("hm", c("tbl-stages", "tbl-estimates"), env)))
  # The fixture holds its shapes at hz; free the late eta in the record to drive the rescaling.
  fit <- env$reported
  at <- match("late.eta", names(coef(fit)))
  fit$fit$fixed_mask[at] <- FALSE
  v <- diag(abs(coef(fit)) * 0.01 + 0.01)
  dimnames(v) <- list(names(coef(fit)), names(coef(fit)))
  fit$fit$vcov <- v
  expect_equal(vcov(fit), v)
  env$reported <- fit
  env$se <- env$se_of(fit)
  utils::capture.output(hazard_run("hm", c("tbl-estimates-theta", "tbl-covariance"), env))
  row <- env$theta_sas[env$theta_sas$parameter == "L4", ]
  eta <- unname(coef(fit)[["late.eta"]])
  expect_identical(row$scale, "ln(|eta|)")
  expect_equal(row$estimate, log(abs(eta)))
  expect_equal(row$se, sqrt(v[at, at]) / abs(eta))
  expect_equal(env$V_sas["late.L4", "late.L4"], v[at, at] / eta^2)
  # L4 is listed before L0, as the listing does.
  late <- env$theta_sas$parameter[env$theta_sas$phase == "late"]
  expect_lt(match("L4", late), match("L0", late))
})
