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
    hazard_run("hm", c("tbl-stages", "tbl-model-spec", "tbl-estimates", "tbl-estimates-theta", "tbl-model-estimates",
                       "tbl-covariance", "tbl-correlation"), env)
  ))
  fit <- env$reported
  # The covariate estimates: each phase's together, in the fit's order, the largest
  # hazard ratio per IQR first within a phase, whichever side of 1 it falls.
  est <- env$est
  expect_identical(unique(est$phase), unique(sub("[.].*$", "", est$parameter)))
  expect_false(is.unsorted(match(est$phase, unique(est$phase))))
  for (p in unique(est$phase)) {
    effect <- abs(log(est$hr_per_iqr[est$phase == p]))
    expect_false(is.unsorted(rev(effect[is.finite(effect)])), label = p)
  }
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
  # The summary prints in the listing's layout: the phase on its first row, the theta or column name.
  shown <- hvtiRtemplates:::.hm_summary_display(ts)
  expect_identical(shown$Phase, c("Early:", "", "Late:", "", ""))
  expect_identical(shown$Parameter, ts$parameter)
  expect_identical(names(shown)[c(1:2, ncol(shown))], c("Phase", "Parameter", "Prob>|Z|"))
  # Model Specifications: the fixture reports stage 1, so every shape is held at hz's estimate and each rate
  # is estimated. Stage 1 is given no theta: its shapes start at hz's estimates and its rates at
  # TemporalHazard's 0.1, so only the rates are starred.
  spec <- env$model_spec
  rate <- spec$parameter %in% c("MUE", "MUC", "MUL")
  shape <- !rate & !(spec$parameter %in% c("RHO", "DELTA"))
  expect_true(all(spec$estimated[rate]))
  expect_false(any(spec$estimated[shape]))
  expect_equal(spec$used[rate], rep(0.1, sum(rate)))
  expect_equal(spec$used[shape], spec$specified[shape])
  used <- hvtiRtemplates:::.hz_model_spec_display(spec)$Used
  expect_identical(grepl("*", used, fixed = TRUE), rate)
  # Each other path shows the theta it hands hazard(): stage 2 starts from stage 1, and the pool refits
  # each imputation from the pooled stage's own estimates.
  theta <- function(f) stats::setNames(f$fit$theta, names(coef(f)))
  spec_for <- function(reported) {
    env$reported <- reported
    utils::capture.output(hazard_run("hm", "tbl-model-spec", env))
    env$model_spec
  }
  mu <- function(spec, f) {
    list(spec$used[spec$parameter == "MUE"], exp(theta(f)[["early.log_mu"]]))
  }
  m <- mu(spec_for(env$stage2), env$stage1)
  expect_equal(m[[1]], m[[2]])
  for (stage in c("stage1", "stage2")) {
    pooled <- env[[stage]]
    pooled$fit$pooled <- list(m = 5L, stage = stage)
    m <- mu(spec_for(pooled), env[[stage]])
    expect_equal(m[[1]], m[[2]], label = stage)
  }
  env$reported <- fit
  # Estimates for Model Parameters: each rate on its natural scale, from the reported fit.
  me <- env$model_est
  expect_equal(me$estimate[me$parameter == "MUE"], exp(unname(coef(fit)[["early.log_mu"]])))
  expect_equal(me$estimate[me$parameter == "MUL"], exp(unname(coef(fit)[["late.log_mu"]])))
  expect_identical(me$fixed[me$parameter == "MUL"], "")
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

test_that("hm scores the variables left out of the final model, phase by phase, as a SAS %check does", {
  skip_on_cran()
  skip_concordance()
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  concordance_estate()
  env <- globalenv()
  utils::capture.output(suppressWarnings(hazard_run("hm", c("tbl-stages", "tbl-estimates", "tbl-not-in-model"), env)))
  nim <- env$not_in_model
  # CANDIDATES NULL offers every other numeric cohort column: not the patient identifier, nor the
  # text column `group`;
  # a variable already in a phase is not scored there.
  expect_identical(nim$variable[nim$phase == "early"], c("age", "male", "other"))
  expect_identical(nim$variable[nim$phase == "late"], c("male", "other"))
  # The scores are TemporalHazard's, on the model as reported.
  data <- cbind(env$fit_env$dd, env$d[c("male", "other")])
  direct <- TemporalHazard::hzr_score_candidates(env$reported, data = data,
                                                 scope = list(early = ~ age + male, late = ~ male))
  at <- match(paste(direct$phase, direct$variable), paste(nim$phase, nim$variable))
  expect_equal(nim$estimate[at], direct$estimate)
  expect_equal(nim$q_stat[at], direct$q_stat)
  expect_equal(nim$q_stat[at], direct$z_stat^2)

  # CANDIDATES narrows the screen, per phase.
  env$CANDIDATES <- list(late = c("male", "x1"))
  utils::capture.output(suppressWarnings(hazard_run("hm", "tbl-not-in-model", env)))
  expect_identical(paste(env$not_in_model$phase, env$not_in_model$variable), "late male")
  # A phase name that is misspelled, missing or repeated stops the job rather than drop its candidates.
  env$CANDIDATES <- list(eraly = "age")
  expect_error(hazard_run("hm", "tbl-not-in-model", env), "CANDIDATES names phases the hz fit does not have: eraly")
  env$CANDIDATES <- list("age")
  expect_error(hazard_run("hm", "tbl-not-in-model", env), "Name every CANDIDATES entry by its phase")
  env$CANDIDATES <- list(late = "age", late = "male")
  expect_error(hazard_run("hm", "tbl-not-in-model", env), "Name every CANDIDATES entry by its phase")
  env$CANDIDATES <- c(late = "age")
  expect_error(hazard_run("hm", "tbl-not-in-model", env), "Name every CANDIDATES entry by its phase")
  # A candidate the cohort does not have stops the job, naming it.
  env$CANDIDATES <- list(late = "lvef")
  expect_error(hazard_run("hm", "tbl-not-in-model", env), "CANDIDATES names columns the cohort does not have: lvef")
  # The patient identifier is never a candidate, named or not.
  env$CANDIDATES <- list(late = "ccfid")
  expect_error(hazard_run("hm", "tbl-not-in-model", env), "none of which is a candidate: ccfid")
  # A text column named there stops the job, naming it, rather than in TemporalHazard.
  env$CANDIDATES <- list(late = "group")
  expect_error(hazard_run("hm", "tbl-not-in-model", env), "not numbers, which cannot be scored: group")
  # Nothing left to score is a note, not an error.
  env$CANDIDATES <- list(early = "x1", late = c("x1", "age"))
  utils::capture.output(hazard_run("hm", "tbl-not-in-model", env))
  expect_identical(env$not_in_model$note, "No candidate is left out of the model in any phase.")
})
