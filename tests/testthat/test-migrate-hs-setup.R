# The hs-setup converter reads the population matching from an hs job's
# %USMATCHD call. Every SAS job here is synthetic and written by the test.

hs_migrate <- function(sas, name = "hs.dead.sas", .local_envir = parent.frame()) {
  root <- migration_study_fixture(.local_envir = .local_envir)  # nolint: object_usage_linter.
  path <- file.path(root, "graphs", name)
  writeLines(sas, path)
  job <- suppressMessages(migrate_job(path, "dead", "hm", prefix = "hs", qualifier = "setup", root = root))
  report <- readLines(sub("[.]qmd$", "-migration.md", job), warn = FALSE)
  list(job = readLines(job, warn = FALSE), report = report)
}

hs_region <- function(lines, name) {
  first <- match(paste0("# MIGRATE-BEGIN: ", name), trimws(lines))
  last <- match(paste0("# MIGRATE-END: ", name), trimws(lines))
  lines[seq.int(first + 1L, last - 1L)]
}

hs_choices <- function(lines) {
  env <- new.env()
  eval(parse(text = hs_region(lines, "hs-setup-lifetable")), env)
  env
}

# The reasons, which must never quote the source; only `text` is masked source.
hs_reasons <- function(report) sub("^.*; reason=", "", grep("; reason=", report, value = TRUE))

# The line numbers a report section lists.
hs_lines <- function(section) {
  as.integer(sub("^- line=([0-9]+);.*$", "\\1", grep("^- line=[0-9]+;", section, value = TRUE)))
}

hs_section <- function(report, title) {
  at <- match(paste0("## ", title), report)
  end <- at + match(TRUE, startsWith(report[-seq_len(at)], "## "))
  report[seq.int(at + 1L, if (is.na(end)) length(report) else end - 1L)]
}

hs_job <- c(
  "* A synthetic hs job;",
  "  data risk; set est.built;",
  "  wt_ht = weight / height;",
  "  proc hazpred data=risk inhaz=est.hmdead out=pred; time iv_dead;",
  "  filename usmatchd '/programs/apps/sas/macro.library/usmatchd.sas';",
  "  options nosource; %inc usmatchd; options source;",
  "  %usmatchd(in=pred, out=matched, age=age_op, male=sex_m,",
  "            other=nonwhite, table='SEX', scale='MONTHS');",
  "  proc print data=matched;"
)

test_that("an unmigrated hs-setup template still carries its EDIT markers in place", {
  lines <- readLines(template_path("hs", qualifier = "setup"))
  region <- hs_region(lines, "hs-setup-lifetable")
  expect_true(any(grepl("EDIT: population survival matching", region)))
  expect_true(any(grepl("^VINTAGE", region)))
  expect_true(any(grepl("EDIT: the columns naming", hs_region(lines, "hs-setup-expected-note"))))
})

# The tests above are cheap and run everywhere, CRAN included. The rest of this file is among the slowest in a
# CRAN-mode check, so it runs only with NOT_CRAN=true, as on CI and in devtools::test(), to keep
# R CMD check --as-cran under CRAN's 10-minute budget.
testthat::skip_on_cran()

test_that("hs-setup migrates the population matching from %USMATCHD", {
  out <- hs_migrate(hs_job)
  env <- hs_choices(out$job)
  expect_identical(env$AGE_COL, "age_op")
  expect_identical(env$MALE_COL, "sex_m")
  expect_identical(env$OTHER_COL, "nonwhite")
  expect_identical(env$TABLE, "sex")
  expect_identical(env$SCALE, "months")
  expect_identical(env$MALE_LEVEL, 1)
  expect_identical(env$OTHER_LEVELS, 1)
  expect_null(env$VINTAGE)
})

test_that("hs-setup leaves EDIT markers only for what the SAS cannot say", {
  out <- hs_migrate(hs_job)
  edits <- grep("EDIT:", out$job, value = TRUE)
  expect_false(any(grepl("population survival matching and life table settings", edits)))
  expect_false(any(grepl("the values of MALE_COL that mean male", edits)))
  expect_false(any(grepl("the columns naming each patient's age", edits)))
  # %USMATCHD takes no vintage, and a prediction grid is not a set of horizons.
  expect_true(any(grepl("EDIT: the life table vintage", hs_region(out$job, "hs-setup-lifetable"))))
  expect_true(any(grepl("EDIT: the life table vintage", hs_region(out$job, "hs-setup-expected-note"))))
  expect_true(any(grepl("EDIT: prediction horizons", edits)))
})

test_that("an omitted %USMATCHD argument takes the macro's default", {
  out <- hs_migrate(c("  %usmatchd(in=pred, out=matched);"))
  env <- hs_choices(out$job)
  expect_identical(env$AGE_COL, "age")
  expect_identical(env$MALE_COL, "male")
  expect_identical(env$OTHER_COL, "other")
  expect_identical(env$TABLE, "sexrace")
  expect_identical(env$SCALE, "years")
  expect_false(any(grepl("EDIT: (AGE_COL|MALE_COL|OTHER_COL|TABLE|SCALE)", out$job)))
})

test_that("TABLE= and SCALE= read only as the macro compares them, single-quoted and uppercase", {
  out <- hs_migrate(c("%USMATCHD(TABLE='OVERALL', SCALE='DAYS', AGE=AGE);"))
  env <- hs_choices(out$job)
  expect_identical(env$TABLE, "overall")
  expect_identical(env$SCALE, "days")
  # %IF &TABLE='SEXRACE' fails on any other spelling, so that SAS job never ran with it.
  for (bad in c("TABLE=Overall, SCALE=\"DAYS\"", "TABLE='overall', SCALE=DAYS")) {
    out <- hs_migrate(paste0("%usmatchd(", bad, ");"))
    env <- hs_choices(out$job)
    expect_identical(env$TABLE, "sexrace")
    expect_identical(env$SCALE, "years")
    region <- hs_region(out$job, "hs-setup-lifetable")
    expect_true(any(grepl("^# EDIT: TABLE[.]", region)))
    expect_true(any(grepl("^# EDIT: SCALE[.]", region)))
  }
})

test_that("an argument that does not read keeps the template's value with an EDIT marker", {
  out <- hs_migrate(c("%usmatchd(age=&agevar, table='BYSEX', male=sex_m);"))
  env <- hs_choices(out$job)
  expect_identical(env$AGE_COL, "age")
  expect_identical(env$TABLE, "sexrace")
  expect_identical(env$MALE_COL, "sex_m")
  region <- hs_region(out$job, "hs-setup-lifetable")
  expect_true(any(grepl("^# EDIT: AGE_COL[.]", region)))
  expect_true(any(grepl("^# EDIT: TABLE[.]", region)))
  expect_false(any(grepl("^# EDIT: MALE_COL[.]", region)))
  unresolved <- hs_section(out$report, "Unresolved")
  expect_true(any(grepl("AGE=", unresolved, fixed = TRUE)))
  expect_true(any(grepl("TABLE=", unresolved, fixed = TRUE)))
  # A reason names the argument, never its value.
  expect_false(any(grepl("agevar|BYSEX", hs_reasons(out$report), ignore.case = TRUE)))
})

test_that("a column that does not read keeps the template's note on choosing levels", {
  out <- hs_migrate(c("%usmatchd(male=&m);"))
  region <- hs_region(out$job, "hs-setup-lifetable")
  expect_true(any(grepl("EDIT: the values of MALE_COL that mean male", region)))
  ok <- hs_region(hs_migrate(c("%usmatchd(male=m);"))$job, "hs-setup-lifetable")
  expect_false(any(grepl("EDIT: the values of MALE_COL", ok)))
  expect_true(any(grepl("%USMATCHD reads MALE as 1 = male", ok)))
})

test_that("calls that agree migrate, and calls that disagree do not", {
  agree <- hs_migrate(c("%usmatchd(age=age_op, scale='MONTHS');", "%usmatchd(scale='MONTHS', age=AGE_OP);"))
  expect_identical(hs_choices(agree$job)$SCALE, "months")
  disagree <- hs_migrate(c("%usmatchd(age=age_op);", "%usmatchd(age=age_dx);"))
  env <- hs_choices(disagree$job)
  expect_identical(env$AGE_COL, "age")
  expect_true(any(grepl("EDIT: population survival matching", disagree$job)))
  expect_true(any(grepl("more than once with different settings", hs_section(disagree$report, "Unresolved"))))
  expect_false(any(grepl("age_op|age_dx", hs_reasons(disagree$report))))
})

test_that("a job with no %USMATCHD call keeps the template's settings and says so", {
  out <- hs_migrate(c("proc hazpred data=risk inhaz=est.hmdead out=pred; time iv_dead;",
                      "* %usmatchd(age=age_op);",
                      "title '%usmatchd(age=age_op)';"))
  env <- hs_choices(out$job)
  expect_identical(env$AGE_COL, "age")
  expect_true(any(grepl("EDIT: population survival matching", out$job)))
  expect_true(any(grepl("EDIT: the columns naming each patient's age", out$job)))
  expect_true(any(grepl("No %USMATCHD call was found", hs_section(out$report, "Unresolved"))))
})

test_that("the report sorts the call, the macro include and the rest", {
  out <- hs_migrate(hs_job)
  translated <- hs_section(out$report, "Translated")
  ignored <- hs_section(out$report, "Ignored")
  unresolved <- hs_section(out$report, "Unresolved")
  expect_identical(sum(grepl("Read from %USMATCHD", translated)), 2L)
  expect_identical(sum(grepl("Brings in the %USMATCHD macro", ignored)), 2L)
  expect_true(any(grepl("Comment[.]", ignored)))
  expect_identical(sum(grepl("Outside the %USMATCHD call", unresolved)), 4L)
})

test_that("DATALINES records are withheld and marked in the job", {
  out <- hs_migrate(c("data extra; input id age_op;", "datalines;", "1 61", "2 70", ";",
                      "%usmatchd(age=age_op);"))
  expect_identical(hs_choices(out$job)$AGE_COL, "age_op")
  expect_true(any(grepl("EDIT: review withheld SAS source", hs_region(out$job, "hs-setup-lifetable"))))
  expect_false(any(grepl("1 61|2 70", out$report)))
})

test_that("an %INC of another macro is unresolved, not taken for the %USMATCHD include", {
  out <- hs_migrate(c("filename hp '/m/hazpred.sas';", "%inc hp;", "%include macros(xyz);", "%usmatchd(age=age_op);"))
  expect_identical(hs_lines(hs_section(out$report, "Ignored")), integer())
  expect_true(all(1:3 %in% hs_lines(hs_section(out$report, "Unresolved"))))
  # Neither include is the library's: either may define %USMATCHD.
  expect_identical(hs_choices(out$job)$AGE_COL, "age")
  # Another library macro cannot, so the call is read, and its include listed.
  out <- hs_migrate(c("filename hp '/programs/apps/sas/macro.library/hazpred.sas';", "%inc hp;", "%usmatchd(age=age_op);"))
  expect_identical(hs_choices(out$job)$AGE_COL, "age_op")
  expect_true(all(1:2 %in% hs_lines(hs_section(out$report, "Unresolved"))))
})

test_that("a quoted parenthesis in an argument stops the migration rather than misread it", {
  out <- hs_migrate(c("%usmatchd(in=x(where=(nm ne ')')), age=age_op);"))
  expect_identical(hs_choices(out$job)$AGE_COL, "age")
  expect_true(any(grepl("EDIT: population survival matching", out$job)))
  expect_true(any(grepl("quoted parenthesis", hs_section(out$report, "Unresolved"))))
})

test_that("a statement sharing the call's line is unresolved, while the call is still read", {
  out <- hs_migrate(c("%usmatchd(age=age_op); proc print data=pred; run;"))
  expect_identical(hs_choices(out$job)$AGE_COL, "age_op")
  expect_identical(hs_lines(hs_section(out$report, "Translated")), integer())
  expect_true(1L %in% hs_lines(hs_section(out$report, "Unresolved")))
  expect_true(any(grepl("and another statement", hs_section(out$report, "Unresolved"))))
  # A call alone on its line, with only its semicolon and a comment, is read.
  alone <- hs_migrate(c("%usmatchd(age=age_op); /* matched */"))
  expect_identical(hs_lines(hs_section(alone$report, "Translated")), 1L)
})

test_that("%USMATCHD with no parentheses takes every default", {
  out <- hs_migrate(c("data in; set pred;", "%USMATCHD;"))
  env <- hs_choices(out$job)
  expect_identical(env$TABLE, "sexrace")
  expect_false(any(grepl("EDIT: population survival matching", out$job)))
  expect_identical(hs_lines(hs_section(out$report, "Translated")), 2L)
})

test_that("a comment before an argument does not hide its key", {
  out <- hs_migrate(c("%usmatchd(age=age_op, /* matching sex */ male=sex_m);"))
  env <- hs_choices(out$job)
  expect_identical(env$AGE_COL, "age_op")
  expect_identical(env$MALE_COL, "sex_m")
})

test_that("a bare call is found in masked text: a comment does not hide it, macro quoting is not a call", {
  out <- hs_migrate(c("%usmatchd /* matching defaults */;"))
  expect_false(any(grepl("EDIT: population survival matching", out$job)))
  expect_identical(hs_lines(hs_section(out$report, "Translated")), 1L)
  quoted <- hs_migrate(c("%put %nrstr(%usmatchd;);", "%usmatchd(age=age_op);"))
  expect_identical(hs_choices(quoted$job)$AGE_COL, "age_op")
  expect_true(1L %in% hs_lines(hs_section(quoted$report, "Unresolved")))
})

test_that("an include line holding another statement is unresolved, not ignored", {
  out <- hs_migrate(c("filename usmatchd '/programs/apps/sas/macro.library/usmatchd.sas';", "%inc usmatchd; where dead = 1;",
                      "%usmatchd(age=age_op);"))
  expect_identical(hs_lines(hs_section(out$report, "Ignored")), 1L)
  expect_true(2L %in% hs_lines(hs_section(out$report, "Unresolved")))
})

test_that("a call that may not run is not read, as in the ac converter", {
  for (sas in list(c("%macro unused;", "  %usmatchd(age=wrong_age);", "%mend;"),
                   c("%macro go;", "  %if &match %then %usmatchd(age=wrong_age);", "%mend;", "%go;"),
                   c("%do i = 1 %to 2;", "  %usmatchd(age=wrong_age);", "%end;"))) {
    out <- hs_migrate(sas)
    expect_identical(hs_choices(out$job)$AGE_COL, "age")
    expect_true(any(grepl("EDIT: population survival matching", out$job)))
    unresolved <- hs_section(out$report, "Unresolved")
    expect_true(any(grepl("which may never run", unresolved)))
    expect_true(any(grepl("No %USMATCHD call known to run", unresolved)))
    expect_false(any(grepl("wrong_age", hs_reasons(out$report))))
  }
  # A dormant call beside a live one: the live one migrates.
  out <- hs_migrate(c("%macro unused;", "  %usmatchd(age=wrong_age);", "%mend;", "%usmatchd(age=age_op);"))
  expect_identical(hs_choices(out$job)$AGE_COL, "age_op")
  expect_identical(hs_lines(hs_section(out$report, "Translated")), 4L)
  expect_true(2L %in% hs_lines(hs_section(out$report, "Unresolved")))
})

test_that("a study's own copy of %USMATCHD is left for review, and only the library's file is ignored", {
  # The library's file in any other directory, an older variant beside it in
  # the library, a %MACRO definition or the job's own autocall path may each
  # change a default, so the settings keep the template's values and markers.
  copies <- list(
    c("%inc '/study/custom/usmatchd.sas';", "%usmatchd(age=age_op);"),
    c("filename mine '/study/custom/usmatchd.sas';", "%inc mine;", "%usmatchd(age=age_op);"),
    c("%inc '/programs/apps/sas/macro.library/usmatchd84.sas';", "%usmatchd(age=age_op);"),
    c("%inc macros(usmatchd);", "%usmatchd(age=age_op);"),
    c("%macro usmatchd(age=age);", "%mend;", "%usmatchd(age=age_op);"),
    c("options sasautos = ('/study/macros' sasautos);", "%usmatchd(age=age_op);"),
    # %INCLUDE takes several sources; the second is not the library's.
    c("%inc '/programs/apps/sas/macro.library/usmatchd.sas' '/code/derive.sas';", "%usmatchd(age=age_op);")
  )
  for (sas in copies) {
    out <- hs_migrate(sas)
    expect_identical(hs_choices(out$job)$AGE_COL, "age", info = sas[[1L]])
    expect_true(any(grepl("EDIT: population survival matching", out$job)), info = sas[[1L]])
    expect_true(any(grepl("other than the server library's file", hs_section(out$report, "Unresolved"))),
                info = sas[[1L]])
  }
  # The library's own file, by path or through a FILENAME, is ignored and read.
  for (sas in list(c("%inc '/programs/apps/sas/macro.library/usmatchd.sas';", "%usmatchd(age=age_op);"),
                   c("filename u '/programs/apps/sas/macro.library/usmatchd';", "%inc u;", "%usmatchd(age=age_op);"))) {
    out <- hs_migrate(sas)
    expect_identical(hs_choices(out$job)$AGE_COL, "age_op", info = sas[[1L]])
    expect_true(1L %in% hs_lines(hs_section(out$report, "Ignored")), info = sas[[1L]])
  }
})
