# The ac-short template: survfit() written out in the job. Its numbers are held to the full ac's, life_table(), and its
# ac.rds to what hp reads.

# lintr cannot see the test helpers or testthat from a function body here.
# nolint start: object_usage_linter.
ac_short_data <- function() {
  d <- hazard_data()
  d$female <- 1L - d$male
  d$hx_chf <- rep(0:1, length.out = nrow(d))
  # Death on the day of operation, and a patient with no follow-up time.
  d$iv_dead[1L] <- 0
  d$dead[1L] <- 1L
  d$iv_dead[2L] <- NA
  d
}

ac_short_chunk <- function(env, labels) {
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off())
  paste(utils::capture.output(hazard_run("ac-short", labels, env)), collapse = "\n")
}

ac_short_run <- function(root) {
  env <- hazard_env(root)
  ac_short_chunk(env, c("setup", "edit-read-data", "tbl-data", "edit-outcome", "edit-groups", "edit-times", "km-overall",
                        "fig-hazard-views", "km-group", "privacy", "fig-km"))
  env
}

skip_ac_short <- function(env = parent.frame()) {
  skip_on_cran()
  skip_if_not_installed("patchwork")
  skip_if_not_installed("hvtiPlotR", minimum_version = "2.8.29")
  withr::local_package("survival", .local_envir = env)
  withr::local_package("ggplot2", .local_envir = env)
}

km_test_data <- function() {
  read_job_data(hvtiRutilities::study_config(start = hazard_study()), id_col = "ccfid", key_cols = "ccfid")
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
  views <- lapply(1:4, function(i) ggplot2::layer_data(env$views[[i]], 2L)[c("x", "y")])
  t <- env$haz$t
  h <- env$haz$H
  expected <- list(data.frame(x = t, y = h), data.frame(x = log(t), y = h), data.frame(x = t, y = log(h)),
                   data.frame(x = log(t), y = log(h)))
  for (i in 1:4) expect_equal(views[[i]], expected[[i]], ignore_attr = TRUE, info = i)
  saved <- readRDS(file.path(hvtiRutilities::study_dir("estimates", env$.root), "dead-hz", "ac.rds"))
  expect_equal(saved$overall, full)
  expect_identical(attr(saved, "hvti_provenance")$selection$event, "dead")
})

test_that("ac-short's groups, log-rank test, figure and files are the full ac's", {
  skip_ac_short()
  env <- suppressWarnings(ac_short_run(hazard_study(ac_short_data())))
  data <- env$job_data$data
  data$group <- factor(data$female, 0:1, c("Male", "Female"))
  full <- life_table(data, "iv_dead", "dead", strata_col = "group", conf_level = env$CLEVEL)
  tests <- life_table_tests(data, "iv_dead", "dead", strata_col = "group")
  expect_equal(env$log_rank$chisq, tests$chisq[grepl("log-rank", tests$test, ignore.case = TRUE)], tolerance = 1e-6)
  curve <- env$curve
  expect_identical(levels(curve$group), c("Male", "Female"))
  for (g in levels(curve$group)) {
    drawn <- curve[curve$group == g, ]
    want <- full[full$stratum == g & full$survival > 0 & full$n_risk >= 20 & full$time > 0, ]
    at <- match(want$time, drawn$time)
    expect_equal(drawn$survival[at], want$survival, tolerance = 1e-12, info = g)
    expect_lt(max(abs(drawn$lower[at] - want$cl_lower)), 0.003)
    expect_lt(max(abs(drawn$upper[at] - want$cl_upper)), 0.003)
    ok <- env$d$group == g
    expect_equal(env$risk$n[env$risk$group == g], vapply(env$ticks, function(t) sum(env$d$time[ok] >= t), 0), info = g)
  }
  layers <- lapply(1:3, function(i) ggplot2::layer_data(env$p_curve, i)$y)
  expect_equal(layers[[1L]], 100 * curve$survival[order(curve$group, curve$time)], tolerance = 1e-9, ignore_attr = TRUE)
  expect_true(all(layers[[2L]] <= layers[[1L]] + 1e-9, na.rm = TRUE) && any(layers[[2L]] < layers[[1L]], na.rm = TRUE))
  expect_true(all(layers[[3L]] >= layers[[1L]] - 1e-9, na.rm = TRUE) && any(layers[[3L]] > layers[[1L]], na.rm = TRUE))
  graphs <- file.path(hvtiRutilities::study_dir("graphs", env$.root), "dead-hz")
  expect_setequal(list.files(graphs), c("km-sex.png", "km-sex.pdf"))
  src <- readLines(hazard_template("ac-short"))
  caption <- sub("^#[|] fig-cap: !expr ", "", grep("fig-cap: !expr", src, value = TRUE))
  env$CLEVEL <- 0.95
  expect_identical(eval(parse(text = caption), env), "Survival by sex. Dashed lines are 95% confidence limits.")
})

test_that("ac-short's figure draws any fit, naming each curve", {
  skip_ac_short()
  env <- suppressWarnings(ac_short_run(hazard_study(ac_short_data())))
  src <- readLines(hazard_template("ac-short"))
  draw <- function(fit) {
    src <- sub("^fit <- km_group .*", paste("fit <-", fit), src)
    grDevices::pdf(NULL)
    on.exit(grDevices::dev.off())
    utils::capture.output(hazard_run("ac-short", "fig-km", env, src = src))
    list(curves = levels(env$curve$group), risk = as.vector(tapply(env$risk$n, env$risk$group, max)),
         rises = any(unlist(tapply(env$curve$survival, env$curve$group, diff)) > 0))
  }
  n <- nrow(env$d)
  expect_identical(draw("km"), list(curves = "All patients", risk = n + 0, rises = FALSE))
  two <- draw("survfit(Surv(time, event) ~ group + hx_chf, data = d)")
  expect_identical(two$curves, paste0("group=", rep(c("Male", "Female"), each = 2L), ", hx_chf=", c(0, 1, 0, 1)))
  expect_equal(two$risk, as.vector(t(table(env$d$group, env$d$hx_chf))))
  expect_false(two$rises)
  env$d$age_grp <- cut(env$d$age, c(-Inf, 55, 65, Inf), right = FALSE, labels = c("< 55", "55-64", ">= 65"))
  expect_identical(draw("survfit(Surv(time, event) ~ age_grp, data = d)")$curves, c("< 55", "55-64", ">= 65"))
  # A 0/1 variable keeps its name, since "0" and "1" say nothing alone.
  expect_identical(draw("survfit(Surv(time, event) ~ hx_chf, data = d)")$curves, c("hx_chf=0", "hx_chf=1"))
})

test_that("ac-short's privacy notice and playground run on the job's own groups", {
  skip_ac_short()
  d <- ac_short_data()
  # Two deaths, both women.
  d$dead <- 0L
  d$dead[which(d$female == 1L & !is.na(d$iv_dead))[1:2]] <- 1L
  env <- suppressWarnings(ac_short_run(hazard_study(d)))
  expect_match(ac_short_chunk(env, "privacy"), "the event by group", fixed = TRUE)
  expect_no_error(ac_short_chunk(env, "playground"))
  env$job_data$data$dead <- ifelse(env$job_data$data$dead == 1L, "Yes", "No")
  expect_error(ac_short_chunk(env, "edit-outcome"), "EVENT must hold the numbers 0 and 1")
})

test_that("ac-short runs without a warning, and leaves ac.rds to a full ac job in the same set", {
  skip_ac_short()
  for (name in c("ac.dead.hz.qmd", "dead-hz-ac.qmd")) {
    root <- hazard_study(transform(hazard_data(), female = 1L - male))
    full <- suppressMessages(add_job("ac", "dead", "hz", root = root, open = FALSE))
    file.rename(full, file.path(dirname(full), name))
    expect_no_warning(ac_short_run(root))
    expect_false(file.exists(file.path(hvtiRutilities::study_dir("estimates", root), "dead-hz", "ac.rds")), info = name)
  }
})

test_that("the table is not saved for hp once the patients, times or events have been changed", {
  skip_on_cran()
  job_data <- km_test_data()
  path <- withr::local_tempfile(fileext = ".rds")
  root <- hazard_study()
  save <- function(d) hvtiRtemplates:::.save_for_hp(d, job_data, "iv_dead", "dead", 0.95, path, "dead", "hz", root)
  d <- transform(job_data$data, time = iv_dead, event = dead)
  expect_error(save(d[-1L, ]), "were changed after the data were read")
  expect_error(save(transform(d, time = replace(time, 3L, 99))), "were changed after the data were read")
  expect_error(save(transform(d, event = 1 - event)), "were changed after the data were read")
  expect_false(file.exists(path))
  save(d[rev(seq_len(nrow(d))), ])
  expect_true(file.exists(path))
  # With a full job added later, the file already there is left, and the message says hp still reads it.
  suppressMessages(add_job("ac", "dead", "hz", root = root, open = FALSE))
  expect_message(save(d), "hp reads the ac.rds already there")
})

test_that("the privacy notice speaks for each small number the job prints, and refuses an identifier", {
  skip_on_cran()
  job_data <- km_test_data()
  n <- nrow(job_data$data)
  d <- transform(job_data$data, time = iv_dead, event = dead, small = c(rep("a", 3L), rep("b", n - 3L)))
  notice <- function(d, ..., data = job_data) {
    paste(hvtiRtemplates:::.km_privacy_notice(d, ..., job_data = data, time = "iv_dead", event = "dead"), collapse = "")
  }
  expect_identical(notice(d, "male", times = 1), "")
  expect_match(notice(d, "small"), "`small`", fixed = TRUE)
  expect_match(notice(d, times = max(d$time)), "all patients", fixed = TRUE)
  expect_error(notice(d, "ccfid"), "ccfid")
  few <- transform(d, event = as.integer(seq_len(n) <= 3L))
  expect_match(notice(few), "patients with or without the event", fixed = TRUE)
  expect_match(notice(transform(few, event = 1L - event)), "patients with or without the event", fixed = TRUE)
  expect_match(notice(transform(d, male = replace(male, 1:2, NA)), "male"), "patients with no male", fixed = TRUE)
  gone <- job_data
  gone$data$iv_dead[1:2] <- NA
  expect_match(notice(d, data = gone), "rows with no time or no event", fixed = TRUE)
  # One late death is ordinary among all patients, and far from the other deaths.
  late <- transform(d, event = as.integer(seq_len(n) <= 20L), time = seq(0.5, 10, length.out = n))
  late$time[1:20] <- c(9.8, seq(0.05, 0.15, length.out = 19L))
  expect_match(notice(late), "follow-up time", fixed = TRUE)
})
