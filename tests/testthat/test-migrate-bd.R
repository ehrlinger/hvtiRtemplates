# The bd converter reads a build job's `if ... then delete` statements into
# EXCLUDE. Every SAS job here is synthetic and written by the test.

bd_migrate <- function(sas, .local_envir = parent.frame()) {
  root <- migration_study_fixture(.local_envir = .local_envir)  # nolint: object_usage_linter.
  path <- file.path(root, "datasets", "bd.data.sas")
  writeLines(sas, path)
  job <- suppressMessages(migrate_job(path, "data", "build", prefix = "bd", root = root))
  list(job = readLines(job, warn = FALSE), report = readLines(sub("[.]qmd$", "-migration.md", job), warn = FALSE))
}

bd_region <- function(lines, name) {
  first <- match(paste0("# MIGRATE-BEGIN: ", name), trimws(lines))
  last <- match(paste0("# MIGRATE-END: ", name), trimws(lines))
  lines[seq.int(first + 1L, last - 1L)]
}

bd_template_region <- function(name) bd_region(readLines(template_path("bd"), warn = FALSE), name)

bd_exclude <- function(lines) {
  env <- new.env()
  eval(parse(text = bd_region(lines, "bd-exclude")), env)
  env$EXCLUDE
}

bd_section <- function(report, title) {
  at <- match(paste0("## ", title), report)
  end <- at + match(TRUE, startsWith(report[-seq_len(at)], "## "))
  report[seq.int(at + 1L, if (is.na(end)) length(report) else end - 1L)]
}

bd_lines <- function(section) as.integer(sub("^- line=([0-9]+);.*$", "\\1", grep("^- line=[0-9]+;", section, value = TRUE)))

bd_reasons <- function(report) sub("^.*; reason=", "", grep("; reason=", report, value = TRUE))

bd_step <- function(...) {
  c("* A synthetic build job;",
    "libname mst '/data/master';",
    "data built;",
    "  set mst.built_20200101;",
    ...,
    "run;")
}

test_that(".bd_condition writes each SAS comparison to give SAS's answer for a missing value", {
  cases <- c(
    "age < 18" = "(is.na(age) | age < 18)",
    "age lt 18" = "(is.na(age) | age < 18)",
    "age <= 18" = "(is.na(age) | age <= 18)",
    "age le 18" = "(is.na(age) | age <= 18)",
    "age > 80" = "(!is.na(age) & age > 80)",
    "age GT 80" = "(!is.na(age) & age > 80)",
    "age >= 80" = "(!is.na(age) & age >= 80)",
    "age ge 80" = "(!is.na(age) & age >= 80)",
    "nyha = 4" = "nyha %in% 4",
    "nyha eq 4" = "nyha %in% 4",
    "nyha ne 4" = "!(nyha %in% 4)",
    "nyha ^= 4" = "!(nyha %in% 4)",
    "nyha ~= 4" = "!(nyha %in% 4)",
    "ef = ." = "is.na(ef)",
    "ef ne ." = "!is.na(ef)",
    "sex = ' '" = "sex %in% c(NA, \"\")",
    "sex ne ''" = "!(sex %in% c(NA, \"\"))",
    "sex = 'F'" = "sex %in% \"F\"",
    "sex = \"F\"" = "sex %in% \"F\"",
    "nyha in (3, 4)" = "nyha %in% c(3, 4)",
    "nyha not in (1,2)" = "!(nyha %in% c(1, 2))",
    "missing(ef)" = "(is.na(ef) | ef %in% \"\")",
    "18 > age" = "(is.na(age) | age < 18)",
    "80 <= age" = "(!is.na(age) & age >= 80)",
    "4 = nyha" = "nyha %in% 4",
    "dt_surg < '01jan2000'd" = "(is.na(dt_surg) | dt_surg < as.Date(\"2000-01-01\"))",
    "dt_surg ge '1FEB2001'D" = "(!is.na(dt_surg) & dt_surg >= as.Date(\"2001-02-01\"))",
    "AGE < 18 and EF > 80" = "(is.na(age) | age < 18) & (!is.na(ef) & ef > 80)",
    "age < 18 | ef > 80" = "(is.na(age) | age < 18) | (!is.na(ef) & ef > 80)",
    "not (age > 18)" = "!((!is.na(age) & age > 18))",
    "^missing(ef)" = "!(is.na(ef) | ef %in% \"\")",
    "a = 1 and (b = 2 or c > 3)" = "a %in% 1 & (b %in% 2 | (!is.na(c) & c > 3))",
    "x = -1.5" = "x %in% -1.5",
    "x = 'it''s'" = "x %in% \"it's\"",
    "sex in ('X', ' ')" = "sex %in% c(\"X\", NA, \"\")",
    "sex not in (' ')" = "!(sex %in% c(NA, \"\"))"
  )
  for (sas in names(cases)) expect_identical(.bd_condition(sas), cases[[sas]], info = sas)
})

test_that(".bd_condition refuses what it cannot translate exactly", {
  refused <- c(
    "not age > 18",          # SAS reads (not age) > 18
    "age < &cutoff",         # a macro variable
    "a = 1 &flag = 2",       # a macro variable that would otherwise read as `and`
    "first.ccfid",           # BY-group flags
    "age < weight",          # two columns
    "age + 1 > 99",          # arithmetic
    "year(dt_surg) < 2000",  # a function other than missing()
    "x = .a",                # a special missing value
    "sex < 'M'",             # string ordering is blank-padded in SAS
    "age < 18 or 80",        # a bare value
    "nyha in (1:3)",         # a range
    "nyha in (1, 'a')",      # mixed literal types
    "dt_surg < '31feb2000'd", # not a date
    "_n_ > 1",               # a SAS automatic variable
    "next = 1",              # a name R reserves
    "age < 18 and",
    "(age < 18",
    ""
  )
  for (sas in refused) expect_null(.bd_condition(sas), info = sas)
})

test_that("bd ignores comments, libnames and the describing procs, and reports the rest", {
  out <- bd_migrate(c(bd_step("  iv_dead = dt_dead - dt_surg;", "  if age < 18 then delete;"),
                      "proc contents data=built; run;", "proc means data=built;", "  var age;", "run;"))
  ignored <- bd_lines(bd_section(out$report, "Ignored"))
  expect_true(all(c(1L, 2L, 4L, 8L, 9L, 10L, 11L) %in% ignored))
  expect_true(all(c(3L, 5L, 7L) %in% bd_lines(bd_section(out$report, "Unresolved"))))
})

# The tests above are cheap and run everywhere, CRAN included. The rest of this file is among the slowest in a
# CRAN-mode check, so it runs only with NOT_CRAN=true, as on CI and in devtools::test(), to keep
# R CMD check --as-cran under CRAN's 10-minute budget.
testthat::skip_on_cran()

test_that("bd migrates the master step's deletes into EXCLUDE rules that delete what SAS deleted", {
  out <- bd_migrate(bd_step(
    "  if age < 18 then delete;",
    "  if ef > 80 then delete;",
    "  if sex = ' ' then delete;",
    "  if nyha ne 4 and nyha ne . then delete;",
    "  if dt_surg < '01jan2000'd or missing(dt_surg) then delete;",
    "  if 90 <= age then delete;"
  ))
  rules <- bd_exclude(out$job)
  expect_length(rules, 6L)
  expect_identical(vapply(rules, function(f) eval(f[[3L]]), ""), paste("SAS rule", 1:6))
  rows <- data.frame(
    age = c(10, NA, 30, 95, 50),
    ef = c(NA, 50, 85, 20, 60),
    sex = c("F", NA, "M", "", "M"),
    nyha = c(3, NA, 4, 1, 4),
    dt_surg = as.Date(c("1999-06-01", NA, "2005-01-01", "2010-01-01", "2001-03-04"))
  )
  # What SAS deletes, rule by rule: a missing value compares lower than every
  # number and a blank string is missing.
  sas <- list(
    c(TRUE, TRUE, FALSE, FALSE, FALSE),
    c(FALSE, FALSE, TRUE, FALSE, FALSE),
    c(FALSE, TRUE, FALSE, TRUE, FALSE),
    c(TRUE, FALSE, FALSE, TRUE, FALSE),
    c(TRUE, TRUE, FALSE, FALSE, FALSE),
    c(FALSE, FALSE, FALSE, TRUE, FALSE)
  )
  for (k in seq_along(rules)) {
    expect_identical(eval(rules[[k]][[2L]], rows), sas[[k]], info = paste("rule", k))
  }
})

test_that("bd marks the reasons and shows each SAS statement above its rule", {
  out <- bd_migrate(bd_step("  if age < 18 then delete;", "  if ef > 80 then delete;"))
  region <- bd_region(out$job, "bd-exclude")
  expect_length(grep("^# EDIT: name each rule's reason", region), 1L)
  expect_false(any(grepl("^# EDIT: who is excluded", region)))
  expect_identical(grep("^  # SAS: ", region, value = TRUE),
                   c("  # SAS: if age < 18 then delete;", "  # SAS: if ef > 80 then delete;"))
  # The template's notes on rules naming patients stay.
  expect_true(any(grepl("a rule naming a patient stays in this file", region, fixed = TRUE)))
})

test_that("bd names the SAS master beside MASTER and keeps its marker", {
  out <- bd_migrate(bd_step("  if age < 18 then delete;"))
  region <- bd_region(out$job, "bd-master")
  expect_true("# The SAS job read its master as mst.built_20200101, through SET." %in% region)
  expect_true(any(startsWith(region, "# EDIT: the master snapshot")))
  expect_identical(grep("^MASTER <-", region, value = TRUE), grep("^MASTER <-", bd_template_region("bd-master"), value = TRUE))
})

test_that("an untranslatable rule stays as a commented EDIT: beside the rules that translate", {
  out <- bd_migrate(bd_step(
    "  if age < 18 then delete;",
    "  if age + 1 > 99 then delete;",
    "  if ef > 80 then delete;",
    "  if year(dt_surg) < 2000 then delete;"
  ))
  region <- bd_region(out$job, "bd-exclude")
  expect_identical(grep("^  # EDIT: port SAS rule", region, value = TRUE), c(
    "  # EDIT: port SAS rule 2 by hand: if age + 1 > 99 then delete;",
    "  # EDIT: port SAS rule 4 by hand: if year(dt_surg) < 2000 then delete;"
  ))
  rules <- bd_exclude(out$job)
  expect_identical(vapply(rules, function(f) eval(f[[3L]]), ""), c("SAS rule 1", "SAS rule 3"))
  unresolved <- bd_section(out$report, "Unresolved")
  expect_true(all(c(6L, 8L) %in% bd_lines(unresolved)))
  expect_identical(bd_lines(bd_section(out$report, "Translated")), c(5L, 7L))
})

test_that("a master step whose every delete is untranslatable still writes a list", {
  out <- bd_migrate(bd_step("  if age + 1 > 99 then delete;"))
  expect_identical(bd_exclude(out$job), list())
  expect_length(grep("^  # EDIT: port SAS rule 1 by hand", bd_region(out$job, "bd-exclude")), 1L)
})

test_that("deletes under a further condition, in another step or in a macro are left for review", {
  out <- bd_migrate(c(
    "libname mst '/data/master';",
    "data built;",
    "  set mst.built;",
    "  if age < 18 then delete;",
    "  if dt_surg = . then do;",
    "    delete;",
    "  end;",
    "  if ef > 80 then output; else if ef < 10 then delete;",
    "  if redo then do; if bmi < 15 then delete; end;",
    "  %macro drop; if bmi > 60 then delete; %mend;",
    "  %if &strict %then %do; if nyha = 4 then delete; %end;",
    "run;",
    "data other;",
    "  set built;",
    "  if age > 90 then delete;",
    "run;"
  ))
  rules <- bd_exclude(out$job)
  expect_identical(vapply(rules, function(f) deparse(f[[2L]]), ""), "(is.na(age) | age < 18)")
  unresolved <- bd_section(out$report, "Unresolved")
  reason_at <- function(line) sub("^.*; reason=", "", grep(paste0("^- line=", line, ";"), unresolved, value = TRUE))
  expect_match(reason_at(6L), "inside a DO block or after ELSE")
  expect_match(reason_at(8L), "inside a DO block or after ELSE")
  expect_match(reason_at(9L), "inside a DO block or after ELSE")
  expect_match(reason_at(10L), "%MACRO definition")
  expect_match(reason_at(11L), "%MACRO definition")
  expect_match(reason_at(15L), "outside the DATA step that reads the master")
  expect_identical(bd_lines(bd_section(out$report, "Translated")), 4L)
})

test_that("a delete in a SELECT, an iterative DO or after a top-level ELSE is left for review", {
  out <- bd_migrate(bd_step(
    "  select (grp); when ('A') do; x = 1; end; otherwise do; if age < 18 then delete; end; end;",
    "  if redo then do i = 1 to 2; if bmi < 15 then delete; end;",
    "  if ef > 80 then x = 1; else delete;",
    "  if nyha = 4 then delete;"
  ))
  rules <- bd_exclude(out$job)
  expect_identical(vapply(rules, function(f) deparse(f[[2L]]), ""), "nyha %in% 4")
  unresolved <- bd_section(out$report, "Unresolved")
  for (line in 5:7) {
    expect_match(sub("^.*; reason=", "", grep(paste0("^- line=", line, ";"), unresolved, value = TRUE)),
                 "inside a DO block or after ELSE", info = line)
  }
})

test_that("a rule the step changes before it is kept for a hand port", {
  out <- bd_migrate(bd_step(
    "  age = age / 12;",
    "  if age < 18 then delete;",
    "  if ef > 80 then delete;"
  ))
  region <- bd_region(out$job, "bd-exclude")
  expect_length(grep("^  # EDIT: port SAS rule 1 by hand", region), 1L)
  expect_identical(vapply(bd_exclude(out$job), function(f) eval(f[[3L]]), ""), "SAS rule 2")
  renamed <- bd_migrate(c("libname mst '/data/master';", "data built;", "  set mst.built(rename = (old_age = age));",
                          "  if age < 18 then delete;", "  if ef > 80 then delete;", "run;"))
  expect_length(bd_exclude(renamed$job), 1L)
  jumped <- bd_migrate(bd_step("  if keep = 1 then return;", "  if ef > 80 then delete;"))
  expect_identical(bd_exclude(jumped$job), list())
})

test_that("a column changed under a condition, or by any writing statement, keeps its rule for a hand port", {
  writers <- c(
    "  if flag = 1 then age = 10;",
    "  if flag = 1 then x = 1; else age = 10;",
    "  if flag = 1 then if redo then age = 10;",
    "  if flag = 1 then do; age = 10; end;",
    "  age + 1;",
    "  retain age;",
    "  array vals{2} age ef; vals{1} = 10;",
    "  merge extra;",
    "  rename age_adj = age;"
  )
  for (w in writers) {
    out <- bd_migrate(bd_step(w, "  if age < 18 then delete;"))
    expect_identical(bd_exclude(out$job), list(), info = w)
  }
  # A statement that only reads the column, or formats it, does not change it.
  for (r in c("  iv = age * 2;", "  format age 8.;", "  if age > 99 then flag = 1;")) {
    out <- bd_migrate(bd_step(r, "  if age < 18 then delete;"))
    expect_length(bd_exclude(out$job), 1L)
  }
})

test_that("a string literal keeps its own spacing", {
  out <- bd_migrate(bd_step("  if sex = 'A  B' then delete;"))
  expect_identical(deparse(bd_exclude(out$job)[[1L]][[2L]]), "sex %in% \"A  B\"")
  expect_true("  # SAS: if sex = 'A  B' then delete;" %in% bd_region(out$job, "bd-exclude"))
})

test_that("a name R cannot write leaves its rule for review rather than stopping the migration", {
  out <- bd_migrate(bd_step("  if _n_ > 1 then delete;", "  if ef > 80 then delete;"))
  expect_length(bd_exclude(out$job), 1L)
  expect_length(grep("^  # EDIT: port SAS rule 1 by hand", bd_region(out$job, "bd-exclude")), 1L)
})

test_that("a semicolon on a line of its own is reported with its statement", {
  out <- bd_migrate(bd_step("  if age < 18 then delete", ";"))
  expect_identical(bd_lines(bd_section(out$report, "Translated")), 5:6)
})

test_that("with no master step, or two, EXCLUDE keeps the template's text", {
  none <- bd_migrate(c("data built;", "  set work.cohort;", "  if age < 18 then delete;", "run;"))
  expect_identical(bd_region(none$job, "bd-exclude"), bd_template_region("bd-exclude"))
  expect_identical(bd_region(none$job, "bd-master"), bd_template_region("bd-master"))
  expect_true(any(grepl("No DATA step reads the master", bd_section(none$report, "Unresolved"))))
  expect_length(bd_lines(bd_section(none$report, "Translated")), 0L)

  two <- bd_migrate(c(
    "data a;", "  set mst.built;", "  if age < 18 then delete;", "run;",
    "data b;", "  set mst.built_20200101;", "  if ef > 80 then delete;", "run;"
  ))
  expect_identical(bd_region(two$job, "bd-exclude"), bd_template_region("bd-exclude"))
  expect_true(any(grepl("Several DATA steps read the master", bd_section(two$report, "Unresolved"))))
})

test_that("a master step with no delete keeps the template's EXCLUDE", {
  out <- bd_migrate(bd_step("  iv_dead = dt_dead - dt_surg;"))
  expect_identical(bd_region(out$job, "bd-exclude"), bd_template_region("bd-exclude"))
  expect_true(any(grepl("has no top-level `if ... then delete`", bd_section(out$report, "Unresolved"), fixed = TRUE)))
})

test_that("a subsetting IF and a WHERE are reported, not translated", {
  out <- bd_migrate(bd_step("  where age >= 18;", "  if ef > 20;", "  if age < 18 then delete;"))
  expect_length(bd_exclude(out$job), 1L)
  unresolved <- bd_section(out$report, "Unresolved")
  expect_length(grep("subsetting IF or a WHERE", unresolved), 2L)
})

test_that("bd does not read a delete in a comment or a string, and splits statements outside quotes", {
  out <- bd_migrate(bd_step(
    "  /* if age < 18 then delete; */",
    "  * if ef > 80 then delete;",
    "  label note = 'a; if bmi > 60 then delete; b';",
    "  if age < 18 then delete;"
  ))
  expect_length(bd_exclude(out$job), 1L)
  expect_identical(bd_lines(bd_section(out$report, "Translated")), 8L)
})

test_that("a statement sharing a line with a delete makes the line unresolved", {
  out <- bd_migrate(bd_step("  if age < 18 then delete; bmi = wt / ht;"))
  expect_length(bd_exclude(out$job), 1L)
  expect_length(bd_lines(bd_section(out$report, "Translated")), 0L)
  expect_true(5L %in% bd_lines(bd_section(out$report, "Unresolved")))
})

test_that("bd withholds DATALINES and never quotes the source in a reason", {
  out <- bd_migrate(c(
    "data ids;", "  input ccfid;", "  datalines;", "4711", "4712", ";", "run;",
    bd_step("  if ccfid in (1234567, 7654321) then delete;", "  if sex = 'Zebra' then delete;")
  ))
  # DATALINES are withheld; an ID in a rule is a digit run the report masks.
  expect_false(any(grepl("4711|1234567|7654321|Zebra", out$report)))
  expect_false(any(grepl("ccfid|sex|built_2020", bd_reasons(out$report))))
  expect_true(any(grepl("EDIT: review withheld SAS source", out$job, fixed = TRUE)))
  expect_length(bd_exclude(out$job), 2L)
})

test_that("every bd region parses and the job keeps its other markers", {
  out <- bd_migrate(bd_step("  if age < 18 then delete;"))
  expect_no_error(parse(text = bd_region(out$job, "bd-exclude")))
  expect_true(any(grepl("^# EDIT: the master columns", out$job)))
})
