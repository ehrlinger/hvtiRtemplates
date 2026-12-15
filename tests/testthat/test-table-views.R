test_that(".table_views turns a column:bucket row into a labeled copy in that bucket", {
  d <- data.frame(id = 1:4, nyha = c(1, 2, 3, 2), age = c(60, 70, 65, 80))
  attr(d$nyha, "label") <- "NYHA class"
  out <- .table_views(d, list(Symptoms = c("nyha", "age"), Class = "nyha:categorical"), by = NULL)
  expect_identical(out$groups, list(Symptoms = c("nyha", "age"), Class = "nyha__categorical"))
  expect_identical(out$data$nyha__categorical, d$nyha)
  expect_identical(attr(out$data$nyha__categorical, "label"), "NYHA class")
  expect_identical(out$added$categorical, "nyha__categorical")
  expect_identical(out$added$continuous, character(0))
  expect_identical(out$views, c(nyha__categorical = "nyha"))
})

test_that(".table_views leaves GROUPS without views as it was", {
  d <- data.frame(age = 1:3)
  groups <- list(A = "age")
  out <- .table_views(d, groups)
  expect_identical(out$groups, groups)
  expect_identical(out$data, d)
  expect_length(out$views, 0L)
})

test_that(".table_views refuses a repeated row, a bad bucket, an unknown column, BY and a taken name", {
  d <- data.frame(age = 1:3, grp = c(1, 2, 1), age__binary = 0)
  expect_error(.table_views(d, list(A = "age", B = "age")), "more than once.*age:categorical")
  expect_error(.table_views(d, list(A = "age:ordinal")), "continuous, binary or categorical")
  expect_error(.table_views(d, list(A = "age:a:b")), "continuous, binary or categorical")
  expect_error(.table_views(d, list(A = "wt:continuous")), "wt, which is not a column")
  expect_error(.table_views(d, list(A = "grp:categorical"), by = "grp"), "which is BY")
  expect_error(.table_views(d, list(A = "age:binary")), "already has a column named age__binary")
})

test_that("a view's copy takes its column's value_labels.yml and table_labels.yml entries", {
  root <- withr::local_tempdir()
  writeLines(c("nyha:", "  1: I", "  2: II", "  3: III", "  4: IV"), file.path(root, "value_labels.yml"))
  writeLines("nyha: NYHA class", file.path(root, "table_labels.yml"))
  d <- data.frame(nyha = c(1, 2, 3, 4, 2), nyha__categorical = c(1, 2, 3, 4, 2))
  out <- .table_labels(d, c("nyha", "nyha__categorical"), root, keep_codes = "nyha",
                       views = c(nyha__categorical = "nyha"))
  # The plain row is continuous and keeps its codes; the categorical view prints the study's level text.
  expect_true(is.numeric(out$data$nyha))
  expect_identical(levels(out$data$nyha__categorical), c("I", "II", "III", "IV"))
  expect_identical(attr(out$data$nyha__categorical, "label"), "NYHA class")
  expect_identical(attr(out$data$nyha, "label"), "NYHA class")
})

test_that(".table_views keeps a column whose exact name has a colon, rather than reading it as a view", {
  # Round-3 review of #838: with real columns `age:continuous` and `age`, the row "age:continuous" became a
  # copy of `age`, and its median moved from 26 to 76.
  d <- data.frame(`age:continuous` = c(25, 26, 27), age = c(75, 76, 77), nyha = c(1, 2, 3), check.names = FALSE)
  groups <- list(A = c("age", "age:continuous"))
  out <- .table_views(d, groups)
  expect_identical(out$groups, groups)
  expect_identical(out$data, d)
  expect_length(out$views, 0L)
  # A real view beside it is still a view, and the literal column is left alone.
  out <- .table_views(d, list(A = c("age", "age:continuous"), B = "nyha:categorical"))
  expect_identical(out$groups$A, c("age", "age:continuous"))
  expect_identical(out$views, c(nyha__categorical = "nyha"))
  expect_identical(stats::median(out$data[["age:continuous"]]), 26)
})
