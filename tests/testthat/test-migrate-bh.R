# The bh converter reads a %HAZBOOT call and the study's %HMMODEL into the bh
# report and its runner. Every SAS job here is synthetic and written by the test.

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

bh_runner_regions <- c("bh-pool", "bh-data", "bh-screen", "bh-columns", "bh-model", "bh-scope", "bh-offered")
bh_model_regions <- c("bh-pool", "bh-columns", "bh-model", "bh-scope", "bh-offered")

# A runner region as the template has it.
bh_template_region <- function(name) bh_region(readLines(.runner_template("bh")), name)

# A refusal keeps every region as the templates have it, and says why.
bh_refused <- function(out, reason, info = NULL) {
  for (name in bh_runner_regions) {
    testthat::expect_identical(bh_region(out$runner, name), bh_template_region(name), info = paste(info, name))
  }
  testthat::expect_true(any(grepl("EDIT:", bh_region(out$job, "bh-expect"), fixed = TRUE)), info = info)
  testthat::expect_true(any(grepl("EDIT:", bh_region(out$job, "bh-phase"), fixed = TRUE)), info = info)
  testthat::expect_true(any(grepl(reason, bh_section(out$report, "Unresolved"), fixed = TRUE)), info = info)
  testthat::expect_identical(bh_lines(bh_section(out$report, "Translated")), integer(), info = info)
}

test_that("a %HAZBOOT call and %HMMODEL fill the runner's model and screen and the report's EXPECT_BOOT", {
  skip_if_not(!is.null(.hz_translator()))
  out <- bh_migrate(bh_job())
  env <- new.env(parent = baseenv())
  for (name in c("bh-pool", "bh-data", "bh-screen", "bh-offered")) {
    eval(parse(text = sub("CHUNK", "1L", bh_region(out$runner, name))), env)
  }
  eval(parse(text = bh_region(out$job, "bh-expect")), env)
  expect_identical(env$POOL, c("age", "female", "bmi"))
  expect_identical(env$DATASET, "built")
  expect_identical(env$SLENTRY, 0.1)
  expect_identical(env$SLSTAY, 0.05)
  expect_identical(env$MAX_STEPS, 40L)
  expect_identical(env$SEED, 18)
  expect_identical(env$N_BOOT, 20L)
  expect_identical(env$EXPECT_BOOT, 500)
  expect_identical(env$offered, c(early = 3L, constant = 2L))
  expect_identical(env$base_params, c("early.log_mu", "constant.log_mu"))
  expect_identical(bh_region(out$runner, "bh-columns"), "d <- job$data[c(\"iv_dead\", \"dead\", POOL)]")
  model <- bh_region(out$runner, "bh-model")
  expect_true(any(grepl("early = hzr_phase(\"cdf\", t_half = 0.2, nu = 1, m = 1, fixed = c(\"t_half\", \"nu\", \"m\"))",
                        model, fixed = TRUE)))
  expect_true(any(grepl("survival::Surv(iv_dead, dead) ~ 1", model, fixed = TRUE)))
  expect_true(any(grepl("theta = c(log(0.3), log(0.2), 1, 1, log(0.05))", model, fixed = TRUE)))
  expect_true(any(grepl("scope = list(early = ~ age + female + bmi, constant = ~ age + female)",
                        bh_region(out$runner, "bh-scope"), fixed = TRUE)))
  # N_BOOT keeps its marker and names the total; every other migrated region carries none.
  expect_true(any(grepl("EDIT: replicates per chunk.*RESAMPL=500", bh_region(out$runner, "bh-screen"))))
  for (name in setdiff(bh_runner_regions, "bh-screen")) expect_false(any(grepl("EDIT:", bh_region(out$runner, name))))
  for (name in c("bh-expect", "bh-phase")) expect_false(any(grepl("EDIT:", bh_region(out$job, name))))
  # What SAS never said keeps its marker: FINISHED, the chunk and the report's chunk count.
  expect_true(any(grepl("^FINISHED <- FALSE", out$runner)))
  expect_true(any(grepl("^# EDIT: this run's chunk", out$runner)))
  expect_true(any(grepl("^EXPECT_CHUNKS <- 25 +# EDIT:", out$job)))
  expect_silent(parse(text = out$runner))
  expect_identical(bh_lines(bh_section(out$report, "Translated")), 5:12)
  expect_true(2L %in% bh_lines(bh_section(out$report, "Ignored")))
  expect_true(all(c(3L, 4L) %in% bh_lines(bh_section(out$report, "Unresolved"))))
  expect_true(any(grepl("text=MOVE;", bh_section(out$report, "Unresolved"), fixed = TRUE)))
  expect_true(any(grepl("^Runner: bh[.]dead[.]screen[.]runner[.]R", out$report)))
})

test_that("the migrated model and scope fit the study's data", {
  skip_on_cran()
  skip_if_not(!is.null(.hz_translator()))
  # One constant phase, which forty synthetic rows can identify, offered columns that are not the event
  # (the fixture's female is dead, row for row, and bmi is a line in age). Both are continuous: a binary
  # candidate separates in some resamples of twenty events, and the family-floors job lost a replicate to it.
  model <- c("%macro hmmodel;", "  time iv_dead;", "  event dead;", "  parms muc=0.5;", "  constant age, year;",
             "%mend hmmodel;")
  out <- bh_migrate(bh_job("%hazboot(in=screen, sle=0.5, sls=0.5, seed=17);", model))
  # The runner attaches TemporalHazard, and the screen's refits look for hazard() there.
  withr::local_package("TemporalHazard")
  env <- new.env(parent = globalenv())
  env$job <- list(data = utils::read.csv(file.path(out$root, "datasets", "built.csv")))
  env$segmented <- FALSE
  env$CHUNK <- 1L
  for (name in c("bh-pool", "bh-screen", "bh-columns", "bh-model")) eval(parse(text = bh_region(out$runner, name)), env)
  expect_s3_class(env$base, "hazard")
  env$N_BOOT <- 2L
  eval(parse(text = bh_region(out$runner, "bh-scope")), env)
  expect_identical(names(env$bs$scope), "constant")
  expect_identical(env$bs$n_success, 2L)
})

test_that("an omitted setting takes the macro's default, and a clock seed keeps the runner's", {
  skip_if_not(!is.null(.hz_translator()))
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
  # Upper case, and the default IN= read through the SET.
  out <- bh_migrate(c(bh_include, "DATA IN; SET BUILT; RUN;", toupper(bh_model()), "%HAZBOOT(RESAMPL=200);"))
  expect_true("DATASET <- \"built\"" %in% bh_region(out$runner, "bh-data"))
  expect_true("POOL <- c(\"age\", \"female\", \"bmi\")" %in% bh_region(out$runner, "bh-pool"))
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

test_that("a model the converter cannot read refuses", {
  skip_if_not(!is.null(.hz_translator()))
  bh_refused(bh_migrate(bh_job(model = NULL)), "defines no %MACRO HMMODEL")
  bh_refused(bh_migrate(bh_job(model = c(bh_model(), bh_model()))), "more than once")
  bh_refused(bh_migrate(bh_job(model = bh_model(extra = "  %if &x %then %do; %end;"))), "macro call")
  bh_refused(bh_migrate(bh_job(model = bh_model(early = "&early"))), "macro call")
  bh_refused(bh_migrate(bh_job(model = bh_model(extra = "  lcensor iv_fup;"))), "a start time")
  # STRATIFY translates around itself; only its being uncarried stops it.
  bh_refused(bh_migrate(bh_job(model = bh_model(extra = "  stratify female;"))), "does not carry")
  bh_refused(bh_migrate(bh_job(model = bh_model(early = "age*female, bmi"))), "does not carry")
  # Called before the definition, so the call is not swallowed by the unclosed macro.
  bh_refused(bh_migrate(c(bh_include, "%hazboot(in=built);", head(bh_model(), -1L))), "never closes")
})

test_that("a name R cannot write, or code beside the macro's bounds, refuses rather than errors", {
  skip_if_not(!is.null(.hz_translator()))
  bh_refused(bh_migrate(bh_job(model = bh_model(early = "age, _ef"))), "R can write")
  bh_refused(bh_migrate(bh_job(model = bh_model(time = "in"))), "R can write")
  model <- bh_model()
  model[[length(model)]] <- "%mend hmmodel; data screen; set built; where age > 50; run;"
  bh_refused(bh_migrate(bh_job(model = model)), "other code on the %MACRO HMMODEL or %MEND line")
  model <- bh_model()
  model[[1L]] <- "data x; set built; run; %macro hmmodel;"
  bh_refused(bh_migrate(bh_job(model = model)), "other code on the %MACRO HMMODEL or %MEND line")
})

test_that("a phase offered no candidates is fitted and screens nothing", {
  skip_if_not(!is.null(.hz_translator()))
  model <- bh_model()
  model <- model[!grepl("^  constant ", model)]
  out <- bh_migrate(bh_job(model = model))
  scope <- bh_region(out$runner, "bh-scope")
  expect_true(any(grepl("scope = list(early = ~ age + female + bmi),", scope, fixed = TRUE)))
  expect_true("offered <- c(early = 3L, constant = 0L)" %in% bh_region(out$runner, "bh-offered"))
  expect_true(any(grepl("constant = hzr_phase(\"constant\")", bh_region(out$runner, "bh-model"), fixed = TRUE)))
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

test_that("a column the DATA steps make, or an event count, keeps the model's markers", {
  skip_if_not(!is.null(.hz_translator()))
  out <- bh_migrate(bh_job(model = bh_model(early = "age, made_here")))
  for (name in bh_model_regions) expect_identical(bh_region(out$runner, name), bh_template_region(name), info = name)
  expect_true(any(grepl("made it; the model was not migrated", bh_section(out$report, "Unresolved"), fixed = TRUE)))
  expect_true(any(grepl("the model was not written", bh_section(out$report, "Translated"), fixed = TRUE)))
  expect_true("DATASET <- \"built\"" %in% bh_region(out$runner, "bh-data"))
  expect_true(any(grepl("EDIT:", bh_region(out$job, "bh-phase"), fixed = TRUE)))
  # race_grp counts to three: PROC HAZARD weights by it, the runner does not.
  out <- bh_migrate(bh_job(model = bh_model(event = "race_grp")))
  for (name in bh_model_regions) expect_identical(bh_region(out$runner, name), bh_template_region(name), info = name)
  expect_true(any(grepl("counts more than one event", bh_section(out$report, "Unresolved"), fixed = TRUE)))
  # An event stored as text (or a factor) is not a 0/1 Surv() reads; hazard() refuses a multistate response.
  root <- migration_study_fixture(edit_built = function(b) {
    b$dead <- ifelse(b$dead == 1L, "yes", "no")
    b
  })
  out <- bh_migrate(bh_job(), root = root)
  for (name in bh_model_regions) expect_identical(bh_region(out$runner, name), bh_template_region(name), info = name)
  expect_true(any(grepl("The event is not a number", bh_section(out$report, "Unresolved"), fixed = TRUE)))
})

test_that("a 0/1 factor event, which hazard() refuses as a multistate response, keeps the model's markers", {
  skip_if_not(!is.null(.hz_translator()))
  root <- migration_study_fixture()
  built <- utils::read.csv(file.path(root, "datasets", "built.csv"))
  built$dead <- factor(built$dead, levels = c(0L, 1L))
  # The premise: the runner's base fit, given this column, stops.
  withr::local_package("TemporalHazard")
  expect_error(suppressWarnings(hazard(survival::Surv(iv_dead, dead) ~ 1, data = built, dist = "multiphase",
                                       phases = list(constant = hzr_phase("constant")), fit = TRUE)))
  # read_built() of a CSV cannot return a factor, so the registered dataset is given as one.
  testthat::local_mocked_bindings(.dc_tables_dataset = function(root, input) {
    list(dataset = "built", data = built, reason = "")
  })
  out <- bh_migrate(bh_job(), root = root)
  for (name in bh_model_regions) expect_identical(bh_region(out$runner, name), bh_template_region(name), info = name)
  expect_true(any(grepl("The event is not a number", bh_section(out$report, "Unresolved"), fixed = TRUE)))
})

test_that("a candidate that is the time or event column is left for review", {
  skip_if_not(!is.null(.hz_translator()))
  bh_refused(bh_migrate(bh_job(model = bh_model(early = "age, dead"))), "its time or event column as a candidate")
})

test_that("an unknown dataset asks to confirm the columns, and the model takes the columns as read_built() reads them", {
  skip_if_not(!is.null(.hz_translator()))
  out <- bh_migrate(bh_job("%hazboot(in=elsewhere);", c(bh_model(), "data elsewhere; set other; run;")))
  expect_identical(bh_region(out$runner, "bh-data"), bh_template_region("bh-data"))
  expect_true(any(grepl("^# EDIT: confirm each column", bh_region(out$runner, "bh-pool"))))
  expect_true(any(grepl("names a registered dataset", bh_section(out$report, "Unresolved"), fixed = TRUE)))
  # A SET that does not build IN= before the call is not the screen's data.
  out <- bh_migrate(c(bh_include, "data other; set complete_cases; run;", bh_model(), "%hazboot(in=screen);"))
  expect_identical(bh_region(out$runner, "bh-data"), bh_template_region("bh-data"))
  out <- bh_migrate(c(bh_include, bh_model(), "%hazboot(in=screen);", "data screen; set complete_cases; run;"))
  expect_identical(bh_region(out$runner, "bh-data"), bh_template_region("bh-data"))
  out <- bh_migrate(c(bh_include, "data screen; set complete_cases; run;", bh_model(), "%hazboot(in=screen);"))
  expect_true("DATASET <- \"complete_cases\"" %in% bh_region(out$runner, "bh-data"))
  # A registered dataset other than the template's default is written.
  out <- bh_migrate(bh_job("%hazboot(in=complete_cases);"))
  expect_true("DATASET <- \"complete_cases\"" %in% bh_region(out$runner, "bh-data"))
  # read_built() lowercases a file's names, and the runner reads through it.
  root <- migration_study_fixture(edit_built = function(d) stats::setNames(d, toupper(names(d))))
  out <- bh_migrate(bh_job(model = toupper(bh_model())), root = root)
  expect_true("POOL <- c(\"age\", \"female\", \"bmi\")" %in% bh_region(out$runner, "bh-pool"))
  expect_true(any(grepl("Surv(iv_dead, dead)", bh_region(out$runner, "bh-model"), fixed = TRUE)))
  expect_true(any(grepl("early = ~ age + female + bmi", bh_region(out$runner, "bh-scope"), fixed = TRUE)))
})

test_that("without the translator the job is left for review", {
  local_mocked_bindings(.hz_translator = function() NULL)
  bh_refused(bh_migrate(bh_job()), "needs TemporalHazard 1.3.1")
})

test_that("DATALINES are withheld and marked in the report's region", {
  out <- bh_migrate(bh_job(model = c("data extra; input x; datalines;", "1", ";", bh_model())))
  expect_true(any(grepl("withheld SAS source", bh_region(out$job, "bh-expect"), fixed = TRUE)))
})

test_that("bh refuses a WEIGHT or RCENSOR %HMMODEL by name, not as an unreadable time or event", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  for (stmt in c("weight wt;", "rcensor rc;")) {
    out <- bh_migrate(bh_job(model = bh_model(extra = paste0("  ", stmt))))
    what <- toupper(sub(" .*", "", stmt))
    bh_refused(out, paste("The SAS job has a", what, "statement"), info = stmt)
    expect_false(any(grepl("could not be read", bh_section(out$report, "Unresolved"))), info = stmt)
  }
})
