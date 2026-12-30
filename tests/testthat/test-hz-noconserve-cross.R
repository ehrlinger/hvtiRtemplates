# hz's noconserve sensitivity refits each model from the other's estimates, so
# a gap between the conserved and unconserved fits reads as the constraint or as
# a second optimum, and never on the `converged` flag (TemporalHazard#754, #778,
# #787).

# TemporalHazard#778's reproduction: 400 rows, half the events interval-censored
# on wide intervals, as a Shape B response.
noconserve_778 <- function() {
  withr::local_seed(11)
  n <- 400
  early <- stats::rexp(n, 1.5)
  late <- stats::rexp(n, 0.08)
  t <- ifelse(stats::runif(n) < 0.3, early, late)
  cens <- stats::runif(n, 1, 12)
  obs <- pmin(t, cens)
  ev <- as.integer(t <= cens)
  iv <- which(ev == 1)[seq(1, sum(ev), by = 2)]
  lo <- obs
  hi <- ifelse(ev == 1, obs, NA)
  lo[iv] <- obs[iv] * 0.3
  hi[iv] <- obs[iv] * 2
  data.frame(lo = lo, hi = hi)
}

# Run hz's fits and the cross-start check on `resp`, outside a study: the chunks
# read only the response, the phases, the start and the helpers `guard` defines.
noconserve_cross_run <- function(resp, phases, theta0) {
  env <- new.env(parent = globalenv())
  env$resp <- resp
  env$surv_formula <- survival::Surv(lo, hi, type = "interval2") ~ 1
  env$wts <- NULL
  env$ews <- NULL
  env$.objective <- "likelihood"
  env$phases <- phases
  env$theta0 <- theta0
  # The free positions, as `edit-multistart` finds them: every one a phase does not hold.
  held <- unlist(lapply(names(phases), function(nm) paste0(nm, ".", c(phases[[nm]]$fixed, paste0("log_", phases[[nm]]$fixed)))))
  env$free <- !(TemporalHazard::hzr_theta_names(phases) %in% held)
  env$conservation <- data.frame(applied = TRUE)
  labels <- c("guard", "fit-deterministic", "noconserve", "noconserve-cross", "tbl-noconserve-cross")
  utils::capture.output(suppressWarnings(hazard_run("hz", labels, env)))  # nolint: object_usage_linter.
  env
}

noconserve_verdict <- function(env) {
  paste(utils::capture.output(hazard_run("hz", "noconserve-verdict", env)), collapse = "\n")  # nolint: object_usage_linter.
}

test_that("hz reads a gap on wide intervals as the constraint, past an unconserved fit that stalls (#778, #787)", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.3.2")
  withr::local_package("TemporalHazard")
  phases <- list(early = TemporalHazard::hzr_phase("cdf", t_half = 0.3, nu = 1, m = -0.5),
                 const = TemporalHazard::hzr_phase("constant"))
  env <- noconserve_cross_run(noconserve_778(), phases, c(log(1), log(0.3), 1, -0.5, log(0.1)))
  tab <- env$cross_table
  # The conserved fit sent to the unconserved estimates falls back to the conserved optimum ...
  expect_lt(abs(tab$logLik[[2L]] - tab$logLik[[1L]]), 0.01)
  # ... while the unconserved fits, each with the rise found from it, put the unconserved maximum more than one unit
  # above it. At 35caf00 TemporalHazard reaches that maximum from both starts. Builds before #787's fix, the 1.4.1
  # floor and the earlier 1.4.2 builds, stop short of it and report converged, and so can a later build where a restart
  # is refused; the rise makes up the difference. Either way the gap is the constraint.
  expect_true(all(tab$converged[3:4]))
  expect_gt(max(tab$logLik[3:4] + tab$rises[3:4]) - tab$logLik[[1L]], 1)
  out <- noconserve_verdict(env)
  expect_match(out, "The difference is the constraint", fixed = TRUE)
  expect_false(grepl("second optimum, not the constraint", out, fixed = TRUE))
  # The stall, as builds before #787's fix return it from this theta0: the unconserved fit from theta0 stops below the
  # conserved one, and the one from the conserved estimates stays there, both converged where the likelihood rises.
  x <- tab$logLik[[1L]]
  env$cross_table$logLik <- c(x, x, x - 0.5, x)
  env$cross_table$converged <- rep(TRUE, 4L)
  env$cross_table$rises[3:4] <- c(0.3, 1.2)
  out <- noconserve_verdict(env)
  expect_match(out, "The difference is the constraint", fixed = TRUE)
  expect_match(out, "reaches at least", fixed = TRUE)
  expect_match(out, "The unconserved fit from conserved estimates is not a maximum", fixed = TRUE)
  expect_match(out, "though it reports converged (TemporalHazard#787)", fixed = TRUE)
  expect_false(grepl("second optimum, not the constraint", out, fixed = TRUE))
  # Read on the converged flags and log-likelihoods alone, the stalled fit ties the conserved one and the gap
  # would read as no constraint at all. The rise is what decides it.
  env$cross_table$rises[3:4] <- 0
  expect_false(grepl("The difference is the constraint", noconserve_verdict(env), fixed = TRUE))
})

# Two optima, shaped like TemporalHazard#754's study: 69 patients, one death at
# time zero fitted on (0, 1 day], a cdf early phase and a g3 late phase. From
# theta0 the conserved fit stops at an interior optimum (nu 0.85, m 1.3) and the
# unconserved one out on the nu -> 0, m -> Inf ridge, 2.8 above it.
noconserve_two_optima <- function() {
  withr::local_seed(1)
  n <- 69
  early <- stats::rexp(n, 3)
  late <- stats::rweibull(n, 1.5, 6)
  t <- ifelse(stats::runif(n) < 0.35, early, late)
  cens <- stats::runif(n, 2, 10)
  time <- pmin(t, cens)
  st <- as.integer(t <= cens)
  time[which(st == 1)[1L]] <- 0
  data.frame(lo = time, hi = ifelse(time == 0, 1 / 365.25, ifelse(st == 1, time, NA)))
}

test_that("hz reads a gap between two optima as a second optimum, and re-seeds from the better conserved fit", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.3.2")
  withr::local_package("TemporalHazard")
  phases <- list(early = TemporalHazard::hzr_phase("cdf", t_half = 0.1, nu = 1, m = 1),
                 late = TemporalHazard::hzr_phase("g3", tau = 1, gamma = 1, alpha = 1, eta = 1,
                                                  fixed = c("tau", "gamma", "alpha")))
  env <- noconserve_cross_run(noconserve_two_optima(), phases, c(log(0.5), log(0.1), 1, 1, log(0.05), log(1), 1, 1, 1))
  tab <- env$cross_table
  # The gap from theta0 ...
  expect_gt(tab$logLik[[3L]] - tab$logLik[[1L]], 1)
  # ... is not the constraint: the conserved fit sent to the unconserved estimates follows the ridge past them ...
  expect_gt(tab$logLik[[2L]], tab$logLik[[3L]])
  # ... and the unconserved fit sent to the conserved estimates stays at a real optimum, flat in every direction.
  expect_lt(abs(tab$logLik[[4L]] - tab$logLik[[1L]]), 0.01)
  expect_lt(tab$rises[[4L]], 0.01)
  out <- noconserve_verdict(env)
  expect_match(out, "The difference is a second optimum, not the constraint", fixed = TRUE)
  expect_match(out, "is even", fixed = TRUE)
  expect_match(out, "not the best conserved optimum", fixed = TRUE)
  expect_match(out, "That is the conserved fit the warning above names", fixed = TRUE)
  expect_false(grepl("The difference is the constraint", out, fixed = TRUE))
  # The re-seed is the cross-started conserved fit's own estimates, as R that runs.
  code <- regmatches(out, regexpr("theta0 <- c\\([^`]*\\)", out))
  pasted <- new.env()
  eval(parse(text = code), envir = pasted)
  expect_equal(pasted$theta0, unname(coef(env$fit_det_x)), tolerance = 1e-6)

  # The reported fit on the higher optimum: nothing to re-seed, and the verdict says the reported fit is the better.
  top <- tab$logLik[[2L]]
  env$cross_table$logLik <- c(top, top, top - 2.8, top)
  out <- noconserve_verdict(env)
  expect_match(out, "The difference is a second optimum, not the constraint", fixed = TRUE)
  expect_match(out, "That is the reported fit", fixed = TRUE)
  expect_false(grepl("theta0 <- c(", out, fixed = TRUE))
  expect_false(grepl("is even", out, fixed = TRUE))

  # A cross fit that did not fit decides nothing.
  env$cross_table$logLik <- c(top, NA, top - 2.8, top)
  expect_match(noconserve_verdict(env), "did not fit", fixed = TRUE)
  # Nor does a reported fit that conservation was not applied to.
  env$conservation$applied <- FALSE
  expect_match(noconserve_verdict(env), "No difference to explain", fixed = TRUE)
})

test_that("hz finds that conservation costs nothing on exact data, where the conserved fit is the maximum", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  env <- hz_fit_run("noconserve")
  utils::capture.output(suppressWarnings(
    hazard_run("hz", c("tbl-conservation-binding", "noconserve-cross", "tbl-noconserve-cross"), env)  # nolint: object_usage_linter.
  ))
  out <- noconserve_verdict(env)
  expect_match(out, "Conservation costs nothing here", fixed = TRUE)
  expect_false(grepl("The difference is", out, fixed = TRUE))
  expect_false(grepl("is not a maximum", out, fixed = TRUE))
})

test_that("hz's slope check uses the feasible side at a bound, and says when it cannot decide", {
  # rise() alone, on a likelihood written out by hand: hzr_evaluate() is replaced in the chunk's environment, and
  # hazard() fails, so the chunk's two cross fits are NULL and no model is fitted.
  env <- new.env(parent = globalenv())
  env$free <- c(TRUE, TRUE)
  env$hazard <- function(...) stop("no fit in this test")
  env$fit_nc <- env$fit_det <- list(fit = list(theta = c(a = 0, b = 0)))
  hazard_run("hz", "noconserve-cross", env)  # nolint: object_usage_linter.
  loglik <- function(f) env$hzr_evaluate <- function(object, x) list(logLik = f(unname(x)))
  # `a` is a shape at its bound, 0: the likelihood is NaN below it, so a central difference in `a` is NaN.
  loglik(function(x) if (x[[1L]] < 0) NaN else -(x[[1L]] - 1)^2 - x[[2L]]^2)
  # It rises into the feasible side, so the point is not a maximum.
  expect_gt(env$rise(c(a = 0, b = 0)), 0.01)
  # It falls away from the bound: a maximum on the bound.
  loglik(function(x) if (x[[1L]] < 0) NaN else -(x[[1L]] + 1)^2 - x[[2L]]^2)
  expect_equal(env$rise(c(a = 0, b = 0)), 0)
  # Neither side can be evaluated, nor can the point itself: the check cannot decide.
  loglik(function(x) if (x[[1L]] != 0) NaN else -x[[2L]]^2)
  expect_true(is.na(env$rise(c(a = 0, b = 0))))
  loglik(function(x) NaN)
  expect_true(is.na(env$rise(c(a = 0, b = 0))))
})

test_that("hz's verdict says it cannot decide when a slope check could not, unless the gap settles it anyway", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.3.2")
  withr::local_package("TemporalHazard")
  phases <- list(early = TemporalHazard::hzr_phase("cdf", t_half = 0.3, nu = 1, m = -0.5),
                 const = TemporalHazard::hzr_phase("constant"))
  env <- noconserve_cross_run(noconserve_778(), phases, c(log(1), log(0.3), 1, -0.5, log(0.1)))
  x <- env$fit_det$fit$objective
  # Two fits that tie, one of them unchecked: it may have stopped short, so nothing is decided.
  env$cross_table$logLik <- c(x, x, x - 0.5, x)
  env$cross_table$rises[3:4] <- c(0, NA)
  out <- noconserve_verdict(env)
  expect_match(out, "The slope check could not decide", fixed = TRUE)
  expect_match(out, "the unconserved fit from conserved estimates", fixed = TRUE)
  expect_false(grepl("The difference is", out, fixed = TRUE))
  expect_false(grepl("costs nothing", out, fixed = TRUE))
  # An unconserved fit above the conserved ones settles it without the check: the gap is at least the constraint.
  env$cross_table$logLik <- c(x, x, x + 1, x)
  out <- noconserve_verdict(env)
  expect_match(out, "The difference is the constraint", fixed = TRUE)
  expect_match(out, "reaches at least", fixed = TRUE)
})
