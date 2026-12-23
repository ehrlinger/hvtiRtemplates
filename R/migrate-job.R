#' Migrate a legacy job into a supported analysis template
#'
#' @description
#' Reads a legacy source job and copies its deterministic choices into a
#' supported template. Writes the migrated job and an evidence report beside
#' it. Review the remaining `EDIT:` markers before rendering the job.
#'
#' @details
#' A converter is available for `dc-tables`, `dc-gfup`,
#' `dc-trends`, `dc-eda`, `dc-general`, `dc-stddiff`, `ac`, `hz`, `hm`, `hp`, `hs-setup`, `bd`, the six
#' `lm` model templates, the two `rm` templates, `mm`, `lg`, `bl`, `br`, `bc`, `bh` and `mi`, each interpreting its own source
#' choices; choices the interpreter does not recognize remain for review.
#' The `ac` converter reads the job's `%KAPLAN` calls and fills `TIME` and
#' `EVENT` (`INTERVAL=`, `EVENT=`), `STRATA` (`STRATIFY=`), `CLEVEL`,
#' `EVENT_ONLY` (`PEVENT=`), the reporting times when the calls report at
#' `REPINTS=`, and `DATASET` from `IN=` or the DATA step's one plain `SET`.
#' The DATA steps themselves are left for review.
#' The `hz` converter reads PROC HAZARD through
#' `TemporalHazard::hzr_translate_sas()` (TemporalHazard 1.3.1 or later) and
#' fills the phases, their fixed sets, `theta0`, `TIME`, `EVENT` and an
#' `LCENSOR` start. It leaves the response of an `ICENSOR` job, and the whole
#' model of a job with covariates, `SELECTION`, `%repeat` or more than one
#' PROC HAZARD block, for review, and flags a `NOCONSERVE` fit and an
#' `EVENT` count above 1 in the data. The translator's reasons for what it could
#' not carry can quote the source, so they are written into the job, not
#' the report. `PARMS` holds PROC HAZARD's starting values, so
#' `theta0` keeps an `EDIT:` marker to be checked against the listing.
#' A `%hazpred` nomogram printed from the fit is listed as ignored, since the
#' template draws its own at `HORIZONS`, and its times are written beside an
#' `EDIT:` marker for `HORIZONS`.
#' The `hm` converter finds the one PROC HAZARD `SELECTION` screen through the
#' same translator, passing over a `maxsteps=0` refit and a macro the file
#' never calls, and fills `SAS_JOB`, `SAS_MACRO`, `SHAPE_PARAMS`, the entry
#' and stay levels, the step limit and `DECILE_TIME` from `%deciles`. The
#' template reads the candidate lists from the SAS itself, so the covariates'
#' marker goes only when the screen offers them in `early` and `late` blocks.
#' The `hp` converter reads PROC HAZPRED's prediction grids through
#' `TemporalHazard::hzr_translate_sas()` (TemporalHazard 1.3.1 or later) and
#' fills the reporting grid `years` and the plotting horizon `t_max`, in the
#' fit's time units. It leaves `FIT_NAME` for review, since `INHAZ=` names a
#' SAS dataset rather than an `hz` fit, and writes the member it read into the
#' job. Grids that disagree, a grid the translator cannot build, `CLEVEL=` or
#' `CLIMITS=`, and
#' a job reading more than one fitted model are left for review.
#' The `hs-setup` converter reads the job's `%USMATCHD` call and fills the
#' age, sex and race columns, `TABLE` and `SCALE`, taking the macro's
#' defaults for an omitted argument. `VINTAGE` and `HORIZONS` keep their
#' `EDIT:` markers: `%USMATCHD` takes no vintage. An `hs` SAS filename names
#' no qualifier, so pass `qualifier = "setup"`.
#' The `bd` converter reads the `if ... then delete` statements of the
#' DATA step that reads the master (`set <libref>.built`) into `EXCLUDE`,
#' each written to give SAS's answer for a missing value, which SAS
#' compares as lower than every number. A condition it cannot translate
#' exactly stays in `EXCLUDE` as a comment marked `EDIT:`. The reasons
#' keep an `EDIT:` marker, since the SAS gives none, and `MASTER`,
#' `KEEP`, `COHORT` and the derive chunk are left for review.
#' The `lm` converter, for `lm-binary`, `lm-ordinal`, `lm-nominal` and
#' the three `lm-propensity_*` templates, reads one `PROC LOGISTIC` and
#' fills the response, `IMPUTATION` from `BY _IMPUTATION_`, and
#' `PREDICTORS` only when the `MODEL` lists plain column names with no
#' selection, `CLASS` term, weighting or derivation in the job, and no macro
#' variable in its options, `EFFECT` statement or `CLASS _ALL_`. A PROC statement
#' or statement made of a macro variable migrates nothing. The levels
#' keep their `EDIT:` markers, since `event=`, `ref=` and `DESCENDING`
#' name SAS formatted values. An `lm` SAS filename names no qualifier, so
#' pass one.
#' The `rm` converter, for `rm-linear` and `rm-balancing_continuous`, reads one
#' `PROC REG` or `PROC GLM` as the `lm` converter reads `PROC LOGISTIC`: it fills
#' `OUTCOME` from the `MODEL` response, `PREDICTORS` when the `MODEL` lists plain
#' master columns, and `IMPUTATION` from `BY _IMPUTATION_`. A response the job's
#' DATA step makes as `log()` of a column, in one plain assignment in the dataset
#' the fit reads, migrates as that column with `RESPONSE_SCALE` `"log"`. Any other
#' derived response keeps its `EDIT:` marker. Pass the qualifier.
#' The `mm` converter reads `PROC MIXED` the same way, and fills `ID` from
#' `SUBJECT=`, `TIME` and `TIME_TERMS` from time transforms the DATA step makes
#' in a few plain forms (`1/(t+1)`, `log(t+1)`, `t**2`), `STRUCTURE` from each
#' step's `REPEATED` or `RANDOM` (steps that differ only there list each), and
#' `VISIT`, `SLOPE` and `METHOD`; a job that pools imputations migrates nothing.
#' When the fit names no AR(1) or UN `REPEATED` effect and no `RANDOM` slope,
#' `TIME`, `TIME_TERMS` and `PREDICTORS` are filled with an `EDIT:` line each
#' asking the author to confirm that `TIME` is the time.
#' The `lg` converter reads the job's `%LOGIT` and `%LOGITGR` calls and
#' fills `EVENT`, `LINK` (`COX=`), `TIME` (`INTERVAL=`, under `COX=1` only)
#' and the `name`, `kind` and `groups` of each covariate in `VARIABLES`,
#' taking the macros' defaults for an omitted argument. The window,
#' `INTERVAL`, and each covariate's chosen scale keep their `EDIT:`
#' markers. Calls that disagree, a Gompertz link, a `BY=` group, or a
#' covariate the job derives before calibrating migrate nothing.
#' A template with a companion runner (`bl`, `bh`, `br`, `bc`, `hm`) gets its
#' runner too, as from [add_job()], written with the job and refused with it
#' if either already exists. The `hm` runner is written as the template ships
#' it, with its `EDIT:` markers; the `hm` converter fills the report only. The `bl` converter reads the job's one
#' `%BOOTREG` call into the runner's `OUTCOME` and `POOL` (the model
#' statement), `N_REP`, `SLE`, `SLS` and a positive `SEED`, and `DATASET` as
#' `ac` reads it, and into the report's `EXPECT_BOOT`. A `PROC=` other than
#' `LOGISTIC`, a selection the runner does not offer, a test run or a
#' candidate the DATA steps make migrates nothing, or leaves the model's
#' markers.
#' The `br` converter is `bl`'s for a `PROC=REG` call, which `bl` refuses, and
#' ignores `ORDER=`, as the macro does for any PROC but LOGISTIC.
#' The `bc` converter is `bl`'s for a `PROC=PHREG` call. It reads the model
#' statement `MODEL <time>*<event>(0) = <candidates>` into the runner's `TIME`,
#' `EVENT` and `POOL`, and refuses any censoring value but 0 alone. An event
#' the registered dataset does not hold as 0/1, or that holds no event, leaves
#' the model's markers, as does a time it holds negative for some rows (PHREG
#' leaves those rows out; `coxph()` keeps them). In `bl`, `br` and `bc` alike, a
#' column SAS names but R cannot use in the runner's formula, such as `_time`
#' or `repeat`, leaves the model's markers. The report notes that PHREG's Breslow ties differ from
#' `coxph()`'s Efron ties, and that PHREG enters a term on the score test where
#' the runner enters it on the likelihood ratio.
#' `BASE`, the term the report's spread check watches, stays the author's.
#' The `mi` converter reads one `PROC MI` step, usually the one a study's
#' `mult_imput.sas` wraps in `%mult_imput`, into `DATASET` (`DATA=`), `M`
#' (`NIMPUTE=`), `SEED`, `GROUP_BY` (a single `BY` column) and, for an `FCS`
#' step, `METHOD = "mice"` and `MAXIT` (`NBITER=`). It splits the `VAR` list by
#' the registered dataset into `IMPUTE`, the columns with a missing value, and
#' `PREDICTORS`, the complete ones. A value taken from the macro's own
#' defaults keeps its marker, since a call can pass another. An MCMC step keeps
#' `METHOD`'s marker, and `TRANSFORM`, `MINIMUM=`, `MAXIMUM=` and `ROUND=` are
#' reported, not carried.
#' The `bh` converter reads the job's one `%HAZBOOT` call into the runner's
#' `SLENTRY`, `SLSTAY`, `MAX_STEPS` and a positive `SEED`, and into the
#' report's `EXPECT_BOOT` and `PHASE_OF`. The replicates per chunk stay the
#' author's. The runner reads its model from `hz.rds` and `hm-selection.rds`,
#' so `%MACRO HMMODEL` is listed for review, with the candidates it offered
#' each phase as TemporalHazard's translator reads them, for comparison with
#' `hm`'s selection runner. Start/stop rows (`_TVC=1`), a fraction of the
#' rows, a test run or a study copy of the macro migrates nothing.
#' The `dc-general` converter reads the `/* banner */`-grouped lists of
#' the job's `PROC FREQ` `TABLES`, `PROC UNIVARIATE` `VAR` and
#' `PROC CORR` `VAR` statements into `CATEGORICAL`, `CONTINUOUS` and
#' `CORR_VARS`, one group per banner, and `DATASET` from the one
#' `SET library.<member>`. A PROC inside `%macro freq`, `cdfs` or `corr`
#' fills its section only when the job calls the macro, since the SAS
#' template defines them without calling them; a job running `%IF` or `%DO`
#' fills none. With no PROC CORR run, `CORR_VARS` is empty and marked.
#' `ID_COL` stays `NULL`. A list with an option, statement or term the
#' template does not reproduce keeps its marker, and a DATA step, `%include`,
#' `OPTIONS OBS=` or in-place PROC that changes the data marks `DATASET`.
#' The `dc-stddiff` converter reads the job's `%std_dif`, `%stddiff`,
#' `%stddiffci` or `%summarytable` (`ASD=1`) calls into `GROUP`, the four
#' variable lists, `MATCH`, `WEIGHT`, `N_PERM` and `OUTCOMES`, by the rules
#' each macro uses to reach `%stddiff`'s arguments, including lists passed
#' through a `%let` defined once above the call. A `%std_dif` job's second
#' call is the matched comparison only when it reads the first call's data
#' kept to `where <column>=1`; `%std_dif`'s signs flip, since it printed group
#' 0 minus group 1. Calls that disagree, a list SAS expands, or a call that
#' runs at the discretion of `%IF` or a macro keep the template's markers.
#' `DATASET`, `ANALYSIS_SET` and `WHERE` always stay marked, with the
#' statements that made the SAS job's data listed for review.
#' Legacy EDA reports migrate into `dc-eda` with
#' `SECTIONS <- c("continuous", "percent", "count")`, the pages they
#' drew. Naming a deprecated template warns and writes the job from its
#' replacement; the warning carries the catalog's note, which names any
#' other template the old one's output moved to. Naming a template by its
#' name before a rename, such as
#' `dp-trends`, is an error naming the new one, `dc-trends`; a
#' legacy source whose own file name carries the old name,
#' such as `dp.trends.sas`, migrates into the renamed template without
#' a warning, since that name is not the caller's to change. A
#' template with no converter yet still migrates: it is scaffolded with every
#' `EDIT:` marker kept, the evidence travels with it, and the report
#' says the migration adapter is not yet available.
#'
#' Relative `path`, `lst_path`, `log_path` and `reference_path`
#' paths resolve against the working directory, as in any R function; `root`
#' only locates the study root. Each file must exist, be readable and lie
#' beneath that root, and symbolic links are checked after resolution. The
#' evidence files are never modified. The report records whether the listing
#' and log were supplied, found beside the source, or not found.
#'
#' The job uses the filename and study folder selected by [add_job()].
#' Its report replaces the `.qmd` extension with `-migration.md` and
#' records study-relative evidence paths, SHA-256 checksums, the package
#' version, translated choices, unresolved choices, and ignored material.
#' Source text quoted in the report is masked, whichever converter ran:
#' string literal contents (R raw strings included), SAS and R comment bodies,
#' `%let` values (whole, even when a macro-quoting function such as
#' `%str()` holds a semicolon), `%put` text, unquoted
#' `title` and `footnote` text, and digit runs of five or more are
#' replaced by placeholders such as `"[string]"` or `[text]`, and
#' Quarto or R Markdown prose and YAML are withheld.
#' Statement keywords, variable names and operators remain. Absolute paths in
#' any remaining text are redacted. The job is not masked. SAS log errors
#' leave a blocking `EDIT:` marker in the generated job.
#' Listings, RTF files and log messages may contain patient observations.
#' Their text is withheld; locations remain available for local review.
#' Logs retain severity, error codes and recognized aggregate counts only.
#'
#' Both outputs are prepared as temporary files beside their targets before
#' placement. Migration refuses to overwrite an existing target, checked for
#' each output immediately before it is placed. Outputs are placed by hard
#' link, which cannot replace an existing file; where the filesystem refuses
#' hard links, the prepared file is renamed into place after a fresh check, so
#' a concurrent writer landing between that check and the rename can still be
#' replaced. If placement fails, only the outputs this call placed are removed,
#' along with its temporary files.
#'
#' @param path Path to one legacy source job, relative to the working
#'   directory or absolute.
#' @param subject Grouping topic for the new job's filename. It is a
#'   statistical endpoint only when the job analyses one; an endpoint-free
#'   job may use a topic such as `"cohort"`.
#' @param type Analysis-type field for the new job's filename.
#' @param prefix Template prefix, such as `"dc"`, or a template's full
#'   name, such as `"dc-tables"`, which carries its qualifier and leaves
#'   `qualifier` `NULL`. Read from the SAS
#'   filename when `NULL`. When given without `qualifier`, the
#'   qualifier is still read from the filename's second field if that field
#'   names one of this prefix's templates. A prefix with an unqualified
#'   template, such as `"ac"`, means that template: the second field is then
#'   the job's variable.
#' @param qualifier Template qualifier, such as `"tables"`. Read from the
#'   SAS filename when `NULL`, except under a prefix with an unqualified
#'   template, as `prefix` says: `"ac.short.dead.sas"` is read as a full
#'   `ac` job. When given without `prefix`, the
#'   prefix is read from the filename and this qualifier is used. Filename
#'   fields must match `[A-Za-z0-9_]+`.
#' @param lst_path Optional path to a SAS listing, relative to the working
#'   directory or absolute. Defaults to the same-named file beside
#'   `path` when present.
#' @param log_path Optional path to a SAS log, relative to the working directory
#'   or absolute. Defaults to the same-named file beside `path` when
#'   present.
#' @param reference_path Optional vector of paths to output references, such as
#'   RTF or DOCX files, relative to the working directory or absolute. They
#'   record comparison targets, not analysis choices.
#' @param root Any directory in the study, used only to locate the study root.
#'   Defaults to the directory of `path`.
#' @param source,lst,log,reference,dir Deprecated: the old names of
#'   `path`, `lst_path`, `log_path`, `reference_path` and
#'   `root`. They work, with a warning, for one more release; giving an
#'   old name with its new one is an error.
#'
#' @return The migrated job path, invisibly. The report is written beside it,
#'   and one line says what was carried: the items translated and unresolved,
#'   the `EDIT:` markers left in the job and its runner, and the report to read.
#'   `options(hvti.quiet = TRUE)` silences that line.
#' @seealso [add_job()], [template_list()]
#' @examples
#' \donttest{
#' root <- file.path(tempdir(), "migrate-job-example")
#' invisible(hvtiRutilities::study_setup(root, "Example", 1L, renv = FALSE))
#' # A legacy follow-up job; the template is read from its name, dc.gfup.
#' sas <- file.path(hvtiRutilities::study_dir("descriptive", root), "dc.gfup.sas")
#' writeLines(c("data followup;", "  set built;", "run;",
#'              "proc means data=followup; var iv_dead; by dead; run;"), sas)
#' job <- migrate_job(sas, subject = "cohort", type = "eda")
#' basename(job)
#'
#' # The choices it translated into the new job ...
#' grep("^(EVENT|FOLLOWUP) <- ", readLines(job), value = TRUE)
#'
#' # ... and the report beside it, saying what was translated and what is left
#' # to review.
#' report <- readLines(sub("[.]qmd$", "-migration.md", job))
#' headings <- grep("^## ", report)
#' first <- which(report[headings] == "## Translated")
#' # The Translated section and the one after it, Unresolved.
#' report[headings[first]:(headings[first + 2L] - 1L)]
#' unlink(root, recursive = TRUE)
#' }
#' @export
migrate_job <- function(path, subject, type, prefix = NULL, qualifier = NULL,
                        lst_path = NULL, log_path = NULL, reference_path = NULL, root = NULL,
                        source, lst, log, reference, dir) {
  if (!missing(source)) path <- .take_renamed("migrate_job", "source", "path", source, !missing(path))
  if (!missing(lst)) lst_path <- .take_renamed("migrate_job", "lst", "lst_path", lst, !missing(lst_path))
  if (!missing(log)) log_path <- .take_renamed("migrate_job", "log", "log_path", log, !missing(log_path))
  if (!missing(reference)) {
    reference_path <- .take_renamed("migrate_job", "reference", "reference_path", reference, !missing(reference_path))
  }
  if (!missing(dir)) root <- .take_renamed("migrate_job", "dir", "root", dir, !missing(root))
  .check_field("subject", subject, fn = "migrate_job")
  .check_field("type", type, fn = "migrate_job")
  # The shared string check speaks for template selection; these arguments
  # are migrate_job()'s own, so its errors carry this function's label.
  check_string <- function(what, x) {
    tryCatch(.check_scalar_string(what, x), error = function(e) {
      stop("migrate_job(): ", sub("^template selection: ", "", conditionMessage(e)), call. = FALSE)
    })
  }
  check_string("path", path)
  if (!is.null(qualifier)) .check_field("qualifier", qualifier, fn = "migrate_job")
  # A full name, "dc-trends", is split before the field check, as in add_job().
  if (!is.null(prefix)) {
    check_string("prefix", prefix)
    parts <- tryCatch(.split_template_name(prefix, qualifier), error = function(e) {
      stop("migrate_job(): ", sub("^template selection: ", "", conditionMessage(e)), call. = FALSE)
    })
    prefix <- parts$prefix
    qualifier <- parts$qualifier
    .check_field("prefix", prefix, fn = "migrate_job")
  }
  if (!is.null(root)) check_string("root", root)
  # Relative paths resolve against the working directory, as in any R
  # function; `root` only locates the study root. Each path is resolved once,
  # and the existence check and the evidence both use that resolution.
  resolve <- function(arg, p) {
    if (!file.exists(p)) stop("migrate_job(): ", arg, " not found: ", p, call. = FALSE)
    normalizePath(p, winslash = "/")
  }
  path <- resolve("path", path)
  root <- if (is.null(root)) hvtiRutilities::study_root(dirname(path)) else hvtiRutilities::study_root(root)
  root <- normalizePath(root, winslash = "/", mustWork = TRUE)
  # The listing and log, given or found beside the source, kept under the evidence's names.
  given <- list(lst = lst_path, log = log_path)
  found <- c(lst = "supplied", log = "supplied")
  evidence_paths <- list()
  for (kind in c("lst", "log")) {
    arg <- paste0(kind, "_path")
    if (!is.null(given[[kind]])) {
      check_string(arg, given[[kind]])
      evidence_paths[[kind]] <- resolve(paste0("`", arg, "`"), given[[kind]])
    } else {
      evidence_paths[kind] <- list(.default_evidence(path, kind))
      found[[kind]] <- if (is.null(evidence_paths[[kind]])) "not found beside source" else "found beside source"
    }
  }
  if (!is.null(reference_path)) {
    if (!is.character(reference_path) || !length(reference_path) || anyNA(reference_path) ||
          any(!nzchar(reference_path))) {
      stop("migrate_job(): `reference_path` must contain existing file paths.", call. = FALSE)
    }
    reference_path <- vapply(reference_path, resolve, character(1L), arg = "`reference_path`", USE.NAMES = FALSE)
  }
  tpl <- .infer_template(path, prefix, qualifier)
  prefix <- tpl$prefix
  qualifier <- tpl$qualifier
  # A deprecated template's replacement may draw only part of its output, so the
  # job is written from that replacement and the warning carries the catalog's
  # deprecation note, which names the rest. A removed template has no such
  # redirect: .select_template() below refuses it with its removal note, which
  # names the template to give `prefix` and `qualifier` instead.
  deprecated <- .template_deprecation(prefix, qualifier)
  if (!is.null(deprecated)) {
    .warn_deprecated(paste0("migrate_job(): ", deprecated$name, " is deprecated in favor of ",
                            deprecated$deprecated_by, ", so this job is written from ",
                            deprecated$deprecated_by, " instead.",
                            if (length(deprecated$note) && !is.na(deprecated$note)) paste0(" ", deprecated$note)))
    parts <- .split_template_name(deprecated$deprecated_by)
    prefix <- parts$prefix
    qualifier <- parts$qualifier
  }
  paths <- c(source = path, lst = evidence_paths$lst, log = evidence_paths$log, reference = reference_path)
  paths <- vapply(paths, .migration_path, character(1L), root = root)
  row <- tryCatch(
    .select_template(template_list(), prefix, qualifier),
    error = function(e) stop("migrate_job(): ", conditionMessage(e), call. = FALSE)
  )
  adapter <- .migration_adapter(prefix, qualifier)
  evidence <- .migration_evidence(paths, root)
  evidence$found <- found
  template <- .migration_template(row, subject, type, root)
  result <- adapter(evidence, template$lines)
  .migration_finish(template, evidence, result)
}

# A corpus job is <prefix>.<variable>[.<more>].sas. For a prefix with
# qualified templates the second field must name one of them; otherwise the
# choice is the author's, and guessing is the defect add_job() refuses. A prefix
# with a standard, unqualified template reads no qualifier from the name: the
# second field of ac.death.sas, or ac.short.sas, is the job's variable.
.infer_template <- function(source, prefix, qualifier) {
  fields <- strsplit(basename(source), ".", fixed = TRUE)[[1L]]
  tl <- template_list()
  standard <- function(prefix) any(is.na(tl$qualifier[tl$prefix == prefix]))
  if (!is.null(prefix)) {
    # The caller's prefix wins, but a qualified prefix still takes its
    # qualifier from the second field when that field names one. Anything
    # else is left for .select_template() to refuse as ambiguous.
    # A qualifier the prefix carried before a rename counts too, so the
    # caller's old name is refused naming the new one, not as ambiguous.
    if (is.null(qualifier) && length(fields) >= 3L && !standard(prefix) &&
          (fields[[2L]] %in% stats::na.omit(tl$qualifier[tl$prefix == prefix]) ||
             !is.null(.template_rename(tl, prefix, fields[[2L]])))) {
      qualifier <- fields[[2L]]
    }
    return(list(prefix = prefix, qualifier = qualifier))
  }
  # A legacy source keeps the template's name before a rename, dp.trends.sas
  # for dc-trends, and always will. That name is the corpus's, not the
  # caller's, so it maps to the renamed template without a warning.
  needed <- if (is.null(qualifier)) 3L else 2L
  if (length(fields) >= needed) {
    renamed <- .template_rename(tl, fields[[1L]], if (is.null(qualifier)) fields[[2L]] else qualifier)
    if (!is.null(renamed)) return(.split_template_name(renamed$to))
  }
  if (length(fields) < needed || !fields[[1L]] %in% tl$prefix) {
    stop("migrate_job(): cannot read a template prefix from '", basename(source),
         "'; pass `prefix` (and `qualifier`).", call. = FALSE)
  }
  prefix <- fields[[1L]]
  # A qualifier the caller names wins over the filename; .select_template()
  # validates it against the prefix read here.
  if (!is.null(qualifier)) return(list(prefix = prefix, qualifier = qualifier))
  quals <- tl$qualifier[tl$prefix == prefix]
  if (standard(prefix)) return(list(prefix = prefix, qualifier = NULL))
  if (fields[[2L]] %in% quals) return(list(prefix = prefix, qualifier = fields[[2L]]))
  stop("migrate_job(): '", basename(source), "' does not name a ", prefix, " template; pass `qualifier` as one of: ",
       paste(sort(quals), collapse = ", "), ".", call. = FALSE)
}

.default_evidence <- function(source, suffix) {
  # Without an extension in the file name, sub() either matches nothing and
  # returns the source as its own listing or log, or matches a dot in a
  # directory name and returns an unrelated path.
  if (!grepl("[.][^.]+$", basename(source))) return(NULL)
  path <- sub("[.][^.]+$", paste0(".", suffix), source)
  if (file.exists(path)) path else NULL
}

.migration_template <- function(row, subject, type, root) {
  staging <- tempfile(pattern = "migration-stage-")
  dir.create(staging)
  on.exit(unlink(staging, recursive = TRUE), add = TRUE)
  qualifier <- if (is.na(row$qualifier[[1L]])) NULL else row$qualifier[[1L]]
  staged <- add_job(row$prefix[[1L]], subject, type, root = staging, qualifier = qualifier, open = FALSE)
  folder <- hvtiRutilities::study_dir(row$folder[[1L]], root = root)
  if (.migration_target_exists(folder)) {
    resolved <- normalizePath(folder, winslash = "/", mustWork = TRUE)
    if (!.path_within(resolved, normalizePath(root, winslash = "/", mustWork = TRUE))) {
      stop("migrate_job(): output must remain beneath the study root.", call. = FALSE)
    }
  }
  # The same job scaffolded before 2026-10 has the dash spelling. add_job()
  # refuses a second copy of it, and so does this, for the same reason.
  legacy <- .job_path_legacy(row, subject, type, root)
  if (.migration_target_exists(legacy)) {
    stop("Migration output already exists under its name before 2026-10; refusing to write a second copy: ",
         .canonical_path(legacy), call. = FALSE)
  }
  # So does the same job under the template's name before a rename.
  for (renamed in .job_paths_renamed(row, subject, type, root)) {
    if (.migration_target_exists(renamed)) {
      stop("Migration output already exists under the template's name before it was renamed; refusing to ",
           "write a second copy: ", .canonical_path(renamed), call. = FALSE)
    }
  }
  # A job with a companion runner gets it too, as from add_job(): a report
  # with nothing to produce what it reads is not a migrated job.
  staged_runner <- sub("[.]qmd$", ".runner.R", staged)
  runner <- if (file.exists(staged_runner)) {
    out <- file.path(folder, basename(staged_runner))
    legacy_runner <- sub("[.]qmd$", "-runner.R", legacy)
    if (.migration_target_exists(legacy_runner)) {
      stop("Migration output already exists: this job's runner under its name before 2026-10; refusing to write ",
           "a second runner: ", .canonical_path(legacy_runner), call. = FALSE)
    }
    list(lines = readLines(staged_runner, warn = FALSE), out = out)
  }
  list(
    lines = readLines(staged, warn = FALSE),
    out = file.path(folder, basename(staged)),
    name = row$name[[1L]],
    root = root,
    runner = runner
  )
}

.migration_finish <- function(template, evidence, result) {
  .check_migration_result(result)
  lines <- .replace_regions(template$lines, result$regions)
  if (any(evidence$log$severity == "error")) {
    lines <- c(lines, "", "<!-- EDIT: resolve SAS log errors before interpreting this job. -->")
  }
  runner_regions <- if (is.null(result$runner_regions)) character() else result$runner_regions
  if (is.null(template$runner) && length(runner_regions)) {
    stop("Invalid migration adapter result: runner regions for a job with no runner.", call. = FALSE)
  }
  report <- .migration_report(evidence, result, template$name, converter = !isFALSE(result$converter),
                              runner = if (!is.null(template$runner)) basename(template$runner$out))
  report_path <- sub("[.]qmd$", "-migration.md", template$out)
  runner_lines <- if (!is.null(template$runner)) .replace_regions(template$runner$lines, runner_regions)
  outputs <- if (is.null(template$runner)) {
    .write_migration_pair(lines, report, template$out, report_path)
  } else {
    .write_migration_files(list(lines, runner_lines, report),
                           c(template$out, template$runner$out, report_path),
                           c("migration job", "migration runner", "migration report"))
  }
  tryCatch(
    .install_provenance_hooks(template$root),
    error = function(e) {
      unlink(outputs)
      stop(conditionMessage(e), call. = FALSE)
    }
  )
  if (!isTRUE(getOption("hvti.quiet"))) {
    # The runner is part of what the migration writes, so its markers and code count with the job's.
    message(.migration_summary(template$name, result, c(lines, runner_lines), basename(report_path),
                               c(template$lines, template$runner$lines)))
  }
  .open_in_editor(template$out)
}

# One line on what the migration carried, so a job left at the template's values is seen when it is
# written, not when the author opens the report: a converter that refuses its model writes the job anyway.
.migration_summary <- function(name, result, lines, report, template_lines) {
  markers <- sum(grepl("EDIT:", lines, fixed = TRUE))
  # The job's code lines, not its comments, set against the template's: a converter may keep a value's EDIT:
  # marker, or add one, while it fills the value, so only the code says whether anything was written.
  code <- function(x) {
    x <- trimws(x)
    x[nzchar(x) & !startsWith(x, "#") & !startsWith(x, "<!--")]
  }
  # Both ways, and as counts, so a line removed or repeated counts as well as one added; a line replaced is
  # one added and one removed, and counts once.
  job <- code(lines)
  tpl <- code(template_lines)
  tally <- table(factor(c(job, tpl)), factor(rep(c("job", "template"), c(length(job), length(tpl))),
                                             levels = c("job", "template")))
  diff <- if (nrow(tally)) tally[, "job"] - tally[, "template"] else 0L
  changed <- max(sum(pmax(diff, 0L)), sum(pmax(-diff, 0L)))
  left <- paste0(markers, " EDIT: marker", if (markers == 1L) "" else "s", " left; read ", report, ".")
  if (isFALSE(result$converter)) {
    return(paste0("migrate_job(): ", name, " has no converter, so the job is the template, with ", left))
  }
  translated <- nrow(result$translated)
  unresolved <- nrow(result$unresolved)
  # Some values come from the listing, the log or the dataset, not a SAS line.
  if (!translated && changed) {
    return(paste0("migrate_job(): ", name, " translated no item from the source but wrote ", changed,
                  " line", if (changed == 1L) "" else "s",
                  " of code from the evidence, with ", unresolved, " item", if (unresolved == 1L) "" else "s",
                  " unresolved and ", left))
  }
  if (!translated) {
    return(paste0("migrate_job(): nothing was carried from the source into ", name, ", so every value is the ",
                  "template's: ", unresolved, " item", if (unresolved == 1L) "" else "s", " unresolved, ", left))
  }
  # A translated record is one decision the converter took from the source, which may be SAS, R or Quarto,
  # and several can share a line, so the count is of items, not lines.
  paste0("migrate_job(): ", name, " carried ", translated, " translated item", if (translated == 1L) "" else "s",
         ", with ", unresolved, " item", if (unresolved == 1L) "" else "s", " unresolved and ", left)
}

.migration_path <- function(path, root) {
  resolved <- normalizePath(path, winslash = "/", mustWork = TRUE)
  if (!.path_within(resolved, root)) {
    stop("migrate_job(): evidence must be beneath the study root: ", .canonical_path(path), call. = FALSE)
  }
  if (dir.exists(resolved) || file.access(resolved, 4L) != 0L) {
    stop("migrate_job(): evidence must be a readable file: ", .canonical_path(path), call. = FALSE)
  }
  resolved
}

# One spelling for a path the package reports. The parent is resolved, so a
# Windows 8.3 short name (RUNNER~1) becomes the long name and every separator
# is "/"; the final component is kept as given, so a link names itself rather
# than its target, and a path that does not exist yet still has a spelling.
.canonical_path <- function(path) {
  parent <- dirname(path)
  if (identical(parent, path)) return(normalizePath(path, winslash = "/", mustWork = FALSE))
  parent <- if (dir.exists(parent)) normalizePath(parent, winslash = "/", mustWork = TRUE) else .canonical_path(parent)
  paste0(sub("/+$", "", parent), "/", basename(path))
}

# Whether `path` lies strictly beneath `root`. Both should already be resolved
# by normalizePath(): a string prefix alone would accept /tmp/abc as inside
# /tmp/ab, hence the "/" boundary, and Windows paths differ only by case.
.path_within <- function(path, root, windows = .Platform$OS.type == "windows") {
  if (windows) {
    path <- tolower(gsub("\\\\", "/", path))
    root <- tolower(gsub("\\\\", "/", root))
  }
  startsWith(path, paste0(sub("/+$", "", root), "/"))
}

.migration_adapters <- function() {
  c(
    "dc\rtables" = ".migrate_dc_tables",
    "dc\rgfup" = ".migrate_dc_gfup",
    "dc\rtrends" = ".migrate_dc_trends",
    "dc\reda" = ".migrate_dc_eda",
    "dc\rgeneral" = ".migrate_dc_general",
    "dc\rstddiff" = ".migrate_dc_stddiff",
    "ac\r" = ".migrate_ac",
    "hz\r" = ".migrate_hz",
    "hm\r" = ".migrate_hm",
    "hp\r" = ".migrate_hp",
    "hs\rsetup" = ".migrate_hs_setup",
    "bd\r" = ".migrate_bd",
    "lm\rbinary" = ".migrate_lm",
    "lm\rordinal" = ".migrate_lm",
    "lm\rnominal" = ".migrate_lm",
    "lm\rpropensity_binary" = ".migrate_lm",
    "lm\rpropensity_ordinal" = ".migrate_lm",
    "lm\rpropensity_nominal" = ".migrate_lm",
    "rm\rlinear" = ".migrate_rm",
    "rm\rbalancing_continuous" = ".migrate_rm",
    "mm\r" = ".migrate_mm",
    "lg\r" = ".migrate_lg",
    "bl\r" = ".migrate_bl",
    "bh\r" = ".migrate_bh",
    "br\r" = ".migrate_br",
    "bc\r" = ".migrate_bc",
    "mi\r" = ".migrate_mi"
  )
}

.migration_key <- function(prefix, qualifier) {
  paste(prefix, if (is.null(qualifier)) "" else qualifier, sep = "\r")
}

.migration_adapter <- function(prefix, qualifier = NULL) {
  key <- .migration_key(prefix, qualifier)
  registry <- .migration_adapters()
  if (!key %in% names(registry)) return(.migrate_no_converter)
  get(registry[[key]], envir = asNamespace("hvtiRtemplates"), mode = "function", inherits = FALSE)
}

# A template without a converter still migrates: the scaffold keeps every
# EDIT: marker, and the evidence travels with the job for the manual port.
.migrate_no_converter <- function(evidence, lines) {
  none <- data.frame(line = integer(), text = character(), reason = character())
  list(regions = character(), translated = none, unresolved = none, ignored = none, converter = FALSE)
}

.replace_regions <- function(lines, regions) {
  if (!is.character(regions) || anyNA(regions) ||
        (length(regions) && (is.null(names(regions)) || anyNA(names(regions)) || any(!nzchar(names(regions)))))) {
    stop("Migration regions must be a named character vector.", call. = FALSE)
  }
  if (anyDuplicated(names(regions))) stop("Migration region names must be unique.", call. = FALSE)
  if (!length(regions)) return(lines)
  markers <- lapply(names(regions), function(name) {
    begin <- which(trimws(lines) == paste0("# MIGRATE-BEGIN: ", name))
    end <- which(trimws(lines) == paste0("# MIGRATE-END: ", name))
    if (length(begin) != 1L || length(end) != 1L) {
      stop("Migration region '", name, "' requires exactly one complete marker pair.", call. = FALSE)
    }
    if (begin >= end) stop("Migration region '", name, "' must begin before its end marker.", call. = FALSE)
    c(begin, end)
  })
  begins <- vapply(markers, `[`, integer(1L), 1L)
  ends <- vapply(markers, `[`, integer(1L), 2L)
  order <- order(begins)
  if (length(order) > 1L && any(begins[order[-1L]] <= ends[order[-length(order)]])) {
    stop("Migration regions must not overlap.", call. = FALSE)
  }
  for (i in rev(order)) {
    after <- if (ends[[i]] < length(lines)) lines[seq.int(ends[[i]] + 1L, length(lines))] else character()
    replacement <- strsplit(regions[[i]], "\n", fixed = TRUE)[[1L]]
    lines <- c(lines[seq_len(begins[[i]])], replacement, lines[ends[[i]]], after)
  }
  lines
}

.migration_target_exists <- function(path) {
  file.exists(path) || (!is.na(Sys.readlink(path)) && nzchar(Sys.readlink(path)))
}

.migration_evidence <- function(paths, root) {
  # c(source = named_path) inherits the caller's name as source.filename.
  names(paths) <- sub("^(source|lst|log|reference)[.].*$", "\\1", names(paths))
  root <- normalizePath(root, winslash = "/", mustWork = TRUE)
  paths <- vapply(paths, .migration_path, character(1L), root = root)
  relative <- substring(unname(paths), nchar(root) + 2L)
  optional_text <- function(name) {
    if (name %in% names(paths)) readLines(paths[[name]], warn = FALSE) else character()
  }
  list(
    root = root,
    paths = stats::setNames(relative, names(paths)),
    files = data.frame(
      role = names(paths),
      path = relative,
      sha256 = unname(vapply(paths, digest::digest, character(1L), algo = "sha256", file = TRUE))
    ),
    source = .source_lines(paths[["source"]]),
    lst = .listing_facts(optional_text("lst")),
    log = .sas_log_findings(optional_text("log"),
                            if ("log" %in% names(paths)) relative[match("log", names(paths))] else NA_character_),
    reference = unname(relative[grepl("^reference", names(paths))])
  )
}

.check_migration_result <- function(result) {
  sections <- c("translated", "unresolved", "ignored")
  if (!is.list(result) || !all(c("regions", sections) %in% names(result)) ||
        !all(vapply(result[sections], is.data.frame, logical(1L))) ||
        !is.character(result$regions) || anyNA(result$regions) ||
        (length(result$regions) && (is.null(names(result$regions)) || anyNA(names(result$regions)) ||
                                      any(!nzchar(names(result$regions))) || anyDuplicated(names(result$regions))))) {
    stop("Invalid migration adapter result: expected named character regions and decision data frames.", call. = FALSE)
  }
  runner <- result$runner_regions
  if (!is.null(runner) && (!is.character(runner) || anyNA(runner) ||
                             (length(runner) && (is.null(names(runner)) || anyNA(names(runner)) ||
                                                   any(!nzchar(names(runner))) || anyDuplicated(names(runner)))))) {
    stop("Invalid migration adapter result: expected named character runner regions.", call. = FALSE)
  }
  invisible(result)
}

# Reports are pasted into issues and agent sessions, so source text is masked
# here, at the one layer every converter's report passes through. Statement
# shape survives; string contents, comment bodies, macro values and long
# digit runs do not. The job itself is unaffected.
.migration_mask_source <- function(text, language = c("sas", "r")) {
  language <- match.arg(language)
  vapply(as.character(text), .migration_mask_one, character(1L), language = language, USE.NAMES = FALSE)
}

.migration_mask_one <- function(x, language) {
  if (is.na(x) || !nzchar(x)) return(x)
  chars <- strsplit(x, "", fixed = TRUE)[[1L]]
  n <- length(chars)
  find_from <- function(target, from) {
    hit <- if (from <= n) which(chars[seq.int(from, n)] %in% target) else integer()
    if (length(hit)) from + hit[[1L]] - 1L else n + 1L
  }
  out <- character()
  i <- 1L
  statement_start <- TRUE
  while (i <= n) {
    ch <- chars[[i]]
    nx <- if (i < n) chars[[i + 1L]] else ""
    raw <- if (language == "r" && ch %in% c("r", "R") && nx %in% c("'", "\"") &&
                 (i == 1L || !grepl("[[:alnum:]._]", chars[[i - 1L]]))) {
      k <- i + 2L
      while (k <= n && chars[[k]] == "-") k <- k + 1L
      if (k <= n && chars[[k]] %in% c("(", "[", "{")) k
    }
    if (!is.null(raw)) {
      # An R raw string, r"(...)" or r"-[...]-", may hold either quote; it
      # ends only at its own closing bracket, dashes and quote.
      dashes <- strrep("-", raw - i - 2L)
      ending <- paste0(c("(" = ")", "[" = "]", "{" = "}")[[chars[[raw]]]], dashes, nx)
      rest <- if (raw < n) paste(chars[seq.int(raw + 1L, n)], collapse = "") else ""
      hit <- regexpr(ending, rest, fixed = TRUE)[[1L]]
      out <- c(out, ch, nx, dashes, chars[[raw]], "[string]", if (hit > 0L) ending)
      i <- if (hit > 0L) raw + hit + nchar(ending) else n + 1L
      statement_start <- FALSE
    } else if (ch %in% c("'", "\"")) {
      j <- i + 1L
      while (j <= n) {
        if (language == "r" && chars[[j]] == "\\") {
          j <- j + 2L
        } else if (chars[[j]] == ch && language == "sas" && j < n && chars[[j + 1L]] == ch) {
          j <- j + 2L
        } else if (chars[[j]] == ch) {
          break
        } else {
          j <- j + 1L
        }
      }
      out <- c(out, ch, "[string]", if (j <= n) ch)
      i <- j + 1L
      statement_start <- FALSE
    } else if (language == "r" && ch == "#") {
      out <- c(out, "# [comment]")
      i <- find_from("\n", i)
    } else if (language == "sas" && ch == "/" && nx == "*") {
      close <- n + 1L
      if (i + 2L < n) {
        stars <- which(chars[seq.int(i + 2L, n - 1L)] == "*" & chars[seq.int(i + 3L, n)] == "/")
        if (length(stars)) close <- i + 1L + stars[[1L]]
      }
      out <- c(out, "/* [comment] */")
      i <- close + 2L
    } else if (language == "sas" && ((ch == "%" && nx == "*") || (ch == "*" && statement_start))) {
      end <- find_from(";", i)
      out <- c(out, if (ch == "%") "%* [comment]" else "* [comment]", if (end <= n) ";")
      i <- end + 1L
      statement_start <- TRUE
    } else {
      out <- c(out, ch)
      if (ch == ";") {
        statement_start <- TRUE
      } else if (nzchar(trimws(ch))) {
        statement_start <- FALSE
      }
      i <- i + 1L
    }
  }
  masked <- paste(out, collapse = "")
  if (language == "sas") {
    # A macro-quoted argument such as %str(a;b) holds semicolons that do not
    # end the statement, so it is consumed whole. %put text and unquoted
    # title or footnote text are free text; quoted titles are literals above.
    value <- paste0("(?:", .sas_macro_quote, "|[^;])*")
    masked <- gsub(paste0("(?i)(%let\\s+[^=;]*=)", value), "\\1 [value]", masked, perl = TRUE)
    masked <- gsub(paste0("(?i)(%put)(?![a-z0-9_])", value), "\\1 [text]", masked, perl = TRUE)
    literals_only <- "(?!(?:\\s*(?:\"\\[string\\]\"|'\\[string\\]'))*\\s*(?:;|$))"
    masked <- gsub(paste0("(?i)(^|;|\\*/)(\\s*)(title|footnote)([0-9]*)(?![a-z0-9_])", literals_only, value),
                   "\\1\\2\\3\\4 [text]", masked, perl = TRUE)
  }
  gsub("[0-9]{5,}", "[number]", masked)
}

# In a Quarto or R Markdown source only fenced code is quoted; prose and the
# YAML header can name patients and are never copied into the report.
.migration_code_lines <- function(lines) {
  code <- logical(length(lines))
  inside <- FALSE
  for (i in seq_along(lines)) {
    if (!inside && grepl("^\\s*```+\\s*\\{", lines[[i]])) {
      inside <- TRUE
      code[[i]] <- TRUE
    } else if (inside) {
      code[[i]] <- TRUE
      if (grepl("^\\s*```+\\s*$", lines[[i]])) inside <- FALSE
    }
  }
  code
}

.migration_mask_rows <- function(rows, evidence) {
  if (!is.data.frame(rows) || !nrow(rows)) return(rows)
  source <- evidence$paths[["source"]]
  language <- if (!is.null(source) && !grepl("[.]sas$", source, ignore.case = TRUE)) "r" else "sas"
  columns <- setdiff(names(rows)[vapply(rows, function(x) is.character(x) || is.factor(x), logical(1L))], "reason")
  for (column in columns) rows[[column]] <- .migration_mask_source(rows[[column]], language)
  if (!is.null(source) && grepl("[.][qR]md$", source, ignore.case = TRUE) && all(c("line", "text") %in% names(rows))) {
    code <- .migration_code_lines(evidence$source$text)
    prose <- vapply(seq_len(nrow(rows)), function(i) {
      first <- suppressWarnings(as.integer(rows$line[[i]]))
      if (is.na(first)) return(FALSE)
      span <- first + seq_len(max(1L, lengths(strsplit(rows$text[[i]], "\n", fixed = TRUE)))) - 1L
      any(span < 1L | span > length(code)) || !all(code[span])
    }, logical(1L))
    rows$text[prose] <- "[prose withheld]"
  }
  rows
}

.migration_redact_text <- function(text) {
  absolute <- "(?:[A-Za-z]:[/\\\\]|\\\\\\\\|/)"
  quoted <- paste0("(?s)([\"'])", absolute, ".*?\\1")
  text <- gsub(quoted, "\\1[absolute path]\\1", text, perl = TRUE)
  # Unquoted paths have no reliable whitespace delimiter. Redact through
  # their field's next statement delimiter, including any path components
  # containing spaces. This runs before fields are joined into report rows.
  unquoted <- paste0(
    "(?<![[:alnum:]_./*\\\\])(?!/\\*)", absolute,
    "[^[:space:]\"'<>;|)\\]}][^\\r\\n\"'<>;|)\\]}]*"
  )
  gsub(unquoted, "[absolute path]", text, perl = TRUE)
}

.migration_report <- function(evidence, result, template,
                              version = as.character(utils::packageVersion("hvtiRtemplates")),
                              converter = TRUE, runner = NULL) {
  .check_migration_result(result)
  log <- evidence$log[intersect(c("line", "severity", "category", "error_code", "observations", "variables", "path"),
                                names(evidence$log))]
  log$text <- rep("SAS log message content withheld; review the source locally.", nrow(evidence$log))
  section <- function(title, rows, redact = TRUE) {
    body <- if (!nrow(rows)) {
      "None recorded."
    } else {
      vapply(seq_len(nrow(rows)), function(i) {
        values <- as.character(rows[i, ])
        if (redact) values <- .migration_redact_text(values)
        paste0("- ", paste(paste0(names(rows), "=", values), collapse = "; "))
      }, character(1L))
    }
    c(paste0("## ", title), "", body, "")
  }
  c(
    "# Migration report", "",
    paste0("Template: hvtiRtemplates ", version, " / ", template), "",
    if (!is.null(runner)) c(paste0("Runner: ", runner, ", written beside the job and migrated with it."), "") else character(),
    if (!converter) c("**No converter: every choice is manual.** This template has no migration adapter yet; ",
                      "the job is the plain scaffold and the evidence below is for porting by hand.", "") else character(),
    section("Evidence (SHA-256)", evidence$files, redact = FALSE),
    if (!is.null(evidence$found)) {
      c(paste0("- Listing: ", evidence$found[["lst"]]), paste0("- Log: ", evidence$found[["log"]]), "")
    } else {
      character()
    },
    section("Translated", .migration_mask_rows(result$translated, evidence)),
    section("Unresolved", .migration_mask_rows(result$unresolved, evidence)),
    section("Ignored", .migration_mask_rows(result$ignored, evidence)),
    section("Log findings", log),
    section("Listing facts", .migration_mask_rows(evidence$lst, evidence)),
    "## Completion checklist", "",
    "- [ ] Resolve every EDIT: marker using the source evidence.",
    "- [ ] Review log errors and warnings before interpreting results.",
    "- [ ] Confirm the registered dataset and the job's analysis cohort.",
    "- [ ] Render the job and compare its outputs with the supplied references."
  )
}

.write_migration_pair <- function(job, report, out, report_path) {
  .write_migration_files(list(job, report), c(out, report_path), c("migration job", "migration report"))
}

# Every output of one migration is placed or none is: each is prepared in full
# first, and only a file this call placed is removed on a later failure.
.write_migration_files <- function(values, targets, labels) {
  if (anyDuplicated(targets)) stop("Migration outputs must have distinct paths.", call. = FALSE)
  if (any(vapply(targets, .migration_target_exists, logical(1L)))) {
    existing <- targets[vapply(targets, .migration_target_exists, logical(1L))]
    stop("Migration output already exists; refusing to overwrite: ",
         paste(vapply(existing, .canonical_path, character(1L)), collapse = ", "), call. = FALSE)
  }
  staged <- character()
  placed <- character()
  complete <- FALSE
  on.exit({
    unlink(staged)
    if (!complete) unlink(placed)
  }, add = TRUE)
  for (i in seq_along(targets)) {
    parent <- dirname(targets[[i]])
    if (!dir.exists(parent) && !suppressWarnings(dir.create(parent, recursive = TRUE))) {
      stop("Could not prepare ", labels[[i]], " directory.", call. = FALSE)
    }
    staged[[i]] <- tempfile(pattern = ".migration-", tmpdir = parent)
    tryCatch(
      suppressWarnings(writeLines(values[[i]], staged[[i]], useBytes = TRUE)),
      error = function(e) stop("Could not prepare ", labels[[i]], ": ", conditionMessage(e), call. = FALSE)
    )
  }
  refuse <- function(i) {
    stop("Could not place ", labels[[i]], "; refusing to overwrite an existing target: ", .canonical_path(targets[[i]]),
         call. = FALSE)
  }
  for (i in seq_along(targets)) {
    # Every file is complete before publication, and the refusal is checked
    # again immediately before each placement. A hard link creates a new
    # directory entry atomically and cannot replace another writer's file.
    if (.migration_target_exists(targets[[i]])) refuse(i)
    if (!.migration_link(staged[[i]], targets[[i]])) {
      # Some filesystems, SMB shares among them, refuse hard links. The
      # prepared file is then renamed into place after a fresh absence check.
      # Base R has no exclusive create, so a writer landing between that check
      # and the rename can still be replaced: a residual race, accepted.
      if (.migration_target_exists(targets[[i]])) refuse(i)
      if (!suppressWarnings(file.rename(staged[[i]], targets[[i]]))) {
        stop("Could not place ", labels[[i]], ": hard links are unsupported and the rename failed: ", .canonical_path(targets[[i]]),
             call. = FALSE)
      }
    }
    # Only a file this call placed is ever removed on a later failure.
    placed <- c(placed, targets[[i]])
  }
  complete <- TRUE
  invisible(targets)
}

# A seam for tests: base::file.link() cannot be mocked in place.
.migration_link <- function(from, to) {
  isTRUE(suppressWarnings(file.link(from, to)))
}
