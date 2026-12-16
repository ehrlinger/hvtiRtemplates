# The mi converter reads one PROC MI step into the mi job's choices.
# Every SAS job here is synthetic and written by the test.

mi_migrate <- function(sas, .local_envir = parent.frame()) {
  # age and bmi carry missing values; the other columns are complete.
  root <- migration_study_fixture(.local_envir = .local_envir, edit_built = function(d) {  # nolint: object_usage_linter.
    d$age[c(2L, 5L)] <- NA
    d$bmi[3L] <- NA
    d
  })
  path <- file.path(root, "datasets", "mult_imput.sas")
  writeLines(sas, path)
  job <- suppressMessages(migrate_job(path, "study", "imputation", prefix = "mi", root = root))
  list(job = readLines(job, warn = FALSE), report = readLines(sub("[.]qmd$", "-migration.md", job), warn = FALSE))
}

mi_region <- function(lines, name) {
  first <- match(paste0("# MIGRATE-BEGIN: ", name), trimws(lines))
  last <- match(paste0("# MIGRATE-END: ", name), trimws(lines))
  lines[seq.int(first + 1L, last - 1L)]
}

mi_values <- function(out) {
  env <- new.env(parent = baseenv())
  for (name in c("mi-data", "mi-impute", "mi-predictors", "mi-method")) eval(parse(text = mi_region(out$job, name)), env)
  env
}

mi_section <- function(report, title) {
  at <- match(paste0("## ", title), report)
  end <- at + match(TRUE, startsWith(report[-seq_len(at)], "## "))
  report[seq.int(at + 1L, end - 1L)]
}

mi_marked <- function(out, region, variable) {
  lines <- mi_region(out$job, region)
  group <- cumsum(!nzchar(trimws(lines)))
  hit <- unique(group[grepl(paste0("^", variable, "[[:space:]]*<-"), lines)])
  any(grepl("EDIT:", lines[group == hit], fixed = TRUE))
}

mult_imput <- function(..., options = "data=&in_im seed=6211 out=&out_im nimpute=&numimput") {
  c("* A synthetic imputation job;",
    "%macro mult_imput(in_im=built, out_im=built, numimput=5);",
    paste0("  PROC MI ", options, ";"),
    ...,
    "  run;",
    "%mend mult_imput;")
}

fcs_job <- function(...) {
  mult_imput("    class female hx_chf;", "    fcs nbiter=200 logistic(/descending) reg(/details);",
             "    var age female bmi hx_chf iv_opyrs;", ...)
}

test_that("a job with no PROC MI step is refused", {
  root <- migration_study_fixture()
  path <- file.path(root, "datasets", "mult_imput.sas")
  writeLines(c("data built; set built;", "run;"), path)
  expect_error(suppressMessages(migrate_job(path, "study", "imputation", prefix = "mi", root = root)),
               "requires a PROC MI step")
})

# The tests above are cheap and run everywhere, CRAN included. The rest of this file is among the slowest in a
# CRAN-mode check, so it runs only with NOT_CRAN=true, as on CI and in devtools::test(), to keep
# R CMD check --as-cran under CRAN's 10-minute budget.
testthat::skip_on_cran()

test_that("an FCS step in %mult_imput fills the data, the columns and the method", {
  out <- mi_migrate(fcs_job())
  env <- mi_values(out)
  expect_identical(env$DATASET, "built")
  expect_identical(env$IMPUTE, c("age", "bmi"))
  expect_identical(env$PREDICTORS, c("female", "hx_chf", "iv_opyrs"))
  expect_identical(env$METHOD, "mice")
  expect_identical(env$M, 5L)
  expect_identical(env$MAXIT, 200L)
  expect_identical(env$SEED, 6211)
  expect_null(env$GROUP_BY)
  # Values from the macro's defaults, and MAXIT, keep a marker; METHOD and SEED do not.
  expect_true(mi_marked(out, "mi-data", "DATASET"))
  expect_true(mi_marked(out, "mi-method", "M"))
  expect_true(mi_marked(out, "mi-method", "MAXIT"))
  expect_false(mi_marked(out, "mi-method", "METHOD"))
  expect_false(mi_marked(out, "mi-method", "SEED"))
  expect_true(mi_marked(out, "mi-predictors", "PREDICTORS"))
  expect_true(any(grepl("confirm no outcome column", mi_region(out$job, "mi-impute"), fixed = TRUE)))
  # The whole job still parses where the regions sit.
  expect_silent(parse(text = c(mi_region(out$job, "mi-data"), mi_region(out$job, "mi-method"))))
  expect_true(any(grepl("CLASS marks categorical columns", mi_section(out$report, "Ignored"), fixed = TRUE)))
  expect_identical(mi_section(out$report, "Unresolved")[nzchar(mi_section(out$report, "Unresolved"))], "None recorded.")
})

test_that("literal values in open code carry without the macro-default marker", {
  out <- mi_migrate(c("* A synthetic imputation job;",
                      "proc mi data=library.built seed=17 out=imputed nimpute=10;",
                      "  fcs;", "  var age bmi female;", "run;"))
  env <- mi_values(out)
  expect_identical(env$DATASET, "built")
  expect_identical(env$M, 10L)
  expect_identical(env$SEED, 17)
  # The libref keeps a marker to confirm the library; M, read as written, does not.
  expect_true(mi_marked(out, "mi-data", "DATASET"))
  expect_false(mi_marked(out, "mi-method", "M"))
  # FCS without NBITER= leaves MAXIT to the author.
  expect_identical(env$MAXIT, 10L)
  expect_true(any(grepl("^# EDIT: chained-equations iterations", mi_region(out$job, "mi-method"))))
})

test_that("no NIMPUTE= leaves M to the author, since the SAS default changed from 5 to 25", {
  out <- mi_migrate(c("proc mi data=built seed=17;", "  fcs;", "  var age female;", "run;"))
  expect_true(mi_marked(out, "mi-method", "M"))
  expect_true(any(grepl("was 5 before SAS/STAT 14.1 and 25 since", mi_section(out$report, "Unresolved"), fixed = TRUE)))
})

test_that("NIMPUTE=1 is single imputation and keeps M's marker", {
  out <- mi_migrate(c("proc mi data=built seed=17 nimpute=1;", "  fcs;", "  var age female;", "run;"))
  expect_true(mi_marked(out, "mi-method", "M"))
  expect_true(any(grepl("NIMPUTE=1 makes one completed dataset", mi_section(out$report, "Unresolved"), fixed = TRUE)))
  out <- mi_migrate(c("proc mi data=built seed=17 nimpute=2;", "  fcs;", "  var age female;", "run;"))
  expect_identical(mi_values(out)$M, 2L)
})

test_that("a job that rewrites the dataset PROC MI reads keeps DATASET's and the VAR split's markers", {
  prep <- c("data built; set built; if female = 1; age = age + 10; run;",
            "proc mi data=built seed=17 nimpute=5;", "  fcs nbiter=10;", "  var age bmi female;", "run;")
  out <- mi_migrate(prep)
  expect_true(mi_marked(out, "mi-data", "DATASET"))
  expect_true(mi_marked(out, "mi-impute", "IMPUTE"))
  expect_true(any(grepl("writes or narrows the dataset PROC MI reads", mi_section(out$report, "Unresolved"), fixed = TRUE)))
  # An OUT= or a CREATE TABLE writes it too, under a libref or not.
  out <- mi_migrate(c("proc sort data=raw out=work.built; by age; run;", prep[-1L]))
  expect_true(mi_marked(out, "mi-data", "DATASET"))
  out <- mi_migrate(c("proc sql; create table built as select * from raw; quit;", prep[-1L]))
  expect_true(mi_marked(out, "mi-data", "DATASET"))
  # In-place SORT, APPEND, SQL views and deletes, OBS= and an %include all change or may change it.
  for (before in c("proc sort data=built nodupkey; by female; run;", "proc append base=built data=extra; run;",
                   "proc sql; create view built as select * from raw where age > 50; quit;",
                   "proc sql; delete from built where age < 50; quit;", "options obs=10;", "%include 'prep.sas';")) {
    out <- mi_migrate(c(before, prep[-1L]))
    expect_true(mi_marked(out, "mi-data", "DATASET"), label = before)
  }
  # A sort to another dataset does not.
  out <- mi_migrate(c("proc sort data=built out=sorted; by age; run;", prep[-1L]))
  expect_false(mi_marked(out, "mi-data", "DATASET"))
  # A libref is filled with a marker to confirm the library.
  out <- mi_migrate(c("proc mi data=old.built seed=17 nimpute=5;", "  fcs;", "  var age female;", "run;"))
  expect_identical(mi_values(out)$DATASET, "built")
  expect_true(mi_marked(out, "mi-data", "DATASET"))
  # A DATA step writing another dataset leaves the mapping alone.
  out <- mi_migrate(c("data other; set built; run;", prep[-1L]))
  expect_false(mi_marked(out, "mi-data", "DATASET"))
})

test_that("a macro reads a %let as it stands at its call, not where the step is written", {
  body <- c("%macro runmi;", "proc mi data=built seed=17 nimpute=&num;", "fcs nbiter=10;", "var age bmi female;", "run;",
            "%mend runmi;")
  # Reassigned between the definition and the call: SAS runs with 20.
  out <- mi_migrate(c("%let num=5;", body, "%let num=20;", "%runmi;"))
  expect_true(mi_marked(out, "mi-method", "M"))
  # Assigned once, after the definition and before the call: that value.
  out <- mi_migrate(c(body, "%let num=20;", "%runmi;"))
  expect_identical(mi_values(out)$M, 20L)
  # Assigned after the call: unset when it runs.
  out <- mi_migrate(c(body, "%runmi;", "%let num=20;"))
  expect_true(mi_marked(out, "mi-method", "M"))
  # A macro this file never calls: a %let after the step is not read.
  out <- mi_migrate(c(body, "%let num=20;"))
  expect_true(mi_marked(out, "mi-method", "M"))
  # Nor one ahead of it: the job that calls it can set the name again first.
  out <- mi_migrate(c("%let num=20;", body))
  expect_true(mi_marked(out, "mi-method", "M"))
  # A positional parameter shadows a %let of its name too.
  out <- mi_migrate(c("%let num=20;", sub("%macro runmi;", "%macro runmi(num);", body, fixed = TRUE), "%runmi(5);"))
  expect_true(mi_marked(out, "mi-method", "M"))
  # A parameter called with its own value is not read from a %let of its name.
  out <- mi_migrate(c("%let numimput = 9;", fcs_job(), "%mult_imput(numimput=10);"))
  expect_true(mi_marked(out, "mi-method", "M"))
})

test_that("an MCMC step keeps METHOD's marker and says why", {
  out <- mi_migrate(mult_imput("    mcmc initial=em(maxiter=1000);", "    em maxiter=100000;", "    var age bmi female;",
                               options = "data=&in_im seed=6212 out=&out_im nimpute=&numimput minmaxiter=100000"))
  expect_true(mi_marked(out, "mi-method", "METHOD"))
  expect_true(any(grepl("draws by MCMC from a multivariate normal model", mi_section(out$report, "Unresolved"),
                        fixed = TRUE)))
  expect_true(any(grepl("EM's settings start the MCMC chain", mi_section(out$report, "Ignored"), fixed = TRUE)))
  # The rest still carries.
  expect_identical(mi_values(out)$IMPUTE, c("age", "bmi"))
  # No FCS statement at all is PROC MI's MCMC default.
  out <- mi_migrate(c("proc mi data=built seed=17;", "  var age female;", "run;"))
  expect_true(mi_marked(out, "mi-method", "METHOD"))
})

test_that("one BY column becomes GROUP_BY, and two are left to the author", {
  out <- mi_migrate(fcs_job("    by treatment;"))
  expect_identical(mi_values(out)$GROUP_BY, "treatment")
  out <- mi_migrate(fcs_job("    by treatment female;"))
  expect_null(mi_values(out)$GROUP_BY)
  expect_true(mi_marked(out, "mi-method", "GROUP_BY"))
  expect_true(any(grepl("BY names more than one column", mi_section(out$report, "Unresolved"), fixed = TRUE)))
})

test_that("TRANSFORM and value bounds are reported, not carried", {
  out <- mi_migrate(fcs_job("    transform log(bmi);",
                            options = "data=&in_im seed=6211 out=&out_im nimpute=&numimput minimum=0 0 . maximum=1 1 ."))
  unresolved <- mi_section(out$report, "Unresolved")
  expect_true(any(grepl("TRANSFORM imputes on a transformed scale", unresolved, fixed = TRUE)))
  expect_true(any(grepl("MINIMUM=, MAXIMUM= or ROUND= bounds the imputed values", unresolved, fixed = TRUE)))
  # The bound lists are not read as options.
  expect_false(any(grepl("option(s) not carried", unresolved, fixed = TRUE)))
  expect_identical(mi_values(out)$SEED, 6211)
})

test_that("a VAR column the dataset lacks is named and left out", {
  out <- mi_migrate(mult_imput("    fcs;", "    var age female lvef_x;"))
  expect_identical(mi_values(out)$IMPUTE, "age")
  expect_true(any(grepl("not in the dataset, so not carried: lvef_x", mi_region(out$job, "mi-impute"), fixed = TRUE)))
  expect_true(any(grepl("1 VAR column(s) not in the registered dataset", mi_section(out$report, "Unresolved"),
                        fixed = TRUE)))
})

test_that("a dataset the study has not registered keeps the data and column choices", {
  out <- mi_migrate(mult_imput("    fcs;", "    var age female;", options = "data=other seed=1 nimpute=5"))
  expect_true(mi_marked(out, "mi-data", "DATASET"))
  impute <- mi_region(out$job, "mi-impute")
  expect_true(any(grepl("every column its imputation model used: age female", impute, fixed = TRUE)))
  expect_true(any(grepl("^IMPUTE <- c\\(\"age\", \"lvef\"\\)", impute)))
  expect_true(mi_marked(out, "mi-predictors", "PREDICTORS"))
})

test_that("a macro variable it cannot resolve keeps the choice", {
  # No %let and no macro parameter defines &n.
  out <- mi_migrate(c("proc mi data=built seed=17 nimpute=&n;", "  fcs;", "  var age female;", "run;"))
  expect_true(mi_marked(out, "mi-method", "M"))
  # An %include can redefine a macro variable, so a %let is not trusted.
  out <- mi_migrate(c("%let n = 7;", "%include 'other.sas';", "proc mi data=built seed=17 nimpute=&n;", "  fcs;",
                      "  var age female;", "run;"))
  expect_true(mi_marked(out, "mi-method", "M"))
  out <- mi_migrate(c("%let n = 7;", "proc mi data=built seed=17 nimpute=&n;", "  fcs;", "  var age female;", "run;"))
  expect_identical(mi_values(out)$M, 7L)
})

test_that("no positive seed, no VAR list, or two PROC MI steps are left to the author", {
  out <- mi_migrate(c("proc mi data=built nimpute=5;", "  fcs;", "  var age female;", "run;"))
  expect_true(mi_marked(out, "mi-method", "SEED"))
  out <- mi_migrate(c("proc mi data=built seed=1 nimpute=5;", "  fcs;", "run;"))
  expect_true(any(grepl("No VAR statement", mi_section(out$report, "Unresolved"), fixed = TRUE)))
  expect_true(mi_marked(out, "mi-impute", "IMPUTE"))
  out <- mi_migrate(c("proc mi data=built seed=1;", "  fcs;", "  var age;", "run;",
                      "proc mi data=built seed=2;", "  fcs;", "  var bmi;", "run;"))
  for (r in c("mi-data", "mi-impute", "mi-predictors", "mi-method")) {
    expect_identical(mi_region(out$job, r), mi_region(readLines(template_path("mi"), warn = FALSE), r))
  }
})

test_that("a WHERE, a dataset option or a statement it does not read is reported, and DATASET keeps its marker", {
  out <- mi_migrate(c("proc mi data=built seed=1 nimpute=5;", "  where age >= 18;", "  fcs;", "  var age female;", "run;"))
  expect_true(mi_marked(out, "mi-data", "DATASET"))
  expect_true(any(grepl("limits the rows PROC MI read", mi_section(out$report, "Unresolved"), fixed = TRUE)))
  out <- mi_migrate(c("proc mi data=built (where=(age >= 18)) seed=1 nimpute=5;", "  fcs;", "  var age female;", "run;"))
  expect_true(mi_marked(out, "mi-data", "DATASET"))
  out <- mi_migrate(c("proc mi data=built seed=1 nimpute=5;", "  id ccfid;", "  fcs;", "  var age female;", "run;"))
  expect_false(mi_marked(out, "mi-data", "DATASET"))
  expect_true(any(grepl("A PROC MI statement this job does not carry", mi_section(out$report, "Unresolved"), fixed = TRUE)))
})

test_that("a BY column the dataset lacks, or NIMPUTE=0, keeps the choice's marker", {
  out <- mi_migrate(fcs_job("    by cohort;"))
  expect_null(mi_values(out)$GROUP_BY)
  expect_true(mi_marked(out, "mi-method", "GROUP_BY"))
  out <- mi_migrate(c("proc mi data=built seed=1 nimpute=0;", "  fcs;", "  var age female;", "run;"))
  expect_true(mi_marked(out, "mi-method", "M"))
})

test_that("a %let inside a macro body, or a macro the file calls itself, is not read", {
  out <- mi_migrate(c("%macro setup; %let n = 7; %mend setup;", "proc mi data=built seed=1 nimpute=&n;", "  fcs;",
                      "  var age female;", "run;"))
  expect_true(mi_marked(out, "mi-method", "M"))
  # The call passes its own NUMIMPUT=, which the default does not stand for.
  out <- mi_migrate(c(fcs_job(), "%mult_imput(numimput=10);"))
  expect_true(mi_marked(out, "mi-method", "M"))
  expect_true(any(grepl("^# EDIT: the number of completed datasets", mi_region(out$job, "mi-method"))))
})

test_that("a seed from a macro default, a %IF in the step, or an absent VAR column keeps a marker", {
  out <- mi_migrate(c("%macro m(fcs=0, s=6211);", "proc mi data=built seed=&s nimpute=5;", "fcs nbiter=50;",
                      "var age female;", "run;", "%mend m;"))
  expect_identical(mi_values(out)$SEED, 6211)
  expect_true(mi_marked(out, "mi-method", "SEED"))
  # FCS under a %IF: SAS runs MCMC when the condition is false.
  out <- mi_migrate(c("%macro m(fcs=0);", "proc mi data=built seed=1 nimpute=5;", "%if &fcs %then %do; fcs nbiter=50; %end;",
                      "var age female;", "run;", "%mend m;"))
  expect_true(mi_marked(out, "mi-method", "METHOD"))
  expect_true(any(grepl("A %IF or %DO in or around", mi_section(out$report, "Unresolved"), fixed = TRUE)))
  # The whole step under a %DO.
  out <- mi_migrate(c("%macro m(go=1);", "%if &go %then %do;", "proc mi data=built seed=1 nimpute=5;", "fcs;",
                      "var age female;", "run;", "%end;", "%mend m;"))
  expect_true(mi_marked(out, "mi-data", "DATASET"))
  # A VAR column the dataset lacks is named beside PREDICTORS too.
  out <- mi_migrate(mult_imput("    fcs;", "    var age female lvef_x;"))
  expect_true(any(grepl("lvef_x", mi_region(out$job, "mi-predictors"), fixed = TRUE)))
})
