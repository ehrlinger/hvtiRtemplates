# The lm converter reads one PROC LOGISTIC into the model choices of the six
# lm model templates. Every SAS job here is synthetic and written by the test.

lm_migrate <- function(sas, qualifier = "binary", .local_envir = parent.frame()) {
  root <- migration_study_fixture(.local_envir = .local_envir)  # nolint: object_usage_linter.
  path <- file.path(root, "analyses", "lm.dead.sas")
  writeLines(sas, path)
  job <- suppressMessages(migrate_job(path, "dead", "model", prefix = "lm", qualifier = qualifier, root = root))
  list(job = readLines(job, warn = FALSE), report = readLines(sub("[.]qmd$", "-migration.md", job), warn = FALSE))
}

lm_region <- function(lines) {
  first <- match("# MIGRATE-BEGIN: lm-model", trimws(lines))
  last <- match("# MIGRATE-END: lm-model", trimws(lines))
  lines[seq.int(first + 1L, last - 1L)]
}

lm_template_region <- function(qualifier) lm_region(readLines(template_path("lm", qualifier = qualifier), warn = FALSE))

lm_choices <- function(lines) {
  env <- new.env()
  eval(parse(text = lm_region(lines)), env)
  env
}

lm_section <- function(report, title) {
  at <- match(paste0("## ", title), report)
  end <- at + match(TRUE, startsWith(report[-seq_len(at)], "## "))
  report[seq.int(at + 1L, if (is.na(end)) length(report) else end - 1L)]
}

lm_lines <- function(section) as.integer(sub("^- line=([0-9]+);.*$", "\\1", grep("^- line=[0-9]+;", section, value = TRUE)))

lm_reasons <- function(report) sub("^.*; reason=", "", grep("; reason=", report, value = TRUE))

lm_job <- c(
  "* A synthetic lm job;",
  "proc logistic data=est.imputed descending;",
  "  by _imputation_;",
  "  model dead(event='1') = age female nyha / clodds=wald;",
  "  ods output parameterestimates=pe covb=cv;",
  "run;",
  "proc mianalyze parms=pe covb=cv;",
  "  modeleffects intercept age female nyha;",
  "run;"
)

test_that("the template's own PREDICTORS differ from every list a test expects migrated", {
  # A held value equal to a migrated one would let a refusal pass as a migration.
  template <- lm_choices(c("# MIGRATE-BEGIN: lm-model", lm_template_region("binary"), "# MIGRATE-END: lm-model"))
  expect_false(identical(template$PREDICTORS, c("ef", "nyha")))
  expect_false(identical(template$PREDICTORS, c("age", "female", "nyha")))
})

test_that("a job with no BY _IMPUTATION_ fits one dataset", {
  out <- lm_migrate(c("proc logistic data=x;", "  model dead = age;", "run;"))
  expect_null(lm_choices(out$job)$IMPUTATION)
  expect_false(any(grepl("^# The SAS (MODEL|PROC)", lm_region(out$job))))
})

# The tests above are cheap and run everywhere, CRAN included. The rest of this file is among the slowest in a
# CRAN-mode check, so it runs only with NOT_CRAN=true, as on CI and in devtools::test(), to keep
# R CMD check --as-cran under CRAN's 10-minute budget.
testthat::skip_on_cran()

test_that("lm migrates the response, plain predictors and BY _IMPUTATION_", {
  out <- lm_migrate(lm_job)
  env <- lm_choices(out$job)
  expect_identical(env$OUTCOME, "dead")
  expect_identical(env$PREDICTORS, c("age", "female", "nyha"))
  expect_identical(env$IMPUTATION, "_imputation_")
  template <- lm_choices(c("# MIGRATE-BEGIN: lm-model", lm_template_region("binary"), "# MIGRATE-END: lm-model"))
  expect_identical(env$OUTCOME_LEVELS, template$OUTCOME_LEVELS)
  expect_identical(env$EVENT_LEVEL, template$EVENT_LEVEL)
  region <- lm_region(out$job)
  expect_length(grep("^(OUTCOME|PREDICTORS|IMPUTATION) <- .*EDIT:", region), 0L)
  expect_length(grep("^(OUTCOME_LEVELS|EVENT_LEVEL) <- .*# EDIT:", region), 2L)
  expect_true("# The SAS MODEL named its response dead(event='1')." %in% region)
  expect_true("# The SAS PROC LOGISTIC statement gave DESCENDING." %in% region)
  expect_identical(lm_lines(lm_section(out$report, "Translated")), c(3L, 4L))
  expect_true(all(7:9 %in% lm_lines(lm_section(out$report, "Ignored"))))
  expect_true(all(c(2L, 5L, 6L) %in% lm_lines(lm_section(out$report, "Unresolved"))))
})

test_that("SAS names are lowercased", {
  env <- lm_choices(lm_migrate(c("PROC LOGISTIC DATA=X;", "  MODEL DEAD = EF NYHA;", "RUN;"))$job)
  expect_identical(env$OUTCOME, "dead")
  expect_identical(env$PREDICTORS, c("ef", "nyha"))
})

test_that("each lm model template takes its own response choice and family", {
  plain <- c("proc logistic data=x;", "  model trt = ef nyha;", "run;")
  glogit <- c("proc logistic data=x;", "  model trt(ref='a') = ef nyha / link=glogit;", "run;")
  cases <- list(binary = plain, ordinal = plain, nominal = glogit,
                propensity_binary = plain, propensity_ordinal = plain, propensity_nominal = glogit)
  for (q in names(cases)) {
    env <- lm_choices(lm_migrate(cases[[q]], q)$job)
    response <- if (startsWith(q, "propensity")) env$TREATMENT else env$OUTCOME
    expect_identical(response, "trt", info = q)
    expect_identical(env$PREDICTORS, c("ef", "nyha"), info = q)
  }
  for (q in c("binary", "propensity_ordinal")) {
    out <- lm_migrate(glogit, q)
    expect_identical(lm_region(out$job), lm_template_region(q), info = q)
    expect_true(any(grepl("is the nominal template's model", lm_section(out$report, "Unresolved"))), info = q)
  }
  out <- lm_migrate(plain, "nominal")
  expect_identical(lm_region(out$job), lm_template_region("nominal"))
  expect_true(any(grepl("which the nominal template's model is", lm_section(out$report, "Unresolved"))))
})

test_that("an ordinal job notes SAS's cumulative direction unless DESCENDING was given", {
  note <- "^# SAS's cumulative logit modeled the probability of the lower ordered values"
  out <- lm_migrate(c("proc logistic data=x;", "  model grade = age;", "run;"), "ordinal")
  expect_length(grep(note, lm_region(out$job)), 1L)
  out <- lm_migrate(c("proc logistic data=x descending;", "  model grade = age;", "run;"), "ordinal")
  expect_length(grep(note, lm_region(out$job)), 0L)
  out <- lm_migrate(c("proc logistic data=x;", "  model dead = age;", "run;"), "binary")
  expect_length(grep(note, lm_region(out$job)), 0L)
})

test_that("PREDICTORS keeps the template's value whenever the MODEL list is not the model", {
  refusals <- list(
    interaction = c("proc logistic data=x;", "  model dead = age female age*female;", "run;"),
    bar = c("proc logistic data=x;", "  model dead = age|female;", "run;"),
    macro = c("proc logistic data=x;", "  model dead = &covars;", "run;"),
    selection = c("proc logistic data=x;", "  model dead = age female / selection=stepwise;", "run;"),
    include = c("proc logistic data=x;", "  model dead = age female / include=1;", "run;"),
    noint = c("proc logistic data=x;", "  model dead = age female / noint;", "run;"),
    offset = c("proc logistic data=x;", "  model dead = age female / offset=lo;", "run;"),
    weight = c("proc logistic data=x;", "  weight w;", "  model dead = age female;", "run;"),
    strata = c("proc logistic data=x;", "  strata pair;", "  model dead = age female;", "run;"),
    class = c("proc logistic data=x;", "  class nyha (ref='1') / param=ref;", "  model dead = age nyha;", "run;"),
    derived = c("data x; set est.built; age = age / 10; run;", "proc logistic data=x;", "  model dead = age female;", "run;"),
    conditional = c("data x; set est.built; if redo then female = 0; run;", "proc logistic data=x;",
                    "  model dead = age female;", "run;"),
    renamed = c("data x; set est.built(rename=(old=age)); run;", "proc logistic data=x;", "  model dead = age;", "run;"),
    merged = c("data x; set est.built; merge extra; by ccfid; run;", "proc logistic data=x;", "  model dead = age;", "run;"),
    # Options a macro variable sets may select the effects or drop the intercept.
    option_macro = c("proc logistic data=x;", "  model dead = age female / &opts;", "run;"),
    # _ALL_ makes every variable a category, the predictors among them.
    class_all = c("proc logistic data=x;", "  class _all_;", "  model dead = age female;", "run;"),
    # An EFFECT statement builds a MODEL effect that is not a column.
    effect = c("proc logistic data=x;", "  effect spl = spline(age);", "  model dead = spl female;", "run;")
  )
  template <- grep("^PREDICTORS <- ", lm_template_region("binary"), value = TRUE)
  for (k in names(refusals)) {
    out <- lm_migrate(refusals[[k]])
    region <- lm_region(out$job)
    expect_identical(grep("^PREDICTORS <- ", region, value = TRUE), template, info = k)
    expect_length(grep("^# EDIT: PREDICTORS keeps the template's value", region), 1L)
    expect_identical(lm_choices(out$job)$OUTCOME, "dead", info = k)
    expect_true(any(grepl("PREDICTORS was not migrated", lm_section(out$report, "Unresolved"))), info = k)
  }
})

test_that("a CLASS statement on the response alone, or a derived column the model does not use, keeps PREDICTORS", {
  out <- lm_migrate(c("data x; set est.built; bmi = wt / ht; run;", "proc logistic data=x;", "  class dead;",
                      "  model dead = ef nyha;", "run;"))
  expect_identical(lm_choices(out$job)$PREDICTORS, c("ef", "nyha"))
})

test_that("a step nothing can migrate from leaves the whole region at the template's text", {
  refused <- list(
    none = c("data x; set est.built; run;"),
    trials = c("proc logistic data=x;", "  model r/n = age;", "run;"),
    by_group = c("proc logistic data=x;", "  by sex;", "  model dead = age;", "run;"),
    two_models = c("proc logistic data=x;", "  model dead = age;", "  model dead = age female;", "run;"),
    disagree = c("proc logistic data=x;", "  model dead = age;", "run;", "proc logistic data=x;",
                 "  model dead = age female;", "run;"),
    dormant = c("%macro fit;", "proc logistic data=x;", "  model dead = age;", "run;", "%mend;"),
    # A statement made of a macro variable may weight, subset or change the fit.
    macro_statement = c("%let wt = weight w;", "proc logistic data=x;", "  model dead = age;", "  &wt;", "run;"),
    # PROC LOGISTIC options a macro variable sets may subset the data or order the levels.
    macro_head = c("proc logistic data=x &popts;", "  model dead = age;", "run;")
  )
  for (k in names(refused)) {
    out <- lm_migrate(refused[[k]])
    expect_identical(lm_region(out$job), lm_template_region("binary"), info = k)
    expect_length(lm_lines(lm_section(out$report, "Translated")), 0L)
    expect_true(any(grepl("^- line=NA; text=PROC LOGISTIC;", lm_section(out$report, "Unresolved"))), info = k)
  }
  dormant <- lm_migrate(refused$dormant)
  expect_true(any(grepl("%MACRO definition", lm_section(dormant$report, "Unresolved"))))
})

test_that("two PROC LOGISTIC steps agree only when everything that shapes the fit matches", {
  out <- lm_migrate(c("proc logistic data=x;", "  model dead = ef nyha;", "run;",
                      "proc logistic data=y;", "  model dead = ef nyha;", "run;"))
  expect_identical(lm_choices(out$job)$PREDICTORS, c("ef", "nyha"))
  differ <- list(
    options = c("  model dead = ef nyha / rsquare;"),
    class = c("  class nyha;", "  model dead = ef nyha;"),
    weight = c("  weight w;", "  model dead = ef nyha;"),
    response = c("  model dead(event='1') = ef nyha;")
  )
  for (k in names(differ)) {
    out <- lm_migrate(c("proc logistic data=x;", "  model dead = ef nyha;", "run;", "proc logistic data=y;", differ[[k]], "run;"))
    expect_identical(lm_region(out$job), lm_template_region("binary"), info = k)
  }
  out <- lm_migrate(c("proc logistic data=x;", "  model dead = ef nyha;", "run;",
                      "proc logistic data=y descending;", "  model dead = ef nyha;", "run;"))
  expect_identical(lm_region(out$job), lm_template_region("binary"))
})

test_that("a link other than the logit, or a penalized or partial odds fit, migrates nothing", {
  fits <- list(
    binary = c("  model dead = ef / link=probit;", "  model dead = ef / link=cloglog;", "  model dead = ef / firth;"),
    ordinal = c("  model grade = ef / link=alogit;", "  model grade = ef / unequalslopes;", "  model grade = ef / equalslopes;")
  )
  for (q in names(fits)) for (m in fits[[q]]) {
    out <- lm_migrate(c("proc logistic data=x;", m, "run;"), q)
    expect_identical(lm_region(out$job), lm_template_region(q), info = m)
  }
  out <- lm_migrate(c("proc logistic data=x;", "  model dead = ef nyha / link=logit;", "run;"))
  expect_identical(lm_choices(out$job)$PREDICTORS, c("ef", "nyha"))
})

test_that("a CLASS statement the converter cannot read holds PREDICTORS", {
  for (cls in c("  class &cl;", "  class x1-x3;", "  class grp(ref='a/b') nyha;")) {
    out <- lm_migrate(c("proc logistic data=x;", cls, "  model dead = ef nyha x2;", "run;"))
    expect_length(grep("^# EDIT: PREDICTORS keeps the template's value", lm_region(out$job)), 1L)
  }
  # A quoted / no longer cuts the list: nyha is read as a CLASS variable.
  out <- lm_migrate(c("proc logistic data=x;", "  class grp(ref='a/b') nyha;", "  model dead = ef nyha;", "run;"))
  expect_true(any(grepl("is in a CLASS statement", lm_region(out$job))))
})

test_that("a fit the converter cannot see holds every model choice", {
  hidden <- list(
    dormant = c("%macro fit(v);", "proc logistic data=x; model dead = &v; run;", "%mend;",
                "proc logistic data=x;", "  model dead = ef;", "run;", "%fit(ef nyha);"),
    call = c("proc logistic data=x;", "  model dead = ef;", "run;", "%final_model;"),
    include = c("%include '/macros/fit.sas';", "proc logistic data=x;", "  model dead = ef;", "run;"),
    uncalled = c("%macro fit;", "proc logistic data=x; model dead = ef nyha; run;", "%mend;",
                 "proc logistic data=x;", "  model dead = ef;", "run;")
  )
  for (k in names(hidden)) {
    out <- lm_migrate(hidden[[k]])
    expect_identical(lm_region(out$job), lm_template_region("binary"), info = k)
  }
  # Macro language statements are not calls.
  out <- lm_migrate(c("%let x = 1;", "%put &x;", "proc logistic data=x;", "  model dead = ef nyha;", "run;"))
  expect_identical(lm_choices(out$job)$PREDICTORS, c("ef", "nyha"))
  # Nor is a macro definition: one that is never called and fits nothing hides no model.
  out <- lm_migrate(c("%macro tidy;", "proc datasets lib=work kill; run;", "%mend;",
                      "proc logistic data=x;", "  model dead = ef nyha;", "run;"))
  expect_identical(lm_choices(out$job)$PREDICTORS, c("ef", "nyha"))
})

test_that("a RENAME statement or a PROC that writes data holds PREDICTORS", {
  writers <- list(
    c("data x; set est.built; rename ef_adj = ef; run;"),
    c("proc rank data=x out=x groups=4; var ef; run;"),
    c("proc standard data=x out=x mean=0; var ef; run;"),
    c("proc sql; create table x as select ccfid, ef_adj as ef from y; quit;")
  )
  for (w in writers) {
    out <- lm_migrate(c(w, "proc logistic data=x;", "  model dead = ef nyha;", "run;"))
    expect_length(grep("^# EDIT: PREDICTORS keeps the template's value", lm_region(out$job)), 1L)
  }
})

test_that("a subset of the fitted rows is reported as one", {
  out <- lm_migrate(c("proc logistic data=x(where=(redo = 0));", "  where age > 18;", "  model dead = ef;", "run;"))
  unresolved <- lm_section(out$report, "Unresolved")
  expect_length(grep("Fits the model to a subset of the rows", unresolved), 2L)
})

test_that("DESCENDING is read from the response or the PROC, never from a dataset name", {
  note <- "^# SAS's cumulative logit modeled the probability of the lower ordered values"
  out <- lm_migrate(c("proc logistic data=x;", "  model grade(descending) = ef;", "run;"), "ordinal")
  expect_length(grep(note, lm_region(out$job)), 0L)
  out <- lm_migrate(c("proc logistic data=desc;", "  model dead = ef;", "run;"))
  expect_false("# The SAS PROC LOGISTIC statement gave DESCENDING." %in% lm_region(out$job))
})

test_that("lm withholds DATALINES and never quotes the source in a reason", {
  out <- lm_migrate(c(
    "data ids;", "  input ccfid;", "  datalines;", "1234567", ";", "run;",
    "proc logistic data=x;", "  model zebra(event='Striped') = age;", "run;"
  ))
  expect_false(any(grepl("1234567|Striped", out$report)))
  expect_false(any(grepl("zebra|age", lm_reasons(out$report))))
  expect_true(any(grepl("EDIT: review withheld SAS source", out$job, fixed = TRUE)))
})
