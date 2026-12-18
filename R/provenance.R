.provenance_hook_files <- function() {
  c(
    pre = file.path(".hvtiR", "hooks", "hvti-provenance-pre-render.R"),
    post = file.path(".hvtiR", "hooks", "hvti-provenance-post-render.R")
  )
}

.provenance_hook_command <- function(which = c("pre", "post")) {
  which <- match.arg(which)
  .provenance_hook_files()[[which]]
}

.provenance_hooks <- function(value, name) {
  if (is.null(value)) return(character())
  if (is.character(value) && all(!is.na(value)) && all(nzchar(value))) return(value)
  if (is.list(value)) {
    ok <- vapply(value, function(x) is.character(x) && length(x) == 1L && !is.na(x) && nzchar(x), logical(1L))
    if (all(ok)) return(unlist(value, use.names = FALSE))
  }
  stop("_quarto.yml: project ", name, " must be a command or a list of commands.", call. = FALSE)
}

# The names Quarto reads a project's configuration from. Project discovery and the hooks' installer both read them
# here, so a study whose project file is _quarto.yaml is found and updated in place, not given a second file.
.quarto_config_names <- c("_quarto.yml", "_quarto.yaml")

# The project file in `dir`: the one there, or _quarto.yml, to be created, when there is neither. Both is an error:
# which one Quarto reads is not this package's to guess, and an update to one would leave the other as it was.
.quarto_config_path <- function(dir) {
  found <- file.path(dir, .quarto_config_names)
  found <- found[file.exists(found)]
  if (length(found) > 1L) {
    stop("The study has both ", found[[1L]], " and ", found[[2L]], ". Quarto reads one project file; merge them into ",
         "one and delete the other.", call. = FALSE)
  }
  if (length(found)) found else file.path(dir, .quarto_config_names[[1L]])
}

.read_quarto_config <- function(path) {
  if (!file.exists(path)) return(list())
  lines <- readLines(path, warn = FALSE)
  yaml_11_string <- "(y|yes|n|no|on|off)"
  mapping <- paste0("^([[:space:]]*[^#][^:]*:[[:space:]]*)", yaml_11_string, "([[:space:]]*(#.*)?)$")
  sequence <- paste0("^([[:space:]]*-[[:space:]]*)", yaml_11_string, "([[:space:]]*(#.*)?)$")
  lines <- sub(mapping, "\\1'\\2'\\3", lines, ignore.case = TRUE)
  lines <- sub(sequence, "\\1'\\2'\\3", lines, ignore.case = TRUE)
  tryCatch(
    yaml::yaml.load(paste(lines, collapse = "\n")),
    error = function(e) stop(basename(path), " could not be parsed: ", conditionMessage(e), call. = FALSE)
  )
}

.write_quarto_config <- function(config, path) {
  lines <- strsplit(yaml::as.yaml(config), "\n", fixed = TRUE)[[1L]]
  mapping_yes <- "^([[:space:]]*[^#][^:]*:[[:space:]]*)yes([[:space:]]*(#.*)?)$"
  mapping_no <- "^([[:space:]]*[^#][^:]*:[[:space:]]*)no([[:space:]]*(#.*)?)$"
  sequence_yes <- "^([[:space:]]*-[[:space:]]*)yes([[:space:]]*(#.*)?)$"
  sequence_no <- "^([[:space:]]*-[[:space:]]*)no([[:space:]]*(#.*)?)$"
  lines <- sub(mapping_yes, "\\1true\\2", lines)
  lines <- sub(mapping_no, "\\1false\\2", lines)
  lines <- sub(sequence_yes, "\\1true\\2", lines)
  lines <- sub(sequence_no, "\\1false\\2", lines)
  writeLines(lines, path)
}

.yaml_command <- function(command) {
  as.character(jsonlite::toJSON(command, auto_unbox = TRUE))
}

.project_bounds <- function(lines) {
  start <- grep("^project[[:space:]]*:", lines)
  if (length(start) != 1L) return(NULL)
  following <- if (start < length(lines)) seq.int(start + 1L, length(lines)) else integer()
  end <- following[grepl("^[^[:space:]#][^:]*[[:space:]]*:", lines[following])][1L]
  if (is.na(end)) end <- length(lines) + 1L
  c(start = start, end = end)
}

.project_hook_lines <- function(lines, name, commands) {
  bounds <- .project_bounds(lines)
  start <- bounds[["start"]]
  end <- bounds[["end"]]
  body <- if (end > start + 1L) seq.int(start + 1L, end - 1L) else integer()
  content <- body[nzchar(trimws(lines[body])) & !grepl("^[[:space:]]*#", lines[body])]
  indent <- if (length(content)) min(nchar(sub("^([[:space:]]*).*", "\\1", lines[content]))) else 2L
  key_pattern <- paste0("^[[:space:]]{", indent, "}", name, "[[:space:]]*:")
  key <- body[grepl(key_pattern, lines[body])]
  if (length(key) > 1L) stop("_quarto.yml contains more than one project ", name, " key.", call. = FALSE)
  if (length(key)) {
    later <- if (key < length(lines)) seq.int(key + 1L, length(lines)) else integer()
    next_key <- later[
      nzchar(trimws(lines[later])) &
        !grepl("^[[:space:]]*#", lines[later]) &
        !grepl("^[[:space:]]*-", lines[later]) &
        nchar(sub("^([[:space:]]*).*", "\\1", lines[later])) <= indent
    ][1L]
    if (is.na(next_key)) next_key <- length(lines) + 1L
    lines <- lines[-seq.int(key, next_key - 1L)]
    bounds <- .project_bounds(lines)
    end <- bounds[["end"]]
  }
  block <- c(
    paste0(strrep(" ", indent), name, ":"),
    paste0(strrep(" ", indent + 2L), "- ", vapply(commands, .yaml_command, character(1L)))
  )
  append(lines, block, after = end - 1L)
}

.copy_provenance_file <- function(from, to, overwrite = FALSE) {
  file.copy(from, to, overwrite = overwrite)
}

.rename_provenance_file <- function(from, to) {
  suppressWarnings(file.rename(from, to))
}

.provenance_file_state <- function(path) {
  if (!file.exists(path)) return(list(exists = FALSE))
  info <- file.info(path)
  list(
    exists = TRUE,
    contents = readBin(path, "raw", n = info$size),
    mode = info$mode
  )
}

.backup_provenance_file <- function(path, state) {
  if (!state$exists) return(NA_character_)
  backup <- tempfile(pattern = paste0(".", basename(path), "-backup-"), tmpdir = dirname(path))
  keep <- FALSE
  on.exit(if (!keep && file.exists(backup)) unlink(backup), add = TRUE)
  if (!.copy_provenance_file(path, backup, overwrite = FALSE)) {
    stop("Could not preserve the pre-install file '", path, "'.", call. = FALSE)
  }
  Sys.chmod(backup, mode = state$mode)
  if (!identical(.provenance_file_state(backup), state)) {
    stop("The recovery backup for '", path, "' did not match the original file.", call. = FALSE)
  }
  keep <- TRUE
  backup
}

.restore_provenance_file <- function(path, state, backup = NA_character_) {
  if (!state$exists) {
    if (file.exists(path) && unlink(path) != 0L) {
      stop("Could not remove the newly installed file.", call. = FALSE)
    }
    return(invisible(NULL))
  }
  if (is.na(backup) || !file.exists(backup)) {
    stop("The recovery backup is missing.", call. = FALSE)
  }
  staging <- tempfile(pattern = paste0(".", basename(path), "-restore-"), tmpdir = dirname(path))
  on.exit(if (file.exists(staging)) unlink(staging), add = TRUE)
  if (!.copy_provenance_file(backup, staging, overwrite = FALSE)) {
    stop("Could not stage the recovery backup.", call. = FALSE)
  }
  Sys.chmod(staging, mode = state$mode)
  if (!.provenance_file_unchanged(staging, state)) {
    stop("The staged recovery file did not match the original.", call. = FALSE)
  }
  if (.rename_provenance_file(staging, path)) {
    if (!.provenance_file_unchanged(path, state)) {
      stop("The atomically restored file did not match the original.", call. = FALSE)
    }
    unlink(backup)
    return(invisible(NULL))
  }
  stop("Could not atomically restore the recovery backup.", call. = FALSE)
}

.provenance_file_unchanged <- function(path, state) {
  identical(.provenance_file_state(path), state)
}

.install_provenance_hooks <- function(root) {
  root <- normalizePath(root, winslash = "/", mustWork = TRUE)
  config_path <- .quarto_config_path(root)
  config_name <- basename(config_path)
  config <- .read_quarto_config(config_path)
  if (is.null(config)) config <- list()
  if (!is.list(config) || (length(config) && is.null(names(config)))) {
    stop(config_name, " must contain a named mapping.", call. = FALSE)
  }

  project <- config$project
  if (is.null(project)) {
    project <- list()
  } else if (is.character(project) && length(project) == 1L && !is.na(project)) {
    project <- list(type = project)
  } else if (!is.list(project) || is.null(names(project))) {
    stop(config_name, ": `project` must be a mapping or a scalar project type.", call. = FALSE)
  }

  installed <- list()
  for (which in c("pre", "post")) {
    name <- paste0(which, "-render")
    commands <- .provenance_hooks(project[[name]], name)
    command <- .provenance_hook_command(which)
    project[[name]] <- c(commands[commands != command], command)
    installed[[name]] <- project[[name]]
  }

  temporary <- tempfile(pattern = "_quarto-", tmpdir = root, fileext = ".yml")
  on.exit(if (file.exists(temporary)) unlink(temporary), add = TRUE)
  lines <- if (file.exists(config_path)) readLines(config_path, warn = FALSE) else character()
  bounds <- .project_bounds(lines)
  if (is.null(bounds)) {
    lines <- c(lines, if (length(lines) && nzchar(utils::tail(lines, 1L))) "", "project:")
  } else {
    project_line <- lines[bounds[["start"]]]
    inline <- sub("^project[[:space:]]*:[[:space:]]*", "", project_line)
    inline_value <- trimws(sub("[[:space:]]+#.*$", "", inline))
    if (nzchar(inline_value) && !startsWith(inline_value, "#")) {
      if (!is.character(config$project) || length(config$project) != 1L) {
        stop(config_name, ": inline project mappings cannot be updated safely; use a project block.", call. = FALSE)
      }
      lines[bounds[["start"]]] <- "project:"
      lines <- append(lines, paste0("  type: ", inline), after = bounds[["start"]])
    }
  }
  for (name in names(installed)) lines <- .project_hook_lines(lines, name, installed[[name]])
  writeLines(lines, temporary)
  .read_quarto_config(temporary)

  hook_files <- .provenance_hook_files()
  hook_sources <- file.path(system.file("hooks", package = "hvtiRtemplates"), basename(hook_files))
  missing_source <- !nzchar(hook_sources) | !file.exists(hook_sources)
  if (any(missing_source)) {
    stop("Installing the provenance hooks: the installed hook is missing: ",
         basename(hook_files[missing_source][[1L]]), ".", call. = FALSE)
  }
  hook_dir <- file.path(root, dirname(hook_files[[1L]]))
  hook_dir_existed <- dir.exists(hook_dir)
  targets <- c(config_path, file.path(root, hook_files))
  states <- lapply(targets, .provenance_file_state)
  backups <- rep(NA_character_, length(targets))
  mutation_started <- FALSE
  ok <- FALSE
  on.exit({
    if (ok || !mutation_started) {
      existing_backups <- backups[!is.na(backups) & file.exists(backups)]
      if (length(existing_backups)) unlink(existing_backups)
    } else {
      failures <- character()
      preserve <- rep(FALSE, length(targets))
      for (i in rev(seq_along(targets))) {
        tryCatch(
          {
            if (.provenance_file_unchanged(targets[[i]], states[[i]])) {
              if (!is.na(backups[[i]]) && file.exists(backups[[i]])) unlink(backups[[i]])
            } else {
              .restore_provenance_file(targets[[i]], states[[i]], backups[[i]])
            }
          },
          error = function(error) {
            recovery <- if (!is.na(backups[[i]]) && file.exists(backups[[i]])) {
              preserve[[i]] <<- TRUE
              paste0(" Original bytes remain at '", backups[[i]], "'.")
            } else {
              " No recovery backup is available."
            }
            failures <<- c(failures, paste0(targets[[i]], ": ", conditionMessage(error), recovery))
          }
        )
      }
      disposable <- backups[!preserve & !is.na(backups) & file.exists(backups)]
      if (length(disposable)) unlink(disposable)
      if (length(failures)) {
        warning("Provenance hook rollback could not restore: ", paste(failures, collapse = "; "), call. = FALSE)
      }
      if (!hook_dir_existed && dir.exists(hook_dir) && !length(list.files(hook_dir, all.files = TRUE, no.. = TRUE))) {
        unlink(hook_dir)
      }
    }
  }, add = TRUE)
  for (i in seq_along(targets)) {
    backups[[i]] <- .backup_provenance_file(targets[[i]], states[[i]])
  }
  mutation_started <- TRUE
  if (!dir.exists(hook_dir)) dir.create(hook_dir, recursive = TRUE)
  for (i in seq_along(hook_files)) {
    if (!.copy_provenance_file(hook_sources[[i]], file.path(root, hook_files[[i]]), overwrite = TRUE)) {
      stop("Installing the provenance hooks: could not install ", hook_files[[i]], ".", call. = FALSE)
    }
  }

  if (!.copy_provenance_file(temporary, config_path, overwrite = TRUE)) {
    stop("Installing the provenance hooks: could not update ", config_name, ".", call. = FALSE)
  }
  ok <- TRUE
  invisible(config_path)
}

.assert_provenance_hooks <- function(root) {
  path <- .quarto_config_path(root)
  config <- .read_quarto_config(path)
  project <- config$project
  if (!is.list(project)) {
    stop("Provenance hooks are not configured. Run add_job() in this study.", call. = FALSE)
  }
  for (which in c("pre", "post")) {
    name <- paste0(which, "-render")
    commands <- .provenance_hooks(project[[name]], name)
    command <- .provenance_hook_command(which)
    if (!length(commands) || !identical(utils::tail(commands, 1L), command)) {
      stop("Provenance ", name, " hook is missing or is not last. Run add_job() again.", call. = FALSE)
    }
  }
  missing <- .provenance_hook_files()[!file.exists(file.path(root, .provenance_hook_files()))]
  if (length(missing)) {
    stop("Provenance hook file is missing: ", missing[[1L]], ". Run add_job() again.", call. = FALSE)
  }
  invisible(TRUE)
}

# A job that records provenance: the pre-render hook registers it, and a check
# before the render requires the hooks for it. Other documents render as before.
.provenance_managed <- function(path) {
  any(grepl("hvtiRtemplates:::.embed_provenance(", readLines(path, warn = FALSE), fixed = TRUE))
}

# What .embed_provenance() needs of the study at the end of a render, and what
# .provenance_hooks_problem() checks before one starts, in one place so the two
# cannot drift: Quarto renders the job as part of the study root's project, and
# that project's _quarto.yml runs the provenance hooks.
.assert_provenance_project <- function(root, project) {
  if (is.na(project) || !identical(normalizePath(project, winslash = "/", mustWork = TRUE), root)) {
    stop("This managed job must be rendered through its configured Quarto study project. Run add_job() to install the hooks.",
         call. = FALSE)
  }
  .assert_provenance_hooks(root)
}

# The project Quarto will render `path` in: the nearest folder at or above the
# job's own that holds _quarto.yml or _quarto.yaml, as Quarto looks for it.
# NA when there is none, as QUARTO_PROJECT_DIR is unset for such a render.
.quarto_project_dir <- function(path) {
  dir <- normalizePath(dirname(path), winslash = "/", mustWork = TRUE)
  repeat {
    if (any(file.exists(file.path(dir, .quarto_config_names)))) return(dir)
    parent <- dirname(dir)
    if (identical(parent, dir)) return(NA_character_)
    dir <- parent
  }
}

# Before a render: NULL when the job records no provenance or the study has the
# hooks it needs, else the reason and the fix. Without this, a long job in a study
# with no root _quarto.yml (one that predates the templates) fails only once its
# last chunk reaches .embed_provenance().
.provenance_hooks_problem <- function(path) {
  if (!.provenance_managed(path)) return(NULL)
  root <- normalizePath(.find_study_root(dirname(path)), winslash = "/", mustWork = TRUE)
  project <- .quarto_project_dir(path)
  reason <- tryCatch({
    .assert_provenance_project(root, project)
    NULL
  }, error = conditionMessage)
  if (is.null(reason)) return(NULL)
  message <- paste0(basename(path), " records its provenance, which needs the study's Quarto provenance hooks: ", reason)
  # A project file nearer the job makes its folder the project, and hooks at the root would not change that.
  # Name the file found, _quarto.yml or _quarto.yaml, so the advice points at one that exists.
  if (!is.na(project) && !identical(project, root)) {
    found <- file.path(project, .quarto_config_names)
    found <- found[file.exists(found)]
    return(list(message = message, fix = paste0(
      "Move ", paste(found, collapse = " and "), " aside: ", if (length(found) > 1L) "they make" else "it makes",
      " that folder its own Quarto project, so the render never reaches the study root's hooks."
    )))
  }
  created <- !any(file.exists(file.path(root, .quarto_config_names)))
  list(
    message = message,
    fix = paste0(
      "hvtiRtemplates::install_provenance_hooks(", deparse(root), ")",
      if (created) {
        paste0("\nThis creates _quarto.yml at the study root, which makes the study one Quarto project and can ",
               "change how its other documents render. Once this job has rendered, delete that _quarto.yml to ",
               "restore the study's own rendering.")
      }
    )
  )
}

# Stops a render that would fail at its end for want of the hooks, before it starts.
.require_provenance_hooks <- function(path, fn) {
  problem <- .provenance_hooks_problem(path)
  if (is.null(problem)) return(invisible(NULL))
  .abort(fn, "(): stopped before rendering. ", problem$message, "\nInstall the hooks, then render again:\n  ",
         problem$fix, class = "provenance_hooks_missing")
}

.provenance_source <- function(input, root) {
  if (!is.character(input) || length(input) != 1L || is.na(input) || !nzchar(input)) {
    stop("Cannot resolve the canonical render input without one path.", call. = FALSE)
  }
  root <- normalizePath(root, winslash = "/", mustWork = TRUE)
  input_path <- if (grepl("^(/|[A-Za-z]:[/\\\\])", input)) input else file.path(getwd(), input)
  input_path <- normalizePath(input_path, winslash = "/", mustWork = FALSE)
  extension <- tolower(tools::file_ext(input_path))
  if (identical(extension, "qmd") && file.exists(input_path)) {
    candidates <- input_path
  } else if (identical(extension, "rmarkdown")) {
    stem <- paste0(tools::file_path_sans_ext(basename(input_path)), ".qmd")
    adjacent <- file.path(dirname(input_path), stem)
    recursive <- list.files(root, pattern = paste0("^", .regex_escape(stem), "$"), recursive = TRUE, full.names = TRUE)
    candidates <- unique(c(adjacent[file.exists(adjacent)], recursive))
  } else {
    candidates <- character()
  }
  candidates <- unique(normalizePath(candidates, winslash = "/", mustWork = TRUE))
  if (!length(candidates)) {
    stop("Cannot resolve a canonical authored .qmd input from '", input, "'.", call. = FALSE)
  }
  if (length(candidates) != 1L) {
    stop("The render input '", input, "' is ambiguous across ", length(candidates), " authored .qmd files.", call. = FALSE)
  }
  prefix <- paste0(root, "/")
  if (!startsWith(candidates, prefix)) {
    stop("The canonical render input is outside the study root: ", candidates, ".", call. = FALSE)
  }
  substring(candidates, nchar(prefix) + 1L)
}

.regex_escape <- function(x) {
  gsub("([][{}()+*^$|\\\\.?])", "\\\\\\1", x)
}

.provenance_normalize_path <- function(path) {
  file.path(normalizePath(dirname(path), winslash = "/", mustWork = TRUE), basename(path))
}

.provenance_state_path <- function(root) {
  file.path(root, ".hvtiR", "provenance-render.json")
}

.provenance_prior_state_path <- function(path) {
  paste0(path, ".previous")
}

.write_json_atomic <- function(value, path) {
  if (!dir.exists(dirname(path))) dir.create(dirname(path), recursive = TRUE)
  temporary <- tempfile(pattern = paste0(".", basename(path), "-"), tmpdir = dirname(path), fileext = ".tmp")
  on.exit(if (file.exists(temporary)) unlink(temporary), add = TRUE)
  jsonlite::write_json(value, temporary, auto_unbox = TRUE, null = "null", pretty = TRUE)
  previous <- .provenance_prior_state_path(path)
  if (!file.exists(path)) {
    if (!.rename_provenance_file(temporary, path)) {
      stop("Could not publish render provenance state: ", path, ".", call. = FALSE)
    }
    return(invisible(path))
  }
  if (.rename_provenance_file(temporary, path)) {
    if (file.exists(previous)) unlink(previous)
    return(invisible(path))
  }
  if (file.exists(previous) && unlink(previous) != 0L) {
    stop("Could not clear the prior render provenance state fallback: ", previous, ".", call. = FALSE)
  }
  if (!.rename_provenance_file(path, previous)) {
    stop("Could not preserve the prior render provenance state: ", path, ".", call. = FALSE)
  }
  if (!.rename_provenance_file(temporary, path)) {
    .rename_provenance_file(previous, path)
    stop("Could not write render provenance state: ", path, ".", call. = FALSE)
  }
  if (file.exists(previous)) unlink(previous)
  invisible(path)
}

.read_provenance_state <- function(root) {
  path <- .provenance_state_path(root)
  previous <- .provenance_prior_state_path(path)
  if (!file.exists(path) && file.exists(previous) && !.rename_provenance_file(previous, path)) {
    path <- previous
  }
  if (!file.exists(path)) {
    stop("The provenance pre-render hook did not create render state. Run add_job() to install the study hooks.", call. = FALSE)
  }
  tryCatch(
    jsonlite::read_json(path, simplifyVector = FALSE),
    error = function(e) stop("The provenance render state is malformed: ", conditionMessage(e), call. = FALSE)
  )
}

.unlink_provenance_state <- function(path) {
  unlink(path)
}

.remove_provenance_state <- function(root) {
  path <- .provenance_state_path(root)
  paths <- c(.provenance_prior_state_path(path), path)
  for (candidate in paths[file.exists(paths)]) {
    if (.unlink_provenance_state(candidate) != 0L) return(candidate)
  }
  character()
}

.provenance_sidecar_backups <- function(state) {
  backups <- state$sidecar_backups
  if (!is.list(backups)) {
    stop("The provenance render state has malformed sidecar backups.", call. = FALSE)
  }
  valid <- vapply(backups, function(backup) {
    is.list(backup) &&
      is.character(backup$path) && length(backup$path) == 1L && !is.na(backup$path) && nzchar(backup$path) &&
      is.character(backup$backup) && length(backup$backup) == 1L && !is.na(backup$backup) && nzchar(backup$backup)
  }, logical(1L))
  if (!all(valid)) {
    stop("The provenance render state has malformed sidecar backups.", call. = FALSE)
  }
  backups
}

.provenance_render_progress <- function(state) {
  replacements <- state$replacement_started
  committed <- state$committed
  valid_replacements <- is.list(replacements) && all(vapply(replacements, function(path) {
    is.character(path) && length(path) == 1L && !is.na(path) && nzchar(path)
  }, logical(1L)))
  if (!valid_replacements || !is.logical(committed) || length(committed) != 1L || is.na(committed)) {
    stop("The provenance render state has malformed publication progress.", call. = FALSE)
  }
  list(replacements = unlist(replacements, use.names = FALSE), committed = committed)
}

.provenance_pair_matches <- function(record) {
  prior <- tryCatch(
    jsonlite::read_json(record$backup, simplifyVector = FALSE),
    error = function(error) stop("Cannot read the recovery backup: ", conditionMessage(error), call. = FALSE)
  )
  output <- prior$output
  valid <- is.list(output) &&
    is.character(output$file) && length(output$file) == 1L && !is.na(output$file) && nzchar(output$file) &&
    identical(basename(output$file), output$file) &&
    is.character(output$sha256) && length(output$sha256) == 1L && !is.na(output$sha256) && nzchar(output$sha256)
  if (!valid) stop("The recovery backup has malformed output identity.", call. = FALSE)
  path <- file.path(dirname(record$path), output$file)
  file.exists(path) && !dir.exists(path) && identical(digest::digest(path, algo = "sha256", file = TRUE), output$sha256)
}

.cleanup_provenance_backups <- function(backups) {
  failures <- character()
  paths <- unique(vapply(backups, `[[`, character(1L), "backup"))
  for (path in paths[file.exists(paths)]) {
    if (unlink(path) != 0L) failures <- c(failures, paste0(path, ": could not remove the recovery backup."))
  }
  failures
}

.restore_provenance_sidecars <- function(backups, remove = character()) {
  failures <- character()
  withheld <- character()
  cleanup <- character()
  backed_up <- vapply(backups, `[[`, character(1L), "path")
  for (record in backups) {
    tryCatch(
      {
        state <- .provenance_file_state(record$backup)
        if (!state$exists && !record$path %in% remove) {
          # The render never began replacing this sidecar, so the sidecar still
          # holds the prior bytes the backup would have restored. Keep it only if
          # it still describes the current output, as with a backup in hand.
          missing <- paste0(
            record$path, ": its recovery backup '", record$backup, "' is missing, and this render never ",
            "replaced the sidecar. "
          )
          if (!file.exists(record$path)) {
            withheld <- c(withheld, paste0(missing, "No prior sidecar remains."))
          } else if (.provenance_pair_matches(list(path = record$path, backup = record$path))) {
            withheld <- c(withheld, paste0(missing, "The sidecar was left as it is."))
          } else {
            if (unlink(record$path) != 0L) {
              stop("Could not withhold the sidecar whose output changed.", call. = FALSE)
            }
            withheld <- c(
              withheld,
              paste0(missing, "Its recorded output hash does not match the current output, so it was withheld.")
            )
          }
          next
        }
        if (!state$exists) stop("The recovery backup is missing.", call. = FALSE)
        matches <- .provenance_pair_matches(record)
        if (!matches) {
          if (file.exists(record$path) && unlink(record$path) != 0L) {
            stop("Could not withhold the sidecar whose output changed.", call. = FALSE)
          }
          withheld <- c(
            withheld,
            paste0(
              record$path, ": its recorded output hash does not match the current output. ",
              "The sidecar was withheld; recovery bytes remain at '", record$backup, "'."
            )
          )
          next
        }
        if (!.provenance_file_unchanged(record$path, state)) {
          working <- .backup_provenance_file(record$backup, state)
          tryCatch(
            .restore_provenance_file(record$path, state, working),
            finally = if (file.exists(working)) unlink(working)
          )
        }
        cleanup <- c(cleanup, record$backup)
      },
      error = function(error) {
        failures <<- c(
          failures,
          paste0(
            record$path, ": ", conditionMessage(error),
            if (file.exists(record$backup)) paste0(" Original bytes remain at '", record$backup, "'.")
          )
        )
      }
    )
  }
  for (path in setdiff(unique(remove), backed_up)) {
    if (file.exists(path) && unlink(path) != 0L) {
      failures <- c(failures, paste0(path, ": could not remove the unpublished sidecar."))
    }
  }
  list(failures = failures, withheld = withheld, cleanup = cleanup)
}

.recover_abandoned_render <- function(root) {
  state_path <- .provenance_state_path(root)
  previous <- .provenance_prior_state_path(state_path)
  if (!file.exists(state_path) && !file.exists(previous)) return(invisible(NULL))
  state <- .read_provenance_state(root)
  backups <- .provenance_sidecar_backups(state)
  progress <- .provenance_render_progress(state)
  if (progress$committed) {
    failures <- character()
    withheld <- character()
    cleanup <- vapply(backups, `[[`, character(1L), "backup")
  } else {
    rollback <- .restore_provenance_sidecars(backups, progress$replacements)
    failures <- rollback$failures
    withheld <- rollback$withheld
    cleanup <- rollback$cleanup
  }
  if (length(failures)) {
    stop("Could not recover the prior provenance render: ", paste(failures, collapse = "; "), call. = FALSE)
  }
  state_failures <- .remove_provenance_state(root)
  if (length(state_failures)) {
    stop("Could not remove the recovered provenance render state: ",
         paste(state_failures, collapse = "; "), ".", call. = FALSE)
  }
  cleanup_failures <- .cleanup_provenance_backups(
    lapply(unique(cleanup), function(path) list(backup = path))
  )
  if (length(cleanup_failures)) {
    warning("Recovered provenance but could not remove recovery backups: ",
            paste(cleanup_failures, collapse = "; "), call. = FALSE)
  }
  if (length(withheld)) {
    warning("Recovered the prior provenance render with withheld sidecars: ",
            paste(withheld, collapse = "; "), call. = FALSE)
  }
  invisible(NULL)
}

.quarto_project_files <- function(name, root) {
  file_name <- sub("^QUARTO_PROJECT_", "QUARTO_USE_FILE_FOR_PROJECT_", name)
  list_path <- Sys.getenv(file_name, unset = NA_character_)
  if (!is.na(list_path) && nzchar(list_path)) {
    value <- paste(readLines(list_path, warn = FALSE), collapse = "\n")
  } else {
    value <- Sys.getenv(name, unset = NA_character_)
  }
  if (is.na(value) || !nzchar(value)) {
    stop(name, " is not set by Quarto.", call. = FALSE)
  }
  files <- strsplit(value, "\n", fixed = TRUE)[[1L]]
  files <- files[nzchar(files)]
  vapply(files, function(path) {
    if (grepl("^(/|[A-Za-z]:[/\\\\])", path)) path else file.path(root, path)
  }, character(1L), USE.NAMES = FALSE)
}

.provenance_read <- function(dataset, cfg, reader, role = "analysis") {
  if (!is.function(reader)) stop(".provenance_read(): `reader` must be a function.", call. = FALSE)
  before <- hvtiRutilities::provenance_data(dataset = dataset, cfg = cfg, role = role)
  value <- reader()
  after <- hvtiRutilities::provenance_data(dataset = dataset, cfg = cfg, role = role)
  if (!identical(before[c("bytes", "sha256")], after[c("bytes", "sha256")])) {
    stop("The registered dataset changed while it was read; discard this render and read it again.", call. = FALSE)
  }
  list(value = value, record = before)
}

.provenance_file_read <- function(dataset, path, cfg, reader, role = "analysis") {
  if (!is.function(reader)) stop(".provenance_file_read(): `reader` must be a function.", call. = FALSE)
  snapshot <- function() {
    c(list(dataset = dataset), hvtiRutilities::provenance_artifact(path = path, role = role, cfg = cfg))
  }
  before <- snapshot()
  value <- reader()
  after <- snapshot()
  if (!identical(before[c("bytes", "sha256")], after[c("bytes", "sha256")])) {
    stop("The data file changed while it was read; discard this render and read it again.", call. = FALSE)
  }
  list(value = value, record = before)
}

.handoff_lineage <- function(data, artifacts = list(), analysis = NULL,
                             cohort = NULL, selection = NULL) {
  if (!is.list(data)) stop("Handoff lineage data must be a list of provenance records.", call. = FALSE)
  if (!is.list(artifacts)) stop("Handoff lineage artifacts must be a list of provenance records.", call. = FALSE)
  out <- list(data = data, artifacts = artifacts, analysis = analysis, cohort = cohort)
  if (!is.null(selection)) out$selection <- selection
  # When the job that saves this bundle began its render, from the run record
  # .job_setup() started: the one place a downstream report can read it from,
  # since a file's modification time changes on a copy or a touch. A bundle
  # saved outside a render, or before this field existed, has none.
  if (!is.null(.run_state$rendered_at)) out$rendered_at <- .run_state$rendered_at
  out
}

.attach_handoff_lineage <- function(object, data, artifacts = list(),
                                    analysis = NULL, cohort = NULL, selection = NULL) {
  attr(object, "hvti_provenance") <- .handoff_lineage(data, artifacts, analysis, cohort, selection)
  object
}

# The shapes .handoff_lineage() writes (with or without a selection and a render time), compared exactly, so a repeated
# or reordered field is not taken for a complete lineage.
.complete_lineage_shape <- function(lineage) {
  required <- c("data", "artifacts", "analysis", "cohort")
  shapes <- list(required, c(required, "selection"), c(required, "rendered_at"), c(required, "selection", "rendered_at"))
  is.list(lineage) && any(vapply(shapes, identical, logical(1L), names(lineage))) &&
    is.list(lineage$data) && is.list(lineage$artifacts)
}

.validate_handoff_lineage <- function(object, path, rebuild) {
  lineage <- attr(object, "hvti_provenance", exact = TRUE)
  if (!.complete_lineage_shape(lineage)) {
    stop(
      "The package handoff '", path, "' has no complete hvti_provenance lineage. ",
      "Rebuild it by rendering ", rebuild, " with the current template.",
      call. = FALSE
    )
  }
  if (!length(lineage$data)) {
    stop(
      "The package handoff '", path, "' has no source data lineage. ",
      "Rebuild it by rendering ", rebuild, " with the current template.",
      call. = FALSE
    )
  }
  lineage
}

# A hand-off whose rows came from the working file is a draft's result. A final render must
# not carry it one job removed, so it stops and names the way out: register, then rerender
# upstream. A lineage written before records carried `working` reads as registered (design
# 2026-10-23, section 7.2).
.check_handoff_working <- function(lineage, path, rebuild) {
  working <- Filter(function(r) isTRUE(r$working), lineage$data)
  if (!length(working)) return(invisible(lineage))
  file <- if (is.character(working[[1L]]$path)) basename(working[[1L]]$path) else "build"
  if (.strict_render()) {
    # A DATASET read by file name was never registered, so update_manifest(),
    # which registers a rebuilt version, cannot help it; register_data() does,
    # under a name no registered dataset already holds.
    dataset <- working[[1L]]$dataset %||% ""
    how <- if (.is_dataset_file(dataset)) {
      cfg <- tryCatch(hvtiRutilities::study_config(), error = function(e) NULL)
      name <- .register_name(dataset, cfg)
      paste0("Register it with ", .register_call(dataset, name), ", set DATASET <- \"", name, "\", render ")
    } else {
      "Register the build with hvtiRutilities::update_manifest(), render "
    }
    stop(basename(path), " was saved from the working ", file, ", not a registered version. ", how, rebuild,
         " again, then render this one.", call. = FALSE)
  }
  .run_mark_draft(paste0("it read ", basename(path), ", which was saved from the unregistered ", file))
  invisible(lineage)
}

.read_handoff <- function(path, role, cfg, rebuild) {
  before <- hvtiRutilities::provenance_artifact(path, role = role, cfg = cfg)
  value <- readRDS(path)
  after <- hvtiRutilities::provenance_artifact(path, role = role, cfg = cfg)
  if (!identical(before[c("bytes", "sha256")], after[c("bytes", "sha256")])) {
    stop("The artifact changed while it was read; discard this render and read it again.", call. = FALSE)
  }
  lineage <- .validate_handoff_lineage(value, path, rebuild)
  .check_handoff_working(lineage, path, rebuild)
  .note_handoff(before, lineage)
  list(value = value, record = before, lineage = lineage)
}

# A bag or chunk comes from a bootstrap runner, which attaches its lineage and
# the selection it read. A bag without that lineage has no other way in.
.read_bootstrap_artifact <- function(path, role, cfg) {
  before <- hvtiRutilities::provenance_artifact(path, role = role, cfg = cfg)
  value <- readRDS(path)
  after <- hvtiRutilities::provenance_artifact(path, role = role, cfg = cfg)
  if (!identical(before[c("bytes", "sha256")], after[c("bytes", "sha256")])) {
    stop("The bootstrap artifact changed while it was read; discard this render and read it again.", call. = FALSE)
  }
  if (is.null(attr(value, "hvti_provenance", exact = TRUE))) {
    stop("The bootstrap artifact '", path, "' has no carried lineage. Rerun its bootstrap runner, which attaches it.",
         call. = FALSE)
  }
  lineage <- .validate_handoff_lineage(value, path, "the bootstrap runner")
  .check_handoff_working(lineage, path, "the bootstrap runner")
  .note_handoff(before, lineage)
  list(value = value, record = before, lineage = lineage)
}

.combine_handoff_lineage <- function(lineages = list(), data = list(),
                                     artifacts = list(), analysis = NULL,
                                     cohort = NULL) {
  carried_data <- unlist(lapply(lineages, `[[`, "data"), recursive = FALSE)
  carried_artifacts <- unlist(lapply(lineages, `[[`, "artifacts"), recursive = FALSE)
  common <- function(field) {
    values <- lapply(lineages, `[[`, field)
    values <- values[!vapply(values, is.null, logical(1L))]
    if (!length(values)) return(NULL)
    if (!all(vapply(values[-1L], identical, logical(1L), values[[1L]]))) {
      stop("Input handoffs disagree on their ", field, " lineage.", call. = FALSE)
    }
    values[[1L]]
  }
  if (is.null(analysis)) analysis <- common("analysis")
  if (is.null(cohort)) cohort <- common("cohort")
  # Kept only when every input carries the same selection: an input without
  # one predates the contract, and its rows are unknown.
  selection_values <- lapply(lineages, `[[`, "selection")
  selection <- if (length(selection_values) && !any(vapply(selection_values, is.null, logical(1L))) &&
                     all(vapply(selection_values[-1L], identical, logical(1L), selection_values[[1L]]))) {
    selection_values[[1L]]
  } else {
    NULL
  }
  .handoff_lineage(
    data = c(carried_data, data),
    artifacts = c(carried_artifacts, artifacts),
    analysis = analysis,
    cohort = cohort,
    selection = selection
  )
}

.provenance_source_frozen <- function(source, root) {
  # Quarto can only reuse execution results it has stored under _freeze/, so a
  # source without an entry there is not frozen, whatever the configuration
  # says. Deciding that without Quarto keeps the common, unfrozen render free
  # of both the quarto R package and a CLI lookup that fails inside a hook
  # when Quarto is not on PATH, as with the copy bundled in RStudio.
  if (!dir.exists(file.path(root, "_freeze", tools::file_path_sans_ext(source)))) return(FALSE)
  if (!requireNamespace("quarto", quietly = TRUE)) {
    stop("The quarto R package is required to resolve frozen execution metadata.", call. = FALSE)
  }
  bin <- Sys.getenv("QUARTO_BIN_PATH", unset = "")
  if (!nzchar(Sys.getenv("QUARTO_PATH", unset = "")) && nzchar(bin)) {
    binary <- file.path(bin, if (.Platform$OS.type == "windows") "quarto.exe" else "quarto")
    if (file.exists(binary)) {
      Sys.setenv(QUARTO_PATH = binary)
      on.exit(Sys.unsetenv("QUARTO_PATH"), add = TRUE)
    }
  }
  profile <- Sys.getenv("QUARTO_PROFILE", unset = NA_character_)
  metadata <- quarto::quarto_inspect(
    file.path(root, source),
    profile = if (is.na(profile) || !nzchar(profile)) NULL else strsplit(profile, ",", fixed = TRUE)[[1L]],
    quiet = TRUE
  )
  any(vapply(metadata$formats, function(format) {
    isTRUE(format$execute$freeze) || identical(format$execute$freeze, "auto")
  }, logical(1L)))
}

.provenance_html <- function(payload) {
  json <- jsonlite::toJSON(payload, auto_unbox = TRUE, null = "null", digits = NA)
  json <- gsub("&", paste0("\\", "u0026"), json, fixed = TRUE)
  json <- gsub("<", paste0("\\", "u003c"), json, fixed = TRUE)
  json <- gsub(">", paste0("\\", "u003e"), json, fixed = TRUE)
  paste0(
    "<!-- hvti-provenance-managed -->\n",
    '<script type="application/json" id="hvti-provenance">', json, "</script>"
  )
}

.extract_provenance <- function(html, managed = grepl("<!-- hvti-provenance-managed -->", html, fixed = TRUE)) {
  opener <- '<script type="application/json" id="hvti-provenance">'
  starts <- gregexpr(opener, html, fixed = TRUE)[[1L]]
  if (length(starts) == 1L && starts[[1L]] == -1L) {
    if (managed) stop("Managed HTML is missing its provenance payload.", call. = FALSE)
    return(NULL)
  }
  if (length(starts) != 1L) stop("Managed HTML must contain exactly one provenance payload.", call. = FALSE)
  start <- starts[[1L]] + nchar(opener)
  # An explicit `last`: before R 4.6, substring() defaulted to last = 1000000L, and a self-contained page is larger.
  remainder <- substring(html, start, nchar(html))
  close <- regexpr("</script>", remainder, fixed = TRUE)[[1L]]
  if (close < 1L) stop("Managed HTML contains a malformed provenance payload element.", call. = FALSE)
  json <- substring(remainder, 1L, close - 1L)
  tryCatch(
    jsonlite::fromJSON(json, simplifyVector = FALSE),
    error = function(e) stop("Managed HTML contains malformed provenance JSON: ", conditionMessage(e), call. = FALSE)
  )
}

.provenance_lock_path <- function(root) {
  file.path(root, ".hvtiR", "provenance-render.lock")
}

# The render's owner is the Quarto process that runs the hooks and the knitr
# session alike. Its start time guards against a reused process id, and its host
# against a study shared by sessions on several servers.
.provenance_render_owner <- function() .provenance_owner_of(ps::ps_parent())

# This R process as an owner, for a hold made by the process itself rather than by a Quarto render, as render_job()'s
# between attempts: its lock must read as dead, here and through its heartbeat elsewhere, once this process is gone,
# though the session's parent lives on.
.provenance_self_owner <- function() .provenance_owner_of(ps::ps_handle())

.provenance_owner_of <- function(handle) {
  list(pid = ps::ps_pid(handle), created = sprintf("%.6f", as.numeric(ps::ps_create_time(handle))),
       host = Sys.info()[["nodename"]])
}

# A process can only be checked on its own host, so an owner recorded on another
# host is taken as alive here: reading it as dead would recover its live render
# state as though it had crashed. .provenance_lock_held() adds the heartbeat,
# which can say otherwise. A lock with no host predates the field and keeps the
# local check.
.provenance_owner_alive <- function(owner) {
  if (.on_other_host(owner)) return(TRUE)
  tryCatch({
    handle <- ps::ps_handle(as.integer(owner$pid))
    ps::ps_is_running(handle) && identical(sprintf("%.6f", as.numeric(ps::ps_create_time(handle))), owner$created)
  }, error = function(e) FALSE)
}

.provenance_owner_label <- function(owner) {
  paste0("process ", owner$pid, if (.on_other_host(owner)) paste0(" on ", owner$host))
}

# What a person waiting on the lock needs: the jobs the holding render was asked
# for and who started it. Kept out of owner.json, which is compared whole to tell
# one render from another, so it can grow without changing who holds the lock.
# The note carries its owner's pid and start time, and is read only while they
# match the lock's owner: after a takeover the old note names the wrong render.
.provenance_about_path <- function(lock) file.path(lock, "about.json")

.render_user <- function() Sys.info()[["user"]]

# Study-relative, so the message names the job as the study does; the hint joins
# it to the study root, so its calls resolve from any directory.
.provenance_study_relative <- function(paths, root) {
  paths <- normalizePath(paths, winslash = "/", mustWork = FALSE)
  prefix <- paste0(root, "/")
  ifelse(startsWith(paths, prefix), substring(paths, nchar(prefix) + 1L), paths)
}

# Best effort: a note that cannot be written leaves the error naming the process
# alone, as it did before, and never stops the render that holds the lock.
.write_provenance_about <- function(root, owner, inputs) {
  about <- list(pid = owner$pid, created = owner$created,
                jobs = as.list(.provenance_study_relative(inputs, root)), user = .render_user())
  # render_job(output_file =) keys its run on the output too, so the hint must name it
  # or job_status() and cancel_job() read the job's default run instead.
  output_file <- Sys.getenv("HVTI_OUTPUT_FILE")
  if (nzchar(output_file) && length(inputs) == 1L) about$output_file <- output_file
  tryCatch(.write_provenance_owner(about, .provenance_about_path(.provenance_lock_path(root))),
           error = function(e) FALSE)
  invisible(NULL)
}

# The holder's jobs and user, or NULL when no note belongs to this owner.
.provenance_about <- function(lock, owner) {
  about <- .read_provenance_owner(.provenance_about_path(lock))
  if (is.null(about) || !identical(about$pid, owner$pid) || !identical(about$created, owner$created)) return(NULL)
  jobs <- unlist(about$jobs, use.names = FALSE)
  if (!length(jobs)) return(NULL)
  output_file <- if (is.character(about$output_file) && length(about$output_file) == 1L) about$output_file
  list(jobs = jobs, user = about$user, output_file = output_file)
}

.provenance_about_label <- function(about) {
  if (is.null(about)) return("")
  jobs <- about$jobs
  shown <- if (length(jobs) > 3L) c(jobs[1:3], paste0("and ", length(jobs) - 3L, " more")) else jobs
  paste0(", rendering ", paste(shown, collapse = ", "),
         if (length(about$user) && nzchar(about$user)) paste0(" for ", about$user))
}

# The console calls that check on or stop the holding job; they apply only to a
# job started with run_job() or submit_job(), and the hint says so. The job is
# named from `root`, the study root, so the calls work from any working directory:
# a study-relative path resolves against wherever the reader's console is.
.provenance_about_hint <- function(about, root) {
  if (is.null(about)) return("")
  job <- about$jobs[[1L]]
  if (!grepl("^(/|[A-Za-z]:[/\\\\])", job)) job <- file.path(root, job)
  job <- encodeString(job, quote = "\"")
  if (!is.null(about$output_file)) job <- paste0(job, ", output_file = ", encodeString(about$output_file, quote = "\""))
  paste0(" If it was started with run_job(), job_status(", job, ") shows how far it has got and cancel_job(",
         job, ") stops it.")
}

# A process cannot be checked from another host, but a file on the study's share
# can. While its owner lives, a small shell loop on the owner's host touches a
# file named for that owner, so a loop outliving its lock can never refresh the
# next owner's. When the host or the owner goes, the file stops moving. No file
# means a lock from before the heartbeat, or a platform without it, and proves
# nothing. A loop that cannot touch its file removes it for the same reason: a
# silent writer beside a live render must not read as a crash. A share too far
# gone for either stops the render's own writes as well.
.provenance_heartbeat_path <- function(lock, owner) {
  file.path(lock, paste0("heartbeat-", owner$pid, "-", owner$created))
}

.start_provenance_heartbeat <- function(lock, owner, every = 60) {
  if (.Platform$OS.type != "unix") return(invisible(FALSE))
  beat <- .provenance_heartbeat_path(lock, owner)
  # The file holds a token for this acquisition: the same owner taking the lock again within a
  # poll recreates the same path, and the token is how the old loop knows the file is no longer
  # its own (#656). tempfile()'s name does not touch .Random.seed.
  token <- basename(tempfile("beat"))
  if (!isTRUE(tryCatch({
    writeLines(token, beat)
    TRUE
  }, error = function(e) FALSE, warning = function(w) FALSE))) return(invisible(FALSE))
  # The loop ends with the owner or once the file no longer holds its token: the lock was
  # released, taken again, or a touch failed. A missing file reads as alive, so ending on one is
  # safe. The owner can outlive its lock (a test suite's driver does), so the file is the signal
  # that stops it. The wait is in steps of at most a second, so a released lock leaves no `sleep`
  # behind for long. A read that fails on a share also ends the loop, so a loop that ends while
  # its owner lives removes the file if it is still its own or cannot be read: an aging one left
  # behind would read as a crash in ten minutes. A file holding another token is left alone.
  step <- min(every, 1)
  script <- sprintf(paste0("trap '' HUP; b=%s; t=%s; p=%d; mine() { [ \"$(cat \"$b\" 2>/dev/null)\" = \"$t\" ]; }; ",
                           "while kill -0 $p 2>/dev/null && mine; do ",
                           "touch -c \"$b\" 2>/dev/null || rm -f \"$b\"; n=0; ",
                           "while [ $n -lt %d ] && mine; do sleep %s; n=$((n+1)); done; done; ",
                           "c=$(cat \"$b\" 2>/dev/null); ",
                           "if kill -0 $p 2>/dev/null && { [ \"$c\" = \"$t\" ] || [ -z \"$c\" ]; }; then rm -f \"$b\"; fi"),
                    shQuote(beat), shQuote(token), as.integer(owner$pid), as.integer(ceiling(every / step)), format(step))
  # A loop that never started would read as a dead owner, so its file goes too.
  started <- system2("sh", c("-c", shQuote(script)), stdout = FALSE, stderr = FALSE, stdin = "/dev/null", wait = FALSE)
  if (!identical(as.integer(started), 0L)) unlink(beat)
  invisible(identical(as.integer(started), 0L))
}

# Ten beats, so a slow share or a skewed clock is not read as a crash: taking the
# lock from a live render would recover its state as though it had crashed.
.provenance_heartbeat_stopped <- function(lock, owner, limit = 600) {
  beat <- file.info(.provenance_heartbeat_path(lock, owner))$mtime
  !is.na(beat) && as.numeric(difftime(Sys.time(), beat, units = "secs")) > limit
}

# Whether the owner recorded in `lock` still holds it.
.provenance_lock_held <- function(owner, lock) {
  .provenance_owner_alive(owner) && !(.on_other_host(owner) && .provenance_heartbeat_stopped(lock, owner))
}

# Only a lock with no heartbeat can need deleting by hand: one with a heartbeat
# clears itself when it stops.
.provenance_lock_hint <- function(owner, lock) {
  if (.on_other_host(owner) && !file.exists(.provenance_heartbeat_path(lock, owner))) {
    paste0(" If it is no longer running, delete the directory ", lock, ".")
  }
}

# One render at a time per study: the render state, the sidecar backups and the
# abandoned-render recovery are all study-wide, so a second concurrent render
# would recover the first one's live state as though it had crashed.
# The owner a lock records, or NULL when its file is absent or unreadable.
.read_provenance_owner <- function(path) {
  if (!file.exists(path)) return(NULL)
  tryCatch(jsonlite::read_json(path), error = function(e) NULL)
}

# Creating the lock directory is the claim: dir.create() fails on a path that
# exists, atomically, on every filesystem the lock lives on, the study's SMB
# share included.
.create_provenance_lock <- function(lock) dir.create(lock, showWarnings = FALSE)

# A dead owner's lock is taken over in place: the lock directory never moves, so
# no render can claim the path while a possibly live owner is displaced. What
# serializes takeovers is a sibling sentinel, claimed the same way. Only its
# holder may change the owner of an existing lock, and it re-reads the owner
# under the sentinel, so two renders that judged one owner dead cannot both act
# on that judgment.
.provenance_takeover_path <- function(lock) paste0(lock, ".takeover")

# A claim is never taken from its holder by age. A holder suspended past any
# limit, or stalled on a slow share, would resume and act on a claim it no
# longer had, and no check it makes before or after acting can close that gap
# on a share with no compare-and-swap. So a takeover sentinel, or a lock whose
# render never recorded itself, that is older than this is named for a person
# to delete, not cleared. Either one means a render stopped within moments of
# claiming, which is rare; a render that crashes later, with its owner
# recorded, is still taken over without anyone's help.
.claim_stale_secs <- 60

.claim_age_over <- function(path, secs = .claim_stale_secs) {
  at <- file.info(path)$mtime
  !is.na(at) && as.numeric(difftime(Sys.time(), at, units = "secs")) > secs
}

# The way out of a claim left behind, which only a person can judge safe.
.left_claim_fix <- function(path) {
  paste0(" Check that no Quarto render is running in this study, on this node or any other, then delete the ",
         "directory ", path, " and render again.")
}

# Writes a render's owner over the lock's owner file. A file rename replaces its
# target atomically, as the provenance state writes rely on.
.write_provenance_owner <- function(owner, owner_path) {
  temporary <- tempfile(pattern = ".owner-", tmpdir = dirname(owner_path), fileext = ".json")
  on.exit(if (file.exists(temporary)) unlink(temporary), add = TRUE)
  jsonlite::write_json(owner, temporary, auto_unbox = TRUE)
  .rename_provenance_file(temporary, owner_path)
}

# TRUE when `owner` now holds the lock in place of `dead`, FALSE when the lock
# went away meanwhile, so the caller claims it afresh. Stops when another render
# is taking it over, or took it over first.
.take_over_provenance_lock <- function(lock, dead, owner) {
  sentinel <- .provenance_takeover_path(lock)
  if (!.create_provenance_lock(sentinel)) {
    if (.claim_age_over(sentinel)) {
      stop("A render stopped while taking over this study's stale render lock, and left its takeover claim behind.",
           .left_claim_fix(sentinel), call. = FALSE)
    }
    stop("Another Quarto render is taking over this study's stale render lock. Wait a moment, then render again.",
         call. = FALSE)
  }
  # The token tells this render's sentinel from one made after a person deleted
  # it, so this render never removes another's.
  token <- basename(tempfile(pattern = "takeover-"))
  writeLines(token, file.path(sentinel, "token"))
  on.exit(.drop_takeover_sentinel(sentinel, token), add = TRUE)
  owner_path <- file.path(lock, "owner.json")
  if (!dir.exists(lock)) return(FALSE)
  now <- .read_provenance_owner(owner_path)
  # The owner judged dead is the one still recorded: otherwise a render took the
  # lock over after this one looked.
  if (!identical(now, dead)) {
    stop("Another Quarto render took over this study's stale render lock first",
         if (!is.null(now)) paste0(" (", .provenance_owner_label(now), ")"),
         ". Wait for it to finish, then render again.", call. = FALSE)
  }
  if (!identical(.read_takeover_token(sentinel), token)) {
    stop("Another Quarto render is taking over this study's stale render lock. Wait a moment, then render again.",
         call. = FALSE)
  }
  if (!.write_provenance_owner(owner, owner_path)) return(FALSE)
  unlink(.provenance_heartbeat_path(lock, dead))
  TRUE
}

.read_takeover_token <- function(sentinel) {
  tryCatch(readLines(file.path(sentinel, "token"), warn = FALSE)[[1L]], error = function(e) NULL)
}

# Removing the sentinel in place left an empty folder behind on the lri share (#830), as it had left the lock (#723):
# its token file, still held open, stayed as .nfsXXXX. So it is renamed aside, which frees its name at once, and the
# folder set aside is removed with the same waits as a released lock. Only this render's own sentinel is removed.
.drop_takeover_sentinel <- function(sentinel, token) {
  if (!identical(.read_takeover_token(sentinel), token)) return(invisible(FALSE))
  aside <- paste0(sentinel, .released_lock_infix, basename(tempfile("")))
  # Removed in place only once if it cannot be moved: a retry could remove a sentinel another render claimed meanwhile.
  if (!file.rename(sentinel, aside)) return(invisible(.unlink_dir(sentinel)))
  .clear_released_locks(sentinel, aside)
}

# A sentinel with no token was left behind, not held: a holder writes its token the moment it claims the folder, and
# acts only on what it reads after that, so one suspended before writing it cannot act on a stale judgment. Once old,
# such a folder is set aside and claimed afresh, which a share that defeated a sentinel's removal leaves (#830). TRUE
# when this render now holds the sentinel. A sentinel holding a token is never cleared by age (see .claim_stale_secs).
.claim_left_takeover_sentinel <- function(sentinel) {
  if (file.exists(file.path(sentinel, "token")) || !.claim_age_over(sentinel)) return(FALSE)
  aside <- paste0(sentinel, .released_lock_infix, basename(tempfile("")))
  if (!file.rename(sentinel, aside)) return(FALSE)
  .clear_released_locks(sentinel, aside)
  .create_provenance_lock(sentinel)
}

.acquire_provenance_lock <- function(root, owner = .provenance_render_owner()) {
  lock <- .provenance_lock_path(root)
  owner_path <- file.path(lock, "owner.json")
  if (!dir.exists(dirname(lock))) dir.create(dirname(lock), recursive = TRUE)
  for (attempt in 1:2) {
    if (.create_provenance_lock(lock)) {
      jsonlite::write_json(owner, owner_path, auto_unbox = TRUE)
      .start_provenance_heartbeat(lock, owner)
      return(invisible(TRUE))
    }
    current <- .read_provenance_owner(owner_path)
    if (identical(current, owner)) return(invisible(FALSE))
    # An owner file not yet written belongs to a render that has only just
    # taken the lock. Once the lock is old, that render stopped before
    # recording itself, or is suspended there; nothing here can tell which, so
    # the lock is named for a person rather than taken.
    if (is.null(current)) {
      if (.claim_age_over(lock)) {
        stop("This study's render lock has no owner file and is over a minute old: a render stopped between ",
             "creating the lock and recording itself.", .left_claim_fix(lock), call. = FALSE)
      }
      # The lock may instead have been left behind: a render that stopped as it claimed it, or a release that a
      # network share defeated (#723). Nothing here can tell those from a render a moment old, so the lock is neither
      # taken nor named for deleting, but the message says what it found, and when it will say how to clear it.
      stop("Another Quarto render is in progress in this study (its render lock has no owner recorded yet). ",
           "Wait for it to finish, then render again. If no Quarto render is running in this study, render again ",
           "in a minute, and the lock it left will be named for you to delete.", call. = FALSE)
    }
    if (.provenance_lock_held(current, lock)) {
      about <- .provenance_about(lock, current)
      stop("Another Quarto render is in progress in this study (", .provenance_owner_label(current),
           .provenance_about_label(about), ")", ". Wait for it to finish, then render again.",
           .provenance_about_hint(about, root), .provenance_lock_hint(current, lock), call. = FALSE)
    }
    if (.take_over_provenance_lock(lock, current, owner)) {
      .start_provenance_heartbeat(lock, owner)
      return(invisible(TRUE))
    }
  }
  stop("Could not take the provenance render lock: ", lock, ".", call. = FALSE)
}

.release_provenance_lock <- function(root, me = .provenance_render_owner()) {
  lock <- .provenance_lock_path(root)
  owner_path <- file.path(lock, "owner.json")
  if (!identical(.read_provenance_owner(owner_path), me)) return(invisible(NULL))
  # A render that judged this one stopped, as one on another host may after a stalled heartbeat, may be taking the
  # lock over. The lock is removed only under the takeover sentinel, so it never vanishes beneath a takeover, where a
  # fresh render could claim it and have its owner overwritten. If the sentinel is held, the lock is left to the
  # render holding it, which records itself as owner.
  aside <- .set_aside_provenance_lock(lock, me)
  # A sentinel no live takeover may still hold is cleared there. One that may be held is the holder's, but one held long
  # past a takeover's moments is named, with the lock, rather than skipped in silence (#830).
  if (is.null(aside) && identical(.read_provenance_owner(owner_path), me) &&
        .claim_age_over(.provenance_takeover_path(lock))) {
    warning("The render could not release this study's render lock: a takeover claim older than a minute holds it. ",
            "Check that no Quarto render is running in this study, on this node or any other, then delete ", lock,
            " and ", .provenance_takeover_path(lock), ".", call. = FALSE)
  }
  # Outside the sentinel: the lock's name is already free, and a wait here on a share must not hold off the takeover
  # or the release of the render that claims it next.
  if (!is.null(aside)) .clear_released_locks(lock, aside)
  invisible(NULL)
}

# Removing the lock in place left it behind on the lri share (#723). The heartbeat loop reads its file every second, and
# a file a share still holds open when it is deleted is renamed to .nfsXXXX rather than removed, so the directory could
# not go. Once the share let go, the lock was an empty directory with no owner, refusing every render after it. So,
# under the takeover sentinel, the heartbeat's file goes first, which ends the loop, and the lock is renamed aside,
# which frees its name at once for the next render, however long the share holds a file inside. Returns the folder to
# remove, or NULL when there is none: the sentinel was held, the lock is no longer this owner's, or the rename failed and
# the lock was removed in place, as before.
.set_aside_provenance_lock <- function(lock, me) {
  sentinel <- .provenance_takeover_path(lock)
  if (!.create_provenance_lock(sentinel) && !.claim_left_takeover_sentinel(sentinel)) return(NULL)
  token <- basename(tempfile(pattern = "release-"))
  writeLines(token, file.path(sentinel, "token"))
  on.exit(.drop_takeover_sentinel(sentinel, token), add = TRUE)
  if (!identical(.read_provenance_owner(file.path(lock, "owner.json")), me)) return(NULL)
  unlink(.provenance_heartbeat_path(lock, me))
  aside <- paste0(lock, .released_lock_infix, basename(tempfile("")))
  if (file.rename(lock, aside)) return(aside)
  .unlink_dir(lock)
  NULL
}

.released_lock_infix <- ".released-"

# The folder set aside, with a few short waits for the share to let go; one still held is no lock, and a later release
# removes it with any other a share kept.
.clear_released_locks <- function(lock, aside, waits = c(0.25, 0.5, 1, 2)) {
  .unlink_dir(aside)
  for (s in waits) {
    if (!dir.exists(aside)) break
    .race_sleep(s)
    .unlink_dir(aside)
  }
  earlier <- list.files(dirname(lock), all.files = TRUE, full.names = TRUE, no.. = TRUE)
  earlier <- earlier[startsWith(basename(earlier), paste0(basename(lock), .released_lock_infix)) & earlier != aside]
  for (path in earlier) .unlink_dir(path)
  invisible(!dir.exists(aside))
}

# The one place a lock folder is deleted, so a test can stand in for a share that holds a file open.
.unlink_dir <- function(path) unlink(path, recursive = TRUE)


.provenance_pre_render <- function(root = Sys.getenv("QUARTO_PROJECT_DIR", unset = getwd()), inputs = NULL) {
  root <- normalizePath(root, winslash = "/", mustWork = TRUE)
  .acquire_provenance_lock(root)
  ok <- FALSE
  on.exit(if (!ok) .release_provenance_lock(root), add = TRUE)
  if (is.null(inputs)) inputs <- .quarto_project_files("QUARTO_PROJECT_INPUT_FILES", root)
  .write_provenance_about(root, .provenance_render_owner(), inputs)
  state <- .provenance_pre_render_locked(root, inputs)
  ok <- TRUE
  invisible(state)
}

.provenance_pre_render_locked <- function(root, inputs) {
  .recover_abandoned_render(root)
  .assert_provenance_hooks(root)
  if (is.null(inputs)) inputs <- .quarto_project_files("QUARTO_PROJECT_INPUT_FILES", root)
  extensions <- tolower(tools::file_ext(inputs))
  candidates <- inputs[extensions %in% c("qmd", "rmarkdown")]
  sources <- unique(vapply(candidates, .provenance_source, character(1L), root = root))
  managed <- sources[vapply(file.path(root, sources), .provenance_managed, logical(1L))]

  sidecars <- list.files(
    root, pattern = "[.]provenance[.]json$", recursive = TRUE, full.names = TRUE, all.files = TRUE
  )
  backups <- list()
  state_written <- FALSE
  on.exit({
    if (!state_written && length(backups)) {
      backup_paths <- vapply(backups, `[[`, character(1L), "backup")
      unlink(backup_paths[file.exists(backup_paths)])
    }
  }, add = TRUE)
  for (sidecar in sidecars) {
    record <- tryCatch(
      jsonlite::read_json(sidecar, simplifyVector = FALSE),
      error = function(e) stop("Cannot inspect existing provenance sidecar '", sidecar, "': ", conditionMessage(e), call. = FALSE)
    )
    if (is.character(record$source) && length(record$source) == 1L && record$source %in% sources) {
      state <- .provenance_file_state(sidecar)
      backups[[length(backups) + 1L]] <- list(
        path = .provenance_normalize_path(sidecar),
        backup = .backup_provenance_file(sidecar, state)
      )
    }
  }

  state <- list(
    render_id = digest::digest(list(Sys.time(), Sys.getpid(), stats::runif(1L)), algo = "sha256"),
    managed_sources = as.list(managed),
    source_sha256 = stats::setNames(
      lapply(file.path(root, managed), digest::digest, algo = "sha256", file = TRUE),
      managed
    ),
    frozen_sources = as.list(managed[vapply(managed, .provenance_source_frozen, logical(1L), root = root)]),
    sidecar_backups = backups,
    replacement_started = list(),
    committed = FALSE
  )
  .write_json_atomic(state, .provenance_state_path(root))
  state_written <- TRUE
  invisible(state)
}

# A console run, a study author stepping through a job's chunks rather than
# rendering it, reaches the provenance chunk with no render input: the template
# passes knitr::current_input(dir = TRUE), which is NULL outside a knit. There
# is then no output to attach provenance to. Say so, and say what to do, before
# the hooks check below, whose advice (add_job()) is right only for a render
# outside the study's Quarto project. The check must also come before `cfg` is
# forced, or a console run from outside the study would see study_config()'s
# error instead.
#
# Checked 2026-10-07 for the same console-run failure, and needing no change:
# the edit-marker and set-declaration guards in every template (both skip on a
# NULL input), .guard_partial() (returns early on a NULL input; pinned in
# test-partial-render.R) and .attach_handoff_lineage() (attaches an attribute
# and reads no render state).
.not_rendered_abort <- function() {
  stop(structure(
    class = c("hvtiRtemplates_not_rendered", "error", "condition"),
    list(
      message = paste0(
        "This job was run in the console, so its provenance cannot be recorded. ",
        "Every chunk above this one ran normally. To produce the report and its provenance, ",
        "render the job: click Render, or run hvtiRtemplates::render_job() on this job's .qmd file."
      ),
      call = NULL
    )
  ))
}

# With `run`, the run record .job_setup() returned, the report also gets its
# "About this run" table ahead of the JSON, and the same facts go into the JSON
# under `run`. `envir` is where the job's SEED is looked for.
.embed_provenance <- function(input, data, artifacts = list(), extra = list(), cfg = hvtiRutilities::study_config(),
                              run = NULL, envir = parent.frame()) {
  if (is.null(input)) .not_rendered_abort()
  root <- normalizePath(cfg$root, winslash = "/", mustWork = TRUE)
  .assert_provenance_project(root, Sys.getenv("QUARTO_PROJECT_DIR", unset = NA_character_))
  source <- .provenance_source(input, root)
  state <- .read_provenance_state(root)
  managed <- unlist(state$managed_sources, use.names = FALSE)
  if (!source %in% managed) {
    stop("The provenance pre-render hook did not register this managed source: ", source, ".", call. = FALSE)
  }
  if (any(c("source", ".hvti_render_id", ".hvti_source_sha256") %in% names(extra))) {
    stop("Template provenance extras may not replace the source or render identity.", call. = FALSE)
  }
  if (any(c("source_sha256", "exhibits", "methods") %in% names(extra))) {
    stop("Template provenance extras may not set source_sha256, exhibits or methods; .embed_provenance() records them.",
         call. = FALSE)
  }
  # Public, unlike .hvti_source_sha256, which post-render strips: an ar report
  # compares it with the job file to tell that the job was edited since.
  extra <- c(extra, .ar_extra(state$source_sha256[[source]]))
  # A job rendered in part says so in its provenance: the skipped chunks and
  # the stop, as .guard_partial() recorded them for this render.
  partial <- .partial_state$points
  if (length(partial)) extra$partial <- partial
  facts <- if (!is.null(run)) .run_facts(run, data, artifacts, cfg, envir)
  # This render's handoffs are saved by now; a bundle saved after it, from the
  # console or by the next job in this session, must not carry its start time.
  .run_state$rendered_at <- NULL
  if (!is.null(facts)) extra$run <- facts
  payload <- hvtiRutilities::capture_provenance(
    job = tools::file_path_sans_ext(basename(source)),
    data = data,
    artifacts = artifacts,
    extra = c(extra, list(
      source = source,
      .hvti_render_id = state$render_id,
      .hvti_source_sha256 = state$source_sha256[[source]]
    )),
    cfg = cfg
  )
  html <- .provenance_html(payload)
  if (is.null(facts)) html else paste(c(.run_table(facts), html), collapse = "\n")
}

.provenance_post_render <- function(root = Sys.getenv("QUARTO_PROJECT_DIR", unset = getwd()), outputs = NULL) {
  root <- normalizePath(root, winslash = "/", mustWork = TRUE)
  on.exit(.release_provenance_lock(root), add = TRUE)
  .provenance_post_render_locked(root, outputs)
}

.provenance_post_render_locked <- function(root, outputs) {
  state_path <- .provenance_state_path(root)
  state <- .read_provenance_state(root)
  backups <- .provenance_sidecar_backups(state)
  progress <- .provenance_render_progress(state)
  if (progress$committed || length(progress$replacements)) {
    stop("The provenance render state already contains publication progress.", call. = FALSE)
  }
  if (is.null(outputs)) outputs <- .quarto_project_files("QUARTO_PROJECT_OUTPUT_FILES", root)
  outputs <- outputs[tolower(tools::file_ext(outputs)) %in% c("html", "htm")]
  expected <- unlist(state$managed_sources, use.names = FALSE)
  seen <- character()
  published <- character()
  ok <- FALSE
  on.exit({
    if (ok) {
      state_failures <- .remove_provenance_state(root)
      if (length(state_failures)) {
        warning("Published provenance but could not remove render state: ",
                paste(state_failures, collapse = "; "), ".", call. = FALSE)
      } else {
        failures <- .cleanup_provenance_backups(backups)
        if (length(failures)) {
          warning("Published provenance but could not remove recovery backups: ",
                  paste(failures, collapse = "; "), call. = FALSE)
        }
      }
    } else {
      rollback <- .restore_provenance_sidecars(backups, unlist(state$replacement_started, use.names = FALSE))
      if (length(rollback$failures)) {
        warning("Provenance publication rollback could not restore: ",
                paste(rollback$failures, collapse = "; "), call. = FALSE)
      } else {
        state_failures <- .remove_provenance_state(root)
        if (length(state_failures)) {
          warning("Provenance publication rollback could not remove render state: ",
                  paste(state_failures, collapse = "; "), ".", call. = FALSE)
        } else {
          cleanup <- lapply(unique(rollback$cleanup), function(path) list(backup = path))
          cleanup_failures <- .cleanup_provenance_backups(cleanup)
          if (length(cleanup_failures)) {
            warning("Provenance publication rollback could not remove recovery backups: ",
                    paste(cleanup_failures, collapse = "; "), call. = FALSE)
          }
        }
        if (length(rollback$withheld)) {
          warning("Provenance publication rollback withheld sidecars: ",
                  paste(rollback$withheld, collapse = "; "), call. = FALSE)
        }
      }
    }
  }, add = TRUE)

  for (output in outputs) {
    html <- paste(readLines(output, warn = FALSE), collapse = "\n")
    managed <- grepl("<!-- hvti-provenance-managed -->", html, fixed = TRUE)
    payload <- .extract_provenance(html, managed = managed)
    if (is.null(payload)) next
    if (!is.character(payload$source) || length(payload$source) != 1L || !payload$source %in% expected) {
      stop("Managed HTML carries a provenance source not registered for this render.", call. = FALSE)
    }
    frozen <- payload$source %in% unlist(state$frozen_sources, use.names = FALSE) &&
      identical(payload$.hvti_source_sha256, state$source_sha256[[payload$source]])
    if (!identical(payload$.hvti_render_id, state$render_id) && !frozen) {
      stop("Managed HTML carries a stale provenance payload from another render.", call. = FALSE)
    }
    if (payload$source %in% seen) stop("A managed source produced more than one provenance payload.", call. = FALSE)
    seen <- c(seen, payload$source)
    payload$.hvti_render_id <- NULL
    payload$.hvti_source_sha256 <- NULL
    sidecar <- .provenance_normalize_path(hvtiRutilities::provenance_path(output))
    state$replacement_started <- c(state$replacement_started, list(sidecar))
    .write_json_atomic(state, state_path)
    hvtiRutilities::publish_provenance(output, payload)
    published <- c(published, sidecar)
  }
  missing <- setdiff(expected, seen)
  if (length(missing)) {
    stop("Managed output is missing a current provenance payload for source: ", missing[[1L]], ".", call. = FALSE)
  }
  prior <- vapply(backups, `[[`, character(1L), "path")
  retired <- setdiff(prior, published)
  for (sidecar in retired) {
    if (file.exists(sidecar) && unlink(sidecar) != 0L) {
      stop("Could not retire the prior provenance sidecar: ", sidecar, ".", call. = FALSE)
    }
  }
  state$committed <- TRUE
  .write_json_atomic(state, state_path)
  ok <- TRUE
  invisible(published)
}
