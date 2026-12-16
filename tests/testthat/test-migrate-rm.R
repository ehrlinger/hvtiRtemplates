# The rm converter reads one PROC REG or PROC GLM into the model choices of the
# two rm templates. Every SAS job here is synthetic and written by the test.

rm_migrate <- function(sas, qualifier = "linear", .local_envir = parent.frame()) {
  root <- migration_study_fixture(.local_envir = .local_envir)  # nolint: object_usage_linter.
  path <- file.path(root, "analyses", "rm.los.sas")
  writeLines(sas, path)
  job <- suppressMessages(migrate_job(path, "los", "model", prefix = "rm", qualifier = qualifier, root = root))
  list(job = readLines(job, warn = FALSE), report = readLines(sub("[.]qmd$", "-migration.md", job), warn = FALSE))
}

rm_region <- function(lines) {
  first <- match("# MIGRATE-BEGIN: rm-model", trimws(lines))
  last <- match("# MIGRATE-END: rm-model", trimws(lines))
  lines[seq.int(first + 1L, last - 1L)]
}

rm_template_region <- function(qualifier = "linear") {
  rm_region(readLines(template_path("rm", qualifier = qualifier), warn = FALSE))
}

rm_choices <- function(lines) {
  env <- new.env()
  eval(parse(text = rm_region(lines)), env)
  env
}

rm_edits <- function(lines) grep("EDIT:", rm_region(lines), value = TRUE)

rm_reasons <- function(report) sub("^.*; reason=", "", grep("; reason=", report, value = TRUE))

rm_job <- function(..., model = "  model los = age female;") {
  c("* A synthetic rm job;", ..., "proc reg data=built;", model, "run;")
}

test_that("a response made as log() of a column migrates as that column on the log scale", {
  out <- rm_migrate(rm_job("data built; set built;", "  l_los = log(los);", "run;", model = "  model l_los = age female;"))
  env <- rm_choices(out$job)
  expect_identical(env$OUTCOME, "los")
  expect_identical(env$RESPONSE_SCALE, "log")
  expect_identical(env$PREDICTORS, c("age", "female"))
  expect_length(rm_edits(out$job), 0L)
})

# The tests above are cheap and run everywhere, CRAN included. The rest of this file is among the slowest in a
# CRAN-mode check, so it runs only with NOT_CRAN=true, as on CI and in devtools::test(), to keep
# R CMD check --as-cran under CRAN's 10-minute budget.
testthat::skip_on_cran()

test_that("rm migrates the response, plain predictors and BY _IMPUTATION_ from a PROC REG", {
  out <- rm_migrate(c(
    "* A synthetic rm job;",
    "proc reg data=imputed;",
    "  by _imputation_;",
    "  model los = age female / clb;",
    "  ods output parameterestimates=pe;",
    "run;",
    "proc mianalyze parms=pe;",
    "  modeleffects intercept age female;",
    "run;"
  ))
  env <- rm_choices(out$job)
  expect_identical(env$OUTCOME, "los")
  expect_identical(env$RESPONSE_SCALE, "identity")
  expect_identical(env$PREDICTORS, c("age", "female"))
  expect_identical(env$IMPUTATION, "_imputation_")
  # Every marker the four choices carried is met, the one above OUTCOME and RESPONSE_SCALE included.
  expect_length(rm_edits(out$job), 0L)
  expect_true("# The continuous outcome, named as the column." %in% rm_region(out$job))
})

test_that("any other derived response keeps OUTCOME and RESPONSE_SCALE for review", {
  derived <- list(
    log10 = c("data built; set built;", "  l_los = log10(los);", "run;"),
    shifted = c("data built; set built;", "  l_los = log(los + 1);", "run;"),
    conditional = c("data built; set built;", "  if los > 0 then l_los = log(los);", "run;"),
    twice = c("data built; set built;", "  l_los = log(los);", "  l_los = min(l_los, 5);", "run;"),
    merged = c("data built; merge built extra; by ccfid;", "  l_los = log(los);", "run;"),
    in_place = c("data built; set built;", "  l_los = log(l_los);", "run;")
  )
  template <- rm_template_region()
  for (name in names(derived)) {
    out <- rm_migrate(rm_job(derived[[name]], model = "  model l_los = age female;"))
    region <- rm_region(out$job)
    expect_identical(region[match("OUTCOME <- \"continuous_outcome\"", region)], "OUTCOME <- \"continuous_outcome\"",
                     info = name)
    expect_identical(region[startsWith(region, "RESPONSE_SCALE")], template[startsWith(template, "RESPONSE_SCALE")],
                     info = name)
    expect_true(any(grepl("^# EDIT: OUTCOME keeps the template's value", region)), info = name)
    expect_true(any(grepl("OUTCOME and RESPONSE_SCALE were not migrated", rm_reasons(out$report), fixed = TRUE)),
                info = name)
  }
})

test_that("a PROC GLM with no CLASS migrates, a later step's log() is not the response, and SELECTION=NONE is exact", {
  out <- rm_migrate(c("* A synthetic rm job;", "proc glm data=built;", "  model los = age female / solution;", "run;",
                      "data plot; set built;", "  los = log(los);", "run;"))
  env <- rm_choices(out$job)
  expect_identical(env$OUTCOME, "los")
  expect_identical(env$RESPONSE_SCALE, "identity")
  expect_identical(env$PREDICTORS, c("age", "female"))
  out <- rm_migrate(rm_job(model = "  model los = age female / selection=none;"))
  expect_identical(rm_choices(out$job)$PREDICTORS, c("age", "female"))
})

test_that("PREDICTORS keeps its marker when the MODEL is not an exact list of master columns", {
  inexact <- list(
    class = c("proc glm data=built;", "  class female;", "  model los = age female;", "run;"),
    selection = c("proc reg data=built;", "  model los = age female / selection=stepwise;", "run;"),
    interaction = c("proc glm data=built;", "  model los = age age*female;", "run;"),
    weight = c("proc reg data=built;", "  weight w;", "  model los = age female;", "run;"),
    derived = c("data built; set built;", "  agesq = age * age;", "run;", "proc reg data=built;",
                "  model los = age agesq;", "run;")
  )
  template <- rm_template_region()
  for (name in names(inexact)) {
    out <- rm_migrate(c("* A synthetic rm job;", inexact[[name]]))
    region <- rm_region(out$job)
    expect_identical(rm_choices(out$job)$OUTCOME, "los", info = name)
    expect_identical(region[startsWith(region, "PREDICTORS")], template[startsWith(template, "PREDICTORS")], info = name)
    expect_true(any(grepl("PREDICTORS was not migrated", rm_reasons(out$report), fixed = TRUE)), info = name)
  }
})

test_that("a fit the template does not make, or cannot see, migrates nothing", {
  refused <- list(
    repeated = c("proc glm data=built;", "  model los = age;", "  repeated time;", "run;"),
    random = c("proc glm data=built;", "  class surgeon;", "  model los = age surgeon;", "  random surgeon;", "run;"),
    by_group = c("proc reg data=built;", "  by female;", "  model los = age;", "run;"),
    macro = c("%include 'vars.sas';", "proc reg data=built;", "  model los = age &vars;", "run;"),
    dormant = c("%macro fit;", "proc reg data=built;", "  model los = age;", "run;", "%mend;"),
    disagree = c("proc reg data=built;", "  model los = age;", "run;", "proc reg data=built;", "  model los = age female;",
                 "run;"),
    none = c("proc means data=built;", "  var los;", "run;")
  )
  template <- rm_template_region()
  for (name in names(refused)) {
    out <- rm_migrate(c("* A synthetic rm job;", refused[[name]]))
    expect_identical(rm_region(out$job), template, info = name)
    expect_true(any(grepl("so the model choices keep the template's values", rm_reasons(out$report), fixed = TRUE)),
                info = name)
  }
})

test_that("the balancing template migrates the same way and keeps N_STRATA for review", {
  out <- rm_migrate(rm_job(model = "  model dose = age female;"), qualifier = "balancing_continuous")
  env <- rm_choices(out$job)
  expect_identical(env$OUTCOME, "dose")
  expect_identical(env$RESPONSE_SCALE, "identity")
  expect_identical(env$PREDICTORS, c("age", "female"))
  expect_identical(rm_edits(out$job), grep("^N_STRATA", rm_template_region("balancing_continuous"), value = TRUE))
})

test_that("a log() response made under a condition keeps OUTCOME and RESPONSE_SCALE for review", {
  conditioned <- list(
    do_block = c("data built; set built;", "  if female = 1 then do;", "    l_los = log(los);", "  end;", "run;"),
    uncalled_macro = c("%macro prep;", "data built; set built;", "  l_los = log(los);", "run;", "%mend;"),
    macro_if = c("%let go = 1;", "data built; set built;", "  %if &go = 1 %then %do;", "  l_los = log(los);", "  %end;",
                 "run;")
  )
  for (name in names(conditioned)) {
    out <- rm_migrate(rm_job(conditioned[[name]], model = "  model l_los = age female;"))
    region <- rm_region(out$job)
    expect_identical(region[grep("^(OUTCOME|RESPONSE_SCALE) <- ", region)],
                     grep("^(OUTCOME|RESPONSE_SCALE) <- ", rm_template_region(), value = TRUE), info = name)
    expect_true(any(grepl("OUTCOME and RESPONSE_SCALE were not migrated", rm_reasons(out$report), fixed = TRUE)),
                info = name)
  }
})

test_that("PREDICTORS keeps its marker when MODEL options, CLASS or PROC REG statements may change the model", {
  inexact <- list(
    macro_options = c("proc reg data=built;", "  model los = age female / &opts;", "run;"),
    class_all = c("proc glm data=built;", "  class _all_;", "  model los = age female;", "run;"),
    class_numeric = c("proc glm data=built;", "  class _numeric_;", "  model los = age female;", "run;")
  )
  for (name in names(inexact)) {
    out <- rm_migrate(c("* A synthetic rm job;", inexact[[name]]))
    expect_true(any(grepl("^PREDICTORS <- c\\(\"age\", \"female\"\\) +# EDIT:", rm_region(out$job))), info = name)
    expect_true(any(grepl("PREDICTORS was not migrated", rm_reasons(out$report), fixed = TRUE)), info = name)
  }
  refused <- list(
    add = c("proc reg data=built;", "  model los = age;", "  add female;", "  print;", "run;"),
    delete = c("proc reg data=built;", "  model los = age female;", "  delete female;", "run;"),
    reweight = c("proc reg data=built;", "  model los = age female;", "  reweight obs. = 3;", "run;"),
    refit = c("proc reg data=built;", "  model los = age female;", "  refit;", "run;"),
    two_cohorts = c("proc reg data=males;", "  model los = age;", "run;", "proc reg data=females;", "  model los = age;",
                    "run;")
  )
  for (name in names(refused)) {
    out <- rm_migrate(c("* A synthetic rm job;", refused[[name]]))
    expect_identical(rm_region(out$job), rm_template_region(), info = name)
    expect_true(any(grepl("so the model choices keep the template's values", rm_reasons(out$report), fixed = TRUE)),
                info = name)
  }
})

test_that("fits of one model to one dataset under different WHERE= options migrate nothing", {
  out <- rm_migrate(c("* A synthetic rm job;", "proc reg data=built(where=(female = 1));", "  model los = age;", "run;",
                      "proc reg data=built(where=(female = 0));", "  model los = age;", "run;"))
  expect_identical(rm_region(out$job), rm_template_region())
})

test_that("PROC REG statements after RUN and before QUIT are part of the step", {
  refused <- list(
    delete = c("proc reg data=built;", "  model los = age female ef;", "run;", "  delete ef;", "run;", "quit;"),
    second_model = c("proc reg data=built;", "  model los = age female;", "run;", "  model los = age;", "run;", "quit;")
  )
  for (name in names(refused)) {
    out <- rm_migrate(c("* A synthetic rm job;", refused[[name]]))
    expect_identical(rm_region(out$job), rm_template_region(), info = name)
  }
})

test_that("a log() response is read only from the dataset the fit reads, and SELECT's END closes nothing else", {
  held <- list(
    other_dataset = c("data other; set built;", "  l_los = log(los);", "run;"),
    select_then_do = c("data built; set built;", "  select (female);", "    when (1) put 'one';", "    otherwise;",
                       "  end;", "  if age > 60 then do;", "    l_los = log(los);", "  end;", "run;")
  )
  for (name in names(held)) {
    out <- rm_migrate(rm_job(held[[name]], model = "  model l_los = age female;"))
    region <- rm_region(out$job)
    expect_identical(region[grep("^(OUTCOME|RESPONSE_SCALE) <- ", region)],
                     grep("^(OUTCOME|RESPONSE_SCALE) <- ", rm_template_region(), value = TRUE), info = name)
  }
  # The dataset the fit reads, with or without WORK., migrates.
  out <- rm_migrate(c("* A synthetic rm job;", "data work.built; set built;", "  l_los = log(los);", "run;",
                      "proc reg data=built;", "  model l_los = age female;", "run;"))
  expect_identical(rm_choices(out$job)$RESPONSE_SCALE, "log")
})

test_that("a VAR statement, a CLASS variable outside the MODEL or a macro-variable statement holds PREDICTORS", {
  inexact <- list(
    var = c("proc reg data=built;", "  var ef;", "  model los = age female;", "run;"),
    class_outside = c("proc glm data=built;", "  class site;", "  model los = age female;", "run;")
  )
  for (name in names(inexact)) {
    out <- rm_migrate(c("* A synthetic rm job;", inexact[[name]]))
    expect_true(any(grepl("^PREDICTORS <- c\\(\"age\", \"female\"\\) +# EDIT:", rm_region(out$job))), info = name)
  }
  out <- rm_migrate(c("* A synthetic rm job;", "proc reg data=built;", "  model los = age female;", "  &wt;", "run;"))
  expect_identical(rm_region(out$job), rm_template_region())
})

test_that("a DATA step between two fits of one model migrates nothing, and SELECTION= NONE is exact", {
  out <- rm_migrate(c("* A synthetic rm job;", "proc reg data=built;", "  model los = age female;", "run;",
                      "data built; set built;", "  los = log(los);", "run;",
                      "proc reg data=built;", "  model los = age female;", "run;"))
  expect_identical(rm_region(out$job), rm_template_region())
  out <- rm_migrate(rm_job(model = "  model los = age female / selection= none;"))
  expect_identical(rm_choices(out$job)$PREDICTORS, c("age", "female"))
})

test_that("a log() response holds when control flow, OTHERWISE or a later copy may change the saved rows", {
  held <- list(
    output_before = c("data built; set built;", "  output;", "  l_los = log(los);", "run;"),
    return_before = c("data built; set built;", "  if female = 1 then return;", "  l_los = log(los);", "run;"),
    otherwise = c("data built; set built;", "  l_los = log(los);", "run;", "data built; set built;", "  select (female);",
                  "    when (1) put 'one';", "    otherwise l_los = los;", "  end;", "run;"),
    replaced = c("data built; set built;", "  l_los = log(los);", "run;", "data built; set other;", "run;")
  )
  for (name in names(held)) {
    out <- rm_migrate(rm_job(held[[name]], model = "  model l_los = age female;"))
    region <- rm_region(out$job)
    expect_identical(region[grep("^(OUTCOME|RESPONSE_SCALE) <- ", region)],
                     grep("^(OUTCOME|RESPONSE_SCALE) <- ", rm_template_region(), value = TRUE), info = name)
  }
  # A later step that only reads the fit's dataset keeps the derivation.
  out <- rm_migrate(rm_job(c("data built; set built;", "  l_los = log(los);", "run;", "data built; set built;",
                             "  keep_me = 1;", "run;"), model = "  model l_los = age female;"))
  expect_identical(rm_choices(out$job)$RESPONSE_SCALE, "log")
})

test_that("fits whose DATA= or statements differ only in a quoted value's case migrate nothing", {
  out <- rm_migrate(c("* A synthetic rm job;", "proc reg data=built(where=(arm = 'A'));", "  model los = age;", "run;",
                      "proc reg data=built(where=(arm = 'a'));", "  model los = age;", "run;"))
  expect_identical(rm_region(out$job), rm_template_region())
  out <- rm_migrate(c("* A synthetic rm job;", "proc glm data=built;", "  where arm = 'A';", "  model los = age;", "run;",
                      "proc glm data=built;", "  where arm = 'a';", "  model los = age;", "run;"))
  expect_identical(rm_region(out$job), rm_template_region())
})

test_that("a TITLE between two fits of one model, or a SELECT on another column, still migrates", {
  out <- rm_migrate(c("* A synthetic rm job;", "proc reg data=built;", "  model los = ef bmi;", "run;", "title 'Second';",
                      "proc reg data=built;", "  model los = ef bmi;", "run;", "quit;"))
  expect_identical(rm_choices(out$job)$PREDICTORS, c("ef", "bmi"))
  out <- rm_migrate(rm_job("data built; set built;", "  select (site);", "    when (1) region = 'n';",
                           "    otherwise region = 's';", "  end;", "run;", model = "  model los = ef bmi;"))
  expect_identical(rm_choices(out$job)$PREDICTORS, c("ef", "bmi"))
  expect_identical(rm_choices(out$job)$OUTCOME, "los")
})
