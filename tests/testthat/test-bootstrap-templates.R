# The bootstrap reports read a bag their runner saved, not data. The data
# contract reaches them through the bag's lineage: the runner reads its rows
# with read_job_data() and saves the selection, and the report prints it.

# ---- the runners ---------------------------------------------------------------

test_that("every runner reads through read_job_data(), keeps the ID out, and saves the selection", {
  runner_text <- function(prefix) {
    code <- parse(file = hvtiRtemplates:::.runner_template(prefix), keep.source = FALSE)
    paste(vapply(code, function(e) paste(deparse(e, width.cutoff = 500L), collapse = " "), ""), collapse = "\n")
  }
  for (prefix in boot_all) {
    expect_true(nzchar(hvtiRtemplates:::.runner_template(prefix)), info = prefix)
    # add_job() substitutes these, so each appears exactly once.
    src <- readLines(hvtiRtemplates:::.runner_template(prefix), warn = FALSE)
    expect_length(grep("^SUBJECT\\s+<- ", src), 1L)
    expect_length(grep("^TYPE\\s+<- ", src), 1L)
  }
  for (prefix in boot_thin) {
    text <- runner_text(prefix)
    expect_match(text, "hvtiRtemplates::read_job_data(cfg, dataset = DATASET, analysis_set = ANALYSIS_SET, where = WHERE,",
                 fixed = TRUE, info = prefix)
    expect_match(text, "selection <- attr(job$record, \"selection\")", fixed = TRUE, info = prefix)
    lineage <- paste("attr(bag, \"hvti_provenance\") <- list(data = list(job$provenance), artifacts = list(),",
                     "analysis = NULL, cohort = NULL, selection = selection)")
    expect_match(text, lineage, fixed = TRUE, info = prefix)
    # Only the model's columns reach the screen, never job$data whole.
    expect_match(text, "d <- job$data[all.vars(model)]", fixed = TRUE, info = prefix)
    expect_false(grepl("boot_select\\(job\\$data", text), info = prefix)
  }
  # bh screens hz's rows, rebuilt from hz.rds as hm's selection runner rebuilds
  # them, and the candidates that runner saved in hm-selection.rds. The bag
  # carries hz's selection and both hand-offs in its lineage.
  bh <- runner_text("bh")
  expect_match(bh, "hz_read <- hvtiRtemplates:::.read_handoff(file.path(set_dir, \"hz.rds\"), \"hazard-shape-model\",",
               fixed = TRUE)
  expect_match(bh, "up <- hvtiRtemplates:::.read_upstream_job_data(cfg, hz_read$lineage, list(), source = \"hz.rds\")",
               fixed = TRUE)
  expect_match(bh, "sel_read <- hvtiRtemplates:::.read_handoff(file.path(set_dir, \"hm-selection.rds\"), \"selection\",",
               fixed = TRUE)
  expect_match(bh, "hvtiRtemplates:::.check_selection_hz(sel_read$lineage, hz_read$record)", fixed = TRUE)
  expect_match(bh, "artifacts = c(hz_read$lineage$artifacts, list(hz_read$record), list(sel_read$record))", fixed = TRUE)
  expect_match(bh, "cohort = NULL, selection = selection)", fixed = TRUE)
  # Only the model's columns reach the screen, never the rows whole.
  expect_match(bh, "dd <- hvtiRutilities::covariates_to_numeric(d[unique(c(start_col, time_col, event_col, weight_col, pool))], pool)",
               fixed = TRUE)
  expect_false(grepl("(hazard|hzr_bootstrap)\\((d|up\\$job_data\\$data)\\b", bh))
  expect_false(grepl("data = d\\b", bh))
  # A hazard bag is written by hand: its boot field takes four fields of the
  # result, and not `scope`, whose formulas carry the environment they were
  # written in.
  bh_src <- paste(readLines(hvtiRtemplates:::.runner_template("bh"), warn = FALSE), collapse = "\n")
  expect_match(bh_src, 'boot = bs[c("replicates", "summary", "n_success", "n_failed")]', fixed = TRUE)
})

test_that("every study choice in a runner is marked EDIT", {
  # A runner is a job the author edits, so its study choices carry the same
  # markers a template's do. Every setting assigned in capitals, other than the
  # set markers add_job() writes, sits under a comment block holding one.
  tok <- paste0("ED", "IT", ":")
  for (prefix in c(boot_all, "hm")) {
    src <- readLines(hvtiRtemplates:::.runner_template(prefix), warn = FALSE)
    settings <- setdiff(grep("^[A-Z_]+ +<- ", src), grep("^(SUBJECT|TYPE) +<- ", src))
    expect_gt(length(settings), 0L)
    for (at in settings) {
      block <- rev(src[seq_len(at - 1L)])
      block <- block[seq_len(match(TRUE, !grepl("^(#|[A-Z_]+ +<- )", block), nomatch = length(block) + 1L) - 1L)]
      expect_true(any(grepl(tok, block, fixed = TRUE)), info = paste(prefix, src[[at]]))
    }
    # The corpus rule every template follows: no study, path or dataset name.
    expect_false(any(grepl("/studies/|preserve_root|lv_function|built[.]sas7bdat", src)), info = prefix)
  }
})

test_that("the bh runner refuses a TemporalHazard below 1.3.2 before it reads anything", {
  boot_skip_unless_stack("bh")
  root <- rf_study(rf_mrn_data(id = "ccfid"))
  env <- new.env(parent = globalenv())
  testthat::with_mocked_bindings(
    expect_error(boot_run_runner("bh", root, env, list(FINISHED = TRUE)),
                 "^This runner needs TemporalHazard >= 1[.]3[.]2; 1[.]3[.]1 is installed"),
    packageVersion = function(pkg, ...) package_version("1.3.1"), .package = "utils"
  )
  expect_false(exists("cfg", envir = env, inherits = FALSE))
})

# ---- #203: no bag or report carries a patient identifier ------------------------

test_that(".check_bag_identifiers() passes a bag of replicates and settings", {
  job <- list(provenance = list(sha256 = "abc"), data = data.frame(age = 1:3))
  bag <- boot_hazard_chunk(1L, job, selection = list(id = "id", key = "id"))
  expect_true(hvtiRtemplates:::.check_bag_identifiers(bag, "id"))
  expect_true(hvtiRtemplates:::.check_bag_identifiers(bag, "ccfid"))
  # A formula written in the global environment is saved by reference only.
  bag$scope <- list(early = stats::as.formula("~ age", env = globalenv()))
  expect_true(hvtiRtemplates:::.check_bag_identifiers(bag, "ccfid"))
})

test_that(".check_bag_identifiers() searches the carried lineage, and skips unforced promises", {
  job <- list(provenance = list(sha256 = "abc"), data = data.frame(age = 1:3))
  bag <- boot_hazard_chunk(1L, job)
  rows <- data.frame(MRN = 7350000001 + 0:2)
  # The bag's own lineage is searched: rows put under any field are found,
  # while the selection's field names, `id` among them, are not matched.
  lined <- bag
  attr(lined, "hvti_provenance")$analysis <- list(rows = rows)
  expect_error(hvtiRtemplates:::.check_bag_identifiers(lined, "ccfid"),
               "bag, attribute hvti_provenance\\$analysis\\$rows\\$MRN")
  attr(lined, "hvti_provenance")$analysis <- NULL
  attr(lined, "hvti_provenance")$selection$extra <- rows
  expect_error(hvtiRtemplates:::.check_bag_identifiers(lined, "ccfid"),
               "bag, attribute hvti_provenance\\$selection\\$extra\\$MRN")
  # Only the bag's own lineage is skipped; one attached deeper is searched.
  nested <- structure(list(1), hvti_provenance = list(rows = rows))
  expect_error(hvtiRtemplates:::.check_bag_identifiers(c(bag, list(inner = nested)), "ccfid"),
               "bag\\$inner, attribute hvti_provenance\\$rows\\$MRN")
  # Reading a promise would evaluate it, so an unforced one is left alone: this
  # one would stop, and the stop would be reported as an unreadable binding.
  env <- new.env(parent = globalenv())
  delayedAssign("d", stop("forced"), assign.env = env)
  lazy <- stats::as.formula("~ age", env = env)
  expect_true(hvtiRtemplates:::.check_bag_identifiers(c(bag, list(scope = lazy)), "ccfid"))
  # An active binding is reported and never evaluated.
  active <- new.env(parent = globalenv())
  makeActiveBinding("d", function() stop("evaluated"), active)
  expect_error(hvtiRtemplates:::.check_bag_identifiers(c(bag, list(scope = stats::as.formula("~ age", env = active))), "ccfid"),
               "bag\\$scope, attribute [.]Environment: d \\(an active binding, not read\\)")
  # A binding that cannot be read is reported, never taken for a pass.
  broken <- new.env(parent = globalenv())
  broken$x <- quote(expr = )
  expect_error(hvtiRtemplates:::.check_bag_identifiers(c(bag, list(scope = stats::as.formula("~ age", env = broken))), "ccfid"),
               "bag\\$scope, attribute [.]Environment: x \\(unreadable: ")
})

test_that(".check_bag_identifiers() stops on rows saved in a bag, wherever they sit", {
  job <- list(provenance = list(sha256 = "abc"), data = data.frame(age = 1:3))
  bag <- boot_hazard_chunk(1L, job)
  rows <- data.frame(MRN = 7350000001 + 0:2, age = 1:3)
  holds <- "^The bootstrap bag holds patient-level data: "
  # A field, under the job's ID or under MRN and eMRN whatever the ID.
  expect_error(hvtiRtemplates:::.check_bag_identifiers(c(bag, list(rows = rows)), "ccfid"), paste0(holds, "bag\\$rows\\$MRN"))
  expect_error(hvtiRtemplates:::.check_bag_identifiers(c(bag, list(rows = data.frame(randid = 1:3))), "randid"),
               "bag\\$rows\\$randid")
  expect_error(hvtiRtemplates:::.check_bag_identifiers(c(bag, list(ids = list(emrn = 1:3))), "ccfid"), "bag\\$ids\\$emrn")
  # A formula or a function whose environment holds the runner's data, as a
  # hazard result's `scope` does when a runner written as a function saves it.
  scoped <- local({
    d <- rows
    ~ age
  })
  expect_error(hvtiRtemplates:::.check_bag_identifiers(c(bag, list(scope = list(early = scoped))), "ccfid"),
               "bag\\$scope\\$early, attribute [.]Environment: d\\$MRN")
  fun <- local({
    d <- rows
    function() d
  })
  expect_error(hvtiRtemplates:::.check_bag_identifiers(c(bag, list(f = fun)), "ccfid"),
               "bag\\$f, a function's environment: d\\$MRN")
  expect_error(hvtiRtemplates:::.check_bag_identifiers(c(bag, list(m = as.matrix(rows))), "ccfid"), "bag\\$m\\$MRN")
})

test_that("each report stops on a bag that holds the runner's rows", {
  skip_on_cran()
  data <- rf_mrn_data()
  for (prefix in boot_thin) {
    boot_skip_unless_stack(prefix)
    root <- rf_study(data)
    dir <- boot_run_runner(prefix, root, new.env(parent = globalenv()))
    bag <- readRDS(file.path(dir, paste0(prefix, ".rds")))
    bag$rows <- data
    saveRDS(bag, file.path(dir, paste0(prefix, ".rds")))
    expect_error(boot_report(prefix, boot_env(root), c("set", "edit-study-choices", "load", "tbl-data")),
                 paste0("^The bootstrap bag ", prefix, "[.]rds holds patient-level data: bag\\$rows\\$MRN"), info = prefix)
  }
  # bh searches every chunk, not only the first, whose fields the pooled bag keeps.
  boot_skip_unless_stack("bh")
  root <- rf_study(data)
  job <- hvtiRtemplates::read_job_data(hvtiRutilities::study_config(root), id_col = "ccfid")
  scope <- local({
    d <- job$data
    ~ age
  })
  boot_save_chunks(root, list(boot_hazard_chunk(1L, job), boot_hazard_chunk(2L, job, extra = list(scope = scope))))
  expect_error(boot_report("bh", boot_env(root), c("set", "edit-study-choices", "load", "tbl-data"),
                           list(EXPECT_BOOT = 4L, EXPECT_CHUNKS = 2L)),
               "^The bootstrap bag bh[.]chunk02[.]rds holds patient-level data: bag\\$scope, attribute [.]Environment: d\\$mrn")
})

test_that("bc's narration states what the BASE workaround does and costs, not that a term can be forced", {
  # Neither boot_select() nor fit_cox() can force a term; the runner names a
  # screened candidate as the base instead, which removes it from the frequency
  # tables (#186).
  text <- paste(readLines(template_path("bc"), warn = FALSE), collapse = " ")
  text <- gsub("\\s+", " ", text)
  expect_false(grepl("Force at least one term", text, fixed = TRUE))
  expect_match(text, "can force a term into a Cox model", fixed = TRUE)
  expect_match(text, "take that variable out of every frequency table", fixed = TRUE)
  expect_match(text, "The cost is the missing frequency", fixed = TRUE)
})

test_that("bh's default CLUSTERS names nothing, and an empty list reports no clusters instead of stopping", {
  # The old default named early.age and early.ln_age, terms a small pool may
  # never carry; boot_clusters() refuses a name no replicate has, so a fresh job
  # stopped at the cluster table (#188).
  boot_skip_unless_stack("bh")
  src <- readLines(template_path("bh"), warn = FALSE)
  choices <- parse(text = rf_chunk(src, "edit-study-choices"), keep.source = FALSE)
  assigns <- vapply(choices, function(e) {
    if (is.call(e) && identical(e[[1L]], quote(`<-`)) && is.name(e[[2L]])) as.character(e[[2L]]) else ""
  }, character(1L))
  expect_identical(sum(assigns == "CLUSTERS"), 1L)
  default <- eval(choices[[which(assigns == "CLUSTERS")]][[3L]], new.env())
  expect_length(default, 0L)
  # A commented example is left for the author.
  expect_true(any(grepl("^#\\s*CLUSTERS <- list\\(", src)))

  env <- new.env(parent = globalenv())
  env$boot_clusters <- hvtiRbootstrap::boot_clusters
  env$CLUSTERS <- default
  env$coefs <- matrix(c(1, NA, 2, 3), 2L, dimnames = list(NULL, c("early.age", "const.age")))
  out <- utils::capture.output(eval(parse(text = rf_chunk(src, "edit-clusters")), envir = env))
  expect_identical(nrow(env$clusters), 0L)
  expect_true(any(grepl("No clusters", out)))
  # A declared cluster is reported as before.
  env$CLUSTERS <- list(Age = c("early.age", "const.age"))
  utils::capture.output(eval(parse(text = rf_chunk(src, "edit-clusters")), envir = env))
  expect_identical(env$clusters$n_any, 2L)
})

# The tests above are cheap and run everywhere, CRAN included. The rest of this file is among the slowest in a
# CRAN-mode check, so it runs only with NOT_CRAN=true, as on CI and in devtools::test(), to keep
# R CMD check --as-cran under CRAN's 10-minute budget.
testthat::skip_on_cran()

test_that("every runner stops until FINISHED is set, before it reads or writes anything", {
  for (prefix in boot_all) {
    root <- rf_study(rf_mrn_data(id = "ccfid"))
    env <- new.env(parent = globalenv())
    expect_error(boot_run_runner(prefix, root, env, list()),
                 paste0("^This [a-zA-Z]+ bootstrap runner is unfinished: FINISHED is FALSE[.] It screens the candidates for ",
                        "the `", prefix, "` report"), info = prefix)
    # It stopped before reading the data or loading the screen's package.
    expect_false(exists("job", envir = env, inherits = FALSE), info = prefix)
    expect_false(exists("cfg", envir = env, inherits = FALSE), info = prefix)
    expect_length(list.files(hvtiRutilities::study_dir("estimates", root), recursive = TRUE), 0L)
  }
})

test_that("each boot_select() runner refuses an hvtiRbootstrap below 0.9.8 before it screens", {
  for (prefix in boot_thin) {
    boot_skip_unless_stack(prefix)
    root <- rf_study(rf_mrn_data(id = "ccfid"))
    env <- new.env(parent = globalenv())
    testthat::with_mocked_bindings(
      expect_error(boot_run_runner(prefix, root, env),
                   "^This runner needs hvtiRbootstrap >= 0[.]9[.]8; 0[.]9[.]7 is installed", info = prefix),
      packageVersion = function(pkg, ...) package_version("0.9.7"), .package = "utils"
    )
    expect_false(exists("job", envir = env, inherits = FALSE), info = prefix)
  }
})

test_that("each boot_select() runner saves a bag the report reads, with the selection it prints", {
  data <- rf_mrn_data(id = "ccfid")
  for (prefix in boot_thin) {
    boot_skip_unless_stack(prefix)
    root <- rf_study(data)
    dir <- boot_run_runner(prefix, root, new.env(parent = globalenv()), boot_settings(prefix, WHERE = quote(age >= 40)))
    bag <- readRDS(file.path(dir, paste0(prefix, ".rds")))
    expect_identical(bag$n_rows, sum(data$age >= 40), info = prefix)
    expect_identical(attr(bag, "hvti_provenance")$selection$where, "age >= 40", info = prefix)

    env <- boot_report(prefix, boot_env(root), c("set", "edit-study-choices", "load", "tbl-data"))
    expect_identical(env$.sel$id, "ccfid", info = prefix)
    expect_identical(env$.sel$where, "age >= 40", info = prefix)
    expect_identical(env$.sel$rows, sum(data$age >= 40), info = prefix)
    # Set to the runner's value, a setting only confirms it; a different one stops.
    confirm <- list(WHERE = quote(age >= 40), ID = "ccfid", KEY = "ccfid")
    expect_no_error(boot_report(prefix, boot_env(root), c("set", "edit-study-choices", "load", "tbl-data"), confirm))
    expect_error(boot_report(prefix, boot_env(root), c("set", "edit-study-choices", "load", "tbl-data"),
                             list(WHERE = quote(age >= 65))),
                 "WHERE here \\(age >= 65\\) differs from the upstream job's \\(age >= 40\\)", info = prefix)
  }
})

test_that("each boot_select() report reads the runner's rows, not the whole dataset, and saves the selection", {
  data <- rf_mrn_data(id = "ccfid")
  for (prefix in boot_thin) {
    boot_skip_unless_stack(prefix)
    root <- rf_study(data)
    dir <- boot_run_runner(prefix, root, new.env(parent = globalenv()), boot_settings(prefix, WHERE = quote(age >= 40)))
    env <- boot_report(prefix, boot_env(root))
    # The correlations describe the rows the screen ran on.
    expect_identical(nrow(env$d), sum(data$age >= 40), info = prefix)
    report <- readRDS(file.path(dir, paste0(prefix, "-report.rds")))
    expect_identical(attr(report, "hvti_provenance")$selection, env$.sel, info = prefix)
  }
})

test_that("each boot_select() report prints the SAS summary job's two tables over every screened term", {
  data <- rf_mrn_data(id = "ccfid")
  for (prefix in boot_thin) {
    boot_skip_unless_stack(prefix)
    root <- rf_study(data)
    boot_run_runner(prefix, root, new.env(parent = globalenv()))
    env <- boot_report(prefix, boot_env(root))
    src <- readLines(template_path(prefix), warn = FALSE)
    summ <- eval(parse(text = rf_chunk(src, "tbl-boot-summary")), envir = env)
    expect_match(summ[[1L]], "Obs.*Variable.*N.*PCT.*MIN.*MAX.*MEAN.*STD", info = prefix)
    # Every term the frequency table reports has a row, with the same count.
    tab <- hvtiRtemplates:::.sumboot_table(hvtiRbootstrap::boot_summary(env$coefs))
    expect_true(all(env$freq$variable %in% tab$variable), info = prefix)
    expect_equal(as.numeric(tab$n[match(env$freq$variable, tab$variable)]), as.numeric(env$freq$n), info = prefix)
    # The cluster table's at-least-one figure is boot_clusters()'s.
    cl <- eval(parse(text = rf_chunk(src, "tbl-cluster-summary")), envir = env)
    expect_match(cl[[1L]], "Obs.*ncluster.*COUNT.*PERCENT.*clname.*pctclust", info = prefix)
    dist <- hvtiRtemplates:::.cluster_distribution(env$coefs, env$CLUSTERS)
    expect_equal(dist$pctclust[1L], env$clusters$pct_any[env$clusters$cluster == "Age"], info = prefix)
    expect_identical(sum(dist$count), as.integer(nrow(env$coefs)), info = prefix)
  }
})

test_that("bl saves its carried-forward list, with the screen's lineage, for mi and lm-propensity_binary", {
  data <- rf_mrn_data(id = "ccfid")
  boot_skip_unless_stack("bl")
  root <- rf_study(data)
  dir <- boot_run_runner("bl", root, new.env(parent = globalenv()))
  env <- boot_report("bl", boot_env(root), choices = list(FORCE = "female"))
  saved <- readRDS(file.path(dir, "bl-selection.rds"))
  # The reason gives the cluster's frequency, kept or not at 50% on this small screen.
  expect_identical(saved$selection$variable[startsWith(saved$selection$reason, "chosen from cluster Age, ")], "age")
  expect_true(saved$complete)
  expect_true("female" %in% saved$selection$variable)
  expect_identical(saved$n_boot, env$bag$n_boot)
  expect_identical(attr(saved, "hvti_provenance")$selection, env$.sel)
  # A CARRY naming a variable outside its cluster stops the report before anything is saved.
  expect_error(boot_report("bl", boot_env(root), choices = list(CARRY = list(Age = "female"))),
               "^CARRY\\$Age names female, which is not a member of the Age cluster")
  # A cluster the screen kept with no member chosen is not carried, and the report warns, naming it.
  # A cutoff of 0 keeps every cluster, so the warning does not depend on how often this screen kept age.
  expect_warning(env <- boot_report("bl", boot_env(root), choices = list(CARRY = list(), RETAIN_PCT = 0)),
                 "^The screen kept the Age cluster at 0% or more and CARRY chooses no member of it")
  expect_false("age" %in% readRDS(file.path(dir, "bl-selection.rds"))$selection$variable)
})

test_that("a report warns when the rows it reads are not the patients the screen ran on", {
  data <- rf_mrn_data(id = "ccfid")
  boot_skip_unless_stack("bl")
  root <- rf_study(data)
  dir <- boot_run_runner("bl", root, new.env(parent = globalenv()))
  bag <- readRDS(file.path(dir, "bl.rds"))
  # Same count, other patients: only the key hash can tell.
  attr(bag, "hvti_provenance")$selection$key_hash <- "0000"
  saveRDS(bag, file.path(dir, "bl.rds"))
  expect_warning(boot_report("bl", boot_env(root)),
                 "^The rows read now are not the rows this screen ran against: 120 rows now, 120 then[.]")
})

# ---- a bag without one selection stops the report ------------------------------

test_that("a bag saved before the data contract stops each report, naming the bag and the runner", {
  data <- rf_mrn_data(id = "ccfid")
  for (prefix in boot_thin) {
    boot_skip_unless_stack(prefix)
    root <- rf_study(data)
    dir <- boot_run_runner(prefix, root, new.env(parent = globalenv()))
    bag <- readRDS(file.path(dir, paste0(prefix, ".rds")))
    attr(bag, "hvti_provenance")$selection <- NULL
    saveRDS(bag, file.path(dir, paste0(prefix, ".rds")))
    env <- boot_report(prefix, boot_env(root), c("set", "edit-study-choices", "load"))
    # The bag itself is still read: it is the data chunk that stops.
    expect_error(boot_report(prefix, env, "tbl-data"),
                 paste0("\\(the bootstrap bag ", prefix, "[.]rds\\) carries no single recorded data selection: it predates ",
                        "the data contract.*Rerun the bootstrap runner, ", prefix,
                        "[.]<subject>[.]<type>[.]runner[.]R, as add_job\\(\\) now writes it"),
                 info = prefix)
  }
})

test_that("bh reads its chunks' shared selection, and stops when a chunk has none or they disagree", {
  boot_skip_unless_stack("bh")
  root <- rf_study(rf_mrn_data(id = "ccfid"))
  job <- hvtiRtemplates::read_job_data(hvtiRutilities::study_config(root), id_col = "ccfid")
  run <- function() {
    boot_report("bh", boot_env(root), c("set", "edit-study-choices", "load", "tbl-data"), list(EXPECT_BOOT = 4L, EXPECT_CHUNKS = 2L))
  }

  boot_save_chunks(root, list(boot_hazard_chunk(1L, job), boot_hazard_chunk(2L, job)))
  expect_identical(run()$.sel, attr(job$record, "selection"))

  boot_save_chunks(root, list(boot_hazard_chunk(1L, job), boot_hazard_chunk(2L, job, selection = NULL)))
  pooled <- paste0("\\(the bootstrap bag pooled from 2 chunks, bh[.]chunk01[.]rds to bh[.]chunk02[.]rds\\) carries no ",
                   "single recorded data selection.*Rerun the bootstrap runner")
  expect_error(run(), pooled)

  other <- utils::modifyList(attr(job$record, "selection"), list(where = "age >= 40", rows = 80L))
  boot_save_chunks(root, list(boot_hazard_chunk(1L, job), boot_hazard_chunk(2L, job, selection = other)))
  expect_error(run(), pooled)
})

test_that("a runner and report keyed on MRN save no MRN in any file", {
  for (prefix in boot_thin) {
    boot_skip_unless_stack(prefix)
    run <- boot_mrn_run(prefix, globalenv(), globalenv())
    # The ID fell back to MRN, and the runner and the report both read it.
    expect_identical(run$env$.sel$id, "mrn", info = prefix)
    expect_true("mrn" %in% names(run$env$d), info = prefix)
    # bl alone also saves its carried-forward list, which the MRN search below covers too.
    expect_setequal(list.files(run$dir), paste0(prefix, c(".rds", "-report.rds", if (prefix == "bl") "-selection.rds")))
    expect_identical(rf_files_holding(run$dir, run$data$MRN), character(), info = prefix)
    # The search finds what is there: every MRN in the data the report read.
    read <- serialize(run$env$d, NULL)
    expect_true(all(vapply(run$data$MRN, function(v) rf_bytes_hold(read, v), logical(1L))), info = prefix)
  }
})

test_that("a runner and report keyed on MRN save no MRN when run outside the global environment", {
  for (prefix in boot_thin) {
    boot_skip_unless_stack(prefix)
    # A formula made here carries this environment, and with it `job` and its
    # MRN column, into anything saved that keeps the formula.
    run <- boot_mrn_run(prefix, new.env(parent = globalenv()), new.env(parent = globalenv()))
    expect_true("mrn" %in% names(run$env$d), info = prefix)
    expect_identical(rf_files_holding(run$dir, run$data$MRN), character(), info = prefix)
  }
})

test_that("bh's frequency figure orders the variables within each phase", {
  # reorder(variable, pct) ranks a variable once, across both phases, so a
  # variable offered to two phases sits wherever its mean falls and neither
  # facet is sorted (#189).
  skip_if_not_installed("ggplot2")
  src <- readLines(template_path("bh"), warn = FALSE)
  env <- new.env(parent = globalenv())
  env$freq <- data.frame(
    phase = rep(c("early", "constant"), c(3L, 3L)),
    variable = c("a", "b", "c", "a", "b", "c"),
    pct = c(100, 50, 75, 20, 80, 60),
    mc_error = 1
  )
  env$RETAIN_PCT <- 50
  env$save_figure <- function(...) invisible(NULL)
  withr::local_package("ggplot2")
  eval(parse(text = rf_chunk(src, "fig-frequencies")), envir = env)
  built <- ggplot2::ggplot_build(env$.fig)
  panels <- built$layout$layout
  expect_identical(nrow(panels), 2L)
  for (i in seq_len(nrow(panels))) {
    scale <- built$layout$panel_scales_x[[i]]
    shown <- as.vector(scale$get_labels(scale$get_breaks()))
    ph <- as.character(panels$phase[i])
    rows <- env$freq[env$freq$phase == ph, ]
    expect_identical(shown, rows$variable[order(rows$pct)], info = ph)
  }
})

test_that("bh saves no MRN in its report, in or outside the global environment", {
  boot_skip_unless_stack("bh")
  for (env in list(globalenv(), new.env(parent = globalenv()))) {
    data <- rf_mrn_data()
    root <- rf_study(data)
    job <- hvtiRtemplates::read_job_data(hvtiRutilities::study_config(root), id_col = "ccfid")
    dir <- boot_save_chunks(root, list(boot_hazard_chunk(1L, job), boot_hazard_chunk(2L, job)))
    rf_restore_later(env, environment())
    env$.root <- root
    env$.provenance_data <- list()
    env$.provenance_artifacts <- list()
    boot_report("bh", env, replace(boot_report_labels, boot_report_labels == "health", "edit-health"),
                list(EXPECT_BOOT = 4L, EXPECT_CHUNKS = 2L, CLUSTERS = list(early.Age = "early.age")))
    expect_true("mrn" %in% names(env$d))
    expect_identical(rf_files_holding(dir, data$MRN), character())
    # The ranking hm's check pass reads, beside the report, from the same frequency table.
    ranking <- readRDS(file.path(dir, "bh-ranking.rds"))
    expect_identical(names(ranking$ranking),
                     c("phase", "variable", "n", "pct", "mc_error", "near_threshold", "retained"))
    expect_identical(nrow(ranking$ranking), nrow(env$freq))
    expect_true(ranking$complete)
    expect_false(is.null(attr(ranking, "hvti_provenance")))
  }
})
