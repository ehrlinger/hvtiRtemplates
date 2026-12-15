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

# The echo-data chunk over a synthetic study whose echo dataset is registered with no key.
echo_chunk <- function(echoes, ..., .local_envir = parent.frame()) {
  root <- migration_study_fixture(.local_envir = .local_envir)  # nolint: object_usage_linter.
  utils::write.csv(echoes, file.path(root, "datasets", "echoes.csv"), row.names = FALSE)
  suppressWarnings(suppressMessages(
    hvtiRutilities::register_data(root = root, file = "echoes.csv", dataset = "echoes", role = "named")
  ))
  lines <- readLines(template_path("dc", "gfup"), warn = FALSE)
  start <- match("#| label: echo-data", lines)
  end <- start + match("```", lines[-seq_len(start)])
  choices <- list(.cfg = hvtiRutilities::study_config(start = root), ID = "ccfid", ECHO_DATA = "echoes",
                  ECHO_WHERE = NULL, ECHO_TIME = "iv_echo", ECHO_KEY = NULL, .provenance_data = list())
  env <- list2env(utils::modifyList(choices, list(...), keep.null = TRUE))
  eval(parse(text = lines[seq.int(start + 1L, end - 1L)]), env)
  env
}

test_that("the echo-data chunk reads a long echo dataset registered with no key, every row kept", {
  echoes <- data.frame(ccfid = c(1001L, 1001L, 1002L, 1003L), iv_echo = c(0.5, 1.5, 0.7, 2.1))
  env <- echo_chunk(echoes)
  expect_equal(nrow(env$echo_data), nrow(echoes))
  expect_true(env$echo_given)
  # the echo read is part of the run record, beside the cohort's
  expect_length(env$.provenance_data, 1L)
})

test_that("an echo with no interval is dropped before the key check, so two of them do not repeat it", {
  echoes <- data.frame(ccfid = c(1001L, 1001L, 1001L, 1002L), iv_echo = c(NA, NA, 1.5, 0.7))
  env <- echo_chunk(echoes)
  expect_equal(nrow(env$echo_data), 2L)
  expect_false(anyNA(env$echo_data$iv_echo))
  # and ECHO_WHERE still applies on top of that
  env <- echo_chunk(echoes, ECHO_WHERE = quote(iv_echo > 1))
  expect_equal(nrow(env$echo_data), 1L)
})

test_that("ECHO_KEY is honored: two echoes on one day read once the key names what tells them apart", {
  echoes <- data.frame(ccfid = c(1001L, 1001L, 1002L), iv_echo = c(0.5, 0.5, 0.7), type = c("TTE", "TEE", "TTE"))
  expect_error(echo_chunk(echoes), "repeat")
  env <- echo_chunk(echoes, ECHO_KEY = c("ccfid", "iv_echo", "type"))
  expect_equal(nrow(env$echo_data), 3L)
})

test_that("the echo-data chunk stops when ECHO_DATA is set with no ECHO_TIME", {
  echoes <- data.frame(ccfid = 1001L, iv_echo = 0.5)
  expect_error(echo_chunk(echoes, ECHO_TIME = NULL), "name its echo interval column in ECHO_TIME")
})

gfup_chunk <- function(label) {
  lines <- readLines(template_path("dc", "gfup"), warn = FALSE)
  start <- match(paste0("#| label: ", label), lines)
  end <- start + match("```", lines[-seq_len(start)])
  parse(text = lines[seq.int(start + 1L, end - 1L)])
}

test_that("the echo summary counts patients with an echo, and Table 3a counts echoes by outcome", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  # Patient 1: two echoes. Patient 2: reoperation at 3, so its echo at 5 is
  # dropped and one remains. Patient 3: died at 2, one echo. Patient 4: none.
  d <- data.frame(id = 1:4, iv_opyrs = 1:4, dead = c(0, 0, 1, 0), iv_dead = c(9, 8, 2, 7),
                  reop = c(0, 1, 0, 0), iv_reop = c(9, 3, 2, 7))
  e <- data.frame(id = c(1, 1, 2, 2, 3), iv_echo = c(1, 4, 2, 5, 1))
  events <- list(reop = list(event = "reop", time = "iv_reop", death = "dead", death_time = "iv_dead",
                             label = "Reoperation"))
  panels <- list(all = list(status = "dead", time = "iv_dead"))
  fp <- suppressWarnings(hvtiPlotR::hv_followup_panels(d, origin_year = 2000, panels = panels, events = events,
                                                       echo = e, echo_time_col = "iv_echo", id_col = "id",
                                                       echo_by = "reop"))
  env <- list2env(list(fp = fp, figure_drawn = TRUE, echo_given = TRUE, dc_data = d, ID = "id",
                       ECHO_BY = "reop", EVENTS = events))
  eval(gfup_chunk("echo-summary"), env)
  s <- env$echo_summary
  expect_identical(s$value[s$item == "Patients with an echo"], "3 of 4 (75%)")
  expect_identical(s$value[s$item == "Echoes dropped after the event"], "1")
  expect_identical(s$value[s$item == "Echoes of patients with no operation interval"], "0")
  freq <- env$echo_frequency
  expect_identical(names(freq), c("Echoes", "All", "No event", "Reoperation", "Death"))
  expect_identical(freq$Echoes, c("0", "1", "2", "3 or more"))
  expect_identical(freq$All, c(1L, 2L, 1L, 0L))
  expect_identical(freq[["No event"]], c(1L, 0L, 1L, 0L))
  expect_identical(freq$Reoperation, c(0L, 1L, 0L, 0L))
  expect_identical(freq$Death, c(0L, 1L, 0L, 0L))
})
