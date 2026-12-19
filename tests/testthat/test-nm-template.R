# nm: the repeated ordinal template (dev/specs/2026-12-18-nm-template-design.md). Every dataset here is
# synthetic, drawn by nm_data() in helper-nm.R; the parity runs against SAS (section 11.1 and 11.3) run on the
# server with the study, not here.

nm_x <- c("x1", "x2")

test_that("nm scaffolds with its study choices and EDIT: markers", {
  root <- withr::local_tempdir("nm-scaffold-")
  suppressMessages(hvtiRutilities::study_setup(root, study = "Synthetic nm study", study_tracker_id = 42L,
                                               adopt = TRUE, cleanup = FALSE, renv = FALSE))
  job <- add_job("nm", "outcome", "prevalence", root = root)
  src <- readLines(job, warn = FALSE)
  src <- src[seq_len(grep("label: tbl-data", src, fixed = TRUE) - 1L)]
  for (field in c("DATASET", "ANALYSIS_SET", "WHERE", "ID", "OUTCOME", "TIME", "KEY", "T_MAX", "PREDICTORS", "EARLY",
                  "RANDOM", "START", "N_NODES", "PREDICT_AT", "PREDICT_TIMES")) {
    expect_length(grep(paste0("^", field, " <- "), src), 1L)
  }
  expect_true(any(src == "RANDOM <- TRUE"))
  expect_true(any(src == "N_NODES <- NULL"))
  expect_true(any(src == "START <- NULL"))
  expect_true(any(src == "T_MAX <- NULL"))
  expect_gt(sum(grepl("EDIT:", src, fixed = TRUE)), 10L)
})

test_that("the Gauss-Hermite rule integrates polynomials exactly", {
  h <- nm_helpers()
  for (n in c(1L, 5L, 21L)) {
    gh <- h$nm_gh(n)
    expect_length(gh$x, n)
    expect_equal(sum(gh$w), sqrt(pi))
  }
  gh <- h$nm_gh(5L)
  expect_equal(sum(gh$w * gh$x^2), sqrt(pi) / 2)
  expect_equal(sum(gh$w * gh$x^8), 105 * sqrt(pi) / 16)
})

test_that("the shape is hzr_decompos()'s density g, not its hazard or CDF", {
  h <- nm_helpers()
  t <- c(0.1, 1, 5)
  shape <- c(thalf_log = log(1.5), nu = 1, m = 0)
  expect_equal(h$nm_log_shape(t, shape), log(TemporalHazard::hzr_decompos(t, 1.5, 1, 0)$g))
})

test_that("hzr_decompos() matches the SAS macro's G and g in every case the template fits", {
  # Section 11.7 of the design note: the macro's formulas, transcribed in helper-nm.R, are the oracle.
  h <- nm_helpers()
  t <- c(0.01, 0.1, 0.5, 1, 2, 5, 20)
  cases <- list(c(nu = 1, m = 1), c(nu = 2, m = 0.5), c(nu = 0.5, m = 0), c(nu = 1, m = -0.5), c(nu = 2, m = -2),
                c(nu = 0, m = -1), c(nu = -1, m = 1), c(nu = -0.5, m = 1), c(nu = -1, m = 0), c(nu = -2, m = 0))
  for (cs in cases) {
    expect_no_error(h$nm_check_shape(cs[["nu"]], cs[["m"]]))
    th <- TemporalHazard::hzr_decompos(t, 1.5, cs[["nu"]], cs[["m"]])
    sas <- sas_decompos(t, 1.5, cs[["nu"]], cs[["m"]])
    expect_equal(th$G, sas$G, tolerance = 1e-8, info = paste(names(cs), cs, collapse = " "))
    expect_equal(th$g, sas$g, tolerance = 1e-8, info = paste(names(cs), cs, collapse = " "))
  }
})

test_that("a Case 3 shape with m other than 1, or a pair the macro leaves undefined, stops the job", {
  h <- nm_helpers()
  # Why: at m = 2, nu = -1 the macro's G(1) is 1 - 1/sqrt(7), and hzr_decompos()'s is 1/2.
  expect_equal(sas_decompos(1, 1, -1, 2)$G, 1 - 1 / sqrt(7))
  expect_equal(TemporalHazard::hzr_decompos(1, 1, -1, 2)$G, 0.5)
  d <- nm_data(n = 60L)
  case3 <- nm_early()
  case3$nu <- -1
  case3$m <- 2
  expect_error(h$nm_prepare(d, "ccfid", "grade", "time", nm_x, NULL, case3), "Case 3")
  for (pair in list(c(nu = 0, m = 0), c(nu = 0, m = 1), c(nu = -1, m = -1))) {
    bad <- nm_early()
    bad$nu <- pair[["nu"]]
    bad$m <- pair[["m"]]
    expect_error(h$nm_prepare(d, "ccfid", "grade", "time", nm_x, NULL, bad), "does not define")
  }
  # Case 3 at m = 1 is fitted, but its m cannot be freed; nor can a parameter that starts at 0.
  ok3 <- nm_early("m")
  ok3$nu <- -1
  ok3$m <- 1
  expect_error(h$nm_prepare(d, "ccfid", "grade", "time", nm_x, NULL, ok3), "frees m in Case 3")
  expect_error(h$nm_prepare(d, "ccfid", "grade", "time", nm_x, NULL, nm_early("m")), "frees m, whose start is 0")
  from0 <- nm_early("nu")
  from0$nu <- 0
  from0$m <- -1
  expect_error(h$nm_prepare(d, "ccfid", "grade", "time", nm_x, NULL, from0), "frees nu, whose start is 0")
})

test_that("a freed nu or m is estimated on the log of its absolute value, so it keeps its start's sign", {
  h <- nm_helpers()
  early <- nm_early(c("nu", "m"))
  early$m <- -0.5
  p <- h$nm_prepare(nm_data(n = 60L), "ccfid", "grade", "time", nm_x, NULL, early)
  par <- h$nm_start(p, FALSE)
  expect_true(all(c("log_abs_nu", "log_abs_m") %in% names(par)))
  expect_equal(par[["log_abs_m"]], log(0.5))
  par[["log_abs_m"]] <- 3
  par[["log_abs_nu"]] <- -3
  shape <- h$nm_unpack(par, p, FALSE)$shape
  expect_equal(shape[["m"]], -exp(3))
  expect_equal(shape[["nu"]], exp(-3))
})

test_that("nu free in Case 3 with m fixed at 1 fits, and nu stays negative", {
  h <- nm_helpers()
  truth <- c(thalf_log = log(1.5), nu = -1, m = 1)
  early <- c(as.list(truth), list(estimate = c("thalf_log", "nu")))
  early$nu <- -0.6
  early$thalf_log <- 0
  p <- h$nm_prepare(nm_data(n = 500L, sigma = 0, shape = truth, seed = 9L), "ccfid", "grade", "time", nm_x, NULL, early)
  fit <- h$nm_fit(p, FALSE)
  est <- h$nm_estimates(fit)
  nu <- est[est$parameter == "nu", ]
  expect_lt(nu$estimate, 0)
  expect_lt(abs(nu$estimate - truth[["nu"]]), 3 * nu$std_error)
})

test_that("nm_prepare stops on an outcome that is not whole grades 0..K with every grade seen", {
  h <- nm_helpers()
  d <- nm_data(n = 60L)
  shifted <- d
  shifted$grade <- shifted$grade + 1L
  expect_error(h$nm_prepare(shifted, "ccfid", "grade", "time", nm_x, NULL, nm_early()), "starting at 0")
  gap <- d
  gap$grade[gap$grade == 1L] <- 2L
  expect_error(h$nm_prepare(gap, "ccfid", "grade", "time", nm_x, NULL, nm_early()), "no row at grade 1")
  one <- d
  one$grade <- 0L
  expect_error(h$nm_prepare(one, "ccfid", "grade", "time", nm_x, NULL, nm_early()), "single grade")
  half <- d
  half$grade <- half$grade + 0.5
  expect_error(h$nm_prepare(half, "ccfid", "grade", "time", nm_x, NULL, nm_early()), "whole grades")
})

test_that("nm_prepare stops on a non-numeric predictor and a time at or below zero", {
  h <- nm_helpers()
  d <- nm_data(n = 60L)
  chr <- d
  chr$x2 <- ifelse(chr$x2 == 1L, "yes", "no")
  expect_error(h$nm_prepare(chr, "ccfid", "grade", "time", nm_x, NULL, nm_early()), "not numeric")
  zero <- d
  zero$time[[3L]] <- 0
  expect_error(h$nm_prepare(zero, "ccfid", "grade", "time", nm_x, NULL, nm_early()), "at or below zero")
})

test_that("nm_prepare drops incomplete rows and visits after T_MAX, and counts them", {
  h <- nm_helpers()
  d <- nm_data(n = 60L)
  d$x1[1:3] <- NA
  d$grade[4L] <- NA
  p <- h$nm_prepare(d, "ccfid", "grade", "time", nm_x, NULL, nm_early())
  expect_identical(p$n_dropped_incomplete, 4L)
  expect_identical(length(p$y), nrow(d) - 4L)
  p <- h$nm_prepare(d, "ccfid", "grade", "time", nm_x, 4, nm_early())
  expect_identical(p$n_dropped_tmax, sum(d$time > 4))
  expect_true(all(p$t <= 4))
})

test_that("nm_prepare refuses a predictor named as a predictions column", {
  h <- nm_helpers()
  d <- nm_data(n = 60L)
  for (bad in c("time", "profile", "p_ge_1")) {
    e <- d
    e[[bad]] <- e$x1
    expect_error(h$nm_prepare(e, "ccfid", "grade", if (bad == "time") "x2" else "time", c(bad, "x2"), NULL,
                              nm_early()), "predictions table")
  }
})

test_that("cell probabilities keep their size in both tails, and the mode search still moves there", {
  h <- nm_helpers()
  theta <- c(-1, 0.5, 2)
  # At theta + lin = 40 the top cell is plogis(-40), which 1 - plogis(40) rounds to 0.
  top <- h$nm_cells(theta, 40 - 2, 3L, 3L)
  expect_equal(top$logp, stats::plogis(-40, log.p = TRUE), tolerance = 1e-12)
  bottom <- h$nm_cells(theta, -40 + 1, 0L, 3L)
  expect_equal(bottom$logp, stats::plogis(-40, log.p = TRUE), tolerance = 1e-12)
  # An interior cell in the far upper tail: plogis(a) - plogis(b), both near 1.
  mid <- h$nm_cells(theta, 40, 2L, 3L)
  expect_equal(exp(mid$logp), stats::plogis(-40.5) - stats::plogis(-42), tolerance = 1e-10)
  # The derivatives against central differences of logp, in the body and the tails.
  for (lin in c(-30, 0, 30)) for (y in 0:3) {
    c0 <- h$nm_cells(theta, lin, y, 3L)
    num <- (h$nm_cells(theta, lin + 1e-5, y, 3L)$logp - h$nm_cells(theta, lin - 1e-5, y, 3L)$logp) / 2e-5
    expect_equal(c0$d1, num, tolerance = 1e-5)
  }
})

test_that("the low-cell count is taken at the modes and does not grow with the quadrature points", {
  h <- nm_helpers()
  p <- h$nm_prepare(nm_data(n = 150L, sigma = 4), "ccfid", "grade", "time", nm_x, NULL, nm_early())
  par <- h$nm_start(p, TRUE, NULL)
  par[["logsigu"]] <- log(4)
  n_low <- vapply(c(11L, 31L), function(q) h$nm_loglik(par, p, TRUE, q, detail = TRUE)$n_low, integer(1L))
  expect_identical(n_low[[1L]], n_low[[2L]])
})

test_that("a failed evaluation in the Hessian stops the fit rather than entering it as 1e100", {
  h <- nm_helpers()
  p <- h$nm_prepare(nm_data(n = 150L), "ccfid", "grade", "time", nm_x, NULL, nm_early())
  sigma_hat <- exp(h$nm_fit(p, TRUE, n_nodes = 11L)$par[["logsigu"]])
  # The mode search fails only at optimHess's first step in logsigu above the solution (ndeps 1e-3).
  modes <- h$nm_modes
  h$nm_modes <- function(theta, lin, prep, sigma, u = NULL) {
    if (abs(log(sigma) - log(sigma_hat) - 1e-3) < 1e-7) stop("mode did not converge")
    modes(theta, lin, prep, sigma, u)
  }
  expect_error(h$nm_fit(p, TRUE, n_nodes = 11L), "standard errors")
})

test_that("T_MAX and the PREDICT_AT values must be numbers", {
  h <- nm_helpers()
  d <- nm_data(n = 60L)
  expect_error(h$nm_prepare(d, "ccfid", "grade", "time", nm_x, "10", nm_early()), "T_MAX must be one number")
  p <- h$nm_prepare(d, "ccfid", "grade", "time", nm_x, NULL, nm_early())
  expect_error(h$nm_grid(p, list(list(x1 = "0", x2 = 0)), 1), "PREDICT_AT profile 1 .*x1.* not a number")
  expect_error(h$nm_grid(p, NULL, c(1, NA)), "PREDICT_TIMES")
})

test_that("the predicted prevalence keeps a small upper-tail probability", {
  h <- nm_helpers()
  p <- h$nm_prepare(nm_data(n = 150L), "ccfid", "grade", "time", nm_x, NULL, nm_early())
  fit <- h$nm_fit(p, FALSE)
  q <- h$nm_unpack(fit$par, p, FALSE)
  grid <- h$nm_grid(p, list(list(x1 = 0, x2 = 0)), 1)
  # Shift the profile so theta_K + lin is 40 at t = 1: P(Y >= K) is plogis(-40), not 0.
  lin0 <- drop(as.matrix(grid[nm_x]) %*% q$e) + h$nm_log_shape(1, q$shape)
  grid$x1 <- (40 - q$theta[[p$K]] - lin0) / q$e[[1L]]
  pr <- h$nm_predict(fit, grid)
  expect_equal(pr[[paste0("p_ge_", p$K)]], stats::plogis(-40), tolerance = 1e-6)
})

test_that("nm_prepare checks EARLY and stops on a shape that cannot be computed", {
  h <- nm_helpers()
  d <- nm_data(n = 60L)
  expect_error(h$nm_prepare(d, "ccfid", "grade", "time", nm_x, NULL, list(thalf_log = 0, nu = 1)), "EARLY must be")
  expect_error(h$nm_prepare(d, "ccfid", "grade", "time", nm_x, NULL, nm_early("rho")), "may name only")
  # A half-life past double precision passes the case check and still cannot give a finite shape.
  bad <- nm_early()
  bad$thalf_log <- 800
  expect_error(h$nm_prepare(d, "ccfid", "grade", "time", nm_x, NULL, bad), "cannot be computed|not finite")
})

test_that("START must name every SAS parameter, and a0 + e0 becomes theta_0", {
  h <- nm_helpers()
  p <- h$nm_prepare(nm_data(n = 60L), "ccfid", "grade", "time", nm_x, NULL, nm_early())
  start <- list(a0 = -2, a1 = 1.5, a2 = 1.5, e0 = 1, e1 = 0.5, e2 = -0.8, logsigu = log(2))
  par <- h$nm_start(p, TRUE, start)
  expect_named(par, c("theta_0", "log_a1", "log_a2", "e1", "e2", "logsigu"))
  expect_equal(par[["theta_0"]], -1)
  expect_equal(par[["log_a1"]], log(1.5))
  expect_error(h$nm_start(p, TRUE, start[-7L]), "lacks logsigu")
  expect_error(h$nm_start(p, TRUE, c(start, e3 = 0)), "has e3")
  neg <- start
  neg$a2 <- -0.1
  expect_error(h$nm_start(p, TRUE, neg), "at or below zero")
  # A selection step's START may carry the final step's logsigu; it is not a parameter here.
  expect_false("logsigu" %in% names(h$nm_start(p, FALSE, start)))
})

test_that("with a fixed shape, the fit matches ordinal::clmm() given log g1(t) as an offset, with the sign flipped", {
  skip_if_not_installed("ordinal")
  h <- nm_helpers()
  d <- nm_data(n = 200L)
  p <- h$nm_prepare(d, "ccfid", "grade", "time", nm_x, NULL, nm_early())
  fit <- h$nm_fit(p, TRUE, n_nodes = 21L)
  d$off <- p$log_g
  d$g <- factor(d$grade, ordered = TRUE)
  d$id <- factor(d$ccfid)
  # clmm's linear predictor enters as theta_k - x'b, so the offset is passed negated and its b are minus ours.
  m <- ordinal::clmm(g ~ x1 + x2 + offset(-off) + (1 | id), data = d, nAGQ = 21L)
  expect_equal(fit$neg2ll, -2 * as.numeric(stats::logLik(m)), tolerance = 1e-5)
  est <- h$nm_estimates(fit)
  expect_equal(est$estimate[est$parameter %in% c("e1", "e2")], -unname(m$beta), tolerance = 1e-3)
  theta <- cumsum(est$estimate[est$parameter %in% c("a0 + e0", "a1", "a2")])
  expect_equal(theta, as.numeric(m$Theta), tolerance = 1e-3)
  expect_equal(exp(est$estimate[est$parameter == "logsigu"]), unname(attr(ordinal::VarCorr(m)$id, "stddev")),
               tolerance = 1e-3)
  # The standard errors, through the delta method for the steps a_k, against clmm's: its thresholds are
  # theta_0..theta_2, so a_k = theta_k - theta_(k-1), and its ST1 is the log SD.
  v <- stats::vcov(m)
  step_se <- function(k) sqrt(v[k + 1L, k + 1L] + v[k, k] - 2 * v[k, k + 1L])
  oracle <- c(sqrt(v[1L, 1L]), step_se(1L), step_se(2L), sqrt(diag(v))[c("x1", "x2", "ST1")])
  expect_equal(est$std_error[match(c("a0 + e0", "a1", "a2", "e1", "e2", "logsigu"), est$parameter)],
               unname(oracle), tolerance = 1e-3)
})

test_that("a fixed shape with a random intercept recovers the parameters it was drawn with", {
  skip_on_cran()
  h <- nm_helpers()
  # Section 11.2 of the design note at a small size: 20 replicates here, 200 offline.
  z <- t(vapply(seq_len(20L), function(r) {
    p <- h$nm_prepare(nm_data(n = 150L, seed = 100L + r), "ccfid", "grade", "time", nm_x, NULL, nm_early())
    fit <- h$nm_fit(p, TRUE, n_nodes = 11L)
    truth <- c(nm_truth$theta[[1L]], diff(nm_truth$theta), nm_truth$e, log(nm_truth$sigma))
    est <- h$nm_estimates(fit)
    (est$estimate - truth) / est$std_error
  }, numeric(6L)))
  # Each parameter's estimates are centered on the truth, and about 95% fall within 2 SE.
  expect_true(all(abs(colMeans(z)) < 0.8))
  expect_gt(mean(abs(z) < 2), 0.85)
})

test_that("adaptive quadrature agrees with 121 fixed points at an intercept SD of 2, and the SAS search chooses a count", {
  h <- nm_helpers()
  p <- h$nm_prepare(nm_data(n = 200L), "ccfid", "grade", "time", nm_x, NULL, nm_early())
  par <- h$nm_start(p, TRUE, list(a0 = -1, a1 = 1.5, a2 = 1.5, e0 = 0, e1 = 0.5, e2 = -0.8, logsigu = log(2)))
  fixed <- h$nm_loglik(par, p, TRUE, 121L, adaptive = FALSE)
  expect_equal(h$nm_loglik(par, p, TRUE, 21L), fixed, tolerance = 1e-6)
  # One point is the Laplace approximation, which is well off at this SD.
  expect_gt(abs(h$nm_loglik(par, p, TRUE, 1L) - fixed), 1)
  # The relative change first falls under 1e-4 between 7 and 9 points (1.6e-5; 5 to 7 is 2.4e-4), and SAS
  # keeps the lesser count of that pair.
  expect_identical(h$nm_choose_nodes(par, p), 7L)
})

test_that("a selection step frees the shape without a random intercept, and recovers it", {
  h <- nm_helpers()
  early <- nm_early(c("thalf_log", "nu"))
  early$thalf_log <- 0
  early$nu <- 1.5
  p <- h$nm_prepare(nm_data(n = 500L, sigma = 0, seed = 3L), "ccfid", "grade", "time", nm_x, NULL, early)
  fit <- h$nm_fit(p, FALSE)
  expect_true(is.na(fit$n_nodes))
  est <- h$nm_estimates(fit)
  expect_false("logsigu" %in% est$parameter)
  for (s in c("thalf_log", "nu")) {
    row <- est[est$parameter == s, ]
    expect_lt(abs(row$estimate - nm_truth$shape[[s]]), 3 * row$std_error)
  }
  expect_null(fit$neg2ll_double)
})

test_that("a parameter the data cannot fix stops the job rather than reporting standard errors", {
  h <- nm_helpers()
  d <- nm_data(n = 80L)
  d$x2 <- 0
  p <- h$nm_prepare(d, "ccfid", "grade", "time", nm_x, NULL, nm_early())
  expect_error(h$nm_fit(p, FALSE), "not positive definite")
})

test_that("the predictions average over the random intercept and order the grades", {
  h <- nm_helpers()
  p <- h$nm_prepare(nm_data(n = 150L), "ccfid", "grade", "time", nm_x, NULL, nm_early())
  fit <- h$nm_fit(p, TRUE, n_nodes = 11L)
  grid <- h$nm_grid(p, list(list(x1 = 0, x2 = 0), list(x1 = 0, x2 = 1)), c(0.5, 1, 3))
  pr <- h$nm_predict(fit, grid)
  expect_identical(nrow(pr), 6L)
  expect_true(all(pr$p_ge_1 >= pr$p_ge_2 & pr$p_ge_2 >= pr$p_ge_3))
  expect_true(all(pr$p_ge_1 <= 1 & pr$p_ge_3 >= 0))
  # Averaging over u pulls a probability toward 1/2 relative to the patient at u = 0.
  q <- h$nm_unpack(fit$par, p, TRUE)
  at_zero <- 1 - stats::plogis(q$theta[[1L]] + drop(as.matrix(grid[nm_x]) %*% q$e) + h$nm_log_shape(grid$time, q$shape))
  expect_true(all(abs(pr$p_ge_1 - 0.5) <= abs(at_zero - 0.5)))
  expect_error(h$nm_grid(p, list(list(x1 = 0)), 1), "no value for x2")
  expect_error(h$nm_grid(p, NULL, c(0, 1)), "above zero")
})

test_that("an nm job renders on a synthetic cohort and saves nm.rds with digested IDs", {
  skip_on_cran()
  skip_if_not_installed("quarto")
  skip_if(is.null(quarto::quarto_path()), "Quarto is not installed")
  # Registered on a visit number, so two visits of one patient can share a time. Two such visits after T_MAX
  # leave in the read, before its check that the job's KEY (ccfid, time) is unique.
  d <- nm_data(n = 120L)
  d <- rbind(d, d[d$ccfid == 1L, ][c(1L, 1L), ])
  d$time[nrow(d) - 0:1] <- 50
  d$visit <- stats::ave(d$time, d$ccfid, FUN = seq_along)
  out <- nm_render_fixture(c("N_NODES <- 11", "PREDICT_TIMES <- c(0.5, 1, 2, 4)", "T_MAX <- 10"), data = d,
                           key = c("ccfid", "visit"))
  expect_true(file.exists(out$output))
  html <- paste(readLines(out$output, warn = FALSE), collapse = "\n")
  expect_match(html, "a positive coefficient means less of the outcome", fixed = TRUE)
  expect_match(html, "a0 + e0", fixed = TRUE)
  rds <- list.files(out$root, pattern = "^nm[.]rds$", recursive = TRUE, full.names = TRUE)
  expect_length(rds, 1L)
  b <- readRDS(rds)
  expect_true(b$meta$id_digest)
  expect_identical(b$meta$n_nodes, 11L)
  expect_true(all(c("a0 + e0", "a1", "a2", "e1", "e2", "logsigu") %in% b$estimates$parameter))
  expect_false(any(as.character(b$random_effects$ccfid) %in% as.character(1:120)))
  expect_setequal(unique(b$predictions$time), c(0.5, 1, 2, 4))
  expect_identical(nrow(b$predictions), 4L)
  expect_match(html, "The covariate profiles the predicted course is drawn for", fixed = TRUE)
})

test_that("a selection-step nm job, with the shape freed and no random intercept, renders", {
  skip_on_cran()
  skip_if_not_installed("quarto")
  skip_if(is.null(quarto::quarto_path()), "Quarto is not installed")
  out <- nm_render_fixture(c("RANDOM <- FALSE",
                             "EARLY <- list(thalf_log = 0, nu = 1, m = 0, estimate = c(\"thalf_log\"))"),
                           data = nm_data(n = 200L, sigma = 0))
  rds <- list.files(out$root, pattern = "^nm[.]rds$", recursive = TRUE, full.names = TRUE)
  b <- readRDS(rds)
  expect_false(b$meta$random)
  expect_null(b$random_effects)
  expect_true("thalf_log" %in% b$estimates$parameter)
})
