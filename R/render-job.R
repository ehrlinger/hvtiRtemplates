# render_job(), submit_job() and run_job() render a report. Quarto also renders a .R script, so without this a
# runner given to render_job() ran its hours-long screen as an untested render. submit_job() and run_job() take a
# runner by a route of their own before they reach this. Called right after each one's existence check, before
# anything that needs a study, Quarto or POSIX.
.refuse_non_report <- function(path, fn) {
  if (grepl("[.]qmd$", path)) return(invisible(path))
  name <- basename(path)
  if (grepl("[.]runner[.]R$", name)) {
    # Absolute, because the command runs from the study root, not from where the caller is. Quoted for sh, so a
    # folder with a space in its name stays one argument.
    path <- normalizePath(path, winslash = "/")
    log <- shQuote(sub("[.]R$", ".log", path), type = "sh")
    stop(fn, "(): '", name, "' is a runner, which runs for hours as a plain R script; ", fn, "() renders a ",
         "report's .qmd. Start the runner in the background, detached from the session, with\n",
         "  hvtiRtemplates::submit_job(\"", path, "\")\n",
         "follow it with job_status() and stop it with cancel_job(). Without the package, start it from a terminal on ",
         "the server, in the study root, with the R the study's library was built for:\n",
         "  nohup env -u R_HOME /opt/R/<version>/bin/Rscript ", shQuote(path, type = "sh"), " > ", log, " 2>&1 &\n",
         "The templates README, \"Run a runner from a terminal on the server\", explains both. Render the ",
         "report with ", fn, "() once the runner has finished.", call. = FALSE)
  }
  stop(fn, "(): `path` must be a report's .qmd file; '", name, "' is not.", call. = FALSE)
}

#' Render a job
#'
#' @description
#' Renders a job from its own directory. By default the render is a draft:
#' open `EDIT:` markers appear in the report's DRAFT banner. With
#' `final = TRUE` an unfinished job stops instead, as the render of an
#' accepted result should.
#'
#' @details
#' `final = TRUE` sets `HVTI_TEMPLATE_STRICT` to `1` for this
#' render only and restores its previous value afterwards, including after an
#' error. The job's own edit guard decides whether it is finished; this
#' function does not search for markers itself, so it cannot disagree with a
#' render started from the editor or from Quarto.
#'
#' Quarto starts its own R to run the job's chunks, and by default it takes
#' whichever R comes first on the `PATH`, which on a server with several
#' versions installed need not be the R that called this function. A study
#' whose `renv` library belongs to the calling R then fails to find its
#' packages. So the render sets `QUARTO_R` to this R's `bin`
#' directory, `R.home("bin")`, and restores it afterwards. A
#' non-empty `QUARTO_R` that is already set is left alone, and Quarto
#' honors it with a Quarto CLI of 1.8.13 or later. With an older CLI the
#' quarto package itself sets `QUARTO_R` to the calling R for every
#' render, so a value set by the user does not reach Quarto there.
#'
#' Jobs scaffolded by [add_job()] capture their data provenance while
#' executing and embed it in the completed HTML. The same project hooks used by
#' the Render button and bare Quarto commands then publish a same-stem
#' `.provenance.json` sidecar beside the actual output. A failed execution
#' that leaves the prior HTML untouched also leaves its sidecar in place. If
#' publication fails after an output changes, the hooks expose a prior sidecar
#' only when its recorded output hash still matches. Otherwise they withhold the
#' sidecar and retain its recovery backup with a warning.
#'
#' Render a job rather than running its chunks in the console: a render starts
#' in a clean session, so the report comes from this job alone. A console run,
#' chunk by chunk or with Run All, still gets through every chunk but the last.
#' That chunk records provenance, which needs a render, so a console run stops
#' there with an error of class `hvtiRtemplates_not_rendered` that says to
#' render the job. Everything computed above it is still in the session.
#'
#' Quarto's bundled Deno runtime can crash as it starts, on macOS at least,
#' before it has read the job. The quarto package then reports something
#' unrelated: "Could not evaluate cli \code{\{\}} expression:
#' `QUARTO_DENO`". A render that fails that way stops with an error of
#' class `hvtiRtemplates_quarto_crashed` that says Quarto crashed, not the
#' job, and that rendering again usually works. The original error is kept as
#' its parent.
#'
#' On a network share Quarto can fail after every chunk has run, unable to
#' remove the job's `_files/execute-results` folder ("Directory not empty
#' (os error 39)"), because it deletes a file there before the share has let go
#' of it. A job in a Quarto project, as every study is, renders with Quarto
#' writing that folder: it holds the run's results only for the moment Quarto
#' copies them to the project's freezer. So before Quarto starts, the folder is
#' made a symbolic link to a temporary folder on local disk, and Quarto writes,
#' reads and removes it there; the share sees only the link, which Quarto
#' removes. Execution is not frozen: every chunk runs as before, and the job's
#' caches stay beside it. A real folder an earlier render left there is cleared
#' first when it holds nothing or only `.nfs` entries: an empty one is removed,
#' and one of `.nfs` entries is settled as before a rerun (below). A folder
#' holding anything else is left alone, and so is everything while another
#' render in the study is running. A render that stops with
#' the link still there removes it only holding the study's render lock, so it
#' never removes one another render is writing through. On Windows, or where the
#' link cannot be made, the render goes ahead without it.
#'
#' A render that still fails with that error is rendered again. The error is read
#' from Quarto's own message or from what the render added to the job's run log.
#' When the quarto package fails while reporting Quarto's error, so that no
#' message can be read, a real folder this render wrote that holds nothing or only
#' `.nfs` entries counts as the same error. Only that failure does: any other
#' error that hides its cause is passed on as it is. A render is tried up to three times
#' in all, with messages saying so; each rerun runs every chunk again,
#' which for a long fit means that much more time. Before a rerun it waits up to a
#' minute for the share to let go of the folder's `.nfs` entries, the files it
#' deleted while something still held them. If they outlast the wait and are all
#' the folder holds, the folder is moved beside the job as
#' `<job>.execute-results.stale-<time>`, so the rerun does not meet them; delete it
#' once nothing holds them. The folder is checked and moved holding the study's
#' render lock, so no other render can start meanwhile; while another render holds
#' it, the folder is left in place. Nothing is deleted, and a folder holding anything
#' else is left in place. Any other failure is passed through unchanged. A third such
#' failure stops with an error of class `hvtiRtemplates_execute_results_stuck`,
#' whose message gives the commands to find what holds the folder and to delete it.
#' Rendering from the RStudio Render button does not go through `render_job()` and
#' is not retried.
#'
#' The job's report is copied to local disk before the render. If the render
#' fails and the report is gone, the copy is put back with its own time, and a
#' message says that it predates the run. A new report, or one the failed
#' render left in place, is never touched.
#'
#' One job renders at a time in a study. A render started while another is
#' still running in the same study stops with a message naming the running
#' Quarto process; render again once it finishes. A lock left by a render that
#' crashed on this node is taken over automatically. A process on another node
#' cannot be checked from here, so a running render touches a heartbeat file in
#' the lock from its own node, and a lock whose heartbeat has stopped for ten
#' minutes is taken over too. Three leftovers are never taken over by age, and
#' stop the render with the directory to delete: a lock from a render too old to
#' keep a heartbeat, a `.takeover` directory left by a render that stopped while
#' taking over a dead one, and a lock with no owner file. Delete it once no render
#' is running in the study, on any node. The lock is the study's, so a renamed
#' copy of the job meets the same one.
#'
#' A runner, `<prefix>.<subject>.<type>.runner.R`, is refused: it is a plain R
#' script, so start it with [submit_job()] instead. A report whose runner is
#' submitted or running is refused too, naming the runner, because the report
#' reads what the runner saves.
#'
#' @param path Character. Path to a job `.qmd` file.
#' @param final Logical. `TRUE` for the accepted result. A final render reads registered data
#'   only: a job whose data, or whose upstream hand-off, came from an unregistered build stops and
#'   names `hvtiRutilities::update_manifest()`.
#' @param quiet Logical. Passed to `quarto::quarto_render()`. Defaults to the
#'   family option `hvti.quiet`, so `options(hvti.quiet = TRUE)` quiets
#'   every render; an explicit value wins.
#' @param params A named list of single values, or `NULL`. The job's Quarto
#'   `params`, as `quarto render -P name:value` sets them; passed to
#'   `quarto::quarto_render()` as `execute_params`.
#' @param output_file Character(1) or `NULL`. The report's file name, as
#'   `quarto render --output` sets it: a name with an extension and no
#'   directory, written beside the job. Give each set of `params` its own,
#'   so one report does not overwrite another. The run's progress file is named
#'   for it too.
#'
#' @return `path`, invisibly.
#'
#' @seealso [open_job()]
#' @examples
#' \donttest{
#' if (requireNamespace("quarto", quietly = TRUE) && quarto::quarto_available()) {
#'   root <- file.path(tempdir(), "render-job-example")
#'   invisible(hvtiRutilities::study_setup(root, "Example", 1L, renv = FALSE))
#'   d <- data.frame(ccfid = 1:6, dead = c(0, 1, 0, 1, 0, 0),
#'                   iv_dead = c(1.2, 0.4, 3.1, 2.2, 0.8, 4.5))
#'   utils::write.csv(d, file.path(hvtiRutilities::study_dir("datasets", root), "built.csv"),
#'                    row.names = FALSE)
#'   invisible(hvtiRutilities::register_data(root = root, file = "built.csv"))
#'   job <- add_job("dc.gfup", subject = "dead", type = "hz", root = root)
#'
#'   # A draft: the new job still holds EDIT: markers, so the report carries a
#'   # DRAFT banner listing them, and renders all the same.
#'   render_job(job, quiet = TRUE)
#'   print(file.exists(sub("[.]qmd$", ".html", job)))
#'
#'   # A final render is the accepted result, so it stops while any of the
#'   # job's open markers remains. This many:
#'   print(sum(grepl("EDIT:", readLines(job), fixed = TRUE)))
#'   try(render_job(job, final = TRUE, quiet = TRUE))
#'   unlink(root, recursive = TRUE)
#' }
#' }
#' @export
render_job <- function(path, final = FALSE, quiet = isTRUE(getOption("hvti.quiet")), params = NULL, output_file = NULL) {
  if (!is.character(path) || length(path) != 1L || is.na(path) || !file.exists(path) || dir.exists(path)) {
    stop("render_job(): `path` must be an existing job file.", call. = FALSE)
  }
  .refuse_non_report(path, "render_job")
  if (!is.logical(final) || length(final) != 1L || is.na(final)) {
    stop("render_job(): `final` must be TRUE or FALSE.", call. = FALSE)
  }
  .check_params(params, "render_job")
  .check_output_file(output_file, path, "render_job")
  if (!requireNamespace("quarto", quietly = TRUE)) {
    stop("render_job(): the quarto package is required; install.packages(\"quarto\").", call. = FALSE)
  }
  path <- normalizePath(path, winslash = "/")
  # The root only names the runner in the refusal, so a job outside a study is not stopped for lacking one here.
  .refuse_own_runner(path, tryCatch(.find_study_root(dirname(path)), error = function(e) dirname(path)), "render_job")
  .require_provenance_hooks(path, "render_job")
  if (final) {
    old <- Sys.getenv("HVTI_TEMPLATE_STRICT", unset = NA)
    on.exit(if (is.na(old)) Sys.unsetenv("HVTI_TEMPLATE_STRICT") else Sys.setenv(HVTI_TEMPLATE_STRICT = old),
            add = TRUE)
    Sys.setenv(HVTI_TEMPLATE_STRICT = "1")
  }
  old_r <- Sys.getenv("QUARTO_R", unset = NA)
  if (is.na(old_r) || !nzchar(old_r)) {
    on.exit(if (is.na(old_r)) Sys.unsetenv("QUARTO_R") else Sys.setenv(QUARTO_R = old_r), add = TRUE)
    Sys.setenv(QUARTO_R = R.home("bin"))
  }
  # The render's own R writes <stem>.run.progress, and learns the stem from this: set for an output_file, and unset
  # otherwise, so a value inherited from a parent render cannot send this one's progress to another run's file.
  old_out <- Sys.getenv("HVTI_OUTPUT_FILE", unset = NA)
  on.exit(if (is.na(old_out)) Sys.unsetenv("HVTI_OUTPUT_FILE") else Sys.setenv(HVTI_OUTPUT_FILE = old_out), add = TRUE)
  if (is.null(output_file)) Sys.unsetenv("HVTI_OUTPUT_FILE") else Sys.setenv(HVTI_OUTPUT_FILE = output_file)
  log <- .run_files(.run_key(path, output_file))$log
  render <- function() {
    quarto::quarto_render(path, execute_dir = dirname(path), quiet = quiet, execute_params = params,
                          output_file = output_file)
  }
  project <- .job_quarto_project(dirname(path))
  attempt <- function() {
    from <- .file_size(log)
    local <- .local_execute_results(.execute_results_dir(path), project)
    started <- Sys.time()
    on.exit(.drop_local_execute_results(local, project), add = TRUE)
    tryCatch(render(), error = function(e) {
      if (.quarto_crashed(e)) {
        .abort("render_job(): Quarto crashed before rendering ", basename(path), "; the job itself did not fail.\n",
               "Its Deno runtime was killed by a signal, most often a crash as it starts. Render the job again.\n",
               # Base R prints no parent, so Quarto's own account goes into the message.
               "Quarto said: ", conditionMessage(e),
               class = "quarto_crashed", parent = e)
      }
      if (.execute_results_race(e, log, from, .execute_results_dir(path), since = started)) {
        .abort("Quarto could not remove execute-results.", class = "execute_results_race", parent = e)
      }
      if (.cli_hid_quarto_error(e)) {
        where <- if (.file_size(log) > from) paste0("in the run log, ", log) else "above"
        # A chunk's error ends in knitr's "Quitting from" line; a failure after the chunks ran, in Quarto's freezer
        # step say, has none, so the line is offered only as what to look for.
        .abort("render_job(): ", basename(path), " stopped with an error. Quarto printed it ", where,
               "; if a chunk failed, the line \"Quitting from\" names it.\n",
               "The quarto package could not repeat it here: cli failed while formatting it ",
               "(Internal error in `cli::ansi_strwrap()`), a cli fault that colored text beside a progress bar sets off.\n",
               "Quarto said: ", conditionMessage(e),
               class = "quarto_error_unformatted", parent = e)
      }
      stop(e)
    })
  }
  results <- .execute_results_dir(path)
  report <- file.path(dirname(path), output_file %||% paste0(tools::file_path_sans_ext(basename(path)), ".html"))
  kept <- .keep_report(report)
  done <- FALSE
  on.exit(.restore_report(kept, report, done), add = TRUE)
  tries <- 1L
  stale <- character()
  repeat {
    raced <- tryCatch({
      attempt()
      NULL
    }, hvtiRtemplates_execute_results_race = function(e) e)
    if (is.null(raced)) break
    if (tries >= .race_attempts) {
      files <- dirname(results)
      .abort("render_job(): Quarto could not remove ", results, " (Directory not empty) in each of ", tries,
             " renders; the job itself did not fail.\n",
             "Something on the share still holds a file there. Find it, then delete the folder and render the job again:\n",
             "  lsof +D ", shQuote(files), "\n",
             "  rm -rf ", shQuote(files), "\n",
             if (length(stale)) paste0("Delete the folders moved aside before each rerun the same way: ",
                                       paste(stale, collapse = ", "), "\n"),
             "Quarto said: ", conditionMessage(raced$parent),
             class = "execute_results_stuck", parent = raced$parent)
    }
    .hvti_inform("render_job(): every chunk ran, then Quarto could not remove ", results,
                 " (Directory not empty): the network share had not yet let go of a file it had just written.")
    settled <- .settle_execute_results(results)
    stale <- c(stale, attr(settled, "aside"))
    tries <- tries + 1L
    .hvti_inform("render_job(): ", settled, " Rendering again, attempt ", tries, " of ", .race_attempts, ".")
  }
  done <- TRUE
  invisible(path)
}

# The race below cannot be waited out on the lri share: Quarto writes execute-results/, copies it to the freezer and
# removes it within one render, and there that remove failed on every attempt (#662). No project option skips the step
# short of turning execution off: Quarto runs it whenever the engine can freeze and execution is enabled. So, in a
# project render, the folder is made a symbolic link to a folder on local disk before Quarto starts. Quarto writes and
# reads the results through the link, and removes the link itself: a recursive remove does not follow a symbolic link
# (checked against Quarto 1.6.42's freeze.ts and fs.ts, and by rendering). The share then sees only a link made and
# unlinked, and a link is never held open, so nothing is left to race. Nothing else in the job moves: its chunks, its
# caches and the study root it finds from its own path stay on the share.
#
# Who removes the link is decided under the study's render lock (#663 review). The lock is taken in Quarto's pre-render
# hook, after the link is placed, so two renders of one job on this node can both start before either holds it: the
# second finds the first's link and uses it, and whichever loses the lock stops at once. Had the loser removed the link
# and its folder as it stopped, it would have done so under the winner, which writes its results through them. So no
# render places a link while a live render holds the lock, a render that finds a link that resolves takes a share in
# it, and a render that ends with the link still there removes it, and its folder, only once it holds the lock itself.
# If another render holds the lock, both are left to that render: its Quarto removes the link, and its own clean-up
# the folder. The folder is made beside this session's temporary folder, not in it, so it outlives this session.
#
# Placed only where nothing is in the way. A real folder an earlier render left is cleared first when it is empty or
# holds only .nfs entries (.clear_stale_execute_results()); one holding anything else is left alone. A dangling link
# is a killed session's on this node, or a live render's on another, whose local folder this node cannot see; it is
# replaced only while no live render holds the study's render lock. Not on Windows, where a link needs a privilege. If
# the link cannot be made, as on a share that refuses symbolic links, the render goes ahead as before. Returns what to
# clean up, or NULL.
.local_execute_results <- function(results, project) {
  if (is.null(project) || .Platform$OS.type == "windows") return(NULL)
  if (.study_render_running(project)) return(NULL)
  .clear_stale_execute_results(results, project)
  if (.is_symlink(results)) {
    if (dir.exists(results)) return(list(link = results, target = Sys.readlink(results), files = NULL))
    unlink(results)
  } else if (file.exists(results)) {
    return(NULL)
  }
  files <- dirname(results)
  made <- !dir.exists(files)
  if (made && !dir.create(files, showWarnings = FALSE)) return(NULL)
  target <- tempfile("hvti-execute-results-", tmpdir = dirname(tempdir()))
  local <- list(link = results, target = target, files = if (made) files)
  if (dir.create(target) && suppressWarnings(file.symlink(target, results))) return(local)
  unlink(target, recursive = TRUE)
  if (made) unlink(files, recursive = TRUE)
  NULL
}

# Quarto removes the link once the results are in the freezer, and the folder is then this render's to remove. A link
# still pointing at the folder is a render that stopped before that, or one another render is using: it is removed
# only holding the study's render lock, and otherwise left with its folder to the render that holds it. unlink()
# without `recursive` removes a link, not what it points to.
.drop_local_execute_results <- function(local, project) {
  if (is.null(local)) return(invisible(NULL))
  if (identical(Sys.readlink(local$link), local$target)) {
    me <- .provenance_self_owner()
    locked <- tryCatch(.acquire_provenance_lock(project, owner = me), error = function(e) NULL)
    # NULL: another render holds the lock. FALSE: this process already does, and that hold is not this call's.
    if (is.null(locked)) return(invisible(NULL))
    if (isTRUE(locked)) on.exit(.release_settled_lock(project, me, "the execute-results link was removed"), add = TRUE)
    unlink(local$link)
  }
  unlink(local$target, recursive = TRUE)
  if (!is.null(local$files) && dir.exists(local$files) &&
        !length(list.files(local$files, all.files = TRUE, no.. = TRUE))) {
    unlink(local$files, recursive = TRUE)
  }
  invisible(NULL)
}

# A real folder an earlier render left, one that failed or rendered outside render_job(), would keep the link from being
# placed for this job on every render after it, each meeting the race again (aaolca, 2026-12-07). Cleared only when it
# holds nothing a render could want: no entries, or only .nfs entries, which are files already deleted. Those are left
# to .settle_execute_results(), which waits for the share and moves the folder aside holding the study's render lock;
# an empty folder is removed holding the lock too, so no render starts between the look and the remove. A folder
# holding anything else, or one met while another render holds the lock, is left as it is.
.clear_stale_execute_results <- function(results, project) {
  entries <- function() list.files(results, all.files = TRUE, no.. = TRUE)
  if (.is_symlink(results) || !dir.exists(results) || !all(startsWith(entries(), ".nfs"))) return(invisible(NULL))
  if (length(entries())) {
    .hvti_inform("render_job(): an earlier render left ", results, " behind, holding files already deleted. ",
                 .settle_execute_results(results, project))
  }
  if (!dir.exists(results) || length(entries())) return(invisible(NULL))
  me <- .provenance_self_owner()
  locked <- tryCatch(.acquire_provenance_lock(project, owner = me), error = function(e) NULL)
  if (!isTRUE(locked)) return(invisible(NULL))
  on.exit(.release_settled_lock(project, me, "an empty execute-results folder was removed"), add = TRUE)
  if (!length(entries())) unlink(results, recursive = TRUE)
  invisible(NULL)
}

# Sys.readlink() returns "" for a file that is not a link and NA for one that is not there.
.is_symlink <- function(path) {
  target <- Sys.readlink(path)
  !is.na(target) && nzchar(target)
}

.study_render_running <- function(project) {
  lock <- .provenance_lock_path(project)
  owner <- .read_provenance_owner(file.path(lock, "owner.json"))
  !is.null(owner) && .provenance_lock_held(owner, lock)
}

# A render that fails can leave the job without the report it had (#662), and with it the only record of the last run
# that worked. So the report is copied to local disk before the render, and put back only if the render failed and
# the report is gone: a new report, or the old one still in place, is never touched. The copy keeps its time, and the
# message says it predates this run, so it is not read as a result of current data. Put back byte for byte, it still
# matches the hash its provenance sidecar records.
.keep_report <- function(report) {
  if (!file.exists(report)) return(NULL)
  kept <- tempfile("report-", fileext = paste0(".", tools::file_ext(report)))
  if (file.copy(report, kept, copy.date = TRUE)) kept
}

.restore_report <- function(kept, report, done) {
  if (is.null(kept)) return(invisible(NULL))
  on.exit(unlink(kept), add = TRUE)
  if (done || file.exists(report)) return(invisible(NULL))
  if (file.copy(kept, report, copy.date = TRUE)) {
    .hvti_inform("render_job(): the render failed and had removed ", report, ", so the previous report was put back. ",
                 "It is from ", format(file.mtime(report), "%Y-%m-%d %H:%M"), ", before this run, and does not show ",
                 "what this run computed.")
  } else {
    warning("render_job(): the render failed and had removed ", report, ", and the previous report could not be put ",
            "back from ", kept, ".", call. = FALSE)
    on.exit()
  }
  invisible(NULL)
}

# In a project render Quarto writes <stem>_files/execute-results/, copies it to the freezer and deletes it at once.
# On the NFS study share the delete can come before the share lets go of the new file, which leaves a hidden .nfs*
# entry and fails the render with "Directory not empty (os error 39)" after every chunk has run. Only that error, on
# that folder, is the race: the folder alone is not evidence, since a failure earlier in Quarto's freezer step (a
# read-only _freeze/, a full disk) leaves it too, and nothing here deletes it, since another render of the job may
# own it. Quarto's stderr is kept on the processx error in the condition chain, unless cli fails while wrapping it,
# as it did on lri, so the lines this attempt added to the run log are read as well.
.execute_results_dir <- function(path) {
  file.path(dirname(path), paste0(tools::file_path_sans_ext(basename(path)), "_files"), "execute-results")
}

# TRUE when `text` holds Quarto's own refusal to remove `expected`: the "remove '<path>'" form Quarto prints, naming
# this job's folder. Two substrings are not enough: another document's folder, or a job's own error that happens to
# mention both words, would rerun the whole job and be reported as this race.
.is_execute_results_race <- function(text, expected) {
  text <- unlist(strsplit(text, "\n", fixed = TRUE))
  m <- regmatches(text, regexec("ERROR: Directory not empty \\(os error 39\\): remove '([^']+)'", text))
  removed <- vapply(m, function(x) if (length(x) == 2L) x[2L] else NA_character_, character(1L))
  # The folder may be gone by now, and normalizePath() leaves a missing path's symlinked parents unresolved, so resolve
  # the job's directory, which exists, and compare the two names below it as written.
  key <- function(p) {
    c(normalizePath(dirname(dirname(p)), winslash = "/", mustWork = FALSE), basename(dirname(p)), basename(p))
  }
  same <- function(a) identical(key(a), key(expected))
  any(vapply(removed[!is.na(removed)], same, logical(1L)))
}

.execute_results_race <- function(e, log, from, expected, since = NULL) {
  quarto_said <- FALSE
  quarto_wrapped <- FALSE
  cli_failed <- FALSE
  while (!is.null(e)) {
    text <- c(if (is.character(e$stderr)) e$stderr, tryCatch(conditionMessage(e), error = function(x) ""))
    if (.is_execute_results_race(text, expected)) return(TRUE)
    # The two links quarto 1.5.1 leaves when cli fails while wrapping Quarto's stderr: its own message, and cli's
    # internal error as that message's parent.
    if (any(grepl("Error running quarto CLI from R", text, fixed = TRUE))) quarto_wrapped <- TRUE
    if (any(grepl("Internal error in `?cli::ansi_strwrap\\(\\)", text))) cli_failed <- TRUE
    # Quarto's stderr, or a message carrying a line of Quarto's own "ERROR: " form, is an error that can be read.
    if (is.character(e$stderr) && any(nzchar(e$stderr)) ||
          any(grepl("^ERROR: ", unlist(strsplit(text, "\n", fixed = TRUE))))) {
      quarto_said <- TRUE
    }
    e <- e$parent
  }
  size <- .file_size(log)
  if (size > from) {
    con <- file(log, "rb")
    on.exit(close(con))
    seek(con, from)
    added <- strsplit(rawToChar(readBin(con, "raw", size - from)), "\n")[[1L]]
    last <- utils::tail(grep("^ERROR: ", gsub("\033\\[[0-9;]*m", "", added), value = TRUE, useBytes = TRUE), 1L)
    if (length(last) == 1L) return(.is_execute_results_race(last, expected))
  }
  # A render in the foreground writes no run log, so when cli's failure took Quarto's stderr from the chain (aaolca,
  # 2026-12-07) nothing above can read the error. Only then is the folder the evidence, judged narrowly: a real folder
  # this attempt wrote, holding nothing or only .nfs entries. Quarto deletes the results before it removes the folder,
  # so that is what the race leaves; a failure earlier in the freezer step leaves the results in it, and a folder
  # untouched since the attempt began is an earlier render's. A readable Quarto error that is not the race is never
  # overridden, and neither is any other error that hides its cause: a permission error beside an empty folder this
  # render made would otherwise rerun every chunk and be reported as the race.
  !quarto_said && quarto_wrapped && cli_failed && !is.null(since) && .execute_results_left_by_race(expected, since)
}

# TRUE for the chain quarto 1.5.1 leaves when cli fails while wrapping Quarto's stderr: quarto's own "Error running
# quarto CLI from R." over cli's internal error. cli raises it on a line holding both ANSI color and a space, a carriage
# return and a space, as a knitr progress bar beside a colored error writes (lri, 2026-12-11). Raised as it is, it reads
# as a fault in render_job() and names neither the job's error nor where it went.
.cli_hid_quarto_error <- function(e) {
  quarto_wrapped <- FALSE
  cli_failed <- FALSE
  while (!is.null(e)) {
    text <- tryCatch(conditionMessage(e), error = function(x) "")
    if (any(grepl("Error running quarto CLI from R", text, fixed = TRUE))) quarto_wrapped <- TRUE
    if (any(grepl("Internal error in `?cli::ansi_strwrap\\(\\)", text))) cli_failed <- TRUE
    e <- e$parent
  }
  quarto_wrapped && cli_failed
}

.execute_results_left_by_race <- function(dir, since) {
  if (.is_symlink(dir) || !dir.exists(dir)) return(FALSE)
  # Two seconds of slack for a share's coarse or skewed file times.
  if (!isTRUE(file.mtime(dir) >= since - 2)) return(FALSE)
  all(startsWith(list.files(dir, all.files = TRUE, no.. = TRUE), ".nfs"))
}

# Renders in all, the first included. Each rerun runs every chunk again, so the bound is small.
.race_attempts <- 3L

# Seconds to wait, in turn, for the share to let go of the folder before a rerun: a minute in all. Functions, not
# constants, so a test can replace the clock.
.race_waits <- function() c(1, 2, 4, 8, 15, 30)
.race_sleep <- function(seconds) Sys.sleep(seconds)

# A file deleted on NFS while something still holds it open stays in its folder as .nfs<id> until that lets go, and
# while it is there the folder cannot be removed. A rerun into the same folder fails the same way (#625: three of
# three on lri), so before one, wait for those entries to go. If they outlast the wait, move the folder aside, beside
# the job rather than inside <stem>_files, which Quarto may try to remove as a whole. It is moved only when .nfs
# entries are all it holds: those are files already deleted, so no render's output is in it, and a folder holding
# anything else is left where it is, since another render of the job may own it. Nothing is deleted. The listing and
# the move are made holding the study's render lock, which every Quarto render in the study holds from its pre-render
# hook to its post-render hook, so no render can start between them; the failed attempt's own lock, left by a Quarto
# process that has exited, is taken over as any dead render's is. The lock is released before the rerun, whose own
# hook must claim it. If another render holds it, the folder is left in place. A job outside a Quarto project has no
# lock, and no render could share one. Returns a sentence saying what was done, with the moved folder as attribute "aside"
# when there is one.
.settle_execute_results <- function(dir, root = .job_quarto_project(dirname(dirname(dir)))) {
  entries <- function() list.files(dir, all.files = TRUE, no.. = TRUE)
  held <- function() any(startsWith(entries(), ".nfs"))
  waited <- 0
  for (s in .race_waits()) {
    if (!held()) break
    .race_sleep(s)
    waited <- waited + s
  }
  if (!held()) {
    return(if (waited > 0) sprintf("The share let go of it after %g s.", waited) else "Nothing there is held open now.")
  }
  still <- sprintf("Files there were still held open after %g s", waited)
  if (!is.null(root)) {
    # Held by this R process, not by its parent as a render's is: should the session die holding it, the parent may
    # live on, and the lock must then read as dead here and, by its heartbeat stopping, on other hosts. TRUE only when
    # this call took the lock; FALSE means this process already holds it, and that hold is not this call's to release.
    me <- .provenance_self_owner()
    locked <- tryCatch(.acquire_provenance_lock(root, owner = me), error = function(e) e)
    if (!isTRUE(locked)) {
      # The refusal's first sentence names the holder; the rest tells someone starting a render what to do.
      why <- if (inherits(locked, "error")) sub("\\. .*$", ".", conditionMessage(locked)) else
        "This R process already holds it."
      return(paste0(still, ", and the study's render lock could not be taken, so the folder was left in place. ", why))
    }
    on.exit(.release_settled_lock(root, me), add = TRUE)
  }
  if (!all(startsWith(entries(), ".nfs"))) {
    return(paste0(still, ", and it holds other files too, so it was left in place."))
  }
  job_dir <- dirname(dirname(dir))
  aside <- file.path(job_dir, paste0(sub("_files$", "", basename(dirname(dir))), ".execute-results.stale-",
                                     format(Sys.time(), "%Y%m%d-%H%M%OS3")))
  if (!file.rename(dir, aside)) {
    return(paste0(still, ", and the folder could not be moved aside."))
  }
  structure(paste0(still, ", so the folder, which holds only those deleted files, was moved to ", aside,
                   ". Delete it once `lsof +D` on it shows nothing holds them."), aside = aside)
}

# A lock this R process took and could not release is owned by a live process, the session, so every render of the
# study, the rerun that follows this included, would be refused until the session exits. Say so, and name the folder.
.release_settled_lock <- function(root, me, while_doing = "the execute-results folder was moved") {
  # A release that fails, as a write into the takeover sentinel can on a share, leaves the lock held all the same.
  tryCatch(.release_provenance_lock(root, me), error = function(e) NULL)
  lock <- .provenance_lock_path(root)
  if (!identical(.read_provenance_owner(file.path(lock, "owner.json")), me)) return(invisible(NULL))
  warning("render_job(): the study's render lock, taken while ", while_doing, ", could not be ",
          "released, and this R session holds it until it exits. If ", .provenance_takeover_path(lock),
          " exists, a render on this or another host may be taking the lock over, or a failed release may have left ",
          "it behind. Once no render of the study is running on any host, delete ", lock, " and, if it is there, ",
          .provenance_takeover_path(lock), ".", call. = FALSE)
}

# The Quarto project the job renders in: the nearest folder above it holding _quarto.yml or _quarto.yaml, which is the
# QUARTO_PROJECT_DIR whose render lock the project's hooks take. NULL when there is none; the execute-results race is a
# project render's, and with no project no hook takes a lock.
.job_quarto_project <- function(dir) {
  dir <- normalizePath(dir, winslash = "/", mustWork = FALSE)
  repeat {
    if (any(file.exists(file.path(dir, .quarto_config_names)))) return(dir)
    parent <- dirname(dir)
    if (identical(parent, dir)) return(NULL)
    dir <- parent
  }
}

.file_size <- function(path) {
  size <- file.size(path)
  if (is.na(size)) 0 else size
}

# Did Quarto's Deno runtime die, rather than the job fail? The quarto launcher
# is a bash script, and bash reports a dead Deno on stderr as its unexpanded
# source line, `"${QUARTO_DENO}" ...`. quarto (1.5.1 at least) passes stderr to
# cli::cli_abort() unescaped, so cli tries to evaluate `{QUARTO_DENO}` and
# fails: "Could not evaluate cli `{}` expression: `QUARTO_DENO`.", with parent
# "object 'QUARTO_DENO' not found". Only that exact pair counts. A job's error
# that merely mentions QUARTO_DENO does not, and neither does an exit status:
# 128 or more is not proof of a signal, and processx reports a launcher killed
# by a signal as a negative status. The pair does not say which signal, so a
# memory kill mid-render matches too. dev/gallery/gallery.R retries on it.
# The parent is any error, not a simpleError: R-devel (4.7) signals an object
# not found as class objectNotFoundError.
.quarto_crashed <- function(e) {
  while (!is.null(e)) {
    if (inherits(e, "rlib_error") &&
          identical(e$message, "Could not evaluate cli `{}` expression: `QUARTO_DENO`.") &&
          inherits(e$parent, "error") &&
          identical(conditionMessage(e$parent), "object 'QUARTO_DENO' not found")) {
      return(TRUE)
    }
    e <- e$parent
  }
  FALSE
}
