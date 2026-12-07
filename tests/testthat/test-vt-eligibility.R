# The isolation-forest eligibility method, the eligible-but-outside-range table
# and AGE_CAP in vt-eligibility, and what vt-survival_fit takes from its set. Helpers are run
# from the template's `ood` chunk (vt_helpers(), helper-vt.R); the template tests
# run its chunks on vt_data().

# Two arms on three variables, with one arm B patient far outside arm A in x.
iso_data <- function(n = 240L, seed = 3L) {
  withr::with_seed(seed, {
    d <- data.frame(ID = as.character(seq_len(n)), x = stats::rnorm(n), y = stats::rnorm(n),
                    g = factor(sample(c("u", "v"), n, replace = TRUE)))
  })
  d$x[161] <- 8
  d
}
iso_arm <- rep(c("A", "B"), c(160L, 80L))

test_that("the isolation forest flags a patient far outside the arm and keeps vt_ood's row shape", {
  skip_if_not_installed("isotree")
  h <- vt_helpers()
  d <- iso_data()
  r <- h$vt_elig_isolation(d, c("x", "y", "g"), d$ID, iso_arm, c("A", "B"), cutoff = 0.99, seed = 1L)
  expect_named(r, c("ID", "method", "arm", "nn_id", "distance", "reference", "ratio", "in_distribution", "reason"))
  # Each treated patient is judged once, against the other arm.
  expect_equal(nrow(r), 240L)
  expect_true(all(r$arm != iso_arm[match(r$ID, d$ID)]))
  far <- r[r$ID == "161", ]
  expect_false(far$in_distribution)
  expect_match(far$reason, "isolation score .* above A's 0.99 quantile")
  expect_true(all(r$reason[r$in_distribution] == ""))
  expect_identical(r$in_distribution, !(r$distance > r$reference))
})

test_that("the isolation sensitivity reports the cutoff in use and the 95th and 99.5th beside it", {
  skip_if_not_installed("isotree")
  h <- vt_helpers()
  d <- iso_data()
  r <- h$vt_elig_isolation(d, c("x", "y", "g"), d$ID, iso_arm, c("A", "B"), cutoff = 0.99, seed = 1L)
  s <- attr(r, "sensitivity")
  expect_equal(s$quantile, rep(c(0.95, 0.99, 0.995), 2L))
  expect_equal(s$judged, rep(c(80L, 160L), each = 3L))
  # A higher quantile is a higher line, so it can only flag fewer.
  for (a in c("A", "B")) {
    expect_false(is.unsorted(s$cutoff[s$arm == a]))
    expect_false(is.unsorted(rev(s$flagged[s$arm == a])))
  }
  # The 0.99 row is the line the rows were judged by, and counts the same flags.
  for (a in c("A", "B")) {
    in_use <- s[s$arm == a & s$quantile == 0.99, ]
    expect_equal(in_use$cutoff, unique(r$reference[r$arm == a]))
    expect_equal(in_use$flagged, sum(!r$in_distribution[r$arm == a]))
  }
  # A stricter cutoff moves the line the rows are judged by.
  r95 <- h$vt_elig_isolation(d, c("x", "y", "g"), d$ID, iso_arm, c("A", "B"), cutoff = 0.95, seed = 1L)
  expect_equal(sum(!r95$in_distribution), sum(s$flagged[s$quantile == 0.95]))
  expect_error(h$vt_elig_isolation(d, "x", d$ID, iso_arm, c("A", "B"), cutoff = 99), "ISOLATION_CUTOFF")
})

test_that("an arm's own scores are cross-fitted: no forest scores a patient it was grown on", {
  skip_if_not_installed("isotree")
  h <- vt_helpers()
  d <- iso_data()
  grown <- list()
  fits <- list()
  real <- isotree::isolation.forest
  local_mocked_bindings(isolation.forest = function(data, ...) {
    grown[[length(grown) + 1L]] <<- rownames(data)
    fit <- real(data, ...)
    fits[[length(fits) + 1L]] <<- fit
    fit
  }, .package = "isotree")
  r <- h$vt_elig_isolation(d, c("x", "y", "g"), d$ID, iso_arm, c("A", "B"), seed = 1L)
  # A judged patient is scored as a member is: by ONE fold's forest, the folds dealt as evenly. A mean over
  # all five would be a less noisy score than the arm's own, judged against a line set on the noisier one.
  judged_b <- d[iso_arm == "B", c("x", "y", "g")]
  by_fold <- vapply(fits[1:5], function(f) stats::predict(f, judged_b), numeric(nrow(judged_b)))
  which_fold <- vapply(seq_len(nrow(by_fold)), function(i) {
    hit <- which(abs(by_fold[i, ] - r$distance[r$arm == "A"][i]) < 1e-12)
    if (length(hit) == 1L) hit else NA_integer_
  }, integer(1L))
  expect_false(anyNA(which_fold))
  expect_true(all(tabulate(which_fold, 5L) %in% c(16L, 17L)))
  # Five forests per arm, each grown on that arm's patients alone, leaving out a fifth of them.
  expect_length(grown, 10L)
  for (a in c("A", "B")) {
    members <- rownames(d)[iso_arm == a]
    trained <- grown[if (a == "A") 1:5 else 6:10]
    expect_true(all(vapply(trained, function(g) all(g %in% members), logical(1L))))
    left_out <- lapply(trained, function(g) setdiff(members, g))
    # The folds left out partition the arm: every member is held out by exactly one forest.
    expect_setequal(unlist(left_out), members)
    expect_equal(anyDuplicated(unlist(left_out)), 0L)
    expect_true(all(lengths(left_out) %in% c(floor(length(members) / 5), ceiling(length(members) / 5))))
  }
})

test_that("vt_outside_range lists an eligible patient's values the arm judged against never shows", {
  h <- vt_helpers()
  d <- data.frame(ID = c("a1", "a2", "a3", "b1", "b2", "b3"), x = c(1, 2, 3, 0.5, 2, 9), bin = c(0, 0, 0, 1, 0, 0),
                  g = factor(c("u", "u", "v", "w", "u", "v")), stringsAsFactors = FALSE)
  arm_of <- c("A", "A", "A", "B", "B", "B")
  pairs <- data.frame(ID = c("b1", "b2", "b3"), arm = "A")
  o <- h$vt_outside_range(pairs, d, "ID", arm_of, c("x", "bin", "g"))
  key <- paste(o$ID, o$variable, o$side)
  expect_setequal(key, c("b1 x below", "b3 x above", "b1 bin a level not in the arm", "b1 g a level not in the arm"))
  expect_equal(o$arm_values[o$ID == "b3"], "[1, 3]")
  expect_equal(o$value[o$ID == "b3"], "9")
  # Binary is decided on the whole column: arm A shows only 0 and 1, but 0.5 elsewhere makes the column
  # continuous, so a judged 0.5 sits inside A's range [0, 1] rather than being an unseen level.
  d2 <- data.frame(ID = c("a1", "a2", "b1"), z = c(0, 1, 0.5))
  expect_equal(nrow(h$vt_outside_range(data.frame(ID = "b1", arm = "A"), d2, "ID", c("A", "A", "B"), "z")), 0L)
  # Nobody outside: an empty table with the same columns, never NULL.
  none <- h$vt_outside_range(data.frame(ID = "b2", arm = "A"), d, "ID", arm_of, c("x", "bin", "g"))
  expect_equal(nrow(none), 0L)
  expect_named(none, names(o))
})

test_that("vt-eligibility judges by gower and isolation together, and any flag excludes", {
  skip_on_cran()
  skip_if_not_installed("isotree")
  # 0.95, not the default 0.99: arm B has about 100 patients, so its 99th percentile is its one or two most
  # unusual scores, mostly noise, and sits above the planted outliers (0.61 to 0.63 against 0.67, measured
  # 2026-11-10). Gower flags them at either setting. That gap is why the sensitivity table exists.
  ch <- utils::modifyList(vt_elig_choices, list(ELIGIBILITY = c("gower", "isolation"), ISOLATION_CUTOFF = 0.95))
  env <- vt_elig_first(choices = ch, labels = vt_elig_core)
  expect_setequal(unique(env$.elig_rows$method), c("gower", "isolation"))
  expect_false(anyNA(env$.elig$elig_isolation))
  expect_identical(env$.elig$elig, env$.elig$elig_gower & env$.elig$elig_isolation)
  # The planted outliers sit far out in xs, and the arm B forest isolates them.
  planted <- vt_digest(env, which(vt_data()$arm == "A")[1:5])
  expect_false(any(env$.elig$elig_isolation[match(planted, env$.elig$ID)]))
  expect_false(any(env$.elig$elig[match(planted, env$.elig$ID)]))
  expect_setequal(env$.iso_sens$arm, c("A", "B"))
  iso <- env$.elig_rows[env$.elig_rows$method == "isolation" & !env$.elig_rows$in_distribution, ]
  expect_true(all(nzchar(iso$features)))
})

test_that("vt-eligibility gives the flags vt-survival_fit gave before the split, under rule B", {
  skip_on_cran()
  skip_if_not_installed("isotree")
  # Pinned from vt-survival_fit on main at c20b0eb by dev/vt/make-elig-fixture.R: Gower at the 0.99 quantile and the
  # isolation forest at 0.975, combined by "any", on vt-survival_fit's predictors with its NTREE as PS_NTREE.
  before <- readRDS(test_path("fixtures", "vt-elig-before-split.rds"))
  ch <- utils::modifyList(vt_elig_choices, list(ELIGIBILITY = before$choices$ELIGIBILITY,
                                                GOWER_REFERENCE = before$choices$GOWER_REFERENCE,
                                                ISOLATION_CUTOFF = before$choices$ISOLATION_CUTOFF,
                                                ELIGIBILITY_VARS = before$choices$PREDICTORS,
                                                PS_NTREE = before$choices$NTREE, SEED = before$choices$SEED))
  env <- vt_elig_first(choices = ch, labels = vt_elig_core)
  raw <- vt_data()$ccfid
  dec <- env$.elig
  dec$ID <- raw[match(dec$ID, vt_digest(env, raw))]
  dec <- dec[order(dec$ID), ]
  rownames(dec) <- NULL
  # Every verdict the split's fixture pinned, unchanged; elig_caliper, added after it, is a comparison column of its own.
  expect_identical(setdiff(names(dec), names(before$decision)), "elig_caliper")
  expect_equal(dec[names(before$decision)], `rownames<-`(before$decision, NULL))
  rows <- env$.elig_rows[names(before$rows)]
  rows$ID <- raw[match(rows$ID, vt_digest(env, raw))]
  rows <- `rownames<-`(rows[order(rows$method, rows$arm, rows$ID), ], NULL)
  pinned <- `rownames<-`(before$rows, NULL)
  # The fixture was pinned on macOS. isotree 0.6.1-5 grows the same seeded forests on Linux and scores them about 1%
  # apart (family-floors, 2026-12-03), so the isolation scores and their cutoffs are compared to a tolerance. Every
  # verdict, and every Gower number, is compared exactly: the flags are what the split must not change.
  iso <- rows$method == "isolation"
  num <- c("distance", "reference")
  expect_equal(rows[setdiff(names(rows), num)], pinned[setdiff(names(pinned), num)])
  expect_equal(rows[!iso, num], pinned[!iso, num])
  expect_equal(rows[iso, num], pinned[iso, num], tolerance = 0.05)
})

test_that("vt-eligibility reports eligible patients outside the arm's range, and the set keeps them", {
  skip_on_cran()
  d <- vt_data()
  # One arm A patient just past arm B's largest x1 (2.65), inside the pooled range, so Gower keeps them.
  d$x1[which(d$arm == "A")[10]] <- 2.8
  env <- vt_elig_first(data = d, labels = c(vt_elig_core[-7], "tbl-outside-range", "save"))
  id <- vt_digest(env, which(d$arm == "A")[10])
  expect_true(env$.elig$elig[env$.elig$ID == id])
  o <- env$.outside[env$.outside$ID == id & env$.outside$variable == "x1", ]
  expect_equal(o$side, "above")
  expect_equal(o$arm, "B")
  # Only eligible patients are listed.
  expect_true(all(env$.outside$ID %in% env$.elig$ID[env$.elig$elig]))
  # The report counts by variable, arm and side; the arm's range stays in the set.
  expect_named(env$.outside_counts, c("variable", "arm", "side", "patients"))
  expect_equal(readRDS(env$set_path("estimates", "elig.rds"))$outside_range, env$.outside)
})

test_that("vt-survival_fit checks the forests' predictors the eligibility set did not judge on", {
  skip_on_cran()
  d <- vt_data()
  d$x1[which(d$arm == "A")[10]] <- 2.8
  env <- vt_fit_first(data = d, choices = utils::modifyList(vt_choices, list(ELIGIBILITY_VARS = "g1")))
  id <- vt_digest(env, which(d$arm == "A")[10])
  expect_true(env$.elig$elig[env$.elig$ID == id])
  expect_equal(env$.unjudged_vars, c("xs", "x1"))
  expect_equal(env$.outside$side[env$.outside$ID == id & env$.outside$variable == "x1"], "above")
  expect_false("g1" %in% env$.outside$variable)
})

test_that("AGE_CAP caps the named age in every arm, and refuses an unnamed cap", {
  skip_on_cran()
  d <- vt_data()
  withr::with_seed(5L, d$age <- round(stats::runif(nrow(d), 60, 99)))
  ch <- utils::modifyList(vt_elig_choices, list(AGE_CAP = c(age = 90)))
  env <- vt_elig_first(data = d, choices = ch, labels = vt_elig_core)
  expect_equal(max(env$.d_read$age), 90)
  expect_equal(sum(env$.d_read$age == 90), sum(d$age >= 90))
  run <- function(cap) {
    vt_elig_first(data = d, choices = utils::modifyList(vt_elig_choices, list(AGE_CAP = cap)), labels = vt_elig_core)
  }
  expect_error(run(90), "AGE_CAP must be one named number")
  expect_error(run(c(years = 90)), "AGE_CAP must be one named number")
  expect_error(run(c(age = Inf)), "AGE_CAP must be one named number")
})

test_that("vt-survival_fit caps ages by the eligibility set's AGE_CAP, so the forests see what was judged", {
  skip_on_cran()
  d <- vt_data()
  withr::with_seed(5L, d$age <- round(stats::runif(nrow(d), 60, 99)))
  # A fourth feature puts arm B under the default floor of 20; the floor is not under test.
  ch <- utils::modifyList(vt_choices, list(AGE_CAP = c(age = 90), PREDICTORS = c("xs", "x1", "g1", "age"),
                                           MIN_EVENTS_PER_FEATURE = 10))
  env <- vt_fit_first(data = d, choices = ch)
  expect_equal(max(env$d$age), 90)
  expect_equal(env$.age_cap, c(age = 90))
})

test_that("the isolation forest refuses an arm too small to cross-fit, naming the arm", {
  skip_if_not_installed("isotree")
  h <- vt_helpers()
  d <- data.frame(ID = as.character(1:10), x = 1:10, y = 10:1)
  expect_error(h$vt_elig_isolation(d, c("x", "y"), d$ID, rep(c("A", "B"), c(8L, 2L)), c("A", "B")),
               "Arm B has 2 patient\\(s\\); the isolation forest needs at least 3")
})

test_that("vt-survival_explain caps the age it re-reads, as the eligibility set did", {
  skip_on_cran()
  d <- vt_data()
  withr::with_seed(5L, d$age <- round(stats::runif(nrow(d), 60, 99)))
  ch <- utils::modifyList(vt_choices, list(AGE_CAP = c(age = 90)))
  env <- vt_fit_first(data = d, choices = ch, labels = vt_fit_labels_all)
  vt_explain(env, labels = c("setup", "edit-study-choices", "handoff", "explain-data"))
  expect_equal(max(env$.d_all$age), 90)
})

test_that("judged against an arm drawn from the same distribution, the isolation forest flags about the cutoff's share", {
  skip_on_cran()
  skip_if_not_installed("isotree")
  h <- vt_helpers()
  # Two arms of 300 from one distribution. Expected near 10% at the 0.9 cutoff; measured 2026-11-10. A sanity band,
  # not a mutation guard: the single-forest scoring above is what the cross-fit test pins.
  d <- withr::with_seed(11L, data.frame(ID = as.character(1:600), x = stats::rnorm(600), y = stats::rnorm(600),
                                        g = factor(sample(c("u", "v"), 600, replace = TRUE))))
  r <- h$vt_elig_isolation(d, c("x", "y", "g"), d$ID, rep(c("A", "B"), each = 300L), c("A", "B"), cutoff = 0.9,
                           seed = 2L, ntrees = 100L)
  share <- tapply(!r$in_distribution, r$arm, mean)
  expect_true(all(share > 0.05 & share < 0.15), info = paste(round(share, 3), collapse = ", "))
})

test_that("every template assigns .in once, in setup, so provenance still reads the job's path", {
  # .in is the render input .embed_provenance() reads in the last chunk. A figure chunk in vt-eligibility once reused
  # the name for a logical vector, and every render then failed at provenance, after the set was saved.
  dir <- system.file("templates", package = "hvtiRtemplates")
  files <- list.files(dir, pattern = "[.]qmd$", recursive = TRUE, full.names = TRUE)
  expect_gt(length(files), 0L)
  for (f in files) {
    lines <- readLines(f, warn = FALSE)
    at <- grep("^\\s*\\.in\\s*(<-|=)", lines)
    expect_identical(lines[at], ".in <- knitr::current_input(dir = TRUE)", info = basename(f))
  }
})

test_that("the caliper flag is the matching caliper, judged against the other arm, and the figure fills only matches", {
  skip_on_cran()
  env <- vt_elig_first(labels = c(vt_elig_core[-7], "tbl-overlap", "plot-helpers", "fig-propensity"))
  s <- env$.support
  arm <- as.character(s$arm)
  half <- 1 / (2 * env$PS_NTREE)
  lg <- stats::qlogis(pmin(pmax(s$prob_t, half), 1 - half))
  # Austin (2011), as hvtiRpropensity::ps_match(caliper_sd = 0.2, scale = "logit") computes it.
  cal <- 0.2 * sqrt((stats::var(lg[arm == "A"]) + stats::var(lg[arm == "B"])) / 2)
  expect_equal(env$.caliper, cal)
  brute <- vapply(seq_along(lg), function(i) min(abs(lg[arm != arm[i]] - lg[i])) > cal, logical(1L))
  expect_identical(s$weak_caliper, brute)
  expect_true(any(brute))
  expect_identical(env$.elig$elig_caliper[match(s$ccfid, env$.elig$ID)], !brute)
  expect_true("caliper" %in% names(env$.flags))
  # The first arm, whose chance the score is, sits above the axis; every patient is white behind the matched ones.
  b <- ggplot2::ggplot_build(env$.fig)
  bars <- do.call(rbind, lapply(b$data[vapply(b$data, function(x) "fill" %in% names(x) && "ymax" %in% names(x),
                                              logical(1L))], function(x) x[c("ymax", "ymin", "fill")]))
  expect_setequal(unique(bars$fill), c("white", unname(hvtiPlotR::hv_group_palette(c("A", "B")))))
  up <- sum(pmax(bars$ymax, 0)[bars$fill == "white"])
  expect_equal(up, sum(arm == "A"))
})

test_that("every figure colors patients by their own arm, flagged in black, and a counts table follows each", {
  skip_on_cran()
  skip_if_not_installed("isotree")
  # The figure chunks draw (fig-key-vars prints its first figure), so give them a device of their own.
  withr::local_pdf(NULL)
  ch <- utils::modifyList(vt_elig_choices, list(ELIGIBILITY = c("gower", "isolation"), KEY_VARS = c("xs", "g1")))
  env <- vt_elig_first(choices = ch, labels = setdiff(vt_elig_labels, c("save", "export-ids")))
  src <- readLines(template_path("vt", "eligibility"))
  counts <- grep("^tbl-.*-counts$", vt_elig_labels, value = TRUE)
  # Each figure chunk is followed by its counts chunk, and each counts chunk prints a table.
  expect_identical(sub("^tbl-(.*)-counts$", "\\1", counts),
                   sub("^fig-", "", vt_elig_labels[match(counts, vt_elig_labels) - 1L]))
  for (l in counts) expect_s3_class(eval(parse(text = rf_chunk(src, l)), env), "knitr_kable")
  # The ranked figure: one point per judgment, black exactly where the judgment is out of distribution.
  p <- eval(parse(text = rf_chunk(src, "fig-ood")), env)
  pts <- ggplot2::layer_data(p, 1L)
  expect_identical(nrow(pts), nrow(env$.elig_rows))
  expect_identical(sum(pts$colour == "black"), sum(!env$.elig_rows$in_distribution))
  expect_true(all(unname(hvtiPlotR::hv_group_palette(c("A", "B"))) %in% pts$colour))
})

test_that("vt-survival_fit refuses an eligibility set judged on another imputation of the same stacked file", {
  skip_on_cran()
  d1 <- vt_data()
  d1$imp <- 1L
  d2 <- vt_data()
  d2$imp <- 2L
  d2$xs <- d2$xs + 100
  # One file, so its hash, the patients and their arms all match: only the completed dataset differs.
  ch <- utils::modifyList(vt_choices, list(IMPUTATION = "imp", IMPUTATION_USE = 2L))
  elig <- vt_elig_for_fit(utils::modifyList(ch, list(IMPUTATION_USE = 1L)))
  expect_error(vt_fit_first(data = rbind(d1, d2), choices = ch, elig = elig),
               "judged on imp = 1, and this job reads imp = 2", fixed = TRUE)
})

# impute.ood and outpro: two arms on three variables, one arm B patient far outside arm A in x (iso_data()), and
# five patients with no arm, judged against both arms.
ood_arm <- c(rep(c("A", "B"), c(150L, 85L)), rep(NA, 5L))
ood_cols <- c("ID", "method", "arm", "nn_id", "distance", "reference", "ratio", "in_distribution", "reason")

test_that("impute.ood keeps vt_ood's row shape, judges per arm and flags the planted patient", {
  skip_if_not_installed("randomForestSRC", "3.8.0")
  withr::local_seed(41L)
  withr::local_options(rf.cores = 1L, mc.cores = 1L)
  h <- vt_helpers()
  d <- iso_data()
  r <- h$vt_elig_imputeood(d, c("x", "y", "g"), d$ID, ood_arm, c("A", "B"), seed = 1L, ntree = 25L)
  expect_named(r, ood_cols)
  # A treated patient once, against the other arm; a patient with no arm against both.
  expect_equal(nrow(r), 235L + 2L * 5L)
  treated <- !is.na(ood_arm[match(r$ID, d$ID)])
  expect_true(all(r$arm[treated] != ood_arm[match(r$ID[treated], d$ID)]))
  expect_setequal(r$arm[!treated], c("A", "B"))
  expect_identical(r$in_distribution, !(r$distance > r$reference))
  expect_true(all(is.na(r$nn_id)))
  far <- r[r$ID == "161", ]
  expect_false(far$in_distribution)
  expect_match(far$reason, "impute.ood score .* above A's 0.99 quantile .*; highest on x \\(")
  # A typical patient is kept, with no reason.
  expect_true(r$in_distribution[r$ID == "200"])
  expect_true(all(r$reason[r$in_distribution] == ""))
  s <- attr(r, "sensitivity")
  expect_equal(s$quantile, rep(c(0.95, 0.99, 0.995), 2L))
  for (a in c("A", "B")) expect_equal(s$cutoff[s$arm == a & s$quantile == 0.99], unique(r$reference[r$arm == a]))
  # Seeded, so a rerun gives the same scores.
  again <- h$vt_elig_imputeood(d, c("x", "y", "g"), d$ID, ood_arm, c("A", "B"), seed = 1L, ntree = 25L)
  expect_identical(again$distance, r$distance)
})

test_that("impute.ood leaves a missing value out of the score and flags a patient with nothing observed", {
  skip_if_not_installed("randomForestSRC", "3.8.0")
  withr::local_seed(42L)
  withr::local_options(rf.cores = 1L, mc.cores = 1L)
  h <- vt_helpers()
  d <- iso_data()
  d$y[c(170L, 5L)] <- NA
  d[171L, c("x", "y", "g")] <- NA
  r <- h$vt_elig_imputeood(d, c("x", "y", "g"), d$ID, ood_arm, c("A", "B"), seed = 1L, ntree = 25L)
  expect_false(is.na(r$distance[r$ID == "170"]))
  none <- r[r$ID == "171", ]
  expect_true(is.na(none$distance))
  expect_false(none$in_distribution)
  expect_match(none$reason, "no impute.ood score: no eligibility variable observed")
  expect_error(h$vt_elig_imputeood(d, "x", d$ID, ood_arm, c("A", "B")), "needs at least two")
  expect_error(h$vt_elig_imputeood(d, c("x", "y"), d$ID, ood_arm, c("A", "B"), cutoff = 2), "IMPUTE_OOD_CUTOFF")
})

test_that("outpro keeps vt_ood's row shape, judges per arm, leaves self out of the reference and flags the planted patient", {
  skip_if_not_installed("varPro", "3.3.0")
  withr::local_seed(43L)
  withr::local_options(rf.cores = 1L, mc.cores = 1L)
  h <- vt_helpers()
  d <- iso_data()
  refs <- list()
  real <- varPro::outpro
  local_mocked_bindings(outpro = function(object, newdata, ...) {
    got <- if (missing(newdata)) real(object, ...) else real(object, newdata, ...)
    if (missing(newdata)) refs[[length(refs) + 1L]] <<- got$distance
    got
  }, .package = "varPro")
  r <- h$vt_elig_outpro(d, c("x", "y", "g"), d$ID, ood_arm, c("A", "B"), seed = 1L, ntree = 10L)
  expect_named(r, ood_cols)
  expect_equal(nrow(r), 235L + 2L * 5L)
  treated <- !is.na(ood_arm[match(r$ID, d$ID)])
  expect_true(all(r$arm[treated] != ood_arm[match(r$ID[treated], d$ID)]))
  expect_setequal(r$arm[!treated], c("A", "B"))
  expect_identical(r$in_distribution, !(r$distance > r$reference))
  # Each arm's reference is scored among its fellow members, never against itself.
  expect_length(refs, 2L)
  expect_true(all(vapply(refs, function(x) isTRUE(attr(x, "knn.self.excluded")), logical(1L))))
  expect_equal(unique(r$reference[r$arm == "A"]), stats::quantile(as.numeric(refs[[1]]), 0.99, names = FALSE))
  far <- r[r$ID == "161", ]
  expect_false(far$in_distribution)
  expect_match(far$reason, "outpro distance .* above A's 0.99 quantile")
  expect_true(r$in_distribution[r$ID == "200"])
  # The knn distance never consults the forest's trees, so the seed does not move a score.
  other <- h$vt_elig_outpro(d, c("x", "y", "g"), d$ID, ood_arm, c("A", "B"), seed = 99L, ntree = 10L)
  expect_equal(other$distance, r$distance)
})

test_that("outpro encodes a binary as one column, refuses missing values, and runs on one variable", {
  skip_if_not_installed("varPro", "3.3.0")
  withr::local_seed(44L)
  withr::local_options(rf.cores = 1L, mc.cores = 1L)
  h <- vt_helpers()
  x <- h$vt_outpro_x(data.frame(n = c(1, 2, 3), b = factor(c("F", "M", "F")), g = factor(c("u", "v", "w"))))
  expect_named(x, c("n", "b_M", "g_u", "g_v", "g_w"))
  expect_equal(x$b_M, c(0, 1, 0))
  d <- iso_data()
  one <- h$vt_elig_outpro(d, "x", d$ID, ood_arm, c("A", "B"), ntree = 5L)
  expect_false(one$in_distribution[one$ID == "161"])
  d$y[3L] <- NA
  expect_error(h$vt_elig_outpro(d, c("x", "y"), d$ID, ood_arm, c("A", "B")), "1 patient\\(s\\) are missing one")
  expect_error(h$vt_elig_outpro(d, "x", d$ID, ood_arm, c("A", "B"), cutoff = 1), "OUTPRO_CUTOFF")
})

test_that("vt-eligibility judges by impute.ood and outpro beside gower, and the set and decision carry them", {
  skip_on_cran()
  skip_if_not_installed("randomForestSRC", "3.8.0")
  skip_if_not_installed("varPro", "3.3.0")
  withr::local_seed(45L)
  ch <- utils::modifyList(vt_elig_choices, list(ELIGIBILITY = c("gower", "impute.ood", "outpro")))
  env <- vt_elig_first(choices = ch, labels = c(vt_elig_core[-7], "tbl-cutoff-sensitivity", "tbl-overlap", "save"))
  expect_setequal(unique(env$.elig_rows$method), c("gower", "impute.ood", "outpro"))
  expect_identical(env$.elig$elig, env$.elig$elig_gower & env$.elig$elig_impute.ood & env$.elig$elig_outpro)
  planted <- vt_digest(env, which(vt_data()$arm == "A")[1:5])
  expect_false(any(env$.elig$elig_impute.ood[match(planted, env$.elig$ID)]))
  expect_false(any(env$.elig$elig_outpro[match(planted, env$.elig$ID)]))
  # Most patients stay eligible: the lines sit at the arms' own 99th percentiles.
  expect_gt(mean(env$.elig$elig_outpro), 0.9)
  expect_gt(mean(env$.elig$elig_impute.ood), 0.9)
  expect_true(all(c("impute.ood", "outpro") %in% names(env$.flags)))
  h <- readRDS(env$set_path("estimates", "elig.rds"))
  expect_equal(h$impute_ood$cutoff, 0.99)
  expect_setequal(h$outpro$sensitivity$arm, c("A", "B"))
})

test_that("outpro weighs each eligibility variable the same, however many columns a factor takes", {
  skip_if_not_installed("varPro", "3.3.0")
  withr::local_seed(46L)
  withr::local_options(rf.cores = 1L, mc.cores = 1L)
  h <- vt_helpers()
  d <- withr::with_seed(46L, data.frame(ID = as.character(1:120), n = stats::rnorm(120), b = stats::rbinom(120, 1, 0.5),
                                        g = factor(sample(c("u", "v", "w"), 120, replace = TRUE))))
  used <- list()
  real <- varPro::outpro
  local_mocked_bindings(outpro = function(object, newdata, ...) {
    got <- if (missing(newdata)) real(object, ...) else real(object, newdata, ...)
    used[[length(used) + 1L]] <<- stats::setNames(got$distance.args$weights.used, got$selected.variables)
    got
  }, .package = "varPro")
  h$vt_elig_outpro(d, c("n", "b", "g"), d$ID, rep(c("A", "B"), each = 60L), c("A", "B"), ntree = 5L)
  expect_length(used, 4L)
  for (w in used) {
    expect_named(w, c("n", "b", "g_u", "g_v", "g_w"))
    by_var <- tapply(w, c("n", "b", "g", "g", "g"), sum)
    expect_equal(as.numeric(by_var), rep(1 / 3, 3L))
  }
})
