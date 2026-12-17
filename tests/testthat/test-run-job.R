ok_checks <- function(env = parent.frame()) {
  ok <- function(n) function(...) .check(n, TRUE)
  testthat::local_mocked_bindings(.check_r_version = ok("r_version"), .check_packages = ok("packages"),
                                  .check_quarto = ok("quarto"), .check_run_state = ok("run_state"),
                                  .check_study_render = ok("study_render"), .check_own_runner = ok("own_runner"), .env = env)
}

test_that("run_job refuses before submitting when any check fails, and lists every failure", {
  root <- lock_study(r = "4.5.3")
  job <- file.path(root, "analyses", "x.qmd")
  writeLines("---\ntitle: x\n---", job)
  submitted <- FALSE
  testthat::local_mocked_bindings(.session_r = function() numeric_version("4.6.1"),
                                  .check_packages = function(...) .check("packages", FALSE, "quarto missing.", "hvtiR::update()"),
                                  .check_quarto = function(...) .check("quarto", TRUE),
                                  .check_run_state = function(...) .check("run_state", TRUE),
                                  .check_study_render = function(...) .check("study_render", TRUE),
                                  submit_job = function(...) submitted <<- TRUE)
  expect_error(expect_output(run_job(job), "r_version.*\n.*packages"), "refused")
  expect_false(submitted)
})

test_that("run_job refuses a bad path and a bad wait", {
  expect_error(run_job("no-such.qmd"), "existing job file")
  job <- status_job()
  expect_error(run_job(job, wait = -1), "`wait`")
  expect_error(run_job(job, wait = "5"), "`wait`")
  expect_error(run_job(job, wait = c(1, 2)), "`wait`")
  expect_error(run_job(job, wait = NA_real_), "`wait`")
})

test_that("run_job returns the status job_status() returns, invisibly, with and without a wait", {
  root <- lock_study()
  job <- file.path(root, "analyses", "x.qmd")
  writeLines(".job <- hvtiRtemplates:::.job_setup(SUBJECT, TYPE)", job)
  ok_checks()
  want <- list(state = "running", pid = 1L, host = "h", progress = list(checks = "render_r"))
  testthat::local_mocked_bindings(submit_job = function(...) invisible(NULL),
                                  job_status = function(path, quiet = FALSE) want)
  capture.output(res <- withVisible(run_job(job, wait = 0)))
  expect_false(res$visible)
  expect_identical(res$value, want)
  capture.output(res <- withVisible(run_job(job, wait = 1)))
  expect_false(res$visible)
  expect_identical(res$value, want)
})

test_that("run_job reports a study render in progress alongside the other checks", {
  root <- lock_study()
  job <- file.path(root, "analyses", "x.qmd")
  writeLines("---\ntitle: x\n---", job)
  ok_checks()
  testthat::local_mocked_bindings(.check_study_render = function(...) .check("study_render", FALSE, "busy.", "wait."),
                                  .wait_sleep = function(seconds) stop("waited"))
  expect_error(expect_output(run_job(job), "study_render"), "refused")
})

test_that("queue = TRUE waits out another job's render lock, then checks again and submits", {
  root <- lock_study()
  job <- file.path(root, "analyses", "x.qmd")
  writeLines("---\ntitle: x\n---", job)
  ok_checks()
  calls <- new.env()
  calls$lock <- 0L
  calls$slept <- 0L
  calls$submitted <- 0L
  # Busy for the first check and the first poll, clear from the second poll on.
  testthat::local_mocked_bindings(
    .check_study_render = function(...) {
      calls$lock <- calls$lock + 1L
      if (calls$lock > 2L) return(.check("study_render", TRUE))
      ck <- .check("study_render", FALSE, "analyses/a.qmd is rendering.", "wait.")
      ck$waitable <- TRUE
      ck
    },
    .wait_sleep = function(seconds) calls$slept <- calls$slept + 1L,
    submit_job = function(...) calls$submitted <- calls$submitted + 1L,
    job_status = function(path, quiet = FALSE) list(state = "running", pid = 1L, host = "h")
  )
  out <- paste(capture.output(st <- run_job(job, wait = 0, queue = TRUE)), collapse = "\n")
  expect_identical(st$state, "running")
  expect_identical(calls$submitted, 1L)
  expect_identical(calls$slept, 1L)
  expect_identical(calls$lock, 5L)  # the first check, two polls, the second round of every check, the claimed look
  expect_match(out, "analyses/a.qmd is rendering.", fixed = TRUE)
  expect_match(out, "waiting for the render named above to end", fixed = TRUE)
  expect_match(out, "Checking x.qmd again", fixed = TRUE)
})

test_that("queue = TRUE refuses at once when a check other than the render lock fails", {
  root <- lock_study()
  job <- file.path(root, "analyses", "x.qmd")
  writeLines("---\ntitle: x\n---", job)
  ok_checks()
  # A sleep stops the test, so a wait that should not happen fails it rather than hanging.
  testthat::local_mocked_bindings(
    .check_study_render = function(...) .check("study_render", FALSE, "busy.", "wait."),
    .check_packages = function(...) .check("packages", FALSE, "quarto missing.", "hvtiR::update()"),
    .wait_sleep = function(seconds) stop("waited"),
    submit_job = function(...) stop("submitted")
  )
  expect_error(run_job(job, queue = TRUE, quiet = TRUE), class = "hvtiRtemplates_run_refused")
})

test_that("queue = FALSE, the default, refuses on the render lock without waiting", {
  root <- lock_study()
  job <- file.path(root, "analyses", "x.qmd")
  writeLines("---\ntitle: x\n---", job)
  ok_checks()
  testthat::local_mocked_bindings(.check_study_render = function(...) .check("study_render", FALSE, "busy.", "wait."),
                                  .wait_sleep = function(seconds) stop("waited"))
  expect_error(run_job(job, quiet = TRUE), class = "hvtiRtemplates_run_refused")
  expect_error(run_job(job, queue = NA), "`queue` must be TRUE or FALSE", fixed = TRUE)
})

test_that("queue = TRUE stops waiting when the render it waits on leaves a claim that will not clear by itself", {
  root <- lock_study()
  job <- file.path(root, "analyses", "x.qmd")
  writeLines("---\ntitle: x\n---", job)
  ok_checks()
  n <- new.env()
  n$lock <- 0L
  n$slept <- 0L
  # Live for the first check and the first poll; from the second poll on, a claim only a person can clear.
  testthat::local_mocked_bindings(
    .check_study_render = function(...) {
      n$lock <- n$lock + 1L
      ck <- if (n$lock <= 2L) {
        .check("study_render", FALSE, "analyses/a.qmd is rendering.", "wait.")
      } else {
        .check("study_render", FALSE, "a render left its claim behind.", "delete the directory /s/.hvtiR/lock and run again.")
      }
      ck$waitable <- n$lock <= 2L
      ck
    },
    .wait_sleep = function(seconds) {
      n$slept <- n$slept + 1L
      if (n$slept > 3L) stop("still waiting on a claim that will not clear")
    },
    submit_job = function(...) stop("submitted")
  )
  out <- capture.output(err <- expect_error(run_job(job, queue = TRUE), class = "hvtiRtemplates_run_refused"))
  expect_identical(n$slept, 1L)
  expect_match(paste(out, collapse = "\n"), "delete the directory /s/.hvtiR/lock", fixed = TRUE)
  # Quiet prints nothing, so the refusal carries the current fix.
  n$lock <- 0L
  n$slept <- 0L
  err <- expect_error(run_job(job, queue = TRUE, quiet = TRUE), class = "hvtiRtemplates_run_refused")
  expect_match(conditionMessage(err), "delete the directory /s/.hvtiR/lock", fixed = TRUE)
})

test_that("a queued job that loses the race to submit goes back to waiting instead of submitting too", {
  root <- lock_study()
  job <- file.path(root, "analyses", "x.qmd")
  writeLines("---\ntitle: x\n---", job)
  ok_checks()
  claim <- .run_submit_lock(root)
  # Another queued run_job() holds the study's submit claim when this one's checks pass.
  dir.create(claim, recursive = TRUE)
  st <- new.env()
  st$other <- FALSE
  st$slept <- 0L
  st$submitted <- 0L
  testthat::local_mocked_bindings(
    .check_study_render = function(...) {
      if (!st$other) return(.check("study_render", TRUE))
      ck <- .check("study_render", FALSE, "analyses/b.qmd is about to render.", "wait.")
      ck$waitable <- TRUE
      ck
    },
    .wait_sleep = function(seconds) {
      st$slept <- st$slept + 1L
      # The other caller records its submit and lets go of the claim.
      if (st$slept == 1L) {
        st$other <- TRUE
        unlink(claim, recursive = TRUE)
      }
      if (st$slept > 3L) stop("still waiting for b")
    },
    submit_job = function(...) st$submitted <- st$submitted + 1L
  )
  capture.output(expect_error(run_job(job, queue = TRUE, wait = 0), "still waiting for b", fixed = TRUE))
  expect_identical(st$submitted, 0L)
  expect_false(dir.exists(claim))  # released on the way out
})

test_that("the study's submit claim: refused without queue, refused when left behind, released after a submit", {
  root <- lock_study()
  job <- file.path(root, "analyses", "x.qmd")
  writeLines("---\ntitle: x\n---", job)
  ok_checks()
  claim <- .run_submit_lock(normalizePath(root, winslash = "/"))
  submitted <- 0L
  held <- NA
  testthat::local_mocked_bindings(.wait_sleep = function(seconds) stop("waited"),
                                  submit_job = function(...) {
                                    held <<- dir.exists(claim)
                                    submitted <<- submitted + 1L
                                  },
                                  job_status = function(path, quiet = FALSE) list(state = "running"))
  dir.create(claim, recursive = TRUE)
  err <- expect_error(run_job(job, quiet = TRUE), class = "hvtiRtemplates_run_refused")
  expect_match(conditionMessage(err), "another run_job() is submitting a job in this study", fixed = TRUE)
  # Older than a minute, it is a crashed caller's, named for a person to delete and not waited on.
  Sys.setFileTime(claim, Sys.time() - 600)
  err <- expect_error(run_job(job, queue = TRUE, quiet = TRUE), class = "hvtiRtemplates_run_refused")
  expect_match(conditionMessage(err), paste("delete the directory", claim), fixed = TRUE)
  expect_identical(submitted, 0L)
  unlink(claim, recursive = TRUE)
  capture.output(run_job(job, wait = 0))
  expect_identical(submitted, 1L)
  expect_true(held)  # held across the submit
  expect_false(dir.exists(claim))
})

test_that("a submit claim held past a minute by a live run_job() is waited on, and is not called left behind", {
  root <- lock_study()
  job <- file.path(root, "analyses", "x.qmd")
  writeLines("---\ntitle: x\n---", job)
  ok_checks()
  claim <- .run_submit_lock(normalizePath(root, winslash = "/"))
  dir.create(claim, recursive = TRUE)
  # This session stands in for a holder whose submit_job() is slow on the share.
  .write_submit_owner(claim)
  Sys.setFileTime(claim, Sys.time() - 90)
  slept <- 0L
  testthat::local_mocked_bindings(.wait_sleep = function(seconds) {
    slept <<- slept + 1L
    if (slept >= 2L) stop("still waiting for the claim")
  }, submit_job = function(...) stop("submitted"))
  err <- expect_error(run_job(job, quiet = TRUE), class = "hvtiRtemplates_run_refused")
  expect_match(conditionMessage(err), "another run_job() is submitting a job in this study", fixed = TRUE)
  expect_no_match(conditionMessage(err), "left its claim behind", fixed = TRUE)
  expect_error(run_job(job, quiet = TRUE, queue = TRUE), "still waiting for the claim", fixed = TRUE)
  expect_identical(slept, 2L)
  # Its holder gone from this host, it is left behind, however young.
  yaml::write_yaml(list(host = Sys.info()[["nodename"]], pid = 999999L, created = "1.000000"), file.path(claim, "owner.yml"))
  err <- expect_error(run_job(job, quiet = TRUE, queue = TRUE), class = "hvtiRtemplates_run_refused")
  expect_match(conditionMessage(err), "left its claim behind", fixed = TRUE)
  # A holder on another host cannot be looked for: waited on for ten minutes, then named left behind.
  yaml::write_yaml(list(host = "elsewhere.invalid", pid = 1L, created = "1.000000"), file.path(claim, "owner.yml"))
  Sys.setFileTime(claim, Sys.time() - 300)
  slept <- 0L
  expect_error(run_job(job, quiet = TRUE, queue = TRUE), "still waiting for the claim", fixed = TRUE)
  Sys.setFileTime(claim, Sys.time() - 660)
  err <- expect_error(run_job(job, quiet = TRUE, queue = TRUE), class = "hvtiRtemplates_run_refused")
  expect_match(conditionMessage(err), "left its claim behind", fixed = TRUE)
})

test_that("render_r is expected where the job calls .job_setup(), memory where it calls guard_memory()", {
  root <- withr::local_tempdir()
  j <- file.path(root, "a.qmd")
  writeLines(".job <- hvtiRtemplates:::.job_setup(SUBJECT, TYPE)", j)
  expect_identical(.expected_checks(j), "render_r")
  writeLines(c(".job <- hvtiRtemplates:::.job_setup(SUBJECT, TYPE)", "guard_memory(need, 'fit')"), j)
  expect_identical(.expected_checks(j), c("render_r", "memory"))
})

test_that("a legacy job (four old setup chunks, no .job_setup()) expects no in-render checks", {
  # The pre-consolidation shape, as rfs-fit.qmd had it at 384234f^: guard-edits, guard-partial, set.
  root <- withr::local_tempdir()
  j <- file.path(root, "legacy.qmd")
  writeLines(c("```{r}", "#| label: guard-edits", "hvtiRtemplates:::.guard_edits()", "```",
               "```{r}", "#| label: set", ".root <- hvtiRtemplates:::.find_study_root(getwd())", "```"), j)
  expect_identical(.expected_checks(j), character(0))
})

test_that("run_job notes that a legacy job runs without in-render checks, naming upgrade_job()", {
  root <- lock_study()
  job <- file.path(root, "analyses", "legacy.qmd")
  writeLines(c("```{r}", "#| label: set", "x <- 1", "```"), job)
  ok_checks()
  testthat::local_mocked_bindings(submit_job = function(...) invisible(NULL),
                                  job_status = function(path, quiet = FALSE) list(state = "running", pid = 1L, host = "h"))
  out <- paste(capture.output(run_job(job, wait = 1)), collapse = "\n")
  expect_match(out, "predates the in-render checks", fixed = TRUE)
  expect_match(out, 'upgrade_job("legacy.qmd")', fixed = TRUE)
})

test_that("the wait returns once every expected check is recorded", {
  testthat::local_mocked_bindings(job_status = function(path, quiet = FALSE) {
    list(state = "running", pid = 1L, host = "h", progress = list(checks = c("render_r", "memory")))
  })
  out <- capture.output(st <- .wait_for_checks("x.qmd", c("render_r", "memory"), wait = 1, poll = 0))
  expect_identical(st$state, "running")
  expect_match(out, "checks passed", all = FALSE)
})

test_that("the wait returns on failure, printing the diagnosis", {
  want <- list(state = "failed")
  testthat::local_mocked_bindings(job_status = function(path, quiet = FALSE) {
    if (!quiet) cat("x.qmd: failed\n  why: memory: ...\n")
    want
  })
  expect_output(st <- .wait_for_checks("x.qmd", "render_r", wait = 1, poll = 0), "why: memory")
  expect_identical(st, want)
})

test_that("a render that finishes between polls is reported finished, not running or starting", {
  testthat::local_mocked_bindings(job_status = function(path, quiet = FALSE) {
    if (!quiet) cat("x.qmd: finished in 40 s\n")
    list(state = "finished", progress = list(checks = "render_r"))
  })
  out <- capture.output(st <- .wait_for_checks("x.qmd", c("render_r", "memory"), wait = 60, poll = 0))
  expect_identical(st$state, "finished")
  expect_match(out, "finished", all = FALSE)
  expect_false(any(grepl("still starting|checks passed", out)))
})

test_that("the wait times out with a pointer to job_status()", {
  want <- list(state = "running", progress = list())
  testthat::local_mocked_bindings(job_status = function(path, quiet = FALSE) want)
  expect_output(st <- .wait_for_checks("x.qmd", "render_r", wait = 0, poll = 0), "still starting", fixed = TRUE)
  expect_identical(st, want)
})

test_that("a commented-out guard_memory( or .job_setup( is not expected", {
  root <- withr::local_tempdir()
  j <- file.path(root, "a.qmd")
  writeLines(c("# .job <- hvtiRtemplates:::.job_setup(SUBJECT, TYPE)", "  # guard_memory(need, 'fit')"), j)
  expect_identical(.expected_checks(j), character(0))
  writeLines(c(".job <- hvtiRtemplates:::.job_setup(SUBJECT, TYPE)", "#guard_memory(need, 'fit')"), j)
  expect_identical(.expected_checks(j), "render_r")
})

test_that("the wait names the job by its path from the study root", {
  testthat::local_mocked_bindings(job_status = function(path, quiet = FALSE) {
    list(state = "running", pid = 1L, host = "h", progress = list(checks = "render_r"))
  })
  out <- capture.output(.wait_for_checks("/s/analyses/x.qmd", "render_r", wait = 1, poll = 0, rel = "analyses/x.qmd"))
  expect_match(out, 'hvtiRtemplates::job_status("analyses/x.qmd")', fixed = TRUE, all = FALSE)
  expect_match(out, 'block until it ends with hvtiRtemplates::wait_job("analyses/x.qmd")', fixed = TRUE, all = FALSE)
  testthat::local_mocked_bindings(job_status = function(path, quiet = FALSE) list(state = "running", progress = list()))
  out <- capture.output(.wait_for_checks("/s/analyses/x.qmd", "render_r", wait = 0, poll = 0, rel = "analyses/x.qmd"))
  expect_match(out, 'still starting; follow it with hvtiRtemplates::job_status("analyses/x.qmd")', fixed = TRUE, all = FALSE)
  expect_match(out, 'block until it ends with hvtiRtemplates::wait_job("analyses/x.qmd")', fixed = TRUE, all = FALSE)
})

test_that("run_job prints the study-relative path in its wait line", {
  root <- lock_study()
  job <- file.path(root, "analyses", "x.qmd")
  writeLines(".job <- hvtiRtemplates:::.job_setup(SUBJECT, TYPE)", job)
  ok_checks()
  testthat::local_mocked_bindings(submit_job = function(...) invisible(NULL),
                                  job_status = function(path, quiet = FALSE) {
                                    list(state = "running", pid = 1L, host = "h", progress = list(checks = "render_r"))
                                  })
  withr::with_dir(root, out <- capture.output(run_job(job, wait = 1)))
  expect_match(out, 'hvtiRtemplates::job_status("analyses/x.qmd")', fixed = TRUE, all = FALSE)
  expect_match(out, 'hvtiRtemplates::wait_job("analyses/x.qmd")', fixed = TRUE, all = FALSE)
})

test_that("run_job prints the job's full path in its wait line when the session is outside the study root", {
  root <- lock_study()
  job <- file.path(root, "analyses", "x.qmd")
  writeLines(".job <- hvtiRtemplates:::.job_setup(SUBJECT, TYPE)", job)
  ok_checks()
  testthat::local_mocked_bindings(submit_job = function(...) invisible(NULL),
                                  job_status = function(path, quiet = FALSE) {
                                    list(state = "running", pid = 1L, host = "h", progress = list(checks = "render_r"))
                                  })
  full <- normalizePath(job, winslash = "/")
  # From a subfolder of the study, the study-relative path would name no file either.
  for (dir in c(withr::local_tempdir(), file.path(root, "analyses"))) {
    withr::with_dir(dir, out <- capture.output(run_job(job, wait = 1)))
    expect_match(out, sprintf('hvtiRtemplates::wait_job("%s")', full), fixed = TRUE, all = FALSE)
    expect_match(out, sprintf('hvtiRtemplates::job_status("%s")', full), fixed = TRUE, all = FALSE)
  }
  # The "still starting" line, when the wait runs out, too.
  testthat::local_mocked_bindings(job_status = function(path, quiet = FALSE) list(state = "running", progress = list()))
  withr::with_dir(withr::local_tempdir(), out <- capture.output(run_job(job, wait = 0.01)))
  expect_match(out, sprintf('still starting; follow it with hvtiRtemplates::job_status("%s")', full), fixed = TRUE,
               all = FALSE)
})

test_that("run_job(quiet = TRUE) prints nothing, and its refusal carries the failed checks", {
  root <- lock_study()
  job <- file.path(root, "analyses", "x.qmd")
  writeLines(".job <- hvtiRtemplates:::.job_setup(SUBJECT, TYPE)", job)
  ok_checks()
  seen_quiet <- NULL
  testthat::local_mocked_bindings(submit_job = function(...) invisible(NULL), .warn_stale_hvti = function() invisible(FALSE),
                                  job_status = function(path, quiet = FALSE) {
                                    seen_quiet <<- c(seen_quiet, quiet)
                                    if (!quiet) cat("printed\n")
                                    list(state = "finished", progress = list(checks = "render_r"))
                                  })
  expect_silent(st <- run_job(job, wait = 1, quiet = TRUE))
  expect_identical(st$state, "finished")
  expect_true(all(seen_quiet))
  testthat::local_mocked_bindings(.check_packages = function(...) .check("packages", FALSE, "knitr missing.", "hvtiR::update()"))
  err <- expect_error(expect_silent(run_job(job, quiet = TRUE)), "refused")
  expect_match(conditionMessage(err), "packages: knitr missing.", fixed = TRUE)
  expect_match(conditionMessage(err), "hvtiR::update()", fixed = TRUE)
})

test_that("run_job(quiet = FALSE) still prints the checks and keeps the refusal short", {
  root <- lock_study()
  job <- file.path(root, "analyses", "x.qmd")
  writeLines("---\ntitle: x\n---", job)
  ok_checks()
  testthat::local_mocked_bindings(.check_packages = function(...) .check("packages", FALSE, "knitr missing.", "hvtiR::update()"))
  out <- capture.output(err <- tryCatch(run_job(job), error = function(e) e))
  expect_match(out, "FAIL  packages", fixed = TRUE, all = FALSE)
  expect_no_match(conditionMessage(err), "knitr missing", fixed = TRUE)
})

test_that("run_job drives the real chain: preflight, submit, the render's own checks, and a refusal diagnosed", {
  skip_on_os("windows")
  skip_on_cran()
  skip_if_not_installed("quarto")
  skip_if(!nzchar(Sys.which("quarto")))
  # A lock that records this session's R and the installed versions, so the preflight passes on its own merits.
  need <- .always_needed()
  root <- lock_study(r = as.character(getRversion()),
                     pkgs = stats::setNames(lapply(need, function(p) as.character(utils::packageVersion(p))), need))
  withr::local_envvar(QUARTO_R = NA, HVTI_RUN_R = NA, HVTI_RUN_R_VERSION = NA, RENV_PROJECT = NA)
  # The lock takes this process's versions, which a stale install would contradict, so the preflight
  # refuses before .launch() is reached. Checked as the render will start: in the study root, this R.
  skip_if_stale_install(root)
  testthat::local_mocked_bindings(.warn_stale_hvti = function() invisible(FALSE))
  job_file <- function(subject, guard) {
    job <- file.path(root, "analyses", sprintf("dc.%s.eda.qmd", subject))
    writeLines(c("---", "title: x", "format: html", "---", "",
                 "```{r}", "#| label: setup", sprintf('SUBJECT <- "%s"', subject), 'TYPE    <- "eda"',
                 ".job <- hvtiRtemplates:::.job_setup(SUBJECT, TYPE)", "```", "",
                 "```{r}", "#| label: fit", guard, "```"), job)
    job
  }
  settle <- function(job, seconds = 120) {
    for (i in seq_len(seconds * 2)) {
      st <- job_status(job, quiet = TRUE)
      if (st$state %in% c("finished", "failed", "vanished", "cancelled")) return(st)
      Sys.sleep(0.5)
    }
    st
  }
  ok <- job_file("cohort", 'hvtiRtemplates::guard_memory(0, "a cached fit")')
  st <- run_job(ok, wait = 120, quiet = TRUE)
  expect_true(all(c("render_r", "memory") %in% st$progress$checks))
  expect_identical(settle(ok)$state, "finished")
  # A fake cgroup v1 tree capped at 19.2 GiB, written in the chunk, so the guard refuses wherever this runs.
  big <- job_file("big", c('cg <- file.path(tempdir(), "cg")',
                           'dir.create(file.path(cg, "sys", "memory", "s1"), recursive = TRUE, showWarnings = FALSE)',
                           'writeLines("7:memory:/s1", file.path(cg, "cgroup"))',
                           'cap <- file.path(cg, "sys", "memory", "s1", "memory.limit_in_bytes")',
                           "writeLines(format(round(19.2 * 1024^3), scientific = FALSE), cap)",
                           'hvtiRtemplates::guard_memory(100, "this fit", proc = file.path(cg, "cgroup"),',
                           '                             sys = file.path(cg, "sys"))'))
  run_job(big, wait = 120, quiet = TRUE)
  st <- settle(big)
  expect_identical(st$state, "failed")
  expect_match(job_status(big, quiet = TRUE)$diagnosis$reason, "^memory: ")
})
