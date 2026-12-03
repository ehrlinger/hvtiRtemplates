test_that("a P value has no leading zero", {
  p <- c(0.95, 0.9, 0.42, 0.15, 0.039, 0.0012, 0.0004, 0)
  expect_identical(.format_p(p), c(">.9", ".9", ".4", ".15", ".039", ".001", "<.001", "<.001"))
})

test_that("a missing or impossible P value prints as NA, not as a number", {
  expect_identical(.format_p(c(NA, -0.1, 1.2)), rep(NA_character_, 3))
})

test_that("the digits match hvtiRtables' tables", {
  skip_if_not_installed("hvtiRtables")
  tables_p <- get0(".format_p", envir = asNamespace("hvtiRtables"), inherits = FALSE)
  skip_if(is.null(tables_p), "this hvtiRtables has no .format_p()")
  # Away from the rounding boundaries, where hvtiRtables' half-up rounding (by
  # way of gtsummary) and R's round() can disagree on the last digit.
  p <- c(0.97, 0.63, 0.27, 0.173, 0.123, 0.0874, 0.0213, 0.00567, 0.00012)
  expect_identical(.format_p(p), tables_p(p))
})

template_lines <- function() {
  qmd <- list.files(system.file("templates", package = "hvtiRtemplates"), "[.]qmd$", recursive = TRUE, full.names = TRUE)
  if (!length(qmd)) qmd <- list.files(testthat::test_path("../../inst/templates"), "[.]qmd$", recursive = TRUE, full.names = TRUE)
  stats::setNames(lapply(qmd, readLines, warn = FALSE), basename(qmd))
}

test_that("no template prints a P value with format.pval(), which keeps the leading zero", {
  src <- template_lines()
  expect_gt(length(src), 0L)
  hits <- names(src)[vapply(src, function(x) any(grepl("format\\.pval\\(", x)), logical(1))]
  expect_identical(hits, character(0))
})

test_that("every template whose table prints a P value formats it with .format_p()", {
  src <- template_lines()
  # A P column in a printed table: life_table_tests()'s p_value, a stepwise
  # path's p_value, or an O/E frame's "p".
  prints_p <- vapply(src, function(x) any(grepl("life_table_tests\\(|\"p_value\"|\"p\"\\)\\]", x)), logical(1))
  expect_setequal(names(src)[prints_p], c("ac.qmd", "hm.qmd", "vt-survival_fit.qmd", "hs-concordance.qmd"))
  # Each table's own formatting statement, so a panel title's .format_p(r$p)
  # cannot stand in for the table's: reverting a table drops its statement.
  table_statement <- c(
    "ac.qmd"             = ".tests$p_value <- hvtiRtemplates:::.format_p(.tests$p_value)",
    "hm.qmd"             = ".path$p_value <- hvtiRtemplates:::.format_p(.path$p_value)",
    "vt-survival_fit.qmd"         = "p = hvtiRtemplates:::.format_p(p)",
    "hs-concordance.qmd" = "p = hvtiRtemplates:::.format_p(p)"
  )
  unformatted <- names(table_statement)[!vapply(names(table_statement), function(f) {
    any(grepl(table_statement[[f]], src[[f]], fixed = TRUE))
  }, logical(1))]
  expect_identical(unformatted, character(0))
})
