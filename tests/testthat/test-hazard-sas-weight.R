# PROC HAZARD's WEIGHT statement in the hz and hm templates. WEIGHT is the value
# of an event: setlik.c multiplies it into event and interval rows only, so a
# right-censored row counts 1 whatever its WEIGHT (TemporalHazard#755). The
# templates apply it that way, as weights = ifelse(status == 0, 1, WT). The data
# here carry a weight that is NOT 1 on many censored rows, so that form and a
# bare WT, the case weight hazard()'s `weights` would otherwise be, give
# different weights and different fits, and each test can tell them apart.

# hazard_data() with a weight of 1, 2 or 3 by row, on event and censored rows alike.
weight_data <- function() {
  d <- hazard_data()  # nolint: object_usage_linter.
  d$wt <- rep_len(c(1, 2, 3), nrow(d))
  d
}

sas_form <- function(d) ifelse(d$dead == 0, 1, d$wt)

# Run hz on from tbl-convergence through fig-fit, whose `.km` the log-scale figures reuse.
hz_overlay <- function(env) {
  labels <- c("edit-multistart", "tbl-multistart", "noconserve", "tbl-conservation-binding", "estimates",
              "tbl-estimates", "fig-fit")
  suppressWarnings(utils::capture.output(hazard_run("hz", labels, env)))  # nolint: object_usage_linter.
  invisible(env)
}

test_that("the data can tell the SAS form from a case weight", {
  d <- weight_data()
  expect_gt(sum(d$dead == 0 & d$wt != 1), 10L)
  expect_gt(sum(d$dead == 1 & d$wt != 1), 10L)
})

test_that(".sas_event_weights() weights an event by WEIGHT and a censored row by 1", {
  d <- data.frame(dead = c(1, 0, 0, 1, 2, NA), wt = c(2, 3, 0, 0.5, 4, 7))
  w <- hvtiRtemplates:::.sas_event_weights(d, "dead", "wt")
  # An event weighs WEIGHT times its count; a censored or unrecorded row weighs 1.
  expect_identical(w, c(2, 1, 1, 0.5, 8, 1))
  # Not the case weight: the censored rows' WEIGHT (3 and 0) is not used.
  expect_false(isTRUE(all.equal(w, d$wt)))
  # No WEIGHT statement: NULL, which hazard() reads as unit weights.
  expect_null(hvtiRtemplates:::.sas_event_weights(d, "dead", NULL))
  # A WEIGHT that names no column stops, rather than read as NULL and fit unweighted.
  expect_error(hvtiRtemplates:::.sas_event_weights(d, "dead", "severity"), "WEIGHT names severity")
  # A censored row never reads its weight, so a missing one there is no error;
  # an event row does, so one there stops.
  d$wt[[2L]] <- NA
  expect_identical(hvtiRtemplates:::.sas_event_weights(d, "dead", "wt")[[2L]], 1)
  d$wt[[1L]] <- NA
  expect_error(hvtiRtemplates:::.sas_event_weights(d, "dead", "wt"), "1 event row\\(s\\) have a missing")
  d$wt[[1L]] <- -1
  expect_error(hvtiRtemplates:::.sas_event_weights(d, "dead", "wt"), "negative")
})

test_that("hz fits WEIGHT as PROC HAZARD does, not as a case weight, and conserves the weighted events", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.3.2")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  data <- weight_data()
  # theta0 <- NULL: the default "curve" reads an unweighted Nelson-Aalen curve and refuses a weighted job (#832).
  env <- hz_fit_run("tbl-convergence", data = data, choices = list(WEIGHT = "wt", theta0 = NULL))
  expect_identical(env$fit_det$data$weights, sas_form(data))
  ctl <- list(conserve = TRUE, n_starts = 1, maxit = 2000)
  fit_with <- function(w) {
    suppressWarnings(TemporalHazard::hazard(survival::Surv(iv_dead, dead) ~ 1, data = data, weights = w,
                                            dist = "multiphase", phases = env$phases, theta = env$theta0,
                                            fit = TRUE, control = ctl))
  }
  sas <- fit_with(sas_form(data))
  expect_equal(env$fit_det$fit$objective, sas$fit$objective, tolerance = 1e-8)
  expect_equal(unname(env$fit_det$fit$theta), unname(sas$fit$theta), tolerance = 1e-6)
  # The weight reaches the likelihood, and the case weight is another model.
  expect_gt(abs(env$fit_det$fit$objective - fit_with(NULL)$fit$objective), 1)
  expect_gt(abs(env$fit_det$fit$objective - fit_with(data$wt)$fit$objective), 1)

  # Both sides of Conservation of Events carry the weights: the observed count
  # is the weighted events, and a conserved fit expects that many.
  utils::capture.output(hazard_run("hz", "tbl-expected-events", env))
  observed <- env$expected_events$count[env$expected_events$quantity == "observed"]
  expected <- env$expected_events$count[env$expected_events$quantity == "expected, all phases"]
  expect_identical(observed, sum(data$wt[data$dead == 1]))
  expect_gt(observed, sum(data$dead) + 10)
  expect_equal(expected / observed, 1, tolerance = 1e-3)

  # The nonparametric overlays carry the same weights: the cumulative hazard the
  # log-scale figures draw is the weighted Nelson-Aalen, sum(w dN) / sum(w Y).
  hz_overlay(env)
  # The conservation table, too: the conserved fit's weighted expected events
  # equal its weighted observed ones, so its excess is near zero.
  expect_true(env$conservation$applied[[1L]])
  expect_identical(env$conservation$events[[1L]], sum(data$wt[data$dead == 1]))
  expect_lt(abs(env$conservation$excess[[1L]]) / env$conservation$events[[1L]], 1e-3)
  # From the rows the job read, which it reads back from the registered dataset.
  rows <- env$d
  w <- sas_form(rows)
  tt <- sort(unique(rows$iv_dead[rows$dead == 1]))
  na <- cumsum(vapply(tt, function(x) sum(w[rows$iv_dead == x & rows$dead == 1]) / sum(w[rows$iv_dead >= x]), 0))
  at <- match(tt, env$.km$time)
  expect_false(anyNA(at))
  expect_equal(env$.km$cumhaz[at], na, tolerance = 1e-10)
  plain <- survival::survfit(survival::Surv(iv_dead, dead) ~ 1, data = rows)
  expect_gt(max(abs(env$.km$survival[-1L] / 100 - plain$surv)), 0.05)
})

test_that("hz with no WEIGHT fits unit weights, as before", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.3.2")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  data <- weight_data()
  env <- hz_fit_run("tbl-convergence", data = data)
  expect_null(env$WEIGHT)
  expect_null(env$wts)
  expect_true(is.null(env$fit_det$data$weights) || all(env$fit_det$data$weights == 1))
  # The overlay is the unweighted Kaplan-Meier estimate and its band, as before.
  hz_overlay(env)
  plain <- survival::survfit(survival::Surv(iv_dead, dead) ~ 1, data = data, conf.int = 0.68268948)
  expect_identical(env$.km$survival, 100 * c(1, plain$surv))
  expect_identical(env$.km$lower, 100 * c(1, plain$lower))
})

test_that("WEIGHT travels in hz's selection, and hm and its runner weight the events as hz did", {
  skip_hm_runner()
  data <- weight_data()
  e <- hm_runner_estate(data = data, choices = list(WEIGHT = "wt", theta0 = NULL))
  saved <- readRDS(hazard_set_path(e$root, "hz.rds"))
  expect_identical(attr(saved, "hvti_provenance")$selection$weight, "wt")

  # hm: both stages fit hz's weights, with no edit.
  env <- globalenv()
  suppressWarnings(utils::capture.output({
    hazard_run("hm", c("set", "edit-study-choices"), env)
    env$COVARIATES <- list(early = "x1", late = c("x1", "age"))
    hazard_run("hm", c("read-upstream", "tbl-data", "tbl-cohort", "tbl-audit", "tbl-phases", "edit-fit"), env)
  }))
  expect_identical(env$WEIGHT, "wt")
  expect_identical(env$stage1$data$weights, sas_form(data))
  expect_identical(env$stage2$data$weights, sas_form(data))

  # The runner screens the same weighted model, its base and the model it ends on.
  run <- hm_run_runner(e$root)
  expect_identical(run$weight_col, "wt")
  expect_identical(run$fit_env$base$data$weights, sas_form(data))
  # hzr_stepwise() returns the final fit itself. It stepped, so this is a refit's.
  expect_gt(nrow(run$fit_env$sw$steps), 0L)
  expect_identical(run$fit_env$sw$data$weights, sas_form(data))
})

test_that("hp stops on a weighted hz fit by its weight, not as rows that differ from ac's", {
  root <- hazard_study()
  lineage <- hazard_lineage(root)
  hazard_save(list(overall = data.frame(time = 1)), lineage, hazard_set_path(root, "ac.rds"))
  weighted <- lineage
  weighted$selection$weight <- "wt"
  hazard_save(list(deterministic = list(ok = TRUE)), weighted, hazard_set_path(root, "hz.rds"))
  msg <- tryCatch({
    hazard_downstream("hp", root)
    "no error"
  }, error = conditionMessage)
  expect_match(msg, "weights each event by WEIGHT (\"wt\")", fixed = TRUE)
  expect_false(grepl("read different data", msg, fixed = TRUE))
  # The same hand-offs without the weight raise neither message: the stop is the weight's.
  hazard_save(list(deterministic = list(ok = TRUE)), lineage, hazard_set_path(root, "hz.rds"))
  msg <- tryCatch({
    hazard_downstream("hp", root)
    "no error"
  }, error = conditionMessage)
  expect_false(grepl("WEIGHT|read different data", msg))
})

test_that("hz's conservation table counts start/stop rows from their start, weighted or not", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.3.2")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  data <- start_stop_data()  # nolint: object_usage_linter.
  data$wt <- rep_len(c(1, 2, 3), nrow(data))
  expect_gt(sum(data$iv_start > 0), 50L)
  for (weighted in c(TRUE, FALSE)) {
    choices <- c(start_stop_choices, if (weighted) list(WEIGHT = "wt"))  # nolint: object_usage_linter.
    env <- hz_fit_run("noconserve", data = data, choices = choices)
    utils::capture.output(hazard_run("hz", "tbl-conservation-binding", env))
    rows <- env$d
    w <- if (weighted) sas_form(rows) else rep(1, nrow(rows))
    expect_true(env$conservation$applied[[1L]], info = weighted)
    expect_equal(env$conservation$events[[1L]], sum(w * rows$dead), info = weighted)
    # Conserved over the time at risk: each row adds w * (H(stop) - H(start)), so
    # the excess is near zero. Counting H(stop) alone would add every row's
    # hazard before its start.
    expect_lt(abs(env$conservation$excess[[1L]]) / env$conservation$events[[1L]], 1e-3, label = weighted)
    h <- function(t) unname(predict(env$fit_det, newdata = data.frame(time = t), type = "cumulative_hazard"))
    expect_gt(sum(w * h(rows$iv_dead)) - env$conservation$events[[1L]], 1)
  }
})

test_that("hs stops on a weighted hm model by its weight", {
  root <- hazard_study()
  lineage <- hazard_lineage(root)
  lineage$selection$weight <- "wt"
  hazard_upstream(root, lineage)
  expect_error(hazard_downstream("hs-setup", root), "weights each event by WEIGHT (\"wt\")", fixed = TRUE)
  # hs-score scores start/stop segments, so its weighted model is a start/stop one.
  lineage$selection$start <- "iv_start"
  hazard_upstream(root, lineage)
  expect_error(hazard_downstream("hs-score", root), "weights each event by WEIGHT (\"wt\")", fixed = TRUE)
  # The same model without the weight passes the guard: the stop is the weight's.
  lineage$selection$weight <- NULL
  hazard_upstream(root, lineage)
  msg <- tryCatch({
    hazard_downstream("hs-score", root)
    "no error"
  }, error = conditionMessage)
  expect_false(grepl("WEIGHT", msg, fixed = TRUE))
  expect_error(hvtiRtemplates:::.stop_weighted_prediction("wt", "the hm model for a"),
               "^The model in the hm model for a weights each event")
  expect_true(hvtiRtemplates:::.stop_weighted_prediction(NULL, "hm.rds"))
  # hs-concordance reads each model's selection in a loop; its guard is on that record.
  conc <- readLines(hazard_template("hs-concordance"), warn = FALSE)
  expect_length(grep(".stop_weighted_prediction(.rec$weight,", conc, fixed = TRUE), 1L)
})

test_that(".sas_event_weights() reads a factor WEIGHT by its labels, not its level codes", {
  d <- data.frame(dead = c(1, 1, 0), wt = factor(c("10", "2", "5")))
  # Level codes would be 1 and 2 ("10" sorts before "2"); the labels are 10 and 2.
  expect_identical(hvtiRtemplates:::.sas_event_weights(d, "dead", "wt"), c(10, 2, 1))
})

test_that("an event at time zero keeps its WEIGHT on (0, one day], and the weighted fit conserves it", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.3.2")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  data <- weight_data()
  zero <- which(data$dead == 1 & data$wt == 3)[1:3]
  data$iv_dead[zero] <- 0
  env <- suppressWarnings(hz_fit_run("noconserve", data = data, choices = list(WEIGHT = "wt", theta0 = NULL)))
  utils::capture.output(hazard_run("hz", "tbl-conservation-binding", env))
  rows <- env$d
  at <- which(rows$iv_dead == 0 & rows$dead == 1)
  expect_length(at, 3L)
  # The three are interval rows, each weighted 3, not 1.
  expect_identical(env$fit_det$data$status[at], rep(2, 3L))
  expect_identical(env$fit_det$data$weights[at], rep(3, 3L))
  expect_identical(env$fit_det$data$weights, sas_form(rows))
  # Conservation counts them at their upper bound, with their weight, on both sides.
  expect_true(env$conservation$applied[[1L]])
  expect_identical(env$conservation$events[[1L]], sum(sas_form(rows) * rows$dead))
  expect_lt(abs(env$conservation$excess[[1L]]) / env$conservation$events[[1L]], 1e-3)
})

test_that(".case_weights() weights every row, censored rows too, and refuses a bad weight", {
  d <- data.frame(dead = c(1, 0, 1, 0), wt = c(0.5, 0.25, 1, 0.75))
  expect_identical(hvtiRtemplates:::.case_weights(d, "wt"), c(0.5, 0.25, 1, 0.75))
  expect_error(hvtiRtemplates:::.case_weights(d, "nope"), "CASE_WEIGHT names nope")
  d$wt[2] <- NA
  expect_error(hvtiRtemplates:::.case_weights(d, "wt"), "^1 row\\(s\\) have a missing")
  d$wt <- as.character(d$wt)
  expect_error(hvtiRtemplates:::.case_weights(d, "wt"), "^4 row\\(s\\)")
})

test_that("hz fits CASE_WEIGHT on every row, as the SAS EVENT=dead_wt RCENSOR=cens_wt jobs do", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.3.2")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  data <- weight_data()
  env <- hz_fit_run("tbl-convergence", data = data, choices = list(CASE_WEIGHT = "wt", theta0 = NULL))
  expect_identical(env$fit_det$data$weights, as.numeric(data$wt))
  ctl <- list(conserve = TRUE, n_starts = 1, maxit = 2000)
  fit_with <- function(w) {
    suppressWarnings(TemporalHazard::hazard(survival::Surv(iv_dead, dead) ~ 1, data = data, weights = w,
                                            dist = "multiphase", phases = env$phases, theta = env$theta0,
                                            fit = TRUE, control = ctl))
  }
  expect_equal(env$fit_det$fit$objective, fit_with(data$wt)$fit$objective, tolerance = 1e-8)
  # Not the SAS WEIGHT form, which leaves a censored row at 1.
  expect_gt(abs(env$fit_det$fit$objective - fit_with(sas_form(data))$fit$objective), 1)
  # The overlay is the case-weighted Kaplan-Meier estimate.
  hz_overlay(env)
  km <- survival::survfit(survival::Surv(iv_dead, dead) ~ 1, data = env$d, weights = env$d$wt)
  expect_equal(env$.km$survival[-1L], 100 * km$surv, tolerance = 1e-10)
})

test_that("WEIGHT and CASE_WEIGHT together stop, naming both", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.3.2")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  expect_error(hz_fit_run("tbl-convergence", data = weight_data(), choices = list(WEIGHT = "wt", CASE_WEIGHT = "wt", theta0 = NULL)),
               "Set WEIGHT or CASE_WEIGHT, not both")
})

test_that("hp and hm stop on a case-weighted hz fit, naming CASE_WEIGHT", {
  root <- hazard_study()
  lineage <- hazard_lineage(root)
  hazard_save(list(overall = data.frame(time = 1)), lineage, hazard_set_path(root, "ac.rds"))
  weighted <- lineage
  weighted$selection$case_weight <- "wt"
  hazard_save(list(deterministic = list(ok = TRUE)), weighted, hazard_set_path(root, "hz.rds"))
  msg <- function(prefix) {
    tryCatch({
      hazard_downstream(prefix, root)
      "no error"
    }, error = conditionMessage)
  }
  expect_match(msg("hp"), "weights every patient by CASE_WEIGHT (\"wt\")", fixed = TRUE)
  expect_match(msg("hm"), "fitted with CASE_WEIGHT (\"wt\")", fixed = TRUE)
})

test_that("hp stops on a case-weighted ac life table by its weight, not as rows that differ from hz's", {
  root <- hazard_study()
  lineage <- hazard_lineage(root)
  weighted <- lineage
  weighted$selection$case_weight <- "wt"
  hazard_save(list(overall = data.frame(time = 1)), weighted, hazard_set_path(root, "ac.rds"))
  hazard_save(list(deterministic = list(ok = TRUE)), lineage, hazard_set_path(root, "hz.rds"))
  msg <- tryCatch({
    hazard_downstream("hp", root)
    "no error"
  }, error = conditionMessage)
  expect_match(msg, "The life table in ac.rds weights every patient by CASE_WEIGHT (\"wt\")", fixed = TRUE)
  expect_false(grepl("read different data", msg, fixed = TRUE))
})

test_that("hm's selection runner and bh's runner stop on a case-weighted hz fit, naming CASE_WEIGHT", {
  # Rollup review of 1.7.4: both read only WEIGHT, so they screened a
  # case-weighted hz fit unweighted and said nothing.
  skip_hm_runner()
  e <- hm_runner_estate(data = weight_data(), choices = list(CASE_WEIGHT = "wt", theta0 = NULL))
  expect_identical(attr(readRDS(hazard_set_path(e$root, "hz.rds")), "hvti_provenance")$selection$case_weight, "wt")
  for (prefix in c("hm", "bh")) {
    expect_error(hm_run_runner(e$root, hm_runner_settings(), prefix = prefix), "fitted with CASE_WEIGHT (\"wt\")",
                 fixed = TRUE)
  }
})
