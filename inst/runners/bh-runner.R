# Companion runner for a `bh` bootstrap report: a multiphase hazard screen with TemporalHazard::hzr_bootstrap(), in chunks.
#
# add_job("bh", subject, type) writes this file beside the report, named
# bh.<subject>.<type>.runner.R. It is a job of its own: it runs after hz and
# hm's selection runner, whose hand-offs it reads, and before the report. It
# screens and saves the bag, and the report only reads that bag. Every study
# choice is marked by an EDIT marker below; work each marker and delete it.
#
# It runs for hours, so start it in the background, never with source() in an
# RStudio console: a session time limit or a dropped connection ends a sourced
# run, and that run saves nothing. From an R console in the study, run
# hvtiRtemplates::submit_job("<folder>/bh.<subject>.<type>.runner.R").
# It runs detached, from the study root and with the R of the session that
# submitted it, so it outlives that session. Follow it with job_status() on the
# same path, which names its log, <folder>/bh.<subject>.<type>@runner.run.log,
# and stop it with cancel_job(). Where submit_job() is not available, start it
# from a terminal on the server instead, from the study root, with the R the
# study's library was built for:
#
#   nohup env -u R_HOME /opt/R/<version>/bin/Rscript <folder>/bh.<subject>.<type>.runner.R \
#     > <folder>/bh.<subject>.<type>.runner.log 2>&1 &
#
# The study root's .Rprofile activates the study's packages, which is why both
# start there. inst/templates/README.md in hvtiRtemplates, "Run a runner from a
# terminal on the server", explains each part and how to follow the run.
#
# Two things here are the data contract and must survive your edits. The
# runner screens hz's rows with hz's shapes, read from hz.rds, and the
# candidates hm's selection runner offered, read from hm-selection.rds, so the
# ranking it feeds hm's check pass is about the model hm fits. It saves the
# selection hz.rds records in the bag's lineage. The report prints that
# selection, and stops on a bag that carries none.
#
# The runner also keeps the patient identifier out of what it saves: it
# resamples only the model's columns, and the bag's `boot`
# field takes four fields of the hzr_bootstrap() result and no more.

# Written by add_job() from the file name, as in the report; hz.rds and
# hm-selection.rds are read from, and the bag saved to, this set's estimates
# directory, where the report reads it.
SUBJECT <- "dead"
TYPE    <- "hz"

# EDIT: set FINISHED to TRUE once every EDIT: marker below is worked and
# deleted. Until then this runner stops here, before it reads anything: a
# screen run on placeholder settings takes hours and produces a bag that looks
# like a result.
FINISHED <- FALSE
if (!FINISHED) {
  stop("This hazard bootstrap runner is unfinished: FINISHED is FALSE. It screens the candidates for the `bh` ",
       "report and saves the bag that report reads. Work every EDIT: marker in this file, set FINISHED <- TRUE, ",
       "then run it again.", call. = FALSE)
}

suppressPackageStartupMessages(library(TemporalHazard))

# Checked before the screen runs. hzr_bootstrap() gained `scope`, the screen
# this runner runs, in 1.2.1, and `id`, which resamples patients on start/stop
# rows, in 1.2.17. hm-selection.rds, whose candidates this runner screens, is
# written by hm's selection runner, which needs 1.3.2; this runner holds the
# same floor, so the two screens run on one engine.
if (utils::packageVersion("TemporalHazard") < "1.3.2") {
  stop("This runner needs TemporalHazard >= 1.3.2; ", utils::packageVersion("TemporalHazard"),
       " is installed. It screens the candidates hm's selection runner offered, and that runner needs 1.3.2.\n",
       "Update it, then rerun.", call. = FALSE)
}

# EDIT: this run's chunk. Run the script once per chunk, each with its own
# number: a screen is days of compute, and hzr_bootstrap() writes nothing until
# its final replicate, so chunks are what make it restartable.
CHUNK <- 1L
# MIGRATE-BEGIN: bh-screen
# EDIT: from YOUR .sas %hazboot call: replicates per chunk, slentry=, slstay=
# and the step cap. Each chunk's seed differs, and the report refuses two that share one.
N_BOOT <- 20L
SLENTRY <- 0.10
SLSTAY <- 0.05
MAX_STEPS <- 50L
SEED <- 20260100L + CHUNK
# MIGRATE-END: bh-screen

# ---- the data contract -----------------------------------------------------------
# hz.rds names how hz chose its rows; read_upstream rebuilds exactly those rows
# and stops when they no longer match. Its phases give the shapes the screen
# holds, as %hazboot holds them.
cfg <- hvtiRutilities::study_config(require_data = FALSE)
set_dir <- file.path(hvtiRutilities::study_dir("estimates", cfg$root), paste0(SUBJECT, "-", TYPE))
hz_read <- hvtiRtemplates:::.read_handoff(file.path(set_dir, "hz.rds"), "hazard-shape-model", cfg, "the hz job")
hz_art <- hz_read$value
up <- hvtiRtemplates:::.read_upstream_job_data(cfg, hz_read$lineage, list(), source = "hz.rds")
d <- up$job_data$data
selection <- up$selection
time_col <- selection$time
event_col <- selection$event
start_col <- selection$start
# NULL unless hz weighted its events by the SAS job's WEIGHT; the screen weights them as hz did.
weight_col <- selection$weight
hvtiRtemplates:::.check_event_weights_engine(weight_col)
hvtiRtemplates:::.check_weighted_hz(hz_art$deterministic, weight_col)
# A case-weighted hz (CASE_WEIGHT) describes a weighted comparison, so this
# screen, which weights only by WEIGHT, would describe a different model.
if (!is.null(selection$case_weight)) {
  stop("hz.rds was fitted with CASE_WEIGHT (\"", selection$case_weight, "\"), a weighted comparison's hazard, and ",
       "this screen does not carry case weights. Screen an unweighted hz: scaffold a second hz job without ",
       "CASE_WEIGHT.", call. = FALSE)
}
invisible(hvtiRtemplates:::.check_upstream_cohort(d, hz_read$lineage, event = event_col, time = time_col,
                                                  source = "hz.rds"))
# As in hm's selection runner: events at time zero move as hz moved them, and an
# hz fit with interval-censored rows this runner cannot rebuild stops here.
n_interval <- sum(hz_art$deterministic$data$status == 2, na.rm = TRUE)
d <- hvtiRtemplates:::.apply_zero_event_time(d, time_col, event_col, hz_art$censoring$zero_event_time)
n_zero <- sum(hvtiRtemplates:::.zero_time_events(d, time_col, event_col))
if (n_interval != n_zero) {
  stop("hz fitted ", n_interval, " interval-censored row(s), and this runner can rebuild ", n_zero, " from ", time_col,
       " and ", event_col, ", the events at a time of zero. hz used Shape B, which this screen does not carry ",
       "forward.", call. = FALSE)
}

# The candidates hm's selection runner offered each phase, and those it forced
# in, with its direction and criterion: the screen this runner repeats on each
# replicate. That runner must have read this hz.rds, or its candidates belong to
# another fit.
sel_read <- hvtiRtemplates:::.read_handoff(file.path(set_dir, "hm-selection.rds"), "selection", cfg,
                                           "the companion hm selection runner")
hvtiRtemplates:::.check_selection_hz(sel_read$lineage, hz_read$record)
hm_sel <- sel_read$value
# The fit controls hm's screen ran under: `conserve` decides the likelihood's
# constraint, so a screen without them would rank another model's candidates.
if (is.null(hm_sel$control)) {
  stop("hm-selection.rds records no fit controls, so this screen cannot fit the model hm's selection ran. ",
       "Run hm's selection runner again, then this runner.", call. = FALSE)
}
candidates <- Filter(length, hm_sel$candidates)
force_in <- hm_sel$force_in
pool <- unique(c(unlist(candidates), unlist(force_in)))
missing_cols <- setdiff(pool, names(d))
if (length(missing_cols)) {
  stop("The cohort has no column ", paste(missing_cols, collapse = ", "), ", which hm-selection.rds offers.",
       call. = FALSE)
}

# As hm's selection runner reads them: a factor whose levels are all numbers
# enters as a number, and a missing value stops here, naming the column.
audit <- hvtiRutilities::covariate_audit(d, pool)
if (any(grepl("^ERROR", audit$action))) {
  stop("covariate_audit() reports ERROR for: ", paste(audit$variable[grepl("^ERROR", audit$action)], collapse = ", "),
       ". Resolve these before screening.", call. = FALSE)
}
invisible(hvtiRtemplates:::.missing_cases(d, START = start_col, TIME = time_col, EVENT = event_col, COVARIATES = pool,
                                          action = "stop"))
# Only the model's columns are resampled, so the patient identifier never
# reaches the screen.
dd <- hvtiRutilities::covariates_to_numeric(d[unique(c(start_col, time_col, event_col, weight_col, pool))], pool)
resp <- hvtiRtemplates:::.hz_response(dd, start_col, time_col, event_col, hz_art$censoring$one_day, weight_col,
                                      fitted_as = "event")
# Several rows per patient is start/stop data, one row per patient segment. The
# screen then resamples patients, keeping each one's segments together, as SAS
# %HAZBOOT _TVC=1 _IDVAR= does; with one row per patient it resamples rows.
segmented <- hvtiRtemplates:::.repeats_patients(selection)

# ---- the screen ------------------------------------------------------------------
# The base model is hz's, shapes held at hz's estimates, with hm's forced-in
# variables in each phase, under hm's fit controls, as hm's selection runner
# fits it. hzr_bootstrap() refits each replicate under the base fit's controls.
phases <- hvtiRtemplates:::.hold_hz_shapes(hz_art$phases, coef(hz_art$deterministic))
for (p in names(phases)) {
  rhs <- if (length(force_in[[p]])) paste(force_in[[p]], collapse = " + ") else "1"
  phases[[p]]$formula <- stats::as.formula(paste("~", rhs))
}
scope <- lapply(candidates, function(v) stats::as.formula(paste("~", paste(v, collapse = " + "))))
# The fits run in an environment holding only what they use, so nothing they
# keep refers to `d` and its patient identifiers. id: the patient of each row,
# given as values rather than a column of the data, so the identifier still
# never reaches the screen's data. NULL resamples rows.
fit_env <- list2env(list(dd = resp$data, form = resp$form, phases = phases, scope = scope, ews = resp$event_weights,
                         objective = resp$objective,
                         control = hm_sel$control,
                         force_in = unique(unlist(force_in)), direction = hm_sel$direction,
                         criterion = hm_sel$criterion, n_boot = N_BOOT, seed = SEED, slentry = SLENTRY,
                         slstay = SLSTAY, max_steps = MAX_STEPS, id = if (segmented) d[[selection$id]]),
                    parent = globalenv())
environment(fit_env$form) <- fit_env
for (p in names(fit_env$phases)) environment(fit_env$phases[[p]]$formula) <- fit_env
for (p in names(fit_env$scope)) environment(fit_env$scope[[p]]) <- fit_env
local(base <- hazard(form, data = dd, event_weights = ews, dist = "multiphase", phases = phases, fit = TRUE,
                     objective = objective, control = control),
      envir = fit_env)
# Segmented rows fitted without their start stop here, before the screen.
hvtiRtemplates:::.check_segmented_fit(segmented, fit_env$base)
t0 <- Sys.time()
# The generator the draws come from, recorded before the screen runs, as
# hvtiRbootstrap::boot_bag() records it for the other runners.
rng_kind <- RNGkind()
local(bs <- hzr_bootstrap(base, n_boot = n_boot, seed = seed, scope = scope, direction = direction,
                          criterion = criterion, slentry = slentry, slstay = slstay, max_steps = max_steps,
                          force_in = force_in, id = id),
      envir = fit_env)
base <- fit_env$base
bs <- fit_env$bs

# The bag is a plain list. `boot` takes four fields of the result and no more:
# its `scope` holds formulas, and a formula saved whole carries the environment
# it was written in, the data included. The first base parameter must be free:
# the report's health check watches its spread.
# Each phase was offered the candidates hm's selection runner offered it.
offered <- lengths(candidates)
base_params <- paste0(names(phases), ".log_mu")
# The screen's definition, recorded as hvtiRbootstrap::boot_bag() records it for
# the bc, bl and br runners, so boot_pool_chunks() checks that chunks ran the
# same model rather than reading them as "hazard runner (unrecorded)". The
# formula is the base fit's with each phase's scope and then the phases, each
# one's shapes and which are held, then the screen's direction and criterion and
# the fit controls, as text: a formula object carries its environment, and with
# it the data. Chunks whose screen, controls or use of WEIGHT differ selected differently. Chunks whose phases differ fit different
# models and are refused rather than pooled. A commit, when the installer
# recorded one, says which codebase ran; a version alone cannot.
th_sha <- utils::packageDescription("TemporalHazard")$RemoteSha
if (is.null(th_sha)) th_sha <- NA_character_
model_text <- paste0(deparse1(resp$form), "; ",
                     paste0(names(bs$scope), ": ", vapply(bs$scope, deparse1, character(1)), collapse = "; "),
                     "; phases: ", hvtiRtemplates:::.hazard_phase_text(phases),
                     "; selection: direction = ", hm_sel$direction, ", criterion = ", hm_sel$criterion,
                     "; control: ", deparse1(hm_sel$control),
                     if (!is.null(weight_col)) "; WEIGHT: multiplies the event")
bag <- list(
  n_boot = bs$n_success, seed = SEED, slentry = SLENTRY, slstay = SLSTAY, max_steps = MAX_STEPS,
  base_params = base_params, requested = offered, usable = offered, n_rows = nrow(d),
  elapsed_mins = as.numeric(difftime(Sys.time(), t0, units = "mins")),
  manifest = list(sha256 = up$job_data$provenance$sha256), th_version = format(utils::packageVersion("TemporalHazard")),
  th_sha = th_sha, method = "stepwise", fraction = 1, fitter = "TemporalHazard::hzr_bootstrap",
  formula = model_text, rng_kind = rng_kind,
  boot = bs[c("replicates", "summary", "n_success", "n_failed")],
  resampled = if (segmented) "patients" else "rows",
  # How the screen applied WEIGHT, which the report and hm check; NULL without one.
  weights_as = if (!is.null(weight_col)) "event", weight = weight_col
)
# The hvtiR family's shared provenance record: seven fields, each present and
# typed, NA where a value is unknown.
# A seed that is not a whole number in integer range is recorded NA, not coerced with a warning.
seed_int <- if (is.numeric(SEED) && length(SEED) == 1L && !is.na(SEED) && SEED == trunc(SEED) &&
                  abs(SEED) <= .Machine$integer.max) as.integer(SEED) else NA_integer_
bag$provenance <- list(package = "TemporalHazard", version = bag$th_version, sha = th_sha,
                       method = "stepwise", seed = seed_int, rng_kind = rng_kind, time = t0)
# The rows this runner read, and the hand-offs it read them through: hz.rds,
# with hz's own lineage, and hm-selection.rds.
bag <- hvtiRtemplates:::.attach_handoff_lineage(
  bag, data = list(up$job_data$provenance),
  artifacts = c(hz_read$lineage$artifacts, list(hz_read$record), list(sel_read$record)),
  analysis = list(time = list(variable = time_col), event = list(variable = event_col, event = 1L, censored = 0L)),
  cohort = NULL, selection = selection
)
# The report reads chunks under its BOOT_PREFIX, "bh" unless you change it.
saveRDS(bag, file.path(set_dir, sprintf("bh.chunk%02d.rds", CHUNK)))
