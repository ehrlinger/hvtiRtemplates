# .rhf_observed_expected() against a forest small enough to work by hand: four
# patients, a grid of 1, 2 and 3, and a constant out-of-bag hazard per patient of
# 0.1, 0.2, 0.3 and 0.4. Exits 1.5, 3, 2.5 and 3; deaths for patients 1 and 4.
# As randomForestRHF does, the hazard is NA in any segment whose right end the
# patient does not reach, so patients 1 and 3 have none in the segment they leave
# in; it is scored with the segment before, the same constant here.
# The data rows are written in reverse, so a lookup that assumed the hazard's row
# order would pair the wrong exits with the wrong hazards.
oe_forest <- function() {
  g <- c(1, 2, 3)
  exit <- c(1.5, 3, 2.5, 3)
  haz <- outer(c(0.1, 0.2, 0.3, 0.4), g, function(h, t) h)
  haz[outer(exit, g, "<")] <- NA
  structure(list(time.interest = g, hazard.oob = haz, ensemble.id = 1:4,
                 id = factor(sprintf("%03d", 4:1)),
                 yvar = data.frame(start = 0, stop = rev(exit), event = rev(c(1, 0, 0, 1)))),
            class = "rhf")
}

oe_run <- function(...) hvtiRtemplates:::.rhf_observed_expected(..., min_group = 1L)

test_that("expected events are hazard times time at risk, by group and band", {
  # A landmark of 0 counts from the first grid time, 1: every patient ranked has survived to it.
  # The edges are shown from 0, the landmark asked for, so the first grid time is not printed.
  oe <- oe_run(oe_forest(), landmark = 0, groups = 2L, edges = c(1, 2))
  expect_identical(oe$edges, c(0, 2, 3))
  expect_identical(c(oe$landmark, oe$landmark_requested, oe$deaths_before_landmark), c(1, 0, 0))
  expect_identical(c(oe$n_at_risk, oe$n_ranked), c(4L, 4L))
  b <- oe$bands
  # Group 1 holds the two lowest hazards, patients 1 and 2.
  expect_equal(b$expected[b$group == 1], c(0.05 + 0.2, 0.2))
  expect_equal(b$observed[b$group == 1], c(1, 0))
  expect_equal(b$expected[b$group == 2], c(0.3 + 0.4, 0.15 + 0.4))
  expect_equal(b$observed[b$group == 2], c(0, 1))
  expect_equal(b$person_time[b$group == 1], c(1.5, 1))
  expect_equal(b$predicted_rate, b$expected / b$person_time)
  expect_identical(oe$unscored_share, 0)
  expect_equal(b$at_risk[b$group == 2], c(2, 2))
  # The running sum ends where the bands' total does.
  cum <- oe$cumulative
  for (k in 1:2) {
    expect_equal(tail(cum$expected[cum$group == k], 1), sum(b$expected[b$group == k]))
    expect_equal(tail(cum$observed[cum$group == k], 1), sum(b$observed[b$group == k]))
  }
  expect_equal(cum$expected[cum$group == 2], c(0, 0.7, 1.25))
})

test_that("a landmark ranks on the hazard there and counts from it", {
  oe <- oe_run(oe_forest(), landmark = 1, groups = 2L, edges = numeric())
  expect_identical(oe$edges, c(1, 3))
  b <- oe$bands
  expect_equal(b$expected, c(0.1 * 0.5 + 0.2 * 2, 0.3 * 1.5 + 0.4 * 2))
  expect_equal(b$observed, c(1, 1))
  expect_equal(oe$km$time[oe$km$survival == 1 & oe$km$time == 1], c(1, 1))
  # Patient 1 dies at 1.5: group 1's survival falls to one half there.
  expect_equal(oe$km$survival[oe$km$group == 1 & oe$km$time == 1.5], 0.5)
  # Group 1's curve runs on, level, to its last follow-up at 3.
  expect_equal(tail(oe$km$time[oe$km$group == 1], 1), 3)
})

test_that("the observed rate carries an exact Poisson interval", {
  b <- oe_run(oe_forest(), groups = 2L, edges = c(1, 2))$bands
  hit <- b$observed > 0
  expect_true(all(b$observed_lower[hit] < b$observed_rate[hit] & b$observed_rate[hit] < b$observed_upper[hit]))
  expect_true(all(b$observed_lower[!hit] == 0 & b$observed_upper[!hit] > 0))
})

test_that("default bands hold about equal numbers of deaths", {
  oe <- oe_run(oe_forest(), groups = 2L, bands = 2L)
  # The median death time, 2.25, moves to the nearest grid time, 2.
  expect_identical(oe$edges, c(0, 2, 3))
})

test_that("it refuses a landmark, a group count or a forest it cannot use", {
  f <- oe_forest()
  expect_error(oe_run(f, landmark = 3), "OE_LANDMARK")
  expect_error(oe_run(f, groups = 1), "OE_GROUPS")
  expect_error(oe_run(f, landmark = 2.9, groups = 3), "too few for 3 groups")
  expect_error(hvtiRtemplates:::.rhf_observed_expected(f, groups = 2L), "too few for 2 groups of at least 10")
  expect_error(oe_run(f, bands = 0), "OE_BANDS")
  expect_error(oe_run(f, edges = "1"), "OE_EDGES")
  f2 <- oe_forest()
  f2$id <- factor(c("1", "01", "2", "3"))
  expect_error(oe_run(f2), "one to one")
  f$hazard.oob <- NULL
  expect_error(oe_run(f), "hazard.oob")
})

test_that("it returns aggregates only, never a patient's row", {
  oe <- oe_run(oe_forest(), groups = 2L, edges = c(1, 2))
  for (df in oe[c("bands", "cumulative", "observed_steps", "km", "hazard_range")]) {
    expect_false(any(c("id", "ensemble.id", "exit") %in% names(df)))
  }
})

test_that("time at risk with no out-of-bag hazard is counted, not hidden", {
  f <- oe_forest()
  # Patient 4 (hazard 0.4, exit 3) loses its hazard in the last segment.
  f$hazard.oob[4, 3] <- NA
  oe <- oe_run(f, groups = 2L, edges = c(1, 2))
  b <- oe$bands[oe$bands$group == 2, ]
  expect_equal(b$unscored_time, c(0, 1))
  expect_equal(b$expected[2], 0.15)
  # The rate is over the scored time only: patient 3's half year at 0.3.
  expect_equal(b$predicted_rate[2], 0.3)
  expect_equal(oe$unscored_share, 1 / sum(oe$bands$person_time))
})

test_that("observed deaths step at the times they happened", {
  st <- oe_run(oe_forest(), groups = 2L, edges = c(1, 2))$observed_steps
  expect_equal(st$time[st$group == 1], c(0, 1.5, 3))
  expect_equal(st$observed[st$group == 1], c(0, 1, 1))
})

test_that("the segment a patient leaves in is scored with the hazard before it", {
  f <- oe_forest()
  # Patient 1 (exit 1.5) had 0.1 in the first segment; give the second a different,
  # missing value, as the forest does, and the first a new one to carry.
  f$hazard.oob[1, 1] <- 0.5
  oe <- oe_run(f, groups = 2L, edges = c(1, 2))
  # At 0.5, patient 1 now ranks with patient 4 in group 2.
  b <- oe$bands[oe$bands$group == 2, ]
  # Band 1 to 2: patient 1's half year at the carried 0.5, patient 4's year at 0.4.
  expect_equal(b$expected[1], 0.5 * 0.5 + 0.4)
  expect_equal(b$carried_time, c(0.5, 0))
  expect_equal(b$unscored_time, c(0, 0))
  expect_gt(oe$carried_share, 0)
})

test_that("a death before the first grid time is counted before the landmark, not ranked", {
  f <- oe_forest()
  f$yvar$stop[f$id == "004"] <- 0.5    # patient 4 (id "004") now dies at 0.5, in the first segment
  f$hazard.oob[4, ] <- NA
  oe <- suppressWarnings(oe_run(f, groups = 2L, edges = 2, landmark = 0))
  expect_identical(c(oe$n_at_risk, oe$n_ranked, oe$n_unranked), c(3L, 3L, 0L))
  expect_identical(oe$deaths_before_landmark, 1L)
})

test_that("observed steps stop at the last grid time", {
  f <- oe_forest()
  f$yvar$stop[f$id == "001"] <- 3.5    # patient 4 dies after the grid ends
  st <- oe_run(f, groups = 2L, edges = c(1, 2))$observed_steps
  expect_true(all(st$time <= 3))
  expect_false(is.unsorted(st$time[st$group == 2]))
})

# A forest of n patients with one row each, given entries, exits, deaths and a
# constant hazard per patient, NA where the right end is not reached.
oe_cohort <- function(entry, exit, event, h, g = 1:4) {
  haz <- outer(h, g, function(x, t) x)
  haz[outer(exit, g, "<")] <- NA
  n <- length(exit)
  structure(list(time.interest = g, hazard.oob = haz, ensemble.id = seq_len(n), id = factor(seq_len(n)),
                 yvar = data.frame(start = entry, stop = exit, event = event)),
            class = "rhf")
}

test_that("a patient not yet in follow-up at the landmark is not ranked, and adds no time", {
  # 20 patients from 0, and 20 who enter at 1.5; all followed to 4, no deaths.
  f <- oe_cohort(entry = rep(c(0, 1.5), each = 20), exit = rep(4, 40), event = rep(0, 40),
                 h = rep(seq(0.1, 0.2, length.out = 20), 2))
  oe <- hvtiRtemplates:::.rhf_observed_expected(f, landmark = 1, groups = 2L, edges = c(2, 3))
  expect_identical(oe$n_at_risk, 20L)
  expect_identical(oe$n_ranked, 20L)
  # Ten patients a group, each in follow-up for the whole year from 1 to 2.
  expect_equal(oe$bands$person_time[oe$bands$lo == 1], c(10, 10))
  late <- oe_cohort(entry = rep(1.5, 20), exit = rep(4, 20), event = rep(0, 20), h = seq(0.1, 0.2, length.out = 20))
  expect_error(hvtiRtemplates:::.rhf_observed_expected(late, landmark = 1, groups = 2L), "0 patients can be ranked")
})

test_that("no figure step stands for a death with fewer than min_group at risk", {
  # 20 patients in two groups of 10; deaths at 1.5 (10 at risk), 3.2 and 3.6 (1 or 2 at risk).
  exit <- c(1.5, 3.2, 3.6, rep(4, 7), 1.5, 3.2, 3.6, rep(2.5, 7))
  event <- c(1, 1, 1, rep(0, 7), 1, 1, 1, rep(0, 7))
  h <- c(seq(0.1, 0.19, by = 0.01), seq(0.3, 0.39, by = 0.01))
  # Edge 2 lies past the 1.5 cutoff, which warns; the warning has its own test.
  oe <- suppressWarnings(hvtiRtemplates:::.rhf_observed_expected(oe_cohort(rep(0, 20), exit, event, h),
                                                                 groups = 2L, edges = 2))
  # Each group keeps 10 at risk only to its death at 1.5 (9 remain after it): no later step.
  expect_true(all(oe$km$at_risk >= 10))
  expect_false(any(c(3.2, 3.6) %in% oe$km$time))
  expect_false(any(c(3.2, 3.6) %in% oe$observed_steps$time))
  expect_true(all(oe$cumulative$time <= oe$cutoff[oe$cumulative$group]))
  expect_equal(oe$cutoff, c(1.5, 1.5))
  # The death at 1.5, with all 10 at risk, is drawn; the band table still counts all three.
  expect_true(1.5 %in% oe$observed_steps$time)
  expect_equal(sum(oe$bands$observed[oe$bands$group == 1]), 3)
})

test_that("a gap inside a patient's follow-up stops the check, naming the count and one id", {
  f <- oe_forest()
  # Patient 1 (id "001") is followed 0 to 1, then 1.5 to 3: out of follow-up from 1 to 1.5.
  i <- which(f$id == "001")
  f$yvar$start[i] <- 1.5
  f$yvar <- rbind(f$yvar, data.frame(start = 0, stop = 1, event = 0))
  f$id <- factor(c(as.character(f$id), "001"))
  expect_error(oe_run(f), "1 patient has a gap .*row 1 of hazard.oob\\).*contiguous, carry-forward")
  expect_error(oe_run(f), "^(?!.*001).*$", perl = TRUE)
  # Contiguous rows for the same patient are accepted.
  f$yvar$start[i] <- 1
  expect_no_error(oe_run(f, groups = 2L, edges = c(1, 2)))
})

test_that("no automatic band edge is a death time with fewer than min_group at risk", {
  # Two groups of 10, six deaths, five bands. The 0.8 quantile of the death times is
  # the low group's death at 7.8371234, with one patient of that group still at risk.
  exit <- c(2.2, 3.3, 7.8371234, rep(5, 7), 2.5, 4.1, 8.6, rep(9, 7))
  event <- rep(c(1, 1, 1, rep(0, 7)), 2)
  h <- c(seq(0.1, 0.19, by = 0.01), seq(0.3, 0.39, by = 0.01))
  oe <- hvtiRtemplates:::.rhf_observed_expected(oe_cohort(rep(0, 20), exit, event, h, g = 1:9), groups = 2L,
                                                bands = 5L)
  interior <- oe$edges[-c(1L, length(oe$edges))]
  expect_false(7.8371234 %in% oe$edges)
  grp <- rep(1:2, each = 10)
  for (e in interior) {
    expect_true(all(tapply(exit >= e, grp, sum) >= 10), info = format(e))
  }
  # Every interior edge is a grid time.
  expect_true(all(interior %in% 1:9))
})

test_that("an OE_EDGES edge where a group has fewer than min_group at risk warns", {
  exit <- c(2.2, 3.3, 7.8371234, rep(5, 7), 2.5, 4.1, 8.6, rep(9, 7))
  event <- rep(c(1, 1, 1, rep(0, 7)), 2)
  h <- c(seq(0.1, 0.19, by = 0.01), seq(0.3, 0.39, by = 0.01))
  f <- oe_cohort(rep(0, 20), exit, event, h, g = 1:9)
  expect_warning(hvtiRtemplates:::.rhf_observed_expected(f, groups = 2L, edges = c(2, 7.8371234)),
                 "1 OE_EDGES edge falls where fewer than 10")
  # The edge is kept: the analyst's numbers are used as given.
  oe <- suppressWarnings(hvtiRtemplates:::.rhf_observed_expected(f, groups = 2L, edges = c(2, 7.8371234)))
  expect_true(7.8371234 %in% oe$edges)
  expect_no_warning(hvtiRtemplates:::.rhf_observed_expected(f, groups = 2L, edges = 2))
})

test_that("nothing is drawn or printed at the last grid time, the cohort's last death", {
  # The last grid time, 9, has fewer than 10 of either group at risk.
  exit <- c(2.2, 3.3, 7.8371234, rep(5, 7), 2.5, 4.1, 8.6, rep(9, 7))
  event <- rep(c(1, 1, 1, rep(0, 7)), 2)
  h <- c(seq(0.1, 0.19, by = 0.01), seq(0.3, 0.39, by = 0.01))
  f <- oe_cohort(rep(0, 20), exit, event, h, g = 1:9)
  oe <- hvtiRtemplates:::.rhf_observed_expected(f, groups = 2L, bands = 2L)
  expect_false(9 %in% c(oe$bands$hi, oe$edges))
  grp <- rep(1:2, each = 10)
  for (r in which(oe$bands$open)) {
    expect_gte(sum(exit[grp == oe$bands$group[r]] >= oe$bands$hi[r]), 10)
  }
  # The last band still counts every death.
  expect_equal(sum(oe$bands$observed), 6)
  msg <- tryCatch(hvtiRtemplates:::.rhf_observed_expected(f, landmark = 9, groups = 2L), error = conditionMessage)
  expect_match(msg, "end of the forest's time grid")
  expect_false(grepl("9", msg, fixed = TRUE))
})

test_that("patients who leave before the first grid time are counted before the landmark, with their deaths", {
  # 20 patients followed to 4; three more leave at 0.5, two of them dead.
  exit <- c(rep(4, 20), 0.5, 0.5, 0.5)
  event <- c(rep(0, 18), 1, 1, 1, 1, 0)
  f <- oe_cohort(rep(0, 23), exit, event, h = c(seq(0.1, 0.29, by = 0.01), 0.5, 0.5, 0.5), g = 1:4)
  oe <- hvtiRtemplates:::.rhf_observed_expected(f, groups = 2L, edges = 2)
  expect_identical(c(oe$n_ranked, oe$n_unranked), c(20L, 0L))
  expect_identical(oe$deaths_before_landmark, 2L)
  expect_equal(sum(oe$bands$observed) + oe$deaths_before_landmark + oe$deaths_unranked, sum(event))
})

test_that("a short row nested inside a longer one is not read as a gap", {
  f <- oe_forest()
  # Patient 4 (id "004", row 0 to 3) gets two rows nested inside it, 0.5 to 1 and 1.2 to 2.5.
  f$yvar <- rbind(f$yvar, data.frame(start = c(0.5, 1.2), stop = c(1, 2.5), event = 0))
  f$id <- factor(c(as.character(f$id), "004", "004"))
  expect_no_error(oe_run(f, groups = 2L, edges = c(1, 2)))
})

test_that("ranked patients add no expected deaths before the first grid time, where none can die", {
  # A correctly specified forest: each patient's hazard is the truth, constant, and NA
  # wherever the patient does not reach a segment's right end. Band 1 E/O must be near 1.
  set.seed(20261216)
  n <- 3000
  h <- sample(c(0.5, 1, 2), n, replace = TRUE)
  t_event <- stats::rexp(n, h)
  exit <- pmin(t_event, 2)
  event <- as.numeric(t_event <= 2)
  g <- sort(exit[event == 1])[seq(150, sum(event), by = 150)]
  f <- oe_cohort(rep(0, n), exit, event, h, g = g)
  oe <- hvtiRtemplates:::.rhf_observed_expected(f, groups = 3L, edges = g[[4L]])
  b1 <- oe$bands[oe$bands$lo == min(oe$bands$lo), ]
  ratio <- sum(b1$expected) / sum(b1$observed)
  expect_gt(ratio, 0.85)
  expect_lt(ratio, 1.15)
})

test_that("a death before the first grid time is counted even when the patient entered after the landmark", {
  # 20 followed 0 to 4 with 3 deaths; 3 enter at 0.2 and die at 0.5; 20 enter at 0.3 and run to 4.
  entry <- c(rep(0, 20), rep(0.2, 3), rep(0.3, 20))
  exit <- c(rep(4, 17), 2.5, 3, 3.5, rep(0.5, 3), rep(4, 20))
  event <- c(rep(0, 17), 1, 1, 1, rep(1, 3), rep(0, 20))
  f <- oe_cohort(entry, exit, event, h = c(seq(0.1, 0.29, by = 0.01), rep(0.5, 3), seq(0.3, 0.49, by = 0.01)),
                 g = 1:4)
  oe <- hvtiRtemplates:::.rhf_observed_expected(f, groups = 2L, edges = 2)
  expect_identical(oe$deaths_before_landmark, 3L)
})

test_that("with counting moved to the first grid time, that time (the first death) is never shown", {
  # The first grid time, 1, is the cohort's first death; one patient dies there.
  exit <- c(1, rep(4, 20), 2.5, 3)
  event <- c(1, rep(0, 20), 1, 1)
  f <- oe_cohort(rep(0, 23), exit, event, h = c(0.5, seq(0.1, 0.32, length.out = 22)), g = c(1, 2.5, 3, 4))
  oe <- hvtiRtemplates:::.rhf_observed_expected(f, groups = 2L, edges = numeric())
  expect_identical(oe$deaths_before_landmark, 1L)
  shown <- c(oe$edges, oe$bands$lo, oe$bands$hi, oe$cumulative$time, oe$observed_steps$time, oe$km$time)
  expect_false(any(shown == 1))
  expect_identical(min(shown), 0)
})

test_that("a group whose cutoff is the first grid time shows nothing at it", {
  # The first grid time, 1, is the first death. A low-risk patient censored at 1.5 leaves
  # group 1 with 9 at risk past 1, so its cutoff is 1 itself.
  exit <- c(1, 1.5, rep(5, 9), 2, 3, rep(5, 8))
  event <- c(1, 0, rep(0, 9), 1, 1, rep(0, 8))
  h <- c(0.9, seq(0.1, 0.19, 0.01), seq(0.3, 0.39, 0.01))
  f <- oe_cohort(rep(0, 21), exit, event, h, g = c(1, 2, 3, 5))
  oe <- hvtiRtemplates:::.rhf_observed_expected(f, groups = 2L)
  expect_identical(oe$deaths_before_landmark, 1L)
  shown <- c(oe$edges, oe$bands$lo, oe$bands$hi, oe$cumulative$time, oe$observed_steps$time, oe$km$time)
  expect_false(any(shown == 1))
})

test_that("an OE_EDGES band a group cannot fill with 10 at risk merges into that group's open band", {
  exit <- c(2.2, 3.3, 7.8, rep(5, 7), 2.5, 4.1, 8.6, rep(9, 7))
  event <- rep(c(1, 1, 1, rep(0, 7)), 2)
  f <- oe_cohort(rep(0, 20), exit, event, c(seq(0.1, 0.19, 0.01), seq(0.3, 0.39, 0.01)), g = 1:9)
  oe <- suppressWarnings(hvtiRtemplates:::.rhf_observed_expected(f, groups = 2L, edges = c(3, 6, 8)))
  expect_true(all(oe$bands$at_risk >= 10))
  # Nothing is lost: each group's bands still sum to all of its deaths after the landmark.
  expect_equal(sum(oe$bands$observed), sum(event))
  expect_warning(hvtiRtemplates:::.rhf_observed_expected(f, groups = 2L, edges = c(3, 6, 8)), "merged into one")
})

test_that("at risk at a band's start leaves out the patients who died at it", {
  # Two of group 1 die at 2, the band edge: their deaths are in the band before, and they
  # are not at risk in the band after.
  exit <- c(2, 2, rep(4, 38))
  event <- c(1, 1, rep(0, 38))
  f <- oe_cohort(rep(0, 40), exit, event, c(seq(0.1, 0.29, 0.01), seq(0.3, 0.49, 0.01)), g = 1:4)
  b <- hvtiRtemplates:::.rhf_observed_expected(f, groups = 2L, edges = 2)$bands
  expect_equal(b$at_risk[b$group == 1], c(20, 18))
  expect_equal(b$observed[b$group == 1], c(2, 0))
})

test_that("a missing OE_LANDMARK is refused with the usual message", {
  expect_error(oe_run(oe_forest(), landmark = NA_real_), "OE_LANDMARK must be one number")
  expect_error(oe_run(oe_forest(), landmark = NaN), "OE_LANDMARK must be one number")
})
