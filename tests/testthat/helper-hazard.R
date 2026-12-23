# The hazard chain (ac, hz, hm, hp, hs) is run here chunk by chunk, as the rf
# and lm templates are: each chunk is parsed out of the template by its label
# and evaluated in one environment.

# The file of the template called `name`, as template_list() names it: "hm", or
# "hs.setup" for a qualified one; the file stem "hs-setup" is accepted too.
# template_path() takes a prefix and stops on one that carries several templates.
hazard_template <- function(name) {
  templates <- template_list()
  hit <- which(templates$name == sub("-", ".", name, fixed = TRUE))
  if (length(hit) != 1L) stop("template '", name, "' found ", length(hit), " times", call. = FALSE)
  templates$file[[hit]]
}

# Evaluate the chunks `labels` of template `prefix` in `env`. After
# `edit-study-choices` runs, `choices` overwrites its values, as a study
# author's edits would. `src` replaces the template's lines, for a test that
# runs an edited copy.
hazard_run <- function(prefix, labels, env, choices = list(), src = readLines(hazard_template(prefix), warn = FALSE)) {
  # "set" is the old name of the setup chunk, and a list that names both runs it once.
  for (label in unique(vapply(labels, setup_label, ""))) {  # nolint: object_usage_linter.
    at <- which(trimws(src) == paste0("#| label: ", label))
    if (length(at) != 1L) stop("chunk '", label, "' found ", length(at), " times", call. = FALSE)
    end <- at + which(src[(at + 1L):length(src)] == "```")[1L]
    code <- src[(at + 1L):(end - 1L)]
    if (identical(label, "setup")) {
      eval_setup_chunk(code, env)  # nolint: object_usage_linter.
    } else {
      # knitr sets the chunk label during a render; here it is set, and restored, so
      # an exhibit call that reads knitr::opts_current$get("label") sees its chunk's.
      was <- knitr::opts_current$get("label")
      knitr::opts_current$set(label = label)
      tryCatch(suppressMessages(eval(parse(text = code), envir = env)),
               finally = knitr::opts_current$set(label = was))
    }
    if (identical(label, "edit-study-choices")) {
      # hm starts at its first pass; the chain tests fit the final model, whose
      # hm.rds hs and hp read, unless a test names the pass it wants.
      if (identical(prefix, "hm") && is.null(choices$PASS)) env$PASS <- "final"
      list2env(choices, envir = env)
    }
  }
  invisible(env)
}

# A cohort with an early and a late risk, so a two-phase fit has something to
# find. `id` names the identifier column: "ccfid", or "MRN" to exercise the
# fallback that keeps MRN as the job's ID.
hazard_data <- function(n = 160L, id = "ccfid") {
  withr::local_seed(20260929)
  age <- round(stats::runif(n, 20, 85))
  x1 <- stats::rnorm(n)
  early <- stats::rexp(n, 2)
  late <- stats::rweibull(n, shape = 2, scale = 6 * exp(-0.3 * x1))
  censor <- stats::runif(n, 1, 8)
  death <- ifelse(stats::runif(n) < 0.3, early, late)
  d <- data.frame(
    id = 73500000L + seq_len(n), age = age, x1 = x1,
    male = stats::rbinom(n, 1L, 0.6), other = stats::rbinom(n, 1L, 0.2),
    iv_dead = pmax(pmin(death, censor), 0.01), dead = as.integer(death <= censor)
  )
  names(d)[[1L]] <- id
  d
}

# A study whose built dataset is `data`, registered so read_job_data() and
# verify_manifest() work as they do in a real study.
hazard_study <- function(data = hazard_data(), .local_envir = parent.frame()) {
  root <- withr::local_tempdir("hazard-study-", .local_envir = .local_envir)
  suppressMessages(hvtiRutilities::study_setup(
    root, study = "Hazard chain test", study_tracker_id = 7L,
    adopt = TRUE, cleanup = FALSE, renv = FALSE
  ))
  utils::write.csv(data, file.path(hvtiRutilities::study_dir("datasets", root), "built.csv"), row.names = FALSE)
  suppressWarnings(suppressMessages(hvtiRutilities::register_data(root = root, file = "built.csv")))
  normalizePath(root)
}

# A fresh chunk environment for `root`. Its parent is the global environment,
# as a render's is. Its setup chunk runs without attaching packages, so what
# those would give is supplied: study_config(), from the hvtiRutilities it
# attaches, and the empty provenance.
hazard_env <- function(root) {
  env <- new.env(parent = globalenv())
  env$.root <- root
  env$.provenance_data <- list()
  env$.provenance_artifacts <- list()
  env$study_config <- hvtiRutilities::study_config
  env
}

# The hand-off lineage an upstream hazard job records: the data it read, its
# counts, its rows as a selection, and the time and event it fitted.
hazard_lineage <- function(root, where = NULL, time = "iv_dead", event = "dead", dataset = "built") {
  cfg <- hvtiRutilities::study_config(root)
  job <- read_job_data(cfg, dataset = dataset, id_col = "ccfid", where = where)
  list(
    data = list(job$provenance),
    analysis = list(time = list(variable = time), event = list(variable = event, event = 1L, censored = 0L)),
    cohort = hvtiRutilities::cohort_counts(job$data, event_col = event, time_col = time),
    selection = c(attr(job$record, "selection"), list(time = time, event = event))
  )
}

hazard_save <- function(object, lineage, path) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  saveRDS(hvtiRtemplates:::.attach_handoff_lineage(
    object, data = lineage$data, analysis = lineage$analysis, cohort = lineage$cohort,
    selection = lineage$selection
  ), path)
  path
}

# The set directory the templates' `set` chunk resolves: SUBJECT dead, TYPE hz.
hazard_set_path <- function(root, file) {
  file.path(hvtiRutilities::study_dir("estimates", root), "dead-hz", file)
}

# Every upstream hand-off a downstream job reads, all recording `lineage`.
hazard_upstream <- function(root, lineage) {
  hazard_save(list(overall = data.frame(time = 1)), lineage, hazard_set_path(root, "ac.rds"))
  hazard_save(list(deterministic = list(ok = TRUE)), lineage, hazard_set_path(root, "hz.rds"))
  hazard_save(list(reported = list(ok = TRUE)), lineage, hazard_set_path(root, "hm.rds"))
}

# Run a downstream job's choices, then its upstream read and data chunk.
hazard_downstream <- function(prefix, root, choices = list()) {
  env <- hazard_env(root)
  hazard_run(prefix, c("set", "edit-study-choices"), env, choices)
  hazard_run(prefix, c("read-upstream", "tbl-data"), env)
  env
}

# Run hz on `data` through chunk `last`, in a fresh environment, recording every
# warning rather than letting it reach the console. Returns the environment, with
# the warnings' messages in `.warnings`. `choices` adds to the study choices.
hz_fit_run <- function(last = "noconserve", data = hazard_data(), choices = list(), .local_envir = parent.frame()) {
  root <- hazard_study(data, .local_envir = .local_envir)
  cc <- hvtiRutilities::cohort_counts(data, event_col = "dead", time_col = "iv_dead")
  env <- hazard_env(root)
  labels <- c("tbl-data", "tbl-cohort", "tbl-phases", "edit-start", "edit-response", "tbl-response-check", "start-curve-read", "guard",
              "fit-deterministic", "tbl-convergence", "edit-multistart", "tbl-multistart", "noconserve")
  warned <- character(0)
  withCallingHandlers(
    utils::capture.output({
      hazard_run("hz", c("set", "edit-study-choices"), env,
                 c(list(EXPECTED = list(n = cc$n, n_events = cc$n_events, n_censored = cc$n_censored)), choices))
      hazard_run("hz", labels[seq_len(match(last, labels))], env)
    }),
    warning = function(w) {
      warned <<- c(warned, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  env$.warnings <- warned
  env
}

# The chunk holding each downstream job's cohort gate (#177). hp's is its data
# chunk, which hazard_downstream() already runs.
hazard_cohort_gates <- list(hm = "tbl-cohort", hp = character(), `hs-setup` = "cohort")

# Run a downstream job through its cohort gate.
hazard_cohort_gate <- function(prefix, root) {
  env <- hazard_downstream(prefix, root)
  hazard_run(prefix, hazard_cohort_gates[[prefix]], env)
}

# ---- #203: searching a saved file for patient identifiers ----------------------

# TRUE when `bytes` hold `value` as text or as R's big-endian integer or double encoding.
hazard_bytes_hold <- function(bytes, value) {
  patterns <- list(charToRaw(as.character(value)), writeBin(as.double(value), raw(), endian = "big"),
                   writeBin(as.integer(value), raw(), endian = "big"))
  any(vapply(patterns, function(p) length(grepRaw(p, bytes, fixed = TRUE)) > 0L, logical(1L)))
}

hazard_rds_bytes <- function(path) {
  con <- gzfile(path, "rb")
  on.exit(close(con))
  readBin(con, "raw", n = 1e8)
}

# Run ac, hz, hm and hs on `data`, keyed on MRN. A render evaluates every chunk
# in the global environment, which a saved fit refers to by reference only, so
# they run there, and the names they create are removed when `.local_envir`
# ends. hm runs in `hm_env`, so a test can also run it somewhere a render does
# not. `hs_choices` adds to hs-setup's study choices. Returns the environment hm ran in.
hazard_chain_run <- function(root, data, hm_env = globalenv(), hs_choices = list(), .local_envir = parent.frame()) {
  cc <- hvtiRutilities::cohort_counts(data, event_col = "dead", time_col = "iv_dead")
  expected <- list(n = cc$n, n_events = cc$n_events, n_censored = cc$n_censored)
  env <- globalenv()
  before <- ls(env, all.names = TRUE)
  withr::defer(rm(list = setdiff(ls(env, all.names = TRUE), before), envir = env), envir = .local_envir)
  list2env(as.list(hazard_env(root), all.names = TRUE), envir = env)
  if (!identical(hm_env, env)) list2env(as.list(hazard_env(root), all.names = TRUE), envir = hm_env)
  # TemporalHazard's own notes on a synthetic fit (an ignored control, a
  # Hessian that is not positive-definite) are about the fit, not the file.
  suppressWarnings(utils::capture.output({
    hazard_run("ac", c("set", "edit-study-choices"), env, list(EXPECTED = expected))
    hazard_run("ac", c("tbl-data", "tbl-cohort", "km-helpers", "tbl-km-overall"), env)
    hazard_run("hz", c("set", "edit-study-choices"), env, list(EXPECTED = expected))
    hazard_run("hz", c("tbl-data", "tbl-cohort", "tbl-phases", "edit-start", "edit-response", "tbl-response-check",
                       "start-curve-read", "guard",
                       "fit-deterministic", "tbl-convergence", "edit-multistart", "tbl-multistart", "noconserve",
                       "tbl-conservation-binding", "estimates", "tbl-estimates", "save"), env)
    hazard_run("hm", c("set", "edit-study-choices"), hm_env, list(DECILE_TIME = 3))
    hm_env$COVARIATES <- list(early = "x1", late = c("x1", "age"))
    # guard-variance is left out on purpose: on this small synthetic cohort the
    # hm fit has no variance matrix, which that chunk stops on. What these runs
    # test is what the saved files hold, not the fit; concordance_fit() runs it.
    hazard_run("hm", c("read-upstream", "tbl-data", "tbl-cohort", "tbl-audit", "tbl-phases", "edit-fit", "edit-reported",
                       "tbl-calibration", "save"), hm_env)
    hazard_run("hs-setup", c("set", "edit-study-choices"), env,
               utils::modifyList(list(HORIZONS = c(1, 2), VINTAGE = "table2023"), hs_choices))
    hazard_run("hs-setup", c("read-upstream", "tbl-data", "cohort", "model", "horizons", "tbl-predict", "tbl-strata", "tbl-expected",
                             "edit-model-vs-population", "tbl-model-vs-population", "save"), env)
  }))
  hm_env
}

# TRUE when any of `ids` is in the decompressed bytes of the saved `file`.
hazard_file_holds_any <- function(root, file, ids) {
  bytes <- hazard_rds_bytes(hazard_set_path(root, file))
  any(vapply(ids, function(v) hazard_bytes_hold(bytes, v), logical(1L)))
}

# hz's phases, starting values and multistart probes, without data or a fit.
hz_probe_env <- function(.local_envir = parent.frame()) {
  env <- new.env(parent = globalenv())
  # Its setup chunk finds a study from env$.root, so there is one, with no data read.
  env$.root <- hazard_study(.local_envir = .local_envir)
  # theta0 <- NULL: with no data read there is no curve for the default "curve" to read (#832).
  hazard_run("hz", c("set", "edit-study-choices"), env, list(theta0 = NULL))
  utils::capture.output(hazard_run("hz", c("tbl-phases", "edit-start", "edit-multistart"), env))
  env
}

# ---- hs-concordance -----------------------------------------------------------
# hs-concordance reads one fitted hm model per treatment group, each from its
# own set. This builds that estate: a study whose built data carries a `group`
# column, and an hz and hm fit for each group, in sets `dead-<group>`.

# hazard_data() with a treatment group whose late risk differs, so the two
# groups' models predict differently.
concordance_data <- function(n = 240L) {
  d <- hazard_data(n)
  withr::local_seed(20260930)
  d$group <- ifelse(stats::runif(n) < 0.5, "a", "b")
  d
}

# Fit hz and hm on each group's rows, in set `dead-<group>`, in the global
# environment as a render would. Returns the environment the last hm ran in.
concordance_fit <- function(root, data, groups = c("a", "b"), .local_envir = parent.frame()) {
  env <- globalenv()
  before <- ls(env, all.names = TRUE)
  withr::defer(rm(list = setdiff(ls(env, all.names = TRUE), before), envir = env), envir = .local_envir)
  for (g in groups) {
    rows <- data[data$group == g, , drop = FALSE]
    cc <- hvtiRutilities::cohort_counts(rows, event_col = "dead", time_col = "iv_dead")
    expected <- list(n = cc$n, n_events = cc$n_events, n_censored = cc$n_censored)
    list2env(as.list(hazard_env(root), all.names = TRUE), envir = env)
    where <- bquote(group == .(g))
    suppressWarnings(utils::capture.output({
      hazard_run("hz", c("set", "edit-study-choices"), env,
                 list(EXPECTED = expected, WHERE = where, SUBJECT = "dead", TYPE = g))
      hazard_run("hz", c("tbl-data", "tbl-cohort", "tbl-phases", "edit-start", "edit-response", "tbl-response-check",
                         "start-curve-read", "guard",
                         "fit-deterministic", "tbl-convergence", "edit-multistart", "tbl-multistart", "noconserve",
                         "tbl-conservation-binding", "estimates", "tbl-estimates", "save"), env)
      hazard_run("hm", c("set", "edit-study-choices"), env, list(DECILE_TIME = 3, SUBJECT = "dead", TYPE = g))
      env$COVARIATES <- list(early = "x1", late = c("x1", "age"))
      hazard_run("hm", c("read-upstream", "tbl-data", "tbl-cohort", "tbl-audit", "tbl-phases", "edit-fit", "edit-reported",
                         "guard-variance", "tbl-calibration", "save"), env)
    }))
  }
  invisible(env)
}

# The core chunks of hs-concordance, in order, without the decision.
concordance_core <- c("tbl-data", "models", "cohort", "tbl-groups", "tbl-covariates", "horizon", "tbl-support", "tbl-predict",
                      "oe", "tbl-oe")

# Choices that make the job runnable against concordance_fit()'s estate.
concordance_choices <- function(data, ...) {
  cc <- hvtiRutilities::cohort_counts(data, event_col = "dead", time_col = "iv_dead")
  utils::modifyList(list(
    EXPECTED = list(n = cc$n, n_events = cc$n_events, n_censored = cc$n_censored),
    MODELS = c(a = "dead-a", b = "dead-b"), GROUP = "group", HORIZON = 2,
    CARRY = "age", OVERLAP = "none", SUBJECT = "dead", TYPE = "ab"
  ), list(...))
}

# Run hs-concordance's `labels` in a fresh environment with `choices`.
concordance_run <- function(root, choices, labels = c(concordance_core, "edit-decision", "decision", "save")) {
  env <- hazard_env(root)
  suppressWarnings(utils::capture.output({
    hazard_run("hs-concordance", c("set", "edit-study-choices"), env, choices)
    hazard_run("hs-concordance", labels, env)
  }))
  env
}

concordance_estate <- function(.local_envir = parent.frame()) {
  data <- concordance_data()
  root <- hazard_study(data, .local_envir = .local_envir)
  concordance_fit(root, data, .local_envir = .local_envir)
  list(root = root, data = data)
}

# A function returning the estate, fitted on its first call and cached after.
# Fitting hz and hm for each group is most of a concordance test's time and
# every test reads the same estate, so a test file makes one of these at top
# level, passing its own environment as `file_env`: the study and the names the
# fits leave in the global environment are then removed when the file ends, as
# they were when each test ran its own fit.
concordance_estate_once <- function(file_env) {
  force(file_env)
  estate <- NULL
  function() {
    if (is.null(estate)) estate <<- concordance_estate(.local_envir = file_env)
    estate
  }
}

# A copy of estate `e`'s study, for a test that writes into it, so the shared
# estate stays as fitted for the tests after it.
concordance_copy <- function(e, .local_envir = parent.frame()) {
  root <- withr::local_tempdir("hazard-study-", .local_envir = .local_envir)
  from <- list.files(e$root, all.files = TRUE, no.. = TRUE, full.names = TRUE)
  stopifnot(all(file.copy(from, root, recursive = TRUE, copy.date = TRUE)))
  list(root = normalizePath(root), data = e$data)
}

skip_concordance <- function() {
  testthat::skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  testthat::skip_if_not_installed("numDeriv")
}

# Run hm's guard-variance on `reported`, with the template's own SHAPE_PARAMS.
hm_guard <- function(root, reported) {
  env <- hazard_env(root)
  hazard_run("hm", c("set", "edit-study-choices"), env, list(SUBJECT = "dead", TYPE = "a"))
  env$reported <- reported
  hazard_run("hm", "guard-variance", env)
}

# ---- #175: times of zero or below ----------------------------------------------

# Run `prefix`'s data and cohort chunks on `data`, with counts that match it.
cohort_run <- function(prefix, data, .local_envir = parent.frame()) {
  root <- hazard_study(data, .local_envir = .local_envir)
  cc <- hvtiRutilities::cohort_counts(data, event_col = "dead", time_col = "iv_dead")
  env <- hazard_env(root)
  hazard_run(prefix, c("set", "edit-study-choices"), env,
             list(EXPECTED = list(n = cc$n, n_events = cc$n_events, n_censored = cc$n_censored)))
  utils::capture.output(hazard_run(prefix, c("tbl-data", "tbl-cohort"), env))
  env
}

# cohort_counts() warns that non-positive times are counted as analysable before the template's own guard stops on
# them. These cases feed such times on purpose, so the warning is expected: asserted raised, and muffled only here,
# by its message. Each run counts the cohort more than once, and expect_warning() would let the repeats through.
expect_counts_warning <- function(expr) {
  seen <- 0L
  out <- withCallingHandlers(expr, warning = function(w) {
    if (grepl("are counted as analysable", conditionMessage(w), fixed = TRUE)) {
      seen <<- seen + 1L
      invokeRestart("muffleWarning")
    }
  })
  testthat::expect_gt(seen, 0L)
  invisible(out)
}

# ---- #436: start/stop rows (SAS lcensor) ----------------------------------------

# hazard_data() with each patient's follow-up split into one to four segments,
# keyed ccfid x iv_start, with x1 changing at each split. A death falls on the
# last segment. The cuts are rounded so the CSV round trip keeps every segment
# meeting the next exactly.
start_stop_data <- function(n = 160L) {
  base <- hazard_data(n)
  withr::local_seed(20261027)
  rows <- lapply(seq_len(n), function(i) {
    p <- base[i, ]
    cuts <- round(stats::runif(sample(0:3, 1L), 0, p$iv_dead), 4)
    cuts <- sort(unique(cuts[cuts > 0 & cuts < p$iv_dead]))
    k <- length(cuts) + 1L
    data.frame(ccfid = p$ccfid, iv_start = c(0, cuts), iv_dead = c(cuts, p$iv_dead),
               dead = c(rep(0L, k - 1L), p$dead), x1 = p$x1 + stats::rnorm(k, sd = 0.5),
               age = p$age, male = p$male, other = p$other)
  })
  do.call(rbind, rows)
}

# hz's study choices for start/stop rows.
start_stop_choices <- list(START = "iv_start", KEY = c("ccfid", "iv_start"))

# Run hz then hm on the start/stop rows of `root` in `env`, through their save
# chunks, so hm.rds holds a time-varying model. `env` is the global
# environment, as a render's is: a saved fit refers to it by reference.
start_stop_hm <- function(root, env, data) {
  cc <- hvtiRutilities::cohort_counts(data, event_col = "dead", time_col = "iv_dead")
  list2env(as.list(hazard_env(root), all.names = TRUE), envir = env)
  suppressWarnings(utils::capture.output({
    hazard_run("hz", c("set", "edit-study-choices"), env,
               c(list(EXPECTED = list(n = cc$n, n_events = cc$n_events, n_censored = cc$n_censored)),
                 start_stop_choices))
    hazard_run("hz", c("tbl-data", "tbl-cohort", "tbl-phases", "edit-start", "edit-response", "tbl-response-check", "start-curve-read",
                       "guard", "fit-deterministic", "tbl-convergence", "edit-multistart", "tbl-multistart", "noconserve",
                       "tbl-conservation-binding", "estimates", "tbl-estimates", "fig-fit", "save"), env)
    hazard_run("hm", c("set", "edit-study-choices"), env)
    env$COVARIATES <- list(early = "x1", late = c("x1", "age"))
    hazard_run("hm", c("read-upstream", "tbl-data", "tbl-cohort", "tbl-audit", "tbl-phases", "edit-fit",
                       "edit-reported", "tbl-calibration", "tbl-gof", "save"), env)
  }))
  invisible(env)
}

# ---- hm's companion selection runner -------------------------------------------

# A study holding an hz fit, saved as hz.rds in the dead-hz set the runner reads.
hm_runner_estate <- function(.local_envir = parent.frame(), data = hazard_data(), choices = list()) {
  root <- hazard_study(data, .local_envir = .local_envir)
  cc <- hvtiRutilities::cohort_counts(data, event_col = "dead", time_col = "iv_dead")
  env <- globalenv()
  before <- ls(env, all.names = TRUE)
  withr::defer(rm(list = setdiff(ls(env, all.names = TRUE), before), envir = env), envir = .local_envir)
  list2env(as.list(hazard_env(root), all.names = TRUE), envir = env)
  suppressWarnings(utils::capture.output({
    hazard_run("hz", c("set", "edit-study-choices"), env,
               c(list(EXPECTED = list(n = cc$n, n_events = cc$n_events, n_censored = cc$n_censored)), choices))
    hazard_run("hz", c("tbl-data", "tbl-cohort", "tbl-phases", "edit-start", "edit-response", "tbl-response-check",
                       "start-curve-read", "guard",
                       "fit-deterministic", "tbl-convergence", "edit-multistart", "tbl-multistart", "noconserve",
                       "tbl-conservation-binding", "estimates", "tbl-estimates", "save"), env)
  }))
  list(root = root, data = data)
}

hm_runner_settings <- function(...) {
  utils::modifyList(list(FINISHED = TRUE, CANDIDATES = list(early = c("age", "x1", "male"),
                                                            late = c("age", "x1", "male", "other"))),
                    list(...))
}

# Run the runner add_job() writes beside an hm job, with `settings`. The job is
# scaffolded once: add_job() refuses to overwrite it, so a second run reuses it.
hm_run_runner <- function(root, settings = hm_runner_settings(), prefix = "hm") {
  env <- new.env(parent = globalenv())
  path <- sub("[.]qmd$", ".runner.R", hvtiRtemplates:::.job_path(
    hvtiRtemplates:::.select_template(template_list(), prefix, NULL), "dead", "hz", root
  ))
  if (!file.exists(path)) suppressMessages(add_job(prefix, "dead", "hz", root = root))
  code <- parse(file = path, keep.source = FALSE)
  withr::local_dir(root)
  for (expr in code) {
    name <- if (is.call(expr) && identical(expr[[1L]], quote(`<-`)) && is.name(expr[[2L]])) as.character(expr[[2L]]) else ""
    if (name %in% names(settings)) {
      assign(name, settings[[name]], envir = env)
    } else {
      suppressWarnings(suppressPackageStartupMessages(eval(expr, envir = env)))
    }
  }
  env
}

skip_hm_runner <- function() {
  testthat::skip_on_cran()
  testthat::skip_if_not_installed("TemporalHazard", minimum_version = "1.3.2")
  testthat::skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard", .local_envir = parent.frame())
  withr::local_package("hvtiRutilities", .local_envir = parent.frame())
}

# ---- hp: ac on the built data, hz on imputed_mean (test-hazard-chain.R) ------

# ac on the built data, hz on the mean-imputed data an mi job made from it.
# `alter` changes the copy before it is registered; `parents` is what its
# registration records it was made from (NULL: nothing).
hp_mean_chain <- function(alter = identity, parents = "study", .local_envir = parent.frame()) {
  data <- hazard_data()
  root <- hazard_study(data, .local_envir = .local_envir)
  built <- read_job_data(hvtiRutilities::study_config(root), id_col = "ccfid")$data
  saveRDS(alter(built), file.path(hvtiRutilities::study_dir("datasets", root), "imputed_mean.rds"))
  suppressWarnings(suppressMessages(hvtiRutilities::register_data(
    root = root, file = "imputed_mean.rds", dataset = "imputed_mean", role = "named",
    kind = if (length(parents)) "combined", parents = parents
  )))
  ac <- hazard_lineage(root)
  hz <- hazard_lineage(root, dataset = "imputed_mean")
  hazard_save(list(overall = data.frame(time = 1)), ac, hazard_set_path(root, "ac.rds"))
  hazard_save(list(deterministic = list(ok = TRUE)), hz, hazard_set_path(root, "hz.rds"))
  root
}

# ---- hm final pass: pooling the imputations (test-hm-pool.R) -------------------

# A study whose built dataset is `data`, and which also registers
# each of `imputed`, a stack of copies of the data, made from the study dataset
# as an mi job records it. Returns the root.
pool_study <- function(imputed, data = concordance_data(), .local_envir = parent.frame()) {
  root <- hazard_study(data, .local_envir = .local_envir)
  dir <- hvtiRutilities::study_dir("datasets", root)
  for (name in names(imputed)) {
    saveRDS(imputed[[name]](data), file.path(dir, paste0(name, ".rds")))
    suppressWarnings(suppressMessages(
      hvtiRutilities::register_data(root = root, file = paste0(name, ".rds"), dataset = name, role = "named",
                                    kind = "combined", parents = "study")
    ))
  }
  root
}

# Copies of `data`: the first `same` as they are, the rest with x1 refilled for a fifth of the patients.
pool_stack <- function(m, same = m) {
  function(data) {
    withr::local_seed(20261209)
    filled <- stats::runif(nrow(data)) < 0.2
    do.call(rbind, lapply(seq_len(m), function(i) {
      copy <- data
      if (i > same) copy$x1[filled] <- stats::rnorm(sum(filled))
      copy$ms_x1 <- filled
      copy$.imp <- i
      copy
    }))
  }
}

# hz with `choices`, then hm's final pass on group "a", pooling `imputed` with the model of `stage`.
pool_run <- function(root, data, imputed, stage = "stage1", choices = list(), .local_envir = parent.frame()) {
  env <- globalenv()
  before <- ls(env, all.names = TRUE)
  withr::defer(rm(list = setdiff(ls(env, all.names = TRUE), before), envir = env), envir = .local_envir)
  rows <- data[data$group == "a", , drop = FALSE]
  cc <- hvtiRutilities::cohort_counts(rows, event_col = "dead", time_col = "iv_dead")
  expected <- list(n = cc$n, n_events = cc$n_events, n_censored = cc$n_censored)
  list2env(as.list(hazard_env(root), all.names = TRUE), envir = env)
  out <- suppressWarnings(utils::capture.output({
    hazard_run("hz", c("set", "edit-study-choices"), env,
               c(list(EXPECTED = expected, WHERE = quote(group == "a")), choices))
    hazard_run("hz", c("tbl-data", "tbl-cohort", "tbl-phases", "edit-start", "edit-response", "tbl-response-check",
                       "start-curve-read", "guard",
                       "fit-deterministic", "tbl-convergence", "edit-multistart", "tbl-multistart", "noconserve",
                       "tbl-conservation-binding", "estimates", "tbl-estimates", "save"), env)
    hazard_run("hm", c("set", "edit-study-choices"), env, list(DECILE_TIME = 3, IMPUTED = imputed))
    env$COVARIATES <- list(early = "x1", late = c("x1", "age"))
    hazard_run("hm", c("read-upstream", "tbl-data", "pass-data", "tbl-cohort", "tbl-audit", "tbl-phases", "edit-fit",
                       "edit-reported"), env)
    env$reported <- env[[stage]]
    hazard_run("hm", c("fit-imputations", "pooled-estimates", "guard-variance", "tbl-not-in-model", "tbl-calibration",
                       "save"), env)
  }))
  list(env = env, out = out)
}

# Whether the installed hazard() is older than event_weights (TemporalHazard 1.4.3). A weighted
# job must then stop rather than fit unweighted, so that is what a weighted test checks there:
# family-floors runs at the declared floor and takes no skip.
weight_engine_too_old <- function() {
  testthat::skip_if_not_installed("TemporalHazard")
  if ("event_weights" %in% names(formals(TemporalHazard::hazard))) return(FALSE)
  testthat::expect_error(hvtiRtemplates:::.check_event_weights_engine("wt"), "needs TemporalHazard 1.4.3")
  TRUE
}
