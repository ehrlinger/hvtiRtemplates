# The ac converter reads %KAPLAN calls. Every SAS job here is synthetic and
# written by the test.

ac_migrate <- function(sas, name = "ac.dead.sas", .local_envir = parent.frame()) {
  root <- migration_study_fixture(.local_envir = .local_envir)  # nolint: object_usage_linter.
  path <- file.path(root, "distributions", name)
  writeLines(sas, path)
  job <- suppressMessages(migrate_job(path, "dead", "km", prefix = "ac", root = root))
  list(job = readLines(job, warn = FALSE), report = readLines(sub("[.]qmd$", "-migration.md", job), warn = FALSE))
}

ac_region <- function(lines, name) {
  first <- match(paste0("# MIGRATE-BEGIN: ", name), trimws(lines))
  last <- match(paste0("# MIGRATE-END: ", name), trimws(lines))
  lines[seq.int(first + 1L, last - 1L)]
}

ac_choices <- function(lines) {
  env <- new.env(parent = baseenv())
  for (name in c("ac-data", "ac-response", "ac-strata", "ac-grid", "ac-event-only", "ac-clevel",
                 "ac-plot-max", "ac-risk-times", "ac-x-breaks", "ac-ci-band", "ac-y-label", "ac-x-label")) {
    eval(parse(text = ac_region(lines, name)), env)
  }
  env
}

# Whether the converter wrote a region: iv_dead and NULL are also the
# template's own values, so a value alone cannot tell.
ac_migrated <- function(lines, name) startsWith(ac_region(lines, name)[[1L]], "# Migrated from")

ac_section <- function(report, title) {
  at <- match(paste0("## ", title), report)
  end <- at + match(TRUE, startsWith(report[-seq_len(at)], "## "))
  report[seq.int(at + 1L, end - 1L)]
}

three_calls <- c(
  "* A synthetic life table job;",
  "data ac; set built;",
  "  if age > 60 then old = 1; else old = 0;",
  "run;",
  "%kaplan(in=ac, interval=iv_dead, event=dead, clevel=0.95, pevent=0,",
  "        hlabel=Years after operation, elabel=Death);",
  "%kaplan(in=ac, interval=iv_dead, event=dead, clevel=0.95, pevent=0, stratify=female);",
  "%kaplan(in=ac, interval=iv_dead, event=dead, clevel=0.95, pevent=0, stratify=old, plots=0);"
)

test_that("ac falls back to the scaffold when the job calls no %KAPLAN", {
  out <- ac_migrate(c("proc lifetest data=built; time iv_dead*dead(0); run;"))
  expect_true("# EDIT: the follow-up time and its event indicator. The horizons in grid, PLOT_MAX," %in% out$job)
  expect_true(any(grepl("No %KAPLAN call", ac_section(out$report, "Unresolved"))))
})

# The tests above are cheap and run everywhere, CRAN included. The rest of this file is among the slowest in a
# CRAN-mode check, so it runs only with NOT_CRAN=true, as on CI and in devtools::test(), to keep
# R CMD check --as-cran under CRAN's 10-minute budget.
testthat::skip_on_cran()

test_that("ac migrates time, event, strata, CLEVEL and PEVENT from %KAPLAN", {
  out <- ac_migrate(three_calls)
  env <- ac_choices(out$job)
  expect_identical(env$TIME, "iv_dead")
  expect_identical(env$EVENT, "dead")
  expect_identical(env$STRATA, c("female", "old"))
  expect_identical(env$CLEVEL, 0.95)
  expect_false(env$EVENT_ONLY)
  # IN= names a work dataset; its one plain SET names the registered one.
  expect_identical(env$DATASET, "built")
  # No REPINTS: the template's grid stays.
  expect_equal(env$grid, c(30 / 365.2425, 0.5, 1:10))
})

test_that("ac leaves EDIT markers only for what the SAS cannot say", {
  out <- ac_migrate(three_calls)
  edits <- grep("EDIT:", out$job, value = TRUE)
  expect_false(any(grepl("the follow-up time and its event indicator", edits)))
  expect_false(any(grepl("stratification variables", edits)))
  expect_false(any(grepl("the dataset this job reads", edits)))
  expect_true(any(grepl("name the SAS job this replaces", out$job)))
  starts <- grep("^```\\{r", out$job)
  for (s in starts) {
    end <- s + match("```", out$job[-seq_len(s)])
    expect_no_error(parse(text = out$job[seq.int(s + 1L, end - 1L)]))
  }
})

test_that("ac reports the calls as translated, the DATA step as unresolved and display options as ignored", {
  out <- ac_migrate(three_calls)
  translated <- ac_section(out$report, "Translated")
  unresolved <- ac_section(out$report, "Unresolved")
  ignored <- ac_section(out$report, "Ignored")
  # old is made in the DATA step; female is a column of the registered data.
  expect_true(any(grepl("OLD; reason=A stratum the registered dataset has no column", unresolved)))
  expect_false(any(grepl("FEMALE; reason=A stratum", unresolved)))
  for (line in c(5L, 6L, 7L, 8L)) expect_true(any(startsWith(translated, paste0("- line=", line, ";"))), info = line)
  expect_true(any(startsWith(unresolved, "- line=3;")))
  expect_true(any(grepl("HLABEL", ignored)))
  expect_true(any(grepl("PLOTS", ignored)))
  expect_true(any(startsWith(ignored, "- line=1;")))
})

test_that("ac applies the macro's defaults when an argument is absent", {
  out <- ac_migrate(c("%kaplan(in=built);"))
  env <- ac_choices(out$job)
  expect_identical(env$TIME, "interval")
  expect_identical(env$EVENT, "event")
  expect_null(env$STRATA)
  expect_identical(env$CLEVEL, 0.68268948)
  expect_true(env$EVENT_ONLY)
})

test_that("ac reads kaplan.int's reporting times when they are reported", {
  out <- ac_migrate(c("%kaplan(in=built, interval=iv_dead, event=dead, repint=1, repints=(1,5,10));"))
  expect_equal(ac_choices(out$job)$grid, c(1, 5, 10))
  out <- ac_migrate(c("%kaplan(in=built, interval=iv_dead, event=dead, repints=(1,5,10));"), name = "ac.noreport.sas")
  expect_equal(ac_choices(out$job)$grid, c(30 / 365.2425, 0.5, 1:10))
})

test_that("ac leaves a choice for review when the calls disagree on it", {
  out <- ac_migrate(c("%kaplan(in=built, interval=iv_dead, event=dead);",
                      "%kaplan(in=built, interval=iv_reop, event=reop);"))
  expect_true("# EDIT: the follow-up time and its event indicator. The horizons in grid, PLOT_MAX," %in% out$job)
  expect_true(any(grepl("disagree", ac_section(out$report, "Unresolved"))))
  # The calls agree on the rest, so it is still filled.
  expect_identical(ac_choices(out$job)$CLEVEL, 0.68268948)
})

test_that("ac refuses macro variables, STRATIFY expressions and RCENSOR", {
  out <- ac_migrate(c("%kaplan(in=built, interval=&time, event=dead, stratify=age>70, rcensor=nc);"))
  expect_true("# EDIT: the follow-up time and its event indicator. The horizons in grid, PLOT_MAX," %in% out$job)
  expect_true(any(grepl("EDIT: the stratification variables", out$job)))
  unresolved <- ac_section(out$report, "Unresolved")
  expect_true(any(grepl("macro variable", unresolved)))
  expect_true(any(grepl("plain variable name", unresolved)))
  expect_true(any(grepl("RCENSOR", unresolved)))
  # A case weight carried in EVENT= and RCENSOR= is pointed at CASE_WEIGHT, not guessed at.
  expect_true(any(grepl("set EVENT to the 0/1 indicator and CASE_WEIGHT to the weight", unresolved, fixed = TRUE)))
  expect_false(any(grepl("^CASE_WEIGHT <- \"", out$job)))
})

test_that("ac points the matching-weight shape, EVENT=dead*w and RCENSOR=(1-dead)*w, at CASE_WEIGHT", {
  out <- ac_migrate(c("data built; set built; wdead=dead*w; wcens=(1-dead)*w; run;",
                      "%kaplan(in=built, interval=iv_dead, event=wdead, rcensor=wcens);"))
  # The weighted counts are not a 0/1 event, so the response is not migrated, and the weight is not guessed.
  expect_true("# EDIT: the follow-up time and its event indicator. The horizons in grid, PLOT_MAX," %in% out$job)
  expect_false(any(grepl("^EVENT  <- \"wdead\"", out$job)))
  expect_false(any(grepl("^CASE_WEIGHT <- \"", out$job)))
  expect_true(any(grepl("set EVENT to the 0/1 indicator and CASE_WEIGHT to the weight",
                        ac_section(out$report, "Unresolved"), fixed = TRUE)))
})

test_that("ac ignores a commented-out call and does not read a %KAPLAN variant", {
  out <- ac_migrate(c("/* %kaplan(in=built, interval=iv_x, event=x); */",
                      "%kaplan(in=built, interval=iv_dead, event=dead);",
                      "%kaplan_tvc(in=built, interval=iv_dead, event=dead);"))
  expect_identical(ac_choices(out$job)$TIME, "iv_dead")
  expect_true(any(startsWith(ac_section(out$report, "Unresolved"), "- line=3;")))
})

test_that("ac reports carry no planted value", {
  sentinels <- c("SENTINEL_DQ", "SENTINEL_MULTI", "SENTINEL_LBL", "SENTINEL_TITLE", "7654321")
  out <- ac_migrate(c("data ac; set built; if mrn = \"SENTINEL_DQ\" then delete; if ccfid = 7654321 then delete; run;",
                      "/* first line", "   SENTINEL_MULTI */",
                      "%kaplan(in=ac, interval=iv_dead, event=dead, elabel=\"SENTINEL_LBL\");",
                      "title \"Cohort", "SENTINEL_TITLE", "\";"))
  for (sentinel in sentinels) expect_false(any(grepl(sentinel, out$report, fixed = TRUE)), info = sentinel)
})

test_that("ac does not read a call whose quote never closes, and keeps the lines after it", {
  out <- ac_migrate(c("%kaplan(in=built, interval=iv_dead, event=dead, elabel=Patient's death);",
                      "data ac; set built; where op = 1; run;"))
  expect_true("# EDIT: the follow-up time and its event indicator. The horizons in grid, PLOT_MAX," %in% out$job)
  unresolved <- ac_section(out$report, "Unresolved")
  # Whatever follows an unclosed quote is not tokenized with confidence, so it
  # is withheld from the report, and the job carries a marker to review it.
  expect_true(any(grepl("^- line=1; .*withheld", unresolved)))
  expect_true(any(startsWith(unresolved, "- line=2;")))
  expect_true(any(grepl("EDIT: review withheld SAS source", out$job)))
})

test_that("ac reads a macro-quoted quote inside a call as text", {
  out <- ac_migrate(c("%kaplan(in=built, interval=iv_dead, event=dead, elabel=%str(Patient%'s death));"))
  expect_true(ac_migrated(out$job, "ac-response"))
  expect_identical(ac_choices(out$job)$TIME, "iv_dead")
})

test_that("ac does not read a call that may never run", {
  jobs <- list(
    macro = c("%macro old; %kaplan(in=built, interval=iv_x, event=x); %mend;",
              "%kaplan(in=built, interval=iv_dead, event=dead);"),
    do = c("%kaplan(in=built, interval=iv_dead, event=dead);",
           "%if &sens %then %do; %kaplan(in=built, interval=iv_dead, event=dead, stratify=redo); %end;"),
    then = c("%kaplan(in=built, interval=iv_dead, event=dead);",
             "%if &sens %then %kaplan(in=built, interval=iv_dead, event=dead, stratify=redo);")
  )
  for (case in names(jobs)) {
    out <- ac_migrate(jobs[[case]], name = paste0("ac.", case, ".sas"))
    env <- ac_choices(out$job)
    expect_identical(env$TIME, "iv_dead", info = case)
    expect_true(ac_migrated(out$job, "ac-response"), info = case)
    expect_true(ac_migrated(out$job, "ac-strata"), info = case)
    expect_null(env$STRATA, info = case)
    expect_true(any(grepl("may never run", ac_section(out$report, "Unresolved"))), info = case)
  }
})

test_that("ac lists code that shares a line with a call as not translated", {
  out <- ac_migrate(c("data ac; set built; where op = 1; run; %kaplan(in=ac, interval=iv_dead, event=dead);"))
  expect_true(ac_migrated(out$job, "ac-response"))
  expect_true(any(startsWith(ac_section(out$report, "Unresolved"), "- line=1;")))
  expect_false(any(startsWith(ac_section(out$report, "Translated"), "- line=1;")))
})

test_that("ac reads upper case, a bare %kaplan; and two calls on one line", {
  out <- ac_migrate(paste("%KAPLAN (IN=BUILT, INTERVAL=IV_DEAD, EVENT=DEAD);",
                          "%kaplan(in=built, interval=iv_dead, event=dead, stratify=female);"))
  env <- ac_choices(out$job)
  expect_identical(env$TIME, "iv_dead")
  expect_identical(env$STRATA, "female")
  out <- ac_migrate(c("data event; set built; run;", "%kaplan;"), name = "ac.bare.sas")
  expect_identical(ac_choices(out$job)$TIME, "interval")
})

test_that("ac treats only a quoted ALL as the whole cohort, and refuses other quoted strata", {
  out <- ac_migrate(c("%kaplan(in=built, interval=iv_dead, event=dead, stratify=\"all\");"))
  expect_true(ac_migrated(out$job, "ac-strata"))
  expect_null(ac_choices(out$job)$STRATA)
  # Unquoted, %KAPLAN's _CATG=all names a variable.
  out <- ac_migrate(c("%kaplan(in=built, interval=iv_dead, event=dead, stratify=all);"), name = "ac.var.sas")
  expect_identical(ac_choices(out$job)$STRATA, "all")
  out <- ac_migrate(c("%kaplan(in=built, interval=iv_dead, event=dead, stratify='Overall');"), name = "ac.quoted.sas")
  expect_true(any(grepl("EDIT: the stratification variables", out$job)))
})

test_that("ac compares reporting times only across the calls that report", {
  out <- ac_migrate(c("%kaplan(in=built, interval=iv_dead, event=dead, repint=1, repints=(1,2));",
                      "%kaplan(in=built, interval=iv_dead, event=dead, stratify=female);"))
  expect_equal(ac_choices(out$job)$grid, c(1, 2))
  out <- ac_migrate(c("%kaplan(in=built, interval=iv_dead, event=dead, repint=&r);"), name = "ac.macro.sas")
  expect_true(any(grepl("REPINT", ac_section(out$report, "Unresolved"))))
})

test_that("ac does not read an IN= that carries dataset options", {
  out <- ac_migrate(c("%kaplan(in=built(where=(op=1)), interval=iv_dead, event=dead);"))
  expect_true(any(grepl("EDIT: the dataset this job reads", out$job)))
  expect_true(any(grepl("dataset options", ac_section(out$report, "Unresolved"))))
})

# Review findings on #669: a converter must not choose where the SAS does not.
ac_data_migrated <- function(lines) startsWith(ac_region(lines, "ac-data")[[1L]], "# The registered dataset the %KAPLAN")

test_that("ac leaves DATASET for review when the calls read different inputs", {
  call <- function(input) paste0("%kaplan(", input, "interval=iv_dead, event=dead);")
  jobs <- list(
    differ = c("data a; set built; run;", call("in=a, "), call("in=b, ")),
    macro = c("data a; set built; run;", call("in=&cohort, ")),
    mixed = c("data a; set built; run;", call("in=a, "), call(""))
  )
  for (case in names(jobs)) {
    out <- ac_migrate(jobs[[case]])
    expect_false(ac_data_migrated(out$job), info = case)
    expect_true(any(grepl("EDIT: the dataset this job reads", ac_region(out$job, "ac-data"))), info = case)
    expect_true(any(grepl("text=IN=; reason=", ac_section(out$report, "Unresolved"), fixed = TRUE)), info = case)
  }
  # One input, unregistered, still falls back to the SET that made it.
  out <- ac_migrate(c("data a; set built; run;", call("in=a, "), call("in=a, stratify=female, ")))
  expect_true(ac_data_migrated(out$job))
})

test_that("ac reads no call or control word written inside quotes", {
  out <- ac_migrate("title '%kaplan(in=built, interval=iv_x, event=x)';")
  expect_false(ac_migrated(out$job, "ac-response"))
  out <- ac_migrate(c("title '%kaplan(in=built, interval=iv_x, event=x)';", "title2 \"%do loop\";",
                      "%kaplan(in=built, interval=iv_dead, event=dead);"))
  # iv_dead is also the template's own TIME, so the region must say it was migrated.
  expect_true(ac_migrated(out$job, "ac-response"))
  expect_identical(ac_choices(out$job)$TIME, "iv_dead")
  out <- ac_migrate(c("%let x = %nrstr(%kaplan(in=built, interval=iv_x, event=x));",
                      "%kaplan(in=built, interval=iv_dead, event=dead);"))
  expect_true(ac_migrated(out$job, "ac-response"))
  expect_false(any(grepl("disagree", out$report)))
})

test_that("ac withholds DATALINES records from the report and marks the job for review", {
  out <- ac_migrate(c("data extra; input id x; datalines;", "PATIENT_SENTINEL 43", ";",
                      "%kaplan(in=built, interval=iv_dead, event=dead);"))
  expect_false(any(grepl("PATIENT_SENTINEL", out$report, fixed = TRUE)))
  expect_identical(ac_choices(out$job)$TIME, "iv_dead")
  expect_true(any(grepl("EDIT: review withheld SAS source", out$job)))
  # The marker has a region to sit in when nothing else was migrated.
  out <- ac_migrate(c("data extra; input id x; datalines;", "PATIENT_SENTINEL 43", ";"))
  expect_false(any(grepl("PATIENT_SENTINEL", out$report, fixed = TRUE)))
  expect_true(any(grepl("EDIT: review withheld SAS source", out$job)))
})

test_that("ac marks a choice the calls make but that was not migrated", {
  out <- ac_migrate(c("%kaplan(in=built, interval=iv_dead, event=dead, clevel=0.95, pevent=2);",
                      "%kaplan(in=built, interval=iv_dead, event=dead, clevel=0.68, pevent=2, repint=1, repints=&times);"))
  expect_true(any(grepl("^# EDIT: CLEVEL=", ac_region(out$job, "ac-clevel"))))
  expect_true(any(grepl("^# EDIT: PEVENT=", ac_region(out$job, "ac-event-only"))))
  expect_true(any(grepl("^# EDIT: REPINTS=", ac_region(out$job, "ac-grid"))))
  # The template's values stay beneath the marker, and still parse.
  expect_equal(ac_choices(out$job)$CLEVEL, 0.68268948)
  # A choice the calls never make takes the default with no marker.
  out <- ac_migrate("%kaplan(in=built, interval=iv_dead, event=dead);")
  for (name in c("ac-clevel", "ac-event-only", "ac-grid")) {
    expect_false(any(grepl("EDIT:", ac_region(out$job, name))), info = name)
  }
})

test_that("a study's own copy of %KAPLAN is left for review, and only the library's file is ignored", {
  call <- "%kaplan(in=ac, interval=iv_dead, event=dead, stratify=female);"
  # Any of these may change a default, so nothing is migrated.
  copies <- list(
    c("%inc '/study/custom/kaplan.sas';", call),
    c("filename mine '/study/custom/kaplan.int';", "%inc mine;", call),
    c("%inc '/programs/apps/sas/macro.library/kaplan_jr.sas';", call),
    c("%inc macros(kaplan);", call),
    c("%macro kaplan(interval=interval, event=event);", "%mend;", call),
    c("options sasautos = ('/study/macros' sasautos);", call),
    # Any other %INCLUDE may define %KAPLAN, whatever its file is called, and
    # however the statement is written.
    c("%inc '/programs/apps/sas/macro.library/kaplan' '/code/derive.sas';", call),
    c("%inc \"&mac.kaplan.sas\";", call),
    c("%inc '/study/my_km.sas';", call),
    c("%inc mac;", "filename mac '/programs/apps/sas/macro.library/kaplan';", call),
    c("filename jr '/programs/apps/sas/macro.library/kaplan_jr.sas';", "%inc jr;", call),
    c("%if &redo %then %inc '/study/km.sas';", call),
    c("%inc", "  '/study/km.sas';", call),
    c("filename lib '/programs/apps/sas/macro.library';", "%inc lib(kaplan, kaplan_jr);", call),
    # A trusted fileref pointed at another file, and a stored compiled macro.
    c("filename k '/programs/apps/sas/macro.library/kaplan';", "%inc k;", "filename k '/study/km.sas';", "%inc k;", call),
    c("options mstored sasmstore=mymac;", call)
  )
  for (sas in copies) {
    out <- ac_migrate(sas)
    expect_false(ac_migrated(out$job, "ac-response"), info = sas[[1L]])
    expect_false(ac_migrated(out$job, "ac-strata"), info = sas[[1L]])
    unresolved <- ac_section(out$report, "Unresolved")
    expect_true(any(grepl("other than the server library's file", unresolved)), info = sas[[1L]])
    expect_true(any(grepl("A %KAPLAN call; not migrated", unresolved, fixed = TRUE)), info = sas[[1L]])
    expect_false(any(grepl("^- line=", ac_section(out$report, "Translated"))), info = sas[[1L]])
  }
  # The library's own file, %KAPLAN or kaplan.int, is ignored and the call read.
  for (sas in list(c("%inc '/programs/apps/sas/macro.library/kaplan';", call),
                   c("filename k '/programs/apps/sas/macro.library/kaplan.int.sas';", "%inc k;", call),
                   c("filename lib '/programs/apps/sas/macro.library/';", "%inc lib(kaplan);", call))) {
    out <- ac_migrate(sas)
    expect_identical(ac_choices(out$job)$STRATA, "female", info = sas[[1L]])
    expect_true(any(grepl("^- line=1;", ac_section(out$report, "Ignored"))), info = sas[[1L]])
    expect_false(any(grepl("^- line=1;", ac_section(out$report, "Unresolved"))), info = sas[[1L]])
  }
})

test_that("another library macro, or text that only mentions an include, does not refuse", {
  call <- "%kaplan(in=ac, interval=iv_dead, event=dead, stratify=female);"
  for (sas in list(c("%inc '/programs/apps/sas/macro.library/hazpred.sas';", call),
                   c("filename hp '/programs/apps/sas/macro.library/hazpred';", "%inc hp;", call),
                   c("filename lib '/programs/apps/sas/macro.library/';", "%inc lib(hazpred, plot);", call),
                   c("%inc'/programs/apps/sas/macro.library/kaplan';", call),
                   c("title 'see %include and %macro kaplan';", call),
                   c("title 'one; %include two';", call))) {
    out <- ac_migrate(sas)
    expect_identical(ac_choices(out$job)$STRATA, "female", info = sas[[1L]])
  }
})

test_that("an %INCLUDE after the last %KAPLAN call cannot change it, and is only listed", {
  out <- ac_migrate(c("%kaplan(in=ac, interval=iv_dead, event=dead, stratify=female);", "%inc '/study/plots.sas';"))
  expect_identical(ac_choices(out$job)$STRATA, "female")
  expect_true(any(grepl("^- line=2;", ac_section(out$report, "Unresolved"))))
})

# The figure a SAS ac job draws with the house %PLOT macro, as the library's plot example does.
ac_plot_job <- function(axis = "axisx order=(0 to 15 by 5), minor=(number=4), end;", x = "iv_dead", linecl = "0") {
  c("%kaplan(in=built, interval=iv_dead, event=dead, pevent=1, out=plout, plots=0);",
    "data plout; set plout; if dead; cum_surv=cum_surv*100; run;",
    "%plot(goptions ftext=swiss, end;",
    "  labelx l=\"Years, after operation\", end;",
    paste0("  ", axis),
    "  labely l='Survival (%)', end;",
    "  axisy order=(0 to 100 by 10), minor=none, end;",
    paste0("  tuple set=plout, symbol=circle, ebar=1, linepe=0, linecl=", linecl, ","),
    paste0("    x=", x, ", y=cum_surv, cll=cl_lower, clu=cl_upper, end;"),
    "  tuple set=predict, x=years, y=ssurviv, end;",
    ");")
}

test_that("ac reads the figure's axis, titles and CI lines from the %PLOT call that draws the estimates", {
  out <- ac_migrate(ac_plot_job())
  env <- ac_choices(out$job)
  expect_identical(env$PLOT_MAX, 15)
  expect_identical(env$X_BREAKS, c(0, 5, 10, 15))
  expect_identical(env$RISK_TIMES, c(0, 5, 10, 15))
  expect_identical(env$X_LABEL, "Years, after operation")
  expect_identical(env$Y_LABEL, "Survival (%)")
  expect_false(env$CI_BAND)
  for (name in c("ac-plot-max", "ac-x-breaks", "ac-ci-band", "ac-x-label", "ac-y-label")) {
    expect_true(ac_migrated(out$job, name), info = name)
  }
  unresolved <- paste(ac_section(out$report, "Unresolved"), collapse = "\n")
  expect_match(unresolved, "TUPLE EBAR=1", fixed = TRUE)
  expect_match(unresolved, "CI_TIMES", fixed = TRUE)
  expect_match(unresolved, "A %PLOT call that draws the %KAPLAN estimates", fixed = TRUE)
})

test_that("ac migrates no y-axis title when the %PLOT tuple draws something other than survival", {
  job <- sub("y=cum_surv", "y=cum_mort", ac_plot_job(), fixed = TRUE)
  out <- ac_migrate(job)
  expect_false(ac_migrated(out$job, "ac-y-label"))
  expect_true(ac_migrated(out$job, "ac-x-label"))
  expect_match(paste(ac_section(out$report, "Unresolved"), collapse = "\n"), "COMPLEMENT", fixed = TRUE)
})

test_that("ac leaves the axis alone when the plotted time is not the INTERVAL= variable or the order is not a range", {
  out <- ac_migrate(ac_plot_job(x = "months"))
  expect_false(ac_migrated(out$job, "ac-plot-max"))
  expect_identical(ac_choices(out$job)$PLOT_MAX, NULL)
  expect_match(paste(ac_section(out$report, "Unresolved"), collapse = "\n"), "TIME_SCALE, by hand", fixed = TRUE)
  out <- ac_migrate(ac_plot_job(axis = "axisx order=(0 5 10 15), end;"))
  expect_false(ac_migrated(out$job, "ac-x-breaks"))
  # The titles and CI lines are still read.
  expect_true(ac_migrated(out$job, "ac-x-label"))
  expect_true(ac_migrated(out$job, "ac-ci-band"))
})

test_that("ac reads no figure choice from a %PLOT call that does not draw the %KAPLAN estimates", {
  job <- ac_plot_job()
  job <- sub("tuple set=plout", "tuple set=other", job, fixed = TRUE)
  out <- ac_migrate(job)
  for (name in c("ac-plot-max", "ac-x-breaks", "ac-ci-band", "ac-x-label", "ac-y-label")) {
    expect_false(ac_migrated(out$job, name), info = name)
  }
})

test_that("ac does not migrate a figure choice two %PLOT calls disagree on", {
  job <- ac_plot_job()
  second <- sub("0 to 15 by 5", "0 to 10 by 2", ac_plot_job()[-(1:2)], fixed = TRUE)
  out <- ac_migrate(c(job, second))
  expect_false(ac_migrated(out$job, "ac-plot-max"))
  expect_true(ac_migrated(out$job, "ac-x-label"))
  expect_match(paste(ac_section(out$report, "Unresolved"), collapse = "\n"), "disagree on AXISX ORDER=", fixed = TRUE)
})

test_that("ac leaves the axis alone when a step between %KAPLAN and %PLOT rescales the time", {
  job <- ac_plot_job()
  job[[2L]] <- "data plout; set plout; iv_dead=iv_dead*12; run;"
  out <- ac_migrate(job)
  expect_false(ac_migrated(out$job, "ac-plot-max"))
  expect_false(ac_migrated(out$job, "ac-x-label"))
  expect_match(paste(ac_section(out$report, "Unresolved"), collapse = "\n"), "assigns the INTERVAL= variable", fixed = TRUE)
})

test_that("ac keeps the port-by-hand row for code beside a %PLOT call on its line", {
  job <- ac_plot_job()
  job[[3L]] <- paste("data x; set plout; if iv_dead < 1; run;", job[[3L]])
  out <- ac_migrate(job)
  unresolved <- ac_section(out$report, "Unresolved")
  expect_match(paste(grep("^- line=3;", unresolved, value = TRUE), collapse = "\n"), "ported by hand", fixed = TRUE)
})

test_that("ac reads no figure choice from a %PLOT call inside a %MACRO opened on the same line", {
  job <- ac_plot_job()
  job[[3L]] <- paste("%macro plots;", job[[3L]])
  job <- c(job, "%mend;")
  out <- ac_migrate(job)
  expect_false(ac_migrated(out$job, "ac-x-label"))
})

# Reproductions from the adversarial review of #831.
test_that("ac reads every tuple that draws the estimates, and migrates nothing they disagree on", {
  job <- ac_plot_job()
  job <- append(job, "  tuple set=plout, linecl=1, x=iv_dead, y=cum_surv, end;", after = 9L)
  out <- ac_migrate(job)
  expect_false(ac_migrated(out$job, "ac-ci-band"))
  expect_match(paste(ac_section(out$report, "Unresolved"), collapse = "\n"), "disagree on TUPLE LINECL=", fixed = TRUE)
})

test_that("ac leaves the axis alone when the time is rescaled before a later %PLOT call, or on its line", {
  later <- c(ac_plot_job(), "data plout; set plout; iv_dead=iv_dead*12; run;", ac_plot_job()[-(1:2)])
  expect_false(ac_migrated(ac_migrate(later)$job, "ac-plot-max"))
  inline <- ac_plot_job()
  inline[[3L]] <- paste("data plout; set plout; iv_dead=iv_dead*12; run;", inline[[3L]])
  expect_false(ac_migrated(ac_migrate(inline)$job, "ac-plot-max"))
})

test_that("ac reads no choice from a %PLOT call inside a %MACRO opened after another call on its line", {
  job <- ac_plot_job()
  body <- paste(job[3:11], collapse = " ")
  other <- sub("tuple set=plout", "tuple set=other", body, fixed = TRUE)
  job <- c(job[1:2], paste(other, "%macro unused;", body, "%mend;"))
  out <- ac_migrate(job)
  expect_false(ac_migrated(out$job, "ac-x-label"))
  expect_false(ac_migrated(out$job, "ac-plot-max"))
})

test_that("ac keeps the port-by-hand row for a DATA step between two %PLOT calls on one line", {
  job <- ac_plot_job()
  body <- paste(job[3:11], collapse = " ")
  job <- c(job[1:2], paste(body, "data x; set plout; if iv_dead < 1; run;", body))
  unresolved <- ac_section(ac_migrate(job)$report, "Unresolved")
  expect_match(paste(grep("^- line=3;", unresolved, value = TRUE), collapse = "\n"), "ported by hand", fixed = TRUE)
})

test_that("ac migrates no figure choice when the %KAPLAN OUT= is a macro variable", {
  job <- ac_plot_job()
  job[[1L]] <- sub("out=plout", "out=&est", job[[1L]], fixed = TRUE)
  job <- c("%let est=plout;", job[1:2], "%let est=other;", sub("set=plout", "set=&est", job[-(1:2)], fixed = TRUE))
  out <- ac_migrate(job)
  for (name in c("ac-plot-max", "ac-x-label", "ac-ci-band")) expect_false(ac_migrated(out$job, name), info = name)
  expect_match(paste(ac_section(out$report, "Unresolved"), collapse = "\n"), "OUT= is a macro variable", fixed = TRUE)
})

test_that("ac measures each %PLOT call from the %KAPLAN call before it, when the calls interleave", {
  p <- ac_plot_job()
  # The review's reproduction: KAPLAN, a rescale, PLOT, then another KAPLAN/PLOT pair.
  out <- ac_migrate(c(p[1:2], "data plout; set plout; iv_dead=iv_dead*12; run;", p[-(1:2)], p))
  expect_false(ac_migrated(out$job, "ac-plot-max"))
  expect_match(paste(ac_section(out$report, "Unresolved"), collapse = "\n"), "assigns the INTERVAL= variable", fixed = TRUE)
  # A %PLOT before any %KAPLAN draws a dataset made elsewhere.
  out <- ac_migrate(c(p[-(1:2)], p))
  expect_false(ac_migrated(out$job, "ac-plot-max"))
  # Interleaved pairs with no rescale still migrate.
  expect_true(ac_migrated(ac_migrate(c(p, p))$job, "ac-plot-max"))
})

test_that("ac migrates no x-axis title over a time in another unit", {
  # Round-3 review of #831: years converted to months before %PLOT kept X_LABEL "Months" with TIME_SCALE 1.
  job <- ac_plot_job()
  job[[2L]] <- "data plout; set plout; iv_dead=iv_dead*12; run;"
  job <- sub("Years, after operation", "Months", job, fixed = TRUE)
  out <- ac_migrate(job)
  expect_false(ac_migrated(out$job, "ac-x-label"))
  expect_false(ac_migrated(out$job, "ac-plot-max"))
  expect_match(paste(ac_section(out$report, "Unresolved"), collapse = "\n"), "X_LABEL was not migrated", fixed = TRUE)
  # A tuple plotting another variable than INTERVAL= leaves the title too.
  out <- ac_migrate(ac_plot_job(x = "months"))
  expect_false(ac_migrated(out$job, "ac-x-label"))
  # With TIME's own unit the title still migrates.
  expect_true(ac_migrated(ac_migrate(ac_plot_job())$job, "ac-x-label"))
})

test_that("ac carries no axis or title unless the plotted dataset provably reaches %PLOT unchanged", {
  p <- ac_plot_job(axis = "axisx order=(0 to 24 by 6), end;")
  p <- sub("Years, after operation", "Months", p, fixed = TRUE)
  # Round-4 review of #841: a rename replaces the plotted interval with months.
  renamed <- c(p[[1L]], "data tmp; set plout; months=12*iv_dead; drop iv_dead; run;",
               "data plout; set tmp(rename=(months=iv_dead)); run;", p[-(1:2)])
  out <- ac_migrate(renamed)
  for (name in c("ac-plot-max", "ac-x-breaks", "ac-x-label")) expect_false(ac_migrated(out$job, name), info = name)
  expect_match(paste(ac_section(out$report, "Unresolved"), collapse = "\n"), "remakes plout", fixed = TRUE)
  # The same fail-closed answer for PROC SQL and for a second OUT= of the dataset.
  sql <- c(p[[1L]], "proc sql; create table plout as select *, 12*iv_dead as m from plout; quit;", p[-(1:2)])
  expect_false(ac_migrated(ac_migrate(sql)$job, "ac-plot-max"))
  sorted <- c(p[[1L]], "proc sort data=other out=plout; by iv_dead; run;", p[-(1:2)])
  expect_false(ac_migrated(ac_migrate(sorted)$job, "ac-plot-max"))
  # Round-4 coordinator review of 0549969: a PROC that modifies the dataset in place, and a macro call
  # outside any DATA step, decline too.
  modified <- c(p[[1L]], "proc datasets lib=work; modify plout; rename months=iv_dead; run; quit;", p[-(1:2)])
  expect_false(ac_migrated(ac_migrate(modified)$job, "ac-plot-max"))
  appended <- c(p[[1L]], "proc append base=plout data=extra; run;", p[-(1:2)])
  expect_false(ac_migrated(ac_migrate(appended)$job, "ac-plot-max"))
  macro <- c(p[[1L]], "%rescale(plout);", p[-(1:2)])
  out <- ac_migrate(macro)
  expect_false(ac_migrated(out$job, "ac-plot-max"))
  expect_match(paste(ac_section(out$report, "Unresolved"), collapse = "\n"), "macro call or reference", fixed = TRUE)
  # PROC SORT DATA= reorders the dataset and leaves its unit alone, and a % in a comment is not a macro.
  sorted_in_place <- c(p[[1L]], "proc sort data=plout; by iv_dead; run; /* 100% */", p[-(1:2)])
  expect_true(ac_migrated(ac_migrate(sorted_in_place)$job, "ac-plot-max"))
  # The house pattern, set plout; if dead; cum_surv=cum_surv*100;, still migrates.
  expect_true(ac_migrated(ac_migrate(ac_plot_job())$job, "ac-plot-max"))
})

test_that("ac's units check sees a libref, looks past quoted text, and starts at the %KAPLAN that made the data", {
  # Adversarial review of 011490c8. Each `between` sits after the %KAPLAN call and before the %PLOT.
  migrates <- function(between) {
    job <- ac_plot_job()
    job[[2L]] <- between
    out <- ac_migrate(job)
    c(axis = ac_migrated(out$job, "ac-plot-max"), title = ac_migrated(out$job, "ac-x-label"))
  }
  declined <- c(axis = FALSE, title = FALSE)
  # P1: a libref-qualified DATA step was never examined.
  expect_identical(migrates("data work.plout; set work.plout; iv_dead=iv_dead*12; run;"), declined)
  expect_identical(migrates("data work.plout; set work.plout; iv_mo=iv_dead*12; drop iv_dead; rename iv_mo=iv_dead; run;"),
                   declined)
  expect_identical(migrates("data work.plout; set other; run;"), declined)
  # P1: "data ..." or "proc ..." inside a string split the step, hiding the rescale after it.
  expect_identical(migrates("data plout; set plout; src=\"data from km\"; iv_mo=iv_dead*12; drop iv_dead; rename iv_mo=iv_dead; run;"),
                   declined)
  expect_identical(migrates("data plout; set plout; src='proc lifetest'; iv_mo=iv_dead*12; drop iv_dead; rename iv_mo=iv_dead; run;"),
                   declined)
  # P2: a later %KAPLAN without OUT= (it writes EVENT) restarted the span past the rescale.
  expect_identical(migrates(paste("data plout; set plout; iv_dead=iv_dead*12; run;",
                                  "%kaplan(in=built, interval=iv_dead, event=dead, plots=0);")), declined)
  # P2: a % in a title is text, not a macro, and the steps that leave the time alone still migrate.
  kept <- c(axis = TRUE, title = TRUE)
  expect_identical(migrates("title 'Survival (%)';"), kept)
  expect_identical(migrates("title \"Freedom from death (%)\";"), kept)
  expect_identical(migrates("data work.plout; set work.plout; if dead; run;"), kept)
  expect_identical(migrates("data plout; set plout; if dead; run;"), kept)
})

test_that("ac's units check splits steps only at statement starts", {
  # Review of #845 at b100668b: a variable named PROC split the step, so the rescale after it went unread.
  job <- ac_plot_job()
  job[[2L]] <- "data plout; set plout; if proc then delete; iv_mo=iv_dead*12; drop iv_dead; rename iv_mo=iv_dead; run;"
  out <- ac_migrate(job)
  expect_false(ac_migrated(out$job, "ac-plot-max"))
  expect_false(ac_migrated(out$job, "ac-x-label"))
  # A step writing perm.plout leaves the WORK dataset the %PLOT reads alone.
  job[[2L]] <- "data perm.plout; set plout; run;"
  out <- ac_migrate(job)
  expect_true(ac_migrated(out$job, "ac-plot-max"))
})

test_that("ac's units check declines a writer hidden in a string", {
  # Review of #845 at 6836c620: string masking hid a name literal and generated code.
  job <- ac_plot_job()
  for (between in c("data 'plout'n; set plout; iv_dead=iv_dead*12; run;",
                    "data _null_; call execute('data plout; set plout; iv_dead=iv_dead*12; run;'); run;")) {
    job[[2L]] <- between
    expect_false(ac_migrated(ac_migrate(job)$job, "ac-plot-max"))
  }
})

test_that("ac's units check declines DOSUB", {
  # Review of #845 at 6569b50e: the guard matched DOSUBL only.
  job <- ac_plot_job()
  job[[2L]] <- "data _null_; rc=dosub('fileref'); run;"
  expect_false(ac_migrated(ac_migrate(job)$job, "ac-plot-max"))
})
