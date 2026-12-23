# hm's companion selection runner: it reads the hz fit's rows and shapes from
# hz.rds, runs the covariate selection, and saves hm-selection.rds, whose step
# tables the report prints as PROC HAZARD does at each step.

test_that("the hm runner stops until FINISHED is set, before it reads anything", {
  root <- hazard_study()
  env <- new.env(parent = globalenv())
  expect_error(boot_run_runner("hm", root, env, list()),  # nolint: object_usage_linter.
               "^This hm selection runner is unfinished: FINISHED is FALSE")
  expect_false(exists("cfg", envir = env, inherits = FALSE))
})

test_that("the hm runner refuses a TemporalHazard below 1.3.2 before it reads anything", {
  skip_if_not_installed("TemporalHazard")
  root <- hazard_study()
  env <- new.env(parent = globalenv())
  testthat::with_mocked_bindings(
    expect_error(boot_run_runner("hm", root, env, list(FINISHED = TRUE)),  # nolint: object_usage_linter.
                 "^This runner needs TemporalHazard >= 1[.]3[.]2; 1[.]3[.]1 is installed"),
    packageVersion = function(pkg, ...) package_version("1.3.1"), .package = "utils"
  )
  expect_false(exists("cfg", envir = env, inherits = FALSE))
})

test_that("the hm runner screens hz's rows with hz's shapes held, and saves the step tables and no patient", {
  skip_hm_runner()
  e <- hm_runner_estate()
  env <- hm_run_runner(e$root)
  path <- hazard_set_path(e$root, "hm-selection.rds")
  sel <- readRDS(path)
  # The screen ran on hz's rows, with every shape held: the base model estimates
  # each phase's scale and nothing else, and the early shapes are hz's estimates.
  # (The late g3 phase is held in an equivalent parametrization, which TemporalHazard
  # chooses when alpha is fixed.)
  expect_identical(nrow(env$dd), nrow(e$data))
  expect_setequal(sel$step_tables[["0"]]$in_model$parameter, c("early.log_mu", "late.log_mu"))
  hz_coef <- coef(env$hz_art$deterministic)
  early <- grep("^early[.](log_t_half|nu|m)$", names(hz_coef), value = TRUE)
  expect_length(early, 3L)
  expect_equal(coef(env$fit_env$base)[early], hz_coef[early], tolerance = 1e-6)
  # x1 drives the late risk in hazard_data(), and nothing else does.
  expect_identical(sel$steps$variable, "x1")
  expect_identical(sel$steps$phase, "late")
  expect_identical(sel$selected, "x1")
  expect_false(sel$hit_cap)
  expect_identical(c(sel$slentry, sel$slstay), c(0.1, 0.07))
  expect_identical(c(sel$direction, sel$criterion), c("both", "score"))
  # The fit controls, which bh's runner fits its base and replicates under.
  expect_identical(sel$control, list(n_starts = 5, maxit = 2000, conserve = FALSE))
  # One step table per model the screen passed through: the base, then each step.
  expect_identical(names(sel$step_tables), c("0", "1"))
  base <- sel$step_tables[["0"]]
  expect_identical(base$action, "base")
  expect_setequal(paste(base$not_in_model$phase, base$not_in_model$variable),
                  c(paste("early", c("age", "x1", "male")), paste("late", c("age", "x1", "male", "other"))))
  expect_true("late.x1" %in% sel$step_tables[["1"]]$in_model$parameter)
  # What it saves holds no row: no fit, and no patient identifier.
  expect_false(any(vapply(sel, inherits, logical(1L), "hazard")))
  expect_false(hazard_file_holds_any(e$root, "hm-selection.rds", e$data$ccfid))
  # The report reads it as a hand-off, with hz's data in its lineage.
  lineage <- hvtiRtemplates:::.read_handoff(path, "selection", hvtiRutilities::study_config(e$root), "the runner")$lineage
  expect_identical(lineage$selection$time, "iv_dead")
})

test_that("the hm runner refuses a candidate phase hz does not have", {
  skip_hm_runner()
  e <- hm_runner_estate()
  expect_error(hm_run_runner(e$root, hm_runner_settings(CANDIDATES = list(eraly = "age"))),
               "CANDIDATES names phases the hz fit does not have: eraly")
  expect_error(hm_run_runner(e$root, hm_runner_settings(CANDIDATES = list(late = "lvef"))),
               "The cohort has no column lvef")
  expect_false(file.exists(hazard_set_path(e$root, "hm-selection.rds")))
})

test_that("the hm report prints the two tables PROC HAZARD prints at each step of the selection", {
  skip_hm_runner()
  e <- hm_runner_estate()
  hm_run_runner(e$root)
  env <- hazard_env(e$root)
  local_child_chunks()  # nolint: object_usage_linter.
  # The model this job fits is the one the screen selected: x1 in the late phase.
  env$COVARIATES <- list(early = character(0), late = "x1")
  first <- list(PASS = "first")
  chunks <- c("set", "edit-study-choices", "read-upstream", "selection")
  out <- utils::capture.output(suppressWarnings(hazard_run("hm", chunks, env, first)))
  # Both tables at the base and after the one step: the screen stopped on the
  # entry level, so the final model's candidates were scored too.
  expect_setequal(ls(env$.seen), c("tbl-selection-summary", "tbl-selection-path", "tbl-selection-step-0-in",
                                   "tbl-selection-step-0-out", "tbl-selection-step-1-in", "tbl-selection-step-1-out"))
  utils::capture.output(suppressWarnings(hazard_run("hm", "selection-crowding", env)))
  expect_true(any(grepl("late.x1", out, fixed = TRUE)))
  expect_identical(env$summary_tbl$direction, "both")
  expect_identical(env$crowding$selected, 1L)
  expect_null(env$selection_differs)
  expect_false("tbl-selection-differs" %in% ls(env$.seen))
  # A screen run at other levels than this job names is not its screen, and says so.
  env$SLENTRY <- 0.2
  expect_warning(utils::capture.output(hazard_run("hm", "selection", env)),
                 "The selection ran at slentry 0.1, slstay 0.07 and max_steps 50, and this job names 0.2")
})

test_that("the hm report says, phase by phase, where the model it fits is not the model the selection chose", {
  skip_hm_runner()
  e <- hm_runner_estate()
  hm_run_runner(e$root)
  env <- hazard_env(e$root)
  local_child_chunks()  # nolint: object_usage_linter.
  utils::capture.output(suppressWarnings(hazard_run("hm", c("set", "edit-study-choices", "read-upstream"), env,
                                                    list(PASS = "first"))))
  # The screen chose x1 in the late phase alone; this job fits x1 early and age late.
  env$COVARIATES <- list(early = "x1", late = "age")
  expect_warning(utils::capture.output(hazard_run("hm", "selection", env)),
                 "The selection chose other covariates than COVARIATES fits, in phase[(]s[)] early, late")
  expect_true("tbl-selection-differs" %in% ls(env$.seen))
  expect_identical(env$selection_differs$phase, c("early", "late"))
  expect_identical(env$selection_differs$selected_only, c("", "x1"))
  expect_identical(env$selection_differs$fitted_only, c("x1", "age"))
})
