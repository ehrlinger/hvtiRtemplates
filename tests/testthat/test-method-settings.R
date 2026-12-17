# vignettes/articles/method-settings.R builds the method articles' settings tables from the templates' EDIT: comments.
# vignettes/articles is in .Rbuildignore, so under R CMD check these skip; devtools::test() runs them, as it runs
# test-vignette-migration.R. dev/check-method-settings.R covers every article's tables on the checkout, in lint.yaml.
method_settings_path <- function() {
  path <- testthat::test_path("..", "..", "vignettes", "articles", "method-settings.R")
  testthat::skip_if_not(file.exists(path), "article helpers not in this tree")
  path
}

test_that("an EDIT: comment's code example stays out of the sid-clusters settings table (#875)", {
  path <- method_settings_path()
  source(path, local = TRUE)
  x <- withr::with_dir(dirname(path), method_settings("sid", "clusters"))
  expect_false(any(grepl("<-", x$About, fixed = TRUE)))
  expect_true(any(grepl("G&lt;K&gt;", x$About, fixed = TRUE)))
})

test_that("< and > are escaped in prose, even after an unpaired backtick, and left alone in a code span", {
  source(method_settings_path(), local = TRUE)
  expect_identical(method_settings_escape("column G<K>."), "column G&lt;K&gt;.")
  expect_identical(method_settings_escape("set `x <- 1` and a > b"), "set `x <- 1` and a &gt; b")
  expect_identical(method_settings_escape("ends in code `x<y`"), "ends in code `x<y`")
  expect_identical(method_settings_escape("a < b `c<d"), "a &lt; b `c&lt;d")
})

test_that("the cm-match ESTIMAND row keeps the ATT weights' population apart from the match's", {
  path <- method_settings_path()
  source(path, local = TRUE)
  x <- withr::with_dir(dirname(path), method_settings("cm", "match"))
  about <- x$About[x$Setting == "`ESTIMAND`"]
  expect_length(about, 1L)
  expect_match(about, "every scored treated patient", fixed = TRUE)
  expect_match(about, "unmatched", fixed = TRUE)
})
