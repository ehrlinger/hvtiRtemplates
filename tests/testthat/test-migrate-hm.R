# One of the slowest files in a CRAN-mode check, so it runs only with NOT_CRAN=true, as on CI and in devtools::test(),
# to keep R CMD check --as-cran under CRAN's 10-minute budget.
testthat::skip_on_cran()

# The hm converter locates a PROC HAZARD SELECTION screen through
# TemporalHazard's own SAS translator. Every SAS job here is synthetic and
# written by the test.

hm_migrate <- function(sas, .local_envir = parent.frame()) {
  root <- migration_study_fixture(.local_envir = .local_envir)  # nolint: object_usage_linter.
  path <- file.path(root, "analyses", "hm.dead.sas")
  writeLines(sas, path)
  job <- suppressMessages(migrate_job(path, "dead", "hz", prefix = "hm", root = root))
  list(root = root, job = readLines(job, warn = FALSE),
       report = readLines(sub("[.]qmd$", "-migration.md", job), warn = FALSE))
}

hm_region <- function(lines, name) {
  first <- match(paste0("# MIGRATE-BEGIN: ", name), trimws(lines))
  last <- match(paste0("# MIGRATE-END: ", name), trimws(lines))
  lines[seq.int(first + 1L, last - 1L)]
}

hm_choices <- function(lines) {
  env <- new.env(parent = baseenv())
  for (name in c("hm-sas", "hm-shape", "hm-selection", "hm-deciles")) eval(parse(text = hm_region(lines, name)), env)
  env
}

hm_section <- function(report, title) {
  at <- match(paste0("## ", title), report)
  end <- at + match(TRUE, startsWith(report[-seq_len(at)], "## "))
  report[seq.int(at + 1L, end - 1L)]
}

hm_template_region <- function(name) hm_region(readLines(template_path("hm"), warn = FALSE), name)

screen <- function(macro = "model", selection = "selection sle=0.1 sls=0.07 maxsteps=40;", blocks = NULL,
                   options = " conserve") {
  blocks <- if (is.null(blocks)) c("  early", "    age, female, hx_chf", "  ;", "  late", "    age, creat_pr", "  ;") else blocks
  body <- c(paste0("proc hazard data=built", options, ";"), "  time iv_dead; event dead;",
            "  parms mue=0.05 thalf=0.25 nu=1.2 m=0 fixm fixthalf fixnu",
            "        mul=0.0001 tau=1 fixtau gamma=1 fixgamma alpha=1 fixalpha eta=2.5 fixeta;",
            blocks, paste0("  ", selection), "run;")
  if (is.null(macro)) body else c(paste0("%macro ", macro, ";"), body, "%mend;", paste0("%", macro, ";"))
}
dead_final <- c("%macro final;", "proc hazard data=built;", "  time iv_dead; event dead;",
                "  parms mue=0.05 thalf=0.25 nu=1.2 m=0 fixm;", "  early", "    prev_avr, ao_prg", "  ;", "run;", "%mend;")
deciles <- "%deciles(in=built, event=dead, interval=iv_dead, time=5, groups=10);"
model_job <- c(dead_final, screen(), deciles)

test_that("hm migrates the screen's file, macro, settings, shapes and calibration horizon", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hm_migrate(model_job)
  env <- hm_choices(out$job)
  expect_identical(env$SAS_JOB, c("analyses", "hm.dead.sas"))
  expect_identical(env$SAS_MACRO, "^\\s*%macro\\s+model([^A-Za-z0-9_]|$)")
  expect_equal(env$SLENTRY, 0.1)
  expect_equal(env$SLSTAY, 0.07)
  expect_identical(env$MAX_STEPS, 40)
  expect_identical(env$DECILE_TIME, 5)
  expect_identical(env$SHAPE_PARAMS, c("early.log_mu", "early.log_t_half", "early.nu", "early.m",
                                       "late.log_mu", "late.log_tau", "late.gamma", "late.alpha", "late.eta"))
  # The translator's notes keep a marker in hm-sas, as in hz; the values beside them are migrated.
  expect_true(any(grepl("^# EDIT: review these SAS constructs", hm_region(out$job, "hm-sas"))))
  expect_false(any(grepl("EDIT: the macro holding", hm_region(out$job, "hm-sas"))))
  for (name in c("hm-shape", "hm-selection", "hm-deciles", "hm-covariates-note")) {
    expect_false(any(grepl("EDIT:", hm_region(out$job, name))), info = name)
  }
  expect_true(any(grepl("ran with CONSERVE", hm_region(out$job, "hm-selection"))))
  # What the SAS cannot say keeps its marker.
  expect_true(any(grepl("EDIT: name the SAS job", out$job)))
  expect_true(any(grepl("EDIT: conserve = FALSE", out$job)))
  expect_true(any(grepl("EDIT: stage2", out$job)))
})

test_that("the migrated SAS_MACRO reads the screen's blocks, not the dead macro's", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  skip_if_not_installed("hvtiRutilities")
  out <- hm_migrate(model_job)
  env <- hm_choices(out$job)
  lines <- readLines(file.path(out$root, "analyses", "hm.dead.sas"))
  early <- hvtiRutilities::sas_variable_block(lines, "^\\s*early\\s*$", after = env$SAS_MACRO)
  late <- hvtiRutilities::sas_variable_block(lines, "^\\s*late\\s*$", after = env$SAS_MACRO)
  expect_identical(early, c("age", "female", "hx_chf"))
  expect_identical(late, c("age", "creat_pr"))
})

test_that("hm reports the screen and its macro as translated and other blocks as unresolved", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hm_migrate(model_job)
  translated <- hm_section(out$report, "Translated")
  unresolved <- hm_section(out$report, "Unresolved")
  expect_true(any(grepl("^- line=10; .*Defines the macro holding the screen", translated)))
  expect_true(any(grepl("^- line=21; .*SELECTION screen", translated)))
  expect_true(any(grepl("^- line=24; .*Calls the macro", translated)))
  expect_true(any(grepl("^- line=25; .*%DECILES", translated)))
  expect_true(any(grepl("^- line=2; .*Outside the SELECTION screen", unresolved)))
  # The translator's reasons quote the source; the report does not.
  expect_true(any(grepl("text=%MACRO around PROC HAZARD; reason=Not carried", unresolved, fixed = TRUE)))
  expect_false(any(grepl("%MACRO FINAL", out$report, fixed = TRUE)))
  expect_true(any(grepl("%MACRO FINAL, which this file never calls", hm_region(out$job, "hm-sas"), fixed = TRUE)))
})

test_that("hm passes over a %check refit and keeps the macro's own case", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  check <- screen("check", "selection forward maxsteps=0;")
  out <- hm_migrate(c(sub("%macro model;", "%MACRO MODEL;", sub("^%model;$", "%MODEL;", screen())), check))
  env <- hm_choices(out$job)
  expect_identical(env$SAS_MACRO, "^\\s*%MACRO\\s+MODEL([^A-Za-z0-9_]|$)")
  expect_identical(env$MAX_STEPS, 40)
  expect_true(any(grepl("^- line=20; .*Outside the SELECTION screen", hm_section(out$report, "Unresolved"))))
})

test_that("hm leaves SAS_MACRO for review when the screen is in no macro", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hm_migrate(screen(macro = NULL))
  sas <- hm_region(out$job, "hm-sas")
  expect_true(any(grepl("^# EDIT: the macro holding", sas)))
  expect_true(any(grepl("^SAS_JOB   <- c\\(\"analyses\", \"hm.dead.sas\"\\)", sas)))
  expect_true(any(grepl("not inside a macro", hm_section(out$report, "Unresolved"))))
  # The template reads after SAS_MACRO, so the covariates marker stays too.
  expect_identical(hm_region(out$job, "hm-covariates-note"), hm_template_region("hm-covariates-note"))
})

test_that("hm refuses a job with two screens, or none that runs", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  jobs <- list(two = c(screen("model"), screen("other")),
               dead = c("%macro model;", screen(macro = NULL), "%mend;"),
               none = screen(macro = NULL, selection = "* no screen;"))
  for (case in names(jobs)) {
    out <- hm_migrate(jobs[[case]])
    for (name in c("hm-shape", "hm-selection", "hm-deciles", "hm-covariates-note")) {
      expect_identical(hm_region(out$job, name), hm_template_region(name), info = paste(case, name))
    }
    expect_true(any(grepl("text=PROC HAZARD; reason=", hm_section(out$report, "Unresolved"), fixed = TRUE)), info = case)
  }
})

test_that("hm keeps the covariates marker when the screen offers more than early and late", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  blocks <- c("  early", "    age", "  ;", "  constant", "    female", "  ;", "  late", "    age", "  ;")
  # A real constant phase: the template reads only early and late, so female would go unread.
  out <- hm_migrate(c(sub("fixeta;", "fixeta muc=0.01;", screen(blocks = blocks)), deciles))
  expect_true("constant.log_mu" %in% hm_choices(out$job)$SHAPE_PARAMS)
  expect_identical(hm_region(out$job, "hm-covariates-note"), hm_template_region("hm-covariates-note"))
  expect_true(any(grepl("text=COVARIATES; reason=", hm_section(out$report, "Unresolved"), fixed = TRUE)))
})

test_that("hm keeps the covariates marker when a phase line is not bare lowercase", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  blocks <- c("  EARLY", "    age", "  ;", "  late", "    age", "  ;")
  out <- hm_migrate(screen(blocks = blocks))
  expect_identical(hm_region(out$job, "hm-covariates-note"), hm_template_region("hm-covariates-note"))
})

test_that("hm leaves DECILE_TIME for review when the %DECILES calls do not give one", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  for (calls in list(c(deciles, sub("time=5", "time=10", deciles)), sub("time=5", "time=&t", deciles))) {
    out <- hm_migrate(c(screen(), calls))
    expect_identical(hm_region(out$job, "hm-deciles"), hm_template_region("hm-deciles"))
    expect_true(any(grepl("text=%DECILES; reason=", hm_section(out$report, "Unresolved"), fixed = TRUE)))
  }
  # With no %DECILES at all, the template's horizon stands and nothing is reported.
  out <- hm_migrate(screen())
  expect_identical(hm_region(out$job, "hm-deciles"), hm_template_region("hm-deciles"))
  expect_false(any(grepl("%DECILES", out$report)))
})

test_that("hm notes a NOCONSERVE screen", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hm_migrate(screen(options = " noconserve"))
  expect_true(any(grepl("ran with NOCONSERVE", hm_region(out$job, "hm-selection"))))
  expect_equal(hm_choices(out$job)$SLENTRY, 0.1)
})

test_that("hm withholds DATALINES records from the report and marks the job for review", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hm_migrate(c("data extra; input id x; datalines;", "PATIENT_SENTINEL 43", ";", model_job))
  expect_false(any(grepl("PATIENT_SENTINEL", out$report, fixed = TRUE)))
  expect_true(any(grepl("EDIT: review withheld SAS source", out$job)))
  expect_identical(hm_choices(out$job)$MAX_STEPS, 40)
})

test_that("hm migrates nothing without TemporalHazard 1.3.1", {
  local_mocked_bindings(.hz_translator = function() NULL)
  out <- hm_migrate(model_job)
  expect_identical(hm_region(out$job, "hm-selection"), hm_template_region("hm-selection"))
  expect_true(any(grepl("needs TemporalHazard 1.3.1", hm_section(out$report, "Unresolved"))))
})

test_that("hm names SAS_JOB's folder by its taxonomy name in a numbered study", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  root <- migration_study_fixture()  # nolint: object_usage_linter.
  numbered <- c(datasets = "00_datasets", descriptive = "10_descriptive", distributions = "20_distributions",
                analyses = "30_analyses", graphs = "40_graphs", documents = "50_documents", estimates = "90_estimates")
  for (folder in names(numbered)) file.rename(file.path(root, folder), file.path(root, numbered[[folder]]))
  path <- file.path(root, "30_analyses", "hm.dead.sas")
  writeLines(model_job, path)
  job <- suppressMessages(migrate_job(path, "dead", "hz", prefix = "hm", root = root))
  expect_identical(hm_choices(readLines(job, warn = FALSE))$SAS_JOB, c("analyses", "hm.dead.sas"))
})

test_that("hm leaves the selection settings for review when one is not a number", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hm_migrate(screen(selection = "selection sle=&sle sls=0.07 maxsteps=40;"))
  expect_identical(hm_region(out$job, "hm-selection"), hm_template_region("hm-selection"))
  # Before TemporalHazard#404 the translator read the screen and left sle= unread; from it, a step with a
  # macro reference is not translated, and the refusal says the step uses SAS macros.
  unresolved <- hm_section(out$report, "Unresolved")
  expect_true(any(grepl("text=SELECTION; reason=", unresolved, fixed = TRUE)) ||
                any(grepl("uses SAS macros, which hzr_translate_sas() does not expand", unresolved, fixed = TRUE)))
})

test_that("hm migrates only the selection settings the SAS states, for a screen that runs both ways", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  for (selection in c("selection sls=0.07 maxsteps=40;", "selection backward sle=0.1 sls=0.07 maxsteps=40;",
                      "selection nostepwise sle=0.1 sls=0.07 maxsteps=40;")) {
    out <- hm_migrate(screen(selection = selection))
    expect_identical(hm_region(out$job, "hm-selection"), hm_template_region("hm-selection"), info = selection)
  }
  # The translator's own aliases count as stated.
  out <- hm_migrate(screen(selection = "selection slentry=0.2 slstay=0.1 maxs=12;"))
  env <- hm_choices(out$job)
  expect_equal(c(env$SLENTRY, env$SLSTAY), c(0.2, 0.1))
  expect_identical(env$MAX_STEPS, 12)
})

test_that("a migrated SAS_MACRO finds a macro with parameters, as the template reads it", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  skip_if_not_installed("hvtiRutilities")
  sas <- sub("^%model;$", "%model(t=5);", sub("^%macro model;$", "%macro model(t=5);", screen()))
  out <- hm_migrate(sas)
  env <- hm_choices(out$job)
  lines <- readLines(file.path(out$root, "analyses", "hm.dead.sas"))
  expect_identical(hvtiRutilities::sas_variable_block(lines, "^\\s*late\\s*$", after = env$SAS_MACRO), c("age", "creat_pr"))
  # A longer name that starts with the macro's is not the macro.
  expect_false(grepl(env$SAS_MACRO, "%macro models;"))
})

test_that("hm keeps the covariates marker when the screen's macro opens with another PROC HAZARD", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  inner <- screen(macro = NULL)
  earlier <- c("proc hazard data=built;", "  time iv_dead; event dead;", "  parms mue=0.05 thalf=0.25 nu=1.2 m=0 fixm;",
               "  early", "    prev_avr", "  ;", "run;")
  out <- hm_migrate(c("%macro model;", earlier, inner, "%mend;", "%model;"))
  expect_identical(hm_choices(out$job)$MAX_STEPS, 40)
  expect_identical(hm_region(out$job, "hm-covariates-note"), hm_template_region("hm-covariates-note"))
})

test_that("hm pairs %MEND with the innermost macro, on its own line or after run;", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  # %model holds a nested %helper, then the screen, and closes on the run; line; the job calls %model.
  body <- screen(macro = NULL)
  nested <- c("%macro model;", "%macro helper;", "%put x;", "%mend;", head(body, -1L), "run; %mend;", "%model;")
  out <- hm_migrate(nested)
  env <- hm_choices(out$job)
  expect_identical(env$SAS_MACRO, "^\\s*%macro\\s+model([^A-Za-z0-9_]|$)")
  expect_identical(env$MAX_STEPS, 40)
})

test_that("a refused hm job still carries the translator's notes the report points to", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hm_migrate(c(screen("model"), screen("other")))
  sas <- hm_region(out$job, "hm-sas")
  expect_true(any(grepl("^# EDIT: review these SAS constructs", sas)))
  # Each note is a construct and the reason it was not carried. TemporalHazard 1.4.0 maps MOVE= onto
  # max_move (#584) and no longer notes it, so this asserts a note, not which one.
  expect_true(any(grepl("^#   \\S", sas)))
  expect_true(all(hm_template_region("hm-sas") %in% sas))
})

test_that("hm reads a macro called only from a macro nothing calls as not running", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  # %outer defines and calls %model, and nothing calls %outer.
  out <- hm_migrate(c("%macro outer;", screen(), "%mend;"))
  expect_identical(hm_region(out$job, "hm-selection"), hm_template_region("hm-selection"))
  expect_true(any(grepl("text=PROC HAZARD; reason=No PROC HAZARD block that runs", hm_section(out$report, "Unresolved"),
                        fixed = TRUE)))
  # %model defined at top level, called only from inside %outer, which nothing calls.
  out <- hm_migrate(c(head(screen(), -1L), "%macro outer;", "%model;", "%mend;"))
  expect_identical(hm_region(out$job, "hm-selection"), hm_template_region("hm-selection"))
  # Called, the same nesting runs.
  out <- hm_migrate(c("%macro outer;", screen(), "%mend;", "%outer;"))
  expect_identical(hm_choices(out$job)$MAX_STEPS, 40)
})

test_that("hm keeps the covariates marker when a block does not end on a bare ;", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  blocks <- c("  early", "    age, female;", "  late", "    age, creat_pr", "  ;")
  out <- hm_migrate(screen(blocks = blocks))
  expect_identical(hm_region(out$job, "hm-covariates-note"), hm_template_region("hm-covariates-note"))
})

test_that("hm reads DECILE_TIME only from %DECILES calls that run", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  unused <- c("%macro spare;", sub("time=5", "time=10", deciles), "%mend;")
  out <- hm_migrate(c(screen(), unused, deciles))
  expect_identical(hm_choices(out$job)$DECILE_TIME, 5)
  out <- hm_migrate(c(screen(), unused))
  expect_identical(hm_region(out$job, "hm-deciles"), hm_template_region("hm-deciles"))
})
