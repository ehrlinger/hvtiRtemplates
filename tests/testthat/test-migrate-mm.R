# The mm converter reads PROC MIXED into the mm template's model choices. Every
# SAS job here is synthetic and written by the test.

mm_migrate <- function(sas, .local_envir = parent.frame()) {
  root <- migration_study_fixture(.local_envir = .local_envir)  # nolint: object_usage_linter.
  path <- file.path(root, "analyses", "mm.grad.sas")
  writeLines(sas, path)
  job <- suppressMessages(migrate_job(path, "grad", "course", prefix = "mm", root = root))
  list(job = readLines(job, warn = FALSE), report = readLines(sub("[.]qmd$", "-migration.md", job), warn = FALSE))
}

mm_region <- function(lines) {
  first <- match("# MIGRATE-BEGIN: mm-model", trimws(lines))
  last <- match("# MIGRATE-END: mm-model", trimws(lines))
  lines[seq.int(first + 1L, last - 1L)]
}

mm_template_region <- function() mm_region(readLines(template_path("mm"), warn = FALSE))

mm_choices <- function(lines) {
  env <- new.env()
  # The region is the converter's own output, parsed to read the choices back.
  eval(parse(text = mm_region(lines)), env)
  env
}

# The choices whose EDIT: marker is still in the region, by the line each sits on.
mm_held <- function(lines) {
  region <- mm_region(lines)
  names <- sub(" <- .*$", "", grep("^[A-Z_]+ <- ", region, value = TRUE))
  marked <- vapply(names, function(name) {
    at <- grep(paste0("^", name, " <- "), region)[[1L]]
    above <- at - 1L
    while (above >= 1L && startsWith(region[[above]], "#")) above <- above - 1L
    any(grepl("EDIT:", region[seq.int(above + 1L, at)]))
  }, logical(1L))
  names[marked]
}

mm_reasons <- function(report) sub("^.*; reason=", "", grep("; reason=", report, value = TRUE))

mm_data <- c("data mm; set built;", "  in_t = 1/(iv_echo + 1);", "  ln_t = log(iv_echo + 1);",
             "  ln_grad = log(mn_grad);", "run;")

mm_fit <- function(covariance, model = "  model ln_grad = in_t ln_t iv_echo age female / solution;", head = "proc mixed data=mm;") {
  c(head, "  class ccfid;", model, covariance, "run;")
}

test_that("a fit that names its time in REPEATED gets no confirm marker on TIME", {
  out <- mm_migrate(c("* A synthetic mm job;", mm_data, mm_fit("  repeated iv_echo / type=ar(1) sub=ccfid;")))
  expect_identical(mm_choices(out$job)$TIME, "iv_echo")
  expect_false(any(c("TIME", "TIME_TERMS", "PREDICTORS") %in% mm_held(out$job)))
  expect_false(any(grepl("needs confirming", out$report, fixed = TRUE)))
})

# The tests above are cheap and run everywhere, CRAN included. The rest of this file is among the slowest in a
# CRAN-mode check, so it runs only with NOT_CRAN=true, as on CI and in devtools::test(), to keep
# R CMD check --as-cran under CRAN's 10-minute budget.
testthat::skip_on_cran()

test_that("a REPEATED type=cs job fills the subject, the logged response, the time terms and the structure", {
  out <- mm_migrate(c("* A synthetic mm job;", mm_data, mm_fit("  repeated / type=cs sub=ccfid;")))
  env <- mm_choices(out$job)
  expect_identical(env$ID, "ccfid")
  expect_identical(env$OUTCOME, "mn_grad")
  expect_identical(env$RESPONSE_SCALE, "log")
  expect_identical(env$TIME, "iv_echo")
  expect_identical(env$TIME_TERMS, c("I(1/(iv_echo + 1))", "log(iv_echo + 1)", "iv_echo"))
  expect_identical(env$PREDICTORS, c("age", "female"))
  expect_identical(env$STRUCTURE, "cs")
  expect_null(env$VISIT)
  expect_null(env$SLOPE)
  expect_identical(env$METHOD, "REML")
  expect_null(env$IMPUTATION)
  # What the SAS does not state stays for the author. TIME, and the terms and covariates read from it, are
  # filled and marked for the author to confirm: the fit names no AR(1) or UN REPEATED effect and no slope,
  # so only the MODEL effect ties TIME to the fit.
  expect_setequal(mm_held(out$job), c("KEY", "PREDICT_AT", "PREDICT_TIMES", "TIME", "TIME_TERMS", "PREDICTORS"))
  for (name in c("TIME", "TIME_TERMS", "PREDICTORS")) {
    expect_true(any(startsWith(mm_region(out$job), paste0("# EDIT: confirm ", name, " follows from TIME"))), info = name)
    expect_true(any(grepl(paste0(name, " was migrated and needs confirming"), out$report, fixed = TRUE)), info = name)
  }
})

test_that("a covariate entered raw and transformed is filled as TIME only behind a confirm marker", {
  # lbsa = log(bsa) reads like a time transform, and bsa is a MODEL effect; the fit names no time.
  out <- mm_migrate(c("* A synthetic mm job;", "data mm; set built;", "  lbsa = log(bsa);", "  ln_grad = log(mn_grad);", "run;",
                      mm_fit("  repeated / type=cs sub=ccfid;", model = "  model ln_grad = bsa lbsa iv_echo;")))
  expect_identical(mm_choices(out$job)$TIME, "bsa")
  # If bsa is a covariate, the terms and the covariates are wrong too, so all three carry the marker.
  expect_identical(mm_choices(out$job)$TIME_TERMS, c("bsa", "log(bsa)"))
  expect_identical(mm_choices(out$job)$PREDICTORS, "iv_echo")
  expect_true(all(c("TIME", "TIME_TERMS", "PREDICTORS") %in% mm_held(out$job)))
})

test_that("the time terms are formulas the template can fit", {
  out <- mm_migrate(c("* A synthetic mm job;", mm_data, mm_fit("  repeated / type=cs sub=ccfid;")))
  env <- mm_choices(out$job)
  d <- data.frame(iv_echo = c(0, 1, 2, 3), mn_grad = c(10, 12, 15, 11), age = 50:53, female = c(0, 1, 0, 1))
  frame <- stats::model.frame(stats::reformulate(c(env$TIME_TERMS, env$PREDICTORS), response = "mn_grad"), d)
  expect_equal(frame[["I(1/(iv_echo + 1))"]], 1 / (d$iv_echo + 1), ignore_attr = TRUE)
  expect_equal(frame[["log(iv_echo + 1)"]], log(d$iv_echo + 1))
})

test_that("a random intercept and slope fitted beside type=cs gives both structures, the slope on its time term", {
  out <- mm_migrate(c("* A synthetic mm job;", mm_data,
                      mm_fit("  random int in_t / subject=ccfid;"),
                      mm_fit("  repeated / type=cs sub=ccfid;")))
  env <- mm_choices(out$job)
  expect_identical(env$STRUCTURE, c("slope", "cs"))
  expect_identical(env$SLOPE, "I(1/(iv_echo + 1))")
  expect_identical(env$TIME_TERMS, c("I(1/(iv_echo + 1))", "log(iv_echo + 1)", "iv_echo"))
})

test_that("AR(1) on TIME leaves VISIT NULL, and on another column holds it", {
  out <- mm_migrate(c("* A synthetic mm job;", mm_data, mm_fit("  repeated iv_echo / type=ar(1) sub=ccfid;")))
  env <- mm_choices(out$job)
  expect_identical(env$STRUCTURE, "ar1")
  expect_null(env$VISIT)
  expect_false("VISIT" %in% mm_held(out$job))
  out <- mm_migrate(c("* A synthetic mm job;", mm_data, mm_fit("  repeated visit / type=un sub=ccfid;")))
  expect_identical(mm_choices(out$job)$STRUCTURE, "un")
  expect_true("VISIT" %in% mm_held(out$job))
  expect_true(any(grepl("VISIT was not migrated", mm_reasons(out$report), fixed = TRUE)))
})

test_that("a structure, method or time form the template does not offer keeps that choice for review", {
  out <- mm_migrate(c("* A synthetic mm job;", mm_data, mm_fit("  repeated / type=sp(pow)(iv_echo) sub=ccfid;")))
  expect_true("STRUCTURE" %in% mm_held(out$job))
  expect_identical(mm_choices(out$job)$TIME, "iv_echo")
  out <- mm_migrate(c("* A synthetic mm job;", mm_data,
                      mm_fit("  repeated / type=cs sub=ccfid;", head = "proc mixed data=mm method=mivque0;")))
  expect_true("METHOD" %in% mm_held(out$job))
  out <- mm_migrate(c("* A synthetic mm job;", mm_data,
                      mm_fit("  repeated / type=cs sub=ccfid;", head = "proc mixed data=mm method=ml;")))
  expect_identical(mm_choices(out$job)$METHOD, "ML")
  untold <- list(
    exp = c("data mm; set built;", "  in_t = exp(-iv_echo);", "  ln_grad = log(mn_grad);", "run;"),
    two_columns = c("data mm; set built;", "  in_t = 1/(iv_echo + 1);", "  ln_t = log(iv_op + 1);",
                    "  ln_grad = log(mn_grad);", "run;"),
    none = c("data mm; set built;", "  in_t = iv_echo;", "  ln_t = iv_echo;", "  ln_grad = log(mn_grad);", "run;")
  )
  for (name in names(untold)) {
    out <- mm_migrate(c("* A synthetic mm job;", untold[[name]], mm_fit("  repeated / type=cs sub=ccfid;")))
    expect_true(all(c("TIME", "TIME_TERMS", "PREDICTORS") %in% mm_held(out$job)), info = name)
    expect_identical(mm_choices(out$job)$STRUCTURE, "cs", info = name)
  }
  # A MODEL of plain columns states no time term, so none of them can be called time.
  out <- mm_migrate(c("* A synthetic mm job;",
                      mm_fit("  repeated / type=cs sub=ccfid;", model = "  model mn_grad = iv_echo age female;")))
  expect_true(all(c("TIME", "TIME_TERMS", "PREDICTORS") %in% mm_held(out$job)))
  expect_true(any(grepl("no MODEL effect is a time transform", mm_reasons(out$report), fixed = TRUE)))
})

test_that("a time effect in CLASS, a nested or crossed subject and GROUP= are held, not read as exact", {
  out <- mm_migrate(c("* A synthetic mm job;", mm_data, "proc mixed data=mm;", "  class ccfid iv_echo;",
                      "  model ln_grad = in_t iv_echo age;", "  repeated iv_echo / type=un sub=ccfid;", "run;"))
  expect_true(all(c("TIME", "TIME_TERMS", "PREDICTORS") %in% mm_held(out$job)))
  expect_true(any(grepl("a time effect is in a CLASS statement", mm_reasons(out$report), fixed = TRUE)))
  # The REPEATED effect must be in CLASS in SAS, so TIME's column there alone holds nothing.
  out <- mm_migrate(c("* A synthetic mm job;", mm_data, "proc mixed data=mm;", "  class ccfid iv_echo;",
                      "  model ln_grad = in_t ln_t age;", "  repeated iv_echo / type=ar(1) sub=ccfid;", "run;"))
  expect_identical(mm_choices(out$job)$TIME, "iv_echo")
  for (subject in c("ccfid(center)", "ccfid*trt")) {
    out <- mm_migrate(c("* A synthetic mm job;", mm_data, mm_fit(paste0("  repeated / type=cs sub=", subject, ";"))))
    expect_true(all(c("ID", "STRUCTURE") %in% mm_held(out$job)), info = subject)
  }
  out <- mm_migrate(c("* A synthetic mm job;", mm_data, mm_fit("  repeated / type=cs sub=ccfid group=female;")))
  expect_true("STRUCTURE" %in% mm_held(out$job))
  expect_identical(mm_choices(out$job)$ID, "ccfid")
})

test_that("MODEL options the template does not translate get a report row", {
  out <- mm_migrate(c("* A synthetic mm job;", mm_data,
                      mm_fit("  repeated / type=cs sub=ccfid;",
                             model = "  model ln_grad = in_t ln_t iv_echo age / solution ddfm = kr cl;")))
  expect_true(any(grepl("The MODEL options DDFM=KR were not translated", out$report, fixed = TRUE)))
  out <- mm_migrate(c("* A synthetic mm job;", mm_data, mm_fit("  repeated / type=cs sub=ccfid;")))
  expect_false(any(grepl("MODEL options", out$report, fixed = TRUE)))
})

test_that("a fit the template does not make, or cannot see, migrates nothing", {
  refused <- list(
    imputed = c(mm_data, "proc mixed data=mm;", "  by _imputation_;", "  class ccfid;",
                "  model ln_grad = in_t age;", "  repeated / type=cs sub=ccfid;", "run;"),
    no_covariance = c(mm_data, mm_fit(NULL)),
    example_step = c(mm_data, mm_fit("  repeated / type=cs sub=ccfid;", model = "  model mn_grad = in_t age;"),
                     mm_fit("  repeated / type=cs sub=ccfid;")),
    macro = c("%include 'echo.sas';", mm_data, mm_fit("  repeated / type=cs sub=ccfid;")),
    none = c("proc means data=built;", "  var mn_grad;", "run;")
  )
  template <- mm_template_region()
  for (name in names(refused)) {
    out <- mm_migrate(c("* A synthetic mm job;", refused[[name]]))
    expect_identical(mm_region(out$job), template, info = name)
    expect_true(any(grepl("so the model choices keep the template's values", mm_reasons(out$report), fixed = TRUE)),
                info = name)
  }
})

test_that("a METHOD= or TYPE= given through a macro variable is held, not read as SAS's default", {
  out <- mm_migrate(c("* A synthetic mm job;", mm_data,
                      mm_fit("  repeated / type=cs sub=ccfid;", head = "proc mixed data=mm method=&meth;")))
  expect_true("METHOD" %in% mm_held(out$job))
  for (covariance in c("  random int / subject=ccfid type=&cov;", "  random int iv_echo / subject=ccfid type=&cov;",
                       "  repeated / type=&cov sub=ccfid;")) {
    out <- mm_migrate(c("* A synthetic mm job;", mm_data, mm_fit(covariance)))
    expect_true("STRUCTURE" %in% mm_held(out$job), info = covariance)
  }
})

test_that("a CLASS list the converter cannot read, or a conditioned time transform, holds the time terms", {
  for (class in c("  class ccfid &cls;", "  class _all_;", "  class ccfid _numeric_;")) {
    out <- mm_migrate(c("* A synthetic mm job;", mm_data, "proc mixed data=mm;", class,
                        "  model ln_grad = in_t ln_t iv_echo age;", "  repeated / type=cs sub=ccfid;", "run;"))
    expect_true(all(c("TIME", "TIME_TERMS", "PREDICTORS") %in% mm_held(out$job)), info = class)
  }
  conditioned <- list(
    do_block = c("data mm; set built;", "  if iv_echo > 0 then do;", "    in_t = 1/(iv_echo + 1);", "  end;",
                 "  ln_t = log(iv_echo + 1);", "run;"),
    uncalled_macro = c("%macro prep;", "data mm; set built;", "  in_t = 1/(iv_echo + 1);", "  ln_t = log(iv_echo + 1);",
                       "run;", "%mend;")
  )
  for (name in names(conditioned)) {
    out <- mm_migrate(c("* A synthetic mm job;", conditioned[[name]],
                        mm_fit("  repeated / type=cs sub=ccfid;", model = "  model mn_grad = in_t ln_t iv_echo age;")))
    expect_true(all(c("TIME", "TIME_TERMS", "PREDICTORS") %in% mm_held(out$job)), info = name)
  }
})

test_that("MODEL options through a macro variable, or paired fits on different datasets, migrate nothing", {
  refused <- list(
    macro_options = c(mm_data, mm_fit("  repeated / type=cs sub=ccfid;",
                                      model = "  model ln_grad = in_t ln_t iv_echo age / &opts;")),
    two_cohorts = c(mm_data, mm_fit("  repeated / type=cs sub=ccfid;", head = "proc mixed data=males;"),
                    mm_fit("  random int / subject=ccfid;", head = "proc mixed data=females;"))
  )
  template <- mm_template_region()
  for (name in names(refused)) {
    out <- mm_migrate(c("* A synthetic mm job;", refused[[name]]))
    expect_identical(mm_region(out$job), template, info = name)
  }
})

test_that("a macro variable among the PROC MIXED, REPEATED or RANDOM options holds what it may set", {
  out <- mm_migrate(c("* A synthetic mm job;", mm_data,
                      mm_fit("  repeated / type=cs sub=ccfid;", head = "proc mixed data=mm &procopts;")))
  expect_true("METHOD" %in% mm_held(out$job))
  for (covariance in c("  repeated / type=cs sub=ccfid &covopts;", "  random int / subject=ccfid &covopts;")) {
    out <- mm_migrate(c("* A synthetic mm job;", mm_data, mm_fit(covariance)))
    expect_true("STRUCTURE" %in% mm_held(out$job), info = covariance)
  }
  # Paired fits of one dataset under different WHERE= options are fits to different cohorts.
  out <- mm_migrate(c("* A synthetic mm job;", mm_data,
                      mm_fit("  repeated / type=cs sub=ccfid;", head = "proc mixed data=mm(where=(female = 1));"),
                      mm_fit("  random int / subject=ccfid;", head = "proc mixed data=mm(where=(female = 0));")))
  expect_identical(mm_region(out$job), mm_template_region())
})

test_that("TIME comes from the fit's time, not from any column a transform reads", {
  # A covariate's transform is not time: the REPEATED effect names iv_echo.
  bsa <- c("data mm; set built;", "  lbsa = log(bsa);", "  ln_grad = log(mn_grad);", "run;")
  out <- mm_migrate(c("* A synthetic mm job;", bsa, "proc mixed data=mm;", "  class ccfid iv_echo;",
                      "  model ln_grad = lbsa age;", "  repeated iv_echo / type=ar(1) sub=ccfid;", "run;"))
  expect_true(all(c("TIME", "TIME_TERMS", "PREDICTORS") %in% mm_held(out$job)))
  # With no time effect named by the fit, the time column must itself be a MODEL effect.
  out <- mm_migrate(c("* A synthetic mm job;", bsa, mm_fit("  repeated / type=cs sub=ccfid;",
                                                           model = "  model ln_grad = lbsa age;")))
  expect_true(all(c("TIME", "TIME_TERMS", "PREDICTORS") %in% mm_held(out$job)))
})

test_that("GRP=, a RANDOM effect in CLASS, PARMS HOLD= and NOBOUND hold STRUCTURE", {
  held <- list(
    grp = mm_fit("  repeated / type=cs sub=ccfid grp=female;"),
    class_slope = c("proc mixed data=mm;", "  class ccfid iv_echo;", "  model ln_grad = in_t ln_t iv_echo age;",
                    "  random int iv_echo / subject=ccfid;", "run;"),
    parms_hold = c("proc mixed data=mm;", "  class ccfid;", "  model ln_grad = in_t ln_t iv_echo age;",
                   "  repeated / type=cs sub=ccfid;", "  parms (1) (2) / hold=1;", "run;"),
    nobound = mm_fit("  repeated / type=cs sub=ccfid;", head = "proc mixed data=mm nobound;")
  )
  for (name in names(held)) {
    out <- mm_migrate(c("* A synthetic mm job;", mm_data, held[[name]]))
    expect_true("STRUCTURE" %in% mm_held(out$job), info = name)
  }
  out <- mm_migrate(c("* A synthetic mm job;", mm_data,
                      mm_fit("  repeated / type=cs sub=ccfid;", head = "proc mixed data=mm empirical;")))
  expect_true(any(grepl("EMPIRICAL", mm_reasons(out$report), fixed = TRUE)))
})

test_that("paired fits that differ by a statement or have a DATA step between them migrate nothing", {
  refused <- list(
    where = c(mm_data, "proc mixed data=mm;", "  class ccfid;", "  model ln_grad = in_t ln_t iv_echo age;",
              "  where female = 1;", "  repeated / type=cs sub=ccfid;", "run;",
              mm_fit("  random int / subject=ccfid;", model = "  model ln_grad = in_t ln_t iv_echo age;")),
    data_between = c(mm_data, mm_fit("  repeated / type=cs sub=ccfid;"), "data mm; set mm;", "  if age > 60;", "run;",
                     mm_fit("  random int / subject=ccfid;")),
    macro_statement = c(mm_data, mm_fit(c("  repeated / type=cs sub=ccfid;", "  &extra;")))
  )
  for (name in names(refused)) {
    out <- mm_migrate(c("* A synthetic mm job;", refused[[name]]))
    expect_identical(mm_region(out$job), mm_template_region(), info = name)
  }
})

test_that("a SUBJECT= not in CLASS holds ID, since SAS then reads subjects by row order", {
  out <- mm_migrate(c("* A synthetic mm job;", mm_data, "proc mixed data=mm;", "  model ln_grad = in_t ln_t iv_echo age;",
                      "  repeated / type=cs sub=ccfid;", "run;"))
  expect_true("ID" %in% mm_held(out$job))
})

test_that("each refusal and hold the design lists is exercised", {
  refused <- list(
    noint = mm_fit("  repeated / type=cs sub=ccfid;", model = "  model ln_grad = in_t ln_t iv_echo / noint;"),
    weight = c("proc mixed data=mm;", "  class ccfid;", "  model ln_grad = in_t ln_t iv_echo;", "  weight w;",
               "  repeated / type=cs sub=ccfid;", "run;"),
    freq = c("proc mixed data=mm;", "  class ccfid;", "  model ln_grad = in_t ln_t iv_echo;", "  freq f;",
             "  repeated / type=cs sub=ccfid;", "run;"),
    by_group = c("proc mixed data=mm;", "  by female;", "  class ccfid;", "  model ln_grad = in_t ln_t iv_echo;",
                 "  repeated / type=cs sub=ccfid;", "run;"),
    two_models = c("proc mixed data=mm;", "  class ccfid;", "  model ln_grad = in_t;", "  model ln_grad = ln_t;",
                   "  repeated / type=cs sub=ccfid;", "run;"),
    dormant = c("%macro fit;", mm_fit("  repeated / type=cs sub=ccfid;"), "%mend;")
  )
  for (name in names(refused)) {
    out <- mm_migrate(c("* A synthetic mm job;", mm_data, refused[[name]]))
    expect_identical(mm_region(out$job), mm_template_region(), info = name)
  }
  structure_held <- c(local = "  repeated / type=cs sub=ccfid local;",
                      two = "  repeated / type=cs sub=ccfid;\n  random int / subject=ccfid;",
                      no_type = "  repeated / sub=ccfid;", random_un = "  random int / subject=ccfid type=un;",
                      ar1_no_effect = "  repeated / type=ar(1) sub=ccfid;", un_no_effect = "  repeated / type=un sub=ccfid;")
  for (name in names(structure_held)) {
    out <- mm_migrate(c("* A synthetic mm job;", mm_data, mm_fit(strsplit(structure_held[[name]], "\n")[[1L]])))
    expect_true("STRUCTURE" %in% mm_held(out$job), info = name)
  }
  # A covariate in CLASS or derived holds PREDICTORS; a derived subject holds ID; a derived time holds TIME.
  out <- mm_migrate(c("* A synthetic mm job;", mm_data, "proc mixed data=mm;", "  class ccfid female;",
                      "  model ln_grad = in_t ln_t iv_echo female;", "  repeated / type=cs sub=ccfid;", "run;"))
  expect_true("PREDICTORS" %in% mm_held(out$job))
  expect_identical(mm_choices(out$job)$TIME, "iv_echo")
  out <- mm_migrate(c("* A synthetic mm job;", "data mm; set built;", "  in_t = 1/(iv_echo + 1);",
                      "  ln_grad = log(mn_grad);", "  old = age > 60;", "run;",
                      mm_fit("  repeated / type=cs sub=ccfid;", model = "  model ln_grad = in_t iv_echo old;")))
  expect_true("PREDICTORS" %in% mm_held(out$job))
  out <- mm_migrate(c("* A synthetic mm job;", "data mm; set built;", "  pid = ccfid;", "  in_t = 1/(iv_echo + 1);",
                      "run;", "proc mixed data=mm;", "  class pid;", "  model mn_grad = in_t iv_echo;",
                      "  repeated / type=cs sub=pid;", "run;"))
  expect_true("ID" %in% mm_held(out$job))
  out <- mm_migrate(c("* A synthetic mm job;", "data mm; set built;", "  t = iv_echo / 12;", "  in_t = 1/(t + 1);",
                      "run;", mm_fit("  repeated / type=cs sub=ccfid;", model = "  model mn_grad = in_t t;")))
  expect_true(all(c("TIME", "TIME_TERMS") %in% mm_held(out$job)))
})

test_that("METHOD reads only the PROC MIXED options, and any macro variable among them holds it", {
  out <- mm_migrate(c("* A synthetic mm job;", mm_data,
                      mm_fit("  repeated / type=cs sub=ccfid;", head = "proc mixed data=mm(where=(note = 'method=ml'));")))
  expect_identical(mm_choices(out$job)$METHOD, "REML")
  out <- mm_migrate(c("* A synthetic mm job;", mm_data,
                      mm_fit("  repeated / type=cs sub=ccfid;", head = "proc mixed data=mm method=reml &procopts;")))
  expect_true("METHOD" %in% mm_held(out$job))
})

test_that("a macro variable in a SUBJECT= or a RANDOM effect holds ID and STRUCTURE", {
  out <- mm_migrate(c("* A synthetic mm job;", "%let suffix = u;", mm_data,
                      mm_fit("  repeated / type=cs subject=ccfid&suffix.;")))
  expect_true(all(c("ID", "STRUCTURE") %in% mm_held(out$job)))
  out <- mm_migrate(c("* A synthetic mm job;", mm_data, mm_fit("  random int &slope / subject=ccfid;")))
  expect_true("STRUCTURE" %in% mm_held(out$job))
})

test_that("paired fits whose quoted values differ only in case migrate nothing", {
  for (pair in list(c("proc mixed data=mm(where=(arm = 'A'));", "proc mixed data=mm(where=(arm = 'a'));"))) {
    out <- mm_migrate(c("* A synthetic mm job;", mm_data, mm_fit("  repeated / type=cs sub=ccfid;", head = pair[[1L]]),
                        mm_fit("  random int / subject=ccfid;", head = pair[[2L]])))
    expect_identical(mm_region(out$job), mm_template_region())
  }
  out <- mm_migrate(c("* A synthetic mm job;", mm_data,
                      mm_fit(c("  where arm = 'A';", "  repeated / type=cs sub=ccfid;")),
                      mm_fit(c("  where arm = 'a';", "  random int / subject=ccfid;"))))
  expect_identical(mm_region(out$job), mm_template_region())
})

test_that("time transforms count only from the fitted dataset's lineage and before any OUTPUT", {
  held <- list(
    scratch = c("data mm; set built;", "  ln_grad = log(mn_grad);", "run;", "data scratch; set built;",
                "  in_t = 1/(iv_echo + 1);", "  ln_t = log(iv_echo + 1);", "run;"),
    output_before = c("data mm; set built;", "  ln_grad = log(mn_grad);", "  output;", "  in_t = 1/(iv_echo + 1);",
                      "  ln_t = log(iv_echo + 1);", "run;")
  )
  for (name in names(held)) {
    out <- mm_migrate(c("* A synthetic mm job;", held[[name]], mm_fit("  repeated / type=cs sub=ccfid;")))
    expect_true(all(c("TIME", "TIME_TERMS", "PREDICTORS") %in% mm_held(out$job)), info = name)
  }
})

test_that("any PARMS statement or NOPROFILE holds STRUCTURE", {
  for (fit in list(mm_fit(c("  repeated / type=cs sub=ccfid;", "  parms (0.2) (1) / eqcons=1;")),
                   mm_fit(c("  repeated / type=cs sub=ccfid;", "  parms (0.2) (1);")),
                   mm_fit(c("  repeated / type=cs sub=ccfid;", "  parms (0.2) (1) / hold=1;"),
                          head = "proc mixed data=mm noprofile;"),
                   mm_fit("  repeated / type=cs sub=ccfid;", head = "proc mixed data=mm noprofile;"))) {
    out <- mm_migrate(c("* A synthetic mm job;", mm_data, fit))
    expect_true("STRUCTURE" %in% mm_held(out$job), info = paste(fit, collapse = " "))
  }
})

test_that("held-choice and option reasons carry no quoted SAS values", {
  out <- mm_migrate(c("* A synthetic mm job;", mm_data,
                      mm_fit("  repeated / type=cs sub=ccfid;",
                             model = "  model ln_grad = in_t ln_t iv_echo age / outp=work.'patient_123456'n;")))
  expect_false(any(grepl("patient_123456", out$report, ignore.case = TRUE)))
  out <- mm_migrate(c("* A synthetic mm job;", mm_data, "proc mixed data=mm;", "  class ccfid 'visit99'n;",
                      "  model ln_grad = in_t ln_t iv_echo age;", "  repeated 'visit99'n / type=ar(1) sub=ccfid;", "run;"))
  expect_false(any(grepl("visit99", out$report, ignore.case = TRUE)))
})

test_that("an unread TYPE= reaches the report masked", {
  out <- mm_migrate(c("* A synthetic mm job;", mm_data, mm_fit("  repeated / type=sp(pow)('visit_secret'n) sub=ccfid;")))
  expect_true("STRUCTURE" %in% mm_held(out$job))
  expect_false(any(grepl("visit_secret", out$report, ignore.case = TRUE)))
})
