# dc-stddiff: the balance table. The derive chunk is run against synthetic data
# so each study choice is tested without a render, and one render proves the
# whole job, figure included, runs end to end. scaffold_job() is in
# helper-migration.R.

stddiff_chunk <- function(label) {
  lines <- readLines(template_path("dc", "stddiff"), warn = FALSE)
  start <- match(paste0("#| label: ", setup_label(label)), lines)  # nolint: object_usage_linter.
  end <- start + match("```", lines[-seq_len(start)])
  chunk_expression(lines[seq.int(start + 1L, end - 1L)], label)  # nolint: object_usage_linter.
}

test_that("the job's hvtiRpropensity guard asks for the version DESCRIPTION suggests", {
  lines <- readLines(template_path("dc", "stddiff"), warn = FALSE)
  guard <- regmatches(lines, regexpr("packageVersion[(]\"hvtiRpropensity\"[)] < \"[0-9.]+\"", lines))
  expect_length(guard, 1L)
  suggests <- utils::packageDescription("hvtiRtemplates")$Suggests
  minimum <- sub(".*hvtiRpropensity \\(>= ([0-9.]+)\\).*", "\\1", gsub("\\s+", " ", suggests))
  expect_identical(sub('.*< "([0-9.]+)"$', "\\1", guard), minimum)
})

stddiff_data <- function() {
  i <- seq_len(60L)
  data.frame(
    ccfid = 1000L + i,
    tavr = i %% 2L,
    arm = c("surgical", "transcatheter", "medical")[1L + i %% 3L],
    age = 50 + (i %% 7L) * 3 + (i %% 2L) * 4,
    female = as.integer(i %% 3L == 0L),
    nyha = 1L + i %% 4L,
    hx_chf = as.integer(i %% 5L == 0L),
    race = c("a", "b", "c")[1L + i %% 3L],
    match = as.integer(i <= 40L),
    mtwt = 0.5 + (i %% 3L) / 4
  )
}

# Run the template's own study choices, then the overrides, then derive.
run_stddiff <- function(..., d = stddiff_data()) {
  testthat::skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.0")
  record <- structure(data.frame(step = character(), value = character()),
                      selection = list(id = "ccfid", key = "ccfid"))
  env <- list2env(list(dc_data = d, job_data = list(record = record)), parent = globalenv())
  eval(stddiff_chunk("edit-study-choices"), envir = env)
  overrides <- list(...)
  for (nm in names(overrides)) assign(nm, overrides[[nm]], envir = env)
  eval(stddiff_chunk("derive"), envir = env)
  env
}

test_that("the unadjusted comparison is ps_stddiff() on the whole cohort", {
  env <- run_stddiff(GAUSSIAN = "age", NONG_ORD = "nyha", BINARY = "hx_chf", CATEGORICAL = "race")
  expect_named(env$results, "Unadjusted")
  direct <- hvtiRpropensity::ps_stddiff(stddiff_data(), treatment_col = "tavr", gaussian_cols = "age",
                                        nong_ord_cols = "nyha", binary_cols = "hx_chf", categorical_cols = "race")
  expect_equal(env$balance$Unadjusted, direct$tables$stddiff$stddiff)
  expect_identical(env$balance$variable, c("age", "nyha", "hx_chf", "race"))
  expect_length(env$perm, 0L)
})

test_that("MATCH and WEIGHT add the matched and weighted comparisons", {
  env <- run_stddiff(MATCH = "match", WEIGHT = "mtwt")
  expect_named(env$results, c("Unadjusted", "Matched", "Weighted"))
  d <- stddiff_data()
  matched <- hvtiRpropensity::ps_stddiff(d[d$match == 1L, ], "tavr", gaussian_cols = "age", binary_cols = NULL)
  expect_equal(env$balance$Matched[[1L]], matched$tables$stddiff$stddiff[[1L]])
  weighted <- hvtiRpropensity::ps_stddiff(d, "tavr", gaussian_cols = "age", weight_col = "mtwt")
  expect_equal(env$balance$Weighted[[1L]], weighted$tables$stddiff$stddiff[[1L]])
  expect_identical(env$group_counts$comparison, c("Unadjusted", "Matched", "Weighted"))
  expect_equal(env$group_counts[[2L]], c(30, 20, 30))
  expect_equal(env$group_counts[[5L]][[3L]], sum(d$mtwt[d$tavr == 1L]))
})

test_that("GROUP_1 recodes a two-valued group, and three values are refused", {
  d <- stddiff_data()
  pair <- d[d$arm != "medical", ]
  env <- run_stddiff(GROUP = "arm", GROUP_1 = "transcatheter", d = pair)
  expect_identical(unname(env$group_names), c("surgical", "transcatheter"))
  expect_identical(env$dc_data$.stddiff_group, as.integer(pair$arm == "transcatheter"))
  expect_error(run_stddiff(GROUP = "arm", GROUP_1 = "transcatheter"),
               "exactly two values.*the data hold 3.*keep one pair with WHERE")
  # A malformed choice is named, not left to R's generic length error.
  expect_error(run_stddiff(GROUP = "arm", GROUP_1 = c("surgical", "transcatheter"), d = pair),
               "GROUP_1 must be NULL or one value of arm")
  expect_error(run_stddiff(GROUP = "arm", GROUP_1 = NA, d = pair), "GROUP_1 must be NULL or one value of arm")
})

test_that("a bad choice stops by name before ps_stddiff() runs", {
  expect_error(run_stddiff(GAUSSIAN = c("age", "nope"), MATCH = "zilch"), "Unknown column\\(s\\): zilch, nope")
  expect_error(run_stddiff(GAUSSIAN = "age", BINARY = "age"), "one type only: age")
  expect_error(run_stddiff(GAUSSIAN = c("age", "ccfid")), "names ccfid, which identifies patients")
  expect_error(run_stddiff(GAUSSIAN = character(), BINARY = character()), "at least one variable")
  expect_error(run_stddiff(MATCH = "race"), "MATCH must be a 0/1")
  expect_error(run_stddiff(N_PERM = 2.5), "N_PERM must be 0")
})

test_that("the permutation reference skips the weighted comparison", {
  env <- run_stddiff(MATCH = "match", WEIGHT = "mtwt", N_PERM = 20L)
  expect_named(env$perm, c("Unadjusted", "Matched"))
  expect_equal(env$perm$Unadjusted$observed, env$balance$Unadjusted)
  again <- run_stddiff(MATCH = "match", WEIGHT = "mtwt", N_PERM = 20L)
  expect_identical(again$perm, env$perm)
})

test_that("dc-stddiff renders, figure and all", {
  skip_on_cran()
  skip_if_not_installed("quarto")
  skip_if_not(quarto::quarto_available())
  skip_if_not_installed("hvtiRpropensity", minimum_version = "0.2.0")
  skip_if_not_installed("hvtiPlotR", minimum_version = "2.8.0")
  s <- scaffold_job("dc", "stddiff", list(
    "^ANALYSIS_SET <- " = "ANALYSIS_SET <- NULL",
    "^GROUP <- " = "GROUP <- \"treatment\"",
    "^GAUSSIAN    <- " = "GAUSSIAN    <- c(\"age\", \"bmi\")",
    "^BINARY      <- " = "BINARY      <- \"hx_chf\"",
    "^CATEGORICAL <- " = "CATEGORICAL <- \"race_grp\"",
    "^WEIGHT <- " = "WEIGHT <- \"iv_opyrs\"",
    "^N_PERM <- " = "N_PERM <- 50L",
    "^OUTCOMES <- " = "OUTCOMES <- c(\"dead\", \"iv_dead\")",
    "^N_BOOT <- " = "N_BOOT <- 20"
  ))
  quarto::quarto_render(s$job, execute_dir = dirname(s$job), quiet = TRUE)
  html <- sub("[.]qmd$", ".html", s$job)
  expect_true(file.exists(html))
  out <- paste(readLines(html, warn = FALSE), collapse = "\n")
  expect_match(out, "Standardized difference of each variable", fixed = TRUE)
  expect_match(out, "Unadjusted: observed difference", fixed = TRUE)
  expect_match(out, "The weighted comparison has no reference", fixed = TRUE)
  expect_match(out, "Outcomes, unadjusted: each group", fixed = TRUE)
  expect_match(out, "Outcomes, weighted: each group", fixed = TRUE)
  png <- list.files(file.path(s$root, "graphs"), pattern = "^dc-stddiff-balance-page-01[.]png$",
                    recursive = TRUE, full.names = TRUE)
  expect_length(png, 1L)
  expect_gt(file.info(png)$size, 1000)
})

test_that("variables with no difference to draw make no balance page of their own", {
  # 60 that vary, then 5 constants whose difference is undefined: 30 rows a
  # page, so a third page would hold only the constants and hand hv_balance()
  # no data. The balance chunk runs alone, on the shape the summary table has.
  withr::local_package("ggplot2")
  withr::local_package("hvtiPlotR")
  local_child_chunks()  # nolint: object_usage_linter.
  out <- withr::local_tempdir()
  labels <- sprintf("Covariate %02d", 1:65)
  env <- list2env(list(
    balance = data.frame(variable = labels, label = labels, Unadjusted = c(seq(-0.3, 0.3, length.out = 60), rep(NA, 5))),
    results = list(Unadjusted = NULL), THRESHOLD = 0.1, .in = NULL,
    save_figure = function(plot, name, width, height, kind = "graphs", linked = FALSE) {
      file <- file.path(out, paste0(name, ".png"))
      ggplot2::ggsave(file, plot, width = width, height = height, dpi = 72)
      file
    }
  ), parent = globalenv())
  expect_no_error(utils::capture.output(eval(stddiff_chunk("balance"), envir = env)))
  expect_identical(list.files(out, "[.]png$"), sprintf("dc-stddiff-balance-page-%02d.png", 1:2))
  expect_identical(lengths(env$.pages), c(`1` = 30L, `2` = 30L))
})

test_that("MATCH_WEIGHT weights the matched comparison, as a 1:k match needs", {
  env <- run_stddiff(MATCH = "match", MATCH_WEIGHT = "mtwt", N_PERM = 20L)
  d <- stddiff_data()
  m <- d[d$match == 1L, ]
  expected <- hvtiRpropensity::ps_stddiff(m, "tavr", gaussian_cols = "age", binary_cols = "female", weight_col = "mtwt")
  expect_equal(env$balance$Matched, expected$tables$stddiff$stddiff)
  expect_equal(env$group_counts[[4L]][[2L]], sum(m$mtwt[m$tavr == 0L]))
  # Fixed weights do not survive a permutation of the groups, so the weighted matched comparison has no reference.
  expect_named(env$perm, "Unadjusted")
})

test_that("a matched set carrying match_wt stops when MATCH_WEIGHT is not set", {
  d <- stddiff_data()
  d$match_wt <- d$mtwt
  expect_error(run_stddiff(MATCH = "match", d = d), "MATCH_WEIGHT <- \"match_wt\"")
  expect_error(run_stddiff(MATCH_WEIGHT = "mtwt"), "MATCH_WEIGHT needs MATCH")
})

# ---- Outcomes ---------------------------------------------------------------

run_outcomes <- function(...) {
  d <- stddiff_data()
  d$dead <- as.integer(seq_len(nrow(d)) %% 5L == 0L)
  d$los <- 5 + (seq_len(nrow(d)) %% 9L) + d$tavr
  d$dead_lgl <- d$dead == 1L
  d$flat <- 3 + d$tavr
  env <- run_stddiff(..., d = d)
  eval(stddiff_chunk("outcomes"), envir = env)
  env
}

test_that("no OUTCOMES makes no outcome table", {
  env <- run_outcomes(GAUSSIAN = "age")
  expect_length(env$outcome_tables, 0L)
})

test_that("unweighted outcomes reproduce the chi-square and t test", {
  env <- run_outcomes(GAUSSIAN = "age", OUTCOMES = c("dead", "los"), MATCH = "match")
  expect_named(env$outcome_tables, c("Unadjusted", "Matched"))
  d <- env$dc_data
  u <- env$outcome_tables$Unadjusted
  tab <- table(d$tavr, d$dead)
  p_dead <- stats::chisq.test(tab, correct = FALSE)$p.value
  expect_identical(u$test[1], "chi-square")
  expect_identical(u$p[1], sprintf("%.4f", p_dead))
  p_los <- stats::t.test(d$los[d$tavr == 1], d$los[d$tavr == 0], var.equal = TRUE)$p.value
  expect_identical(u$test[2], "t test")
  expect_identical(u$p[2], if (p_los < 1e-4) "<.0001" else sprintf("%.4f", p_los))
  expect_match(u$g1[1], sprintf("^%d of %d ", sum(d$dead[d$tavr == 1]), sum(d$tavr == 1)))
  m <- env$outcome_tables$Matched
  dm <- d[d$match == 1, ]
  # Eight deaths in 40 matched patients: an expected count of 4 takes Fisher's test.
  expect_identical(m$test[1], "Fisher")
  expect_identical(m$p[1], sprintf("%.4f", stats::fisher.test(table(dm$tavr, dm$dead))$p.value))
})

test_that("a weighted comparison takes ps_mw_var()'s bootstrap estimate and p", {
  env <- run_outcomes(GAUSSIAN = "age", OUTCOMES = c("dead", "los"), WEIGHT = "mtwt", N_BOOT = 50)
  w <- env$outcome_tables$Weighted
  direct <- hvtiRpropensity::ps_mw_var(env$dc_data, treatment_col = "tavr", outcome_cols = c("dead", "los"),
                                       weight_col = "mtwt", n_boot = 50L, seed = env$SEED)$tables$mw_var
  expect_identical(w$p, ifelse(direct$p < 1e-4, "<.0001", sprintf("%.4f", direct$p)))
  expect_identical(w$z, formatC(direct$z, digits = 3, format = "fg", flag = "#"))
  expect_false("test" %in% names(w))
})

test_that("a TRUE/FALSE event is compared as 0/1, unweighted and weighted", {
  env <- run_outcomes(GAUSSIAN = "age", OUTCOMES = "dead_lgl", WEIGHT = "mtwt", N_BOOT = 50)
  ref <- run_outcomes(GAUSSIAN = "age", OUTCOMES = "dead", WEIGHT = "mtwt", N_BOOT = 50)
  expect_named(env$outcome_tables, c("Unadjusted", "Weighted"))
  for (nm in names(env$outcome_tables)) {
    got <- env$outcome_tables[[nm]]
    want <- ref$outcome_tables[[nm]]
    expect_identical(got[, -1L], want[, -1L])
  }
  expect_identical(env$outcome_tables$Unadjusted$test, "chi-square")
})

test_that("a measurement with no variation in either group keeps its row and has no test", {
  env <- run_outcomes(GAUSSIAN = "age", OUTCOMES = c("flat", "los"))
  u <- env$outcome_tables$Unadjusted
  expect_identical(u$test, c("none: no variation", "t test"))
  expect_identical(u$p[1], NA_character_)
  expect_identical(u$difference[1], "1.00")
  expect_match(u$g1[1], "^4\\.00 ")
})

test_that("a bad OUTCOMES stops by name", {
  expect_error(run_outcomes(GAUSSIAN = "age", OUTCOMES = "nope"), "OUTCOMES names columns the data does not have: nope")
  expect_error(run_outcomes(GAUSSIAN = "age", OUTCOMES = "age"), "already used as a baseline variable")
  expect_error(run_outcomes(GAUSSIAN = "age", OUTCOMES = "race"), "Outcome race must be numeric")
})
