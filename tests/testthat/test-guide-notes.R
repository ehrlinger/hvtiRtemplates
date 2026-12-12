# A note is a knitr asis chunk whose echo is .job$show_guide. The asis engine
# writes its body when echo is TRUE and nothing when it is FALSE, so a final
# report carries no trace of the note. The design is
# dev/specs/2026-12-12-report-guide-design.md.

test_that("an asis note is written when show_guide is TRUE and left out when it is FALSE", {
  note <- c("```{asis, echo = .job$show_guide}",
            "::: {.callout-tip collapse=\"true\" title=\"How to read this\"}",
            "**Why it's here.** a-marker-only-the-note-has", ":::", "```")
  for (shown in c(TRUE, FALSE)) {
    env <- new.env()
    env$.job <- list(show_guide = shown)
    out <- knitr::knit(text = note, envir = env, quiet = TRUE)
    expect_identical(grepl("a-marker-only-the-note-has", out, fixed = TRUE), shown)
  }
})

test_that("guide_note_gaps() passes a figure followed by a complete note", {
  lines <- c("## A section", "```{r}", "#| label: fig-one", "plot(1)", "```", "",
             "Some prose may sit between them.", "",
             "```{asis, echo = .job$show_guide}",
             "::: {.callout-tip collapse=\"true\" title=\"How to read this\"}",
             "**Why it's here.** a", "", "**What to look for.** b", "", "**Warning signs.** c", ":::", "```")
  expect_identical(guide_note_gaps(lines), character())
})

test_that("guide_note_gaps() names a table with no note, a note past a heading, and a note missing a part", {
  no_note <- c("```{r}", "#| label: tbl-one", "1", "```", "```{r}", "#| label: other", "2", "```")
  expect_match(guide_note_gaps(no_note), "tbl-one")
  past_heading <- c("```{r}", "#| label: fig-one", "1", "```", "## Next",
                    "```{asis, echo = .job$show_guide}", "**Why it's here.** a", "**What to look for.** b",
                    "**Warning signs.** c", "```")
  expect_match(guide_note_gaps(past_heading), "fig-one")
  missing_part <- c("```{r}", "#| label: fig-one", "1", "```",
                    "```{asis, echo = .job$show_guide}", "**Why it's here.** a", "**Warning signs.** c", "```")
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
