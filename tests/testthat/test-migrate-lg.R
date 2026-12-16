# The lg converter reads a calibration job's %LOGIT and %LOGITGR calls into the
# study choices. Every SAS job here is synthetic and written by the test.

lg_migrate <- function(sas, .local_envir = parent.frame()) {
  root <- migration_study_fixture(.local_envir = .local_envir)  # nolint: object_usage_linter.
  dir <- file.path(root, "descriptive")
  dir.create(dir, showWarnings = FALSE)
  path <- file.path(dir, "lg.risk.explore.sas")
  writeLines(sas, path)
  job <- suppressMessages(migrate_job(path, "risk", "explore", prefix = "lg", root = root))
  list(job = readLines(job, warn = FALSE), report = readLines(sub("[.]qmd$", "-migration.md", job), warn = FALSE))
}

lg_region <- function(lines) {
  first <- match("# MIGRATE-BEGIN: lg-choices", trimws(lines))
  last <- match("# MIGRATE-END: lg-choices", trimws(lines))
  lines[seq.int(first + 1L, last - 1L)]
}

lg_choices <- function(lines) {
  env <- new.env()
  eval(parse(text = lg_region(lines)), env)
  env
}

lg_section <- function(report, title) {
  at <- match(paste0("## ", title), report)
  end <- at + match(TRUE, startsWith(report[-seq_len(at)], "## "))
  report[seq.int(at + 1L, if (is.na(end)) length(report) else end - 1L)]
}

lg_lines <- function(section) as.integer(sub("^- line=([0-9]+);.*$", "\\1", grep("^- line=[0-9]+;", section, value = TRUE)))

lg_reasons <- function(report) sub("^.*; reason=", "", grep("; reason=", report, value = TRUE))

lg_job <- function(...) {
  c("* A synthetic calibration job;",
    "filename lgmac '/programs/apps/sas/macro.library/logit.sas';",
    "%inc lgmac;",
    "data a;",
    "  set lib.built;",
    "run;",
    ...,
    "proc gplot data=logit;",
    "  plot logit*mean;",
    "run;")
}

lg_template <- function() lg_region(readLines(template_path("lg"), warn = FALSE))

lg_refused <- function(out, reason, info = reason) {
  testthat::expect_identical(lg_region(out$job), lg_template(), info = info)
  testthat::expect_length(lg_lines(lg_section(out$report, "Translated")), 0L)
  testthat::expect_true(any(grepl(reason, lg_reasons(out$report), fixed = TRUE)), info = info)
}

test_that("the lg template carries the lg-choices region around the calibration choices", {
  region <- lg_template()
  expect_match(region[[1L]], "^# EDIT: the event")
  expect_true(any(grepl("^VARIABLES <- data.frame", region)))
  expect_identical(region[[length(region)]], ")")
})

test_that("calls that repeat one covariate the same way give one row", {
  out <- lg_migrate(lg_job("%logit(var=age, event=dead);", "%logit(var=AGE, event=dead, groups=10);"))
  expect_identical(lg_choices(out$job)$VARIABLES$name, "age")
})

# The tests above are cheap and run everywhere, CRAN included. The rest of this file is among the slowest in a
# CRAN-mode check, so it runs only with NOT_CRAN=true, as on CI and in devtools::test(), to keep
# R CMD check --as-cran under CRAN's 10-minute budget.
testthat::skip_on_cran()

test_that("%LOGIT and %LOGITGR calls fill the event, link, follow-up and covariates", {
  out <- lg_migrate(lg_job(
    "%logit(var=EF, event=DEAD, groups=8, in=a, cox=1, interval=IV_DEAD);",
    "%LOGITGR(VAR=nyha, GROUPS=nyha, EVENT=dead, COX=1, INTERVAL=iv_dead, IN=a);"
  ))
  env <- lg_choices(out$job)
  expect_identical(env$EVENT, "dead")
  expect_identical(env$LINK, "hazard")
  expect_identical(env$TIME, "iv_dead")
  expect_null(env$INTERVAL)
  expect_identical(env$VARIABLES$name, c("ef", "nyha"))
  expect_identical(env$VARIABLES$kind, c("continuous", "ordinal"))
  expect_identical(env$VARIABLES$groups, c(8L, NA))
  expect_true(all(is.na(env$VARIABLES$chosen)))
  d <- data.frame(ef = seq(20, 70, length.out = 80), nyha = rep(1:4, 20), dead = rep(0:1, 40), iv_dead = 1)
  expect_no_error(.lg_variables(env$VARIABLES, d))

  region <- lg_region(out$job)
  # The SAS names these three, so their markers go; the window and the chosen
  # scale are not in the calls, so theirs stay.
  marker <- function(name) {
    at <- grep(paste0("^", name, " <- "), region)
    first <- at
    while (first > 1L && startsWith(region[[first - 1L]], "#")) first <- first - 1L
    any(grepl("EDIT:", region[seq.int(first, at)]))
  }
  expect_false(marker("EVENT"))
  expect_false(marker("LINK"))
  expect_false(marker("TIME"))
  expect_true(marker("INTERVAL"))
  expect_true(marker("VARIABLES"))
  # A filled choice keeps the template's explanation.
  expect_true(any(startsWith(region, "# The event, a 0/1 column")))
  expect_true(any(startsWith(region, "# The follow-up column")))
  expect_identical(lg_lines(lg_section(out$report, "Translated")), c(7L, 8L))
  expect_identical(lg_lines(lg_section(out$report, "Ignored")), 1:3)
})

test_that("an omitted argument takes the macro's default, and COX=0 leaves TIME to the author", {
  out <- lg_migrate(lg_job("%logit(var=age);"))
  env <- lg_choices(out$job)
  expect_identical(env$EVENT, "event")
  expect_identical(env$LINK, "logit")
  expect_identical(env$VARIABLES$groups, 10L)
  region <- lg_region(out$job)
  time <- grep("^TIME <- ", region)
  template <- lg_template()
  expect_identical(region[time], template[grep("^TIME <- ", template)])
  expect_match(region[[time - 3L]], "^# EDIT: the follow-up column")
})

test_that("a call that does not read exactly migrates nothing", {
  cases <- list(
    "Gompertz" = list("%logit(var=age, gompit=1);", "fits a Gompertz link"),
    "cox no interval" = list("%logit(var=age, cox=1);", "sets COX=1 without a follow-up column"),
    "cox other" = list("%logit(var=age, cox=yes);", "COX= that is neither 0 nor 1"),
    "by group" = list("%logitgr(var=nyha, groups=nyha, by=female);", "calibrates by group"),
    "groups column" = list("%logitgr(var=nyha);", "groups by a column other than the covariate"),
    "cases" = list("%logit(var=age, cases=n);", "weights the counts"),
    "groups macro" = list("%logit(var=age, groups=&g);", "GROUPS= that is not a whole number"),
    "groups zero" = list("%logit(var=age, groups=0);", "GROUPS= that is not a whole number"),
    "var macro" = list("%logit(var=&v);", "not a column name"),
    "var missing" = list("%logit(event=dead);", "not a column name"),
    "event macro" = list("%logit(var=age, event=&e);", "not a column name"),
    "quoted paren" = list("%logit(var=age, out='a(');", "quoted parenthesis"),
    "bare" = list("%logit;", "has no arguments")
  )
  for (case in names(cases)) {
    lg_refused(lg_migrate(lg_job(cases[[case]][[1L]])), cases[[case]][[2L]], case)
  }
})

test_that("calls that disagree migrate nothing", {
  lg_refused(lg_migrate(lg_job("%logit(var=age, event=dead);", "%logit(var=ef, event=reop);")), "disagree")
  lg_refused(lg_migrate(lg_job("%logit(var=age);", "%logit(var=ef, cox=1, interval=iv);")), "disagree")
  lg_refused(lg_migrate(lg_job("%logit(var=age, cox=1, interval=iv);", "%logit(var=ef, cox=1, interval=iv2);")),
             "disagree")
  lg_refused(lg_migrate(lg_job("%logit(var=nyha);", "%logitgr(var=nyha, groups=nyha);")), "calibrated twice")
  lg_refused(lg_migrate(lg_job("%logit(var=age, groups=5);", "%logit(var=age);")), "calibrated twice")
})

test_that("a call that may not run, or no call, migrates nothing", {
  lg_refused(lg_migrate(lg_job("%macro cal;", "%logit(var=age);", "%mend;", "%logit(var=ef);")), "may calibrate")
  lg_refused(lg_migrate(lg_job("%if &x = 1 %then %logit(var=age);", "%logit(var=ef);")), "may calibrate")
  lg_refused(lg_migrate(lg_job("%macro cal;", "%logit(var=age);", "%mend;")), "No %LOGIT or %LOGITGR call known to run")
  lg_refused(lg_migrate(lg_job()), "No %LOGIT or %LOGITGR call was found")
  # A call in a comment is not a call.
  lg_refused(lg_migrate(lg_job("/* %logit(var=age); */")), "No %LOGIT or %LOGITGR call was found")
})

test_that("a column the job derives before calibrating migrates nothing", {
  derived <- list(
    c("data a;", "  set lib.built;", "  ef = ef / 100;", "run;"),
    c("data a;", "  set lib.built;", "  if ef > 1 then ef = ef / 100;", "run;"),
    c("data a;", "  set lib.built;", "  dead = (status = 2);", "run;"),
    c("data a;", "  set lib.built;", "  iv_dead = iv_dead / 12;", "run;"),
    c("data a;", "  set lib.built(rename=(lvef=ef));", "run;"),
    c("data a;", "  set lib.built;", "  rename lvef = ef;", "run;"),
    c("data a;", "  set lib.built;", "  merge a b;", "run;"),
    c("proc rank data=a out=a groups=4;", "  var ef;", "run;"),
    c("proc sql;", "  create table a as select * from lib.built;", "quit;")
  )
  for (step in derived) {
    out <- lg_migrate(lg_job(step, "%logit(var=ef, event=dead, cox=1, interval=iv_dead);"))
    lg_refused(out, "changes a covariate, the event or the follow-up column")
  }
  # Another column, or a change after the last call, does not matter.
  out <- lg_migrate(lg_job(c("data a;", "  set lib.built;", "  bsa = 1;", "run;"), "%logit(var=ef);",
                           "data logit;", "  set logit;", "  ef = mean;", "run;"))
  expect_identical(lg_choices(out$job)$VARIABLES$name, "ef")
})

test_that("another macro or %INCLUDE before calibrating migrates nothing", {
  lg_refused(lg_migrate(lg_job("%derive;", "%logit(var=ef);")), "calls another macro")
  lg_refused(lg_migrate(lg_job("%inc '/code/derive.sas';", "%logit(var=ef);")), "other than the server library's file")
  out <- lg_migrate(lg_job("%let v = ef;", "%logit(var=ef);", "%plotit;"))
  expect_identical(lg_choices(out$job)$VARIABLES$name, "ef")
})

test_that("DATALINES are withheld and reasons never quote the source", {
  out <- lg_migrate(c(lg_job("%logit(var=zqxcol, event=zqxevt);"), "data z;", "  input id;", "  datalines;",
                      "1234567", ";", "run;"))
  expect_false(any(grepl("1234567", out$report, fixed = TRUE)))
  expect_false(any(grepl("zqx", lg_reasons(out$report), fixed = TRUE)))
  refused <- lg_migrate(lg_job("%logit(var=zqxcol, gompit=1);"))
  expect_false(any(grepl("zqx", lg_reasons(refused$report), fixed = TRUE)))
})

test_that("each call is checked at its own place, even two on one line", {
  lg_refused(lg_migrate(lg_job("%logit(var=age, event=dead); %if &x = 1 %then %logit(var=bmi, event=dead);")),
             "may calibrate")
  lg_refused(lg_migrate(lg_job(
    "%logit(var=age, event=dead); data a; set a; bmi = bmi * 2; run; %logit(var=bmi, event=dead, in=a);"
  )), "changes a covariate")
})

test_that("a write the converter cannot name refuses", {
  lg_refused(lg_migrate(lg_job("%let v = age;", "data b;", "  set a;", "  &v = &v / 10;", "run;",
                               "%logit(var=age, event=dead, in=b);")), "changes a covariate")
  lg_refused(lg_migrate(lg_job("proc datasets lib=work;", "  modify a;", "  rename age2 = age;", "run;",
                               "%logit(var=age, event=dead, in=a);")), "changes a covariate")
  lg_refused(lg_migrate(lg_job("data b;", "  set a;", "  format nyha nyf.;", "run;",
                               "%logitgr(var=nyha, groups=nyha, event=dead, in=b);")), "changes a covariate")
})

test_that("only the library's macro files are trusted as includes, and only before the last call", {
  lg_refused(lg_migrate(lg_job("%inc 'logit_prep.sas';", "%logit(var=age, event=dead);")), "other than the server library's file")
  lg_refused(lg_migrate(lg_job("%inc '/code/derive.sas';", "%logit(var=age, event=dead);",
                               "%inc '/programs/apps/sas/macro.library/logitgr.sas';")), "other than the server library's file")
  out <- lg_migrate(lg_job("%inc '/programs/apps/sas/macro.library/logit.cases';", "%logit(var=age, event=dead);"))
  expect_identical(lg_choices(out$job)$VARIABLES$name, "age")
})

test_that("an argument the macro does not take, or one group, refuses", {
  lg_refused(lg_migrate(lg_job("%logit(var=age, evnt=dead);")), "does not take")
  lg_refused(lg_migrate(lg_job("%logit(var=age, by='ALL');")), "does not take")
  lg_refused(lg_migrate(lg_job("%logitgr(var=nyha, groups=nyha, cases=1);")), "does not take")
  lg_refused(lg_migrate(lg_job("%logit(var=age, dead);")), "positional argument")
  lg_refused(lg_migrate(lg_job("%logit(age);")), "positional argument")
  lg_refused(lg_migrate(lg_job("%logit(var=age, groups=1);")), "not a whole number above 1")
  out <- lg_migrate(lg_job("%logit(var=age, groups=2);"))
  expect_identical(lg_choices(out$job)$VARIABLES$groups, 2L)
})

test_that("an ordinal row carries a note that SAS grouped by formatted values", {
  out <- lg_migrate(lg_job("%logitgr(var=nyha, groups=nyha, event=dead);"))
  expect_true(any(grepl("grouped by formatted values", lg_region(out$job), fixed = TRUE)))
  out <- lg_migrate(lg_job("%logit(var=age, event=dead);"))
  expect_false(any(grepl("grouped by formatted values", lg_region(out$job), fixed = TRUE)))
})

test_that("a study's own copy of the macro is not the library's", {
  # The library's file name in any other directory is a study copy, which may
  # change a default or the calculation.
  lg_refused(lg_migrate(lg_job("%include '/study/custom/logit.sas';", "%logit(var=age, event=dead);")),
             "other than the server library's file")
  lg_refused(lg_migrate(lg_job("filename mine '/study/custom/logitgr.sas';", "%inc mine;",
                               "%logitgr(var=nyha, groups=nyha, event=dead);")), "other than the server library's file")
  lg_refused(lg_migrate(lg_job("%macro logit(var=, event=dead, groups=4);", "%mend;", "%logit(var=age);")),
             "defines %LOGIT or %LOGITGR itself")
  lg_refused(lg_migrate(lg_job("options sasautos = ('/study/macros' sasautos);", "%logit(var=age);")),
             "sets its own macro search path")
})
