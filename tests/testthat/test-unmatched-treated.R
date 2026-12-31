# .unmatched_treated(): cm-match's table of the treated patients the match kept beside those it left out.

# Eight matched and six unmatched treated patients, then two controls, who belong in neither column.
unmatched_fixture <- function() {
  data.frame(
    treated = rep(c(TRUE, FALSE), c(14L, 2L)),
    match = c(rep(c(1L, 0L), c(8L, 6L)), 1L, 0L),
    ps = c(rep(0.5, 8L), rep(0.75, 6L), 0.5, 0.25),
    age = c(60:67, 80:85, 20, 21),
    chf = c(0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 1, 1),
    dm = c(rep(FALSE, 10L), rep(TRUE, 4L), TRUE, TRUE),
    sex = c(rep(c("Female", "Male"), c(6L, 2L)), rep(c("Female", "Male"), c(1L, 5L)), "Male", "Male"),
    nyha = c(rep(c("I", "II"), 4L), "I", rep("III", 5L), "I", "I")
  )
}
unmatched_table <- function(d, covariates) .unmatched_treated(d, d$treated, covariates)
smd_of <- function(tab, v) tab[tab$Variable == v, 4L]

test_that("each variable is described in the matched and the unmatched treated patients, and controls in neither", {
  tab <- unmatched_table(unmatched_fixture(), c("age", "chf", "dm", "nyha"))
  expect_named(tab, c("Variable", "Matched (n = 8)", "Unmatched (n = 6)", "Std. difference"))
  row <- function(v) unname(unlist(tab[tab$Variable == v, 2:3]))
  expect_identical(row("Propensity score"), c("0.50 (0.00)", "0.75 (0.00)"))
  expect_identical(row("age"), c("63.5 (2.4)", "82.5 (1.9)"))
  expect_identical(row("chf"), c("2 (25%)", "4 (67%)"))
  expect_identical(row("dm"), c("0 (0%)", "4 (67%)"))
  expect_identical(row("nyha: III"), c("0 (0%)", "5 (83%)"))
})

test_that("a numeric or 0/1 variable's difference is unmatched minus matched, sign included", {
  d <- unmatched_fixture()
  tab <- unmatched_table(d, c("age", "chf"))
  a <- split(d$age[d$treated], d$match[d$treated])
  want <- (mean(a[["0"]]) - mean(a[["1"]])) / sqrt((var(a[["0"]]) + var(a[["1"]])) / 2)
  expect_equal(as.numeric(smd_of(tab, "age")), want, tolerance = 1e-3)
  # More common in the unmatched, 4 of 6 against 2 of 8, so positive.
  p <- c(4 / 6, 2 / 8)
  expect_equal(as.numeric(smd_of(tab, "chf")), (p[1L] - p[2L]) / sqrt(sum(p * (1 - p)) / 2), tolerance = 1e-3)
  d$chf <- 1 - d$chf
  expect_lt(as.numeric(smd_of(unmatched_table(d, "chf"), "chf")), 0)
})

test_that("a variable with named levels shows a size with no sign, once, whichever way its levels sort", {
  # Female is the less common in the unmatched. ps_stddiff() signs by the last level, so its sign printed on the first
  # level's row said the opposite of the percentages beside it.
  d <- unmatched_fixture()
  p <- c(1 / 6, 6 / 8)
  size <- abs(p[1L] - p[2L]) / sqrt(sum(p * (1 - p)) / 2)
  tab <- unmatched_table(d, "sex")
  expect_equal(as.numeric(smd_of(tab, "sex: Female")), size, tolerance = 1e-3)
  expect_identical(smd_of(tab, "sex: Male"), "")
  d$sex <- factor(d$sex, levels = c("Male", "Female"))
  tab <- unmatched_table(d, "sex")
  expect_equal(as.numeric(smd_of(tab, "sex: Male")), size, tolerance = 1e-3)
  expect_identical(smd_of(tab, "sex: Female"), "")

  # Three levels, against ps_stddiff() on the treated patients alone.
  three <- unmatched_table(d, "nyha")
  treated <- transform(d[d$treated, ], out = match == 0L)
  want <- hvtiRpropensity::ps_stddiff(treated, "out", categorical_cols = "nyha", treated_level = TRUE)$tables$stddiff$stddiff
  expect_equal(as.numeric(smd_of(three, "nyha: I")), abs(want), tolerance = 1e-3)
  expect_identical(three[three$Variable %in% c("nyha: II", "nyha: III"), 4L], c("", ""))
})

test_that("a difference that has no value says so, without a warning naming a column the study does not have", {
  d <- unmatched_fixture()
  # Three levels, none in both groups: ps_stddiff() warns, naming the column by the helper's own name for it.
  d$valve <- c(rep(c("a", "b"), 4L), rep("c", 6L), "a", "a")
  expect_silent(tab <- unmatched_table(d, "valve"))
  expect_identical(smd_of(tab, "valve: a"), "not estimable")
  # The score does not vary within either group.
  expect_identical(smd_of(tab, "Propensity score"), "not estimable")
})

test_that("a variable with one value in every patient differs by 0, whatever its type", {
  d <- unmatched_fixture()
  d$one <- 1
  d$five <- 5
  d$site <- "a"
  tab <- unmatched_table(d, c("one", "five", "site"))
  expect_identical(tab[tab$Variable %in% c("one", "five", "site: a"), 4L], rep("0.000", 3L))
})

test_that("a group under 5 is not described, and the other one still is", {
  d <- unmatched_fixture()
  four_unmatched <- unmatched_table(d[c(1:12, 15:16), ], c("age", "sex"))
  expect_named(four_unmatched, c("Variable", "Matched (n = 8)", "Unmatched (n = 4)", "Std. difference"))
  expect_setequal(four_unmatched[[3L]], "fewer than 5")
  expect_identical(four_unmatched[four_unmatched$Variable == "age", 2L], "63.5 (2.4)")
  expect_setequal(four_unmatched[[4L]], c("not estimable", ""))
  four_matched <- unmatched_table(d[c(1:4, 9:16), ], "age")
  expect_setequal(four_matched[[2L]], "fewer than 5")
  expect_identical(four_matched[four_matched$Variable == "age", 3L], "82.5 (1.9)")
  expect_setequal(four_matched[[4L]], "not estimable")
  none <- unmatched_table(d[c(1:8, 15:16), ], "age")
  expect_identical(none$Variable, "Every treated patient was matched")
})

test_that("a missing value is left out of its own variable's figures and counted, and the minimum counts what is left", {
  d <- unmatched_fixture()
  d$age[1L] <- NA
  d$nyha[9L] <- NA   # the one unmatched patient in class I
  tab <- unmatched_table(d, c("age", "nyha"))
  expect_match(tab[tab$Variable == "age", 2L], "^64.0 .*, 1 missing$")
  expect_match(tab[tab$Variable == "nyha: III", 3L], "^5 \\(100%\\), 1 missing$")
  # Six unmatched patients, one with a value: its mean would be that patient's age.
  d$age[9:13] <- NA
  tab <- unmatched_table(d, "age")
  expect_identical(tab[tab$Variable == "age", 3L], "fewer than 5, 5 missing")
  expect_identical(smd_of(tab, "age"), "not estimable")
  # A missing value held as a level of the factor is still a missing value.
  d$nyha <- addNA(factor(d$nyha))
  expect_false(any(grepl("NA|NaN", unlist(unmatched_table(d, "nyha")))))
})

test_that("a variable is typed on every scored patient, as ps_match() types it for the balance table", {
  d <- unmatched_fixture()
  d$count <- d$chf
  d$count[d$treated == FALSE] <- 3   # 0 or 1 in the treated, a count in the cohort
  tab <- unmatched_table(d, "count")
  expect_match(tab[tab$Variable == "count", 2L], "^0[.]")
})

test_that("a variable on a small scale keeps the digits that tell the groups apart", {
  d <- unmatched_fixture()
  d$dose <- d$age / 10000
  tab <- unmatched_table(d, "dose")
  expect_identical(unname(unlist(tab[tab$Variable == "dose", 2:3])), c("0.00635 (0.00024)", "0.00825 (0.00019)"))
})
