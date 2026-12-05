# Companion runner for a `bh` bootstrap report: a multiphase hazard screen with TemporalHazard::hzr_bootstrap(), in chunks.
#
# add_job("bh", subject, type) writes this file beside the report, named
# bh.<subject>.<type>.runner.R. It is a job of its own and runs FIRST:
# it screens and saves the bag, and the report only reads that bag. Run it
# before rendering the report. Every study choice is marked by an EDIT marker
# below; work each marker and delete it.
#
# It runs for hours, so start it in the background, never with source() in an
# RStudio console: a session time limit or a dropped connection ends a sourced
# run, and that run saves nothing. From an R console in the study:
#
#   hvtiRtemplates::submit_job("<folder>/bh.<subject>.<type>.runner.R")
#
# It runs detached, from the study root and with the R of the session that
# submitted it, so it outlives that session. Follow it with job_status() on the
# same path, which names its log, <folder>/bh.<subject>.<type>.runner.run.log,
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
# runner reads its rows with hvtiRtemplates::read_job_data(), and it saves the
# selection that call records in the bag's lineage. The report prints that
# selection, and stops on a bag that carries none.
#
# The runner also keeps the patient identifier out of what it saves: it
# resamples only the model's columns, and the bag's `boot`
# field takes four fields of the hzr_bootstrap() result and no more.

# Written by add_job() from the file name, as in the report; the bag lands in
# this set's estimates directory, where the report reads it.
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
# this runner runs, in 1.2.1. Below 1.2.8 a screen's candidate refits dropped
# the base fit's objective, so a run on objective = "sas" selected against a
# different likelihood from the one it was fitted to, without a warning.
# 1.2.17 added hzr_bootstrap(id =), which resamples patients on start/stop rows.
if (utils::packageVersion("TemporalHazard") < "1.2.17") {
  stop("This runner needs TemporalHazard >= 1.2.17; ", utils::packageVersion("TemporalHazard"),
       " is installed. Below 1.2.8 hzr_bootstrap()'s selection refits dropped the base fit's objective, ",
       "so a screen could select against a different likelihood without a warning, and below 1.2.17 it ",
       "cannot resample patients on start/stop rows.\nUpdate it, then rerun.",
       call. = FALSE)
}

# MIGRATE-BEGIN: bh-pool
# EDIT: the candidate pool, every form offered, before any is dropped. It sets
# which columns are read and how many candidates each phase was offered; the
# scope in the hzr_bootstrap() call below must name the same columns.
POOL <- c("age", "female")
# MIGRATE-END: bh-pool

# EDIT: the rows to screen, as in any job. DATASET and ANALYSIS_SET name the
# data, WHERE keeps rows (for example quote(age >= 18)), ID names the patient
# identifier and KEY the columns a row is unique on.
# MIGRATE-BEGIN: bh-data
DATASET <- "built"
# MIGRATE-END: bh-data
ANALYSIS_SET <- NULL
WHERE <- NULL
ID <- "ccfid"
KEY <- ID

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

# The data contract. read_job_data() reads the rows, leaves MRN and eMRN out,
# and records the selection; the bag carries that selection to the report.
cfg <- hvtiRutilities::study_config()
job <- hvtiRtemplates::read_job_data(cfg, dataset = DATASET, analysis_set = ANALYSIS_SET, where = WHERE, id_col = ID, key_cols = KEY)
selection <- attr(job$record, "selection")
# Several rows per patient is start/stop data, one row per patient segment. The
# screen then resamples patients, keeping each one's segments together, as SAS
# %HAZBOOT _TVC=1 _IDVAR= does; with one row per patient it resamples rows.
segmented <- hvtiRtemplates:::.repeats_patients(selection)

# Only the model's columns are resampled, so the patient identifier never
# reaches the screen.
# MIGRATE-BEGIN: bh-columns
d <- job$data[c("iv_dead", "dead", POOL)]
# MIGRATE-END: bh-columns

# MIGRATE-BEGIN: bh-model
# EDIT: the shapes, from your hz job, held fixed as %hazboot does, and the time
# and event columns. The model formula is written literally in the hazard()
# call: the report's health check shows what a formula held in a variable does.
# For start/stop rows (SAS lcensor), add the start to `d` above and fit
# Surv(<start>, <stop>, <event>), as the hz job does.
phases <- list(early = hzr_phase("cdf", t_half = 0.05, nu = 1, m = 1, fixed = "shapes"),
               constant = hzr_phase("constant"))
base <- hazard(survival::Surv(iv_dead, dead) ~ 1, data = d, dist = "multiphase", phases = phases, fit = TRUE)
# MIGRATE-END: bh-model
# Segmented rows fitted without their start stop here, before the screen.
hvtiRtemplates:::.check_segmented_fit(segmented, base)
t0 <- Sys.time()
# The generator the draws come from, recorded before the screen runs, as
# hvtiRbootstrap::boot_bag() records it for the other runners.
rng_kind <- RNGkind()
# MIGRATE-BEGIN: bh-scope
# EDIT: the scope, written literally per phase: the same columns as POOL.
# id: the patient of each row, given as values rather than a column of `d`, so
# the identifier still never reaches the screen's data. NULL resamples rows.
bs <- hzr_bootstrap(base, n_boot = N_BOOT, seed = SEED, scope = list(early = ~ age + female, constant = ~ age + female),
                    slentry = SLENTRY, slstay = SLSTAY, max_steps = MAX_STEPS,
                    id = if (segmented) job$data[[selection$id]])
# MIGRATE-END: bh-scope

# The bag is a plain list. `boot` takes four fields of the result and no more:
# its `scope` holds formulas, and a formula saved whole carries the environment
# it was written in, the data included. The first base parameter must be free:
# the report's health check watches its spread.
# MIGRATE-BEGIN: bh-offered
offered <- c(early = length(POOL), constant = length(POOL))
base_params <- c("early.log_mu", "constant.log_mu")
# MIGRATE-END: bh-offered
# The screen's definition, recorded as hvtiRbootstrap::boot_bag() records it for
# the bc, bl and br runners, so boot_pool_chunks() checks that chunks ran the
# same model rather than reading them as "hazard runner (unrecorded)". The
# formula is the base fit's with each phase's scope and then the phases, each
# one's shapes and which are held, as text: a formula object carries its
# environment, and with it the data. Chunks whose phases differ fit different
# models and are refused rather than pooled. A commit, when the installer
# recorded one, says which codebase ran; a version alone cannot.
th_sha <- utils::packageDescription("TemporalHazard")$RemoteSha
if (is.null(th_sha)) th_sha <- NA_character_
model_text <- paste0(deparse1(stats::formula(base)), "; ",
                     paste0(names(bs$scope), ": ", vapply(bs$scope, deparse1, character(1)), collapse = "; "),
                     "; phases: ", hvtiRtemplates:::.hazard_phase_text(phases))
bag <- list(
  n_boot = bs$n_success, seed = SEED, slentry = SLENTRY, slstay = SLSTAY, max_steps = MAX_STEPS,
  base_params = base_params, requested = offered, usable = offered, n_rows = nrow(d),
  elapsed_mins = as.numeric(difftime(Sys.time(), t0, units = "mins")),
  manifest = list(sha256 = job$provenance$sha256), th_version = format(utils::packageVersion("TemporalHazard")),
  th_sha = th_sha, method = "stepwise", fraction = 1, fitter = "TemporalHazard::hzr_bootstrap",
  formula = model_text, rng_kind = rng_kind,
  boot = bs[c("replicates", "summary", "n_success", "n_failed")],
  resampled = if (segmented) "patients" else "rows"
)
# The hvtiR family's shared provenance record: seven fields, each present and
# typed, NA where a value is unknown.
# A seed that is not a whole number in integer range is recorded NA, not coerced with a warning.
seed_int <- if (is.numeric(SEED) && length(SEED) == 1L && !is.na(SEED) && SEED == trunc(SEED) &&
                  abs(SEED) <= .Machine$integer.max) as.integer(SEED) else NA_integer_
bag$provenance <- list(package = "TemporalHazard", version = bag$th_version, sha = th_sha,
                       method = "stepwise", seed = seed_int, rng_kind = rng_kind, time = t0)
attr(bag, "hvti_provenance") <- list(data = list(job$provenance), artifacts = list(), analysis = NULL, cohort = NULL,
                                     selection = selection)
out_dir <- file.path(hvtiRutilities::study_dir("estimates", cfg$root), paste0(SUBJECT, "-", TYPE))
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
# The report reads chunks under its BOOT_PREFIX, "bh" unless you change it.
saveRDS(bag, file.path(out_dir, sprintf("bh.chunk%02d.rds", CHUNK)))
