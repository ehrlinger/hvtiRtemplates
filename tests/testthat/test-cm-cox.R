
test_that("the template explains each decision it carries (spec 2.7)", {
  txt <- paste(readLines(template_path("cm", "cox"), warn = FALSE), collapse = "\n")
  for (why in c("job of its own, after the match", "MARGINAL", "CONDITIONAL", "strata(pair_id)", "Austin",
                "need not agree", "the caliper kept", "SHA-256", "match_set$ps", "Efron", "Breslow",
                "usually wider", "dc-stddiff")) {
    expect_match(txt, why, fixed = TRUE, info = why)
  }
})

# The tests above are cheap and run everywhere, CRAN included. The rest of this file is among the slowest in a
# CRAN-mode check, so it runs only with NOT_CRAN=true, as on CI and in devtools::test(), to keep
# R CMD check --as-cran under CRAN's 10-minute budget.
testthat::skip_on_cran()
test_that("cm-cox is an analyses template that add_job() scaffolds, and cm alone is ambiguous", {
  expect_true(file.exists(template_path("cm", "cox")))
  root <- tempfile("cm-")
  withr::defer(unlink(root, recursive = TRUE))
  suppressMessages(hvtiRutilities::study_setup(root, study = "Synthetic", study_tracker_id = 42L, renv = FALSE))
  job <- add_job("cm.cox", "death", "matched", root = root)
  expect_match(basename(job), "^cm[.]cox[.]death[.]matched[.]qmd$")
  # Two cm templates: naming neither lists the choices rather than picking one.
  expect_error(template_path("cm"), "match")
  expect_error(template_path("cm"), "cox")
})

test_that("three fits: crude on everyone, matched on the pairs with a variance clustered on the pair, weighted", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  s <- cox_fixture()
  env <- cox_eval(s$job)
  ms <- readRDS(s$match_set)
  hr <- env$hr_table
  expect_identical(hr$analysis, c("Crude", "Matched", "Weighted"))
  # The matched fit reads only the matched patients.
  expect_identical(hr$n_control[2] + hr$n_treated[2], sum(ms$match == 1L))
  expect_identical(hr$n_control[1] + hr$n_treated[1], nrow(ms))
  # Its variance is the robust one clustered on pair_id, not the model-based one.
  dm <- env$dm
  robust <- survival::coxph(survival::Surv(time, event) ~ arm, data = dm, cluster = pair_id)
  naive <- survival::coxph(survival::Surv(time, event) ~ arm, data = dm)
  expect_equal(stats::vcov(env$fits$Matched), stats::vcov(robust))
  expect_false(isTRUE(all.equal(stats::vcov(env$fits$Matched), stats::vcov(naive))))
  expect_equal(hr$hr[2], exp(stats::coef(robust)[[1]]))
  # The hazard ratio is treated versus control.
  expect_identical(levels(env$dd$arm), c("control", "treated"))
  expect_identical(env$.estimand, "ATT")
  # The report bundle holds the table and no patient rows.
  report <- readRDS(file.path(hvtiRutilities::study_dir("estimates", s$root), "death-matched", "cm-cox-report.rds"))
  expect_identical(report$hr, hr)
  expect_false(any(vapply(report, function(x) is.data.frame(x) && nrow(x) == nrow(ms), logical(1))))
  expect_false(is.null(attr(report, "hvti_provenance")))
})

test_that("the bundle must be the one that made the match: by digest, then by score", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  s <- cox_fixture()
  ms <- readRDS(s$match_set)
  rewrite <- function(x) saveRDS(x, s$match_set)

  # A match_set written before cm-match recorded its bundle.
  old <- ms
  attr(old, "ps_bundle") <- NULL
  rewrite(old)
  expect_error(cox_eval(s$job), "does not record its propensity bundle.*upgrade_job")

  # A record from before the estimand was recorded with it.
  no_estimand <- ms
  attr(no_estimand, "ps_bundle")$estimand <- NULL
  rewrite(no_estimand)
  expect_error(cox_eval(s$job), "does not record its propensity bundle.*upgrade_job")

  # An estimand cm-match could not have written is named, and upgrading is not the advice.
  bad <- ms
  attr(bad, "ps_bundle")$estimand <- "att"
  rewrite(bad)
  err <- expect_error(cox_eval(s$job), "records the weights' estimand as \"att\", which is not ATT, ATM, ATO, ATE or ATC")
  expect_no_match(conditionMessage(err), "upgrade_job", fixed = TRUE)

  # The captions name the estimand cm-match recorded, not one read from the weights.
  ate <- ms
  attr(ate, "ps_bundle")$estimand <- "ATE"
  rewrite(ate)
  expect_match(cox_eval(s$job)$.cap_hr, "ATE weights", fixed = TRUE)

  # A match made on another bundle.
  other <- ms
  attr(other, "ps_bundle") <- list(file = "other.rds", sha256 = strrep("0", 64), estimand = "ATT")
  rewrite(other)
  expect_error(cox_eval(s$job), "made on other.rds, not on the bundle this job read")

  # The same digest, but one patient's score moved: not the model that made the match.
  moved <- ms
  moved$ps[1] <- moved$ps[1] + 1e-3
  rewrite(moved)
  expect_error(cox_eval(s$job), "1 patient's score")

  # A difference at the last digits, as a refit reproducing the score gives, passes.
  close <- ms
  close$ps <- close$ps + 1e-12
  rewrite(close)
  expect_s3_class(cox_eval(s$job)$fits$Matched, "coxph")
})

test_that("a broken pair stops, a missing pair_id names cm-match, and missing weights are dropped and counted", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  s <- cox_fixture()
  ms <- readRDS(s$match_set)
  rewrite <- function(x) saveRDS(x, s$match_set)

  # Two treated patients in one pair.
  two <- ms
  ctrl <- which(two$match == 1L & two$treatment == "control")[1]
  two$treatment[ctrl] <- "treated"
  rewrite(two)
  expect_error(cox_eval(s$job), "1 match set does not hold one treated patient")

  no_pair <- ms
  no_pair$pair_id <- NULL
  rewrite(no_pair)
  expect_error(cox_eval(s$job), "no column pair_id.*cm-match")

  trimmed <- ms
  gone <- which(trimmed$match == 0L & trimmed$treatment == "control")[1:3]
  trimmed$weight[gone] <- NA
  rewrite(trimmed)
  env <- cox_eval(s$job)
  expect_identical(env$.n_no_weight, 3L)
  expect_identical(env$hr_table$n_control[3], env$hr_table$n_control[1] - 3L)
})

test_that("a missing time or event is dropped and counted, with the pairs it leaves with one member", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  s <- cox_fixture()
  ms <- readRDS(s$match_set)
  ms$iv_dead[which(ms$match == 1L)[1]] <- NA
  saveRDS(ms, s$match_set)
  env <- cox_eval(s$job)
  expect_identical(env$.n_missing, 1L)
  expect_identical(env$.n_broken, 1L)
})

test_that("an unmatched treated patient with no outcome is still counted as unmatched", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  s <- cox_fixture()
  ms <- readRDS(s$match_set)
  # Unmatch one whole pair, so the case exists whatever the fixture's caliper left out.
  pair <- ms$pair_id[which(ms$match == 1L)[1]]
  in_pair <- which(ms$pair_id == pair)
  ms$match[in_pair] <- 0L
  ms$pair_id[in_pair] <- NA
  saveRDS(ms, s$match_set)
  before <- cox_eval(s$job)$.n_unmatched_treated
  expect_gte(before, 1L)
  ms$iv_dead[in_pair[ms$treatment[in_pair] == "treated"]] <- NA
  saveRDS(ms, s$match_set)
  expect_identical(cox_eval(s$job)$.n_unmatched_treated, before)
})

test_that("a long JOIN without REDUCE stops, since the job models one row per patient", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  skip_if_not_installed("arrow")
  s <- cox_fixture('JOIN <- "echo"')
  ids <- readRDS(s$match_set)$ccfid[1:3]
  echo <- data.frame(ccfid = rep(ids, each = 2L), echo_day = rep(c(5, 9), 3L), ef = 50)
  utils::write.csv(echo, file.path(hvtiRutilities::study_dir("datasets", s$root), "echo.csv"), row.names = FALSE)
  suppressWarnings(suppressMessages(hvtiRutilities::register_data(
    root = s$root, file = "echo.csv", dataset = "echo", role = "named", kind = "ancillary", key_cols = c("ccfid", "echo_day")
  )))
  expect_error(cox_eval(s$job), "this job models one row per patient")
})

test_that("a wide JOIN keeps every patient and the bundle record, so the fits run", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  skip_if_not_installed("arrow")
  s <- cox_fixture('JOIN <- "extra"')
  ms <- readRDS(s$match_set)
  extra <- data.frame(ccfid = ms$ccfid[1:5], bmi = 25)
  utils::write.csv(extra, file.path(hvtiRutilities::study_dir("datasets", s$root), "extra.csv"), row.names = FALSE)
  suppressWarnings(suppressMessages(hvtiRutilities::register_data(
    root = s$root, file = "extra.csv", dataset = "extra", role = "named", kind = "ancillary", key_cols = "ccfid"
  )))
  env <- cox_eval(s$job)
  # read_job_data() re-attaches ps_bundle after the join, so the bundle check reads cm-match's record.
  expect_identical(env$.made_by, attr(ms, "ps_bundle", exact = TRUE))
  expect_true("bmi" %in% names(env$d))
  expect_identical(nrow(env$d), nrow(ms))
  expect_identical(env$hr_table$n_control[1] + env$hr_table$n_treated[1], nrow(ms))
})

test_that("a group with no events among the matched patients stops", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  s <- cox_fixture()
  ms <- readRDS(s$match_set)
  ms$dead[ms$treatment == "treated"] <- 0L
  saveRDS(ms, s$match_set)
  expect_error(cox_eval(s$job), "treated group has no events")
})

test_that("a 1:k match: the matched fit and curves are weighted by match_wt, the variance clustered on the set", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.7")
  s <- cox_fixture(match_lines = "RATIO <- 2L")
  env <- cox_eval(s$job)
  ms <- readRDS(s$match_set)
  expect_true("match_wt" %in% names(ms))
  dm <- env$dm
  weighted <- survival::coxph(survival::Surv(time, event) ~ arm, data = dm, weights = match_wt, cluster = pair_id)
  expect_equal(stats::coef(env$fits$Matched), stats::coef(weighted))
  expect_equal(stats::vcov(env$fits$Matched), stats::vcov(weighted))
  hr <- env$hr_table
  expect_identical(hr$n_control[2] + hr$n_treated[2], sum(ms$match == 1L))
  expect_identical(hr$variance[2], "robust, clustered on the match set, match_wt weights")
})

test_that("a set with several controls and no match_wt stops, naming cm-match", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.7")
  s <- cox_fixture(match_lines = "RATIO <- 2L")
  ms <- readRDS(s$match_set)
  ms$match_wt <- NULL
  saveRDS(ms, s$match_set)
  expect_error(cox_eval(s$job), "more than one control but no match_wt column.*cm-match")
})
