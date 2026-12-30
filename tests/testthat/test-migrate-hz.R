# The hz converter reads a PROC HAZARD job through TemporalHazard's own SAS
# translator. Every SAS job here is synthetic and written by the test.

hz_migrate <- function(sas, name = "hz.dead.sas", .local_envir = parent.frame(), edit_built = identity) {
  root <- migration_study_fixture(.local_envir = .local_envir, edit_built = edit_built)  # nolint: object_usage_linter.
  path <- file.path(root, "distributions", name)
  writeLines(sas, path)
  job <- suppressMessages(migrate_job(path, "dead", "hz", prefix = "hz", root = root))
  list(
    root = root,
    job = readLines(job, warn = FALSE),
    report = readLines(sub("[.]qmd$", "-migration.md", job), warn = FALSE)
  )
}

hz_region <- function(lines, name) {
  first <- match(paste0("# MIGRATE-BEGIN: ", name), trimws(lines))
  last <- match(paste0("# MIGRATE-END: ", name), trimws(lines))
  lines[seq.int(first + 1L, last - 1L)]
}

# The study choices a converter writes, evaluated where hzr_phase() resolves.
hz_choices <- function(lines) {
  env <- new.env(parent = asNamespace("TemporalHazard"))
  for (name in c("hz-data", "hz-model", "hz-response", "hz-start")) {
    eval(parse(text = hz_region(lines, name)), env)
  }
  env
}

hz_report_section <- function(report, title) {
  at <- match(paste0("## ", title), report)
  end <- at + match(TRUE, startsWith(report[-seq_len(at)], "## "))
  report[seq.int(at + 1L, end - 1L)]
}

three_phase <- c(
  "* A synthetic three-phase job;",
  "%hazard(",
  "proc hazard data=built outhaz=out.hzdead conserve quasi condition=14;",
  "     time iv_dead; event dead; lcensor iv_start;",
  "     parms mue=0.05 thalf=0.25 nu=1.2 m=0 fixm",
  "           muc=0.002",
  "           mul=0.0001 tau=1 fixtau gamma=1 fixgamma alpha=1 fixalpha eta=2.5;",
  ");"
)

test_that(".hz_read_weights() reads each shape the translator writes, and nothing else", {
  read <- hvtiRtemplates:::.hz_read_weights
  expect_identical(read(quote(ifelse(DEAD > 0, DEAD, 1))), list(event = "DEAD", weight = NULL, rcensor = FALSE))
  expect_identical(read(quote(ifelse(DEAD > 0, DEAD * WT, 1))), list(event = "DEAD", weight = "WT", rcensor = FALSE))
  expect_identical(read(quote(ifelse(DEAD > 0, DEAD * WT, RC)))$rcensor, TRUE)
  # Another shape is not read as an unweighted job.
  for (w in list(NULL, quote(DEAD), quote(ifelse(DEAD > 0, OTHER * WT, 1)), quote(ifelse(DEAD > 1, DEAD, 1)),
                 quote(ifelse(DEAD > 0, DEAD * WT * 2, 1)))) {
    expect_null(read(w)$event, info = paste(deparse(w), collapse = ""))
  }
  # Since TemporalHazard #840 the translator keeps `weights` the count and writes WEIGHT as `event_weights`.
  expect_identical(read(quote(ifelse(DEAD > 0, DEAD, 1)), quote(ifelse(DEAD > 0, WT, 1))),
                   list(event = "DEAD", weight = "WT", rcensor = FALSE))
  expect_identical(read(quote(ifelse(DEAD > 0, DEAD, RC)), quote(ifelse(DEAD > 0, WT, 1)))$rcensor, TRUE)
  # An `event_weights` of another shape, or beside a WEIGHT already folded into `weights`, is not read as no WEIGHT.
  for (ew in list(quote(WT), quote(ifelse(OTHER > 0, WT, 1)), quote(ifelse(DEAD > 0, WT, 0)),
                  quote(ifelse(DEAD > 0, WT * 2, 1)), quote(ifelse(DEAD > 0, WT, 1, 2)), quote(pmax(DEAD > 0, WT, 1)))) {
    expect_null(read(quote(ifelse(DEAD > 0, DEAD, 1)), ew)$event, info = paste(deparse(ew), collapse = ""))
  }
  expect_null(read(quote(ifelse(DEAD > 0, DEAD * WT, 1)), quote(ifelse(DEAD > 0, WT, 1)))$event)
})

# The tests above are cheap and run everywhere, CRAN included. The rest of this file is among the slowest in a
# CRAN-mode check, so it runs only with NOT_CRAN=true, as on CI and in devtools::test(), to keep
# R CMD check --as-cran under CRAN's 10-minute budget.
testthat::skip_on_cran()

test_that("hz migrates phases, fixed sets and log-scale starting values from PROC HAZARD", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hz_migrate(three_phase)
  env <- hz_choices(out$job)
  expect_identical(names(env$phases), c("early", "constant", "late"))
  expect_identical(env$phases$early$type, "cdf")
  expect_identical(env$phases$late$type, "g3")
  expect_identical(env$phases$early$fixed, "m")
  expect_identical(env$phases$late$fixed, c("tau", "gamma", "alpha"))
  expect_equal(env$phases$early$m, 0)
  expect_equal(env$phases$late$eta, 2.5)
  # log() on exactly the log_mu, log_t_half and log_tau positions.
  expect_equal(env$theta0, c(log(0.05), log(0.25), 1.2, 0, log(0.002), log(1e-4), log(1), 1, 1, 2.5))
  expect_identical(length(env$theta0), length(TemporalHazard::hzr_theta_names(env$phases)))
  expect_identical(env$DATASET, "built")
  expect_identical(env$TIME, "iv_dead")
  expect_identical(env$EVENT, "dead")
  expect_identical(env$START, "iv_start")
  # A held value reads as held, not as a starting value that happens to be 1.
  expect_true("  log(1),  # late.log_tau, fixed" %in% out$job)
  expect_true("  1.2,  # early.nu" %in% out$job)
})

test_that("hz writes theta0 that the template's fill_fixed() leaves unchanged", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hz_migrate(three_phase)
  env <- hz_choices(out$job)
  # The job refills theta0's fixed positions from phases (#666), so the two
  # must already agree, or the held value the job reports is not the SAS one.
  first <- grep("^fill_fixed <- function", out$job)
  last <- grep("^[.]filled <- fill_fixed", out$job) - 1L
  eval(parse(text = out$job[seq.int(first, last)]), env)
  filled <- env$fill_fixed(env$theta0, env$phases)
  expect_equal(filled$theta, env$theta0)
  expect_equal(filled$held$held_at, filled$held$theta0_had)
})

test_that("hz leaves EDIT markers only for what the SAS cannot say", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hz_migrate(three_phase)
  edits <- grep("EDIT:", out$job, value = TRUE)
  expect_false(any(grepl("phases and the fixed set", edits)))
  expect_false(any(grepl("time and event for the rows", edits)))
  expect_false(any(grepl("the dataset this job reads, by the name", edits)))
  expect_false(any(grepl("delete Shape A above", edits)))
  expect_false(any(grepl("choosing ONE of the two shapes", edits)))
  expect_false(any(grepl("your time and status variables", edits)))
  # PARMS gives PROC HAZARD's starting values; whether they are the converged
  # estimates is in the listing, not the program.
  expect_true(any(grepl("converged estimates in the SAS listing", edits)))
  # EXPECTED is optional since #666, and the converter leaves it NULL rather
  # than reconcile counts on the author's behalf.
  expect_true("EXPECTED <- NULL" %in% out$job)
  expect_true(any(grepl("name the SAS job this replaces", out$job)))
  # Every R chunk in the migrated job still parses.
  starts <- grep("^```\\{r", out$job)
  for (s in starts) {
    end <- s + match("```", out$job[-seq_len(s)])
    expect_no_error(parse(text = out$job[seq.int(s + 1L, end - 1L)]))
  }
})

test_that("hz reports PROC HAZARD lines as translated and optimizer options as ignored", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hz_migrate(three_phase)
  translated <- hz_report_section(out$report, "Translated")
  ignored <- hz_report_section(out$report, "Ignored")
  expect_true(any(grepl("^- line=3;", translated)))
  expect_true(any(grepl("^- line=7;", translated)))
  expect_true(any(grepl("QUASINEWTON", ignored)))
  expect_true(any(grepl("CONDITION", ignored)))
  expect_true(any(grepl("^- line=1;", ignored)))
  expect_identical(hz_report_section(out$report, "Unresolved"), c("", "None recorded.", ""))
})

test_that("hz carries a fixed eta into phases when alpha is fixed at 1", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hz_migrate(c(
    "proc hazard data=built;",
    "     time iv_dead; event dead;",
    "     parms mue=0.05 thalf=0.25 nu=1 fixnu m=1",
    "           mul=0.0001 tau=1 fixtau gamma=1.5 alpha=1 fixalpha eta=1.24 fixeta;",
    "run;"
  ))
  env <- hz_choices(out$job)
  expect_identical(names(env$phases), c("early", "late"))
  expect_identical(env$phases$early$fixed, "nu")
  expect_identical(env$phases$late$fixed, c("tau", "alpha", "eta"))
  expect_equal(env$phases$late$eta, 1.24)
  expect_equal(env$theta0, c(log(0.05), log(0.25), 1, 1, log(1e-4), log(1), 1.5, 1, 1.24))
  expect_null(env$START)
})

test_that("hz migrates a single constant phase", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hz_migrate(c("proc hazard data=built;", " time iv_dead; event dead;", " parms muc=0.002;", "run;"))
  env <- hz_choices(out$job)
  expect_identical(names(env$phases), "constant")
  expect_equal(env$theta0, log(0.002))
})

test_that("hz refuses the response of an ICENSOR job and still migrates its model", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hz_migrate(c(
    "proc hazard data=built;",
    "     time iv_rep; event reop; icensor icflag=ivlo;",
    "     parms mue=0.05 thalf=0.25 nu=1 fixnu m=1",
    "           mul=0.0001 tau=1 fixtau gamma=1 fixgamma alpha=1 fixalpha eta=1.24;",
    "run;"
  ))
  expect_true("# EDIT: time and event for the rows this job analyses." %in% out$job)
  expect_true(any(grepl("EDIT: delete Shape A above", out$job)))
  expect_true(any(grepl("^START  <- NULL$", out$job)))
  expect_identical(names(hz_choices(out$job)$phases), c("early", "late"))
  expect_true(any(grepl("ICENSOR", hz_report_section(out$report, "Unresolved"))))
})

test_that("hz refuses jobs that are not a single covariate-free PROC HAZARD fit", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  jobs <- list(
    covariates = c("proc hazard data=built;", " time iv_dead; event dead;",
                   " parms mue=0.05 thalf=0.25 nu=1 m=1 muc=0.002;", " early age female;", "run;"),
    selection = c("proc hazard data=built;", " time iv_dead; event dead;",
                  " parms mue=0.05 thalf=0.25 nu=1 m=1;", " selection sle=0.1 sls=0.05;", " early age female;", "run;"),
    two_blocks = c("proc hazard data=built;", " time iv_dead; event dead;", " parms muc=0.002;", "run;",
                   "proc hazard data=built;", " time iv_dead; event dead;", " parms muc=0.003;", "run;")
  )
  for (case in names(jobs)) {
    out <- hz_migrate(jobs[[case]], name = paste0("hz.", case, ".sas"))
    expect_true("# EDIT: phases and the fixed set on each." %in% out$job, info = case)
    expect_true("# EDIT: time and event for the rows this job analyses." %in% out$job, info = case)
    expect_true(any(grepl("not migrated", hz_report_section(out$report, "Unresolved"))), info = case)
  }
})

test_that("hz leaves DATASET for review when DATA= names no registered dataset", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hz_migrate(c("proc hazard data=work.avcs;", " time iv_dead; event dead;", " parms muc=0.002;", "run;"))
  expect_true(any(grepl("EDIT: the dataset this job reads, by the name", out$job)))
  expect_identical(names(hz_choices(out$job)$phases), "constant")
})

test_that("hz marks the model for review when the translator could not carry a construct", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  # gamma fixed at 1 with alpha at 1: the translator notes that PROC HAZARD
  # starts its search elsewhere, which a reader of the job should see.
  out <- hz_migrate(c(
    "proc hazard data=built;", " time iv_dead; event dead;",
    " parms mul=0.0001 tau=1 fixtau gamma=1 fixgamma alpha=1 fixalpha eta=1.24;", "run;"
  ))
  expect_true(any(grepl("EDIT: review these SAS constructs", out$job)))
  # The translator's reason goes into the job; the report gets a fixed sentence.
  expect_true(any(grepl("SETG3", out$job)))
  unresolved <- hz_report_section(out$report, "Unresolved")
  expect_true(any(grepl("gamma\\*eta", unresolved)))
  expect_false(any(grepl("SETG3", out$report)))
})

test_that("hz reads a block that opens on the %hazard( line or continues with data =", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  jobs <- list(
    one_line = c("%hazard(proc hazard data=built;", " time iv_dead; event dead;", " parms muc=0.002;", ");"),
    continued = c("proc hazard", "  data = built;", " time iv_dead; event dead;", " parms muc=0.002;", "run;")
  )
  for (case in names(jobs)) {
    out <- hz_migrate(jobs[[case]], name = paste0("hz.", case, ".sas"))
    translated <- hz_report_section(out$report, "Translated")
    expect_true(any(grepl("^- line=3;", translated)), info = case)
    expect_true(any(grepl("parms", translated)), info = case)
    expect_identical(hz_report_section(out$report, "Unresolved"), c("", "None recorded.", ""), info = case)
  }
})

test_that("hz migrates the fit of a job that prints a %hazpred nomogram after it", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  # The digital nomogram a SAS hz job prints from its fit. It once stopped the whole model from
  # migrating, leaving every value at the template's default; the template draws it at HORIZONS.
  nomogram <- c(
    "data dig;",
    "do years=30/365.2425,3/12,6/12,1 to 6 by 1; output; end;",
    "%hazpred(proc hazpred data=dig inhaz=out.hzdead out=dig; time years;);",
    "proc print d; var years _surviv _hazard; run;"
  )
  out <- hz_migrate(c(three_phase, nomogram))
  env <- hz_choices(out$job)
  expect_identical(names(env$phases), c("early", "constant", "late"))
  expect_equal(env$theta0, c(log(0.05), log(0.25), 1.2, 0, log(0.002), log(1e-4), log(1), 1, 1, 2.5))
  ignored <- hz_report_section(out$report, "Ignored")
  expect_true(any(grepl("text=PROC HAZPRED; reason=The nomogram", ignored, fixed = TRUE)))
  expect_false(any(grepl("not migrated", out$report, fixed = TRUE)))
  # HORIZONS stays the author's, with an EDIT: line that gives the SAS grid's times in its own unit.
  model <- hz_region(out$job, "hz-model")
  at <- grep("%hazpred nomogram printed at the times below", model, fixed = TRUE)
  expect_length(at, 1L)
  expect_match(model[[at + 2L]], "30/365.2425, 3/12, 6/12, seq(1, 6, by = 1)", fixed = TRUE)
})

test_that("hz gives a %hazpred grid's prediction times, not its DATA step's loop values", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  # The loop runs over months; the grid predicts at years.
  nomogram <- c(
    "data dig;",
    "do months=1,3,6,12,60; years=months/12; output; end;",
    "%hazpred(proc hazpred data=dig inhaz=out.hzdead out=dig; time years;);"
  )
  model <- hz_region(hz_migrate(c(three_phase, nomogram))$job, "hz-model")
  at <- grep("%hazpred nomogram printed at the times below", model, fixed = TRUE)
  expect_length(at, 1L)
  times <- eval(parse(text = sub("^#[[:space:]]+", "", model[[at + 2L]])))
  expect_equal(times, c(1, 3, 6, 12, 60) / 12)
})

test_that("hz refuses a %repeat job and keeps the translator's quoted step out of the report", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hz_migrate(c(
    "%repeat(in=built, out=events, id=ccfid);",
    "data events; set events; if x = \"SENTINEL_DQ\" then delete; run;",
    "proc hazard data=events;", " time iv_dead; event dead;", " parms muc=0.002; title \"SENTINEL_TITLE\";", "run;"
  ))
  expect_true("# EDIT: phases and the fixed set on each." %in% out$job)
  unresolved <- hz_report_section(out$report, "Unresolved")
  expect_true(any(grepl("repeated", unresolved)))
  # The translator's reason is kept in the job, above the template's own model.
  expect_true(any(grepl("changed after %repeat", out$job, fixed = TRUE)))
  expect_true("# EDIT: phases and the fixed set on each." %in% out$job)
  # A refused job keeps its block lines as evidence.
  expect_true(any(grepl("^- line=4;", unresolved)))
  expect_false(any(grepl("SENTINEL", out$report)))
})

test_that("hz carries WEIGHT into the template's WEIGHT, and writes NULL for a job without one", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  sas <- function(stmt) c("proc hazard data=built;", paste(" time iv_dead; event dead;", stmt), " parms muc=0.002;", "run;")
  # The translator writes WEIGHT folded into weights, ifelse(DEAD > 0, DEAD * WT, 1), or since TemporalHazard#840 as
  # event_weights = ifelse(DEAD > 0, WT, 1), and this test runs whichever form the installed translator writes. The
  # folded form's two variables were once reported by an earlier converter as "time or event could not be read".
  out <- hz_migrate(sas("weight wt;"), name = "hz.weight.sas", edit_built = function(d) {
    d$wt <- 2
    d
  })
  env <- hz_choices(out$job)
  expect_identical(c(env$TIME, env$EVENT, env$WEIGHT), c("iv_dead", "dead", "wt"))
  expect_false("# EDIT: time and event for the rows this job analyses." %in% out$job)
  expect_false(any(grepl("could not be read|WEIGHT", hz_report_section(out$report, "Unresolved"))))
  expect_false(any(grepl("# EDIT: WEIGHT", out$job, fixed = TRUE)))
  # A WEIGHT the data does not hold is carried, and reported, rather than left to stop hz's first fit.
  out <- hz_migrate(sas("weight wt;"), name = "hz.weight.sas")
  expect_identical(hz_choices(out$job)$WEIGHT, "wt")
  expect_true(any(grepl("WEIGHT names wt, which is not a column", hz_report_section(out$report, "Unresolved"))))
  expect_true(any(grepl("# EDIT: WEIGHT names wt", out$job, fixed = TRUE)))
  out <- hz_migrate(sas(""), name = "hz.unweighted.sas")
  env <- hz_choices(out$job)
  expect_true(exists("WEIGHT", envir = env, inherits = FALSE))
  expect_null(env$WEIGHT)
})

test_that("hz refuses RCENSOR, which the template's 0/1 response cannot carry, and says so", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  for (stmt in c("rcensor rc;", "weight wt; rcensor rc;")) {
    out <- hz_migrate(c("proc hazard data=built;", paste(" time iv_dead; event dead;", stmt), " parms muc=0.002;", "run;"),
                      name = paste0("hz.", gsub("[^a-z]", "", stmt), ".sas"))
    expect_true("# EDIT: time and event for the rows this job analyses." %in% out$job, info = stmt)
    unresolved <- hz_report_section(out$report, "Unresolved")
    expect_true(any(grepl("RCENSOR names a count", unresolved)), info = stmt)
    expect_false(any(grepl("could not be read", unresolved)), info = stmt)
  }
})

test_that("a migrated hz job keeps its HTML comments closed", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hz_migrate(three_phase)
  opened <- cumsum(grepl("<!--", out$job, fixed = TRUE)) - cumsum(grepl("-->", out$job, fixed = TRUE))
  expect_true(all(opened %in% c(0L, 1L)))
  expect_identical(opened[[length(opened)]], 0L)
  # No chunk fence falls inside a comment.
  expect_true(all(opened[grepl("^```", out$job)] == 0L))
})

test_that("hz falls back to the scaffold when TemporalHazard cannot translate", {
  local_mocked_bindings(.hz_translator = function() NULL)
  out <- hz_migrate(three_phase)
  expect_true("# EDIT: phases and the fixed set on each." %in% out$job)
  expect_true(any(grepl("TemporalHazard 1.3.1", hz_report_section(out$report, "Unresolved"))))
})

test_that("hz flags a NOCONSERVE fit, which the template's deterministic fit does not reproduce", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hz_migrate(c("proc hazard data=built noconserve;", " time iv_dead; event dead;", " parms muc=0.002;", "run;"))
  expect_true(any(grepl("EDIT: the SAS job fits with list(conserve = FALSE)", out$job, fixed = TRUE)))
  expect_true(any(grepl("NOCONSERVE", hz_report_section(out$report, "Unresolved"))))
  # CONSERVE, the template's own choice, raises nothing.
  out <- hz_migrate(three_phase, name = "hz.conserve.sas")
  expect_false(any(grepl("NOCONSERVE", out$job)))
})

test_that("hz checks EVENT against the data for counts PROC HAZARD would weight by", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  sas <- c("proc hazard data=built;", " time iv_dead; event dead;", " parms muc=0.002;", "run;")
  out <- hz_migrate(sas, edit_built = function(d) {
    d$dead[1] <- 2L
    d
  })
  expect_true(any(grepl("EDIT: EVENT counts more than one event", out$job)))
  expect_true(any(grepl("EVENT counts more than one", hz_report_section(out$report, "Unresolved"))))
  # 0/1 in the data: nothing to flag.
  out <- hz_migrate(sas, name = "hz.binary.sas")
  expect_false(any(grepl("EVENT counts|confirm EVENT", out$job)))
  # Data not read: say it was not checked.
  out <- hz_migrate(sub("built", "work.avcs", sas), name = "hz.unread.sas")
  expect_true(any(grepl("EDIT: confirm EVENT is 0/1", out$job)))
})

test_that("hz refuses a translated fit with no phases", {
  fake <- function(path) {
    list(calls = list(data = quote(x), status = quote(x),
                      fit = quote(fit <- hazard(data = BUILT, time = IV_DEAD, status = .hzr_status, fit = TRUE,
                                                dist = "multiphase", phases = list(), theta = c(1),
                                                weights = ifelse(DEAD > 0, DEAD, 1)))),
         untranslated = data.frame(line = integer(), construct = character(), reason = character()))
  }
  local_mocked_bindings(.hz_translator = function() fake)
  out <- hz_migrate(c("proc hazard data=built;", " time iv_dead; event dead;", "run;"))
  expect_true("# EDIT: phases and the fixed set on each." %in% out$job)
  expect_true(any(grepl("do not map one each", hz_report_section(out$report, "Unresolved"))))
})

test_that("hz withholds DATALINES records from the report and marks the job for review", {
  skip_if_not_installed("TemporalHazard", "1.3.1")
  out <- hz_migrate(c("data extra; input id x; datalines;", "PATIENT_SENTINEL 43", ";", three_phase))
  expect_false(any(grepl("PATIENT_SENTINEL", out$report, fixed = TRUE)))
  expect_true(any(grepl("EDIT: review withheld SAS source", out$job)))
  expect_identical(names(hz_choices(out$job)$phases), c("early", "constant", "late"))
  # A refused job still carries the marker, in a region of its own.
  out <- hz_migrate(c("data extra; input id x; datalines;", "PATIENT_SENTINEL 43", ";", "proc means data=built; run;"))
  expect_false(any(grepl("PATIENT_SENTINEL", out$report, fixed = TRUE)))
  expect_true(any(grepl("EDIT: review withheld SAS source", out$job)))
})
