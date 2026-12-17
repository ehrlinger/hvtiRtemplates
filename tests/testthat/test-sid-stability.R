# sid-stability, run chunk by chunk from the installed file (helper-rf.R,
# helper-sid.R). Only the tests that fit SID skip on CRAN.

test_that("stab_ari is 1 for the same partition under any labels, and near 0 for an unrelated one", {
  h <- sid_stability_helpers_env()
  a <- rep(1:3, each = 10)
  expect_equal(h$stab_ari(a, a), 1)
  expect_equal(h$stab_ari(a, c("z", "x", "y")[a]), 1)
  expect_lt(abs(h$stab_ari(a, rep(1:3, 10))), 0.1)
})

test_that("stab_best_match lets two refit clusters take one label and leaves a label untaken", {
  h <- sid_stability_helpers_env()
  ref <- c(rep("A", 4), rep("B", 4), rep("C", 2))
  # Refit cluster 1 and 2 split A's patients; 3 holds B and C together.
  draw <- c(1, 1, 2, 2, 3, 3, 3, 3, 3, 3)
  out <- h$stab_best_match(draw, ref)
  expect_identical(out, c(rep("A", 4), rep("B", 6)))
  expect_false("C" %in% out)
})

test_that("stab_best_match breaks a tie by the reference label, not PAM's numbering", {
  h <- sid_stability_helpers_env()
  ref <- c("A", "A", "B", "B")
  # The single refit cluster overlaps A and B equally.
  expect_identical(h$stab_best_match(c(7, 7, 7, 7), ref), rep("A", 4))
  expect_identical(h$stab_best_match(c(2, 2, 2, 2), rev(ref)), rep("A", 4))
})

test_that("stab_jaccard is 0 for a group no refit cluster took", {
  h <- sid_stability_helpers_env()
  ref <- c("A", "A", "B", "B")
  expect_equal(h$stab_jaccard(c("A", "A", "A", "A"), ref, "B"), 0)
  expect_equal(h$stab_jaccard(c("A", "A", "A", "A"), ref, "A"), 0.5)
})

test_that("stab_coassoc is the share of labelings that pair two patients, and stab_pac counts the ambiguous pairs", {
  h <- sid_stability_helpers_env()
  labels <- cbind(c(1, 1, 2, 2), c(1, 1, 1, 2), c(1, 2, 2, 2), c(1, 1, 2, 2))
  co <- h$stab_coassoc(labels)
  expect_equal(diag(co), rep(1, 4))
  expect_equal(co, t(co))
  expect_equal(co[1, 2], 0.75)
  expect_equal(co[2, 3], 0.5)
  expect_equal(co[1, 4], 0)
  v <- co[upper.tri(co)]
  expect_equal(h$stab_pac(co), mean(v > 0.1 & v < 0.9))
  expect_equal(h$stab_pac(co, c(0, 1)), mean(v > 0 & v < 1))
})

test_that("stab_pct keeps a decimal under 1% and rounds halves up", {
  h <- sid_stability_helpers_env()
  expect_identical(h$stab_pct(2 / 369), "0.5%")
  expect_identical(h$stab_pct(9 / 40), "23%")
  expect_identical(h$stab_pct(0), "0%")
  expect_identical(h$stab_pct(NA), "-")
})

test_that("sid-stability refits the planted clusters, agrees with them and writes its handoff", {
  skip_on_cran()
  env <- sid_fit_first()
  sid_clusters_after(env)
  sid_stability_after(env)
  expect_identical(env$seeds, 101:103)
  expect_identical(nrow(env$stab$by_refit), 3L)
  # Three well-separated planted groups: every refit finds them.
  expect_true(all(env$stab$by_refit$ari_groups > 0.9))
  expect_true(all(env$stab$by_group$matched))
  expect_equal(dim(env$co), rep(length(env$.ids), 2L))
  out <- readRDS(env$set_path("estimates", "sid-stability.rds"))
  expect_identical(out$k, 3L)
  expect_identical(nrow(out$by_group), 9L)
  expect_null(out$drop)
  expect_false(any(grepl("^[0-9]+$", rownames(out$coassoc))))
})

test_that("sid-stability fills values from sid-fit's imputation cache and refuses one that no longer matches", {
  skip_on_cran()
  env <- sid_fit_first()
  sid_clusters_after(env)
  sid_stability_after(env)
  expect_false(anyNA(env$x_m[[1L]]))
  # The cached imputation, with one observed value changed, must not be used.
  path <- file.path(env$CACHE_DIR, "sid-fit-impute-1.rds")
  rec <- readRDS(path)
  imp <- rec$value
  done <- mice::complete(imp, 1)
  first <- which(!is.na(imp$data$b))[1L]
  imp$data$b[first] <- imp$data$b[first] + 100
  rec$value <- imp
  saveRDS(rec, path)
  expect_error(sid_stability_after(env), "does not match the rebuilt cohort")
  expect_true(is.data.frame(done))
})

test_that("DROP_VARS runs a second set of refits and TRACK reports a share per group", {
  skip_on_cran()
  d <- sid_data()
  d$trk <- as.integer(d$truth == 3L)
  env <- sid_fit_first(d)
  sid_clusters_after(env)
  choices <- utils::modifyList(sid_stability_choices, list(DROP_VARS = "e", TRACK = "trk"))
  sid_stability_after(env, choices)
  expect_identical(nrow(env$stab_drop$by_refit), 3L)
  expect_false(anyNA(env$stab$by_group$track[env$stab$by_group$matched]))
  out <- readRDS(env$set_path("estimates", "sid-stability.rds"))
  expect_identical(out$drop$vars, "e")
})

test_that("sid-stability refuses a DROP_VARS that sid-fit did not cluster on, and seeds that include sid-fit's", {
  skip_on_cran()
  env <- sid_fit_first()
  sid_clusters_after(env)
  expect_error(sid_stability_after(env, utils::modifyList(sid_stability_choices, list(DROP_VARS = "zz"))),
               "did not cluster on")
  expect_error(sid_stability_after(env, utils::modifyList(sid_stability_choices, list(SEED_OFFSET = 0))),
               "include sid-fit's own forest seed")
})

test_that("a refit that loses a group reports where its patients went", {
  skip_on_cran()
  env <- sid_fit_first()
  sid_clusters_after(env)
  sid_stability_after(env)
  # Every refit, at K, gives the patients of reported group C the label its group A patients carry.
  pm <- paste0("pm", env$K)
  lost <- lapply(env$refits, function(m) {
    a_label <- as.integer(names(which.max(table(m[env$ref_letter == "A", pm]))))
    m[env$ref_letter == "C", pm] <- a_label
    m
  })
  env$stab <- env$summarize_refits(lost)
  expect_false(any(env$stab$by_group$matched[env$stab$by_group$group == "C"]))
  expect_identical(colnames(env$stab$mapped), names(lost))
  src <- readLines(template_path("sid", "stability"), warn = FALSE)
  eval(parse(text = rf_chunk(src, "tbl-lost")), envir = env)  # nolint: object_usage_linter.
  expect_identical(env$.lost$Group, "C")
  expect_identical(env$.lost[["to A"]], "100%")
})

test_that("sid-stability refuses clusters rendered on an earlier sid.rds", {
  skip_on_cran()
  env <- sid_fit_first()
  sid_clusters_after(env)
  # A sid-fit rerun leaves new bytes in sid.rds while sid-clusters still holds the old checksum.
  path <- env$set_path("estimates", "sid.rds")
  saveRDS(utils::modifyList(readRDS(path), list(rerun = TRUE)), path)
  expect_error(sid_stability_after(env), "earlier sid.rds")
})

test_that("sid-stability refuses an imputation cache whose imputed values changed", {
  skip_on_cran()
  env <- sid_fit_first()
  sid_clusters_after(env)
  # Only an imputed cell moves: every observed value still agrees, so the fingerprint must catch it.
  path <- file.path(env$set_path("estimates", "sid.rds") |> dirname(), "sid-fit-impute-1.rds")
  rec <- readRDS(path)
  rec$value$imp$a[1, 1] <- rec$value$imp$a[1, 1] + 50
  saveRDS(rec, path)
  expect_error(sid_stability_after(env), "differ from the completed data")
})

test_that("with M = 2 a refit at sid-fit's seed rebuilds the reported clusters, and refits seed M forests apart", {
  skip_on_cran()
  env <- sid_fit_first(choices = utils::modifyList(sid_fit_choices, list(M = 2)))
  sid_clusters_after(env)
  sid_stability_after(env)
  expect_length(env$x_m, 2L)
  expect_identical(env$seeds, c(101L, 103L, 105L))
  # The refit code, run at sid-fit's own seed, must give sid-clusters' solution at every K:
  # the same M forests, the same averaging, the same PAM.
  e <- new.env(parent = env)
  e$refit_x <- env$x_m
  e$refit_ntree <- env$.s$ntree
  e$refit_reduce <- env$.s$sid_reduce
  e$refit_k <- env$.k_range
  e$refit_seed <- as.integer(env$.s$seed)
  lab <- eval(env$.refit_code, e)
  for (i in seq_along(env$.k_range)) {
    expect_equal(env$stab_ari(lab[, i], env$ref_pam[[as.character(env$.k_range[i])]]), 1,
                 info = paste("K =", env$.k_range[i]))
  }
})

# ---- #623: agreement with a reference assignment ------------------------------------------------

test_that("with a REFERENCE in sid-clusters, the refits are also measured against it, beside the rerun's own (#623)", {
  skip_on_cran()
  d <- sid_data()
  env <- sid_fit_first(d)
  # The reference moves ten patients of the first planted group into the second and leaves two unassigned,
  # so it is not the rerun's own solution and the two agreements must differ.
  grp <- c("Q", "R", "S")[d$truth]
  grp[1:10] <- "R"
  grp[149:150] <- NA
  sid_register_reference(env, grp)
  expect_warning(sid_clusters_after(env, utils::modifyList(sid_clusters_choices,
                                                           list(REFERENCE = list(dataset = "published", col = "grp")))),
                 "2 patients clustered here have no group in `published`")
  saved <- readRDS(env$set_path("estimates", "sid-clusters.rds"))
  # sid-clusters hands on each patient's reference group, by digest, NA where the reference has none.
  expect_identical(saved$clusters$reference, grp[match(env$sid_letters$ccfid, seq_along(grp))])
  sid_stability_after(env)
  expect_false(is.null(env$stab_ref))
  expect_setequal(unique(env$stab_ref$by_group$group), c("Q", "R", "S"))
  expect_identical(env$ref_assigned, 148L)
  # The refits recover the planted groups, which agree with the rerun better than with the moved reference.
  expect_true(all(env$stab_ref$by_refit$ari_groups < env$stab$by_refit$ari_groups))
  expect_true(all(env$stab_ref$by_refit$ari_groups > 0.7))
  # Group Q lost ten patients in the reference, so its overlap with every refit is below 1.
  q <- env$stab_ref$by_group[env$stab_ref$by_group$group == "Q", ]
  expect_true(all(q$jaccard < 1 & q$jaccard > 0.7))
  out <- readRDS(env$set_path("estimates", "sid-stability.rds"))
  expect_identical(out$reference$dataset, "published")
  expect_identical(out$reference$assigned, 148L)
  expect_identical(nrow(out$reference$by_group), 9L)
  # The reference dataset's digest is in the lineage this job records.
  sha <- vapply(env$.provenance_data, function(p) p$sha256, "")
  expect_true(any(vapply(env$.cl_read$lineage$data, function(p) p$sha256 %in% sha, NA)))
  expect_gt(length(unique(sha)), length(unique(vapply(env$.sid_read$lineage$data, function(p) p$sha256, ""))))
})

test_that("a REFERENCE with COLLAPSE measures the refits against the reference's collapsed groups", {
  skip_on_cran()
  d <- sid_data()
  env <- sid_fit_first(d)
  sid_register_reference(env, c("Q", "R", "S")[d$truth])
  sid_clusters_after(env, utils::modifyList(sid_clusters_choices,
                                            list(REFERENCE = list(dataset = "published", col = "grp"),
                                                 COLLAPSE = list(Z = c("Q", "R")))))
  sid_stability_after(env)
  expect_setequal(unique(env$stab_ref$by_group$group), c("S", "Z"))
  expect_true(all(env$stab_ref$by_refit$ari_groups > 0.9))
})

test_that("an older sid-clusters.rds, with no reference or PAM metric, refits as before", {
  skip_on_cran()
  env <- sid_fit_first()
  sid_clusters_after(env)
  path <- env$set_path("estimates", "sid-clusters.rds")
  old <- readRDS(path)
  old$pam_on <- NULL
  old$cluster_method <- NULL
  old$clusters$reference <- NULL
  saveRDS(old, path)
  sid_stability_after(env)
  expect_null(env$stab_ref)
  expect_identical(env$pam_on, "sid")
  expect_identical(env$cluster_method, "pam")
  expect_true(all(env$stab$by_refit$ari_groups > 0.9))
  expect_null(readRDS(env$set_path("estimates", "sid-stability.rds"))$reference)
})

# ---- #624: TRACK a level of a coded column ------------------------------------------------------

test_that("TRACK takes a level of a coded column and names it, and still takes a 0/1 column (#624)", {
  skip_on_cran()
  d <- sid_data()
  d$grade <- c(1L, 2L, 3L)[d$truth]
  d$trk <- as.integer(d$truth == 3L)
  env <- sid_fit_first(d)
  sid_clusters_after(env)
  sid_stability_after(env, utils::modifyList(sid_stability_choices, list(TRACK = list(var = "grade", level = 3))))
  expect_identical(env$track, as.integer(env$cohort$grade == 3L))
  expect_identical(env$.track_label, "grade = 3")
  tbl <- env$tbl_stability(env$stab)
  expect_true("grade = 3, reported" %in% names(tbl))
  # The binary form, as a study copy written before levels existed sets it.
  sid_stability_after(env, utils::modifyList(sid_stability_choices, list(TRACK = "trk")))
  expect_identical(env$.track_label, "trk")
  expect_identical(env$track, env$cohort$trk)
  bad <- function(track) sid_stability_after(env, utils::modifyList(sid_stability_choices, list(TRACK = track)))
  expect_error(bad(list(var = "grade", level = 7)), "TRACK's level, 7, is not a value of grade")
  expect_error(bad(list(var = "grade")), "TRACK must be NULL, a 0/1 column name")
  expect_error(bad("grade"), "a 0/1 or TRUE/FALSE column")
  # The ID column passes the level check, since the cohort keeps it, but its values would print
  # in the table headings and the figure: the display guard refuses it first.
  expect_error(bad(list(var = "ccfid", level = env$cohort$ccfid[[1L]])), "TRACK names ccfid, which identifies patients")
  expect_error(bad("ccfid"), "TRACK names ccfid, which identifies patients")
})

# ---- #622: progress through the refits ----------------------------------------------------------

test_that("the refits report done/total to the job's progress, counting only refits that fit (#622)", {
  skip_on_cran()
  env <- sid_fit_first()
  sid_clusters_after(env)
  labels <- sid_stability_labels
  before <- labels[seq_len(match("refits", labels) - 1L)]
  steps <- list()
  record <- function(unit) function(step, total) steps[[length(steps) + 1L]] <<- c(unit = unit, step = step, total = total)
  rf_skip_unless_stack(rf_template_packages("sid", "stability"))
  withr::local_pdf(NULL)
  rf_run("sid", "stability", before, env, sid_stability_choices)
  env$.job$progress <- record
  rf_run("sid", "stability", "refits", env, sid_stability_choices)
  expect_identical(vapply(steps, function(s) s[["step"]], ""), c("1", "2", "3"))
  expect_true(all(vapply(steps, function(s) s[["total"]] == "3" && s[["unit"]] == "refit", NA)))
  # Raising REPEATS reuses the three cached refits: only the two new ones count.
  steps <- list()
  env$REPEATS <- 5
  rf_run("sid", "stability", "refits", env)
  expect_identical(vapply(steps, function(s) s[["step"]], ""), c("1", "2"))
  expect_true(all(vapply(steps, function(s) s[["total"]] == "2", NA)))
})

# ---- #629: PAM on the profile distance ----------------------------------------------------------

test_that("sid-stability refits with the PAM metric sid-clusters used, and the profile metric rebuilds its solution (#629)", {
  skip_on_cran()
  env <- sid_fit_first()
  sid_clusters_after(env, utils::modifyList(sid_clusters_choices, list(PAM_ON = "profile")))
  expect_identical(readRDS(env$set_path("estimates", "sid-clusters.rds"))$pam_on, "profile")
  # PAM on the matrix itself: each patient's row of dissimilarities is a point.
  expect_identical(env$sid_pam$pm3$clustering, cluster::pam(env$sid$dist, 3L)$clustering)
  sid_stability_after(env)
  expect_identical(env$pam_on, "profile")
  e <- new.env(parent = env)
  e$refit_x <- env$x_m
  e$refit_ntree <- env$.s$ntree
  e$refit_reduce <- env$.s$sid_reduce
  e$refit_k <- env$.k_range
  e$refit_seed <- as.integer(env$.s$seed)
  lab <- eval(env$.refit_pam, e)
  for (i in seq_along(env$.k_range)) {
    expect_equal(env$stab_ari(lab[, i], env$ref_pam[[as.character(env$.k_range[i])]]), 1,
                 info = paste("K =", env$.k_range[i]))
  }
  expect_identical(readRDS(env$set_path("estimates", "sid-stability.rds"))$settings$pam_on, "profile")
})

test_that("the default refit code is unchanged, so refits cached before PAM_ON existed still load", {
  # cache_fit() keys on the code, so any change to the default's text would make every cached refit stale.
  src <- readLines(template_path("sid", "stability"), warn = FALSE)
  env <- new.env(parent = globalenv())
  env$pam_on <- "sid"
  env$cluster_method <- "pam"
  # sid-fit's settings as a sid.rds from before SID_ARGS records them, with no sid_args: the refit code must
  # be byte for byte the old one (#644).
  env$.s <- list(ntree = 500, sid_reduce = FALSE, seed = 1)
  chunk <- rf_chunk(src, "refits")
  eval(parse(text = chunk[grep("^\\.sid_args <- ", chunk):(grep("^run_refits <- ", chunk) - 1L)]), envir = env)
  expect_identical(env$.sid_args, list())
  expect_snapshot(cat(deparse(env$.refit_code), sep = "\n"))
})

# ---- #642: hierarchical clustering, as sidClustering() cuts it -----------------------------------

test_that("sid-stability refits with the hierarchical cut sid-clusters used, and it rebuilds that solution (#642)", {
  skip_on_cran()
  env <- sid_fit_first()
  sid_clusters_after(env, utils::modifyList(sid_clusters_choices, list(CLUSTER_METHOD = "hclust")))
  sid_stability_after(env)
  expect_identical(env$cluster_method, "hclust")
  expect_identical(env$.refit_pam, env$.refit_code_hclust)
  # The refit at sid-fit's own seed rebuilds sid-fit's distance, so its cut is the reported one, label for label.
  e <- new.env(parent = env)
  e$refit_x <- env$x_m
  e$refit_ntree <- env$.s$ntree
  e$refit_reduce <- env$.s$sid_reduce
  e$refit_k <- env$.k_range
  e$refit_seed <- as.integer(env$.s$seed)
  lab <- eval(env$.refit_pam, e)
  for (i in seq_along(env$.k_range)) {
    expect_identical(lab[, i], unname(env$ref_pam[[as.character(env$.k_range[i])]]), info = paste("K =", env$.k_range[i]))
  }
  # Cached under names of their own, so the PAM refits of the same seeds are kept apart.
  expect_true(all(file.exists(file.path(env$CACHE_DIR, sprintf("sid-stability-hclust-all-%d.rds", env$seeds)))))
  s <- readRDS(env$set_path("estimates", "sid-stability.rds"))$settings
  expect_identical(s$cluster_method, "hclust")
})

test_that("ORDER_BY orders every K's clusters by their median, and sid-stability lists its groups the same way", {
  skip_on_cran()
  env <- sid_fit_first()
  sid_clusters_after(env, utils::modifyList(sid_clusters_choices, list(ORDER_BY = "A")))
  # Matched ignoring case; the planted groups' medians of a are about -3, 0 and 3.
  by_a <- names(sort(tapply(env$sid_order_x, env$sid_letters$C3, stats::median, na.rm = TRUE)))
  expect_identical(env$sid_orders$pm3, by_a)
  expect_identical(env$.sizes$letter[env$.sizes$K == 3L], by_a)
  expect_identical(levels(env$.sil_d$letter), by_a)
  out <- readRDS(env$set_path("estimates", "sid-clusters.rds"))
  expect_identical(out$order_by, "A")
  expect_identical(out$group_order, by_a)
  # Tables and the Methods values are recorded for an ar report; SAVE_FIGURES = FALSE writes no figure to record.
  ex <- hvtiRtemplates:::.run_state$exhibits
  expect_setequal(names(ex), c("tbl-sizes", "tbl-lineage", "lineage-formed", "tbl-silhouette", "methods"))
  saved <- readRDS(file.path(env$.root, ex[["tbl-sizes"]]$file))
  expect_identical(saved$letter[saved$K == 3L], by_a)
  expect_match(hvtiRtemplates:::.run_state$methods$text, "listed by their median a, smallest first")
  expect_identical(readRDS(file.path(env$.root, ex[["methods"]]$file))$K, 3L)
  sid_stability_after(env)
  expect_identical(env$groups, by_a)
  expect_identical(unique(env$stab$by_group$group), by_a)
  ex <- hvtiRtemplates:::.run_state$exhibits
  expect_setequal(names(ex), c("agreement-text", "tbl-stability", "tbl-stability-by-k"))
  expect_identical(readRDS(file.path(env$.root, ex[["tbl-stability"]]$file))$group, by_a)
  expect_match(hvtiRtemplates:::.run_state$methods$text, "growing the clustering forests again 3 times")
})

test_that("ORDER_BY names a numeric column of the clustered data", {
  skip_on_cran()
  env <- sid_fit_first()
  run <- function(ob) sid_clusters_after(env, utils::modifyList(sid_clusters_choices, list(ORDER_BY = ob)))
  expect_error(run("zz"), "ORDER_BY, zz, is not a column of the clustered data")
  expect_error(run("f"), "names a numeric column; f is not")
  expect_error(run(c("a", "b")), "ORDER_BY names one column")
})

# ---- Stability in layers: clusters before COLLAPSE, across K, and patient subsamples ----------------

test_that("sid-clusters reports each cluster's share kept in one child at the next K", {
  skip_on_cran()
  env <- sid_fit_first()
  sid_clusters_after(env)
  lin <- env$sid_lineage
  expect_identical(sort(unique(lin$K)), 2:5)
  # Every K's clusters hold every patient once.
  expect_true(all(tapply(lin$n, lin$K, sum) == 150L))
  expect_true(all(is.na(lin$to_child[lin$K == 5L])) && all(is.na(lin$from_parent[lin$K == 2L])))
  inner <- lin$to_child[lin$K < 5L]
  expect_true(all(inner > 0 & inner <= 1))
  expect_identical(readRDS(file.path(env$.root, hvtiRtemplates:::.run_state$exhibits[["tbl-lineage"]]$file)), lin)
  # Each cluster new at a K is listed once, with shares of its patients from the K before that sum to 1.
  fm <- env$sid_formed
  born <- unlist(lapply(3:5, function(k) {
    setdiff(unique(env$sid_letters[[paste0("C", k)]]), unique(env$sid_letters[[paste0("C", k - 1L)]]))
  }))
  expect_setequal(unique(fm$cluster), born)
  expect_true(all(abs(tapply(fm$share, fm$cluster, sum) - 1) < 1e-12))
  expect_true(all(tapply(fm$patients, fm$cluster, sum) == tapply(fm$n, fm$cluster, `[`, 1L)))
})

test_that("with COLLAPSE the refits also measure each cluster, and subsamples measure clusters on the patients drawn", {
  skip_on_cran()
  env <- sid_fit_first()
  sid_clusters_after(env)
  two <- sort(unique(env$sid_letters$C3))[1:2]
  expect_warning(sid_clusters_after(env, utils::modifyList(sid_clusters_choices, list(COLLAPSE = list(Z = two)))),
                 "COLLAPSE merges this render's own letters")
  sid_stability_after(env, utils::modifyList(sid_stability_choices, list(BOOT_REPEATS = 2)))
  expect_true(env$collapsed)
  expect_setequal(env$clusters, unique(env$sid_cl$clusters$cluster))
  expect_setequal(unique(env$stab_cl$by_group$group), env$clusters)
  # The planted clusters come back from other seeds and from other patients.
  expect_true(all(env$stab_cl$by_group$jaccard > 0.8))
  expect_true(all(env$stab_boot_cl$by_group$jaccard > 0.8))
  expect_setequal(unique(env$stab_boot$by_group$group), c("Z", setdiff(env$clusters, two)))
  # Each subsample holds 80% of the 150 patients; the others are not measured.
  expect_true(all(lengths(env$boot_rows) == 120L))
  expect_true(all(colSums(!is.na(env$stab_boot$mapped)) == 120L))
  expect_true(all(file.exists(file.path(env$CACHE_DIR, sprintf("sid-stability-sub80-%d.rds", env$boot_seeds)))))
  expect_setequal(unique(env$.by_k$sample), c("seeds", "patients"))
  expect_setequal(unique(env$.by_k$k), 2:5)
  ex <- hvtiRtemplates:::.run_state$exhibits
  expect_true(all(c("tbl-stability-clusters", "tbl-coassoc-clusters", "tbl-stability-by-k", "tbl-boot") %in% names(ex)))
  boot <- readRDS(file.path(env$.root, ex[["tbl-boot"]]$file))
  expect_setequal(boot$level_of, c("group", "cluster"))
  out <- readRDS(env$set_path("estimates", "sid-stability.rds"))
  expect_identical(out$subsamples$fraction, 0.8)
  # The Methods paragraph and the ARI value name the subsamples, so a report quoting them describes them.
  expect_match(hvtiRtemplates:::.run_state$methods$text, "2 random subsamples of 80% of the patients")
  val <- readRDS(file.path(env$.root, ex[["agreement-text"]]$file))
  expect_identical(val$boot_draws, 2)
  expect_equal(val$boot_ari_median, stats::median(env$stab_boot$by_refit$ari_groups))
  expect_identical(out$settings$boot_repeats, 2)
})

test_that("without COLLAPSE or subsamples the new sections stay empty", {
  skip_on_cran()
  env <- sid_fit_first()
  sid_clusters_after(env)
  sid_stability_after(env)
  expect_false(env$collapsed)
  expect_null(env$stab_cl)
  expect_null(env$refits_boot)
  expect_identical(unique(env$.by_k$sample), "seeds")
  expect_no_match(hvtiRtemplates:::.run_state$methods$text, "subsamples")
  # The four optional checks are off by default, and grow nothing.
  for (v in c("stab_alt", "refits_sf", "refits_imp", ".alt_k")) expect_false(exists(v, envir = env, inherits = FALSE), info = v)
  expect_setequal(list.files(env$CACHE_DIR, "^sid-stability-.*[.]rds$"), sprintf("sid-stability-all-%d.rds", env$seeds))
  out <- readRDS(env$set_path("estimates", "sid-stability.rds"))
  for (f in c("alt_groups", "alt_groups_k", "size_free", "impute")) expect_null(out[[f]], info = f)
})

test_that("BOOT_REPEATS and BOOT_FRACTION are checked", {
  skip_on_cran()
  env <- sid_fit_first()
  sid_clusters_after(env)
  expect_error(sid_stability_after(env, utils::modifyList(sid_stability_choices, list(BOOT_REPEATS = 1))),
               "BOOT_REPEATS must be 0")
  too_big <- utils::modifyList(sid_stability_choices, list(BOOT_REPEATS = 2, BOOT_FRACTION = 1))
  expect_error(sid_stability_after(env, too_big), "BOOT_FRACTION must be a whole percentage")
  # 0.804 would share 0.8's cache name, sub80, and stop on its stale cache.
  near <- utils::modifyList(sid_stability_choices, list(BOOT_REPEATS = 2, BOOT_FRACTION = 0.804))
  expect_error(sid_stability_after(env, near), "BOOT_FRACTION must be a whole percentage")
})

test_that("a subsample that drew none of a cluster's patients is left out of that cluster's summary", {
  skip_on_cran()
  env <- sid_fit_first()
  sid_clusters_after(env)
  sid_stability_after(env)
  gone <- env$clusters[1L]
  rows <- which(env$ref_letter != gone)
  # Two draws: one without any of `gone`'s patients, one holding everyone.
  lab <- list(`1` = env$refits[[1L]][rows, , drop = FALSE], `2` = env$refits[[1L]])
  st <- env$summarize_refits(lab, env$ref_letter, env$ref_letter, rows = list(`1` = rows, `2` = seq_along(env$ref_letter)))
  miss <- st$by_group[st$by_group$group == gone, ]
  expect_true(is.na(miss$jaccard[miss$seed == 1L]) && is.na(miss$matched[miss$seed == 1L]))
  expect_false(is.na(miss$jaccard[miss$seed == 2L]))
  tab <- env$stab_jac_tab(st, env$clusters, env$ref_letter)
  expect_identical(tab$refits[tab$level == gone], 1L)
  expect_identical(tab$jaccard_median[tab$level == gone], miss$jaccard[miss$seed == 2L])
  expect_true(all(tab$refits[tab$level != gone] == 2L))
})

test_that("ALT_COLLAPSE and ALT_K measure other groupings on the same refits and subsamples, growing nothing", {
  skip_on_cran()
  env <- sid_fit_first()
  sid_clusters_after(env)
  at_k <- sort(unique(env$sid_letters$C3))
  at_4 <- sort(unique(env$sid_letters$C4))
  alt <- list(J = at_k[1:2])
  alt_k <- list(first = list(P = at_4[1:2]), second = list(Q = at_4[2:3], R = at_4[c(1, 4)]))
  sid_stability_after(env, utils::modifyList(sid_stability_choices,
                                             list(ALT_COLLAPSE = alt, ALT_K = alt_k, ALT_K_K = 4L, BOOT_REPEATS = 2)))
  expect_setequal(unique(env$alt_group), c("J", at_k[3]))
  expect_setequal(unique(env$stab_alt$by_group$group), c("J", at_k[3]))
  expect_identical(nrow(env$stab_alt$by_refit), 3L)
  expect_setequal(unique(env$.alt$sample), c("seeds", "patients"))
  expect_setequal(unique(env$.alt_k$grouping), c("first", "second"))
  expect_true(all(env$.alt_k$k == 4L))
  expect_setequal(env$.alt_k$level[env$.alt_k$grouping == "second"], c("Q", "R"))
  # No refit is grown for either: the only refit caches are the seeds' and the subsamples'.
  caches <- list.files(env$CACHE_DIR, "^sid-stability-.*[.]rds$")
  expect_setequal(caches, c(sprintf("sid-stability-all-%d.rds", env$seeds), sprintf("sid-stability-sub80-%d.rds", env$boot_seeds)))
  ex <- hvtiRtemplates:::.run_state$exhibits
  expect_true(all(c("tbl-alt-groups", "tbl-alt-k") %in% names(ex)))
  out <- readRDS(env$set_path("estimates", "sid-stability.rds"))
  expect_identical(out$alt_groups$groups, alt)
  expect_false(is.null(out$alt_groups$subsamples))
  expect_identical(out$alt_groups_k$k, 4L)
  expect_identical(out$settings$alt_k, alt_k)
})

test_that("ALT_COLLAPSE and ALT_K are checked before any refit grows", {
  skip_on_cran()
  env <- sid_fit_first()
  sid_clusters_after(env)
  at_k <- sort(unique(env$sid_letters$C3))
  run <- function(...) sid_stability_after(env, utils::modifyList(sid_stability_choices, list(...)))
  expect_error(run(ALT_COLLAPSE = list(J = c(at_k[1], "ZZ"))), "ALT_COLLAPSE names letters that are not clusters")
  expect_error(run(ALT_COLLAPSE = list(J = at_k[1:2], L = at_k[2:3])), "puts a letter in two groups")
  expect_error(run(ALT_COLLAPSE = list(at_k[1:2])), "each with its own name")
  # A group named for a letter it leaves alone would take that letter's patients.
  expect_error(run(ALT_COLLAPSE = stats::setNames(list(at_k[1:2]), at_k[3])), "after a letter it leaves alone")
  expect_error(run(ALT_K = list(p = list(P = at_k[1:2])), ALT_K_K = 9L), "ALT_K_K must be one of the K")
  expect_error(run(ALT_K = list(list(P = at_k[1:2])), ALT_K_K = 3L), "ALT_K must be a list of groupings")
  expect_length(list.files(env$CACHE_DIR, "^sid-stability-"), 0L)
})

test_that("SIZE_FREE_N refits size-adjusted inputs and compares each with its twin", {
  skip_on_cran()
  d <- sid_data()
  withr::with_seed(7, d$size <- exp(stats::rnorm(nrow(d), 0, 0.3)))
  # A positive input that carries body size, as an indexed measurement does.
  d$a <- exp(d$a / 2) * d$size
  env <- sid_fit_first(d)
  sid_clusters_after(env)
  sid_stability_after(env, utils::modifyList(sid_stability_choices,
                                             list(SIZE_FREE_N = 2, SIZE_VAR = "size", SIZE_FREE_VARS = "a", SIZE_FREE_K = 4L)))
  expect_identical(env$sf_seeds, env$seeds[1:2])
  expect_identical(names(env$refits_sf), as.character(env$seeds[1:2]))
  expect_true(all(file.exists(file.path(env$CACHE_DIR, sprintf("sid-stability-sizefree-%d.rds", env$sf_seeds)))))
  # The adjusted input is uncorrelated with log body size; the others are untouched.
  sf <- env$x_sf[[1L]]
  expect_lt(abs(stats::cor(sf$a, log(env$cohort$size))), 1e-8)
  expect_identical(sf$b, env$x_m[[1L]]$b)
  expect_setequal(unique(env$.sf_out$inputs), c("as they are", "size-adjusted"))
  expect_true(all(env$.sf_out$k == 4L))
  expect_true(all(c(env$.e_tw, env$.e_sf) >= 0 & c(env$.e_tw, env$.e_sf) <= 1))
  out <- readRDS(env$set_path("estimates", "sid-stability.rds"))
  expect_identical(out$size_free$vars, "a")
  expect_identical(out$size_free$k, 4L)
  expect_match(hvtiRtemplates:::.run_state$methods$text, "2 refits again with 1 inputs .* logarithm of size")
  expect_true("tbl-size-free" %in% names(hvtiRtemplates:::.run_state$exhibits))
})

test_that("SIZE_FREE_N's choices are checked before any refit grows", {
  skip_on_cran()
  d <- sid_data()
  d$size <- 1 + seq_len(nrow(d)) / nrow(d)
  env <- sid_fit_first(d)
  sid_clusters_after(env)
  run <- function(...) sid_stability_after(env, utils::modifyList(sid_stability_choices, list(SIZE_FREE_N = 2, ...)))
  expect_error(run(SIZE_VAR = "size"), "needs SIZE_FREE_VARS")
  expect_error(run(SIZE_FREE_VARS = "a"), "needs SIZE_VAR")
  expect_error(run(SIZE_VAR = "truth2", SIZE_FREE_VARS = "a"), "SIZE_VAR must name a numeric cohort column")
  # rnorm inputs go below zero, and a log needs positive values.
  expect_error(run(SIZE_VAR = "size", SIZE_FREE_VARS = "b"), "never negative")
  expect_error(run(SIZE_VAR = "size", SIZE_FREE_VARS = "zz"), "did not cluster on")
  expect_error(run(SIZE_VAR = "size", SIZE_FREE_VARS = "b", SIZE_FREE_K = 9L), "SIZE_FREE_K must be NULL or one of")
  expect_error(sid_stability_after(env, utils::modifyList(sid_stability_choices, list(SIZE_FREE_N = 4))),
               "cannot exceed REPEATS")
  expect_length(list.files(env$CACHE_DIR, "^sid-stability-"), 0L)
})

test_that("IMPUTE_N redraws sid-fit's mice imputation by seed alone and compares each draw with its twin", {
  skip_on_cran()
  env <- sid_fit_first()
  sid_clusters_after(env)
  expect_no_warning(sid_stability_after(env, utils::modifyList(sid_stability_choices, list(IMPUTE_N = 1))),
                    message = "logged events")
  expect_identical(env$imp_seeds, matrix(5001L, 1L, 1L))
  expect_true(file.exists(file.path(env$CACHE_DIR, "sid-stability-mice-5001.rds")))
  expect_true(file.exists(file.path(env$CACHE_DIR, sprintf("sid-stability-imputed5000-%d.rds", env$seeds[1L]))))
  expect_identical(env$tw_seeds, env$seeds[1L])
  # Only imputed cells change, and a new seed changes some of them.
  expect_gt(env$.moved, 0)
  na <- is.na(env$x)
  expect_identical(env$x_imp[[1L]][[1L]]$b, env$x_m[[1L]]$b)
  expect_false(anyNA(env$x_imp[[1L]][[1L]]))
  expect_length(env$.ari_imp, 1L)
  expect_length(env$.ari_seed, 1L)
  expect_setequal(unique(env$.imp_out$imputation), c("sid-fit's", "new"))
  # The call is sid-fit's: run at sid-fit's own seed, it gives back sid-fit's imputation exactly.
  again <- evalq(cache_fit("check-again", .impute_mice, seed = .s$seed, dir = CACHE_DIR, refit = TRUE), env)
  expect_identical(as.data.frame(mice::complete(again, 1))[env$sid$vars], env$x_m[[1L]], ignore_attr = TRUE)
  out <- readRDS(env$set_path("estimates", "sid-stability.rds"))
  expect_identical(out$impute$method, "mice")
  expect_identical(out$settings$impute_n, 1)
  expect_match(hvtiRtemplates:::.run_state$methods$text, "1 refits on new imputations")
  expect_true("tbl-impute" %in% names(hvtiRtemplates:::.run_state$exhibits))
})

test_that("IMPUTE_N redraws a forest imputation with M > 1, M new imputations per draw", {
  skip_on_cran()
  env <- sid_fit_first(choices = utils::modifyList(sid_fit_choices, list(IMPUTE = "forest", M = 2)))
  sid_clusters_after(env)
  sid_stability_after(env, utils::modifyList(sid_stability_choices, list(IMPUTE_N = 1)))
  expect_identical(env$imp_seeds, matrix(5001:5002, 1L, 2L))
  expect_true(all(file.exists(file.path(env$CACHE_DIR, sprintf("sid-stability-forest-%d.rds", 5001:5002)))))
  expect_length(env$x_imp[[1L]], 2L)
  expect_identical(env$.logged, c(0L, 0L))
  out <- readRDS(env$set_path("estimates", "sid-stability.rds"))
  expect_identical(out$impute$method, "forest")
})

test_that("IMPUTE_N's choices are checked before any refit grows", {
  skip_on_cran()
  env <- sid_fit_first()
  sid_clusters_after(env)
  run <- function(...) sid_stability_after(env, utils::modifyList(sid_stability_choices, list(...)))
  expect_error(run(IMPUTE_N = 2), "at most REPEATS / 2")
  # sid-fit's SEED is 1, so an offset of 0 makes the first new imputation sid-fit's own.
  expect_error(run(IMPUTE_N = 1, IMPUTE_SEED_OFFSET = 0), "include sid-fit's own imputation seed")
  expect_error(run(IMPUTE_N = 0.5), "IMPUTE_N must be 0 or a whole number")
  expect_length(list.files(env$CACHE_DIR, "^sid-stability-"), 0L)
})

test_that("mice's logged-events warnings are muffled and reported as one line, the same from the cache", {
  skip_on_cran()
  d <- sid_data()
  # A copy of b: mice sets it aside as collinear, and logs that each time it runs.
  d$g <- 2 * d$b
  # sid-fit's own mice run warns as well; that is sid-fit's, not this job's.
  expect_warning(env <- sid_fit_first(d, utils::modifyList(sid_fit_choices, list(VARS = c("a", "b", "c", "e", "f", "g")))),
                 "Number of logged events")
  sid_clusters_after(env)
  choices <- utils::modifyList(sid_stability_choices, list(IMPUTE_N = 1))
  out <- NULL
  expect_no_warning(out <- utils::capture.output(sid_stability_after(env, choices)), message = "logged events")
  expect_gt(env$.logged, 0L)
  expect_length(grep("^mice logged events in 1 of the 1 new imputations", out), 1L)
  # A second render reads the imputation from its cache, and still counts its events.
  again <- utils::capture.output(sid_stability_after(env, choices))
  expect_identical(grep("^mice logged events", again, value = TRUE), grep("^mice logged events", out, value = TRUE))
})

test_that("an ALT_COLLAPSE group named for one of its own letters keeps both rows in the imputation report (#880)", {
  skip_on_cran()
  env <- sid_fit_first()
  sid_clusters_after(env)
  at_k <- sort(unique(env$sid_letters$C3))
  alt <- stats::setNames(list(at_k[1:2]), at_k[1])
  sid_stability_after(env, utils::modifyList(sid_stability_choices, list(ALT_COLLAPSE = alt, IMPUTE_N = 1)))
  merged <- paste0(at_k[1], " (alternative)")
  for (who in c("sid-fit's", "new")) {
    lev <- env$.imp_out$level[env$.imp_out$imputation == who]
    expect_setequal(lev, c(at_k, merged))
  }
  saved <- readRDS(file.path(env$.root, hvtiRtemplates:::.run_state$exhibits[["tbl-impute"]]$file))
  expect_true(all(c(at_k[1], merged) %in% saved$level))
  expect_identical(sum(saved$level == merged), 2L)
})

test_that("SIZE_VAR must be finite and must vary, checked before any refit grows (#880)", {
  skip_on_cran()
  d <- sid_data()
  d$a <- exp(d$a)
  d$size_inf <- c(Inf, rep(1.5, nrow(d) - 1L))
  d$size_flat <- 1.5
  env <- sid_fit_first(d)
  sid_clusters_after(env)
  run <- function(v) {
    sid_stability_after(env, utils::modifyList(sid_stability_choices,
                                               list(SIZE_FREE_N = 2, SIZE_VAR = v, SIZE_FREE_VARS = "a")))
  }
  expect_error(run("size_inf"), "SIZE_VAR must name a numeric cohort column, finite and positive")
  expect_error(run("size_flat"), "SIZE_VAR does not vary")
  expect_length(list.files(env$CACHE_DIR, "^sid-stability-"), 0L)
})

test_that("IMPUTE_SEED_OFFSET must give seeds within R's integer range (#880)", {
  skip_on_cran()
  env <- sid_fit_first()
  sid_clusters_after(env)
  run <- function(o) sid_stability_after(env, utils::modifyList(sid_stability_choices, list(IMPUTE_N = 1, IMPUTE_SEED_OFFSET = o)))
  expect_error(run(Inf), "IMPUTE_SEED_OFFSET must be a whole number")
  expect_error(run(.Machine$integer.max), "past R's largest integer")
  expect_length(list.files(env$CACHE_DIR, "^sid-stability-"), 0L)
})
