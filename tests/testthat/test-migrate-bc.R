# The bc converter is the bl converter for PROC=PHREG: a %BOOTREG call fills the
# bc runner and report. Every SAS job here is synthetic and written by the test.

bc_migrate <- function(sas, .local_envir = parent.frame(), root = NULL) {
  if (is.null(root)) root <- migration_study_fixture(.local_envir = .local_envir)  # nolint: object_usage_linter.
  path <- file.path(root, "analyses", "bc.dead.screen.sas")
  writeLines(sas, path)
  job <- suppressMessages(migrate_job(path, "dead", "screen", prefix = "bc", root = root))
  list(job = readLines(job, warn = FALSE), runner = readLines(sub("[.]qmd$", ".runner.R", job), warn = FALSE),
       report = readLines(sub("[.]qmd$", "-migration.md", job), warn = FALSE))
}

bc_region <- function(lines, name) {
  first <- match(paste0("# MIGRATE-BEGIN: ", name), trimws(lines))
  last <- match(paste0("# MIGRATE-END: ", name), trimws(lines))
  lines[seq.int(first + 1L, last - 1L)]
}

bc_values <- function(out) {
  env <- new.env(parent = baseenv())
  for (name in c("bc-model", "bc-data", "bc-screen")) eval(parse(text = bc_region(out$runner, name)), env)
  eval(parse(text = bc_region(out$job, "bc-expect")), env)
  env
}

bc_job <- function(...) {
  c("* A synthetic Cox bootstrap screen;", "%inc '/programs/apps/sas/macro.library/bootstrap.models.sas';",
    "data screen; set built;", "run;", ...)
}

bc_model_marked <- function(out) any(startsWith(trimws(bc_region(out$runner, "bc-model")), "# EDIT:"))

test_that("a PROC=PHREG %BOOTREG call fills the bc runner's model, data and screen and the report's EXPECT_BOOT", {
  out <- bc_migrate(bc_job(paste("%bootreg(model iv_dead*dead(0) = age female bmi, in=screen, proc=phreg,",
                                 "resampl=400, sle=0.2, sls=0.1, seed=11);")))
  env <- bc_values(out)
  expect_identical(env$TIME, "iv_dead")
  expect_identical(env$EVENT, "dead")
  expect_identical(env$POOL, c("age", "female", "bmi"))
  expect_identical(env$DATASET, "built")
  expect_identical(env$N_REP, 400)
  expect_identical(env$SLE, 0.2)
  expect_identical(env$SLS, 0.1)
  expect_identical(env$SEED, 11)
  expect_identical(env$EXPECT_BOOT, 400)
  for (name in c("bc-model", "bc-data", "bc-screen")) expect_false(any(grepl("EDIT:", bc_region(out$runner, name))))
  expect_false(any(grepl("EDIT:", bc_region(out$job, "bc-expect"))))
  # BASE is the author's: the SAS forces no term in, and the report's spread check watches it.
  expect_true(any(grepl("^# EDIT: the base model", out$runner)))
  expect_true(any(grepl("^FINISHED <- FALSE", out$runner)))
  expect_true(any(grepl("fit_cox", out$runner, fixed = TRUE)))
  expect_silent(parse(text = out$runner))
  # Build the formula as the runner does, from the values the converter wrote.
  build <- grep("^model <- ", out$runner, value = TRUE)
  expect_length(build, 1L)
  expect_s3_class(eval(parse(text = sub("^model <- ", "", build)), env), "formula")
  expect_true(any(grepl("^Runner: bc[.]dead[.]screen[.]runner[.]R", out$report)))
  expect_true(any(grepl("Breslow", out$report, fixed = TRUE)))
  expect_true(any(grepl("likelihood-ratio test", out$report, fixed = TRUE)))
})

test_that("the PHREG model may be written with spaces, and the macro's ORDER= does not reach it", {
  out <- bc_migrate(bc_job("%bootreg(model iv_dead * dead (0) = age, in=screen, proc=PHREG, order=ascending);"))
  env <- bc_values(out)
  expect_identical(c(env$TIME, env$EVENT, env$POOL), c("iv_dead", "dead", "age"))
  expect_identical(env$N_REP, 1000)
})

test_that("bc reads PROC=PHREG only, and the other %BOOTREG refusals hold", {
  # PROC= defaults to LOGISTIC, which is bl's screen.
  out <- bc_migrate(bc_job("%bootreg(model iv_dead*dead(0) = age, in=screen);"))
  expect_true(any(grepl("EDIT:", bc_region(out$runner, "bc-screen"), fixed = TRUE)))
  expect_true(any(grepl("a logistic screen is bl and a linear screen br", out$report, fixed = TRUE)))
  out <- bc_migrate(bc_job("%bootreg(model iv_dead*dead(0) = age, in=screen, proc=phreg, include=1);"))
  expect_true(any(grepl("forces or limits the selection", out$report, fixed = TRUE)))
  expect_true(bc_model_marked(out))
})

test_that("a PHREG model the runner cannot fit refuses, and every region keeps its markers", {
  cases <- c(
    no_star = "model dead = age",
    two_censor = "model iv_dead*dead(0, 2) = age",
    other_censor = "model iv_dead*dead(1) = age",
    counting = "model (start, stop)*dead(0) = age",
    same_column = "model dead*dead(0) = age",
    event_offered = "model iv_dead*dead(0) = age dead",
    time_offered = "model iv_dead*dead(0) = iv_dead age",
    interaction = "model iv_dead*dead(0) = age*female",
    name_list = "model iv_dead*dead(0) = age female / ties=efron"
  )
  for (name in names(cases)) {
    out <- bc_migrate(bc_job(paste0("%bootreg(", cases[[name]], ", in=screen, proc=phreg);")))
    expect_true(bc_model_marked(out), info = name)
    expect_true(any(grepl("EDIT:", bc_region(out$runner, "bc-screen"), fixed = TRUE)), info = name)
    expect_true(any(grepl("EDIT:", bc_region(out$job, "bc-expect"), fixed = TRUE)), info = name)
  }
})

test_that("an event the dataset does not hold as 0/1 keeps the model's markers", {
  sas <- bc_job("%bootreg(model iv_dead*dead(0) = age female, in=screen, proc=phreg);")
  # Coded 0/2, coded as text, with no event at all, and entirely missing.
  for (recode in list(function(x) x * 2L, function(x) ifelse(x == 1L, "yes", "no"), function(x) x * 0L,
                      function(x) rep(NA_integer_, length(x)))) {
    root <- migration_study_fixture(edit_built = function(d) {
      d$dead <- recode(d$dead)
      d
    })
    out <- bc_migrate(sas, root = root)
    expect_true(bc_model_marked(out))
    expect_true(any(grepl("not coded 0/1", out$report, fixed = TRUE)))
    # The screen's settings still migrate.
    expect_identical(bc_values(out)$N_REP, 1000)
  }
  # With no registered dataset, the model migrates and asks the author to confirm the event.
  out <- bc_migrate(c("%inc '/programs/apps/sas/macro.library/bootstrap.models.sas';", "data screen; set other; run;",
                      "%bootreg(model iv_dead*dead(0) = age, in=screen, proc=phreg);"))
  model <- bc_region(out$runner, "bc-model")
  expect_true(any(grepl("that EVENT is 0/1", model, fixed = TRUE)))
  expect_true(any(model == "EVENT <- \"dead\""))
})

test_that("a time or candidate the DATA steps made keeps the model's markers", {
  out <- bc_migrate(bc_job("%bootreg(model iv_death*dead(0) = age, in=screen, proc=phreg);"))
  expect_true(bc_model_marked(out))
  expect_true(any(grepl("The time, the event or a candidate is not a column of the registered dataset", out$report, fixed = TRUE)))
  expect_true(any(grepl("then set TIME, EVENT and POOL", out$report, fixed = TRUE)))
})

test_that("the model takes each column as the registered dataset reads it", {
  # read_built() lowercases a file's names, and the runner reads through it.
  root <- migration_study_fixture(edit_built = function(d) {
    names(d)[names(d) == "iv_dead"] <- "IV_DEAD"
    d
  })
  env <- bc_values(bc_migrate(bc_job("%bootreg(model iv_dead*DEAD(0) = age, in=screen, proc=phreg);"), root = root))
  expect_identical(env$TIME, "iv_dead")
  expect_identical(env$EVENT, "dead")
})

test_that("a time the dataset holds negative for some rows keeps the model's markers", {
  # PROC PHREG leaves out a row with a negative failure time; coxph() keeps a negative censored time.
  root <- migration_study_fixture(edit_built = function(d) {
    d$iv_dead[seq_len(3L)] <- -d$iv_dead[seq_len(3L)]
    d
  })
  out <- bc_migrate(bc_job("%bootreg(model iv_dead*dead(0) = age female, in=screen, proc=phreg);"), root = root)
  expect_true(bc_model_marked(out))
  expect_true(any(grepl("negative for some rows", out$report, fixed = TRUE)))
  expect_identical(bc_values(out)$N_REP, 1000)
  # With no registered dataset, the author is asked to confirm it.
  out <- bc_migrate(c("%inc '/programs/apps/sas/macro.library/bootstrap.models.sas';", "data screen; set other; run;",
                      "%bootreg(model iv_dead*dead(0) = age, in=screen, proc=phreg);"))
  expect_true(any(grepl("that TIME is never negative", bc_region(out$runner, "bc-model"), fixed = TRUE)))
})

test_that("a column SAS names but R cannot use in the runner's formula keeps the model's markers", {
  # `_time` is a SAS name, and `repeat` is reserved in R; either breaks the formula the runner builds.
  for (name in c("_time", "repeat")) {
    root <- migration_study_fixture(edit_built = function(d) {
      d[[name]] <- d$iv_dead
      d
    })
    out <- bc_migrate(bc_job(paste0("%bootreg(model ", name, "*dead(0) = age, in=screen, proc=phreg);")), root = root)
    expect_true(bc_model_marked(out), info = name)
    expect_true(any(grepl("is not a name R can use", out$report, fixed = TRUE)), info = name)
    # With no registered dataset, too.
    out <- bc_migrate(c("%inc '/programs/apps/sas/macro.library/bootstrap.models.sas';", "data screen; set other; run;",
                        paste0("%bootreg(model iv_dead*dead(0) = age ", name, ", in=screen, proc=phreg);")))
    expect_true(bc_model_marked(out), info = name)
  }
})
