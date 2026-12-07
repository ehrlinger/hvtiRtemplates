# The vt templates are run chunk by chunk through rf_run() (helper-rf.R).

# Two arms of unequal size with a planted arm-by-covariate effect: high `xs`
# does better on arm "A", low `xs` on arm "B". `x1` and `g1` are null. Five arm
# "A" patients are planted far from every arm "B" patient in `xs`, and ten
# rows have no arm. Seeded, so a test sees the same patients every run.
vt_data <- function(n = 300L, seed = 20261022L) {
  withr::with_seed(seed, {
    arm <- sample(c("A", "B"), n, replace = TRUE, prob = c(0.65, 0.35))
    xs <- stats::rnorm(n)
    d <- data.frame(
      ccfid = seq_len(n), arm = arm, xs = xs, x1 = stats::rnorm(n),
      g1 = factor(sample(c("u", "v", "w"), n, replace = TRUE))
    )
    d$xs[which(d$arm == "A")[1:5]] <- 6 + (1:5) / 10
    lp <- ifelse(d$arm == "A", -1.2 * d$xs, 1.2 * d$xs)
    event_time <- stats::rexp(n, 0.2 * exp(lp))
    censor <- stats::runif(n, 2, 8)
  })
  d$time <- pmin(event_time, censor)
  d$event <- as.integer(event_time <= censor)
  d$arm[(n - 9):n] <- NA
  d
}

vt_choices <- list(
  TIME = "time", STATUS = "event", ID = "ccfid", ARM = "arm", ARMS = c("A", "B"),
  VP_SET = NULL, PREDICTORS = c("xs", "x1", "g1"), EXCLUDE = character(),
  ELIGIBILITY = "gower", COMBINE = "any", SID_SET = NULL,
  NA_ACTION = "na.impute", IMPUTATION = NULL, IMPUTATION_USE = 1L,
  HORIZON = 2, NTREE = 50, NSPLIT = 8, SEED = 1, SAVE_FIGURES = FALSE
)

# Every chunk of vt-survival_fit, in order, through eligibility; vt_fit_labels_all adds the forests and the handoff.
vt_fit_labels <- c("setup", "edit-study-choices", "tbl-data", "elig-read", "predictors", "tbl-km", "fig-km",
                   "eligibility", "tbl-eligible", "tbl-outside-range")

vt_fit_labels_all <- c(vt_fit_labels, "fit", "tbl-performance", "calibration-helper", "tbl-calibration",
                       "fig-calibration", "curves-helper", "curves", "rmst-helper", "rmst", "fig-curves",
                       "oe", "tbl-oe", "oe-curves", "fig-expected-km", "fig-spaghetti", "save")

# vt-eligibility's choices on vt_data(): judged on the same three variables vt_choices' forests use.
vt_elig_choices <- list(
  ID = "ccfid", ARM = "arm", ARMS = c("A", "B"), ELIGIBILITY_VARS = c("xs", "x1", "g1"), VP_SET = NULL,
  EXCLUDE = character(), ELIGIBILITY = "gower", COMBINE = "any", SID_SET = NULL, IMPUTATION = NULL,
  IMPUTATION_USE = 1L, PS_NTREE = 50, SEED = 1, KEY_VARS = NULL, EXPORT_IDS = FALSE, SAVE_FIGURES = FALSE
)

# Every chunk of vt-eligibility, in order. Not "provenance": that chunk refuses to run outside a render.
vt_elig_labels <- c("setup", "edit-study-choices", "tbl-data", "eligibility-vars", "ood", "eligibility", "tbl-ood",
                    "plot-helpers", "fig-ood", "tbl-ood-counts", "tbl-isolation-sensitivity", "tbl-cutoff-sensitivity",
                    "tbl-outside-range", "tbl-overlap",
                    "tbl-agreement", "fig-gower-density", "tbl-gower-density-counts", "fig-isolation-density",
                    "tbl-isolation-density-counts", "fig-gower-isolation", "tbl-gower-isolation-counts", "fig-distance-strip",
                    "tbl-distance-strip-counts", "fig-mds", "tbl-mds-counts", "fig-propensity", "tbl-propensity-counts",
                    "fig-key-vars", "tbl-key-vars-counts", "identifiability", "save",
                    "export-ids")

# vt-eligibility run on `data` in a fixture study, through `labels`.
vt_elig_first <- function(data = vt_data(), choices = vt_elig_choices, labels = vt_elig_labels,
                          .local_envir = parent.frame()) {
  rf_skip_unless_stack(rf_template_packages("vt", "eligibility"))  # nolint: object_usage_linter.
  env <- rf_env(data, .local_envir)  # nolint: object_usage_linter.
  rf_run("vt", "eligibility", labels, env, choices)  # nolint: object_usage_linter.
  env
}

# The digest the job keys a raw ID by, in a fixture study.
vt_digest <- function(env, ids) hvtiRtemplates:::.id_digest(ids, hvtiRtemplates:::.study_id_key(env$.root))

# vt-eligibility's choices that judge what a vt-survival_fit run with `choices` models: the
# eligibility choices vt-survival_fit carried before the split, its arms and data, and its
# predictors (or screen) as the variables judged on, as upgrade_job() carries them.
vt_elig_for_fit <- function(choices) {
  shared <- c("DATASET", "ANALYSIS_SET", "WHERE", "ID", "KEY", "ARM", "ARMS", "NO_ARM", "EXCLUDE", "ELIGIBILITY",
              "COMBINE", "GOWER_REFERENCE", "SID_SET", "ISOLATION_CUTOFF", "AGE_CAP", "ORDINAL", "IMPUTATION",
              "IMPUTATION_USE", "SEED")
  out <- utils::modifyList(vt_elig_choices, choices[intersect(shared, names(choices))], keep.null = TRUE)
  vars <- if (!is.null(choices$ELIGIBILITY_VARS)) choices$ELIGIBILITY_VARS else if (is.null(choices$VP_SET)) choices$PREDICTORS
  out <- utils::modifyList(out, list(ELIGIBILITY_VARS = vars, VP_SET = if (is.null(vars)) choices$VP_SET), keep.null = TRUE)
  if (!is.null(choices$NTREE)) out$PS_NTREE <- choices$NTREE
  out
}

# The vt-eligibility chunks that judge and save, without the tables and figures.
vt_elig_core <- c("setup", "edit-study-choices", "tbl-data", "eligibility-vars", "ood", "eligibility", "save")

# vt-eligibility run in the study at `root`, in an environment of its own, saving the set vt-survival_fit reads.
vt_elig_into <- function(root, choices, labels = vt_elig_core) {
  env <- new.env(parent = globalenv())
  env$.root <- root
  env$.provenance_data <- list()
  rf_run("vt", "eligibility", labels, env, choices)  # nolint: object_usage_linter.
  env
}

vt_fit_first <- function(data = vt_data(), choices = vt_choices, labels = vt_fit_labels, elig = vt_elig_for_fit(choices),
                         .local_envir = parent.frame()) {
  # rf_run() strips library() from setup, so attach the template's own stack
  # (and skip when it is absent) rather than rely on an earlier test having.
  # nolint next: object_usage_linter.
  rf_skip_unless_stack(union(rf_template_packages("vt", "survival_fit"), rf_template_packages("vt", "eligibility")))
  env <- rf_env(data, .local_envir)  # nolint: object_usage_linter.
  # The set vt-survival_fit reads by ELIG_SET, judged first in the same study, unless a test writes its own.
  if (!is.null(elig)) env$.elig_env <- vt_elig_into(env$.root, elig)
  rf_run("vt", "survival_fit", labels, env, choices)  # nolint: object_usage_linter.
  env
}

# The helper chunks of vt-survival_fit, evaluated alone, so a test can call vt_ood()
# without a study or a forest.
vt_helpers <- function() {
  env <- new.env()
  for (q in c("eligibility", "survival_fit")) {
    src <- readLines(template_path("vt", q), warn = FALSE)
    for (label in c("ood", "calibration-helper", "curves-helper", "rmst-helper")) {
      if (any(trimws(src) == paste0("#| label: ", label))) {
        eval(parse(text = rf_chunk(src, label)), envir = env)  # nolint: object_usage_linter.
      }
    }
  }
  env
}

vt_explain_labels <- c("setup", "edit-study-choices", "handoff", "explain-data", "fig-contrast", "fig-ranking",
                       "fig-twin-curves", "fig-received-best", "fig-components", "tbl-sensitivity", "fig-distance",
                       "tbl-distance")
# Not "provenance": that chunk refuses to run outside a render.
vt_explain_labels_all <- c(vt_explain_labels, "stratify", "tbl-stratum", "fig-stratum", "fig-stratum-curves",
                           "overlap-weights", "tbl-betas", "fig-betas", "tbl-benefit")

# rf_run() strips library() from setup; attach the explain stack itself.
vt_explain_defaults <- list(STRATIFY = NULL, BOOT = 0L, GAIN_MIN = 0, SAVE_FIGURES = FALSE)
vt_explain <- function(env, labels = vt_explain_labels, choices = vt_explain_defaults) {
  rf_skip_unless_stack(rf_template_packages("vt", "survival_explain"))  # nolint: object_usage_linter.
  rf_run("vt", "survival_explain", labels, env, choices)  # nolint: object_usage_linter.
}

# A sibling vp-fit set holding a hand-built screen, then vt-survival_fit through
# `predictors`. setup runs first so set_path() exists to place the sibling.
vt_with_screen <- function(screen, choices, .local_envir = parent.frame()) {
  # nolint next: object_usage_linter.
  rf_skip_unless_stack(union(rf_template_packages("vt", "survival_fit"), rf_template_packages("vt", "eligibility")))
  env <- rf_env(vt_data(), .local_envir)  # nolint: object_usage_linter.
  rf_run("vt", "survival_fit", "setup", env, choices)  # nolint: object_usage_linter.
  vp_dir <- file.path(dirname(dirname(env$set_path("estimates", "vt.rds"))), choices$VP_SET)
  dir.create(vp_dir, recursive = TRUE)
  saveRDS(screen, file.path(vp_dir, "vp.rds"))
  # The hand-built screen carries no lineage, which .read_handoff() would refuse. Only it is faked: the
  # eligibility set vt-survival_fit reads is a real one, and goes through the real check.
  real <- hvtiRtemplates:::.read_handoff
  testthat::local_mocked_bindings(
    .read_handoff = function(path, ...) {
      if (basename(path) != "vp.rds") return(real(path, ...))
      list(value = readRDS(path), lineage = list(data = list()), record = list())
    },
    .package = "hvtiRtemplates", .env = .local_envir
  )
  # The set judges the screen's predictors too, through VP_SET, so it reads the same mocked screen.
  env$.elig_env <- vt_elig_into(env$.root, vt_elig_for_fit(choices))
  rf_run("vt", "survival_fit", c("edit-study-choices", "tbl-data", "elig-read", "predictors"),  # nolint: object_usage_linter.
         env, choices)
  env
}

# A fresh study with the vt jobs scaffolded, edited and rendered through Quarto, in the order `which` names
# them. `fit_values` and `elig_values` override vt-survival_fit's and vt-eligibility's choices, as code.
vt_render_fixture <- function(fit_values = list(), which = c("eligibility", "survival_fit", "survival_explain"), elig_values = list(),
                              .local_envir = parent.frame()) {
  root <- tempfile("vt-study-")
  withr::defer(unlink(root, recursive = TRUE), envir = .local_envir)
  suppressMessages(hvtiRutilities::study_setup(root, study = "Synthetic vt study", study_tracker_id = 42L, renv = FALSE))
  utils::write.csv(vt_data(), file.path(root, "00_datasets", "built.csv"), row.names = FALSE)
  suppressMessages(hvtiRutilities::register_data(root = root, file = "built.csv", role = "study", population = "Synthetic cohort"))
  set_line <- function(lines, key, value) {
    hit <- which(grepl(paste0("^", key, " <- "), lines))
    if (!length(hit)) stop("no line for ", key)
    lines[hit[1L]] <- paste(key, "<-", value)
    lines
  }
  jobs <- vapply(which, function(q) {
    job <- add_job("vt", if (q == "eligibility") "eligible" else "dead", "vt", root = root, qualifier = q)
    lines <- gsub("EDIT:", "REVIEWED:", readLines(job, warn = FALSE), fixed = TRUE)
    if (q == "survival_fit") {
      for (kv in list(c("TIME", '"time"'), c("STATUS", '"event"'), c("ARM", '"arm"'), c("ARMS", 'c("A", "B")'),
                      c("PREDICTORS", 'c("xs", "x1", "g1")'), c("HORIZON", "2"), c("NTREE", "50"))) {
        lines <- set_line(lines, kv[1], kv[2])
      }
      for (key in names(fit_values)) lines <- set_line(lines, key, fit_values[[key]])
    } else if (q == "eligibility") {
      for (kv in list(c("ARM", '"arm"'), c("ARMS", 'c("A", "B")'), c("ELIGIBILITY_VARS", 'c("xs", "x1", "g1")'),
                      c("PS_NTREE", "50"))) {
        lines <- set_line(lines, kv[1], kv[2])
      }
      for (key in names(elig_values)) lines <- set_line(lines, key, elig_values[[key]])
    } else {
      lines <- set_line(lines, "BOOT", "20")
    }
    writeLines(lines, job)
    job
  }, "")
  for (job in jobs) quarto::quarto_render(job, execute_dir = dirname(job), quiet = TRUE)
  list(root = root, jobs = jobs, outputs = sub("[.]qmd$", ".html", jobs))
}
