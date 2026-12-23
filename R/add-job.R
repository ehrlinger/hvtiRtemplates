#' Scaffold a new analysis job from a template
#'
#' @description
#' Copies a supported job template into the taxonomy folder it belongs to,
#' named `<prefix>[.<qualifier>].<subject>.<type>.qmd`, so a study's jobs
#' sort by template, then subject, then type. Refuses to overwrite an existing
#' job: a job file accumulates a study's edits, and silently replacing one
#' would discard them.
#'
#' @details
#' **Packages.** When the study is a renv project, the packages the template attaches are installed into
#' its library and recorded in `renv.lock` before the job is written; if they cannot be had, nothing is written.
#' Outside a renv project nothing is installed.
#'
#' **What each argument decides.** `prefix` chooses the template,
#' together with `qualifier` where a prefix carries several job types.
#' `subject` and `type` are yours to choose. The catalog holds no
#' list of valid values for either, only the rule that each matches
#' `^[A-Za-z0-9_]+$`. They are more than a filename, though. Together
#' they name the job's set, and the set is used in four places:
#' \itemize{
#'   \item the job's filename, `<prefix>[.<qualifier>].<subject>.<type>.qmd`;
#'   \item the job's own `SUBJECT` and `TYPE` lines, which
#'     `add_job()` rewrites to your values;
#'   \item the render, which stops when the filename and those two lines
#'     disagree, so a job renamed by hand cannot quietly write its results
#'     into another set;
#'   \item the folder the job saves its results in, a `<subject>-<type>`
#'     folder under the study's `estimates` (and, for some templates,
#'     `graphs`), which is where the next job in the chain looks for
#'     them.
#' }
#' The last of these is the one that bites. `hm` reads the
#' `hz.rds` that `hz` saved, and finds it only when both jobs
#' carry the same subject and type. Give every job of one analysis the same
#' pair, e.g. `subject = "death", type = "hz"` for `ac`, `hz`,
#' `hm` and `hp`, and give a different analysis a different pair.
#' The `call` column of [template_list()] shows each template's
#' own example values, which are a starting point, not a requirement.
#'
#' A job is identified by three or four fields. One or two come from the
#' template, its `prefix` and, where the prefix carries several job types,
#' its `qualifier`; two come from the caller. The pair
#' `(subject, type)` names the **set** the job belongs to, and both
#' are required. The subject is the grouping topic, not necessarily a
#' statistical endpoint. An endpoint-driven job may use `"death"`; an
#' endpoint-free job may use `"cohort"`, `"treatment"`, or
#' `"labs"` without inventing an outcome. One subject can be analyzed by
#' several methods, and the jobs those chains share would otherwise collide. A
#' death-hazard set and a death random-forest-survival set both begin from the
#' same life table, so keyed on the subject alone both would be written to one
#' filename.
#'
#' The job carries a stamp, an HTML comment under its front matter naming
#' the template, the package version and a hash of the template's text, with
#' the commit the package was installed from on the line below (`unknown` for an
#' install not from GitHub, such as a local source, a tarball or a package
#' repository). [upgrade_job()] finds the text the job was copied
#' from by it, so leave both lines in place.
#'
#' Scaffolding also installs the study's Quarto provenance hooks. Existing
#' pre-render and post-render commands and unrelated project settings are
#' preserved, while the provenance publisher is kept last. Repeated calls are
#' idempotent.
#'
#' A template whose job runs from a companion script also writes that script
#' beside the job, from `inst/runners/<name>-runner.R`: today the
#' bootstrap reports `bl`, `br`, `bc` and `bh`, whose
#' runner screens and saves the bag the report reads, and `hm`, whose runner
#' runs the covariate selection the report prints. The runner is named
#' `<prefix>[.<qualifier>].<subject>.<type>.runner.R`, gets the same `SUBJECT` and
#' `TYPE` substitution, and is refused, like the job, if it already
#' exists. Its study choices carry `EDIT:` markers for the author to
#' work. It is stamped as the job is, on two R comment lines at its top.
#'
#' **Names before 2026-10.** Jobs were named
#' `<subject>-<type>-<prefix>[-<qualifier>].qmd` until 2026-10. They keep
#' that name and keep rendering; `add_job()` refuses to write a second
#' copy of such a job under the new name, and [open_job()] opens it.
#'
#' A template the catalog marks deprecated still scaffolds, with a warning
#' naming its replacement; see [template_catalog()].
#'
#' **Renamed templates.** `dp.eda` and `dp.trends` were renamed
#' `dc.eda` and `dc.trends` on 2026-10-10. The old names scaffolded
#' the renamed template, with a warning, for the releases that followed, and
#' are now an error naming the new name. A `dc.trends` job
#' is written to the `descriptive` folder, where a `dp.trends` job
#' was written to `graphs`. A job scaffolded under the old name keeps it
#' and keeps rendering; `add_job()` refuses to write a second copy of it
#' under the new name, and [open_job()] opens it.
#'
#' @param qualifier Job type within the prefix, e.g. `"trends"` for
#'   `dc`. Without it, a prefix's unqualified template is its standard job:
#'   `"ac"` is the full `ac`, and `"ac.short"` the short one. A prefix with
#'   several templates, all qualified, needs it, and omitting it there is an
#'   error naming the choices.
#'   Restricted to `[A-Za-z0-9_]+`, because `.` separates the
#'   filename's fields.
#' @param prefix Job type: one of the prefixes reported by
#'   [template_list()], or a template's full name as reported in
#'   its `name` column, e.g. `"dc.trends"`; the dash spelling
#'   `"dc-trends"` is accepted too. A full name carries the qualifier, so
#'   `qualifier` must then be left `NULL`.
#' @param subject Grouping topic for the job set, e.g. `"death"` or
#'   `"cohort"`. A subject names a statistical endpoint only when the
#'   job analyses one. Your choice: there is no list of valid values, and
#'   every job of one analysis should share it (see Details). Must
#'   match `^[A-Za-z0-9_]+$`: `.` separates the filename's fields,
#'   and `-` separated them in names before 2026-10, so neither may
#'   appear here.
#' @param type The analysis type the job's set belongs to, e.g. `"hz"`.
#'   Your choice, like `subject`, and shared the same way. Must match
#'   `^[A-Za-z0-9_]+$`, for the same reason as `subject`.
#' @param root The study root to write into. The taxonomy folder beneath it is
#'   created if it does not exist. `NULL`, the default, finds the study
#'   root by walking up from the working directory, and is an error outside a
#'   study, so a job is never written somewhere that is not a study.
#' @param dir Deprecated: the old name of `root`. It works, with a warning,
#'   for one more release; giving both is an error.
#' @param open Logical. `TRUE`, the default, opens the new job in the editor,
#'   as [open_job()] does. The editor is opened only in an interactive session,
#'   so a script or test is unaffected either way.
#'
#' @return The job's path, invisibly. On any failure -- including one after
#'   the copy, while substituting the set markers -- no file is left behind,
#'   the runner included, so a returned path always names a complete,
#'   correctly-declared job.
#'
#' @seealso [template_list()], [template_path()]
#'
#' @export
#'
#' @examples
#' d <- file.path(tempdir(), "add-job-example")
#' invisible(hvtiRutilities::study_setup(
#'   d, study = "Example", study_tracker_id = 1L, renv = FALSE
#' ))
#' add_job(prefix = "ac", subject = "death", type = "hz", root = d)
#'
#' # A qualified template by its full name, the form template_list()$call prints.
#' # A follow-up check belongs to the analysis it checks, so it takes that
#' # set's subject and type: here, the hazard analysis of reoperation.
#' add_job("dc.gfup", subject = "reop", type = "hz", root = d)
#'
#' # A template's name before a rename is an error that names the new one.
#' try(add_job("dp.trends", subject = "cohort", type = "eda", root = d))
#'
#' # A job accumulates a study's edits, so an existing one is never overwritten.
#' try(add_job(prefix = "ac", subject = "death", type = "hz", root = d))
#'
#' list.files(d, pattern = "[.]qmd$", recursive = TRUE)
#' unlink(d, recursive = TRUE)
add_job <- function(prefix, subject, type, root = NULL, qualifier = NULL, dir, open = TRUE) {
  if (!missing(dir)) root <- .take_renamed("add_job", "dir", "root", dir, !missing(root))
  absent <- c("subject", "type")[c(missing(subject), missing(type))]
  if (length(absent)) {
    stop(.missing_field_message(absent, if (!missing(prefix)) prefix, qualifier), call. = FALSE)
  }
  .check_field("subject", subject)
  .check_field("type", type)
  if (!is.null(qualifier)) .check_field("qualifier", qualifier)

  # One row or an error. Selecting with match() took the FIRST row for a
  # prefix and said nothing about the others, which is safe only while every
  # prefix has one template.
  # Re-raised with this function's own prefix. .select_template() is shared
  # with template_path(), so its messages say "template selection:" and
  # "unknown template:", where every other error this function raises says
  # "add_job():". A user-facing API should be greppable by one name.
  # Raised by Copilot on #76.
  row <- tryCatch(
    .select_template(template_list(), prefix, qualifier),
    error = function(e) stop("add_job(): ", conditionMessage(e), call. = FALSE)
  )
  .warn_if_deprecated(row, "add_job")
  if (is.null(root)) root <- .default_study_root("add_job")

  out_dir <- hvtiRutilities::study_dir(row$folder[[1L]], root = root)
  out <- .job_path(row, subject, type, root)
  # A job that runs from a companion script gets that script too, named to
  # pair with the job. Both are checked before either is written, so a
  # refusal leaves the study as it was.
  runner_src <- .runner_template(sub("[.]qmd$", "", basename(row$file[[1L]])))
  runner <- if (nzchar(runner_src)) sub("[.]qmd$", ".runner.R", out) else character()
  # The same job scaffolded before 2026-10 has the dash spelling. A second,
  # empty copy under the new spelling would split one set's edits across two files.
  legacy <- .job_path_legacy(row, subject, type, root)
  if (.path_taken(legacy)) {
    stop("add_job(): this job already exists as '", legacy, "', its name before 2026-10; refusing to write a ",
         "second copy. Open it with open_job(), or rename it to '", basename(out), "' first.", call. = FALSE)
  }
  # The same job scaffolded under the template's name before a rename, such as
  # graphs/dp.trends.<subject>.<type>.qmd for a dc.trends job, for the same reason.
  renamed <- .job_paths_renamed(row, subject, type, root)
  renamed <- renamed[.path_taken(renamed)]
  if (length(renamed)) {
    stop("add_job(): this job already exists as '", renamed[[1L]], "', under the template's name before it ",
         "was renamed; refusing to write a second copy. Open it with open_job(), or move it to '", out, "' first.",
         call. = FALSE)
  }
  # Its runner too: a pre-2026-10 runner left behind after its .qmd was removed
  # still holds the study's edits, and a new runner beside it would split them.
  # Raised by Codex on #277.
  legacy_runner <- if (length(runner)) sub("[.]qmd$", "-runner.R", legacy) else character()
  if (length(legacy_runner) && .path_taken(legacy_runner)) {
    stop("add_job(): this job's runner already exists as '", legacy_runner, "', its name before 2026-10; ",
         "refusing to write a second runner. Rename it to '", basename(runner), "', then run add_job() again.",
         call. = FALSE)
  }

  for (path in c(out, runner)) {
    if (.path_taken(path)) {
      stop("add_job(): '", path, "' already exists; refusing to overwrite.",
           call. = FALSE)
    }
  }
  # The template's packages, before anything is written: in the study's renv
  # project a missing one is installed and recorded, and a refusal leaves the
  # study as it was. Outside a renv project (a test's temporary study) this
  # does nothing, and the job's own setup chunk reports a missing package at
  # render time.
  needs <- .template_packages(row$file[[1L]])
  # A root that does not exist yet cannot be a renv project, and study_need() requires one that does.
  if (dir.exists(root)) {
    hvtiRutilities::study_need(needs$package, root = root, caller = "add_job", only_in_renv = TRUE)
  }
  if (!dir.exists(out_dir)) dir.create(out_dir, recursive = TRUE)
  if (!file.copy(row$file[[1L]], out, overwrite = FALSE)) {
    stop("add_job(): failed to write '", out, "'.", call. = FALSE)
  }
  # A job file named for one set but declaring another is exactly the defect
  # the marker substitution below exists to prevent, so it must not survive
  # the failure that produced it. Remove the copy on any error past this
  # point -- otherwise a retry after a fixed template hits the
  # refuse-to-overwrite guard above and reports "already exists", pointing at
  # the wrong cause.
  ok <- FALSE
  on.exit(if (!ok) unlink(c(out, runner)), add = TRUE)
  .set_markers(out, subject, type)
  .stamp_job(out, row$name[[1L]], row$file[[1L]])
  if (length(runner)) {
    if (!file.copy(runner_src, runner, overwrite = FALSE)) {
      stop("add_job(): failed to write '", runner, "'.", call. = FALSE)
    }
    .set_markers(runner, subject, type)
    .stamp_r_file(runner, basename(runner_src), runner_src)
  }
  .install_provenance_hooks(root)
  ok <- TRUE
  if (isTRUE(open)) .open_in_editor(out) else invisible(out)
}

# `subject` and `type` are written straight into the filename, which is
# `.`-separated (and was `-`-separated before 2026-10, a spelling still read),
# so neither character may appear in either field. Reject anything else that would
# produce a filename the naming scheme cannot parse back: not length-1,
# `NA`, or outside `[A-Za-z0-9_]+` -- which also excludes a leading `../`
# that would otherwise write outside the taxonomy folder.
#
# `fn` labels the message with the caller's own name, so a bad field blames
# whichever exported function was actually called -- open_job() shares this
# validator with add_job() and must not have its errors say "add_job():".
.check_field <- function(arg, value, fn = "add_job") {
  ok <- is.character(value) && length(value) == 1L && !is.na(value) &&
    grepl("^[A-Za-z0-9_]+$", value)
  if (!ok) {
    stop(fn, "(): `", arg, "` must be a single non-NA string matching ",
         "'^[A-Za-z0-9_]+$' (it becomes a '.'-separated filename field, so '.' ",
         "is reserved as the separator, and '-' to the spelling before 2026-10); got ",
         paste(deparse(value), collapse = ", "), ".", call. = FALSE)
  }
}

# The study root above the working directory, for a scaffolding call that names
# no `dir`. Outside a study this is an error naming the way out, rather than a
# job written into whatever directory R happens to be in. Only a missing
# manifest gets that message, decided by looking for the file rather than by
# reading study_root()'s error text: a manifest that exists but is malformed or
# lacks a key is a different, repairable problem, so study_root()'s own error
# surfaces unchanged. Raised by Codex on #258.
.default_study_root <- function(fn) {
  start <- getwd()
  d <- normalizePath(start, winslash = "/", mustWork = TRUE)
  while (!file.exists(file.path(d, "_study.yml"))) {
    up <- dirname(d)
    if (identical(up, d)) {
      stop(fn, "(): the working directory is not inside a study (no _study.yml in ", start,
           " or above it). Pass `root`, the study root, or run hvtiRutilities::study_setup() first.",
           call. = FALSE)
    }
    d <- up
  }
  hvtiRutilities::study_root(start)
}

# The error for a call that leaves out `subject`, `type` or both (#224). R's
# own "argument is missing, with no default" tells a new user nothing about
# what to pass. Neither field has a list of valid values to show: both name
# the job's set and are the caller's choice, so the message says so, gives
# the pattern .check_field() enforces, and shows the template's own call from
# template_list() as a worked example. A prefix that cannot be resolved here
# is reported by the selection error once the fields are supplied, so this
# message only points at the catalog rather than repeating that error.
.missing_field_message <- function(absent, prefix = NULL, qualifier = NULL, fn = "add_job") {
  example <- NA_character_
  if (!is.null(prefix)) {
    tl <- template_list()
    row <- tryCatch(.select_template(tl, prefix, qualifier), error = function(e) NULL)
    if (!is.null(row)) example <- row$call[[1L]]
  }
  paste0(
    fn, "(): ", paste0("`", absent, "`", collapse = " and "),
    if (length(absent) > 1L) " are" else " is", " missing. ",
    "`subject` (the grouping topic, e.g. \"death\" or \"cohort\") and `type` (the analysis type, ",
    "e.g. \"hz\") name the job's set. They are your choice, not a list in the catalog: any name ",
    "matching '^[A-Za-z0-9_]+$'. ",
    if (length(example) == 1L && !is.na(example)) {
      paste0("This template's own call is: ", example)
    } else {
      "See template_list()$call for each template's own call."
    }
  )
}

# Full path for the job the selected template row scaffolds into: the study's
# taxonomy folder (numbered or legacy, resolved by hvtiRutilities::study_dir())
# joined to the template-first stem, <prefix>[.<qualifier>].<subject>.<type>
# (.job_stem()). .job_name_fields() reads it back, and reads the dash spelling
# of jobs scaffolded before 2026-10 too. Shared by add_job(),
# which writes here, and open_job(), which only needs to test the path for
# existence and must not create the directory as a side effect of looking.
#
# The job carries the template's qualifier. A job scaffolded from
# dc-trends.qmd is a trends job, and a filename that drops that says only
# "some dp job", which is the thing the template split exists to fix.
#
# No ordinal in the filename: the taxonomy folder records placement. The
# shared resolver keeps a numbered new study and a bare legacy study in its
# own directory scheme.
.job_path <- function(row, subject, type, root) {
  out_dir <- hvtiRutilities::study_dir(row$folder[[1L]], root = root)
  file.path(out_dir, paste0(.job_stem(row$prefix[[1L]], row$qualifier[[1L]], subject, type), ".qmd"))
}

# Rewrite the template's SUBJECT/TYPE declarations to the values `add_job()`
# already put in the filename, so a scaffolded job arrives self-consistent
# rather than naming one set and declaring another. `set_path()` in the job
# body resolves from the declarations, not the filename, so a mismatch would
# silently write into another set's artifact directory -- exactly the
# collision the (subject, type) key exists to prevent.
#
# Each line is required to appear exactly once: a template whose markers moved
# or were removed must fail loudly here rather than hand back a job that looks
# scaffolded but silently kept the template's placeholder values.
#
# Requires `subject` and `type` to already be validated by .check_field():
# they are interpolated straight into an R string literal with no escaping,
# so an unvalidated `"` or `\` would emit a syntactically broken job. A future
# caller (a planned `add_job_set()`) must run .check_field() first too.
.set_markers <- function(path, subject, type) {
  writeLines(.set_marker_lines(readLines(path, warn = FALSE), subject, type, path), path)
}

# The substitution itself, on lines, so upgrade_job() can render a template's
# old text into the job add_job() wrote from it. `path` names the file in errors.
.set_marker_lines <- function(txt, subject, type, path) {
  i_subject <- grep("^SUBJECT\\s+<- ", txt)
  if (length(i_subject) != 1L) {
    stop("add_job(): '", path, "' has ", length(i_subject), " lines matching ",
         "'^SUBJECT\\\\s+<- ', expected exactly 1; cannot substitute the set markers.",
         call. = FALSE)
  }
  i_type <- grep("^TYPE\\s+<- ", txt)
  if (length(i_type) != 1L) {
    stop("add_job(): '", path, "' has ", length(i_type), " lines matching ",
         "'^TYPE\\\\s+<- ', expected exactly 1; cannot substitute the set markers.",
         call. = FALSE)
  }

  # Keep the alignment style of the original lines: TYPE is padded so its
  # `<-` lines up under SUBJECT's.
  txt[[i_subject]] <- paste0("SUBJECT <- \"", subject, "\"")
  txt[[i_type]]    <- paste0("TYPE    <- \"", type, "\"")
  txt
}

# Record which template, at which package version and in which text, a job was
# copied from, as one HTML comment after the front matter. upgrade_job() reads
# it to find the text to merge against; the version alone names up to nine
# texts. See dev/specs/2026-10-22-upgrade-job-merge-design.md, decision 1.
# A second line records the commit the package was installed from: a job
# scaffolded from a branch or pull request carries a text no archive holds, and
# that commit is where it is. It is a line of its own so that .read_stamp(),
# here and in older installs, reads the first exactly as before.
.stamp_job <- function(path, template, source) {
  writeLines(.stamp_lines(readLines(path, warn = FALSE), c(.job_stamp(template, source), .install_stamp())), path)
}

# "unknown" for an install that recorded no commit: a local source or tarball.
# `r` writes the line as an R comment, for a runner or a study's vars.R.
.install_stamp <- function(spec = .github_spec("hvtiRtemplates"), r = FALSE) {
  if (r) return(paste0("# hvtiRtemplates-install: ", if (is.na(spec)) "unknown" else spec))
  paste0("<!-- hvtiRtemplates-install: ", if (is.na(spec)) "unknown" else spec, " -->")
}

.job_stamp <- function(template, source, r = FALSE) {
  body <- paste0("hvtiRtemplates: ", template, " ", utils::packageVersion("hvtiRtemplates"),
                 " sha256:", digest::digest(file = source, algo = "sha256"))
  if (r) paste0("# ", body) else paste0("<!-- ", body, " -->")
}

# An R file add_job() or add_vars() copied into a study, a runner or vars.R,
# stamped as a job is, on R comment lines at its top: `name` is the source's
# file name, which the archive of template texts indexes it by, and the hash is
# the source's, before the set markers were filled in.
.stamp_r_file <- function(path, name, source) {
  writeLines(.with_r_stamp(c(.job_stamp(name, source, r = TRUE), .install_stamp(r = TRUE)), readLines(path, warn = FALSE)),
             path)
}

# `lines` with the stamp lines `head` at the top, after a shebang, which must stay first.
.with_r_stamp <- function(head, lines) {
  if (length(lines) && startsWith(lines[[1L]], "#!")) c(lines[[1L]], head, lines[-1L]) else c(head, lines)
}

# An R file's lines without its stamp and install line: list(lines, head, kept),
# `head` the first stamp's lines and `kept` the original line of each line left.
# A second stamp, as a copy pasted into the file's header would make, goes too.
.strip_r_stamp <- function(lines) {
  kept <- seq_along(lines)
  head <- NULL
  repeat {
    left <- lines[kept]
    stamp <- .read_stamp(left, r = TRUE)
    if (is.null(stamp)) break
    out <- c(stamp$line, .read_install(left, r = TRUE)$line)
    if (is.null(head)) head <- left[out]
    kept <- kept[-out]
  }
  list(lines = lines[kept], head = if (is.null(head)) character() else head, kept = kept)
}

.stamp_lines <- function(txt, stamp) {
  fences <- which(txt == "---")
  at <- if (length(fences) >= 2L && fences[[1L]] == 1L) fences[[2L]] else 0L
  append(txt, c("", stamp), after = at)
}

# A job's stamp as list(line, template, version, sha256), sha256 NA for a stamp
# written before 1.5.0; NULL for a job with none. With `r`, an R file's stamp,
# read only from the comment lines above its first code, and named by a plain
# file name, as .stamp_r_file() writes it.
.read_stamp <- function(lines, r = FALSE) {
  pattern <- if (r) {
    "^# hvtiRtemplates: ([A-Za-z0-9_][A-Za-z0-9_.-]*) ([0-9.]+)( sha256:([0-9a-f]{64}))?$"
  } else {
    "^<!-- hvtiRtemplates: ([^ ]+) ([0-9.]+)( sha256:([0-9a-f]{64}))? -->$"
  }
  at <- grep(pattern, lines)
  if (r) at <- at[at < c(which(!grepl("^\\s*(#.*)?$", lines)), length(lines) + 1L)[[1L]]]
  if (!length(at)) return(NULL)
  f <- regmatches(lines[[at[[1L]]]], regexec(pattern, lines[[at[[1L]]]]))[[1L]]
  list(line = at[[1L]], template = f[[2L]], version = f[[3L]], sha256 = if (nzchar(f[[5L]])) f[[5L]] else NA_character_)
}

# A job's install line as list(line, spec, repo, sha), spec "unknown" and repo and
# sha NA when the install recorded no commit; NULL for a job with none, as for
# every job scaffolded before the install line existed. Only the line under the stamp is
# read, so a copy elsewhere in the job, in prose or a chunk, is not taken for it.
.read_install <- function(lines, r = FALSE) {
  stamp <- .read_stamp(lines, r)
  if (is.null(stamp) || stamp$line >= length(lines)) return(NULL)
  name <- "[A-Za-z0-9_][A-Za-z0-9_.-]*"
  pattern <- paste0(if (r) "^# " else "^<!-- ", "hvtiRtemplates-install: (unknown|(", name, "/", name,
                    ")@([0-9a-f]{7,40}))", if (r) "$" else " -->$")
  at <- stamp$line + 1L
  if (!grepl(pattern, lines[[at]])) return(NULL)
  f <- regmatches(lines[[at]], regexec(pattern, lines[[at]]))[[1L]]
  known <- f[[2L]] != "unknown"
  list(line = at, spec = f[[2L]], repo = if (known) f[[3L]] else NA_character_,
       sha = if (known) f[[4L]] else NA_character_)
}

# The companion runner a template's job runs from, or "" when it has none.
# `name` is the template file's stem, e.g. "bl"; runner files keep the dash.
# Runners live in inst/runners/, outside inst/templates/, because they are not
# templates: template_list() and the roadmap ledger count only the reports.
.runner_template <- function(name) {
  system.file("runners", paste0(name, "-runner.R"), package = "hvtiRtemplates")
}
