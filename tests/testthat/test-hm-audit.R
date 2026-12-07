# hm's covariate audit says what was done to each candidate, starring what was
# done automatically, and what should happen next (2026-12-07 check-in, M4), and
# its collinearity screen reports pairs from |r| = 0.90 in three tiers (M5).

audit_data <- function() {
  n <- 40L
  data.frame(
    ccfid    = seq_len(n) + 1000L,
    iv_dead  = seq(0.1, 4, length.out = n),
    dead     = rep(0:1, n / 2L),
    iv_reop  = rev(seq(0.2, 8, length.out = n)),
    age      = round(seq(30, 85, length.out = n), 1),
    male     = rep(c(1, 0), n / 2L),
    hx_htn   = factor(rep(c("0", "1", "0.714047", "1"), n / 4L)),
    ms_hx_htn = rep(c(0, 0, 1, 0), n / 4L),
    hx_chf   = factor(rep(c("0", "1", "0.25", "0"), n / 4L)),
    nyha     = rep(1:4, n / 4L),
    seq_num  = c(seq(2L, n, 2L), seq(1L, n, 2L)),
    inv_bsa  = rep(c(0.5, 0.25, 0.4, 0.2), n / 4L),
    stringsAsFactors = FALSE
  )
}

test_that(".audit_next_step() says what each candidate needs, and stars what was automatic", {
  skip_if_not_installed("hvtiRutilities")
  d <- audit_data()
  vars <- c("ccfid", "iv_dead", "dead", "iv_reop", "age", "male", "hx_htn", "ms_hx_htn", "hx_chf", "nyha", "seq_num", "inv_bsa")
  a <- .audit_next_step(hvtiRutilities::covariate_audit(d, vars), d, response = c("iv_dead", "dead"), id = "ccfid")
  step <- stats::setNames(a$next_step, a$variable)
  expect_match(step[["iv_dead"]], "^Remove: it is part of the response")
  expect_match(step[["dead"]], "^Remove: it is part of the response")
  expect_match(step[["ccfid"]], "^Remove: it is the patient identifier")
  expect_match(step[["iv_reop"]], "^Check: named as a follow-up interval")
  expect_identical(step[["age"]], "None: continuous.")
  expect_match(step[["male"]], "^None: two values")
  expect_match(step[["hx_htn"]], "^None: mean-imputed.*ms_hx_htn carries")
  expect_match(step[["hx_chf"]], "^Check: looks mean-imputed, and ms_hx_chf is not offered")
  expect_match(step[["nyha"]], "^Check: enters linearly, as a count or a score")
  expect_match(step[["seq_num"]], "^Check: every row has its own whole number")
  # Several non-integer levels are ordinary values, not an imputed mean.
  expect_match(step[["inv_bsa"]], "^Check: enters linearly")
  # Fewer than twenty rows is too few to call a distinct integer column an identifier.
  few <- d[1:10, ]
  a10 <- .audit_next_step(hvtiRutilities::covariate_audit(few, "seq_num"), few)
  expect_false(grepl("identifier", a10$next_step))
  # Only the conversion covariates_to_numeric() makes on its own is starred.
  starred <- a$variable[startsWith(a$action, "★ ")]
  expect_setequal(starred, c("hx_htn", "hx_chf"))
  expect_identical(nrow(a), length(vars))
})

test_that(".audit_next_step() leaves an ERROR to stop the job, unstarred", {
  skip_if_not_installed("hvtiRutilities")
  d <- data.frame(grp = factor(c("a", "b", "a")), age = c(60, 71, 55))
  a <- .audit_next_step(hvtiRutilities::covariate_audit(d, c("grp", "nope", "age")), d)
  expect_identical(a$next_step[a$variable %in% c("grp", "nope")], rep("Fix before fitting: the job stops here.", 2L))
  expect_true(all(startsWith(a$action[a$variable %in% c("grp", "nope")], "ERROR")))
})

test_that("hm's audit chunk reports next steps and still stops on an ERROR", {
  skip_if_not_installed("hvtiRutilities")
  withr::local_package("hvtiRutilities")
  env <- new.env()
  env$d <- audit_data()
  env$COVARIATES <- list(early = c("age", "hx_htn", "ms_hx_htn"), late = c("age", "nyha"))
  env$START <- NULL
  env$TIME <- "iv_dead"
  env$EVENT <- "dead"
  env$.up <- list(selection = list(id = "ccfid"))
  utils::capture.output(hazard_run("hm", "tbl-audit", env))  # nolint: object_usage_linter.
  expect_identical(env$audit$variable, c("age", "hx_htn", "ms_hx_htn", "nyha"))
  expect_false(anyNA(env$audit$next_step))
  expect_true(is.numeric(env$dd$hx_htn))
  env$COVARIATES <- list(early = c("age", "absent_col"))
  expect_error(utils::capture.output(hazard_run("hm", "tbl-audit", env)), "ERROR for: absent_col")  # nolint: object_usage_linter.
})

test_that("hm's collinearity screen reports pairs from |r| = 0.90, each in its tier", {
  skip_if_not_installed("hvtiRutilities")
  withr::local_package("hvtiRutilities")
  withr::local_seed(20261207)
  n <- 400L
  x <- stats::rnorm(n)
  noise <- function(r) r * x + sqrt(1 - r^2) * stats::rnorm(n)
  env <- new.env()
  env$dd <- data.frame(x = x, near = noise(0.995), mid = noise(0.97), low = noise(0.925), far = stats::rnorm(n),
                       male = rep(0:1, n / 2L), female = rep(1:0, n / 2L))
  env$COVARIATES <- list(early = names(env$dd))
  utils::capture.output(hazard_run("hm", "tbl-collinear", env))  # nolint: object_usage_linter.
  cl <- env$collinear
  expect_true(all(abs(cl$r) >= 0.90))
  expect_false(any(c(cl$var1, cl$var2) == "far"))
  tier <- function(a, b) as.character(cl$tier[(cl$var1 == a & cl$var2 == b) | (cl$var1 == b & cl$var2 == a)])
  expect_identical(tier("male", "female"), "0.99 or more")
  expect_identical(tier("x", "near"), "0.99 or more")
  expect_identical(tier("x", "mid"), "0.95 to 0.99")
  expect_identical(tier("x", "low"), "0.90 to 0.95")
  expect_true(cl$complement[cl$var1 %in% c("male", "female") & cl$var2 %in% c("male", "female")])

  # A clean pool still reports so, at the new floor.
  env$dd <- data.frame(a = stats::rnorm(n), b = stats::rnorm(n))
  env$COVARIATES <- list(early = c("a", "b"))
  utils::capture.output(hazard_run("hm", "tbl-collinear", env))  # nolint: object_usage_linter.
  expect_identical(nrow(env$collinear), 0L)
})
