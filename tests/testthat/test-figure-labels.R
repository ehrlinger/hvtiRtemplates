# .spread_labels(): the ac figure's curve names, kept from printing over each other
# (Austin's request of 2026-12-08).

test_that("labels already a gap apart stay where they are", {
  expect_equal(.spread_labels(c(80, 20, 50), gap = 6, lower = 0, upper = 100), c(80, 20, 50))
})

test_that("two labels too close move apart evenly about their middle, keeping their order", {
  expect_equal(.spread_labels(c(52, 50), gap = 6), c(54, 48))
  expect_equal(.spread_labels(c(50, 50), gap = 6), c(47, 53))
})

test_that("a cluster that reaches a neighbor once spread takes it in too", {
  out <- .spread_labels(c(44, 50, 51), gap = 6)
  expect_true(all(diff(sort(out)) >= 6 - 1e-9))
  expect_identical(order(out), 1:3)
  # The three are centered where they stood on average.
  expect_equal(mean(out), mean(c(44, 50, 51)))
})

test_that("the panel's edges push labels back inside, still a gap apart", {
  out <- .spread_labels(c(96, 96, 96), gap = 6, lower = 3, upper = 97)
  expect_equal(out, c(85, 91, 97))
  out <- .spread_labels(c(1, 2), gap = 6, lower = 3, upper = 97)
  expect_equal(out, c(3, 9))
})

test_that("labels that cannot fit a gap apart share the room evenly", {
  expect_equal(.spread_labels(c(50, 50, 50), gap = 60, lower = 0, upper = 100), c(0, 50, 100))
})

test_that("a missing position stays missing, and one label or none passes through", {
  expect_equal(.spread_labels(c(50, NA, 51), gap = 6), c(47.5, NA, 53.5))
  expect_equal(.spread_labels(42, gap = 6, lower = 0, upper = 100), 42)
  expect_equal(.spread_labels(numeric(0), gap = 6), numeric(0))
})

test_that("labels keep the order of what they name, not of where they would stand", {
  # The review of #764: curves ending at 91% and 89% put their labels below and above
  # them, at 87 and 93, which named each curve with the other's label.
  out <- .spread_labels(c(87, 93), gap = 6, lower = 3, upper = 97, by = c(91, 89))
  expect_gt(out[[1]], out[[2]])
  expect_gte(out[[1]] - out[[2]], 6)
  expect_equal(mean(out), 90)
  # Already in order and a gap apart, they stay put.
  expect_equal(.spread_labels(c(20, 80), gap = 6, by = c(10, 90)), c(20, 80))
  # A missing `by` leaves its label missing.
  expect_equal(.spread_labels(c(20, 80), gap = 6, by = c(NA, 90)), c(NA, 80))
})
