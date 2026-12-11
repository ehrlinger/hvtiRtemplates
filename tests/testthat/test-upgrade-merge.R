# upgrade_job() merges a study's code edits in `edit-*` and `optional-*` chunks
# from the template the job was copied from (asked 2026-12-10).

token <- paste0("ED", "IT", ":")
chunk <- function(label, ...) c("```{r}", paste("#| label:", label), c(...), "```")

upgrade_report <- function(job) {
  f <- Sys.glob(file.path(dirname(job), "_archive", paste0(sub("[.]qmd$", "", basename(job)), ".[0-9]*-upgrade.md")))
  stopifnot(length(f) == 1L)
  f
}

# As though the template had moved since the job was written, as in test-upgrade-job.R.
local_template_moved <- function(env = parent.frame()) {
  real <- hvtiRtemplates:::.upgrade_lines
  testthat::local_mocked_bindings(.upgrade_lines = function(old, new, ...) {
    upgraded <- real(old, new, ...)
    upgraded$lines <- c(upgraded$lines, "<!-- moved -->")
    upgraded
  }, .package = "hvtiRtemplates", .env = env)
}

test_that("a line only the study changed is kept, and one only the template changed is taken", {
  base <- chunk("edit-x", "a <- f(1)", "b <- 2", "c <- g(3)")
  job <- chunk("edit-x", "a <- f(10)", "b <- 2", "c <- g(3)")
  tmpl <- chunk("edit-x", "a <- f(1)", "b <- 2", "c <- g(30)")
  m <- .merge_job(job, tmpl, list(exact = list(base)))
  expect_identical(m$lines, chunk("edit-x", "a <- f(10)", "b <- 2", "c <- g(30)"))
  expect_identical(m$regions$status, "merged")
  expect_identical(m$regions$conflicts, 0L)
  # The template's own change alone is not an edit to carry.
  m <- .merge_job(base, tmpl, list(exact = list(base)))
  expect_identical(m$lines, tmpl)
  expect_identical(nrow(m$regions), 0L)
})

test_that("where both changed a line, the study's is kept and the template's is commented below it", {
  base <- chunk("optional-y", "x <- 1", "y <- 2")
  job <- chunk("optional-y", "x <- 1", "y <- 20")
  tmpl <- chunk("optional-y", "x <- 1", "y <- 200")
  m <- .merge_job(job, tmpl, list(exact = list(base)))
  out <- m$lines
  i <- which(out == "y <- 20")
  expect_length(i, 1L)
  expect_true(grepl(token, out[[i + 1L]], fixed = TRUE))
  expect_identical(out[[i + 2L]], "# y <- 200")
  expect_false("y <- 200" %in% out)
  expect_identical(m$regions$conflicts, 1L)
  expect_no_error(parse(text = out[3:(length(out) - 1L)]))
})

test_that("choices are masked, so a study's value never conflicts with the template's default", {
  base <- chunk("edit-study-choices", "DATASET <- \"built\"", "phases <- list(1)", "f(1)")
  job <- chunk("edit-study-choices", "DATASET <- \"mine\"", "phases <- list(2)", "f(2)")
  tmpl <- chunk("edit-study-choices", "DATASET <- \"new\"", "phases <- list(3)", "f(1)", "NEW <- 1")
  m <- .merge_job(job, tmpl, list(exact = list(base)))
  # The choices keep the template's text here; .upgrade_lines() carries the study's.
  expect_identical(m$lines, chunk("edit-study-choices", "DATASET <- \"new\"", "phases <- list(3)", "f(2)", "NEW <- 1"))
  u <- .upgrade_lines(job, m$lines, merged = m$regions$chunk)
  expect_identical(u$lines, chunk("edit-study-choices", "DATASET <- \"mine\"", "phases <- list(2)", "f(2)", "NEW <- 1"))
})

test_that("a comment both sides changed keeps the study's, and a marker the study resolved stays resolved", {
  base <- chunk("edit-x", paste("#", token, "pick one"), "a <- 1")
  job <- chunk("edit-x", "# picked because the cohort is small", "a <- 1")
  tmpl <- chunk("edit-x", paste("#", token, "pick one of two"), "a <- 1")
  m <- .merge_job(job, tmpl, list(exact = list(base)))
  expect_identical(m$lines, job)
  expect_identical(m$regions$conflicts, 0L)
})

test_that("without a base, a chunk whose code differs keeps the study's code and flags the template's", {
  job <- chunk("edit-x", "a <- 10", "DATASET <- \"mine\"")
  tmpl <- chunk("edit-x", "a <- 1", "DATASET <- \"built\"", "NEW <- 1")
  m <- .merge_job(job, tmpl)
  out <- m$lines
  expect_true("a <- 10" %in% out)
  expect_true("NEW <- 1" %in% out)
  expect_true("# a <- 1" %in% out)
  expect_true(any(grepl(token, out, fixed = TRUE)))
  expect_identical(m$regions$status, "no base")
  # Only comments differ: the template's chunk, as before.
  m <- .merge_job(chunk("edit-x", "# old words", "a <- 1"), chunk("edit-x", "# new words", "a <- 1"))
  expect_identical(m$lines, chunk("edit-x", "# new words", "a <- 1"))
})

test_that("a merged chunk with a marked conflict still parses", {
  base <- chunk("edit-x", "f(", "  1", ")")
  job <- chunk("edit-x", "f(", "  2", ")", "g(", "  1", ")")
  tmpl <- chunk("edit-x", "h(", "  1", ")")
  m <- .merge_job(job, tmpl, list(exact = list(base)))
  expect_no_error(parse(text = m$lines[3:(length(m$lines) - 1L)]))
  expect_true(all(c("f(", "  2") %in% m$lines))
  # The template's `h(` is beside the study's edit, so it is marked, not applied.
  expect_false("h(" %in% m$lines)
  expect_identical(m$regions$conflicts, 1L)
})

test_that("upgrade_job() keeps an hz job's Shape B and its alternative model", {
  root <- migration_study_fixture()
  job <- add_job("hz", "dead", "hz", root = root, open = FALSE)
  lines <- readLines(job)
  # Shape B in edit-start, uncommented and Shape A's prose left as it was.
  b <- grep("^# (ev_times|t_half_0|theta0  ) +<- ", lines)
  expect_length(b, 3L)
  lines[b] <- sub("^# ", "", lines[b])
  lines <- sub("^ALT_PHASES <- NULL$", "ALT_PHASES <- c(phases, list(constant = hzr_phase(\"constant\")))", lines)
  writeLines(lines, job)
  local_template_moved()
  upgraded <- upgrade_job(job, open = FALSE)
  out <- readLines(upgraded)
  expect_true(all(lines[b] %in% out))
  expect_true("ALT_PHASES <- c(phases, list(constant = hzr_phase(\"constant\")))" %in% out)
  report <- readLines(upgrade_report(upgraded))
  expect_true("- `edit-start`: your edits kept" %in% report)
  expect_true("- `optional-alt-model-choices`: your edits kept" %in% report)
})

test_that("a choice sharing a line with study code keeps that code, under a marker", {
  # Review of #793: the chunk cannot be merged, and the template's text alone would drop the subset unseen.
  root <- migration_study_fixture()
  job <- add_job("dc", "cohort", "eda", root = root, qualifier = "general")
  lines <- readLines(job)
  i <- grep("^DATASET <- ", lines)
  lines[[i]] <- 'DATASET <- "built_r"; d <- subset(d, age >= 18)'
  writeLines(lines, job)
  local_template_moved()
  upgraded <- upgrade_job(job, open = FALSE)
  out <- readLines(upgraded)
  expect_identical(grep("^DATASET <- ", out, value = TRUE), 'DATASET <- "built_r"; d <- subset(d, age >= 18)')
  at <- grep("shares a line with other code", out, fixed = TRUE)
  expect_length(at, 1L)
  expect_true(grepl(token, out[[at]], fixed = TRUE))
  report <- readLines(upgrade_report(upgraded))
  expect_true(any(grepl("^- `edit-study-choices`: a choice there shares a line with other code", report)))
  # A two-statement line of choices alone is still just carried.
  m <- .merge_job(chunk("edit-x", "A <- 2; B <- 3"), chunk("edit-x", "A <- 1; B <- 1"))
  expect_identical(m$lines, chunk("edit-x", "A <- 1; B <- 1"))
  expect_identical(nrow(m$regions), 0L)
})

test_that("a choice the template adds where both sides changed the code is written live", {
  # Rollup review of 1.7.4: it was written only inside the commented-out
  # template block, so the job failed on an undefined object.
  base <- chunk("edit-x", "a <- f(1)")
  job <- chunk("edit-x", "a <- f(10)")
  tmpl <- chunk("edit-x", "ONE_DAY <- 1 / 365.2425", "a <- f(1, ONE_DAY)")
  m <- .merge_job(job, tmpl, list(exact = list(base)))
  out <- m$lines
  expect_true("a <- f(10)" %in% out)
  expect_true("ONE_DAY <- 1 / 365.2425" %in% out)
  expect_true("# a <- f(1, ONE_DAY)" %in% out)
  expect_identical(m$regions$conflicts, 1L)
  expect_no_error(parse(text = out[3:(length(out) - 1L)]))
})

test_that("a choice the study already sets elsewhere in the chunk is not written a second time", {
  # Review of #800: the template's default would land below the study's value and override it.
  job <- chunk("edit-x", "ONE_DAY <- 1 / 365", "b <- 2", "a <- f(10)")
  base <- chunk("edit-x", "b <- 2", "a <- f(1)")
  tmpl <- chunk("edit-x", "b <- 2", "ONE_DAY <- 1 / 365.2425", "a <- f(1, ONE_DAY)")
  m <- .merge_job(job, tmpl, list(exact = list(base)))
  expect_length(grep("^ONE_DAY <- ", m$lines), 1L)
  # The choice keeps the template's text here; .upgrade_lines() carries the study's.
  u <- .upgrade_lines(job, m$lines, merged = m$regions$chunk, any_case = character())
  expect_identical(grep("^ONE_DAY <- ", u$lines, value = TRUE), "ONE_DAY <- 1 / 365")
})
