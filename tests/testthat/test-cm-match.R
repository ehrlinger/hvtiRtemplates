test_that("the ESTIMAND comment tells the ATT weights' population from the match's", {
  src <- readLines(template_path("cm", "match"), warn = FALSE)
  at <- grep("^ESTIMAND <- ", src)
  start <- max(grep("^# EDIT: the question the weights answer", src[seq_len(at)]))
  txt <- paste(sub("^#\\s*", "", src[start:at]), collapse = " ")
  expect_no_match(txt, "answering the same question", fixed = TRUE)
  expect_match(txt, "every scored treated patient", fixed = TRUE)
  expect_match(txt, "the treated patients the caliper kept", fixed = TRUE)
  expect_match(txt, "the populations differ when treated patients go unmatched", fixed = TRUE)
  expect_match(txt, "both target the same treated patients", fixed = TRUE)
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
    env$RATIO <- 1L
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
  for (why in c("before any outcome model", "registered", "every scored treated patient", "pair_id", "two groups",
                "Austin", "0.1", "probability scale", "ps_weight() is binary too", "left out of the written set")) {
    expect_match(txt, why, fixed = TRUE, info = why)
  }
})

test_that("the register chunk names a disabled check chunk rather than failing on a missing object", {
  src <- readLines(template_path("cm", "match"), warn = FALSE)
  env <- new.env()
  env$REGISTER <- TRUE
  env$.in <- "job.qmd"          # a render's input, so the not-a-render stop does not fire first
  env$.out <- "match_set.rds"
  env$.out_sha256 <- "x"
  env$.root <- tempdir()
  env$job_data <- list(record = structure(data.frame(), selection = list(dataset = "study")))
  # .partial_state comes from the package namespace, so the stop under test is the check gate.
  expect_error(eval(parse(text = lm_chunk(src, "register")), envir = env), "these check chunks did not run: check-match")
})

test_that("RATIO must be one whole number of at least 1", {
  src <- readLines(template_path("cm", "match"), warn = FALSE)
  run <- function(ratio) {
    env <- new.env()
    env$CALIPER_SD <- 0.2
    env$CALIPER <- NULL
    env$ESTIMAND <- "ATT"
    env$TRIM <- NULL
    env$SEED <- 1L
    env$RATIO <- ratio
    env$REGISTER <- FALSE
    eval(parse(text = lm_chunk(src, "check-choices")), envir = env)
    env
  }
  for (bad in list(0, 1.5, NA, c(1, 2), "2")) expect_error(run(bad), "RATIO must be one whole number", info = deparse(bad))
  expect_silent(run(1L))
})

# The tests above are cheap and run everywhere, CRAN included. The rest of this file is among the slowest in a
# CRAN-mode check, so it runs only with NOT_CRAN=true, as on CI and in devtools::test(), to keep
# R CMD check --as-cran under CRAN's 10-minute budget.
testthat::skip_on_cran()
test_that("cm-match is an analyses template that add_job() scaffolds with a qualifier or by its full name", {
  expect_true(file.exists(template_path("cm", "match")))
  root <- tempfile("cm-")
  withr::defer(unlink(root, recursive = TRUE))
  suppressMessages(hvtiRutilities::study_setup(root, study = "Synthetic", study_tracker_id = 42L, renv = FALSE))
  job <- add_job("cm", "treatment", "propensity", root = root, qualifier = "match")
  expect_match(basename(job), "^cm[.]match[.]treatment[.]propensity[.]qmd$")
  job2 <- add_job("cm.match", "treatment", "other", root = root)
  expect_match(basename(job2), "^cm[.]match[.]treatment[.]other[.]qmd$")
})

test_that("the job matches on the saved score without refitting, and writes the three columns", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  s <- cm_fixture()
  testthat::local_mocked_bindings(
    ps_logistic = function(...) stop("cm-match refitted the model", call. = FALSE), .package = "hvtiRpropensity"
  )
  env <- lm_eval_job(s$job)
  out <- env$matched_set
  expect_identical(nrow(out), 120L)
  expect_true(all(c("match", "pair_id", "weight", "ps") %in% names(out)))
  expect_true(all(out$match %in% c(0L, 1L)))
  expect_true(all(is.na(out$pair_id[out$match == 0L])))
  expect_true(all(table(out$pair_id) == 2L))          # 1:1: every pair holds two patients
  expect_true(all(out$weight[out$match == 1L & out$treatment == "treated"] == 1))  # ATT: treated weigh 1
})

test_that("the same SEED gives the same pairs, and the session's random stream is left alone", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  s <- cm_fixture()
  set.seed(1)
  before <- .Random.seed
  a <- lm_eval_job(s$job)$matched_set
  expect_identical(.Random.seed, before)
  b <- lm_eval_job(s$job)$matched_set
  expect_identical(a$pair_id, b$pair_id)
})

test_that("ESTIMAND = ATE changes the weights; the default is ATT", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  att <- lm_eval_job(cm_fixture()$job)
  ate <- lm_eval_job(cm_fixture("ESTIMAND <- \"ATE\"")$job)
  expect_identical(att$ESTIMAND, "ATT")
  expect_false(isTRUE(all.equal(att$matched_set$weight, ate$matched_set$weight)))
})

test_that("ESTIMAND = ATM writes the matching weights, the bundle's mt_wt", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.8")
  s <- cm_fixture("ESTIMAND <- \"ATM\"")
  env <- lm_eval_job(s$job)
  ms <- env$matched_set
  p <- ms$ps
  trt <- ms[[env$.meta$treatment_col]] %in% env$.meta$treated_level
  expect_equal(ms$weight, pmin(p, 1 - p) / ifelse(trt, p, 1 - p))
  expect_true(all(ms$weight <= 1))
  expect_identical(attr(ms, "ps_bundle")$estimand, "ATM")
})

test_that("ESTIMAND outside the five stops naming them", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  expect_error(lm_eval_job(cm_fixture("ESTIMAND <- \"ATX\"")$job), "\"ATT\", \"ATM\", \"ATO\", \"ATE\" or \"ATC\"")
})

test_that("a score of exactly 0 or 1 stops with a count, on either scale, naming no patient", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  for (lines in list(character(), c("CALIPER_SD <- NULL", "CALIPER <- 0.1"))) {
    s <- cm_fixture(lines)
    b <- readRDS(s$bundle)
    b$data[[b$meta$score_col]][1] <- 1
    saveRDS(b, s$bundle)
    msg <- expect_error(lm_eval_job(s$job), "^1 patient has a propensity score of exactly 0 or 1")
    expect_false(grepl(as.character(lp_data()$ccfid[1]), conditionMessage(msg), fixed = TRUE))
  }
})

test_that("patients the propensity fit dropped are left out of the written set, and counted", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  d <- within(lp_data(), rm(match))
  d$age[1:3] <- NA
  s <- cm_fixture(data = d)
  # ps_match() and ps_weight() each warn about the rows they exclude; the report counts them.
  env <- suppressWarnings(lm_eval_job(s$job))
  out <- readRDS(env$.out)
  expect_false(anyNA(out$weight))
  expect_false(anyNA(out$match))
  expect_true(all(is.finite(out$weight) & out$weight > 0))     # what dc-stddiff's weight check needs
  expect_identical(nrow(out), 120L - 3L)
  mc <- env$match_counts
  expect_identical(mc$value[grepl("^Patients left out", mc$item)], "3")
})

test_that("only a full render whose checks ran prints the review hash", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  attached <- search()
  withr::defer(for (pkg in rev(setdiff(search(), attached))) detach(pkg, character.only = TRUE))
  hash <- "SHA-256 [0-9a-f]{64}"
  expect_match(cm_write_output(cm_fixture()$job), hash)
  partial <- cm_write_output(cm_fixture()$job, partial = TRUE)
  expect_no_match(partial, hash)
  expect_match(partial, "cannot serve as the review")
  missing <- cm_write_output(cm_fixture()$job, skip = "check-match")
  expect_no_match(missing, hash)
  expect_match(missing, "check-match")
})

test_that("the report describes the unmatched treated patients beside the matched, naming no patient", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  env <- lm_eval_job(cm_fixture()$job)
  tab <- env$unmatched_treated
  meta <- env$m$meta
  expect_gte(meta$n_unmatched, 5L)     # or the table below would hold no description to check
  expect_named(tab, c("Variable", paste0("Matched (n = ", meta$n_matched, ")"),
                      paste0("Unmatched (n = ", meta$n_unmatched, ")"), "Std. difference"))
  expect_setequal(sub(":.*", "", tab$Variable), c("Propensity score", env$.predictors))
  out <- env$matched_set
  left <- out[out$treatment == "treated" & out$match == 0L, ]
  expect_match(tab[tab$Variable == "age", 3L], paste0("^", formatC(mean(left$age), format = "f", digits = 1L), " "))
})

test_that("a dataset that is not the scored cohort stops naming DATASET and ID", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  s <- cm_fixture()
  b <- readRDS(s$bundle)
  b$data[[b$meta$id_col]] <- paste0("x", seq_len(nrow(b$data)))
  saveRDS(b, s$bundle)
  expect_error(lm_eval_job(s$job), "not the cohort the scores came from")
})

# Tuned on the cm_fixture() cohort: CALIPER_SD 1e-9 matches nobody; CALIPER_SD 0.005 leaves more than half the treated unmatched
# (re-tune here if the fixture cohort changes).
test_that("no matched patient stops; more than half the treated unmatched warns naming the caliper", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  expect_error(lm_eval_job(cm_fixture("CALIPER_SD <- 1e-9")$job), "No treated patient was matched")
  expect_warning(lm_eval_job(cm_fixture("CALIPER_SD <- 0.005")$job), "caliper")
})

test_that("the counts table reports the trimmed weights, and reads none when nothing is trimmed", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  trimmed <- lm_eval_job(cm_fixture(c("ESTIMAND <- \"ATE\"", "TRIM <- 0.05"))$job)
  expect_match(trimmed$match_counts$value[trimmed$match_counts$item == "Weights trimmed"],
               "^[1-9][0-9]* \\(trim 0.05\\)$")
  untrimmed <- lm_eval_job(cm_fixture()$job)
  expect_identical(untrimmed$match_counts$value[untrimmed$match_counts$item == "Weights trimmed"], "none")
})

test_that("the counts table holds counts only, and the file is written with its SHA-256 printed", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  s <- cm_fixture()
  env <- lm_eval_job(s$job)
  expect_true(file.exists(env$.out))
  expect_identical(basename(env$.out), "match_set.rds")
  expect_identical(env$.out_sha256, digest::digest(env$.out, algo = "sha256", file = TRUE))
  expect_false(any(as.character(lp_data()$ccfid) %in% unlist(env$match_counts)))
})

test_that("the written set records the bundle it was matched on, by file name and the SHA-256 of the file read (#675)", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  s <- cm_fixture()
  env <- lm_eval_job(s$job)
  rec <- attr(readRDS(env$.out), "ps_bundle", exact = TRUE)
  expect_named(rec, c("file", "sha256", "estimand"))
  expect_identical(rec$estimand, "ATT")
  expect_identical(rec$file, basename(s$bundle))
  expect_identical(rec$sha256, digest::digest(s$bundle, algo = "sha256", file = TRUE))
})

test_that("REGISTER = TRUE with no draft report beside the job registers nothing", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  s <- cm_fixture("REGISTER <- TRUE")
  # lm_eval_job() mocks knitr::current_input(), so .in is set and the not-a-render stop (covered in
  # test-register-reviewed.R) cannot fire here; the next gate is the missing draft report.
  expect_error(lm_eval_job(s$job), "^register: no draft report was found")
})

test_that("a cohort with repeated patients stops with a count, naming no patient", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  s <- cm_fixture()
  real <- hvtiRtemplates:::.read_upstream_job_data
  testthat::local_mocked_bindings(
    .read_upstream_job_data = function(...) {
      out <- real(...)
      out$job_data$data <- rbind(out$job_data$data, out$job_data$data[1:2, ])
      out
    }, .package = "hvtiRtemplates"
  )
  msg <- expect_error(lm_eval_job(s$job), "^2 rows repeat a patient already on an earlier row")
  expect_match(conditionMessage(msg), "one row per patient")
  expect_false(grepl(as.character(lp_data()$ccfid[1]), conditionMessage(msg), fixed = TRUE))
})

test_that("a cohort that already has a column the job adds stops, naming the columns", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  d <- within(lp_data(), rm(match))
  d$weight <- 1
  d$pair_id <- 0L
  expect_error(lm_eval_job(cm_fixture(data = d)$job), "already has columns named pair_id, weight, which this job adds")
})

test_that("the registration parents come from the data selection the job read", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.3")
  parents_of <- function(sel = NULL) {
    s <- cm_fixture("REGISTER <- TRUE")
    got <- list()
    real <- hvtiRtemplates:::.read_upstream_job_data
    testthat::local_mocked_bindings(
      .register_reviewed = function(..., parents = NULL) {
        got$parents <<- parents
        "mocked"
      },
      .read_upstream_job_data = function(...) {
        out <- real(...)
        if (!is.null(sel)) {
          a <- attr(out$job_data$record, "selection")
          a[names(sel)] <- sel
          attr(out$job_data$record, "selection") <- a
        }
        out
      }, .package = "hvtiRtemplates"
    )
    lm_eval_job(s$job)
    got$parents
  }
  expect_identical(parents_of(), "study")
  expect_identical(parents_of(list(dataset = "cohort2", join = "echo")), c("cohort2", "echo"))
})

test_that("RATIO = 1 writes no match_wt: a 1:1 matched set is as before", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.7")
  out <- lm_eval_job(cm_fixture()$job)$matched_set
  expect_false("match_wt" %in% names(out))
  expect_true(all(table(out$pair_id) == 2L))
})

test_that("RATIO = 2 matches up to two controls in rounds and writes match_wt", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.7")
  env <- lm_eval_job(cm_fixture("RATIO <- 2L")$job)
  out <- env$matched_set
  m <- out[out$match == 1L, ]
  treated <- m$treatment == "treated"
  # Each set: one treated patient and one or two controls.
  expect_true(all(tapply(treated, m$pair_id, sum) == 1L))
  n_ctrl <- tapply(!treated, m$pair_id, sum)
  expect_true(all(n_ctrl %in% 1:2))
  expect_true(any(n_ctrl == 2L))
  # Treated weigh 1, each control 1 / (controls in its set); unmatched rows carry none.
  expect_true(all(m$match_wt[treated] == 1))
  expect_equal(m$match_wt[!treated], 1 / as.vector(n_ctrl[as.character(m$pair_id[!treated])]))
  expect_true(all(is.na(out$match_wt[out$match == 0L])))
  # The report counts the short sets, as ps_match() did.
  expect_identical(env$m$meta$ratio, 2L)
  short <- env$match_counts$value[env$match_counts$item == "Treated patients matched to fewer than RATIO controls"]
  expect_identical(short, as.character(sum(n_ctrl < 2L)))
  expect_identical(env$match_counts$value[env$match_counts$item == "Most controls per treated patient (RATIO)"], "2")
})

test_that("a cohort column named match_wt stops a RATIO > 1 match, naming it", {
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.7")
  d <- within(lp_data(), rm(match))
  d$match_wt <- 1
  expect_error(lm_eval_job(cm_fixture("RATIO <- 2L", data = d)$job), "already has a column named match_wt")
})
