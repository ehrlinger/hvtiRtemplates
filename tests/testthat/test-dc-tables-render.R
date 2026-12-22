# dc-tables end to end with the %summarytable shape: %stddiff's difference
# beside the p-value, mean +/- SD for named variables, the report's table in the
# report style, and the Word table in the manuscript style shown beneath it.

dc_tables_study <- function(.local_envir = parent.frame(), extra = NULL) {
  root <- file.path(withr::local_tempdir(.local_envir = .local_envir), "dc-tables-study")
  suppressMessages(hvtiRutilities::study_setup(root, study = "dc-tables render", study_tracker_id = 1L, renv = FALSE))
  n <- 60L
  built <- data.frame(
    ccfid = seq_len(n),
    grp = rep(c(0L, 1L), length.out = n),
    age = 50 + (seq_len(n) * 7L) %% 31L,
    creat = round(exp(((seq_len(n) * 3L) %% 17L) / 8), 2),
    female = (seq_len(n) * 5L) %% 3L == 0L,
    # Two events in sixty: expected cells under 5, so this row is Fisher's.
    redo = seq_len(n) %in% c(7L, 40L),
    nyha = 1L + (seq_len(n) * 11L) %% 4L,
    race = c("W", "B", "W", "O", "W")[1L + seq_len(n) %% 5L]
  )
  if (!is.null(extra)) built <- cbind(built, extra)
  utils::write.csv(built, file.path(hvtiRutilities::study_dir("datasets", root), "built.csv"), row.names = FALSE)
  suppressWarnings(suppressMessages(hvtiRutilities::register_data(root = root, file = "built.csv")))
  root
}

set_choice <- function(lines, name, value) {
  at <- grep(paste0("^", name, " +<- "), lines)
  stopifnot(length(at) == 1L)
  lines[at] <- paste(name, "<-", value)
  lines
}

test_that("dc-tables renders %stddiff's difference and saves the table it shows", {
  skip_on_cran()
  skip_if_not_installed("quarto")
  skip_if_not_installed("hvtiRpropensity")
  skip_if(utils::packageVersion("hvtiRtables") < "1.0.9", "needs hvtiRtables >= 1.0.9")
  withr::local_envvar(HVTI_TEMPLATE_STRICT = NA)
  root <- dc_tables_study()
  job <- add_job("dc", "cohort", "tables", qualifier = "tables", root = root)
  lines <- readLines(job, warn = FALSE)
  lines <- set_choice(lines, "BY", '"grp"')
  lines <- set_choice(lines, "CONTINUOUS", 'c("age", "creat")')
  lines <- set_choice(lines, "BINARY", 'c("female", "redo")')
  lines <- set_choice(lines, "CATEGORICAL", 'c("nyha", "race")')
  lines <- set_choice(lines, "COMPARE", '"pvalue"')
  lines <- set_choice(lines, "MEAN_SD", '"age"')
  lines <- set_choice(lines, "ORDINAL", '"nyha"')
  lines <- set_choice(lines, "STDDIFF", "TRUE")
  # ABBREVIATIONS is left empty: the group default list expands NYHA, and the
  # Key is built from what the table prints, so it must define NYHA anyway.
  lines <- set_choice(lines, "GROUPS", paste0('list(Demography = c("age", "female", "race", "redo"), ',
                                              'Clinical = c("creat", "nyha"))'))
  # The study's table labels and level text, read only when the table is drawn.
  # NYHA is printed in a label, so the table's Key must define it.
  writeLines(c("creat: \"Creatinine (mg/dL)\"", "nyha: \"NYHA class\""), file.path(root, "table_labels.yml"))
  writeLines(c("nyha:", "  1: I", "  2: II", "  3: III", "  4: IV"), file.path(root, "value_labels.yml"))
  # Worked markers, as helper-rm.R does, so the render is the same draft or final.
  writeLines(gsub("EDIT:", "REVIEWED:", lines, fixed = TRUE), job)

  rendered <- tryCatch(quarto::quarto_render(job, execute_dir = dirname(job), quiet = TRUE),
                       error = function(e) e)
  # A quiet render's error says only that quarto failed; render again aloud so
  # the log names the chunk and the cause.
  if (inherits(rendered, "error")) quarto::quarto_render(job, execute_dir = dirname(job), quiet = FALSE)

  html <- paste(readLines(sub("[.]qmd$", ".html", job), warn = FALSE), collapse = "\n")
  # The report, not its folded source: the code carries the same label and
  # would match even if the table lost its column.
  html <- gsub("(?s)<pre[^>]*>.*?</pre>", "", html, perl = TRUE)
  expect_match(html, "Std. Diff. (%)", fixed = TRUE)
  # The report prints the flextable that is saved, not gtsummary's working
  # object, whose cells carry the internal "N ||| stat" sentinel.
  expect_false(grepl("|||", html, fixed = TRUE))
  # A Fisher row's double dagger is explained in the report, as in the .docx.
  expect_match(html, "\u2021", fixed = TRUE)
  expect_match(html, "Fisher exact test.", fixed = TRUE)
  # The abbreviation key the .docx carries is in the report too.
  expect_match(html, "Key:", fixed = TRUE)
  expect_match(html, "New York Heart Association", fixed = TRUE)
  # Both tables are in the report: the report style's count note, and the Word
  # table's, which the manuscript style words differently.
  expect_match(html, "Number of non-missing values.", fixed = TRUE)
  expect_match(html, "Patients with non-missing data.", fixed = TRUE)
  docx <- list.files(hvtiRutilities::study_dir("documents", root), pattern = "[.]docx$",
                     recursive = TRUE, full.names = TRUE)
  expect_length(docx, 1L)
  expect_identical(nrow(hvtiRtables::hv_check_docx(docx, style = "manuscript")), 0L)
  doc <- officer::docx_summary(officer::read_docx(docx))
  expect_identical(doc$text[doc$content_type == "paragraph"][[1L]], "Table 1. Patient characteristics")
  cells <- doc$text[doc$content_type == "table cell"]
  expect_true(all(c("Creatinine (mg/dL)", "I", "II", "III", "IV") %in% cells))
  # OVERALL is TRUE as shipped, so the whole cohort has a column beside the groups.
  expect_true(any(grepl("^Overall", cells)))
  # The report says what it relabeled, and the file what built it.
  expect_match(html, "The labels and levels this table prints in place of the dataset", fixed = TRUE)
  expect_match(html, "table_labels.yml", fixed = TRUE)
  props <- officer::doc_properties(officer::read_docx(docx))
  expect_match(props$value[props$tag == "hvti_job"], "[.]qmd$")
  expect_identical(props$value[props$tag == "hvti_status"], "final")
  expect_match(props$value[props$tag == "hvti_hvtiRtemplates"], as.character(utils::packageVersion("hvtiRtemplates")),
               fixed = TRUE)
})

test_that("dc-tables shows PROP_CI's intervals and saves them in a report-style Word table", {
  skip_on_cran()
  skip_if_not_installed("quarto")
  skip_if(utils::packageVersion("hvtiRtables") < "1.0.13", "needs hvtiRtables >= 1.0.13")
  withr::local_envvar(HVTI_TEMPLATE_STRICT = NA)
  root <- dc_tables_study()
  job <- add_job("dc", "cohort", "tables", qualifier = "tables", root = root)
  lines <- readLines(job, warn = FALSE)
  lines <- set_choice(lines, "BY", '"grp"')
  lines <- set_choice(lines, "CONTINUOUS", '"age"')
  lines <- set_choice(lines, "BINARY", 'c("female", "redo")')
  lines <- set_choice(lines, "CATEGORICAL", '"race"')
  lines <- set_choice(lines, "PROP_CI", '"wilson"')
  lines <- set_choice(lines, "WORD_STYLE", '"report"')
  lines <- set_choice(lines, "GROUPS", 'list(Demography = c("age", "female", "race", "redo"))')
  writeLines(gsub("EDIT:", "REVIEWED:", lines, fixed = TRUE), job)

  rendered <- tryCatch(quarto::quarto_render(job, execute_dir = dirname(job), quiet = TRUE),
                       error = function(e) e)
  if (inherits(rendered, "error")) quarto::quarto_render(job, execute_dir = dirname(job), quiet = FALSE)

  html <- paste(readLines(sub("[.]qmd$", ".html", job), warn = FALSE), collapse = "\n")
  html <- gsub("(?s)<pre[^>]*>.*?</pre>", "", html, perl = TRUE)
  # The note names the method, and the Word table's caption names its style.
  expect_match(html, "Wilson score intervals", fixed = TRUE)
  expect_match(html, "The table as saved to Word, in the report style", fixed = TRUE)
  # The report shows SHOW_VARIABLE's column, and the Word preview, which
  # follows its caption, does not: the .docx leaves it out.
  word_part <- strsplit(html, "The table as saved to Word", fixed = TRUE)[[1L]]
  expect_length(word_part, 2L)
  expect_match(word_part[[1L]], ">Variable<", fixed = TRUE)
  expect_false(grepl(">Variable<", word_part[[2L]], fixed = TRUE))
  docx <- list.files(hvtiRutilities::study_dir("documents", root), pattern = "[.]docx$",
                     recursive = TRUE, full.names = TRUE)
  expect_length(docx, 1L)
  expect_identical(nrow(hvtiRtables::hv_check_docx(docx, style = "report")), 0L)
  doc <- officer::docx_summary(officer::read_docx(docx))
  expect_identical(doc$text[doc$content_type == "paragraph"][[1L]], "Table 1. Patient characteristics")
  # The interval column reached the file, with the note that says what it is.
  expect_true(any(grepl("95% CI", doc$text[doc$content_type == "table cell"], fixed = TRUE)))
  expect_true(any(grepl("Wilson score intervals", doc$text, fixed = TRUE)))
})

test_that("dc-tables left at GROUPS NULL reports the ODS list's columns the data has", {
  skip_on_cran()
  skip_if_not_installed("quarto")
  withr::local_envvar(HVTI_TEMPLATE_STRICT = NA)
  # dead is on the ODS list and never recorded: it is named, and the rest still draws.
  root <- dc_tables_study(extra = data.frame(dead = NA))
  job <- add_job("dc", "cohort", "tables", qualifier = "tables", root = root)
  lines <- readLines(job, warn = FALSE)
  expect_length(grep("^GROUPS <- NULL$", lines), 1L)
  writeLines(gsub("EDIT:", "REVIEWED:", lines, fixed = TRUE), job)

  rendered <- tryCatch(quarto::quarto_render(job, execute_dir = dirname(job), quiet = TRUE),
                       error = function(e) e)
  if (inherits(rendered, "error")) quarto::quarto_render(job, execute_dir = dirname(job), quiet = FALSE)

  html <- paste(readLines(sub("[.]qmd$", ".html", job), warn = FALSE), collapse = "\n")
  html <- gsub("(?s)<pre class=\"sourceCode.*?</pre>", "", html, perl = TRUE)
  # Of this dataset's columns only age and female are on the list; the rest are named, not drawn.
  expect_match(html, "2 of the [0-9]+ columns on the house ODS list are in this dataset", perl = TRUE)
  expect_match(html, "creat, redo, nyha, race", fixed = TRUE)
  expect_match(html, "ODS columns with no values recorded: dead", fixed = TRUE)
  docx <- list.files(hvtiRutilities::study_dir("documents", root), pattern = "[.]docx$",
                     recursive = TRUE, full.names = TRUE)
  expect_length(docx, 1L)
  doc <- officer::docx_summary(officer::read_docx(docx))
  cells <- doc$text[doc$content_type == "table cell"]
  expect_true(any(grepl("Demography", cells, fixed = TRUE)))
  expect_false(any(grepl("Creatinine|creat", cells)))
})

test_that("dc-tables with OVERALL FALSE shows the groups alone, and counts operations when ID is ccfidu", {
  skip_on_cran()
  skip_if_not_installed("quarto")
  withr::local_envvar(HVTI_TEMPLATE_STRICT = NA)
  root <- dc_tables_study(extra = data.frame(ccfidu = paste0("op", seq_len(60L))))
  job <- add_job("dc", "cohort", "tables", qualifier = "tables", root = root)
  lines <- readLines(job, warn = FALSE)
  lines <- set_choice(lines, "ID", '"ccfidu"')
  lines <- set_choice(lines, "BY", '"grp"')
  lines <- set_choice(lines, "OVERALL", "FALSE")
  lines <- set_choice(lines, "GROUPS", 'list(Demography = c("age", "female"))')
  writeLines(gsub("EDIT:", "REVIEWED:", lines, fixed = TRUE), job)

  rendered <- tryCatch(quarto::quarto_render(job, execute_dir = dirname(job), quiet = TRUE),
                       error = function(e) e)
  if (inherits(rendered, "error")) quarto::quarto_render(job, execute_dir = dirname(job), quiet = FALSE)

  html <- paste(readLines(sub("[.]qmd$", ".html", job), warn = FALSE), collapse = "\n")
  html <- gsub("(?s)<pre[^>]*>.*?</pre>", "", html, perl = TRUE)
  expect_false(grepl(">Overall", html, fixed = TRUE))
  # The data table and the run table both count the unit ID names.
  expect_length(gregexpr("60 rows on 60 operations", html, fixed = TRUE)[[1L]], 2L)
  expect_false(grepl("60 patients", html, fixed = TRUE))
  docx <- list.files(hvtiRutilities::study_dir("documents", root), pattern = "[.]docx$",
                     recursive = TRUE, full.names = TRUE)
  expect_length(docx, 1L)
  expect_identical(nrow(hvtiRtables::hv_check_docx(docx, style = "manuscript")), 0L)
  doc <- officer::docx_summary(officer::read_docx(docx))
  cells <- doc$text[doc$content_type == "table cell"]
  expect_false(any(grepl("Overall", cells, fixed = TRUE)))
  # Both groups of 30 are still there.
  expect_identical(sum(grepl("30", cells, fixed = TRUE) & grepl("^[01]", cells)), 2L)
})
