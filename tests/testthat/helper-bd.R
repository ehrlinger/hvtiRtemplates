# The bd build job's fixture: a synthetic master snapshot made the way a real
# one is, a SAS dataset run through hvtiRdatabuild::snapshot_master(), so the
# parquet and its sidecar are the real formats. Every value is simulated.

bd_skip <- function() {
  # The job stops below 1.5.24, the first hvtiRutilities whose declare_data() takes key_cols =, and below
  # hvtiRdatabuild 0.3.8, the package's floor (compare_built() takes id_col = for the rebuild comparison from 0.3.5).
  testthat::skip_if_not_installed("hvtiRutilities", "1.5.24")
  testthat::skip_if_not_installed("hvtiRdatabuild", "0.3.8")
  testthat::skip_if_not_installed("arrow")
  testthat::skip_if_not_installed("haven")
}

# The end-to-end tests also render through Quarto.
bd_quarto_skip <- function() {
  bd_skip()
  testthat::skip_if_not_installed("quarto")
  testthat::skip_if_not(quarto::quarto_available())
}

bd_master <- function(n = 200L, .local_envir = parent.frame()) {
  dir <- withr::local_tempdir("bd-master-", .local_envir = .local_envir)
  d <- hvtiRutilities::generate_survival_data(n = n, seed = 20261002)
  d$dt_surg <- as.Date(paste0(d$origin_year, "-06-15"))
  d$mrn <- sprintf("M%07d", seq_len(n))
  # write_sas() is superseded in haven, and warns so; it still writes a file
  # haven and snapshot_master() read back.
  suppressWarnings(haven::write_sas(d, file.path(dir, "built.sas7bdat")))
  writeLines("data m; run;", file.path(dir, "bd.data.sas"))
  cfg <- file.path(dir, "master.yml")
  writeLines(c("name: master_syn", "key: [ccfid]", paste0("snapshots: ", dir), "current: built.sas7bdat",
               paste0("build_program: ", file.path(dir, "bd.data.sas"))), cfg)
  out <- file.path(dir, "snapshot")
  utils::capture.output(suppressMessages(
    hvtiRdatabuild::snapshot_master(hvtiRdatabuild::read_master_config(cfg), out, which = "current")
  ))
  list(parquet = file.path(out, "built.parquet"), data = d)
}

bd_study <- function(.local_envir = parent.frame()) {
  root <- withr::local_tempdir("bd-study-", .local_envir = .local_envir)
  suppressMessages(hvtiRutilities::study_setup(
    root, study = "bd test", study_tracker_id = 9L,
    adopt = TRUE, cleanup = FALSE, renv = FALSE
  ))
  normalizePath(root)
}

# Scaffold the job and apply `edits`, each a regex matching exactly one line
# and the line that replaces it, as a study author's edits would.
bd_job <- function(root, edits = list()) {
  job <- add_job("bd", "study", "build", root = root)
  lines <- readLines(job, warn = FALSE)
  for (pattern in names(edits)) {
    hit <- grep(pattern, lines)
    if (length(hit) != 1L) stop("Expected one line matching ", pattern, call. = FALSE)
    lines[hit] <- edits[[pattern]]
  }
  writeLines(lines, job)
  job
}

# The job a simulated render stands for: in the study's datasets folder, as add_job() puts a bd job. It is never
# written; a render's only trace the chunks read is where it sits and what it is called.
bd_sim_job <- function(root) {
  dir <- hvtiRutilities::study_dir("datasets", root)
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  file.path(normalizePath(dir), "bd.study.build.qmd")
}

# The draft report a render of the simulated job would leave beside it.
bd_sim_html <- function(root) sub("[.]qmd$", ".html", bd_sim_job(root))

# What a Quarto render has that running chunks by hand does not: knitr::current_input(), which the setup chunk
# records as .in, and the job's name. Set after the setup chunk has run, because a chunk run by hand finds neither.
bd_sim_render <- function(env, root) {
  job <- bd_sim_job(root)
  env$.in <- sub("[.]qmd$", ".rmarkdown", job)
  env$.job_file <- basename(job)
  invisible(env)
}

# Run the job's chunks in a fresh environment from inside the study, so the
# setup chunk finds the root from the working directory as it does outside a
# render. `choices` overwrite the study choices after that chunk runs. `render = FALSE` leaves the chunks as
# run by hand, with no input file. The stdout of the chunks is kept in $.run_stdout.
bd_run <- function(root, choices,
                   labels = c("setup", "set", "edit-study-choices", "check-choices", "read-master",
                              "cohort", "derive", "write-built", bd_check_labels, "register"),
                   render = TRUE) {
  env <- new.env(parent = globalenv())
  # The template's default checks name columns of a study the test does not have: a run that names none runs none.
  if (!"CROSSTABS" %in% names(choices)) choices$CROSSTABS <- list()
  if (!"CHECKS" %in% names(choices)) choices$CHECKS <- list()
  if (!"EVENT" %in% names(choices)) choices["EVENT"] <- list(NULL)
  is_setup <- labels %in% c("setup", "set")
  env$.run_stdout <- withr::with_dir(root, utils::capture.output({
    hazard_run("bd", labels[is_setup], env)  # nolint: object_usage_linter.
    if (render) bd_sim_render(env, root)
    hazard_run("bd", labels[!is_setup], env, choices)  # nolint: object_usage_linter.
  }))
  env
}

# The dated versions registered from the study's working file, and the provenance
# row the manifest records for one of them.
# Since hvtiRutilities#243 a superseded version moves to datasets/_archive/, so
# both folders are listed, current and superseded alike.
bd_versions <- function(root, stem = "study_cohort") {
  datasets <- hvtiRutilities::study_dir("datasets", root)
  pattern <- paste0("^", stem, "_[0-9]{8}(_r[0-9]+)?[.]parquet$")
  sort(c(list.files(datasets, pattern = pattern), list.files(file.path(datasets, "_archive"), pattern = pattern)))
}

bd_current_version <- function(root) {
  .manifest_find(root, source = hvtiRutilities::study_config(root)$built)$version_file
}

bd_provenance <- function(root, version = bd_current_version(root)) {
  yaml::read_yaml(file.path(root, "manifest.yaml"))$provenance[[version]]
}

# The build's own choices for the check tests, with the four check sections set to columns the
# synthetic master carries. `...` overrides any of them.
bd_check_choices <- function(m, register = FALSE, ...) {
  base <- list(MASTER = m$parquet, KEEP = c("age", "sex", "iv_dead", "dead", "dt_surg"),
               EXCLUDE = list(age < 40 ~ "Under 40"), REGISTER = register,
               CROSSTABS = list(c("dead", "sex")), EVENT = "dead", FOLLOWUP = "iv_dead",
               CHECKS = list(iv_dead <= 0 ~ "Follow-up of zero or less"), PRINT_COLS = c("ccfid", "iv_dead"))
  # Replaced, not merged: modifyList() merges two unnamed lists of rules into the first.
  over <- list(...)
  base[names(over)] <- over
  base
}

bd_check_labels <- c("rebuild", "crosstabs", "followup", "tbl-checks")

# Run bd through write-built, apply `change` to the data frame it wrote, as a rebuild with a changed
# derivation would leave it, then run the check chunks in `labels`. Returns the environment, with the
# check chunks' stdout in $.stdout and what they wrote to stderr (the console) in $.stderr.
bd_check_run <- function(root, choices, change = identity, labels = bd_check_labels) {
  env <- bd_run(root, choices, labels = c("setup", "edit-study-choices", "check-choices", "read-master", "cohort",
                                          "derive", "write-built"))
  env$d <- change(env$d)
  env$.stderr <- utils::capture.output(
    env$.stdout <- withr::with_dir(root, utils::capture.output(
      hazard_run("bd", labels, env), type = "output"  # nolint: object_usage_linter.
    )),
    type = "message"
  )
  env
}

# The code of one chunk of the template, for a test that prints the value a chunk ends on, as a render does.
bd_chunk_code <- function(label) {
  src <- readLines(hazard_template("bd"), warn = FALSE)  # nolint: object_usage_linter.
  at <- which(trimws(src) == paste0("#| label: ", label))
  end <- at + which(src[(at + 1L):length(src)] == "```")[1L]
  src[(at + 1L):(end - 1L)]
}

# A registering render registers only the bytes a draft render named in its report, so a test that means a normal
# registration runs the draft first: the same choices with REGISTER = FALSE. A render leaves its report, the
# stdout of its chunks and the table the Report section ends on, beside the job when it ran to the end; a draft
# that stopped leaves none, as Quarto leaves no HTML for a failed render. The report is written by this one
# helper and carries whatever the template printed: the hash only reaches it through the template's own table.
bd_draft <- function(root, choices, labels = NULL, ...) {
  choices <- utils::modifyList(choices, list(REGISTER = FALSE))
  env <- if (is.null(labels)) bd_run(root, choices, ...) else bd_run(root, choices, labels, ...)
  shown <- eval(parse(text = bd_chunk_code("tbl-report-source")), envir = env)
  report <- withr::with_dir(root, utils::capture.output(print(shown)))
  writeLines(c(env$.run_stdout, report), bd_sim_html(root))
  invisible(env)
}
