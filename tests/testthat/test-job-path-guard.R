# render_job(), submit_job() and run_job() render a report. Given a runner, they used to hand the script to
# Quarto, which renders a .R file, so a five-hour screen ran as an untested render instead of being refused.
# The guard runs before anything else in each function, so these tests need no study, no Quarto and no POSIX.
# submit_job() and run_job() now run a runner in the background (test-submit-runner.R); render_job() still refuses one.

guard_fns <- list(render_job = render_job, submit_job = submit_job, run_job = run_job)

guard_file <- function(name) {
  dir <- withr::local_tempdir(.local_envir = parent.frame())
  path <- file.path(dir, name)
  writeLines("1", path)
  path
}

test_that("render_job() refuses a runner, with submit_job() and the terminal command that start it", {
  runner <- guard_file("hm.overall.dead.runner.R")
  msg <- conditionMessage(expect_error(render_job(runner)))
  expect_match(msg, "^render_job\\(\\): ")
  expect_match(msg, "'hm.overall.dead.runner.R' is a runner", fixed = TRUE)
  expect_match(msg, paste0("hvtiRtemplates::submit_job(\"", normalizePath(runner, winslash = "/"), "\")"), fixed = TRUE)
  expect_match(msg, "nohup env -u R_HOME /opt/R/<version>/bin/Rscript", fixed = TRUE)
  expect_match(msg, paste0(shQuote(normalizePath(runner, winslash = "/"), type = "sh"), " > "), fixed = TRUE)
  expect_match(msg, "hm.overall.dead.runner.log' 2>&1 &", fixed = TRUE)
  expect_match(msg, "Run a runner from a terminal on the server", fixed = TRUE)
})

test_that("the runner command names the runner by its absolute path, whatever the working directory", {
  runner <- guard_file("hm.overall.dead.runner.R")
  withr::local_dir(dirname(runner))
  msg <- conditionMessage(expect_error(render_job(basename(runner))))
  expect_match(msg, paste0("Rscript ", shQuote(normalizePath(runner, winslash = "/"), type = "sh"), " > "), fixed = TRUE)
})

test_that("the runner command quotes a path with a space, so the shell keeps it one argument", {
  dir <- file.path(withr::local_tempdir(), "Study Name")
  dir.create(dir)
  runner <- file.path(dir, "hm.overall.dead.runner.R")
  writeLines("1", runner)
  msg <- conditionMessage(expect_error(render_job(runner)))
  path <- normalizePath(runner, winslash = "/")
  expect_match(msg, paste0("Rscript '", path, "' > '", sub("[.]R$", ".log", path), "' 2>&1 &"), fixed = TRUE)
})

test_that("any other file that is not a .qmd is refused", {
  for (name in c("analysis.R", "report.Rmd", "job", "job.QMD", "job.qmd.bak")) {
    path <- guard_file(name)
    for (fn in names(guard_fns)) {
      err <- expect_error(guard_fns[[fn]](path), info = paste(fn, name))
      msg <- conditionMessage(err)
      expect_match(msg, paste0(fn, "(): `path` must be a report's .qmd file"), fixed = TRUE, info = paste(fn, name))
      expect_match(msg, paste0("'", name, "'"), fixed = TRUE, info = paste(fn, name))
      expect_no_match(msg, "is a runner", fixed = TRUE)
    }
  }
})

test_that("a .qmd passes the guard", {
  expect_silent(hvtiRtemplates:::.refuse_non_report(guard_file("hm.overall.dead.qmd"), "run_job"))
})
