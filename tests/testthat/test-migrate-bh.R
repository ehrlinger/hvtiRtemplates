# The bh converter reads a %HAZBOOT call into the bh report and its runner's
# screen settings. The runner takes its model from hz.rds and hm-selection.rds,
# so the study's %HMMODEL is listed for review with the candidates it offered.
# Every SAS job here is synthetic and written by the test.

bh_migrate <- function(sas, root = NULL, .local_envir = parent.frame()) {
  if (is.null(root)) root <- migration_study_fixture(.local_envir = .local_envir)  # nolint: object_usage_linter.
  path <- file.path(root, "analyses", "bh.dead.screen.sas")
  writeLines(sas, path)
  job <- suppressMessages(migrate_job(path, "dead", "screen", prefix = "bh", root = root))
  runner <- sub("[.]qmd$", ".runner.R", job)
  list(job = readLines(job, warn = FALSE), runner = readLines(runner, warn = FALSE),
       report = readLines(sub("[.]qmd$", "-migration.md", job), warn = FALSE), root = root)
}

bh_region <- function(lines, name) {
  first <- match(paste0("# MIGRATE-BEGIN: ", name), trimws(lines))
  last <- match(paste0("# MIGRATE-END: ", name), trimws(lines))
  lines[seq.int(first + 1L, last - 1L)]
}

bh_section <- function(report, title) {
  at <- match(paste0("## ", title), report)
  end <- at + match(TRUE, startsWith(report[-seq_len(at)], "## "))
  report[seq.int(at + 1L, end - 1L)]
}

bh_lines <- function(section) as.integer(sub("^- line=([0-9]+);.*$", "\\1", grep("^- line=[0-9]+;", section, value = TRUE)))

bh_include <- "%inc '/programs/apps/sas/macro.library/bootstrap.hazard.sas';"

bh_model <- function(time = "iv_dead", event = "dead", early = "age, female, bmi", constant = "age, female", extra = NULL) {
  c("%macro hmmodel;", paste0("  time ", time, ";"), paste0("  event ", event, ";"), extra,
    "  parms mue=0.3 thalf=0.2 nu=1 m=1 fixthalf fixnu fixm muc=0.05;",
    paste0("  early ", early, ";"), paste0("  constant ", constant, ";"), "%mend hmmodel;")
}

bh_job <- function(call = "%hazboot(in=screen, resampl=500, sle=0.1, sls=0.05, mxs=40, seed=17);", model = bh_model(),
                   include = bh_include) {
  c("* A synthetic hazard bootstrap screen;", include, "data screen; set built;", "run;", model, call)
}

# A runner region as the template has it.
bh_template_region <- function(name) bh_region(readLines(.runner_template("bh")), name)

# The one note on %HMMODEL: the candidates it offered, or why they are not listed.
bh_model_note <- function(out) grep("text=%HMMODEL;", bh_section(out$report, "Unresolved"), value = TRUE, fixed = TRUE)

# A refusal keeps every region as the templates have it, and says why.
bh_refused <- function(out, reason, info = NULL) {
  testthat::expect_identical(bh_region(out$runner, "bh-screen"), bh_template_region("bh-screen"), info = info)
  testthat::expect_true(any(grepl("EDIT:", bh_region(out$job, "bh-expect"), fixed = TRUE)), info = info)
  testthat::expect_true(any(grepl("EDIT:", bh_region(out$job, "bh-phase"), fixed = TRUE)), info = info)
  testthat::expect_true(any(grepl(reason, bh_section(out$report, "Unresolved"), fixed = TRUE)), info = info)
  testthat::expect_identical(bh_lines(bh_section(out$report, "Translated")), integer(), info = info)
}

# A screen migrated: its settings are written, and %HMMODEL is noted rather than refused.
bh_migrated <- function(out, note, info = NULL) {
  testthat::expect_true("SLENTRY <- 0.1" %in% bh_region(out$runner, "bh-screen"), info = info)
  testthat::expect_true("EXPECT_BOOT   <- 500" %in% bh_region(out$job, "bh-expect"), info = info)
  testthat::expect_true(any(grepl(note, bh_model_note(out), fixed = TRUE)), info = info)
}

test_that("without the translator the screen is migrated and the candidates are not listed", {
  local_mocked_bindings(.hz_translator = function() NULL)
  bh_migrated(bh_migrate(bh_job()), "needs TemporalHazard 1.3.1")
})

# The tests above are cheap and run everywhere, CRAN included. The rest of this file is among the slowest in a
# CRAN-mode check, so it runs only with NOT_CRAN=true, as on CI and in devtools::test(), to keep
# R CMD check --as-cran under CRAN's 10-minute budget.
testthat::skip_on_cran()

test_that("a %HAZBOOT call fills the runner's screen and the report's EXPECT_BOOT, and %HMMODEL is listed", {
  skip_if_not(!is.null(.hz_translator()))
  out <- bh_migrate(bh_job())
  env <- new.env(parent = baseenv())
  eval(parse(text = sub("CHUNK", "1L", bh_region(out$runner, "bh-screen"))), env)
  eval(parse(text = bh_region(out$job, "bh-expect")), env)
  eval(parse(text = bh_region(out$job, "bh-phase")), env)
  expect_identical(env$SLENTRY, 0.1)
  expect_identical(env$SLSTAY, 0.05)
  expect_identical(env$MAX_STEPS, 40L)
  expect_identical(env$SEED, 18)
  expect_identical(env$N_BOOT, 20L)
  expect_identical(env$EXPECT_BOOT, 500)
  expect_identical(env$PHASE_OF("early.age"), "early")
  # The runner keeps no model region: it reads the model from hz and hm.
  for (name in c("bh-pool", "bh-data", "bh-columns", "bh-model", "bh-scope", "bh-offered")) {
    expect_false(any(grepl(paste0("MIGRATE-BEGIN: ", name), out$runner, fixed = TRUE)), info = name)
  }
  # N_BOOT keeps its marker and names the total; the report's regions carry none.
  expect_true(any(grepl("EDIT: replicates per chunk.*RESAMPL=500", bh_region(out$runner, "bh-screen"))))
  for (name in c("bh-expect", "bh-phase")) expect_false(any(grepl("EDIT:", bh_region(out$job, name))))
  # What SAS never said keeps its marker: FINISHED, the chunk and the report's chunk count.
  expect_true(any(grepl("^FINISHED <- FALSE", out$runner)))
  expect_true(any(grepl("^# EDIT: this run's chunk", out$runner)))
  expect_true(any(grepl("^EXPECT_CHUNKS <- 25 +# EDIT:", out$job)))
  expect_silent(parse(text = out$runner))
  # Only the call is translated. %HMMODEL's lines are listed with the candidates it offered,
  # for the analyst to compare with hm's selection runner.
  expect_identical(bh_lines(bh_section(out$report, "Translated")), 12L)
  expect_true(2L %in% bh_lines(bh_section(out$report, "Ignored")))
  unresolved <- bh_section(out$report, "Unresolved")
  expect_true(all(c(3L, 4L, 5:11) %in% bh_lines(unresolved)))
  expect_true(any(grepl("line=5;.*hm's selection runner offers each phase", unresolved)))
  expect_true(any(grepl("%HMMODEL offered early: age, female, bmi; constant: age, female.", bh_model_note(out),
                        fixed = TRUE)))
  expect_true(any(grepl("text=MOVE;", unresolved, fixed = TRUE)))
  expect_true(any(grepl("^Runner: bh[.]dead[.]screen[.]runner[.]R", out$report)))
})

test_that("an omitted setting takes the macro's default, and a clock seed keeps the runner's", {
  out <- bh_migrate(bh_job("%hazboot(in=screen);"))
  screen <- bh_region(out$runner, "bh-screen")
  expect_true("SLENTRY <- 0.07" %in% screen)
  expect_true("SLSTAY <- 0.05" %in% screen)
  expect_true("MAX_STEPS <- 100L" %in% screen)
  expect_true("SEED <- 20260100L + CHUNK" %in% screen)
  expect_true(any(grepl("clock seed", screen, fixed = TRUE)))
  expect_true("EXPECT_BOOT   <- 1000" %in% bh_region(out$job, "bh-expect"))
  # A seed too large to add chunk numbers to keeps the runner's too.
  out <- bh_migrate(bh_job("%hazboot(in=screen, seed=2147483000);"))
  expect_true("SEED <- 20260100L + CHUNK" %in% bh_region(out$runner, "bh-screen"))
  # Upper case.
  out <- bh_migrate(c(bh_include, "DATA IN; SET BUILT; RUN;", toupper(bh_model()), "%HAZBOOT(RESAMPL=200);"))
  expect_true("EXPECT_BOOT   <- 200" %in% bh_region(out$job, "bh-expect"))
})

test_that("a setting the runner cannot express refuses", {
  calls <- c(
    "_TVC=1" = "%hazboot(in=screen, _tvc=1, _idvar=ccfid);",
    "FIXED=1" = "%hazboot(in=screen, fixed=1);",
    "TEST=" = "%hazboot(in=screen, test=5);",
    "FRACTION=" = "%hazboot(in=screen, fraction=0.5);",
    "RESAMPL=" = "%hazboot(in=screen, resampl=0);",
    "MXS=" = "%hazboot(in=screen, mxs=0);",
    "SLE=" = "%hazboot(in=screen, sle=2);",
    "SEED=" = "%hazboot(in=screen, seed=abc);",
    "does not take" = "%hazboot(in=screen, slentry=0.1);",
    "twice" = "%hazboot(in=screen, sle=0.1, sle=0.2);",
    "positional" = "%hazboot(screen);",
    "macro variable" = "%hazboot(in=screen, resampl=&n);",
    "no arguments" = "%hazboot;"
  )
  for (reason in names(calls)) bh_refused(bh_migrate(bh_job(calls[[reason]])), reason, info = reason)
})

test_that("a model the converter cannot read is noted, and the screen is still migrated", {
  skip_if_not(!is.null(.hz_translator()))
  bh_migrated(bh_migrate(bh_job(model = NULL)), "defines no %MACRO HMMODEL")
  bh_migrated(bh_migrate(bh_job(model = c(bh_model(), bh_model()))), "more than once")
  bh_migrated(bh_migrate(bh_job(model = bh_model(extra = "  %if &x %then %do; %end;"))), "macro call")
  bh_migrated(bh_migrate(bh_job(model = bh_model(early = "&early"))), "macro call")
  bh_migrated(bh_migrate(bh_job(model = bh_model(extra = "  stratify female;"))), "does not carry")
  bh_migrated(bh_migrate(bh_job(model = bh_model(early = "age*female, bmi"))), "does not carry")
  model <- bh_model()
  model[[length(model)]] <- "%mend hmmodel; data screen; set built; where age > 50; run;"
  bh_migrated(bh_migrate(bh_job(model = model)), "other code on the %MACRO HMMODEL or %MEND line")
  # Each note says the candidates are not listed, and where the runner's model comes from.
  out <- bh_migrate(bh_job(model = NULL))
  expect_true(any(grepl("so its candidates are not listed. The runner reads its model from hz.rds and hm-selection.rds.",
                        bh_model_note(out), fixed = TRUE)))
  # Called before the definition, so the call is not swallowed by the unclosed macro.
  out <- bh_migrate(c(bh_include, "%hazboot(in=built, resampl=500, sle=0.1);", head(bh_model(), -1L)))
  bh_migrated(out, "never closes")
})

test_that("a start time, a weight or a censoring weight in %HMMODEL is listed, not refused: hz carries them", {
  skip_if_not(!is.null(.hz_translator()))
  for (stmt in c("lcensor iv_fup;", "weight wt;", "rcensor rc;")) {
    out <- bh_migrate(bh_job(model = bh_model(extra = paste0("  ", stmt))))
    bh_migrated(out, "%HMMODEL offered early: age, female, bmi; constant: age, female.", info = stmt)
  }
})

test_that("a phase offered no candidates is left out of the list", {
  skip_if_not(!is.null(.hz_translator()))
  model <- bh_model()
  model <- model[!grepl("^  constant ", model)]
  out <- bh_migrate(bh_job(model = model))
  bh_migrated(out, "%HMMODEL offered early: age, female, bmi.")
  expect_silent(parse(text = out$runner))
})

test_that("only one %HAZBOOT call known to run is read", {
  call <- "%hazboot(in=screen);"
  bh_refused(bh_migrate(bh_job(c(call, call))), "more than once")
  bh_refused(bh_migrate(bh_job(paste("%if 1 %then", call))), "No %HAZBOOT call known to run")
  bh_refused(bh_migrate(bh_job(c(call, paste("%if 1 %then", call)))), "may screen")
  bh_refused(bh_migrate(bh_job(NULL)), "No %HAZBOOT call was found")
})

test_that("a study's own copy of %HAZBOOT, or a variant of the library's, is left for review", {
  call <- "%hazboot(in=screen);"
  bh_refused(bh_migrate(bh_job(call, include = c("%macro hazboot(in=);", "%mend;"))), "defines %HAZBOOT itself")
  variant <- "%inc '/programs/apps/sas/macro.library/bootstrap.hazard_tvc.sas';"
  bh_refused(bh_migrate(bh_job(call, include = variant)), "defines %HAZBOOT itself")
  bh_refused(bh_migrate(bh_job(call, include = "%inc '/studies/x/bootstrap.hazard.sas';")), "defines %HAZBOOT itself")
})

test_that("DATALINES are withheld and marked in the report's region", {
  out <- bh_migrate(bh_job(model = c("data extra; input x; datalines;", "1", ";", bh_model())))
  expect_true(any(grepl("withheld SAS source", bh_region(out$job, "bh-expect"), fixed = TRUE)))
})
