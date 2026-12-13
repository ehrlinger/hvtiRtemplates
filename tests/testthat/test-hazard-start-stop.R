# The start/stop response, SAS `lcensor <start>; time <stop>; event <e>;`
# (#436). hz fits Surv(START, TIME, EVENT) when START is set, the selection it
# saves carries the start, and hm builds the same response from it. Each way
# of losing the start stops: a KEY that collapses the segments, a downstream
# formula without it, a bootstrap of rows, and a prediction with no rule yet.

# The templates attach these in their setup chunk, which the tests run without attaching.
skip_start_stop <- function(.local_envir = parent.frame()) {
  testthat::skip_on_cran()
  # 1.2.13: hzr_deciles() subtracts H(start), which hm's calibration needs.
  testthat::skip_if_not_installed("TemporalHazard", minimum_version = "1.2.13")
  withr::local_package("TemporalHazard", .local_envir = .local_envir)
  withr::local_package("hvtiRutilities", .local_envir = .local_envir)
}

hz_control <- list(conserve = TRUE, n_starts = 1, maxit = 2000)

test_that("hz fits Surv(START, TIME, EVENT), equal to a direct hazard() fit and not to one without the start", {
  skip_start_stop()
  data <- start_stop_data()
  expect_gt(nrow(data), length(unique(data$ccfid)))
  env <- hz_fit_run("tbl-convergence", data = data, choices = start_stop_choices)
  expect_identical(deparse(env$surv_formula), "Surv(start, time, status) ~ 1")
  expect_identical(env$cc$n, nrow(data))
  direct <- suppressWarnings(TemporalHazard::hazard(
    survival::Surv(iv_start, iv_dead, dead) ~ 1, data = data, dist = "multiphase",
    phases = env$phases, theta = env$theta0, fit = TRUE, control = hz_control
  ))
  expect_equal(env$fit_det$fit$objective, direct$fit$objective, tolerance = 1e-8)
  expect_equal(unname(env$fit_det$fit$theta), unname(direct$fit$theta), tolerance = 1e-6)
  expect_equal(env$fit_det$data$time_lower, data$iv_start)
  # The start reaches the likelihood: every segment fitted from zero is another model.
  no_start <- suppressWarnings(TemporalHazard::hazard(
    survival::Surv(iv_dead, dead) ~ 1, data = data, dist = "multiphase",
    phases = env$phases, theta = env$theta0, fit = TRUE, control = hz_control
  ))
  expect_gt(abs(env$fit_det$fit$objective - no_start$fit$objective), 1)
})

test_that("hz stops when KEY would collapse the segments, or a segment does not start before it stops", {
  skip_start_stop()
  data <- start_stop_data()
  expect_error(hz_fit_run("tbl-data", data = data, choices = list(START = "iv_start", KEY = "ccfid")),
               "KEY \\(ccfid\\) does not include it")
  # TIME pointed at the stop with no START: the one-row-per-patient read stops
  # rather than fit every segment from zero.
  expect_error(hz_fit_run("tbl-data", data = data, choices = list(KEY = c("ccfid", "iv_start"))),
               "patient")
  bad <- data
  # A patient's last segment, so moving its start to its stop repeats no key.
  last <- !duplicated(bad$ccfid, fromLast = TRUE)
  at <- which(bad$iv_start > 0 & last)[[1L]]
  bad$iv_start[[at]] <- bad$iv_dead[[at]]
  expect_error(hz_fit_run("edit-response", data = bad, choices = start_stop_choices),
               "not before iv_dead on 1")
})

test_that("the start travels in hz's selection, and hm fits Surv(START, TIME, EVENT) with no edit", {
  skip_start_stop()
  data <- start_stop_data()
  root <- hazard_study(data)
  env <- globalenv()
  before <- ls(env, all.names = TRUE)
  withr::defer(rm(list = setdiff(ls(env, all.names = TRUE), before), envir = env))
  start_stop_hm(root, env, data)
  saved <- readRDS(hazard_set_path(root, "hz.rds"))
  expect_identical(attr(saved, "hvti_provenance")$selection$start, "iv_start")
  expect_identical(env$START, "iv_start")
  expect_identical(deparse(env$form), "Surv(iv_start, iv_dead, dead) ~ 1")
  expect_equal(env$stage1$data$time_lower, data$iv_start)
  # The calibration's expected events are the fitted hazard over each segment,
  # H(stop) - H(start) to the horizon, not H(stop): exposure before entry is not counted.
  h <- function(t) unname(predict(env$reported, newdata = transform(env$dd, time = t), type = "cumulative_hazard"))
  at <- env$dd$iv_start < env$DECILE_TIME
  increments <- h(pmin(env$dd$iv_dead, env$DECILE_TIME)) - h(env$dd$iv_start)
  expect_equal(sum(env$dec$expected), sum(increments[at]), tolerance = 1e-4)
  expect_gt(sum(h(pmin(env$dd$iv_dead, env$DECILE_TIME))[at]) - sum(env$dec$expected), 1)
  # hm.rds carries the start on, and hs-setup stops on it.
  expect_identical(attr(readRDS(hazard_set_path(root, "hm.rds")), "hvti_provenance")$selection$start, "iv_start")
  hs <- hazard_env(root)
  hazard_run("hs-setup", c("set", "edit-study-choices"), hs, list(HORIZONS = c(1, 2), VINTAGE = "table2023"))
  expect_error(hazard_run("hs-setup", "read-upstream", hs), "start/stop rows.*SAS has no start/stop counterpart.*use hs-score")

  # An hm whose response drops the start stops rather than fit from zero.
  src <- readLines(hazard_template("hm"), warn = FALSE)
  at <- grep("^form <- stats::as.formula\\(", src)
  expect_length(at, 1L)
  src[[at]] <- 'form <- stats::as.formula(paste0("Surv(", TIME, ", ", EVENT, ") ~ 1"))'
  expect_error(suppressWarnings(utils::capture.output(hazard_run("hm", "edit-fit", env, src = src))),
               "Surv\\(iv_start, iv_dead, dead\\)")
})

test_that("hp and hs stop on a start/stop fit, saying SAS has no counterpart", {
  root <- hazard_study()
  lineage <- hazard_lineage(root)
  lineage$selection$start <- "iv_start"
  hazard_upstream(root, lineage)
  for (prefix in c("hp", "hs-setup")) {
    expect_error(hazard_downstream(prefix, root), "start/stop rows.*SAS has no start/stop counterpart", info = prefix)
  }
  # Only hs-setup answers the question hs-score does; hp and hs-concordance name no alternative.
  expect_error(hazard_downstream("hs-setup", root), "use hs-score")
  hp <- tryCatch(hazard_downstream("hp", root), error = conditionMessage)
  expect_false(grepl("hs-score", hp, fixed = TRUE))
  expect_error(hvtiRtemplates:::.stop_start_stop_prediction("iv_start", "the hm model for a"),
               "^The fit in the hm model for a is on start/stop rows.*one row per patient[.]$")
  expect_true(hvtiRtemplates:::.stop_start_stop_prediction(NULL, "hm.rds"))
})

test_that("a downstream response must match the selection's start", {
  check <- hvtiRtemplates:::.check_surv_start
  expect_true(check(Surv(iv_start, iv_dead, dead) ~ 1, "iv_start", "iv_dead", "dead"))
  expect_true(check(Surv(iv_dead, dead) ~ 1, NULL, "iv_dead", "dead"))
  expect_error(check(Surv(iv_dead, dead) ~ 1, "iv_start", "iv_dead", "dead"), "followed from time zero")
  expect_error(check(Surv(iv_start, iv_dead, dead) ~ 1, NULL, "iv_dead", "dead"), "Surv\\(iv_dead, dead\\)")
})

test_that("entry times and repeated patients are told apart from other responses", {
  skip_start_stop()
  entry <- hvtiRtemplates:::.has_entry_times
  data <- start_stop_data(60L)
  fit <- function(f, d) {
    suppressWarnings(TemporalHazard::hazard(f, data = d, dist = "weibull", theta = c(1, 1), fit = TRUE))
  }
  expect_true(entry(fit(survival::Surv(iv_start, iv_dead, dead) ~ 1, data)))
  expect_false(entry(fit(survival::Surv(iv_dead, dead) ~ 1, data)))
  interval <- data.frame(lo = c(1, 2, 3, 1, 2, 0.5, 2, 3), hi = c(1, NA, 4, 2, NA, 1, 2.5, NA))
  expect_false(entry(fit(survival::Surv(lo, hi, type = "interval2") ~ 1, interval)))
  repeats <- hvtiRtemplates:::.repeats_patients
  expect_true(repeats(list(rows = 87L, patients = 30L)))
  expect_false(repeats(list(rows = 30L, patients = 30L)))
  expect_false(repeats(list(rows = 90L, patients = 30L, imputation = "imp")))
  expect_false(repeats(list()))
  # A segmented bag must have resampled patients; one row per patient may resample rows.
  check <- hvtiRtemplates:::.check_bag_resampling
  expect_true(check(TRUE, list(list(resampled = "patients"), list(resampled = "patients"))))
  expect_true(check(FALSE, list(list(resampled = "rows"), list())))
  expect_error(check(TRUE, list(list(resampled = "patients"), list())), "1 of 2 bag file\\(s\\) resampled rows")
  expect_error(check(TRUE, list(list(resampled = "patients")), pooled = TRUE), "one pooled bag")
  expect_true(check(FALSE, list(list(resampled = "rows")), pooled = TRUE))
  # Jobs scaffolded before patient resampling call the old helper by name, in
  # these two forms; a study's copy is not updated with the package.
  old <- hvtiRtemplates:::.stop_row_bootstrap
  expect_true(old(repeats(list(rows = 30L, patients = 30L))))
  expect_true(old(isTRUE(list(rows = 30L, patients = 30L)$rows > 30L)))
  expect_error(old(repeats(list(rows = 87L, patients = 30L))), "TemporalHazard/issues/667")
  conc <- readLines(hazard_template("hs-concordance"), warn = FALSE)
  expect_length(grep(".stop_start_stop_prediction(.rec$start,", conc, fixed = TRUE), 1L)
})

test_that("hz's start settings stop before the read", {
  check <- hvtiRtemplates:::.check_start_settings
  expect_true(check(NULL, "ccfid"))
  expect_true(check("iv_start", c("ccfid", "iv_start")))
  expect_true(check("IV_START", c("ccfid", "iv_start")))
  expect_error(check("iv_start", "ccfid"), "set KEY <- c\\(ID, \"iv_start\"\\)")
  expect_error(check(c("a", "b"), c("a", "b")), "one column name")
  expect_error(check("iv_start", c("ccfid", "iv_start"), join = "labs"), "JOIN has no REDUCE")
})

# The bh runner add_job() writes, run in `env` after hz and hm's selection
# runner on the start/stop rows of `data`, with hzr_bootstrap() traced to record
# its `id`. Returns the study's root and what hzr_bootstrap() was called with,
# NULL when it was not.
start_stop_runner <- function(env, data, .local_envir = parent.frame()) {
  root <- hm_runner_estate(.local_envir, data = data, choices = start_stop_choices)$root  # nolint: object_usage_linter.
  hm_run_runner(root, hm_runner_settings(CANDIDATES = list(early = "x1", late = c("age", "x1"))))  # nolint: object_usage_linter.
  seen <- new.env()
  # Traced where the runner finds it, on the search path: skip_start_stop() attached it.
  suppressMessages(trace("hzr_bootstrap", where = as.environment("package:TemporalHazard"), print = FALSE,
                         tracer = bquote(assign("id", id, envir = .(seen)))))
  on.exit(suppressMessages(untrace("hzr_bootstrap", where = as.environment("package:TemporalHazard"))), add = TRUE)
  settings <- list(FINISHED = TRUE, N_BOOT = 4L)
  suppressWarnings(suppressMessages(boot_run_runner("bh", root, env, settings)))  # nolint: object_usage_linter.
  list(root = root, called = if (exists("id", envir = seen, inherits = FALSE)) list(id = seen$id))
}

test_that("the bh runner screens hm's candidates with hz's shapes and resamples start/stop patients", {
  skip_start_stop()
  # skip_start_stop() attaches the packages skip_hm_runner() would attach again; only its checks are needed here.
  skip_if_not_installed("TemporalHazard", minimum_version = "1.3.2")
  skip_if_not_installed("numDeriv")
  boot_skip_unless_stack("bh")  # nolint: object_usage_linter.
  data <- start_stop_data(60L)
  env <- new.env(parent = globalenv())
  run <- start_stop_runner(env, data)
  root <- run$root
  called <- run$called
  expect_false(is.null(called))
  # One patient per row, in the rows the fit used: each patient's segments travel together.
  expect_identical(as.numeric(called$id), as.numeric(env$d$ccfid))
  expect_gt(length(called$id), length(unique(called$id)))
  # The start came from hz's selection, with no edit: the base fit has entry times.
  expect_identical(env$start_col, "iv_start")
  # The candidates are hm-selection.rds's, and the shapes hz's, held.
  expect_identical(env$candidates, list(early = "x1", late = c("age", "x1")))
  hz_coef <- coef(env$hz_art$deterministic)
  early <- grep("^early[.](log_t_half|nu|m)$", names(hz_coef), value = TRUE)
  expect_equal(coef(env$fit_env$base)[early], hz_coef[early], tolerance = 1e-6)
  # Under hm's fit controls: hm's selection runner fits with conserve = FALSE, and
  # TemporalHazard's multiphase default is TRUE, another likelihood constraint.
  hm_sel <- readRDS(hazard_set_path(root, "hm-selection.rds"))
  expect_false(hm_sel$control$conserve)
  expect_identical(env$fit_env$control, hm_sel$control)
  expect_false(env$fit_env$base$spec$control$conserve)
  bag <- readRDS(file.path(hvtiRutilities::study_dir("estimates", root), "dead-hz", "bh.chunk01.rds"))
  expect_identical(bag$resampled, "patients")
  expect_identical(bag$requested, c(early = 1L, late = 2L))
  expect_identical(bag$base_params, c("early.log_mu", "late.log_mu"))
  # The bag carries hz's selection, and both hand-offs it read.
  lineage <- attr(bag, "hvti_provenance")
  expect_identical(lineage$selection, attr(readRDS(hazard_set_path(root, "hz.rds")), "hvti_provenance")$selection)
  expect_true(all(c("hz.rds", "hm-selection.rds") %in% basename(vapply(lineage$artifacts, `[[`, "", "path"))))
  # The screen's definition, as boot_bag() records it for the other runners.
  expect_identical(bag$fitter, "TemporalHazard::hzr_bootstrap")
  expect_identical(bag$method, "stepwise")
  expect_identical(bag$fraction, 1)
  expect_match(bag$formula, "Surv(iv_start, iv_dead, dead) ~ 1; early: ~x1; late: ~age + x1", fixed = TRUE)
  expect_match(bag$formula, paste0("; phases: ", hvtiRtemplates:::.hazard_phase_text(env$phases)), fixed = TRUE)
  expect_match(bag$formula, "; selection: direction = both, criterion = score; control: list(", fixed = TRUE)
  expect_match(bag$formula, "conserve = FALSE", fixed = TRUE)
  # A second chunk of the same screen pools; one whose phases hold another
  # shape fitted a different model, and is refused rather than pooled.
  again <- bag
  again$seed <- bag$seed + 1L
  expect_no_error(hvtiRbootstrap::boot_pool_chunks(list(bag, again)))
  other <- env$phases
  other$early <- TemporalHazard::hzr_phase("cdf", t_half = 0.05, nu = 1, m = 1, fixed = c("t_half", "nu"))
  again$formula <- sub(hvtiRtemplates:::.hazard_phase_text(env$phases), hvtiRtemplates:::.hazard_phase_text(other),
                       bag$formula, fixed = TRUE)
  expect_false(identical(again$formula, bag$formula))
  expect_error(hvtiRbootstrap::boot_pool_chunks(list(bag, again)), "the model formula")
  # So is one from a screen hm's selection runner reran with another criterion,
  # direction or fit controls: each selected differently.
  for (change in list(c("criterion = score", "criterion = wald"), c("direction = both", "direction = forward"),
                      c("conserve = FALSE", "conserve = TRUE"))) {
    again <- bag
    again$seed <- bag$seed + 1L
    again$formula <- sub(change[[1L]], change[[2L]], bag$formula, fixed = TRUE)
    expect_false(identical(again$formula, bag$formula), info = change[[2L]])
    expect_error(hvtiRbootstrap::boot_pool_chunks(list(bag, again)), "the model formula", info = change[[2L]])
  }
  expect_type(bag$rng_kind, "character")
  # As long as this R's RNGkind(): three fields to 4.6, four from 4.7, which adds binom.kind.
  expect_length(bag$rng_kind, length(RNGkind()))
  # The family's seven-field record, every field present and typed.
  prov <- bag$provenance
  expect_identical(names(prov), c("package", "version", "sha", "method", "seed", "rng_kind", "time"))
  expect_identical(prov$package, "TemporalHazard")
  expect_identical(prov$version, format(utils::packageVersion("TemporalHazard")))
  expect_true(is.character(prov$sha) && length(prov$sha) == 1L)
  expect_identical(prov$seed, as.integer(bag$seed))
  expect_s3_class(prov$time, "POSIXct")
  reps <- bag$boot$replicates
  expect_gt(length(unique(reps$replicate)), 1L)
  first <- reps$estimate[reps$parameter == unique(reps$parameter)[[1L]]]
  expect_gt(stats::sd(first), 0)
  # What it saves holds no patient identifier.
  expect_false(hazard_file_holds_any(root, "bh.chunk01.rds", data$ccfid))  # nolint: object_usage_linter.
  # The report reads the bag; one that resampled rows stops it.
  report <- c("set", "edit-study-choices", "load", "tbl-data")
  settings <- list(EXPECT_BOOT = bag$n_boot, EXPECT_CHUNKS = 1L)
  expect_no_error(boot_report("bh", boot_env(root), report, settings))  # nolint: object_usage_linter.
  set_dir <- file.path(hvtiRutilities::study_dir("estimates", root), "dead-hz")
  bag$resampled <- "rows"
  saveRDS(bag, file.path(set_dir, "bh.chunk01.rds"))
  expect_error(boot_report("bh", boot_env(root), report, settings), "resampled rows")  # nolint: object_usage_linter.
  # A pre-pooled bag keeps only its first chunk's record, so even one that says
  # "patients" cannot show every chunk did: the report wants the chunk files.
  bag$resampled <- "patients"
  saveRDS(bag, file.path(set_dir, "bh.rds"))
  unlink(file.path(set_dir, "bh.chunk01.rds"))
  expect_error(boot_report("bh", boot_env(root), report, settings),  # nolint: object_usage_linter.
               "found one pooled bag rather than the runner's chunk files")
})

test_that("the bh runner's check stops on start/stop rows fitted without their start", {
  local_mocked_bindings(.has_entry_times = function(fit) FALSE)
  expect_error(.check_segmented_fit(TRUE, NULL), "base fit has no entry times")
  expect_true(.check_segmented_fit(FALSE, NULL))
})

test_that("hm refuses start/stop rows on a TemporalHazard whose calibration ignores entry", {
  check <- hvtiRtemplates:::.check_start_engine
  expect_error(check("iv_start", package_version("1.2.12")), "Before 1.2.13 hzr_deciles\\(\\)")
  expect_true(check("iv_start", package_version("1.2.13")))
  expect_true(check(NULL, package_version("1.2.12")))
})

test_that("hz's Methods counts patients, not start/stop segments", {
  skip_start_stop()
  data <- start_stop_data()
  ids <- length(unique(data$ccfid))
  # Repeated IDs with unequal segment counts, or the test cannot tell the two apart.
  expect_gt(nrow(data), ids)
  expect_gt(length(unique(table(data$ccfid))), 1L)
  env <- hz_fit_run("fit-deterministic", data = data, choices = start_stop_choices)
  utils::capture.output(hazard_run("hz", "methods", env))
  expect_identical(env$.n, ids)
  expect_identical(env$.segments, nrow(data))
  # The paragraph ar_paste_methods() carries into the report.
  expect_match(hvtiRtemplates:::.run_state$methods$text,
               sprintf("%d patients \\(%d follow-up segments\\) with", ids, nrow(data)))
})

test_that("hz draws its Kaplan-Meier overlay over a segment too short for survival's tie rounding", {
  skip_start_stop()
  data <- start_stop_data()
  # Split one patient's last segment a nanosecond-scale step before its stop. The fit takes the
  # row as it is; survfit()'s default timefix rounds it to length zero and stops.
  last <- which(data$iv_start > 0)[1L]
  tiny <- data[last, ]
  data$iv_dead[last] <- data$iv_dead[last] - 1e-9
  data$dead[last] <- 0L
  tiny$iv_start <- data$iv_dead[last]
  data <- rbind(data, tiny)
  data <- data[order(data$ccfid, data$iv_start), ]
  env <- hz_fit_run("noconserve", data = data, choices = start_stop_choices)
  expect_no_error(utils::capture.output(suppressWarnings(
    hazard_run("hz", c("tbl-conservation-binding", "estimates", "tbl-estimates", "fig-fit"), env)
  )))
})
