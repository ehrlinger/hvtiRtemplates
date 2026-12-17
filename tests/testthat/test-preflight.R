test_that("r_version refuses a session R whose major.minor differs from the lock's (failure 1)", {
  root <- lock_study(r = "4.5.3")
  testthat::local_mocked_bindings(.session_r = function() numeric_version("4.6.1"))
  ck <- .check_r_version(root)
  expect_false(ck$ok)
  expect_match(ck$message, "^r_version: .*4[.]5[.]3.*4[.]6[.]1")
  expect_match(ck$fix, 'hvtiRtemplates::run_job("<job>")', fixed = TRUE)
  expect_no_match(ck$fix, "hvti ", fixed = TRUE)
  expect_match(ck$fix, "/opt/R/4.5.3/bin/R", fixed = TRUE)
})

test_that("r_version passes a patch difference with a note", {
  root <- lock_study(r = "4.5.1")
  testthat::local_mocked_bindings(.session_r = function() numeric_version("4.5.3"))
  ck <- .check_r_version(root)
  expect_true(ck$ok)
  expect_match(ck$note, "4.5.1", fixed = TRUE)
})

test_that("r_version passes a study with no lock", {
  root <- withr::local_tempdir()
  expect_true(.check_r_version(root)$ok)
})

test_that("packages refuses a needed package missing from the lock (failure 3)", {
  root <- lock_study(pkgs = list(knitr = "1.48"))
  job <- file.path(root, "analyses", "x.qmd")
  writeLines(c("```{r}", "#| label: setup", "library(knitr)", "```"), job)
  testthat::local_mocked_bindings(.installed_version = function(p) "1.4.4")
  ck <- .check_packages(job, root)
  expect_false(ck$ok)
  expect_match(ck$message, "^packages: .*quarto.*not recorded in renv.lock")
  # quarto is not in the family, so hvtiR::update() would leave it alone (#612). It is declared before it is
  # recorded: a study snapshots in explicit mode, so an undeclared record is dropped by the next snapshot.
  expect_match(ck$fix, 'hvtiRutilities::study_declare("quarto"); renv::record("quarto@1.4.4")', fixed = TRUE)
})

test_that("packages refuses a locked package missing from the library", {
  root <- lock_study()
  job <- file.path(root, "analyses", "x.qmd")
  writeLines(c("```{r}", "#| label: setup", "library(knitr)", "```"), job)
  testthat::local_mocked_bindings(.installed_version = function(p) if (p == "quarto") NA_character_ else "1.48")
  ck <- .check_packages(job, root)
  expect_false(ck$ok)
  expect_match(ck$fix, 'renv::restore(packages = "quarto")', fixed = TRUE)
})

test_that("packages refuses a version that differs between library and lock", {
  root <- lock_study(pkgs = list(quarto = "1.4.4", knitr = "1.48"))
  job <- file.path(root, "analyses", "x.qmd")
  writeLines(c("```{r}", "#| label: setup", "library(knitr)", "```"), job)
  testthat::local_mocked_bindings(.installed_version = function(p) if (p == "knitr") "1.50" else "1.4.4",
                                  .always_needed = function() c("quarto", "knitr"))
  ck <- .check_packages(job, root)
  expect_false(ck$ok)
  expect_match(ck$message, "knitr 1.50 installed, 1.48 locked", fixed = TRUE)
})

test_that("drift in a package the job does not load is a note, not a refusal", {
  root <- lock_study(pkgs = list(quarto = "1.4.4", knitr = "1.48", sf = "1.0"))
  job <- file.path(root, "analyses", "x.qmd")
  writeLines(c("```{r}", "#| label: setup", "library(knitr)", "```"), job)
  installed <- function(p) if (p == "sf") "1.1" else c(quarto = "1.4.4", knitr = "1.48")[[p]]
  testthat::local_mocked_bindings(.installed_version = installed, .always_needed = function() c("quarto", "knitr"))
  ck <- .check_packages(job, root)
  expect_true(ck$ok)
  expect_match(ck$note, "sf", fixed = TRUE)
})

job_with_setup <- function(root) {
  job <- file.path(root, "analyses", "x.qmd")
  writeLines(c("```{r}", "#| label: setup", "library(knitr)", "```"), job)
  job
}

test_that("a dashed locked version matches the dotted installed one", {
  root <- lock_study(pkgs = list(quarto = "1.4.4", knitr = "1.48", survival = "3.5-8"))
  job <- job_with_setup(root)
  testthat::local_mocked_bindings(
    .installed_version = function(p) c(quarto = "1.4.4", knitr = "1.48", survival = "3.5.8")[[p]],
    .always_needed = function() c("quarto", "knitr", "survival")
  )
  ck <- .check_packages(job, root)
  expect_true(ck$ok)
  expect_null(ck$note)
})

test_that("a lock entry with no Version is unrecorded, not a crash", {
  root <- lock_study(pkgs = list(quarto = "1.4.4", knitr = "1.48"))
  lock <- jsonlite::read_json(file.path(root, "renv.lock"))
  lock$Packages$gh <- list(Package = "gh", Source = "GitHub")
  jsonlite::write_json(lock, file.path(root, "renv.lock"), auto_unbox = TRUE)
  job <- job_with_setup(root)
  testthat::local_mocked_bindings(
    .installed_version = function(p) c(quarto = "1.4.4", knitr = "1.48", gh = "1.0")[[p]],
    .always_needed = function() c("quarto", "knitr", "gh")
  )
  ck <- .check_packages(job, root)
  expect_false(ck$ok)
  expect_match(ck$message, "gh 1.0 is installed but not recorded", fixed = TRUE)
})

test_that("r_version treats an unparseable lock version as absent, with a note", {
  for (bad in c("", "devel", "4")) {
    root <- lock_study(r = bad)
    testthat::local_mocked_bindings(.session_r = function() numeric_version("4.5.3"))
    ck <- .check_r_version(root)
    expect_true(ck$ok)
    expect_match(ck$note, "could not be read", fixed = TRUE)
  }
})

test_that("packages notes when the job's own packages could not be read", {
  root <- lock_study()
  job <- file.path(root, "analyses", "x.qmd")
  writeLines("no setup chunk here", job)
  testthat::local_mocked_bindings(.installed_version = function(p) c(quarto = "1.4.4", knitr = "1.48")[[p]],
                                  .always_needed = function() c("quarto", "knitr"))
  ck <- .check_packages(job, root)
  expect_true(ck$ok)
  expect_match(ck$note, "could not be read", fixed = TRUE)
})

test_that("packages: neither installed nor recorded", {
  root <- lock_study(pkgs = list(knitr = "1.48"))
  job <- job_with_setup(root)
  testthat::local_mocked_bindings(.installed_version = function(p) if (p == "quarto") NA_character_ else "1.48",
                                  .always_needed = function() c("quarto", "knitr"))
  ck <- .check_packages(job, root)
  expect_false(ck$ok)
  expect_match(ck$message, "quarto is neither installed nor recorded", fixed = TRUE)
  # renv::restore() installs only what the lock records, so the fix installs, then records (#612).
  expect_match(ck$fix, paste0('hvtiRutilities::study_declare("quarto"); ',
                              'renv::install("quarto"); renv::record(paste0("quarto@", packageVersion("quarto")))'), fixed = TRUE)
  expect_no_match(ck$fix, "restore|hvtiR::update")
})

test_that("packages: hvtiR::update() is named only for a family member that is not installed", {
  root <- lock_study(pkgs = list(knitr = "1.48", hvtiRtables = "1.0.13"))
  job <- job_with_setup(root)
  testthat::local_mocked_bindings(
    .installed_version = function(p) c(knitr = "1.48", hvtiRtables = "1.0.14", hvtiRplots = NA_character_)[[p]],
    .always_needed = function() c("knitr", "hvtiRtables", "hvtiRplots"),
    .installed_remote = function(p) {
      list(RemoteType = "github", RemoteUsername = "ehrlinger", RemoteRepo = p, RemoteSha = "abc123")
    }
  )
  ck <- .check_packages(job, root)
  expect_false(ck$ok)
  fix <- strsplit(ck$fix, "\n")[[1]]
  # Not installed: update() installs it.
  expect_true("hvtiR::update()" %in% fix)
  # Installed and current, newer than the lock: update() would report it current and change nothing, so it is
  # declared and recorded from the GitHub remote it was installed from.
  expect_true('hvtiRutilities::study_declare("hvtiRtables"); renv::record("ehrlinger/hvtiRtables@abc123")' %in% fix)
})

test_that("packages: an installed family package the lock lacks is declared and recorded, not sent to update()", {
  root <- lock_study(pkgs = list(knitr = "1.48"))
  job <- job_with_setup(root)
  testthat::local_mocked_bindings(
    .installed_version = function(p) c(knitr = "1.48", hvtiPlotR = "2.8.26")[[p]],
    .always_needed = function() c("knitr", "hvtiPlotR"),
    .installed_remote = function(p) {
      list(RemoteType = "github", RemoteUsername = "ehrlinger", RemoteRepo = "hvtiPlotR", RemoteSha = "e1f09f7e")
    }
  )
  ck <- .check_packages(job, root)
  expect_false(ck$ok)
  expect_identical(ck$fix, 'hvtiRutilities::study_declare("hvtiPlotR"); renv::record("ehrlinger/hvtiPlotR@e1f09f7e")')
  expect_no_match(ck$fix, "hvtiR::update", fixed = TRUE)
})

test_that(".record_spec records a GitHub install by its remote and anything else by version", {
  testthat::local_mocked_bindings(.installed_remote = function(p) {
    list(RemoteType = "github", RemoteUsername = "u", RemoteRepo = "r", RemoteSha = "s1")
  })
  expect_identical(.record_spec("pkg", "1.0"), "u/r@s1")
  testthat::local_mocked_bindings(.installed_remote = function(p) {
    list(RemoteType = NA_character_, RemoteUsername = NA, RemoteRepo = NA, RemoteSha = NA)
  })
  expect_identical(.record_spec("pkg", "1.0"), "pkg@1.0")
  testthat::local_mocked_bindings(.installed_remote = function(p) NULL)
  expect_identical(.record_spec("pkg", "1.0"), "pkg@1.0")
})

test_that(".package_fix gives each state its own command", {
  testthat::local_mocked_bindings(.installed_remote = function(p) NULL)
  expect_identical(.package_fix("sf", NA_character_, "1.0"), 'renv::restore(packages = "sf")')
  expect_identical(.package_fix("sf", "0.9", "1.0"), 'renv::restore(packages = "sf")')
  expect_identical(.package_fix("sf", "1.1", "1.0"), 'hvtiRutilities::study_declare("sf"); renv::record("sf@1.1")')
  expect_identical(.package_fix("sf", "1.1", NA_character_), 'hvtiRutilities::study_declare("sf"); renv::record("sf@1.1")')
  expect_match(.package_fix("sf", NA_character_, NA_character_), 'hvtiRutilities::study_declare("sf"); renv::install("sf")',
               fixed = TRUE)
  # With no lock there is no study DESCRIPTION to declare in, and study_declare() would stop.
  expect_identical(.package_fix("sf", "1.1", NA_character_, declare = FALSE), 'renv::record("sf@1.1")')
  # Never study_need(): its whole-study snapshot is refused across an R minor version and moves every locked version.
  expect_no_match(.package_fix("sf", "1.1", NA_character_), "study_need|snapshot")
  expect_identical(.package_fix("hvtiPlotR", "2.0", "1.0"),
                   'hvtiRutilities::study_declare("hvtiPlotR"); renv::record("hvtiPlotR@2.0")')
  expect_identical(.package_fix("ggRandomForests", NA_character_, NA_character_), "hvtiR::update()")
  expect_identical(.package_fix("TemporalHazard", NA_character_, "1.3.1"), 'renv::restore(packages = "TemporalHazard")')
})

test_that("quarto's own check names the fix that fits the lock (#612)", {
  testthat::local_mocked_bindings(.quarto_pkg = function() FALSE)
  expect_match(.check_quarto(lock_study())$fix, 'renv::restore(packages = "quarto")', fixed = TRUE)
  expect_match(.check_quarto(lock_study(pkgs = list(knitr = "1.48")))$fix,
               'hvtiRutilities::study_declare("quarto"); renv::install("quarto")', fixed = TRUE)
  # No root, so no lock: install without declaring.
  expect_match(.check_quarto()$fix, '^renv::install\\("quarto"\\)')
})

test_that("packages: installed newer than locked records, older restores", {
  root <- lock_study(pkgs = list(quarto = "1.4.4", knitr = "1.48"))
  job <- job_with_setup(root)
  testthat::local_mocked_bindings(.installed_version = function(p) if (p == "knitr") "1.50" else "1.4.4",
                                  .always_needed = function() c("quarto", "knitr"))
  expect_match(.check_packages(job, root)$fix, 'hvtiRutilities::study_declare("knitr"); renv::record("knitr@1.50")', fixed = TRUE)
  testthat::local_mocked_bindings(.installed_version = function(p) if (p == "knitr") "1.40" else "1.4.4",
                                  .always_needed = function() c("quarto", "knitr"))
  expect_match(.check_packages(job, root)$fix, 'renv::restore(packages = "knitr")', fixed = TRUE)
})

test_that("render_r refuses a render on an R other than the submitter's (failure 2)", {
  testthat::local_mocked_bindings(.r_home = function() "/usr/lib/R/bin")
  ck <- .check_render_r(expected = "/opt/R/4.5.3/lib/R/bin")
  expect_false(ck$ok)
  expect_match(ck$message, "^render_r: .*usr.lib.R.bin.*opt.R.4.5.3")
  expect_match(ck$fix, "QUARTO_R", fixed = TRUE)
})

test_that("render_r is skipped when nothing was submitted", {
  expect_true(.check_render_r(expected = "")$ok)
})

test_that(".job_setup() stops a render whose R is not the submitter's, and passes the same R", {
  setup_fixture()
  withr::local_envvar(HVTI_RUN_R = "/no/such/R/bin")
  expect_error(run_setup(), "render_r: .*no.such.R.bin.*QUARTO_R")
  withr::local_envvar(HVTI_RUN_R = R.home("bin"))
  expect_no_error(run_setup())
})

test_that("render_r compares two spellings of one R home as equal", {
  skip_on_os("windows")
  home <- withr::local_tempdir()
  link <- file.path(withr::local_tempdir(), "R")
  file.symlink(home, link)
  testthat::local_mocked_bindings(.r_home = function() paste0(home, "/"))
  expect_true(.check_render_r(expected = link)$ok)
})

test_that("render_r's fix names the PATH as well as QUARTO_R", {
  testthat::local_mocked_bindings(.r_home = function() "/usr/lib/R/bin")
  expect_match(.check_render_r(expected = "/opt/R/4.5.3/lib/R/bin")$fix, "PATH", fixed = TRUE)
})

test_that("run_state refuses a run recorded on another host and names it (failure 6)", {
  job <- status_job()
  .write_status(.run_files(job)$status, state = "running", pid = 1L, host = "lri-r06", started = .stamp())
  ck <- .check_run_state(job)
  expect_false(ck$ok)
  expect_match(ck$message, "lri-r06", fixed = TRUE)
})

test_that("a stale other-host run is called probably dead, with the abandon call", {
  job <- status_job()
  .write_status(.run_files(job)$status, state = "running", pid = 1L, host = "lri-r06", started = .stamp())
  testthat::local_mocked_bindings(job_status = function(path, quiet = FALSE) {
    list(state = "running", host = "lri-r06", progress = list(stale = TRUE))
  })
  ck <- .check_run_state(job)
  expect_match(ck$message, "probably", fixed = TRUE)
  expect_match(ck$fix, "cancel_job(", fixed = TRUE)
})

test_that("the abandon fix tells the user to confirm on that host first, by marker", {
  job <- status_job()
  testthat::local_mocked_bindings(job_status = function(path, quiet = FALSE) {
    list(state = "running", host = "lri-r06", marker = "PSabc123_1", progress = list(stale = TRUE))
  })
  ck <- .check_run_state(job)
  expect_match(ck$fix, "ps eww -u $USER | grep PSabc123_1", fixed = TRUE)
  expect_lt(regexpr("grep", ck$fix, fixed = TRUE), regexpr("cancel_job(", ck$fix, fixed = TRUE))
})

test_that("run_state says a submission on another host no longer clears itself, and how to abandon it", {
  job <- status_job()
  .write_status(.run_files(job)$status, state = "submitted", submitted = .stamp(Sys.time() - 600),
                marker = "PSabc123_1", host = "lri-r06")
  ck <- .check_run_state(job)
  expect_false(ck$ok)
  expect_match(ck$message, "recorded submitted on host lri-r06", fixed = TRUE)
  expect_match(ck$message, "no longer clears itself", fixed = TRUE)
  expect_match(ck$fix, 'other_host = "abandon"', fixed = TRUE)
  expect_lt(regexpr("job_status(", ck$fix, fixed = TRUE), regexpr("cancel_job(", ck$fix, fixed = TRUE))
})

test_that("a lock directory older than ten minutes is refused by name", {
  job <- status_job()
  lock <- .run_files(job)$lock
  dir.create(lock)
  Sys.setFileTime(lock, Sys.time() - 3600)
  ck <- .check_run_state(job)
  expect_false(ck$ok)
  expect_match(ck$message, basename(lock), fixed = TRUE)
})

test_that("a fresh lock directory does not refuse", {
  job <- status_job()
  dir.create(.run_files(job)$lock)
  expect_true(.check_run_state(job)$ok)
})

test_that("finished, failed and vanished runs pass", {
  job <- status_job()
  .write_status(.run_files(job)$status, state = "failed", exit_code = 1L, pid = 999999L)
  expect_true(.check_run_state(job)$ok)
})

test_that("a run of this job on this host is refused as already running", {
  job <- status_job()
  .write_status(.run_files(job)$status, state = "running", pid = Sys.getpid(), host = Sys.info()[["nodename"]])
  ck <- .check_run_state(job)
  expect_false(ck$ok)
  expect_match(ck$message, "already running", fixed = TRUE)
})

test_that("quarto refuses a QUARTO_R that names another R", {
  withr::local_envvar(QUARTO_R = "/usr/lib/R/bin")
  testthat::local_mocked_bindings(.r_home = function() "/opt/R/4.5.3/lib/R/bin", .quarto_found = function() TRUE)
  ck <- .check_quarto()
  expect_false(ck$ok)
  expect_match(ck$message, "^quarto: QUARTO_R")
})

test_that("quarto refuses a missing CLI and passes a matching QUARTO_R", {
  testthat::local_mocked_bindings(.quarto_found = function() FALSE)
  expect_match(.check_quarto()$message, "cannot be found")
  withr::local_envvar(QUARTO_R = "/opt/R/4.5.3/lib/R/bin")
  testthat::local_mocked_bindings(.r_home = function() "/opt/R/4.5.3/lib/R/bin", .quarto_found = function() TRUE)
  expect_true(.check_quarto()$ok)
})

# A second job in the study, recorded running on lri-r03 with a fit stage three of seven and an hour into 1 of 3 steps.
other_running_job <- function(root, name = "nb.boostmtree.x.boost.qmd", dir = "analyses", host = "lri-r03", age_min = 0) {
  job <- file.path(root, dir, name)
  dir.create(dirname(job), recursive = TRUE, showWarnings = FALSE)
  writeLines("---\ntitle: x\n---", job)
  now <- Sys.time()
  .write_status(.run_files(job)$status, state = "running", pid = 1L, host = host, started = .stamp(now - 7200))
  .write_status(.run_files(job)$progress, pid = 1L, host = host, started = .stamp(now - 7200),
                updated = .stamp(now - age_min * 60), stage = "fit", stage_index = 3L, stage_count = 7L,
                stage_started = .stamp(now - 3600), step = 1L, steps = 3L, unit = "fold",
                step_started = .stamp(now - 3600 - age_min * 60), step_base = 0L, stages = c("a", "b", "fit"))
  job
}

test_that("study_render refuses another job running in the study and names it", {
  root <- lock_study()
  mine <- file.path(root, "analyses", "mine.qmd")
  writeLines("---\ntitle: x\n---", mine)
  other <- other_running_job(root)
  ck <- .check_study_render(mine, root)
  expect_false(ck$ok)
  expect_match(ck$message, "^study_render: another job is rendering in this study: analyses/nb.boostmtree.x.boost.qmd")
  expect_true(ck$waitable)  # a live render ends by itself, so run_job(queue = TRUE) waits for it
  expect_match(ck$message, "on lri-r03", fixed = TRUE)
  expect_match(ck$message, "in stage fit (3 of 7)", fixed = TRUE)
  expect_match(ck$message, "about (2h00m|1h59m) left")
  expect_match(ck$fix, 'hvtiRtemplates::job_status("analyses/nb.boostmtree.x.boost.qmd")', fixed = TRUE)
  expect_match(ck$fix, 'hvtiRtemplates::cancel_job("analyses/nb.boostmtree.x.boost.qmd")', fixed = TRUE)
  expect_true(file.exists(other))
})

test_that("study_render reports stale progress instead of a time left", {
  root <- lock_study()
  mine <- file.path(root, "analyses", "mine.qmd")
  other_running_job(root, age_min = 120)
  ck <- .check_study_render(mine, root)
  expect_match(ck$message, "has not moved for over 30 minutes", fixed = TRUE)
  expect_no_match(ck$message, "left", fixed = TRUE)
})

test_that("study_render blocks on a submission on another host, and says how to clear one that died there", {
  root <- lock_study()
  mine <- file.path(root, "analyses", "mine.qmd")
  other <- file.path(root, "analyses", "queued.qmd")
  writeLines("---\ntitle: x\n---", other)
  .write_status(.run_files(other)$status, state = "submitted", submitted = .stamp(Sys.time() - 600),
                marker = "PSabc123_1", host = "lri-r06")
  ck <- .check_study_render(mine, root)
  expect_false(ck$ok)
  expect_match(ck$message, "analyses/queued.qmd, submitted 10m", fixed = TRUE)
  expect_match(ck$message, "on lri-r06 and not started yet", fixed = TRUE)
  expect_match(ck$fix, "no longer clears itself", fixed = TRUE)
  expect_match(ck$fix, 'other_host = "abandon"', fixed = TRUE)
  expect_no_match(ck$fix, "Wait for it to start", fixed = TRUE)
})

test_that("study_render names every running job", {
  root <- lock_study()
  mine <- file.path(root, "analyses", "mine.qmd")
  other_running_job(root, "a.qmd")
  other_running_job(root, "b.qmd", dir = "graphs")
  ck <- .check_study_render(mine, root)
  expect_match(ck$message, "analyses/a.qmd", fixed = TRUE)
  expect_match(ck$message, "graphs/b.qmd", fixed = TRUE)
})

test_that("study_render refuses another job freshly submitted and not started yet", {
  root <- lock_study()
  mine <- file.path(root, "analyses", "mine.qmd")
  writeLines("---\ntitle: x\n---", mine)
  other <- file.path(root, "analyses", "a.qmd")
  writeLines("---\ntitle: x\n---", other)
  .write_status(.run_files(other)$status, state = "submitted", submitted = .stamp())
  ck <- .check_study_render(mine, root)
  expect_false(ck$ok)
  expect_match(ck$message, "^study_render: another job is about to render in this study: analyses/a.qmd, submitted")
  expect_match(ck$fix, 'hvtiRtemplates::job_status("analyses/a.qmd")', fixed = TRUE)
  expect_no_match(ck$fix, "cancel_job", fixed = TRUE)   # cancel_job() refuses a submit that has not started
  # A submit older than two minutes reads vanished, so it no longer blocks.
  .write_status(.run_files(other)$status, state = "submitted", submitted = .stamp(Sys.time() - 600))
  expect_true(.check_study_render(mine, root)$ok)
})

test_that("study_render leaves the job's own run to run_state", {
  root <- lock_study()
  mine <- other_running_job(root, "mine.qmd")
  expect_true(.check_study_render(mine, root)$ok)
})

test_that("study_render passes for a finished job and for a study with no other jobs", {
  root <- lock_study()
  mine <- file.path(root, "analyses", "mine.qmd")
  expect_true(.check_study_render(mine, root)$ok)
  other <- file.path(root, "analyses", "done.qmd")
  writeLines("---\ntitle: x\n---", other)
  .write_status(.run_files(other)$status, state = "finished", pid = 1L, elapsed_s = 5L)
  expect_true(.check_study_render(mine, root)$ok)
})

test_that("study_render does not scan renv, .git or .hvtiR", {
  root <- lock_study()
  mine <- file.path(root, "analyses", "mine.qmd")
  other_running_job(root, "hidden.qmd", dir = "renv/library")
  other_running_job(root, "hidden.qmd", dir = ".git")
  expect_true(.check_study_render(mine, root)$ok)
})

test_that("study_render survives an unreadable status file", {
  root <- lock_study()
  mine <- file.path(root, "analyses", "mine.qmd")
  bad <- other_running_job(root, "bad.qmd")
  writeLines("", .run_files(bad)$status)
  expect_true(.check_study_render(mine, root)$ok)
})

test_that("study_render refuses a live render lock with no running job, and passes a dead owner", {
  root <- lock_study()
  mine <- file.path(root, "analyses", "mine.qmd")
  lock <- .provenance_lock_path(root)
  dir.create(lock, recursive = TRUE)
  jsonlite::write_json(list(pid = 4242L, created = "1.000000"), file.path(lock, "owner.json"), auto_unbox = TRUE)
  testthat::local_mocked_bindings(.provenance_owner_alive = function(owner) TRUE)
  ck <- .check_study_render(mine, root)
  expect_false(ck$ok)
  expect_match(ck$message, "process 4242", fixed = TRUE)
  expect_true(dir.exists(lock))
  testthat::local_mocked_bindings(.provenance_owner_alive = function(owner) FALSE)
  expect_true(.check_study_render(mine, root)$ok)
})

test_that("study_render names the jobs and user a lock holder outside run_job() recorded", {
  # The 2026-11-23 training: a blocked job should say which job holds the lock.
  root <- lock_study()
  mine <- file.path(root, "analyses", "mine.qmd")
  lock <- .provenance_lock_path(root)
  dir.create(lock, recursive = TRUE)
  owner <- list(pid = 4242L, created = "1.000000")
  jsonlite::write_json(owner, file.path(lock, "owner.json"), auto_unbox = TRUE)
  testthat::local_mocked_bindings(.provenance_owner_alive = function(owner) TRUE)
  expect_match(.check_study_render(mine, root)$message, "so its job is not known", fixed = TRUE)
  jsonlite::write_json(c(owner, list(jobs = list("distributions/ac.dead.hz.qmd"), user = "jdoe")),
                       file.path(lock, "about.json"), auto_unbox = TRUE)
  ck <- .check_study_render(mine, root)
  expect_false(ck$ok)
  expect_true(ck$waitable)
  expect_match(ck$message, "(process 4242, rendering distributions/ac.dead.hz.qmd for jdoe), started outside run_job().",
               fixed = TRUE)
  expect_no_match(ck$message, "not known", fixed = TRUE)
  # A note left by an earlier render names the wrong one, so it is not read.
  jsonlite::write_json(list(pid = 9L, created = "2.000000", jobs = list("x.qmd"), user = "jdoe"),
                       file.path(lock, "about.json"), auto_unbox = TRUE)
  expect_match(.check_study_render(mine, root)$message, "so its job is not known", fixed = TRUE)
})

test_that("study_render refuses a claim left behind in the render lock, and names it, only once it is old", {
  root <- lock_study()
  mine <- file.path(root, "analyses", "mine.qmd")
  lock <- .provenance_lock_path(root)
  sentinel <- .provenance_takeover_path(lock)
  # A lock with no owner file: young, its render is only just recording itself.
  dir.create(lock, recursive = TRUE)
  expect_true(.check_study_render(mine, root)$ok)
  Sys.setFileTime(lock, Sys.time() - 600)
  ck <- .check_study_render(mine, root)
  expect_false(ck$ok)
  expect_false(ck$waitable)  # never clears by itself, so run_job(queue = TRUE) must not wait on it
  expect_match(ck$fix, paste("delete the directory", lock), fixed = TRUE)
  # A dead owner's lock with a takeover sentinel beside it.
  jsonlite::write_json(list(pid = 4242L, created = "1.000000"), file.path(lock, "owner.json"), auto_unbox = TRUE)
  testthat::local_mocked_bindings(.provenance_owner_alive = function(owner) FALSE)
  dir.create(sentinel)
  expect_true(.check_study_render(mine, root)$ok)
  Sys.setFileTime(sentinel, Sys.time() - 600)
  ck <- .check_study_render(mine, root)
  expect_false(ck$ok)
  expect_false(ck$waitable)
  expect_match(ck$fix, paste("delete the directory", sentinel), fixed = TRUE)
  # With no lock, a render creates one and never reads the sentinel.
  unlink(lock, recursive = TRUE)
  expect_true(.check_study_render(mine, root)$ok)
})

test_that("study_render refuses a render lock held on another host and names the host", {
  root <- lock_study()
  mine <- file.path(root, "analyses", "mine.qmd")
  lock <- .provenance_lock_path(root)
  dir.create(lock, recursive = TRUE)
  jsonlite::write_json(list(pid = 4242L, created = "1.000000", host = "elsewhere.invalid"),
                       file.path(lock, "owner.json"), auto_unbox = TRUE)
  ck <- .check_study_render(mine, root)
  expect_false(ck$ok)
  expect_match(ck$message, "process 4242 on elsewhere.invalid", fixed = TRUE)
  expect_match(ck$fix, paste("delete the directory", lock), fixed = TRUE)
})

test_that("study_render copes with a study root holding regex metacharacters", {
  root <- lock_study()
  odd <- file.path(dirname(root), "st(udy)+1")
  file.rename(root, odd)
  mine <- file.path(odd, "analyses", "mine.qmd")
  other_running_job(odd)
  ck <- .check_study_render(mine, odd)
  expect_false(ck$ok)
  expect_match(ck$message, "in this study: analyses/nb.boostmtree", fixed = TRUE)
})

test_that("study_render does not follow a symlinked directory", {
  skip_on_os("windows")
  root <- lock_study()
  mine <- file.path(root, "analyses", "mine.qmd")
  file.symlink(root, file.path(root, "analyses", "loop"))
  elsewhere <- withr::local_tempdir()
  other_running_job(elsewhere, "linked.qmd", dir = ".")
  file.symlink(elsewhere, file.path(root, "graphs"))
  expect_true(.check_study_render(mine, root)$ok)
})

test_that("study_render names a job whose .qmd is missing, with its relative path", {
  root <- lock_study()
  mine <- file.path(root, "analyses", "mine.qmd")
  orphan <- file.path(root, "analyses", "gone.qmd")
  .write_status(.run_files(orphan)$status, state = "running", pid = 1L, host = "lri-r03", started = .stamp())
  ck <- .check_study_render(mine, root)
  expect_match(ck$message, "in this study: analyses/gone.qmd", fixed = TRUE)
  # and its own orphan files are not another job
  .write_status(.run_files(mine)$status, state = "running", pid = 1L, host = "lri-r03", started = .stamp())
  unlink(.run_files(orphan)$status)
  expect_true(.check_study_render(mine, root)$ok)
})

test_that("study_render sends a stale other-host job through confirm-then-abandon", {
  root <- lock_study()
  mine <- file.path(root, "analyses", "mine.qmd")
  other <- other_running_job(root, age_min = 120)
  # Keep the helper's start stamp: a fresh one can land a second later, and progress that began before its run is
  # read as a leftover and dropped, so the job no longer looks stale (#590).
  started <- yaml::read_yaml(.run_files(other)$status)$started
  .write_status(.run_files(other)$status, state = "running", pid = 1L, host = "lri-r03", started = started,
                marker = "PSabc123_1")
  ck <- .check_study_render(mine, root)
  expect_match(ck$fix, 'hvtiRtemplates::job_status("analyses/nb.boostmtree.x.boost.qmd")', fixed = TRUE)
  expect_match(ck$fix, "ps eww -u $USER | grep PSabc123_1", fixed = TRUE)
  expect_match(ck$fix, "other_host = \"abandon\"", fixed = TRUE)
  expect_lt(regexpr("grep", ck$fix, fixed = TRUE), regexpr("cancel_job(", ck$fix, fixed = TRUE))
  expect_no_match(ck$fix, "Wait for it", fixed = TRUE)
})

test_that("run_state refuses a fresh submission", {
  job <- status_job()
  .write_status(.run_files(job)$status, state = "submitted", submitted = .stamp())
  ck <- .check_run_state(job)
  expect_false(ck$ok)
  expect_match(ck$message, "already submitted", fixed = TRUE)
})

test_that("study_render copes with a stale running job that records no host", {
  skip_on_os("windows")
  root <- lock_study()
  mine <- file.path(root, "analyses", "mine.qmd")
  other <- file.path(root, "analyses", "nohost.qmd")
  writeLines("---\ntitle: x\n---", other)
  now <- Sys.time()
  .write_status(.run_files(other)$progress, pid = 1L, started = .stamp(now - 7200), updated = .stamp(now - 7200),
                stage = "fit", stage_index = 1L, stage_count = 2L, stages = c("fit", "b"))
  ck <- expect_no_error(.check_study_render(mine, root))
  expect_false(ck$ok)
  expect_match(ck$fix, 'hvtiRtemplates::cancel_job("analyses/nohost.qmd")', fixed = TRUE)
  expect_no_match(ck$fix, "other_host", fixed = TRUE)
})

test_that("the abandon route for a job on this host is a plain cancel", {
  job <- status_job()
  fix <- .abandon_route(list(host = Sys.info()[["nodename"]], marker = "PSabc123_1"), job)
  expect_no_match(fix, "hvti ", fixed = TRUE)
  # The path as the R string literal the hint prints: on Windows its backslashes are escaped.
  expect_match(fix, paste0("hvtiRtemplates::cancel_job(", encodeString(job, quote = '"'), ")"), fixed = TRUE)
  expect_no_match(fix, "other_host", fixed = TRUE)
  expect_no_match(fix, "confirm", fixed = TRUE)
  expect_match(.abandon_route(list(host = NULL), job), paste0("hvtiRtemplates::cancel_job(", encodeString(job, quote = '"'), ")"),
               fixed = TRUE)
})

test_that("render_r names both R versions when the submitter recorded its own", {
  skip_on_os("windows")
  testthat::local_mocked_bindings(.r_home = function() "/usr/lib/R/bin", .session_r = function() numeric_version("4.4.1"))
  ck <- .check_render_r(expected = "/opt/R/4.5.3/lib/R/bin", expected_version = "4.5.3")
  expect_match(ck$message, paste0("Quarto ran this render on R 4.4.1 (/usr/lib/R/bin), not the R that submitted it, ",
                                  "R 4.5.3 (/opt/R/4.5.3/lib/R/bin)."), fixed = TRUE)
  ck <- .check_render_r(expected = "/opt/R/4.5.3/lib/R/bin", expected_version = "")
  expect_match(ck$message, "on /usr/lib/R/bin, not the R that submitted it, /opt/R/4.5.3/lib/R/bin.", fixed = TRUE)
})

test_that("quarto accepts a QUARTO_R naming this R in another spelling", {
  top <- withr::local_tempdir()
  home <- file.path(top, "opt", "R", "4.5.3", "lib", "R")
  dir.create(file.path(home, "bin"), recursive = TRUE)
  dir.create(file.path(top, "opt", "R", "4.5.3", "bin"))
  file.create(file.path(top, "opt", "R", "4.5.3", "bin", "Rscript"))
  file.create(file.path(home, "bin", "Rscript"))
  testthat::local_mocked_bindings(.r_home = function() file.path(home, "bin"), .quarto_found = function() TRUE)
  for (q in c(file.path(top, "opt", "R", "4.5.3", "bin"), file.path(top, "opt", "R", "4.5.3", "bin", "Rscript"),
              home, file.path(home, "bin", "Rscript"), file.path(home, "bin"))) {
    withr::local_envvar(QUARTO_R = q)
    expect_true(.check_quarto()$ok, label = q)
  }
  withr::local_envvar(QUARTO_R = file.path(top, "usr", "lib", "R", "bin"))
  expect_false(.check_quarto()$ok)
})

test_that("quarto says when the quarto R package is not installed", {
  testthat::local_mocked_bindings(.quarto_pkg = function() FALSE, .quarto_found = function() FALSE)
  ck <- .check_quarto()
  expect_false(ck$ok)
  expect_match(ck$message, "the quarto R package is not installed", fixed = TRUE)
  # No lock to read, so quarto is unrecorded: install it, then record it (#612).
  expect_match(ck$fix, 'renv::install("quarto")', fixed = TRUE)
  expect_no_match(ck$fix, "administrator", fixed = TRUE)
})

test_that("run_state names the job by its path from the study root", {
  root <- lock_study()
  job <- file.path(root, "analyses", "x.qmd")
  writeLines("---\ntitle: x\n---", job)
  .write_status(.run_files(job)$status, state = "submitted", submitted = .stamp())
  ck <- .check_run_state(job, root)
  expect_match(ck$fix, 'hvtiRtemplates::job_status("analyses/x.qmd")', fixed = TRUE)
  expect_match(ck$fix, 'hvtiRtemplates::cancel_job("analyses/x.qmd")', fixed = TRUE)
  expect_no_match(ck$fix, "<job>", fixed = TRUE)
})

# An editor render that errored: a progress file and no .run.yml, recorded on another host.
progress_only_job <- function(root, host = "lri-r03", age_min = 120) {
  job <- file.path(root, "analyses", "editor.qmd")
  writeLines("---\ntitle: x\n---", job)
  now <- Sys.time()
  .write_status(.run_files(job)$progress, pid = 1L, host = host, started = .stamp(now - 7200),
                updated = .stamp(now - age_min * 60), stage = "fit", stage_index = 1L, stage_count = 2L,
                stages = c("fit", "b"))
  job
}

test_that("study_render notes, and does not refuse, a stale progress-only render on another host", {
  root <- lock_study()
  mine <- file.path(root, "analyses", "mine.qmd")
  progress_only_job(root)
  ck <- .check_study_render(mine, root)
  expect_true(ck$ok)
  expect_match(ck$note, "analyses/editor.qmd", fixed = TRUE)
  expect_match(ck$note, "other_host = \"abandon\"", fixed = TRUE)
  expect_match(ck$note, "no submit_job() run in progress", fixed = TRUE)
  expect_no_match(ck$note, "no .run.yml", fixed = TRUE)
})

test_that("study_render still refuses a live progress-only render, and a stale submitted one", {
  root <- lock_study()
  mine <- file.path(root, "analyses", "mine.qmd")
  progress_only_job(root, age_min = 0)
  ck <- .check_study_render(mine, root)
  expect_false(ck$ok)
  expect_true(ck$waitable)
  root <- lock_study()
  mine <- file.path(root, "analyses", "mine.qmd")
  other_running_job(root, age_min = 120)
  ck <- .check_study_render(mine, root)
  expect_false(ck$ok)
  expect_false(ck$waitable)  # stale on another host: it needs a person, not a wait
})

test_that("a submission on another host is waited on while young, and not once it is past the two minutes", {
  root <- lock_study()
  mine <- file.path(root, "analyses", "mine.qmd")
  job <- file.path(root, "analyses", "far.qmd")
  writeLines("---\ntitle: x\n---", job)
  # Seconds old on another host: it is still starting there, and will run and end.
  .write_status(.run_files(job)$status, state = "submitted", submitted = .stamp(Sys.time() - 10),
                marker = "PSHVTI1_1", host = "elsewhere.invalid")
  ck <- .check_study_render(mine, root)
  expect_false(ck$ok)
  expect_true(ck$waitable)
  # Past two minutes without starting, it cannot be looked for from here and does not clear itself.
  .write_status(.run_files(job)$status, state = "submitted", submitted = .stamp(Sys.time() - 600),
                marker = "PSHVTI1_1", host = "elsewhere.invalid")
  ck <- .check_study_render(mine, root)
  expect_false(ck$ok)
  expect_false(ck$waitable)
  expect_match(ck$fix, "has not started on elsewhere.invalid within two minutes", fixed = TRUE)
})

test_that("a stale other-host job without a marker is told to confirm once, not twice", {
  root <- lock_study()
  mine <- file.path(root, "analyses", "mine.qmd")
  other_running_job(root, age_min = 120)
  fix <- .check_study_render(mine, root)$fix
  expect_identical(lengths(regmatches(fix, gregexpr("job_status(", fix, fixed = TRUE))), 1L)
  expect_match(fix, 'hvtiRtemplates::job_status("analyses/nb.boostmtree.x.boost.qmd")', fixed = TRUE)
})

test_that("study_render notes an editor render that errored after an earlier submit_job() run finished", {
  root <- lock_study()
  mine <- file.path(root, "analyses", "mine.qmd")
  job <- file.path(root, "analyses", "editor.qmd")
  writeLines("---\ntitle: x\n---", job)
  at <- function(x) .stamp(as.POSIXct(x, tz = "UTC"))
  .write_status(.run_files(job)$status, state = "finished", pid = 1L, host = "lri-r03", started = at("2026-10-19 09:00"),
                ended = at("2026-10-19 10:00"), exit_code = 0L, elapsed_s = 3600L)
  .write_status(.run_files(job)$progress, pid = 2L, host = "lri-r03", started = at("2026-10-20 09:00"),
                updated = at("2026-10-20 09:05"), stage = "fit", stage_index = 1L, stage_count = 2L, stages = c("fit", "b"))
  expect_identical(job_status(job, quiet = TRUE)$state, "running")
  ck <- .check_study_render(mine, root)
  expect_true(ck$ok)
  expect_match(ck$note, "analyses/editor.qmd", fixed = TRUE)
})

test_that("r_version refuses a session that is not using this study's renv library", {
  root <- lock_study(r = "4.5.3")
  dir.create(file.path(root, "renv"))
  file.create(file.path(root, "renv", "activate.R"))
  elsewhere <- withr::local_tempdir()
  testthat::local_mocked_bindings(.session_r = function() numeric_version("4.5.3"), .renv_project = function() elsewhere)
  ck <- .check_r_version(root)
  expect_false(ck$ok)
  expect_match(ck$message, "^r_version: this session is not using this study's renv library")
  expect_match(ck$message, "the package check and the render would read different libraries", fixed = TRUE)
  expect_match(ck$fix, 'hvtiRtemplates::run_job("<job>")', fixed = TRUE)
  expect_no_match(ck$fix, "hvti ", fixed = TRUE)
  testthat::local_mocked_bindings(.renv_project = function() "")
  expect_false(.check_r_version(root)$ok)   # renv/activate.R, but this session never activated it
  testthat::local_mocked_bindings(.renv_project = function() root)
  expect_true(.check_r_version(root)$ok)    # hvti's route: Rscript in the root, where .Rprofile activates renv
})

test_that("r_version passes a study with no renv directory, whatever RENV_PROJECT says", {
  root <- lock_study(r = "4.5.3")
  testthat::local_mocked_bindings(.session_r = function() numeric_version("4.5.3"), .renv_project = function() "")
  expect_true(.check_r_version(root)$ok)
})

test_that("the installed version is read only from .libPaths(), not from a namespace loaded from elsewhere", {
  skip_on_cran()
  src <- file.path(withr::local_tempdir(), "hvtiprobe")
  dir.create(file.path(src, "R"), recursive = TRUE)
  writeLines(c("Package: hvtiprobe", "Version: 0.0.1", "Title: Probe", "Description: Probe package.",
               "License: MIT", "Encoding: UTF-8", "Authors@R: person('A', 'B', role = c('aut', 'cre'), email = 'a@b.c')"),
             file.path(src, "DESCRIPTION"))
  writeLines("probe <- function() 1", file.path(src, "R", "probe.R"))
  writeLines("export(probe)", file.path(src, "NAMESPACE"))
  lib <- withr::local_tempdir()
  out <- system2(file.path(R.home("bin"), "R"), c("CMD", "INSTALL", "--no-test-load", "-l", shQuote(lib), shQuote(src)),
                 stdout = TRUE, stderr = TRUE)
  expect_true(dir.exists(file.path(lib, "hvtiprobe")), info = paste(out, collapse = "\n"))
  loadNamespace("hvtiprobe", lib.loc = lib)
  withr::defer(unloadNamespace("hvtiprobe"))
  expect_false(lib %in% .libPaths())
  expect_identical(.installed_version("hvtiprobe"), NA_character_)
  expect_identical(.installed_version("no.such.package.xyz"), NA_character_)
  expect_identical(.installed_version("testthat"), as.character(utils::packageVersion("testthat")))
})

test_that("a lock on another node is held while its heartbeat moves, and not once it stops", {
  root <- withr::local_tempdir()
  lock <- .provenance_lock_path(root)
  dir.create(lock, recursive = TRUE)
  owner <- list(pid = 101L, created = "1.000000", host = "elsewhere.invalid")
  # No heartbeat: a lock from an older release proves nothing, and only a person can clear it.
  expect_true(.provenance_lock_held(owner, lock))
  expect_match(.provenance_lock_hint(owner, lock), "delete the directory", fixed = TRUE)
  beat <- .provenance_heartbeat_path(lock, owner)
  file.create(beat)
  expect_true(.provenance_lock_held(owner, lock))
  expect_null(.provenance_lock_hint(owner, lock))
  Sys.setFileTime(beat, Sys.time() - 3600)
  expect_false(.provenance_lock_held(owner, lock))
  # On this host the process itself answers, whatever the file says.
  mine <- owner
  mine$host <- Sys.info()[["nodename"]]
  # Another owner's heartbeat says nothing about this one.
  other <- owner
  other$pid <- 202L
  file.create(.provenance_heartbeat_path(lock, other))
  expect_false(.provenance_lock_held(owner, lock))
  testthat::local_mocked_bindings(.provenance_owner_alive = function(owner) TRUE)
  expect_true(.provenance_lock_held(mine, lock))
})

test_that("a stopped heartbeat on another node gives up the lock to the next render", {
  root <- withr::local_tempdir()
  lock <- .provenance_lock_path(root)
  dir.create(lock, recursive = TRUE)
  dead <- list(pid = 101L, created = "1.000000", host = "elsewhere.invalid")
  jsonlite::write_json(dead, file.path(lock, "owner.json"), auto_unbox = TRUE)
  beat <- .provenance_heartbeat_path(lock, dead)
  file.create(beat)
  expect_error(.acquire_provenance_lock(root), "Another Quarto render is in progress", fixed = TRUE)
  Sys.setFileTime(beat, Sys.time() - 3600)
  expect_true(.acquire_provenance_lock(root))
  expect_identical(jsonlite::read_json(file.path(lock, "owner.json")), .provenance_render_owner())
  .release_provenance_lock(root)
})

test_that("the heartbeat moves while its owner lives, and a writer that fails leaves no file", {
  skip_on_os("windows")
  lock <- file.path(withr::local_tempdir(), "lock")
  dir.create(lock)
  # This R session is the owner: its loops end when the session does.
  owner <- list(pid = Sys.getpid(), created = "1.000000")
  expect_true(.start_provenance_heartbeat(lock, owner, every = 0.2))
  beat <- .provenance_heartbeat_path(lock, owner)
  Sys.setFileTime(beat, Sys.time() - 3600)
  Sys.sleep(1)
  expect_false(.provenance_heartbeat_stopped(lock, owner))
  # A touch that fails: the file goes, which reads as alive rather than as a crash.
  shim <- withr::local_tempdir()
  writeLines(c("#!/bin/sh", "exit 1"), file.path(shim, "touch"))
  Sys.chmod(file.path(shim, "touch"), "755")
  withr::local_path(shim)
  failing <- list(pid = Sys.getpid(), created = "2.000000")
  expect_true(.start_provenance_heartbeat(lock, failing, every = 0.2))
  Sys.setFileTime(.provenance_heartbeat_path(lock, failing), Sys.time() - 3600)
  Sys.sleep(1)
  expect_false(file.exists(.provenance_heartbeat_path(lock, failing)))
  expect_false(.provenance_heartbeat_stopped(lock, failing))
})

test_that("a heartbeat ends with its lock while the owner lives (#599)", {
  skip_on_os("windows")
  lock <- file.path(withr::local_tempdir(), "lock")
  dir.create(lock)
  # The owner is this session, which outlives the lock as a test suite's driver does. Before #599
  # the loop ran until the owner exited, leaving an `sh` and a `sleep 60` per lock a suite took.
  owner <- list(pid = Sys.getpid(), created = "3.000000")
  beat <- .provenance_heartbeat_path(lock, owner)
  loops <- function() {
    sum(vapply(ps::ps()$ps_handle, function(h) {
      cmd <- tryCatch(ps::ps_cmdline(h), error = function(e) character())
      any(grepl(beat, cmd, fixed = TRUE))
    }, logical(1)))
  }
  expect_true(.start_provenance_heartbeat(lock, owner))
  expect_identical(loops(), 1L)
  # Released and taken again within a poll: the path is the same, so only the token tells the
  # first loop the file is no longer its own. It ends, and leaves the new lock's file alone.
  unlink(lock, recursive = TRUE)
  dir.create(lock)
  expect_true(.start_provenance_heartbeat(lock, owner))
  Sys.sleep(2)
  expect_identical(loops(), 1L)
  expect_true(file.exists(beat))
  unlink(lock, recursive = TRUE)
  Sys.sleep(2)
  expect_identical(loops(), 0L)
})
