#' Register a job's output only after a draft of it was read
#'
#' The review gate for a dataset a job writes: `bd` registers the study dataset
#' through it, and `cm-match` a named one. A draft render writes the file and
#' prints its SHA-256 in its report; a registering render registers the file only
#' when a report beside the job names those bytes, so what is registered is what
#' someone read.
#'
#' @param file Path of the file the render wrote.
#' @param dataset The dataset to register it as: `"study"` for the study dataset, which is `_study.yml`'s `built`,
#'   otherwise a named dataset under `additional_datasets`.
#' @param in_path The job file, `knitr::current_input(dir = TRUE)`; `NULL` outside a render.
#' @param partial `TRUE` when a chunk was skipped or `stop_here()` was set.
#' @param checks_missing Labels of check chunks that did not run.
#' @param sha256 The SHA-256 the render recorded when it wrote `file`.
#' @param root The study root.
#' @param parents Datasets this one derives from, recorded at first registration.
#' @return The registration step, one line for the report.
#' @noRd
.register_reviewed <- function(file, dataset, in_path, partial, checks_missing, sha256, root, parents = NULL) {
  stop_reg <- function(...) stop("register: ", ..., call. = FALSE)
  if (is.null(in_path)) {
    stop_reg("this is not a Quarto render, and running chunks by hand can leave a check out. ",
             "Render the job instead: with REGISTER <- FALSE first, then with REGISTER <- TRUE.")
  }
  if (isTRUE(partial)) {
    stop_reg("this render is partial (a chunk is skipped or stop_here() is set), so its checks did not all run ",
             "and it was not registered. Remove each skip and stop_here(), draft again, then register.")
  }
  if (length(checks_missing)) {
    stop_reg("these check chunks did not run: ", toString(checks_missing), ". A chunk with eval: false, or one deleted, ",
             "leaves its check out, so it was not registered. Restore each, draft again, then register.")
  }
  reports <- list.files(.draft_report_dirs(in_path), pattern = "[.]html$", full.names = TRUE)
  if (!length(reports)) {
    stop_reg("no draft report was found beside this job, so it was not registered. Render with REGISTER <- FALSE, ",
             "read the report, then render again with REGISTER <- TRUE.")
  }
  # The file is hashed again here, not trusted from the render's record: the file registered is the file read now.
  now <- digest::digest(file, algo = "sha256", file = TRUE)
  if (!identical(now, sha256)) {
    stop_reg("the file changed after this render wrote it (another job or render wrote ", basename(file), "), so it was ",
             "not registered. Draft again, read it, then register.")
  }
  text <- unlist(lapply(reports, readLines, warn = FALSE))
  if (!any(grepl(now, text, fixed = TRUE))) {
    stop_reg("the draft report names other bytes than this render wrote (a draft and a registering render under ",
             "different R versions always differ, since saveRDS records the version). Render with REGISTER <- FALSE, ",
             "read the report, then render again with REGISTER <- TRUE.")
  }
  config <- hvtiRutilities::study_config(root, require_data = FALSE)
  study <- identical(dataset, "study")
  # The study dataset is _study.yml's `built`; a named one is an entry under additional_datasets.
  entry <- if (study) list(built = config$built) else config$additional_datasets[[dataset]]
  if (if (study) is.null(entry$built) else !dataset %in% names(config$additional_datasets)) {
    if (study) {
      hvtiRutilities::register_data(file = basename(file), role = "study", root = root)
      return("Registered as the study dataset")
    }
    # register_data() records parents only for kind = "combined", so a dataset with parents is registered as one.
    kind <- if (length(parents)) "combined"
    hvtiRutilities::register_data(file = basename(file), dataset = dataset, role = "named", kind = kind, parents = parents,
                                  root = root)
    return(paste("Registered as the named dataset", dataset))
  }
  # update_manifest() reads the source the study registered under this name, not the file this render wrote, so a
  # different registered source would report success while readers still got the other file. Parents are fixed at
  # first registration, so a changed data selection must not slip in under the old record.
  if (!identical(entry$built, basename(file))) {
    stop_reg(dataset, " is registered from ", entry$built, ", and this job wrote ", basename(file), ", so nothing was ",
             "registered. Remove the dataset from _study.yml deliberately, or write the registered file name.")
  }
  canon <- function(x) sort(unique(ifelse(x == "built", "study", x)))
  if (!is.null(parents) && !identical(canon(as.character(entry$parents)), canon(parents))) {
    stop_reg(dataset, " was registered from ", toString(canon(as.character(entry$parents))), ", and this job's data selection is ",
             toString(canon(parents)), ", so nothing was registered. Change the parents of ", dataset,
             " in _study.yml deliberately, or restore the selection.")
  }
  owd <- setwd(root)
  on.exit(setwd(owd), add = TRUE)
  update <- hvtiRutilities::update_manifest(dataset = dataset)
  switch(update$action[[1L]],
    registered = ,
    migrated = paste("Registered as a new version of", if (study) "the study dataset" else dataset),
    unchanged = "Unchanged since the version registered: nothing to do",
    stop_reg("update_manifest() registered nothing (", update$action[[1L]], "): ", update$detail[[1L]])
  )
}

# Where a draft report of this job may be: beside the job and, when the project's _quarto.yml sets an output-dir,
# in this job's folder there. Quarto does not tell a render its output name, so the caller reads every report.
.draft_report_dirs <- function(in_path) {
  dirs <- dirname(in_path)
  project <- Sys.getenv("QUARTO_PROJECT_DIR")
  yml <- file.path(project, "_quarto.yml")
  if (nzchar(project) && file.exists(yml)) {
    out_dir <- tryCatch(yaml::read_yaml(yml)$project$`output-dir`, error = function(e) NULL)
    if (is.character(out_dir) && length(out_dir) == 1L) {
      rel <- substring(normalizePath(dirname(in_path)), nchar(normalizePath(project)) + 2L)
      dirs <- c(dirs, file.path(project, out_dir, rel))
    }
  }
  unique(dirs)
}
