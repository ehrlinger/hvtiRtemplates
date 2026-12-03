test_that("template_list reports the ac job template", {
  tl <- template_list()
  expect_true("ac" %in% tl$prefix)
})

test_that("add_job replaces new_job in the public API", {
  exports <- getNamespaceExports("hvtiRtemplates")
  expect_true("add_job" %in% exports)
  expect_false("new_job" %in% exports)
})

test_that("job APIs name the grouping field subject", {
  expect_true("subject" %in% names(formals(add_job)))
  expect_true("subject" %in% names(formals(open_job)))
  expect_true("subject" %in% names(formals(migrate_job)))
  expect_false("endpoint" %in% names(formals(add_job)))
  expect_false("endpoint" %in% names(formals(open_job)))
  expect_false("endpoint" %in% names(formals(migrate_job)))
})

test_that("subjects remain safe filename fields", {
  dir <- tempfile("subject-field-")
  dir.create(file.path(dir, "distributions"), recursive = TRUE)
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)

  expect_error(add_job(prefix = "ac", subject = "../death", type = "hz", root = dir), "subject")
  expect_error(add_job(prefix = "ac", subject = "death-event", type = "hz", root = dir), "subject")
})

test_that("every template is free of study identifiers", {
  tl <- template_list()
  for (i in seq_len(nrow(tl))) {
    txt <- readLines(tl$file[[i]], warn = FALSE)
    expect_false(
      any(grepl("/studies/|preserve_root|lv_function|built[.]sas7bdat", txt)),
      label = paste("template", tl$name[[i]], "carries a study identifier")
    )
  }
})

test_that("no template prints a path into its report", {
  # A bare `MODEL_PATH` line auto-prints the absolute path, study folder included,
  # into a report that is shared. lm-binary did this until 1.3.0.
  tl <- template_list()
  for (i in seq_len(nrow(tl))) {
    txt <- readLines(tl$file[[i]], warn = FALSE)
    expect_false(
      any(grepl("^\\s*[A-Z_]*(PATH|DIR|FILE)[A-Z_]*\\s*$", txt)),
      label = paste("template", tl$name[[i]], "prints a path variable")
    )
  }
})

test_that("every template names the current job scaffolder", {
  tl <- template_list()
  for (i in seq_len(nrow(tl))) {
    txt <- readLines(tl$file[[i]], warn = FALSE)
    expect_false(
      any(grepl("new_job", txt, fixed = TRUE)),
      label = paste("template", tl$name[[i]], "mentions removed new_job()")
    )
  }
})

test_that("add_job preserves a legacy study layout", {
  dir <- tempfile("newjob-")
  dir.create(file.path(dir, "distributions"), recursive = TRUE)
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  out <- add_job(prefix = "ac", subject = "dead_pa", type = "hz", root = dir)
  expect_true(file.exists(out))
  expect_equal(out, file.path(dir, "distributions", "ac.dead_pa.hz.qmd"))
})

test_that("add_job follows a numbered study layout", {
  dir <- tempfile("addjob-numbered-")
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  suppressMessages(hvtiRutilities::study_setup(
    dir, study = "Numbered layout test", study_tracker_id = 1L, renv = FALSE
  ))

  out <- add_job(prefix = "ac", subject = "dead_pa", type = "hz", root = dir)

  expect_equal(
    out,
    file.path(dir, "20_distributions", "ac.dead_pa.hz.qmd")
  )
  config <- yaml::read_yaml(file.path(dir, "_quarto.yml"))
  expect_identical(tail(config$project$`pre-render`, 1L), .provenance_hook_command("pre"))
  expect_identical(tail(config$project$`post-render`, 1L), .provenance_hook_command("post"))
  expect_true(all(file.exists(file.path(dir, .provenance_hook_files()))))
})

test_that("add_job leaves no job when provenance hooks cannot be installed", {
  dir <- tempfile("addjob-malformed-quarto-")
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  suppressMessages(hvtiRutilities::study_setup(
    dir, study = "Malformed Quarto", study_tracker_id = 1L, renv = FALSE
  ))
  writeLines("project: [", file.path(dir, "_quarto.yml"))

  expect_error(add_job(prefix = "ac", subject = "dead_pa", type = "hz", root = dir), "_quarto[.]yml")
  expect_false(file.exists(file.path(dir, "20_distributions", "ac.dead_pa.hz.qmd")))
})

test_that("add_job rejects inline project mappings without installing hook files", {
  dir <- tempfile("addjob-inline-quarto-")
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  suppressMessages(hvtiRutilities::study_setup(
    dir, study = "Inline Quarto", study_tracker_id = 1L, renv = FALSE
  ))
  config_path <- file.path(dir, "_quarto.yml")
  writeLines("project: {type: default}", config_path)
  before <- readLines(config_path, warn = FALSE)

  expect_error(
    add_job(prefix = "ac", subject = "dead_pa", type = "hz", root = dir),
    "inline project mappings"
  )

  expect_identical(readLines(config_path, warn = FALSE), before)
  expect_false(any(file.exists(file.path(dir, .provenance_hook_files()))))
  expect_false(file.exists(file.path(dir, "20_distributions", "ac.dead_pa.hz.qmd")))
})

test_that("add_job refuses a mixed study layout", {
  dir <- tempfile("addjob-mixed-")
  dir.create(file.path(dir, "distributions"), recursive = TRUE)
  dir.create(file.path(dir, "30_analyses"), recursive = TRUE)
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)

  expect_error(add_job(prefix = "ac", subject = "dead_pa", type = "hz", root = dir), "mixed")
  expect_false(file.exists(file.path(
    dir,
    "distributions",
    "ac.dead_pa.hz.qmd"
  )))
})

test_that("add_job distinguishes two analysis types over one subject", {
  # This is the collision the type field exists to prevent. A death-hazard set
  # and a death-RFS set share the same Kaplan-Meier upstream, so keyed on
  # subject alone both would be `ac.dead_pa.qmd` -- two sets, one file.
  dir <- tempfile("newjob-")
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  a <- add_job(prefix = "ac", subject = "dead_pa", type = "hz", root = dir)
  b <- add_job(prefix = "ac", subject = "dead_pa", type = "rfs", root = dir)
  expect_false(a == b)
  expect_true(all(file.exists(c(a, b))))

  # Certifying the paths differ is not enough: add_job() writes subject/type
  # into the FILENAME, and a body that still says the template's placeholder
  # values silently resolves set_path() into the OTHER set's directory. Each
  # written file's SUBJECT/TYPE declarations must match its own name.
  for (path in c(a, b)) {
    fields <- hvtiRtemplates:::.job_name_fields(path)
    txt <- readLines(path, warn = FALSE)
    declared_subject <- sub('^SUBJECT <- "(.*)"$', "\\1", grep("^SUBJECT <- ", txt, value = TRUE))
    declared_type     <- sub('^TYPE\\s+<- "(.*)"$', "\\1", grep("^TYPE\\s+<- ", txt, value = TRUE))
    expect_equal(declared_subject, fields[[1L]], label = paste("declared SUBJECT in", path))
    expect_equal(declared_type, fields[[2L]], label = paste("declared TYPE in", path))
  }
})

test_that("add_job errors when the template lacks the SUBJECT/TYPE marker lines", {
  # `.set_markers()` must fail loudly rather than hand back a job that looks
  # scaffolded but silently kept whatever the fake template happened to say.
  fake_template <- tempfile("fake-template-", fileext = ".qmd")
  # It has a setup chunk (add_job() reads its packages first) but no SUBJECT/TYPE lines.
  writeLines(c("---", "title: fake", "---", "no markers here",
               "```{r}", "#| label: setup", "library(hvtiRutilities)", "```"), fake_template)
  on.exit(unlink(fake_template), add = TRUE)

  # Mirrors template_list()'s real columns, `qualifier` included. A mock that
  # is narrower than the function it stands in for passes while the real code
  # path breaks.
  fake_tl <- data.frame(
    name = "zz", prefix = "zz", qualifier = NA_character_,
    folder = "distributions", file = fake_template,
    stringsAsFactors = FALSE
  )
  testthat::local_mocked_bindings(template_list = function() fake_tl, .package = "hvtiRtemplates")

  dir <- tempfile("newjob-")
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  expect_error(add_job(prefix = "zz", subject = "dead_pa", type = "hz", root = dir), "SUBJECT")

  # The failure is after the copy, so the defect Finding 1 exists to prevent
  # -- a job named for one set but declaring the template's placeholder set
  # -- must not survive: the partially-written file must be gone, not just
  # the error raised.
  out <- file.path(dir, "distributions", "zz.dead_pa.hz.qmd")
  expect_false(file.exists(out))
})

test_that("add_job rejects subject/type shapes that would break the filename", {
  # `-` is the field separator and `.` separates the extension, so neither
  # may appear in `subject` or `type`; both must also be a single non-NA
  # string. Verified misbehavior this guards against: "" collapses a field,
  # NA writes the string "NA" into the path, character(0) recycles silently,
  # a length-2 vector reaches `if()` and errors opaquely, "dead-pa" adds a
  # fifth field, and "../esc" escapes the taxonomy folder.
  dir <- tempfile("newjob-")
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)

  expect_error(add_job(prefix = "ac", subject = "", type = "hz", root = dir), "subject")
  expect_error(add_job(prefix = "ac", subject = "dead_pa", type = "", root = dir), "type")
  expect_error(add_job(prefix = "ac", subject = NA_character_, type = "hz", root = dir), "subject")
  expect_error(add_job(prefix = "ac", subject = character(0), type = "hz", root = dir), "subject")
  expect_error(add_job(prefix = "ac", subject = c("a", "b"), type = "hz", root = dir), "subject")
  expect_error(add_job(prefix = "ac", subject = "dead-pa", type = "hz", root = dir), "subject")
  expect_error(add_job(prefix = "ac", subject = "../esc", type = "hz", root = dir), "subject")
})

test_that("add_job names a missing subject or type and shows the template's call", {
  # #224: a new user who leaves out `subject` or `type` got R's bare "argument
  # is missing, with no default". Neither field has a closed list in the
  # catalog -- both are the caller's choice -- so the message says that, gives
  # the pattern, and shows the template's own call from template_list() as a
  # worked example. Nothing is written.
  dir <- tempfile("newjob-")
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  ac_call <- template_list()$call[template_list()$name == "ac"]

  e <- expect_error(add_job(prefix = "ac", type = "hz", root = dir), "`subject` is missing")
  expect_match(conditionMessage(e), "^add_job\\(\\): ")
  expect_match(conditionMessage(e), "[A-Za-z0-9_]+", fixed = TRUE)
  expect_match(conditionMessage(e), ac_call, fixed = TRUE)

  e <- expect_error(add_job(prefix = "ac", subject = "death", root = dir), "`type` is missing")
  expect_match(conditionMessage(e), ac_call, fixed = TRUE)

  e <- expect_error(add_job(prefix = "ac", root = dir), "`subject` and `type` are missing")
  expect_match(conditionMessage(e), ac_call, fixed = TRUE)

  # A qualified template's example is its own row's call, not its prefix's first.
  gfup_call <- template_list()$call[template_list()$name == "dc.gfup"]
  e <- expect_error(add_job("dc-gfup", type = "eda", root = dir), "`subject` is missing")
  expect_match(conditionMessage(e), gfup_call, fixed = TRUE)

  # An unresolvable prefix still names the missing field, and points at the catalog.
  e <- expect_error(add_job(prefix = "zz", type = "hz", root = dir), "`subject` is missing")
  expect_match(conditionMessage(e), "template_list()$call", fixed = TRUE)

  # open_job() scaffolds through add_job() but checks its fields first, so it
  # needs the same message in its own name, before it looks for a study.
  e <- expect_error(open_job(prefix = "ac", type = "hz", root = dir), "^open_job\\(\\): `subject` is missing")
  expect_match(conditionMessage(e), ac_call, fixed = TRUE)

  expect_false(dir.exists(dir))
})

test_that("add_job refuses an unknown prefix, naming the valid ones", {
  dir <- tempfile("newjob-")
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  expect_error(add_job(prefix = "zz", subject = "dead_pa", type = "hz", root = dir), "ac")
})

test_that("add_job refuses to overwrite an existing job", {
  # A job file accumulates a study's edits; silently replacing one discards them.
  dir <- tempfile("newjob-")
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  add_job(prefix = "ac", subject = "dead_pa", type = "hz", root = dir)
  expect_error(add_job(prefix = "ac", subject = "dead_pa", type = "hz", root = dir), "already exists")
})

test_that("add_job refuses a dangling link where the job would go, and writes nothing through it", {
  # file.exists() is FALSE for a link whose target is missing, and file.copy() writes through it.
  skip_on_os("windows")            # a symbolic link needs a privilege there
  dir <- withr::local_tempdir("newjob-")
  first <- add_job(prefix = "ac", subject = "dead_pa", type = "hz", root = dir)
  unlink(first)
  outside <- file.path(withr::local_tempdir(), "escaped.qmd")
  file.symlink(outside, first)
  expect_error(add_job(prefix = "ac", subject = "dead_pa", type = "hz", root = dir), "already exists")
  expect_false(file.exists(outside))
  # The same at the job's name before 2026-10, which add_job() also refuses.
  unlink(first)
  legacy <- file.path(dirname(first), "dead_pa-hz-ac.qmd")
  file.symlink(outside, legacy)
  expect_error(add_job(prefix = "ac", subject = "dead_pa", type = "hz", root = dir), "its name before 2026-10")
  expect_false(file.exists(first))
})

test_that("add_job errors when the copy fails rather than returning a dead path", {
  # `file.copy()` reports failure by returning FALSE, not by erroring, so an
  # unchecked call hands back a path to a file that was never written. Provoke
  # a real failure by making the target directory read-only.
  skip_on_os("windows")            # POSIX mode bits do not govern writability
  skip_if(unname(Sys.info()["user"]) == "root")  # root ignores the mode bits

  dir <- tempfile("newjob-")
  dir.create(dir, recursive = TRUE)
  on.exit({
    Sys.chmod(dir, "700")
    unlink(dir, recursive = TRUE)
  }, add = TRUE)

  Sys.chmod(dir, "500")
  skip_if(file.access(dir, mode = 2) == 0, "directory is still writable")

  # `file.copy()` also warns ("cannot create file ... Permission denied") on its
  # way to returning FALSE. That warning is useful in real use; here it would
  # just leave the suite with a WARN, so only the error is under test.
  expect_error(suppressWarnings(add_job(prefix = "ac", subject = "dead_pa", type = "hz", root = dir)),
               "failed to write")
})

test_that("every template declares SUBJECT and TYPE markers", {
  # The markers are the interface: add_job() hard-stops for any template
  # lacking them (see .set_markers()), so the contract has to hold for every
  # template on disk, not just `ac` -- otherwise the next template to be
  # added could silently fail to scaffold.
  tl <- template_list()
  for (i in seq_len(nrow(tl))) {
    txt <- readLines(tl$file[[i]], warn = FALSE)
    info <- basename(tl$file[[i]])
    expect_equal(length(grep("^SUBJECT\\s+<- ", txt)), 1L, info = info)
    expect_equal(length(grep("^TYPE\\s+<- ", txt)), 1L, info = info)
    expect_equal(length(grep("^ENDPOINT\\s+<- ", txt)), 0L, info = info)
  }
})

test_that("the ac template resolves artifact paths from its set markers", {
  # A template that computes artifact paths from anything but SUBJECT/TYPE
  # would need a path edited by hand -- the mistake the markers exist to
  # prevent.
  txt <- readLines(template_path("ac"), warn = FALSE)
  expect_true(any(grepl("^set_path <- \\.job\\$set_path$", txt)))
  # .job_setup() builds set_path() from SUBJECT and TYPE, the set key.
  expect_match(paste(deparse(body(hvtiRtemplates:::.job_setup)), collapse = "\n"), "SUBJECT.*\"-\".*TYPE")
})

test_that("template artifact paths follow a numbered study layout", {
  root <- tempfile("template-paths-")
  on.exit(unlink(root, recursive = TRUE), add = TRUE)
  suppressMessages(hvtiRutilities::study_setup(
    root, study = "Template paths", study_tracker_id = 1L, renv = FALSE
  ))

  for (template in template_list()$file) {
    # The bd build job writes through study_dir() and has no set_path(): it
    # produces the study's dataset, not an artifact under SUBJECT-TYPE.
    if (basename(template) == "bd.qmd") next
    lines <- readLines(template, warn = FALSE)
    subject <- sub('^SUBJECT\\s+<- "(.*)"$', "\\1", grep("^SUBJECT\\s+<- ", lines, value = TRUE))
    type <- sub('^TYPE\\s+<- "(.*)"$', "\\1", grep("^TYPE\\s+<- ", lines, value = TRUE))
    env <- new.env(parent = globalenv())
    # Outside a render, setup finds the study from the working directory.
    withr::with_dir(root, utils::capture.output(env$set_path <- hvtiRtemplates:::.job_setup(subject, type, envir = env)$set_path))
    env$SUBJECT <- subject
    env$TYPE <- type
    env$.root <- root

    path <- env$set_path("estimates", "result.rds")

    expect_equal(
      path,
      file.path(root, "90_estimates",
                paste0(env$SUBJECT, "-", env$TYPE), "result.rds"),
      info = basename(template)
    )
  }
})

test_that("add_job writes the companion runner beside a bootstrap or hm job, and only there", {
  # The runner is a job of its own that runs first; the report reads its bag.
  expect_setequal(list.files(system.file("runners", package = "hvtiRtemplates")),
                  paste0(c("bl", "br", "bc", "bh", "hm"), "-runner.R"))
  dir <- tempfile("newjob-")
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  for (prefix in c("bl", "br", "bc", "bh", "hm")) {
    job <- add_job(prefix = prefix, subject = "dead_pa", type = "boot", root = dir)
    runner <- sub("[.]qmd$", ".runner.R", job)
    expect_identical(basename(runner), paste0(prefix, ".dead_pa.boot.runner.R"))
    expect_true(file.exists(runner), info = prefix)
    txt <- readLines(runner, warn = FALSE)
    expect_identical(grep("^SUBJECT <- ", txt, value = TRUE), "SUBJECT <- \"dead_pa\"", info = prefix)
    expect_identical(grep("^TYPE\\s+<- ", txt, value = TRUE), "TYPE    <- \"boot\"", info = prefix)
  }
  job <- add_job(prefix = "ac", subject = "dead_pa", type = "boot", root = dir)
  expect_false(any(grepl("[.]runner[.]R$", list.files(dirname(job)))))
  expect_length(list.files(dir, pattern = "[.]runner[.]R$", recursive = TRUE), 5L)
})

test_that("add_job refuses to overwrite an existing runner, and writes nothing", {
  # A runner accumulates a study's edits, as a job does.
  dir <- tempfile("newjob-")
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  job <- add_job(prefix = "bl", subject = "dead_pa", type = "boot", root = dir)
  runner <- sub("[.]qmd$", ".runner.R", job)
  writeLines("edited", runner)
  unlink(job)
  # Match the file name literally: a Windows path's backslashes would be read as regex escapes.
  expect_error(add_job(prefix = "bl", subject = "dead_pa", type = "boot", root = dir),
               paste0(basename(runner), "' already exists; refusing to overwrite"), fixed = TRUE)
  expect_false(file.exists(job))
  expect_identical(readLines(runner), "edited")
})

test_that("add_job refuses when only the job's runner remains under its pre-2026-10 name", {
  # The .qmd was removed but its edited runner survives under the dash spelling.
  # Writing a new runner beside it would leave the study's edits in the old one.
  # Raised by Codex on #277.
  dir <- tempfile("newjob-")
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  job <- add_job(prefix = "bl", subject = "dead_pa", type = "boot", root = dir)
  unlink(c(job, sub("[.]qmd$", ".runner.R", job)))
  legacy_runner <- file.path(dirname(job), "dead_pa-boot-bl-runner.R")
  writeLines("edited", legacy_runner)
  expect_error(add_job(prefix = "bl", subject = "dead_pa", type = "boot", root = dir),
               "dead_pa-boot-bl-runner.R', its name before 2026-10", fixed = TRUE)
  expect_false(file.exists(job))
  expect_false(file.exists(sub("[.]qmd$", ".runner.R", job)))
  expect_identical(readLines(legacy_runner), "edited")
})

test_that("add_job leaves neither file when the runner lacks its set markers", {
  bad_runner <- tempfile("runner-", fileext = ".R")
  writeLines("# no markers here", bad_runner)
  on.exit(unlink(bad_runner), add = TRUE)
  testthat::local_mocked_bindings(.runner_template = function(name) bad_runner, .package = "hvtiRtemplates")
  dir <- tempfile("newjob-")
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  expect_error(add_job(prefix = "bl", subject = "dead_pa", type = "boot", root = dir), "SUBJECT")
  expect_length(list.files(dir, pattern = "^bl[.]dead_pa[.]boot", recursive = TRUE), 0L)
})

test_that("add_job() and open_job() find the study from the working directory, or stop", {
  # dir = NULL walks up to _study.yml, so a call from inside a study's folders
  # writes into the study, and one from outside a study writes nothing.
  root <- withr::local_tempdir("dir-default-")
  suppressMessages(hvtiRutilities::study_setup(root, "Dir default", 1L, adopt = TRUE, cleanup = FALSE, renv = FALSE))
  sub <- hvtiRutilities::study_dir("descriptive", root)
  dir.create(sub, recursive = TRUE, showWarnings = FALSE)
  withr::with_dir(sub, job <- add_job("dc-gfup", subject = "cohort", type = "eda"))
  expect_identical(normalizePath(dirname(job)), normalizePath(sub))

  outside <- withr::local_tempdir("no-study-")
  withr::local_dir(outside)
  expect_error(add_job("dc-gfup", subject = "cohort", type = "eda"),
               "add_job\\(\\): the working directory is not inside a study")
  expect_error(open_job("dc-gfup", subject = "cohort", type = "eda"),
               "open_job\\(\\): the working directory is not inside a study")
  expect_length(list.files(outside, recursive = TRUE, all.files = TRUE, no.. = TRUE), 0L)
})

test_that("a malformed manifest is reported as itself, not as no study (#258)", {
  # The default-root helper used to rewrite every study_root() error as "not
  # inside a study", hiding a manifest that exists and only needs repair.
  root <- withr::local_tempdir("bad-manifest-")
  withr::local_dir(root)
  writeLines("{}", "_study.yml")
  e <- expect_error(add_job("dc-gfup", subject = "cohort", type = "eda"), "missing required key: study")
  expect_no_match(conditionMessage(e), "not inside a study")
  writeLines("study: [unclosed", "_study.yml")
  e <- expect_error(open_job("dc-gfup", subject = "cohort", type = "eda"), "Parser error")
  expect_no_match(conditionMessage(e), "not inside a study")
  expect_identical(sort(list.files(root, all.files = TRUE, no.. = TRUE)), "_study.yml")
})

test_that("add_job refuses a job whose old spelling already exists", {
  d <- file.path(withr::local_tempdir(), "study")
  invisible(suppressMessages(hvtiRutilities::study_setup(d, study = "Old spelling", study_tracker_id = 1L, renv = FALSE)))
  old <- file.path(hvtiRutilities::study_dir("distributions", d), "dead_pa-hz-ac.qmd")
  dir.create(dirname(old), recursive = TRUE, showWarnings = FALSE)
  file.copy(template_path("ac"), old)
  expect_error(add_job("ac", "dead_pa", "hz", root = d), "dead_pa-hz-ac.qmd", fixed = TRUE)
  expect_false(file.exists(file.path(dirname(old), "ac.dead_pa.hz.qmd")))
})

test_that("add_job asks the study for the template's packages before writing", {
  dir <- tempfile("addjob-need-")
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  suppressMessages(hvtiRutilities::study_setup(
    dir, study = "Need test", study_tracker_id = 1L, renv = FALSE
  ))
  seen <- NULL
  testthat::local_mocked_bindings(
    study_need = function(packages, root, caller, only_in_renv, ...) {
      seen <<- list(packages = packages, caller = caller, only_in_renv = only_in_renv)
      invisible(character(0))
    },
    .package = "hvtiRutilities"
  )
  add_job("rfc", "dead", "rfc", root = dir, qualifier = "fit")
  expect_identical(seen$packages, c("randomForestSRC", "ggRandomForests", "hvtiRutilities"))
  expect_identical(seen$caller, "add_job")
  expect_true(seen$only_in_renv)
})

test_that("add_job writes nothing when the study cannot get the packages", {
  dir <- tempfile("addjob-need-refused-")
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  dir.create(dir)  # an empty root, so any folder add_job() makes shows up
  testthat::local_mocked_bindings(
    study_need = function(...) stop("add_job(): needs randomForestSRC"),
    .package = "hvtiRutilities"
  )
  expect_error(add_job("rfc", "dead", "rfc", root = dir, qualifier = "fit"), "needs randomForestSRC")
  expect_length(list.files(dir, pattern = "dead", recursive = TRUE), 0L)
  expect_length(list.files(dir, recursive = TRUE, include.dirs = TRUE, all.files = TRUE), 0L)
})

test_that("add_job() opens the new job by default, and not with open = FALSE", {
  root <- file.path(withr::local_tempdir(), "study")
  suppressMessages(hvtiRutilities::study_setup(root, study = "Open", study_tracker_id = 1L, renv = FALSE))
  opened <- character()
  testthat::local_mocked_bindings(
    .open_in_editor = function(path) {
      opened <<- c(opened, path)
      invisible(path)
    },
    .package = "hvtiRtemplates"
  )
  out <- add_job("ac", subject = "dead", type = "eda", root = root)
  expect_identical(opened, out)
  expect_true(file.exists(out))

  add_job("ac", subject = "reop", type = "eda", root = root, open = FALSE)
  expect_identical(opened, out)
})
