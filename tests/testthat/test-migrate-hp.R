# The hp converter reads a PROC HAZPRED job's prediction grids through
# TemporalHazard's own SAS translator. Every SAS job here is synthetic and
# written by the test.

hp_migrate <- function(sas, .local_envir = parent.frame()) {
  root <- migration_study_fixture(.local_envir = .local_envir)  # nolint: object_usage_linter.
  path <- file.path(root, "graphs", "hp.dead.sas")
  writeLines(sas, path)
  job <- suppressMessages(migrate_job(path, "dead", "hz", prefix = "hp", root = root))
  list(job = readLines(job, warn = FALSE), report = readLines(sub("[.]qmd$", "-migration.md", job), warn = FALSE))
}

hp_region <- function(lines, name) {
  first <- match(paste0("# MIGRATE-BEGIN: ", name), trimws(lines))
  last <- match(paste0("# MIGRATE-END: ", name), trimws(lines))
  lines[seq.int(first + 1L, last - 1L)]
}

hp_horizons <- function(lines) {
  env <- new.env(parent = baseenv())
  eval(parse(text = hp_region(lines, "hp-horizons")), env)
  env
}

hp_section <- function(report, title) {
  at <- match(paste0("## ", title), report)
  end <- at + match(TRUE, startsWith(report[-seq_len(at)], "## "))
  report[seq.int(at + 1L, end - 1L)]
}

hp_template_region <- function(name) hp_region(readLines(template_path("hp"), warn = FALSE), name)

# The two grids the template's own comment describes.
reporting_grid <- c("data predict;", "  do years=30/365.2425,3/12,6/12,1 to 10 by 1;", "    output;", "  end;", "run;")
plotting_grid <- c("data plot;", "  max=log(5); min=-8; inc=(max-min)/999.9;", "  do ln_t=min to max by inc;",
                   "    years=exp(ln_t);", "    output;", "  end;", "run;")
hazpred <- function(grid, inhaz = "est.hzdead", options = "") {
  c(paste0("proc hazpred data=", grid, " inhaz=", inhaz, " out=p_", grid, options, ";"), "  time years;", "run;")
}
two_grids <- c("libname est '../estimates';", reporting_grid, plotting_grid, hazpred("predict"), hazpred("plot"))

test_that("hp evaluates a grid with nothing but the grid functions in reach", {
  grid <- function(body) str2lang(paste0("G <- local({ G <- data.frame(row.names = 1L); ", body, "; G })"))
  expect_equal(.hp_eval_grid(grid("G$time <- exp(log(2))"))$time, 2)
  marker <- withr::local_tempfile()
  writeLines("kept", marker)
  expect_null(.hp_eval_grid(grid(sprintf("file.remove(%s); G$time <- 1", deparse(marker)))))
  expect_true(file.exists(marker))
  expect_null(.hp_eval_grid(grid("G$time <- Sys.getenv('HOME')")))
  expect_null(.hp_eval_grid(grid("G$time <- base::exp(1)")))
  # A warning fails the grid, even one whose result still reads as numbers.
  expect_null(.hp_eval_grid(grid("G <- data.frame(time = c(1, 2, 3) + c(1, 2))")))
  expect_null(.hp_eval_grid(grid("G$time <- log(-1)")))
})

test_that("hp calls only an evenly log-spaced grid of 100 points or more a plotting grid", {
  expect_true(.hp_log_spaced(exp(seq(-8, log(5), length.out = 1000))))
  expect_false(.hp_log_spaced(exp(seq(-8, log(5), length.out = 99))))
  expect_false(.hp_log_spaced(seq(0.01, 10, length.out = 1000)))
})

# Review findings: values in the fit's units, and each line reported once, where it belongs.
hp_lines <- function(section) as.integer(sub("^- line=([0-9]+);.*$", "\\1", grep("^- line=[0-9]+;", section, value = TRUE)))

# The survival and hazard figures an hp job draws with the house %PLOT macro.
hp_plots <- function(axisx = "axisx order=(0 to 15 by 5), minor=none, end;", x = "years") {
  c("%kaplan(in=built, interval=iv_dead, event=dead, out=km);",
    "%plot(goptions ftext=swiss, end;", paste0("  ", axisx),
    "  axisy order=(0 to 100 by 20), end;",
    paste0("  tuple set=p_plot, x=", x, ", y=ssurviv, end;"),
    "  tuple set=km, x=iv_dead, y=cum_surv, ebar=1, end;", ");",
    "%plot(goptions ftext=swiss, end;", paste0("  ", axisx),
    "  axisy order=(0 to 10 by 2), end;",
    paste0("  tuple set=p_plot, x=", x, ", y=hazard, end;"), ");")
}

hp_choices <- function(lines) {
  env <- new.env(parent = baseenv())
  for (name in c("hp-x-axis", "hp-haz-y-max")) eval(parse(text = hp_region(lines, name)), env)
  env
}

test_that("hp reads the time axis and the hazard axis's top from the %PLOT calls", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hp_migrate(c(two_grids, hp_plots()))
  env <- hp_choices(out$job)
  expect_identical(env$X_MAX, 15)
  expect_identical(env$X_BREAKS, c(0, 5, 10, 15))
  expect_identical(env$HAZ_Y_MAX, 10)
  expect_false(any(grepl("EDIT:", hp_region(out$job, "hp-x-axis"))))
  expect_match(paste(hp_section(out$report, "Unresolved"), collapse = "\n"), "CI_TIMES", fixed = TRUE)
})

# The tests above are cheap and run everywhere, CRAN included. The rest of this file is among the slowest in a
# CRAN-mode check, so it runs only with NOT_CRAN=true, as on CI and in devtools::test(), to keep
# R CMD check --as-cran under CRAN's 10-minute budget.
testthat::skip_on_cran()

test_that("hp migrates the reporting grid and the plotting horizon from PROC HAZPRED's grids", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hp_migrate(two_grids)
  env <- hp_horizons(out$job)
  expect_equal(env$years, c(30 / 365.2425, 3 / 12, 6 / 12, 1:10))
  # The SAS expression is kept, so the table's horizons read as the SAS wrote them.
  expect_true(any(grepl("^years <- c\\(30/365.2425, 3/12, 6/12, seq\\(1, 10, by = 1\\)\\)", out$job)))
  # From seq()'s upper bound: SAS steps by (max - min) / 999.9, and the last point is short of 5.
  expect_identical(env$t_max, 5)
  expect_false(any(grepl("EDIT:", hp_region(out$job, "hp-horizons"))))
  expect_false(any(grepl("EDIT:", hp_region(out$job, "hp-grid-note"))))
  expect_true(any(grepl("INHAZ=est.hzdead", hp_region(out$job, "hp-upstream"), fixed = TRUE)))
  # What the SAS cannot say keeps its marker: which hz fit, and the figure units.
  expect_true(any(grepl("EDIT: upstream fit", out$job)))
  expect_true(any(grepl("EDIT: the unit TIME is recorded in", out$job)))
  expect_true(any(grepl("EDIT: name the SAS job", out$job)))
  expect_identical(hp_section(out$report, "Unresolved"), c("", "None recorded.", ""))
  # No CLEVEL= in the SAS: the template's +/-1 SD stands, unmarked.
  expect_identical(hp_region(out$job, "hp-clevel"), hp_template_region("hp-clevel"))
  translated <- hp_section(out$report, "Translated")
  expect_true(any(grepl("^- line=2; .*migrated to `years`", translated)))
  expect_true(any(grepl("^- line=8; .*migrated to `t_max`", translated)))
  expect_true(any(grepl("^- line=14; .*PROC HAZPRED", translated)))
  ignored <- hp_section(out$report, "Ignored")
  expect_true(any(grepl("^- line=1; .*Names a SAS library", ignored)))
  # A grid step's run; is reported with its step, once.
  expect_false(any(grepl("^- line=6;", ignored)))
})

test_that("hp writes a grid's values when its times are derived from the list", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  months <- c("data predict;", "  do months=1,3,6,12,60;", "    years=months/12;", "    output;", "  end;", "run;")
  out <- hp_migrate(c(months, hazpred("predict")))
  expect_equal(hp_horizons(out$job)$years, c(1, 3, 6, 12, 60) / 12)
  # Only one grid was migrated, so the horizons and the grid note keep their markers.
  expect_true(any(grepl("EDIT: reporting and plotting horizons", hp_region(out$job, "hp-horizons"))))
  expect_identical(hp_region(out$job, "hp-grid-note"), hp_template_region("hp-grid-note"))
  expect_identical(hp_horizons(out$job)$t_max, 3)
})

test_that("hp reads one grid that two PROC HAZPRED blocks share once", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hp_migrate(c(reporting_grid, hazpred("predict"), hazpred("predict", options = " nocl")))
  expect_equal(hp_horizons(out$job)$years, c(30 / 365.2425, 3 / 12, 6 / 12, 1:10))
  expect_false(any(grepl("disagree", out$report)))
})

test_that("hp leaves grids that disagree for review", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  other <- c("data predict2;", "  do years=1 to 5 by 1;", "    output;", "  end;", "run;")
  plot2 <- sub("log\\(5\\)", "log(15)", sub("data plot;", "data plot2;", plotting_grid))
  out <- hp_migrate(c(reporting_grid, other, plotting_grid, plot2,
                      hazpred("predict"), hazpred("predict2"), hazpred("plot"), hazpred("plot2")))
  expect_identical(hp_region(out$job, "hp-horizons")[-1L], hp_template_region("hp-horizons")[-1L])
  unresolved <- hp_section(out$report, "Unresolved")
  expect_true(any(grepl("more than one reporting grid, and they disagree", unresolved)))
  expect_true(any(grepl("more than one plotting grid, and they disagree", unresolved)))
  # Their DATA steps are not claimed as translated.
  expect_true(any(grepl("^- line=2; .*Outside the prediction grids", unresolved)))
})

test_that("hp keeps the translator's reasons in the job and its own sentence in the report", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  macro <- sub("log\\(5\\)", "log(&maxyr)", plotting_grid)
  out <- hp_migrate(c(reporting_grid, macro, hazpred("predict", options = " clevel=0.95"), hazpred("plot")))
  env <- hp_horizons(out$job)
  expect_equal(env$years, c(30 / 365.2425, 3 / 12, 6 / 12, 1:10))
  expect_identical(env$t_max, 3)
  horizons <- hp_region(out$job, "hp-horizons")
  expect_true(any(grepl("^#   DATA=PLOT: prediction grid not translated", horizons)))
  expect_true(any(grepl("^#   CLEVEL:", horizons)))
  unresolved <- hp_section(out$report, "Unresolved")
  expect_true(any(grepl("text=DATA=PLOT; reason=Not carried by TemporalHazard", unresolved, fixed = TRUE)))
  expect_true(any(grepl("HAZPRED's CLEVEL= is not migrated", unresolved, fixed = TRUE)))
  # The job carries a marker at the level itself, or it renders +/-1 SD unreviewed.
  clevel <- hp_region(out$job, "hp-clevel")
  expect_true(any(grepl("^# EDIT: the SAS job's PROC HAZPRED set CLEVEL=", clevel)))
  expect_true(any(startsWith(clevel, "CLEVEL <- 0.68268948")))
  # The translator's reason quotes the source; the report does not.
  expect_false(any(grepl("MAX` is not a constant", out$report, fixed = TRUE)))
})

test_that("hp reads a grid built from a dataset the job does not build as unmigrated", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hp_migrate(c("data plot; set built; keep iv_dead; run;", hazpred("plot")))
  expect_identical(hp_region(out$job, "hp-grid-note"), hp_template_region("hp-grid-note"))
  expect_true(any(grepl("text=DATA=PLOT", hp_section(out$report, "Unresolved"), fixed = TRUE)))
})

test_that("hp notes a plotting grid that does not start at log time -8", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hp_migrate(c(sub("min=-8", "min=-6", plotting_grid), hazpred("plot")))
  expect_identical(hp_horizons(out$job)$t_max, 5)
  expect_true(any(grepl("does not start at log time -8", hp_section(out$report, "Unresolved"))))
})

test_that("hp reports a job that reads more than one fitted model", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hp_migrate(c(reporting_grid, hazpred("predict", "est.hzmale"), hazpred("predict", "est.hzfemale")))
  expect_true(any(grepl("INHAZ=est.hzmale, est.hzfemale; FIT_NAME names the hz fit that replaces them.",
                        hp_region(out$job, "hp-upstream"), fixed = TRUE)))
  expect_true(any(grepl("reads more than one fitted model", hp_section(out$report, "Unresolved"))))
})

test_that("hp leaves figure code for review", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hp_migrate(c(two_grids, "proc gplot data=p_plot;", "  plot surv*years;", "run; quit;"))
  unresolved <- hp_section(out$report, "Unresolved")
  expect_true(any(grepl("^- line=20; .*Outside the prediction grids and PROC HAZPRED", unresolved)))
})

test_that("hp refuses a job with no PROC HAZPRED block, keeping every marker", {
  out <- hp_migrate(reporting_grid)
  for (name in c("hp-upstream", "hp-horizons", "hp-grid-note")) {
    expect_identical(hp_region(out$job, name), hp_template_region(name))
  }
  expect_true(any(grepl("no PROC HAZPRED block", hp_section(out$report, "Unresolved"))))
})

test_that("hp migrates nothing without TemporalHazard 1.3.1", {
  local_mocked_bindings(.hp_translator = function() NULL)
  out <- hp_migrate(two_grids)
  expect_identical(hp_region(out$job, "hp-horizons"), hp_template_region("hp-horizons"))
  expect_true(any(grepl("needs TemporalHazard 1.3.1", hp_section(out$report, "Unresolved"))))
  expect_true(any(grepl("^- line=2; .*Outside the prediction grids", hp_section(out$report, "Unresolved"))))
})

test_that("hp does not take t_max from a grid whose times are rescaled", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  months <- sub("years=exp\\(ln_t\\);", "months=exp(ln_t)*12;", plotting_grid)
  out <- hp_migrate(c(months, c("proc hazpred data=plot inhaz=est.hzdead out=curves;", "  time months;", "run;")))
  expect_identical(hp_horizons(out$job)$t_max, 3)
  expect_true(any(grepl("not exp\\(\\) of the sequence", hp_section(out$report, "Unresolved"))))
})

test_that("hp ends a step at run; or quit; on any line, and claims no comment or blank line", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  sas <- c("data predict; do years=1 to 10 by 1; output; end; run;", "%let maxyr=5;", "options nocenter;",
           "proc hazpred data=predict inhaz=est.hzdead out=p;", "  /* in the step */", "  time years;", "run; quit;", "",
           "/* the figure */", "symbol1 c=red;", "axis1 order=(0 to 1);")
  out <- hp_migrate(sas)
  translated <- hp_lines(hp_section(out$report, "Translated"))
  unresolved <- hp_lines(hp_section(out$report, "Unresolved"))
  ignored <- hp_lines(hp_section(out$report, "Ignored"))
  expect_setequal(translated, c(1L, 4L, 6L, 7L))
  expect_true(all(c(2L, 3L, 10L, 11L) %in% unresolved))
  expect_true(all(c(5L, 9L) %in% ignored))
  expect_length(intersect(translated, c(unresolved, ignored)), 0L)
  expect_length(intersect(unresolved, ignored), 0L)
})

test_that("hp claims only the grid step PROC HAZPRED read, and writes values a SET-built grid cannot name", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  sas <- c("data predict; do years=99; output; end; run;", "data base; do years=1,2,5; output; end; run;",
           "data predict; set base; run;", "proc hazpred data=predict inhaz=est.hzdead out=p;", "  time years;", "run;")
  out <- hp_migrate(sas)
  expect_equal(hp_horizons(out$job)$years, c(1, 2, 5))
  expect_false(any(grepl("with(", hp_region(out$job, "hp-horizons"), fixed = TRUE)))
  translated <- hp_lines(hp_section(out$report, "Translated"))
  expect_true(3L %in% translated)
  expect_false(1L %in% translated)
  # A bound set earlier in the step reads as with(PREDICT[1L, ], ...), which
  # names the translator's grid; the job gets the values.
  out <- hp_migrate(c("data predict; hi=4; do years=1 to hi; output; end; run;",
                      "proc hazpred data=predict inhaz=est.hzdead out=p;", "  time years;", "run;"))
  expect_equal(hp_horizons(out$job)$years, 1:4)
  expect_false(any(grepl("with(", hp_region(out$job, "hp-horizons"), fixed = TRUE)))
})

test_that("hp withholds DATALINES records from the report and marks the job for review", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hp_migrate(c("data extra; input id x; datalines;", "PATIENT_SENTINEL 43", ";", two_grids))
  expect_false(any(grepl("PATIENT_SENTINEL", out$report, fixed = TRUE)))
  expect_true(any(grepl("EDIT: review withheld SAS source", out$job)))
  expect_identical(hp_horizons(out$job)$t_max, 5)
})

test_that("hp reads PROC HAZPRED inside the %HAZPRED( ); wrapper, on its line or above it", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  same_line <- c(reporting_grid, plotting_grid,
                 "%hazpred(proc hazpred data=predict inhaz=est.hzdead out=p_predict; time years;);",
                 "%hazpred(proc hazpred data=plot inhaz=est.hzdead out=p_plot;", "  time years;);")
  above <- c(reporting_grid, plotting_grid, "%hazpred(", "proc hazpred data=predict inhaz=est.hzdead out=p_predict;",
             "  time years;", ");", hazpred("plot"))
  for (sas in list(same_line, above)) {
    out <- hp_migrate(sas)
    env <- hp_horizons(out$job)
    expect_equal(env$years, c(30 / 365.2425, 3 / 12, 6 / 12, 1:10))
    expect_identical(env$t_max, 5)
    expect_identical(hp_section(out$report, "Unresolved"), c("", "None recorded.", ""))
    wrapper <- seq.int(length(reporting_grid) + length(plotting_grid) + 1L, length(sas))
    expect_true(all(setdiff(wrapper, grep("^\\s*run;$", sas)) %in% hp_lines(hp_section(out$report, "Translated"))))
  }
})

test_that("a PROC HAZPRED header continued onto the next line still names the grid step it reads", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  sas <- c(reporting_grid, plotting_grid, "proc hazpred", "  data=predict inhaz=est.hzdead out=p_predict;",
           "  time years;", "run;", hazpred("plot"), "data predict; set p_predict; keep years _surviv;", "run;")
  out <- hp_migrate(sas)
  translated <- hp_lines(hp_section(out$report, "Translated"))
  # The grid step before PROC HAZPRED is the one it read, not the later redefinition.
  expect_true(2L %in% translated)
  later <- length(sas) - 1L
  expect_false(later %in% translated)
  expect_true(later %in% hp_lines(hp_section(out$report, "Unresolved")))
})

test_that("CLIMITS= marks the confidence level as CLEVEL= does", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hp_migrate(c(reporting_grid, plotting_grid, hazpred("predict", options = " climits=0.95"), hazpred("plot")))
  clevel <- hp_region(out$job, "hp-clevel")
  expect_true(any(grepl("^# EDIT: the SAS job's PROC HAZPRED set CLIMITS=", clevel)))
  expect_true(any(startsWith(clevel, "CLEVEL <- 0.68268948")))
  expect_true(any(grepl("HAZPRED's CLIMITS= is not migrated", hp_section(out$report, "Unresolved"), fixed = TRUE)))
})

test_that("hp leaves the time axis alone when it is not in years or the calls disagree", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hp_migrate(c(two_grids, hp_plots(x = "months")))
  expect_identical(hp_region(out$job, "hp-x-axis"), hp_template_region("hp-x-axis"))
  expect_identical(hp_choices(out$job)$HAZ_Y_MAX, 10)
  plots <- hp_plots()
  plots[[9L]] <- "  axisx order=(0 to 10 by 2), end;"
  out <- hp_migrate(c(two_grids, plots))
  expect_identical(hp_region(out$job, "hp-x-axis"), hp_template_region("hp-x-axis"))
  expect_match(paste(hp_section(out$report, "Unresolved"), collapse = "\n"), "disagree on the time axis", fixed = TRUE)
})

test_that("hp writes no figure choice when the job has no %PLOT call", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hp_migrate(two_grids)
  expect_identical(hp_region(out$job, "hp-x-axis"), hp_template_region("hp-x-axis"))
  expect_identical(hp_region(out$job, "hp-haz-y-max"), hp_template_region("hp-haz-y-max"))
})

test_that("hp does not carry a hazard axis that reads as a fraction rather than percent", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  plots <- sub("0 to 10 by 2", "0 to 0.1 by 0.02", hp_plots(), fixed = TRUE)
  out <- hp_migrate(c(two_grids, plots))
  expect_identical(hp_region(out$job, "hp-haz-y-max"), hp_template_region("hp-haz-y-max"))
  expect_match(paste(hp_section(out$report, "Unresolved"), collapse = "\n"), "reads as a fraction", fixed = TRUE)
})

test_that("hp carries no time axis when one tuple plots a time rescaled from years", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  # Round-3 review: the survival plot in years, the hazard plot in months made by a DATA step, one ORDER=.
  plots <- hp_plots(axisx = "axisx order=(0 to 24 by 6), end;")
  plots <- sub("tuple set=p_plot, x=years, y=hazard", "tuple set=p_month, x=t, y=hazard", plots, fixed = TRUE)
  out <- hp_migrate(c(two_grids, "data p_month; set p_plot; t=years*12; run;", plots))
  expect_identical(hp_region(out$job, "hp-x-axis"), hp_template_region("hp-x-axis"))
  expect_match(paste(hp_section(out$report, "Unresolved"), collapse = "\n"), "not known to be in years", fixed = TRUE)
  # An IV_ interval a step reassigns is not trusted either.
  out <- hp_migrate(c(two_grids, "data km; set km; iv_dead=iv_dead*12; run;", hp_plots()))
  expect_identical(hp_region(out$job, "hp-x-axis"), hp_template_region("hp-x-axis"))
  # Nor one a RENAME= or an SQL AS makes from another column.
  out <- hp_migrate(c(two_grids, "data km; set km(rename=(months=iv_dead)); run;", hp_plots()))
  expect_identical(hp_region(out$job, "hp-x-axis"), hp_template_region("hp-x-axis"))
  out <- hp_migrate(c(two_grids, "proc sql; create table km as select months as iv_dead from km0; quit;", hp_plots()))
  expect_identical(hp_region(out$job, "hp-x-axis"), hp_template_region("hp-x-axis"))
  # A name that is not a plain identifier is not in years, and does not reach a regex.
  out <- hp_migrate(c(two_grids, sub("x=iv_dead", "x=iv_dead.x", hp_plots(), fixed = TRUE)))
  expect_identical(hp_region(out$job, "hp-x-axis"), hp_template_region("hp-x-axis"))
})

test_that("hp carries no time axis unless each plotted dataset reaches %PLOT unchanged from its OUT=", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  plots <- hp_plots(axisx = "axisx order=(0 to 24 by 6), end;")
  # Round-4 review of #840: YEARS rescaled in place, then plotted as X=years.
  out <- hp_migrate(c(two_grids, "data p_plot; set p_plot; years=years*12; run;", plots))
  expect_identical(hp_region(out$job, "hp-x-axis"), hp_template_region("hp-x-axis"))
  expect_match(paste(hp_section(out$report, "Unresolved"), collapse = "\n"), "assigns years in p_plot", fixed = TRUE)
  # A replacement dataset, and PROC SQL, decline the same way.
  out <- hp_migrate(c(two_grids, "data p_plot; set other; run;", plots))
  expect_identical(hp_region(out$job, "hp-x-axis"), hp_template_region("hp-x-axis"))
  out <- hp_migrate(c(two_grids, "proc sql; create table p_plot as select * from p_plot; quit;", plots))
  expect_identical(hp_region(out$job, "hp-x-axis"), hp_template_region("hp-x-axis"))
  # A tuple whose dataset no OUT= made before the plot declines too.
  out <- hp_migrate(c(two_grids, plots[-1L]))
  expect_identical(hp_region(out$job, "hp-x-axis"), hp_template_region("hp-x-axis"))
  # After merging main's .sas_unchanged(): a %KAPLAN call that overwrites the plotted dataset (here S1, one
  # of its scratch datasets), any other macro call and a PROC that modifies it in place all decline; the
  # Kaplan-Meier points' own %KAPLAN, which writes none of those, does not.
  s1 <- c(sub("out=p_plot", "out=s1", two_grids, fixed = TRUE), sub("set=p_plot", "set=s1", plots, fixed = TRUE))
  out <- hp_migrate(s1)
  expect_identical(hp_region(out$job, "hp-x-axis"), hp_template_region("hp-x-axis"))
  out <- hp_migrate(c(two_grids, "%rescale(p_plot);", plots))
  expect_identical(hp_region(out$job, "hp-x-axis"), hp_template_region("hp-x-axis"))
  expect_match(paste(hp_section(out$report, "Unresolved"), collapse = "\n"), "macro call or reference", fixed = TRUE)
  out <- hp_migrate(c(two_grids, "proc datasets lib=work; modify p_plot; rename t=years; run; quit;", plots))
  expect_identical(hp_region(out$job, "hp-x-axis"), hp_template_region("hp-x-axis"))
  # A step that reads only the dataset and leaves YEARS alone keeps the axis.
  out <- hp_migrate(c(two_grids, "data p_plot; set p_plot; ssurviv=ssurviv*100; run;", plots))
  expect_identical(hp_choices(out$job)$X_MAX, 24)
})

test_that("hp's units check sees a libref on the plotted dataset", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  # Adversarial review of 011490c8: a libref-qualified DATA step was never examined.
  plots <- hp_plots(axisx = "axisx order=(0 to 24 by 6), end;")
  declines <- function(between) {
    identical(hp_region(hp_migrate(c(two_grids, between, plots))$job, "hp-x-axis"), hp_template_region("hp-x-axis"))
  }
  expect_true(declines("data work.p_plot; set work.p_plot; years=years*12; run;"))
  expect_true(declines("data work.p_plot; set other; run;"))
  expect_true(declines("data work.p_plot; set work.p_plot(obs=10); years=years*12; run;"))
  expect_true(declines("proc sql; create table work.p_plot as select years*12 as years from p_plot; quit;"))
  # Quoted text is masked, so neither a step nor an OUT= hides in a string.
  expect_true(declines("data p_plot; set p_plot; src=\"data from model\"; years=years*12; run;"))
  expect_true(declines("data p_plot; set p_plot; years=years*12; run; title 'see out=p_plot';"))
  # WORK. is the dataset itself, so a step that leaves YEARS alone keeps the axis, as does a title's (%).
  expect_false(declines("data work.p_plot; set work.p_plot; ssurviv=ssurviv*100; run;"))
  expect_false(declines("title 'Survival (%)';"))
})

test_that("hp's units check splits steps only at statement starts", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  # Review of #845 at b100668b: a variable named PROC or DATA split the step, so the rescale after it went unread.
  plots <- hp_plots(axisx = "axisx order=(0 to 24 by 6), end;")
  declines <- function(between) {
    identical(hp_region(hp_migrate(c(two_grids, between, plots))$job, "hp-x-axis"), hp_template_region("hp-x-axis"))
  }
  expect_true(declines("data p_plot; set p_plot; if proc then delete; years=years*12; run;"))
  expect_true(declines("data p_plot; set p_plot; keep data years ssurviv hazard; years=years*12; run;"))
  expect_false(declines("data perm.p_plot; set p_plot; run;"))
})

test_that("hp's units check starts at PROC HAZPRED's OUT=, not a later step's", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  # Review of #845 at 6836c620: a PROC SORT with OUT=p_plot, reading a rescaled copy, became the producer.
  plots <- hp_plots(axisx = "axisx order=(0 to 24 by 6), end;")
  declines <- function(between) {
    identical(hp_region(hp_migrate(c(two_grids, between, plots))$job, "hp-x-axis"), hp_template_region("hp-x-axis"))
  }
  expect_true(declines("data q; set p_plot; years=years*12; run; proc sort data=q out=p_plot; by years; run;"))
  expect_true(declines(paste("data perm.p_plot; set p_plot; years=years*12; run;",
                             "proc sort data=perm.p_plot out=p_plot; by years; run;")))
  # A writer hidden in a string: a name literal, generated code, a hash object's output.
  expect_true(declines("data 'p_plot'n; set p_plot; years=years*12; run;"))
  expect_true(declines("data _null_; call execute('data p_plot; set p_plot; years=years*12; run;'); run;"))
  expect_true(declines(paste("data _null_; set p_plot end=e; if _n_=1 then do; declare hash h(dataset:'p_plot');",
                             "h.definekey('years'); h.definedone(); end; if e then h.output(dataset:'p_plot'); run;")))
  # A PROC SORT that keeps the name and reads it in place still passes.
  expect_false(declines("proc sort data=p_plot; by years; run;"))
})

test_that("hp's units check lets an in-place PROC SORT through, and declines DOSUB", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  # Review of #845 at 6569b50e.
  plots <- hp_plots(axisx = "axisx order=(0 to 24 by 6), end;")
  declines <- function(between) {
    identical(hp_region(hp_migrate(c(two_grids, between, plots))$job, "hp-x-axis"), hp_template_region("hp-x-axis"))
  }
  # Sorting a dataset into itself only reorders or drops duplicate rows.
  expect_false(declines("proc sort data=p_plot out=p_plot nodupkey; by years; run;"))
  expect_false(declines("proc sort data=work.p_plot out=p_plot; by years; run;"))
  # A dataset option on either side, another input, another PROC, or a DUPOUT= of the same name still declines.
  expect_true(declines("proc sort data=p_plot out=p_plot(rename=(months=years)); by years; run;"))
  expect_true(declines("proc sort data=p_plot(rename=(months=years)) out=p_plot; by years; run;"))
  expect_true(declines("proc sort data=other out=p_plot; by years; run;"))
  expect_true(declines("proc standard data=p_plot out=p_plot mean=0; var years; run;"))
  expect_true(declines("proc sort data=p_plot out=p_plot dupout=p_plot nodupkey; by years; run;"))
  expect_true(declines("data _null_; rc=dosub('fileref'); run;"))
})
