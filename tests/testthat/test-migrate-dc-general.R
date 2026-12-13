# Synthetic dc.general SAS jobs only: the shapes of the tp.dc.general.sas
# lineage, with no study identifiers or paths.

general_sas <- function(freq = c("tables", "   /* Demographic */", "   female race_grp", "   /* Symptoms */",
                                 "   /* Cardiac comorbidity */", "   hx_chf", "  ;"),
                        cdfs = c("var", "   /* Demographic */", "   age bmi", "   /* Procedure */", "   iv_opyrs", "  ;"),
                        corr = c("var", "   /* Demographic */", "   age bmi", "  ;"),
                        calls = c("%freq;", "%cdfs;", "%corr;"),
                        data = c("data built; set library.built;"),
                        univariate = "proc univariate freq data=built; id ccfid;",
                        extra = character()) {
  c("*______________________________________________________________________________;",
    "* /descriptive/dc.general.sas", "  %let STUDYDESC = Synthetic study;",
    "  options pagesize=107 linesize=132;",
    "  libname library \"../datasets\";",
    paste0("  ", data),
    "  title1 \"&STUDYDESC\";",
    "* Overall statistics;",
    "  proc contents data=built;",
    "  proc means data=built n nmiss mean std min max sum;",
    "  %macro freq;", "  title4 \"Categorical Variables\";", "  proc freq data=built;", paste0("  ", freq),
    "  run;", "  %mend;",
    "  %macro cdfs;", "  title4 \"Continuous Variables\";", paste0("  ", univariate), paste0("  ", cdfs),
    "  run;", "  %mend;",
    "  %macro corr;", "  proc corr nosimple rank data=built;", paste0("  ", corr), "  run;", "  %mend;",
    extra, calls)
}

general_evidence <- function(root, lines) {
  list(root = root, paths = c(source = "descriptive/dc.general.sas"),
       source = data.frame(line = seq_along(lines), text = lines))
}

general_run <- function(lines, root = migration_study_fixture()) {  # nolint: object_usage_linter.
  hvtiRtemplates:::.migrate_dc_general(general_evidence(root, lines), character())
}

general_choices <- function(result) {
  env <- new.env()
  eval(parse(text = unname(result$regions)), env)
  env
}

test_that("a skeleton job with its macros called fills every section from its banners", {
  result <- general_run(general_sas())
  env <- general_choices(result)
  expect_identical(env$DATASET, "built")
  expect_identical(env$CATEGORICAL, list(Demographic = c("female", "race_grp"), `Cardiac comorbidity` = "hx_chf"))
  expect_identical(env$CONTINUOUS, list(Demographic = c("age", "bmi"), Procedure = "iv_opyrs"))
  expect_identical(env$CORR_VARS, c("age", "bmi"))
  expect_false(any(grepl("EDIT:", result$regions, fixed = TRUE)))
  expect_true(any(grepl("^CATEGORICAL: female, race_grp, hx_chf$", result$translated$text)))
  expect_true(any(grepl("Overall statistics", result$translated$reason, fixed = TRUE)))
  # ID_COL is never filled, and the report says why.
  expect_true(any(grepl("ID_COL stays NULL", result$ignored$reason, fixed = TRUE)))
  # The banner text goes into the job, not into a translated row.
  expect_false(any(grepl("Demographic", result$translated$text, fixed = TRUE)))
})

test_that("migrate_job() writes a dc-general job whose choices and data chunks run", {
  root <- migration_study_fixture()
  source <- file.path(root, "descriptive", "dc.general.sas")
  writeLines(general_sas(), source)
  job <- migrate_job(source, "cohort", "eda", root = root)
  expect_identical(basename(job), "dc.general.cohort.eda.qmd")
  lines <- readLines(job, warn = FALSE)
  expect_true('CORR_VARS <- c("age", "bmi")' %in% lines)
  expect_true("ID_COL <- NULL" %in% lines)
  # Every study choice the SAS settled lost its marker; the rest keep theirs.
  choices <- lines[seq(grep("^#\\| label: edit-study-choices$", lines), grep("^SURROGATE_C <- ", lines))]
  expect_false(any(grepl("EDIT: grouped categorical", choices, fixed = TRUE)))
  expect_true(any(grepl("EDIT: the binary group", choices, fixed = TRUE)))
  env <- list2env(list(.root = root, read_built = hvtiRutilities::read_built,
                       study_config = hvtiRutilities::study_config))
  withr::local_dir(root)
  chunk <- function(label) {
    start <- match(paste0("#| label: ", label), lines)
    end <- start + match("```", lines[-seq_len(start)])
    parse(text = lines[seq.int(start + 1L, end - 1L)])
  }
  eval(chunk("edit-study-choices"), env)
  capture.output(eval(chunk("tbl-data"), env))
  expect_identical(nrow(env$dc_data), 40L)
  report <- paste(readLines(sub("[.]qmd$", "-migration.md", job)), collapse = "\n")
  expect_match(report, "PROC FREQ list as SAS read it", fixed = TRUE)
  expect_false(grepl("Synthetic study", report, fixed = TRUE))
})

test_that("a macro defined but never called, or called in a comment, keeps its section's marker", {
  for (calls in list(c("%cdfs;", "%corr;"), c("* %freq;", "%cdfs;", "%corr;"))) {
    result <- general_run(general_sas(calls = calls))
    expect_false("dc-general-categorical" %in% names(result$regions))
    expect_true(all(c("dc-general-continuous", "dc-general-corr") %in% names(result$regions)))
    expect_true(any(grepl("CATEGORICAL: defined in a macro the job never calls", result$unresolved$reason, fixed = TRUE)))
  }
})

test_that("a %macro without its %mend leaves every later section unfilled", {
  lines <- general_sas()
  lines <- lines[-match("  %mend;", lines)]
  result <- general_run(lines)
  expect_identical(names(result$regions), "dc-general-data")
})

test_that("bare PROCs outside any macro migrate", {
  lines <- general_sas(calls = character())
  lines <- lines[!grepl("^  %(macro|mend)", lines)]
  env <- general_choices(general_run(lines))
  expect_identical(env$CONTINUOUS, list(Demographic = c("age", "bmi"), Procedure = "iv_opyrs"))
})

test_that("a list the converter cannot read exactly refuses its section alone", {
  cases <- list(
    spans = c("tables", "   /* Demographic *", "   female", "   /* Symptoms */", "   hx_chf", "  ;"),
    box_rule = c("tables", "   /********/", "   female", "  ;"),
    all = c("tables", "   /* Demographic */", "   _all_", "  ;"),
    missing = c("tables", "   /* Demographic */", "   female / missing", "  ;"),
    same_label = c("tables", "   /* Core health */", "   female", "   /* Core - health */", "   hx_chf", "  ;"),
    crosstab = c("tables", "   /* Demographic */", "   female*race_grp", "  ;"),
    prefix = c("tables", "   /* Demographic */", "   hx_:", "  ;"),
    option = c("tables", "   /* Demographic */", "   female / chisq", "  ;"),
    by = c("tables", "   /* Demographic */", "   female", "  ;", "by year;")
  )
  for (name in names(cases)) {
    result <- general_run(general_sas(freq = cases[[name]]))
    expect_false("dc-general-categorical" %in% names(result$regions), info = name)
    expect_true("dc-general-continuous" %in% names(result$regions), info = name)
    expect_true(any(grepl("^CATEGORICAL: ", result$unresolved$reason)), info = name)
  }
  # A list that opens with a name is not the template's skeleton: it is ad hoc work, listed for review.
  result <- general_run(general_sas(freq = c("tables female", "   /* Demographic */", "   race_grp", "  ;")))
  expect_false("dc-general-categorical" %in% names(result$regions))
  expect_true(any(grepl("^tables female", result$unresolved$text) & grepl("Not migrated", result$unresolved$reason)))
  # missprint is what the template draws anyway, and nocum changes nothing it shows.
  for (option in c("missprint", "nocum")) {
    result <- general_run(general_sas(freq = c("tables", "   /* Demographic */", paste("   female /", option), "  ;")))
    expect_identical(general_choices(result)$CATEGORICAL, list(Demographic = "female"), info = option)
  }
  # The reason is fixed text: the report masks the source excerpt, not the reason.
  result <- general_run(general_sas(freq = c("tables", "   /* Demographic */", "   female*race_grp", "  ;")))
  expect_false(any(grepl("race_grp", result$unresolved$reason, fixed = TRUE)))
})

test_that("an unclosed banner swallows the rest of the job, so nothing after it fills", {
  result <- general_run(general_sas(freq = c("tables", "   /* Demographic */", "   female", "   /* Symptoms", "  ;")))
  expect_false(any(c("dc-general-categorical", "dc-general-continuous") %in% names(result$regions)))
})

test_that("a VAR list takes no TABLES options", {
  result <- general_run(general_sas(cdfs = c("var", "   /* Demographic */", "   age / nocum", "  ;")))
  expect_false("dc-general-continuous" %in% names(result$regions))
  result <- general_run(general_sas(corr = c("var", "   age / missprint", "  ;")))
  expect_false("dc-general-corr" %in% names(result$regions))
})

test_that("a banner that reads as a commented-out variable keeps a marker, and a boxed banner is read for its words", {
  result <- general_run(general_sas(freq = c("tables", "   /* Demographic */", "   female", "   /* race_grp */",
                                             "   hx_chf", "  ;")))
  expect_match(result$regions[["dc-general-categorical"]], "EDIT: a banner reads as a variable commented out; check the SAS: race_grp")
  result <- general_run(general_sas(freq = c("tables", "   /**** Demographic ****/", "   female", "  ;")))
  expect_identical(general_choices(result)$CATEGORICAL, list(Demographic = "female"))
})

test_that("an identifier in a list keeps a marker", {
  result <- general_run(general_sas(freq = c("tables", "   /* Demographic */", "   female ccfid", "  ;")))
  expect_match(result$regions[["dc-general-categorical"]], "EDIT: identifies patients.*ccfid")
})

test_that("CORR_VARS is empty and marked when SAS ran no PROC CORR", {
  result <- general_run(general_sas(calls = c("%freq;", "%cdfs;")))
  expect_identical(general_choices(result)$CORR_VARS, character(0))
  expect_match(result$regions[["dc-general-corr"]], "EDIT: SAS ran no PROC CORR", fixed = TRUE)
})

test_that("two skeleton PROCs for one section keep its marker", {
  lines <- general_sas(extra = c("proc freq data=built;", "tables", "   /* Other */", "   hx_chf", "  ;", "run;"))
  result <- general_run(lines)
  expect_false("dc-general-categorical" %in% names(result$regions))
  expect_true(any(grepl("more than one PROC FREQ ran", result$unresolved$reason, fixed = TRUE)))
})

test_that("macro calls are read in order, through a wrapper and with arguments, and %IF stops the sections", {
  # A call before its definition runs nothing.
  lines <- general_sas(calls = "%cdfs;")
  lines <- c(lines[1:5], "%freq;", lines[-(1:5)])
  result <- general_run(lines)
  expect_false("dc-general-categorical" %in% names(result$regions))
  expect_true("dc-general-continuous" %in% names(result$regions))
  # A wrapper, and a call with an empty argument list.
  env <- general_choices(general_run(general_sas(calls = c("%macro all;", "%freq;", "%mend;", "%all;", "%cdfs ();"))))
  expect_identical(env$CATEGORICAL, list(Demographic = c("female", "race_grp"), `Cardiac comorbidity` = "hx_chf"))
  expect_identical(names(env$CONTINUOUS), c("Demographic", "Procedure"))
  # %IF decides at run time what SAS sees.
  result <- general_run(general_sas(calls = c("%macro all;", "%if &run %then %do;", "%freq;", "%end;", "%mend;",
                                              "%all;", "%cdfs;")))
  expect_identical(names(result$regions), "dc-general-data")
  expect_match(result$regions[["dc-general-data"]], "EDIT: resolve the registered dataset", fixed = TRUE)
})

test_that("a univariate option or a corr list the template cannot reproduce refuses that section", {
  result <- general_run(general_sas(univariate = "proc univariate normal data=built; id ccfid;"))
  expect_false("dc-general-continuous" %in% names(result$regions))
  result <- general_run(general_sas(corr = c("var", "   /* Demographic */", "   age bmi", "  ;", "with year;")))
  expect_false("dc-general-corr" %in% names(result$regions))
})

test_that("empty banners are dropped, repeated names kept once, and an empty list is empty", {
  result <- general_run(general_sas(
    freq = c("tables", "   /* A */", "   /* B */", "   female", "   /* A */", "   hx_chf female", "  ;"),
    corr = c("var", "   /* Demographic */", "   /* Outcome variables */", "  ;")
  ))
  env <- general_choices(result)
  expect_identical(env$CATEGORICAL, list(B = "female", A = "hx_chf"))
  expect_identical(env$CORR_VARS, character(0))
  expect_true(any(grepl("named more than once", result$translated$reason, fixed = TRUE)))
})

test_that("columns the registered data cannot confirm keep a marker", {
  result <- general_run(general_sas(freq = c("tables", "   /* Demographic */", "   female nyha_cl", "  ;"),
                                    corr = c("var", "   /* Demographic */", "   age", "  ;")))
  expect_match(result$regions[["dc-general-categorical"]], "EDIT: not in the registered dataset.*nyha_cl")
  expect_identical(general_choices(result)$CATEGORICAL, list(Demographic = c("female", "nyha_cl")))
  expect_false(grepl("EDIT:", result$regions[["dc-general-corr"]], fixed = TRUE))
})

test_that("the data set is selected from the one SET, and a job that changes it is marked", {
  result <- general_run(general_sas(data = "data built; set library.complete_cases;"))
  expect_identical(general_choices(result)$DATASET, "complete_cases")
  expect_false(grepl("EDIT:", result$regions[["dc-general-data"]], fixed = TRUE))

  for (data in list(c("data built; set library.built;", "  if age > 45;"),
                    c("data built; set library.built;", "  filename vars \"vars.sas\"; %inc vars; %vars;"),
                    c("data built; set library.built;", "  %include \"vars.sas\";"),
                    c("data built; set library.built;", "  %let cut = 45; %fixup; if age > 45;"),
                    c("options obs=10;", "data built; set library.built;"),
                    c("data built; set library.built;", "run;", "proc sort data=built nodupkey; by female; run;"),
                    c("data built; set library.built;", "run;", "data scratch work.built; set built; if age > 45; run;"))) {
    result <- general_run(general_sas(data = data))
    expect_identical(general_choices(result)$DATASET, "built", info = paste(data, collapse = " "))
    expect_match(result$regions[["dc-general-data"]], "EDIT: the SAS job changed its data", fixed = TRUE,
                 info = paste(data, collapse = " "))
    expect_true(any(grepl("changed the data|limits the rows", result$unresolved$reason)), info = paste(data, collapse = " "))
  }

  # The template's confidence-interval example writes another data set.
  extra <- c("data observed;", "  input dead n1 @@;", "  datalines;", "  0 30", "  1 10", "  ;",
             "proc freq; tables dead/binomial(level=2) alpha=0.32; weight n1/zeros; run;")
  result <- general_run(general_sas(extra = extra))
  expect_false(grepl("EDIT: the SAS job changed", result$regions[["dc-general-data"]], fixed = TRUE))
  expect_true(any(grepl("Not migrated", result$unresolved$reason, fixed = TRUE)))

  for (data in list("data built; set library.unknown_member;", "data built; set built2;",
                    "data built; set external.built;",
                    c("libname library \"../other\";", "data built; set library.built;"),
                    c("libname library \"/elsewhere/datasets\";", "data built; set library.built;"),
                    c("data built; set library.built;", "data more; set library.complete_cases;"))) {
    result <- general_run(general_sas(data = data))
    expect_identical(general_choices(result)$DATASET, NA_character_, info = paste(data, collapse = " "))
    expect_match(result$regions[["dc-general-data"]], "EDIT: resolve the registered dataset", fixed = TRUE)
  }
  # A PROC that reads another data set than the SET makes.
  # SAS reads the last data set made when a PROC names none, and a two-level name is another data set.
  # With no LIBNAME LIBRARY the SET cannot be matched.
  lines <- general_sas()
  result <- general_run(lines[!grepl("libname", lines, fixed = TRUE)])
  expect_identical(general_choices(result)$DATASET, NA_character_)
  # A server path counts when it ends in the study's own folder and datasets.
  root <- migration_study_fixture()
  lines <- sub("\"../datasets\"", paste0("\"/server/area/", basename(root), "/datasets/\""), general_sas(), fixed = TRUE)
  expect_identical(general_choices(general_run(lines, root))$DATASET, "built")
  # A LIBNAME engine, OPTIONS OBS=MAX and a wrapper called in the DATA step change nothing.
  result <- general_run(general_sas(data = c("libname library v9 \"../datasets\";", "options obs=max;",
                                             "%macro all;", "%mend;", "data built; set library.built;", "%all;")))
  expect_identical(general_choices(result)$DATASET, "built")
  expect_false(grepl("EDIT:", result$regions[["dc-general-data"]], fixed = TRUE))
  # The overall statistics count only when they read the cohort by name.
  lines <- sub("proc contents data=built;", "proc contents data=other;", general_sas(), fixed = TRUE)
  result <- general_run(lines)
  expect_true(any(grepl("^proc contents data=other", result$unresolved$text) &
                    grepl("Not migrated", result$unresolved$reason)))
  for (proc in c("proc freq data=other;", "proc freq;", "proc freq data=library.built;")) {
    lines <- sub("proc freq data=built;", proc, general_sas(), fixed = TRUE)
    result <- general_run(lines)
    expect_identical(general_choices(result)$DATASET, NA_character_, info = proc)
    expect_true("dc-general-categorical" %in% names(result$regions), info = proc)
  }
})

test_that("an ad hoc job with no skeleton PROC fills nothing but its data set", {
  lines <- c("libname library \"../datasets\";", "data built; set library.built;", "proc freq; tables female*repair;",
             "proc means n mean; class female; var age;", "run;")
  result <- general_run(lines)
  expect_identical(names(result$regions), "dc-general-data")
  expect_true(nrow(result$unresolved) >= 2L)
})
