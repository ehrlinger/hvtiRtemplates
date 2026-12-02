# The whole chain in one study: lm-propensity_binary scores, cm-match matches and registers, and the two readers
# (dc-stddiff, lp-mirror, cm-cox) read the registered match_set as FINAL reports. Each render is a Quarto render, so this
# is slow and skips on CRAN. Renders use the library this session resolves packages from (R_LIBS), so install the
# branch into a private library first.

test_that("lm-propensity_binary, cm-match, dc-stddiff, lp-mirror and cm-cox chain through the registered match_set", {
  skip_on_cran()
  skip_if_not(quarto::quarto_available(), "Quarto is not installed")
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  withr::local_envvar(R_LIBS = paste(.libPaths(), collapse = .Platform$path.sep))

  # cox_data() is the same cohort with a synthetic outcome, for cm-cox at the end.
  fit <- lm_render_fixture("propensity_binary", data = cox_data(), render = FALSE)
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

  # A draft render says so in its HTML: the callout job-setup.R prints while markers remain, and the notice
  # run-info.R adds when a run found itself a draft.
  expect_final <- function(job) {
    h <- html(job)
    expect_true(nzchar(h))
    expect_false(grepl("DRAFT -- this job is unfinished", h, fixed = TRUE))
    expect_false(grepl("This run ended as a draft", h, fixed = TRUE))
  }

  # 1. The score bundle, rendered as a final report.
  render_job(fit$job, final = TRUE, quiet = TRUE)
  expect_final(fit$job)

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
  expect_final(cm)
  expect_identical(hvtiRutilities::study_config(root)$additional_datasets$match_set$kind, "combined")

  # The bundle's record rides on the registered dataset, read the way a downstream job reads it (#675).
  bundle <- fit$env$MODEL_PATH
  expect_true(file.exists(bundle))
  got <- hvtiRtemplates::read_job_data(hvtiRutilities::study_config(start = root), dataset = "match_set", id_col = "ccfid",
                                       one_row_per_patient = TRUE)
  rec <- attr(got$data, "ps_bundle", exact = TRUE)
  expect_identical(rec$file, basename(bundle))
  expect_identical(rec$sha256, digest::digest(bundle, algo = "sha256", file = TRUE))

  # A second version of match_set (a new seed, so new bytes) goes through update_manifest(), and the record still rides on it.
  work(cm, c("REGISTER <- FALSE", "SEED <- 7"))
  render_job(cm, quiet = TRUE)
  work(cm, "REGISTER <- TRUE")
  render_job(cm, final = TRUE, quiet = TRUE)
  expect_false(identical(digest::digest(out, algo = "sha256", file = TRUE), sha))
  got2 <- hvtiRtemplates::read_job_data(hvtiRutilities::study_config(start = root), dataset = "match_set", id_col = "ccfid",
                                        one_row_per_patient = TRUE)
  expect_identical(attr(got2$data, "ps_bundle", exact = TRUE), rec)

  # 3. The readers, as FINAL reports (render_job(final = TRUE) stops on an unregistered or out-of-date dataset).
  dc <- work(add_job("dc", "cohort", "balance", root = root, qualifier = "stddiff"),
             c('DATASET <- "match_set"', 'GROUP <- "treatment"', 'GROUP_1 <- "treated"', 'MATCH <- "match"',
               'WEIGHT <- "weight"'))
  render_job(dc, final = TRUE, quiet = TRUE)
  expect_final(dc)
  # The matched and the weighted comparisons are in the balance table, so the reader used match and weight.
  # Column headers of the balance and summary tables, and the weighted groups' extra column: prose alone does not give them.
  expect_match(html(dc), ">Matched</th>", fixed = TRUE)
  expect_match(html(dc), ">Weighted</th>", fixed = TRUE)

  lp <- work(add_job("lp.mirror", "outcome", "analysis", root = root),
             c('DATASET <- "match_set"', 'MATCH <- "match"'))
  render_job(lp, final = TRUE, quiet = TRUE)
  expect_final(lp)
  graphs <- hvtiRutilities::study_dir("graphs", root)
  expect_true(any(grepl("lp-mirror-matched[.]png$", list.files(graphs, recursive = TRUE))))

  # 4. cm-cox: the outcome model on the registered match_set, checked against the bundle it was made on.
  cox <- work(add_job("cm", "death", "matched", root = root, qualifier = "cox"), 'MODEL_SET <- "outcome-analysis"')
  render_job(cox, final = TRUE, quiet = TRUE)
  expect_final(cox)
  expect_match(html(cox), "clustered on pair", fixed = TRUE)
  expect_true(all(c("cm-cox-km-matched.png", "cm-cox-km-weighted.png", "cm-cox-schoenfeld.png") %in%
                    basename(list.files(graphs, recursive = TRUE))))
  expect_true(file.exists(file.path(hvtiRutilities::study_dir("estimates", root), "death-matched", "cm-cox-report.rds")))
})
