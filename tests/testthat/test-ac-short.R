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
  ac_short_chunk(env, c("setup", "edit-study-choices", "tbl-data", "edit-outcome", "edit-groups", "edit-times", "km-overall",
                        "fig-hazard-views", "km-group", "edit-figure", "privacy", "fig-km"))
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
  expect_identical(eval(parse(text = caption), env), "Survival by sex. Dashed lines are 68.3% confidence limits.")
  # The level is the drawn fit's own, whatever CLEVEL says.
  env$fit <- survfit(Surv(time, event) ~ group, data = env$d)
  expect_identical(eval(parse(text = caption), env), "Survival by sex. Dashed lines are 95% confidence limits.")
  # The figure's name can hold what a file name cannot.
  file_name <- hvtiRtemplates:::.file_name
  expect_identical(file_name(c("km-age < 40", "km-\u2265 40", "km-\u2264 40", "km-sex")),
                   c("km-age-lt-40", "km-ge-40", "km-le-40", "km-sex"))
  env$name <- "km-CABG/valve plus"
  ac_short_chunk(env, "fig-km")
  expect_true(file.exists(file.path(graphs, "km-CABG-valve-plus.png")))
})

test_that("ac-short's figure draws any fit, naming each curve", {
  skip_ac_short()
  env <- suppressWarnings(ac_short_run(hazard_study(ac_short_data())))
  src <- readLines(hazard_template("ac-short"))
  draw <- function(fit) {
    src <- sub("^fit   <- km_group .*", paste("fit <-", fit), src)
    grDevices::pdf(NULL)
    on.exit(grDevices::dev.off())
    utils::capture.output(hazard_run("ac-short", c("edit-figure", "fig-km"), env, src = src))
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
  notice <- ac_short_chunk(env, "privacy")
  expect_match(notice, "the event by group", fixed = TRUE)
  # The at-risk and event counts at the job's own times, and the group's source, reach the notice.
  expect_match(notice, "events between the times shown, group", fixed = TRUE)
  env$ticks <- max(env$d$time)
  expect_match(ac_short_chunk(env, "privacy"), "numbers at risk shown for `the figure`", fixed = TRUE)
  env$SOURCE <- "one_of_a_kind"
  env$d$one_of_a_kind <- replace(rep(0, nrow(env$d)), 1L, 1)
  expect_match(ac_short_chunk(env, "privacy"), "group by one_of_a_kind", fixed = TRUE)
  env$SOURCE <- "female"
  # The job prints the check and never the raw cross-tab, which could list every date or age.
  src <- readLines(hazard_template("ac-short"))
  expect_true("hvtiRtemplates:::.group_check(d, SOURCE, job_data)" %in% src)
  expect_false(any(grepl("table(d$group", src, fixed = TRUE)))
  expect_no_error(ac_short_chunk(env, "playground"))
  # The playground's notices on d$group say what it was made from, as the report's own does.
  on_group <- grep("^cat[(]privacy_notice[(].*\"group\"", src, value = TRUE)
  expect_length(on_group, 3L)
  expect_true(all(grepl("source = SOURCE", on_group, fixed = TRUE)))
  env$job_data$data$dead <- ifelse(env$job_data$data$dead == 1L, "Yes", "No")
  expect_error(ac_short_chunk(env, "edit-outcome"), "EVENT names dead, which must hold the numbers 0")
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
  # One patient twice in place of another: the same number of rows.
  expect_error(save(d[c(1L, 1L, 3:nrow(d)), ]), "were changed after the data were read")
  expect_false(file.exists(path))
  save(d[rev(seq_len(nrow(d))), ])
  expect_true(file.exists(path))
  # With a full job added later, the file already there is left, and the message says hp still reads it.
  suppressMessages(add_job("ac", "dead", "hz", root = root, open = FALSE))
  expect_message(save(d), "hp reads the ac.rds already there")
})

test_that("TIME and EVENT that survfit() would misread stop with the setting's name", {
  check <- hvtiRtemplates:::.check_time_event
  d <- data.frame(t = c(1, 2, NA), e = c(0, 1, NA), l = c(TRUE, FALSE, NA), text = c("0", "1", NA), neg = c(-1, 1, 1),
                  two = 0:2, none = 0, day = as.Date("2020-01-01") + 0:2)
  d$f <- factor(d$t)
  expect_true(check(d, "t", "e"))
  expect_true(check(d, "t", "l"))
  expect_error(check(d, "tt", "e"), "no column tt: check TIME and EVENT")
  for (v in c("f", "day", "text")) expect_error(check(d, v, "e"), paste("TIME names", v), info = v)
  expect_error(check(d, "neg", "e"), "negative or infinite times")
  expect_error(check(transform(d, t = c(1, Inf, 2)), "t", "e"), "negative or infinite times")
  expect_error(check(transform(d, surg_dt = 20000:20002), "surg_dt", "e"), "looks like a date")
  expect_true(check(transform(d, iv_dod = c(1.5, 2, 3)), "iv_dod", "e"))
  for (v in c("f", "text", "two")) expect_error(check(d, "t", v), paste("EVENT names", v), info = v)
  expect_message(check(d, "t", "none"), "No patient has the event")
})

test_that("the group check shows a source without its identifiers, dates or long lists of values", {
  skip_on_cran()
  job_data <- km_test_data()
  d <- job_data$data
  n <- nrow(d)
  d$group <- factor(rep(c("a", "b"), length.out = n), levels = c("a", "b", "unused"))
  d$surgery <- as.Date("2009-03-14") + seq_len(n) * 7
  d$dt_text <- as.character(d$surgery)
  d$dt_num <- as.numeric(d$surgery)
  d$years <- seq(40, 95, length.out = n)
  d$nyha <- c(4, 4, rep(1:3, length.out = n - 2L))
  check <- function(...) hvtiRtemplates:::.group_check(d, ..., job_data = job_data)
  out <- check(c("male", "years", "surgery", "dt_text"))
  expect_identical(out$group, c("a", "b"))
  expect_identical(out$patients, as.vector(table(droplevels(d$group))))
  expect_match(out$male, "^0 \\([0-9]+\\), 1 \\([0-9]+\\)$")
  expect_match(out$years, " to ")
  expect_match(out$surgery, "^2009 to 20[0-9]{2}$")
  expect_identical(unique(out$dt_text), "values not shown")
  expect_error(check("dt_num"), "values look like record numbers")
  expect_error(check("ccfid"), "SOURCE names ccfid, which identifies patients")
  expect_error(check("no_such"), "check SOURCE")
  d$group[1:2] <- NA
  expect_identical(check("male")$group, c("a", "b", "(none)"))
  d$group <- NA
  expect_error(check("male"), "No patient is in a group")
  d$group <- "a"
  expect_error(check("male"), "Every patient is in one group")
  # The notice reads the same source: a small level, an age over 89.
  d <- transform(d, time = iv_dead, event = dead, group = factor(male), age_years = years)
  notice <- function(source) {
    paste(hvtiRtemplates:::.km_privacy_notice(d, "group", source = source, job_data = job_data, time = "iv_dead", event = "dead"),
          collapse = "")
  }
  expect_match(notice("nyha"), "group by nyha", fixed = TRUE)
  expect_match(notice("age_years"), "older than 89", fixed = TRUE)
  expect_false(grepl("exact date", notice("surgery"), fixed = TRUE))
})

test_that("no date or record number is listed as a group's source, whatever its column is called", {
  shown <- hvtiRtemplates:::.source_shown
  day <- as.Date("2015-01-05") + rep(c(0, 11, 40), 5L)
  text <- list(iso = format(day), sas = toupper(format(day, "%d%b%Y")), us = format(day, "%m/%d/%Y"),
               dash = format(day, "%m-%d-%y"), dot = format(day, "%d.%m.%y"),
               first = format(day, "%y-%m-%d"), late = format(day - 6200, "%y.%m.%d"),
               long = format(day, "%B %d, %Y"), stamp = paste(format(day), "08:30"),
               zone = paste0(format(day), "T08:30:00Z"), offset = paste0(format(day), "T08:30:00-05:00"), run = format(day, "%Y%m%d"),
               number = paste0("A", 73500001:73500015))
  for (v in names(text)) {
    expect_identical(shown(text[[v]], "x"), "hidden", info = v)
    expect_identical(shown(factor(text[[v]]), "x"), "hidden", info = v)
  }
  numbers <- list(r = as.numeric(day), sas = as.numeric(day) + 3653, run = as.numeric(format(day, "%Y%m%d")))
  for (v in names(numbers)) expect_identical(shown(numbers[[v]], "x"), "hidden", info = v)
  for (v in c("surgdate", "opdt", "dob", "dt_surg", "surg_dt", "dt2_echo", "echo_dt2")) {
    expect_identical(shown(1:20, v), "hidden", info = v)
  }
  expect_identical(shown(structure(1:20, label = "Date of surgery"), "x"), "hidden")
  # What a newcomer groups by is still shown.
  expect_identical(shown(rep(1:4, 5L), "nyha"), "values")
  expect_identical(shown(rep(c("CABG", "Valve 2-3", "< 40"), 5L), "procedure"), "values")
  expect_identical(shown(rep(2015:2017, 5L), "year"), "values")
  expect_identical(shown(seq(20, 90, 5), "age"), "range")
})

test_that("a group or a curve named for a date or an identifier stops, and a drawn fit's few patients are noticed", {
  skip_ac_short()
  job_data <- km_test_data()
  d <- job_data$data
  n <- nrow(d)
  d <- transform(d, time = iv_dead, event = dead, sex = factor(male), day = as.Date("2015-01-05") + rep(0:1, length.out = n))
  d$rare <- factor(rep(c("a", "b"), c(2L, n - 2L)))
  check <- function(group) hvtiRtemplates:::.group_check(transform(d, group = group), "male", job_data)
  expect_error(check(factor(d$day)), "hold a date")
  expect_error(check(interaction(d$day, d$sex, sep = ", ")), "hold a date")
  expect_error(check(factor(d$ccfid)), "identify patients")
  expect_error(check(ifelse(seq_len(n) == 1L, d$ccfid[1L], "rest")), "identify patients")
  expect_no_error(check(ifelse(d$day > as.Date("2015-01-05"), "2015-2016", "2017-2018")))
  notice <- function(fit, ticks = 0) {
    paste(hvtiRtemplates:::.km_privacy_notice(d, "sex", fit = fit, ticks = ticks, job_data = job_data, time = "iv_dead",
                                              event = "dead"), collapse = "")
  }
  expect_identical(notice(survfit(Surv(time, event) ~ sex, data = d)), "")
  expect_match(notice(survfit(Surv(time, event) ~ rare, data = d)), "patients in each curve of the figure", fixed = TRUE)
  expect_error(notice(survfit(Surv(time, event) ~ ccfid, data = d, subset = seq_len(n) <= 5L)), "ccfid, which identifies patients")
  expect_error(notice(survfit(Surv(time, event) ~ factor(ccfid), data = d)), "ccfid, which identifies patients")
  by_id <- Surv(time, event) ~ ccfid
  expect_error(notice(survfit(by_id, data = d)), "ccfid, which identifies patients")
  expect_error(notice(survfit(Surv(time, event) ~ day, data = d)), "hold a date")
  expect_error(notice(survfit(Surv(time, event) ~ sex, data = d, conf.type = "none")), "no confidence limits")
  expect_error(hvtiRtemplates:::.km_privacy_notice(d, "day", job_data = job_data, time = "iv_dead", event = "dead"), "hold a date")
  # A column of the data called group is checked as it was read, not against the group made from it.
  job_data$data$group <- rep(1:4, length.out = n)
  d$group <- factor(ifelse(job_data$data$group <= 2, "low", "high"), c("low", "high"))
  out <- hvtiRtemplates:::.group_check(d[rev(seq_len(n)), ], "group", job_data)
  expect_match(out[["group (as read)"]][[1L]], "^1 \\([0-9]+\\), 2 \\([0-9]+\\)$")
})

test_that("a date or identifier inside a group's name stops, and an ordinary name does not", {
  skip_on_cran()
  job_data <- km_test_data()
  d <- job_data$data
  n <- nrow(d)
  d$day <- as.Date("2015-01-05") + rep(0:3, length.out = n)
  d$sas <- as.numeric(d$day) + 3653
  d$acct <- 5000000 + 37 * seq_len(n)
  d$cost <- rep(c(4000, 10000, 25000), length.out = n)
  check <- function(x) hvtiRtemplates:::.refuse_labels(x, d, job_data, "Names", rows = TRUE)
  first <- seq_len(n) == 1L
  refused <- list(interaction(d$day, d$male), paste(d$day, d$male), paste0("[", d$day, "]"),
                  ifelse(first, paste("pt", d$ccfid), "rest"), interaction(d$ccfid, d$male, drop = TRUE), factor(d$sas),
                  ifelse(seq_len(n) <= 5L, d$acct, "rest"))
  for (i in seq_along(refused)) expect_error(check(refused[[i]]), "Names (hold|are the numbers in)", info = i)
  d$ccfid <- seq_len(n)
  expect_error(check(ifelse(seq_len(n) <= 3L, d$ccfid, "rest")), "identify patients")
  allowed <- list(c("Male", "Female"), c("< 40", "40-54", ">= 55"), c("2005-2010", "2011-2015"), c("Jan 2015", "Feb 2015"),
                  c("2015.Male", "2015.Female"), c("< 10000", ">= 10000"), c("19 mm", "21 mm"), c("1.0", "2.1"), 1:4, 2015:2017,
                  c("Class I-II", "Class III-IV"), c("CABG + valve", "CABG"), c("Site 1, 2015", "Site 2, 2015"),
                  c("1/2/3", "4"), c("0-1-2", "3-4"), c("18-40-60", "61+"),
                  c("19 and 21", "23 through 25"), c("10 octogenarians", "80 others"),
                  c(1001, 1002))
  for (i in seq_along(allowed)) expect_no_error(check(rep(allowed[[i]], length.out = n)))
  # Numbered groups are not the patients whose short IDs they happen to equal.
  d$ccfid <- sprintf("P%02d", seq_len(n))
  expect_error(check(ifelse(seq_len(n) <= 2L, d$ccfid, "rest")), "identify patients")
  expect_error(check(ifelse(seq_len(n) <= 20L, "P01 and others", "rest")), "identify patients")
  # A group with one missing ID is still its patient's.
  d$ccfid <- replace(seq_len(n), 2L, NA)
  expect_error(check(ifelse(seq_len(n) <= 2L, "1", "rest")), "identify patients")
  # A variable made outside `d` has no rows to compare with, so its curves' numbers are looked for among the IDs.
  d$ccfid <- 1000L + seq_len(n)
  outside <- factor(d$ccfid)
  fit <- survival::survfit(survival::Surv(iv_dead, dead) ~ outside, data = d)
  expect_error(hvtiRtemplates:::.check_fit(fit, d, job_data), "identify patients")
  d$ccfid <- 1000L + seq_len(n)
  expect_no_error(check(rep(c(1001, 1002), length.out = n)))
  d$ccfid <- job_data$data$ccfid
  # A code of five digits could be a SAS date; the stop says how to clear it.
  d$site <- rep(c(20011, 20012), length.out = n)
  expect_error(check(d$site), "not_identifiers = \"site\"")
  withr::local_options(hvtiRtemplates.not_identifiers = "site")
  expect_no_error(check(d$site))
  shown <- hvtiRtemplates:::.source_shown
  expect_identical(shown(d$site, "site"), "values")
  for (v in c("dobutamine", "statin_dose", "dosage", "candidate", "iv_dod")) {
    expect_identical(shown(rep(0:3, 5L), v), "values", info = v)
  }
  expect_identical(shown(structure(rep(0:3, 5L), label = "NYHA class at date of surgery"), "nyha"), "values")
  expect_identical(shown(rep(1001:1003, 5L), "center"), "hidden")
  withr::with_options(list(hvtiRtemplates.not_identifiers = "center"),
                      expect_identical(shown(rep(1001:1003, 5L), "center"), "values"))
  weight <- transform(d, weight = 2000 + 10 * rep_len(1:40, n), group = factor(male))
  expect_message(hvtiRtemplates:::.group_check(weight, "weight", job_data), "not_identifiers = \"weight\"")
  expect_identical(shown(round(seq(-900, 8000, length.out = 60L)), "x"), "hidden")
  expect_identical(shown(c(rep(20000:20003, 5L), 12), "x"), "hidden")
  expect_identical(shown(as.numeric(as.POSIXct("2015-01-05", tz = "UTC")) + 0.5 + 1:20, "x"), "hidden")
  expect_identical(shown(1:20, "birthday"), "hidden")
})

test_that("ac-short's group table prints when the first group's follow-up ends before the first time", {
  skip_ac_short()
  d <- transform(hazard_data(), female = 1L - male)
  d$iv_dead[d$female == 0L] <- 0.3
  env <- suppressWarnings(ac_short_run(hazard_study(d)))
  src <- readLines(hazard_template("ac-short"))
  start <- grep("label: km-group", src)
  chunk <- src[(start + 1L):(start + which(src[-seq_len(start)] == "```")[1L] - 1L)]
  table <- withVisible(eval(parse(text = grep("log_rank|survdiff", chunk, value = TRUE, invert = TRUE)), env))
  expect_true(table$visible)
  expect_no_error(utils::capture.output(print(table$value)))
  expect_identical(unique(table$value$group), "Female")
  expect_true(all(table$value$at_risk > 0))
  # The times are put in order, or survfit() would count the events between them wrongly.
  env$times <- c(3, 1, 3)
  ac_short_chunk(env, "km-overall")
  expect_identical(env$times, c(1, 3))
})

test_that("upgrade_job() keeps ac-short's settings", {
  skip_on_cran()
  root <- hazard_study()
  job <- suppressMessages(add_job("ac.short", "dead", "hz", root = root, open = FALSE))
  src <- readLines(job)
  set <- c("^CLEVEL <- .*" = "CLEVEL <- 0.95", "^SAVE_FOR_HP <- .*" = "SAVE_FOR_HP <- FALSE",
           "^fit   <- .*" = "fit   <- km", "^WHERE <- .*" = "WHERE <- quote(male == 1)", "^UNIT  <- .*" = 'UNIT  <- "Months"')
  for (i in seq_along(set)) src <- sub(names(set)[[i]], set[[i]], src)
  writeLines(src, job)
  suppressWarnings(suppressMessages(upgrade_job(job, open = FALSE)))
  kept <- readLines(job)
  for (line in set) expect_true(any(startsWith(kept, line)), info = line)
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
  # One death between two of the times shown.
  one <- transform(d, event = c(1, rep(0:1, length.out = n - 1L)), time = c(1.5, rep(c(5, 6), length.out = n - 1L)))
  expect_match(notice(one, times = 1:3), "events between the times shown, all patients", fixed = TRUE)
  # One late death is ordinary among all patients, and far from the other deaths.
  late <- transform(d, event = as.integer(seq_len(n) <= 20L), time = seq(0.5, 10, length.out = n))
  late$time[1:20] <- c(9.8, seq(0.05, 0.15, length.out = 19L))
  expect_match(notice(late), "follow-up time", fixed = TRUE)
})
