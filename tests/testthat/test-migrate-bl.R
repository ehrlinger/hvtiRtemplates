# One of the slowest files in a CRAN-mode check, so it runs only with NOT_CRAN=true, as on CI and in devtools::test(),
# to keep R CMD check --as-cran under CRAN's 10-minute budget.
testthat::skip_on_cran()

# The bl converter reads a %BOOTREG call into the bl report and its runner.
# Every SAS job here is synthetic and written by the test.

bl_migrate <- function(sas, name = "bl.dead.screen.sas", root = NULL, .local_envir = parent.frame()) {
  if (is.null(root)) root <- migration_study_fixture(.local_envir = .local_envir)  # nolint: object_usage_linter.
  path <- file.path(root, "analyses", name)
  writeLines(sas, path)
  job <- suppressMessages(migrate_job(path, "dead", "screen", prefix = "bl", root = root))
  runner <- sub("[.]qmd$", ".runner.R", job)
  list(job = readLines(job, warn = FALSE), runner = readLines(runner, warn = FALSE),
       report = readLines(sub("[.]qmd$", "-migration.md", job), warn = FALSE), root = root)
}

bl_region <- function(lines, name) {
  first <- match(paste0("# MIGRATE-BEGIN: ", name), trimws(lines))
  last <- match(paste0("# MIGRATE-END: ", name), trimws(lines))
  lines[seq.int(first + 1L, last - 1L)]
}

bl_values <- function(out) {
  env <- new.env(parent = baseenv())
  for (name in c("bl-model", "bl-data", "bl-screen")) eval(parse(text = bl_region(out$runner, name)), env)
  eval(parse(text = bl_region(out$job, "bl-expect")), env)
  env
}

bl_section <- function(report, title) {
  at <- match(paste0("## ", title), report)
  end <- at + match(TRUE, startsWith(report[-seq_len(at)], "## "))
  report[seq.int(at + 1L, end - 1L)]
}

bl_lines <- function(section) as.integer(sub("^- line=([0-9]+);.*$", "\\1", grep("^- line=[0-9]+;", section, value = TRUE)))

bl_include <- "%inc '/programs/apps/sas/macro.library/bootstrap.models.sas';"

bl_job <- function(...) {
  c("* A synthetic bootstrap screen;", bl_include, "data screen; set built;", "run;", ...)
}

# A refusal keeps every region as the templates have it, and says why.
bl_refused <- function(out, reason, info = NULL) {
  testthat::expect_true(any(startsWith(trimws(bl_region(out$runner, "bl-screen")), "# EDIT:")), info = info)
  testthat::expect_true(any(startsWith(trimws(bl_region(out$runner, "bl-model")), "# EDIT:")), info = info)
  testthat::expect_true(any(grepl("EDIT:", bl_region(out$job, "bl-expect"), fixed = TRUE)), info = info)
  testthat::expect_true(any(grepl(reason, bl_section(out$report, "Unresolved"), fixed = TRUE)), info = info)
  testthat::expect_identical(bl_lines(bl_section(out$report, "Translated")), integer(), info = info)
}

test_that("a %BOOTREG call fills the runner's model, data and screen and the report's EXPECT_BOOT", {
  out <- bl_migrate(bl_job("%bootreg(model dead = age female bmi, in=screen, resampl=500, sle=0.2, sls=0.1, seed=17);"))
  env <- bl_values(out)
  expect_identical(env$OUTCOME, "dead")
  expect_identical(env$POOL, c("age", "female", "bmi"))
  expect_identical(env$DATASET, "built")
  expect_identical(env$N_REP, 500)
  expect_identical(env$SLE, 0.2)
  expect_identical(env$SLS, 0.1)
  expect_identical(env$SEED, 17)
  expect_identical(env$EXPECT_BOOT, 500)
  # The regions carry no marker; every other marker stays, FINISHED among them.
  for (name in c("bl-model", "bl-data", "bl-screen")) expect_false(any(grepl("EDIT:", bl_region(out$runner, name))))
  expect_false(any(grepl("EDIT:", bl_region(out$job, "bl-expect"))))
  expect_true(any(grepl("^FINISHED <- FALSE", out$runner)))
  expect_true(any(grepl("^# EDIT: the rows to screen", out$runner)))
  # The whole runner still parses, and names the set it was written for.
  expect_silent(parse(text = out$runner))
  expect_true(any(out$runner == "SUBJECT <- \"dead\""))
  expect_identical(bl_lines(bl_section(out$report, "Translated")), 5L)
  expect_true(2L %in% bl_lines(bl_section(out$report, "Ignored")))
  expect_true(all(c(3L, 4L) %in% bl_lines(bl_section(out$report, "Unresolved"))))
  expect_true(any(grepl("^Runner: bl[.]dead[.]screen[.]runner[.]R", out$report)))
})

test_that("the migration summary counts the runner's EDIT: markers with the report's", {
  root <- migration_study_fixture()
  path <- file.path(root, "analyses", "bl.dead.screen.sas")
  writeLines(bl_job("%bootreg(model dead = age female bmi, in=screen, resampl=500, sle=0.2, sls=0.1, seed=17);"), path)
  said <- character()
  job <- withCallingHandlers(migrate_job(path, "dead", "screen", prefix = "bl", root = root), message = function(m) {
    if (startsWith(conditionMessage(m), "migrate_job():")) said <<- conditionMessage(m)
    invokeRestart("muffleMessage")
  })
  markers <- function(file) sum(grepl("EDIT:", readLines(file, warn = FALSE), fixed = TRUE))
  runner <- sub("[.]qmd$", ".runner.R", job)
  expect_gt(markers(runner), 0L)
  expect_match(said, paste0(" ", markers(job) + markers(runner), " EDIT: markers left"), fixed = TRUE)
  # The report's Translated section is the count the line gives, as items, not SAS lines.
  report <- readLines(sub("[.]qmd$", "-migration.md", job), warn = FALSE)
  n <- length(grep("^- line=", bl_section(report, "Translated")))
  expect_match(said, paste0("bl carried ", n, " translated item", if (n == 1L) "," else "s,"), fixed = TRUE)
})

test_that("an omitted setting takes the macro's default, and a clock seed keeps the runner's", {
  out <- bl_migrate(bl_job("%bootreg(model dead = age, in=screen);"))
  env <- bl_values(out)
  expect_identical(env$N_REP, 1000)
  expect_identical(env$SLE, 0.1)
  expect_identical(env$SLS, 0.05)
  expect_identical(env$SEED, 20260101)
  expect_true(any(grepl("clock seed", bl_region(out$runner, "bl-screen"), fixed = TRUE)))
  # Upper case, spread over lines, and the default IN= read through the SET.
  out <- bl_migrate(c(bl_include, "data in; set built; run;", "%BOOTREG(MODEL DEAD = AGE",
                      "         FEMALE, RESAMPL=200);"))
  env <- bl_values(out)
  expect_identical(env$POOL, c("age", "female"))
  expect_identical(env$DATASET, "built")
  expect_identical(env$N_REP, 200)
})

test_that("a setting the runner cannot express refuses", {
  cases <- list(
    c("proc=reg", "fits another model"), c("fixed=1", "does not select stepwise"),
    c("select=forward", "does not select stepwise"), c("include=2", "forces or limits"),
    c("start=1", "forces or limits"), c("maxstep=5", "forces or limits"), c("test=10", "is a test run"),
    c("order=ascending", "lower response level"), c("resampl=0", "RESAMPL="), c("sle=2", "SLE= or SLS="),
    c("sls=&s", "macro variable"), c("seed=x", "SEED="), c("seed=3000000000", "SEED="), c("fraction=half", "FRACTION="),
    c("resample=10", "does not take"), c("sle=0.1, sle=0.2", "twice"), c("dead", "second positional")
  )
  for (case in cases) {
    out <- bl_migrate(bl_job(paste0("%bootreg(model dead = age female, in=screen, ", case[[1L]], ");")))
    bl_refused(out, case[[2L]], info = case[[1L]])
  }
})

test_that("a model the converter cannot read refuses", {
  cases <- list(
    c("%bootreg(in=screen, model dead = age);", "names no model"),
    c("%bootreg(model dead = age*female, in=screen);", "not a plain column name"),
    c("%bootreg(model dead = age | female, in=screen);", "not a plain column name"),
    c("%bootreg(model dead = age / link=probit, in=screen);", "not a plain column name"),
    c("%bootreg(model dead = &vars, in=screen);", "macro variable"),
    c("%bootreg(model dead/trials = age, in=screen);", "events/trials"),
    c("%bootreg(model dead = age dead, in=screen);", "offers the outcome as a candidate"),
    c("%bootreg;", "no arguments")
  )
  for (case in cases) bl_refused(bl_migrate(bl_job(case[[1L]])), case[[2L]], info = case[[1L]])
})

test_that("only one %BOOTREG call known to run is read", {
  call <- "%bootreg(model dead = age, in=screen);"
  bl_refused(bl_migrate(bl_job(call, call)), "more than once")
  bl_refused(bl_migrate(bl_job("%macro go;", call, "%mend;")), "No %BOOTREG call known to run")
  bl_refused(bl_migrate(bl_job("%macro go;", call, "%mend;", "%go;", call)), "may screen a model the converter cannot see")
  bl_refused(bl_migrate(bl_job("* no call;")), "No %BOOTREG call was found")
  bl_refused(bl_migrate(bl_job("%bootreg(model dead = age, in=screen(where=(x='(')));")), "quoted parenthesis")
})

test_that("a study's own copy of %BOOTREG is left for review", {
  call <- "%bootreg(model dead = age, in=screen);"
  copies <- list(
    c("%inc '/study/macros/bootstrap.models.sas';", call),
    c("%inc '/programs/apps/sas/macro.library/bootstrap.models.asa.sas';", call),
    c("%macro bootreg(rgmodel, in=in);", "%mend;", call),
    c("options sasautos = ('/study/macros' sasautos);", call)
  )
  for (sas in copies) {
    out <- bl_migrate(c("data screen; set built; run;", sas))
    bl_refused(out, "other than the server library's file", info = sas[[1L]])
  }
  # Through a fileref to the library's file, the call is read.
  out <- bl_migrate(c("filename bt '/programs/apps/sas/macro.library/bootstrap.models';", "%inc bt;",
                      "data screen; set built; run;", call))
  expect_identical(bl_values(out)$POOL, "age")
})

test_that("a candidate the DATA steps make keeps the model's markers; an unknown dataset asks to confirm", {
  out <- bl_migrate(bl_job("%bootreg(model dead = age ln_bmi, in=screen);"))
  expect_true(any(startsWith(trimws(bl_region(out$runner, "bl-model")), "# EDIT:")))
  expect_true(any(grepl("not a column of the registered dataset", bl_section(out$report, "Unresolved"))))
  expect_identical(bl_values(out)$N_REP, 1000)
  out <- bl_migrate(c(bl_include, "data screen; set other; run;", "%bootreg(model dead = age, in=screen);"))
  model <- bl_region(out$runner, "bl-model")
  expect_true(any(grepl("^# EDIT: confirm each column", model)))
  expect_true(any(model == "POOL <- c(\"age\")"))
  expect_true(any(startsWith(trimws(bl_region(out$runner, "bl-data")), "DATASET <- \"built\"")))
  expect_true(any(grepl("names a registered dataset", bl_section(out$report, "Unresolved"))))
})

test_that("DATASET is read only from a plain IN= or one plain SET", {
  # IN= with dataset options may filter; the rest still migrates.
  out <- bl_migrate(bl_job("%bootreg(model dead = age, in=screen(where=(age > 50)));"))
  expect_true(any(startsWith(trimws(bl_region(out$runner, "bl-data")), "DATASET <- \"built\"")))
  expect_false(any(grepl("registered dataset the %BOOTREG", bl_region(out$runner, "bl-data"), fixed = TRUE)))
  expect_true(any(grepl("IN= carries dataset options", bl_section(out$report, "Unresolved"), fixed = TRUE)))
  expect_identical(bl_values(out)$N_REP, 1000)
  # Two SETs name no one dataset.
  out <- bl_migrate(c(bl_include, "data a; set built; run;", "data in; set other; run;", "%bootreg(model dead = age);"))
  expect_false(any(grepl("registered dataset the %BOOTREG", bl_region(out$runner, "bl-data"), fixed = TRUE)))
  expect_true(any(grepl("names a registered dataset", bl_section(out$report, "Unresolved"))))
  # A SET that does not build IN=, or builds it only after the call, is not the screen's data.
  unrelated <- function(...) bl_migrate(c(bl_include, ...))
  for (out in list(unrelated("data other; set built; run;", "%bootreg(model dead = age, in=screen);"),
                   unrelated("%bootreg(model dead = age, in=screen);", "data screen; set built; run;"),
                   unrelated("data screen; set built; run;", "data screen; merge screen extra; by ccfid; run;",
                             "%bootreg(model dead = age, in=screen);"),
                   unrelated("data screen(keep=dead age); set built; run;", "%bootreg(model dead = age, in=screen);"))) {
    expect_false(any(grepl("registered dataset the %BOOTREG", bl_region(out$runner, "bl-data"), fixed = TRUE)))
    expect_true(any(grepl("names a\\s+registered dataset", bl_section(out$report, "Unresolved"))))
  }
  # The last step that builds IN= before the call is the one read, through a library name too.
  out <- unrelated("data work.screen; set other; run;", "data screen; set mylib.built; run;",
                   "%bootreg(model dead = age, in=work.screen);")
  expect_true(any(grepl("registered dataset the %BOOTREG", bl_region(out$runner, "bl-data"), fixed = TRUE)))
})

test_that("the model takes each column as the registered dataset reads it", {
  # read_built() lowercases a file's names, and the runner reads through it.
  root <- migration_study_fixture(edit_built = function(d) {
    names(d)[names(d) == "dead"] <- "Dead"
    names(d)[names(d) == "age"] <- "AGE"
    d
  })
  env <- bl_values(bl_migrate(bl_job("%bootreg(model DEAD = age female, in=screen);"), root = root))
  expect_identical(env$OUTCOME, "dead")
  expect_identical(env$POOL, c("age", "female"))
})

test_that("FRACTION= is noted and not carried over", {
  out <- bl_migrate(bl_job("%bootreg(model dead = age, in=screen, fraction=0.5);"))
  expect_identical(bl_values(out)$POOL, "age")
  expect_true(any(grepl("FRACTION= is not 1", bl_section(out$report, "Unresolved"), fixed = TRUE)))
  out <- bl_migrate(bl_job("%bootreg(model dead = age, in=screen, fraction=1.0);"))
  expect_false(any(grepl("FRACTION=", bl_section(out$report, "Unresolved"), fixed = TRUE)))
})

test_that("a runner already on disk refuses, and nothing is written", {
  root <- migration_study_fixture()
  runner <- file.path(root, "analyses", "bl.dead.screen.runner.R")
  writeLines("# the study's edits", runner)
  expect_error(bl_migrate(bl_job("%bootreg(model dead = age, in=screen);"), root = root), "refusing to overwrite")
  expect_identical(readLines(runner), "# the study's edits")
  expect_false(file.exists(file.path(root, "analyses", "bl.dead.screen.qmd")))
  # Under its name before 2026-10, too.
  root <- migration_study_fixture()
  writeLines("# the study's edits", file.path(root, "analyses", "dead-screen-bl-runner.R"))
  expect_error(bl_migrate(bl_job("%bootreg(model dead = age, in=screen);"), root = root), "before 2026-10")
  expect_false(file.exists(file.path(root, "analyses", "bl.dead.screen.qmd")))
})

test_that("a job the converter cannot read still gets its runner, exactly as scaffolded", {
  # Every prefix with a runner has a converter since bc gained one; a job with no
  # %BOOTREG call refuses, and the runner is the scaffold's. The path for a runner
  # whose template has no converter is untested until such a runner ships.
  root <- migration_study_fixture()
  path <- file.path(root, "analyses", "bc.dead.screen.sas")
  writeLines("* a synthetic job;", path)
  job <- suppressMessages(migrate_job(path, "dead", "screen", prefix = "bc", root = root))
  runner <- sub("[.]qmd$", ".runner.R", job)
  expect_true(file.exists(runner))
  lines <- readLines(runner)
  # add_job() stamps the runner on its first two lines, naming the template's runner, the version and its hash.
  src <- .runner_template("bc")
  expect_identical(lines[[1L]], paste0("# hvtiRtemplates: bc-runner.R ", utils::packageVersion("hvtiRtemplates"),
                                       " sha256:", digest::digest(file = src, algo = "sha256")))
  expect_match(lines[[2L]], "^# hvtiRtemplates-install: (unknown|[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+@[0-9a-f]{7,40})$")
  expect_identical(lines[-(1:2)], readLines(src) |>
                     sub(pattern = "^SUBJECT <- .*$", replacement = "SUBJECT <- \"dead\"") |>
                     sub(pattern = "^TYPE    <- .*$", replacement = "TYPE    <- \"screen\""))
})

test_that("DATALINES are withheld and marked in the report's region", {
  out <- bl_migrate(bl_job("data extra; input x; datalines;", "1", ";", "%bootreg(model dead = age, in=screen);"))
  expect_true(any(grepl("withheld SAS source", bl_region(out$job, "bl-expect"), fixed = TRUE)))
  out <- bl_migrate(bl_job("data extra; input x; datalines;", "1", ";", "%bootreg(model dead = age*bmi, in=screen);"))
  expect_true(any(grepl("withheld SAS source", bl_region(out$job, "bl-expect"), fixed = TRUE)))
})

test_that("a column SAS names but R cannot use in the runner's formula keeps the model's markers", {
  # reformulate() cannot read `_x` or `repeat`, which SAS accepts as column names.
  for (name in c("_x", "repeat")) {
    root <- migration_study_fixture(edit_built = function(d) {
      d[[name]] <- d$age
      d
    })
    out <- bl_migrate(bl_job(paste0("%bootreg(model dead = age ", name, ", in=screen);")), root = root)
    expect_true(any(startsWith(trimws(bl_region(out$runner, "bl-model")), "# EDIT:")), info = name)
    expect_true(any(grepl("is not a name R can use", out$report, fixed = TRUE)), info = name)
    expect_identical(bl_values(out)$N_REP, 1000, info = name)
  }
  # A model it can use builds the runner's formula.
  out <- bl_migrate(bl_job("%bootreg(model dead = age female, in=screen);"))
  build <- grep("^model <- ", out$runner, value = TRUE)
  expect_s3_class(eval(parse(text = sub("^model <- ", "", build)), bl_values(out)), "formula")
})
