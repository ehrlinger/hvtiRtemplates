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

test_that("the echo summary counts patients with an echo, and the frequency table counts echoes by outcome", {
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

test_that("a patient whose outcome cannot be decided counts in All but in no outcome column", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  # Patient 4 has no reoperation time, so the panels cannot place them: they are in All, in no outcome column.
  d <- data.frame(id = 1:4, iv_opyrs = 1:4, dead = c(0, 0, 1, 0), iv_dead = c(9, 8, 2, 7),
                  reop = c(0, 1, 0, 0), iv_reop = c(9, 3, 2, NA))
  e <- data.frame(id = c(1, 2, 3, 4), iv_echo = c(1, 2, 1, 1))
  events <- list(reop = list(event = "reop", time = "iv_reop", death = "dead", death_time = "iv_dead",
                             label = "Reoperation"))
  panels <- list(all = list(status = "dead", time = "iv_dead"))
  fp <- suppressWarnings(hvtiPlotR::hv_followup_panels(d, origin_year = 2000, panels = panels, events = events,
                                                       echo = e, echo_time_col = "iv_echo", id_col = "id",
                                                       echo_by = "reop"))
  env <- list2env(list(fp = fp, figure_drawn = TRUE, echo_given = TRUE, dc_data = d, ID = "id",
                       ECHO_BY = "reop", EVENTS = events))
  eval(gfup_chunk("echo-summary"), env)
  freq <- env$echo_frequency
  expect_identical(sum(freq$All), 4L)
  expect_lt(sum(freq[, c("No event", "Reoperation", "Death")]), sum(freq$All))
})

echo_panels <- function(fx, echo_by) {
  suppressWarnings(hvtiPlotR::hv_followup_panels(fx$d, origin_year = 2000, panels = fx$panels, events = fx$events,
                                                 echo = fx$e, echo_time_col = "iv_echo", id_col = "id",
                                                 echo_by = echo_by))
}

# Patients 1-5 each have one of five competing events first, 6-10 die, the rest are event free;
# every patient has echoes before any event so each outcome has counted echoes.
echo_fixture <- function(n_events = 1L) {
  n <- 40L
  d <- data.frame(id = seq_len(n), iv_opyrs = rep(1:4, length.out = n), dead = 0, iv_dead = 20)
  d$dead[6:10] <- 1
  d$iv_dead[6:10] <- 3
  labels <- c("Reoperation", "Stroke", "Bleed", "Infection", "Block")[seq_len(n_events)]
  cols <- paste0("ev", seq_len(n_events))
  times <- paste0("iv_ev", seq_len(n_events))
  for (k in seq_len(n_events)) {
    d[[cols[k]]] <- 0
    d[[times[k]]] <- 20
    d[[cols[k]]][k] <- 1
    d[[times[k]]][k] <- 4
  }
  events <- list(reop = list(event = cols, time = times, death = "dead", death_time = "iv_dead", label = labels))
  e <- data.frame(id = rep(seq_len(n), each = 2), iv_echo = rep(c(0.5, 1.5), n))
  panels <- list(all = list(status = "dead", time = "iv_dead"))
  list(d = d, e = e, events = events, panels = panels)
}

test_that("with no way to split by outcome, the echo table says so and drops those columns", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  fx <- echo_fixture()
  fp <- echo_panels(fx, "reop")
  testthat::local_mocked_bindings(.followup_outcome = function(...) stop("renamed"), .package = "hvtiPlotR")
  env <- list2env(list(fp = fp, figure_drawn = TRUE, echo_given = TRUE, dc_data = fx$d, ID = "id",
                       ECHO_BY = "reop", EVENTS = fx$events))
  out <- utils::capture.output(eval(gfup_chunk("echo-summary"), env))
  expect_match(paste(out, collapse = " "), "not available with the installed hvtiPlotR", fixed = TRUE)
  expect_identical(names(env$echo_frequency), c("Echoes", "All"))
})

# The echo-follow-up figures chunk over a built panel object, with save_figure(), figure_link() and .child()
# standing in: each saved figure is built, so a scale that warns on it fails the test.
echo_figures <- function(echo_by = "reop", potential = FALSE, n_events = 1L) {
  withr::local_package("ggplot2")
  withr::local_package("hvtiPlotR")
  fx <- echo_fixture(n_events)
  fp <- echo_panels(fx, echo_by)
  saved <- list()
  captions <- character()
  env <- list2env(list(
    fp = fp, figure_drawn = TRUE, echo_given = TRUE, ECHO_BY = echo_by, POTENTIAL = potential, ALPHA = 0.5,
    .x_axis_and_legend = list(), .axes_and_legend = list(),
    status_colors = function(levels, labels = stats::setNames(levels, levels)) {
      hvtiPlotR::scale_color_hv(event = c("Dead", "Death"), censored = c("Alive", "No event"), labels = labels)
    },
    figure_link = function(file) file,
    save_figure = function(plot, name, ...) {
      saved[[name]] <<- plot
      name
    },
    .child = function(label, caption, code) captions[[label]] <<- caption
  ))
  testthat::expect_no_warning(eval(gfup_chunk("echo-figures"), env))
  for (nm in names(saved)) testthat::expect_no_warning(ggplot2::ggplot_build(saved[[nm]]))
  list(saved = saved, captions = captions)
}

test_that("the echo figures build without a warning when ECHO_BY is set and a count figure is drawn", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  r <- echo_figures()
  expect_setequal(names(r$saved), c("dc-gfup-echo", "dc-gfup-echo-count", "dc-gfup-echo-count-by"))
})

test_that("the echo figures build when there are too many outcomes for shape, and color alone is drawn", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  r <- echo_figures(n_events = 5L)
  expect_true("dc-gfup-echo" %in% names(r$saved))
})

test_that("the echo figures build without ECHO_BY, and draw no by-outcome count", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  r <- echo_figures(echo_by = NULL)
  expect_setequal(names(r$saved), c("dc-gfup-echo", "dc-gfup-echo-count"))
})

test_that("the potential captions say who is censored: death panel, event panel, and echo with and without ECHO_BY", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  by <- echo_figures(potential = TRUE)
  cap <- function(r, nm) r$captions[[paste0("fig dc-gfup-potential-", nm)]]
  expect_match(cap(by, "all"), "for patients alive at last follow-up.", fixed = TRUE)
  expect_match(cap(by, "reop"), "for patients alive with no event.", fixed = TRUE)
  expect_match(cap(by, "echo"), "for patients alive with no event.", fixed = TRUE)
  none <- echo_figures(echo_by = NULL, potential = TRUE)
  expect_match(cap(none, "echo"), "for patients alive at last follow-up.", fixed = TRUE)
})

# base_edits is file-local in test-dc-gfup-figure.R, so it is repeated here.
base_edits <- list(
  "^ANALYSIS_SET <- " = "ANALYSIS_SET <- NULL",
  "^ORIGIN_YEAR <- " = "ORIGIN_YEAR <- 1980",
  "^OPDATE <- " = "OPDATE <- NULL"
)
echo_edits <- c(base_edits, list(
  "^EVENTS <- list\\(\\)$" = paste0("EVENTS <- list(repair = list(event = \"repair\", time = \"iv_fup\", ",
                                    "death = \"dead\", death_time = \"iv_dead\", label = \"Repair\"))"),
  "^ECHO_BY <- NULL$" = "ECHO_BY <- \"repair\"",
  "^POTENTIAL <- FALSE$" = "POTENTIAL <- TRUE"
))

# The scaffolded study, with a long echo dataset registered beside it when `long`.
gfup_echo_study <- function(edits, long = TRUE, .local_envir = parent.frame()) {
  s <- scaffold_gfup(edits, .local_envir = .local_envir)  # nolint: object_usage_linter.
  if (long) {
    i <- rep(1001:1030, each = 2)
    echo <- data.frame(ccfid = i, iv_echo = rep(c(0.05, 0.08), 30) * (i - 1000))
    utils::write.csv(echo, file.path(s$root, "datasets", "echo.csv"), row.names = FALSE)
    suppressMessages(hvtiRutilities::register_data(root = s$root, file = "echo.csv", dataset = "echo",
                                                   role = "named", population = "Synthetic echoes"))
  }
  s
}

test_that("dc-gfup renders the echo section from a long echo dataset", {
  skip_on_cran()
  skip_if_not_installed("quarto")
  skip_if_not(quarto::quarto_available())
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  s <- gfup_echo_study(c(echo_edits, list("^ECHO_DATA <- NULL$" = "ECHO_DATA <- \"echo\"",
                                          "^ECHO_TIME <- NULL$" = "ECHO_TIME <- \"iv_echo\"")))
  quarto::quarto_render(s$job, execute_dir = dirname(s$job), quiet = TRUE)
  html <- paste(readLines(sub("[.]qmd$", ".html", s$job), warn = FALSE), collapse = "\n")
  expect_match(html, "Patients by number of echoes", fixed = TRUE)
  pngs <- file.path(s$root, "graphs", "cohort-eda",
                    c("dc-gfup-echo.png", "dc-gfup-echo-count.png", "dc-gfup-echo-count-by.png",
                      "dc-gfup-potential-all.png", "dc-gfup-potential-echo.png"))
  expect_true(all(file.exists(pngs)))
})

test_that("dc-gfup renders the echo section from per-patient columns", {
  skip_on_cran()
  skip_if_not_installed("quarto")
  skip_if_not(quarto::quarto_available())
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  # The fixture has no echo column; iv_dead stands in, since the test is about the route.
  s <- gfup_echo_study(c(echo_edits, list("^ECHO_TIME <- NULL$" = "ECHO_TIME <- \"iv_dead\"")), long = FALSE)
  quarto::quarto_render(s$job, execute_dir = dirname(s$job), quiet = TRUE)
  expect_true(file.exists(file.path(s$root, "graphs", "cohort-eda", "dc-gfup-echo.png")))
  expect_false(file.exists(file.path(s$root, "graphs", "cohort-eda", "dc-gfup-echo-count.png")))
})
