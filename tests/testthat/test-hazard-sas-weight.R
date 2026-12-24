# PROC HAZARD's WEIGHT statement in the hz and hm templates. WEIGHT is the value
# of an event: production HAZARD 4.3.0 multiplies it into the event term and
# counts every row's exposure once (TemporalHazard#840). The templates pass it as
# hazard()'s event_weights. The data here carry a weight that is not 1 on events
# and censored rows alike, so that model, the case weight, and the form fitted
# through 1.7.8, weights = ifelse(status == 0, 1, WT), are three different fits,
# and each test can tell them apart.

# hazard_data() with a weight of 1, 2 or 3 by row, on event and censored rows alike.
weight_data <- function() {
  d <- hazard_data()  # nolint: object_usage_linter.
  d$wt <- rep_len(c(1, 2, 3), nrow(d))
  d
}

# The event weights the templates pass: a censored row has no event term and carries 1.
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
  w <- hvtiRtemplates:::.sas_event_weights(d, "dead", "wt", "event")
  # An event weighs WEIGHT times its count; a censored or unrecorded row weighs 1.
  expect_identical(w, c(2, 1, 1, 0.5, 8, 1))
  # Not the case weight: the censored rows' WEIGHT (3 and 0) is not used.
  expect_false(isTRUE(all.equal(w, d$wt)))
  # No WEIGHT statement: NULL, which hazard() reads as unit weights.
  expect_null(hvtiRtemplates:::.sas_event_weights(d, "dead", NULL))
  # A WEIGHT that names no column stops, rather than read as NULL and fit unweighted.
  expect_error(hvtiRtemplates:::.sas_event_weights(d, "dead", "severity", "event"), "WEIGHT names severity")
  # PROC HAZARD deletes a row with a missing or negative WEIGHT whatever its
  # status, so one on a censored row stops as one on an event row does.
  for (row in 1:2) {
    for (value in c(NA, -1, Inf)) {
      bad <- d
      bad$wt[[row]] <- value
      expect_error(hvtiRtemplates:::.sas_event_weights(bad, "dead", "wt", "event"), "^1 row\\(s\\) have a missing, negative")
    }
  }
})

test_that("a weighted job stops on a hazard() that has no event_weights, rather than fit unweighted", {
  old <- c("formula", "data", "weights", "...")
  expect_error(hvtiRtemplates:::.check_event_weights_engine("wt", old), "needs TemporalHazard 1.4.3 or later")
  expect_true(hvtiRtemplates:::.check_event_weights_engine(NULL, old))
  expect_true(hvtiRtemplates:::.check_event_weights_engine("wt", c(old, "event_weights")))
})

test_that("hz fits WEIGHT as production PROC HAZARD does: weighted events over follow-up counted once", {
  skip_on_cran()
  if (weight_engine_too_old()) return(invisible())
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  data <- weight_data()
  # A constant hazard has a closed form under each model, so this does not rest
  # on hazard()'s own weighting: 4.3.0's is sum(w d) / sum(t).
  one <- hz_fit_run("fit-deterministic", data = data,
                    choices = list(WEIGHT = "wt", theta0 = NULL,
                                   phases = list(constant = TemporalHazard::hzr_phase("constant"))))
  rate <- exp(unname(coef(one$fit_det)[["constant.log_mu"]]))
  w <- sas_form(data)
  expect_equal(rate, sum(w * data$dead) / sum(data$iv_dead), tolerance = 1e-5)
  # The form fitted through 1.7.8 weighted an event row's follow-up too, and a case weight every row's.
  expect_gt(abs(rate / (sum(w * data$dead) / sum(w * data$iv_dead)) - 1), 0.02)
  expect_gt(abs(rate / (sum(data$wt * data$dead) / sum(data$wt * data$iv_dead)) - 1), 0.02)
})

test_that("hz's reported fit, conservation and overlay weight the events and not the follow-up", {
  skip_on_cran()
  if (weight_engine_too_old()) return(invisible())
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  data <- weight_data()
  # theta0 <- NULL: the default "curve" reads an unweighted Nelson-Aalen curve and refuses a weighted job (#832).
  env <- hz_fit_run("tbl-convergence", data = data, choices = list(WEIGHT = "wt", theta0 = NULL))
  expect_identical(env$fit_det$data$event_weights, sas_form(data))
  expect_null(env$wts)
  ctl <- list(conserve = TRUE, n_starts = 1, maxit = 2000)
  fit_with <- function(w = NULL, ew = NULL) {
    suppressWarnings(TemporalHazard::hazard(survival::Surv(iv_dead, dead) ~ 1, data = data, weights = w,
                                            event_weights = ew, dist = "multiphase", phases = env$phases,
                                            theta = env$theta0, fit = TRUE, control = ctl))
  }
  sas <- fit_with(ew = sas_form(data))
  expect_equal(env$fit_det$fit$objective, sas$fit$objective, tolerance = 1e-8)
  expect_equal(unname(env$fit_det$fit$theta), unname(sas$fit$theta), tolerance = 1e-6)
  # Not the unweighted fit, the case weight, or the form fitted through 1.7.8.
  for (other in list(NULL, data$wt, sas_form(data))) {
    expect_gt(abs(env$fit_det$fit$objective - fit_with(other)$fit$objective), 1)
  }

  # Conservation of Events: the observed count is the weighted events, and the
  # expected one is the cumulative hazard of every patient, each counted once.
  utils::capture.output(hazard_run("hz", "tbl-expected-events", env))
  observed <- env$expected_events$count[env$expected_events$quantity == "observed"]
  expected <- env$expected_events$count[env$expected_events$quantity == "expected, all phases"]
  expect_identical(observed, sum(data$wt[data$dead == 1]))
  expect_gt(observed, sum(data$dead) + 10)
  expect_equal(expected, sum(predict(env$fit_det, type = "cumulative_hazard")), tolerance = 1e-8)
  expect_equal(expected / observed, 1, tolerance = 1e-3)

  hz_overlay(env)
  expect_true(env$conservation$applied[[1L]])
  expect_identical(env$conservation$events[[1L]], sum(data$wt[data$dead == 1]))
  expect_lt(abs(env$conservation$excess[[1L]]) / env$conservation$events[[1L]], 1e-3)
  # The overlay the figures draw is sum(w dN) / Y, with Y the patients at risk,
  # from the rows the job read back from the registered dataset.
  rows <- env$d
  w <- sas_form(rows)
  tt <- sort(unique(rows$iv_dead[rows$dead == 1]))
  na <- cumsum(vapply(tt, function(x) sum(w[rows$iv_dead == x & rows$dead == 1]) / sum(rows$iv_dead >= x), 0))
  at <- match(tt, env$.km$time)
  expect_false(anyNA(at))
  expect_equal(env$.km$cumhaz[at], na, tolerance = 1e-10)
  expect_equal(env$.km$survival[at], 100 * exp(-na), tolerance = 1e-10)
  # The running figures end where the table does.
  utils::capture.output(suppressWarnings(hazard_run("hz", "fig-conservation", env)))
  expect_equal(utils::tail(env$.running$observed, 1L), observed)
  # The nomogram says its survival columns are not patient survival.
  note <- utils::capture.output(hazard_run("hz", c("tbl-nomogram", "nomogram-note"), env))
  expect_match(paste(note, collapse = "\n"), "not patient survival", fixed = TRUE)
})

test_that(".event_weighted_curve() is the Nelson-Aalen estimate with weighted events and patients at risk counted once", {
  time <- c(2, 3, 3, 5, 7)
  status <- c(1, 1, 0, 0, 1)
  km <- survival::survfit(survival::Surv(time, status) ~ 1)
  one <- hvtiRtemplates:::.event_weighted_curve(time, status, rep(1, 5))
  # With every weight 1 it is the ordinary estimate and its variance.
  expect_equal(one$time, c(0, km$time))
  expect_equal(one$cumhaz, c(0, km$cumhaz))
  expect_equal(one$lower, 100 * exp(-(one$cumhaz + c(0, km$std.chaz))))
  # By hand: 4 at risk of 5 entered; an event of value 2 at t = 2, of 3 at t = 3, of 1 at t = 7.
  two <- hvtiRtemplates:::.event_weighted_curve(time, status, c(2, 3, 1, 1, 1))
  expect_equal(two$cumhaz, c(0, cumsum(c(2 / 5, 3 / 4, 0, 1 / 1))))
  expect_equal(two$lower[[3L]], 100 * exp(-(2 / 5 + 3 / 4 + sqrt(4 / 25 + 9 / 16))))
  # Start/stop rows are at risk only after they start.
  start <- c(0, 0, 2, 0, 3)
  seg <- survival::survfit(survival::Surv(start, time, status) ~ 1)
  got <- hvtiRtemplates:::.event_weighted_curve(time, status, rep(1, 5), start = start)
  expect_equal(got$cumhaz, c(0, seg$cumhaz))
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
  expect_null(env$ews)
  expect_identical(env$fit_det$spec$objective, "likelihood")
  expect_true(is.null(env$fit_det$data$weights) || all(env$fit_det$data$weights == 1))
  # The overlay is the unweighted Kaplan-Meier estimate and its band, as before.
  hz_overlay(env)
  plain <- survival::survfit(survival::Surv(iv_dead, dead) ~ 1, data = data, conf.int = 0.68268948)
  expect_identical(env$.km$survival, 100 * c(1, plain$surv))
  expect_identical(env$.km$lower, 100 * c(1, plain$lower))
})

test_that("WEIGHT travels in hz's selection, and hm and its runner weight the events as hz did", {
  skip_hm_runner()
  if (weight_engine_too_old()) return(invisible())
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
  expect_identical(env$stage1$data$event_weights, sas_form(data))
  expect_identical(env$stage2$data$event_weights, sas_form(data))

  # The runner screens the same weighted model, its base and the model it ends on.
  run <- hm_run_runner(e$root)
  expect_identical(run$weight_col, "wt")
  expect_identical(run$fit_env$base$data$event_weights, sas_form(data))
  # hzr_stepwise() returns the final fit itself. It stepped, so this is a refit's.
  expect_gt(nrow(run$fit_env$sw$steps), 0L)
  expect_identical(run$fit_env$sw$data$event_weights, sas_form(data))

  # An hz.rds from 1.7.8 or earlier carries no event weights: its shapes are
  # another model's, so hm and the runners stop rather than build on it.
  old <- saved
  old$deterministic$data$event_weights <- NULL
  saveRDS(old, hazard_set_path(e$root, "hz.rds"))
  expect_error(hazard_downstream("hm", e$root), "hvtiRtemplates 1.7.8 or earlier")
  for (prefix in c("hm", "bh")) {
    expect_error(hm_run_runner(e$root, hm_runner_settings(), prefix = prefix), "hvtiRtemplates 1.7.8 or earlier")
  }
})

test_that("a weighted job or runner copied before 1.7.9 stops, rather than pass event weights as case weights", {
  d <- weight_data()
  # Their calls, as 1.7.8's templates and runners write them.
  expect_error(hvtiRtemplates:::.sas_event_weights(d, "dead", "wt"), "upgrade_job", fixed = TRUE)
  expect_error(hvtiRtemplates:::.hz_response(d, NULL, "iv_dead", "dead", 1 / 365.2425, "wt"), "upgrade_job", fixed = TRUE)
  # An unweighted one runs as before.
  expect_null(hvtiRtemplates:::.sas_event_weights(d, "dead", NULL))
  plain <- hvtiRtemplates:::.hz_response(d, NULL, "iv_dead", "dead", 1 / 365.2425, NULL)
  expect_null(plain$event_weights)
  expect_identical(plain$objective, "likelihood")
  resp <- hvtiRtemplates:::.hz_response(d, NULL, "iv_dead", "dead", 1 / 365.2425, "wt", fitted_as = "event")
  expect_identical(resp$event_weights, sas_form(d))
  expect_identical(resp$objective, "sas")
})

test_that("every hazard() call in hz, hm and their runners passes the event weights and the objective", {
  # A fit that lost either would be another model, and most of these calls are
  # sensitivity fits whose numbers nothing else here reads.
  calls <- function(x) {
    if (!is.call(x) && !is.expression(x)) return(list())
    own <- if (is.call(x) && identical(x[[1L]], quote(hazard))) list(x)
    c(own, unlist(lapply(as.list(x), function(e) if (missing(e)) list() else calls(e)), recursive = FALSE))
  }
  code <- function(file) {
    if (!grepl("[.]qmd$", file)) return(parse(file, keep.source = FALSE))
    out <- withr::local_tempfile(fileext = ".R")
    knitr::purl(file, out, documentation = 0L, quiet = TRUE)
    parse(out, keep.source = FALSE)
  }
  runner <- function(name) system.file("runners", name, package = "hvtiRtemplates", mustWork = TRUE)
  files <- c(hz = hazard_template("hz"), hm = hazard_template("hm"),
             hm_runner = runner("hm-runner.R"), bh_runner = runner("bh-runner.R"))
  found <- lapply(files, function(f) calls(code(f)))
  expect_identical(lengths(found), c(hz = 6L, hm = 3L, hm_runner = 1L, bh_runner = 1L))
  for (nm in names(found)) {
    for (one in found[[nm]]) {
      expect_identical(one$event_weights, quote(ews), info = nm)
      # CASE_WEIGHT is hz's alone, and nothing passes the event weights as case weights.
      expect_identical(one$weights, if (nm == "hz") quote(wts), info = nm)
      expect_true(as.character(one$objective) %in% c("objective", ".objective"), info = nm)
    }
  }
})

test_that("hm and both runners fit a weighted event at time zero as hz did, and record it", {
  skip_hm_runner()
  if (weight_engine_too_old()) return(invisible())
  data <- weight_data()
  data$iv_dead[which(data$dead == 1 & data$wt == 3)[1:3]] <- 0
  e <- suppressWarnings(hm_runner_estate(data = data, choices = list(WEIGHT = "wt", theta0 = NULL)))
  env <- globalenv()
  suppressWarnings(utils::capture.output({
    hazard_run("hm", c("set", "edit-study-choices"), env)
    env$COVARIATES <- list(early = "x1", late = "x1")
    hazard_run("hm", c("read-upstream", "tbl-data", "tbl-cohort", "tbl-audit", "tbl-phases", "edit-fit"), env)
  }))
  expect_identical(sum(env$stage1$data$status == 2), 3L)
  run <- suppressWarnings(hm_run_runner(e$root, hm_runner_settings()))
  boot <- suppressWarnings(hm_run_runner(e$root, list(FINISHED = TRUE, N_BOOT = 2L), prefix = "bh"))
  for (fit in list(env$stage1, env$stage2, run$fit_env$base, boot$fit_env$base)) {
    expect_identical(fit$data$event_weights, sas_form(data))
    expect_identical(fit$spec$objective, "sas")
  }
  # Each says how it applied WEIGHT, for the reports that read it.
  screen <- readRDS(hazard_set_path(e$root, "hm-selection.rds"))
  expect_identical(screen$weights_as, "event")
  expect_identical(screen$weight, "wt")
  chunk <- readRDS(hazard_set_path(e$root, "bh.chunk01.rds"))
  expect_identical(chunk$weights_as, "event")
  expect_identical(chunk$weight, "wt")
  expect_match(chunk$formula, "WEIGHT: multiplies the event", fixed = TRUE)
  # Chunks of the two models are not pooled together.
  skip_if_not_installed("hvtiRbootstrap")
  old <- chunk
  old$weights_as <- NULL
  old$formula <- sub("; WEIGHT: multiplies the event", "", old$formula, fixed = TRUE)
  old$seed <- old$seed + 1L
  expect_error(hvtiRbootstrap::boot_pool_chunks(list(chunk, old)), "formula")
})

test_that("a weighted screen or ranking from before 1.7.9 is refused, and an unweighted one is not", {
  check <- hvtiRtemplates:::.check_weight_model
  expect_error(check(list(), "wt", "bh-ranking.rds", "Run bh's runner again."),
               "bh-ranking.rds does not record that it weighted the events.*Run bh's runner again")
  expect_true(check(list(weights_as = "event", weight = "wt"), "wt", "bh-ranking.rds", ""))
  expect_true(check(list(), NULL, "bh-ranking.rds", ""))
  # hz re-run with WEIGHT on another column, or a record that does not name its column.
  expect_error(check(list(weights_as = "event", weight = "wt1"), "wt2", "bh-ranking.rds", "Run bh's runner again."),
               "bh-ranking.rds weighted the events by wt1, and hz.rds weights them by wt2.*Run bh's runner again")
  expect_error(check(list(weights_as = "event"), "wt", "bh-ranking.rds", ""), "a column it does not record")
  # WEIGHT taken out of hz after a weighted screen.
  expect_error(check(list(weights_as = "event"), NULL, "bh-ranking.rds", "Run bh's runner again."),
               "bh-ranking.rds was fitted with WEIGHT, and hz.rds has none.*Run bh's runner again")
  freq <- data.frame(phase = "early", variable = "x1", n = 1L, pct = 25, mc_error = 0, near_threshold = FALSE, retained = FALSE)
  ranking <- hvtiRtemplates:::.bh_ranking(freq, 50, 4L, TRUE, weights_as = "event", weight = "wt")
  expect_identical(ranking[c("weights_as", "weight")], list(weights_as = "event", weight = "wt"))
})

test_that("hm refuses an old weighted screen and ranking where it reads them, and takes a screen after hz is re-rendered", {
  skip_hm_runner()
  if (weight_engine_too_old()) return(invisible())
  local_child_chunks()  # nolint: object_usage_linter.
  e <- hm_runner_estate(data = weight_data(), choices = list(WEIGHT = "wt", theta0 = NULL))
  hm_run_runner(e$root)
  screen <- hazard_set_path(e$root, "hm-selection.rds")
  # hz.rds records when it was rendered, so a re-render changes its bytes and not its model.
  hz <- readRDS(hazard_set_path(e$root, "hz.rds"))
  hz$rendered_at <- "later"
  saveRDS(hz, hazard_set_path(e$root, "hz.rds"))
  env <- hazard_env(e$root)
  show <- function(chunk, pass) {
    suppressWarnings(utils::capture.output({
      hazard_run("hm", c("set", "edit-study-choices"), env, list(PASS = pass))
      env$COVARIATES <- list(early = character(0), late = "x1")
      hazard_run("hm", c("read-upstream", chunk), env)
    }))
  }
  expect_no_error(show("selection", "first"))
  old <- readRDS(screen)
  old$weights_as <- NULL
  saveRDS(old, screen)
  expect_error(show("selection", "first"), "hm-selection.rds does not record that it weighted the events")

  freq <- data.frame(phase = "late", variable = "x1", n = 1L, pct = 25, mc_error = 0, near_threshold = FALSE, retained = FALSE)
  rank <- function(weights_as, weight = NULL) {
    out <- hvtiRtemplates:::.bh_ranking(freq, 50, 4L, TRUE, weights_as, weight)
    attr(out, "hvti_provenance") <- attr(readRDS(screen), "hvti_provenance")
    saveRDS(out, hazard_set_path(e$root, "bh-ranking.rds"))
  }
  rank(NULL)
  expect_error(show("bh-ranking", "check"), "bh-ranking.rds does not record that it weighted the events.*upgrade_job")
  rank("event", "other_wt")
  expect_error(show("bh-ranking", "check"), "bh-ranking.rds weighted the events by other_wt, and hz.rds weights them by wt")
  rank("event", "wt")
  expect_no_error(show("bh-ranking", "check"))
})

test_that("the bh report refuses a weighted bag from before 1.7.9, and hands its record to hm", {
  boot_skip_unless_stack("bh")
  withr::local_pdf(NULL)
  data <- rf_mrn_data()
  root <- rf_study(data)
  job <- hvtiRtemplates::read_job_data(hvtiRutilities::study_config(root), id_col = "ccfid")
  selection <- attr(job$record, "selection")
  selection$weight <- "wt"
  report <- function(extra) {
    env <- new.env(parent = globalenv())
    env$.root <- root
    env$.provenance_data <- list()
    env$.provenance_artifacts <- list()
    dir <- boot_save_chunks(root, lapply(1:2, boot_hazard_chunk, job = job, selection = selection, extra = extra))
    boot_report("bh", env, replace(boot_report_labels, boot_report_labels == "health", "edit-health"),
                list(EXPECT_BOOT = 4L, EXPECT_CHUNKS = 2L, CLUSTERS = list(early.Age = "early.age")))
    readRDS(file.path(dir, "bh-ranking.rds"))
  }
  expect_error(report(list()), "This bootstrap bag does not record that it weighted the events.*upgrade_job")
  expect_error(report(list(weights_as = "event", weight = "wt2")), "This bootstrap bag weighted the events by wt2")
  expect_identical(report(list(weights_as = "event", weight = "wt"))[c("weights_as", "weight")],
                   list(weights_as = "event", weight = "wt"))
})

test_that("hm's final pass refits each imputation, and shows its calibration, with the events weighted", {
  skip_hm_runner()
  if (weight_engine_too_old()) return(invisible())
  local_child_chunks()  # nolint: object_usage_linter.
  data <- concordance_data()
  data$wt <- rep_len(c(1, 2, 3), nrow(data))
  root <- pool_study(list(imputed_two = pool_stack(2L, same = 0L)), data = data)
  run <- pool_run(root, data, "imputed_two", choices = list(WEIGHT = "wt", theta0 = NULL))
  expect_length(run$env$imputation_fits, 2L)
  for (fit in run$env$imputation_fits) {
    expect_identical(fit$data$event_weights, sas_form(data[data$group == "a", ]))
    expect_null(fit$data$weights)
  }
  # exp(-H) of the weighted events is not a survival, so neither table prints one.
  expect_true(all(is.na(run$env$.dec_shown$mean_survival)))
  expect_false(anyNA(run$env$dec$mean_survival))
  suppressWarnings(utils::capture.output(hazard_run("hm", "tbl-gof", run$env)))
  expect_identical(run$env$.gof_cols, c("time", "cum_observed", "cum_expected", "residual"))
})

test_that("the note above the estimates says what WEIGHT changes, and is empty without one", {
  expect_identical(hvtiRtemplates:::.event_weights_note(NULL), "")
  note <- hvtiRtemplates:::.event_weights_note("wt")
  for (says in c("Standard errors, limits and p-values", "not numbers of patients", "not a patient's survival",
                 "also when the values vary around an average of 1", "too large only when most values are below 1")) {
    expect_match(note, says, fixed = TRUE)
  }
  for (prefix in c("hz", "hm")) {
    expect_length(grep("cat(hvtiRtemplates:::.event_weights_note(WEIGHT))", readLines(hazard_template(prefix)), fixed = TRUE), 1L)
  }
})

test_that(".hm_pooled_deciles() weights the observed events as hzr_deciles() does", {
  skip_on_cran()
  if (weight_engine_too_old()) return(invisible())
  withr::local_package("TemporalHazard")
  d <- weight_data()
  fit <- suppressWarnings(TemporalHazard::hazard(
    survival::Surv(iv_dead, dead) ~ 1, data = d, event_weights = sas_form(d), dist = "multiphase",
    phases = list(constant = TemporalHazard::hzr_phase("constant", formula = ~ age)), fit = TRUE,
    control = list(n_starts = 1)
  ))
  one <- TemporalHazard::hzr_deciles(fit, time = 1, groups = 10)
  # A pool of one fit is that fit.
  pooled <- hvtiRtemplates:::.hm_pooled_deciles(list(fit), time = 1, groups = 10)
  for (col in c("n", "events", "expected", "chi_sq", "p_value")) {
    expect_equal(pooled[[col]], one[[col]], tolerance = 1e-8, info = col)
  }
  expect_equal(attr(pooled, "overall")$chi_sq, attr(one, "overall")$chi_sq, tolerance = 1e-8)
  # No event with a positive weight leaves no variance: a stop, as in hzr_deciles(), not a chi-square of 0.
  fit$data$event_weights[fit$data$status == 1] <- 0
  expect_error(hvtiRtemplates:::.hm_pooled_deciles(list(fit), time = 1, groups = 10), "No event has a positive WEIGHT")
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
  if (weight_engine_too_old()) return(invisible())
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
    # Conserved over the time at risk: each row adds H(stop) - H(start), once whatever its WEIGHT, so
    # the excess is near zero. Counting H(stop) alone would add every row's
    # hazard before its start.
    expect_lt(abs(env$conservation$excess[[1L]]) / env$conservation$events[[1L]], 1e-3, label = weighted)
    h <- function(t) unname(predict(env$fit_det, newdata = data.frame(time = t), type = "cumulative_hazard"))
    expect_gt(sum(h(rows$iv_dead)) - env$conservation$events[[1L]], 1)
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
  expect_identical(hvtiRtemplates:::.sas_event_weights(d, "dead", "wt", "event"), c(10, 2, 1))
})

test_that("an event at time zero keeps its WEIGHT on (0, one day], and the weighted fit conserves it", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.3.2")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  if (weight_engine_too_old()) return(invisible())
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
  expect_identical(env$fit_det$data$event_weights[at], rep(3, 3L))
  expect_identical(env$fit_det$data$event_weights, sas_form(rows))
  # hazard() takes an event weight on an interval row only under PROC HAZARD's own objective.
  expect_identical(env$fit_det$spec$objective, "sas")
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
  expect_null(env$ews)
  # Not the form that leaves a censored row at 1.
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
