# Events at time zero, fitted on (0, one day] by hz and hm, and the deaths that
# censor a non-death event.

test_that(".zero_time_events() marks events at time zero, and nothing censored or missing", {
  d <- data.frame(t = c(0, 0, 0, 1, NA, 0), e = c(1, 0, NA, 1, 1, TRUE))
  expect_identical(.zero_time_events(d, "t", "e"), c(TRUE, FALSE, FALSE, FALSE, FALSE, TRUE))
})

test_that(".apply_zero_event_time() moves only events at time zero, and NULL moves nothing", {
  d <- data.frame(t = c(0, 0, 0, 1, NA), e = c(1, 0, NA, 1, 1))
  expect_identical(.apply_zero_event_time(d, "t", "e", NULL), d)
  expect_identical(.apply_zero_event_time(d, "t", "e", 0.001)$t, c(0.001, 0, 0, 1, NA))
})

test_that(".right_censored_fit() places interval rows at their upper bound and leaves others alone", {
  fit <- list(data = list(time = c(0, 2, 3), status = c(2, 1, 0), time_lower = c(0, 0, 0), time_upper = c(0.1, 2, 3)))
  rc <- .right_censored_fit(fit)
  expect_identical(rc$data$time, c(0.1, 2, 3))
  expect_identical(rc$data$status, c(1, 1, 0))
  expect_null(rc$data$time_lower)
  expect_null(rc$data$time_upper)
  plain <- list(data = list(time = c(1, 2), status = c(1, 0)))
  expect_identical(.right_censored_fit(plain), plain)
  left <- list(data = list(time = c(0, 2), status = c(2, -1), time_upper = c(0.1, 2)))
  expect_error(.right_censored_fit(left), "left-censored")
})

test_that(".death_censoring() says why each censored patient was censored", {
  day <- 1 / 365.2425
  d <- data.frame(
    reop_t = c(1, 2, 3, 4, 5, 6, 7),
    reop   = c(1, 0, 0, 0, 0, 0, 0),
    dead   = c(0, 1, 1, 0, 1, 1, NA),
    # same time; within half a day; alive; later death; earlier death; missing
    iv_dead = c(9, 2, 3 + day / 4, 9, 9, 5.5, 9)
  )
  tab <- .death_censoring(d, "reop_t", "reop", "dead", "iv_dead", day)
  expect_identical(tab$reason, c("died: the death censored the event", "alive at the end of follow-up",
                                 "alive when censored, died later", "died before the censoring time: check the data",
                                 "death status or time missing"))
  expect_identical(tab$n, c(2L, 1L, 1L, 1L, 1L))
  expect_equal(sum(tab$percent), 100, tolerance = 0.2)
  # The two leading rows show even at zero; the rest only when they occur.
  tab2 <- .death_censoring(d[2:4, ], "reop_t", "reop", "dead", "iv_dead", day)
  expect_identical(tab2$reason, c("died: the death censored the event", "alive at the end of follow-up"))
  # Nothing when the event is the death.
  expect_null(.death_censoring(d, "iv_dead", "dead", "dead", "iv_dead", day))
  expect_null(.death_censoring(d, "iv_dead", "death", "dead", "iv_dead", day))
  expect_error(.death_censoring(d, "reop_t", "reop", "died", "iv_dead", day), "not in the data: died")
})

test_that("hz and hm fit deaths at time zero on (0, one day], say so, and run their diagnostics", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.3.2")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  local_child_chunks()
  data <- hazard_data()
  data$iv_dead[which(data$dead == 1)[1:3]] <- 0
  root <- hazard_study(data)
  env <- hazard_env(root)
  hazard_run("hz", c("set", "edit-study-choices"), env)
  warned <- character()
  keep <- function(w) {
    warned <<- c(warned, conditionMessage(w))
    invokeRestart("muffleWarning")
  }
  withCallingHandlers(utils::capture.output(
    hazard_run("hz", c("tbl-data", "tbl-cohort", "death-censoring", "tbl-phases", "edit-start", "edit-response",
                       "tbl-response-check", "start-curve-read", "guard", "fit-deterministic", "noconserve",
                       "tbl-conservation-binding", "save"), env)
  ), warning = keep)
  expect_true(any(grepl("^3 event\\(s\\) at a iv_dead of exactly zero are fitted as interval-censored", warned)))
  # Nothing dropped: the three deaths are in the fit as (0, one day] rows.
  expect_identical(sum(env$fit_det$data$status == 2), 3L)
  expect_false(any(grepl("dropped before fitting", warned)))
  expect_identical(as.integer(env$n_fitted), env$cc$n_events)
  # TemporalHazard 1.3.2, the floor this package required then, conserves a fit with interval-censored
  # rows, each as one event at its upper bound, as HAZARD does (TemporalHazard#750). Before it, one
  # such row turned conservation off. So the reported fit is conserved, and the report says nothing
  # to the contrary.
  expect_true(isTRUE(env$fit_det$spec$control$conserve_applied))
  expect_identical(env$conservation$applied, c(TRUE, FALSE))
  expect_false(any(grepl("Conservation of Events was asked for and NOT applied", warned)))
  # Conserved: the expected total equals the observed count, the deaths at zero counted at one day.
  expect_lt(abs(env$conservation$excess[[1L]]) / env$conservation$events[[1L]], 1e-3)
  # The expected-events table counts those deaths at one day, and a note beside it says so (#696 review).
  out <- utils::capture.output(hazard_run("hz", c("tbl-expected-events", "expected-events-note"), env))
  expect_identical(env$expected_events$count[[1L]], as.numeric(env$cc$n_events))
  expect_true(any(grepl("Events at time zero are counted at one day", out, fixed = TRUE)))
  expect_false(any(grepl("Conservation was not applied to this fit", out, fixed = TRUE)))
  expect_identical(readRDS(hazard_set_path(root, "hz.rds"))$censoring,
                   list(one_day = 1 / 365.2425, zero_event_time = NULL, death = "dead", death_time = "iv_dead"))
  # EVENT is the death, so there is no death-censoring table.
  expect_null(env$.death_cens)

  hm_env <- hazard_env(root)
  hazard_run("hm", c("set", "edit-study-choices"), hm_env, list(DECILE_TIME = 3))
  hm_env$COVARIATES <- list(early = "x1", late = "x1")
  warned <- character()
  withCallingHandlers(utils::capture.output(
    hazard_run("hm", c("read-upstream", "tbl-data", "tbl-cohort", "death-censoring", "tbl-audit", "tbl-phases",
                       "edit-fit", "edit-reported", "tbl-calibration", "tbl-gof"), hm_env)
  ), warning = keep)
  expect_true(any(grepl("^3 event\\(s\\) at a iv_dead of exactly zero", warned)))
  expect_identical(sum(hm_env$stage1$data$status == 2), 3L)
  expect_equal(sum(hm_env$dec$events), hm_env$cc$n_events)
  expect_s3_class(hm_env$gof, "data.frame")
  # The %check table scores candidates against the interval-censored fit, whose data carries .ic_lo and .ic_hi.
  utils::capture.output(suppressWarnings(hazard_run("hm", c("tbl-stages", "tbl-estimates", "tbl-not-in-model"), hm_env)))
  nim <- hm_env$not_in_model
  expect_identical(paste(nim$phase, nim$variable),
                   paste(rep(c("early", "late"), each = 3L), c("age", "male", "other")))
})

test_that("hz's ZERO_EVENT_TIME carries through hz.rds to hm and its selection runner (#754 review)", {
  # hz moved the events at zero and fitted them as exact events; hm and the runner
  # reread the cohort, so they must move the same events to the same time, or they
  # fit a response hz did not, and the guard on interval rows stops them.
  skip_hm_runner()
  local_child_chunks()
  half_day <- 0.5 / 365.2425
  data <- hazard_data()
  data$iv_dead[which(data$dead == 1)[1:3]] <- 0
  e <- expect_counts_warning(hm_runner_estate(data = data, choices = list(ZERO_EVENT_TIME = half_day)))
  censoring <- readRDS(hazard_set_path(e$root, "hz.rds"))$censoring
  expect_identical(censoring$zero_event_time, half_day)

  hm_env <- hazard_env(e$root)
  hazard_run("hm", c("set", "edit-study-choices"), hm_env, list(DECILE_TIME = 3))
  hm_env$COVARIATES <- list(early = "x1", late = "x1")
  warned <- character()
  withCallingHandlers(utils::capture.output(
    hazard_run("hm", c("read-upstream", "tbl-data", "tbl-cohort", "tbl-audit", "tbl-phases", "edit-fit"), hm_env)
  ), warning = function(w) {
    warned <<- c(warned, conditionMessage(w))
    invokeRestart("muffleWarning")
  })
  expect_true(any(grepl("^3 event\\(s\\) at a iv_dead of exactly zero are moved to", warned)))
  expect_false(any(grepl("fitted as interval-censored", warned)))
  expect_identical(hm_env$.n_zero, 0L)
  expect_identical(sum(hm_env$d$iv_dead == half_day & hm_env$d$dead == 1), 3L)
  expect_identical(sum(hm_env$stage1$data$status == 2), 0L)

  env <- hm_run_runner(e$root)
  expect_identical(env$n_zero, 0L)
  expect_identical(sum(env$d$iv_dead == half_day & env$d$dead == 1), 3L)
  expect_true(file.exists(hazard_set_path(e$root, "hm-selection.rds")))
})

test_that("hz counts the deaths that censored a reoperation", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  local_child_chunks()
  data <- hazard_data()
  # A reoperation before death in some, none in the rest: follow-up for it ends at death or the close.
  withr::with_seed(1, data$reop <- as.integer(stats::runif(nrow(data)) < 0.2))
  data$iv_reop <- ifelse(data$reop == 1, data$iv_dead / 2, data$iv_dead)
  root <- hazard_study(data)
  env <- hazard_env(root)
  hazard_run("hz", c("set", "edit-study-choices"), env, list(TIME = "iv_reop", EVENT = "reop"))
  out <- paste(utils::capture.output(hazard_run("hz", c("tbl-data", "tbl-cohort", "death-censoring"), env)),
               collapse = "\n")
  censored <- data$reop == 0
  expect_identical(env$.death_cens$n[[1L]], sum(censored & data$dead == 1))
  expect_identical(env$.death_cens$n[[2L]], sum(censored & data$dead == 0))
  expect_match(out, "died: the death censored the event", fixed = TRUE)
})

# An hz template edited as a study author edits it for Shape B: a response with
# its own interval bounds, built after the commented Shape B block. Events at
# time zero get `zero_hi` as their upper bound; every other event is
# interval-censored over the tenth of its time before it.
# The hazard_* helpers live in helper-hazard.R, which the linter does not see.
shape_b_src <- function(zero_hi = "ONE_DAY") {
  src <- readLines(hazard_template("hz"), warn = FALSE)  # nolint: object_usage_linter.
  at <- which(src == "# MIGRATE-END: hz-response-b")
  c(src[seq_len(at)],
    ".t <- as.numeric(d[[TIME]]); .e <- as.numeric(d[[EVENT]])",
    paste0("resp <- data.frame(lo = ifelse(.e == 1 & .t > 0, 0.9 * .t, .t),"),
    paste0("                   hi = ifelse(.e == 1, ifelse(.t == 0, ", zero_hi, ", .t), NA))"),
    src[-seq_len(at)])
}

shape_b_run <- function(src, labels, .local_envir = parent.frame()) {
  data <- hazard_data()  # nolint: object_usage_linter.
  data$iv_dead[which(data$dead == 1)[1:2]] <- 0
  root <- hazard_study(data, .local_envir = .local_envir)  # nolint: object_usage_linter.
  env <- hazard_env(root)  # nolint: object_usage_linter.
  hazard_run("hz", c("set", "edit-study-choices"), env, src = src)  # nolint: object_usage_linter.
  suppressWarnings(utils::capture.output(hazard_run("hz", labels, env, src = src)))  # nolint: object_usage_linter.
  list(env = env, root = root)
}

test_that("under Shape B, theta0 <- \"curve\" keeps the neutral start and prints no curve start (#843)", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  local_child_chunks()
  withr::local_pdf(NULL)
  run <- shape_b_run(shape_b_src(), c("tbl-data", "tbl-cohort", "tbl-phases", "edit-start", "edit-response",
                                      "tbl-response-check", "start-curve-read", "fig-start-curve", "tbl-start-reading",
                                      "start-curve-line"))
  expect_null(run$env$start_reading)
  expect_identical(run$env$theta0_specified,
                   hvtiRtemplates:::.hm_model_start(run$env$phases)[run$env$theta_names])
})

test_that("hz under Shape B with events at time zero conserves on each row's bounds, and hm refuses it", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  local_child_chunks()
  run <- shape_b_run(shape_b_src(), c("tbl-data", "tbl-cohort", "tbl-phases", "edit-start", "edit-response",
                                      "tbl-response-check", "start-curve-read", "guard", "fit-deterministic", "noconserve",
                                      "tbl-conservation-binding", "save"))
  env <- run$env
  # Shape B's response stands: no time column, its own bounds, the two zero-time events on (0, ONE_DAY].
  expect_false("time" %in% names(env$resp))
  expect_identical(env$resp$hi[env$.zero], rep(1 / 365.2425, 2L))
  # One prediction per row, each at its upper bound for an event and its lower for a censored row.
  expect_length(env$.at$newdata$time, nrow(env$resp))
  expect_identical(env$.at$newdata$time, ifelse(is.na(env$resp$hi), env$resp$lo, env$resp$hi))
  expect_true(all(is.finite(env$conservation$sum_lambda)))
  expect_gt(sum(env$fit_det$data$status == 2), 2L)

  # hm rebuilds its response from TIME and EVENT, which cannot carry Shape B's bounds.
  hm_env <- hazard_env(run$root)
  hazard_run("hm", c("set", "edit-study-choices"), hm_env)
  expect_error(
    suppressWarnings(utils::capture.output(hazard_run("hm", c("read-upstream", "tbl-data", "tbl-cohort"), hm_env))),
    "hz used Shape B, which this template does not carry forward"
  )
})

test_that("hz stops when Shape B leaves an event at time zero with an upper bound of zero", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  local_child_chunks()
  expect_error(shape_b_run(shape_b_src(zero_hi = "0"), c("tbl-data", "tbl-cohort", "tbl-phases", "edit-start",
                                                         "edit-response")),
               "Shape B replaced the response with an upper bound of zero")
})

# hp draws its empirical curve from TIME and EVENT, which under Shape B are each
# interval's upper bound and whether an event was found there. ac.rds is a stand-in
# on the same rows; hp reads it before the guard and never draws it here.
hz_save_labels <- c("tbl-data", "tbl-cohort", "tbl-phases", "edit-start", "edit-response", "tbl-response-check",
                    "start-curve-read", "guard", "fit-deterministic", "noconserve", "tbl-conservation-binding", "save")

hp_on_root <- function(root) {
  # Its lineage counts the two zero times again, and says so; hz already has.
  ac <- suppressWarnings(hazard_lineage(root))  # nolint: object_usage_linter.
  hazard_save(list(overall = data.frame(time = 1)), ac, hazard_set_path(root, "ac.rds"))  # nolint: object_usage_linter.
  suppressWarnings(utils::capture.output(env <- hazard_downstream("hp", root)))  # nolint: object_usage_linter.
  env
}

hp_after_hz <- function(src) {
  hp_on_root(shape_b_run(src, hz_save_labels, .local_envir = parent.frame())$root)
}

# An hz template edited as the distal study's was: its data chunk moves the events
# at time zero to a small positive time itself, so hz fits them as exact events and
# records no ZERO_EVENT_TIME, while hp and hm reread the data with them at zero.
moved_src <- function() {
  src <- readLines(hazard_template("hz"), warn = FALSE)  # nolint: object_usage_linter.
  at <- which(src == "d <- job_data$data")
  c(src[seq_len(at)], "d$iv_dead[d$iv_dead <= 0] <- 1e-4", src[-seq_len(at)])
}

test_that("hp refuses an hz fitted under Shape B, and reads one fitted on TIME and EVENT", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  local_child_chunks()
  expect_error(hp_after_hz(shape_b_src()), "hz used Shape B, which this template does not carry forward")
  # Shape A with the same two events at time zero: hz fits them on (0, one day], and hp reads it.
  env <- hp_after_hz(readLines(hazard_template("hz"), warn = FALSE))  # nolint: object_usage_linter.
  expect_identical(env$.n_interval, 2L)
  expect_identical(env$.n_zero, 2L)
  # Shape A with ZERO_EVENT_TIME: hz moved the two events and fitted them as exact, so
  # none is interval-censored, and hp must not count them at zero in its own data.
  src <- readLines(hazard_template("hz"), warn = FALSE)  # nolint: object_usage_linter.
  src <- sub("^ZERO_EVENT_TIME <- NULL", "ZERO_EVENT_TIME <- 0.5 / 365.2425", src)
  env <- hp_after_hz(src)
  expect_identical(env$hz_art$censoring$zero_event_time, 0.5 / 365.2425)
  expect_identical(env$.n_interval, 0L)
  expect_identical(env$.n_zero, 0L)
})

test_that("hp and hm stop when hz moved its events at time zero in its own data, and do not call it Shape B", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  local_child_chunks()
  run <- shape_b_run(moved_src(), hz_save_labels)
  expect_identical(sum(run$env$fit_det$data$status == 2), 0L)
  expect_null(run$env$ZERO_EVENT_TIME)
  msg <- "fitted 2 of them as something other than an interval on \\(0, one day\\]"
  err <- expect_error(hp_on_root(run$root), msg)
  expect_no_match(conditionMessage(err), "Shape B")
  hm_env <- hazard_env(run$root)  # nolint: object_usage_linter.
  hazard_run("hm", c("set", "edit-study-choices"), hm_env)  # nolint: object_usage_linter.
  err <- expect_error(
    suppressWarnings(utils::capture.output(hazard_run("hm", c("read-upstream", "tbl-data", "tbl-cohort"), hm_env))),
    msg
  )
  expect_no_match(conditionMessage(err), "Shape B")
  # An hz.rds from before hz recorded how it fits them is still sent back to hz, ahead of the stop above.
  path <- hazard_set_path(run$root, "hz.rds")  # nolint: object_usage_linter.
  hz_art <- readRDS(path)
  hz_art$censoring <- NULL
  saveRDS(hz_art, path)
  hm_env <- hazard_env(run$root)  # nolint: object_usage_linter.
  hazard_run("hm", c("set", "edit-study-choices"), hm_env)  # nolint: object_usage_linter.
  expect_error(
    suppressWarnings(utils::capture.output(hazard_run("hm", c("read-upstream", "tbl-data", "tbl-cohort"), hm_env))),
    "hz.rds does not record how hz fitted them"
  )
})
