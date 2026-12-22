# The ac-short template: survfit() written out in the job. Its numbers are held to the full ac's, life_table(), and its
# ac.rds to what hp reads.

ac_short_labels <- c("edit-read-data", "tbl-data", "edit-outcome", "edit-groups", "edit-times", "km-overall", "fig-hazard-views", "km-group", "privacy", "fig-km")

ac_short_data <- function() {
  d <- hazard_data()
  d$female <- 1L - d$male
  # Death on the day of operation, and a patient with no follow-up time.
  d$iv_dead[1L] <- 0
  d$dead[1L] <- 1L
  d$iv_dead[2L] <- NA
  d
}

ac_short_run <- function(root) {
  env <- hazard_env(root)
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off())
  utils::capture.output(hazard_run("ac-short", c("setup", ac_short_labels), env))
  env
}

# lintr cannot see the test helpers or testthat from a function body here.
# nolint start: object_usage_linter.
skip_ac_short <- function(env = parent.frame()) {
  skip_on_cran()
  skip_if_not_installed("broom")
  skip_if_not_installed("patchwork")
  skip_if_not_installed("hvtiPlotR", minimum_version = "2.8.29")
  withr::local_package("survival", .local_envir = env)
  withr::local_package("ggplot2", .local_envir = env)
}
# nolint end

test_that("ac-short's survfit() is the full ac's life table, limits and cumulative hazard included", {
  skip_ac_short()
  # cohort_counts() says one time is 0, as it does in the full ac.
  expect_warning(env <- ac_short_run(hazard_study(ac_short_data())), "1 zero value")
  full <- life_table(env$job_data$data, "iv_dead", "dead", conf_level = env$CLEVEL)
  at <- env$km$n.event > 0
  expect_equal(env$km$time[at], full$time)
  expect_equal(env$km$surv[at], full$survival, tolerance = 1e-12)
  # The last patient dies, so survival ends at 0: no limits there, and an infinite cumulative hazard.
  expect_identical(env$km$surv[length(env$km$surv)], 0)
  up <- full$survival > 0
  expect_equal(-log(env$km$surv)[at][up], full$cumhaz[up], tolerance = 1e-12)
  # Close, not equal: %KAPLAN's standard error is not Greenwood's.
  many <- up & full$n_risk >= 20
  expect_lt(max(abs(env$km$lower[at] - full$cl_lower)[many]), 0.002)
  expect_lt(max(abs(env$km$upper[at] - full$cl_upper)[many]), 0.002)
  # The views leave out the death at time 0, which has no logarithm, and the point where survival is 0.
  expect_equal(env$haz$H, full$cumhaz[up & full$time > 0], tolerance = 1e-12)
  saved <- readRDS(file.path(hvtiRutilities::study_dir("estimates", env$.root), "dead-hz", "ac.rds"))
  expect_equal(saved$overall, full)
  expect_identical(attr(saved, "hvti_provenance")$selection$event, "dead")
})

test_that("ac-short runs without a warning, and leaves ac.rds to a full ac job in the same set", {
  skip_ac_short()
  root <- hazard_study(transform(hazard_data(), female = 1L - male))
  suppressMessages(add_job("ac", "dead", "hz", root = root))
  expect_no_warning(ac_short_run(root))
  expect_false(file.exists(file.path(hvtiRutilities::study_dir("estimates", root), "dead-hz", "ac.rds")))
})

test_that("the table is not saved for hp once the patients, times or events have been changed", {
  skip_on_cran()
  job_data <- read_job_data(hvtiRutilities::study_config(start = hazard_study()), id_col = "ccfid", key_cols = "ccfid")
  path <- withr::local_tempfile(fileext = ".rds")
  save <- function(d, full_job = character(0)) {
    hvtiRtemplates:::.save_for_hp(d, job_data, "iv_dead", "dead", 0.95, path, full_job)
  }
  d <- transform(job_data$data, time = iv_dead, event = dead)
  expect_error(save(d[-1L, ]), "were changed after the data were read")
  expect_error(save(transform(d, time = replace(time, 3L, 99))), "were changed after the data were read")
  expect_error(save(transform(d, event = 1 - event)), "were changed after the data were read")
  expect_false(file.exists(path))
  save(d[rev(seq_len(nrow(d))), ])
  expect_true(file.exists(path))
})

test_that("the privacy notice speaks for a small group and few at risk, and refuses an identifier", {
  skip_on_cran()
  job_data <- read_job_data(hvtiRutilities::study_config(start = hazard_study()), id_col = "ccfid", key_cols = "ccfid")
  d <- transform(job_data$data, time = iv_dead, event = dead, small = c(rep("a", 3L), rep("b", nrow(job_data$data) - 3L)))
  notice <- function(...) paste(hvtiRtemplates:::.km_privacy_notice(..., job_data = job_data), collapse = "")
  expect_identical(notice(d, "male", times = 1), "")
  expect_match(notice(d, "small"), "small", fixed = TRUE)
  expect_match(notice(d, times = max(d$time)), "all patients", fixed = TRUE)
  expect_error(notice(d, "ccfid"), "ccfid")
})
