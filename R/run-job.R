# Prints one line per check, and the fix under each failure, unless quiet. TRUE when every check passed.
.report_checks <- function(checks, quiet = FALSE) {
  for (ck in if (!quiet) checks) {
    cat(if (ck$ok) "  ok    " else "  FAIL  ", ck$name, "\n", sep = "")
    if (!ck$ok) cat("        ", ck$message, "\n        fix: ", gsub("\n", "\n             ", ck$fix), "\n", sep = "")
    if (!is.null(ck$note)) cat("        note: ", ck$note, "\n", sep = "")
  }
  all(vapply(checks, `[[`, NA, "ok"))
}

# A job scaffolded before the setup consolidation keeps its four old chunks and never calls
# .job_setup(), so it never records render_r; waiting for it would only time out. Such a job gets
# no in-render checks, and run_job() says so and names upgrade_job() (spec section 5.3).
.expected_checks <- function(path) {
  src <- readLines(path, warn = FALSE)
  src <- src[!grepl("^\\s*#", src)]  # a commented-out call runs nothing
  c(character(0), if (any(grepl(".job_setup(", src, fixed = TRUE))) "render_r",
    if (any(grepl("guard_memory(", src, fixed = TRUE))) "memory")
}

# `rel` is the job's path from the study root, which is what job_status() takes from a console there.
# `path` is the run's key (.run_key()), which job_status() reads like a job.
.wait_for_checks <- function(path, expected, wait, poll = 5, rel = basename(path), quiet = FALSE) {
  deadline <- Sys.time() + wait
  repeat {
    st <- job_status(path, quiet = TRUE)
    # Finished, failed, cancelled or gone: say so at once, whatever the check markers show.
    if (st$state %in% c("finished", "failed", "vanished", "cancelled")) return(invisible(job_status(path, quiet = quiet)))
    if (all(expected %in% st$progress$checks) && identical(st$state, "running")) {
      if (!quiet) {
        cat(sprintf(paste0("%s; running (process %s on %s). Follow it with hvtiRtemplates::job_status(%s),\n",
                           "or block until it ends with hvtiRtemplates::wait_job(%s).\n"),
                    if (length(expected)) "checks passed" else "started", st$pid, st$host, .run_arg(path, rel),
                    .run_arg(path, rel)))
      }
      return(invisible(st))
    }
    if (Sys.time() >= deadline) {
      if (!quiet) {
        cat(sprintf(paste0("still starting; follow it with hvtiRtemplates::job_status(%s),\n",
                           "or block until it ends with hvtiRtemplates::wait_job(%s).\n"), .run_arg(path, rel), .run_arg(path, rel)))
      }
      return(invisible(st))
    }
    Sys.sleep(poll)
  }
}

# hvti's whole R side. The path arrives as data (commandArgs), never as source. Exit 1 on a refusal,
# or a launch that failed or vanished during the wait, so a shell `&&` chain stops there.
# From hvti-version 2 the fourth argument is --output ("" for none) and any after it are -P "name:value" pairs; a copy
# of version 1 passes three, and runs as it always did.
.hvti_main <- function(args) {
  cmd <- args[1L]
  path <- args[2L]
  final <- identical(args[3L], "TRUE")
  output_file <- if (length(args) >= 4L && nzchar(args[4L])) args[4L]
  st <- tryCatch({
    params <- .hvti_params(args[-seq_len(4L)])
    switch(cmd,
           run = run_job(path, final = final, params = params, output_file = output_file),
           status = job_status(path, output_file = output_file),
           cancel = cancel_job(path, output_file = output_file))
  }, error = function(e) {
    message(conditionMessage(e))
    NULL
  })
  if (is.null(st)) return(1L)
  if (identical(cmd, "run") && isTRUE(st$state %in% c("failed", "vanished", "cancelled"))) 1L else 0L
}

# hvti's -P "name:value" pairs as run_job()'s params, NULL for none. A value is read as quarto render -P reads it, as a
# YAML scalar, so fit_m:1000 is the number 1000 and flag:true is TRUE; anything that is not a single value stays text.
.hvti_params <- function(pairs) {
  if (!length(pairs)) return(NULL)
  name <- sub(":.*$", "", pairs)
  value <- sub("^[^:]*:", "", pairs)
  if (any(!grepl(":", pairs, fixed = TRUE)) || any(!nzchar(name))) {
    stop("hvti: -P takes name:value, such as -P fit_m:1000.", call. = FALSE)
  }
  stats::setNames(lapply(value, function(v) {
    x <- tryCatch(yaml::yaml.load(v), error = function(e) NULL)
    if ((is.character(x) || is.numeric(x) || is.logical(x)) && length(x) == 1L && !is.na(x)) x else v
  }), name)
}

# Once per session, so a long script of run_job() calls says it once.
.hvti_state <- new.env(parent = emptyenv())
.hvti_state$warned <- FALSE

# The hvti on PATH, or "". A wrapper so tests can stand in for Sys.which(), which cannot be mocked.
.hvti_on_path <- function() unname(Sys.which("hvti"))

# The `hvti-version: N` stamp in a copy of the script; NA when the file or stamp is missing.
.hvti_version <- function(file) {
  if (!nzchar(file) || !file.exists(file)) return(NA_integer_)
  head <- readLines(file, n = 5L, warn = FALSE)
  m <- regmatches(head, regexpr("hvti-version: *[0-9]+", head))
  if (!length(m)) return(NA_integer_)
  as.integer(sub("hvti-version: *", "", m[1L]))
}

# Warns, once, when the hvti on PATH is an older copy than the package's. No copy on PATH, no warning.
.warn_stale_hvti <- function() {
  if (.hvti_state$warned) return(invisible(FALSE))
  installed <- .hvti_version(.hvti_on_path())
  shipped <- .hvti_version(system.file("bin", "hvti", package = "hvtiRtemplates"))
  if (is.na(installed) || is.na(shipped) || installed >= shipped) return(invisible(FALSE))
  .hvti_state$warned <- TRUE
  warning("The hvti command on your PATH is older than this package's (version ", installed, " against ", shipped,
          "). Run hvtiRtemplates::install_hvti(\"", dirname(.hvti_on_path()), "\") to update it.", call. = FALSE)
  invisible(TRUE)
}

#' Install the hvti command
#'
#' @description
#' Copies the `hvti` shell command into a directory on your `PATH`.
#' `hvti run job.qmd` then starts [run_job()] on the R that the
#' study's `renv.lock` records, from a terminal, whichever R your own
#' session would have started. `hvti status` and `hvti cancel` do the
#' same for [job_status()] and [cancel_job()].
#'
#' `hvti run` takes `--final`, and the job's Quarto parameters as
#' `quarto render` does, `-P name:value` once per parameter, with
#' `--output file` naming the report; each becomes [run_job()]'s
#' `params` and `output_file`. A value is read as `quarto render`
#' reads it, so `-P fit_m:1000` is a number. `hvti status` and
#' `hvti cancel` take the same `--output` to name the run:
#' \preformatted{hvti run analyses/job.qmd -P fit_m:1000 --output job.M1000.html
#' hvti status analyses/job.qmd --output job.M1000.html}
#'
#' @details
#' The command is a copy, not a symlink. The library path it would point at
#' changes with the R version, and surviving that change is what the command
#' is for. Run `install_hvti("~/bin")` again after updating the package;
#' `run_job()` warns, once per session, when the copy on your
#' `PATH` is older than the one the package ships.
#' It writes only into `dir`, which has no default: `install_hvti("~/bin")`
#' is the usual call.
#'
#' @param dir Character(1). The directory to install into, created if absent,
#'   usually `"~/bin"`. It should be on your `PATH`; a message gives
#'   the line to add if not.
#' @return Invisibly, the path of the installed command.
#' @seealso [run_job()]
#' @examples
#' if (.Platform$OS.type != "windows") {
#'   d <- tempfile("bin")
#'   install_hvti(d)
#'   unlink(d, recursive = TRUE)
#' }
#' @export
install_hvti <- function(dir) {
  dir <- path.expand(dir)
  if (!dir.exists(dir)) dir.create(dir, recursive = TRUE)
  to <- file.path(dir, "hvti")
  # A copy, not a symlink: the library path changes with the R version, which is what hvti exists to survive.
  if (!file.copy(system.file("bin", "hvti", package = "hvtiRtemplates"), to, overwrite = TRUE)) {
    stop("install_hvti(): could not write ", to, ".", call. = FALSE)
  }
  Sys.chmod(to, "755")
  on_path <- normalizePath(dir) %in% normalizePath(strsplit(Sys.getenv("PATH"), ":", fixed = TRUE)[[1]], mustWork = FALSE)
  if (!on_path) .hvti_inform("install_hvti(): add it to your PATH: echo 'export PATH=\"", dir, ":$PATH\"' >> ~/.profile")
  invisible(to)
}

# run_job(queue = TRUE) waits only when the study's render lock is the one check that failed, and it will clear by itself.
.only_lock_failed <- function(checks) {
  failed <- Filter(function(ck) !ck$ok, checks)
  length(failed) == 1L && identical(failed[[1L]]$name, "study_render") && isTRUE(failed[[1L]]$waitable)
}

.run_submit_lock <- function(root) file.path(root, ".hvtiR", "run-job-submit.lock")

# mkdir is atomic, so of two run_job() calls only one holds the claim. It is held from the last look at the study's
# renders through submit_job(), which on a slow share can take over a minute, so another holder is waited on with
# `queue`, and refused without. As for the render lock, a claim is never taken: one whose holder is gone is named for a
# person to delete. TRUE once held.
.claim_run_submit <- function(claim, queue) {
  dir.create(dirname(claim), recursive = TRUE, showWarnings = FALSE)
  repeat {
    if (dir.create(claim, showWarnings = FALSE)) {
      .write_submit_owner(claim)
      return(TRUE)
    }
    if (!dir.exists(claim)) stop("run_job(): cannot create ", claim, ".", call. = FALSE)
    if (.submit_claim_left(claim)) {
      .abort("run_job(): refused; a run_job() that stopped while submitting left its claim behind (", claim, "). ",
             "Check that no run_job() is submitting a job in this study, then delete the directory ", claim,
             " and run again.", class = "run_refused")
    }
    if (!queue) {
      .abort("run_job(): refused; another run_job() is submitting a job in this study. Run again in a moment, or ",
             "with queue = TRUE to wait for that job's render.", class = "run_refused")
    }
    .wait_sleep(.claim_retry)
  }
}

# Seconds between tries for the study's submit claim.
.claim_retry <- 2

# The claim's holder, so a waiter can tell a slow submit from a crashed one.
.write_submit_owner <- function(claim) {
  me <- ps::ps_handle()
  .write_status(file.path(claim, "owner.yml"), host = Sys.info()[["nodename"]], pid = ps::ps_pid(me),
                created = sprintf("%.6f", as.numeric(ps::ps_create_time(me))))
}

# Left behind: its holder is gone from this host; or, on another host, whose processes cannot be looked at, it is older
# than .submit_claim_far_secs. A claim with no holder recorded lost its caller between the mkdir and the write, so
# a minute is ample there.
.submit_claim_left <- function(claim) {
  f <- file.path(claim, "owner.yml")
  owner <- if (file.exists(f)) tryCatch(yaml::read_yaml(f), error = function(e) NULL)
  if (!is.list(owner) || !is.character(owner$host)) return(.claim_age_over(claim))
  if (identical(owner$host, Sys.info()[["nodename"]])) return(!.pid_alive(owner$pid, owner$created))
  .claim_age_over(claim, .submit_claim_far_secs)
}

.submit_claim_far_secs <- 600

# Seconds between looks at the study's render lock while run_job(queue = TRUE) waits.
.queue_poll <- 60

#' Check a job, run it in the background, and wait for its own checks
#'
#' @description
#' Starts a job the way a long fit should be started, and tells you at once if
#' it is going to fail. Before it submits anything, `run_job()` checks the
#' things that otherwise fail minutes or hours in: that this session's R is the
#' one the study's `renv.lock` records, that the packages the job needs are
#' installed at the versions locked, that Quarto can be found, that the job is
#' not already running, and that no other job is rendering in the same study
#' (one render at a time per study). Every failure is listed with how to
#' fix it, and nothing is started until all of them are cleared.
#'
#' Then it submits the job with [submit_job()] and waits for the
#' render's own checks, the R it runs on and, where the job calls
#' [guard_memory()], the memory its fit needs. Those can only run
#' inside the render. If one fails, the diagnosis is printed here rather than
#' left in a log.
#'
#' @details
#' Use this rather than the Render button or a background job in RStudio for
#' anything long. Those stay tied to your session, and when the session ends the
#' render ends with it. A render started here is detached and carries on. Open a
#' new session, call [job_status()] with the same file, and it tells you
#' where the job has got to. There is no R script to write.
#'
#' A job scaffolded before the setup consolidation has no in-render checks to
#' wait for. `run_job()` says so and names `upgrade_job()`, which adds
#' them. The wait ends early when the render finishes, fails or is cancelled.
#' If the checks have not all reported when `wait` runs out, the render
#' carries on regardless; follow it with [job_status()]. Stop it with
#' [cancel_job()].
#' Not available on Windows, as for [submit_job()].
#'
#' A job with Quarto `params` takes them here, as
#' `quarto render -P` would, with `output_file` naming the report as
#' `--output` would. A run given an `output_file` is its own run, with
#' its own run files, so one job rendered for several parameter values keeps
#' each report and each run apart; give [job_status()] and
#' [cancel_job()] the same `output_file` to follow or stop it.
#' The checks above apply to each run, and Quarto still renders one job at a
#' time in a study.
#'
#' One job renders at a time in a study, so a job checked while another
#' renders is refused on its `study_render` check. With `queue = TRUE` it waits
#' instead: when that check is the only one to fail, `run_job()` looks at the
#' study's render lock every minute until the job holding it ends, then runs
#' every check again and submits. Any other failure is still refused at once,
#' so a missing package is not waited on, and so is a block that will not end
#' by itself: a render on another host that has stopped reporting, a submission
#' there that never started, or a claim a crashed render left behind. The wait
#' stops when the job it waits on turns into one of those, and the refusal
#' says how to clear it. Of several jobs queued in a study, the first to
#' submit when the render ends goes, and the rest wait for it in turn.
#' Two `run_job()` calls on reports in a study submit one at a time: while one
#' holds the study's submit claim, `.hvtiR/run-job-submit.lock`, another waits
#' with `queue = TRUE` and is refused without it. A runner takes no claim. A
#' claim is never taken over. One whose `run_job()` on this node has ended, or
#' one from another node older than ten minutes, is named in the refusal as
#' left behind; another node's process cannot be checked from here, so check
#' that no `run_job()` is submitting in the study before deleting it.
#'
#' Given a runner, `<prefix>.<subject>.<type>.runner.R`, only the checks
#' that apply to a plain R script are run: the R version, the study's packages
#' (the always-needed set, since a runner has no setup chunk to read them from)
#' that the runner is not already running, and that its report is not
#' rendering, since the runner would replace what the report reads. It is then submitted with
#' [submit_job()], and `run_job()` returns at once with its status,
#' since a runner has no in-render checks to wait for. `final`, `params`
#' and `output_file` are refused for a runner.
#'
#' @param path Character(1). The job's `.qmd` file, or a runner's `.runner.R`.
#' @param final Logical(1). Passed to [submit_job()].
#' @param wait Numeric(1), seconds, at least 0. How long to wait for the render's
#'   own checks. `0` submits and returns at once.
#' @param quiet Logical(1). `TRUE` prints nothing: not the checks, the note
#'   for a legacy job, or the lines the wait ends on. A refusal is still an
#'   error, and its message then lists the failed checks and their fixes. Defaults to the family
#'   option `hvti.quiet`; an explicit value wins.
#' @param params,output_file Passed to [render_job()] through
#'   [submit_job()].
#' @param queue Logical(1). `TRUE` waits for another job's render to end
#'   when the study's render lock is the only check that failed, then checks
#'   again and submits. `FALSE`, the default, refuses at once.
#' @return Invisibly, the job's status, as [job_status()] returns it.
#'   It does not name the job, so to wait for the render to end, give
#'   [wait_job()] the same `path` (and `output_file`), not this result.
#'   A job refused by the checks is an error of class
#'   `hvtiRtemplates_run_refused` and returns nothing.
#' @seealso [submit_job()], [job_status()], [wait_job()],
#'   [cancel_job()], [guard_memory()]
#' @examples
#' # Not run by check: it starts a detached Quarto render in a study, which
#' # would outlive the check and leave its process behind.
#' \dontrun{
#' run_job("analyses/nb.boostmtree_fit.lvef.boost.qmd")
#'
#' # Two jobs one after the other: wait on the first by its path, then start
#' # the second, since Quarto renders one job at a time in a study.
#' job <- "analyses/nb.boostmtree_fit.lvef.boost.qmd"
#' run_job(job)
#' if (wait_job(job)$state == "finished") run_job("analyses/nb.boostmtree_pred.lvef.boost.qmd")
#'
#' # Start a job as soon as the render now running in the study ends.
#' run_job("analyses/nb.boostmtree_pred.lvef.boost.qmd", queue = TRUE)
#'
#' # A parameterized job, one report per value: run the second once the first
#' # has finished, since Quarto renders one job at a time in a study.
#' run_job("job.qmd", params = list(fit_m = 1000), output_file = "job.M1000.html")
#' job_status("job.qmd", output_file = "job.M1000.html")
#' }
#' @export
run_job <- function(path, final = FALSE, wait = 300, quiet = isTRUE(getOption("hvti.quiet")), params = NULL, output_file = NULL,
                    queue = FALSE) {
  if (!is.character(path) || length(path) != 1L || is.na(path) || !file.exists(path) || dir.exists(path)) {
    stop("run_job(): `path` must be an existing job file.", call. = FALSE)
  }
  if (.is_runner(path)) .refuse_runner_args("run_job", final, params, output_file)
  if (!.is_runner(path)) .refuse_non_report(path, "run_job")
  .check_params(params, "run_job")
  .check_output_file(output_file, path, "run_job")
  if (!is.numeric(wait) || length(wait) != 1L || is.na(wait) || wait < 0) {
    stop("run_job(): `wait` must be a single number of seconds, 0 or more.", call. = FALSE)
  }
  if (!is.logical(quiet) || length(quiet) != 1L || is.na(quiet)) {
    stop("run_job(): `quiet` must be TRUE or FALSE.", call. = FALSE)
  }
  if (!is.logical(queue) || length(queue) != 1L || is.na(queue)) {
    stop("run_job(): `queue` must be TRUE or FALSE.", call. = FALSE)
  }
  .warn_stale_hvti()
  path <- normalizePath(path, winslash = "/")
  root <- .find_study_root(dirname(path))
  key <- .run_key(path, output_file)
  # The job as the hints name it: from the study root, if that is where this session is, else in full, so the call
  # printed can be pasted into this session.
  rel <- if (identical(.norm_path(getwd()), .norm_path(root))) .study_rel(key, root) else key
  if (!quiet) cat("Checking ", basename(path), if (!is.null(output_file)) paste0(" for ", output_file), "\n", sep = "")
  # A runner is a plain R script: it needs no Quarto, takes no study render lock, records no provenance and has no
  # in-render checks to wait for. Its packages are read from no setup chunk, so the always-needed set is checked.
  runner <- .is_runner(path)
  run_checks <- function() {
    if (runner) {
      list(.check_r_version(root), .check_packages(path, root), .check_run_state(key, root), .check_own_report(path, root))
    } else {
      list(.check_r_version(root), .check_packages(path, root), .check_quarto(root), .check_run_state(key, root),
           .check_study_render(key, root), .check_own_runner(path, root), .check_provenance_hooks(path))
    }
  }
  # Two run_job() calls whose checks pass together would both submit, and one would fail later on Quarto's lock. A
  # report is therefore submitted holding the study's submit claim, after one last look at the study's renders.
  claim <- .run_submit_lock(root)
  held <- FALSE
  on.exit(if (held) unlink(claim, recursive = TRUE), add = TRUE)
  checks <- run_checks()
  # queue = TRUE waits out another job's render, and nothing else: with the lock the only failure, it polls the lock
  # alone, then runs every check again, since the study may have changed while it waited. A block that will not end
  # by itself stops the wait, and the checks run again to report it.
  repeat {
    ok <- .report_checks(checks, quiet)
    if (ok) {
      if (runner) break
      held <- .claim_run_submit(claim, queue)
      if (.check_study_render(key, root)$ok) break
      # Another job was submitted between the checks and the claim: report it, and wait for it or refuse.
      unlink(claim, recursive = TRUE)
      held <- FALSE
      checks <- run_checks()
      next
    }
    if (!queue || !.only_lock_failed(checks)) break
    if (!quiet) cat("  waiting for the render named above to end; the lock is checked every ", .fmt_dur(.queue_poll), "\n", sep = "")
    repeat {
      lock <- .check_study_render(key, root)
      if (lock$ok || !isTRUE(lock$waitable)) break
      .wait_sleep(.queue_poll)
    }
    if (!quiet) cat("Checking ", basename(path), " again\n", sep = "")
    checks <- run_checks()
  }
  if (!ok) {
    # Quiet printed nothing, so the error itself has to say what failed and how to fix it.
    failed <- if (quiet) {
      vapply(Filter(function(ck) !ck$ok, checks), function(ck) paste0("\n  ", ck$message, "\n  fix: ", ck$fix), "")
    }
    .abort("run_job(): refused; fix the checks marked FAIL ", if (quiet) "below" else "above", " and run again.",
           paste(failed, collapse = ""), class = "run_refused")
  }
  if (runner) {
    submit_job(path)
    return(invisible(job_status(path, quiet = TRUE)))
  }
  expected <- .expected_checks(path)
  if (!quiet && !"render_r" %in% expected) {
    cat("  note  this job predates the in-render checks (no .job_setup() call), so the render's R and memory\n",
        "        are not checked inside the render. upgrade_job(\"", basename(path), "\") adds them.\n", sep = "")
  }
  submit_job(path, final = final, params = params, output_file = output_file)
  # The submitted record is written, so a later caller's check sees this job.
  unlink(claim, recursive = TRUE)
  held <- FALSE
  if (wait == 0) return(invisible(job_status(key, quiet = TRUE)))
  .wait_for_checks(key, expected, wait, rel = rel, quiet = quiet)
}
