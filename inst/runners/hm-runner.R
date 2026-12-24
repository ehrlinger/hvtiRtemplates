# Companion runner for an `hm` report: the covariate screen a SAS PROC HAZARD
# `selection` statement runs, with TemporalHazard::hzr_stepwise().
#
# add_job("hm", subject, type) writes this file beside the report, named
# hm.<subject>.<type>.runner.R. It is a job of its own and runs AFTER the hz
# job and BEFORE the hm report: it reads the hz fit's rows and shapes from
# hz.rds, screens the candidates with the shapes held there, as SAS holds them
# with `fixthalf fixnu fixm fixeta`, and saves hm-selection.rds. The report
# reads that file and prints the selection path and, step by step, the two
# tables SAS prints: the variables in the model and the variables not in it.
# Every study choice is marked by an EDIT marker below; work each marker and
# delete it.
#
# It runs for hours, so start it in the background, never with source() in an
# RStudio console: a session time limit or a dropped connection ends a sourced
# run, and that run saves nothing. From an R console in the study, run
# hvtiRtemplates::submit_job("<folder>/hm.<subject>.<type>.runner.R").
# It runs detached, from the study root and with the R of the session that
# submitted it, so it outlives that session. Follow it with job_status() on the
# same path, which names its log, <folder>/hm.<subject>.<type>@runner.run.log,
# and stop it with cancel_job(). Where submit_job() is not available, start it
# from a terminal on the server instead, from the study root, with the R the
# study's library was built for:
#
#   nohup env -u R_HOME /opt/R/<version>/bin/Rscript <folder>/hm.<subject>.<type>.runner.R \
#     > <folder>/hm.<subject>.<type>.runner.log 2>&1 &
#
# The study root's .Rprofile activates the study's packages, which is why both
# start there. inst/templates/README.md in hvtiRtemplates, "Run a runner from a
# terminal on the server", explains each part and how to follow the run.
#
# Two things here are the data contract and must survive your edits. The
# runner reads hz's rows through hz.rds, so it screens the cohort hz fitted and
# hm fits, and it saves the lineage that read records, which the report checks.
# What it saves holds no row of data: the steps, the step tables and the
# settings, never the fit, which keeps a copy of its data.

# Written by add_job() from the file name, as in the report; hz.rds is read
# from, and hm-selection.rds written to, this set's estimates directory.
SUBJECT <- "dead"
TYPE    <- "hz"

# EDIT: set FINISHED to TRUE once every EDIT: marker below is worked and
# deleted. Until then this runner stops here, before it reads anything: a
# screen run on placeholder candidates looks exactly like a result.
FINISHED <- FALSE
if (!FINISHED) {
  stop("This hm selection runner is unfinished: FINISHED is FALSE. It screens the candidates for the `hm` ",
       "report and saves the selection that report reads. Work every EDIT: marker in this file, set FINISHED <- TRUE, ",
       "then run it again.", call. = FALSE)
}

suppressPackageStartupMessages(library(TemporalHazard))

# Checked before the screen runs: hzr_stepwise() returns $step_tables, the
# per-step tables the report prints, from 1.3.2.
if (utils::packageVersion("TemporalHazard") < "1.3.2") {
  stop("This runner needs TemporalHazard >= 1.3.2; ", utils::packageVersion("TemporalHazard"),
       " is installed. hzr_stepwise() returns the per-step tables the hm report prints from 1.3.2.\n",
       "Update it, then rerun.", call. = FALSE)
}

# EDIT: the candidates offered to each phase, one entry per phase of the hz fit
# and named as it names them, from the variable blocks of YOUR .sas selection
# step. Every form offered, before any is dropped.
CANDIDATES <- list(early = c("age", "x1"), late = c("age", "x1"))

# EDIT: the variables each phase starts with and keeps, SAS's /I. An empty
# list starts every phase with no covariate. A variable named here is kept in
# every phase it is in, not only the phase that names it: hzr_stepwise() pins
# a variable by name, not by phase.
FORCE_IN <- list()

# EDIT: from YOUR .sas selection statement: sle=, sls= and maxsteps=. The hm
# report's SLENTRY, SLSTAY and MAX_STEPS must agree; it prints these.
SLENTRY   <- 0.1
SLSTAY    <- 0.07
MAX_STEPS <- 50L

# EDIT: "both" for a stepwise selection, where a variable may enter and leave;
# "forward" for SAS `selection forward`.
DIRECTION <- "both"

# EDIT: "score" screens on the Q statistic, as PROC HAZARD does; "wald" refits
# each candidate. The report prints which.
CRITERION <- "score"

# EDIT: conserve = FALSE if the SAS job carries `noconserve`, as in the hm report.
CONTROL <- list(n_starts = 5, maxit = 2000, conserve = FALSE)

# EDIT: names that are one concept in several forms, as
# c(lvef_ln = "lvef", lvef_sq = "lvef"); the report counts the step budget
# spent on a concept the model already had. Forms that share a stem are
# grouped without being listed.
CONCEPT_ALIASES <- character(0)

# EDIT: any fixed value; it must not change between runs. n_starts > 1
# perturbs its restarts randomly.
SEED <- 20260827L

# ---- the data contract -----------------------------------------------------------
# hz.rds names how hz chose its rows; read_upstream rebuilds exactly those rows
# and stops when they no longer match.
cfg <- hvtiRutilities::study_config(require_data = FALSE)
set_dir <- file.path(hvtiRutilities::study_dir("estimates", cfg$root), paste0(SUBJECT, "-", TYPE))
hz_read <- hvtiRtemplates:::.read_handoff(file.path(set_dir, "hz.rds"), "hazard-shape-model", cfg, "the hz job")
hz_art <- hz_read$value
up <- hvtiRtemplates:::.read_upstream_job_data(cfg, hz_read$lineage, list(), source = "hz.rds")
d <- up$job_data$data
time_col <- up$selection$time
event_col <- up$selection$event
start_col <- up$selection$start
# NULL unless hz weighted its events by the SAS job's WEIGHT; the screen weights them as hz did.
weight_col <- up$selection$weight
hvtiRtemplates:::.check_event_weights_engine(weight_col)
hvtiRtemplates:::.check_weighted_hz(hz_art$deterministic, weight_col)
# A case-weighted hz (CASE_WEIGHT) describes a weighted comparison, so this
# screen, which weights only by WEIGHT, would describe a different model.
if (!is.null(up$selection$case_weight)) {
  stop("hz.rds was fitted with CASE_WEIGHT (\"", up$selection$case_weight, "\"), a weighted comparison's hazard, and ",
       "this screen does not carry case weights. Screen an unweighted hz: scaffold a second hz job without ",
       "CASE_WEIGHT.", call. = FALSE)
}
# The rows hz fitted, by the counts hz.rds records; a mismatch names both.
invisible(hvtiRtemplates:::.check_upstream_cohort(d, hz_read$lineage, event = event_col, time = time_col,
                                                  source = "hz.rds"))
# The response is rebuilt from the time and event, which can rebuild an interval
# only for an event at time zero. An hz fit with any other interval-censored row
# used Shape B, whose bounds are not in the data: the screen would be on another
# response, and would say nothing.
n_interval <- sum(hz_art$deterministic$data$status == 2, na.rm = TRUE)
# Events at time zero that hz's ZERO_EVENT_TIME moved are moved here too, to the
# same time, so the screen fits the response hz fitted.
d <- hvtiRtemplates:::.apply_zero_event_time(d, time_col, event_col, hz_art$censoring$zero_event_time)
n_zero <- sum(hvtiRtemplates:::.zero_time_events(d, time_col, event_col))
if (n_interval != n_zero) {
  stop("hz fitted ", n_interval, " interval-censored row(s), and this runner can rebuild ", n_zero, " from ", time_col,
       " and ", event_col, ", the events at a time of zero. hz used Shape B, which the hm report does not carry ",
       "forward either.", call. = FALSE)
}

# Each entry names one phase, once, as the report's COVARIATES must.
for (what in c("CANDIDATES", "FORCE_IN")) {
  x <- get(what)
  if (!length(x)) next
  nm <- names(x)
  if (!is.list(x) || is.null(nm) || anyNA(nm) || !all(nzchar(nm)) || anyDuplicated(nm)) {
    stop("Name every ", what, " entry by its phase, once each, e.g. list(early = c(\"age\")).", call. = FALSE)
  }
  if (length(setdiff(nm, names(hz_art$phases)))) {
    stop(what, " names phases the hz fit does not have: ", paste(setdiff(nm, names(hz_art$phases)), collapse = ", "),
         ". Its phases are ", paste(names(hz_art$phases), collapse = ", "), ".", call. = FALSE)
  }
}
pool <- unique(c(unlist(CANDIDATES), unlist(FORCE_IN)))
if (!length(unlist(CANDIDATES))) stop("CANDIDATES offers no variable to any phase.", call. = FALSE)
missing_cols <- setdiff(pool, names(d))
if (length(missing_cols)) {
  stop("The cohort has no column ", paste(missing_cols, collapse = ", "), ".", call. = FALSE)
}

# As the hm report reads them: a factor whose levels are all numbers enters as a
# number, as in the SAS job, and a missing value stops here, naming the column.
audit <- hvtiRutilities::covariate_audit(d, pool)
if (any(grepl("^ERROR", audit$action))) {
  stop("covariate_audit() reports ERROR for: ", paste(audit$variable[grepl("^ERROR", audit$action)], collapse = ", "),
       ". Resolve these before screening.", call. = FALSE)
}
invisible(hvtiRtemplates:::.missing_cases(d, START = start_col, TIME = time_col, EVENT = event_col, COVARIATES = pool,
                                          action = "stop"))
# Only the model's columns, so the patient identifier never reaches the screen.
dd <- hvtiRutilities::covariates_to_numeric(d[unique(c(start_col, time_col, event_col, weight_col, pool))], pool)
resp <- hvtiRtemplates:::.hz_response(dd, start_col, time_col, event_col, hz_art$censoring$one_day, weight_col,
                                      fitted_as = "event")

# ---- the screen ------------------------------------------------------------------
# The base model is hz's, shapes held at hz's estimates, with FORCE_IN in each
# phase: the model stage 1 of the hm report fits, before any candidate enters.
phases <- hvtiRtemplates:::.hold_hz_shapes(hz_art$phases, coef(hz_art$deterministic))
for (p in names(phases)) {
  rhs <- if (length(FORCE_IN[[p]])) paste(FORCE_IN[[p]], collapse = " + ") else "1"
  phases[[p]]$formula <- stats::as.formula(paste("~", rhs))
}
scope <- lapply(CANDIDATES, function(v) stats::as.formula(paste("~", paste(v, collapse = " + "))))
# The fits run in an environment holding only what they use, so nothing they
# keep refers to `d` and its patient identifiers.
fit_env <- list2env(list(dd = resp$data, form = resp$form, phases = phases, scope = scope, control = CONTROL,
                         ews = resp$event_weights, objective = resp$objective, force_in = unique(unlist(FORCE_IN)),
                         direction = DIRECTION, criterion = CRITERION,
                         slentry = SLENTRY, slstay = SLSTAY, max_steps = MAX_STEPS),
                    parent = globalenv())
environment(fit_env$form) <- fit_env
for (p in names(fit_env$phases)) environment(fit_env$phases[[p]]$formula) <- fit_env
for (p in names(fit_env$scope)) environment(fit_env$scope[[p]]) <- fit_env
t0 <- Sys.time()
old_seed <- if (exists(".Random.seed", globalenv())) get(".Random.seed", globalenv()) else NULL
set.seed(SEED)
local({
  base <- hazard(form, data = dd, event_weights = ews, dist = "multiphase", phases = phases, fit = TRUE,
                 objective = objective, control = control)
  sw <- hzr_stepwise(base, scope = scope, data = dd, direction = direction, criterion = criterion,
                     slentry = slentry, slstay = slstay, max_steps = max_steps, force_in = force_in, trace = FALSE)
}, envir = fit_env)
if (!is.null(old_seed)) assign(".Random.seed", old_seed, envir = globalenv())
sw <- fit_env$sw

# ---- the save ----------------------------------------------------------------------
# The covariates of the final model, by name, once each however many phases
# hold them: the report counts the forms of one concept among them.
# in_model names each parameter <phase>.<variable>.
final <- sw$step_tables[[length(sw$step_tables)]]$in_model
selected <- unique(intersect(substring(final$parameter, nchar(final$phase) + 2L), pool))
selection_rds <- list(
  slentry = SLENTRY, slstay = SLSTAY, max_steps = MAX_STEPS, direction = DIRECTION, criterion = CRITERION,
  candidates = CANDIDATES, force_in = FORCE_IN, control = CONTROL, seed = SEED,
  steps = sw$steps, step_tables = sw$step_tables, criteria = sw$criteria,
  hit_cap = nrow(sw$steps) >= MAX_STEPS, selected = selected, concept_aliases = CONCEPT_ALIASES,
  # How the screen applied WEIGHT, which the report checks against its own fit; NULL without one.
  weights_as = if (!is.null(weight_col)) "event", weight = weight_col,
  converged = isTRUE(sw$fit$converged), th_version = format(utils::packageVersion("TemporalHazard")),
  elapsed_mins = as.numeric(difftime(Sys.time(), t0, units = "mins"))
)
selection_rds <- hvtiRtemplates:::.attach_handoff_lineage(
  selection_rds,
  # The rows this runner read; hz's own lineage is in the artifacts, and the
  # report reads hz's data from hz.rds itself.
  data = list(up$job_data$provenance),
  artifacts = c(hz_read$lineage$artifacts, list(hz_read$record)),
  analysis = list(time = list(variable = time_col), event = list(variable = event_col, event = 1L, censored = 0L)),
  cohort = NULL,
  selection = up$selection
)
saveRDS(selection_rds, file.path(set_dir, "hm-selection.rds"))
