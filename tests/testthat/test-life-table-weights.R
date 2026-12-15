# Case weights in the life table, as %KAPLAN computes them with EVENT=dead*w and RCENSOR=(1-dead)*w.

lt_weighted_cohort <- function() {
  data.frame(t = c(0.5, 1, 1, 1.5, 2, 2.5, 3, 3, 4, 5),
             dead = c(1, 1, 0, 1, 0, 1, 1, 0, 1, 0),
             w = c(0.4, 1.2, 0.8, 2, 0.5, 1, 0.3, 1.7, 0.9, 1.1),
             g = rep(c("a", "b"), 5))
}

# %KAPLAN's product-limit loop, transcribed from the macro: rows summed by time into EVENT and CENSORED,
# NUMBER starting at their total and falling by both, Greenwood's product and the logit limits.
lt_sas_kaplan <- function(d, clevel = 0.68268948) {
  ev <- tapply(d$dead * d$w, d$t, sum)
  ce <- tapply((1 - d$dead) * d$w, d$t, sum)
  number <- sum(d$w)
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
  d <- lt_weighted_cohort()
  at <- life_table_at(d, "t", "dead", times = c(0, 2), weight_col = "w")
  # A number at risk is read as patients, and the small-count check reads it so; the life table's own n_risk
  # is the weighted risk set, as %KAPLAN printed NUMBER.
  expect_identical(at$n_risk, c(10L, sum(d$t > 2)))
  expect_equal(life_table(d, "t", "dead", weight_col = "w")$n_risk[[1L]], sum(d$w))
})

test_that("weights refuse the strata tests, a bad weight and an absent column", {
  skip_if_not_installed("TemporalHazard")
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
