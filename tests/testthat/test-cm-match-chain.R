# The whole chain in one study: lm-propensity_binary scores, cm-match matches and registers, and the two readers
# (dc-stddiff, lp-mirror) read the registered match_set as FINAL reports. Each render is a Quarto render, so this
# is slow and skips on CRAN. Renders use the library this session resolves packages from (R_LIBS), so install the
# branch into a private library first.

test_that("lm-propensity_binary, cm-match, dc-stddiff and lp-mirror chain through the registered match_set", {
  skip_on_cran()
  skip_if_not(quarto::quarto_available(), "Quarto is not installed")
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  withr::local_envvar(R_LIBS = paste(.libPaths(), collapse = .Platform$path.sep))

  fit <- lm_render_fixture("propensity_binary", data = lp_data(), render = FALSE)
  root <- fit$root
  work <- function(job, lines = character()) {
    src <- gsub("EDIT:", "REVIEWED:", readLines(job, warn = FALSE), fixed = TRUE)
    for (line in lines) {
      key <- sub(" .*", "", line)
      src[grepl(paste0("^", key, " <- "), src)] <- line
    }
    writeLines(src, job)
    job
  }
  html <- function(job) paste(readLines(sub("[.]qmd$", ".html", job), warn = FALSE), collapse = "\n")

  # 1. The score bundle, rendered as a final report.
  render_job(fit$job, final = TRUE, quiet = TRUE)
  expect_true(file.exists(sub("[.]qmd$", ".html", fit$job)))

  # 2. cm-match: a draft, whose HTML prints the SHA-256 of the file it wrote, then the registering render.
  cm <- work(add_job("cm", "outcome", "analysis", root = root, qualifier = "match"))
  render_job(cm, quiet = TRUE)
  draft <- html(cm)
  sha <- regmatches(draft, regexpr("SHA-256 [0-9a-f]{64}", draft))
  expect_length(sha, 1L)
  sha <- sub("SHA-256 ", "", sha)
  out <- file.path(hvtiRutilities::study_dir("datasets", root), "match_set.rds")
  expect_true(file.exists(out))
  expect_identical(digest::digest(out, algo = "sha256", file = TRUE), sha)
  expect_false(isTRUE("match_set" %in% names(hvtiRutilities::study_config(root)$additional_datasets)))

  work(cm, "REGISTER <- TRUE")
  render_job(cm, final = TRUE, quiet = TRUE)
  # The hash in the draft's HTML is the one the registering render accepted: the same bytes are registered.
  expect_true("match_set" %in% names(hvtiRutilities::study_config(root)$additional_datasets))
  expect_match(html(cm), sha, fixed = TRUE)

  # 3. The readers, as FINAL reports (render_job(final = TRUE) stops on an unregistered or out-of-date dataset).
  dc <- work(add_job("dc", "cohort", "balance", root = root, qualifier = "stddiff"),
             c('DATASET <- "match_set"', 'GROUP <- "treatment"', 'GROUP_1 <- "treated"', 'MATCH <- "match"',
               'WEIGHT <- "weight"'))
  render_job(dc, final = TRUE, quiet = TRUE)
  expect_true(file.exists(sub("[.]qmd$", ".html", dc)))
  expect_false(grepl("DRAFT --", html(dc), fixed = TRUE))

  lp <- work(add_job("lp.mirror", "outcome", "analysis", root = root),
             c('DATASET <- "match_set"', 'MATCH <- "match"'))
  render_job(lp, final = TRUE, quiet = TRUE)
  expect_true(file.exists(sub("[.]qmd$", ".html", lp)))
  expect_true(any(grepl("lp-mirror-matched[.]png$", list.files(root, recursive = TRUE))))
})
