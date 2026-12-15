# hz's parameter tables in PROC HAZARD's listing layout, checked against the
# listing of a two-phase fit: early THALF 0.2036443, NU -1.17484, M 0 held;
# late TAU, GAMMA and ALPHA held at 1 and ETA 1.24195; MUE 0.4770889, MUL 0.1040021.

listing_phases <- function() {
  list(
    early = TemporalHazard::hzr_phase("cdf", t_half = 0.2036443, nu = -1.17484, m = 0, fixed = "m"),
    late  = TemporalHazard::hzr_phase("g3", tau = 1, gamma = 1, alpha = 1, eta = 1.24195,
                                      fixed = c("tau", "gamma", "alpha"))
  )
}

test_that("hz_theta() builds theta0 from SAS names on the natural scale", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.3.2")
  phases <- listing_phases()
  th <- hvtiRtemplates::hz_theta(phases, MUE = 0.4770889, mul = 0.1040021, ETA = 1.3)
  expect_identical(names(th), TemporalHazard::hzr_theta_names(phases))
  expect_equal(unname(th[c("early.log_mu", "early.log_t_half", "early.nu", "early.m")]),
               c(log(0.4770889), log(0.2036443), -1.17484, 0))
  # A named value wins; a shape not named takes its phase's value, a rate 1.
  expect_equal(unname(th[c("late.log_mu", "late.log_tau", "late.gamma", "late.alpha", "late.eta")]),
               c(log(0.1040021), 0, 1, 1, 1.3))
  expect_equal(unname(hvtiRtemplates::hz_theta(phases)[["early.log_mu"]]), 0)

  expect_error(hvtiRtemplates::hz_theta(phases, MUC = 0.01), "No parameter of these phases is named MUC")
  expect_error(hvtiRtemplates::hz_theta(phases, THALF = 0), "must be above zero: THALF = 0")
  expect_error(hvtiRtemplates::hz_theta(phases, 0.2), "must be named")
  expect_error(hvtiRtemplates::hz_theta(phases, NU = 1, nu = 2), "given twice: NU")
  expect_error(hvtiRtemplates::hz_theta(phases, NU = NA_real_), "one finite number: NU")
  expect_error(hvtiRtemplates::hz_theta(unname(phases)), "must be a named list")
})

# Two phases of one type (two early phases, as a 3- or 4-phase model has) are
# read by their type, not their name; a value in more than one is named with its
# phase, NAME.phase, and the bare name stays for a value only one phase has.
repeated_phases <- function() {
  list(
    early  = TemporalHazard::hzr_phase("cdf", t_half = 0.1, nu = 1, m = 1),
    early2 = TemporalHazard::hzr_phase("cdf", t_half = 3, nu = 2, m = 0, fixed = "m"),
    constant = TemporalHazard::hzr_phase("constant"),
    late   = TemporalHazard::hzr_phase("g3", tau = 1, gamma = 1, alpha = 1, eta = 1,
                                       fixed = c("tau", "gamma", "alpha"))
  )
}

test_that("hz_theta() reads two phases of one type, each value named with its phase", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.3.2")
  phases <- repeated_phases()
  th <- hvtiRtemplates::hz_theta(phases, MUE.early = 0.04, THALF.early = 0.08, MUE.early2 = 0.002,
                                 thalf.EARLY2 = 4, MUC = 0.01, MUL = 0.003)
  expect_identical(names(th), TemporalHazard::hzr_theta_names(phases))
  expect_equal(unname(th[c("early.log_mu", "early.log_t_half", "early.nu", "early.m")]),
               c(log(0.04), log(0.08), 1, 1))
  expect_equal(unname(th[c("early2.log_mu", "early2.log_t_half", "early2.nu", "early2.m")]),
               c(log(0.002), log(4), 2, 0))
  expect_equal(unname(th[c("constant.log_mu", "late.log_mu")]), log(c(0.01, 0.003)))

  # A bare name two phases share says which names to use instead.
  expect_error(hvtiRtemplates::hz_theta(phases, THALF = 0.08), "THALF.early or THALF.early2")
  # A value named with its phase where only one phase has it is still fine, and
  # the same value named both ways is given twice.
  expect_equal(hvtiRtemplates::hz_theta(phases, MUL.late = 0.003)[["late.log_mu"]], log(0.003))
  expect_error(hvtiRtemplates::hz_theta(phases, MUL = 0.003, MUL.late = 0.004), "given twice: MUL")
  expect_error(hvtiRtemplates::hz_theta(phases, MUC.early = 1), "No parameter of these phases is named MUC.EARLY")
})

test_that("the listing tables and the refit's theta0 line read two phases of one type", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.3.2")
  phases <- repeated_phases()
  theta <- hvtiRtemplates::hz_theta(phases, MUE.early = 0.04, MUE.early2 = 0.002, MUC = 0.01, MUL = 0.003)
  spec <- hvtiRtemplates:::.hz_model_spec(phases, theta, theta)
  expect_identical(unique(spec$phase), names(phases))
  expect_equal(spec$used[spec$phase == "early2" & spec$parameter == "THALF"], 3)
  shown <- hvtiRtemplates:::.hz_model_spec_display(spec)
  expect_true(all(c("Early:", "early2:", "Constant:", "Late:") %in% shown$Phase))

  fit <- structure(list(coefficients = theta, fit = list(phases = phases)), class = "fake_fit")
  line <- hvtiRtemplates:::.hz_theta_call(fit, phases)
  expect_match(line, "THALF.early = 0.1, NU.early = 1, M.early = 1, MUE.early = 0.04, THALF.early2 = 3", fixed = TRUE)
  expect_match(line, "MUC = 0.01, ETA = 1, MUL = 0.003)", fixed = TRUE)
  env <- new.env()
  env$phases <- phases
  eval(parse(text = line), envir = env)
  expect_equal(env$theta0, theta, tolerance = 1e-6)

  start <- hvtiRtemplates:::.hm_model_start(phases)
  expect_setequal(names(start), TemporalHazard::hzr_theta_names(phases))
})

test_that("hz_theta() is exported, and .hz_theta, which older hz jobs call through :::, is the same function", {
  expect_true("hz_theta" %in% getNamespaceExports("hvtiRtemplates"))
  expect_identical(hvtiRtemplates:::.hz_theta, hvtiRtemplates::hz_theta)
})

test_that(".hz_rho() gives the RHO a listing prints beneath THALF", {
  expect_equal(hvtiRtemplates:::.hz_rho(0.2036443, -1.17484, 0), 0.3132398, tolerance = 1e-6)
  # At M = 1 RHO is THALF, as avc-forward-wald.lst prints it.
  expect_equal(hvtiRtemplates:::.hz_rho(0.1512095, 1.438652, 1), 0.1512095)
  expect_true(is.na(hvtiRtemplates:::.hz_rho(1, 1, -1)))
})

test_that(".sas_number() and .sas_p() print as the listing does", {
  expect_identical(hvtiRtemplates:::.sas_number(c(0.2036443, -1.17484, 0, 1, 1.24195, -0.740056, NA)),
                   c("0.2036443", "-1.17484", "0", "1", "1.24195", "-0.740056", ""))
  expect_true(all(nchar(hvtiRtemplates:::.sas_number(c(0.0005436977, -123456.789, 1e-12))) <= 9))
  expect_identical(hvtiRtemplates:::.sas_p(c(0.01843, 0.52671, 3e-6, NA)), c("0.0184", "0.5267", "<.0001", ""))
})

test_that("the Model Specifications table has the listing's rows, theta names and starts", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.3.2")
  phases <- listing_phases()
  used <- hvtiRtemplates::hz_theta(phases, MUE = 0.4770889, MUL = 0.1040021)
  specified <- used
  specified[["late.log_tau"]] <- log(2)
  spec <- hvtiRtemplates:::.hz_model_spec(phases, specified, used)
  expect_identical(spec$parameter,
                   c("DELTA", "THALF", "RHO", "NU", "M", "MUE", "TAU", "GAMMA", "ALPHA", "ETA", "MUL"))
  expect_identical(spec$theta, c("E1", "E2 = Ln(Thalf)", "", "E3 = Ln(|Nu|)", "E4", "E0 = Ln(muE)",
                                 "L1", "L2", "L3", "L4 = Ln(Eta)", "L0 = Ln(muL)"))
  expect_identical(spec$estimated, c(FALSE, TRUE, NA, TRUE, FALSE, TRUE, FALSE, FALSE, FALSE, TRUE, TRUE))
  # The listing's Starting Value column, to its printed digits.
  starts <- spec$start[!is.na(spec$start)]
  expect_equal(starts, c(-1.59138, 0.161132, -0.740056, 0.2166827, -2.26335), tolerance = 1e-5)
  expect_equal(spec$used[spec$parameter == "RHO"], 0.3132398, tolerance = 1e-6)

  shown <- hvtiRtemplates:::.hz_model_spec_display(spec)
  expect_identical(shown$Phase, c("Early:", "", "", "", "", "", "Late:", "", "", "", ""))
  expect_identical(shown$Parameter[3], "(RHO")
  expect_identical(shown$Used[3], "0.3132398)")
  # Only TAU was specified other than as used.
  expect_identical(grep("\\*$", shown$Used), 7L)
  expect_identical(shown$`Starting Value`[shown$Parameter == "THALF"], "-1.59138")
})

test_that("the Model Specifications table marks the conserved rate # and a rescaled one *", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.3.2")
  phases <- listing_phases()
  specified <- hvtiRtemplates::hz_theta(phases, MUE = 0.4770889, MUL = 0.1040021)
  # Conservation of Events scales every rate by one factor before the fit starts.
  used <- specified
  used[c("early.log_mu", "late.log_mu")] <- used[c("early.log_mu", "late.log_mu")] + log(0.75)
  spec <- hvtiRtemplates:::.hz_model_spec(phases, specified, used, conserved = "late")
  expect_identical(spec$closed_form, spec$parameter == "MUL")
  shown <- hvtiRtemplates:::.hz_model_spec_display(spec)
  # `#` goes in Estimated?, on the conserved rate only, as PROC HAZARD prints it.
  expect_identical(shown$`Estimated?`[shown$Parameter == "MUL"], "Yes #")
  expect_identical(shown$`Estimated?`[shown$Parameter == "MUE"], "Yes")
  expect_identical(grep("#", shown$`Estimated?`), which(shown$Parameter == "MUL"))
  # Both rates moved, so both carry `*`; nothing else did.
  expect_identical(shown$Parameter[grepl("\\*$", shown$Used)], c("MUE", "MUL"))
  expect_equal(spec$used[spec$parameter == "MUL"], 0.1040021 * 0.75)
  # Without a conserved phase nothing is marked `#`.
  plain <- hvtiRtemplates:::.hz_model_spec_display(hvtiRtemplates:::.hz_model_spec(phases, specified, used))
  expect_false(any(grepl("#", plain$`Estimated?`)))
})

test_that("hz's Model Specifications reads Fit 1's start and conserved phase from the fit", {
  skip_on_cran()
  skip_if_not_installed("numDeriv")
  skip_if_not_installed("TemporalHazard", minimum_version = "1.4.1")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  env <- hz_fit_run("fit-deterministic")
  utils::capture.output(suppressWarnings(hazard_run("hz", "tbl-model-spec", env)))
  info <- TemporalHazard::hzr_conserve_info(env$fit_det)
  # Guard: Fit 1 conserves, so there is a record for the table to read.
  expect_false(is.null(info))
  # The caption carries the `#` legend because a rate is conserved.
  expect_match(env$.spec_cap, "# This MU parameter is estimated in closed form.", fixed = TRUE)
  spec <- env$model_spec
  shown <- hvtiRtemplates:::.hz_model_spec_display(spec)
  mu_rows <- spec$theta != "" & grepl("0 = Ln\\(mu", spec$theta)
  # The conserved phase's rate, and only it, is `Yes #`.
  expect_identical(spec$phase[spec$closed_form], info$fixmu_phase)
  expect_identical(shown$`Estimated?`[spec$closed_form], "Yes #")
  # Used is the recorded start, not theta0: every rate was scaled, so each carries `*`.
  expect_equal(spec$used[mu_rows], exp(unname(info$theta_start_used[paste0(spec$phase[mu_rows], ".log_mu")])))
  expect_true(all(grepl("\\*$", shown$Used[mu_rows])))
})

test_that("the Estimates for Model Parameters table reads values and Fixed? from the fit", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.3.2")
  phases <- listing_phases()
  fit <- structure(list(coefficients = hvtiRtemplates::hz_theta(phases, MUE = 0.4770884, MUL = 0.1040015),
                        fit = list(phases = phases)), class = "fake_fit")
  est <- hvtiRtemplates:::.hz_estimates(fit)
  expect_identical(est$parameter,
                   c("DELTA", "THALF", "RHO", "NU", "M", "MUE", "TAU", "GAMMA", "ALPHA", "ETA", "MUL"))
  expect_identical(est$fixed, c("Yes", "No", "", "No", "Yes", "", "Yes", "Yes", "Yes", "No", ""))
  expect_equal(est$estimate, c(0, 0.2036443, 0.3132398, -1.17484, 0, 0.4770884, 1, 1, 1, 1.24195, 0.1040015),
               tolerance = 1e-6)
  shown <- hvtiRtemplates:::.hz_estimates_display(est)
  expect_identical(shown$Estimate[shown$Parameter == "(RHO"], "0.3132398)")
})

test_that("the Parameter Estimate Summary lists each phase's shapes before its rate", {
  theta_sas <- data.frame(parameter = c("early.log_mu", "early.log_t_half", "early.nu", "late.log_mu", "late.eta"),
                          sas = c("E0", "E2", "E3", "L0", "L4"),
                          estimate = c(-0.740054, -1.59138, 0.161132, -2.26335, 0.2166826),
                          se = c(0.4546181, 0.6750664, 0.254558, 1.043579, 0.3596807))
  theta_sas$z <- theta_sas$estimate / theta_sas$se
  theta_sas$p <- 2 * stats::pnorm(-abs(theta_sas$z))
  shown <- hvtiRtemplates:::.hz_summary_display(theta_sas)
  expect_identical(shown$Parameter, c("E2", "E3", "E0", "L4", "L0"))
  expect_identical(shown$Phase, c("Early:", "", "", "Late:", ""))
  # The listing's Z and Prob>|Z| for these rows.
  expect_identical(shown$Z, c("-2.357", "0.633", "-1.628", "0.602", "-2.169"))
  expect_identical(shown$`Prob>|Z|`, c("0.0184", "0.5267", "0.1036", "0.5469", "0.0301"))
})

test_that("the refit's theta0 line names each rate and free shape, and rebuilds the same theta", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.3.2")
  phases <- listing_phases()
  theta <- hvtiRtemplates::hz_theta(phases, MUE = 0.4770884, MUL = 0.1040015)
  fit <- structure(list(coefficients = theta, fit = list(phases = phases)), class = "fake_fit")
  line <- hvtiRtemplates:::.hz_theta_call(fit, phases)
  expect_identical(line, paste0("theta0 <- hvtiRtemplates::hz_theta(phases, THALF = 0.2036443, NU = -1.17484, ",
                                "MUE = 0.4770884, ETA = 1.24195, MUL = 0.1040015)"))
  # Pasted back, it gives the theta it was read from.
  env <- new.env()
  env$phases <- phases
  eval(parse(text = line), envir = env)
  expect_equal(env$theta0, theta, tolerance = 1e-6)
})

test_that(".hz_sas_names() reads theta names as the listing names them", {
  expect_identical(hvtiRtemplates:::.hz_sas_names(c("early.log_t_half", "constant.log_mu", "late.eta", "other.x")),
                   c("THALF", "MUC", "ETA", "other.x"))
})

test_that("time-unit-check reads ONE_DAY as TIME units per day", {
  # Review of #774: the span was multiplied by ONE_DAY, so 365 days read as 133,313 years.
  check <- function(t_max, one_day) {
    env <- new.env()
    env$.t <- c(0.5, t_max)
    env$ONE_DAY <- one_day
    env$TIME <- "iv_dead"
    env$.unit <- character(0)
    out <- utils::capture.output(hazard_run("hz", "time-unit-check", env))
    list(years = env$.span_years, warned = any(grepl("Is ONE_DAY in TIME's unit?", out, fixed = TRUE)))
  }
  years <- check(10, 1 / 365.2425)
  months <- check(120, 12 / 365.2425)
  days <- check(10 * 365.2425, 1)
  expect_equal(c(years$years, months$years, days$years), c(10, 10, 10))
  expect_false(years$warned || months$warned || days$warned)
  # Times in days with ONE_DAY left in years: 3,652 "years". Times in years with ONE_DAY in days: 3 days.
  expect_true(check(10 * 365.2425, 1 / 365.2425)$warned)
  expect_true(check(3, 1)$warned)
})

test_that(".hm_summary_display prints hm's estimates in the listing's layout, labels only where the data has them", {
  ts <- data.frame(phase = c("early", "early", "late"), parameter = c("E0", "age", "L0"), label = c("", "Age", ""),
                   scale = c("ln(mu)", "coefficient", "ln(mu)"), estimate = c(-3.2, 0.031, -5.1),
                   se = c(0.21, 0.004, 0.3))
  ts$z <- ts$estimate / ts$se
  ts$p <- 2 * stats::pnorm(-abs(ts$z))
  shown <- hvtiRtemplates:::.hm_summary_display(ts)
  expect_identical(shown$Phase, c("Early:", "", "Late:"))
  expect_identical(shown$Label, c("", "Age", ""))
  expect_identical(shown$`Prob>|Z|`, c("<.0001", "<.0001", "<.0001"))
  expect_identical(shown$Estimate, c("-3.2", "0.031", "-5.1"))
  ts$label <- ""
  expect_false("Label" %in% names(hvtiRtemplates:::.hm_summary_display(ts)))
  ts$phase <- c("one", "one", "two")
  expect_identical(hvtiRtemplates:::.hm_summary_display(ts)$Phase, c("one:", "", "two:"))
})

test_that(".hm_model_start assembles the start hazard() builds when given no theta", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.3.2")
  phases <- list(early = TemporalHazard::hzr_phase("cdf", t_half = 0.4, nu = 1.5, m = 0),
                 late = TemporalHazard::hzr_phase("g3", tau = 1, gamma = 2, alpha = 1, eta = 0.7))
  start <- hvtiRtemplates:::.hm_model_start(phases)
  expect_equal(start[["early.log_mu"]], log(0.1))
  expect_equal(start[["early.log_t_half"]], log(0.4))
  expect_equal(start[["early.nu"]], 1.5)
  expect_equal(start[["late.log_tau"]], 0)
  expect_equal(start[["late.gamma"]], 2)
  expect_equal(hvtiRtemplates:::.hm_model_start(phases, mu_start = 0.03)[["late.log_mu"]], log(0.03))
})

test_that("the SAS letters, labels and names follow the phase's type, not its name", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.3.2")
  phases <- repeated_phases()
  expect_identical(hvtiRtemplates:::.hz_sas_letters(phases),
                   c(early = "E", early2 = "E", constant = "C", late = "L"))
  # A cdf phase named late is an early phase: E letters, and labeled by its name.
  odd <- list(late = TemporalHazard::hzr_phase("cdf", t_half = 0.1, nu = 1, m = 1))
  expect_identical(hvtiRtemplates:::.hz_sas_letters(odd), c(late = "E"))
  theta <- hvtiRtemplates::hz_theta(odd, MUE = 0.04)
  shown <- hvtiRtemplates:::.hz_model_spec_display(hvtiRtemplates:::.hz_model_spec(odd, theta, theta))
  expect_identical(shown$Phase[[1]], "late:")
  # Names for the alternative-model check, suffixed where two phases share them.
  expect_identical(hvtiRtemplates:::.hz_sas_names(c("early.log_t_half", "early2.log_t_half", "late.eta"), phases),
                   c("THALF.early", "THALF.early2", "ETA"))
})

test_that("the Parameter Estimate Summary keeps each phase's block together, in E, C, L order", {
  th <- data.frame(parameter = c("early.log_mu", "early.log_t_half", "late.log_mu", "early2.log_mu",
                                 "early2.log_t_half", "constant.log_mu"),
                   sas = c("E0", "E2", "L0", "E0", "E2", "C0"),
                   estimate = 1:6, se = 1, z = 1, p = 0.5)
  shown <- hvtiRtemplates:::.hz_summary_display(th)
  expect_identical(shown$Phase, c("Early:", "", "early2:", "", "Constant:", "Late:"))
  expect_identical(shown$Estimate, c("2", "1", "5", "4", "6", "3"))
  # hm's summary labels by type when given the phases' kinds.
  hm <- data.frame(phase = c("late", "late"), parameter = c("E2", "E0"), label = "", estimate = 1, se = 1,
                   z = 1, p = 0.5)
  expect_identical(hvtiRtemplates:::.hm_summary_display(hm, kind = c(late = "early"))$Phase, c("late:", ""))
  expect_identical(hvtiRtemplates:::.hm_summary_display(hm)$Phase, c("Late:", ""))
})

test_that("phase names that the theta names or the suffixes could not tell apart are refused", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.3.2")
  cdf <- TemporalHazard::hzr_phase("cdf", t_half = 0.1, nu = 1, m = 1)
  expect_error(hvtiRtemplates::hz_theta(list(early = cdf, early.2 = cdf)), "starting with a letter: early.2")
  expect_error(hvtiRtemplates::hz_theta(list(early = cdf, `early-2` = cdf)), "starting with a letter: early-2")
  expect_identical(names(hvtiRtemplates::hz_theta(list(early = cdf, early_2 = cdf)))[[5]], "early_2.log_mu")
  expect_error(hvtiRtemplates::hz_theta(list(early = cdf, EARLY = cdf)), "differ only in case cannot be told apart: early, EARLY")
})
