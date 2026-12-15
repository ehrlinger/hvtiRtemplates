# dc-gfup's echo follow-up: the choices, the echo read and the section, on a
# synthetic study. Design: dev/specs/2026-12-15-dc-gfup-echo-followup-design.md.

test_that("dc-gfup ships the echo choices, each marked EDIT and drawing nothing new by default", {
  lines <- readLines(template_path("dc", "gfup"), warn = FALSE)
  for (choice in c("ECHO_DATA", "ECHO_WHERE", "ECHO_TIME", "ECHO_KEY", "ECHO_COUNT", "ECHO_BY", "POTENTIAL")) {
    hit <- grep(paste0("^", choice, " +<- "), lines)
    expect_length(hit, 1L)
    expect_true(any(grepl("EDIT:", lines[seq(max(1L, hit - 6L), hit)])), info = choice)
  }
  for (default in c("^ECHO_DATA <- NULL$", "^ECHO_TIME <- NULL$", "^ECHO_KEY <- NULL$", "^ECHO_COUNT <- NULL$", "^ECHO_BY <- NULL$",
                    "^POTENTIAL <- FALSE$")) {
    expect_length(grep(default, lines), 1L)
  }
})

test_that("the echo-data chunk reads a long echo dataset registered with no key, every row kept", {
  root <- migration_study_fixture()
  echoes <- data.frame(ccfid = c(1001L, 1001L, 1002L, 1003L), iv_echo = c(0.5, 1.5, 0.7, 2.1))
  utils::write.csv(echoes, file.path(root, "datasets", "echoes.csv"), row.names = FALSE)
  suppressWarnings(suppressMessages(
    hvtiRutilities::register_data(root = root, file = "echoes.csv", dataset = "echoes", role = "named")
  ))
  lines <- readLines(template_path("dc", "gfup"), warn = FALSE)
  start <- match("#| label: echo-data", lines)
  end <- start + match("```", lines[-seq_len(start)])
  env <- list2env(list(.cfg = hvtiRutilities::study_config(start = root), ID = "ccfid", ECHO_DATA = "echoes",
                       ECHO_WHERE = NULL, ECHO_TIME = "iv_echo", ECHO_KEY = NULL, .provenance_data = list()))
  eval(parse(text = lines[seq.int(start + 1L, end - 1L)]), env)
  expect_equal(nrow(env$echo_data), nrow(echoes))
  expect_true(env$echo_given)
})
