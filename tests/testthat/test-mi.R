# The mi template and its helpers in R/mi.R. Every value is simulated, and the
# identifiers are seven digits that occur nowhere else.

mi_data <- function(n = 120L) {
  withr::local_seed(11)
  d <- data.frame(ccfid = 9200000L + seq_len(n), age = stats::rnorm(n, 65, 10), lvef = stats::rnorm(n, 55, 8),
                  female = rep(0:1, length.out = n))
  d$sparse <- stats::rnorm(n)
  rate <- 0.1 * exp(0.03 * (d$age - 65))
  event_time <- stats::rexp(n, rate)
  censor_time <- stats::runif(n, 2, 15)
  d$iv_dead <- pmin(event_time, censor_time)
  d$dead <- as.integer(event_time <= censor_time)
  d$age[seq(3, n, by = 9)] <- NA
  d$lvef[seq(5, n, by = 7)] <- NA
  d$sparse[seq_len(n) %% 2L == 0L] <- NA
  d$dead[c(1L, 2L)] <- NA
  d
}

# A study holding mi_data() as its dataset, with an mi job scaffolded and its markers worked. Each element of `lines`
# replaces the study-choice line that starts with its setting's name. Returns the root and the job.
mi_fixture <- function(lines = character(), data = mi_data(), vars = FALSE, .local_envir = parent.frame()) {
  root <- withr::local_tempdir("mi-study-", .local_envir = .local_envir)
  suppressMessages(hvtiRutilities::study_setup(root, study = "Synthetic mi study", study_tracker_id = 42L, adopt = TRUE,
                                               cleanup = FALSE, renv = FALSE))
  utils::write.csv(data, file.path(hvtiRutilities::study_dir("datasets", root), "built.csv"), row.names = FALSE)
  suppressMessages(hvtiRutilities::register_data(root = root, file = "built.csv"))
  if (vars) add_vars(root)
  job <- add_job("mi", "study", "imputation", root = root)
  src <- gsub("EDIT:", "REVIEWED:", readLines(job, warn = FALSE), fixed = TRUE)
  for (line in lines) {
    key <- sub(" .*", "", line)
    src[grepl(paste0("^", key, " +<- "), src)] <- line
  }
  writeLines(src, job)
  list(root = root, job = job)
}

mi_skip <- function() {
  testthat::skip_if_not_installed("hvtiRimputation", "0.1.6")
  testthat::skip_if_not_installed("mice")
}

# The job's convergence figure prints, and outside a render that opens a graphics device; this one is closed after.
mi_eval <- function(job) {
  withr::local_pdf(tempfile(fileext = ".pdf"))
  # The bl-selection chunk knits a labeled child. A render knits it once; a test that evaluates the job twice in
  # one session would meet knitr's duplicate-label check, so the labels knitr has seen are cleared first.
  knitr::knit_code$restore()
  lm_eval_job(job)  # nolint: object_usage_linter. helper-lm.R defines it, which lintr does not read.
}

test_that("mi is a datasets template that add_job() scaffolds", {
  expect_true(file.exists(template_path("mi")))
  root <- withr::local_tempdir()
  suppressMessages(hvtiRutilities::study_setup(root, study = "Synthetic", study_tracker_id = 42L, adopt = TRUE,
                                               cleanup = FALSE, renv = FALSE))
  job <- add_job("mi", "study", "imputation", root = root)
  expect_identical(basename(dirname(job)), "00_datasets")
  expect_match(basename(job), "^mi[.]study[.]imputation[.]qmd$")
})

test_that("the template explains each decision it carries", {
  txt <- paste(readLines(template_path("mi"), warn = FALSE), collapse = "\n")
  for (why in c("von Hippel", "passive imputation", "White and Royston", "Nelson-Aalen", "never imputed",
                "about 30%", "imputed_mean", "imputed_mi", "KEY <- c(ID, \".imp\")", "first cuts")) {
    expect_match(txt, why, fixed = TRUE, info = why)
  }
})

test_that(".nelson_aalen() matches survival's cumulative hazard at each patient's time", {
  skip_if_not_installed("survival")
  d <- mi_data()
  d <- d[!is.na(d$dead), ]
  d$iv_dead[1:4] <- d$iv_dead[5]   # ties, events and censorings at one time
  fit <- survival::survfit(survival::Surv(iv_dead, dead) ~ 1, data = d)
  expected <- stats::stepfun(fit$time, c(0, fit$cumhaz))(d$iv_dead)
  expect_equal(.nelson_aalen(d$iv_dead, d$dead == 1), expected)
  expect_identical(.nelson_aalen(c(1, 2), c(FALSE, FALSE)), c(0, 0))
  expect_error(.nelson_aalen(c(1, NA), c(TRUE, FALSE)), "no missing value")
})

test_that(".mi_screen() leaves out a column past the threshold unless it is named", {
  d <- mi_data()
  s <- .mi_screen(d, c("age", "lvef", "sparse", "female"), 0.30)
  expect_identical(s$decision, c("imputed", "imputed", "left out", "nothing to fill"))
  expect_identical(s$missing, c(sum(is.na(d$age)), sum(is.na(d$lvef)), 60L, 0L))
  kept <- .mi_screen(d, c("age", "sparse"), 0.30, keep_sparse = "sparse")
  expect_identical(kept$decision, c("imputed", "imputed (named in KEEP_SPARSE)"))
})

test_that(".mi_check_transforms() refuses a transform left missing beside its imputed input", {
  d <- data.frame(age = c(50, NA, 70), age_ln = log(c(50, NA, 70)), bmi = c(1, 2, 3))
  actions <- list(vars_transforms = list(list(action = "transform_ln", inputs = "age", into = "age_ln")))
  expect_error(.mi_check_transforms(actions, d, "age"), "`age` is imputed, and `age_ln`.*Add `age_ln` to IMPUTE")
  expect_true(.mi_check_transforms(actions, d, c("age", "age_ln")))
  expect_true(.mi_check_transforms(actions, d, "age_ln"))
  # A derived column with nothing missing needs no imputation of its own.
  d$age_ln <- c(1, 2, 3)
  expect_true(.mi_check_transforms(actions, d, "age"))
  expect_true(.mi_check_transforms(NULL, d, "age"))
})

test_that("mean imputation fills each column's mean, within each group when asked, and flags what it filled", {
  mi_skip()
  d <- data.frame(g = c(0, 0, 0, 1, 1, 1), x = c(1, NA, 3, 10, NA, 30))
  out <- .mi_impute(d, "x", "mean", m = 1L, maxit = 1L, seed = 1L, predictors = character())$data
  expect_equal(out$x, c(1, 11, 3, 10, 11, 30))
  expect_identical(out$ms_x, c(FALSE, TRUE, FALSE, FALSE, TRUE, FALSE))
  grouped <- .mi_impute(d, "x", "mean", m = 1L, maxit = 1L, seed = 1L, predictors = character(), group = "g")$data
  expect_equal(grouped$x, c(1, 2, 3, 10, 20, 30))
  expect_identical(grouped$g, d$g)
  expect_error(.mi_impute(cbind(d, ms_x = FALSE), "x", "mean", 1L, 1L, 1L, character()), "already have a column named ms_x")
})

test_that("multiple imputation stacks M copies in the data's order, keeps observed values and repeats with its seed", {
  mi_skip()
  d <- mi_data()
  d <- d[!is.na(d$dead), ]
  d$na_hazard <- .nelson_aalen(d$iv_dead, d$dead == 1)
  run <- function(group = NULL) {
    .mi_impute(d, c("age", "lvef"), "mice", m = 3L, maxit = 2L, seed = 7L, predictors = c("dead", "na_hazard"),
               group = group)
  }
  a <- run()
  expect_identical(nrow(a$data), 3L * nrow(d))
  expect_identical(names(a$data)[ncol(a$data)], ".imp")
  expect_identical(a$data$ccfid, rep(d$ccfid, 3L))
  expect_true(.mi_check_completed(d, a$data, c("age", "lvef"), m = 3L))
  expect_identical(a$data$ms_age, rep(is.na(d$age), 3L))
  expect_identical(run()$data, a$data)
  # Within the event groups the event indicator is constant, so it informs no group's draws, and is not an error.
  g <- run("dead")
  expect_identical(g$data$ccfid, rep(d$ccfid, 3L))
  expect_length(g$fits, 2L)
  expect_true(.mi_check_completed(d, g$data, c("age", "lvef"), m = 3L))
})

test_that("random forest imputation draws through mice's rf method", {
  mi_skip()
  skip_if_not_installed("ranger")
  d <- mi_data()
  d <- d[!is.na(d$dead), ]
  out <- .mi_impute(d, c("age", "lvef"), "rf", m = 2L, maxit = 2L, seed = 3L, predictors = "dead")
  expect_identical(unname(out$fits[[1L]]$provenance$method), c("rf", "rf"))
  expect_true(.mi_check_completed(d, out$data, c("age", "lvef"), m = 2L))
})

test_that(".mi_check_completed() refuses a changed observed value, an unfilled one, or a wrong count", {
  before <- data.frame(x = c(1, NA, 3))
  expect_true(.mi_check_completed(before, data.frame(x = c(1, 2, 3)), "x"))
  expect_error(.mi_check_completed(before, data.frame(x = c(9, 2, 3)), "x"), "changed observed values of `x`")
  expect_error(.mi_check_completed(before, data.frame(x = c(1, NA, 3)), "x"), "still has missing values")
  expect_error(.mi_check_completed(before, data.frame(x = c(1, 2, 3)), "x", m = 2L), "not 3 rows times 2")
  stacked <- data.frame(x = c(1, 2, 3, 1, 2, 3), .imp = c(1L, 1L, 1L, 3L, 3L, 3L))
  expect_error(.mi_check_completed(before, stacked, "x", m = 2L), "imputations 1, 3, not 1 to 2")
})

test_that("the job writes M stacked datasets, leaves out patients with no outcome and the sparse column", {
  mi_skip()
  s <- mi_fixture(c("IMPUTE <- c(\"age\", \"lvef\", \"sparse\")", "M <- 3L", "MAXIT <- 2L"))
  env <- mi_eval(s$job)
  out <- readRDS(env$.out)
  expect_identical(basename(env$.out), "imputed_mi.rds")
  expect_identical(nrow(out), 3L * 118L)
  expect_identical(sort(unique(out$.imp)), 1:3)
  expect_false(anyNA(out$age) || anyNA(out$lvef))
  expect_true(anyNA(out$sparse))
  expect_false("na_hazard" %in% names(out))
  expect_true(all(c("ms_age", "ms_lvef") %in% names(out)))
  expect_identical(env$.screen$decision[env$.screen$variable == "sparse"], "left out")
  expect_identical(sum(env$.no_outcome), 2L)
  expect_identical(env$.predictors, c("dead", "na_hazard"))
  expect_identical(env$.register_step, "Completed data written: nothing registered")
})

# A bl list saved into the study's study-imputation set, the set mi_fixture()'s job is in. The lineage
# records `selection` and the dataset version `sha256`, so a test can make it agree or disagree with the job.
mi_bl_list <- function(root, selection = NULL, sha256 = strrep("0", 64L), complete = TRUE, dataset = "built") {
  sel <- .bl_selection(data.frame(variable = c("age", "lvef", "female"), pct = c(70, 20, 80),
                                  retained = c(TRUE, FALSE, TRUE)),
                       list(), data.frame(cluster = character(), pct_any = numeric()), list(), character(), 50, 30L,
                       complete = complete)
  record <- list(dataset = dataset, path = "built.csv", sha256 = sha256)
  sel <- .attach_handoff_lineage(sel, data = list(record), selection = selection)
  set_dir <- file.path(hvtiRutilities::study_dir("estimates", root), "study-imputation")
  dir.create(set_dir, recursive = TRUE, showWarnings = FALSE)
  saveRDS(sel, file.path(set_dir, "bl-selection.rds"))
}

test_that("the job prints bl's carried-forward list beside IMPUTE when the set holds one", {
  mi_skip()
  s <- mi_fixture(c("METHOD <- \"mean\""))
  mi_bl_list(s$root, complete = FALSE)
  env <- mi_eval(s$job)
  expect_identical(env$bl_selection$Variable, c("age", "female", "lvef"))
  expect_identical(env$bl_selection[["In IMPUTE"]], c(TRUE, FALSE, TRUE))
  expect_identical(env$bl_selection$Reason[3L], "not carried by bl")
  expect_false(env$.bl_read$value$complete)
  # The list is one of the artifacts the report names.
  expect_true(any(vapply(env$.provenance_artifacts, function(a) identical(a$role, "bootstrap-selection"), NA)))
  # A list whose lineage records no selection cannot be compared with this job's rows, and says so.
  expect_match(env$.bl_drift, "records no selection", all = FALSE)
})

test_that("the job says when bl screened another version of the data, or other rows", {
  mi_skip()
  s <- mi_fixture(c("METHOD <- \"mean\""))
  # First the job's own selection and dataset version, which agree with nothing to say.
  env <- mi_eval(s$job)
  dataset <- env$job_data$provenance$dataset
  mi_bl_list(s$root, selection = env$.sel, sha256 = env$job_data$provenance$sha256, dataset = dataset)
  expect_identical(mi_eval(s$job)$.bl_drift, character())
  # Another version of the dataset, and another WHERE.
  mi_bl_list(s$root, selection = utils::modifyList(env$.sel, list(where = "age >= 70", where_shown = "age >= 70")),
             dataset = dataset)
  drift <- mi_eval(s$job)$.bl_drift
  expect_match(drift, "^bl's WHERE is age >= 70 and this job's is none[.]$", all = FALSE)
  expect_true(paste0("bl screened another version of ", dataset, " than this job read.") %in% drift)
})

test_that("the job says so when the set holds no bl list, and makes no set folder to look", {
  mi_skip()
  s <- mi_fixture(c("METHOD <- \"mean\""))
  env <- mi_eval(s$job)
  # The chunk ran: it sets the artifact list before it looks.
  expect_true(exists(".provenance_artifacts", envir = env, inherits = FALSE))
  expect_false(exists("bl_selection", envir = env, inherits = FALSE))
  expect_false(exists(".bl_read", envir = env, inherits = FALSE))
  src <- readLines(s$job, warn = FALSE)
  withr::local_pdf(tempfile(fileext = ".pdf"))
  knitr::knit_code$restore()
  out <- utils::capture.output(eval(parse(text = lm_chunk(src, "bl-selection")), envir = env))  # nolint: object_usage_linter.
  expect_match(paste(out, collapse = "\n"), "There is no `bl-selection.rds` in this set")
})

test_that("lm-propensity_binary prints the same list beside PREDICTORS", {
  mi_skip()
  s <- mi_fixture(c("METHOD <- \"mean\""))
  mi_bl_list(s$root, complete = FALSE)
  env <- new.env(parent = globalenv())
  env$.root <- s$root
  # The model's own set is not bl's, so BL_SET names bl's.
  env$SUBJECT <- "treatment"
  env$TYPE <- "propensity"
  env$BL_SET <- "study-imputation"
  env$PREDICTORS <- c("age", "lvef")
  env$.cfg <- hvtiRutilities::study_config(start = s$root)
  env$.provenance_data <- list()
  env$job_data <- list(record = structure(list(), selection = list(analysis_set = NULL, where = character())))
  src <- readLines(template_path("lm", "propensity_binary"), warn = FALSE)
  # knit_child() can open the default device; any device opened here writes no file.
  withr::local_options(device = function(...) grDevices::pdf(NULL))
  withr::local_pdf(tempfile(fileext = ".pdf"))
  knitr::knit_code$restore()
  out <- utils::capture.output(eval(parse(text = lm_chunk(src, "bl-selection")), envir = env))  # nolint: object_usage_linter.
  expect_identical(env$bl_selection$Variable, c("age", "female", "lvef"))
  expect_identical(env$bl_selection[["In PREDICTORS"]], c(TRUE, FALSE, TRUE))
  expect_match(paste(out, collapse = "\n"), "this list is provisional")
  # A BL_SET that holds no list, or is not a set name, stops rather than printing nothing.
  env$BL_SET <- "other-set"
  expect_error(eval(parse(text = lm_chunk(src, "bl-selection")), envir = env),  # nolint: object_usage_linter.
               "^BL_SET names other-set, and there is no bl-selection[.]rds there[.]")
  env$BL_SET <- "estimates/other"
  expect_error(eval(parse(text = lm_chunk(src, "bl-selection")), envir = env),  # nolint: object_usage_linter.
               "^BL_SET must be NULL or one set name")
})

test_that("mean imputation writes one row per patient as imputed_mean", {
  mi_skip()
  env <- mi_eval(mi_fixture(c("METHOD <- \"mean\""))$job)
  out <- readRDS(env$.out)
  expect_identical(basename(env$.out), "imputed_mean.rds")
  expect_identical(nrow(out), 118L)
  expect_false(".imp" %in% names(out))
  expect_equal(out$age[out$ms_age][1], mean(env$d$age, na.rm = TRUE))
})

test_that("a job with no outcome keeps a study column named na_hazard", {
  mi_skip()
  d <- mi_data()
  d$na_hazard <- seq_len(nrow(d))
  env <- mi_eval(mi_fixture(c("METHOD <- \"mean\"", "TIME  <- NULL", "EVENT <- NULL"), data = d)$job)
  out <- readRDS(env$.out)
  expect_identical(out$na_hazard, seq_len(nrow(d)))
})

test_that("a registered imputation records every dataset it read as a parent, the JOIN included", {
  mi_skip()
  s <- mi_fixture(c("METHOD <- \"mean\"", "REGISTER <- TRUE", "JOIN <- \"echo\"",
                    "REDUCE <- list(rule = \"last\", by = \"echo_day\")"))
  echo <- data.frame(ccfid = rep(9200000L + 1:120, each = 2L), echo_day = rep(c(5, 9), 120L), ef = 50)
  utils::write.csv(echo, file.path(hvtiRutilities::study_dir("datasets", s$root), "echo.csv"), row.names = FALSE)
  suppressWarnings(suppressMessages(
    hvtiRutilities::register_data(root = s$root, file = "echo.csv", dataset = "echo", role = "named", kind = "ancillary",
                                  key_cols = c("ccfid", "echo_day"))
  ))
  got <- NULL
  testthat::local_mocked_bindings(.register_reviewed = function(..., parents = NULL) {
    got <<- parents
    "mocked"
  }, .package = "hvtiRtemplates")
  env <- mi_eval(s$job)
  expect_true("ef" %in% names(env$d))
  # A change to the joined dataset then marks the imputed one stale, as a change to the cohort does.
  expect_identical(got, c("study", "echo"))
})

test_that("a transform from the study's vars pieces is imputed itself, and its input alone is refused", {
  mi_skip()
  skip_if_not_installed("hvtiRdatabuild", "0.3.8")
  refused <- mi_fixture(c("VARS <- \"vars_transforms\"", "IMPUTE <- c(\"age\", \"lvef\")", "M <- 2L", "MAXIT <- 1L"),
                        vars = TRUE)
  expect_error(mi_eval(refused$job), "`age` is imputed, and `age_ln`")
  s <- mi_fixture(c("VARS <- \"vars_transforms\"", "IMPUTE <- c(\"age_ln\", \"lvef\")", "M <- 2L", "MAXIT <- 1L"),
                  vars = TRUE)
  env <- mi_eval(s$job)
  out <- readRDS(env$.out)
  # The log is filled as a column of its own, and age, which was not imputed, is left missing beside it: nothing
  # recomputed the log from a filled age.
  expect_false(anyNA(out$age_ln))
  expect_true(all(is.na(out$age[out$ms_age_ln])))
  expect_equal(out$age_ln[!out$ms_age_ln], log(out$age[!out$ms_age_ln]))
})

test_that("the study choices are checked before anything is read", {
  src <- readLines(template_path("mi"), warn = FALSE)
  run <- function(...) {
    env <- new.env()
    choices <- list(IMPUTE = c("age", "lvef"), MAX_MISSING = 0.3, KEEP_SPARSE = character(), TIME = "iv_dead",
                    EVENT = "dead", PREDICTORS = character(), METHOD = "mice", M = 5L, MAXIT = 10L, SEED = 1,
                    GROUP_BY = NULL, REGISTER = FALSE)
    list2env(choices, envir = env)
    args <- list(...)
    for (name in names(args)) assign(name, args[[name]], envir = env)
    eval(parse(text = lm_chunk(src, "check-choices")), envir = env)
    env$OUTPUT
  }
  expect_identical(run(), "imputed_mi")
  expect_identical(run(METHOD = "mean"), "imputed_mean")
  expect_error(run(IMPUTE = c("age", "dead")), "never imputed")
  expect_error(run(TIME = NULL), "together")
  expect_error(run(METHOD = "pmm"), "METHOD must be")
  expect_error(run(M = 1L), "M must be")
  expect_error(run(KEEP_SPARSE = "bmi"), "only columns in IMPUTE")
  expect_error(run(GROUP_BY = "age"), "GROUP_BY must be")
})
