# dc-gfup's echo follow-up: the choices, the echo read and the section, on a
# synthetic study. Design: dev/specs/2026-12-15-dc-gfup-echo-followup-design.md.

test_that("dc-gfup ships the echo choices, each marked EDIT and drawing nothing new by default", {
  lines <- readLines(template_path("dc", "gfup"), warn = FALSE)
  for (choice in c("ECHO_DATA", "ECHO_WHERE", "ECHO_TIME", "ECHO_COUNT", "ECHO_BY", "POTENTIAL")) {
    hit <- grep(paste0("^", choice, " +<- "), lines)
    expect_length(hit, 1L)
    expect_true(any(grepl("EDIT:", lines[seq(max(1L, hit - 6L), hit)])), info = choice)
  }
  for (default in c("^ECHO_DATA <- NULL$", "^ECHO_TIME <- NULL$", "^ECHO_COUNT <- NULL$", "^ECHO_BY <- NULL$",
                    "^POTENTIAL <- FALSE$")) {
    expect_length(grep(default, lines), 1L)
  }
})
