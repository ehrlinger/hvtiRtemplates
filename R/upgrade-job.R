#' Rewrite a job from the current version of its template
#'
#' @description
#' Upgrades **one job**: the file you name in `path`. It does not
#' look for other jobs, so to upgrade several, call it once for each.
#'
#' A job is a copy of its template as it stood on the day [add_job()]
#' wrote it. `upgrade_job()` writes the job again from the template as it
#' stands now and carries the study's choices across, so a job keeps up with
#' its template without re-entering every choice by hand.
#'
#' @section Upgrading a job:
#' Name the job's `.qmd` file. From the study root, a cohort EDA job is
#' \preformatted{upgrade_job("10_descriptive/dc.general.cohort.eda.qmd")}
#' and several jobs are upgraded one call each:
#' \preformatted{for (job in c("10_descriptive/dc.general.cohort.eda.qmd",
#'               "10_descriptive/dc.general.cohort.gfup.qmd")) {
#'   upgrade_job(job)
#' }}
#' You never name the template: the job's file name says which one it is.
#' The job must sit inside its study; leave `root` out unless you want to
#' name a different directory of the same study.
#'
#' Afterwards, render the job and read its report, in the `_archive`
#' folder beside it as `<job>.<stamp>-upgrade.md`, for the chunks to
#' check. The old job is kept there too, as `<job>.<stamp>.pre-upgrade`,
#' and the stamp, the date and time of the upgrade, pairs the two. The job's
#' own folder is left holding the job, and the same job can be upgraded again
#' with nothing moved aside: each upgrade that changes it adds its own pair. A pair whose
#' stamp is already used, from an upgrade in the same second, takes a shared
#' `-2`, `-3` suffix after the stamp.
#'
#' An upgrade before version 1.5.1 left its pair beside the job instead, as
#' `<job>.qmd.pre-upgrade` and `<job>-upgrade.md`. The next upgrade
#' moves such a pair into `_archive` as `<job>.<stamp>.pre-upgrade` and
#' `<job>.<stamp>-upgrade.md`, the stamp taken from the report's modification time. A copy renamed
#' by hand, such as `<job>.qmd.pre-upgrade-20261020`, is left where it is.
#'
#' @details
#' The template is read from the job's file name, in either spelling
#' [add_job()] has used. A study's choices are the top-level
#' assignments to an upper-case name, such as `DATASET <- "built"`, in the
#' job's `edit-*` chunks. In the `edit-study-choices` chunk an assignment to
#' a lower-case name is a choice too, when the current template's chunk also
#' has it: `hz`'s `phases` and `theta0`, `ac`'s `grid` and `labs`, `hp`'s
#' `years` and `t_max`. Each choice the current template also has
#' replaces the template's assignment, its source text unchanged, multi-line
#' values included. `SUBJECT` and `TYPE` are not carried: the file
#' name owns them. Where the job had resolved a choice's `EDIT:` marker,
#' the upgraded job drops the template's marker for it too.
#'
#' Nothing is dropped silently. A choice the current template no longer has is
#' written, commented out, at the end of the template's
#' `edit-study-choices` chunk under a new `EDIT:` marker, so the job
#' renders as a draft until someone decides.
#'
#' Code in the `edit-*` and `optional-*` chunks, such as `hz`'s Shape B in
#' `edit-start`, is merged from three texts: the template the job was copied
#' from, read from the job's stamp and the archive of template texts, the job,
#' and the current template. A line only the study changed is kept, and a line
#' only the template changed takes the template's text. Where both changed,
#' the study's code is kept and the template's version is written below it,
#' commented out under an `EDIT:` marker. Where the job's template cannot be
#' found, as for a job scaffolded before add_job() stamped its jobs, a chunk
#' whose code differs from the current template keeps the study's code, again
#' with the template's chunk commented out under a marker. The report's Code
#' carried section names each such chunk. add_job() also records,
#' on a second comment line under the stamp, the commit hvtiRtemplates was
#' installed from (`unknown` for a local source or tarball). A job scaffolded
#' from a branch or pull request has a template text the archive never held;
#' its report then names that commit and the `git show` that reads the text.
#' A job whose template text has not changed keeps its stamp and its install
#' line, or its lack of one, so neither a reinstall nor a version bump that left
#' its template as it was makes it out of date; a runner's stamp is kept the
#' same way. Prose and the other
#' chunks come from the current template, and the report lists every chunk
#' that may hold an edit.
#'
#' A study's own comment above a choice, such as the reasons for leaving
#' variables out of `PREDICTORS`, is carried with the choice and written
#' directly above it, below the current template's comment. A comment line
#' counts as the study's when no version of the template has it in that chunk;
#' the template's earlier wording is left behind. The report names the old
#' lines carried, so they can be checked against the new comment above them.
#'
#' A comment at the end of a choice's line, such as `TREESIZE <- 25  # chosen
#' by the search`, is the study's too, unless it is the template's wording: a
#' version of the template wrote it there, or it still carries an `EDIT:`
#' marker. The study's comment takes the place of the current template's
#' comment at the end of that line, and the report names the template's
#' wording it replaced. Where the current template's line goes on with code
#' after the choice, the study's comment goes on a line of its own above the
#' choice. A `;` before a comment is read as a separator, not code.
#'
#' The one exception is the job's description. Where the template opens with
#' an `EDIT:` comment asking for it, the text the old job has in that
#' place is carried instead, once the study has deleted the comment's marker.
#' While the marker stands, the report names those lines for review.
#'
#' Both files go to `_archive` in the upgraded job's folder, created if
#' it is missing. Quarto renders nothing in a folder whose name starts with
#' `_`, and the old job's `.pre-upgrade` extension keeps it from
#' being rendered by hand too, which would write its figures over the current
#' job's. The old job keeps its own name before the stamp; the report takes the
#' upgraded job's. The upgraded job takes the name [add_job()]
#' would give it today, so a job named before 2026-10 moves to the
#' `.`-separated spelling. The report records the
#' template, the package version, the old job's checksum, and the choices
#' carried, not placed and new, with the chunks to review. It names choices
#' and lines but never quotes their values, since a value can identify a
#' patient. The upgrade refuses to overwrite any existing file.
#'
#' One upgrade writes a second job. A `vt-fit` job from before 2026-12-02 judged
#' eligibility itself; that judgment is now the `vt-eligibility` job's. Such a
#' job, one holding `ELIGIBILITY` and no `ELIG_SET`, is split: its eligibility
#' choices, with the data, arm and seed choices they need, go to a new
#' `vt-eligibility` job beside it, and the upgraded job, now `vt-survival_fit`, reads that job's
#' set through `ELIG_SET`, under an `EDIT:` marker. Where the old job named no
#' `ELIGIBILITY_VARS`, its `PREDICTORS`, or its `VP_SET`, become the variables
#' judged on, also under a marker, and its `NTREE` becomes `PS_NTREE`, so the new
#' job flags the patients the old one did. A job that judged eligibility alone,
#' with `TIME <- NULL`, becomes the `vt-eligibility` job and no `vt-survival_fit` job is
#' written. The split refuses when a `vt-eligibility` job of that name exists.
#'
#' A job with a runner beside it, such as `bh` or `hm`, has its runner upgraded
#' with it. A runner's choices are its top-level upper-case assignments, such as
#' `N_BOOT <- 20L`, and each is carried, left open or set aside under a marker
#' as a job's is. [add_job()] stamps a runner as it stamps a job, on R comment
#' lines at its top, so its other code is merged as a job's `edit-*` chunk is:
#' the study's edits are kept, and where the template changed the same lines
#' its version is commented out below them under a marker. A runner from
#' before runners were stamped, or one whose stamp names a text the archive does
#' not hold, has no known base, so every line other than its choices comes from
#' the template's current runner, as before; for the latter the report gives the
#' `git show` that reads that text. A runner gains a stamp only when the upgrade
#' rewrites it. The old runner goes to `_archive`
#' under the job's stamp, and the report gains a Runner section. A job with no
#' runner gets the template's, as [add_job()] gives it, and a runner the
#' template no longer has is left as it is.
#'
#' A message says what happened and, after an upgrade, names the archived files.
#' A job the upgrade would not change is left alone: the message says so, and no
#' new pair is added to `_archive`. A pair an older upgrade left beside the job
#' still moves there. A job holding code outside its choices is one the upgrade
#' would change, even when the template has not moved: that code leaves the job,
#' and the archived copy keeps it.
#'
#' @param path The one job to upgrade: its `.qmd` file, relative to the
#'   working directory or absolute, such as
#'   `"10_descriptive/dc.general.cohort.eda.qmd"`.
#' @param root Any directory in the study, used only to locate the study root.
#'   Defaults to the directory of `path`, which is right for any job
#'   inside its study.
#' @param dir Deprecated: the old name of `root`. It works, with a warning,
#'   for one more release; giving both is an error.
#' @param open Logical. `TRUE`, the default, opens the job in the editor
#'   afterwards, whether or not it changed. The editor is opened only in an
#'   interactive session.
#'
#' @return The upgraded job's path, invisibly. The report is in the
#'   `_archive` folder beside it.
#' @seealso [add_job()], [migrate_job()]
#' @examples
#' \donttest{
#' root <- file.path(tempdir(), "upgrade-job-example")
#' invisible(hvtiRutilities::study_setup(root, "Example", 1L, renv = FALSE))
#' job <- add_job("dc", "cohort", "eda", root = root, qualifier = "general")
#' # A study choice, made in the job.
#' lines <- readLines(job)
#' lines <- sub('^DATASET <- "built"', 'DATASET <- "built_r"', lines)
#' writeLines(lines, job)
#' upgraded <- upgrade_job(job)
#' grep("^DATASET <- ", readLines(upgraded), value = TRUE)
#' unlink(root, recursive = TRUE)
#' }
#' @export
upgrade_job <- function(path, root = NULL, dir, open = TRUE) {
  if (!missing(dir)) root <- .take_renamed("upgrade_job", "dir", "root", dir, !missing(root))
  tryCatch(.check_scalar_string("path", path), error = function(e) {
    stop("upgrade_job(): ", sub("^template selection: ", "", conditionMessage(e)), call. = FALSE)
  })
  if (!file.exists(path) || dir.exists(path)) stop("upgrade_job(): job not found: ", path, call. = FALSE)
  if (!grepl("[.]qmd$", path)) stop("upgrade_job(): a job is a .qmd file: ", path, call. = FALSE)
  path <- normalizePath(path, winslash = "/")
  root <- hvtiRutilities::study_root(if (is.null(root)) dirname(path) else root)
  root <- normalizePath(root, winslash = "/", mustWork = TRUE)
  if (!.path_within(path, root)) stop("upgrade_job(): the job must be beneath the study root.", call. = FALSE)

  fields <- .job_template_fields(path)
  if (is.null(fields)) {
    stop("upgrade_job(): '", basename(path), "' does not name a template; expected ",
         "<prefix>[.<qualifier>].<subject>.<type>.qmd.", call. = FALSE)
  }
  fields <- .job_fields_renamed(fields)
  row <- tryCatch(
    .select_template(template_list(), fields$prefix, fields$qualifier),
    error = function(e) stop("upgrade_job(): ", conditionMessage(e), call. = FALSE)
  )
  .warn_if_deprecated(row, "upgrade_job")
  old <- readLines(path, warn = FALSE)
  # A vt-fit job from before eligibility had a job of its own is split in two; one
  # that judged eligibility alone becomes the vt-eligibility job.
  split <- .vt_split_needed(row, old)
  if (!is.null(split)) {
    fit_row <- row
    elig_row <- .select_template(template_list(), "vt", "eligibility")
    if (split$eligibility_only) row <- elig_row
  }

  target <- .job_path(row, fields$subject, fields$type, root)
  # Both files go to _archive/ beside the upgraded job, a folder Quarto does not
  # render, under one stamp: a later upgrade adds a pair rather than stopping.
  archive <- file.path(dirname(target), "_archive")
  # An upgrade takes well under the stamp's one second, so a stamp already
  # used takes a suffix, -2 and on, shared by both files so they stay a pair.
  stamp <- .upgrade_stamp()
  # A runner beside the job is upgraded with it, and its old copy archived under the same stamp.
  old_runner <- .job_runner(path)
  pair <- function(s) {
    c(file.path(archive, paste0(sub("[.]qmd$", "", basename(path)), ".", s, ".pre-upgrade")),
      file.path(archive, paste0(sub("[.]qmd$", "", basename(target)), ".", s, "-upgrade.md")),
      if (length(old_runner)) file.path(archive, paste0(sub("[.]R$", "", basename(old_runner)), ".", s, ".pre-upgrade")))
  }
  files <- pair(stamp)
  n <- 1L
  while (any(.path_taken(files)) && n < 99L) {
    n <- n + 1L
    files <- pair(paste0(stamp, "-", n))
  }
  for (p in files) {
    if (.path_taken(p)) stop("upgrade_job(): '", p, "' already exists; refusing to overwrite.", call. = FALSE)
  }
  backup <- files[[1L]]
  report_path <- files[[2L]]
  # Any other spelling of this job, current, before 2026-10 or under the
  # template's name before a rename, is a second copy of the same set's edits.
  others_all <- c(.job_path_legacy(row, fields$subject, fields$type, root),
                  .job_paths_renamed(row, fields$subject, fields$type, root))
  others <- c(target, others_all)
  others <- others[.path_taken(others) & normalizePath(others, winslash = "/", mustWork = FALSE) != path]
  if (length(others)) {
    stop("upgrade_job(): '", others[[1L]], "' is another copy of this job; refusing to write a second.",
         call. = FALSE)
  }

  staging <- tempfile(pattern = "upgrade-stage-")
  dir.create(staging)
  on.exit(unlink(staging, recursive = TRUE), add = TRUE)
  qualifier <- if (is.na(row$qualifier[[1L]])) NULL else row$qualifier[[1L]]
  staged <- suppressWarnings(add_job(row$prefix[[1L]], fields$subject, fields$type, root = staging,
                                     qualifier = qualifier, open = FALSE))
  elig <- NULL
  if (is.null(split)) {
    # The study's code edits in `edit-*` and `optional-*` chunks are merged in
    # first; its choices are then carried by name.
    staged_lines <- readLines(staged, warn = FALSE)
    merged <- .merge_job(old, staged_lines, .job_bases(old, row$name[[1L]]))
    upgraded <- .upgrade_lines(old, merged$lines, .template_prose(row$name[[1L]]),
                               merged = merged$regions$chunk,
                               template = staged_lines)
    upgraded$merge <- merged$regions
  } else {
    # The eligibility job: staged, and for a full fit written beside the vt-fit job.
    elig_staged <- if (split$eligibility_only) {
      staged
    } else {
      stage2 <- file.path(staging, "elig")
      dir.create(stage2)
      suppressWarnings(add_job("vt", fields$subject, fields$type, root = stage2, qualifier = "eligibility", open = FALSE))
    }
    elig_new <- readLines(elig_staged, warn = FALSE)
    elig_old <- .vt_split_eligibility_old(old, .job_choices(elig_new)$name)
    elig_lines <- .upgrade_lines(elig_old, elig_new, .template_prose(elig_row$name[[1L]]))
    if (split$eligibility_only) {
      upgraded <- elig_lines
    } else {
      fit_old <- .vt_split_fit_old(old, paste0(fields$subject, "-", fields$type))
      upgraded <- .upgrade_lines(fit_old, readLines(staged, warn = FALSE), .template_prose(fit_row$name[[1L]]))
      elig_target <- .job_path(elig_row, fields$subject, fields$type, root)
      elig_others <- c(elig_target, .job_path_legacy(elig_row, fields$subject, fields$type, root))
      if (any(.path_taken(elig_others))) {
        stop("upgrade_job(): '", elig_others[.path_taken(elig_others)][[1L]], "' already exists, so the eligibility ",
             "choices of this vt-fit job have nowhere to go. Move it aside, then upgrade again.", call. = FALSE)
      }
      elig <- list(target = elig_target, upgraded = elig_lines, old = elig_old)
    }
  }
  upgraded$lines <- .keep_install_line(upgraded$lines, old)
  runner <- .upgrade_runner(old_runner, sub("[.]qmd$", ".runner.R", staged), sub("[.]qmd$", ".runner.R", target))
  # Nothing to change means nothing to archive: a pair per call buried the pairs
  # that record a real change. A job under an old spelling still has its rename to do.
  current <- is.null(split) && identical(upgraded$lines, old) &&
    normalizePath(target, winslash = "/", mustWork = FALSE) == path && !runner$changed
  jobs <- unique(c(path, target, others_all))
  if (current && !length(.legacy_upgrade_files(jobs))) {
    .install_provenance_hooks(root)
    .hvti_inform("upgrade_job(): ", basename(path), " is already current with its template; nothing changed.")
    return(if (isTRUE(open)) .open_in_editor(path) else invisible(path))
  }

  report <- .upgrade_report(upgraded, row$name[[1L]], if (is.null(split)) old else
                              if (split$eligibility_only) elig_old else fit_old, path, backup, root)
  if (!is.null(split)) report <- c(report, .vt_split_report(split, elig, elig_old, path, backup, root))
  report <- c(report, .runner_report(runner, if (length(files) > 2L) files[[3L]], root))
  # A renamed template can live in another folder, which the study may not have
  # yet. Wherever it resolves to, it must be inside the study.
  if (!dir.exists(dirname(target))) dir.create(dirname(target), recursive = TRUE)
  if (!.path_within(normalizePath(dirname(target), winslash = "/", mustWork = TRUE), root)) {
    stop("upgrade_job(): the upgraded job's folder resolves outside the study root.", call. = FALSE)
  }
  if (!dir.exists(archive) && !dir.create(archive)) {
    stop("upgrade_job(): could not create '", archive, "'.", call. = FALSE)
  }
  if (!.path_within(normalizePath(archive, winslash = "/", mustWork = TRUE), root)) {
    stop("upgrade_job(): the job folder's _archive resolves outside the study root.", call. = FALSE)
  }
  .archive_legacy_upgrade(jobs, archive, .path_taken, files, root)
  if (current) {
    .install_provenance_hooks(root)
    .hvti_inform("upgrade_job(): ", basename(path), " is already current with its template; ",
                 "an older upgrade's files beside it moved to ", archive, ".")
    return(if (isTRUE(open)) .open_in_editor(path) else invisible(path))
  }
  # The current template's provenance checks need the study's hooks, which a
  # study older than them may lack; add_job() installs them the same way.
  .install_provenance_hooks(root)
  mode <- file.info(path)$mode
  runner_mode <- if (length(old_runner)) file.info(old_runner)$mode else mode
  if (!file.rename(path, backup)) stop("upgrade_job(): could not set the old job aside as '", backup, "'.", call. = FALSE)
  ok <- FALSE
  runner_moved <- FALSE
  runner_writing <- FALSE
  # A runner is removed only once this call has begun writing it, which is after
  # the old one, often at the same path, is safe in _archive.
  on.exit(if (!ok) {
    unlink(c(target, report_path, elig$target, if (runner_writing) runner$target))
    file.rename(backup, path)
    if (runner_moved) file.rename(files[[3L]], old_runner)
  }, add = TRUE)
  if (length(old_runner) && !is.null(runner$lines)) {
    if (!.move_file(old_runner, files[[3L]])) {
      stop("upgrade_job(): could not set the old runner aside as '", files[[3L]], "'.", call. = FALSE)
    }
    runner_moved <- TRUE
  }
  writeLines(upgraded$lines, target)
  if (!is.null(elig)) writeLines(elig$upgraded$lines, elig$target)
  if (!is.null(runner$lines)) {
    runner_writing <- TRUE
    writeLines(runner$lines, runner$target)
  }
  writeLines(report, report_path)
  # The job keeps its permissions: a job closed to other readers stays closed.
  Sys.chmod(c(target, report_path, elig$target), mode, use_umask = FALSE)
  if (!is.null(runner$lines)) Sys.chmod(runner$target, runner_mode, use_umask = FALSE)
  ok <- TRUE
  .hvti_inform("upgrade_job(): upgraded ", basename(target),
               if (runner$changed) paste0(" and its runner, ", basename(runner$target)),
               ". The old job is ", backup,
               if (runner_moved) paste0(", its old runner ", files[[3L]]),
               "; the report, with the chunks to check, is ", report_path, ".",
               if (!is.null(split)) .vt_split_message(split, elig))
  if (isTRUE(open)) .open_in_editor(target) else invisible(target)
}

# Before 1.5.1 an upgrade left the old job beside the job as <job>.qmd.pre-upgrade
# and its report as <stem>-upgrade.md, and refused to run again while they stood.
# Move every such file, under any spelling of this job in `jobs`, into `archive`
# the way an upgrade names its own, never over a file there and never one in
# `reserved`. They share one stamp, since an upgrade that renamed the job left
# the old job under the old spelling and the report under the new. The report's
# time is the old upgrade's; the old job's is its last edit, which the rename
# kept, so it stamps them only when no report is left. A file an analyst renamed
# by hand is not one upgrade_job() wrote and is left alone. Every check runs
# before the first move, so a refusal leaves each file where it was.
.legacy_upgrade_files <- function(jobs) {
  from <- c(paste0(jobs, ".pre-upgrade"), sub("[.]qmd$", "-upgrade.md", jobs))
  unique(from[file.exists(from) & !dir.exists(from)])
}

.archive_legacy_upgrade <- function(jobs, archive, taken, reserved, root) {
  reports <- sub("[.]qmd$", "-upgrade.md", jobs)
  from <- .legacy_upgrade_files(jobs)
  if (!length(from)) return(invisible())
  # An old spelling's folder can be a link out of the study, and a sweep moves what it finds.
  outside <- !.path_within(normalizePath(dirname(from), winslash = "/", mustWork = TRUE), root)
  if (any(outside)) {
    stop("upgrade_job(): '", from[outside][[1L]], "' resolves outside the study root; refusing to move it.",
         call. = FALSE)
  }
  is_report <- from %in% reports
  stem <- ifelse(is_report, sub("-upgrade[.]md$", "", basename(from)), sub("[.]qmd[.]pre-upgrade$", "", basename(from)))
  suffix <- ifelse(is_report, "-upgrade.md", ".pre-upgrade")
  stamp <- format(file.mtime(from[[if (any(is_report)) which(is_report)[[1L]] else 1L]]), "%Y%m%d-%H%M%S")
  to <- function(s) file.path(archive, paste0(stem, ".", s, suffix))
  blocked <- function(d) taken(d) | d %in% reserved
  dest <- to(stamp)
  # Spellings in different folders can share a file name, and the later move would replace the earlier.
  if (anyDuplicated(dest)) {
    same <- from[dest == dest[duplicated(dest)][[1L]]]
    stop("upgrade_job(): '", same[[1L]], "' and '", same[[2L]], "' would be archived under one name; ",
         "move one into _archive by hand first.", call. = FALSE)
  }
  n <- 1L
  while (any(blocked(dest)) && n < 99L) {
    n <- n + 1L
    dest <- to(paste0(stamp, "-", n))
  }
  if (any(blocked(dest))) {
    stop("upgrade_job(): '", dest[blocked(dest)][[1L]], "' already exists; refusing to overwrite.", call. = FALSE)
  }
  for (k in seq_along(from)) {
    if (!file.rename(from[[k]], dest[[k]])) {
      stop("upgrade_job(): could not move '", from[[k]], "' into _archive.", call. = FALSE)
    }
  }
}

# The stamp that pairs one upgrade's old job with its report, to the second so
# two upgrades in a day do not collide. A function so tests can fix it.
.upgrade_stamp <- function() format(Sys.time(), "%Y%m%d-%H%M%S")

# list(prefix, qualifier, subject, type) from a job's file name, or NULL.
# `<prefix>[.<qualifier>].<subject>.<type>.qmd` since 2026-10, and
# `<subject>-<type>-<prefix>[-<qualifier>].qmd` before it.
.job_template_fields <- function(path) {
  stem <- sub("[.]qmd$", "", basename(path))
  ok <- function(x) all(grepl("^[A-Za-z0-9_]+$", x))
  dash <- grepl("-", stem, fixed = TRUE)
  parts <- strsplit(stem, if (dash) "-" else ".", fixed = TRUE)[[1L]]
  if (!length(parts) %in% 3:4 || !ok(parts)) return(NULL)
  if (dash) {
    list(prefix = parts[[3L]], qualifier = if (length(parts) == 4L) parts[[4L]],
         subject = parts[[1L]], type = parts[[2L]])
  } else {
    n <- length(parts)
    list(prefix = parts[[1L]], qualifier = if (n == 4L) parts[[2L]],
         subject = parts[[n - 1L]], type = parts[[n]])
  }
}

# The marker token, built rather than written, as in .guard_edits().
.edit_token <- function() paste0("ED", "IT", ":")

# R chunks: a data frame of label, first and last code line (fences excluded).
# A fence is three or more backticks, and the chunk closes on a fence of the
# same length, as Quarto reads it. A label may be quoted.
.qmd_chunks <- function(lines) {
  open <- grep("^`{3,}\\{r[ ,}]", lines)
  rows <- lapply(open, function(o) {
    ticks <- sub("^(`+).*$", "\\1", lines[[o]])
    close <- which(lines == ticks | grepl(paste0("^", ticks, "\\s*$"), lines))
    e <- close[close > o][1L]
    if (is.na(e)) return(NULL)
    body <- if (e > o + 1L) (o + 1L):(e - 1L) else integer()
    lab <- sub("^#\\|\\s*label:\\s*", "", grep("^#\\|\\s*label:", lines[body], value = TRUE))
    # knitr's header form, ```{r label, opt = x}, names a chunk too.
    head <- regmatches(lines[[o]], regexec("^`{3,}\\{r[ ,]+([A-Za-z0-9_.-]+)\\s*[,}]", lines[[o]]))[[1L]]
    if (!length(lab) && length(head)) lab <- head[[2L]]
    lab <- if (length(lab)) gsub("^[\"']|[\"']$", "", trimws(lab[[1L]])) else NA_character_
    data.frame(label = lab, open = o, close = e)
  })
  do.call(rbind, c(list(data.frame(label = character(), open = integer(), close = integer())), rows))
}

# A study's choices: top-level `NAME <- value` in `edit-*` chunks, with NAME
# upper case. In the chunks `any_case` names, a lower-case name counts too, as
# hz's `phases` and `theta0` do; a name that starts with `.` never does. A
# data frame of name, chunk, the assignment's first and last line and its
# first and last byte on them (two statements can share a line), and
# whether an EDIT marker sits on its lines or in the comment block above.
# `block_start` is that block's first line; `note_start` is the first comment
# line above it, blank lines between, back to the code before the choice.
.job_choices <- function(lines, any_case = character()) {
  chunks <- .qmd_chunks(lines)
  chunks <- chunks[!is.na(chunks$label) & startsWith(chunks$label, "edit-"), , drop = FALSE]
  empty <- data.frame(name = character(), chunk = character(), start = integer(), end = integer(),
                      first_byte = integer(), last_byte = integer(), marker = logical(), block_start = integer(),
                      note_start = integer())
  rows <- lapply(seq_len(nrow(chunks)), function(i) {
    first <- chunks$open[[i]] + 1L
    code <- lines[first:(chunks$close[[i]] - 1L)]
    # A chunk that does not parse would drop its choices unseen; stop instead.
    exprs <- tryCatch(parse(text = code, keep.source = TRUE), error = function(e) {
      stop("upgrade_job(): chunk `", chunks$label[[i]], "` at line ", chunks$open[[i]],
           " does not parse, so its choices cannot be read: ", conditionMessage(e), call. = FALSE)
    })
    refs <- attr(exprs, "srcref")
    hits <- lapply(seq_along(exprs), function(j) {
      e <- exprs[[j]]
      if (!is.call(e) || !is.name(e[[1L]]) || !as.character(e[[1L]]) %in% c("<-", "=") || !is.name(e[[2L]])) {
        return(NULL)
      }
      name <- as.character(e[[2L]])
      pattern <- if (chunks$label[[i]] %in% any_case) "^[A-Za-z][A-Za-z0-9_.]*$" else "^[A-Z][A-Z0-9_]*$"
      if (!grepl(pattern, name) || name %in% c("SUBJECT", "TYPE")) return(NULL)
      start <- first - 1L + refs[[j]][[1L]]
      end <- first - 1L + refs[[j]][[3L]]
      above <- start - 1L
      while (above >= first && grepl("^\\s*#", lines[[above]]) && !grepl("^#\\|", lines[[above]])) above <- above - 1L
      block <- if (above + 1L <= start - 1L) lines[(above + 1L):(start - 1L)] else character()
      # Comments set off by a blank line belong to the choice too, up to the
      # code before it: a study's note there is carried with the choice.
      note <- above
      while (note >= first && grepl("^\\s*(#.*)?$", lines[[note]]) && !grepl("^#\\|", lines[[note]])) note <- note - 1L
      note <- note + 1L
      while (note < start && !nzchar(trimws(lines[[note]]))) note <- note + 1L
      data.frame(name = name, chunk = chunks$label[[i]], start = start, end = end,
                 first_byte = refs[[j]][[2L]], last_byte = refs[[j]][[4L]],
                 marker = any(grepl(.edit_token(), c(block, lines[start:end]), fixed = TRUE)),
                 block_start = above + 1L, note_start = note)
    })
    do.call(rbind, c(list(empty), hits))
  })
  out <- do.call(rbind, c(list(empty), rows))
  # A name assigned twice cannot be carried by name; it is reported instead.
  out$duplicated <- out$name %in% out$name[duplicated(out$name)]
  out
}

# Bytes `from` to `to` of a line, as srcref counts them.
.bytes <- function(x, from, to = .Machine$integer.max) {
  r <- charToRaw(x)
  to <- min(to, length(r))
  if (from > to) "" else rawToChar(r[from:to])
}

# A choice's lines split three ways: the text before it on its first line, its
# own source text, and the text after it on its last line.
.choice_parts <- function(lines, ch) {
  own <- lines[ch$start:ch$end]
  n <- length(own)
  if (n == 1L) {
    own <- .bytes(own, ch$first_byte, ch$last_byte)
  } else {
    own[[1L]] <- .bytes(own[[1L]], ch$first_byte)
    own[[n]] <- .bytes(own[[n]], 1L, ch$last_byte)
  }
  list(before = .bytes(lines[[ch$start]], 1L, ch$first_byte - 1L), own = own,
       after = .bytes(lines[[ch$end]], ch$last_byte + 1L))
}

# A chunk's code with its choices taken out and comments and blank lines
# dropped: the code an upgrade does not carry.
.residual_code <- function(lines, chunk, choices) {
  for (i in rev(seq_len(nrow(choices)))) {
    ch <- choices[i, ]
    parts <- .choice_parts(lines, ch)
    lines <- c(lines[seq_len(ch$start - 1L)], paste0(parts$before, parts$after),
               rep("", ch$end - ch$start), lines[-seq_len(ch$end)])
  }
  code <- gsub("^[;[:space:]]+|[;[:space:]]+$", "", lines[(chunk$open + 1L):(chunk$close - 1L)])
  code[nzchar(code) & !startsWith(code, "#")]
}

# A comment line read the way a choice's comment is compared: a marker reads as
# the line without it.
.comment_key <- function(x) trimws(sub(paste0(.edit_token(), "\\s*"), "", x))

# The comment lines in every archived text of a template's `edit-*` chunks, by
# chunk label: the template's own prose above a choice, in any version, and the
# comments it wrote at the end of a line. A comment above or after a choice that
# is in none of them is the study's. The
# archive indexes a text by its file's name then, so a renamed template's
# texts from before the rename are read under each name it had.
.template_prose <- function(template, history = .template_history()) {
  renames <- .template_renames()
  names <- c(template, sub("-", ".", renames$from[sub("-", ".", renames$to, fixed = TRUE) == template], fixed = TRUE))
  shas <- unique(history$index$sha256[history$index$template %in% names])
  out <- list()
  for (sha in shas) {
    lines <- .text_lines(history$texts[[sha]])
    chunks <- .qmd_chunks(lines)
    chunks <- chunks[!is.na(chunks$label) & startsWith(chunks$label, "edit-") & chunks$close > chunks$open + 1L, ,
                     drop = FALSE]
    for (k in seq_len(nrow(chunks))) {
      code <- lines[(chunks$open[[k]] + 1L):(chunks$close[[k]] - 1L)]
      full <- code[grepl("^\\s*#", code) & !grepl("^#\\|", code)]
      out[[chunks$label[[k]]]] <- unique(c(out[[chunks$label[[k]]]], .comment_key(c(full, .end_comments(code)))))
    }
  }
  out
}

# The comments that end a line of code, as the parser reads them, so a `#` in a
# string is not one. Code that does not parse has none to offer.
.end_comments <- function(code) {
  pd <- tryCatch(utils::getParseData(parse(text = code, keep.source = TRUE)), error = function(e) NULL)
  if (is.null(pd) || !nrow(pd)) return(character())
  com <- pd[pd$token == "COMMENT", , drop = FALSE]
  other <- pd[pd$terminal & pd$token != "COMMENT", , drop = FALSE]
  com$text[vapply(seq_len(nrow(com)), function(i) {
    any(other$line1 == com$line1[[i]] & other$col1 < com$col1[[i]])
  }, logical(1L))]
}

# The upgraded job's lines and what happened to each choice. `prose` is the
# template's archived comment lines by chunk, from .template_prose(): a comment
# line above a carried choice that is in neither it nor the current template's
# comment there is the study's, and is carried with the choice.
#
# A lower-case assignment in `edit-study-choices` is a choice when the old job
# and the current template both have it: hz's model, `phases` and `theta0`,
# ac's `grid` and hp's `years` are lower case and marked `EDIT:`, and were
# replaced by the template's defaults (asked 2026-12-10). One that only one side
# has stays code, which the report names, rather than a choice not placed.
.upgrade_lines <- function(old, new, prose = list(), any_case = "edit-study-choices", merged = character(),
                           template = new) {
  oc <- .job_choices(old, any_case)
  nc <- .job_choices(new, any_case)
  upper <- function(x) grepl("^[A-Z][A-Z0-9_]*$", x)
  shared <- intersect(oc$name, nc$name)
  oc <- oc[upper(oc$name) | oc$name %in% shared, , drop = FALSE]
  nc <- nc[upper(nc$name) | nc$name %in% shared, , drop = FALSE]
  carry <- nc[nc$name %in% oc$name[!oc$duplicated] & !nc$duplicated, , drop = FALSE]
  token <- .edit_token()
  out <- new
  comments <- list()
  endnotes <- list()
  endnote_text <- list()
  # Bottom up, so each replacement leaves the earlier line numbers valid.
  for (i in rev(seq_len(nrow(carry)))) {
    o <- oc[oc$name == carry$name[[i]], , drop = FALSE][1L, ]
    n <- carry[i, ]
    parts <- .choice_parts(out, n)
    above <- if (n$block_start < n$start) n$block_start:(n$start - 1L) else integer()
    own <- if (o$note_start < o$start) o$note_start:(o$start - 1L) else integer()
    own <- own[grepl("^\\s*#", old[own])]
    # A migration region's marker is the template's, never the study's: the
    # current template places its own, and the archive lacks a marker added
    # since the last bump, so it would otherwise be carried as a comment.
    own <- own[!grepl("^\\s*# MIGRATE-(BEGIN|END): ", old[own])]
    if (o$chunk %in% merged) {
      # A merged chunk has the study's comments already, where the study wrote
      # them: they are named for review, and not written a second time.
      body <- .chunk_body(template, .qmd_chunks(template), o$chunk)
      own <- own[!.comment_key(old[own]) %in% c(.comment_key(body), prose[[o$chunk]])]
      comments[[carry$name[[i]]]] <- own
      own <- integer()
    } else {
      own <- own[!.comment_key(old[own]) %in% c(.comment_key(out[above]), prose[[o$chunk]])]
      comments[[carry$name[[i]]]] <- own
    }
    if (!o$marker) {
      # Resolved in the old job, so resolved here.
      out[above] <- sub(paste0(token, "\\s*"), "", out[above])
      parts$after <- sub(paste0(token, "\\s*"), "", parts$after)
    }
    # A comment the study wrote at the end of its choice's line, such as why it
    # chose the value, is the study's, unless it is the template's wording: an
    # archived text of the template wrote it, or it still carries the marker,
    # which a study resolves away. Then the current template's wording stands.
    # A `;` before a comment is a separator on either side, not code. The
    # study's comment replaces the template's comment there, and the report
    # names the template's wording it replaced; where the template's line goes
    # on with code, the study's comment goes on a line of its own above.
    old_parts <- .choice_parts(old, o)
    old_rest <- sub("^[;[:space:]]*", "", old_parts$after)
    note <- if (startsWith(old_rest, "#")) old_rest else utils::tail(c("", .end_comments(old_rest)), 1L)
    if (nzchar(note) && (.comment_key(note) %in% prose[[o$chunk]] || grepl(token, note, fixed = TRUE))) note <- ""
    moved <- character()
    if (nzchar(note)) {
      tmpl_rest <- sub("^[;[:space:]]*", "", parts$after)
      if (!nzchar(tmpl_rest) || startsWith(tmpl_rest, "#")) {
        if (nzchar(tmpl_rest) && .comment_key(tmpl_rest) != .comment_key(note)) {
          endnotes[[carry$name[[i]]]] <- o$end
          endnote_text[[carry$name[[i]]]] <- tmpl_rest
        }
        gap <- sub("#.*$", "", old_parts$after)
        parts$after <- paste0(if (grepl("^[[:space:]]+$", gap)) gap else "  ", note)
      } else {
        moved <- paste0(sub("^(\\s*).*$", "\\1", old[[o$start]]), note)
      }
    }
    carried <- old_parts$own
    carried[[1L]] <- paste0(parts$before, carried[[1L]])
    carried[[length(carried)]] <- paste0(carried[[length(carried)]], parts$after)
    carried <- c(moved, carried)
    # Still open in the old job: it stays open, whether or not the current
    # template marks this choice.
    if (o$marker && !any(grepl(token, c(out[above], carried), fixed = TRUE))) {
      carried <- c(paste("#", token, "still open in the old job; decide it, then delete this line."), carried)
    }
    # The study's comment goes directly above its choice, below the template's.
    out <- c(out[seq_len(n$start - 1L)], old[own], carried, out[-seq_len(n$end)])
  }
  unplaced <- oc[!oc$name %in% carry$name, , drop = FALSE]
  if (nrow(unplaced)) {
    chunks <- .qmd_chunks(out)
    at <- chunks$close[which(chunks$label == "edit-study-choices")[1L]]
    if (is.na(at)) stop("upgrade_job(): the current template has no `edit-study-choices` chunk to hold the ",
                        "choices it could not place.", call. = FALSE)
    note <- c("", paste("#", token, "upgrade_job() could not place these choices from the old job;",
                        "the current template has no assignment of the same name. Decide each, then delete this block."))
    for (i in seq_len(nrow(unplaced))) note <- c(note, paste0("# ", .choice_parts(old, unplaced[i, ])$own))
    out <- append(out, note, after = at - 1L)
  }
  desc <- .carry_description(old, out)
  list(lines = desc$lines, carried = carry$name, comments = comments, endnotes = endnotes, endnote_text = endnote_text,
       unplaced = unplaced, new = setdiff(nc$name, oc$name),
       old_chunks = .qmd_chunks(old), new_chunks = .qmd_chunks(new), old_choices = oc, new_choices = nc,
       new_lines = new, description = desc[c("status", "from", "to")])
}

# The upgraded job with the old job's stamp and install lines, or with no install
# line if it had none, when both stamps name the same template text: the old
# record still holds, so neither a reinstall nor a version bump that left the
# template unchanged makes a job out of date.
.keep_install_line <- function(new, old) {
  s_new <- .read_stamp(new)
  s_old <- .read_stamp(old)
  if (is.null(s_new) || is.null(s_old) || !.same_stamped_text(s_new, s_old)) return(new)
  new[[s_new$line]] <- old[[s_old$line]]
  i_new <- .read_install(new)
  i_old <- .read_install(old)
  if (!is.null(i_new)) new <- new[-i_new$line]
  if (!is.null(i_old)) new <- append(new, old[[i_old$line]], after = s_new$line)
  new
}

# Whether two stamps name the same template text: the same line, or the same
# file and hash under another version, as every unchanged template is once a
# bump rebuilds the archive.
.same_stamped_text <- function(a, b) {
  identical(a[c("template", "version", "sha256")], b[c("template", "version", "sha256")]) ||
    (identical(a$template, b$template) && !is.na(a$sha256) && identical(a$sha256, b$sha256))
}

# The job's own description: what the study wrote where the template opens with
# an EDIT comment ahead of its first chunk. The comment's neighbors in the
# template, the line before it (the front matter, for most) and the line after,
# find the same place in the old job; whatever stands between them there is the
# description, and replaces the comment once the study has deleted its marker.
# `status` is "none" (the template has no such comment), "open" (the old job
# still has a marker there), "carried" or "not found".
.carry_description <- function(old, new) {
  token <- .edit_token()
  stamp <- "^<!-- hvtiRtemplates(-install)?: "
  front <- function(x) {
    fences <- which(x == "---")
    if (length(fences) >= 2L && fences[[1L]] == 1L) fences[[2L]] else 0L
  }
  status <- function(s, lines = new, from = NA_integer_, to = NA_integer_) {
    list(lines = lines, status = s, from = from, to = to)
  }
  fm <- front(new)
  fence <- c(grep("^`{3,}\\{", new), length(new) + 1L)
  fence <- fence[fence > fm][1L]
  opens <- grep("^<!--", new)
  opens <- opens[opens > fm & opens < fence]
  closes <- grep("-->", new, fixed = TRUE)
  a <- b <- NA_integer_
  for (o in opens) {
    e <- closes[closes >= o][1L]
    if (!is.na(e) && any(grepl(token, new[o:e], fixed = TRUE))) {
      a <- o
      b <- e
      break
    }
  }
  if (is.na(a)) return(status("none"))
  filled <- function(x) nzchar(trimws(x)) & !grepl(stamp, x)
  before <- rev(which(filled(new[seq_len(a - 1L)]) & seq_len(a - 1L) > fm))[1L]
  ofm <- front(old)
  s <- if (is.na(before)) ofm else which(old == new[[before]] & seq_along(old) > ofm)[1L]
  if (is.na(s)) return(status("not found"))
  # The line after is the next paragraph's first. Where that paragraph is the
  # template's placeholder, a "Replaces ..." line the study rewrites, it is the
  # paragraph after. Template prose is never skipped: a paragraph the template
  # has reworded since would be read as the description and carry the old
  # template's text over the new.
  starts <- which(filled(new) & !filled(c("", new[-length(new)])) & seq_along(new) > b)
  tries <- utils::head(starts, if (length(starts) && startsWith(new[[starts[[1L]]]], "Replaces ")) 2L else 1L)
  after <- e <- NA_integer_
  for (k in tries) {
    e <- which(old == new[[k]] & seq_along(old) > s)[1L]
    if (!is.na(e)) {
      after <- k
      break
    }
  }
  between <- if (!is.na(e) && e > s + 1L) (s + 1L):(e - 1L) else integer()
  between <- between[filled(old[between])]
  # Nothing between the neighbors is not a deleted description: the old job's
  # template may have had no comment there.
  if (!length(between)) return(status("not found"))
  region <- a:(after - 1L)
  region <- region[seq_len(max(which(filled(new[region]))))]
  text <- old[min(between):max(between)]
  if (identical(text, new[region])) return(status("open"))
  # A description is the study's once its marker is gone, as a choice's is.
  # While the marker stands the text may be any template's prompt or
  # placeholder, so it is named for review and not carried.
  if (any(grepl(token, text, fixed = TRUE))) return(status("open", new, min(between), max(between)))
  status("carried", c(new[seq_len(a - 1L)], text, new[-seq_len(max(region))]), min(between), max(between))
}

# The comment lines above each carried choice that were the study's and were
# carried with it, by old line number, so the report names them for a check.
.choice_notes <- function(u) {
  notes <- character()
  for (name in u$carried) {
    at <- u$comments[[name]]
    if (length(at)) {
      notes <- c(notes, paste0("`", name, "`, old line", if (length(at) > 1L) "s", " ", paste(at, collapse = ", "),
                               ": comment above it that no version of the template has, carried"))
    }
    at <- u$endnotes[[name]]
    if (length(at)) {
      notes <- c(notes, paste0("`", name, "`, old line ", at, ": the comment at the end of its line was kept in place ",
                               "of the current template's `", u$endnote_text[[name]], "`; keep whichever is right"))
    }
  }
  notes
}

# file.rename(), named so a test can make the old runner's move to _archive fail.
.move_file <- function(from, to) file.rename(from, to)

# The runner beside a job, under its current name or its name before 2026-10,
# or character() when it has none.
.job_runner <- function(path) {
  r <- c(sub("[.]qmd$", ".runner.R", path), sub("[.]qmd$", "-runner.R", path))
  r <- r[file.exists(r) & !dir.exists(r)]
  r[seq_len(min(1L, length(r)))]
}

# A runner is an R script whose choices are its top-level upper-case
# assignments, as an `edit-*` chunk's are; .upgrade_lines() reads it as a job
# with that script as its one `edit-study-choices` chunk, so a choice is
# carried, left open or not placed exactly as a job's is. This is the path for a
# runner with no known base, one from before runners were stamped or one whose
# stamp names a text the archive lacks, so every comment above a choice that
# the current runner lacks is carried, and the report names it.
.upgrade_runner_lines <- function(old, new) {
  wrap <- function(x) c("```{r}", "#| label: edit-study-choices", x, "```")
  u <- .upgrade_lines(wrap(old), wrap(new), any_case = character())
  u$lines <- u$lines[3:(max(which(u$lines == "```")) - 1L)]
  u$unplaced$start <- u$unplaced$start - 2L
  u
}

# The installed source of an R file add_job() or add_vars() copies, named as its
# stamp names it, as list(sha256, text, version); NULL when this install has
# none. A name is a plain file name, so it cannot reach outside those folders.
.current_r_file <- function(name) {
  if (!grepl("^[A-Za-z0-9_][A-Za-z0-9_.-]*[.]R$", name)) return(NULL)
  path <- system.file(if (identical(name, "vars.R")) "study" else "runners", name, package = "hvtiRtemplates")
  if (!nzchar(path)) return(NULL)
  raw <- readBin(path, "raw", file.size(path))
  list(sha256 = digest::digest(raw, algo = "sha256", serialize = FALSE), text = rawToChar(raw),
       version = as.character(utils::packageVersion("hvtiRtemplates")))
}

# A stamped runner's bases, as .job_bases() gives a job's: the texts its stamp
# names, from the archive or the installed source, and every text of it known.
.runner_bases <- function(stamp) {
  current <- tryCatch(.current_r_file(stamp$template), error = function(e) NULL)
  exact <- tryCatch(lapply(.base_candidates(stamp$template, stamp$version, stamp$sha256, current = current),
                           `[[`, "lines"), error = function(e) list())
  known <- tryCatch({
    history <- .template_history()
    shas <- unique(history$index$sha256[history$index$template == stamp$template])
    lapply(shas, function(sha) .text_lines(history$texts[[sha]]))
  }, error = function(e) list())
  if (!is.null(current)) known <- c(known, list(.text_lines(current$text)))
  list(exact = exact, known = known)
}

# A stamped runner upgraded as a job's chunk is, from three texts: the study's
# runner `old`, the template's runner it was copied from (`bases`) and the
# current one `new`, all without their stamp lines. A line only the study
# changed is kept, a line only the template changed is the template's, and where
# both changed the study's is kept with the template's commented out below it;
# the choices are then carried by name, from `carry`. Line numbers in the result
# are `old`'s, as .upgrade_runner_lines() gives them.
.merge_runner_lines <- function(old, new, bases, carry = old) {
  # Merged under a label of its own, where only upper-case names are choices, as
  # in a runner; carried as .upgrade_runner_lines() carries them, where a choice
  # not placed has an `edit-study-choices` chunk to go to.
  wrap <- function(x, label = "edit-runner") c("```{r}", paste0("#| label: ", label), x, "```")
  body <- .strip_r_stamp(old)
  tmpl <- .strip_r_stamp(new)$lines
  merged <- .merge_job(wrap(body$lines), wrap(tmpl), lapply(bases, function(b) lapply(b, wrap)))
  merged$lines[[2L]] <- "#| label: edit-study-choices"
  u <- .upgrade_lines(wrap(.strip_r_stamp(carry)$lines, "edit-study-choices"), merged$lines, any_case = character(),
                      merged = if (nrow(merged$regions)) "edit-study-choices" else character(),
                      template = wrap(tmpl, "edit-study-choices"))
  u$lines <- u$lines[3:(max(which(u$lines == "```")) - 1L)]
  kept <- .strip_r_stamp(carry)$kept
  u$unplaced$start <- kept[u$unplaced$start - 2L]
  u$comments <- lapply(u$comments, function(at) kept[at - 2L] + 2L)
  u$endnotes <- lapply(u$endnotes, function(at) kept[at - 2L] + 2L)
  # A runner's code kept whole is the runner's, not a chunk of a job's.
  u$lines[u$lines == paste("#", .edit_token(), .why_no_base)] <- paste("#", .edit_token(), .why_runner_kept)
  u$merge <- merged$regions
  u
}

.why_runner_kept <- paste("upgrade_job(): your runner's code and the template's could not be merged line by line, so",
                          "yours is kept. The template's current runner is below, commented out: compare them, then",
                          "delete this block.")

# What an upgrade does to the job's runner. `old` is the runner beside the job,
# if any; `staged` the current template's, written by add_job() beside the
# staged job, if the template has one; `target` where the upgraded runner goes.
# A runner the template no longer has is left as it is. A job with no runner
# gets the template's, as add_job() would give it.
.upgrade_runner <- function(old, staged, target) {
  has_new <- file.exists(staged)
  if (!has_new) return(list(status = if (length(old)) "kept" else "none", old = old, changed = FALSE))
  if (.path_taken(target) && (!length(old) || normalizePath(target, winslash = "/") != normalizePath(old, winslash = "/"))) {
    stop("upgrade_job(): '", target, "' is another runner for this job; refusing to write a second.", call. = FALSE)
  }
  new <- readLines(staged, warn = FALSE)
  if (!length(old)) return(list(status = "added", old = old, target = target, lines = new, changed = TRUE))
  old_lines <- readLines(old, warn = FALSE)
  stamp <- .read_stamp(old_lines, r = TRUE)
  # A runner add_job() stamped is merged with the text it was copied from, so the
  # study's edits to its code are kept. One from before runners were stamped is
  # upgraded as before: its choices carried, every other line the template's.
  # Either way the stamp lines are the current template's, unless its text is
  # the one the runner already names, and a runner that is otherwise current
  # is left as it is, so a reinstall alone changes nothing.
  bases <- if (!is.null(stamp)) .runner_bases(stamp)
  # A stamp naming a text the archive does not hold, as from a branch install or a runner changed since the
  # archive was last built, gives no base: merged as one chunk, the whole runner would be kept with the
  # template's commented out below it. It is upgraded as an unstamped runner is, and the report says how to
  # read the text it names from git.
  unarchived <- if (!is.null(bases) && !length(bases$exact)) {
    list(stamp = stamp, install = .read_install(old_lines, r = TRUE))
  }
  if (!is.null(unarchived)) bases <- NULL
  # `drop` is the old lines left out of the carry, FINISHED <- TRUE below; the
  # report's old line numbers are then mapped back to the old runner's own.
  upgrade <- function(drop = rep(FALSE, length(old_lines))) {
    carry <- old_lines[!drop]
    if (!is.null(bases)) {
      u <- .merge_runner_lines(old_lines, new, bases, carry)
    } else {
      s <- .strip_r_stamp(carry)
      u <- .upgrade_runner_lines(s$lines, .strip_r_stamp(new)$lines)
      u$unplaced$start <- s$kept[u$unplaced$start]
      u$comments <- lapply(u$comments, function(at) s$kept[at - 2L] + 2L)
      u$endnotes <- lapply(u$endnotes, function(at) s$kept[at - 2L] + 2L)
    }
    at <- which(!drop)
    u$unplaced$start <- at[u$unplaced$start]
    u$comments <- lapply(u$comments, function(i) at[i - 2L] + 2L)
    u$endnotes <- lapply(u$endnotes, function(i) at[i - 2L] + 2L)
    u
  }
  head <- function(u) {
    s_new <- .read_stamp(new, r = TRUE)
    same <- !is.null(stamp) && !is.null(s_new) && .same_stamped_text(s_new, stamp)
    if (same || identical(u$lines, .strip_r_stamp(old_lines)$lines)) .strip_r_stamp(old_lines)$head else
      .strip_r_stamp(new)$head
  }
  u <- upgrade()
  u$lines <- .with_r_stamp(head(u), u$lines)
  code_changed <- !identical(u$lines, old_lines)
  changed <- code_changed ||
    normalizePath(target, winslash = "/", mustWork = FALSE) != normalizePath(old, winslash = "/")
  # A runner whose code changed may hold new choices or new code nobody has
  # worked, so the old runner's FINISHED <- TRUE is not carried: the template's
  # line, FALSE under its marker, stands until the study sets it again. A runner
  # only renamed, from its pre-2026-10 `-runner.R` name, keeps it.
  finished <- grepl("^FINISHED\\s*<-\\s*TRUE\\b", old_lines)
  if (code_changed && "FINISHED" %in% u$carried && any(finished)) {
    u <- upgrade(finished)
    u$lines <- .with_r_stamp(head(u), u$lines)
    u$new <- setdiff(u$new, "FINISHED")
    u$reset <- "FINISHED"
  }
  list(status = "upgraded", old = old, target = target, lines = if (changed) u$lines, u = u, changed = changed,
       unarchived = unarchived)
}

# How to read the runner text a stamp names from git, for a runner whose text the
# archive does not hold, as .no_base_note() says for a job. The stamp's name is a
# plain file name, .read_stamp()'s, and every value is quoted for a POSIX shell.
.runner_source_note <- function(unarchived) {
  install <- unarchived$install
  if (is.null(install) || is.na(install$sha)) {
    return(paste("Its install line records no commit, as an install from a local source or a tarball does, so that",
                 "text can be recovered only from the copy the runner was made from."))
  }
  name <- unarchived$stamp$template
  path <- paste0(if (identical(name, "vars.R")) "inst/study/" else "inst/runners/", name)
  c(paste0("Its install line records ", install$spec, ". When that commit is not on main, as for an install from a ",
           "branch or a pull request, its text was never archived; git still has it:"), "",
    paste0("    git show ", shQuote(paste0(install$sha, ":", path), type = "sh")))
}

# What the merge of a stamped runner did, in a sentence.
.runner_merge_note <- function(regions) {
  if (!nrow(regions)) return("Nothing to merge: your code matched the template's or the template's had not changed.")
  r <- regions[1L, ]
  switch(
    r$status,
    merged = if (r$conflicts) {
      paste0("Your edits were kept; in ", r$conflicts, " place", if (r$conflicts > 1L) "s", " the template ",
             "changed the same code, and its version is commented out below yours under a marker.")
    } else {
      "Your edits were kept, with the template's changes around them."
    },
    paste("Your code was kept and the template's runner is commented out below it under a marker:",
          "your edits and the template's could not be merged line by line.")
  )
}

.runner_report <- function(r, backup, root) {
  if (identical(r$status, "none")) return(character())
  rel <- function(p) {
    p <- .canonical_path(p)
    if (startsWith(p, paste0(root, "/"))) substring(p, nchar(root) + 2L) else p
  }
  lst <- function(x) if (length(x)) paste0("- ", x) else "None."
  head <- c("## Runner", "")
  switch(
    r$status,
    kept = c(head, paste0("The current template has no runner, so ", rel(r$old), " is left as it is."), ""),
    added = c(head, paste0("The old job had no runner beside it; ", rel(r$target), " is the template's, as ",
                           "add_job() writes it. Work its markers before running it."), ""),
    upgraded = if (!r$changed) {
      c(head, "Already current with the template's runner; left as it is.", "")
    } else {
      u <- r$u
      c(head,
        paste0("- Old runner: ", rel(backup)),
        paste0("- Upgraded runner: ", rel(r$target)), "",
        if (is.null(u$merge) && !is.null(r$unarchived)) {
          c(paste0("Its choices, the top-level upper-case assignments, are carried as the job's are, and every ",
                   "other line comes from the current template's runner: its stamp names `", r$unarchived$stamp$template,
                   "` from hvtiRtemplates ", r$unarchived$stamp$version, " with a text this install's archive does ",
                   "not hold, so edits to its other code are not kept. Compare the old runner with that text."), "",
            .runner_source_note(r$unarchived), "")
        } else if (is.null(u$merge)) {
          c(paste0("Its choices, the top-level upper-case assignments, are carried as the job's are, and every ",
                   "other line comes from the current template's runner: the runner has no stamp, so the text it ",
                   "was copied from is not known and edits to its other code are not kept."), "")
        } else {
          c(paste0("Its choices, the top-level upper-case assignments, are carried as the job's are. Its other ",
                   "code is merged with the runner it was copied from, which its stamp names: a line only you ",
                   "changed is kept, a line only the template changed takes the template's text, and where both ",
                   "changed yours is kept with the template's version commented out below it under a marker."), "",
            .runner_merge_note(u$merge), "")
        },
        if (length(u$reset)) {
          c(paste0("`FINISHED` is reset to `FALSE` under its marker: the runner changed, so work its markers and ",
                   "set it to `TRUE` again before you submit it."), "")
        },
        "### Carried", "", lst(paste0("`", u$carried, "`", recycle0 = TRUE)), "",
        "### Not placed", "",
        "Set in the old runner, absent from the current one. Each is commented out at the end of the runner ",
        "under a marker.", "",
        lst(paste0("`", u$unplaced$name, "`, old line ", u$unplaced$start, recycle0 = TRUE)), "",
        "### New", "", "In the current runner only, left at its default.", "",
        lst(paste0("`", u$new, "`", recycle0 = TRUE)), "",
        "### Comments carried", "",
        "Comment lines above a carried choice that the current runner does not have. They may be the study's ",
        "notes or an older runner's wording; keep the study's and delete the rest.", "",
        lst(unlist(lapply(names(u$comments), function(n) {
          at <- u$comments[[n]] - 2L
          if (length(at)) paste0("`", n, "`, old line", if (length(at) > 1L) "s", " ", paste(at, collapse = ", "))
        }))), "",
        if (length(u$endnotes)) {
          c(paste0("- `", names(u$endnotes), "`, old line ", unlist(u$endnotes) - 2L, ": the comment at the end of its ",
                   "line was kept in place of the current runner's `", unlist(u$endnote_text), "`; keep whichever is right"),
            "")
        })
    }
  )
}

.upgrade_report <- function(u, template, old, path, backup, root,
                            version = as.character(utils::packageVersion("hvtiRtemplates"))) {
  rel <- function(p) {
    p <- .canonical_path(p)
    if (startsWith(p, paste0(root, "/"))) substring(p, nchar(root) + 2L) else p
  }
  stamp <- .read_stamp(old)
  from <- if (!is.null(stamp)) stamp$version else
    "not recorded (scaffolded before add_job() stamped its jobs)"
  lst <- function(x) if (length(x)) paste0("- ", x) else "None."
  nl <- u$new_lines
  oc <- u$old_chunks
  nc <- u$new_chunks
  # Chunks #303 folded into `setup`; their absence is the template's change, not an edit.
  retired <- c("guard-edits", "guard-partial", "set")
  body <- function(chunks, lines, lab) {
    k <- which(chunks$label == lab)[1L]
    code <- lines[(chunks$open[[k]] + 1L):(chunks$close[[k]] - 1L)]
    code[!grepl("^\\s*$", code)]
  }
  review <- character()
  for (k in seq_len(nrow(oc))) {
    lab <- oc$label[[k]]
    where <- paste0("old lines ", oc$open[[k]], "-", oc$close[[k]])
    if (is.na(lab)) {
      review <- c(review, paste0("an unlabeled chunk, ", where))
    } else if (startsWith(lab, "edit-")) {
      # Choices are carried; any other code in the chunk is not.
      k_new <- which(nc$label == lab)[1L]
      kept_old <- .residual_code(old, oc[k, ], u$old_choices[u$old_choices$chunk == lab, , drop = FALSE])
      kept_new <- if (is.na(k_new)) character() else
        .residual_code(nl, nc[k_new, ], u$new_choices[u$new_choices$chunk == lab, , drop = FALSE])
      if (!identical(kept_old, kept_new)) {
        review <- c(review, paste0("`", lab, "`, ", where, ": code other than its choices differs from the ",
                                   "current template, and only the choices were carried"))
      }
    } else if (lab %in% retired) {
      next
    } else if (!lab %in% nc$label) {
      review <- c(review, paste0("`", lab, "`, ", where, ": not in the current template"))
    } else if (!identical(body(oc, old, lab), body(nc, nl, lab))) {
      review <- c(review, paste0("`", lab, "`, ", where, ": differs from the current template"))
    }
  }
  review <- c(review, .choice_notes(u))
  markers <- grep(.edit_token(), u$lines, fixed = TRUE)
  d <- u$description
  description <- switch(d$status,
    none = "The current template has no description to write.",
    open = if (is.na(d$from)) "The old job had not written it; the template's comment, under its marker, is still in place." else
      paste0("Old lines ", d$from, "-", d$to, " still carry a marker, so they were not carried; the template's comment ",
             "is in their place. Copy any text of your own from the old job and delete the comment."),
    carried = paste0("Carried from the old job, old lines ", d$from, "-", d$to, ", in place of the template's comment."),
    "Not found in the old job. The template's comment, under its marker, is in its place; copy the old job's text there."
  )
  # paste0() recycles a zero-length argument to "", which made an empty list one blank entry.
  c(
    "# Upgrade report", "",
    paste0("Template: hvtiRtemplates ", version, " / ", template), "",
    paste0("- Old job: ", rel(backup), " (SHA-256 ", digest::digest(file = path, algo = "sha256"), ")"),
    paste0("- Template version the old job came from: ", from), "",
    "## Description", "", description, "",
    "## Carried", "", lst(paste0("`", u$carried, "`", recycle0 = TRUE)), "",
    "## Not placed", "",
    "Set in the old job, absent from the current template. Each is commented out at the end of the ",
    "`edit-study-choices` chunk under a marker.", "",
    lst(paste0("`", u$unplaced$name, "`, old line ", u$unplaced$start,
               ifelse(u$unplaced$duplicated, " (assigned more than once in the old job)", ""), recycle0 = TRUE)), "",
    "## New", "", "In the current template only, left at its default.", "",
    lst(paste0("`", u$new, "`", recycle0 = TRUE)), "",
    if (!is.null(u$merge)) .merge_report(u$merge, old, template),
    "## Review", "",
    "Code outside the choices and the chunks merged above comes from the current template. These chunks of the ",
    "old job may hold an edit of your own; compare them with the old job.", "",
    lst(review), "",
    "## Markers left", "", lst(paste0("line ", markers, recycle0 = TRUE)), ""
  )
}

# Whether a path is taken. A symbolic link counts as taken even when it dangles:
# file.exists() says FALSE for one, and writing through it would create a file
# wherever it points. add_job() and upgrade_job() both ask this before writing.
.path_taken <- function(p) {
  link <- Sys.readlink(p)
  file.exists(p) | (!is.na(link) & nzchar(link))
}
