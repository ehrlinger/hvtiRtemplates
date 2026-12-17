# submit_job() says how to follow each job it starts; the tests that check that message turn it back on.
withr::local_options(hvti.quiet = TRUE)

test_that("a job never submitted reads none", {
  job <- status_job()
  expect_identical(job_status(job, quiet = TRUE)$state, "none")
})

test_that("the run files sit beside the job, and the runner has no .R extension", {
  f <- .run_files("/s/analyses/nb.x.qmd")
  expect_identical(f$log, "/s/analyses/nb.x.run.log")
  expect_identical(f$status, "/s/analyses/nb.x.run.yml")
  expect_identical(f$runner, "/s/analyses/nb.x.runner")
  expect_identical(f$progress, "/s/analyses/nb.x.run.progress")
  expect_identical(f$lock, "/s/analyses/nb.x.run.lock")
})

test_that("running is reported only while the recorded process is alive", {
  job <- status_job()
  .write_status(.run_files(job)$status, state = "running", pid = Sys.getpid())
  expect_identical(job_status(job, quiet = TRUE)$state, "running")
  .write_status(.run_files(job)$status, state = "running", pid = 999999L)
  expect_identical(job_status(job, quiet = TRUE)$state, "vanished")
})

test_that("finished and failed are read back with their exit code", {
  job <- status_job()
  .write_status(.run_files(job)$status, state = "failed", exit_code = 1L, pid = 999999L)
  st <- job_status(job, quiet = TRUE)
  expect_identical(st$state, "failed")
  expect_identical(st$exit_code, 1L)
})

test_that("a submission that never started reads vanished after two minutes", {
  job <- status_job()
  old <- format(Sys.time() - 600, "%Y-%m-%dT%H:%M:%S%z")
  .write_status(.run_files(job)$status, state = "submitted", submitted = old)
  expect_identical(job_status(job, quiet = TRUE)$state, "vanished")
  .write_status(.run_files(job)$status, state = "submitted", submitted = format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z"))
  expect_identical(job_status(job, quiet = TRUE)$state, "submitted")
})

test_that("job_status() prints one line unless quiet", {
  job <- status_job()
  expect_output(job_status(job), "none")
  expect_silent(job_status(job, quiet = TRUE))
})

test_that("an empty status file fails loud, naming the file", {
  job <- status_job()
  file.create(.run_files(job)$status)
  expect_error(job_status(job, quiet = TRUE), "nb.boostmtree.x.boost.run.yml", fixed = TRUE)
})

test_that("a status file that is a bare scalar fails loud, naming the file", {
  job <- status_job()
  writeLines("foo", .run_files(job)$status)
  expect_error(job_status(job, quiet = TRUE), "nb.boostmtree.x.boost.run.yml", fixed = TRUE)
})

test_that("a submission that never started says so, and a log-less one says that too", {
  job <- status_job()
  old <- format(Sys.time() - 600, "%Y-%m-%dT%H:%M:%S%z")
  .write_status(.run_files(job)$status, state = "submitted", submitted = old)
  out <- utils::capture.output(job_status(job))
  expect_match(out, "never started", fixed = TRUE)
  expect_match(out, "(log missing or empty)", fixed = TRUE)
})

test_that("a log that cannot be written stops the submission before any process or status file", {
  skip_on_os("windows")
  job <- status_job()
  dir.create(.run_files(job)$log)
  expect_error(.submit_job(job, final = FALSE, render_call = "1", root = dirname(job)), "cannot write the log file")
  expect_false(file.exists(.run_files(job)$status))
})

test_that("a running job on another host is not downgraded to vanished", {
  job <- status_job()
  .write_status(.run_files(job)$status, state = "running", pid = 999999L, host = "some-other-host", started = "x")
  out <- utils::capture.output(st <- job_status(job))
  expect_identical(st$state, "running")
  expect_match(out, "some-other-host", fixed = TRUE)
  expect_error(.submit_job(job, final = FALSE, render_call = "1", root = dirname(job)),
               .run_files(job)$status, fixed = TRUE)
})

test_that("an unknown state fails loud, naming it", {
  job <- status_job()
  .write_status(.run_files(job)$status, state = "nonsense")
  expect_error(job_status(job, quiet = TRUE), "nonsense", fixed = TRUE)
})

test_that(".write_status() leaves no temporary file and reads back", {
  job <- status_job()
  f <- .run_files(job)$status
  .write_status(f, state = "finished", elapsed_s = 3)
  expect_false(file.exists(paste0(f, ".tmp")))
  expect_identical(job_status(job, quiet = TRUE)$state, "finished")
})

wait_for <- function(job, states, seconds = 30) {
  for (i in seq_len(seconds * 4)) {
    st <- job_status(job, quiet = TRUE)
    if (st$state %in% states) return(st)
    Sys.sleep(0.25)
  }
  st
}

test_that("a submitted job returns at once, then runs to finished", {
  skip_on_os("windows")
  skip_on_cran()
  job <- status_job()
  out <- file.path(dirname(job), "done.txt")
  # The stale-install check starts an R process of its own; ask it before the clock starts, so the
  # launch reads its cached answer and the time measured is the submission's alone.
  skip_if_stale_install(dirname(job))
  t0 <- Sys.time()
  .submit_job(job, final = FALSE, render_call = sprintf("Sys.sleep(2); writeLines('ok', %s)", deparse(out)),
              root = dirname(job))
  expect_lt(as.numeric(difftime(Sys.time(), t0, units = "secs")), 2)
  st <- wait_for(job, c("finished", "failed", "vanished"))
  expect_identical(st$state, "finished")
  expect_identical(st$exit_code, 0L)
  expect_true(file.exists(out))
  expect_true(file.exists(.run_files(job)$log))
})

test_that("a job that errors reads failed with a non-zero exit code, and the log holds the error", {
  skip_on_os("windows")
  skip_on_cran()
  job <- status_job()
  .submit_job(job, final = FALSE, render_call = "stop('boom from the job')", root = dirname(job))
  st <- wait_for(job, c("finished", "failed", "vanished"))
  expect_identical(st$state, "failed")
  expect_identical(st$exit_code, 1L)
  expect_match(paste(readLines(.run_files(job)$log), collapse = "\n"), "boom from the job", fixed = TRUE)
})

test_that("a killed job reads vanished, and a running one cannot be submitted twice", {
  skip_on_os("windows")
  skip_on_cran()
  job <- status_job()
  .submit_job(job, final = FALSE, render_call = "Sys.sleep(60)", root = dirname(job))
  st <- wait_for(job, "running")
  expect_identical(st$state, "running")
  expect_error(.submit_job(job, final = FALSE, render_call = "1", root = dirname(job)), "already running")
  ps::ps_kill(ps::ps_handle(as.integer(st$pid)))
  expect_identical(wait_for(job, "vanished")$state, "vanished")
})

test_that("submit_job() refuses Windows and a path that is not a job", {
  expect_error(submit_job(file.path(tempdir(), "no-such-job.qmd")), "existing job file")
  local_mocked_bindings(.is_windows = function() TRUE)
  job <- status_job()
  expect_error(submit_job(job), "Windows")
})

test_that("submitting removes the last run's progress file", {
  skip_on_os("windows")
  skip_on_cran()
  job <- status_job()
  writeLines("stage: fit", .run_files(job)$progress)
  .submit_job(job, final = FALSE, render_call = "1", root = dirname(job))
  expect_false(file.exists(.run_files(job)$progress))
  wait_for(job, c("finished", "failed", "vanished"))
})

test_that("a submit is refused, launching nothing, while another call holds the claim", {
  job <- status_job()
  f <- .run_files(job)
  expect_true(dir.create(f$lock))
  expect_error(.submit_job(job, final = FALSE, render_call = "1", root = dirname(job)), f$lock, fixed = TRUE)
  expect_error(.submit_job(job, final = FALSE, render_call = "1", root = dirname(job)), "delete that directory", fixed = TRUE)
  expect_error(.submit_job(job, final = FALSE, render_call = "1", root = dirname(job)), "s old", fixed = TRUE)
  expect_false(file.exists(f$log))
  expect_false(file.exists(f$runner))
  expect_false(file.exists(f$status))
  expect_true(dir.exists(f$lock))  # the holder's claim is not ours to release
})

test_that("the claim is released after a submit that fails, and after one that succeeds", {
  skip_on_os("windows")
  skip_on_cran()
  job <- status_job()
  f <- .run_files(job)
  dir.create(f$log)
  expect_error(.submit_job(job, final = FALSE, render_call = "1", root = dirname(job)), "cannot write the log file")
  expect_false(dir.exists(f$lock))
  unlink(f$log, recursive = TRUE)
  .submit_job(job, final = FALSE, render_call = "1", root = dirname(job))
  expect_false(dir.exists(f$lock))
  wait_for(job, c("finished", "failed", "vanished"))
})

test_that("a live pid with a different creation time is a different process, and reads vanished", {
  job <- status_job()
  f <- .run_files(job)$status
  mine <- as.numeric(ps::ps_create_time(ps::ps_handle()))
  .write_status(f, state = "running", pid = Sys.getpid(), created = sprintf("%.6f", mine - 3600))
  expect_identical(job_status(job, quiet = TRUE)$state, "vanished")
  .write_status(f, state = "running", pid = Sys.getpid(), created = sprintf("%.6f", mine))
  expect_identical(job_status(job, quiet = TRUE)$state, "running")
})

test_that("a status written without a creation time is judged by its pid alone", {
  job <- status_job()
  .write_status(.run_files(job)$status, state = "running", pid = Sys.getpid())
  expect_identical(job_status(job, quiet = TRUE)$state, "running")
})

test_that("the runner records its creation time, and the live job reads running by it", {
  skip_on_os("windows")
  skip_on_cran()
  job <- status_job()
  .submit_job(job, final = FALSE, render_call = "Sys.sleep(60)", root = dirname(job))
  st <- wait_for(job, "running")
  expect_identical(st$state, "running")
  expect_type(st$created, "character")
  expect_lt(abs(as.numeric(st$created) - as.numeric(ps::ps_create_time(ps::ps_handle(as.integer(st$pid))))), 60)
  ps::ps_kill(ps::ps_handle(as.integer(st$pid)))
  wait_for(job, "vanished")
})

test_that("an unwritable directory says the claim cannot be created, not that another call holds it", {
  skip_on_os("windows")
  skip_on_cran()
  skip_if(identical(Sys.info()[["user"]], "root"))
  job <- status_job()
  Sys.chmod(dirname(job), "555")
  withr::defer(Sys.chmod(dirname(job), "755"))
  expect_error(.submit_job(job, final = FALSE, render_call = "1", root = dirname(job)), "cannot create", fixed = TRUE)
})

test_that("a creation time 30 s off still reads running, and one 10 minutes off reads vanished", {
  job <- status_job()
  f <- .run_files(job)$status
  mine <- as.numeric(ps::ps_create_time(ps::ps_handle()))
  .write_status(f, state = "running", pid = Sys.getpid(), created = sprintf("%.6f", mine + 30))
  expect_identical(job_status(job, quiet = TRUE)$state, "running")
  .write_status(f, state = "running", pid = Sys.getpid(), created = sprintf("%.6f", mine - 600))
  expect_identical(job_status(job, quiet = TRUE)$state, "vanished")
})

# A process outside the test session, so a test can watch whether it was signalled.
bystander <- function(cmd = "exec sleep 60") {
  dir <- withr::local_tempdir(.local_envir = parent.frame())
  pidf <- file.path(dir, "pid")
  launch <- sprintf("sh -c %s", shQuote(cmd))
  # Its output is kept, so a bystander that dies before it is waited on can say why.
  system(sprintf("cd %s; %s > out 2>&1 & echo $! > %s", shQuote(dir), launch, shQuote(pidf)), wait = TRUE)
  pid <- as.integer(readLines(pidf))
  h <- ps::ps_handle(pid)
  withr::defer(try(ps::ps_kill(h), silent = TRUE), envir = parent.frame())
  list(pid = pid, h = h, dir = dir, created = sprintf("%.6f", as.numeric(ps::ps_create_time(h))))
}

# Waits until a bystander's R code has started and its marker is on its own process. On Linux Rscript starts through
# the `R` shell script, and under a loaded check that can take well past ten seconds; failing here names the cause
# rather than letting a slow start read as a cancel or status defect. The wait stops early if the bystander dies, and a failure says
# what state the process was in, what it was running and what it printed, so a slow start (still `sh`), an
# unreadable marker (already R) and a silent death (a zombie, killed by a signal) can be told apart (#587).
wait_for_marker <- function(marker, b, timeout = 60) {
  # A process killed by a signal and not yet reaped still reads as running; only its status says it died.
  live <- function() alive(b$h) && !identical(tryCatch(ps::ps_status(b$h), error = function(e) NA), "zombie")
  # ps_is_running() reads FALSE when /proc/<pid>/stat cannot be parsed, which can happen for an instant while the
  # bystander execs from sh into R, so the wait ends early only after a second of consecutive not-running reads.
  # Ending on the first one gave up on a bystander that carried its marker throughout (#587).
  # The wait ends only once the bystander's R code has written `ready` AND the marker is on the bystander's own pid,
  # and the read that ends it is kept, never repeated. Ending on the first hit anywhere was wrong twice over (#639):
  # - The unreadable instant above comes at every exec, and the bystander execs three times (sh into Rscript, into
  #   the `R` shell script, into bin/exec/R). The first hit usually came while it was still `sh`, so a later read,
  #   the helper's own re-check or job_status()'s, could land in an exec and miss a marker carried throughout.
  # - R's startup runs children that inherit the marker: loading utils runs `which uname` and `uname -a` for
  #   osVersion. Killed mid-startup, the bystander leaves them orphaned and still carrying it, so a run "dead" by its
  #   pid still reads submitted. Its `-e` code runs only after those children are reaped, and nothing execs again.
  ready <- function() {
    file.exists(file.path(b$dir, "ready")) && b$pid %in% vapply(ps::ps_find_tree(marker), ps::ps_pid, 1L)
  }
  start <- Sys.time()
  deadline <- start + timeout
  gone <- 0L
  found <- ready()
  while (!found && gone < 10L && Sys.time() < deadline) {
    gone <- if (live()) 0L else gone + 1L
    Sys.sleep(0.1)
    found <- ready()
  }
  if (found) return(invisible(TRUE))
  waited <- as.numeric(difftime(Sys.time(), start, units = "secs"))
  out <- file.path(b$dir, "out")
  said <- if (file.exists(out)) paste(utils::tail(readLines(out, warn = FALSE), 20), collapse = "\n") else ""
  state <- tryCatch(ps::ps_status(b$h), error = function(e) "gone")
  cmd <- tryCatch(paste(ps::ps_cmdline(b$h), collapse = " "), error = function(e) "unreadable")
  kids <- tryCatch(vapply(ps::ps_children(b$h, recursive = TRUE), function(k) paste(ps::ps_cmdline(k), collapse = " "), ""),
                   error = function(e) character())
  # Whether the marker is in its environment, and its start time against the marker's: the evidence that ruled out
  # a missing marker and ps's time filter for #587 (ps 1.9.3 accepts the time but compares it on neither Linux nor
  # macOS).
  env <- tryCatch(unclass(ps::ps_environ(b$h))[marker], error = function(e) "unreadable")
  after <- as.numeric(sub("^.*_", "", marker))
  started <- tryCatch(as.numeric(ps::ps_create_time(b$h)), error = function(e) NA_real_)
  stop("the bystander's marker never appeared on its R process in ", sprintf("%.1f", waited), " of ", timeout,
       " seconds; the bystander ",
       if (live()) "is still running" else "had exited", " (status ", state, ", running `", cmd, "`",
       if (length(kids)) paste0(", children: ", paste0("`", kids, "`", collapse = ", ")), ")",
       if (nzchar(said)) paste0(", after printing:\n", said) else ", having printed nothing",
       if (file.exists(file.path(b$dir, "ready"))) "; its R code had started" else "; its R code had not started",
       "; its environment has the marker as ", if (is.na(env)) "unset" else paste0("\"", env, "\""),
       ", and it started ", sprintf("%.2f", started - after), " s after the marker's time (",
       sprintf("%.2f", started - as.numeric(Sys.time())), " s from now)", call. = FALSE)
}

running_on <- function(job, b, host = Sys.info()[["nodename"]]) {
  .write_status(.run_files(job)$status, state = "running", pid = b$pid, created = b$created, host = host,
                started = .stamp(Sys.time() - 60))
}

alive <- function(h) isTRUE(tryCatch(ps::ps_is_running(h), error = function(e) FALSE))

# ps_kill() signals and returns without waiting for the process to exit, so under load it can still be running,
# marker and all, when the next line looks for it. Waits until it is gone or a zombie, whose environment no longer
# carries the marker (#639). Two reads in a row, since one not-running read can be a /proc read that failed (#587).
wait_dead <- function(h, timeout = 30) {
  dead <- function() !alive(h) || identical(tryCatch(ps::ps_status(h), error = function(e) NA), "zombie")
  deadline <- Sys.time() + timeout
  streak <- 0L
  while (streak < 2L && Sys.time() < deadline) {
    streak <- if (dead()) streak + 1L else 0L
    if (streak < 2L) Sys.sleep(0.05)
  }
  if (streak < 2L) stop("the bystander was still running ", timeout, " seconds after it was killed", call. = FALSE)
  invisible(TRUE)
}

test_that("cancelling a running job on its own host stops it, records cancelled and clears its progress", {
  skip_on_os("windows")
  skip_on_cran()
  job <- status_job()
  .submit_job(job, final = FALSE, render_call = "Sys.sleep(60)", root = dirname(job))
  st <- wait_for(job, "running")
  expect_identical(st$state, "running")
  h <- ps::ps_handle(as.integer(st$pid))
  writeLines("stage: fit", .run_files(job)$progress)
  out <- cancel_job(job, grace = 5, quiet = TRUE)
  expect_identical(out$state, "cancelled")
  expect_false(alive(h))
  expect_false(file.exists(.run_files(job)$progress))
  expect_false(dir.exists(.run_files(job)$lock))
  rec <- yaml::read_yaml(.run_files(job)$status)
  expect_identical(rec$state, "cancelled")
  expect_identical(rec$started, st$started)
  expect_false(is.null(rec$ended))
  expect_output(job_status(job), "cancelled at", fixed = TRUE)
  .submit_job(job, final = FALSE, render_call = "1", root = dirname(job))  # and it can be submitted again
  expect_identical(wait_for(job, c("finished", "failed", "vanished"))$state, "finished")
})

# Waits for a file a test's shell writes once its `trap` is set. A shell signalled before that line runs dies on the
# signal, so a test that sends SIGTERM after a fixed pause, or none, passes or fails on how loaded the machine is.
wait_file <- function(f, timeout = 60) {
  deadline <- Sys.time() + timeout
  while (!file.exists(f) && Sys.time() < deadline) Sys.sleep(0.05)
  if (!file.exists(f)) stop("`", basename(f), "` did not appear in ", timeout, " seconds", call. = FALSE)
  invisible(TRUE)
}

test_that("a job that ignores SIGTERM is killed after the grace period", {
  skip_on_os("windows")
  skip_on_cran()
  job <- status_job()
  b <- bystander("trap '' TERM; : > ready; while :; do sleep 1; done")
  wait_file(file.path(b$dir, "ready"))
  running_on(job, b)
  t0 <- Sys.time()
  expect_identical(cancel_job(job, grace = 1, quiet = TRUE)$state, "cancelled")
  expect_false(alive(b$h))
  expect_gte(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1)
})

# A render call that starts a stand-in for Quarto the way processx does, in a session of its own, then orphans it,
# so it is neither the runner's descendant nor in its process group. Its pid lands in render.pid.
detached_render <- function(job) {
  script <- file.path(dirname(job), "render.R")
  # An Rscript, as knitr's process is: macOS will not show another process the environment of a system binary such as
  # sleep, so a stand-in like that could not be found by its marker there.
  rscript <- file.path(R.home("bin"), "Rscript")
  cmd <- paste("perl -MPOSIX -e 'POSIX::setsid(); open(F, q(>render.pid)); print F $$; close(F); exec @ARGV'",
               shQuote(rscript), "-e 'Sys.sleep(61)' > /dev/null 2>&1 &")
  writeLines(c(sprintf("system(%s)", deparse(cmd)), "Sys.sleep(60)"), script)
  sprintf("source(%s)", deparse(script))
}

render_handle <- function(job) {
  f <- file.path(dirname(job), "render.pid")
  for (i in 1:40) if (file.exists(f) && length(readLines(f, warn = FALSE))) break else Sys.sleep(0.25)
  h <- ps::ps_handle(as.integer(readLines(f, warn = FALSE)))
  withr::defer(try(ps::ps_kill(h), silent = TRUE), envir = parent.frame())
  h
}

test_that("the render is stopped even in a session of its own, found by the run's marker", {
  skip_on_os("windows")
  skip_on_cran()
  skip_if(!nzchar(Sys.which("perl")))
  job <- status_job()
  .submit_job(job, final = FALSE, render_call = detached_render(job), root = dirname(job))
  expect_identical(wait_for(job, "running")$state, "running")
  render <- render_handle(job)
  expect_true(alive(render))
  expect_identical(cancel_job(job, grace = 5, quiet = TRUE)$state, "cancelled")
  expect_false(alive(render))
})

test_that("a runner killed by hand is recorded failed, and the render it left running is stopped", {
  skip_on_os("windows")
  skip_on_cran()
  skip_if(!nzchar(Sys.which("perl")))
  job <- status_job()
  .submit_job(job, final = FALSE, render_call = detached_render(job), root = dirname(job))
  st <- wait_for(job, "running")
  render <- render_handle(job)
  ps::ps_kill(ps::ps_handle(as.integer(st$pid)))
  expect_identical(wait_for(job, "vanished")$state, "vanished")
  expect_true(alive(render))
  out <- cancel_job(job, grace = 5, quiet = TRUE)
  expect_identical(out$state, "failed")
  expect_false(alive(render))
})

test_that("a run recorded with no creation time is refused, not signalled by its pid alone", {
  skip_on_os("windows")
  skip_on_cran()
  job <- status_job()
  b <- bystander()
  .write_status(.run_files(job)$status, state = "running", pid = b$pid, host = Sys.info()[["nodename"]],
                started = .stamp(Sys.time() - 60))
  expect_error(cancel_job(job, grace = 1, quiet = TRUE), "no creation time", fixed = TRUE)
  expect_true(alive(b$h))
  expect_identical(yaml::read_yaml(.run_files(job)$status)$state, "running")
})

test_that("a process the job starts while shutting down is found by a fresh scan and stopped", {
  skip_on_os("windows")
  skip_on_cran()
  skip_if(!nzchar(Sys.which("perl")))
  job <- status_job()
  d <- dirname(job)
  # A render whose SIGTERM handler starts a marked process in a session of its own, after the first scan has run.
  # perl records the pid before it execs R, so a scan that stops R before R runs anything still leaves the pid to check.
  writeLines("Sys.sleep(61)", file.path(d, "late.R"))
  writeLines(c(sprintf(paste0("trap 'perl -MPOSIX -e \"open(F, q(>late.pid)); print F POSIX::getpid(), qq(\\n); close(F); ",
                              "POSIX::setsid(); exec @ARGV\" %s late.R > /dev/null 2>&1 &' TERM"),
                       shQuote(file.path(R.home("bin"), "Rscript"))),
               ": > trap.ready", "while :; do sleep 1; done"), file.path(d, "render.sh"))
  .submit_job(job, final = FALSE, render_call = "system('sh render.sh')", root = d)
  expect_identical(wait_for(job, "running")$state, "running")
  wait_file(file.path(d, "trap.ready"))
  expect_identical(cancel_job(job, grace = 3, quiet = TRUE)$state, "cancelled")
  expect_true(file.exists(file.path(d, "late.pid")))
  late <- as.integer(readLines(file.path(d, "late.pid")))
  withr::defer(try(ps::ps_kill(ps::ps_handle(late)), silent = TRUE))
  expect_false(.pid_alive(late))
})

test_that("a live pid whose creation time is seconds off is refused, not signalled", {
  skip_on_os("windows")
  skip_on_cran()
  job <- status_job()
  b <- bystander()
  b$created <- sprintf("%.6f", as.numeric(b$created) - 30)  # within job_status()'s minute, so it reads running
  running_on(job, b)
  expect_identical(job_status(job, quiet = TRUE)$state, "running")
  expect_error(cancel_job(job, grace = 1, quiet = TRUE), "may not be the job's", fixed = TRUE)
  expect_true(alive(b$h))
  expect_identical(yaml::read_yaml(.run_files(job)$status)$state, "running")
})

test_that("a live pid without the run's marker is not the job's, and is not signalled", {
  skip_on_os("windows")
  skip_on_cran()
  job <- status_job()
  b <- bystander(sprintf("exec %s -e 'file.create(\"ready\"); Sys.sleep(60)'", shQuote(file.path(R.home("bin"), "Rscript"))))
  # Wait for R itself: sh execs Rscript and Rscript execs R, and Linux cannot read a process's environment mid-exec,
  # which cancel_job() rightly refuses as ambiguous. The bystander is the final process only once it writes `ready`.
  for (i in 1:100) if (file.exists(file.path(b$dir, "ready"))) break else Sys.sleep(0.1)
  expect_true(file.exists(file.path(b$dir, "ready")))
  .write_status(.run_files(job)$status, state = "running", pid = b$pid, created = b$created,
                marker = "PSHVTINOTHERE_1", host = Sys.info()[["nodename"]], started = .stamp(Sys.time() - 60))
  expect_identical(cancel_job(job, grace = 1, quiet = TRUE)$state, "cancelled")
  expect_true(alive(b$h))
})

test_that("a job recorded on another host is refused, naming the host, and nothing changes", {
  local_mocked_bindings(.is_windows = function() FALSE)  # no process is signalled: only the records are read
  job <- status_job()
  f <- .run_files(job)
  .write_status(f$status, state = "running", pid = 999999L, host = "lri-r99", started = "x")
  writeLines("stage: fit", f$progress)
  before <- readLines(f$status)
  expect_error(cancel_job(job, quiet = TRUE), "run cancel_job() in an R session on lri-r99", fixed = TRUE)
  expect_identical(readLines(f$status), before)
  expect_true(file.exists(f$progress))
  expect_false(dir.exists(f$lock))
})

test_that("a job on another host can be abandoned, signalling nothing, recording why and clearing its progress", {
  local_mocked_bindings(.is_windows = function() FALSE)  # no process is signalled: only the records are read
  job <- status_job()
  f <- .run_files(job)
  .write_status(f$status, state = "running", pid = 999999L, host = "lri-r99", started = "x")
  writeLines("stage: fit", f$progress)
  expect_error(cancel_job(job, quiet = TRUE), "other_host = \"abandon\"", fixed = TRUE)
  st <- cancel_job(job, other_host = "abandon", quiet = TRUE)
  expect_identical(st$state, "cancelled")
  expect_match(st$reason, "abandoned from", fixed = TRUE)
  expect_match(st$reason, "lri-r99", fixed = TRUE)
  expect_identical(st$host, "lri-r99")
  expect_false(file.exists(f$progress))
  expect_output(job_status(job), "nothing signalled", fixed = TRUE)
  expect_error(cancel_job(job, other_host = "maybe"), "should be one of")
})

test_that("abandon changes nothing for a job on this host", {
  local_mocked_bindings(.is_windows = function() FALSE)  # no process is signalled: only the records are read
  job <- status_job()
  f <- .run_files(job)$status
  .write_status(f, state = "finished", exit_code = 0L, pid = 999999L, elapsed_s = 3)
  expect_identical(cancel_job(job, other_host = "abandon", quiet = TRUE)$state, "finished")
  .write_status(f, state = "running", pid = Sys.getpid(), host = Sys.info()[["nodename"]], started = "x")
  expect_error(cancel_job(job, other_host = "abandon", quiet = TRUE), "no creation time", fixed = TRUE)
})

test_that("a progress file left with no status file, from another host, is refused the same way", {
  local_mocked_bindings(.is_windows = function() FALSE)  # no process is signalled: only the records are read
  job <- status_job()
  .write_status(.run_files(job)$progress, pid = 999999L, host = "lri-r98", started = .stamp(Sys.time() - 3600),
                updated = .stamp(Sys.time() - 60), stage = "fit", stage_index = 2L, stage_count = 3L,
                stages = c("tbl-data", "fit", "effects"), done = list())
  expect_identical(job_status(job, quiet = TRUE)$state, "running")
  expect_error(cancel_job(job, quiet = TRUE), "lri-r98", fixed = TRUE)
})

test_that("a finished job is left as it is", {
  local_mocked_bindings(.is_windows = function() FALSE)  # no process is signalled: only the records are read
  job <- status_job()
  f <- .run_files(job)$status
  .write_status(f, state = "finished", exit_code = 0L, pid = 999999L, elapsed_s = 3)
  before <- readLines(f)
  expect_identical(cancel_job(job, quiet = TRUE)$state, "finished")
  expect_identical(readLines(f), before)
  expect_identical(cancel_job(status_job(), quiet = TRUE)$state, "none")
})

test_that("a pid reused by another process is not signalled, and the run is recorded failed", {
  skip_on_os("windows")
  skip_on_cran()
  job <- status_job()
  b <- bystander()
  b$created <- sprintf("%.6f", as.numeric(b$created) - 3600)  # the recorded job began an hour before this process
  running_on(job, b)
  writeLines("stage: fit", .run_files(job)$progress)
  st <- cancel_job(job, grace = 1, quiet = TRUE)
  expect_true(alive(b$h))
  expect_identical(st$state, "failed")
  expect_match(st$reason, "ended without recording an end", fixed = TRUE)
  expect_false(file.exists(.run_files(job)$progress))
  expect_output(job_status(job), "ended without recording an end", fixed = TRUE)
})

test_that("a slow start whose runner carries the marker reads submitted past two minutes, and vanished once it dies", {
  skip_on_os("windows")
  skip_on_cran()
  job <- status_job()
  marker <- sprintf("PSHVTItest%d_%d", Sys.getpid(), as.integer(Sys.time()) - 5L)
  # Not /bin/sleep: macOS hides a platform binary's environment, so its marker could not be found there.
  b <- bystander(sprintf("export %s=YES; exec %s -e \"file.create('ready'); Sys.sleep(60)\"", marker,
                         shQuote(file.path(R.home("bin"), "Rscript"))))
  # Wait until its R code has run: before that its marker can be missed mid-exec or left on startup children.
  wait_for_marker(marker, b)
  here <- Sys.info()[["nodename"]]
  submitted <- function(host = here) {
    .write_status(.run_files(job)$status, state = "submitted", submitted = .stamp(Sys.time() - 600), marker = marker,
                  host = host)
  }
  submitted()
  expect_identical(job_status(job, quiet = TRUE)$state, "submitted")
  expect_error(.submit_job(job, final = FALSE, render_call = "1", root = dirname(job)), "already running")
  # Another host's processes cannot be looked for from here, so past two minutes the run is unknown, not vanished.
  submitted("elsewhere.invalid")
  expect_identical(job_status(job, quiet = TRUE)$state, "submitted")
  submitted()
  ps::ps_kill(b$h)
  wait_dead(b$h)
  expect_identical(job_status(job, quiet = TRUE)$state, "vanished")
})

test_that("a hung start that never records itself can still be cancelled, through its marker", {
  skip_on_os("windows")
  skip_on_cran()
  job <- status_job()
  marker <- sprintf("PSHVTItest%d_%d", Sys.getpid(), as.integer(Sys.time()) - 5L)
  b <- bystander(sprintf("export %s=YES; exec %s -e \"file.create('ready'); Sys.sleep(60)\"", marker,
                         shQuote(file.path(R.home("bin"), "Rscript"))))
  wait_for_marker(marker, b)
  .write_status(.run_files(job)$status, state = "submitted", submitted = .stamp(Sys.time() - 600), marker = marker,
                host = Sys.info()[["nodename"]])
  st <- cancel_job(job, grace = 5, quiet = TRUE)
  expect_identical(st$state, "cancelled")
  expect_identical(st$reason, "it had not started")
  expect_false(isTRUE(tryCatch(ps::ps_is_running(b$h), error = function(e) FALSE)))
})

test_that("a starting run whose marker cannot be looked up while it is stopped is not recorded cancelled", {
  local_mocked_bindings(.is_windows = function() FALSE, .submitted_alive = function(st) TRUE)
  local_mocked_bindings(ps_find_tree = function(...) stop("permission denied"), .package = "ps")
  job <- status_job()
  marker <- "PSHVTItest1_1"
  .write_status(.run_files(job)$status, state = "submitted", submitted = .stamp(Sys.time() - 600), marker = marker,
                host = Sys.info()[["nodename"]])
  expect_error(cancel_job(job, grace = 1, quiet = TRUE), class = "hvtiRtemplates_cancel_incomplete")
  expect_identical(yaml::read_yaml(.run_files(job)$status)$state, "submitted")
})

test_that("a starting run that records itself running while it is stopped is recorded cancelled, not vanished", {
  local_mocked_bindings(.is_windows = function() FALSE, .submitted_alive = function(st) TRUE)
  job <- status_job()
  marker <- "PSHVTItest1_1"
  here <- Sys.info()[["nodename"]]
  .write_status(.run_files(job)$status, state = "submitted", submitted = .stamp(Sys.time() - 600), marker = marker,
                host = here)
  # The runner records itself between cancel_job() reading "submitted" and its processes being stopped.
  local_mocked_bindings(.stop_procs = function(discover, grace) {
    .write_status(.run_files(job)$status, state = "running", pid = 999999L, marker = marker, host = here,
                  started = .stamp(Sys.time()))
    integer()
  })
  st <- cancel_job(job, grace = 1, quiet = TRUE)
  expect_identical(st$state, "cancelled")
  expect_identical(yaml::read_yaml(.run_files(job)$status)$pid, 999999L)
})

test_that("a submission that never started is recorded failed, saying so", {
  local_mocked_bindings(.is_windows = function() FALSE)  # no process is signalled: only the records are read
  job <- status_job()
  .write_status(.run_files(job)$status, state = "submitted", submitted = .stamp(Sys.time() - 600))
  st <- cancel_job(job, quiet = TRUE)
  expect_identical(st$state, "failed")
  expect_identical(st$reason, "it never started")
})

test_that("a submission whose processes cannot be looked at stays submitted, refusing a second copy and a cancel", {
  local_mocked_bindings(.is_windows = function() FALSE)  # nothing is signalled: the lookup fails first
  local_mocked_bindings(ps_find_tree = function(...) stop("ps::ps_pids(): Operation not permitted"), .package = "ps")
  job <- status_job()
  status <- .run_files(job)$status
  .write_status(status, state = "submitted", submitted = .stamp(Sys.time() - 600), marker = "PSHVTItest1_1",
                host = Sys.info()[["nodename"]])
  before <- readLines(status)
  st <- job_status(job, quiet = TRUE)
  expect_identical(st$state, "submitted")
  expect_match(st$unchecked, "Operation not permitted", fixed = TRUE)
  expect_output(job_status(job), "could not be looked at (ps::ps_pids(): Operation not permitted)", fixed = TRUE)
  expect_error(.submit_job(job, final = FALSE, render_call = "1", root = dirname(job)), "already running")
  expect_error(cancel_job(job, quiet = TRUE), "whether it is still starting is unknown. Nothing was signalled",
               fixed = TRUE)
  expect_identical(readLines(status), before)
})

test_that("a submission recorded on another host stays submitted, refusing a second copy, until it is abandoned", {
  local_mocked_bindings(.is_windows = function() FALSE)  # nothing is signalled: the run is on another host
  job <- status_job()
  status <- .run_files(job)$status
  .write_status(status, state = "submitted", submitted = .stamp(Sys.time() - 600), marker = "PSHVTItest1_1",
                host = "lri-r06")
  st <- job_status(job, quiet = TRUE)
  expect_identical(st$state, "submitted")
  expect_match(st$unchecked, "recorded on host lri-r06", fixed = TRUE)
  out <- capture.output(job_status(job))
  expect_match(out, "A submission that died on lri-r06 no longer clears itself", fixed = TRUE, all = FALSE)
  expect_match(out, 'cancel_job(other_host = "abandon")', fixed = TRUE, all = FALSE)
  expect_error(.submit_job(job, final = FALSE, render_call = "1", root = dirname(job)), "already running")
  before <- readLines(status)
  expect_error(cancel_job(job, quiet = TRUE), "is recorded submitted on host lri-r06", fixed = TRUE)
  expect_identical(readLines(status), before)
  st <- cancel_job(job, other_host = "abandon", quiet = TRUE)
  expect_identical(st$state, "cancelled")
  expect_match(st$reason, "abandoned from .*nothing signalled")
})

test_that("a cancel is refused, signalling nothing, while another call holds the claim", {
  skip_on_os("windows")
  skip_on_cran()
  job <- status_job()
  b <- bystander()
  running_on(job, b)
  f <- .run_files(job)
  dir.create(f$lock)
  expect_error(cancel_job(job, quiet = TRUE), "run.lock exists", fixed = TRUE)
  expect_true(alive(b$h))
  expect_true(dir.exists(f$lock))
})

test_that("cancel_job() refuses Windows, a path that is not a job and a bad grace", {
  expect_error(cancel_job(file.path(tempdir(), "no-such-job.qmd")), "existing job file")
  job <- status_job()
  expect_error(cancel_job(job, grace = -1), "`grace`")
  local_mocked_bindings(.is_windows = function() TRUE)
  expect_error(cancel_job(job), "Windows")
})

test_that("the already-running refusal names both run files for another host, and cancel_job() for this one", {
  skip_on_os("windows")
  skip_on_cran()
  job <- status_job()
  f <- .run_files(job)
  .write_status(f$status, state = "running", pid = 999999L, host = "lri-r97", started = "x")
  err <- tryCatch(.submit_job(job, final = FALSE, render_call = "1", root = dirname(job)), error = conditionMessage)
  expect_match(err, f$status, fixed = TRUE)
  expect_match(err, f$progress, fixed = TRUE)
  expect_match(err, "cancel_job() in a session there", fixed = TRUE)
  b <- bystander()
  running_on(job, b)
  expect_error(.submit_job(job, final = FALSE, render_call = "1", root = dirname(job)), "Stop it with cancel_job()",
               fixed = TRUE)
})

test_that("job_status prints the recorded peak against the limit", {
  job <- status_job()
  .write_status(.run_files(job)$status, state = "failed", exit_code = 1L, pid = 999999L,
                mem_peak_gib = 76.7, mem_limit_gib = 76.8)
  expect_output(job_status(job), "memory: 76.7 of 76.8 GiB (peak)", fixed = TRUE)
})

test_that("the runner records the cgroup peak at its end", {
  lines <- .runner_lines("/s/a.qmd", "/s/a.run.yml", FALSE, "TRUE")
  expect_true(any(grepl("hvtiRtemplates:::.run_memory_fields()", lines, fixed = TRUE)))
})

# Runs the generated runner in-process, with quit() stubbed, so the terminal write is observed.
run_runner <- function(status) {
  env <- new.env()
  env$quit <- function(...) invisible(NULL)
  eval(parse(text = .runner_lines("/s/a.qmd", status, FALSE, "TRUE")), envir = env)
  yaml::read_yaml(status)
}

test_that("a memory reader that errors still lets the runner record finished", {
  status <- file.path(withr::local_tempdir(), "a.run.yml")
  testthat::local_mocked_bindings(.cgroup_memory = function(...) stop("no cgroup"))
  st <- run_runner(status)
  expect_identical(st$state, "finished")
  expect_null(st$mem_peak_gib)
})

test_that("NA memory readings are dropped, not written or fatal", {
  status <- file.path(withr::local_tempdir(), "a.run.yml")
  testthat::local_mocked_bindings(.cgroup_memory = function(...) list(limit_gib = NA_real_, peak_gib = NA_real_))
  st <- run_runner(status)
  expect_identical(st$state, "finished")
  expect_null(st$mem_limit_gib)
})

test_that("submit_job exports HVTI_RUN_R to the runner", {
  skip_on_os("windows")
  captured <- NULL
  testthat::local_mocked_bindings(.launch = function(cmd) captured <<- cmd)
  job <- status_job()
  .submit_job(job, FALSE, "TRUE", dirname(job))
  expect_match(captured, "HVTI_RUN_R=", fixed = TRUE)
  expect_match(captured, "export [A-Za-z0-9_]+ HVTI_JOB_MARKER HVTI_RUN_R ")
  expect_match(captured, R.home("bin"), fixed = TRUE)
})

test_that("submit_job exports the submitter's R version as HVTI_RUN_R_VERSION", {
  skip_on_os("windows")
  captured <- NULL
  testthat::local_mocked_bindings(.launch = function(cmd) captured <<- cmd, .session_r = function() numeric_version("4.5.3"))
  job <- status_job()
  .submit_job(job, FALSE, "TRUE", dirname(job))
  expect_match(captured, "HVTI_RUN_R_VERSION='4.5.3'", fixed = TRUE)
  expect_match(captured, "export [A-Za-z0-9_]+ HVTI_JOB_MARKER HVTI_RUN_R HVTI_RUN_R_VERSION ")
})

test_that("submit_job says how to check on and stop the job", {
  skip_on_os("windows")
  testthat::local_mocked_bindings(.launch = function(cmd) NULL)
  withr::local_options(hvti.quiet = FALSE)
  job <- status_job()
  msg <- testthat::capture_messages(.submit_job(job, FALSE, "TRUE", dirname(job)))
  expect_match(paste(msg, collapse = ""), sprintf('hvtiRtemplates::job_status("%s")', job), fixed = TRUE)
  expect_match(paste(msg, collapse = ""), sprintf('hvtiRtemplates::cancel_job("%s")', job), fixed = TRUE)
  expect_match(paste(msg, collapse = ""), .run_files(job)$log, fixed = TRUE)
  withr::local_options(hvti.quiet = TRUE)
  unlink(.run_files(job)$status)
  expect_silent(.submit_job(job, FALSE, "TRUE", dirname(job)))
})

test_that("the log's knitr progress gives the chunk, in either form knitr writes", {
  log <- withr::local_tempfile()
  expect_null(.log_chunk(log))
  writeLines(c("processing file: x.rmarkdown", "\033[39m1/23   ", "2/23 [setup]   ", "3/23", "4/23 [fit model]",
               "\033[31moutput file: x.knit.md"), log)
  expect_identical(.log_chunk(log), list(at = "4/23", label = "fit model"))
  writeLines("  |.......         |  30% [fit]\r  |........        |  35%\n", log)
  expect_identical(.log_chunk(log), list(at = "35%", label = NULL))
  writeLines(c("Loading required package: x", "output file: x.knit.md"), log)
  expect_null(.log_chunk(log))
})

test_that("a running job's status names its time so far, chunk, log and how to stop it", {
  job <- status_job()
  f <- .run_files(job)
  .write_status(f$status, state = "running", pid = Sys.getpid(), host = Sys.info()[["nodename"]],
                started = .stamp(Sys.time() - 600))
  writeLines(c("1/9", "2/9 [setup]", "3/9 [fit]"), f$log)
  out <- capture.output(job_status(job))
  expect_match(out[1], "10m so far)", fixed = TRUE)
  expect_true(any(grepl("chunk   3/9 [fit]", out, fixed = TRUE)))
  expect_true(any(grepl(paste0("log     ", f$log), out, fixed = TRUE)))
  # The path as the R string literal the status prints: on Windows its backslashes are escaped.
  expect_true(any(grepl(paste0("stop    hvtiRtemplates::cancel_job(", encodeString(job, quote = '"'), ")"), out, fixed = TRUE)))
  file.create(f$log)
  expect_true(any(grepl("chunk   none reported in the log yet", capture.output(job_status(job)), fixed = TRUE)))
})

test_that("a finished job's status names its report", {
  job <- status_job()
  .write_status(.run_files(job)$status, state = "finished", exit_code = 0L, elapsed_s = 3725L)
  expect_false(any(grepl("report", capture.output(job_status(job)))))
  report <- sub("[.]qmd$", ".html", job)
  file.create(report)
  out <- capture.output(job_status(job))
  expect_match(out[1], "finished in 3725 s (1h02m)", fixed = TRUE)
  # Compared as files: on Windows the printed path takes dirname()'s forward slashes.
  shown <- sub("^  report  ", "", grep("^  report  ", out, value = TRUE))
  expect_length(shown, 1L)
  expect_identical(normalizePath(shown), normalizePath(report))
})

test_that("a printed follow-up call parses back to the job's path and output_file", {
  d <- withr::local_tempdir()
  # Windows file names cannot hold a double quote or a backslash; there the tempdir's own backslashes are the test.
  windows <- .Platform$OS.type == "windows"
  job <- file.path(d, if (windows) "a'b c.qmd" else "a\"b\\c.qmd")
  out <- if (windows) "o'ut.html" else "o\"ut.html"
  expect_identical(eval(parse(text = paste0("list(", .run_arg(job), ")")))[[1]], job)
  key <- .run_key(job, out)
  .write_status(.run_files(key)$status, state = "running", job = basename(job), output_file = out)
  args <- eval(parse(text = paste0("list(", .run_arg(key, job), ")")))
  # Compared as files for the job: on Windows the printed path takes dirname()'s forward slashes.
  expect_identical(names(args), c("", "output_file"))
  expect_identical(normalizePath(args[[1]], mustWork = FALSE), normalizePath(job, mustWork = FALSE))
  expect_identical(args$output_file, out)
})

# wait_job(): a fake .run.yml flips state from inside the mocked sleep, so no render runs and no time passes.
wait_flip <- function(status, states, env = parent.frame()) {
  calls <- new.env()
  calls$n <- 0L
  calls$slept <- numeric(0)
  testthat::local_mocked_bindings(.wait_sleep = function(seconds) {
    calls$n <- calls$n + 1L
    calls$slept <- c(calls$slept, seconds)
    do.call(.write_status, c(list(status), states[[min(calls$n, length(states))]]))
  }, .env = env)
  calls
}

test_that("wait_job() polls until a running job finishes and returns its status", {
  job <- status_job()
  status <- .run_files(job)$status
  .write_status(status, state = "running", pid = Sys.getpid())
  calls <- wait_flip(status, list(list(state = "running", pid = Sys.getpid()),
                                  list(state = "finished", exit_code = 0L, elapsed_s = 5L, pid = Sys.getpid())))
  expect_output(st <- wait_job(job, poll = 7), "nb.boostmtree.x.boost.qmd: finished in 5 s", fixed = TRUE)
  expect_identical(st$state, "finished")
  expect_identical(st$exit_code, 0L)
  expect_identical(calls$slept, c(7, 7))
})

test_that("wait_job() returns a failed run with its exit code", {
  job <- status_job()
  status <- .run_files(job)$status
  .write_status(status, state = "submitted", submitted = .stamp())
  wait_flip(status, list(list(state = "failed", exit_code = 1L, pid = 999999L)))
  expect_output(st <- wait_job(job), "failed with exit code 1", fixed = TRUE)
  expect_identical(st$state, "failed")
  expect_identical(st$exit_code, 1L)
})

test_that("wait_job() stops at once on a run whose process vanished", {
  job <- status_job()
  .write_status(.run_files(job)$status, state = "running", pid = 999999L)
  calls <- wait_flip(.run_files(job)$status, list(list(state = "running", pid = 999999L)))
  st <- wait_job(job, quiet = TRUE)
  expect_identical(st$state, "vanished")
  expect_identical(calls$n, 0L)
})

test_that("wait_job() refuses a job that was never submitted", {
  job <- status_job()
  expect_error(wait_job(job), "no run of nb.boostmtree.x.boost.qmd was ever submitted", fixed = TRUE)
})

test_that("wait_job() given run_job()'s status, not a path, says to give it the path", {
  expect_error(wait_job(list(state = "running", pid = 1L, log = "x.log")),
               "Give wait_job() the job's path instead, the one given to run_job()", fixed = TRUE)
})

test_that("wait_job() stops on timeout, naming the log", {
  job <- status_job()
  status <- .run_files(job)$status
  .write_status(status, state = "running", pid = Sys.getpid())
  clock <- new.env()
  clock$t <- Sys.time()
  local_mocked_bindings(.now = function() clock$t, .wait_sleep = function(seconds) clock$t <- clock$t + seconds)
  expect_error(wait_job(job, poll = 15, timeout = 40), class = "hvtiRtemplates_wait_timeout")
  expect_error(wait_job(job, poll = 15, timeout = 40), .run_files(job)$log, fixed = TRUE)
  expect_error(wait_job(job, poll = 15, timeout = 40), "still running after 40s", fixed = TRUE)
})

test_that("wait_job() never sleeps past the timeout", {
  job <- status_job()
  .write_status(.run_files(job)$status, state = "running", pid = Sys.getpid())
  clock <- new.env()
  clock$t <- Sys.time()
  clock$slept <- numeric(0)
  local_mocked_bindings(.now = function() clock$t, .wait_sleep = function(seconds) {
    clock$slept <- c(clock$slept, seconds)
    clock$t <- clock$t + seconds
  })
  expect_error(wait_job(job, poll = 15, timeout = 40), class = "hvtiRtemplates_wait_timeout")
  expect_identical(clock$slept, c(15, 15, 10))
})

test_that("wait_job() takes a runner and reads the runner's own status", {
  dir <- withr::local_tempdir()
  runner <- file.path(dir, "nb.x.runner.R")
  writeLines("1", runner)
  status <- .run_files(.run_key(runner))$status
  expect_identical(basename(status), "nb.x@runner.run.yml")
  .write_status(status, state = "running", pid = Sys.getpid())
  wait_flip(status, list(list(state = "finished", exit_code = 0L, elapsed_s = 3L, pid = Sys.getpid())))
  expect_output(st <- wait_job(runner), "nb.x.runner.R: finished", fixed = TRUE)
  expect_identical(st$state, "finished")
})

test_that("wait_job() checks its arguments", {
  job <- status_job()
  expect_error(wait_job(file.path(dirname(job), "missing.qmd")), "must be an existing job file", fixed = TRUE)
  expect_error(wait_job(job, poll = 0), "`poll` must be", fixed = TRUE)
  expect_error(wait_job(job, poll = Inf), "`poll` must be", fixed = TRUE)
  expect_error(wait_job(job, timeout = -1), "`timeout` must be", fixed = TRUE)
})

test_that("wait_job() follows a run given an output_file, apart from the job's own run", {
  job <- status_job()
  own <- .run_files(job)$status
  out <- .run_files(.run_key(job, "fit.html"))$status
  .write_status(own, state = "running", pid = Sys.getpid())
  .write_status(out, state = "running", pid = Sys.getpid(), job = basename(job), output_file = "fit.html")
  calls <- wait_flip(out, list(list(state = "finished", exit_code = 0L, elapsed_s = 4L, pid = Sys.getpid(),
                                    job = basename(job), output_file = "fit.html")))
  st <- wait_job(job, quiet = TRUE, output_file = "fit.html")
  expect_identical(st$state, "finished")
  expect_identical(st$output_file, "fit.html")
  expect_identical(calls$n, 1L)
  # The job's own run, still going, was neither waited on nor touched.
  expect_identical(job_status(job, quiet = TRUE)$state, "running")
})

test_that("wait_job() does not take the job's own run for an output_file run never submitted", {
  job <- status_job()
  .write_status(.run_files(job)$status, state = "running", pid = Sys.getpid())
  expect_error(wait_job(job, output_file = "fit.html"),
               "no run of nb.boostmtree.x.boost.qmd to fit.html was ever submitted", fixed = TRUE)
})

test_that("wait_job() names the output_file run on timeout, with its own log", {
  job <- status_job()
  key <- .run_key(job, "fit.html")
  .write_status(.run_files(key)$status, state = "running", pid = Sys.getpid(), job = basename(job), output_file = "fit.html")
  clock <- new.env()
  clock$t <- Sys.time()
  local_mocked_bindings(.now = function() clock$t, .wait_sleep = function(seconds) clock$t <- clock$t + seconds)
  expect_error(wait_job(job, timeout = 1, output_file = "fit.html"), .run_files(key)$log, fixed = TRUE)
})

test_that("wait_job() refuses an output_file for a runner, and a bad one for a report", {
  dir <- withr::local_tempdir()
  runner <- file.path(dir, "nb.x.runner.R")
  writeLines("1", runner)
  expect_error(wait_job(runner, output_file = "fit.html"), "wait_job(): `output_file` is for a report", fixed = TRUE)
  expect_error(wait_job(status_job(), output_file = "no_extension"), "`output_file` must be one file name", fixed = TRUE)
})
