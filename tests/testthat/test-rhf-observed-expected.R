# .rhf_observed_expected() against a forest small enough to work by hand: four
# patients, a grid of 1, 2 and 3, and a constant out-of-bag hazard per patient of
# 0.1, 0.2, 0.3 and 0.4. Exits 1.5, 3, 2.5 and 3; deaths for patients 1 and 4.
# The data rows are written in reverse, so a lookup that assumed the hazard's row
# order would pair the wrong exits with the wrong hazards.
oe_forest <- function() {
  g <- c(1, 2, 3)
  exit <- c(1.5, 3, 2.5, 3)
  haz <- outer(c(0.1, 0.2, 0.3, 0.4), g, function(h, t) h)
  haz[outer(exit, c(0, g[-length(g)]), "<=")] <- NA
  structure(list(time.interest = g, hazard.oob = haz, ensemble.id = 1:4,
                 id = factor(sprintf("%03d", 4:1)),
                 yvar = data.frame(stop = rev(exit), event = rev(c(1, 0, 0, 1)))),
            class = "rhf")
}

test_that("expected events are hazard times time at risk, by group and band", {
  oe <- hvtiRtemplates:::.rhf_observed_expected(oe_forest(), landmark = 0, groups = 2L, edges = c(1, 2))
  expect_identical(oe$edges, c(0, 1, 2, 3))
  expect_identical(c(oe$n_at_risk, oe$n_ranked), c(4L, 4L))
  b <- oe$bands
  # Group 1 holds the two lowest hazards, patients 1 and 2.
  expect_equal(b$expected[b$group == 1], c(0.1 + 0.2, 0.05 + 0.2, 0.2))
  expect_equal(b$observed[b$group == 1], c(0, 1, 0))
  expect_equal(b$expected[b$group == 2], c(0.3 + 0.4, 0.3 + 0.4, 0.15 + 0.4))
  expect_equal(b$observed[b$group == 2], c(0, 0, 1))
  expect_equal(b$person_time[b$group == 1], c(2, 1.5, 1))
  expect_equal(b$predicted_rate, b$expected / b$person_time)
  expect_identical(oe$unscored_share, 0)
  expect_equal(b$at_risk[b$group == 2], c(2, 2, 2))
  # The running sum ends where the bands' total does.
  cum <- oe$cumulative
  for (k in 1:2) {
    expect_equal(tail(cum$expected[cum$group == k], 1), sum(b$expected[b$group == k]))
    expect_equal(tail(cum$observed[cum$group == k], 1), sum(b$observed[b$group == k]))
  }
  expect_equal(cum$expected[cum$group == 2], c(0, 0.7, 1.4, 1.95))
})

test_that("a landmark ranks on the hazard there and counts from it", {
  oe <- hvtiRtemplates:::.rhf_observed_expected(oe_forest(), landmark = 1, groups = 2L, edges = numeric())
  expect_identical(oe$edges, c(1, 3))
  b <- oe$bands
  expect_equal(b$expected, c(0.1 * 0.5 + 0.2 * 2, 0.3 * 1.5 + 0.4 * 2))
  expect_equal(b$observed, c(1, 1))
  expect_equal(oe$km$time[oe$km$survival == 1 & oe$km$time == 1], c(1, 1))
  # Patient 1 dies at 1.5: group 1's survival falls to one half there.
  expect_equal(oe$km$survival[oe$km$group == 1 & oe$km$time == 1.5], 0.5)
})

test_that("the observed rate carries an exact Poisson interval", {
  b <- hvtiRtemplates:::.rhf_observed_expected(oe_forest(), groups = 2L, edges = c(1, 2))$bands
  hit <- b$observed > 0
  expect_true(all(b$observed_lower[hit] < b$observed_rate[hit] & b$observed_rate[hit] < b$observed_upper[hit]))
  expect_true(all(b$observed_lower[!hit] == 0 & b$observed_upper[!hit] > 0))
})

test_that("default bands hold about equal numbers of deaths", {
  oe <- hvtiRtemplates:::.rhf_observed_expected(oe_forest(), groups = 2L, bands = 2L)
  expect_identical(oe$edges, c(0, 2.25, 3))
})

test_that("it refuses a landmark, a group count or a forest it cannot use", {
  f <- oe_forest()
  expect_error(hvtiRtemplates:::.rhf_observed_expected(f, landmark = 3), "OE_LANDMARK")
  expect_error(hvtiRtemplates:::.rhf_observed_expected(f, groups = 1), "OE_GROUPS")
  expect_error(hvtiRtemplates:::.rhf_observed_expected(f, landmark = 2.9, groups = 3), "Fewer patients")
  f$hazard.oob <- NULL
  expect_error(hvtiRtemplates:::.rhf_observed_expected(f), "hazard.oob")
})

test_that("it returns aggregates only, never a patient's row", {
  oe <- hvtiRtemplates:::.rhf_observed_expected(oe_forest(), groups = 2L, edges = c(1, 2))
  for (df in oe[c("bands", "cumulative", "observed_steps", "km", "hazard_range")]) {
    expect_false(any(c("id", "ensemble.id", "exit") %in% names(df)))
  }
})

test_that("time at risk with no out-of-bag hazard is counted, not hidden", {
  f <- oe_forest()
  # Patient 4 (hazard 0.4, exit 3) loses its hazard in the last segment.
  f$hazard.oob[4, 3] <- NA
  oe <- hvtiRtemplates:::.rhf_observed_expected(f, groups = 2L, edges = c(1, 2))
  b <- oe$bands[oe$bands$group == 2, ]
  expect_equal(b$unscored_time, c(0, 0, 1))
  expect_equal(b$expected[3], 0.15)
  # The rate is over the scored time only: patient 3's half year at 0.3.
  expect_equal(b$predicted_rate[3], 0.3)
  expect_equal(oe$unscored_share, 1 / sum(oe$bands$person_time))
})

test_that("observed deaths step at the times they happened", {
  st <- hvtiRtemplates:::.rhf_observed_expected(oe_forest(), groups = 2L, edges = c(1, 2))$observed_steps
  expect_equal(st$time[st$group == 1], c(0, 1.5, 3))
  expect_equal(st$observed[st$group == 1], c(0, 1, 1))
})
