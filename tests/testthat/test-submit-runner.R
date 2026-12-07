# submit_job(), run_job(), job_status() and cancel_job() take a runner (a <stem>.runner.R script) and run it in the
# background as a child Rscript from the study root. Design: dev/specs/2026-12-04-submit-runner-design.md.

# Records the runner's key as live: this process, by its own creation time, so job_status() reads it running.
mark_runner_running <- function(runner) {
  .write_status(.run_files(.run_key(runner))$status, state = "running", pid = Sys.getpid(),
                created = sprintf("%.6f", as.numeric(ps::ps_create_time(ps::ps_handle()))),
                host = Sys.info()[["nodename"]], started = .stamp())
}

wait_runner <- function(runner, states, seconds = 60) {
  for (i in seq_len(seconds * 4)) {
    st <- job_status(runner, quiet = TRUE)
    if (st$state %in% states) return(st)
    Sys.sleep(0.25)
  }
  st
}

test_that("a report's output_file variant ending .runner is not read as a runner", {
  s <- runner_study()
  key <- .run_key(s$other, "x.runner")
  expect_false(.is_runner_key(key))
  expect_identical(.run_name(key), key)
  .write_status(.run_files(key)$status, state = "submitted", submitted = .stamp(), host = Sys.info()[["nodename"]])
  expect_false(.check_study_render(s$report, s$root)$ok)
})

test_that("a report whose type is runner is a report, not a runner", {
  s <- runner_study()
  report <- file.path(dirname(s$report), "ac.death.runner.qmd")
  writeLines("---\ntitle: z\n---", report)
  expect_identical(.run_key(report), report)
  expect_false(.is_runner_key(report))
  expect_false(file.path(dirname(s$report), "ac.death.runner.run.yml") %in% unlist(.run_files(.run_key(s$runner))))
  .write_status(.run_files(report)$status, state = "running", pid = Sys.getpid(),
                created = sprintf("%.6f", as.numeric(ps::ps_create_time(ps::ps_handle()))),
                host = Sys.info()[["nodename"]], started = .stamp())
  expect_false(.check_study_render(s$other, s$root)$ok)
  expect_match(capture.output(job_status(report))[1L], "^ac[.]death[.]runner[.]qmd: running")
})

test_that("a runner's run files are <stem>@runner.*, apart from its report's", {
  s <- runner_study()
  key <- .run_key(s$runner)
  expect_identical(key, sub("[.]runner[.]R$", "@runner.qmd", s$runner))
  f <- .run_files(key)
  stem <- sub("[.]runner[.]R$", "@runner", s$runner)
  expect_identical(f$status, paste0(stem, ".run.yml"))
  expect_identical(f$log, paste0(stem, ".run.log"))
  expect_identical(f$runner, paste0(stem, ".runner"))
  expect_identical(f$lock, paste0(stem, ".run.lock"))
  expect_false(f$status %in% unlist(.run_files(s$report)))
  mark_runner_running(s$runner)
  expect_identical(job_status(s$runner, quiet = TRUE)$state, "running")
  expect_identical(job_status(s$report, quiet = TRUE)$state, "none")
  expect_false(file.exists(.run_files(s$report)$status))
})

test_that("job_status() names a runner and its log", {
  s <- runner_study()
  mark_runner_running(s$runner)
  out <- capture.output(st <- job_status(s$runner))
  expect_match(out[1L], "^hm[.]overall[.]dead[.]runner[.]R: running")
  expect_match(out[1L], "hm.overall.dead@runner.run.log", fixed = TRUE)
  expect_identical(st$log, .run_files(.run_key(s$runner))$log)
})

test_that("submit_job() runs the runner as a child Rscript from the study root, with no render", {
  skip_on_os("windows")  # .submit_job() checks Rscript is executable, which on Windows is Rscript.exe
  s <- runner_study()
  captured <- NULL
  local_mocked_bindings(.launch = function(cmd) captured <<- cmd, .is_windows = function() FALSE)
  st <- submit_job(s$runner)
  expect_identical(st$state, "submitted")
  expect_match(captured, paste0("cd ", shQuote(s$root), " && "), fixed = TRUE)
  wrapper <- paste(readLines(.run_files(.run_key(s$runner))$runner), collapse = "\n")
  expect_match(wrapper, "system2(", fixed = TRUE)
  expect_match(wrapper, deparse(file.path(R.home("bin"), "Rscript")), fixed = TRUE)
  expect_match(wrapper, deparse(shQuote(s$runner)), fixed = TRUE)
  expect_no_match(wrapper, "render_job", fixed = TRUE)
})

test_that("a submitted runner reaches finished, from the study root, and one that stops reaches failed", {
  skip_on_os("windows")
  skip_on_cran()
  s <- runner_study("writeLines(getwd(), 'where.txt'); Sys.sleep(1)")
  submit_job(s$runner)
  st <- wait_runner(s$runner, c("finished", "failed", "vanished"))
  expect_identical(st$state, "finished")
  expect_identical(st$exit_code, 0L)
  expect_identical(normalizePath(readLines(file.path(s$root, "where.txt"))), normalizePath(s$root))

  writeLines("stop('boom from the runner')", s$runner)
  submit_job(s$runner)
  st <- wait_runner(s$runner, c("finished", "failed", "vanished"))
  expect_identical(st$state, "failed")
  expect_identical(st$exit_code, 1L)
  expect_match(paste(readLines(st$log), collapse = "\n"), "boom from the runner", fixed = TRUE)
})

test_that("cancel_job() stops a running runner, its child Rscript included", {
  skip_on_os("windows")
  skip_on_cran()
  s <- runner_study("writeLines(as.character(Sys.getpid()), 'child.pid'); Sys.sleep(120)")
  pid_file <- file.path(s$root, "child.pid")
  submit_job(s$runner)
  expect_identical(wait_runner(s$runner, "running")$state, "running")
  for (i in 1:120) if (file.exists(pid_file) && length(readLines(pid_file))) break else Sys.sleep(0.25)
  child <- as.integer(readLines(pid_file))
  expect_true(ps::ps_is_running(ps::ps_handle(child)))
  st <- cancel_job(s$runner, grace = 2, quiet = TRUE)
  expect_identical(st$state, "cancelled")
  alive <- tryCatch(ps::ps_is_running(ps::ps_handle(child)), error = function(e) FALSE)
  expect_false(alive)
})

test_that("a running runner blocks its own report, not another report in the study", {
  s <- runner_study()
  mark_runner_running(s$runner)
  expect_true(.check_study_render(s$other, s$root)$ok)
  expect_true(.check_study_render(s$report, s$root)$ok)
  ck <- .check_own_runner(s$report, s$root)
  expect_false(ck$ok)
  expect_match(ck$message, "analyses/hm.overall.dead.runner.R", fixed = TRUE)
  expect_match(ck$fix, 'hvtiRtemplates::job_status("analyses/hm.overall.dead.runner.R")', fixed = TRUE)
  expect_match(ck$fix, 'hvtiRtemplates::cancel_job("analyses/hm.overall.dead.runner.R")', fixed = TRUE)
  expect_true(.check_own_runner(s$other, s$root)$ok)
  local_mocked_bindings(.is_windows = function() FALSE, .launch = function(cmd) stop("launched"))
  expect_error(render_job(s$report), "hm.overall.dead.runner.R", fixed = TRUE)
  expect_error(submit_job(s$report), "hm.overall.dead.runner.R", fixed = TRUE)
})

test_that("a submitted runner blocks its report too, and a finished one does not", {
  s <- runner_study()
  f <- .run_files(.run_key(s$runner))$status
  .write_status(f, state = "submitted", submitted = .stamp(), host = Sys.info()[["nodename"]])
  expect_false(.check_own_runner(s$report, s$root)$ok)
  .write_status(f, state = "finished", exit_code = 0L)
  expect_true(.check_own_runner(s$report, s$root)$ok)
})

test_that("run_job() on a runner runs only the R, package, run-state and own-report checks, then submits without waiting", {
  s <- runner_study()
  called <- character()
  ok <- function(n) {
    function(...) {
      called <<- c(called, n)
      .check(n, TRUE)
    }
  }
  never <- function(n) function(...) stop(n, " was called for a runner")
  submitted <- NULL
  local_mocked_bindings(.check_r_version = ok("r_version"), .check_packages = ok("packages"),
                        .check_run_state = ok("run_state"), .check_quarto = never("quarto"),
                        .check_study_render = never("study_render"), .check_provenance_hooks = never("provenance"),
                        .check_own_runner = never("own_runner"), .check_own_report = ok("own_report"),
                        .wait_for_checks = never("the wait"),
                        .warn_stale_hvti = function() invisible(FALSE),
                        submit_job = function(path, ...) submitted <<- path)
  st <- run_job(s$runner, quiet = TRUE)
  expect_identical(called, c("r_version", "packages", "run_state", "own_report"))
  expect_identical(submitted, s$runner)
  expect_identical(st$state, "none")  # what job_status() reads; the mocked submit wrote nothing
})

test_that("run_job() checks the runner's run, not its report's", {
  s <- runner_study()
  key <- NULL
  local_mocked_bindings(.check_r_version = function(...) .check("r_version", TRUE),
                        .check_packages = function(...) .check("packages", TRUE),
                        .check_own_report = function(...) .check("own_report", TRUE),
                        .check_run_state = function(path, root) {
                          key <<- path
                          .check("run_state", TRUE)
                        },
                        .warn_stale_hvti = function() invisible(FALSE), submit_job = function(...) NULL)
  run_job(s$runner, quiet = TRUE)
  expect_identical(key, .run_key(s$runner))
})

test_that("final, params and output_file are refused for a runner, each as being for a report", {
  s <- runner_study()
  local_mocked_bindings(.launch = function(cmd) stop("launched"), .is_windows = function() FALSE)
  for (fn in list(submit_job, run_job)) {
    expect_error(fn(s$runner, final = TRUE), "`final` is for a report", fixed = TRUE)
    expect_error(fn(s$runner, params = list(a = 1)), "`params` is for a report", fixed = TRUE)
    expect_error(fn(s$runner, output_file = "x.html"), "`output_file` is for a report", fixed = TRUE)
  }
  expect_error(job_status(s$runner, output_file = "x.html"), "`output_file` is for a report", fixed = TRUE)
  expect_error(cancel_job(s$runner, output_file = "x.html"), "`output_file` is for a report", fixed = TRUE)
  expect_false(file.exists(.run_files(.run_key(s$runner))$status))
})

test_that("submit_job() refuses a runner on Windows", {
  s <- runner_study()
  local_mocked_bindings(.is_windows = function() TRUE, .launch = function(cmd) stop("launched"))
  expect_error(submit_job(s$runner), "Windows")
})

test_that("render_job() still refuses a runner, pointing at submit_job() first", {
  s <- runner_study()
  msg <- conditionMessage(expect_error(render_job(s$runner)))
  expect_match(msg, "'hm.overall.dead.runner.R' is a runner", fixed = TRUE)
  at <- regexpr("hvtiRtemplates::submit_job(", msg, fixed = TRUE)
  expect_gt(at, 0)
  expect_lt(at, regexpr("nohup", msg, fixed = TRUE))
  expect_match(msg, paste0("submit_job(\"", s$runner, "\")"), fixed = TRUE)
})

test_that("a rendering report blocks its runner, an output_file variant of it too, and a finished one does not", {
  skip_on_os("windows")  # its last step submits the runner, and .submit_job() checks Rscript is executable
  s <- runner_study()
  local_mocked_bindings(.launch = function(cmd) NULL, .is_windows = function() FALSE)
  .write_status(.run_files(s$report)$status, state = "running", pid = Sys.getpid(),
                created = sprintf("%.6f", as.numeric(ps::ps_create_time(ps::ps_handle()))),
                host = Sys.info()[["nodename"]], started = .stamp())
  ck <- .check_own_report(s$runner, s$root)
  expect_false(ck$ok)
  expect_match(ck$message, "analyses/hm.overall.dead.qmd", fixed = TRUE)
  expect_match(ck$fix, 'hvtiRtemplates::cancel_job("analyses/hm.overall.dead.qmd")', fixed = TRUE)
  expect_error(submit_job(s$runner), "hm.overall.dead.qmd", fixed = TRUE)
  expect_false(file.exists(.run_files(.run_key(s$runner))$status))
  expect_true(.check_own_report(sub("hm[.]", "hz.", s$runner), s$root)$ok)

  .write_status(.run_files(s$report)$status, state = "finished", exit_code = 0L)
  variant <- .run_key(s$report, "M1000.html")
  .write_status(.run_files(variant)$status, state = "submitted", submitted = .stamp(), host = Sys.info()[["nodename"]])
  expect_false(.check_own_report(s$runner, s$root)$ok)
  .write_status(.run_files(variant)$status, state = "finished", exit_code = 0L)
  expect_true(.check_own_report(s$runner, s$root)$ok)
  expect_identical(submit_job(s$runner)$state, "submitted")
})

test_that("a runner and its report cannot be submitted at once, in either order", {
  skip_on_os("windows")  # .submit_job() checks Rscript is executable, which on Windows is Rscript.exe
  s <- runner_study()
  inner <- NULL
  try_other <- function(other) {
    function(...) {
      inner <<- tryCatch(submit_job(other), error = function(e) e)
      .check("own", TRUE)
    }
  }
  # The report's submit holds the runner's claim while it checks the runner and records itself.
  local_mocked_bindings(.launch = function(cmd) NULL, .is_windows = function() FALSE,
                        .require_provenance_hooks = function(...) invisible(NULL),
                        .check_own_runner = try_other(s$runner))
  expect_identical(submit_job(s$report)$state, "submitted")
  expect_s3_class(inner, "hvtiRtemplates_run_claimed")
  expect_false(file.exists(.run_files(.run_key(s$runner))$status))
  expect_false(dir.exists(.run_files(.run_key(s$runner))$lock))
  .write_status(.run_files(s$report)$status, state = "finished", exit_code = 0L)

  # The runner's submit holds its own claim, which the report's submit needs.
  inner <- NULL
  local_mocked_bindings(.check_own_report = try_other(s$report), .check_own_runner = function(...) .check("own", TRUE))
  expect_identical(submit_job(s$runner)$state, "submitted")
  expect_s3_class(inner, "hvtiRtemplates_run_claimed")
  expect_identical(job_status(s$report, quiet = TRUE)$state, "finished")
})
