# Synthetic standardized-difference SAS jobs only: the shapes of the
# tp.dc.std_dif.sas lineage, %summarytable with ASD=1 and %stddiff, with no
# study identifiers or paths.

stddiff_template <- function() {
  readLines(system.file("templates", "10_descriptive", "dc-stddiff.qmd", package = "hvtiRtemplates"))
}

std_dif_sas <- function(first = c("continuous=", "   age bmi /*lvmassi*/", "   ,", "binary=", "   female hx_chf", "   ,"),
                        second = c("continuous= age bmi,", "binary= female hx_chf,"),
                        group = "treatment", groupvalue = "groupvalue=0 1,",
                        between = c("data built; set built; where match=1;"), extra = character()) {
  c("  libname library \"../datasets\";", "  data built; set library.built;",
    "  filename vars \"../datasets/vars.sas\";", "  %inc vars; %vars(match=1, matchds=library.gmatches);",
    "  filename std_dif \"!MACROS/std_dif.sas\"; %inc std_dif;",
    "* %std_dif(libname=work, in=built, group=female, continuous=ht wt, binary=hx_pvd, out=stddif);",
    " %std_dif( libname=work,", "   in=built,", paste0("   group=", group, ","), paste0("   ", groupvalue),
    paste0("   ", first), "   sig=3,", "   out=stddif);",
    " data un_sd; set stddif; run;",
    between,
    if (length(second)) c(" %std_dif( libname=work, in=built,", paste0("   group=", group, ","), paste0("   ", groupvalue),
                          paste0("   ", second), "   sig=3, out=stddif);", " data mt_sd; set stddif; run;"),
    " data both; merge un_sd mt_sd; by variable; run;", " proc print data=both; run;", extra)
}

summarytable_sas <- function(calls = c("unadj", "match", "weight"), asdci = "0", lets = character(), con2 = "") {
  call <- function(kind) {
    c(" %summarytable(data=built,", "   class=treatment,", "   con1=&gaussian.,",
      if (nzchar(con2)) paste0("   con2=", con2, ","), "   /*con3=&nongaupp., */",
      "   cat1=&binary.,", "   /* cat2=&catg., */", "   ord1=&ordinal.,",
      switch(kind,
             unadj = c("   subset=,", "   propenmt=0,", "   weight=,"),
             match = c("   subset=match,", "   propenmt=1,", "   weight=,"),
             weight = c("   subset=,", "   propenmt=0,", "   weight=mt_wt,"),
             outcome = c("   subset=,", "   propenmt=0,", "   mwoutcomes=1,"),
             whole = c("   subset=match,", "   propenmt=0,", "   weight=,"),
             noasd = c("   subset=,", "   propenmt=0,")),
      "   list=female hx_chf age bmi race_grp,",
      paste0("   asd=", if (kind == "noasd") "0" else "1", ","), paste0("   asdci=", asdci, ","),
      "   out=_outunadj_, rtfout=_rtfunadj_,",
      "   rtffile=\"&STUDY./documents/dc.stddiff.rtf\");")
  }
  c("  %let STUDY=/somewhere;", "  libname library \"&STUDY/datasets\";", "  data built; set library.built; run;",
    "  %let binary=female /* sex */ hx_chf;", "  %let gaussian=age bmi;", "  %let ordinal=race_grp;", lets,
    unlist(lapply(calls, call), use.names = FALSE))
}

stddiff_run <- function(lines, template = stddiff_template(), root = tempdir()) {
  evidence <- list(root = root, paths = c(source = "descriptive/dc.stddiff.sas"),
                   source = data.frame(line = seq_along(lines), text = lines))
  hvtiRtemplates:::.migrate_dc_stddiff(evidence, template)
}

stddiff_choices <- function(result) {
  env <- new.env()
  eval(parse(text = unname(result$regions)), env)
  env
}

stddiff_region <- function(name) {
  lines <- stddiff_template()
  begin <- which(lines == paste0("# MIGRATE-BEGIN: dc-stddiff-", name))
  end <- which(lines == paste0("# MIGRATE-END: dc-stddiff-", name))
  paste(lines[seq.int(begin + 1L, end - 1L)], collapse = "\n")
}

test_that("the %std_dif scaffold fills the group, the lists and the matched comparison", {
  result <- stddiff_run(std_dif_sas())
  env <- stddiff_choices(result)
  expect_identical(env$GROUP, "treatment")
  expect_null(env$GROUP_1)
  # A variable switched off in a comment is left out, as SAS left it out.
  expect_identical(env$GAUSSIAN, c("age", "bmi"))
  expect_identical(env$NONG_ORD, character())
  expect_identical(env$BINARY, c("female", "hx_chf"))
  expect_identical(env$CATEGORICAL, character())
  expect_identical(env$MATCH, "match")
  expect_null(env$WEIGHT)
  expect_equal(env$N_PERM, 0)
  expect_identical(env$OUTCOMES, character())
  expect_false(any(grepl("EDIT:", result$regions, fixed = TRUE)))
  expect_true(any(grepl("signs flip", result$translated$reason, fixed = TRUE)))
  expect_true(any(result$translated$reason == "The matched comparison's rows: MATCH."))
  # The data the SAS job read stays for review; its output steps are ignored.
  expect_true(any(grepl("%vars(match=1", result$unresolved$text, fixed = TRUE)))
  expect_true(all(grepl("^Data the comparison reads", result$unresolved$reason)))
  expect_true(any(result$ignored$text == "merge un_sd mt_sd;"))
  expect_true(any(result$ignored$text == "set stddif;"))
  expect_false(any(grepl("^\\* %std_dif", c(result$translated$text, result$unresolved$text, result$ignored$text))))
})

test_that("one %std_dif call makes no matched comparison", {
  env <- stddiff_choices(stddiff_run(std_dif_sas(second = character(), between = character())))
  expect_null(env$MATCH)
  expect_identical(env$GAUSSIAN, c("age", "bmi"))
})

test_that("a %std_dif second call that is not the matched subset keeps MATCH's marker", {
  cases <- list(
    other_input = "data built2; set built; where match=1;",
    expression = "data built; set built; where match=1 and female=0;",
    extra_statement = "data built; set built; where match=1; age = age + 1;",
    other_source = "data built; set library.built; where match=1;"
  )
  for (between in cases) {
    result <- stddiff_run(std_dif_sas(between = between))
    expect_identical(result$regions[["dc-stddiff-match"]], stddiff_region("match"), info = between)
    expect_false(grepl("EDIT:", result$regions[["dc-stddiff-variables"]], fixed = TRUE), info = between)
  }
})

test_that("a GROUPVALUE other than 0 1 keeps GROUP_1's marker and still fills GROUP", {
  result <- stddiff_run(std_dif_sas(groupvalue = "groupvalue=1 2,"))
  expect_match(result$regions[["dc-stddiff-group"]], "GROUP <- \"treatment\"", fixed = TRUE)
  expect_match(result$regions[["dc-stddiff-group"]], "# EDIT: NULL when GROUP", fixed = TRUE)
})

test_that("calls that disagree, a shortcut or a variable given two types refuse the group and the lists", {
  cases <- list(
    disagree = std_dif_sas(second = c("continuous= age,", "binary= female hx_chf,")),
    other_group = c(" %std_dif(libname=work, in=built, group=female, continuous=age bmi, binary=hx_chf);",
                    " data built; set built; where match=1;",
                    " %std_dif(libname=work, in=built, group=treatment, continuous=age bmi, binary=hx_chf);"),
    shortcut = std_dif_sas(first = c("continuous= age--bmi,", "binary= female,"), second = character(),
                           between = character()),
    numbered = std_dif_sas(first = c("continuous= x1-x5,", "binary= female,"), second = character(),
                           between = character()),
    prefix = std_dif_sas(first = c("continuous= lab:,", "binary= female,"), second = character(),
                         between = character()),
    name_list = std_dif_sas(first = c("continuous= _all_,", "binary= female,"), second = character(),
                            between = character()),
    two_types = std_dif_sas(first = c("continuous= age bmi,", "binary= female age,"), second = character(),
                            between = character())
  )
  for (name in names(cases)) {
    result <- stddiff_run(cases[[name]])
    expect_identical(result$regions[["dc-stddiff-group"]], stddiff_region("group"), info = name)
    expect_identical(result$regions[["dc-stddiff-variables"]], stddiff_region("variables"), info = name)
    expect_gt(nrow(result$unresolved), 0L)
  }
})

test_that("%summarytable reads its %let lists and the unadjusted, matched and weighted calls", {
  result <- stddiff_run(summarytable_sas())
  env <- stddiff_choices(result)
  expect_identical(env$GROUP, "treatment")
  expect_identical(env$GAUSSIAN, c("age", "bmi"))
  expect_identical(env$NONG_ORD, "race_grp")
  expect_identical(env$BINARY, c("female", "hx_chf"))
  expect_identical(env$CATEGORICAL, character())
  expect_identical(env$MATCH, "match")
  expect_identical(env$WEIGHT, "mt_wt")
  expect_equal(env$N_PERM, 0)
  # %summarytable does not say which level of CLASS is group 1.
  expect_match(result$regions[["dc-stddiff-group"]], "# EDIT: NULL when GROUP", fixed = TRUE)
  expect_true(any(result$translated$reason == "A list the calls read."))
  expect_true(any(grepl("^list=", result$ignored$text)))
  expect_false(any(grepl("documents", c(result$translated$reason, result$unresolved$reason, result$ignored$reason))))
})

test_that("%summarytable's ASDCI=1 takes NPERM, defaulting to the macro's 1000", {
  expect_equal(stddiff_choices(stddiff_run(summarytable_sas(asdci = "1")))$N_PERM, 1000)
})

test_that("%summarytable refusals: outcomes, a whole-table subset, no ASD and an undefined %let", {
  outcome <- stddiff_run(summarytable_sas(calls = c("unadj", "outcome")))
  expect_identical(outcome$regions[["dc-stddiff-outcomes"]], stddiff_region("outcomes"))
  expect_identical(outcome$regions[["dc-stddiff-variables"]], stddiff_region("variables"))

  whole <- stddiff_run(summarytable_sas(calls = c("unadj", "whole")))
  expect_identical(whole$regions[["dc-stddiff-match"]], stddiff_region("match"))
  expect_false(grepl("EDIT:", whole$regions[["dc-stddiff-variables"]], fixed = TRUE))

  noasd <- stddiff_run(summarytable_sas(calls = c("noasd", "unadj")))
  expect_true(any(grepl("without ASD=1", noasd$unresolved$reason, fixed = TRUE)))
  expect_identical(stddiff_choices(noasd)$GAUSSIAN, c("age", "bmi"))

  undefined <- stddiff_run(summarytable_sas(calls = "unadj", con2 = "&nongaumm."))
  expect_identical(undefined$regions[["dc-stddiff-variables"]], stddiff_region("variables"))

  twice <- stddiff_run(summarytable_sas(calls = "unadj", lets = "  %let gaussian=age;"))
  expect_identical(twice$regions[["dc-stddiff-variables"]], stddiff_region("variables"))
})

test_that("%stddiff and %stddiffci fill SUBSET=, WEIGHT= and NPERM=", {
  lines <- c("  data built; set library.built; run;",
             " %stddiff(DSN=built, GROUP=treatment, GAUSSIAN=age, NONG_ORD=bmi, BINARY=female,",
             "          CATG=race_grp, OUT=est.unadj);",
             " %stddiffci(DSN=built, GROUP=treatment, GAUSSIAN=age, NONG_ORD=bmi, BINARY=female,",
             "            CATG=race_grp, SUBSET=match, NPERM=500, OUT=est.matched);",
             " proc print data=est.unadj; run;")
  env <- stddiff_choices(stddiff_run(lines))
  expect_identical(env$CATEGORICAL, "race_grp")
  expect_identical(env$NONG_ORD, "bmi")
  expect_identical(env$MATCH, "match")
  expect_null(env$WEIGHT)
  expect_equal(env$N_PERM, 500)

  expression <- sub("SUBSET=match", "SUBSET=match and female", lines, fixed = TRUE)
  expect_identical(stddiff_run(expression)$regions[["dc-stddiff-match"]], stddiff_region("match"))
})

test_that("a call in a macro definition, run-time macro logic or a mix of macros refuses every region", {
  in_macro <- c("%macro go;", std_dif_sas(second = character(), between = character()), "%mend;", "%go;")
  logic <- c("%if 1 %then %do;", std_dif_sas(second = character(), between = character()), "%end;")
  mixed <- c(std_dif_sas(second = character(), between = character()),
             " %stddiff(DSN=built, GROUP=treatment, GAUSSIAN=age bmi, BINARY=female hx_chf);")
  for (lines in list(in_macro, logic)) {
    result <- stddiff_run(lines)
    for (name in c("group", "variables", "match", "weight", "perm", "outcomes")) {
      expect_identical(result$regions[[paste0("dc-stddiff-", name)]], stddiff_region(name))
    }
  }
  result <- stddiff_run(mixed)
  expect_identical(result$regions[["dc-stddiff-variables"]], stddiff_region("variables"))
})

test_that("a job with no standardized-difference call is an error", {
  expect_error(stddiff_run(c("data built; set library.built; run;")), "requires a %std_dif")
})

test_that("migrate_job() writes a dc-stddiff job whose choices chunk runs", {
  root <- migration_study_fixture()
  source <- file.path(root, "descriptive", "dc.std_dif.sas")
  writeLines(std_dif_sas(), source)
  job <- migrate_job(source, "cohort", "balance", qualifier = "stddiff", root = root)
  lines <- readLines(job, warn = FALSE)
  expect_true('GAUSSIAN    <- c("age", "bmi")' %in% lines)
  expect_true('MATCH <- "match"' %in% lines)
  # DATASET and WHERE stay the author's.
  expect_true(any(grepl("^# EDIT: the dataset this job reads", lines)))
  start <- match("#| label: edit-study-choices", lines)
  end <- start + match("```", lines[-seq_len(start)])
  env <- new.env()
  eval(parse(text = lines[seq.int(start + 1L, end - 1L)]), env)
  expect_identical(env$BINARY, c("female", "hx_chf"))
  report <- paste(readLines(sub("[.]qmd$", "-migration.md", job)), collapse = "\n")
  expect_match(report, "signs flip", fixed = TRUE)
})

test_that("a %macro skip header of job-control lines with no semicolons does not hide the calls", {
  header <- c("%macro skip;", "// JOB dc.std_dif.sas", "sas8.2 dc.std_dif.sas", "//cp dc.std_dif.l*\\", "%mend;")
  result <- stddiff_run(c(header, std_dif_sas()))
  env <- stddiff_choices(result)
  expect_identical(env$GAUSSIAN, c("age", "bmi"))
  expect_identical(env$MATCH, "match")
  expect_true(any(result$ignored$reason == "Inside a macro the job never calls."))
})

test_that("a call that shares a statement with another, for want of a semicolon, refuses every region", {
  chained <- c(" %stddiff(DSN=built, GROUP=treatment, GAUSSIAN=age, BINARY=female)",
               " %stddiff(DSN=built, GROUP=treatment, GAUSSIAN=age, BINARY=female, SUBSET=match);")
  after_run <- c("  data built; set library.built; run",
                 " %stddiff(DSN=built, GROUP=treatment, GAUSSIAN=age, BINARY=female, SUBSET=match);")
  for (lines in list(chained, after_run)) {
    result <- stddiff_run(lines)
    for (name in c("group", "variables", "match", "weight", "perm", "outcomes")) {
      expect_identical(result$regions[[paste0("dc-stddiff-", name)]], stddiff_region(name))
    }
    expect_true(any(grepl("for want of a semicolon", result$unresolved$reason, fixed = TRUE)))
  }
})

test_that("calls on different datasets, or PROPENMT=1 with no SUBSET= column, keep MATCH's marker", {
  datasets <- c(" %stddiff(DSN=built, GROUP=treatment, GAUSSIAN=age, BINARY=female);",
                " %stddiff(DSN=matched, GROUP=treatment, GAUSSIAN=age, BINARY=female);")
  result <- stddiff_run(datasets)
  expect_identical(result$regions[["dc-stddiff-match"]], stddiff_region("match"))
  expect_identical(result$regions[["dc-stddiff-weight"]], stddiff_region("weight"))
  expect_identical(stddiff_choices(result)$GAUSSIAN, "age")

  propenmt <- sub("propenmt=0,", "propenmt=1,", summarytable_sas(calls = "unadj"), fixed = TRUE)
  expect_identical(stddiff_run(propenmt)$regions[["dc-stddiff-match"]], stddiff_region("match"))
})

test_that("a step that changes the first call's data between the calls keeps MATCH's marker", {
  lines <- std_dif_sas(between = c("data built; set built; where female=0; run;", "data builtm; set built; where match=1;"))
  second <- max(grep("in=built,", lines, fixed = TRUE))
  lines[[second]] <- sub("in=built,", "in=builtm,", lines[[second]], fixed = TRUE)
  result <- stddiff_run(lines)
  expect_identical(result$regions[["dc-stddiff-match"]], stddiff_region("match"))
  # The same cut with no change to the first call's data is the matched comparison.
  clean <- std_dif_sas(between = "data builtm; set built; where match=1;")
  clean[[second - 1L]] <- sub("in=built,", "in=builtm,", clean[[second - 1L]], fixed = TRUE)
  expect_identical(stddiff_choices(stddiff_run(clean))$MATCH, "match")
})

test_that("%stddiff fills WEIGHT=, and a matched-and-weighted call or two weights keep the markers", {
  call <- function(extra) paste0(" %stddiff(DSN=built, GROUP=treatment, GAUSSIAN=age, BINARY=female", extra, ");")
  env <- stddiff_choices(stddiff_run(c(call(""), call(", WEIGHT=mt_wt"))))
  expect_identical(env$WEIGHT, "mt_wt")
  expect_null(env$MATCH)
  both <- stddiff_run(c(call(""), call(", SUBSET=match, WEIGHT=mt_wt")))
  expect_identical(both$regions[["dc-stddiff-match"]], stddiff_region("match"))
  expect_identical(both$regions[["dc-stddiff-weight"]], stddiff_region("weight"))
  two <- stddiff_run(c(call(", WEIGHT=wt_a"), call(", WEIGHT=wt_b")))
  expect_identical(two$regions[["dc-stddiff-weight"]], stddiff_region("weight"))
  # A whole-table SUBSET= refuses MATCH alone; a readable weight still fills.
  whole <- stddiff_run(summarytable_sas(calls = c("whole", "weight")))
  expect_identical(stddiff_choices(whole)$WEIGHT, "mt_wt")
})

test_that("a %let read for lists that stay marked is unresolved, not translated", {
  result <- stddiff_run(summarytable_sas(calls = c("unadj", "outcome")))
  expect_false(any(result$translated$reason == "A list the calls read."))
  expect_true(any(result$unresolved$reason == "A list the calls read; the lists stay marked."))
})

test_that("only the macro's own %include is ignored, and an NPERM beyond an integer keeps its marker", {
  lines <- std_dif_sas(extra = character())
  lines <- sub("%inc vars;", "%inc \"../datasets/my_std_dif_prep.sas\";", lines, fixed = TRUE)
  result <- stddiff_run(lines)
  expect_true(any(grepl("my_std_dif_prep", result$unresolved$text, fixed = TRUE)))
  expect_true(any(result$ignored$text == "%inc std_dif;"))
  huge <- " %stddiffci(DSN=built, GROUP=treatment, GAUSSIAN=age, BINARY=female, NPERM=99999999999);"
  expect_identical(stddiff_run(huge)$regions[["dc-stddiff-perm"]], stddiff_region("perm"))
})

test_that("a macro called only from a macro the job calls still runs", {
  lines <- c(std_dif_sas(second = character(), between = character()),
             "%macro inner;", "  data built; set built; where female=1; run;", "%mend;",
             "%macro outer;", "  %inner;", "%mend;", "%outer;")
  result <- stddiff_run(lines)
  expect_true(any(result$unresolved$reason == "Runs inside a macro the job calls; review it by hand." &
                    grepl("where female=1", result$unresolved$text, fixed = TRUE)))
})

test_that("a flag that is not a literal keeps the markers it governs", {
  ci <- sub("asdci=0,", "asdci=&ci.,", summarytable_sas(calls = "unadj"), fixed = TRUE)
  expect_identical(stddiff_run(ci)$regions[["dc-stddiff-perm"]], stddiff_region("perm"))
  mode <- sub("asdci=0,", "asdci=0, mwoutcomes=&mode.,", summarytable_sas(calls = "unadj"), fixed = TRUE)
  result <- stddiff_run(mode)
  expect_identical(result$regions[["dc-stddiff-outcomes"]], stddiff_region("outcomes"))
  expect_identical(result$regions[["dc-stddiff-variables"]], stddiff_region("variables"))
  propenmt <- sub("propenmt=0,", "propenmt=&pm.,", summarytable_sas(calls = "unadj"), fixed = TRUE)
  expect_identical(stddiff_run(propenmt)$regions[["dc-stddiff-match"]], stddiff_region("match"))
  asd <- stddiff_run(sub("asd=1,", "asd=&asd.,", summarytable_sas(calls = c("unadj", "match")), fixed = TRUE))
  for (name in c("group", "variables", "match", "weight", "perm", "outcomes")) {
    expect_identical(asd$regions[[paste0("dc-stddiff-", name)]], stddiff_region(name), info = name)
  }
  expect_false(any(grepl("dc-tables job", asd$unresolved$reason, fixed = TRUE)))
})

test_that("%std_dif's LIBNAME= is part of the dataset a call reads", {
  lines <- gsub("libname=work", "libname=library", std_dif_sas(), fixed = TRUE)
  expect_identical(stddiff_run(lines)$regions[["dc-stddiff-match"]], stddiff_region("match"))
  # The same cut inside the library is the matched comparison.
  inside <- c(" %std_dif(libname=library, in=built, group=treatment, continuous=age, binary=female);",
              " data library.built; set library.built; where match=1;",
              " %std_dif(libname=library, in=built, group=treatment, continuous=age, binary=female);")
  expect_identical(stddiff_choices(stddiff_run(inside))$MATCH, "match")
})

test_that("NPERM follows each macro's signature: %stddiffci has no default, %summarytable 1000", {
  absent <- " %stddiffci(DSN=built, GROUP=treatment, GAUSSIAN=age, BINARY=female);"
  blank <- " %stddiffci(DSN=built, GROUP=treatment, GAUSSIAN=age, BINARY=female, NPERM=);"
  for (lines in c(absent, blank)) {
    expect_identical(stddiff_run(lines)$regions[["dc-stddiff-perm"]], stddiff_region("perm"), info = lines)
  }
  given_blank <- sub("asdci=1,", "asdci=1, nperm=,", summarytable_sas(calls = "unadj", asdci = "1"), fixed = TRUE)
  expect_identical(stddiff_run(given_blank)$regions[["dc-stddiff-perm"]], stddiff_region("perm"))
  # Only the weighted call permutes: the template draws no reference for it.
  weighted <- c(" %stddiff(DSN=built, GROUP=treatment, GAUSSIAN=age, BINARY=female);",
                " %stddiffci(DSN=built, GROUP=treatment, GAUSSIAN=age, BINARY=female, WEIGHT=mt_wt, NPERM=500);")
  expect_identical(stddiff_run(weighted)$regions[["dc-stddiff-perm"]], stddiff_region("perm"))
  # A WEIGHT= that is not one column may weight the call too.
  unreadable <- sub("WEIGHT=mt_wt", "WEIGHT=&w.", weighted, fixed = TRUE)
  expect_identical(stddiff_run(unreadable)$regions[["dc-stddiff-perm"]], stddiff_region("perm"))
})

test_that("a call whose lists stay marked is reported unresolved, not translated", {
  result <- stddiff_run(std_dif_sas(first = c("continuous= x1-x5,", "binary= female,"), second = character(),
                                    between = character()))
  expect_false(any(grepl("^Group and variable lists", result$translated$reason)))
  expect_true(any(result$unresolved$reason == "A call whose group or lists stay marked."))
})

test_that("a DATA step that keeps rows of a call's dataset keeps MATCH's marker", {
  call <- " %stddiff(DSN=built, GROUP=treatment, GAUSSIAN=age, BINARY=female);"
  cases <- list(
    between = c(call, " data built; set built; where match=1; run;", call),
    before = c(" data built; set built; where match=1; run;", call),
    option = c(" data built; set library.built(where=(match=1)); run;", call),
    subsetting_if = c(" data built; set library.built; if match=1; run;", call),
    then_delete = c(" data built; set library.built; if match ne 1 then delete; run;", call),
    output = c(" data built; set library.built; if match=1 then output; run;", call)
  )
  for (name in names(cases)) {
    expect_identical(stddiff_run(cases[[name]])$regions[["dc-stddiff-match"]], stddiff_region("match"), info = name)
  }
  # A step that keeps every row says nothing about matching.
  kept <- c(" data built; set library.built; if age > 80 then old = 1; run;", call)
  expect_null(stddiff_choices(stddiff_run(kept))$MATCH)
})

test_that("a %summarytable call without ASD=1 still governs what its settings say", {
  outcome <- summarytable_sas(calls = c("noasd", "unadj"))
  outcome <- sub("asd=0,", "asd=0, mwoutcomes=1,", outcome, fixed = TRUE)
  expect_identical(stddiff_run(outcome)$regions[["dc-stddiff-outcomes"]], stddiff_region("outcomes"))
  matched <- sub("asd=0,", "asd=0, propenmt=1, subset=match,", summarytable_sas(calls = c("noasd", "unadj")), fixed = TRUE)
  expect_identical(stddiff_run(matched)$regions[["dc-stddiff-match"]], stddiff_region("match"))
  # A macro call after the last balance call may compare outcomes.
  after <- c(summarytable_sas(calls = "unadj"), " %mw_var(data=built, class=treatment, var=death);")
  expect_identical(stddiff_run(after)$regions[["dc-stddiff-outcomes"]], stddiff_region("outcomes"))
  # Still after the last balance call when a descriptive table follows it.
  table <- summarytable_sas(calls = "noasd")
  table <- table[seq.int(min(grep("%summarytable", table, fixed = TRUE)), length(table))]
  trailing <- c(after, table)
  expect_identical(stddiff_run(trailing)$regions[["dc-stddiff-outcomes"]], stddiff_region("outcomes"))
})

test_that("an argument the converter does not read keeps the lists' marker", {
  extra <- sub("asdci=0,", "asdci=0, cat3=race_grp,", summarytable_sas(calls = "unadj"), fixed = TRUE)
  result <- stddiff_run(extra)
  expect_identical(result$regions[["dc-stddiff-variables"]], stddiff_region("variables"))
  expect_true(any(result$unresolved$text == "cat3=race_grp"))
  by <- " %stddiff(DSN=built, GROUP=treatment, GAUSSIAN=age, BINARY=female, BY=site);"
  expect_identical(stddiff_run(by)$regions[["dc-stddiff-variables"]], stddiff_region("variables"))
  # NPERM= belongs to %stddiffci; on %stddiff it is not a parameter at all.
  nperm <- " %stddiff(DSN=built, GROUP=treatment, GAUSSIAN=age, BINARY=female, NPERM=500);"
  expect_identical(stddiff_run(nperm)$regions[["dc-stddiff-variables"]], stddiff_region("variables"))
})

test_that("GROUPVALUE=1 0 reports a direction to check, not a sign flip", {
  result <- stddiff_run(std_dif_sas(groupvalue = "groupvalue=1 0,"))
  expect_false(any(grepl("signs flip", result$translated$reason, fixed = TRUE)))
  expect_true(any(grepl("check which level", result$translated$reason, fixed = TRUE)))
})

test_that("a %let below its call, or one another %include or CALL SYMPUT may change, keeps the lists' marker", {
  below <- summarytable_sas(calls = "unadj")
  below <- c(below[!grepl("%let gaussian", below)], "  %let gaussian=age bmi;")
  included <- append(summarytable_sas(calls = "unadj"), "  %inc \"../datasets/lists.sas\";", after = 6L)
  symput <- append(summarytable_sas(calls = "unadj"), "  data _null_; call symput('gaussian', 'age'); run;", after = 6L)
  into <- append(summarytable_sas(calls = "unadj"), "  proc sql noprint; select name into :gaussian from vars; quit;",
                 after = 6L)
  for (lines in list(below, included, symput, into)) {
    expect_identical(stddiff_run(lines)$regions[["dc-stddiff-variables"]], stddiff_region("variables"))
  }
  # The macro's own file does not touch the lists.
  own <- append(summarytable_sas(calls = "unadj"), "  %inc \"!MACROS/summarytable.sas\";", after = 6L)
  expect_identical(stddiff_choices(stddiff_run(own))$GAUSSIAN, c("age", "bmi"))
})

test_that("the matched cut must run in open code, with nothing between the calls rewriting their data", {
  cases <- list(
    unused_macro = c("%macro never_called;", "data built; set built; where match=1; run;", "%mend;"),
    sort_in_place = c("proc sort data=built nodupkey; by treatment; run;", "data built; set built; where match=1; run;"),
    sort_last = c("proc sort nodupkey; by treatment; run;", "data built; set built; where match=1; run;"),
    sort_onto = c("proc sort data=other out=built; by treatment; run;", "data built; set built; where match=1; run;"),
    sql = c("proc sql; delete from built where age > 90; quit;", "data built; set built; where match=1; run;"),
    macro_call = c("%dedupe(built);", "data built; set built; where match=1; run;")
  )
  for (name in names(cases)) {
    result <- stddiff_run(std_dif_sas(between = cases[[name]]))
    expect_identical(result$regions[["dc-stddiff-match"]], stddiff_region("match"), info = name)
    expect_false(any(result$translated$reason == "The matched comparison's rows: MATCH."), info = name)
  }
  # Sorting into another dataset leaves the inputs as they were.
  apart <- c("proc sort data=built out=sorted; by treatment; run;", "data built; set built; where match=1; run;")
  expect_identical(stddiff_choices(stddiff_run(std_dif_sas(between = apart)))$MATCH, "match")
  # In the other macros, a PROC SORT that drops duplicates of a call's data keeps MATCH's marker.
  call <- " %stddiff(DSN=built, GROUP=treatment, GAUSSIAN=age, BINARY=female);"
  dedupe <- c(" proc sort data=built nodupkey; by id; run;", call)
  expect_identical(stddiff_run(dedupe)$regions[["dc-stddiff-match"]], stddiff_region("match"))
})
