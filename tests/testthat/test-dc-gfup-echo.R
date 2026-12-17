# dc-gfup's echo follow-up: the choices, the echo read and the section, on a
# synthetic study. The section follows the durability report's echo follow-up figures.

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
                  ECHO_WHERE = NULL, ECHO_TIME = "iv_echo", ECHO_KEY = NULL, .provenance_data = list(),
                  dc_data = data.frame(ccfid = 1001:1030))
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

test_that("ECHO_WHERE takes a list of conditions, as WHERE does", {
  echoes <- data.frame(ccfid = c(1001L, 1002L, 1002L, 1003L), iv_echo = c(0.5, 1.5, 2.5, 3.5),
                       type = c("TTE", "TEE", "TTE", "TTE"))
  env <- echo_chunk(echoes, ECHO_WHERE = rlang::exprs(iv_echo > 1, type != "TEE"))
  expect_equal(env$echo_data$ccfid, c(1002L, 1003L))
  expect_equal(env$echo_counts$where, 2L)
})

test_that("the echo counts read a step that reports missing values, so 5 removed with 2 missing counts 5", {
  echoes <- data.frame(ccfid = c(1001L, 1001L, 1002L, 1002L, 1003L, 1003L, 1003L),
                       iv_echo = c(0.5, 1.5, 2.5, 3.5, 4.5, 5.5, 6.5),
                       type = c("TEE", NA, "TEE", NA, "TEE", "TEE", "TTE"))
  env <- echo_chunk(echoes, ECHO_WHERE = quote(type == "TTE"))
  # type == "TTE" removes six echoes, two of them because the type is missing: "removed 6 (2 missing)"
  expect_equal(env$echo_counts$where, 6L)
  expect_equal(env$echo_counts$read, 7L)
  expect_equal(nrow(env$echo_data), 1L)
})

test_that("echoes of patients outside the cohort are left out and counted, not reported as matching no patient", {
  echoes <- data.frame(ccfid = c(1001L, 1001L, 2001L, 2002L), iv_echo = c(0.5, 1.5, 0.7, 0.9))
  env <- echo_chunk(echoes, dc_data = data.frame(ccfid = 1001:1003))
  expect_equal(env$echo_data$ccfid, c(1001L, 1001L))
  expect_equal(env$echo_counts$outside, 2L)
  # none left: the message names the choices that decide the cohort and the echoes
  err <- expect_error(echo_chunk(echoes, dc_data = data.frame(ccfid = 3001:3003)), "ECHO_DATA")
  expect_match(conditionMessage(err), "WHERE", fixed = TRUE)
  expect_match(conditionMessage(err), "ANALYSIS_SET", fixed = TRUE)
})

test_that("the echo read counts the echoes read and those left out, for the echo summary", {
  echoes <- data.frame(ccfid = c(1001L, 1001L, 1001L, 1002L, 1002L, 2001L),
                       iv_echo = c(NA, NA, 1.5, 0.7, 3, 0.4))
  env <- echo_chunk(echoes, ECHO_WHERE = quote(iv_echo > 1), dc_data = data.frame(ccfid = 1001:1003))
  expect_equal(unlist(env$echo_counts), c(read = 6L, no_interval = 2L, where = 2L, outside = 0L))
  env <- echo_chunk(echoes)
  expect_equal(unlist(env$echo_counts), c(read = 6L, no_interval = 2L, where = 0L, outside = 1L))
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

test_that("ECHO_BY with the per-patient ECHO and no ECHO_TIME stops, naming ECHO_TIME", {
  text <- function(e) paste(deparse(e), collapse = " ")
  is_guard <- function(e) {
    is.call(e) && identical(e[[1L]], as.name("if")) && grepl("ECHO_TIME", text(e)) && grepl("stop(", text(e), fixed = TRUE)
  }
  guards <- Filter(is_guard, as.list(gfup_chunk("window")))
  run <- function(...) {
    env <- list2env(list(...))
    for (g in guards) eval(g, env)
  }
  expect_error(run(ECHO = "iv_echo", ECHO_TIME = NULL, ECHO_BY = "reop"), "ECHO_BY needs ECHO_TIME")
  expect_silent(run(ECHO = "iv_echo", ECHO_TIME = NULL, ECHO_BY = NULL))
  expect_silent(run(ECHO = NULL, ECHO_TIME = "iv_echo", ECHO_BY = "reop"))
})

# Echo counts as the echo-data chunk leaves them after a long read; NULL stands for the per-patient route.
long_counts <- list(read = 80L, no_interval = 0L, where = 0L, outside = 0L)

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
  env <- list2env(list(echo_counts = long_counts, fp = fp, figure_drawn = TRUE, echo_given = TRUE, dc_data = d, ID = "id",
                       ECHO_BY = "reop", EVENTS = events))
  invisible(utils::capture.output(eval(gfup_chunk("echo-summary"), env)))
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
  # Patient 40 has no first-event time, so its outcome is NA: an echo with no outcome to color or shape it.
  d[[times[1L]]][n] <- NA
  events <- list(reop = list(event = cols, time = times, death = "dead", death_time = "iv_dead", label = labels))
  e <- data.frame(id = rep(seq_len(n), each = 2), iv_echo = rep(c(0.5, 1.5), n))
  panels <- list(all = list(status = "dead", time = "iv_dead"))
  list(d = d, e = e, events = events, panels = panels)
}

test_that("the echo summary reports the echoes read and every kind left out", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  fx <- echo_fixture()
  fp <- echo_panels(fx, "reop")
  env <- list2env(list(echo_counts = NULL, echo_infinite = 0L, fp = fp, figure_drawn = TRUE, echo_given = TRUE, dc_data = fx$d,
                       ID = "id", ECHO_BY = "reop",
                       EVENTS = fx$events, echo_counts = list(read = 90L, no_interval = 4L, where = 3L, outside = 3L)))
  utils::capture.output(eval(gfup_chunk("echo-summary"), env))
  s <- env$echo_summary
  expect_identical(s$value[s$item == "Echoes read"], "90")
  expect_identical(s$value[s$item == "Echoes with a missing or infinite interval, left out"], "4")
  expect_identical(s$value[s$item == "Echoes left out by ECHO_WHERE"], "3")
  expect_identical(s$value[s$item == "Echoes of patients outside this cohort"], "3")
  # per-patient route: no echo dataset was read, so there is nothing to count
  env$echo_counts <- NULL
  utils::capture.output(eval(gfup_chunk("echo-summary"), env))
  expect_false("Echoes read" %in% env$echo_summary$item)
})

test_that("a job with no echo choice prints no echo prose: no heading, no intro, no outcome-columns sentence", {
  env <- list2env(list(echo_given = FALSE, figure_drawn = TRUE))
  out <- paste(utils::capture.output(eval(gfup_chunk("echo-summary"), env)), collapse = "\n")
  out <- paste(out, paste(utils::capture.output(eval(gfup_chunk("echo-notes"), env)), collapse = "\n"))
  expect_false(grepl("echo", out, ignore.case = TRUE))
  expect_null(env$echo_summary)
  expect_null(env$echo_frequency)
})

test_that("with an echo choice the echo section opens with its heading and intro, and the notes follow the tables", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  fx <- echo_fixture()
  env <- list2env(list(echo_counts = NULL, echo_infinite = 0L, fp = echo_panels(fx, "reop"), figure_drawn = TRUE, echo_given = TRUE,
                       dc_data = fx$d, ID = "id",
                       ECHO_BY = "reop", EVENTS = fx$events))
  out <- paste(utils::capture.output(eval(gfup_chunk("echo-summary"), env)), collapse = "\n")
  expect_match(out, "## Echo follow-up", fixed = TRUE)
  notes <- paste(utils::capture.output(eval(gfup_chunk("echo-notes"), env)), collapse = "\n")
  expect_match(notes, "cannot be decided", fixed = TRUE)
  expect_match(notes, "0 row", fixed = TRUE)
  # without ECHO_BY the frequency table has no outcome columns, so the outcome sentence is not printed
  env2 <- list2env(list(echo_counts = NULL, echo_infinite = 0L, fp = echo_panels(fx, NULL), figure_drawn = TRUE, echo_given = TRUE,
                        dc_data = fx$d, ID = "id",
                        ECHO_BY = NULL, EVENTS = fx$events))
  utils::capture.output(eval(gfup_chunk("echo-summary"), env2))
  notes2 <- paste(utils::capture.output(eval(gfup_chunk("echo-notes"), env2)), collapse = "\n")
  expect_false(grepl("cannot be decided", notes2, fixed = TRUE))
  expect_match(notes2, "0 row", fixed = TRUE)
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
  env <- list2env(list(echo_counts = NULL, echo_infinite = 0L, fp = fp, figure_drawn = TRUE, echo_given = TRUE, dc_data = d, ID = "id",
                       ECHO_BY = "reop", EVENTS = events))
  invisible(utils::capture.output(eval(gfup_chunk("echo-summary"), env)))
  freq <- env$echo_frequency
  expect_identical(sum(freq$All), 4L)
  expect_lt(sum(freq[, c("No event", "Reoperation", "Death")]), sum(freq$All))
})

test_that("per-patient route: a patient whose last echo is after the event is left out, and the summary says patients", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  fx <- echo_fixture()
  # One echo per patient, in the cohort: patient 1's event is at 4, so its echo at 5 is after it; the rest are at 1.
  fx$d$iv_echo <- 1
  fx$d$iv_echo[1L] <- 5
  fx$d$n_echo <- 2L
  fp <- suppressWarnings(hvtiPlotR::hv_followup_panels(fx$d, origin_year = 2000, panels = fx$panels, events = fx$events,
                                                       echo_time_col = "iv_echo", id_col = "id", echo_by = "reop",
                                                       echo_count_col = "n_echo"))
  env <- list2env(list(echo_counts = NULL, echo_infinite = 0L, fp = fp, figure_drawn = TRUE, echo_given = TRUE,
                       dc_data = fx$d, ID = "id", ECHO_BY = "reop", EVENTS = fx$events))
  out <- paste(utils::capture.output(eval(gfup_chunk("echo-summary"), env)), collapse = " ")
  s <- env$echo_summary
  expect_identical(s$value[s$item == "Patients whose last echo is after the event, left out"], "1")
  expect_false("Echoes dropped after the event" %in% s$item)
  expect_match(out, "patient whose last echo is after", fixed = TRUE)
  # the patient is left out of the table whole, whatever their echo count, so they sit in the 0 row
  expect_identical(env$echo_frequency$All[env$echo_frequency$Echoes == "0"], 1L)
  notes <- paste(utils::capture.output(eval(gfup_chunk("echo-notes"), env)), collapse = " ")
  expect_match(notes, "left out, whatever their echo count", fixed = TRUE)
})

test_that("a patient with no operation interval is not drawn, and the 0 row's note says why", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  fx <- echo_fixture()
  fx$d$iv_opyrs[3L] <- NA
  fp <- echo_panels(fx, "reop")
  env <- list2env(list(echo_counts = long_counts, fp = fp, figure_drawn = TRUE, echo_given = TRUE, dc_data = fx$d, ID = "id",
                       ECHO_BY = "reop", EVENTS = fx$events))
  utils::capture.output(eval(gfup_chunk("echo-summary"), env))
  expect_identical(env$echo_frequency$All[env$echo_frequency$Echoes == "0"], 1L)
  s <- env$echo_summary
  expect_identical(s$value[s$item == "Echoes of patients with no operation interval"], "2")
  notes <- paste(utils::capture.output(eval(gfup_chunk("echo-notes"), env)), collapse = " ")
  expect_match(notes, "no operation interval", fixed = TRUE)
})

test_that("with no way to split by outcome, the echo table says so and drops those columns", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  fx <- echo_fixture()
  fp <- echo_panels(fx, "reop")
  # The helper is gone from the installed hvtiPlotR: exists() says so for it alone.
  env <- list2env(list(echo_counts = NULL, echo_infinite = 0L, fp = fp, figure_drawn = TRUE, echo_given = TRUE,
                       dc_data = fx$d, ID = "id", ECHO_BY = "reop", EVENTS = fx$events,
                       exists = function(x, ...) !identical(x, ".followup_outcome") && base::exists(x, ...)))
  out <- utils::capture.output(eval(gfup_chunk("echo-summary"), env))
  expect_match(paste(out, collapse = " "), "not available with the installed hvtiPlotR", fixed = TRUE)
  expect_identical(names(env$echo_frequency), c("Echoes", "All"))
})

test_that("an error inside the outcome helper is not swallowed: a bad EVENTS entry stops with its own message", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  fx <- echo_fixture()
  fp <- echo_panels(fx, "reop")
  testthat::local_mocked_bindings(.followup_outcome = function(...) stop("bad event column"), .package = "hvtiPlotR")
  env <- list2env(list(echo_counts = NULL, echo_infinite = 0L, fp = fp, figure_drawn = TRUE, echo_given = TRUE,
                       dc_data = fx$d, ID = "id", ECHO_BY = "reop", EVENTS = fx$events))
  expect_error(utils::capture.output(eval(gfup_chunk("echo-summary"), env)), "bad event column")
})

# The figure chunks of the echo and potential sections over a built panel object, with save_figure(),
# figure_link() and .child() standing in: each saved figure is built, so a scale that warns on it fails the test.
# `with_echo` FALSE builds the panels with no echo input at all.
echo_figures <- function(echo_by = "reop", potential = FALSE, n_events = 1L, with_echo = TRUE) {
  withr::local_package("ggplot2")
  withr::local_package("hvtiPlotR")
  withr::local_pdf(tempfile(fileext = ".pdf"))
  fx <- echo_fixture(n_events)
  fp <- if (with_echo) {
    echo_panels(fx, echo_by)
  } else {
    suppressWarnings(hvtiPlotR::hv_followup_panels(fx$d, origin_year = 2000, panels = fx$panels, events = fx$events))
  }
  saved <- list()
  captions <- character()
  env <- list2env(list(
    fp = fp, figure_drawn = TRUE, echo_given = with_echo, ECHO_BY = echo_by, POTENTIAL = potential, ALPHA = 0.5,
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
  out <- utils::capture.output(testthat::expect_no_warning({
    for (label in c("echo-helpers", "potential-figures", "echo-figures")) eval(gfup_chunk(label), env)
  }))
  for (nm in names(saved)) testthat::expect_no_warning(ggplot2::ggplotGrob(saved[[nm]]))
  list(saved = saved, captions = captions, out = out)
}

test_that("the echo figures build without a warning when ECHO_BY is set and a count figure is drawn", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  r <- echo_figures()
  expect_setequal(names(r$saved), c("dc-gfup-echo", "dc-gfup-echo-count", "dc-gfup-echo-count-by"))
})

test_that("the echo figures carry the house color scale for the outcome, on the echo plot and the count-by plot", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  r <- echo_figures()
  ev <- c("No event", "Reoperation", "Death")
  # What the house palette gives these levels, from a plot that adds it the way the template does.
  ref <- ggplot2::ggplot(data.frame(x = 1, y = 1, o = factor(ev, levels = ev)), ggplot2::aes(x, y, color = o)) +
    hvtiPlotR::scale_color_hv(event = c("Dead", "Death"), censored = c("Alive", "No event"))
  col <- ggplot2::standardise_aes_names("color")  # ggplot2's own name for the aesthetic
  want <- ggplot2::ggplot_build(ref)$plot$scales$get_scales(col)$map(ev)
  for (nm in c("dc-gfup-echo", "dc-gfup-echo-count-by")) {
    sc <- ggplot2::ggplot_build(r$saved[[nm]])$plot$scales$get_scales(col)
    expect_s3_class(sc, "ScaleDiscreteHvRole")
    expect_equal(unname(sc$map(ev)), unname(want), info = nm)
  }
})

test_that("the echo figures build with four competing outcomes, each with a shape of its own", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  r <- echo_figures(n_events = 4L)
  sc <- ggplot2::ggplot_build(r$saved[["dc-gfup-echo"]])$plot$scales$get_scales("shape")
  expect_length(sc$palette(6L), 6L)
  expect_length(unique(unname(sc$palette(6L))), 6L)
})

test_that("the echo figures build without ECHO_BY, and draw no by-outcome count", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  r <- echo_figures(echo_by = NULL)
  expect_setequal(names(r$saved), c("dc-gfup-echo", "dc-gfup-echo-count"))
})

test_that("POTENTIAL with no echo choice draws the panel potential figures, and no echo one", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  r <- echo_figures(echo_by = NULL, potential = TRUE, with_echo = FALSE)
  expect_setequal(names(r$saved), c("dc-gfup-potential-all", "dc-gfup-potential-reop"))
  expect_match(paste(r$out, collapse = " "), "## Percent of potential follow-up", fixed = TRUE)
  # POTENTIAL off draws none, and prints no heading
  off <- echo_figures(echo_by = NULL, potential = FALSE, with_echo = FALSE)
  expect_length(off$saved, 0L)
  expect_false(grepl("potential", paste(off$out, collapse = " "), ignore.case = TRUE))
})

test_that("an echo with no outcome to color or shape it is drawn without a removed-rows warning", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  r <- echo_figures()
  expect_true(anyNA(r$saved[["dc-gfup-echo"]]$data$outcome))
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
gfup_echo_study <- function(edits, long = TRUE, .local_envir = parent.frame(), edit_built = identity) {
  s <- scaffold_gfup(edits, .local_envir = .local_envir, edit_built = edit_built)  # nolint: object_usage_linter.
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
  expect_match(html, 'id="echo-follow-up"', fixed = TRUE)
  expect_match(html, 'id="percent-of-potential-follow-up"', fixed = TRUE)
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

test_that("per-patient route: a patient with an echo and no ECHO_COUNT value is in no row, and the note counts them", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  fx <- echo_fixture()
  fx$d$iv_echo <- 1
  fx$d$n_echo <- 2L
  fx$d$n_echo[c(12L, 13L)] <- NA
  fp <- suppressWarnings(hvtiPlotR::hv_followup_panels(fx$d, origin_year = 2000, panels = fx$panels, events = fx$events,
                                                       echo_time_col = "iv_echo", id_col = "id", echo_by = "reop",
                                                       echo_count_col = "n_echo"))
  env <- list2env(list(echo_counts = NULL, echo_infinite = 0L, fp = fp, figure_drawn = TRUE, echo_given = TRUE,
                       dc_data = fx$d, ID = "id", ECHO_BY = "reop", EVENTS = fx$events))
  utils::capture.output(eval(gfup_chunk("echo-summary"), env))
  expect_identical(sum(env$echo_frequency$All), nrow(fx$d) - 2L)
  notes <- paste(utils::capture.output(eval(gfup_chunk("echo-notes"), env)), collapse = " ")
  expect_match(notes, "2 patients with an echo have no `ECHO_COUNT` value", fixed = TRUE)
  expect_match(notes, paste0("All sums to ", nrow(fx$d) - 2L, " of ", nrow(fx$d)), fixed = TRUE)
})

# The text of every "Before this goes in a manuscript" callout, as rendered, whitespace collapsed. Read through the
# HTML's structure, a div whose classes include "callout", not through the attributes Quarto writes on it, which
# change between Quarto releases (1.11 no longer writes the title as before).
manuscript_notice <- function(html) {
  divs <- xml2::xml_find_all(xml2::read_html(html), "//div[contains(concat(' ', normalize-space(@class), ' '), ' callout ')]")
  text <- xml2::xml_text(divs)
  text <- text[grepl("Before this goes in a manuscript", text, fixed = TRUE)]
  gsub("\\s+", " ", paste(text, collapse = " "))
}

# The report's main notice alone: the first "Before this goes in a manuscript" callout, the identifiability chunk's,
# which stands above the window table and is the one place a reader is told to look.
main_notice <- function(html) {
  divs <- xml2::xml_find_all(xml2::read_html(html), "//div[contains(concat(' ', normalize-space(@class), ' '), ' callout ')]")
  text <- xml2::xml_text(divs)
  gsub("\\s+", " ", text[grepl("Before this goes in a manuscript", text, fixed = TRUE)][1L])
}

# The second cell of the table row whose first cell reads `item`, whatever the table's markup around it.
table_value <- function(html, item) {
  cells <- xml2::xml_find_all(xml2::read_html(html), sprintf("//tr[td[1][normalize-space(.) = '%s']]/td[2]", item))
  trimws(xml2::xml_text(cells))
}

test_that("the echo tables and figures feed the small-count notice, which names no patient, value or date", {
  skip_on_cran()
  skip_if_not_installed("quarto")
  skip_if_not(quarto::quarto_available())
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  skip_if_not_installed("xml2")
  s <- gfup_echo_study(c(echo_edits, list("^ECHO_DATA <- NULL$" = "ECHO_DATA <- \"echo\"",
                                          "^ECHO_TIME <- NULL$" = "ECHO_TIME <- \"iv_echo\"")), long = FALSE)
  # Four echoes for three patients. Patient 1001 died at 0.1 years, so its echo at 5.5 is after death.
  echo <- data.frame(ccfid = c(1001L, 1002L, 1002L, 1003L), iv_echo = c(5.5, 0.05, 0.15, 0.2))
  utils::write.csv(echo, file.path(s$root, "datasets", "echo.csv"), row.names = FALSE)
  suppressMessages(hvtiRutilities::register_data(root = s$root, file = "echo.csv", dataset = "echo",
                                                 role = "named", population = "Synthetic echoes"))
  suppressWarnings(quarto::quarto_render(s$job, execute_dir = dirname(s$job), quiet = TRUE))
  html <- paste(readLines(sub("[.]qmd$", ".html", s$job), warn = FALSE), collapse = "\n")
  notice <- manuscript_notice(html)
  expect_match(notice, "Before this goes in a manuscript", fixed = TRUE)
  expect_match(notice, "Patients by number of echoes, All", fixed = TRUE)
  expect_match(notice, "Echo follow-up: Echoes after death", fixed = TRUE)
  expect_match(notice, "Last echo, years: median (15th, 85th percentile)", fixed = TRUE)
  expect_match(notice, "of the echo and potential follow-up figures are drawn from fewer than 5", fixed = TRUE)
  expect_match(notice, "outcome under repair", fixed = TRUE)
  # the close date says the latest echo can set it
  expect_match(html, "the latest echo can set it", fixed = TRUE)
  # flagged, never named: no patient, raw echo value or date in the notice
  for (bad in c("1001", "1002", "1003", "5.5", "0.05", "0.15")) expect_false(grepl(bad, notice, fixed = TRUE), info = bad)
  expect_false(grepl("[0-9]{4}-[0-9]{2}-[0-9]{2}", notice))
})

# An echo far beyond the rest: patient 11's at 30 years sets the estimated close date and is its own last echo.
# The follow-up table's columns the identifiability chunk reads, with no rows to check.
no_followup_rows <- data.frame(interval = character(), patients = character(), n = integer())

outlying_echo <- function() {
  fx <- echo_fixture()
  fx$e <- rbind(fx$e, data.frame(id = 11L, iv_echo = 30))
  fx
}

test_that("with no CLOSE_DATE an outlying echo interval is flagged beside FOLLOWUP, since it sets the close date", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  fx <- outlying_echo()
  fp <- echo_panels(fx, NULL)
  run <- function(close_date) {
    env <- list2env(list(figure_drawn = TRUE, fp = fp, .origin_year = 2000, OPYRS = "iv_opyrs", dc_data = fx$d,
                         EVENT = "dead", FOLLOWUP = "iv_dead", CHECKS = list(), ECHO = NULL, ECHO_TIME = "iv_echo",
                         echo_data = fx$e, CLOSE_DATE = close_date, GROUP = NULL,
                         close_date = fp$meta$close_date, followup_table = no_followup_rows, .potential_checks = NULL,
                         .unchecked = NULL))
    paste(utils::capture.output(eval(gfup_chunk("identifiability"), env)), collapse = " ")
  }
  expect_match(run(NULL), "largest value of `iv_echo`, and 1 patient lies far beyond", fixed = TRUE)
  # a CLOSE_DATE the study sets is not drawn from the echoes
  expect_false(grepl("`iv_echo`", run(as.Date("2030-01-01")), fixed = TRUE))
})

test_that("the echo checks flag an outlying last echo and every small echo count, and name no value", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  fx <- outlying_echo()
  env <- list2env(list(echo_counts = list(read = 81L, no_interval = 2L, where = 0L, outside = 0L),
                       fp = echo_panels(fx, "reop"), figure_drawn = TRUE, echo_given = TRUE, dc_data = fx$d,
                       ID = "id", ECHO_BY = "reop", EVENTS = fx$events, ECHO_TIME = "iv_echo", POTENTIAL = TRUE,
                       eplots = list(echo = 1, echo_count = 1, potential_echo = 1)))
  utils::capture.output(eval(gfup_chunk("echo-summary"), env))
  out <- paste(utils::capture.output(eval(gfup_chunk("echo-identifiability"), env)), collapse = " ")
  expect_match(out, "largest value of `iv_echo, last echo`, and 1 patient lies far beyond", fixed = TRUE)
  # the 2 echoes with no interval, and one outcome under reop of a single patient
  expect_match(out, "counts in `Echo follow-up: Echoes with a missing or infinite interval, left out`", fixed = TRUE)
  expect_match(out, "`outcome under reop` has 1 group", fixed = TRUE)
  # the potential-echo figure draws the censored alone; the echo figure all 40, which is not flagged
  expect_false(grepl("`Last echo, years", out, fixed = TRUE))
  expect_false(grepl("30", out, fixed = TRUE))
  # no echo choice and no POTENTIAL: nothing is printed
  env2 <- list2env(list(figure_drawn = TRUE, echo_given = FALSE, POTENTIAL = FALSE))
  expect_identical(utils::capture.output(eval(gfup_chunk("echo-identifiability"), env2)), character())
})

# Where any of `values` appears as a whole number in the page, trailing zeros allowed ("7.80"), with about 40
# characters on each side; empty when none does. The whole markup is searched, attributes and every script
# included, so a value inside an htmlwidget's or a table's JSON is found. Only two parts are left out: embedded
# images, and the run record (<script id="hvti-provenance">), whose JSON carries the render's duration and every
# package version. A bare substring search for "7.8" found "duration_seconds":7.8 or 17.8 there on a slow
# runner, and failed at random.
number_hits <- function(html, values) {
  page <- gsub("data:[^\"')]+", "", html)
  page <- gsub("(?is)<script[^>]*id=\"hvti-provenance\"[^>]*>.*?</script>", " ", page, perl = TRUE)
  pattern <- paste0("(?<![0-9.])(", paste(gsub(".", "\\.", values, fixed = TRUE), collapse = "|"), ")0*(?![0-9])")
  at <- gregexpr(pattern, page, perl = TRUE)[[1L]]
  if (at[[1L]] < 0L) return(character())
  vapply(at, function(i) substr(page, i - 40L, i + 45L), character(1L))
}

test_that("an echo with a negative interval and follow-up past the close date reach their tables and the notice", {
  skip_on_cran()
  skip_if_not_installed("quarto")
  skip_if_not(quarto::quarto_available())
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  skip_if_not_installed("xml2")
  # Patient 1007 is renamed Z9Q7 and one of its echoes moved to 3.14159, an ID and a time no report text holds,
  # so finding either anywhere in the page means it leaked.
  plant <- function(d) {
    d$ccfid <- as.character(d$ccfid)
    d$ccfid[d$ccfid == "1007"] <- "Z9Q7"
    d
  }
  s <- gfup_echo_study(c(echo_edits, list("^ECHO_DATA <- NULL$" = "ECHO_DATA <- \"echo\"",
                                          "^ECHO_TIME <- NULL$" = "ECHO_TIME <- \"iv_echo\"",
                                          "^CLOSE_DATE <- NULL$" = "CLOSE_DATE <- as.Date(\"2023-01-01\")")),
                       long = FALSE, edit_built = plant)
  # Two echoes for each of the first 30 patients, as gfup_echo_study() writes them, and one dated before its
  # operation; the 2023 close leaves the last few patients' follow-up past it. Written before it is registered,
  # since a job reads the registered version.
  i <- rep(1001:1030, each = 2)
  echo <- plant(data.frame(ccfid = i, iv_echo = rep(c(0.05, 0.08), 30) * (i - 1000)))
  echo$iv_echo[echo$ccfid == "Z9Q7"] <- c(3.14159, 7.777)
  echo <- rbind(echo, data.frame(ccfid = "1005", iv_echo = -0.3))
  utils::write.csv(echo, file.path(s$root, "datasets", "echo.csv"), row.names = FALSE)
  suppressMessages(hvtiRutilities::register_data(root = s$root, file = "echo.csv", dataset = "echo",
                                                 role = "named", population = "Synthetic echoes"))
  suppressWarnings(quarto::quarto_render(s$job, execute_dir = dirname(s$job), quiet = TRUE))
  html <- paste(readLines(sub("[.]qmd$", ".html", s$job), warn = FALSE), collapse = "\n")
  expect_identical(table_value(html, "Echoes with a negative interval"), "1")
  expect_match(table_value(html, "follow-up past the close date (patient-panels)"), "^[1-4]$")
  notice <- manuscript_notice(html)
  expect_match(notice, "Echo follow-up: Echoes with a negative interval", fixed = TRUE)
  expect_match(notice, "of the counts in follow-up past the close date (patient-panels)", fixed = TRUE)
  # The potential table's own past_close column, per panel, is checked as well.
  expect_match(notice, "of the counts in Potential follow-up: past_close", fixed = TRUE)
  expect_false(grepl("-0.3", notice, fixed = TRUE))
  # The long route marks echoes, several to a patient, and says so.
  expect_match(html, "[0-9]+ echoes marked[.]")
  expect_false(grepl("[0-9]+ with an echo marked", html))
  # No patient ID and no echo time anywhere in the page, the embedded images aside.
  page <- gsub("data:[^\"')]+", "", html)
  for (bad in c("Z9Q7", "3.14159", "3.1416", "7.777")) expect_false(grepl(bad, page, fixed = TRUE), info = bad)
  # 7.777 years is planted too, for its rounded forms, which are looked for as whole numbers in what the reader sees.
  hits <- number_hits(html, c("7.78", "7.8"))
  expect_length(hits, 0L)
  if (length(hits)) fail(paste("Rounded planted value in the page:", paste(hits, collapse = " | ")))
})

test_that("the rounded-value guard finds a whole number anywhere but the run record, and names what it found", {
  expect_length(number_hits("<p>Last echo 7.8 years</p>", c("7.78", "7.8")), 1L)
  expect_length(number_hits("<td>7.78</td><td>7.80</td>", c("7.78", "7.8")), 2L)
  expect_length(number_hits("<td title=\"7.8\">x</td>", "7.8"), 1L)
  expect_length(number_hits("<script type=\"application/json\">{\"x\":7.8}</script>", "7.8"), 1L)
  expect_length(number_hits("<td>17.8</td><td>27.85</td><td>7.85</td><td>1.7.8</td>", c("7.78", "7.8")), 0L)
  expect_length(number_hits(paste0("<script type=\"application/json\" id=\"hvti-provenance\">",
                                   "{\"duration_seconds\":7.8}</script>"), "7.8"), 0L)
  expect_match(number_hits("<p>Last echo 7.8 years</p>", "7.8"), "Last echo 7.8 years", fixed = TRUE)
})

test_that("the close-date check reads the echoes hvtiPlotR keeps, so dropped ones cannot hide an outlier", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  fx <- echo_fixture()
  # Patients 1-5 have the event at 0.05, so their 20 echoes over 0.3 to 6 come after it and are dropped. The 20
  # kept echoes lie in 0.1 to 1, and patient 31's at 4 is far beyond them.
  fx$d$ev1[1:5] <- 1
  fx$d$iv_ev1[1:5] <- 0.05
  fx$e <- data.frame(id = c(rep(1:5, each = 4L), 11:30, 31L),
                     iv_echo = c(seq(0.3, 6, length.out = 20L), seq(0.1, 1, length.out = 20L), 4))
  fp <- echo_panels(fx, "reop")
  env <- list2env(list(figure_drawn = TRUE, fp = fp, .origin_year = 2000, OPYRS = "iv_opyrs", dc_data = fx$d,
                       EVENT = "dead", FOLLOWUP = "iv_dead", CHECKS = list(), ECHO = NULL, ECHO_TIME = "iv_echo",
                       echo_data = fx$e, CLOSE_DATE = NULL, GROUP = NULL, close_date = fp$meta$close_date,
                       followup_table = no_followup_rows, .potential_checks = NULL, .unchecked = NULL))
  out <- paste(utils::capture.output(eval(gfup_chunk("identifiability"), env)), collapse = " ")
  expect_match(out, "largest value of `iv_echo`, and 1 patient lies far beyond", fixed = TRUE)
})

test_that("an echo with an infinite interval is dropped with the missing ones and counted there", {
  echoes <- data.frame(ccfid = c(1001L, 1001L, 1002L, 1003L), iv_echo = c(Inf, 0.5, NA, 0.7))
  env <- echo_chunk(echoes)
  expect_equal(nrow(env$echo_data), 2L)
  expect_true(all(is.finite(env$echo_data$iv_echo)))
  expect_equal(env$echo_counts$no_interval, 2L)
})

test_that("with every echo dropped the summary says so in a sentence, not as a quantile row of NA", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  fx <- echo_fixture()
  # Every patient has the event at 0.01 years, so every echo, at 0.5 or 1.5, is after it and dropped.
  fx$d$ev1 <- 1
  fx$d$iv_ev1 <- 0.01
  env <- list2env(list(echo_counts = long_counts, fp = echo_panels(fx, "reop"), figure_drawn = TRUE, echo_given = TRUE,
                       dc_data = fx$d, ID = "id", ECHO_BY = "reop", EVENTS = fx$events))
  out <- paste(utils::capture.output(eval(gfup_chunk("echo-summary"), env)), collapse = " ")
  expect_identical(nrow(env$fp$tables$echo), 0L)
  expect_match(out, "No patient has an echo counted", fixed = TRUE)
  expect_false("Last echo, years: median (15th, 85th percentile)" %in% env$echo_summary$item)
  expect_false(any(grepl("NA|Inf", env$echo_summary$value)))
})

test_that("echoes outside the cohort for an ID stored as text against a number say so where they are counted", {
  echoes <- data.frame(ccfid = c("1001", "01002", "Z1"), iv_echo = c(0.5, 0.7, 0.9))
  env <- echo_chunk(echoes)
  expect_equal(env$echo_counts$outside, 2L)
  expect_match(attr(env$echo_counts, "id_note"), "ccfid is numeric in the cohort and character in ECHO_DATA", fixed = TRUE)
  # no echo left: the stop gives the same hint
  err <- expect_error(echo_chunk(data.frame(ccfid = c("01001", "Z1"), iv_echo = c(0.5, 0.7))), "ECHO_DATA")
  expect_match(conditionMessage(err), "does not match 2", fixed = TRUE)
  # IDs of one kind carry no note
  expect_null(attr(echo_chunk(data.frame(ccfid = c(1001L, 2001L), iv_echo = c(0.5, 0.7)))$echo_counts, "id_note"))
})

test_that("the outside-cohort row of the echo summary carries the ID note, and the dead unmatched row is gone", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  fx <- echo_fixture()
  counts <- structure(list(read = 82L, no_interval = 0L, where = 0L, outside = 2L), id_note = " (id is numeric ...)")
  env <- list2env(list(echo_counts = counts, fp = echo_panels(fx, "reop"), figure_drawn = TRUE, echo_given = TRUE,
                       dc_data = fx$d, ID = "id", ECHO_BY = "reop", EVENTS = fx$events))
  utils::capture.output(eval(gfup_chunk("echo-summary"), env))
  s <- env$echo_summary
  expect_identical(s$value[s$item == "Echoes of patients outside this cohort"], "2 (id is numeric ...)")
  expect_false("Echoes matching no patient" %in% s$item)
})

test_that("a same-day duplicate echo stops naming ECHO_KEY, the choice to edit, not the cohort's KEY", {
  echoes <- data.frame(ccfid = c(1001L, 1001L, 1002L), iv_echo = c(0.5, 0.5, 0.7))
  err <- expect_error(echo_chunk(echoes), "ECHO_KEY repeats")
  expect_match(conditionMessage(err), "ECHO_KEY <- c(ID, ECHO_TIME, \"echo_type\")", fixed = TRUE)
  expect_false(grepl("(^|[^_])KEY <-", conditionMessage(err)))
})

test_that("per-patient route: a cohort with two rows for one ID stops, naming the repeat", {
  echoes <- data.frame(ccfid = 1001L, iv_echo = 0.5)
  # echo_chunk() merges dc_data into its 30-row default, so the cohort given here is 30 rows too.
  err <- expect_error(echo_chunk(echoes, ECHO_DATA = NULL, dc_data = data.frame(ccfid = c(1001L, 1001L, 1003:1030))),
                      "1 value of ID repeats in the cohort")
  expect_match(conditionMessage(err), "ECHO_DATA", fixed = TRUE)
  expect_no_error(echo_chunk(echoes, ECHO_DATA = NULL))
})

test_that("the potential table's past_close counts reach the notice as counts, not patients in a cell", {
  env <- list2env(list(figure_drawn = TRUE, .potential_rows = list(),
                       potential_table = data.frame(panel = c("All deaths", "Repair"), past_close = c(2L, 0L))))
  eval(gfup_chunk("potential-identifiability"), env)
  expect_identical(env$.potential_checks, data.frame(check = "count", column = "Potential follow-up: past_close",
                                                     count = 1L))
  env$potential_table$past_close <- c(0L, 7L)
  eval(gfup_chunk("potential-identifiability"), env)
  expect_identical(nrow(env$.potential_checks), 0L)
})

test_that("the echo summary checks echo counts as counts and patient counts as patients", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  fx <- echo_fixture()
  env <- list2env(list(echo_counts = list(read = 81L, no_interval = 2L, where = 0L, outside = 0L),
                       fp = echo_panels(fx, "reop"), figure_drawn = TRUE, echo_given = TRUE, dc_data = fx$d,
                       ID = "id", ECHO_BY = "reop", EVENTS = fx$events, ECHO_TIME = "iv_echo", POTENTIAL = FALSE,
                       eplots = list(echo = 1)))
  utils::capture.output(eval(gfup_chunk("echo-summary"), env))
  out <- paste(utils::capture.output(eval(gfup_chunk("echo-identifiability"), env)), collapse = " ")
  expect_match(out, "1 of the counts in `Echo follow-up: Echoes with a missing or infinite interval, left out` is under 5",
               fixed = TRUE)
})

test_that("per-patient route: an infinite ECHO_TIME is set missing, counted and reported, and the figure is drawn", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  env <- echo_chunk(data.frame(ccfid = 1001L, iv_echo = 0.5), ECHO_DATA = NULL,
                    dc_data = data.frame(ccfid = 1001:1030, iv_echo = c(Inf, -Inf, NA, rep(0.5, 27L))))
  expect_identical(env$echo_infinite, 2L)
  expect_true(all(is.na(env$dc_data$iv_echo[1:3])))
  expect_equal(env$dc_data$iv_echo[4:30], rep(0.5, 27L))
  # the long route counts its own with the missing ones, so it sets none here
  expect_identical(echo_chunk(data.frame(ccfid = 1001L, iv_echo = 0.5))$echo_infinite, 0L)
  # the summary reports the count on the per-patient route
  fx <- echo_fixture()
  fx$d$iv_echo <- 1
  fp <- suppressWarnings(hvtiPlotR::hv_followup_panels(fx$d, origin_year = 2000, panels = fx$panels, events = fx$events,
                                                       echo_time_col = "iv_echo", id_col = "id", echo_by = "reop"))
  env <- list2env(list(echo_counts = NULL, echo_infinite = 2L, fp = fp, figure_drawn = TRUE, echo_given = TRUE,
                       dc_data = fx$d, ID = "id", ECHO_BY = "reop", EVENTS = fx$events))
  utils::capture.output(eval(gfup_chunk("echo-summary"), env))
  s <- env$echo_summary
  expect_identical(s$value[s$item == "Patients whose echo interval is infinite, left out"], "2")
  # Why it is set missing: with no CLOSE_DATE an infinite echo makes the estimated close date infinite, and
  # hvtiPlotR stops on the potential follow-up it counts against it, which loses the figure; a missing one is drawn.
  draw <- function(d) {
    suppressWarnings(hvtiPlotR::hv_followup_panels(d, origin_year = 2000, panels = fx$panels, events = fx$events,
                                                   echo_time_col = "iv_echo", id_col = "id"))
  }
  fx$d$iv_echo[1L] <- Inf
  expect_error(draw(fx$d), "TRUE/FALSE", fixed = TRUE)
  fx$d$iv_echo[1L] <- NA
  expect_true(is.finite(draw(fx$d)$meta$close_date))
})

test_that("the ID-kind hint shows only when an unmatched echo would match as text", {
  # a factor cohort ID against a numeric echo ID: 2001 is a genuine outsider, and no hint is given
  env <- echo_chunk(data.frame(ccfid = c(1001L, 2001L), iv_echo = c(0.5, 0.7)),
                    dc_data = data.frame(ccfid = factor(1001:1030)))
  expect_equal(env$echo_counts$outside, 1L)
  expect_null(attr(env$echo_counts, "id_note"))
  # "01002" would match 1002 read as text, its leading zero aside, so the hint is given
  env <- echo_chunk(data.frame(ccfid = c("1001", "01002", "Z1"), iv_echo = c(0.5, 0.7, 0.9)))
  expect_match(attr(env$echo_counts, "id_note"), "does not match 2", fixed = TRUE)
})

test_that("an ECHO_WHERE refusal keeps its condition class through the re-worded echo-read error", {
  echoes <- data.frame(ccfid = c(1001L, 1002L), iv_echo = c(0.5, 0.7))
  expect_error(echo_chunk(echoes, ECHO_WHERE = quote(ccfid > 1000L)), class = "hvtiRtemplates_where_identifier")
  # and a key repeat still names ECHO_KEY
  expect_error(echo_chunk(data.frame(ccfid = c(1001L, 1001L), iv_echo = c(0.5, 0.5))), "ECHO_KEY repeats")
})

test_that("each echo and potential figure counts its patients in a sparse calendar year, as the panels do", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  # 20 patients, 10 operated in 2000 and 10 in 2001, all alive. Eight have an echo: one operated in 2000, seven in
  # 2001. Every figure of the cohort has 10 a year, but the echo figures draw the 2000 patient alone in that year.
  d <- data.frame(id = 1:20, iv_opyrs = rep(c(0.5, 1.5), each = 10L), dead = 0, iv_dead = 5)
  e <- data.frame(id = c(1L, 11:17), iv_echo = 1)
  panels <- list(all = list(status = "dead", time = "iv_dead"))
  fp <- suppressWarnings(hvtiPlotR::hv_followup_panels(d, origin_year = 2000, panels = panels, echo = e,
                                                       echo_time_col = "iv_echo", id_col = "id"))
  env <- list2env(list(echo_counts = list(read = 8L, no_interval = 0L, where = 0L, outside = 0L), echo_infinite = 0L,
                       fp = fp, figure_drawn = TRUE, echo_given = TRUE, dc_data = d, ID = "id", ECHO_BY = NULL,
                       EVENTS = list(), ECHO_TIME = "iv_echo", POTENTIAL = TRUE, OPYRS = "iv_opyrs", .origin_year = 2000,
                       eplots = list(echo = 1, echo_count = 1, potential_all = 1, potential_echo = 1)))
  utils::capture.output(eval(gfup_chunk("echo-summary"), env))
  out <- paste(utils::capture.output(eval(gfup_chunk("echo-identifiability"), env)), collapse = " ")
  year <- "had their operation in a calendar year of fewer than 5 patients"
  for (figure in c("echo triangle", "echo count", "potential, echo")) {
    expect_match(out, paste0("1 patient in `iv_opyrs, ", figure, "` ", year), fixed = TRUE, info = figure)
  }
  # the cohort's own potential figure has 10 a year, and is not flagged
  expect_false(grepl("`iv_opyrs, potential, all`", out, fixed = TRUE))
  # a figure that is not drawn is not checked
  env$eplots <- list(echo = 1)
  out <- paste(utils::capture.output(eval(gfup_chunk("echo-identifiability"), env)), collapse = " ")
  expect_false(grepl("potential, echo", out, fixed = TRUE))
  expect_false(grepl("echo count", out, fixed = TRUE))
})

test_that("a small GROUP level, a year of one patient in a group's facet and the window's extremes are flagged", {
  skip_on_cran()
  skip_if_not_installed("quarto")
  skip_if_not(quarto::quarto_available())
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  skip_if_not_installed("xml2")
  # Group B holds 2 patients. Patient 21 is group A's one operation of 1991, a year the cohort fills with group C's
  # five. Patient 1, alive, has the one operation of 1980, so the longest follow-up possible is theirs alone, and
  # patient 5's 15 years of iv_fup, drawn by a second panel, is the longest recorded there.
  cohort <- function(b) {
    i <- seq_len(40L)
    b$arm <- ifelse(i <= 21L, "A", ifelse(i <= 38L, "C", "B"))
    b$iv_opyrs <- ifelse(i == 1L, 0.5, ifelse(i <= 11L, 10.5, ifelse(i <= 20L | i >= 27L, 12.5, 11.5)))
    b$dead <- as.integer(i %in% 30:33)
    b$iv_dead <- ifelse(b$dead == 1L, 2, 3 + (i %% 3L) / 10)
    b$iv_fup <- ifelse(i == 5L, 15, b$iv_dead)
    b
  }
  s <- gfup_echo_study(c(base_edits, list(
    "^GROUP <- NULL$" = "GROUP <- \"arm\"",
    "^  all = list\\(status = \"dead\", time = \"iv_dead\", title = \"All deaths\"\\)$" =
      "  all = list(status = \"dead\", time = \"iv_dead\", title = \"All deaths\"), fup = list(status = \"dead\", time = \"iv_fup\")"
  )), long = FALSE, edit_built = cohort)
  suppressWarnings(quarto::quarto_render(s$job, execute_dir = dirname(s$job), quiet = TRUE))
  html <- paste(readLines(sub("[.]qmd$", ".html", s$job), warn = FALSE), collapse = "\n")
  # The rendered notice sets each column name as code, so the text carries no backticks.
  notice <- manuscript_notice(html)
  expect_match(notice, "arm has 1 group of fewer than 5 patients", fixed = TRUE)
  expect_match(notice, "iv_opyrs, all, arm: A", fixed = TRUE)
  expect_match(notice, "first and last operation holds an exact date for 2 patients", fixed = TRUE)
  expect_match(notice, "Potential follow-up: max_possible, All deaths", fixed = TRUE)
  expect_match(notice, "Potential follow-up: max_recorded, fup (iv_fup)", fixed = TRUE)
  # The cohort's findings and each group's facet are in the main notice itself, not a callout further down; so is the
  # close date, estimated here from the latest operation and its follow-up, one patient's.
  main <- main_notice(html)
  expect_match(main, "iv_opyrs, all, arm: A", fixed = TRUE)
  expect_match(main, "arm has 1 group of fewer than 5 patients", fixed = TRUE)
  expect_match(main, "close date (estimated) holds an exact date for 1 patient", fixed = TRUE)
  expect_equal(lengths(regmatches(notice, gregexpr("iv_opyrs, all, arm: A", notice, fixed = TRUE))), 1L)
  # Flagged, never suppressed: every table and the by-group figure still print.
  expect_true(nzchar(table_value(html, "first operation")))
  expect_true(nzchar(table_value(html, "last operation")))
  expect_match(html, "Follow-up by interval within each GROUP", fixed = TRUE)
  expect_match(html, "max_possible", fixed = TRUE)
  expect_true(file.exists(file.path(s$root, "graphs", "dc-gfup-all-by-group.pdf")) ||
                length(list.files(s$root, "dc-gfup-all-by-group", recursive = TRUE)) > 0L)
})

test_that("the potential table's patients are checked per panel, so a panel of 2 is flagged with no outlier", {
  # Two patients cannot place a value 3 IQR beyond the quartiles, so the maxima's check is silent here.
  v <- data.frame(max_recorded = c(4, 5), max_possible = c(6, 7))
  rows <- list(structure(data.frame(panel = "All deaths"), values = v), structure(data.frame(panel = "Repair"), values = v))
  panels <- list(all = list(time = "iv_dead"), repair = list(time = "iv_fup"))
  env <- list2env(list(figure_drawn = TRUE, .potential_rows = rows, PANELS = panels,
                       potential_table = data.frame(panel = c("All deaths", "Repair"), patients = c(30L, 2L),
                                                    past_close = c(0L, 0L))))
  checks <- function() {
    eval(gfup_chunk("potential-identifiability"), env)
    env$.potential_checks
  }
  expect_identical(checks(), data.frame(check = "quantile", column = "Potential follow-up, Repair", count = 1L))
  env$potential_table$patients <- c(30L, 0L)
  expect_identical(nrow(checks()), 0L)
})

test_that("a group of many patients with few follow-ups, and a panel of 2, are flagged by the n the tables print", {
  skip_on_cran()
  skip_if_not_installed("quarto")
  skip_if_not(quarto::quarto_available())
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  skip_if_not_installed("xml2")
  # Group B holds 10 patients, 8 of them with no iv_dead: the GROUP table prints n = 2 and their own minimum and
  # maximum, though the group is 10. The fup panel records iv_fup for 2 patients only.
  cohort <- function(b) {
    i <- seq_len(nrow(b))
    b$arm <- ifelse(i <= 10L, "B", "A")
    b$iv_dead[i <= 8L] <- NA
    b$iv_fup <- ifelse(i %in% c(20L, 21L), b$iv_dead, NA)
    b
  }
  s <- gfup_echo_study(c(base_edits, list(
    "^GROUP <- NULL$" = "GROUP <- \"arm\"",
    "^  all = list\\(status = \"dead\", time = \"iv_dead\", title = \"All deaths\"\\)$" =
      "  all = list(status = \"dead\", time = \"iv_dead\", title = \"All deaths\"), fup = list(status = \"dead\", time = \"iv_fup\")"
  )), long = FALSE, edit_built = cohort)
  suppressWarnings(quarto::quarto_render(s$job, execute_dir = dirname(s$job), quiet = TRUE))
  html <- paste(readLines(sub("[.]qmd$", ".html", s$job), warn = FALSE), collapse = "\n")
  main <- main_notice(html)
  expect_match(main, "iv_dead, arm: B is drawn from fewer than 5 patients", fixed = TRUE)
  expect_false(grepl("arm has 1 group of fewer than 5", main, fixed = TRUE))
  expect_match(main, "Potential follow-up, fup is drawn from fewer than 5 patients", fixed = TRUE)
  # Flagged, never suppressed: both tables still print the rows the notice names.
  expect_match(html, "Follow-up by interval within each GROUP", fixed = TRUE)
  expect_match(html, "max_recorded", fixed = TRUE)
  expect_match(html, "<td[^>]*>fup</td>")
})

test_that("a follow-up table row is checked by the n it prints, so an Event row of 2 is flagged in the main notice", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  fx <- outlying_echo()
  fp <- echo_panels(fx, NULL)
  rows <- data.frame(interval = "iv_dead", patients = c("All patients", "Event", "Censored"), n = c(40L, 2L, 38L))
  run <- function(followup_table) {
    env <- list2env(list(figure_drawn = TRUE, fp = fp, .origin_year = 2000, OPYRS = "iv_opyrs", dc_data = fx$d,
                         EVENT = "dead", FOLLOWUP = "iv_dead", CHECKS = list(), ECHO = NULL, ECHO_TIME = NULL,
                         echo_data = NULL, CLOSE_DATE = as.Date("2030-01-01"), GROUP = NULL,
                         close_date = as.Date("2030-01-01"), followup_table = followup_table, .potential_checks = NULL,
                         .unchecked = NULL))
    paste(utils::capture.output(eval(gfup_chunk("identifiability"), env)), collapse = " ")
  }
  out <- run(rows)
  expect_match(out, "`iv_dead, Event` is drawn from fewer than 5 patients", fixed = TRUE)
  expect_false(grepl("iv_dead, All patients", out, fixed = TRUE))
  expect_false(grepl("iv_dead, Censored", out, fixed = TRUE))
  rows$n[[2L]] <- 0L
  expect_false(grepl("iv_dead, Event", run(rows), fixed = TRUE))
})

# The identifiability chunk over the outlying-echo cohort, with the follow-up table, GROUP and window meta given.
defect_notice <- function(followup_table, group_table = NULL, meta = list()) {
  fx <- outlying_echo()
  fp <- echo_panels(fx, NULL)
  fp$meta[names(meta)] <- meta
  group <- if (!is.null(group_table)) "arm"
  if (!is.null(group)) fx$d$arm <- "A"
  env <- list2env(list(figure_drawn = TRUE, fp = fp, .origin_year = 2000, OPYRS = "iv_opyrs", dc_data = fx$d,
                       EVENT = "dead", FOLLOWUP = "iv_dead", CHECKS = list(), ECHO = NULL, ECHO_TIME = NULL,
                       echo_data = NULL, CLOSE_DATE = as.Date("2030-01-01"), GROUP = group,
                       close_date = as.Date("2030-01-01"), followup_table = followup_table, .potential_checks = NULL,
                       .unchecked = NULL, group_table = group_table, group_values = factor(rep("A", nrow(fx$d))),
                       group_panels = list()))
  paste(utils::capture.output(eval(gfup_chunk("identifiability"), env)), collapse = " ")
}

test_that("each follow-up table row's missing, negative and zero counts are checked as counts", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  rows <- data.frame(interval = "iv_dead", patients = c("All patients", "Event", "Censored"), n = c(40L, 20L, 20L),
                     missing = 0L, negative = c(2L, 2L, 0L), zero = c(0L, 0L, 7L))
  out <- defect_notice(rows)
  expect_match(out, "2 of the counts in `iv_dead, negative` are under 5", fixed = TRUE)
  expect_false(grepl("`iv_dead, zero`", out, fixed = TRUE))
  expect_false(grepl("`iv_dead, missing`", out, fixed = TRUE))
  rows$negative <- 0L
  expect_false(grepl("iv_dead, negative", defect_notice(rows), fixed = TRUE))
})

test_that("a GROUP table row's missing count is checked as a count", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  rows <- data.frame(interval = "iv_dead", patients = "All patients", n = 40L, missing = 0L, negative = 0L, zero = 0L)
  groups <- data.frame(interval = "iv_dead", arm = "A", n = 39L, missing = 1L)
  out <- defect_notice(rows, groups)
  expect_match(out, "1 of the counts in `iv_dead, missing by arm` is under 5", fixed = TRUE)
  groups$missing <- 0L
  expect_false(grepl("missing by arm", defect_notice(rows, groups), fixed = TRUE))
})

test_that("the window table's patient counts are checked as counts", {
  skip_if_not_installed("hvtiPlotR", "2.8.29")
  rows <- data.frame(interval = "iv_dead", patients = "All patients", n = 40L, missing = 0L, negative = 0L, zero = 0L)
  out <- defect_notice(rows, meta = list(n_opyrs_missing = 3L, n_opyrs_negative = 0L))
  expect_match(out, "1 of the counts in `window table: operation year missing` is under 5", fixed = TRUE)
  expect_false(grepl("window table: operation before origin", out, fixed = TRUE))
  expect_false(grepl("window table: patients", out, fixed = TRUE))
})
