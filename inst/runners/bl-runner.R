# Companion runner for a `bl` bootstrap report: a logistic screen with boot_select() and fit_logistic().
#
# add_job("bl", subject, type) writes this file beside the report, named
# bl.<subject>.<type>.runner.R. It is a job of its own and runs FIRST:
# it screens and saves the bag, and the report only reads that bag. Run it
# before rendering the report. Every study choice is marked by an EDIT marker
# below; work each marker and delete it.
#
# It runs for hours, so start it in the background, never with source() in an
# RStudio console: a session time limit or a dropped connection ends a sourced
# run, and that run saves nothing. From an R console in the study, run
# hvtiRtemplates::submit_job("<folder>/bl.<subject>.<type>.runner.R").
# It runs detached, from the study root and with the R of the session that
# submitted it, so it outlives that session. Follow it with job_status() on the
# same path, which names its log, <folder>/bl.<subject>.<type>@runner.run.log,
# and stop it with cancel_job(). Where submit_job() is not available, start it
# from a terminal on the server instead, from the study root, with the R the
# study's library was built for:
#
#   nohup env -u R_HOME /opt/R/<version>/bin/Rscript <folder>/bl.<subject>.<type>.runner.R \
#     > <folder>/bl.<subject>.<type>.runner.log 2>&1 &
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
# resamples only the model's columns, and boot_bag() keeps
# coefficients, counts and settings: no row of data.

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
  stop("This logistic bootstrap runner is unfinished: FINISHED is FALSE. It screens the candidates for the `bl` ",
       "report and saves the bag that report reads. Work every EDIT: marker in this file, set FINISHED <- TRUE, ",
       "then run it again.", call. = FALSE)
}

suppressPackageStartupMessages(library(hvtiRbootstrap))

# The report's own floor, checked here before the screen runs: below 0.9.3
# boot_select() records `sle` and `sls` and then selects on AIC, so a screen of
# hours would finish and then be refused by the report. 0.9.8 is the runner's own
# floor: boot_select() takes n_boot = from that release.
if (utils::packageVersion("hvtiRbootstrap") < "0.9.8") {
  stop("This runner needs hvtiRbootstrap >= 0.9.8; ",
       utils::packageVersion("hvtiRbootstrap"), " is installed. boot_select() takes n_boot = from 0.9.8. boot_bag() ",
       "converts a boot_select() screen into the bag the report reads, and ",
       "nothing below 0.9.2 has such a function; below 0.9.3 the screen ",
       "recorded `sle` and `sls` but selected on AIC, so the report's provenance ",
       "table would name criteria it never used.\nUpdate it, then ",
       "rerun.", call. = FALSE)
}

# MIGRATE-BEGIN: bl-model
# EDIT: the outcome column.
OUTCOME <- "outcome"

# EDIT: the candidate pool, every form offered, before any is dropped. Screen
# every form; the report groups them when it reads.
POOL <- c("age", "female")
# MIGRATE-END: bl-model

# EDIT: the rows to screen, as in any job. DATASET and ANALYSIS_SET name the
# data, WHERE keeps rows (for example quote(age >= 18)), ID names the patient
# identifier and KEY the columns a row is unique on.
# MIGRATE-BEGIN: bl-data
DATASET <- "built"
# MIGRATE-END: bl-data
ANALYSIS_SET <- NULL
WHERE <- NULL
ID <- "ccfid"
KEY <- ID

# MIGRATE-BEGIN: bl-screen
# EDIT: from YOUR .sas %bootreg call: resampl=, sle= and sls=. The seed makes
# the run reproducible; the report prints it.
N_REP <- 1000
SLE <- 0.10
SLS <- 0.05
SEED <- 20260101
# MIGRATE-END: bl-screen

# The data contract. read_job_data() reads the rows, leaves MRN and eMRN out,
# and records the selection; the bag carries that selection to the report.
cfg <- hvtiRutilities::study_config(require_data = FALSE)
job <- hvtiRtemplates::read_job_data(cfg, dataset = DATASET, analysis_set = ANALYSIS_SET, where = WHERE, id_col = ID, key_cols = KEY)
selection <- attr(job$record, "selection")

# Only the model's columns are resampled, so the patient identifier never
# reaches the screen.
model <- stats::reformulate(POOL, response = OUTCOME)
d <- job$data[all.vars(model)]
screen <- boot_select(d, model, fit_logistic, n_boot = N_REP, sle = SLE, sls = SLS, seed = SEED)
bag <- boot_bag(screen, base_params = "(Intercept)", requested = length(POOL),
                manifest = list(sha256 = job$provenance$sha256))
attr(bag, "hvti_provenance") <- list(data = list(job$provenance), artifacts = list(), analysis = NULL, cohort = NULL,
                                     selection = selection)
out_dir <- file.path(hvtiRutilities::study_dir("estimates", cfg$root), paste0(SUBJECT, "-", TYPE))
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
saveRDS(bag, file.path(out_dir, "bl.rds"))
