# Case weights in the life table, as %KAPLAN computes them with EVENT=dead*w and RCENSOR=(1-dead)*w.

# The fractional-weight warning comes once a session; its own test turns it on. nolint next: object_usage_linter.
quiet_weights <- function(env = parent.frame()) withr::local_options(rlib_warning_verbosity = "quiet", .local_envir = env)

lt_weighted_cohort <- function() {
  data.frame(t = c(0.5, 1, 1, 1.5, 2, 2.5, 3, 3, 4, 5),
             dead = c(1, 1, 0, 1, 0, 1, 1, 0, 1, 0),
             w = c(0.4, 1.2, 0.8, 2, 0.5, 1, 0.3, 1.7, 0.9, 1.1),
             g = rep(c("a", "b"), 5))
}

# %KAPLAN's product-limit loop, transcribed from the macro: a row with EVENT=0 and RCENSOR=0 is one censored
# patient (IF &EVENT=0 AND CENSORED=0 THEN CENSORED=1), rows are summed by time into EVENT and CENSORED,
# NUMBER starts at their total and falls by both, then Greenwood's product and the logit limits.
lt_sas_kaplan <- function(d, clevel = 0.68268948) {
  event <- d$dead * d$w
  censored <- (1 - d$dead) * d$w
  censored[event == 0 & censored == 0] <- 1
  ev <- tapply(event, d$t, sum)
  ce <- tapply(censored, d$t, sum)
  number <- sum(ev) + sum(ce)
  t_alpha <- stats::qnorm(0.5 + 0.5 * clevel)
  surv <- 1
  var_prod <- 1
  out <- NULL
  for (i in seq_along(ev)) {
    surv <- surv * (1 - ev[[i]] / number)
    if (number > 0 && number - ev[[i]] > 0) var_prod <- var_prod * (1 / (number - ev[[i]]) - 1 / number + 1)
    si <- if (surv < 1) sqrt(var_prod - 1) / (1 - surv) else 0
    if (ev[[i]] > 0) {
      out <- rbind(out, data.frame(time = as.numeric(names(ev)[[i]]), n_risk = number, n_event = ev[[i]],
                                   survival = surv, cl_lower = surv / (surv + (1 - surv) * exp(t_alpha * si)),
                                   cl_upper = surv / (surv + (1 - surv) * exp(-t_alpha * si))))
    }
    number <- number - ev[[i]] - ce[[i]]
  }
  rownames(out) <- NULL
  out
}

test_that("life_table() with case weights reproduces %KAPLAN's weighted arithmetic", {
  skip_if_not_installed("TemporalHazard")
  quiet_weights()
  d <- lt_weighted_cohort()
  got <- life_table(d, "t", "dead", weight_col = "w")
  want <- lt_sas_kaplan(d)
  expect_equal(got[names(want)], want, tolerance = 1e-12)
  # The counts attribute still counts patients.
  expect_identical(attr(got, "counts")$n, 10L)
  expect_identical(attr(got, "counts")$n_events, 6L)
})

test_that("unit weights change nothing, and integer weights equal repeated rows", {
  skip_if_not_installed("TemporalHazard")
  quiet_weights()
  d <- lt_weighted_cohort()
  d$w <- 1
  for (only in c(TRUE, FALSE)) {
    expect_equal(life_table(d, "t", "dead", weight_col = "w", event_only = only),
                 life_table(d, "t", "dead", event_only = only), ignore_attr = TRUE)
  }
  d$w <- c(1, 2, 3, 1, 2, 3, 1, 2, 3, 1)
  repeated <- d[rep(seq_len(nrow(d)), d$w), ]
  expect_equal(life_table(d, "t", "dead", weight_col = "w", strata_col = "g"),
               life_table(repeated, "t", "dead", strata_col = "g"), ignore_attr = TRUE)
  # Estimates and limits equal; the number at risk counts the patients, not their copies.
  at <- c("survival", "cl_lower", "cl_upper")
  expect_equal(life_table_at(d, "t", "dead", times = c(1, 3), weight_col = "w")[at],
               life_table_at(repeated, "t", "dead", times = c(1, 3))[at])
})

test_that("life_table_at() counts patients at risk, weighted or not", {
  skip_if_not_installed("TemporalHazard")
  quiet_weights()
  d <- lt_weighted_cohort()
  at <- life_table_at(d, "t", "dead", times = c(0, 2), weight_col = "w")
  # A number at risk is read as patients, and the small-count check reads it so; the life table's own n_risk
  # is the weighted risk set, as %KAPLAN printed NUMBER.
  expect_identical(at$n_risk, c(10L, sum(d$t > 2)))
  expect_equal(life_table(d, "t", "dead", weight_col = "w")$n_risk[[1L]], sum(d$w))
})

test_that("weights refuse the strata tests, a bad weight and an absent column", {
  skip_if_not_installed("TemporalHazard")
  quiet_weights()
  d <- lt_weighted_cohort()
  expect_error(life_table_tests(d, "t", "dead", "g", weight_col = "w"), "truncated each weight")
  expect_error(life_table(d, "t", "dead", weight_col = "nope"), "must name one column")
  # A fractional event, as %KAPLAN read one, is pointed at weight_col.
  d$wdead <- d$dead * d$w
  expect_error(life_table(d, "t", "wdead"), "is a case weight: keep the event 0/1", fixed = TRUE)
  d$w[[3L]] <- NA
  expect_error(life_table(d, "t", "dead", weight_col = "w"), "missing, negative or infinite w")
  d$w[[3L]] <- -1
  expect_error(life_table_at(d, "t", "dead", times = 1, weight_col = "w"), "missing, negative or infinite w")
})

test_that("a weight of zero counts for nothing, where %KAPLAN counted one censored patient", {
  skip_if_not_installed("TemporalHazard")
  quiet_weights()
  d <- lt_weighted_cohort()
  zero <- rbind(d, data.frame(t = c(0.25, 4.5), dead = c(0, 1), w = 0, g = c("a", "b")))
  # Dropped before the fit: every column, hazard and density included, is the table without those rows.
  for (only in c(TRUE, FALSE)) {
    expect_equal(life_table(zero, "t", "dead", weight_col = "w", strata_col = "g", event_only = only),
                 life_table(d, "t", "dead", weight_col = "w", strata_col = "g", event_only = only))
  }
  expect_equal(life_table_at(zero, "t", "dead", times = c(1, 3), weight_col = "w"),
               life_table_at(d, "t", "dead", times = c(1, 3), weight_col = "w"))
  # %KAPLAN counted each zero-weight row as one censored patient, dead or not: at the first event, 0.5, the
  # row censored at 0.25 has left and the one at 4.5 still adds one patient to the risk set.
  sas <- lt_sas_kaplan(zero)
  expect_equal(sas$n_risk, lt_sas_kaplan(rbind(d, transform(zero[11:12, ], dead = 0, w = 1)))$n_risk)
  expect_equal(sas$n_risk[[1L]], sum(d$w) + 1)
})

test_that("a cohort or stratum with no positive weight stops", {
  skip_if_not_installed("TemporalHazard")
  quiet_weights()
  d <- lt_weighted_cohort()
  d$w[d$g == "b"] <- 0
  expect_error(life_table_at(d, "t", "dead", times = c(1, 2), strata_col = "g", weight_col = "w"),
               "`w` has no positive weight in stratum `g`: b.", fixed = TRUE)
  expect_error(life_table(d, "t", "dead", strata_col = "g", weight_col = "w"), "no positive weight in stratum `g`: b")
  d$w <- 0
  expect_error(life_table(d, "t", "dead", weight_col = "w"), "`w` has no positive weight in the data.", fixed = TRUE)
})

test_that("fractional weights warn that the limits read them as patients", {
  skip_if_not_installed("TemporalHazard")
  withr::local_options(rlib_warning_verbosity = "verbose")
  d <- lt_weighted_cohort()
  expect_warning(got <- life_table(d, "t", "dead", weight_col = "w"), "fractional case weights, summing to 9.9 over 10")
  # The estimates do not depend on the weights' scale; the limits do, which is what the warning says.
  d$w <- d$w / 1000
  expect_warning(small <- life_table(d, "t", "dead", weight_col = "w"), "fractional case weights")
  expect_equal(small$survival, got$survival)
  expect_true(all((small$cl_upper - small$cl_lower)[small$survival < 1] > (got$cl_upper - got$cl_lower)[got$survival < 1]))
  # Whole-number weights are counts of patients, and do not warn.
  d$w <- 2
  expect_no_warning(life_table(d, "t", "dead", weight_col = "w"))
})

test_that("a fractional event's advice matches what %KAPLAN counted with RCENSOR left at 0", {
  skip_if_not_installed("TemporalHazard")
  d <- lt_weighted_cohort()
  d$wdead <- d$dead * d$w
  expect_error(life_table(d, "t", "wdead"), "the weight is w on event rows and 1 on censored rows", fixed = TRUE)
})

test_that("the fractional-weight warning does not say the weights' sum sets which way the limits move", {
  # Post-merge review of #844: weights summing to fewer than the patients do not always widen the limits.
  withr::local_options(rlib_warning_verbosity = "verbose")
  d <- data.frame(t = c(rep(1, 5), rep(2, 5)), dead = c(rep(1, 5), rep(0, 5)), w = c(rep(0.1, 5), rep(1, 5)))
  width <- function(x) (x$cl_upper - x$cl_lower)[x$time == 1]
  expect_warning(lt <- life_table(d, "t", "dead", weight_col = "w"), "does not say which way")
  expect_lt(sum(d$w), nrow(d))
  expect_lt(width(lt), width(life_table(d, "t", "dead")))
  # Scaling every weight down widens them, and up narrows them.
  d$w <- 0.5
  half <- suppressWarnings(life_table(d, "t", "dead", weight_col = "w"))
  d$w <- 2
  expect_gt(width(half), width(life_table(d, "t", "dead")))
  expect_lt(width(life_table(d, "t", "dead", weight_col = "w")), width(life_table(d, "t", "dead")))
  said <- capture_warnings(life_table(transform(d, w = 0.5), "t", "dead", weight_col = "w"))
  expect_match(said, "scaling every weight up narrows them and scaling every weight down widens them", fixed = TRUE)
  expect_no_match(said, "fewer than the patients widen", fixed = TRUE)
})
