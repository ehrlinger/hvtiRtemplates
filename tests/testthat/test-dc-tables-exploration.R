# dc-tables' Exploration pairs, run chunk by chunk on the hazard chain's synthetic cohort.

dc_tables_src <- function() readLines(hazard_template("dc-tables"), warn = FALSE)  # nolint: object_usage_linter.

dc_tables_explore_env <- function(.local_envir = parent.frame()) {
  root <- hazard_study(.local_envir = .local_envir)  # nolint: object_usage_linter.
  env <- hazard_env(root)  # nolint: object_usage_linter.
  choices <- list(GROUPS = list(Demography = c("age", "male", "other")), BY = NULL)
  labels <- c("setup", "edit-study-choices", "tbl-data", "helpers", "table-labels")
  utils::capture.output(hazard_run("dc-tables", labels, env, choices))  # nolint: object_usage_linter.
  env
}

test_that("dc-tables' Exploration ships six switched-off chunks that save nothing and carry no EDIT marker", {
  src <- dc_tables_src()
  from <- grep("^## Exploration$", src)
  to <- grep("^#\\| label: provenance$", src)
  expect_length(from, 1L)
  expect_false(any(grepl("save_figure\\(|record_exhibit\\(|save_hv_table|EDIT:|label: (tbl|fig)-", src[from:to])))
  for (lab in c(rbind(paste0("explore-", 1:3), paste0("explore-", 1:3, "-table")))) {
    at <- grep(paste0("^#\\| label: ", lab, "$"), src)
    expect_length(at, 1L)
    expect_identical(src[at + 1L], "#| eval: false", info = lab)
  }
})

test_that("a dc-tables Exploration pair switched on tabulates a subset by a new grouping and saves nothing", {
  env <- dc_tables_explore_env()
  before <- list.files(env$.root, recursive = TRUE)
  utils::capture.output(hazard_run("dc-tables", c("explore-1", "explore-1-table"), env))
  expect_identical(env$.rows, c("age", "male", "other"))
  expect_identical(env$.buckets$continuous, "age")
  expect_s3_class(env$.tbl, "gtsummary")
  expect_false(exists("tbl", envir = env, inherits = FALSE))
  # A grouping made in the pair.
  env$.x <- env$d_table[env$d_table$age >= 40, ]
  env$.x$older <- ifelse(env$.x$age >= 65, "65 and older", "under 65")
  env$.by <- "older"
  env$.rows <- c("x1", "male")
  env$.buckets <- lapply(env$classify_buckets(env$.x, env$.rows, list()), intersect, y = env$.rows)
  utils::capture.output(hazard_run("dc-tables", "explore-1-table", env))
  expect_s3_class(env$.tbl, "gtsummary")
  expect_identical(list.files(env$.root, recursive = TRUE), before)
})

test_that("dc-tables' Exploration tables follow OVERALL", {
  env <- dc_tables_explore_env()
  env$COMPARE <- "none"
  for (i in 1:3) {
    chunks <- paste0("explore-", i, c("", "-table"))
    for (overall in c(TRUE, FALSE)) {
      env$OVERALL <- overall
      utils::capture.output(hazard_run("dc-tables", chunks[1L], env))
      env$.by <- "male"
      env$.rows <- "age"
      env$.buckets <- list(continuous = "age", binary = character(), categorical = character())
      utils::capture.output(hazard_run("dc-tables", chunks[2L], env))
      expect_identical(any(grepl("Overall", unlist(env$.tbl$table_styling$header$label), fixed = TRUE)), overall, info = chunks[2L])
    }
  }
})

test_that("a dc-tables Exploration pair refuses an identifier and flags a small group", {
  env <- dc_tables_explore_env()
  b <- list(continuous = character(), binary = "male", categorical = character())
  expect_error(env$explore_check(env$d_table, "male", b, by = "ccfid"), "identif")
  expect_error(env$explore_check(env$d_table, "ccfid", b), "identif")
  sub <- env$d_table
  sub$few <- ifelse(seq_len(nrow(sub)) <= 3L, "few", "many")
  note <- env$explore_check(sub, "male", b, by = "few")
  expect_match(note, "`few`", fixed = TRUE)
  expect_match(note, "fewer than 5 patients", fixed = TRUE)
})

test_that("a dc-tables Exploration pair takes the job's declared buckets, classifying only rows they do not name", {
  env <- dc_tables_explore_env()
  # male is 0/1, which the data rule reads as binary; a declared bucket says categorical.
  env$CONTINUOUS <- "age"
  env$BINARY <- character()
  env$CATEGORICAL <- "male"
  got <- env$explore_buckets(env$d_table, c("age", "male", "other"))
  expect_identical(got$categorical, "male")
  expect_identical(got$continuous, "age")
  expect_identical(got$binary, "other")
})

test_that("a dc-tables Exploration pair can add a row when the standard table carries an override", {
  env <- dc_tables_explore_env()
  # The standard table forces male categorical; the pair asks for x1, which no override names.
  env$OVERRIDES <- list(categorical = "male")
  env$CONTINUOUS <- "age"
  env$BINARY <- character()
  env$CATEGORICAL <- "male"
  got <- env$explore_buckets(env$d_table, c("male", "x1"))
  expect_identical(got$categorical, "male")
  expect_identical(got$continuous, "x1")
  # An override for a row the pair does classify still applies.
  env$CATEGORICAL <- character()
  env$OVERRIDES <- list(categorical = "male", continuous = "age")
  got <- env$explore_buckets(env$d_table, c("male", "x1"))
  expect_identical(got$categorical, "male")
})
