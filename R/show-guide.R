#' Show the reading notes in a job's report
#'
#' @description
#' Decides whether the "How to read this" notes that follow each figure and
#' table appear in a job's report. A template reads the answer from its setup
#' chunk as `.job$show_guide` and uses it as the `echo` of each note's `asis`
#' chunk, so a note that is off is left out of the report, not hidden in it.
#'
#' @details
#' The study chooses with one key in `_study.yml`:
#'
#' * `report_guide: draft`, the default and what a study without the key gets:
#'   the notes appear in a draft and are left out of a final render
#'   ([render_job()] with `final = TRUE`, or any render with
#'   `HVTI_TEMPLATE_STRICT` set).
#' * `report_guide: always`: in every report, final ones included, for a study
#'   whose readers want them.
#' * `report_guide: never`: in none.
#'
#' The key is read from `_study.yml` directly, not through
#' [hvtiRutilities::study_config()], so the answer does not depend on the rest
#' of the file passing its checks.
#'
#' @param root The study root, the folder that holds `_study.yml`.
#' @return `TRUE` when the notes appear, `FALSE` when they do not. Any
#'   `report_guide` other than `draft`, `always` or `never` is an error.
#' @examples
#' root <- tempfile("study")
#' dir.create(root)
#' writeLines("report_guide: always", file.path(root, "_study.yml"))
#' show_guide(root)
#' unlink(root, recursive = TRUE)
#' @export
show_guide <- function(root) {
  if (!is.character(root) || length(root) != 1L || is.na(root)) {
    stop("show_guide(): `root` must be the study root, one path.", call. = FALSE)
  }
  file <- file.path(root, "_study.yml")
  cfg <- if (file.exists(file)) {
    tryCatch(yaml::read_yaml(file), error = function(e) {
      stop("show_guide(): ", file, " is not valid YAML, so report_guide cannot be read: ", conditionMessage(e),
           "\nA value holding \": \" needs quotes.", call. = FALSE)
    })
  }
  # A YAML list (`- report_guide: never`) reads as an unnamed list, which would
  # pass is.list() and then find no key at all.
  if (!is.null(cfg) && (!is.list(cfg) || (length(cfg) && is.null(names(cfg))))) {
    stop("show_guide(): ", file, " must hold key: value pairs.", call. = FALSE)
  }
  mode <- cfg[["report_guide"]]
  if (is.null(mode)) mode <- "draft"
  if (!is.character(mode) || length(mode) != 1L || !mode %in% c("draft", "always", "never")) {
    # YAML reads a bare yes, no, on or off as TRUE or FALSE.
    hint <- if (is.logical(mode)) " YAML read a bare yes, no, on or off as a logical." else ""
    stop("show_guide(): report_guide in ", file, " must be draft, always or never, not ",
         paste(format(mode), collapse = ", "), ".", hint, call. = FALSE)
  }
  switch(mode, draft = !.strict_render(), always = TRUE, never = FALSE)
}
