# A run's identity is a stem beside the job: the job's own, or, for a render given an output_file, the job's stem and
# that whole file name joined by "@", so job.qmd rendered to job.M1000.html keeps job@job.M1000.html.run.yml and the
# rest. It is apart from job.M500.html's and job.M1000.pdf's, and from another job's run to the same output name. A
# job's file name never holds "@" (add_job() writes [A-Za-z0-9_.]), so a key never names a real job. The key is the stem
# as a .qmd path; .run_files() takes it as it takes a job, and the study scan in .jobs_with_run_files() maps
# job@job.M1000.html.run.yml back to it, so a variant run counts as a render in the study.
#
# A runner, <stem>.runner.R, keys as <stem>@runner.qmd, so its files are <stem>@runner.run.yml and the rest, apart from
# its report's <stem>.run.yml. "@" keeps it from naming a real job: <stem>.runner.qmd would be a report whose type is
# runner (ac.death.runner.qmd). Nor can it name an output_file variant, whose file name must carry an extension.
.run_key <- function(path, output_file = NULL) {
  if (.is_runner(path)) return(sub("[.]runner[.]R$", "@runner.qmd", path))
  if (is.null(output_file)) return(path)
  file.path(dirname(path), paste0(sub("[.]qmd$", "", basename(path)), "@", output_file, ".qmd"))
}

.is_runner <- function(path) grepl("[.]runner[.]R$", basename(path))

# A runner's run key, as .run_key() writes it.
.is_runner_key <- function(key) grepl("@runner[.]qmd$", key)

# The file a run key stands for, as a user names it: a runner's key back to its .runner.R.
.run_name <- function(key) sub("@runner[.]qmd$", ".runner.R", key)

# A runner is a plain R script: it has no draft or final render, no parameters and no output file of its own.
.refuse_runner_args <- function(fn, final = FALSE, params = NULL, output_file = NULL) {
  bad <- c(if (!identical(final, FALSE)) "`final`", if (!is.null(params)) "`params`",
           if (!is.null(output_file)) "`output_file`")
  if (length(bad)) {
    stop(fn, "(): ", paste(bad, collapse = ", "), if (length(bad) == 1L) " is" else " are", " for a report; a runner ",
         "is a plain R script, so give it none of them.", call. = FALSE)
  }
  invisible(NULL)
}

# A run file found under `key` must be the run asked for: refuses one whose record names another output_file, or,
# for a run given one, another job, so a status read or a cancel never reports or signals a run other than the one
# named. `job` is the job's file name; a record from before runs recorded their job is judged by its output alone.
.check_run_output <- function(st, output_file, key, fn, job = NULL) {
  one <- function(x) if (is.list(st) && is.character(st[[x]]) && length(st[[x]]) == 1L) st[[x]]
  done <- if (identical(fn, "cancel_job")) "signalled" else "reported"
  recorded <- one("output_file")
  if (!is.null(recorded) && !identical(recorded, output_file)) {
    .abort(fn, "(): the run files for ", basename(key), " record output_file \"", recorded, "\", not ",
           if (is.null(output_file)) "the job's own run" else paste0("\"", output_file, "\""), "; nothing was ", done, ".",
           class = "run_mismatch")
  }
  recorded_job <- one("job")
  if (!is.null(output_file) && !is.null(job) && !is.null(recorded_job) && !identical(recorded_job, job)) {
    .abort(fn, "(): the run files for ", basename(key), " record job ", recorded_job, ", not ", job, "; nothing was ",
           done, ".", class = "run_mismatch")
  }
  invisible(st)
}

# The arguments a printed job_status() or cancel_job() call takes for the run at `key`, shown by `shown`: the job and
# its output_file for a run submit_job() recorded with one, so the call names a file that exists; the path otherwise.
.run_arg <- function(key, shown = key) {
  f <- .run_files(key)$status
  st <- if (file.exists(f)) tryCatch(yaml::read_yaml(f), error = function(e) NULL)
  if (is.list(st) && is.character(st$job) && length(st$job) == 1L && is.character(st$output_file) &&
        length(st$output_file) == 1L) {
    d <- dirname(shown)
    return(paste0(.r_string(if (identical(d, ".")) st$job else file.path(d, st$job)), ", output_file = ",
                  .r_string(st$output_file)))
  }
  .r_string(.run_name(shown))
}

# A path as an R string literal, so a printed call parses whatever quote, backslash or newline the name holds.
.r_string <- function(x) encodeString(x, quote = '"')

# NULL, or one file name with an extension and no directory, whose stem names no other job beside this one.
.check_output_file <- function(output_file, path, fn) {
  if (is.null(output_file)) return(invisible(NULL))
  if (!is.character(output_file) || length(output_file) != 1L || is.na(output_file) || !nzchar(output_file) ||
        grepl("[/\\\\]", output_file) || !nzchar(tools::file_ext(output_file)) ||
        !nzchar(tools::file_path_sans_ext(output_file))) {
    stop(fn, "(): `output_file` must be one file name with an extension and no directory, such as ",
         "\"job.M1000.html\".", call. = FALSE)
  }
  key <- .run_key(path, output_file)
  if (file.exists(key) && !identical(normalizePath(key, winslash = "/"), normalizePath(path, winslash = "/"))) {
    stop(fn, "(): `output_file` \"", output_file, "\" would share its run files with the job ", basename(key),
         " beside it; choose another name.", call. = FALSE)
  }
  invisible(output_file)
}

# NULL, or a named list of single values, which Quarto passes to the job's `params`.
.check_params <- function(params, fn) {
  if (is.null(params)) return(invisible(NULL))
  ok <- is.list(params) && length(params) && !is.null(names(params)) && all(nzchar(names(params))) &&
    !anyNA(names(params)) && !anyDuplicated(names(params)) &&
    all(vapply(params, function(v) (is.character(v) || is.numeric(v) || is.logical(v)) && length(v) == 1L && !is.na(v),
               logical(1)))
  if (!ok) {
    stop(fn, "(): `params` must be a named list of single values, such as list(fit_m = 1000).", call. = FALSE)
  }
  invisible(params)
}

.run_files <- function(path) {
  stem <- sub("[.]qmd$", "", path)
  list(log = paste0(stem, ".run.log"), status = paste0(stem, ".run.yml"), runner = paste0(stem, ".runner"),
       progress = paste0(stem, ".run.progress"), lock = paste0(stem, ".run.lock"))
}

# A pid alone is not an identity: after reuse, any live process answers to it. When the status recorded the process's
# creation time, both must match; an older status without one is judged by the pid alone. NULL when no such process.
.job_handle <- function(pid, created = NULL) {
  if (is.null(pid) || is.na(suppressWarnings(as.integer(pid)))) return(NULL)
  tryCatch({
    h <- ps::ps_handle(as.integer(pid))
    ok <- ps::ps_is_running(h)
    created <- suppressWarnings(as.numeric(created))
    if (ok && length(created) == 1L && !is.na(created)) {
      # 60 s, erring toward "alive": pid reuse means a NEW process, whose creation time differs from a long-running
      # job's by far more than a minute, while Linux derives it from btime in /proc/stat (whole seconds) and clock
      # steps (chrony makestep, VM resume) shift it, so a tight bound could read a live job as vanished and let a
      # duplicate render start.
      ok <- abs(as.numeric(ps::ps_create_time(h)) - created) < 60
    }
    if (isTRUE(ok)) h else NULL
  }, error = function(e) NULL)
}

.pid_alive <- function(pid, created = NULL) !is.null(.job_handle(pid, created))

.write_status <- function(file, ...) {
  tmp <- paste0(file, ".tmp")
  yaml::write_yaml(list(...), tmp)
  if (!file.rename(tmp, file)) stop(".write_status(): could not rename ", tmp, " to ", file, ".", call. = FALSE)
  invisible(file)
}

.stamp <- function(time = Sys.time()) format(time, "%Y-%m-%dT%H:%M:%S%z")

#' Report a background job's state
#'
#' @description
#' Reads the status [submit_job()] keeps beside a job,
#' `<job>.run.yml`. A job whose process was killed never records its
#' end, so a recorded `running` is checked against the process itself.
#' A render also keeps `<job>.run.progress`, read here; a render started
#' without [submit_job()], after the last submitted run or with none, is reported from that file alone.
#' A progress file older than the run the status file records is ignored.
#'
#' The printed summary of a running report gives the time so far, its log and
#' the [cancel_job()] call that stops it. With no progress record, as before the
#' job's setup chunk has run or for a job without one, it gives the chunk
#' knitr last reported in the log instead. A finished report names its output
#' file when that file exists.
#'
#' Given a runner, `<stem>.runner.R`, it reads the runner's own status,
#' `<stem>@runner.run.yml`. A runner keeps no progress file, so the printed
#' line names its log, `<stem>@runner.run.log`, instead.
#'
#' @details
#' A long step writes a line to the render log at most every
#' `getOption("hvtiRtemplates.progress_every", 10)` minutes.
#'
#' A status that does not change between two calls is not a failure: one long
#' fit can hold a job in the same step for hours. On the host that started the
#' job, `running` means the process is alive. From another host it means only
#' that the run is recorded as running, because a process cannot be checked from
#' there, and the summary line says so. A job that crashed there still reads
#' `running`, so ask from a session on that host. A job submitted there and
#' not started within two minutes stays `submitted` for the same reason, and a
#' second copy is refused: one that died there is cleared with
#' `cancel_job(other_host = "abandon")` once that host has been checked.
#'
#' @param path Character(1). The job's `.qmd` file, or a runner's `.runner.R`.
#' @param quiet Logical(1). `FALSE`, the default, prints a one-line summary. The summary is
#'   the function's result rather than an informational message, so the family option `hvti.quiet`
#'   does not silence it.
#' @param output_file Character(1) or `NULL`. The output file name a run was given with
#'   [run_job()]'s `output_file`; its run files are kept under that name. `NULL` reads the
#'   job's own run.
#' @return Invisibly, a list: `state` is one of `"none"`,
#'   `"submitted"`, `"running"`, `"finished"`, `"failed"`,
#'   `"vanished"` or `"cancelled"` (stopped by [cancel_job()]); the other elements are what the status file
#'   recorded (`pid`, `created`, `host`, `started`,
#'   `ended`, `exit_code`, `elapsed_s`, `r_version`,
#'   `reason`), and `log`, the log file's path.
#'   `unchecked`, for a `"submitted"` run past two minutes whose
#'   processes could not be looked at, why: the lookup's error, or the other
#'   host it was submitted on. The run is kept `"submitted"` rather than read
#'   as `"vanished"`, so a second copy is still refused. A submission that died
#'   on another host therefore does not clear itself: check it from a
#'   session on that host, then `cancel_job(other_host = "abandon")` records
#'   it ended.
#'   `progress`, the render's progress record when there is one, with
#'   `eta_s`, the estimated seconds left in the current stage, and
#'   `stale`, `TRUE` when it has not changed for three reporting
#'   intervals and at least 30 minutes. `diagnosis`, for a `failed`
#'   or `vanished` run whose log can be read, a list of `reason`, what
#'   went wrong in plain words, and `fix`, what to do about it; it is
#'   returned when `quiet` is `TRUE` too.
#' @examples
#' job <- file.path(tempdir(), "example.qmd")
#' writeLines("---\ntitle: example\n---", job)
#' job_status(job)
#' unlink(job)
#' @export
job_status <- function(path, quiet = FALSE, output_file = NULL) {
  job <- basename(path)
  job_path <- path
  if (.is_runner(path)) {
    .refuse_runner_args("job_status", output_file = output_file)
    path <- .run_key(path)
  }
  if (!is.null(output_file)) {
    .check_output_file(output_file, path, "job_status")
    path <- .run_key(path, output_file)
  }
  files <- .run_files(path)
  st <- if (file.exists(files$status)) {
    tryCatch(yaml::read_yaml(files$status), error = function(e) NULL)
  } else {
    list(state = "none")
  }
  # Asked by output_file, the record must be that output's. Asked by path alone, as the study scan asks for every run
  # it finds, the key already names the run.
  if (!is.null(output_file)) .check_run_output(st, output_file, path, "job_status", job)
  if (is.null(st) || !is.list(st) || !is.character(st$state) || length(st$state) != 1L) {
    stop("job_status(): the status file ", files$status, " cannot be read or records no state.", call. = FALSE)
  }
  known <- c("none", "submitted", "running", "finished", "failed", "vanished", "cancelled")
  if (!st$state %in% known) {
    stop("job_status(): the status file ", files$status, " records an unexpected state \"", st$state, "\".", call. = FALSE)
  }
  prog <- .progress_read(files$progress)
  # Progress is advisory: whatever its file holds, it must not stop the report of the job's state.
  unreadable <- list(error = paste0("cannot read ", files$progress, "; progress not shown"))
  # A progress file left by an earlier run is not this run's: compare it with the run the status file records.
  vs_run <- if (!identical(st$state, "none") && is.list(prog) && is.null(prog$error)) {
    tryCatch(.progress_vs_run(prog, st), error = function(e) "current")
  } else {
    "current"
  }
  if (identical(vs_run, "older")) prog <- NULL
  from_progress <- (identical(st$state, "none") || identical(vs_run, "newer")) && is.list(prog) && is.null(prog$error)
  if (from_progress) {
    st <- tryCatch(.state_from_progress(prog), error = function(e) {
      prog <<- unreadable
      st
    })
  }
  never_started <- FALSE
  other_host <- NULL
  if (identical(st$state, "running")) {
    host <- st$host
    if (is.character(host) && length(host) == 1L && !is.na(host) && !identical(host, Sys.info()[["nodename"]])) {
      other_host <- host  # sessions can land on different hosts; a pid can only be checked on its own
    } else if (!.pid_alive(st$pid, st$created)) {
      st$state <- "vanished"
    }
  }
  if (identical(st$state, "submitted")) {
    at <- as.POSIXct(st$submitted, format = "%Y-%m-%dT%H:%M:%S%z")
    # Two minutes without "running" is read as never started, unless the run's marker is on a live process here: a
    # slow .Rprofile or renv start on a loaded share can take longer, and reading it as vanished would let a second
    # copy be submitted. Another host's processes cannot be looked for from this one, so there the window decides.
    if (is.na(at) || difftime(Sys.time(), at, units = "secs") > 120) {
      alive <- .submitted_alive(st)
      if (is.na(alive)) {
        # Unknown is kept submitted, so a second copy is still refused.
        st$unchecked <- attr(alive, "error")
      } else if (!alive) {
        st$state <- "vanished"
        never_started <- TRUE
      }
    }
  }
  st$log <- files$log
  st$progress <- tryCatch(.progress_view(prog), error = function(e) unreadable)
  # The diagnosis is advisory and read from a log that may be anything; it must not stop the report.
  if (st$state %in% c("failed", "vanished") && !never_started && file.exists(files$log)) {
    st$diagnosis <- tryCatch(.diagnose_failure(readLines(files$log, warn = FALSE), st, job_path), error = function(e) NULL)
  }
  if (!isTRUE(quiet)) {
    detail <- switch(st$state,
                     running = if (is.null(other_host)) {
                       # A runner writes no progress file, so its log is the only way to follow it.
                       sprintf(" (process %s, since %s%s)%s", st$pid, st$started, .so_far(st$started),
                               if (.is_runner(.run_name(path))) paste0("; see ", files$log) else "")
                     } else {
                       sprintf(" (process %s, since %s, on host %s, so it cannot be checked from here)",
                               st$pid, st$started, other_host)
                     },
                     finished = sprintf(" in %s s%s", st$elapsed_s,
                                        if (is.numeric(st$elapsed_s) && st$elapsed_s >= 60) {
                                          paste0(" (", .fmt_dur(st$elapsed_s), ")")
                                        } else {
                                          ""
                                        }),
                     failed = if (is.null(st$reason)) {
                       sprintf(" with exit code %s; see %s", st$exit_code, files$log)
                     } else {
                       sprintf(": %s; see %s", st$reason, files$log)
                     },
                     cancelled = sprintf(" at %s%s", st$ended, if (is.null(st$reason)) "" else paste0(": ", st$reason)),
                     submitted = if (!is.null(st$unchecked)) {
                       paste0(sprintf(paste0(": no 'running' within 120 s, and its processes could not be looked at (%s), ",
                                             "so it is kept submitted and a second copy is refused; see %s"),
                                      st$unchecked, files$log),
                              if (.on_other_host(st)) {
                                sprintf(paste0(". A submission that died on %s no longer clears itself: check it from a ",
                                               "session there, then cancel_job(other_host = \"abandon\") records it ended"),
                                        st$host)
                              })
                     } else {
                       ""
                     },
                     vanished = if (never_started) {
                       sprintf(": never started: no 'running' within 120 s; see %s%s", files$log,
                               if (!file.exists(files$log) || file.size(files$log) == 0L) " (log missing or empty)" else "")
                     } else {
                       sprintf(": the process is gone without recording an end; see %s", files$log)
                     },
                     "")
    cat(basename(.run_name(path)), ": ", st$state, detail, "\n", sep = "")
    if (is.numeric(st$mem_peak_gib) && is.numeric(st$mem_limit_gib)) {
      cat(sprintf("  memory: %.1f of %.1f GiB (peak)\n", st$mem_peak_gib, st$mem_limit_gib))
    } else if (identical(st$state, "running") && .num1(st$progress$mem_gib)) {
      # While it runs, the use at the render's last progress write; the limit when that write could read it.
      cat(if (.num1(st$progress$mem_limit_gib)) {
        sprintf("  memory: %.1f of %.1f GiB (now)\n", st$progress$mem_gib, st$progress$mem_limit_gib)
      } else {
        sprintf("  memory: %.1f GiB in use\n", st$progress$mem_gib)
      })
    }
    if (!is.null(st$diagnosis)) {
      cat("  why: ", st$diagnosis$reason, "\n", sep = "")
      if (nzchar(st$diagnosis$fix)) cat("  fix: ", st$diagnosis$fix, "\n", sep = "")
    }
    lines <- tryCatch(.progress_lines(st$progress, st$state), error = function(e) paste0("  progress: ", unreadable$error))
    if (length(lines)) cat(lines, sep = "\n")
    # A running report with no progress record yet, or one whose job never writes it: say where it is from the log,
    # where to read more, and how to stop it.
    if (identical(st$state, "running") && is.null(other_host) && !.is_runner(.run_name(path))) {
      if (is.null(st$progress)) {
        ch <- tryCatch(.log_chunk(files$log), error = function(e) NULL)
        cat(if (is.null(ch)) {
          "  chunk   none reported in the log yet\n"
        } else {
          paste0("  chunk   ", ch$at, if (!is.null(ch$label)) paste0(" [", ch$label, "]"), "\n")
        })
      }
      arg <- .run_arg(path, job_path)
      cat("  log     ", files$log, "\n", "  stop    hvtiRtemplates::cancel_job(", arg, ")\n", sep = "")
    }
    if (identical(st$state, "finished") && !.is_runner(.run_name(path))) {
      out <- if (is.character(st$output_file)) st$output_file else sub("[.]qmd$", ".html", basename(job_path))
      report <- file.path(dirname(job_path), out)
      if (file.exists(report)) cat("  report  ", report, "\n", sep = "")
    }
  }
  invisible(st)
}

# Wrapped so tests can wait without sleeping.
.wait_sleep <- function(seconds) Sys.sleep(seconds)

#' Wait for a background job to end
#'
#' @description
#' Blocks until a job [submit_job()] started has ended, then prints the
#' summary [job_status()] prints and returns its list. It reads the job's
#' `<job>.run.yml` every `poll` seconds, as [job_status()] does, so a run
#' whose process is gone without recording an end is reported `vanished`
#' rather than waited on.
#'
#' @details
#' A run ends when its state is `finished`, `failed`, `vanished` or
#' `cancelled`; while it is `submitted` or `running` the wait goes on. A run
#' recorded `running` on another host cannot be checked for a live process
#' from this one, so the wait there ends only when that run records its end.
#'
#' @param path Character(1). The job's `.qmd` file, or a runner's `.runner.R`: the
#'   same `path` given to [run_job()] or [submit_job()], not the status they return.
#' @param poll Numeric(1). Seconds between reads of the status file.
#' @param timeout Numeric(1). Seconds to wait before stopping with an error
#'   naming the log file. `Inf`, the default, waits for as long as the run
#'   takes.
#' @param quiet Logical(1). `FALSE`, the default, prints the summary
#'   [job_status()] prints once the run has ended.
#' @param output_file Character(1) or `NULL`. The output file name a run was given with
#'   [submit_job()]'s `output_file`; its run files are kept under that name. `NULL` waits for
#'   the job's own run.
#' @return Invisibly, the run's status once it has ended, as [job_status()]
#'   returns it. Its `state` is `"finished"` when the render succeeded.
#' @examples
#' # Not run by check: it waits on a detached Quarto render in a study, which
#' # would outlive the check and leave its process behind.
#' \dontrun{
#' submit_job("analyses/nb.boostmtree_fit.lvef.boost.qmd")
#' wait_job("analyses/nb.boostmtree_fit.lvef.boost.qmd")
#' }
#' @export
wait_job <- function(path, poll = 15, timeout = Inf, quiet = FALSE, output_file = NULL) {
  if (is.list(path) && !is.null(path$state)) {
    stop("wait_job(): `path` is a job's status, as run_job() and submit_job() return it, which does not name the ",
         "job. Give wait_job() the job's path instead, the one given to run_job().", call. = FALSE)
  }
  if (!is.character(path) || length(path) != 1L || is.na(path) || !file.exists(path) || dir.exists(path)) {
    stop("wait_job(): `path` must be an existing job file.", call. = FALSE)
  }
  if (!is.numeric(poll) || length(poll) != 1L || is.na(poll) || !is.finite(poll) || poll <= 0) {
    stop("wait_job(): `poll` must be a positive number of seconds.", call. = FALSE)
  }
  if (!is.numeric(timeout) || length(timeout) != 1L || is.na(timeout) || timeout < 0) {
    stop("wait_job(): `timeout` must be a number of seconds, 0 or more, or Inf.", call. = FALSE)
  }
  if (.is_runner(path)) .refuse_runner_args("wait_job", output_file = output_file)
  .check_output_file(output_file, path, "wait_job")
  run <- if (is.null(output_file)) basename(path) else paste0(basename(path), " to ", output_file)
  start <- .now()
  repeat {
    st <- job_status(path, quiet = TRUE, output_file = output_file)
    if (identical(st$state, "none")) {
      stop("wait_job(): no run of ", run, " was ever submitted, so there is nothing to wait for; ",
           "start one with submit_job().", call. = FALSE)
    }
    if (!st$state %in% c("submitted", "running")) return(invisible(job_status(path, quiet = quiet, output_file = output_file)))
    left <- timeout - as.numeric(difftime(.now(), start, units = "secs"))
    if (left <= 0) {
      .abort("wait_job(): ", run, " is still ", st$state, " after ", .fmt_dur(timeout), "; see ", st$log,
             ". It goes on in the background: wait again, or stop it with cancel_job().", class = "wait_timeout")
    }
    .wait_sleep(min(poll, left))
  }
}

.is_windows <- function() .Platform$OS.type == "windows"

# ", 12m so far" from a recorded start, or nothing when it cannot be read.
.so_far <- function(started) {
  at <- if (is.character(started) && length(started) == 1L) .parse_stamp(started) else NA
  if (is.na(at)) return("")
  paste0(", ", .fmt_dur(as.numeric(difftime(.now(), at, units = "secs"))), " so far")
}

# The runner is a separate Rscript process, so it uses only yaml and base R. Its status writes are atomic
# (write to .tmp, rename) because job_status() may read while it writes.
.runner_lines <- function(path, status, final, render_call, extra = list()) {
  c(sprintf("path <- %s", deparse(path)),
    sprintf("status <- %s", deparse(status)),
    sprintf("final <- %s", deparse(final)),
    "put <- function(x) {",
    "  tmp <- paste0(status, '.tmp'); yaml::write_yaml(x, tmp)",
    "  if (!file.rename(tmp, status)) stop('could not rename ', tmp, ' to ', status)",
    "  invisible(status)",
    "}",
    "started <- Sys.time()",
    # The creation time lets job_status() tell this process from a later one that reuses the pid. Recording nothing is
    # safe: job_status() then falls back to the pid alone.
    paste0("created <- tryCatch(list(created = sprintf('%.6f', as.numeric(ps::ps_create_time(ps::ps_handle())))), ",
           "error = function(e) list())"),
    "stamp <- function(t) format(t, '%Y-%m-%dT%H:%M:%S%z')",
    paste0("base <- c(list(pid = Sys.getpid()), created, list(marker = Sys.getenv('HVTI_JOB_MARKER'), ",
           "host = Sys.info()[['nodename']], ",
           "r_version = as.character(getRversion()), started = stamp(started)))"),
    # A run given an output_file records its job and output, so a printed job_status() call can name them.
    if (length(extra)) sprintf("base <- c(base, %s)", paste(deparse(extra), collapse = " ")),
    "put(c(list(state = 'running'), base))",
    sprintf("ok <- tryCatch({ %s; TRUE }, error = function(e) { message('Error: ', conditionMessage(e)); FALSE })",
            render_call),
    "ended <- Sys.time()",
    # Telemetry is advisory: any failure in reading or converting it yields list(), never an error that
    # would skip the terminal put() and leave a finished run looking vanished.
    "mem <- tryCatch(hvtiRtemplates:::.run_memory_fields(), error = function(e) list())",
    paste0("put(c(list(state = if (ok) 'finished' else 'failed', exit_code = if (ok) 0L else 1L), base, ",
           "list(ended = stamp(ended), elapsed_s = round(as.numeric(difftime(ended, started, units = 'secs')))), mem))"),
    "quit(save = 'no', status = if (ok) 0L else 1L)")
}

# mkdir is atomic: of two callers that reach this point together, one creates the directory and the other is refused,
# so a caller's status check and the submit or cancel that follows it cannot interleave with another's. The caller
# releases the claim.
.claim_run <- function(path, files, fn) {
  if (!dir.create(files$lock, showWarnings = FALSE)) {
    if (!dir.exists(files$lock)) stop(fn, "(): cannot create ", files$lock, ".", call. = FALSE)
    age <- difftime(Sys.time(), file.info(files$lock)$mtime, units = "secs")
    .abort(fn, "(): ", basename(path), " is being submitted or cancelled by another call (", files$lock, " exists, ",
           if (is.na(age)) "age unknown" else sprintf("%.0f s old", age), "). ",
           "If no submit or cancel is in progress, a crashed one left it behind: delete that directory and try again.",
           class = "run_claimed")
  }
  invisible(files$lock)
}

# Whether a submitted run is still starting: its marker, written into the submitted record, is on a live process on
# this host. A record with no marker, from before submit_job() wrote one, is not looked for.
# NA when the processes could not be looked at: a sandbox refusing to list them, or a run recorded on another host,
# whose processes cannot be seen from this one. That proves nothing about the run, so it must not read as a dead one,
# or a slow start there would be submitted twice. Why is kept as the "error" attribute.
.submitted_alive <- function(st) {
  host <- st$host
  here <- !(is.character(host) && length(host) == 1L && !is.na(host) && !identical(host, Sys.info()[["nodename"]]))
  if (!here) return(structure(NA, error = sprintf("recorded on host %s, whose processes cannot be looked at from here", host)))
  if (!.is_marker(st$marker)) return(FALSE)
  found <- tryCatch(ps::ps_find_tree(st$marker), error = function(e) e)
  if (inherits(found, "error")) return(structure(NA, error = conditionMessage(found)))
  length(found) > 0L
}

# Wrapped so tests can capture the command; wait = FALSE appends the "&" itself.
.launch <- function(cmd) system(cmd, wait = FALSE)

# `guard`, a check run once the claims are held, refuses the submit when it fails. A report and its runner share the
# runner's claim: a runner's submit holds it as its own, and a report's submit takes it too (`partner`), so neither can
# check the other and record itself while the other does the same.
.submit_job <- function(path, final, render_call, root, output_file = NULL, partner = NULL, guard = NULL) {
  key <- .run_key(path, output_file)
  extra <- if (!is.null(output_file)) list(job = basename(path), output_file = output_file) else list()
  files <- .run_files(key)
  .claim_run(key, files, "submit_job")
  on.exit(unlink(files$lock, recursive = TRUE), add = TRUE)
  if (!is.null(partner)) {
    pf <- .run_files(partner)
    .claim_run(.run_name(partner), pf, "submit_job")
    on.exit(unlink(pf$lock, recursive = TRUE), add = TRUE)
  }
  # "submitted" too: the gap before the runner records "running" must not let a second copy start.
  now <- job_status(key, quiet = TRUE)
  if (now$state %in% c("submitted", "running")) {
    # job_status() reads <job>.run.progress as well as <job>.run.yml, so deleting the status file alone still refuses.
    hint <- if (identical(now$state, "running") && is.character(now$host) && !identical(now$host, Sys.info()[["nodename"]])) {
      paste0(" It is recorded on host ", now$host, ": stop it with cancel_job() in a session there. If that host is ",
             "gone, confirm the job is not running there, then delete both ", files$status, " and ", files$progress,
             " and submit again.")
    } else {
      " Stop it with cancel_job() first."
    }
    .abort("submit_job(): ", basename(key), " is already running; see job_status().", hint, class = "job_running")
  }
  if (!is.null(guard)) {
    ck <- guard()
    if (!ck$ok) .abort("submit_job(): ", ck$message, " ", ck$fix, class = "run_refused")
  }
  rscript <- file.path(R.home("bin"), "Rscript")
  if (file.access(rscript, 1L) != 0L) stop("submit_job(): cannot execute ", rscript, ".", call. = FALSE)
  if (!suppressWarnings(file.create(files$log))) stop("submit_job(): cannot write the log file ", files$log, ".", call. = FALSE)
  writeLines(.runner_lines(path, files$status, final, render_call, extra), files$runner)
  # The last run's progress is not this one's; job_status() would report it until the render writes its own.
  unlink(files$progress)
  # Every process the render starts inherits the marker, including those processx moves into a session of its own
  # (Quarto, knitr) and those a dead parent orphans, so cancel_job() finds them all by it. ps::ps_find_tree() reads
  # it as PS<id>_<epoch>, matching only processes created after <epoch>. Built without the RNG, which is the study's.
  now <- Sys.time()
  marker <- sprintf("PSHVTI%d%s_%d", Sys.getpid(), format(now, "%H%M%OS6"), as.integer(now))
  marker <- gsub("[^A-Za-z0-9_]", "", marker)
  # The marker and host go into the submitted record, so job_status() can tell a slow start from a dead one.
  do.call(.write_status, c(list(files$status, state = "submitted", submitted = .stamp(), marker = marker,
                                host = Sys.info()[["nodename"]]), extra))
  setsid <- if (nzchar(Sys.which("setsid"))) "setsid " else ""
  # HVTI_RUN_R names the R that submitted the job; .job_setup() stops the render if Quarto's knitr runs on another.
  # HVTI_RUN_R_VERSION gives its version, so the refusal can name both Rs by version as well as by path.
  cmd <- sprintf(paste0("cd %s && %s=YES HVTI_JOB_MARKER=%s HVTI_RUN_R=%s HVTI_RUN_R_VERSION=%s && ",
                        "export %s HVTI_JOB_MARKER HVTI_RUN_R HVTI_RUN_R_VERSION && ",
                        "exec %snohup %s %s > %s 2>&1 < /dev/null"),
                 shQuote(root), marker, marker, shQuote(.r_home()), shQuote(as.character(.session_r())), marker, setsid,
                 shQuote(rscript), shQuote(files$runner), shQuote(files$log))
  .launch(cmd)
  arg <- .run_arg(key, path)
  .hvti_inform("submit_job(): ", basename(.run_name(key)), " is running in the background. Check on it with\n",
               "  hvtiRtemplates::job_status(", arg, ")\n",
               "Its log is ", files$log, ". Stop it with hvtiRtemplates::cancel_job(", arg, ").")
  invisible(job_status(key, quiet = TRUE))
}

# Where a render is, read from knitr's progress lines in its log: "7/23 [fit]" from knitr 1.43 on, and the older
# "|....|  30% [fit]" bar. For a run with no progress record, which a job without .job_setup() never writes and any
# job lacks until its setup chunk runs. Only the log's last 64 KB is read. NULL when none is found.
.log_chunk <- function(log) {
  size <- file.size(log)
  if (is.na(size) || size == 0) return(NULL)
  con <- file(log, "rb")
  on.exit(close(con))
  if (size > 65536) seek(con, size - 65536)
  text <- rawToChar(readBin(con, "raw", 65536))
  # Quarto colors the block even into a file, and the first progress line starts with the escape.
  lines <- trimws(gsub("\033\\[[0-9;]*m", "", strsplit(text, "[\r\n]+")[[1]]))
  hit <- rev(grep("^([0-9]+/[0-9]+|[|].*[0-9]+%)( \\[.*\\])?$", lines, value = TRUE))
  if (!length(hit)) return(NULL)
  m <- regmatches(hit[1], regexec("([0-9]+)/([0-9]+)|([0-9]+)%", hit[1]))[[1]]
  label <- regmatches(hit[1], regexec("\\[(.*)\\]$", hit[1]))[[1]][2]
  list(at = if (nzchar(m[2])) paste0(m[2], "/", m[3]) else paste0(m[4], "%"), label = if (is.na(label)) NULL else label)
}

#' Render a job in the background, detached from the session
#'
#' @description
#' Starts [render_job()] on the job in a separate process that
#' outlives the R session, the way `nohup` from a terminal does, and
#' returns at once. Use it for a job whose fit runs for hours: a Workbench
#' session that times out takes a console run with it.
#'
#' @details
#' The process runs the `Rscript` of the R that called
#' `submit_job()`, from the study root, so the study's `renv` and
#' `.Renviron` apply. It writes `<job>.run.log` (everything the render
#' prints) and `<job>.run.yml` (its state) beside the job; read the state
#' with [job_status()]. A job already running is not started twice: a
#' `<job>.run.lock` directory is taken while a submit is in progress, and a
#' submit that crashed can leave it behind, in which case delete it to try again.
#' Stop a submitted job with [cancel_job()].
#' Not available on Windows, which cannot detach a process this way.
#'
#' With `output_file`, the run files are named for the job and that whole
#' file name, extension included, so `job.qmd` rendered to
#' `job.M1000.html` keeps `job@job.M1000.html.run.log`,
#' `job@job.M1000.html.run.yml` and the rest beside the job. Another job
#' given the same name is another run, and the same job rendered to another
#' name is another run: both can be submitted, and each is followed and stopped
#' by giving [job_status()] or [cancel_job()] the same
#' `output_file`. Quarto still renders one job at a time in a study.
#'
#' Given a runner, `<prefix>.<subject>.<type>.runner.R`, it runs the
#' runner instead of a render: a child `Rscript` of the R that called
#' `submit_job()`, started from the study root, as the terminal command in
#' the runner's header does. The run is recorded `finished` when the runner
#' exits with status 0 and `failed` otherwise, in `<stem>@runner.run.yml`
#' with its output in `<stem>@runner.run.log`, apart from its report's run
#' files. `final`, `params` and `output_file` are for a report and are
#' refused for a runner. A runner takes no Quarto lock, so other reports in
#' the study render while it runs; its own report, which reads what it saves,
#' is refused by [render_job()], `submit_job()` and [run_job()] while the
#' runner is submitted or running. The other way round, a runner is refused
#' while its report, or an `output_file` render of it, is submitted or
#' running. The two submits share the runner's `.run.lock`, so a runner and
#' its report started at the same moment cannot both pass that check.
#'
#' Once started, it says how to follow the job: the [job_status()] call, the
#' log file and the [cancel_job()] call. `options(hvti.quiet = TRUE)` silences
#' that message.
#'
#' @param path Character(1). The job's `.qmd` file, or a runner's `.runner.R`.
#' @param final Logical(1). Passed to [render_job()].
#' @param params,output_file Passed to [render_job()].
#' @return Invisibly, the job's status, as [job_status()] returns it.
#' @examples
#' # Not run by check: it starts a detached Quarto render in a study, which
#' # would outlive the check and leave its process behind.
#' \dontrun{
#' submit_job("analyses/nb.boostmtree_fit.lvef.boost.qmd")
#' }
#' @export
submit_job <- function(path, final = FALSE, params = NULL, output_file = NULL) {
  if (!is.character(path) || length(path) != 1L || is.na(path) || !file.exists(path) || dir.exists(path)) {
    stop("submit_job(): `path` must be an existing job file.", call. = FALSE)
  }
  if (.is_runner(path)) {
    .refuse_runner_args("submit_job", final, params, output_file)
    if (.is_windows()) {
      stop("submit_job(): Windows cannot detach a process from the session; run the runner from a terminal instead.",
           call. = FALSE)
    }
    path <- normalizePath(path, winslash = "/")
    root <- .find_study_root(dirname(path))
    # A child Rscript of the submitting R, as the terminal command runs it: a fresh top level with its own quit() and
    # commandArgs(), started from the study root so the study's .Rprofile applies. It inherits HVTI_JOB_MARKER, so
    # cancel_job() finds it with the wrapper. Its output goes to the wrapper's, which is the run's log.
    rscript <- file.path(R.home("bin"), "Rscript")
    call <- sprintf(paste0("code <- system2(%s, %s); ",
                           "if (!identical(code, 0L)) stop('the runner exited with status ', code)"),
                    deparse(rscript), deparse(shQuote(path)))
    return(.submit_job(path, FALSE, call, root, guard = function() .check_own_report(path, root)))
  }
  .refuse_non_report(path, "submit_job")
  if (!is.logical(final) || length(final) != 1L || is.na(final)) {
    stop("submit_job(): `final` must be TRUE or FALSE.", call. = FALSE)
  }
  .check_params(params, "submit_job")
  .check_output_file(output_file, path, "submit_job")
  if (.is_windows()) {
    stop("submit_job(): Windows cannot detach a process from the session; render from a terminal instead.",
         call. = FALSE)
  }
  path <- normalizePath(path, winslash = "/")
  root <- .find_study_root(dirname(path))
  .require_provenance_hooks(path, "submit_job")
  # Only the arguments given are written, so a plain submit's runner reads as it always has. niceNames keeps the
  # parameters' names, and digits17 keeps a numeric parameter exact through the runner's source.
  dp <- c("keepNA", "keepInteger", "niceNames", "showAttributes", "digits17")
  extra <- c(if (!is.null(params)) sprintf(", params = %s", paste(deparse(params, control = dp), collapse = " ")),
             if (!is.null(output_file)) sprintf(", output_file = %s", deparse(output_file)))
  runner <- .run_key(sub("[.]qmd$", ".runner.R", path))
  .submit_job(path, final, sprintf("hvtiRtemplates::render_job(path, final = %s%s)", deparse(final),
                                   paste(extra, collapse = "")), root, output_file,
              partner = if (file.exists(.run_name(runner))) runner, guard = function() .check_own_runner(path, root))
}

# The job's processes: the runner and its descendants, through a handle that refuses a reused pid, and every process
# carrying the run's marker, which reaches the render that processx starts in a session of its own and any orphan.
.job_procs <- function(h, marker) {
  procs <- if (is.null(h)) list() else c(list(h), tryCatch(ps::ps_children(h, recursive = TRUE), error = function(e) list()))
  if (.is_marker(marker)) {
    found <- tryCatch(ps::ps_find_tree(marker), error = function(e) e)
    if (inherits(found, "error")) {
      # With no recorded process the marker is the only way to the run, so a failed lookup is not an empty one.
      if (is.null(h)) stop(structure(class = c("marker_lookup_failed", "error", "condition"),
                                     list(message = conditionMessage(found), call = NULL)))
      found <- list()
    }
    procs <- c(procs, found)
  }
  procs[!duplicated(vapply(procs, ps::ps_pid, 0L))]
}

.running <- function(p) isTRUE(tryCatch(ps::ps_is_running(p), error = function(e) FALSE))

.is_marker <- function(marker) is.character(marker) && length(marker) == 1L && grepl("^PS[A-Za-z0-9]+_[0-9]+$", marker)

# job_status() allows a minute of creation-time drift, so as not to read a live job as gone; signalling must not.
# The recorded process is the run's only if it carries the run's marker or, for a run recorded without one, if its
# creation time matches to the second. A live process without the marker took the pid, and is not the job's.
.cancel_handle <- function(st, fn = "cancel_job") {
  h <- .job_handle(st$pid, st$created)
  if (is.null(h)) return(NULL)
  ambiguous <- function(why) {
    .abort(fn, "(): process ", st$pid, " may not be the job's, ", why, ". Check it by hand and stop it if it is the ",
           "render; cancel_job() then records the end.", class = "run_refused")
  }
  if (.is_marker(st$marker)) {
    env <- tryCatch(unclass(ps::ps_environ(h)), error = function(e) NULL)
    if (is.null(env)) ambiguous("for its environment cannot be read to look for the run's marker")
    return(if (isTRUE(env[st$marker] == "YES")) h else NULL)
  }
  drift <- abs(as.numeric(ps::ps_create_time(h)) - as.numeric(st$created))
  if (!isTRUE(drift < 1)) ambiguous(sprintf("for it began %.0f s from the recorded start", drift))
  h
}

# SIGTERM, `grace` seconds to finish, then SIGKILL and 5 more. Every check scans afresh, and a process that appears
# meanwhile (a child started from a SIGTERM handler, say) is signalled when found, so the job is stopped only once a
# fresh scan finds nothing. Returns the pids still running, none on success.
.stop_procs <- function(discover, grace) {
  key <- function(l) vapply(l, function(p) paste(ps::ps_pid(p), tryCatch(ps::ps_create_time(p), error = function(e) "")), "")
  run <- new.env()
  run$live <- list()
  run$sig <- ps::signals()$SIGTERM
  scan <- function() {
    found <- Filter(.running, c(run$live, discover()))
    found <- found[!duplicated(key(found))]
    for (p in found[!key(found) %in% key(run$live)]) try(ps::ps_send_signal(p, run$sig), silent = TRUE)
    run$live <- found
    !length(found)
  }
  gone_within <- function(secs) {
    end <- Sys.time() + secs
    repeat {
      if (scan()) return(TRUE)
      if (Sys.time() >= end) return(FALSE)
      Sys.sleep(0.25)
    }
  }
  if (!gone_within(grace)) {
    run$sig <- ps::signals()$SIGKILL
    for (p in run$live) try(ps::ps_send_signal(p, run$sig), silent = TRUE)
    gone_within(5)
  }
  vapply(run$live, ps::ps_pid, 0L)
}

#' Stop a background job
#'
#' @description
#' Stops a job [submit_job()] started, and records the end the
#' killed process could not: `<job>.run.yml` then reads
#' `cancelled`, and `<job>.run.progress` is removed, so
#' [job_status()] stops reporting the run and the job can be
#' submitted again.
#'
#' @details
#' The render and every process it started are sent `SIGTERM`, given
#' `grace` seconds to exit, then sent `SIGKILL`. They are found by
#' a marker [submit_job()] puts in the render's environment, which
#' reaches processes Quarto starts in sessions of their own, and by descent
#' from the recorded process, which is signalled only while it is still the
#' one the status file records: it must carry the run's marker or, recorded
#' without one, match its creation time to the second, so a pid since reused
#' by another process is left alone, and an identity in doubt is refused. The
#' job is scanned afresh until no process of it remains, so one started while
#' it shuts down is stopped too. A run recorded without a creation
#' time, such as a render started without [submit_job()], is
#' refused rather than signalled by its pid alone.
#'
#' A process can only be checked and signalled on the host it runs on, so a
#' job recorded running or submitted on another host is refused, naming the
#' host to cancel it from, unless `other_host = "abandon"`: then nothing is signalled, and
#' the run is recorded `cancelled`, with a reason saying so, and its
#' progress file removed. Use it only once that host's session is gone and the
#' job is confirmed not running there, for a render left running there is not
#' stopped and would go on writing the job's output. A job whose process is already gone without recording its end is
#' recorded `failed`, with that as its reason, once any of its render
#' still running has been stopped. A job that has finished,
#' failed or never run is left as it is. A submit or cancel in progress holds
#' `<job>.run.lock`, as [submit_job()] describes, and a cancel
#' is refused while it is held.
#' Not available on Windows.
#'
#' @param path Character(1). The job's `.qmd` file, or a runner's `.runner.R`,
#'   whose child `Rscript` is stopped with the rest of its run.
#' @param grace Numeric(1). Seconds to wait after `SIGTERM` before
#'   `SIGKILL`.
#' @param other_host Character(1). For a job recorded running or submitted on
#'   another host, `"refuse"` (the default) stops with an error naming that
#'   host, and `"abandon"` records the run `cancelled` without signalling
#'   anything. Ignored for a job on this host.
#' @param quiet Logical(1). `FALSE` prints the job's state afterwards,
#'   as [job_status()] does. Defaults to the family option `hvti.quiet`; an
#'   explicit value wins.
#' @param output_file Character(1) or `NULL`. The output file name a run was given with
#'   [run_job()]'s `output_file`; its run files are kept under that name. `NULL` cancels the
#'   job's own run.
#' @return Invisibly, the job's status afterwards, as [job_status()]
#'   returns it.
#' @examples
#' job <- file.path(tempdir(), "example.qmd")
#' writeLines("---\ntitle: example\n---", job)
#' if (.Platform$OS.type != "windows") cancel_job(job)
#' unlink(job)
#' @export
cancel_job <- function(path, grace = 30, other_host = c("refuse", "abandon"), quiet = isTRUE(getOption("hvti.quiet")),
                       output_file = NULL) {
  if (!is.character(path) || length(path) != 1L || is.na(path) || !file.exists(path) || dir.exists(path)) {
    stop("cancel_job(): `path` must be an existing job file.", call. = FALSE)
  }
  if (!is.numeric(grace) || length(grace) != 1L || is.na(grace) || grace < 0) {
    stop("cancel_job(): `grace` must be a number of seconds, 0 or more.", call. = FALSE)
  }
  other_host <- match.arg(other_host)
  if (.is_runner(path)) .refuse_runner_args("cancel_job", output_file = output_file)
  .check_output_file(output_file, path, "cancel_job")
  if (.is_windows()) stop("cancel_job(): not available on Windows, where submit_job() is not either.", call. = FALSE)
  job <- basename(path)
  # From here `path` names the run: the job itself, or the job and its output_file.
  path <- .run_key(normalizePath(path, winslash = "/"), output_file)
  files <- .run_files(path)
  .claim_run(path, files, "cancel_job")
  on.exit(unlink(files$lock, recursive = TRUE), add = TRUE)
  st <- job_status(path, quiet = TRUE)
  # Before anything is signalled: the run found is the one asked for.
  .check_run_output(st, output_file, path, "cancel_job", job)
  here <- Sys.info()[["nodename"]]
  # A submission recorded on another host is as far out of reach as a run there: its processes cannot be looked for.
  elsewhere <- st$state %in% c("running", "submitted") && is.character(st$host) && !identical(st$host, here)
  if (elsewhere && identical(other_host, "refuse")) {
    .abort("cancel_job(): ", basename(path), " is recorded ", st$state, " on host ", st$host, ", and a process can only be ",
           "checked and signalled on its own host: run cancel_job() in an R session on ", st$host, ". If that session ",
           "is gone and the job is not running there, cancel_job(other_host = \"abandon\") records it ended from here.",
           class = "run_refused")
  }
  # A submission still starting is found by its marker, so a runner that hangs before it records itself, in a slow
  # .Rprofile or renv start, can still be stopped: job_status() reads it submitted for as long as the marker lives.
  alive <- if (identical(st$state, "submitted") && !elsewhere) .submitted_alive(st) else FALSE
  if (is.na(alive)) {
    .abort("cancel_job(): ", basename(path), " was submitted, and the processes on this host could not be looked at (",
           attr(alive, "error"), "), so whether it is still starting is unknown. Nothing was signalled. Cancel it from ",
           "an R session that can list processes, or, once you have checked by hand that it is not running, delete ",
           files$status, ".", class = "run_refused")
  }
  starting <- identical(st$state, "submitted") && alive
  if (identical(st$state, "submitted") && !starting && !elsewhere) {
    .abort("cancel_job(): ", basename(path), " was submitted and no process carrying its marker can be found here yet; ",
           "cancel it again once job_status() reads running, or once it reads vanished, which an unstarted submission ",
           "does after two minutes.", class = "run_refused")
  }
  # Without a creation time the recorded pid cannot be told from a later process that reuses it. A render started
  # without submit_job() records none in its progress file.
  if (identical(st$state, "running") && !elsewhere && is.null(st$created)) {
    .abort("cancel_job(): ", basename(path), " records process ", st$pid, " with no creation time, so it cannot be told ",
           "from a later process that took the pid. Check that process by hand and stop it if it is the render; ",
           "cancel_job() then records the end.", class = "run_refused")
  }
  record <- function(..., from = st) {
    run <- from[intersect(c("pid", "created", "marker", "host", "r_version", "started", "job", "output_file"), names(from))]
    do.call(.write_status, c(list(files$status), list(...), run, list(ended = .stamp())))
  }
  if (elsewhere) {
    record(state = "cancelled", reason = sprintf("abandoned from %s, nothing signalled: the user confirmed %s's session is gone",
                                                 here, st$host))
    unlink(files$progress)
    return(invisible(job_status(path, quiet = quiet)))
  }
  if (st$state %in% c("running", "vanished") || starting) {
    # A vanished runner can leave its render running: the marker still finds it.
    h <- if (starting) NULL else .cancel_handle(st)
    left <- tryCatch(.stop_procs(function() .job_procs(h, st$marker), grace), marker_lookup_failed = function(e) {
      .abort("cancel_job(): the processes carrying ", basename(path), "'s marker could not be looked at (",
             conditionMessage(e), "), so whether it is still running is unknown. Nothing was recorded; check by hand, ",
             "or run cancel_job() again.", class = "cancel_incomplete")
    })
    if (length(left)) {
      .abort("cancel_job(): process(es) ", paste(left, collapse = ", "), " of ", basename(path), " did not exit after ",
             "SIGKILL; nothing was recorded.", class = "cancel_incomplete")
    }
  }
  if (identical(st$state, "running")) {
    # The render may have ended on its own while it was being stopped, and then its own record stands.
    now <- tryCatch(yaml::read_yaml(files$status), error = function(e) NULL)
    if (!(is.list(now) && identical(now$started, st$started) && isTRUE(now$state %in% c("finished", "failed")))) {
      record(state = "cancelled")
    }
    unlink(files$progress)
  } else if (starting) {
    # The runner may have ended while it was being stopped, and then its own record stands. One that recorded itself
    # running was stopped like the rest, so it is cancelled, under the process it recorded.
    now <- tryCatch(yaml::read_yaml(files$status), error = function(e) NULL)
    same <- is.list(now) && identical(now$marker, st$marker)
    if (!(same && isTRUE(now$state %in% c("finished", "failed", "cancelled")))) {
      if (same && identical(now$state, "running")) {
        record(state = "cancelled", from = now)
      } else {
        record(state = "cancelled", reason = "it had not started")
      }
    }
    unlink(files$progress)
  } else if (identical(st$state, "vanished")) {
    record(state = "failed",
           reason = if (is.null(st$pid)) "it never started" else "its process ended without recording an end")
    unlink(files$progress)
  }
  invisible(job_status(path, quiet = quiet))
}
