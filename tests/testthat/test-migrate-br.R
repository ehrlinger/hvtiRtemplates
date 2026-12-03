# The br converter is the bl converter for PROC=REG: a %BOOTREG call fills the
# br runner and report. Every SAS job here is synthetic and written by the test.

br_migrate <- function(sas, .local_envir = parent.frame(), root = NULL) {
  if (is.null(root)) root <- migration_study_fixture(.local_envir = .local_envir)  # nolint: object_usage_linter.
  path <- file.path(root, "analyses", "br.bmi.screen.sas")
  writeLines(sas, path)
  job <- suppressMessages(migrate_job(path, "bmi", "screen", prefix = "br", root = root))
  list(job = readLines(job, warn = FALSE), runner = readLines(sub("[.]qmd$", ".runner.R", job), warn = FALSE),
       report = readLines(sub("[.]qmd$", "-migration.md", job), warn = FALSE))
}

br_region <- function(lines, name) {
  first <- match(paste0("# MIGRATE-BEGIN: ", name), trimws(lines))
  last <- match(paste0("# MIGRATE-END: ", name), trimws(lines))
  lines[seq.int(first + 1L, last - 1L)]
}

br_job <- function(...) {
  c("* A synthetic linear bootstrap screen;", "%inc '/programs/apps/sas/macro.library/bootstrap.models.sas';",
    "data screen; set built;", "run;", ...)
}

test_that("a PROC=REG %BOOTREG call fills the br runner's model, data and screen and the report's EXPECT_BOOT", {
  out <- br_migrate(br_job("%bootreg(model bmi = age female, in=screen, proc=reg, resampl=300, sle=0.15, seed=5);"))
  env <- new.env(parent = baseenv())
  for (name in c("br-model", "br-data", "br-screen")) eval(parse(text = br_region(out$runner, name)), env)
  eval(parse(text = br_region(out$job, "br-expect")), env)
  expect_identical(env$OUTCOME, "bmi")
  expect_identical(env$POOL, c("age", "female"))
  expect_identical(env$DATASET, "built")
  expect_identical(env$N_REP, 300)
  expect_identical(env$SLE, 0.15)
  expect_identical(env$SLS, 0.05)
  expect_identical(env$SEED, 5)
  expect_identical(env$EXPECT_BOOT, 300)
  for (name in c("br-model", "br-data", "br-screen")) expect_false(any(grepl("EDIT:", br_region(out$runner, name))))
  expect_true(any(grepl("fit_linear", out$runner, fixed = TRUE)))
  expect_silent(parse(text = out$runner))
  expect_true(any(grepl("^Runner: br[.]bmi[.]screen[.]runner[.]R", out$report)))
  expect_false(any(grepl("the model was not written", out$report, fixed = TRUE)))
})

test_that("br reads PROC=REG only, and the macro's ORDER= does not reach it", {
  # PROC= defaults to LOGISTIC, which is bl's screen.
  out <- br_migrate(br_job("%bootreg(model bmi = age, in=screen);"))
  expect_true(any(grepl("EDIT:", br_region(out$runner, "br-screen"), fixed = TRUE)))
  expect_true(any(grepl("a logistic screen is bl", out$report, fixed = TRUE)))
  # %BOOTREG blanks ORDER= for any PROC but LOGISTIC, so it changes nothing here.
  out <- br_migrate(br_job("%bootreg(model bmi = age, in=screen, proc=reg, order=ascending);"))
  expect_false(any(grepl("EDIT:", br_region(out$runner, "br-screen"), fixed = TRUE)))
  # The rest of bl's refusals hold, for one: a test run.
  out <- br_migrate(br_job("%bootreg(model bmi = age, in=screen, proc=reg, test=5);"))
  expect_true(any(grepl("is a test run", out$report, fixed = TRUE)))
})

test_that("an outcome that is not a number keeps the model's markers, since lm() would fit it without an error", {
  sas <- br_job("%bootreg(model bmi = age female, in=screen, proc=reg);")
  template <- br_region(readLines(.runner_template("br")), "br-model")
  # Text, as the CSV holds it.
  out <- br_migrate(sas, root = migration_study_fixture(edit_built = function(b) {
    b$bmi <- ifelse(b$bmi > 22, "high", "low")
    b
  }))
  expect_identical(br_region(out$runner, "br-model"), template)
  expect_true(any(grepl("The outcome is not a number", out$report, fixed = TRUE)))
  expect_true(any(grepl("the model was not written", out$report, fixed = TRUE)))
  # A factor of numbers, which read_built() of a CSV cannot return, so the registered dataset is given as one.
  root <- migration_study_fixture()
  built <- utils::read.csv(file.path(root, "datasets", "built.csv"))
  built$bmi <- factor(built$bmi)
  # The premise: lm() returns a fit for it, and does not stop.
  expect_s3_class(suppressWarnings(stats::lm(bmi ~ age, data = built)), "lm")
  testthat::local_mocked_bindings(.dc_tables_dataset = function(root, input) {
    list(dataset = "built", data = built, reason = "")
  })
  out <- br_migrate(sas, root = root)
  expect_identical(br_region(out$runner, "br-model"), template)
  expect_true(any(grepl("The outcome is not a number", out$report, fixed = TRUE)))
})
