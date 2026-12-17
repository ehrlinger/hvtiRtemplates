# The checks run_job() makes, each returning one record so the report and the tests read them the
# same way. Design: dev/specs/2026-10-22-run-job-design.md.
.check <- function(name, ok, message = NULL, fix = NULL, note = NULL) {
  list(name = name, ok = ok, message = if (!ok) paste0(name, ": ", message), fix = fix, note = note)
}

# TRUE when x is one number, not NA.
.num1 <- function(x) is.numeric(x) && length(x) == 1L && !is.na(x)

# Wrapped so tests can stand in for them; base functions cannot be mocked.
.session_r <- function() getRversion()
.r_home <- function() R.home("bin")
# Only the active libraries: packageVersion() without lib.loc reports a namespace already loaded from a library that
# is not on .libPaths(), which the render would not find. packageDescription() warns and gives NA for an absent one.
.installed_version <- function(p) {
  v <- tryCatch(suppressWarnings(utils::packageDescription(p, lib.loc = .libPaths(), fields = "Version")),
                error = function(e) NA_character_)
  if (is.character(v) && length(v) == 1L && !is.na(v)) v else NA_character_
}
# What renv::record() should be given for an installed package: the GitHub remote it was installed from
# ("user/repo@sha"), or "package@version" for one from a package repository. A GitHub package recorded as
# "package@version" would be written to the lock as a repository package, which a restore then cannot find.
.installed_remote <- function(p) {
  tryCatch(suppressWarnings(utils::packageDescription(p, lib.loc = .libPaths(),
                                                      fields = c("RemoteType", "RemoteUsername", "RemoteRepo",
                                                                 "RemoteSha"))),
           error = function(e) NULL)
}
# owner/repo@sha for a package installed from GitHub, as remotes and pak record it; NA otherwise, as for an
# install from a local source or a tarball. add_job() stamps hvtiRtemplates' own.
.github_spec <- function(p) {
  d <- .installed_remote(p)
  gh <- is.list(d) && identical(d$RemoteType, "github") &&
    all(vapply(d[c("RemoteUsername", "RemoteRepo", "RemoteSha")], function(x) is.character(x) && !is.na(x), NA))
  if (gh) sprintf("%s/%s@%s", d$RemoteUsername, d$RemoteRepo, d$RemoteSha) else NA_character_
}
.record_spec <- function(p, h) {
  spec <- .github_spec(p)
  if (is.na(spec)) sprintf("%s@%s", p, h) else spec
}
.renv_project <- function() Sys.getenv("RENV_PROJECT")
.always_needed <- function() c("quarto", "knitr", "rmarkdown", "hvtiRtemplates", "hvtiRutilities")

.lock_read <- function(root) {
  f <- file.path(root, "renv.lock")
  if (!file.exists(f)) return(NULL)
  jsonlite::read_json(f, simplifyVector = FALSE)
}

.lock_r_version <- function(root) {
  v <- .lock_read(root)$R$Version
  if (is.character(v) && length(v) == 1L) v else NA_character_
}

# NULL for anything that is not at least major.minor ("", "devel", "4").
.parse_r <- function(v) {
  nv <- tryCatch(numeric_version(v), error = function(e) NULL)
  if (is.null(nv) || length(nv) != 1L || is.na(nv) || length(unlist(nv)) < 2L) NULL else nv
}

.minor <- function(nv) paste(unlist(nv)[1:2], collapse = ".")

# renv keeps one library per major.minor, so only that has to agree.
.check_r_version <- function(root) {
  lock <- .lock_r_version(root)
  have <- as.character(.session_r())
  if (is.na(lock)) return(.check("r_version", TRUE))
  nv <- .parse_r(lock)
  if (is.null(nv)) {
    return(.check("r_version", TRUE, note = sprintf("the R version in renv.lock (\"%s\") could not be read; not checked.", lock)))
  }
  if (.minor(nv) != .minor(numeric_version(have))) {
    return(.check("r_version", FALSE,
                  sprintf("this study's renv.lock records R %s, but this session is R %s, so it would use a different library.",
                          lock, have),
                  sprintf("Start R %s (/opt/R/%s/bin/R) in the study, then hvtiRtemplates::run_job(\"<job>\") from its console.",
                          lock, lock)))
  }
  # The packages check reads this session's library, which is the study's only when this session runs renv for it.
  # hvti's route passes: Rscript starts in the root, where the study's .Rprofile activates renv and sets RENV_PROJECT.
  proj <- .renv_project()
  uses <- if (nzchar(proj)) {
    identical(normalizePath(proj, mustWork = FALSE), normalizePath(root, mustWork = FALSE))
  } else {
    !file.exists(file.path(root, "renv", "activate.R"))
  }
  if (!uses) {
    return(.check("r_version", FALSE,
                  sprintf(paste("this session is not using this study's renv library (%s), so the package check and",
                                "the render would read different libraries."),
                          if (nzchar(proj)) paste("it runs renv for", proj) else "renv is not active"),
                  "Open the study's own project so renv activates, then hvtiRtemplates::run_job(\"<job>\") from its console."))
  }
  .check("r_version", TRUE, note = if (lock != have) sprintf("renv.lock records R %s; this session is %s (same library).", lock, have))
}

# What the job's own setup chunk loads, read the way .template_packages() reads a template.
.job_packages <- function(path) {
  pk <- tryCatch(.template_packages(path)$package, error = function(e) NULL)
  structure(unique(c(pk, .always_needed())), unread = is.null(pk))
}

# The lock's version of each package it records. GitHub and local sources can carry no Version; they count as unrecorded.
.locked_versions <- function(lock) {
  vapply(lock$Packages, function(p) if (is.character(p$Version) && length(p$Version) == 1L) p$Version else NA_character_, "")
}

# hvtiR::update() installs the family, which hvtiR::members() lists. hvtiR is not a dependency of this package, so the
# family is named here. Any other package it leaves alone, so naming it there was a no-op (#612). It installs only a
# member that is missing or behind GitHub, and does nothing for one already installed and current, so it is named only
# for a member that is not installed.
.family_member <- function(p) grepl("^hvti", p) || p %in% c("ggRandomForests", "TemporalHazard", "ggBoostedTrees")

# The command that brings a package's library copy and its renv.lock record into step. h is the installed version and
# l the locked one, NA when absent. renv::restore() installs only what the lock records, so a package the lock lacks is
# installed and then recorded at the version installed. A study snapshots in renv's explicit mode, which locks only
# what its DESCRIPTION declares, so a bare renv::record() lasted only until the next snapshot dropped the package
# again. Where there is a lock (`declare`), the record is preceded by hvtiRutilities::study_declare(), which adds the
# name to DESCRIPTION. Not study_need(): it records through a whole-study snapshot, which moves every other locked
# version, stops on any snapshot validation failure and is refused across an R minor version, all of which this
# one-package record avoids.
.package_fix <- function(p, h, l, declare = TRUE) {
  newer <- !is.na(h) && !is.na(l) && numeric_version(h) > numeric_version(l)
  if (.family_member(p) && is.na(h) && is.na(l)) return("hvtiR::update()")
  if (!is.na(l) && (is.na(h) || !newer)) return(sprintf('renv::restore(packages = "%s")', p))
  record <- if (is.na(h)) {
    sprintf('renv::install("%s"); renv::record(paste0("%s@", packageVersion("%s")))', p, p, p)
  } else {
    sprintf('renv::record("%s")', .record_spec(p, h))
  }
  if (declare) paste0(sprintf('hvtiRutilities::study_declare("%s"); ', p), record) else record
}

.check_packages <- function(path, root) {
  lock <- .lock_read(root)
  if (is.null(lock)) return(.check("packages", TRUE, note = "no renv.lock; packages not checked."))
  locked <- .locked_versions(lock)
  need <- .job_packages(path)
  have <- vapply(as.vector(need), .installed_version, "")
  bad <- character()
  fix <- character()
  for (p in as.vector(need)) {
    l <- if (p %in% names(locked)) locked[[p]] else NA_character_  # NA: absent or no Version
    h <- have[[p]]
    if (is.na(h) && is.na(l)) {
      bad <- c(bad, sprintf("%s is neither installed nor recorded in renv.lock", p))
    } else if (is.na(l)) {
      bad <- c(bad, sprintf("%s %s is installed but not recorded in renv.lock", p, h))
    } else if (is.na(h)) {
      bad <- c(bad, sprintf("%s %s is recorded in renv.lock but not installed", p, l))
    } else if (numeric_version(h) != numeric_version(l)) {
      bad <- c(bad, sprintf("%s %s installed, %s locked", p, h, l))
    } else {
      next
    }
    fix <- c(fix, .package_fix(p, h, l))
  }
  other <- setdiff(names(locked), as.vector(need))
  drift <- other[vapply(other, function(p) .drifts(.installed_version(p), locked[[p]]), NA)]
  note <- c(if (length(drift)) sprintf("%d package(s) this job does not load differ from renv.lock: %s.",
                                       length(drift), paste(drift, collapse = ", ")),
            if (isTRUE(attr(need, "unread"))) "the job's own packages could not be read, so only the always-needed set was checked.")
  note <- if (length(note)) paste(note, collapse = " ")
  if (length(bad)) return(.check("packages", FALSE, paste0(paste(bad, collapse = "; "), "."),
                                 paste(unique(fix), collapse = "\n"), note))
  .check("packages", TRUE, note = note)
}

# TRUE when the installed and locked versions differ; "3.5.8" and "3.5-8" are the same version.
.drifts <- function(have, lock) {
  if (is.na(lock)) return(FALSE)
  if (is.na(have)) return(TRUE)
  numeric_version(have) != numeric_version(lock)
}

# Quarto starts its own R for knitr; QUARTO_R or the PATH can point it at another one.
# HVTI_RUN_R is set by submit_job() for the runner. Setting it by hand (in ~/.Renviron, say) makes editor renders fail this check.
# HVTI_RUN_R_VERSION, set beside it, names the submitter's version; a runner started before it existed names paths only.
.check_render_r <- function(expected = Sys.getenv("HVTI_RUN_R"), expected_version = Sys.getenv("HVTI_RUN_R_VERSION")) {
  if (!nzchar(expected)) return(.check("render_r", TRUE))
  have <- normalizePath(.r_home(), mustWork = FALSE)
  want <- normalizePath(expected, mustWork = FALSE)
  if (identical(have, want)) return(.check("render_r", TRUE))
  named <- if (nzchar(expected_version)) {
    c(sprintf("R %s (%s)", as.character(.session_r()), have), sprintf("R %s (%s)", expected_version, want))
  } else {
    c(have, want)
  }
  .check("render_r", FALSE,
         sprintf("Quarto ran this render on %s, not the R that submitted it, %s.", named[1L], named[2L]),
         paste("A QUARTO_R setting, or another R first on the PATH, is overriding it:",
               "remove QUARTO_R from ~/.Renviron or the study's .Renviron, and check the PATH."))
}

.quarto_pkg <- function() requireNamespace("quarto", quietly = TRUE)
.quarto_found <- function() !is.null(tryCatch(quarto::quarto_path(), error = function(e) NULL))

# The spellings of this R that QUARTO_R may use: its bin directory, its R home, and, for an R installed
# under <prefix>/lib/R (as /opt/R/<version> is), <prefix>/bin, which holds the same R's front ends.
.same_r_dirs <- function(bin = .r_home()) {
  dirs <- c(bin, dirname(bin))
  if (grepl("/lib(64)?/R/bin/?$", bin)) dirs <- c(dirs, file.path(dirname(dirname(dirname(bin))), "bin"))
  normalizePath(dirs, mustWork = FALSE)
}

.check_quarto <- function(root = NULL) {
  # quarto is in Imports, so this holds only where it was removed after this package was installed.
  if (!.quarto_pkg()) {
    lock <- if (!is.null(root)) .lock_read(root)
    l <- if (is.null(lock)) NA_character_ else .locked_versions(lock)["quarto"]
    return(.check("quarto", FALSE, "the quarto R package is not installed.",
                  .package_fix("quarto", NA_character_, unname(l), declare = !is.null(lock))))
  }
  if (!.quarto_found()) {
    return(.check("quarto", FALSE, "the Quarto command line tool cannot be found.",
                  "Ask the server administrator; on lri it ships with Workbench."))
  }
  q <- Sys.getenv("QUARTO_R")
  # QUARTO_R may name the Rscript itself rather than its directory.
  q_dir <- if (file.exists(q) && !dir.exists(q)) dirname(q) else q
  if (nzchar(q) && !normalizePath(q_dir, mustWork = FALSE) %in% .same_r_dirs()) {
    return(.check("quarto", FALSE, sprintf("QUARTO_R is set to %s, so Quarto would render on that R, not this one (%s).",
                                           q, .r_home()),
                  "Remove QUARTO_R from ~/.Renviron or the study's .Renviron."))
  }
  .check("quarto", TRUE)
}

# Stale progress is not proof: Quarto's knitr runs in a session of its own and can outlive the Workbench
# session, so the way out confirms on that host before abandoning (spec section 6). `rel` is the path hvti takes.
.abandon_route <- function(st, path, rel = "") {
  if (!.on_other_host(st)) return(sprintf("Stop it with hvtiRtemplates::cancel_job(%s).", .run_arg(path)))
  confirm <- if (is.character(st$marker)) {
    sprintf("On %s, confirm nothing is left with `ps eww -u $USER | grep %s`. ", st$host, st$marker)
  } else {
    sprintf("From a session on %s, confirm with hvtiRtemplates::job_status(%s) that nothing is left. ",
            st$host, .run_arg(path, if (nzchar(rel)) rel else path))
  }
  sprintf('%sOnly then run hvtiRtemplates::cancel_job(%s, other_host = "abandon") here.', confirm, .run_arg(path))
}

# The job's path from the study root, which is what job_status() takes from a console there; the full path when it lies outside.
.study_rel <- function(job, root) {
  r <- .norm_path(root)
  p <- .norm_path(job)
  if (startsWith(p, paste0(r, "/"))) substring(p, nchar(r) + 2L) else p
}

# TRUE only when the status records a host and it is not this one.
.on_other_host <- function(st) {
  is.character(st$host) && length(st$host) == 1L && !is.na(st$host) && !identical(st$host, Sys.info()[["nodename"]])
}

# A path with its directory resolved, which normalizePath() alone does not do for a file that is not there
# (macOS /var against /private/var).
.norm_path <- function(p) file.path(normalizePath(dirname(p), winslash = "/", mustWork = FALSE), basename(p))

# THIS job already running, a stale run recorded on another host, or a crashed submit's lock directory.
# `root` is the study root, for the path the fix gives hvti; the default names the job by its file name.
# `path` is the run's key (.run_key()): the job, or the stem of the output_file it is rendered to.
.check_run_state <- function(path, root = dirname(path)) {
  files <- .run_files(path)
  if (dir.exists(files$lock)) {
    age <- difftime(Sys.time(), file.info(files$lock)$mtime, units = "mins")
    if (!is.na(age) && age > 10) {
      return(.check("run_state", FALSE,
                    sprintf("%s is %.0f minutes old; a submit that crashed left it.", basename(files$lock), age),
                    sprintf("Delete the directory %s, then run again.", files$lock)))
    }
  }
  st <- job_status(path, quiet = TRUE)
  here <- Sys.info()[["nodename"]]
  if (identical(st$state, "running") && is.character(st$host) && !identical(st$host, here)) {
    stale <- isTRUE(st$progress$stale)
    abandon <- .abandon_route(st, path, .study_rel(path, root))
    return(.check("run_state", FALSE,
                  sprintf("this job is recorded running on host %s%s.", st$host,
                          if (stale) ", but its progress has not moved for over 30 minutes, so it is probably dead" else ""),
                  paste0(if (!stale) {
                    sprintf("Check it from a session on %s with hvtiRtemplates::job_status(%s). ", st$host,
                            .run_arg(path, .study_rel(path, root)))
                  }, abandon)))
  }
  if (identical(st$state, "submitted") && !is.null(st$unchecked) && .on_other_host(st)) {
    return(.check("run_state", FALSE,
                  sprintf(paste("this job is recorded submitted on host %s and has not started there within two minutes.",
                                "Its processes cannot be checked from here, and a submission that died there no longer",
                                "clears itself."), st$host),
                  paste0(sprintf("Check it from a session on %s with hvtiRtemplates::job_status(%s). ", st$host,
                                 .run_arg(path, .study_rel(path, root))),
                         .abandon_route(st, path, .study_rel(path, root)))))
  }
  if (st$state %in% c("running", "submitted")) {
    return(.check("run_state", FALSE, sprintf("this job is already %s.", st$state),
                  sprintf("Follow it with hvtiRtemplates::job_status(%s), or stop it with hvtiRtemplates::cancel_job(%s).",
                          .run_arg(path, .study_rel(path, root)), .run_arg(path, .study_rel(path, root)))))
  }
  .check("run_state", TRUE)
}

# The directories a study keeps that never hold a job's run files (renv's library is large).
.run_scan_skip <- c("renv", ".git", ".hvtiR")

# The jobs under `root` that have run files, found without descending into the skipped directories.
.jobs_with_run_files <- function(root) {
  jobs <- character()
  todo <- root
  while (length(todo)) {
    dir <- todo[[1L]]
    todo <- todo[-1L]
    entries <- list.files(dir, all.files = TRUE, no.. = TRUE)
    full <- file.path(dir, entries)
    is_dir <- dir.exists(full)
    # Jobs under a symlinked folder are not scanned: a deliberate trade-off against loops.
    linked <- nzchar(Sys.readlink(full))  # a symlinked directory could loop back on the study
    todo <- c(todo, full[is_dir & !linked & !entries %in% .run_scan_skip])
    hits <- entries[!is_dir & grepl("[.]run[.](yml|progress)$", entries)]
    jobs <- c(jobs, file.path(dir, sub("[.]run[.](yml|progress)$", ".qmd", hits)))
  }
  unique(jobs)
}

# TRUE when no .run.yml exists or it records a run that ended, so a running state can only have come from progress.
.run_yml_ended <- function(file) {
  if (!file.exists(file)) return(TRUE)
  state <- tryCatch(yaml::read_yaml(file)$state, error = function(e) NULL)
  isTRUE(state %in% c("finished", "failed", "cancelled"))
}

# The provenance hooks a job that records provenance needs, checked here so the
# job is refused in seconds rather than failing after its last chunk.
.check_provenance_hooks <- function(path) {
  problem <- .provenance_hooks_problem(path)
  if (is.null(problem)) return(.check("provenance", TRUE))
  .check("provenance", FALSE, problem$message, problem$fix)
}

# A report's runner, running or about to: the report reads what the runner saves, so a render of it now would read a
# selection that is missing or stale. Only this report is held: a runner takes no Quarto lock, so other reports render.
.check_own_runner <- function(path, root) {
  key <- .run_key(sub("[.]qmd$", ".runner.R", path))
  st <- tryCatch(job_status(key, quiet = TRUE), error = function(e) NULL)  # an unreadable file must not stop preflight
  if (is.null(st) || !st$state %in% c("running", "submitted")) return(.check("own_runner", TRUE))
  rel <- .study_rel(key, root)
  .check("own_runner", FALSE,
         sprintf("this report's runner, %s, is %s%s; the report reads what it saves, so render it once the runner has finished.",
                 .run_name(rel), st$state, if (.on_other_host(st)) paste(" on host", st$host) else ""),
         sprintf("Follow it with hvtiRtemplates::job_status(%s), or stop it with hvtiRtemplates::cancel_job(%s).",
                 .run_arg(key, rel), .run_arg(key, rel)))
}

# render_job() and submit_job() refuse a report while its runner runs, as run_job() does through the check above.
.refuse_own_runner <- function(path, root, fn) {
  ck <- .check_own_runner(path, root)
  if (!ck$ok) .abort(fn, "(): ", ck$message, " ", ck$fix, class = "run_refused")
  invisible(path)
}

# A runner's report, rendering or about to, its output_file variants included: the runner would replace what the
# report is reading, so the report would draw a selection that is missing or half written.
.check_own_report <- function(runner, root) {
  report <- sub("[.]runner[.]R$", ".qmd", runner)
  stem <- paste0(sub("[.]qmd$", "", basename(report)), "@")
  keys <- .jobs_with_run_files(dirname(report))
  keys <- unique(c(report, keys[dirname(.norm_path(keys)) == dirname(.norm_path(report)) &
                                  startsWith(basename(keys), stem) & !.is_runner_key(keys)]))
  for (key in keys) {
    st <- tryCatch(job_status(key, quiet = TRUE), error = function(e) NULL)  # an unreadable file must not stop preflight
    if (is.null(st) || !st$state %in% c("running", "submitted")) next
    rel <- .study_rel(key, root)
    return(.check("own_report", FALSE,
                  sprintf(paste("this runner's report, %s, is %s%s; the runner would replace what it reads, so start the",
                                "runner once the report has finished."),
                          rel, st$state, if (.on_other_host(st)) paste(" on host", st$host) else ""),
                  sprintf("Follow it with hvtiRtemplates::job_status(%s), or stop it with hvtiRtemplates::cancel_job(%s).",
                          .run_arg(key, rel), .run_arg(key, rel))))
  }
  .check("own_report", TRUE)
}

.waitable <- function(ck, waitable) {
  ck$waitable <- waitable
  ck
}

# Quarto holds one render lock per study, so another job rendering there fails minutes in. This names it up front.
# A runner takes no Quarto lock, so a running one is not counted here; .check_own_runner() holds its own report.
.check_study_render <- function(path, root) {
  jobs <- .jobs_with_run_files(root)
  jobs <- jobs[vapply(jobs, .norm_path, "") != .norm_path(path) & !.is_runner_key(jobs)]
  running <- list()
  for (job in jobs) {
    st <- tryCatch(job_status(job, quiet = TRUE), error = function(e) NULL)  # an unreadable file must not stop preflight
    # "submitted" too: between submit_job() and its runner recording "running", a second job would pass and then fail on
    # Quarto's lock. job_status() reads a submit older than 120 s whose marker is on no live process as vanished, so an
    # unstarted one stops blocking. One recorded on another host cannot be looked for, so it blocks until abandoned.
    if (!is.null(st) && st$state %in% c("running", "submitted")) running[[job]] <- st
  }
  rel_of <- function(job) .study_rel(job, root)
  # An editor render that errored never ends its progress file, so from another host it reads running for good.
  # Stale, on another host and not a submit_job() run (no .run.yml, or one recording an earlier run that ended), it is
  # noted with its way out, not refused.
  editor_dead <- vapply(names(running), function(j) {
    st <- running[[j]]
    isTRUE(st$progress$stale) && .on_other_host(st) && .run_yml_ended(.run_files(j)$status)
  }, NA)
  note <- if (any(editor_dead)) {
    paste(vapply(names(running)[editor_dead], function(j) {
      sprintf(paste("%s has a progress record on %s that has not moved for over 30 minutes and no submit_job() run",
                    "in progress, so it is probably an editor render that stopped with an error. %s"),
              rel_of(j), running[[j]]$host, .abandon_route(running[[j]], j, rel_of(j)))
    }, ""), collapse = " ")
  }
  running <- running[!editor_dead]
  if (length(running)) {
    pending <- vapply(running, function(st) identical(st$state, "submitted"), NA)
    # A submission on another host that has not started cannot be checked from here, and does not clear itself.
    remote <- vapply(running, function(st) identical(st$state, "submitted") && !is.null(st$unchecked) && .on_other_host(st), NA)
    describe <- function(job) {
      st <- running[[job]]
      if (identical(st$state, "submitted")) {
        at <- as.POSIXct(st$submitted, format = "%Y-%m-%dT%H:%M:%S%z")
        ago <- as.numeric(difftime(Sys.time(), at, units = "secs"))
        return(sprintf("%s, submitted %s ago%s and not started yet", rel_of(job), .fmt_dur(max(ago, 0)),
                       if (remote[[job]]) paste(" on", st$host) else ""))
      }
      pr <- st$progress
      stage <- if (is.character(pr$stage) && length(pr$stage) == 1L) {
        paste0("in stage ", pr$stage,
               if (.num1(pr$stage_index) && .num1(pr$stage_count)) {
                 sprintf(" (%d of %d)", as.integer(pr$stage_index), as.integer(pr$stage_count))
               })
      }
      left <- if (isTRUE(pr$stale)) {
        "its progress has not moved for over 30 minutes"
      } else if (.num1(pr$eta_s)) {
        paste("about", .fmt_dur(pr$eta_s), "left")
      }
      host <- if (is.character(st$host) && length(st$host) == 1L) paste("on", st$host)
      detail <- c(host, stage, left)
      paste0(rel_of(job), if (length(detail)) paste0(", ", paste(detail, collapse = ", ")))
    }
    # Stale on a host other than this one is the only case the wait advice cannot resolve; a missing host gets the live wording.
    is_stale <- vapply(running, function(st) isTRUE(st$progress$stale) && .on_other_host(st), NA)
    # One console call per job: a joined list of paths is not an argument job_status() takes.
    calls <- function(fn, jobs) {
      paste(sprintf("hvtiRtemplates::%s(%s)", fn, vapply(jobs, function(j) .run_arg(j, rel_of(j)), "")), collapse = ", ")
    }
    live <- names(running)[!is_stale & !pending]
    queued <- names(running)[pending & !remote]
    routes <- vapply(names(running)[is_stale], function(j) {
      st <- running[[j]]
      # Without a marker the abandon route's own confirmation is job_status() on that host, so it is not said twice.
      check <- if (is.character(st$marker)) {
        sprintf("Check %s from a session on %s with hvtiRtemplates::job_status(%s). ", rel_of(j), st$host,
                .run_arg(j, rel_of(j)))
      }
      paste0(check, .abandon_route(st, j, rel_of(j)))
    }, "")
    fix <- c(if (any(!is_stale & !pending)) {
      sprintf("Wait for it to finish (%s), or stop it (%s), then run again.", calls("job_status", live), calls("cancel_job", live))
    }, if (any(pending & !remote)) {
      # cancel_job() refuses a submit whose runner has not recorded itself, so cancel is not offered yet.
      sprintf("Wait for it to start and finish (%s), then run again.", calls("job_status", queued))
    }, vapply(names(running)[remote], function(j) {
      st <- running[[j]]
      sprintf(paste("%s has not started on %s within two minutes, and a submission that died there no longer clears",
                    "itself. Check it from a session on %s with hvtiRtemplates::job_status(%s). %s"),
              rel_of(j), st$host, st$host, .run_arg(j, rel_of(j)), .abandon_route(st, j, rel_of(j)))
    }, ""), routes)
    ck <- .check("study_render", FALSE,
                 sprintf("another job is %s in this study: %s. Quarto renders one job at a time in a study.",
                         if (all(pending)) "about to render" else "rendering",
                         paste(vapply(names(running), describe, ""), collapse = "; ")),
                 paste(fix, collapse = " "), note)
    # `waitable`: the block ends by itself, so run_job(queue = TRUE) may wait on it. A stale run on another host, or a
    # submission there that never started, stays until a person clears it.
    return(.waitable(ck, !any(is_stale) && !any(remote)))
  }
  lock <- .provenance_lock_path(root)
  owner_file <- file.path(lock, "owner.json")
  owner <- if (file.exists(owner_file)) tryCatch(jsonlite::read_json(owner_file), error = function(e) NULL)
  if (!is.null(owner) && .provenance_lock_held(owner, lock)) {
    # The holding render records its jobs and user beside its owner file; a render from before that records none.
    about <- .provenance_about(lock, owner)
    ck <- .check("study_render", FALSE,
                 sprintf("another Quarto render holds this study's render lock (%s%s), started outside run_job()%s",
                         .provenance_owner_label(owner), .provenance_about_label(about),
                         if (is.null(about)) ", so its job is not known." else "."),
                 paste0("Wait for it to finish, then run again.", .provenance_lock_hint(owner, lock)),
                 note)
    return(.waitable(ck, TRUE))
  }
  # A claim a render left behind in the moment of claiming is never cleared by age (see .claim_stale_secs), so the
  # render would stop on it. A lock with no owner file blocks every render; a takeover sentinel blocks only the
  # takeover of a dead owner, and with no lock at all a render creates a fresh one and never reads it.
  left <- if (dir.exists(lock)) {
    sentinel <- .provenance_takeover_path(lock)
    if (is.null(owner) && .claim_age_over(lock)) lock else if (!is.null(owner) && .claim_age_over(sentinel)) sentinel
  }
  if (!is.null(left)) {
    return(.waitable(.check("study_render", FALSE,
                            paste("a Quarto render stopped while claiming this study's render lock and left its claim",
                                  "behind, which a render will not clear by itself."),
                            trimws(.left_claim_fix(left)), note), FALSE))
  }
  .check("study_render", TRUE, note = note)
}
