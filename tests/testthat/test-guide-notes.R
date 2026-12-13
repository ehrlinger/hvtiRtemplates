# A note is a knitr asis chunk whose echo is isTRUE(.job$show_guide). The asis engine
# writes its body when echo is TRUE and nothing when it is FALSE, so a final
# report carries no trace of the note. The design is in the spec
# report-guide-design, under dev/specs.

test_that("an asis note is written when show_guide is TRUE and left out when it is FALSE", {
  note <- c("```{asis, echo = isTRUE(.job$show_guide)}",
            "::: {.callout-tip collapse=\"true\" title=\"How to read this\"}",
            "**Why it's here.** a-marker-only-the-note-has", ":::", "```")
  for (shown in c(TRUE, FALSE)) {
    env <- new.env()
    env$.job <- list(show_guide = shown)
    out <- knitr::knit(text = note, envir = env, quiet = TRUE)
    expect_identical(grepl("a-marker-only-the-note-has", out, fixed = TRUE), shown)
  }
})

test_that("a note is left out, without an error, when .job has no show_guide or its condition is false", {
  # A job scaffolded by this version and rendered by an older installed package
  # has a .job without show_guide; isTRUE() reads that as off.
  note <- function(header) c(header, "a-marker-only-the-note-has", "```")
  knit <- function(header, job, pd_vars = NULL) {
    env <- new.env()
    env$.job <- job
    env$PD_VARS <- pd_vars
    grepl("a-marker-only-the-note-has", knitr::knit(text = note(header), envir = env, quiet = TRUE), fixed = TRUE)
  }
  expect_false(knit("```{asis, echo = isTRUE(.job$show_guide)}", list(root = "x")))
  conditional <- "```{asis, echo = isTRUE(.job$show_guide) && length(PD_VARS) > 0}"
  expect_false(knit(conditional, list(show_guide = TRUE)))
  expect_true(knit(conditional, list(show_guide = TRUE), pd_vars = "age"))
})

test_that("guide_note_gaps() passes a figure followed by a complete note", {
  lines <- c("## A section", "```{r}", "#| label: fig-one", "plot(1)", "```", "",
             "Some prose may sit between them.", "",
             "```{asis, echo = isTRUE(.job$show_guide)}",
             "::: {.callout-tip collapse=\"true\" title=\"How to read this\"}",
             "**Why it's here.** a", "", "**What to look for.** b", "", "**Warning signs.** c", ":::", "```")
  expect_identical(guide_note_gaps(lines), character())
})

test_that("guide_note_gaps() names a table with no note, a note past a heading, and a note missing a part", {
  no_note <- c("```{r}", "#| label: tbl-one", "1", "```", "```{r}", "#| label: other", "2", "```")
  expect_match(guide_note_gaps(no_note), "tbl-one")
  past_heading <- c("```{r}", "#| label: fig-one", "1", "```", "## Next",
                    "```{asis, echo = isTRUE(.job$show_guide)}", "**Why it's here.** a", "**What to look for.** b",
                    "**Warning signs.** c", "```")
  expect_match(guide_note_gaps(past_heading), "fig-one")
  missing_part <- c("```{r}", "#| label: fig-one", "1", "```",
                    "```{asis, echo = isTRUE(.job$show_guide)}", "**Why it's here.** a", "**Warning signs.** c", "```")
  expect_match(guide_note_gaps(missing_part), "What to look for")
  last_chunk <- c("```{r}", "#| label: fig-last", "1", "```")
  expect_match(guide_note_gaps(last_chunk), "fig-last")
})

test_that("every figure and table in a guided template has a complete note", {
  for (t in GUIDED_TEMPLATES) {
    path <- template_path(t[[1L]], qualifier = t[[2L]])
    expect_identical(guide_note_gaps(readLines(path, warn = FALSE)), character(), info = basename(path))
  }
})

test_that("a Quarto render shows the note in a draft, and leaves it out of a final render or when report_guide is never", {
  skip_on_cran()
  testthat::skip_if_not_installed("quarto")
  skip_if_not(quarto::quarto_available(), "Quarto is not installed")
  root <- withr::local_tempdir()
  job <- file.path(root, "note.qmd")
  writeLines(c("---", "format: html", "---", "",
               # deparse() of a forward-slash path: a Windows temp path's backslashes would be escapes in R source.
               "```{r}", paste0(".job <- list(show_guide = hvtiRtemplates::show_guide(",
                                deparse(normalizePath(root, winslash = "/")), "))"), "```", "",
               "```{asis, echo = isTRUE(.job$show_guide)}",
               "::: {.callout-tip collapse=\"true\" title=\"How to read this\"}",
               "**Why it's here.** a-marker-only-the-note-has", ":::", "```"), job)
  rendered <- function(guide, strict) {
    writeLines(c("study_name: synthetic", guide), file.path(root, "_study.yml"))
    withr::with_envvar(c(HVTI_TEMPLATE_STRICT = strict), quarto::quarto_render(job, execute_dir = root, quiet = TRUE))
    html <- paste(readLines(file.path(root, "note.html"), warn = FALSE), collapse = "\n")
    grepl("a-marker-only-the-note-has", html, fixed = TRUE)
  }
  expect_true(rendered(character(), strict = NA))
  expect_false(rendered(character(), strict = "true"))
  expect_false(rendered("report_guide: never", strict = NA))
})
