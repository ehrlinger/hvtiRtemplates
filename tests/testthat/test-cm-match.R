test_that("cm-match is an analyses template that add_job() scaffolds by its full name", {
  expect_true(file.exists(template_path("cm", "match")))
  root <- tempfile("cm-")
  withr::defer(unlink(root, recursive = TRUE))
  suppressMessages(hvtiRutilities::study_setup(root, study = "Synthetic", study_tracker_id = 42L, renv = FALSE))
  job <- add_job("cm", "treatment", "propensity", root = root, qualifier = "match")
  expect_match(basename(job), "^cm[.]match[.]treatment[.]propensity[.]qmd$")
})

test_that("the caliper takes its scale from the one choice set, and refuses both or neither", {
  src <- readLines(template_path("cm", "match"), warn = FALSE)
  run <- function(sd, abs) {
    env <- new.env()
    env$CALIPER_SD <- sd
    env$CALIPER <- abs
    env$ESTIMAND <- "ATT"
    env$TRIM <- NULL
    env$SEED <- 1L
    env$REGISTER <- FALSE
    eval(parse(text = lm_chunk(src, "check-choices")), envir = env)
    env$.scale
  }
  expect_identical(run(0.2, NULL), "logit")
  expect_identical(run(NULL, 0.1), "probability")
  expect_error(run(0.2, 0.1), "Set CALIPER_SD or CALIPER, not both")
  expect_error(run(NULL, NULL), "Set CALIPER_SD or CALIPER")
})

test_that("the template explains each decision it carries (spec 2.5)", {
  txt <- paste(readLines(template_path("cm", "match"), warn = FALSE), collapse = "\n")
  for (why in c("before any outcome model", "registered", "same question", "pair_id", "two groups",
                "Austin", "0.1", "probability scale")) {
    expect_match(txt, why, fixed = TRUE, info = why)
  }
})
