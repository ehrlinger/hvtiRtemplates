gfup_migrate <- function(root) {
  migrate_job(file.path(root, "descriptive", "dc.gfup.sas"),
              "cohort", "eda", "dc", "gfup", root = root)
}

gfup_evidence <- function(root, extra = character()) {
  lines <- c(readLines(file.path(root, "descriptive", "dc.gfup.sas")), extra)
  list(root = root, source = data.frame(line = seq_along(lines), text = lines))
}

gfup_chunk <- function(job, label) {
  lines <- readLines(job, warn = FALSE)
  start <- match(paste0("#| label: ", setup_label(label)), lines)  # nolint: object_usage_linter.
  if (is.na(start)) stop("Missing chunk: ", label)
  end <- start + match("```", lines[-seq_len(start)])
  chunk_expression(lines[seq.int(start + 1L, end - 1L)], label)  # nolint: object_usage_linter.
}

gfup_env <- function(d) {
  list2env(list(dc_data = d, EVENT = "dead", FOLLOWUP = c("iv_dead", "iv_fup"),
                IDENTIFIER = NULL, MAX_REVIEW_ROWS = 2L), parent = globalenv())
}

test_that("dc-gfup extracts agreed fields with source evidence and keeps identifiers disabled", {
  root <- migration_study_fixture("dc-gfup")
  out <- gfup_migrate(root)
  txt <- readLines(out, warn = FALSE)
  expect_true('EVENT <- "dead"' %in% txt)
  expect_true('FOLLOWUP <- c("iv_dead", "iv_fup")' %in% txt)
  expect_true('DATASET <- "built"' %in% txt)
  expect_true("ANALYSIS_SET <- NULL" %in% txt)
  expect_true("IDENTIFIER <- NULL" %in% txt)
  expect_false(any(grepl("study_id", txt, fixed = TRUE)))
  result <- hvtiRtemplates:::.migrate_dc_gfup(gfup_evidence(root), txt)
  expect_true(all(c(8L, 9L, 10L, 12L) %in% result$translated$line))
  for (value in c("study_id", "%inc vars", "current=", "maxfup=", "stroke_time")) {
    expect_true(any(grepl(value, result$unresolved$text, fixed = TRUE)), info = value)
  }
  expect_false(any(grepl("study_id", result$translated$text, fixed = TRUE)))
  report <- readLines(sub("[.]qmd$", "-migration.md", out), warn = FALSE)
  expect_true(any(grepl("study_id", report, fixed = TRUE)))
  env <- new.env()
  env$.root <- root
  env$read_built <- hvtiRutilities::read_built
  env$study_config <- hvtiRutilities::study_config
  withr::local_dir(root)
  eval(gfup_chunk(out, "edit-study-choices"), env)
  capture.output(eval(gfup_chunk(out, "tbl-data"), env))
  capture.output(eval(gfup_chunk(out, "qc"), env))
  expect_identical(nrow(env$dc_data), 40L)
  expect_identical(env$cohort_counts, data.frame(full = 40L, event = 20L, censored = 20L, missing_event = 0L))
  tab <- env$followup_table
  expect_identical(tab$interval, rep(c("iv_dead", "iv_fup"), each = 3L))
  expect_identical(tab$patients, rep(c("All patients", "Event", "Censored"), 2L))
  expect_equal(tab$n, rep(c(40L, 20L, 20L), 2L))
})

test_that("dc-gfup rejects contradictory event evidence", {
  root <- migration_study_fixture("dc-gfup")
  for (extra in c("proc sort; by stroke; run;", "if stroke=0;")) {
    expect_error(hvtiRtemplates:::.migrate_dc_gfup(gfup_evidence(root, extra), character()), "contradictory event")
  }
})

test_that("dc-gfup QC reports literal summaries and caps private review rows", {
  d <- data.frame(dead = c(0, 1, NA, 0, 1, 0), iv_dead = c(NA, -1, 0, 1, 2, 3),
                  iv_fup = c(1, 2, 3, 4, 5, 6), local_id = letters[1:6])
  env <- gfup_env(d)
  code <- gfup_chunk(template_path("dc", "gfup"), "qc")
  review <- gfup_chunk(template_path("dc", "gfup"), "tbl-qc-review")
  output <- capture.output({
    eval(code, env)
    eval(review, env)
  })
  expect_identical(env$cohort_counts, data.frame(full = 6L, event = 2L, censored = 3L, missing_event = 1L))
  # One table, a row per interval and group. The negative and zero intervals
  # sit in different groups, and the zero one has no event status, so it
  # counts among all patients only.
  dead <- env$followup_table[env$followup_table$interval == "iv_dead", ]
  expect_identical(dead$patients, c("All patients", "Event", "Censored"))
  expect_equal(dead$n, c(5L, 2L, 2L))
  expect_equal(dead$missing, c(1L, 0L, 1L))
  expect_equal(dead$negative, c(1L, 1L, 0L))
  expect_equal(dead$zero, c(1L, 0L, 0L))
  expect_equal(dead[1L, c("min", "median", "mean", "max")],
               data.frame(min = -1, median = 1, mean = 1, max = 3), ignore_attr = TRUE)
  expect_equal(dead$sd[[1L]], sqrt(2.5))
  expect_identical(nrow(env$review_rows), 2L)
  expect_identical(names(env$review_rows), c("dead", "iv_dead", "iv_fup"))
  expect_false(any(grepl("local_id", output, fixed = TRUE)))
  env$IDENTIFIER <- "local_id"
  console <- utils::capture.output(capture.output({
    eval(code, env)
    eval(review, env)
  }), type = "message")
  # Listed on the console, and never in the report's table.
  expect_false("local_id" %in% names(env$review_rows))
  expect_true(any(grepl("local_id", console, fixed = TRUE)))
})

test_that("dc-gfup validates every field and row cap before summarizing", {
  code <- gfup_chunk(template_path("dc", "gfup"), "qc")
  d <- data.frame(dead = c(0, 1), iv_dead = c(1, 2), iv_fup = c(2, 3))
  cases <- list(
    list(field = "EVENT", value = "absent", error = "Unknown"),
    list(field = "EVENT", value = c("dead", "iv_dead"), error = "`event_col` must name one column"),
    list(field = "FOLLOWUP", value = "absent", error = "Unknown"),
    list(field = "FOLLOWUP", value = character(), error = "`time_cols` must name"),
    list(field = "IDENTIFIER", value = "absent", error = "Unknown"),
    list(field = "MAX_REVIEW_ROWS", value = 0, error = "positive integer"),
    list(field = "MAX_REVIEW_ROWS", value = 1.5, error = "positive integer"),
    list(field = "MAX_REVIEW_ROWS", value = c(1, 2), error = "positive integer"),
    list(field = "MAX_REVIEW_ROWS", value = NA, error = "positive integer"),
    list(field = "MAX_REVIEW_ROWS", value = Inf, error = "positive integer")
  )
  for (case in cases) {
    env <- gfup_env(d)
    env[[case$field]] <- case$value
    expect_error(eval(code, env), case$error)
  }
  env <- gfup_env(transform(d, dead = c(0, 2)))
  expect_error(eval(code, env), "binary")
  env <- gfup_env(transform(d, iv_fup = c("1", "2")))
  expect_error(eval(code, env), "numeric")
})

test_that("dc-gfup never promotes an ID field found in VAR evidence", {
  root <- migration_study_fixture("dc-gfup")
  evidence <- gfup_evidence(root, "proc print; var study_id iv_dead; run;")
  result <- hvtiRtemplates:::.migrate_dc_gfup(evidence, character())
  expect_false(any(grepl("study_id", result$regions, fixed = TRUE)))
  expect_false(any(grepl("study_id", result$translated$text, fixed = TRUE)))
  expect_true(any(grepl("study_id", result$unresolved$text, fixed = TRUE)))
})

test_that("dc-gfup handles multiline statements and quoted or commented scaffolding", {
  root <- migration_study_fixture("dc-gfup")
  source <- c("set built; title 'Evidence; by stroke; var wrong;';",
              "proc means; VaR iv_dead", "  iv_fup; BY dead; run;",
              "* by stroke;", "%* var wrong;", "/* by stroke; */", "if dead = 0;")
  evidence <- list(root = root, source = data.frame(line = seq_along(source), text = source))
  result <- hvtiRtemplates:::.migrate_dc_gfup(evidence, character())
  env <- new.env()
  eval(parse(text = result$regions[["dc-gfup-config"]]), env)
  expect_identical(env$EVENT, "dead")
  expect_identical(env$FOLLOWUP, c("iv_dead", "iv_fup"))
  expect_true(2L %in% result$translated$line)
  expect_true(any(grepl("Evidence; by stroke; var wrong;", result$unresolved$text, fixed = TRUE)))
  evidence <- gfup_evidence(root, "proc means; var maxfup; run;")
  result <- hvtiRtemplates:::.migrate_dc_gfup(evidence, character())
  eval(parse(text = result$regions[["dc-gfup-config"]]), env)
  expect_identical(env$FOLLOWUP, c("iv_dead", "iv_fup"))
})

test_that("dc-gfup keeps an unterminated block comment inactive through end of source", {
  root <- migration_study_fixture("dc-gfup")
  result <- hvtiRtemplates:::.migrate_dc_gfup(
    gfup_evidence(root, c("/* unfinished scaffold;", "by stroke; var wrong;")), character()
  )
  env <- new.env()
  eval(parse(text = result$regions[["dc-gfup-config"]]), env)
  expect_identical(env$EVENT, "dead")
  expect_identical(env$FOLLOWUP, c("iv_dead", "iv_fup"))
  expect_true(any(grepl("content withheld", result$unresolved$text, fixed = TRUE)))
  expect_false(any(grepl("by stroke; var wrong;", result$unresolved$text, fixed = TRUE)))
})

test_that("dc-gfup marks incomplete evidence without choosing defaults", {
  root <- migration_study_fixture("dc-gfup")
  source <- c("set absent;", "%inc vars;", "/* var interval; by status; */")
  result <- hvtiRtemplates:::.migrate_dc_gfup(
    list(root = root, source = data.frame(line = 1:3, text = source)), character()
  )
  env <- new.env()
  eval(parse(text = result$regions[["dc-gfup-data"]]), env)
  eval(parse(text = result$regions[["dc-gfup-config"]]), env)
  expect_identical(env$DATASET, NA_character_)
  expect_identical(env$EVENT, NA_character_)
  expect_identical(env$FOLLOWUP, character())
  expect_true(any(grepl("set absent", result$unresolved$text, fixed = TRUE)))
})

test_that("dc-gfup requires complete SET evidence before selecting registered data", {
  root <- migration_study_fixture("dc-gfup")
  for (extra in c("set other(obs=10);", "set complete_cases;", "set built(obs=10);", "set built;",
                  "if flag then set other;", "else set other;")) {
    result <- hvtiRtemplates:::.migrate_dc_gfup(gfup_evidence(root, extra), character())
    env <- new.env()
    eval(parse(text = result$regions[["dc-gfup-data"]]), env)
    expect_identical(env$DATASET, NA_character_, info = extra)
    expect_false(any(grepl("^set ", result$translated$text, ignore.case = TRUE)), info = extra)
    expect_true(extra %in% result$unresolved$text, info = extra)
  }
})

test_that("dc-gfup does not promote locally assigned event or interval fields", {
  root <- migration_study_fixture("dc-gfup")
  cases <- list(
    list(code = "if dead=0 then iv_dead=(close_date-dt_surg)/365.25;", event = "dead", followup = "iv_fup"),
    list(code = "dead=1-olddead;", event = NA_character_, followup = c("iv_dead", "iv_fup")),
    list(code = "if olddead=0 then dead=1; else dead=0;", event = NA_character_, followup = c("iv_dead", "iv_fup")),
    list(code = "if dead=1 then iv_fup=iv_dead; else iv_dead=0;", event = "dead", followup = character())
  )
  for (case in cases) {
    result <- hvtiRtemplates:::.migrate_dc_gfup(gfup_evidence(root, case$code), character())
    env <- new.env()
    eval(parse(text = result$regions[["dc-gfup-config"]]), env)
    expect_identical(env$EVENT, case$event, info = case$code)
    expect_identical(env$FOLLOWUP, case$followup, info = case$code)
    expect_true(any(grepl("not executed", result$unresolved$reason, fixed = TRUE)))
    affected <- if (is.na(case$event)) "event" else "interval"
    expect_true(any(grepl(paste0("assigned ", affected), result$unresolved$reason, fixed = TRUE)), info = case$code)
    expect_false(any(grepl("^if .* then|^else |^dead=", result$translated$text)), info = case$code)
  }
})

test_that("dc-gfup ignores assignment-like strings and comments", {
  root <- migration_study_fixture("dc-gfup")
  result <- hvtiRtemplates:::.migrate_dc_gfup(gfup_evidence(root, c(
    "title 'if dead=0 then iv_dead=0; if flag then set other;';", "/* if dead=0 then iv_fup=0; */", "* dead=0;"
  )), character())
  env <- new.env()
  eval(parse(text = result$regions[["dc-gfup-data"]]), env)
  eval(parse(text = result$regions[["dc-gfup-config"]]), env)
  expect_identical(env$DATASET, "built")
  expect_identical(env$EVENT, "dead")
  expect_identical(env$FOLLOWUP, c("iv_dead", "iv_fup"))
})

test_that("dc-gfup dataset selection refuses a set cut from another dataset and reads named data", {
  root <- migration_study_fixture("dc-gfup")
  code <- gfup_chunk(template_path("dc", "gfup"), "tbl-data")
  assignments <- vapply(code, function(x) {
    is.call(x) && identical(x[[1L]], quote(`<-`)) && as.character(x[[2L]]) %in% c("DATASET", "ANALYSIS_SET")
  }, logical(1))
  code <- code[!assignments]
  env <- list2env(list(.root = root, DATASET = "complete_cases", ANALYSIS_SET = "eda",
                       WHERE = NULL, ID = "ccfid", KEY = "ccfid",
                       JOIN = NULL, JOIN_VARS = NULL, REDUCE = NULL, JOIN_KEY = NULL,
                       read_built = hvtiRutilities::read_built, study_config = hvtiRutilities::study_config))
  withr::local_dir(root)
  expect_error(eval(code, env), "written from the study dataset")
  env$ANALYSIS_SET <- NULL
  capture.output(eval(code, env))
  expect_identical(nrow(env$dc_data), 24L)
  evidence <- gfup_evidence(root)
  evidence$source$text <- sub("set built;", "set complete_cases;", evidence$source$text, fixed = TRUE)
  result <- hvtiRtemplates:::.migrate_dc_gfup(evidence, character())
  eval(parse(text = result$regions[["dc-gfup-data"]]), env)
  expect_identical(env$DATASET, "complete_cases")
})

test_that("dc-gfup reports empty and missing-only cohorts without fictitious subset rows", {
  code <- gfup_chunk(template_path("dc", "gfup"), "qc")
  for (n in c(0L, 2L)) {
    env <- gfup_env(data.frame(dead = rep(NA_real_, n), iv_dead = rep(NA_real_, n), iv_fup = rep(NA_real_, n)))
    expect_no_warning(capture.output(eval(code, env)))
    tab <- env$followup_table
    expect_equal(tab$n[tab$patients != "All patients"], c(0, 0, 0, 0))
    expect_true(all(is.na(tab$min[tab$patients == "All patients"])))
    expect_identical(nrow(env$review_rows), n)
  }
})

test_that("dc-gfup retains optional event-coding cross-tabs with field checks", {
  local_child_chunks()
  code <- gfup_chunk(template_path("dc", "gfup"), "checks")
  env <- list2env(list(dc_data = data.frame(dead = c(0, 1, NA), event_source = c(0, 1, NA)),
                       CHECKS = list(c("dead", "event_source")),
                       job_data = list(record = structure(list(), selection = list(id = "ccfid", key = "ccfid")))))
  output <- capture.output(eval(code, env))
  expect_true(any(grepl("NA", output, fixed = TRUE)))
  env$CHECKS <- list(c("dead", "missing_field"))
  expect_error(eval(code, env), "Unknown")
})
