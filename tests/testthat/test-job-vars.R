# The VARS hook of read_job_data(), with stub pieces: no dependency on
# hvtiRdatabuild's actions, only on the "vars_actions" attribute they write.
# Invented values; no identifier value appears in any message.

vd <- data.frame(ccfid = 1:6, MRN = 101:106, age = c(15, 40, 55, NA, 70, 80), hx_chf = c(0L, 1L, NA, 0L, 1L, NA))

vars_study <- function(data = vd, .local_envir = parent.frame()) {
  root <- withr::local_tempdir(.local_envir = .local_envir)
  suppressMessages(hvtiRutilities::study_setup(root, "Vars", 1L, adopt = TRUE, cleanup = FALSE, renv = FALSE))
  utils::write.csv(data, file.path(hvtiRutilities::study_dir("datasets", root), "built.csv"), row.names = FALSE)
  suppressMessages(hvtiRutilities::register_data(root = root, file = "built.csv"))
  hvtiRutilities::study_config(start = root)
}

stub_act <- function(d, action, inputs, into = character(), fills = character(), n_set = 0L, args = list()) {
  attr(d, "vars_actions") <- c(attr(d, "vars_actions", exact = TRUE), list(list(
    action = action, inputs = inputs, into = into, fills = fills, args = args, n_set = as.integer(n_set),
    status = "applied"
  )))
  d
}

# An aggregate: the mean age of every row it is given.
vars_mean <- function(d) {
  d$age_mean <- mean(d$age, na.rm = TRUE)
  stub_act(d, "stub_mean", "age", into = "age_mean", n_set = nrow(d))
}

# A fill: the missing hx_chf set to the share of 1s among the rows it is given.
vars_fill <- function(d) {
  d$hx_chf[is.na(d$hx_chf)] <- mean(d$hx_chf, na.rm = TRUE)
  stub_act(d, "stub_fill", "hx_chf", fills = "hx_chf", n_set = 2L)
}

whole_mean <- mean(vd$age, na.rm = TRUE)

test_that("VARS runs on the whole study dataset, before WHERE", {
  cfg <- vars_study()
  out <- read_job_data(cfg, id_col = "ccfid", where = quote(age >= 60), vars = "vars_mean")
  expect_identical(out$data$ccfid, c(5L, 6L))
  expect_equal(out$data$age_mean, rep(whole_mean, 2L))
  # MRN was dropped before the pieces ran: a piece never sees an identifier.
  expect_false("MRN" %in% names(out$data))
})

test_that("a fill replaces missing values with whole-build values, and pieces run in order", {
  cfg <- vars_study()
  out <- read_job_data(cfg, id_col = "ccfid", where = quote(age >= 55), vars = c("vars_fill", "vars_mean"))
  expect_identical(out$data$ccfid, c(3L, 5L, 6L))
  expect_equal(out$data$hx_chf, c(0.5, 1, 0.5))
  sel <- attr(out$record, "selection")
  expect_identical(sel$vars$pieces, c("vars_fill", "vars_mean"))
  expect_identical(names(sel$vars$actions), c("vars_fill", "vars_mean"))
  expect_identical(sel$vars$actions$vars_mean[[1]]$into, "age_mean")
  expect_match(sel$vars$digest, "^[0-9a-f]{64}$")
  expect_identical(names(sel$vars$digest), c("vars_fill", "vars_mean"))
  # The attribute does not travel on the data.
  expect_null(attr(out$data, "vars_actions"))
})

test_that("About this run lists one row per action, without values", {
  cfg <- vars_study()
  out <- read_job_data(cfg, id_col = "ccfid", vars = c("vars_fill", "vars_mean"))
  rows <- out$record$value[out$record$step == "Vars"]
  expect_identical(rows, c("`vars_fill`: stub_fill(`hx_chf`) -> `hx_chf`, 2 set",
                           "`vars_mean`: stub_mean(`age`) -> `age_mean`, 6 set"))
  # Before the WHERE rows, since VARS runs first.
  expect_lt(which(out$record$step == "Vars")[1], which(out$record$step == "Rows kept"))
})

test_that("VARS = NULL leaves the selection exactly as it was", {
  cfg <- vars_study()
  plain <- read_job_data(cfg, id_col = "ccfid", where = quote(age >= 18))
  null <- read_job_data(cfg, id_col = "ccfid", where = quote(age >= 18), vars = NULL)
  expect_identical(attr(null$record, "selection"), attr(plain$record, "selection"))
  expect_false("vars" %in% names(attr(plain$record, "selection")))
  expect_identical(null$record, plain$record)
})

test_that("a downstream job replays VARS, and stops when the pieces changed", {
  cfg <- vars_study()
  up <- read_job_data(cfg, id_col = "ccfid", where = quote(age >= 18), vars = "vars_mean")
  lineage <- list(selection = attr(up$record, "selection"))
  down <- hvtiRtemplates:::.read_upstream_job_data(cfg, lineage, list())
  expect_equal(down$job_data$data$age_mean, up$data$age_mean)

  # Same record, other values: only the digest can see it.
  local({
    vars_mean <- function(d) {
      d$age_mean <- median(d$age, na.rm = TRUE)
      stub_act(d, "stub_mean", "age", into = "age_mean", n_set = nrow(d))
    }
    expect_error(hvtiRtemplates:::.read_upstream_job_data(cfg, lineage, list()),
                 "vars pieces \\(`vars_mean`\\) changed .* write other values")
  })
  # Other record.
  local({
    vars_mean <- function(d) {
      d$age_mean <- mean(d$age, na.rm = TRUE)
      stub_act(d, "stub_mean", "age", into = "age_mean", n_set = nrow(d), args = list(trim = 0))
    }
    expect_error(hvtiRtemplates:::.read_upstream_job_data(cfg, lineage, list()), "record other actions")
  })
})

test_that("a piece that breaks the contract stops, naming the piece and the column", {
  cfg <- vars_study()
  read <- function(vars) read_job_data(cfg, id_col = "ccfid", vars = vars)
  expect_error(read("no_such_piece"), "`no_such_piece`, which is not a function in the study's R/")
  expect_error(read(1), "VARS must be NULL or the names")
  expect_error(read(c("vars_mean", "vars_mean")), "each once")
  vars_list <- function(d) as.list(d)
  expect_error(read("vars_list"), "`vars_list` returned list, not a data frame")
  vars_filter <- function(d) d[!is.na(d$age), ]
  expect_error(read("vars_filter"), "`vars_filter` returned 5 rows from 6.*never adds or removes rows")
  vars_drop <- function(d) d[setdiff(names(d), "hx_chf")]
  expect_error(read("vars_drop"), "`vars_drop` removed column\\(s\\) `hx_chf`")
  vars_silent <- function(d) {
    d$age2 <- d$age^2
    d
  }
  expect_error(read("vars_silent"), "`vars_silent` added column\\(s\\) `age2` that no action")
  vars_correct <- function(d) {
    d$age[1] <- 16
    stub_act(d, "stub", "age")
  }
  expect_error(read("vars_correct"), "`vars_correct` changed column `age`, which no action")
  vars_overfill <- function(d) {
    d$hx_chf[] <- 1L
    stub_act(d, "stub_fill", "hx_chf", fills = "hx_chf")
  }
  expect_error(read("vars_overfill"), "`vars_overfill` changed 2 non-missing value\\(s\\) of `hx_chf`")
})

test_that("with ANALYSIS_SET the columns are carried onto the set's rows from the whole build", {
  whole <- data.frame(ccfid = c(3L, 1L, 2L), age_mean = c(30, 10, 20), hx_chf = c(1, 0.5, 0))
  set <- data.frame(ccfid = c(1L, 2L), hx_chf = c(NA, 0))
  out <- hvtiRtemplates:::.carry_vars(set, whole, c("age_mean", "hx_chf"), "ccfid", "eda")
  expect_identical(out$age_mean, c(10, 20))
  expect_identical(out$hx_chf, c(0.5, 0))
  expect_error(hvtiRtemplates:::.carry_vars(data.frame(age = 1), whole, "age_mean", "ccfid", "eda"),
               "ANALYSIS_SET `eda` does not carry the study key \\(`ccfid`\\)")
  expect_error(hvtiRtemplates:::.carry_vars(data.frame(ccfid = 9L), whole, "age_mean", "ccfid", "eda"),
               "1 row\\(s\\) of ANALYSIS_SET `eda` have no row in the study dataset")
})

test_that("an analysis set's aggregate is the whole build's, not the subset's", {
  skip_if_not_installed("hvtiRdatabuild", "0.3.0")
  skip_if_not_installed("arrow")
  cfg <- vars_study()
  cat("analysis_sets:\n  adults:\n    id: ccfid\n    vars: [ccfid, age, hx_chf]\n",
      "    exclude:\n      - reason: under 18\n        when: age < 18\n",
      sep = "", file = cfg$file, append = TRUE)
  suppressMessages(hvtiRdatabuild::write_analysis_set("adults", cfg))
  out <- read_job_data(cfg, id_col = "ccfid", analysis_set = "adults", vars = c("vars_fill", "vars_mean"))
  expect_identical(as.integer(out$data$ccfid), 2:6)
  expect_equal(out$data$age_mean, rep(whole_mean, 5L))
  expect_equal(out$data$hx_chf, c(1, 0.5, 0, 1, 0.5))
})

test_that("the carry refuses a repeated key, keeps a set's observed values and matches keys of either type", {
  carry <- hvtiRtemplates:::.carry_vars
  whole <- data.frame(ccfid = c(1, 1), age_mean = c(10, 20))
  expect_error(carry(data.frame(ccfid = 1L), whole, "age_mean", "ccfid", "eda"), "repeats in the study dataset")
  # A set's own observed value is never replaced; one that disagrees with the build stops.
  whole <- data.frame(ccfid = c(1e5, 2e5), hx_chf = c(0.5, 1))
  expect_identical(carry(data.frame(ccfid = c(200000L, 100000L), hx_chf = c(1, NA)), whole, "hx_chf", "ccfid", "eda")$hx_chf,
                   c(1, 0.5))
  expect_error(carry(data.frame(ccfid = 200000L, hx_chf = 0), whole, "hx_chf", "ccfid", "eda"),
               "holds values of `hx_chf` that differ from the study dataset's")
})

test_that("a piece is found in the job's environments, never in a package", {
  find <- hvtiRtemplates:::.find_vars_piece
  expect_null(find("vars", environment()))
  expect_null(find("read_job_data", environment()))
  my_piece <- function(d) d
  expect_identical(find("my_piece", environment()), my_piece)
  cfg <- vars_study()
  expect_error(read_job_data(cfg, id_col = "ccfid", vars = "vars"), "`vars`, which is not a function in the study's R/")
})

test_that("an all-missing set column of another type is filled whole, with the build's type", {
  out <- hvtiRtemplates:::.carry_vars(data.frame(id = 1:2, x = c(NA, NA)), data.frame(id = 1:2, x = c(1, 2)),
                                      "x", "id", "eda")
  expect_identical(out$x, c(1, 2))
})
