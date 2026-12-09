# The final pass of hm fits each copy of the multiply imputed data and pools the
# fits by Rubin's rules (hm plan, accepted 2026-12-08): one model with its shapes
# held at hz, the pool over the free parameters, and calibration on each
# patient's prediction averaged across the copies.

# A stand-in for a fitted hazard object: coef() and vcov() read $fit$theta and $fit$vcov.
pool_fit <- function(theta, var, fixed = c(FALSE, FALSE, TRUE)) {
  v <- diag(ifelse(fixed, NA_real_, var))
  dimnames(v) <- list(names(theta), names(theta))
  structure(list(fit = list(theta = theta, vcov = v, fixed_mask = fixed, converged = TRUE)), class = "hazard")
}

pool_fits <- function() {
  nm <- c("early.log_mu", "early.x1", "early.nu")
  list(pool_fit(stats::setNames(c(-1.0, 0.30, 1.4), nm), c(0.04, 0.010, 0)),
       pool_fit(stats::setNames(c(-1.2, 0.36, 1.4), nm), c(0.05, 0.012, 0)),
       pool_fit(stats::setNames(c(-0.9, 0.27, 1.4), nm), c(0.04, 0.011, 0)))
}

test_that(".rubin_pool() is Rubin's rules with Barnard-Rubin degrees of freedom, over the free parameters only", {
  skip_if_not_installed("TemporalHazard")
  fits <- pool_fits()
  pool <- .rubin_pool(fits, dfcom = 100)
  expect_identical(pool$table$parameter, c("early.log_mu", "early.x1"))
  q <- c(-1.0, -1.2, -0.9)
  u <- c(0.04, 0.05, 0.04)
  b <- stats::var(q)
  t <- mean(u) + (1 + 1 / 3) * b
  lambda <- (1 + 1 / 3) * b / t
  df_old <- 2 / lambda^2
  df_obs <- (101 / 103) * 100 * (1 - lambda)
  expect_equal(pool$table$estimate[[1]], mean(q))
  expect_equal(pool$table$se[[1]], sqrt(t))
  expect_equal(pool$table$df[[1]], df_old * df_obs / (df_old + df_obs))
  expect_equal(pool$table$riv[[1]], (1 + 1 / 3) * b / mean(u))
  # The fixed shape is the same in every fit: it keeps its value, and its variance stays NA.
  expect_equal(pool$theta[["early.nu"]], 1.4)
  expect_equal(pool$theta[["early.x1"]], mean(c(0.30, 0.36, 0.27)))
  expect_true(all(is.na(pool$vcov["early.nu", ])))
  expect_equal(pool$vcov["early.log_mu", "early.log_mu"], t)
  if (requireNamespace("mice", quietly = TRUE)) {
    ref <- mice::pool.scalar(q, u, n = 103, k = 3)
    expect_equal(pool$table$df[[1]], ref$df)
    expect_equal(pool$table$fmi[[1]], ref$fmi)
  }
  # Infinite complete-data degrees of freedom give Rubin's large-sample ones.
  expect_equal(.rubin_pool(fits)$table$df[[1]], df_old)
})

test_that(".rubin_pool() refuses fits of different models, a single fit, and a fit with no variance", {
  skip_if_not_installed("TemporalHazard")
  fits <- pool_fits()
  other <- fits
  names(other[[2]]$fit$theta)[[2]] <- "early.age"
  expect_error(.rubin_pool(other), "not one model")
  expect_error(.rubin_pool(fits[1]), "at least two")
  bare <- fits
  bare[[3]]$fit$vcov <- NULL
  expect_error(.rubin_pool(bare), "no variance matrix")
})

test_that(".hm_pooled_fit() puts the pool in place of the first fit's estimates", {
  skip_if_not_installed("TemporalHazard")
  fits <- pool_fits()
  pool <- .rubin_pool(fits)
  fit <- .hm_pooled_fit(fits, pool)
  expect_identical(stats::coef(fit), pool$theta)
  expect_identical(stats::vcov(fit), pool$vcov)
  expect_identical(fit$fit$pooled$m, 3L)
  expect_identical(fit$fit$pooled$stage, "stage1")
  expect_true(is.na(fit$fit$objective))
})

test_that(".hm_check_imputation_fits() names the imputation whose fit did not settle or has no variance", {
  skip_if_not_installed("TemporalHazard")
  fits <- stats::setNames(pool_fits(), c("1", "2", "3"))
  expect_true(.hm_check_imputation_fits(fits))
  stuck <- fits
  stuck[[2]]$fit$converged <- FALSE
  expect_error(.hm_check_imputation_fits(stuck), "imputation 2 did not converge")
  flat <- fits
  flat[[3]]$fit$vcov["early.x1", "early.x1"] <- -1
  expect_error(.hm_check_imputation_fits(flat), "imputation 3 has no finite standard error for early.x1")
})

test_that(".hm_imputations() returns each copy in hz's patient order and checks it is hz's cohort", {
  d <- data.frame(id = c(9003L, 9001L, 9002L), time = c(1, 2, 3), dead = c(1L, 0L, 1L), x1 = c(0.1, 0.2, 0.3),
                  age = c(50, 60, 70))
  stack <- data.frame(id = rep(9001:9004, 2L), .imp = rep(1:2, each = 4L), time = rep(c(2, 3, 1, 9), 2L),
                      dead = rep(c(0L, 1L, 1L, 0L), 2L), x1 = c(0.2, 0.3, 0.1, 5, 0.2, 0.35, 0.1, 5),
                      age = rep(c(60, 70, 50, 80), 2L), ms_x1 = rep(c(FALSE, TRUE, FALSE, FALSE), 2L))
  copies <- .hm_imputations(d, stack, "id", ".imp", c("time", "dead"), c("x1", "age"))
  expect_named(copies, c("1", "2"))
  expect_identical(copies[["2"]]$id, d$id)
  expect_identical(copies[["2"]]$x1, c(0.1, 0.2, 0.35))
  # One of hz's three patients has x1 filled; patient 9004, outside hz's rows, is not counted.
  expect_equal(attr(copies, "incomplete"), 1 / 3)

  expect_error(.hm_imputations(d, stack[stack$.imp == 1L, ], "id", ".imp", "time", "x1"), "at least two")
  expect_error(.hm_imputations(d, stack, "id", ".imp", "time", "bmi"), "no column `bmi`")
  moved <- stack
  moved$time[[6]] <- 4
  expect_error(.hm_imputations(d, moved, "id", ".imp", c("time", "dead"), "x1"), "`time` in imputation 2 differs")
  open <- stack
  open$x1[[7]] <- NA
  expect_error(.hm_imputations(d, open, "id", ".imp", "time", "x1"), "Imputation 2 still has missing values in `x1`")
})

test_that(".hm_imputations() refuses a copy whose observed covariates are not hz's, and a filled-cell pattern that differs", {
  d <- data.frame(id = c(9003L, 9001L, 9002L), time = c(1, 2, 3), x1 = c(0.1, 0.2, 0.25), age = c(50, 60, 70),
                  ms_x1 = c(FALSE, FALSE, TRUE))
  stack <- data.frame(id = rep(9001:9003, 2L), .imp = rep(1:2, each = 3L), time = rep(c(2, 3, 1), 2L),
                      x1 = c(0.2, 0.3, 0.1, 0.2, 0.4, 0.1), age = rep(c(60, 70, 50), 2L),
                      ms_x1 = rep(c(FALSE, TRUE, FALSE), 2L))
  # A filled cell may differ between the copies and from hz's mean fill.
  expect_length(.hm_imputations(d, stack, "id", ".imp", "time", c("x1", "age")), 2L)
  # Same patients and outcome, but an observed age from another version of the data.
  aged <- stack
  aged$age[[4]] <- 61
  expect_error(.hm_imputations(d, aged, "id", ".imp", "time", c("x1", "age")),
               "`age` in imputation 2 differs from the data hz fitted where it does not flag a value as filled")
  # An observed x1 changed where the copy does not flag it as filled.
  observed <- stack
  observed$x1[[6]] <- 0.15
  expect_error(.hm_imputations(d, observed, "id", ".imp", "time", "x1"), "`x1` in imputation 2 differs")
  # The copy fills a cell hz's data observed, so the two were imputed from different missing values.
  flagged <- stack
  flagged$ms_x1[[3]] <- TRUE
  expect_error(.hm_imputations(d, flagged, "id", ".imp", "time", "x1"), "`ms_x1` in imputation 1 flags other cells")
})

test_that(".hm_imputations() wants every copy to flag the same cells, and every flag present, when hz has none", {
  # John's case on #771: hz's x is (3, 4) with no flag; each copy changes the other value and flags it.
  d <- data.frame(id = 9001:9002, time = c(1, 2), x = c(3, 4))
  stack <- data.frame(id = rep(9001:9002, 2L), .imp = rep(1:2, each = 2L), time = rep(c(1, 2), 2L),
                      x = c(30, 4, 3, 40), ms_x = c(TRUE, FALSE, FALSE, TRUE))
  expect_error(.hm_imputations(d, stack, "id", ".imp", "time", "x"),
               "`ms_x` in imputation 2 flags other cells than in imputation 1")
  # The same filled cell in both copies is one pattern, and its values may differ.
  same <- stack
  same$x <- c(30, 4, 31, 4)
  same$ms_x <- c(TRUE, FALSE, TRUE, FALSE)
  expect_length(.hm_imputations(d, same, "id", ".imp", "time", "x"), 2L)
  # A missing flag cannot say whether its value was filled.
  holed <- same
  holed$ms_x[[4]] <- NA
  expect_error(.hm_imputations(d, holed, "id", ".imp", "time", "x"), "`ms_x` in imputation 2 is missing for 1")
})

test_that(".hm_imputations() never names a patient when it refuses a copy", {
  d <- data.frame(id = c(73500003L, 73500001L, 73500002L), time = c(1, 2, 3), x1 = c(0.1, 0.2, 0.3))
  stack <- data.frame(id = rep(73500001:73500003, 2L), .imp = rep(1:2, each = 3L), time = rep(c(2, 3, 1), 2L),
                      x1 = rep(c(0.2, 0.3, 0.1), 2L))
  messages <- c(
    tryCatch(.hm_imputations(d, stack[-2, ], "id", ".imp", "time", "x1"), error = conditionMessage),
    tryCatch(.hm_imputations(d, rbind(stack, stack[1, ]), "id", ".imp", "time", "x1"), error = conditionMessage)
  )
  expect_match(messages[[1]], "Imputation 1 is missing 1 of the 3 patients hz fitted", fixed = TRUE)
  expect_match(messages[[2]], "Imputation 1 holds 1 patient(s) more than once", fixed = TRUE)
  for (id in as.character(73500001:73500003)) expect_false(any(grepl(id, messages, fixed = TRUE)), info = id)
})

test_that(".hm_check_imputed_parents() wants the imputed data made from the datasets hz's data came from", {
  cfg <- list(additional_datasets = list(
    imputed_mean = list(parents = "study"), imputed_mi = list(parents = "study"),
    other_mi = list(parents = c("study", "echo")), loose_mi = list(),
    cohort = list(parents = c("study", "echo")), cohort_mi = list(parents = "cohort"),
    cohort_echo_mi = list(parents = c("cohort", "labs"))
  ))
  expect_true(.hm_check_imputed_parents(cfg, "imputed_mean", "imputed_mi"))
  # hz fitted the study dataset itself, which the imputed data were made from.
  expect_true(.hm_check_imputed_parents(cfg, "built", "imputed_mi"))
  # The mi job read the dataset hz read, or what that dataset was made from.
  expect_true(.hm_check_imputed_parents(cfg, "cohort", "cohort_mi"))
  expect_true(.hm_check_imputed_parents(cfg, "cohort", "other_mi"))
  # hz's JOIN counts, as an mi job records its own JOIN among its parents.
  expect_true(.hm_check_imputed_parents(cfg, "built", "other_mi", hz_join = "echo"))
  expect_true(.hm_check_imputed_parents(cfg, "cohort", "cohort_echo_mi", hz_join = "labs"))
  expect_error(.hm_check_imputed_parents(cfg, "imputed_mean", "other_mi"),
               "`other_mi` was made from `echo`, `study`, and hz read `imputed_mean`")
  expect_error(.hm_check_imputed_parents(cfg, "cohort", "cohort_echo_mi"), "Run the mi job on the data hz read")
  expect_error(.hm_check_imputed_parents(cfg, "imputed_mean", "loose_mi"), "`loose_mi` records no dataset")
})

test_that(".hm_pooled_stage() names the stage reported holds, and refuses any other fit", {
  s1 <- list(fit = list(theta = c(a = 1)))
  s2 <- list(fit = list(theta = c(a = 2)))
  expect_identical(.hm_pooled_stage(s1, s1, s2), "stage1")
  expect_identical(.hm_pooled_stage(s2, s1, s2), "stage2")
  expect_error(.hm_pooled_stage(list(fit = list(theta = c(a = 3))), s1, s2), "neither stage1 nor stage2")
})

test_that(".hm_imputation_count() holds m against the percentage of incomplete patients", {
  expect_match(.hm_imputation_count(20L, 0.12), "That meets the rule", fixed = TRUE)
  low <- .hm_imputation_count(5L, 0.234)
  expect_match(low, "callout-warning", fixed = TRUE)
  expect_match(low, "5 imputations for 23.4% incomplete patients", fixed = TRUE)
  expect_match(low, "here 24", fixed = TRUE)
})

test_that("hm's final pass pools a fit to each imputation, and saves the pooled model as the one hs reads", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  local_child_chunks()
  root <- pool_study(list(imputed_mi = pool_stack(3L, same = 1L)))
  data <- concordance_data()

  run <- pool_run(root, data, "imputed_mi")
  env <- run$env
  expect_true(any(grepl("The final pass pools the imputations in `imputed_mi`", run$out, fixed = TRUE)))
  expect_length(env$imputation_fits, 3L)
  expect_true(all(vapply(env$imputation_fits, function(f) isTRUE(f$fit$converged), logical(1))))
  # Refilled x1 moves its estimate between the copies, and the pool carries that spread.
  x1 <- env$pool$table[env$pool$table$parameter == "early.x1", ]
  expect_gt(stats::sd(env$pool$estimates["early.x1", ]), 0)
  expect_gt(x1$se^2, mean(vapply(env$imputation_fits, function(f) stats::vcov(f)["early.x1", "early.x1"], 0)))
  expect_gt(x1$fmi, 0)
  # The two tables the section shows: the pool, and each copy's estimate beside it.
  expect_identical(env$pooled_table$parameter, env$pool$table$parameter)
  expect_named(env$per_imputation, c("parameter", paste0("imputation_", 1:3), "pooled", "between_sd"))
  # The shapes stay where hz held them in every copy.
  shapes <- names(stats::coef(env$stage1))[as.logical(env$stage1$fit$fixed_mask)]
  for (f in env$imputation_fits) expect_identical(stats::coef(f)[shapes], stats::coef(env$stage1)[shapes])
  saved <- readRDS(hazard_set_path(root, "hm.rds"))
  expect_identical(saved$pass, "final")
  expect_identical(stats::coef(saved$reported), env$pool$theta)
  expect_length(saved$imputations, 3L)
  expect_identical(saved$pool$m, 3L)
  # The calibration counts every patient once, with the events of hz's rows.
  expect_identical(attr(saved$deciles, "overall")$n_included, sum(data$group == "a"))
  expect_equal(attr(saved$deciles, "overall")$total_events, sum(data$dead[data$group == "a"]))
  expect_identical(saved$reported$fit$pooled$stage, "stage1")
  # No patient identifier rides along in the fits.
  expect_false(hazard_file_holds_any(root, "hm.rds", data$ccfid))
})

test_that("hm's final pass pools stage 2's model, shapes free, when reported names stage 2", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  local_child_chunks()
  root <- pool_study(list(imputed_mi = pool_stack(2L, same = 1L)))
  env <- pool_run(root, concordance_data(), "imputed_mi", stage = "stage2")$env
  # Each copy fits stage 2's model: its free parameters, the shapes among them.
  free2 <- names(stats::coef(env$stage2))[!as.logical(env$stage2$fit$fixed_mask)]
  for (f in env$imputation_fits) {
    expect_identical(names(stats::coef(f))[!as.logical(f$fit$fixed_mask)], free2)
  }
  expect_identical(env$pool$table$parameter, free2)
  expect_identical(env$reported$fit$pooled$stage, "stage2")
})

test_that("hm's final pass scores the candidates against the stage it pools when every copy differs from hz's data", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.3.2")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  local_child_chunks()
  # No copy is hz's data as it stands, as with imputed_mi beside hz's mean-filled imputed_mean.
  root <- pool_study(list(imputed_mi = pool_stack(2L, same = 0L)))
  env <- pool_run(root, concordance_data(), "imputed_mi")$env
  expect_s3_class(env$not_in_model, "data.frame")
  expect_false("note" %in% names(env$not_in_model))
  expect_gt(nrow(env$not_in_model), 0L)
})

test_that("hm's final pass with IMPUTED NULL pools nothing, and saves the reported stage fit as hm.rds", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  local_child_chunks()
  root <- pool_study(list())
  run <- pool_run(root, concordance_data(), NULL)
  env <- run$env
  expect_null(env$pool)
  expect_null(env$imputation_fits)
  expect_true(any(grepl("Nothing is pooled", run$out, fixed = TRUE)))
  saved <- readRDS(hazard_set_path(root, "hm.rds"))
  expect_identical(saved$pass, "final")
  expect_null(saved$pool)
  expect_identical(stats::coef(saved$reported), stats::coef(env$stage1))
  expect_null(saved$reported$fit$pooled)
})

test_that("pooling identical copies gives each copy's fit back, and its calibration is hzr_deciles()'s", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  local_child_chunks()
  root <- pool_study(list(imputed_same = pool_stack(2L)))
  env <- pool_run(root, concordance_data(), "imputed_same")$env
  one <- env$imputation_fits[[1]]
  # Each copy's fit restarts at random, so the two agree to the optimizer's tolerance, not to the bit.
  expect_equal(stats::coef(env$imputation_fits[[2]]), stats::coef(one), tolerance = 1e-5)
  expect_equal(env$pool$theta, stats::coef(one), tolerance = 1e-5)
  expect_lt(max(env$pool$table$lambda), 1e-4)
  ref <- hzr_deciles(.right_censored_fit(one), time = 3, groups = 10)
  cols <- c("group", "n", "events", "expected", "chi_sq", "mean_cumhaz")
  expect_equal(as.data.frame(env$dec)[cols], as.data.frame(ref)[cols], tolerance = 1e-4)
  expect_equal(attr(env$dec, "overall")$chi_sq, attr(ref, "overall")$chi_sq, tolerance = 1e-4)
})
