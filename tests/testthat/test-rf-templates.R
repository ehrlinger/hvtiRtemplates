# Survival data for rfs: randomForestSRC's own veteran set, status 0/1.
rfs_data <- function() {
  e <- new.env()
  utils::data("veteran", package = "randomForestSRC", envir = e)
  e$veteran
}
rfs_choices <- list(TIME = "time", EVENT = "status",
                    PREDICTORS = c("trt", "celltype", "karno", "diagtime", "age", "prior"),
                    NTREE = 50, SEED = 1)

# What the learning-curve table, captions and reading note say must match what ran. Gaps filled from the whole
# cohort make every fraction optimistic, and without the bootstrap the rightmost point is a subsample, not the whole
# cohort. A saved report or an exported figure keeps only these, not the console messages.
expect_learning_presentation <- function(env, filled, boot) {
  caps <- unlist(env$.learning_caps)
  testthat::expect_identical(env$.learning_filled, filled)
  testthat::expect_identical(env$.learning_boot, boot)
  testthat::expect_identical(names(caps), c("tbl", "stability", "error"))
  testthat::expect_equal(grepl("Missing values were filled in once", caps, fixed = TRUE), rep(filled, 3))
  testthat::expect_equal(grepl("imputed", env$.lt_caution, fixed = TRUE), rep(filled, length(env$.lt_caution)))
  testthat::expect_equal(grepl("drawn as a square", caps, fixed = TRUE), c(FALSE, boot, boot))
  testthat::expect_identical(grepl("Fraction 1 is a bootstrap", caps[["tbl"]], fixed = TRUE), boot)
  testthat::expect_equal(grepl("bootstrap was left out", caps, fixed = TRUE), rep(!boot, 3))
  testthat::expect_identical(env$.learning_note == "", !filled && boot)
  # The recommendation runs on what ran, and carries the same note as the captions.
  testthat::expect_true(env$.learning_rec$events %in% c("enough", "borderline", "not yet", "not assessed"))
  testthat::expect_identical(grepl("Missing values were filled in once", env$.learning_rec$text, fixed = TRUE), filled)
}

test_that("rfs-fit refuses a status that is not 0/1", {
  rf_skip_unless_stack(rf_template_packages("rfs", "fit"))
  d <- rfs_data()
  d$status <- d$status + 1L   # 1/2 coding: randomForestSRC would read 2 as a competing event
  env <- rf_env(d)
  expect_error(rf_run("rfs", "fit", c("set", "edit-study-choices", "tbl-data"), env, rfs_choices),
               "0 and 1")
})

test_that("rfs-fit refuses a patient with no outcome", {
  rf_skip_unless_stack(rf_template_packages("rfs", "fit"))
  d <- rfs_data()
  d$time[3] <- NA
  env <- rf_env(d)
  expect_error(rf_run("rfs", "fit", c("set", "edit-study-choices", "tbl-data"), env, rfs_choices),
               "no time or status")
})

test_that("rfs-fit's split settings parse, and default to 2 events per leaf with no search", {
  src <- readLines(template_path("rfs", "fit"), warn = FALSE)
  env <- new.env()
  eval(parse(text = rf_chunk(src, "edit-study-choices")), envir = env)
  expect_null(env$NODESIZE)
  expect_null(env$MTRY)
  expect_identical(env$NSPLIT, 10)
  expect_identical(env$SPLITRULE, "logrank")
  expect_false(env$TUNE_NODESIZE)
  fit <- paste(rf_chunk(src, "fit"), collapse = "\n")
  # tune.nodesize()'s default sampsize keeps too few events to tune on, and its grid stops at 150.
  expect_match(fit, "sampsize = function(x) x * 0.632", fixed = TRUE)
  expect_match(fit, "seq(10, max(150L, 2L * .nodesize_rule), by = 5)", fixed = TRUE)
})

test_that("TUNE_NODESIZE grows the forest at the leaf size the search picks", {
  skip_on_cran()
  rf_skip_unless_stack(rf_template_packages("rfs", "fit"))
  env <- rf_env(rfs_data())
  utils::capture.output(rf_run("rfs", "fit", c("set", "edit-study-choices", "tbl-data", "fit"), env,
                               utils::modifyList(rfs_choices, list(TUNE_NODESIZE = TRUE))))
  expect_true(file.exists(file.path(env$CACHE_DIR, "rfs-nodesize.rds")))
  expect_identical(as.integer(env$forest$nodesize), as.integer(env$tuned$nsize.opt))
  # tune.nodesize() itself drops grid values above half its sample.
  expect_lte(max(env$tuned$err$nodesize), as.integer(round(0.632 * nrow(rfs_data()))) %/% 2)
})

test_that("rf_skip_unless_stack does not error on a package with no floor", {
  # "utils" is always installed and has no row in rf_pkg_floors, so this
  # exercises the no-floor fallback -- the branch a `[[` lookup made
  # unreachable, since it throws "subscript out of bounds" for a missing
  # name instead of the NA that `[` returns.
  expect_no_error(rf_skip_unless_stack("utils"))
  expect_no_condition(rf_skip_unless_stack("utils"), class = "skip")
})

# Each figure and table is a chunk of its own, so the report's outputs are listed one by one.
dependence_labels <- c("dependence-marginal", "dependence-partial")
explain_labels <- c("set", "edit-study-choices", "forest", "fig-importance", "tbl-importance", "select", dependence_labels)

rfs_explain_choices <- list(TOP_K = 2, TIMES = c(30, 90), SEED = 1)

# A survival forest grown and explained once for this file, since an explain
# is the slowest thing it runs: the first test that needs it builds it, and the
# study is removed when the test run ends. A test that changes the study's
# caches works on a copy of it, from rfs_explained_copy(), so the tests stay
# independent of their order. The helpers it calls are defined in helper-rf.R,
# which object_usage_linter cannot see from here.
rfs_explained_cache <- new.env()
# nolint start: object_usage_linter.
rfs_explained <- function() {
  if (is.null(rfs_explained_cache$env)) {
    fit_env <- rf_fit_first("rfs", rfs_data(), rfs_choices, .local_envir = testthat::teardown_env())
    env <- new.env(parent = globalenv())
    env$.root <- fit_env$.root
    rf_run("rfs", "explain", explain_labels, env, rfs_explain_choices)
    rfs_explained_cache$env <- env
  }
  rfs_explained_cache$env
}
# nolint end

# A copy of the shared study, with the caches its explain left, removed when
# `.local_envir` ends.
rfs_explained_copy <- function(.local_envir = parent.frame()) {
  dest <- withr::local_tempdir("rf-study-copy-", .local_envir = .local_envir)
  root <- rfs_explained()$.root
  stopifnot(all(file.copy(list.files(root, all.files = TRUE, full.names = TRUE, no.. = TRUE), dest, recursive = TRUE)))
  normalizePath(dest)
}

test_that("rfs-explain explains the saved forest without refitting", {
  skip_on_cran()
  rf_skip_unless_stack(rf_template_packages("rfs", "explain"))
  env <- rfs_explained()

  expect_length(env$sel, 2L)
  expect_identical(env$sel, head(env$ranked, 2L))
  for (nm in c("rfs-vimp", "rfs-partial")) {
    expect_true(file.exists(file.path(env$CACHE_DIR, paste0(nm, ".rds"))), info = nm)
  }
  for (p in list(ggRandomForests::gg_vimp(env$vi), env$pd)) {
    expect_s3_class(ggplot2::ggplot_build(plot(p)), "ggplot_built")
  }
})

test_that("rfs-explain's partial figure, drawn without bands, tells its horizons apart by line type", {
  skip_on_cran()
  rf_skip_unless_stack(rf_template_packages("rfs", "explain"))
  env <- rfs_explained()
  expect_identical(env$BANDS_B, 0)
  panels <- if (inherits(env$.fig, "patchwork")) lapply(seq_along(env$.fig), function(i) env$.fig[[i]]) else list(env$.fig)
  timed <- Filter(function(p) ".time_factor" %in% names(p$data), panels)
  expect_gt(length(timed), 0L)
  for (p in timed) {
    expect_length(unique(ggplot2::ggplot_build(p)$data[[1]]$linetype), length(env$TIMES))
    expect_identical(nrow(ggplot2::get_guide_data(p, "linetype")), length(env$TIMES))
  }
})

test_that("rfs-explain stops when no fit has run in its set", {
  rf_skip_unless_stack(rf_template_packages("rfs", "explain"))
  env <- new.env(parent = globalenv())
  env$.root <- rf_study()
  expect_error(rf_run("rfs", "explain", c("set", "edit-study-choices", "forest"), env),
               "Render the rfs-fit job in this set first")
})

test_that("a changed TOP_K makes only the partial caches stale", {
  skip_on_cran()
  rf_skip_unless_stack(rf_template_packages("rfs", "explain"))
  # The copy carries the caches an explain at TOP_K = 2 left.
  root <- rfs_explained_copy()
  choices <- rfs_explain_choices

  choices$TOP_K <- 3
  again <- new.env(parent = globalenv())
  again$.root <- root
  rf_run("rfs", "explain", c("set", "edit-study-choices", "forest", "fig-importance", "tbl-importance", "select"),
         again, choices)
  # "only" is the claim under test: the error must name rfs-partial, the
  # cache the dependence chunk hits first, not merely be A stale-cache error,
  # which any cache going stale for any reason would also satisfy.
  expect_error(rf_run("rfs", "explain", dependence_labels, again),
               regexp = "rfs-partial", class = "hvtiRutilities_stale_cache")

  again$REFIT <- TRUE
  rf_run("rfs", "explain", dependence_labels, again)
  # again$sel is unchanged since the earlier `select` chunk (the `dependence`
  # chunk never touches it), so asserting on it would be tautological. The
  # recomputed partial (a gg_partial_rfsrc list of $continuous/$categorical
  # frames, one row per variable/level) is what REFIT actually produces.
  pd_vars <- unique(c(as.character(again$pd$continuous$name), as.character(again$pd$categorical$name)))
  expect_length(pd_vars, 3L)
})

test_that("PARTIAL_VARS names the dependence variables explicitly", {
  skip_on_cran()
  rf_skip_unless_stack(rf_template_packages("rfs", "explain"))
  # The shared study's importance cache is reused; its partials,
  # computed for the TOP_K choice, go, so these are computed for PARTIAL_VARS.
  root <- rfs_explained_copy()
  unlink(list.files(root, "^rfs-partial", recursive = TRUE, full.names = TRUE))
  env <- new.env(parent = globalenv())
  env$.root <- root
  # Not the two TOP_K picks (karno, celltype), so the choice is visibly the
  # setting's; one is categorical, whose partial is cheap beside a continuous one.
  chosen <- c("age", "celltype")
  rf_run("rfs", "explain", explain_labels, env,
         list(PARTIAL_VARS = chosen, TIMES = c(30, 90), SEED = 1))

  expect_identical(env$sel, chosen)
  pd_vars <- unique(c(as.character(env$pd$continuous$name), as.character(env$pd$categorical$name)))
  expect_setequal(pd_vars, chosen)
})

# The veteran cohort has 128 deaths, so SUBRATIO = 0.5 puts 64 events in a subsample, under the
# floor of 100, and bands-plan warns. The first test below asserts the warning once; the rest muffle
# it by its message, so any other warning still reaches the summary.
# nolint start: object_usage_linter.
rf_run_bands <- function(...) {
  withCallingHandlers(
    rf_run(...),
    warning = function(w) {
      if (grepl("under the 100 the bands need", conditionMessage(w), fixed = TRUE)) invokeRestart("muffleWarning")
    }
  )
}
# nolint end

band_labels <- c("bands-plan", "importance-intervals", "dependence-partial-bands")

# The band caches are the dearest thing the band tests make, and three of them start from the same ones, computed at
# BANDS_B = 3 and SUBRATIO = 0.5 beside the shared explain. They are computed once, on the first test that asks, and
# each of those tests works on a copy of the study that holds them, so a test that changes a cache leaves the others'.
# nolint start: object_usage_linter.
rfs_banded_cache <- new.env()
rfs_banded_copy <- function(.local_envir = parent.frame()) {
  if (is.null(rfs_banded_cache$root)) {
    withr::local_options(hvtiRtemplates.allow_interactive_fit = TRUE)
    root <- rfs_explained_copy(.local_envir = testthat::teardown_env())
    env <- new.env(parent = globalenv())
    env$.root <- root
    rf_run_bands("rfs", "explain", c(explain_labels, band_labels), env,
                 c(rfs_explain_choices, list(BANDS_B = 3, SUBRATIO = 0.5)))
    rfs_banded_cache$root <- root
  }
  dest <- withr::local_tempdir("rf-study-copy-", .local_envir = .local_envir)
  from <- list.files(rfs_banded_cache$root, all.files = TRUE, full.names = TRUE, no.. = TRUE)
  stopifnot(all(file.copy(from, dest, recursive = TRUE, copy.date = TRUE)))
  normalizePath(dest)
}
# nolint end

test_that("each family's SUBRATIO comment names only its own floor", {
  files <- template_list()$file
  text <- function(name) paste(readLines(files[basename(files) == paste0(name, ".qmd")], warn = FALSE), collapse = "\n")
  # rfr has no floor, so nothing there warns; rfs and rfc each name their own.
  expect_false(grepl("unless the check\n# below warns", text("rfr-explain"), fixed = TRUE))
  expect_false(grepl("(rfc)", text("rfs-explain"), fixed = TRUE))
  expect_false(grepl("(rfs)", text("rfs-explain"), fixed = TRUE))
})

test_that("the importance intervals cache the subsample VIMP matrix and take the SE about the plotted estimate", {
  files <- template_list()$file
  for (name in c("rfs-explain", "rfc-explain", "rfr-explain")) {
    text <- paste(readLines(files[basename(files) == paste0(name, ".qmd")], warn = FALSE), collapse = "\n")
    expect_false(grepl("se.jk.Z|extract.subsample", text), info = name)
    expect_true(grepl("hvtiRtemplates:::.band_vimp_star(subsample(", text, fixed = TRUE), info = name)
    expect_true(grepl("hvtiRtemplates:::.band_vimp_se(.vi_est, vi_star, .subratio)", text, fixed = TRUE), info = name)
  }
})

test_that("the explain templates call their importance VIMP (anti-split), never permutation importance", {
  # vimp() and subsample() are both called with importance = "anti", randomForestSRC's anti-split
  # (noising-up) VIMP, so a caption or a comment saying permutation describes another quantity.
  files <- template_list()$file
  for (name in c("rfs-explain", "rfc-explain", "rfr-explain")) {
    lines <- readLines(files[basename(files) == paste0(name, ".qmd")], warn = FALSE)
    expect_false(any(grepl("ermutation", lines)), info = name)
    caps <- paste(lines, collapse = "\n")
    expect_true(grepl("#| fig-cap: \"VIMP (anti-split importance)", caps, fixed = TRUE), info = name)
    expect_true(grepl("#| tbl-cap: \"VIMP (anti-split importance) and minimal depth", caps, fixed = TRUE), info = name)
    expect_true(grepl(".cap <- sprintf(paste(\"VIMP (anti-split importance) of each predictor", caps, fixed = TRUE),
                info = name)
  }
})

test_that("with BANDS_B at its default the explain writes no band cache and draws no band", {
  skip_on_cran()
  rf_skip_unless_stack(rf_template_packages("rfs", "explain"))
  env <- rfs_explained()
  expect_identical(env$BANDS_B, 0)
  rf_run("rfs", "explain", band_labels, env)
  expect_length(list.files(env$CACHE_DIR, "band|subsample"), 0L)
  expect_length(list.files(env$.root, "partial-bands|importance-intervals", recursive = TRUE), 0L)
})

test_that("with BANDS_B at its default bands-plan writes nothing, not even the section heading", {
  skip_on_cran()
  rf_skip_unless_stack(rf_template_packages("rfs", "explain"))
  env <- rfs_explained()
  expect_identical(utils::capture.output(rf_run("rfs", "explain", "bands-plan", env)), character())
})

test_that("the confidence-band heading is written only from inside the bands-plan chunk", {
  # Source-level: the heading must never be static markdown, or it renders even when BANDS_B is 0.
  files <- template_list()$file
  for (name in c("rfs-explain", "rfc-explain", "rfr-explain")) {
    f <- files[basename(files) == paste0(name, ".qmd")]
    expect_length(f, 1L)
    lines <- readLines(f, warn = FALSE)
    in_chunk <- FALSE
    label <- NA_character_
    outside <- integer()
    inside_labels <- character()
    for (i in seq_along(lines)) {
      line <- lines[i]
      if (!in_chunk && grepl("^```\\{", line)) {
        in_chunk <- TRUE
        label <- NA_character_
      } else if (in_chunk && grepl("^```\\s*$", line)) {
        in_chunk <- FALSE
      } else if (in_chunk && grepl("^#\\|\\s*label:", line)) {
        label <- sub("^#\\|\\s*label:\\s*", "", line)
      } else if (in_chunk && grepl("## Confidence bands", line, fixed = TRUE)) {
        inside_labels <- c(inside_labels, label)
      } else if (!in_chunk && grepl("^## Confidence bands", line)) {
        outside <- c(outside, i)
      }
    }
    expect_length(outside, 0L)
    expect_true("bands-plan" %in% inside_labels, info = name)
  }
})

test_that("every band chunk is left out of the report, source and all, when BANDS_B is 0", {
  # code-fold: true prints a folded Code block for every chunk that is included, even one that
  # writes nothing, so the three band chunks must carry the include option themselves.
  files <- template_list()$file
  for (name in c("rfs-explain", "rfc-explain", "rfr-explain")) {
    f <- files[basename(files) == paste0(name, ".qmd")]
    lines <- readLines(f, warn = FALSE)
    for (label in band_labels) {
      at <- which(lines == paste0("#| label: ", label))
      expect_length(at, 1L)
      # The chunk's option lines, up to its first line of code.
      opts <- lines[at:(at + which(!startsWith(lines[at:length(lines)], "#|"))[1L] - 2L)]
      expect_true("#| include: !expr 'BANDS_B > 0'" %in% opts, info = paste(name, label))
    }
  }
})

# The interval figure's points are the importance figure's own estimate, so the two cannot disagree
# in sign or order. The chunk is run again on the same job: its subsample cache loads.
# nolint start: object_usage_linter.
expect_intervals_on_importance <- function(prefix, env) {
  local_child_chunks()
  rf_run(prefix, "explain", "importance-intervals", env)
  imp <- env$vi$importance
  if (is.matrix(imp)) imp <- imp[, "all"]
  d <- env$.fig$data
  expect_equal(d$vimp[match(names(imp), d$vars)], unname(imp), info = prefix)
  # What is cached is the matrix of subsample VIMPs, not the subsample() object with its forest, and
  # the bars are the estimate +/- 1.96 SE taken about that estimate.
  expect_true(is.matrix(env$vi_star), info = prefix)
  se <- hvtiRtemplates:::.band_se(imp, env$vi_star[names(imp), , drop = FALSE], env$.subratio)
  expect_equal(d$upper - d$vimp, stats::qnorm(0.975) * unname(se[as.character(d$vars)]), info = prefix)
}
# nolint end

test_that("rfs-explain draws the importance intervals and the partial bands from cached subsamples", {
  skip_on_cran()
  rf_skip_unless_stack(c(rf_template_packages("rfs", "explain"), "patchwork"))
  withr::local_options(hvtiRtemplates.allow_interactive_fit = TRUE)
  env <- new.env(parent = globalenv())
  env$.root <- rfs_banded_copy()
  # The copy holds the band figures the shared fixture drew. They go, and the caches stay, so the checks below
  # see figures this run drew from the cached subsamples.
  drawn <- list.files(env$.root, "rfs-explain-(importance-intervals|dependence-partial-bands-page-01)",
                      recursive = TRUE, full.names = TRUE)
  expect_gt(length(drawn), 0L)
  unlink(drawn)
  choices <- c(rfs_explain_choices, list(BANDS_B = 3, SUBRATIO = 0.5))
  expect_warning(rf_run("rfs", "explain", c(explain_labels, band_labels), env, choices), "SUBRATIO")
  for (nm in c("rfs-vimp-subsample", "rfs-band-rows", paste0("rfs-partial-band-", env$sel))) {
    expect_true(file.exists(file.path(env$CACHE_DIR, paste0(nm, ".rds"))), info = nm)
  }
  expect_identical(dim(env$bands[[1]]$star)[2], 3L)
  expect_intervals_on_importance("rfs", env)
  expect_gt(length(list.files(env$.root, "rfs-explain-importance-intervals", recursive = TRUE)), 0L)
  expect_gt(length(list.files(env$.root, "rfs-explain-dependence-partial-bands-page-01", recursive = TRUE)), 0L)
})

test_that("a bigger TOP_K computes bands only for the new variables", {
  skip_on_cran()
  rf_skip_unless_stack(c(rf_template_packages("rfs", "explain"), "patchwork"))
  withr::local_options(hvtiRtemplates.allow_interactive_fit = TRUE)
  root <- rfs_banded_copy()
  env <- new.env(parent = globalenv())
  env$.root <- root
  choices <- c(rfs_explain_choices, list(BANDS_B = 3, SUBRATIO = 0.5))
  rf_run_bands("rfs", "explain", c(explain_labels, band_labels), env, choices)
  first <- file.path(env$CACHE_DIR, paste0("rfs-partial-band-", env$sel, ".rds"))
  before <- tools::md5sum(first)
  # A bigger TOP_K makes the full forest's partial stale, so REFIT is set, as a study
  # author would set it. REFIT recomputes only stale caches: the two bands already cached
  # are current, and must be left byte for byte as they were.
  again <- new.env(parent = globalenv())
  again$.root <- root
  pooled <- NULL
  # Taken before the mock is installed: hvtiRtemplates:::.band_pool, looked up inside the
  # mock, is the mock, and the call recurses until the stack overflows.
  real_pool <- hvtiRtemplates:::.band_pool
  trace_pool <- function(vars, grids, progress = NULL) {
    pooled <<- vars
    real_pool(vars, grids, progress)
  }
  local_mocked_bindings(.band_pool = trace_pool, .package = "hvtiRtemplates")
  rf_run_bands("rfs", "explain", c(explain_labels, band_labels), again, modifyList(choices, list(TOP_K = 3, REFIT = TRUE)))
  expect_identical(pooled, again$sel[3])
  expect_identical(tools::md5sum(first), before)
  expect_true(file.exists(file.path(again$CACHE_DIR, paste0("rfs-partial-band-", again$sel[3], ".rds"))))
})

test_that("BAND_STYLE and BAND_AT only redraw", {
  skip_on_cran()
  rf_skip_unless_stack(c(rf_template_packages("rfs", "explain"), "patchwork"))
  withr::local_options(hvtiRtemplates.allow_interactive_fit = TRUE)
  root <- rfs_banded_copy()
  choices <- c(rfs_explain_choices, list(BANDS_B = 3, SUBRATIO = 0.5))
  env <- new.env(parent = globalenv())
  env$.root <- root
  rf_run_bands("rfs", "explain", c(explain_labels, band_labels), env, choices)
  caches <- list.files(env$CACHE_DIR, "band|subsample", full.names = TRUE)
  before <- tools::md5sum(caches)
  cont <- env$sel[vapply(env$sel, function(v) hvtiRtemplates:::.band_grid(env$pd, v)$type == "continuous", TRUE)][1]
  at <- stats::setNames(list(stats::median(env$bands[[cont]]$x)), cont)
  again <- new.env(parent = globalenv())
  again$.root <- root
  rf_run_bands("rfs", "explain", c(explain_labels, band_labels), again,
               c(choices, list(BAND_STYLE = "bars", BAND_AT = at)))
  expect_identical(tools::md5sum(caches), before)
})

test_that("an uncached band is refused at the console and names submit_job()", {
  skip_on_cran()
  rf_skip_unless_stack(c(rf_template_packages("rfs", "explain"), "patchwork"))
  withr::local_options(rlang_interactive = TRUE, hvtiRtemplates.allow_interactive_fit = NULL)
  withr::local_envvar(HVTI_ALLOW_LONG_FIT = NA)
  env <- new.env(parent = globalenv())
  env$.root <- rfs_explained_copy()
  choices <- c(rfs_explain_choices, list(BANDS_B = 3, SUBRATIO = 0.5))
  expect_error(rf_run_bands("rfs", "explain", c(explain_labels, band_labels), env, choices), "run_job(", fixed = TRUE)
})

# Classification data for rfc: two iris species, so the outcome is binary as
# most clinical classification outcomes are.
rfc_data <- function() {
  d <- datasets::iris[datasets::iris$Species != "setosa", ]
  d$Species <- as.character(d$Species)   # the fit must make it a factor itself
  d
}
rfc_choices <- list(RESPONSE = "species",
                    PREDICTORS = c("sepal.length", "sepal.width", "petal.length", "petal.width"),
                    ROC_CLASS = "virginica", NTREE = 50, SEED = 1)

test_that("rfc-fit stops on a predictor with no values before counting the classes, without warnings", {
  rf_skip_unless_stack(rf_template_packages("rfc", "fit"))
  d <- rfc_data()
  d$Sepal.Width <- NA_real_
  # Under na.omit the empty column dropped every patient, so the classes were counted on none: -Inf warnings, then
  # this stop only in the next chunk.
  expect_error(expect_no_warning(rf_run("rfc", "fit", c("set", "edit-study-choices", "tbl-data"), rf_env(d),
                                        utils::modifyList(rfc_choices, list(NA_ACTION = "na.omit")))),
               "^PREDICTORS names a column with no values: sepal[.]width[.]")
})

# 50 versicolor to 15 virginica: 3.3 to 1, past the default IMBALANCE_RATIO of 3.
rfc_imbalanced_data <- function() {
  d <- rfc_data()
  d[c(which(d$Species == "versicolor"), which(d$Species == "virginica")[1:15]), ]
}

test_that("no explain template grows a forest on the full cohort", {
  # The design's central promise: an explanation describes the forest the fit
  # job saved. A refit here, however helpful it looks when the handoff is
  # missing, would explain a different forest in a report that says otherwise.
  #
  # A plain \brfsrc\( misses several forest-growing entry points a study
  # author could reach for just as easily: rfsrc.fast() (the one someone
  # would use on a slow study), imbalanced(), sidClustering() and
  # tune.rfsrc(), which all grow forests internally, plus a call written as
  # `rfsrc (x, y)` with a stray space or wrapped in do.call("rfsrc", ...).
  # \\s* before the paren covers the spaced form; the do.call alternative
  # covers the string-dispatched one.
  grow_fns <- c("rfsrc", "rfsrc\\.fast", "imbalanced", "sidClustering", "tune\\.rfsrc")
  direct <- paste0("\\b(", paste(grow_fns, collapse = "|"), ")\\s*\\(")
  via_do_call <- paste0("do\\.call\\(\\s*[\"'](", paste(grow_fns, collapse = "|"), ")[\"']")
  grows_forest <- paste0(direct, "|", via_do_call)

  templates <- grep("-explain[.]qmd$", template_list()$file, value = TRUE)
  # A found-nothing loop makes zero assertions, which testthat reports as an
  # empty test (a silent SKIP) rather than a failure. This keeps the test
  # from going vacuous if the explain templates are ever renamed or moved.
  expect_true(length(templates) > 0)
  for (f in templates) {
    code <- sub("#.*$", "", readLines(f, warn = FALSE))
    expect_false(any(grepl(grows_forest, code)), info = basename(f))
  }
  # The one place a forest is grown for an explain is a subsample refit.
  expect_match(paste(deparse(body(hvtiRtemplates:::.band_refit)), collapse = "\n"), "randomForestSRC::rfsrc", fixed = TRUE)
})

# The argument names of every rfsrc() call in a template's R chunks. Parsed
# rather than grepped: subsample(bootstrap = TRUE), rfs-fit's double bootstrap
# for the learning curve, is not the forest's own `bootstrap =`.
rfsrc_arg_names <- function(file) {
  src <- readLines(file, warn = FALSE)
  starts <- grep("^```\\{r", src)
  fences <- which(src == "```")
  code <- unlist(lapply(starts, function(a) src[(a + 1L):(fences[fences > a][1L] - 1L)]))
  found <- list()
  walk <- function(e) {
    if (!is.call(e)) return(invisible())
    if (identical(e[[1L]], as.name("rfsrc"))) found[[length(found) + 1L]] <<- names(as.list(e))[-1L]
    for (i in seq_along(e)[-1L]) walk(e[[i]])
  }
  for (e in parse(text = code, keep.source = FALSE)) walk(e)
  found
}

# Regression data for rfr: airquality's Ozone against the other columns, with
# the rows missing an outcome dropped -- na.impute below covers the predictors.
rfr_data <- function() datasets::airquality[!is.na(datasets::airquality$Ozone), ]
rfr_choices <- list(RESPONSE = "ozone", PREDICTORS = c("solar.r", "wind", "temp", "month", "day"),
                    NTREE = 50, SEED = 1, NA_ACTION = "na.impute")

test_that("rfr-fit refuses a non-numeric outcome", {
  rf_skip_unless_stack(rf_template_packages("rfr", "fit"))
  d <- rfr_data()
  d$Ozone <- factor(d$Ozone)
  env <- rf_env(d)
  expect_error(rf_run("rfr", "fit", c("set", "edit-study-choices", "tbl-data"), env, rfr_choices), "must be numeric")
})

# ---- The data contract: read_job_data(), WHERE, ID and KEY ---------------------

rf_prefixes <- c("rfs", "rfc", "rfr")

# ---- #203: no saved forest carries a patient identifier ------------------------

test_that("the fit and explain jobs keyed on MRN save no MRN in any file", {
  skip_on_cran()
  data <- rf_mrn_data(n = 60L)   # 60 patients search as surely as 120, in half the time
  for (prefix in rf_prefixes) {
    rf_skip_unless_stack(rf_template_packages(prefix, "explain"))
    fit <- rf_fit_in(prefix, data, globalenv())
    # The ID fell back to MRN, and the job read it.
    expect_identical(attr(fit$job_data$record, "selection")$id, "mrn", info = prefix)
    expect_true("mrn" %in% names(fit$job_data$data), info = prefix)
    expect_setequal(list.files(fit$dir), paste0(prefix, c(".rds", "-forest.rds", "-forest.provenance.json")))
    expect_identical(rf_files_holding(fit$dir, data$MRN), character(), info = prefix)
    # The explain job's caches sit beside the forest and are searched with it.
    caches <- rf_explain_in(prefix, fit$root, globalenv())
    expect_true(all(paste0(prefix, c("-vimp.rds", "-partial.rds")) %in% caches), info = prefix)
    expect_identical(rf_files_holding(fit$dir, data$MRN), character(), info = prefix)
    # The search finds what is there: every MRN in the data as the job read it.
    read <- serialize(fit$job_data$data, NULL)
    expect_true(all(vapply(data$MRN, function(v) rf_bytes_hold(read, v), logical(1L))), info = prefix)
    # And the one-scan search the file checks use finds them too.
    expect_true(rf_bytes_hold_any(read, data$MRN), info = prefix)
  }
})

test_that("the fit and explain jobs save no MRN when their chunks run outside the global environment", {
  skip_on_cran()
  data <- rf_mrn_data(n = 60L)
  for (prefix in rf_prefixes) {
    rf_skip_unless_stack(rf_template_packages(prefix, "explain"))
    # A chunk environment that is not the global one is serialized in full,
    # `job_data` and its MRN column included, by anything saved that refers to
    # it: a formula, a function, a captured call.
    fit <- rf_fit_in(prefix, data, new.env(parent = globalenv()))
    expect_true("mrn" %in% names(fit$job_data$data), info = prefix)
    expect_identical(rf_files_holding(fit$dir, data$MRN), character(), info = prefix)
    caches <- rf_explain_in(prefix, fit$root, new.env(parent = globalenv()))
    expect_length(grep("[.]rds$", caches), 2L)
    expect_identical(rf_files_holding(fit$dir, data$MRN), character(), info = prefix)
  }
})

# ---- #167: the marginal plot --------------------------------------------------

# The panels of a patchwork, in order.
rf_panels <- function(fig) lapply(seq_len(length(fig$patches$plots) + 1L), function(i) fig[[i]])

# The warnings drawing `fig` raises. rf_run() muffles the drawing notices of a
# figure chunk, because small cohorts raise them honestly; a figure that raises
# them on a cohort this size is drawn wrongly, so the drawing is repeated here
# with nothing muffled.
rf_draw_warnings <- function(fig) {
  # Drawing needs a device; with none open ggplotGrob() opens a pdf one and
  # leaves it, which a later test that checks for no open device then sees.
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off(), add = TRUE)
  msgs <- character()
  for (p in rf_panels(fig)) {
    withCallingHandlers(
      suppressMessages(ggplot2::ggplotGrob(p)),
      warning = function(w) {
        msgs <<- c(msgs, conditionMessage(w))
        invokeRestart("muffleWarning")
      }
    )
  }
  msgs
}

test_that("rfc-explain draws a marginal plot for a 0/1 outcome (#167)", {
  skip_on_cran()
  rf_skip_unless_stack(rf_template_packages("rfc", "explain"))
  fit_env <- rf_fit_first("rfc", rf_mrn_data(), rf_mrn_choices("rfc"))
  env <- new.env(parent = globalenv())
  env$.root <- fit_env$.root
  # age is continuous and grp a factor, so both kinds of panel are drawn.
  rf_run("rfc", "explain", c("set", "edit-study-choices", "forest", "fig-importance", "tbl-importance", "select",
                             "dependence-marginal"), env, list(PARTIAL_VARS = c("age", "grp"), SEED = 1))
  # gg_variable() turns a 0/1 outcome into TRUE/FALSE with as.logical(), which
  # reads the factor's "0" and "1" as missing, and ggplot2 then removes every point.
  expect_identical(rf_draw_warnings(env$.fig), character())
})

test_that("rfs-explain draws no smooth through a predictor with few values (#167)", {
  skip_on_cran()
  rf_skip_unless_stack(rf_template_packages("rfs", "explain"))
  env <- new.env(parent = globalenv())
  env$.root <- rfs_explained_copy()
  # celltype has four values, and loess cannot fit a smooth through four.
  rf_run("rfs", "explain", c("set", "edit-study-choices", "forest", "fig-importance", "tbl-importance", "select",
                             "dependence-marginal"), env, list(PARTIAL_VARS = c("celltype", "age"), TIMES = c(30, 90), SEED = 1))
  expect_identical(rf_draw_warnings(env$.fig), character())
  has_smooth <- function(p) any(vapply(p$layers, function(l) inherits(l$geom, "GeomSmooth"), logical(1L)))
  smooths <- vapply(rf_panels(env$.fig), has_smooth, logical(1L))
  expect_identical(smooths, c(FALSE, TRUE))   # celltype has no smooth, age keeps its own
  # The smooth is black and the points take the role colors: no default blue to read as censored.
  age <- ggplot2::ggplot_build(rf_panels(env$.fig)[[2L]])
  geoms <- vapply(age$plot$layers, function(l) class(l$geom)[[1L]], "")
  expect_identical(unique(age$data[[match("GeomSmooth", geoms)]]$colour), "black")
  roles <- hvtiPlotR::hv_role_palette(c("TRUE", "FALSE"), event = "TRUE", censored = "FALSE")
  expect_setequal(unique(age$data[[match("GeomPoint", geoms)]]$colour), unname(roles))
})

test_that("rfc-explain and rfr-explain draw the bands too", {
  skip_on_cran()
  withr::local_options(hvtiRtemplates.allow_interactive_fit = TRUE)
  cases <- list(rfc = list(data = rfc_data(), choices = rfc_choices),
                rfr = list(data = rfr_data(), choices = rfr_choices))
  for (prefix in names(cases)) {
    rf_skip_unless_stack(c(rf_template_packages(prefix, "explain"), "patchwork"))
    fit_env <- rf_fit_first(prefix, cases[[prefix]]$data, cases[[prefix]]$choices)
    env <- new.env(parent = globalenv())
    env$.root <- fit_env$.root
    rf_run_bands(prefix, "explain", c(explain_labels, band_labels), env,
                 list(TOP_K = 2, SEED = 1, BANDS_B = 3, SUBRATIO = 0.5))
    for (nm in c(paste0(prefix, "-vimp-subsample"), paste0(prefix, "-partial-band-", env$sel))) {
      expect_true(file.exists(file.path(env$CACHE_DIR, paste0(nm, ".rds"))), info = nm)
    }
    expect_intervals_on_importance(prefix, env)
    expect_gt(length(list.files(env$.root, paste0(prefix, "-explain-dependence-partial-bands-page-01"),
                                recursive = TRUE)), 0L)
  }
})

test_that("no explain template names a band cache with the raw predictor name", {
  # A predictor such as `a/b` is no file stem; .band_cache_name() encodes it, in the check, guard and write alike.
  files <- template_list()$file
  for (prefix in c("rfs", "rfc", "rfr")) {
    text <- readLines(files[basename(files) == paste0(prefix, "-explain.qmd")], warn = FALSE)
    expect_false(any(grepl(paste0("\"", prefix, "-partial-band-\""), text, fixed = TRUE)), info = prefix)
    expect_length(grep(paste0(".band_cache_name(\"", prefix, "\""), text, fixed = TRUE), 3L)
  }
})

# The tests above are cheap and run everywhere, CRAN included. The rest of this file is among the slowest in a
# CRAN-mode check, so it runs only with NOT_CRAN=true, as on CI and in devtools::test(), to keep
# R CMD check --as-cran under CRAN's 10-minute budget.
testthat::skip_on_cran()

test_that("rfs-fit grows a survival forest and saves the handoff", {
  rf_skip_unless_stack(rf_template_packages("rfs", "fit"))
  env <- rf_env(rfs_data())
  rf_run("rfs", "fit", c("set", "edit-study-choices", "tbl-data", "fit", "fig-diagnostics-error", "fig-diagnostics-survival",
                         "fig-diagnostics-brier", "tbl-brier-skill", "save"), env, rfs_choices)
  # The baseline is randomForestSRC's own Kaplan-Meier null, reached through its public function.
  null <- randomForestSRC:::.get.survival.performance(env$forest, metrics = "brier", brier.null = TRUE)$brier$null
  expect_equal(env$.brier_ref$crps.std, null$crps.std, tolerance = 1e-6)
  expect_true(env$.brier$crps.std < env$.brier_ref$crps.std)
  # Harrell's C agrees with survival's own, which breaks ties its own way, to within 0.005.
  y <- env$forest$yvar
  ref <- survival::concordance(survival::Surv(y[, 1], y[, 2]) ~ env$forest$predicted.oob, reverse = TRUE)$concordance
  expect_equal(env$.cindex, ref, tolerance = 0.005)

  expect_s3_class(env$forest, "rfsrc")
  expect_identical(env$forest$family, "surv")
  handoff <- file.path(env$CACHE_DIR, "rfs.rds")
  expect_true(file.exists(handoff))
  expect_true(file.exists(file.path(env$CACHE_DIR, "rfs-forest.rds")))
  # The handoff is the bare forest, not cache_fit()'s keyed record.
  expect_s3_class(readRDS(handoff), "rfsrc")
  for (p in list(env$err, env$surv, env$brier)) {
    expect_s3_class(ggplot2::ggplot_build(plot(p)), "ggplot_built")
  }
})

test_that("rfs-fit draws the learning curve from cached subsamples", {
  rf_skip_unless_stack(rf_template_packages("rfs", "fit"))
  env <- rf_env(rfs_data())
  # veteran has 128 deaths in 137 patients; small refits keep this quick.
  choices <- utils::modifyList(rfs_choices, list(LEARNING_FRACTIONS = c(0.25, 0.5), LEARNING_B = 3, LEARNING_NTREE = 25))
  rf_run("rfs", "fit", c("set", "edit-study-choices", "tbl-data", "fit", "learning", "tbl-learning", "learning-verdict",
                         "fig-learning-stability", "fig-learning-error"), env, choices)

  expect_s3_class(env$learning, "gg_learning")
  expect_true(file.exists(file.path(env$CACHE_DIR, "rfs-learning.rds")))
  st <- attr(env$learning, "stability")
  # Two fractions and the whole-cohort bootstrap, three refits each.
  expect_equal(st$fraction, c(0.25, 0.5, 1))
  expect_equal(st$B, rep(3L, 3))
  expect_equal(st$events[3], sum(env$forest$yvar[[env$EVENT]] == 1))
  expect_true(all(is.finite(env$learning$error)))
  # learning_subsample() recorded the stratified draw.
  expect_equal(st$counts, c("exact", "exact", "expected"))
  expect_equal(attr(env$learning, "provenance")$top_k, 5L)
  # The bootstrap draws with replacement, so the table calls its deaths expected; the subsamples' are exact.
  expect_equal(grepl("(expected)", env$.lt_deaths, fixed = TRUE), c(FALSE, FALSE, TRUE))
  for (panel in c("stability", "error")) {
    expect_s3_class(ggplot2::ggplot_build(plot(env$learning, panel = panel)), "ggplot_built")
  }

  # REFIT = TRUE with a current cache loads it, so a Render-button run is not refused when no refit would run.
  withr::local_envvar(HVTI_ALLOW_LONG_FIT = "false", RSTUDIO = "1", RSTUDIO_TERM = NA, HVTI_JOB_MARKER = NA)
  withr::local_options(rlang_interactive = FALSE, hvtiRtemplates.allow_interactive_fit = NULL)
  before <- env$learning_fits
  env$REFIT <- TRUE
  expect_no_error(rf_run("rfs", "fit", "learning", env))
  expect_identical(env$learning_fits, before)
  # A changed call is a refit, and that is still refused outside run_job().
  env$LEARNING_B <- 2
  expect_error(rf_run("rfs", "fit", "learning", env), "run_job(", fixed = TRUE)
  expect_learning_presentation(env, filled = FALSE, boot = TRUE)   # veteran is complete
})

test_that("rfs-fit's top-k agreement leaves a predictor out, so it can see a ranking move", {
  rf_skip_unless_stack(rf_template_packages("rfs", "fit"))
  env <- rf_env(rfs_data())
  # Three predictors, as in the template's default.
  choices <- utils::modifyList(rfs_choices, list(PREDICTORS = c("trt", "karno", "age"), LEARNING_FRACTIONS = 0.5,
                                                 LEARNING_B = 3, LEARNING_NTREE = 25))
  rf_run("rfs", "fit", c("set", "edit-study-choices", "tbl-data", "fit", "learning"), env, choices)
  expect_identical(attr(env$learning, "provenance")$top_k, 2L)
  # Two completely reversed rankings: a top set of all three predictors would score a perfect Jaccard of 1.
  reversed <- list(c(trt = 3, karno = 2, age = 1), c(trt = 1, karno = 2, age = 3))
  stability <- getFromNamespace(".learning_stability", "ggRandomForests")
  expect_equal(stability(reversed, 3L)[["jaccard"]], 1)
  expect_lt(stability(reversed, env$.learning_k)[["jaccard"]], 1)

  # One predictor: no ranking to agree on, so Kendall tau has nothing to compare and the job says to read the error.
  env1 <- rf_env(rfs_data())
  choices1 <- utils::modifyList(choices, list(PREDICTORS = "karno"))
  # gg_learning() warns that top_k covers every predictor; the template has already said so and muffles it.
  expect_no_warning(rf_run("rfs", "fit", c("set", "edit-study-choices", "tbl-data", "fit", "learning"), env1, choices1))
  expect_identical(attr(env1$learning, "provenance")$top_k, 1L)
  expect_true(all(is.na(attr(env1$learning, "stability")$kendall)))
  expect_true(all(is.na(attr(env1$learning, "stability")$jaccard)))
  expect_match(paste(rf_chunk(readLines(template_path("rfs", "fit")), "learning"), collapse = "\n"), "Read the error curve only",
               fixed = TRUE)
})

test_that("rfs-fit refuses outcomes and duplicate names among predictors", {
  rf_skip_unless_stack(rf_template_packages("rfs", "fit"))
  for (outcome in c("time", "status")) {
    env <- rf_env(rfs_data())
    expect_error(
      rf_run("rfs", "fit", c("set", "edit-study-choices", "tbl-data"), env,
             utils::modifyList(rfs_choices, list(PREDICTORS = c(outcome, "age")))),
      "outcome.*PREDICTORS",
      info = outcome
    )
  }

  env <- rf_env(rfs_data())
  expect_error(
    rf_run("rfs", "fit", c("set", "edit-study-choices", "tbl-data"), env,
           utils::modifyList(rfs_choices, list(PREDICTORS = c("age", "age")))),
    "PREDICTORS.*more than once"
  )
})

test_that("rfs-fit sizes a leaf for 2 events, never below 15, and a number overrides it", {
  rf_skip_unless_stack(rf_template_packages("rfs", "fit"))
  d <- rfs_data()
  # Common events, as veteran has: 2 * n / events is about 2, so randomForestSRC's 15 stands.
  env <- rf_env(d)
  utils::capture.output(rf_run("rfs", "fit", c("set", "edit-study-choices", "tbl-data", "fit"), env, rfs_choices))
  expect_identical(as.integer(env$forest$nodesize), 15L)
  # Sparse events: 10 deaths in 137 patients wants ceiling(2 * 137 / 10) = 28.
  d$status[d$status == 1][-(1:10)] <- 0
  env <- rf_env(d)
  # 10 deaths for 6 predictors is under the events-per-feature floor, which warns.
  expect_warning(out <- utils::capture.output(rf_run("rfs", "fit", c("set", "edit-study-choices", "tbl-data", "fit"),
                                                     env, rfs_choices)),
                 "cohort has 10 event\\(s\\) for 6 feature\\(s\\)")
  expect_identical(as.integer(env$forest$nodesize), 28L)
  expect_true(any(grepl("137 patients, 10 events: nodesize 28 (2 events per leaf)", out, fixed = TRUE)))
  env <- rf_env(d)
  utils::capture.output(rf_run("rfs", "fit", c("set", "edit-study-choices", "tbl-data", "fit"), env,
                               utils::modifyList(rfs_choices, list(NODESIZE = 40, MIN_EVENTS_PER_FEATURE = 0))))
  expect_identical(as.integer(env$forest$nodesize), 40L)
})

test_that("TUNE_NODESIZE hands tune.nodesize() a 63.2% sample and a grid past 150 for sparse events", {
  rf_skip_unless_stack(rf_template_packages("rfs", "fit"))
  d <- rfs_data()
  # 3 deaths in 137 patients: 2 events per leaf is ceiling(2 * 137 / 3) = 92, so the grid runs to 180.
  d$status[d$status == 1][-(1:3)] <- 0
  env <- rf_env(d)
  seen <- new.env()
  # Found ahead of randomForestSRC's in the chunk environment, so the call's arguments are seen without a fit.
  env$tune.nodesize <- function(formula, data, ...) {
    seen$grid <- list(...)$nodesize.try
    seen$sampsize <- list(...)$sampsize
    list(nsize.opt = 30L, err = data.frame(nodesize = 30L, err = 0.3))
  }
  utils::capture.output(rf_run("rfs", "fit", c("set", "edit-study-choices", "tbl-data", "fit"), env,
                               utils::modifyList(rfs_choices, list(TUNE_NODESIZE = TRUE, MIN_EVENTS_PER_FEATURE = 0))))
  expect_identical(max(seen$grid), 180)
  expect_identical(seen$sampsize(1900), 0.632 * 1900)
  expect_identical(as.integer(env$forest$nodesize), 30L)
  # A search that found nothing stops rather than growing a forest at nodesize NA.
  env <- rf_env(d)
  env$tune.nodesize <- function(...) list(nsize.opt = NA_integer_, err = data.frame())
  expect_error(rf_run("rfs", "fit", c("set", "edit-study-choices", "tbl-data", "fit"), env,
                      utils::modifyList(rfs_choices, list(TUNE_NODESIZE = TRUE, MIN_EVENTS_PER_FEATURE = 0))),
               "found no leaf size")
})

test_that("PARTIAL_VARS refuses a variable the forest was not grown on", {
  rf_skip_unless_stack(rf_template_packages("rfs", "explain"))
  env <- new.env(parent = globalenv())
  env$.root <- rfs_explained_copy()
  expect_error(
    rf_run("rfs", "explain", c("set", "edit-study-choices", "forest", "fig-importance", "tbl-importance", "select"), env,
           list(PARTIAL_VARS = "not_a_variable", SEED = 1)),
    "not grown on"
  )
})

test_that("rfc-fit grows a classification forest from a character outcome", {
  rf_skip_unless_stack(rf_template_packages("rfc", "fit"))
  env <- rf_env(rfc_data())
  rf_run("rfc", "fit", c("set", "edit-study-choices", "tbl-data", "fit", "fig-diagnostics-error", "fig-diagnostics-roc",
                         "diagnostics-auc", "tbl-brier-skill", "save"), env, rfc_choices)
  expect_identical(env$forest$family, "class")
  # The baseline is the Brier score of the class shares, computed the long way.
  p <- matrix(env$.share, nrow(env$.obs), length(env$.share), byrow = TRUE)
  expect_equal(env$.brier_ref, mean(rowSums((p - env$.obs)^2)))
  expect_identical(rowSums(env$.obs), rep(1, nrow(env$.obs)))   # each patient in exactly one class
  expect_true(env$.brier < env$.brier_ref)
  expect_true(file.exists(file.path(env$CACHE_DIR, "rfc.rds")))
  expect_true(is.numeric(env$auc) && env$auc > 0.5)
  for (p in list(env$err, env$roc)) expect_s3_class(ggplot2::ggplot_build(plot(p)), "ggplot_built")
})

test_that("rfc-fit draws the learning curve against the smallest class", {
  rf_skip_unless_stack(rf_template_packages("rfc", "fit"))
  env <- rf_env(rfc_data())
  # 100 flowers, 50 of each species; small refits keep this quick.
  choices <- utils::modifyList(rfc_choices, list(LEARNING_FRACTIONS = c(0.25, 0.5), LEARNING_B = 3, LEARNING_NTREE = 25))
  rf_run("rfc", "fit", c("set", "edit-study-choices", "tbl-data", "fit", "learning", "tbl-learning", "learning-verdict",
                         "fig-learning-stability", "fig-learning-error"), env, choices)

  expect_s3_class(env$learning, "gg_learning")
  expect_true(file.exists(file.path(env$CACHE_DIR, "rfc-learning.rds")))
  st <- attr(env$learning, "stability")
  expect_equal(st$fraction, c(0.25, 0.5, 1))
  # The smallest class, stratified: the whole part of 50 times each fraction, and the cohort's 50 for the bootstrap.
  expect_equal(st$events, c(12L, 25L, 50L))
  expect_equal(st$counts, c("exact", "exact", "expected"))
  expect_equal(grepl("(expected)", env$.lt_count, fixed = TRUE), c(FALSE, FALSE, TRUE))
  expect_learning_presentation(env, filled = FALSE, boot = TRUE)   # na.omit: nothing imputed, so the bootstrap runs
  expect_identical(attr(env$learning, "provenance")$family, "class")
  # Four predictors: the top set leaves one out.
  expect_identical(attr(env$learning, "provenance")$top_k, 3L)
  expect_true(all(is.finite(env$learning$error)))
  for (panel in c("stability", "error")) {
    expect_s3_class(ggplot2::ggplot_build(plot(env$learning, panel = panel)), "ggplot_built")
  }
})

test_that("rfc-fit grows an imbalanced two-class outcome as RFQ, and its refits and explain follow", {
  rf_skip_unless_stack(c(rf_template_packages("rfc", "fit"), rf_template_packages("rfc", "explain")))
  env <- rf_env(rfc_imbalanced_data())
  choices <- utils::modifyList(rfc_choices, list(LEARNING_FRACTIONS = 0.5, LEARNING_B = 2, LEARNING_NTREE = 25))
  rf_run("rfc", "fit", c("set", "edit-study-choices", "tbl-data", "fit", "class-balance", "fig-diagnostics-error",
                         "learning", "tbl-learning", "fig-learning-error", "save"), env, choices)

  expect_true(env$.balance$rfq)
  expect_true(env$forest$forest$rfq)
  expect_identical(env$forest$forest$perf.type, "brier")
  expect_match(env$.error_cap, "normalized Brier score", fixed = TRUE)
  expect_match(env$.learning_caps$error, "normalized Brier score", fixed = TRUE)
  # subsample() refits with the forest's own settings, so the learning curve is RFQ too.
  expect_true(env$learning_fits[[1]]$rf$forest$rfq)
  # The last figure drawn, the learning error, names the score on its axis, not ggRandomForests' error rate.
  expect_identical(env$.fig$labels$y, "OOB normalized Brier score")

  explain <- new.env(parent = globalenv())
  explain$.root <- env$.root
  rf_run("rfc", "explain", explain_labels, explain, list(TOP_K = 2, SEED = 1))
  expect_identical(explain$vi$perf.type, "brier")
  expect_length(explain$sel, 2L)
})

test_that("rfc-fit counts the classes on the patients na.omit keeps", {
  rf_skip_unless_stack(rf_template_packages("rfc", "fit"))
  # 50 versicolor to 18 virginica is 2.8 to 1, under 3. Three virginica missing a predictor leave the
  # forest 50 to 15, 3.3 to 1, so na.omit's cohort is past the ratio although the read one is not.
  d <- rfc_data()
  d <- d[c(which(d$Species == "versicolor"), which(d$Species == "virginica")[1:18]), ]
  d$Sepal.Width[which(d$Species == "virginica")[1:3]] <- NA
  env <- rf_env(d)
  rf_run("rfc", "fit", c("set", "edit-study-choices", "tbl-data"), env, rfc_choices)
  expect_true(env$.balance$rfq)
  expect_equal(env$.balance$ratio, 50 / 15)
})

test_that("rfc-fit keeps a balanced outcome's forest, and its cache key, as before", {
  rf_skip_unless_stack(rf_template_packages("rfc", "fit"))
  env <- rf_env(rfc_data())
  rf_run("rfc", "fit", c("set", "edit-study-choices", "tbl-data", "fit", "class-balance"), env, rfc_choices)
  expect_false(env$.balance$rfq)
  expect_false(isTRUE(env$forest$forest$rfq))
  expect_identical(env$.balance$text, "")
  # The balanced branch is the call the template made before the switch existed, word for word.
  src <- paste(readLines(template_path("rfc", "fit"), warn = FALSE), collapse = "\n")
  expect_true(grepl(paste0("rfsrc(model, data = d, ntree = NTREE, na.action = NA_ACTION, importance = \"none\", ",
                           "block.size = 1, seed = -abs(SEED)),"), src, fixed = TRUE))
})

test_that("rfc-fit selects the named ROC class regardless of factor order", {
  rf_skip_unless_stack(rf_template_packages("rfc", "fit"))
  d <- rfc_data()
  d$Species <- factor(d$Species, levels = c("virginica", "versicolor"))
  choices <- utils::modifyList(rfc_choices, list(ROC_CLASS = "virginica"))
  env <- rf_env(d)
  rf_run("rfc", "fit", c("set", "edit-study-choices", "tbl-data", "fit", "fig-diagnostics-error", "fig-diagnostics-roc",
                         "diagnostics-auc"), env, choices)

  expected <- ggRandomForests::gg_roc(env$forest, which_outcome = 1L)
  expect_equal(as.data.frame(env$roc), as.data.frame(expected))
})

test_that("rfc-fit refuses an unknown ROC class", {
  rf_skip_unless_stack(rf_template_packages("rfc", "fit"))
  env <- rf_env(rfc_data())
  choices <- utils::modifyList(rfc_choices, list(ROC_CLASS = "not-a-species"))
  expect_error(
    rf_run("rfc", "fit", c("set", "edit-study-choices", "tbl-data"), env, choices),
    "ROC_CLASS.*not an observed level"
  )
})

test_that("rfc-fit refuses its untouched ROC class choice for a 0/1 outcome", {
  rf_skip_unless_stack(rf_template_packages("rfc", "fit"))
  d <- rfc_data()
  d$event <- as.integer(d$Species == "virginica")
  choices <- rfc_choices[names(rfc_choices) != "ROC_CLASS"]
  choices$RESPONSE <- "event"
  env <- rf_env(d)
  expect_error(
    rf_run("rfc", "fit", c("set", "edit-study-choices", "tbl-data"), env, choices),
    "ROC_CLASS"
  )
})

test_that("rfc-fit refuses its outcome and duplicate names among predictors", {
  rf_skip_unless_stack(rf_template_packages("rfc", "fit"))
  env <- rf_env(rfc_data())
  expect_error(
    rf_run("rfc", "fit", c("set", "edit-study-choices", "tbl-data"), env,
           utils::modifyList(rfc_choices, list(PREDICTORS = c("species", "sepal.length")))),
    "outcome.*PREDICTORS"
  )

  env <- rf_env(rfc_data())
  expect_error(
    rf_run("rfc", "fit", c("set", "edit-study-choices", "tbl-data"), env,
           utils::modifyList(rfc_choices, list(PREDICTORS = c("sepal.length", "sepal.length")))),
    "PREDICTORS.*more than once"
  )
})

test_that("rfc-explain ranks by overall importance, not per class", {
  rf_skip_unless_stack(rf_template_packages("rfc", "explain"))
  fit_env <- rf_fit_first("rfc", rfc_data(), rfc_choices)
  env <- new.env(parent = globalenv())
  env$.root <- fit_env$.root
  rf_run("rfc", "explain", explain_labels, env, list(TOP_K = 2, SEED = 1))
  expect_false(anyDuplicated(env$ranked) > 0)
  expect_length(env$sel, 2L)
  expect_s3_class(ggplot2::ggplot_build(plot(env$pd)), "ggplot_built")
})

test_that("every fit grows the forest subsample() needs: saved, by.root", {
  for (t in c("rfs", "rfc", "rfr")) {
    src <- paste(readLines(template_path(t, "fit"), warn = FALSE), collapse = "\n")
    expect_false(grepl("forest\\s*=\\s*FALSE", src), info = t)
    calls <- rfsrc_arg_names(template_path(t, "fit"))
    expect_true(length(calls) > 0, info = t)
    for (args in calls) expect_false("bootstrap" %in% args, info = t)
  }
})

test_that("rfr-fit grows a regression forest, imputing missing predictors", {
  rf_skip_unless_stack(rf_template_packages("rfr", "fit"))
  env <- rf_env(rfr_data())
  rf_run("rfr", "fit", c("set", "edit-study-choices", "tbl-data", "fit", "fig-diagnostics-error", "fig-diagnostics-predicted",
                         "tbl-variance-explained", "save"), env, rfr_choices)
  expect_identical(env$forest$family, "regr")
  # The table's R squared is the one randomForestSRC prints with the forest.
  printed <- grep("R squared:", utils::capture.output(print(env$forest)), value = TRUE)
  expect_equal(1 - env$.oob_mse / env$.var_y, as.numeric(sub(".*R squared:\\s*", "", printed)), tolerance = 1e-6)
  expect_identical(env$.oob_n, nrow(rfr_data()))   # 50 trees leave every patient out at least once
  expect_identical(env$forest$n, nrow(rfr_data()))   # na.impute kept every patient
  expect_true(file.exists(file.path(env$CACHE_DIR, "rfr.rds")))
  for (p in list(env$err, env$pred)) expect_s3_class(ggplot2::ggplot_build(plot(p)), "ggplot_built")
})

test_that("rfr-fit draws the learning curve against patients, filling missing predictors first", {
  rf_skip_unless_stack(rf_template_packages("rfr", "fit"))
  env <- rf_env(rfr_data())
  choices <- utils::modifyList(rfr_choices, list(LEARNING_FRACTIONS = c(0.25, 0.5), LEARNING_B = 3, LEARNING_NTREE = 25))
  rf_run("rfr", "fit", c("set", "edit-study-choices", "tbl-data", "fit", "learning", "tbl-learning", "learning-verdict",
                         "fig-learning-stability", "fig-learning-error"), env, choices)

  expect_s3_class(env$learning, "gg_learning")
  expect_true(file.exists(file.path(env$CACHE_DIR, "rfr-learning.rds")))
  st <- attr(env$learning, "stability")
  n <- nrow(rfr_data())   # na.impute keeps every patient
  # randomForestSRC crashes R double-bootstrapping a forest that imputed missing values; airquality's solar.r has
  # missing values. The template fills them once from the main forest, so the learning forests impute nothing and
  # the whole-cohort bootstrap runs.
  imp <- env$forest$imputed.indv
  expect_true(length(imp) > 0)
  expect_false(anyNA(env$.d_learn))
  expect_equal(env$.d_learn[imp, names(env$forest$imputed.data)], env$forest$imputed.data, ignore_attr = TRUE)
  expect_equal(env$.d_learn[-imp, ], env$d[-imp, ], ignore_attr = TRUE)   # only the rows with a gap change
  expect_learning_presentation(env, filled = TRUE, boot = TRUE)
  expect_equal(st$fraction, c(0.25, 0.5, 1))
  expect_equal(st$events, c(as.integer(n * 0.25), as.integer(n * 0.5), n))
  expect_equal(st$n, st$events)
  expect_equal(st$counts, c("exact", "exact", "expected"))
  expect_identical(attr(env$learning, "provenance")$family, "regr")
  expect_identical(attr(env$learning, "provenance")$top_k, 4L)
  expect_true(all(is.finite(env$learning$error)))
  for (panel in c("stability", "error")) {
    expect_s3_class(ggplot2::ggplot_build(plot(env$learning, panel = panel)), "ggplot_built")
  }
})

test_that("rfr-fit leaves the bootstrap out, and says so, when the imputed values cannot be copied", {
  rf_skip_unless_stack(rf_template_packages("rfr", "fit"))
  env <- rf_env(rfr_data())
  choices <- utils::modifyList(rfr_choices, list(LEARNING_FRACTIONS = 0.5, LEARNING_B = 2, LEARNING_NTREE = 15))
  rf_run("rfr", "fit", c("set", "edit-study-choices", "tbl-data", "fit"), env, choices)
  # A forest that dropped rows: its imputed rows no longer index the data, so nothing is copied.
  env$forest$xvar <- env$forest$xvar[-1, ]
  env$REFIT <- TRUE
  rf_run("rfr", "fit", c("learning", "tbl-learning", "learning-verdict", "fig-learning-stability", "fig-learning-error"), env)

  expect_identical(env$.d_learn, env$d)
  expect_learning_presentation(env, filled = FALSE, boot = FALSE)
  expect_equal(attr(env$learning, "stability")$fraction, 0.5)
})

test_that("rfs-fit and rfc-fit fill missing predictors before the learning curve, and say so", {
  for (fam in c("rfs", "rfc")) {
    rf_skip_unless_stack(rf_template_packages(fam, "fit"))
    set.seed(1)
    if (fam == "rfs") {
      d <- rfs_data()
      d$karno[c(3, 9, 20)] <- NA
      choices <- rfs_choices
    } else {
      d <- rfc_data()
      d$Sepal.Width[c(4, 6, 60)] <- NA
      choices <- rfc_choices
    }
    choices <- utils::modifyList(choices, list(NA_ACTION = "na.impute", LEARNING_FRACTIONS = 0.5, LEARNING_B = 2,
                                               LEARNING_NTREE = 15))
    env <- rf_env(d)
    rf_run(fam, "fit", c("set", "edit-study-choices", "tbl-data", "fit", "learning", "tbl-learning", "learning-verdict",
                         "fig-learning-stability", "fig-learning-error"), env, choices)
    expect_false(anyNA(env$.d_learn), info = fam)
    expect_learning_presentation(env, filled = TRUE, boot = TRUE)
    expect_equal(attr(env$learning, "stability")$fraction, c(0.5, 1), info = fam)
  }
})

test_that("each rf fit's reading text carries the run's learning-curve note", {
  for (fam in c("rfs", "rfc", "rfr")) {
    src <- readLines(template_path(fam, "fit"), warn = FALSE)
    expect_true(any(grepl("`r .learning_note`", src, fixed = TRUE)), info = fam)
    for (cap in c("tbl-cap: !expr .learning_caps$tbl", "fig-cap: !expr .learning_caps$stability",
                  "fig-cap: !expr .learning_caps$error")) {
      expect_true(paste("#|", cap) %in% src, info = paste(fam, cap))
    }
  }
})

test_that("rfr-fit refuses its outcome and duplicate names among predictors", {
  rf_skip_unless_stack(rf_template_packages("rfr", "fit"))
  env <- rf_env(rfr_data())
  expect_error(
    rf_run("rfr", "fit", c("set", "edit-study-choices", "tbl-data"), env,
           utils::modifyList(rfr_choices, list(PREDICTORS = c("ozone", "wind")))),
    "outcome.*PREDICTORS"
  )

  env <- rf_env(rfr_data())
  expect_error(
    rf_run("rfr", "fit", c("set", "edit-study-choices", "tbl-data"), env,
           utils::modifyList(rfr_choices, list(PREDICTORS = c("wind", "wind")))),
    "PREDICTORS.*more than once"
  )
})

test_that("rfr-explain explains a forest grown with missing predictors", {
  rf_skip_unless_stack(rf_template_packages("rfr", "explain"))
  fit_env <- rf_fit_first("rfr", rfr_data(), rfr_choices)
  env <- new.env(parent = globalenv())
  env$.root <- fit_env$.root
  rf_run("rfr", "explain", explain_labels, env, list(TOP_K = 2, SEED = 1))
  expect_s3_class(ggplot2::ggplot_build(plot(env$pd)), "ggplot_built")
})

test_that("every fit reads the rows WHERE keeps and leaves the ID out of the forest", {
  data <- rf_mrn_data(id = "ccfid")
  for (prefix in rf_prefixes) {
    rf_skip_unless_stack(rf_template_packages(prefix, "fit"))
    fit <- rf_fit_in(prefix, data, new.env(parent = globalenv()),
                     rf_mrn_choices(prefix, WHERE = quote(age >= 40)))
    expect_identical(fit$forest$n, sum(data$age >= 40), info = prefix)
    expect_true("ccfid" %in% names(fit$job_data$data), info = prefix)
    expect_identical(fit$forest$xvar.names, c("age", "x1", "grp"), info = prefix)
    selection <- attr(readRDS(file.path(fit$dir, paste0(prefix, ".rds"))), "hvti_provenance")$selection
    expect_identical(selection$where, "age >= 40", info = prefix)
    expect_identical(selection$id, "ccfid", info = prefix)
    expect_identical(selection$rows, sum(data$age >= 40), info = prefix)
  }
})

test_that("every fit refuses the patient identifier or a KEY column among its predictors", {
  data <- rf_mrn_data()
  for (prefix in rf_prefixes) {
    rf_skip_unless_stack(rf_template_packages(prefix, "fit"))
    # The ID fell back to MRN, which the data read names in lower case; the
    # predictor is refused however it is spelled.
    for (spelling in c("mrn", "MRN")) {
      env <- rf_env(data)
      expect_error(
        rf_run(prefix, "fit", c("set", "edit-study-choices", "tbl-data"), env,
               rf_mrn_choices(prefix, PREDICTORS = c("age", spelling))),
        paste0("patient identifier or a KEY column in PREDICTORS: ", spelling),
        info = paste(prefix, spelling)
      )
    }
    env <- rf_env(data)
    expect_error(
      rf_run(prefix, "fit", c("set", "edit-study-choices", "tbl-data"), env,
             rf_mrn_choices(prefix, KEY = c("mrn", "x1"))),
      "patient identifier or a KEY column in PREDICTORS: x1",
      info = prefix
    )
  }
})

test_that("every fit converts a text predictor to a factor and names it (#181)", {
  data <- rf_mrn_data(id = "ccfid")
  expect_type(data$grp, "character")
  for (prefix in rf_prefixes) {
    rf_skip_unless_stack(rf_template_packages(prefix, "fit"))
    env <- rf_env(data)
    printed <- utils::capture.output(
      rf_run(prefix, "fit", c("set", "edit-study-choices", "tbl-data"), env, rf_mrn_choices(prefix))
    )
    expect_identical(printed, "Text predictors converted to factors: grp", info = prefix)
    expect_s3_class(env$d$grp, "factor")
    expect_identical(levels(env$d$grp), c("a", "b", "c"), info = prefix)
    # Nothing is said when there is nothing to convert.
    env <- rf_env(data)
    printed <- utils::capture.output(
      rf_run(prefix, "fit", c("set", "edit-study-choices", "tbl-data"), env,
             rf_mrn_choices(prefix, PREDICTORS = c("age", "x1")))
    )
    expect_identical(printed, character(), info = prefix)
  }
})

test_that("every explain takes the fit's selection and stops on a setting that differs", {
  data <- rf_mrn_data(id = "ccfid")
  labels <- c("set", "edit-study-choices", "forest", "tbl-data")
  for (prefix in rf_prefixes) {
    rf_skip_unless_stack(rf_template_packages(prefix, "explain"))
    fit <- rf_fit_in(prefix, data, new.env(parent = globalenv()),
                     rf_mrn_choices(prefix, WHERE = quote(age >= 40)))
    explain <- function(choices = list()) {
      env <- new.env(parent = globalenv())
      env$.root <- fit$root
      rf_run(prefix, "explain", labels, env, choices)
    }
    env <- explain()
    expect_identical(env$.sel$id, "ccfid", info = prefix)
    expect_identical(env$.sel$key, "ccfid", info = prefix)
    expect_identical(env$.sel$where, "age >= 40", info = prefix)
    expect_identical(env$.sel$rows, sum(data$age >= 40), info = prefix)
    # Set to the fit's value, a setting only confirms it.
    expect_no_error(explain(list(WHERE = quote(age >= 40), ID = "ccfid", KEY = "ccfid")))
    expect_error(explain(list(WHERE = quote(age >= 65))),
                 "WHERE here \\(age >= 65\\) differs from the upstream job's \\(age >= 40\\)", info = prefix)
    expect_error(explain(list(ID = "randid")),
                 "ID here \\(randid\\) differs from the upstream job's \\(ccfid\\)", info = prefix)
    expect_error(explain(list(KEY = c("ccfid", "age"))), "KEY here .* differs from the upstream job's", info = prefix)
  }
})

test_that("every explain stops on a forest saved before the data contract, naming the file", {
  data <- rf_mrn_data(id = "ccfid")
  for (prefix in rf_prefixes) {
    rf_skip_unless_stack(rf_template_packages(prefix, "explain"))
    fit <- rf_fit_in(prefix, data, new.env(parent = globalenv()))
    handoff <- file.path(fit$dir, paste0(prefix, ".rds"))
    forest <- readRDS(handoff)
    attr(forest, "hvti_provenance")$selection <- NULL
    saveRDS(forest, handoff)
    env <- new.env(parent = globalenv())
    env$.root <- fit$root
    # The forest itself is still read: it is the data chunk that stops.
    rf_run(prefix, "explain", c("set", "edit-study-choices", "forest"), env)
    expect_error(rf_run(prefix, "explain", "tbl-data", env),
                 paste0("\\(", prefix, "[.]rds\\) carries no single recorded data selection: it predates the data contract"),
                 info = prefix)
  }
})

test_that("a run in the global environment puts back what it replaced there", {
  rf_skip_unless_stack(rf_template_packages("rfr", "fit"))
  env <- globalenv()
  withr::defer(rm(list = intersect(c("d", "forest"), ls(env)), envir = env))
  assign("d", "mine", envir = env)
  names_before <- ls(env, all.names = TRUE)
  local(rf_fit_in("rfr", rf_mrn_data(), env))
  expect_identical(get("d", envir = env), "mine")
  expect_setequal(setdiff(ls(env, all.names = TRUE), ".Random.seed"), setdiff(names_before, ".Random.seed"))
})

test_that("every fit refuses the patient identifier as its outcome", {
  data <- rf_mrn_data()
  outcomes <- list(rfs = c("TIME", "EVENT"), rfc = "RESPONSE", rfr = "RESPONSE")
  for (prefix in rf_prefixes) {
    rf_skip_unless_stack(rf_template_packages(prefix, "fit"))
    for (setting in outcomes[[prefix]]) {
      for (spelling in c("mrn", "MRN")) {
        env <- rf_env(data)
        choices <- rf_mrn_choices(prefix)
        choices[[setting]] <- spelling
        expect_error(rf_run(prefix, "fit", c("set", "edit-study-choices", "tbl-data"), env, choices),
                     paste0("patient identifier \\(mrn\\) cannot be an outcome"),
                     info = paste(prefix, setting, spelling))
      }
    }
    # A KEY column that is not the ID, a visit time say, may be the outcome.
    env <- rf_env(data)
    outcome <- if (identical(prefix, "rfs")) "iv_dead" else "los"
    choices <- rf_mrn_choices(prefix, KEY = c("mrn", outcome))
    if (identical(prefix, "rfc")) choices <- utils::modifyList(choices, list(RESPONSE = "los", ROC_CLASS = NA_character_))
    if (identical(prefix, "rfc")) {
      # los is not a class, so rfc stops later, at ROC_CLASS, not at the KEY column.
      expect_error(rf_run(prefix, "fit", c("set", "edit-study-choices", "tbl-data"), env, choices), "ROC_CLASS", info = prefix)
    } else {
      expect_no_error(utils::capture.output(rf_run(prefix, "fit", c("set", "edit-study-choices", "tbl-data"), env, choices)))
    }
  }
})

# ---- #165: the error-by-trees curve ---------------------------------------------

test_that("every fit records its out-of-bag error at more than one tree count (#165)", {
  cases <- list(list("rfs", rfs_data(), rfs_choices), list("rfc", rfc_data(), rfc_choices), list("rfr", rfr_data(), rfr_choices))
  for (case in cases) {
    prefix <- case[[1L]]
    rf_skip_unless_stack(rf_template_packages(prefix, "fit"))
    env <- rf_env(case[[2L]])
    rf_run(prefix, "fit", c("set", "edit-study-choices", "tbl-data", "fit"), env, case[[3L]])
    # importance = "none" leaves randomForestSRC's block.size NULL, so err.rate
    # holds the error at the last tree alone and the curve is a single point.
    err <- env$forest$err.rate
    err <- if (is.matrix(err)) err[, 1L] else err
    expect_gt(sum(!is.na(err)), 1L, label = paste(prefix, "non-missing error rows"))
  }
})

test_that("rfs-fit says who na.omit drops, and that na.impute keeps them (#174)", {
  rf_skip_unless_stack(rf_template_packages("rfs", "fit"))
  d <- rfs_data()
  d$karno[c(2L, 5L)] <- NA
  d$age[5L] <- NA
  labels <- c("set", "edit-study-choices", "tbl-data", "tbl-missing")
  env <- rf_env(d)
  rf_run("rfs", "fit", labels, env, rfs_choices)
  expect_identical(env$.missing_values$Variable, c("karno", "age", "Complete cases"))
  expect_identical(env$.missing_values$Missing, c("2", "1", paste(nrow(d) - 2L, "of", nrow(d), "rows analyzed; 2 dropped")))
  env <- rf_env(d)
  rf_run("rfs", "fit", labels, env, utils::modifyList(rfs_choices, list(NA_ACTION = "na.impute")))
  expect_identical(env$.missing_values$Missing[[3L]],
                   paste(nrow(d), "of", nrow(d), "rows analyzed; 2 with a missing value imputed"))
})

test_that("rfs-fit stops on a predictor with no values, which the forest would discard (#318 review)", {
  rf_skip_unless_stack(rf_template_packages("rfs", "fit"))
  d <- rfs_data()
  d$prior <- NA
  env <- rf_env(d)
  expect_error(rf_run("rfs", "fit", c("set", "edit-study-choices", "tbl-data", "tbl-missing"), env, rfs_choices),
               "^PREDICTORS names a column with no values: prior[.]")
})
