#' Add the vars pieces file to a study
#'
#' @description
#' Writes `R/vars.R` into a study from the package's template: the study's
#' vars pieces, the R form of SAS's `vars.sas`, as small named functions that
#' a job runs through [read_job_data()]'s `vars` argument. The file starts with
#' one piece, `vars_transforms()`, holding one `hvtiRdatabuild::transform_ln()`
#' call marked `EDIT:`, and `vars_all()`, which runs every piece in order.
#'
#' @details
#' Every job sources the study's `R/` when it starts, so the pieces are found
#' by name: a job sets `VARS <- c("vars_transforms")` and passes it on as
#' `read_job_data(vars = VARS)`. The pieces run on the whole study dataset,
#' before the job's `WHERE`, and write only through actions that record what
#' they did; [read_job_data()] says what it refuses.
#'
#' The file accumulates the study's edits, so it is never overwritten: a study
#' that has one already gets an error naming it. Its first two lines are R
#' comments naming the package version, a hash of the template's text and the
#' commit the package was installed from, as [add_job()] stamps a job, so the
#' text it was copied from can be found later.
#'
#' @param root The study root. `NULL`, the default, finds it above the working
#'   directory, as [add_job()] does.
#'
#' @return The path written, invisibly.
#'
#' @examples
#' root <- file.path(tempdir(), "add-vars-example")
#' dir.create(root)
#' hvtiRutilities::study_setup(root, "Example", 1L, adopt = TRUE, cleanup = FALSE, renv = FALSE)
#' path <- add_vars(root)
#' cat(readLines(path, n = 3), sep = "\n")
#' unlink(root, recursive = TRUE)
#' @export
add_vars <- function(root = NULL) {
  if (is.null(root)) root <- .default_study_root("add_vars")
  dest <- file.path(root, "R", "vars.R")
  if (file.exists(dest)) {
    stop("add_vars(): ", dest, " already exists. A study's vars.R holds its own edits, so it is never ",
         "overwritten: edit it, or move it aside first.", call. = FALSE)
  }
  dir.create(dirname(dest), showWarnings = FALSE, recursive = TRUE)
  src <- system.file("study", "vars.R", package = "hvtiRtemplates", mustWork = TRUE)
  if (!file.copy(src, dest)) {
    stop("add_vars(): could not write ", dest, ".", call. = FALSE)
  }
  .stamp_r_file(dest, "vars.R", src)
  invisible(dest)
}
