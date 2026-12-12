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
