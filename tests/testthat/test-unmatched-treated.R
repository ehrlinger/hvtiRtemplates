# .unmatched_treated(): cm-match's table of the treated patients the match kept beside those it left out.
unmatched_fixture <- function() {
  data.frame(
    match = rep(c(1L, 0L), c(8L, 6L)),
    ps = c(rep(0.5, 8L), rep(0.75, 6L)),
    age = c(60:67, 80:85),
    chf = c(0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 0, 0),
    dm = c(rep(FALSE, 10L), rep(TRUE, 4L)),
    nyha = c(rep(c("I", "II"), 4L), "I", rep("III", 5L))
  )
}

test_that("each variable is described in the matched and the unmatched treated patients", {
  tab <- .unmatched_treated(unmatched_fixture(), c("age", "chf", "dm", "nyha"))
  expect_named(tab, c("Variable", "Matched (n = 8)", "Unmatched (n = 6)", "Std. difference"))
  row <- function(v) unname(unlist(tab[tab$Variable == v, 2:3]))
  expect_identical(row("Propensity score"), c("0.50 (0.00)", "0.75 (0.00)"))
  expect_identical(row("age"), c("63.5 (2.4)", "82.5 (1.9)"))
  expect_identical(row("chf"), c("2 (25%)", "4 (67%)"))
  expect_identical(row("dm"), c("0 (0%)", "4 (67%)"))
  expect_identical(row("nyha: III"), c("0 (0%)", "5 (83%)"))
})

test_that("the standardized difference is unmatched minus matched, once per variable", {
  d <- unmatched_fixture()
  tab <- .unmatched_treated(d, c("age", "nyha"))
  a <- split(d$age, d$match)
  want <- (mean(a[["0"]]) - mean(a[["1"]])) / sqrt((var(a[["0"]]) + var(a[["1"]])) / 2)
  expect_equal(as.numeric(tab[tab$Variable == "age", 4L]), want, tolerance = 1e-3)
  expect_identical(tab[[4L]][tab$Variable %in% c("nyha: II", "nyha: III")], c("", ""))
  expect_match(tab[[4L]][tab$Variable == "nyha: I"], "^-?[0-9.]+$")
})

test_that("a difference that has no value says so, without a warning naming a column the study does not have", {
  d <- unmatched_fixture()
  d$valve <- rep(c("a", "b"), c(8L, 6L))
  expect_silent(tab <- .unmatched_treated(d, "valve"))
  # Neither the constant score nor a variable whose groups share no level can be standardized.
  expect_identical(tab[tab$Variable == "Propensity score", 4L], "not estimable")
  expect_identical(tab[tab$Variable == "valve: a", 4L], "not estimable")
})

test_that("a group under 5 is counted, not described: its mean would be close to one patient's value", {
  d <- unmatched_fixture()
  few <- .unmatched_treated(d[c(1:8, 9:12), ], "age")
  expect_identical(few$Variable, "Not described: fewer than 5 patients in a group")
  expect_named(few, c("Variable", "Matched (n = 8)", "Unmatched (n = 4)", "Std. difference"))
  expect_false(any(grepl("8[0-9]", unlist(few[-1L]))))
  none <- .unmatched_treated(d[1:8, ], "age")
  expect_identical(none$Variable, "Every treated patient was matched")
})

test_that("a missing value is left out of its own variable's figures, and counted", {
  d <- unmatched_fixture()
  d$age[1L] <- NA
  d$nyha[9L] <- NA   # the one unmatched patient in class I
  tab <- .unmatched_treated(d, c("age", "nyha"))
  expect_match(tab[tab$Variable == "age", 2L], "^64.0 .*, 1 missing$")
  expect_match(tab[tab$Variable == "nyha: III", 3L], "^5 \\(100%\\), 1 missing$")
})
