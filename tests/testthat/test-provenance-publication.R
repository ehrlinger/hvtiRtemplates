make_hook_study <- function(root) {
  suppressMessages(hvtiRutilities::study_setup(
    root, study = "Hook study", study_tracker_id = 42L, adopt = TRUE, cleanup = FALSE, renv = FALSE
  ))
  data_path <- file.path(hvtiRutilities::study_dir("datasets", root), "cohort.csv")
  utils::write.csv(data.frame(id = 1L), data_path, row.names = FALSE)
  suppressMessages(hvtiRutilities::register_data(root = root, file = "cohort.csv"))
  invisible(root)
}

read_quarto_config <- function(root) {
  yaml::read_yaml(file.path(root, "_quarto.yml"))
}

test_that("hook installation creates a project and is idempotent", {
  root <- make_hook_study(withr::local_tempdir())

  .install_provenance_hooks(root)
  first <- readLines(file.path(root, "_quarto.yml"), warn = FALSE)
  .install_provenance_hooks(root)
  second <- readLines(file.path(root, "_quarto.yml"), warn = FALSE)
  config <- read_quarto_config(root)

  expect_identical(second, first)
  expect_identical(config$project$`pre-render`, .provenance_hook_command("pre"))
  expect_identical(config$project$`post-render`, .provenance_hook_command("post"))
  expect_false(grepl("Rscript", .provenance_hook_command("pre"), fixed = TRUE))
  expect_true(all(file.exists(file.path(root, .provenance_hook_files()))))
})

test_that("hook installation preserves scalar and list hooks and unrelated settings", {
  cases <- list(
    scalar = list(
      project = list(type = "default", `pre-render` = "Rscript before.R", `post-render` = "Rscript after.R"),
      format = list(html = list(toc = TRUE))
    ),
    list = list(
      project = list(
        type = "default",
        `pre-render` = list("Rscript first.R", "Rscript second.R"),
        `post-render` = list("Rscript finish.R")
      ),
      execute = list(freeze = "auto")
    )
  )

  for (name in names(cases)) {
    root <- make_hook_study(withr::local_tempdir())
    yaml::write_yaml(cases[[name]], file.path(root, "_quarto.yml"))
    .install_provenance_hooks(root)
    config <- read_quarto_config(root)

    expect_identical(config$format, cases[[name]]$format, info = name)
    expect_identical(config$execute, cases[[name]]$execute, info = name)
    expect_identical(tail(config$project$`pre-render`, 1L), .provenance_hook_command("pre"), info = name)
    expect_identical(tail(config$project$`post-render`, 1L), .provenance_hook_command("post"), info = name)
    expect_true(all(unlist(cases[[name]]$project[c("pre-render", "post-render")]) %in%
                      unlist(config$project[c("pre-render", "post-render")])), info = name)
  }
})

test_that("hook installation preserves YAML 1.2 string scalars", {
  root <- make_hook_study(withr::local_tempdir())
  writeLines(c("title: On", "project:", "  type: default"), file.path(root, "_quarto.yml"))

  .install_provenance_hooks(root)

  expect_identical(.read_quarto_config(file.path(root, "_quarto.yml"))$title, "On")
  expect_true("title: On" %in% readLines(file.path(root, "_quarto.yml"), warn = FALSE))
})

test_that("hook installation preserves project comments and multiline commands", {
  root <- make_hook_study(withr::local_tempdir())
  path <- file.path(root, "_quarto.yml")
  writeLines(c(
    "project: # keep this comment",
    "  type: default",
    "  pre-render: |",
    "    echo first",
    "    echo second"
  ), path)
  before <- .read_quarto_config(path)$project$`pre-render`

  .install_provenance_hooks(root)
  first <- readLines(path, warn = FALSE)
  .install_provenance_hooks(root)
  config <- .read_quarto_config(path)

  expect_identical(readLines(path, warn = FALSE), first)
  expect_true("project: # keep this comment" %in% readLines(path, warn = FALSE))
  expect_identical(config$project$`pre-render`[[1L]], before)
  expect_identical(utils::tail(config$project$`pre-render`, 1L), .provenance_hook_command("pre"))
})

test_that("hook installation refuses malformed Quarto configuration", {
  root <- make_hook_study(withr::local_tempdir())
  writeLines("project: [", file.path(root, "_quarto.yml"))

  expect_error(.install_provenance_hooks(root), "_quarto[.]yml")
  expect_identical(readLines(file.path(root, "_quarto.yml"), warn = FALSE), "project: [")
})

test_that("hook installation restores preexisting files when config publication fails", {
  root <- make_hook_study(withr::local_tempdir())
  config_path <- file.path(root, "_quarto.yml")
  writeLines(c("project:", "  type: default"), config_path)
  config_before <- readLines(config_path, warn = FALSE)
  hook_paths <- file.path(root, .provenance_hook_files())
  dir.create(dirname(hook_paths[[1L]]), recursive = TRUE)
  hook_before <- c("existing pre hook", "existing post hook")
  Map(writeLines, hook_before, hook_paths)
  real_restore <- .restore_provenance_file
  expect_error(
    testthat::with_mocked_bindings(
      .install_provenance_hooks(root),
      .copy_provenance_file = function(from, to, overwrite = FALSE) {
        if (identical(basename(to), "_quarto.yml")) return(FALSE)
        file.copy(from, to, overwrite = overwrite)
      },
      .restore_provenance_file = function(path, state, backup = NA_character_) {
        if (identical(basename(path), "_quarto.yml")) stop("config is locked")
        real_restore(path, state, backup)
      },
      .package = "hvtiRtemplates"
    ),
    "could not update _quarto[.]yml"
  )

  expect_identical(readLines(config_path, warn = FALSE), config_before)
  expect_identical(unname(vapply(hook_paths, readLines, character(1L), warn = FALSE)), hook_before)
  expect_length(list.files(dirname(hook_paths[[1L]]), pattern = "-backup-", all.files = TRUE), 0L)
})

test_that("backup copy failures leave no partial recovery file", {
  root <- withr::local_tempdir()
  path <- file.path(root, "pre-render-provenance.R")
  writeLines("existing pre hook", path)
  state <- .provenance_file_state(path)

  expect_error(
    testthat::with_mocked_bindings(
      .backup_provenance_file(path, state),
      .copy_provenance_file = function(from, to, overwrite = FALSE) {
        writeBin(as.raw(1:3), to)
        FALSE
      },
      .package = "hvtiRtemplates"
    ),
    "Could not preserve"
  )
  expect_length(list.files(root, pattern = "-backup-", all.files = TRUE), 0L)
})

test_that("failed atomic restoration retains the exact recovery backup", {
  root <- withr::local_tempdir()
  path <- file.path(root, "pre-render-provenance.R")
  writeLines("existing pre hook", path)
  state <- .provenance_file_state(path)
  backup <- .backup_provenance_file(path, state)
  writeLines("new pre hook", path)

  expect_error(
    testthat::with_mocked_bindings(
      .restore_provenance_file(path, state, backup),
      .rename_provenance_file = function(from, to) FALSE,
      .package = "hvtiRtemplates"
    ),
    "Could not atomically restore"
  )
  expect_identical(readLines(path, warn = FALSE), "new pre hook")
  expect_identical(.provenance_file_state(backup), state)
  expect_length(list.files(root, pattern = "-restore-", all.files = TRUE), 0L)
})

test_that("one rollback inspection error does not prevent restoring other hook files", {
  root <- make_hook_study(withr::local_tempdir())
  config_path <- file.path(root, "_quarto.yml")
  writeLines(c("project:", "  type: default"), config_path)
  config_before <- readLines(config_path, warn = FALSE)
  hook_paths <- file.path(root, .provenance_hook_files())
  dir.create(dirname(hook_paths[[1L]]), recursive = TRUE)
  hook_before <- c("existing pre hook", "existing post hook")
  Map(writeLines, hook_before, hook_paths)
  pre_hook_bytes <- readBin(hook_paths[[1L]], "raw", n = file.info(hook_paths[[1L]])$size)
  real_unchanged <- .provenance_file_unchanged

  rollback_warning <- NULL
  expect_error(
    withCallingHandlers(
      testthat::with_mocked_bindings(
        .install_provenance_hooks(root),
        .copy_provenance_file = function(from, to, overwrite = FALSE) {
          if (identical(basename(to), "_quarto.yml")) return(FALSE)
          file.copy(from, to, overwrite = overwrite)
        },
        .provenance_file_unchanged = function(path, state) {
          if (identical(path, normalizePath(hook_paths[[1L]], winslash = "/", mustWork = FALSE))) stop("pre hook is unreadable")
          real_unchanged(path, state)
        },
        .package = "hvtiRtemplates"
      ),
      warning = function(warning) {
        rollback_warning <<- conditionMessage(warning)
        invokeRestart("muffleWarning")
      }
    ),
    "could not update _quarto[.]yml"
  )

  expect_identical(readLines(config_path, warn = FALSE), config_before)
  expect_identical(readLines(hook_paths[[2L]], warn = FALSE), hook_before[[2L]])
  expect_match(rollback_warning, "Original bytes remain at")
  recovery_path <- sub(".*Original bytes remain at '([^']+)'.*", "\\1", rollback_warning)
  expect_true(file.exists(recovery_path))
  expect_identical(readBin(recovery_path, "raw", n = file.info(recovery_path)$size), pre_hook_bytes)
})

test_that("render inputs resolve to one canonical study-relative qmd", {
  root <- make_hook_study(withr::local_tempdir())
  dir.create(file.path(root, "10_descriptive"), showWarnings = FALSE)
  source <- file.path(root, "10_descriptive", "cohort-eda-dc.qmd")
  intermediate <- file.path(root, "10_descriptive", "cohort-eda-dc.rmarkdown")
  writeLines("source", source)
  writeLines("intermediate", intermediate)

  expect_identical(.provenance_source(source, root), "10_descriptive/cohort-eda-dc.qmd")
  expect_identical(.provenance_source(intermediate, root), "10_descriptive/cohort-eda-dc.qmd")
  unlink(source)
  expect_error(.provenance_source(intermediate, root), "canonical.*qmd")

  dir.create(file.path(root, "30_analyses"), showWarnings = FALSE)
  writeLines("one", file.path(root, "10_descriptive", "same.qmd"))
  writeLines("two", file.path(root, "30_analyses", "same.qmd"))
  writeLines("intermediate", file.path(root, "same.rmarkdown"))
  expect_error(.provenance_source(file.path(root, "same.rmarkdown"), root), "ambiguous")
})

test_that("embedded payloads are HTML-safe and exactly recoverable", {
  payload <- list(
    job = "cohort-eda-dc",
    source = "10_descriptive/cohort-eda-dc.qmd",
    text = "</script><script>alert('x')</script>&"
  )
  html <- .provenance_html(payload)

  expect_length(regmatches(html, gregexpr("<script", html, fixed = TRUE))[[1L]], 1L)
  expect_false(grepl("</script><script>", html, fixed = TRUE))
  expect_true(grepl("\\u003c", html, fixed = TRUE))
  expect_true(grepl("\\u0026", html, fixed = TRUE))
  expect_identical(.extract_provenance(html, managed = TRUE), payload)
})

test_that("a payload past the millionth character is still recovered", {
  payload <- list(job = "one")
  html <- paste0(strrep("\u00e9", 1100000L), .provenance_html(payload))

  expect_identical(.extract_provenance(html, managed = TRUE), payload)
})

test_that("managed HTML rejects missing duplicate and malformed payloads", {
  valid <- .provenance_html(list(job = "one"))

  expect_error(.extract_provenance("<html><!-- hvti-provenance-managed --></html>", managed = TRUE), "missing")
  expect_error(.extract_provenance(paste(valid, valid), managed = TRUE), "exactly one")
  expect_error(
    .extract_provenance(sub('{"job":"one"}', "{bad", valid, fixed = TRUE), managed = TRUE),
    "malformed"
  )
  expect_null(.extract_provenance("<html>ordinary</html>", managed = FALSE))
})

test_that("data capture brackets the actual read and rejects changing bytes", {
  root <- make_hook_study(withr::local_tempdir())
  cfg <- hvtiRutilities::study_config(root)

  captured <- .provenance_read("study", cfg, function() hvtiRutilities::read_built(cfg))
  expect_equal(captured$value$id, 1L)
  expect_identical(captured$record$sha256, hvtiRutilities::provenance_data("study", cfg)$sha256)

  # The bracket watches the registered version, the file read_built() reads.
  registered <- file.path(root, captured$record$path)
  expect_match(basename(registered), "^cohort_[0-9]{8}[.]parquet$")
  expect_error(
    .provenance_read("study", cfg, function() {
      value <- hvtiRutilities::read_built(cfg)
      write("changed", registered)
      value
    }),
    "changed while it was read"
  )
})

test_that("data capture rejects a new version registered during the read", {
  # The race the bracket exists for, under registered versions: a rebuild that
  # update_manifest() registers mid-read replaces the file the job is reading.
  # From #271, which this supersedes in part.
  root <- make_hook_study(withr::local_tempdir())
  cfg <- hvtiRutilities::study_config(root)
  expect_error(
    .provenance_read("study", cfg, function() {
      value <- hvtiRutilities::read_built(cfg)
      utils::write.csv(data.frame(id = 2L), hvtiRutilities::built_path(cfg), row.names = FALSE)
      withr::with_dir(root, suppressMessages(hvtiRutilities::update_manifest()))
      value
    }),
    "changed while it was read"
  )
})

test_that("data capture is not upset by a source rebuilt during the read", {
  root <- make_hook_study(withr::local_tempdir())
  cfg <- hvtiRutilities::study_config(root)

  # A rebuilt source is a newer file waiting for update_manifest(), not a
  # change to what the job read, so the read stands.
  expect_no_error(captured <- .provenance_read("study", cfg, function() {
    value <- hvtiRutilities::read_built(cfg)
    utils::write.csv(data.frame(id = 2L), hvtiRutilities::built_path(cfg), row.names = FALSE)
    value
  }))
  expect_equal(captured$value$id, 1L)
})

test_that("file data capture snapshots the file actually read", {
  root <- make_hook_study(withr::local_tempdir())
  cfg <- hvtiRutilities::study_config(root)
  path <- file.path(hvtiRutilities::study_dir("datasets", root), "named.parquet")
  write("original", path)

  captured <- .provenance_file_read("analysis_set:named", path, cfg, function() readLines(path),
                                    role = "analysis_set:named")
  expect_identical(
    captured$record$path,
    file.path(basename(hvtiRutilities::study_dir("datasets", root)), "named.parquet")
  )
  expect_identical(captured$record$sha256, digest::digest(path, algo = "sha256", file = TRUE))
  expect_error(
    .provenance_file_read("analysis_set:named", path, cfg, function() {
      value <- readLines(path)
      write("changed", path)
      value
    }),
    "changed while it was read"
  )
})

test_that("sidecar publication replaces matching sources and withholds stale rollback pairs", {
  root <- make_hook_study(withr::local_tempdir())
  .install_provenance_hooks(root)
  managed <- file.path(root, "managed.qmd")
  other <- file.path(root, "other.qmd")
  writeLines("hvtiRtemplates:::.embed_provenance()", managed)
  writeLines("ordinary", other)
  for (stem in c("managed", "other")) {
    writeLines("html", file.path(root, paste0(stem, ".html")))
    payload <- c(
      hvtiRutilities::capture_provenance(stem, data = list(), cfg = hvtiRutilities::study_config(root)),
      list(source = paste0(stem, ".qmd"))
    )
    hvtiRutilities::publish_provenance(file.path(root, paste0(stem, ".html")), payload)
  }

  state <- .provenance_pre_render(root, inputs = managed)
  expect_true(file.exists(file.path(root, "managed.provenance.json")))
  expect_true(file.exists(file.path(root, "other.provenance.json")))
  expect_length(state$sidecar_backups, 1L)
  expect_true(file.exists(state$sidecar_backups[[1L]]$backup))

  current <- c(
    hvtiRutilities::capture_provenance("managed", data = list(), cfg = hvtiRutilities::study_config(root)),
    list(source = "managed.qmd", .hvti_render_id = state$render_id)
  )
  writeLines(.provenance_html(current), file.path(root, "managed.html"))
  .provenance_post_render(root, outputs = file.path(root, "managed.html"))
  expect_true(file.exists(file.path(root, "managed.provenance.json")))
  expect_false(file.exists(state$sidecar_backups[[1L]]$backup))

  prior_bytes <- readBin(file.path(root, "managed.provenance.json"), "raw",
                         n = file.info(file.path(root, "managed.provenance.json"))$size)
  state <- .provenance_pre_render(root, inputs = managed)
  current$.hvti_render_id <- "stale"
  writeLines(.provenance_html(current), file.path(root, "managed.html"))
  expect_warning(
    expect_error(.provenance_post_render(root, outputs = file.path(root, "managed.html")), "stale"),
    "does not match the current output"
  )
  expect_false(file.exists(file.path(root, "managed.provenance.json")))
  expect_identical(
    readBin(state$sidecar_backups[[1L]]$backup, "raw",
            n = file.info(state$sidecar_backups[[1L]]$backup)$size),
    prior_bytes
  )
  expect_false(file.exists(.provenance_state_path(root)))
})

test_that("Quarto file lists may be direct or file-backed", {
  root <- withr::local_tempdir()
  paths <- c("one.qmd", "nested/two.qmd")
  withr::local_envvar(QUARTO_PROJECT_INPUT_FILES = paste(paths, collapse = "\n"))
  expect_identical(.quarto_project_files("QUARTO_PROJECT_INPUT_FILES", root), file.path(root, paths))

  list_file <- tempfile(fileext = ".txt")
  writeLines(paths, list_file)
  withr::local_envvar(QUARTO_PROJECT_INPUT_FILES = NA, QUARTO_USE_FILE_FOR_PROJECT_INPUT_FILES = list_file)
  expect_identical(.quarto_project_files("QUARTO_PROJECT_INPUT_FILES", root), file.path(root, paths))
})

test_that("pre-render ignores unmanaged non-QMD inputs", {
  root <- make_hook_study(withr::local_tempdir())
  .install_provenance_hooks(root)
  managed <- file.path(root, "managed.qmd")
  notes <- file.path(root, "notes.md")
  writeLines("hvtiRtemplates:::.embed_provenance()", managed)
  writeLines("ordinary markdown", notes)

  state <- .provenance_pre_render(root, inputs = c(managed, notes))

  expect_identical(unlist(state$managed_sources, use.names = FALSE), "managed.qmd")
})

test_that("pre-render preserves matching sidecars in hidden output directories", {
  root <- make_hook_study(withr::local_tempdir())
  .install_provenance_hooks(root)
  managed <- file.path(root, "managed.qmd")
  writeLines("hvtiRtemplates:::.embed_provenance()", managed)
  dir.create(file.path(root, ".rendered"))
  output <- file.path(root, ".rendered", "managed.html")
  writeLines("html", output)
  payload <- c(
    hvtiRutilities::capture_provenance("managed", data = list(), cfg = hvtiRutilities::study_config(root)),
    list(source = "managed.qmd")
  )
  hvtiRutilities::publish_provenance(output, payload)

  state <- .provenance_pre_render(root, inputs = managed)

  expect_true(file.exists(hvtiRutilities::provenance_path(output)))
  expect_identical(
    state$sidecar_backups[[1L]]$path,
    .provenance_normalize_path(hvtiRutilities::provenance_path(output))
  )
  expect_true(file.exists(state$sidecar_backups[[1L]]$backup))
})

test_that("document-level freeze is resolved by Quarto", {
  skip_if_not_installed("quarto")
  skip_if_not(quarto::quarto_available(), "Quarto CLI is required")
  root <- make_hook_study(withr::local_tempdir())
  source <- file.path(root, "frozen.qmd")
  writeLines(c("---", "format: html", "execute:", "  freeze: true", "---", "", "text"), source)
  dir.create(file.path(root, "_freeze", "frozen"), recursive = TRUE)

  expect_true(.provenance_source_frozen("frozen.qmd", root))
})

test_that("a source with no stored freeze results is unfrozen without asking Quarto", {
  root <- make_hook_study(withr::local_tempdir())
  writeLines(c("---", "format: html", "execute:", "  freeze: true", "---", "", "text"), file.path(root, "frozen.qmd"))
  withr::local_envvar(QUARTO_PATH = file.path(root, "no-such-quarto"), PATH = "")

  expect_false(.provenance_source_frozen("frozen.qmd", root))
})

test_that("freeze resolution finds the Quarto that runs the hook when it is not on PATH", {
  skip_if_not_installed("quarto")
  skip_if_not(quarto::quarto_available(), "Quarto CLI is required")
  binary <- normalizePath(quarto::quarto_path(), mustWork = TRUE)
  root <- make_hook_study(withr::local_tempdir())
  writeLines(c("---", "format: html", "execute:", "  freeze: true", "---", "", "text"), file.path(root, "frozen.qmd"))
  dir.create(file.path(root, "_freeze", "frozen"), recursive = TRUE)
  # Drop only the directories that hold a quarto launcher; the launcher itself needs the rest.
  path <- strsplit(Sys.getenv("PATH"), .Platform$path.sep, fixed = TRUE)[[1L]]
  path <- path[!file.exists(file.path(path, "quarto")) & !file.exists(file.path(path, "quarto.exe"))]
  withr::local_envvar(QUARTO_PATH = NA, QUARTO_BIN_PATH = dirname(binary), PATH = paste(path, collapse = .Platform$path.sep))
  expect_identical(unname(Sys.which("quarto")), "")

  expect_true(.provenance_source_frozen("frozen.qmd", root))
  expect_identical(Sys.getenv("QUARTO_PATH", unset = NA_character_), NA_character_)
})

test_that("Quarto omits post-render after a document execution error", {
  skip_if_not_installed("quarto")
  skip_if_not(quarto::quarto_available(), "Quarto CLI is required")
  root <- withr::local_tempdir()
  writeLines(c(
    "project:",
    "  type: default",
    "  pre-render: pre.R",
    "  post-render: post.R"
  ), file.path(root, "_quarto.yml"))
  writeLines("writeLines('pre', 'pre-ran')", file.path(root, "pre.R"))
  writeLines("writeLines('post', 'post-ran')", file.path(root, "post.R"))
  input <- file.path(root, "fail.qmd")
  fence <- paste(rep("\u0060", 3L), collapse = "")
  writeLines(c(
    "---",
    "title: failure",
    "format: html",
    "---",
    "",
    paste0(fence, "{r}"),
    "stop('deliberate render failure')",
    fence
  ), input)

  expect_error(quarto::quarto_render(input, execute_dir = root, quiet = TRUE), "Error running quarto CLI")

  expect_true(file.exists(file.path(root, "pre-ran")))
  expect_false(file.exists(file.path(root, "post-ran")))
})

test_that("a render failure before post-render leaves the prior sidecar in place", {
  root <- make_hook_study(withr::local_tempdir())
  .install_provenance_hooks(root)
  source <- file.path(root, "managed.qmd")
  output <- file.path(root, "managed.html")
  writeLines("hvtiRtemplates:::.embed_provenance()", source)
  writeLines("<html>payload missing</html>", output)
  prior <- c(
    hvtiRutilities::capture_provenance("managed", data = list(), cfg = hvtiRutilities::study_config(root)),
    list(source = "managed.qmd")
  )
  hvtiRutilities::publish_provenance(output, prior)
  sidecar <- hvtiRutilities::provenance_path(output)
  prior_bytes <- readBin(sidecar, "raw", n = file.info(sidecar)$size)

  .provenance_pre_render(root, inputs = source)

  expect_identical(readBin(sidecar, "raw", n = file.info(sidecar)$size), prior_bytes)
  expect_error(.provenance_post_render(root, outputs = output), "missing a current provenance payload")
  expect_identical(readBin(sidecar, "raw", n = file.info(sidecar)$size), prior_bytes)
  restored <- jsonlite::read_json(sidecar, simplifyVector = FALSE)
  expect_identical(restored$output$sha256, digest::digest(output, algo = "sha256", file = TRUE))
})

test_that("a multi-output failure removes partial sidecars and withholds mismatched prior ones", {
  root <- make_hook_study(withr::local_tempdir())
  .install_provenance_hooks(root)
  sources <- file.path(root, c("one.qmd", "two.qmd"))
  outputs <- file.path(root, c("one.html", "two.html"))
  writeLines("hvtiRtemplates:::.embed_provenance()", sources[[1L]])
  writeLines("hvtiRtemplates:::.embed_provenance()", sources[[2L]])
  writeLines("old one", outputs[[1L]])
  writeLines("old two", outputs[[2L]])
  old_two <- c(
    hvtiRutilities::capture_provenance("two", data = list(), cfg = hvtiRutilities::study_config(root)),
    list(source = "two.qmd")
  )
  hvtiRutilities::publish_provenance(outputs[[2L]], old_two)
  two_sidecar <- hvtiRutilities::provenance_path(outputs[[2L]])
  old_two_bytes <- readBin(two_sidecar, "raw", n = file.info(two_sidecar)$size)

  state <- .provenance_pre_render(root, inputs = sources)
  current_one <- c(
    hvtiRutilities::capture_provenance("one", data = list(), cfg = hvtiRutilities::study_config(root)),
    list(source = "one.qmd", .hvti_render_id = state$render_id)
  )
  writeLines(.provenance_html(current_one), outputs[[1L]])
  writeLines("<html>two failed</html>", outputs[[2L]])

  expect_warning(
    expect_error(.provenance_post_render(root, outputs = outputs), "missing a current provenance payload"),
    "does not match the current output"
  )
  expect_false(file.exists(hvtiRutilities::provenance_path(outputs[[1L]])))
  expect_false(file.exists(two_sidecar))
  expect_identical(
    readBin(state$sidecar_backups[[1L]]$backup, "raw", n = file.info(state$sidecar_backups[[1L]]$backup)$size),
    old_two_bytes
  )
  prior_record <- jsonlite::read_json(state$sidecar_backups[[1L]]$backup, simplifyVector = FALSE)
  expect_false(identical(prior_record$output$sha256, digest::digest(outputs[[2L]], algo = "sha256", file = TRUE)))
  expect_false(file.exists(.provenance_state_path(root)))
})

test_that("a failed sidecar restoration warns with the retained backup path", {
  root <- make_hook_study(withr::local_tempdir())
  .install_provenance_hooks(root)
  source <- file.path(root, "managed.qmd")
  output <- file.path(root, "managed.html")
  writeLines("hvtiRtemplates:::.embed_provenance()", source)
  writeLines("old html", output)
  prior <- c(
    hvtiRutilities::capture_provenance("managed", data = list(), cfg = hvtiRutilities::study_config(root)),
    list(source = "managed.qmd")
  )
  hvtiRutilities::publish_provenance(output, prior)
  state <- .provenance_pre_render(root, inputs = source)
  unlink(hvtiRutilities::provenance_path(output))

  rollback_warning <- NULL
  expect_error(
    withCallingHandlers(
      testthat::with_mocked_bindings(
        .provenance_post_render(root, outputs = output),
        .restore_provenance_file = function(...) stop("sidecar is locked"),
        .package = "hvtiRtemplates"
      ),
      warning = function(warning) {
        rollback_warning <<- conditionMessage(warning)
        invokeRestart("muffleWarning")
      }
    ),
    "missing a current provenance payload"
  )

  expect_match(rollback_warning, "sidecar is locked")
  expect_match(rollback_warning, state$sidecar_backups[[1L]]$backup, fixed = TRUE)
  expect_true(file.exists(state$sidecar_backups[[1L]]$backup))
})

test_that("abandoned recovery removes a durably recorded partial publication", {
  root <- make_hook_study(withr::local_tempdir())
  .install_provenance_hooks(root)
  source <- file.path(root, "managed.qmd")
  output <- file.path(root, "managed.html")
  writeLines("hvtiRtemplates:::.embed_provenance()", source)
  writeLines("new html", output)
  state <- .provenance_pre_render(root, inputs = source)
  sidecar <- .provenance_normalize_path(hvtiRutilities::provenance_path(output))
  payload <- c(
    hvtiRutilities::capture_provenance("managed", data = list(), cfg = hvtiRutilities::study_config(root)),
    list(source = "managed.qmd")
  )
  state$replacement_started <- list(sidecar)
  .write_json_atomic(state, .provenance_state_path(root))
  hvtiRutilities::publish_provenance(output, payload)

  .recover_abandoned_render(root)

  expect_false(file.exists(sidecar))
  expect_false(file.exists(.provenance_state_path(root)))
})

test_that("an interrupted portable state replacement recovers the prior complete state", {
  root <- withr::local_tempdir()
  dir.create(file.path(root, ".hvtiR"))
  path <- .provenance_state_path(root)
  .write_json_atomic(list(value = "old"), path)
  real_rename <- .rename_provenance_file
  calls <- 0L

  expect_error(
    testthat::with_mocked_bindings(
      .write_json_atomic(list(value = "new"), path),
      .rename_provenance_file = function(from, to) {
        calls <<- calls + 1L
        if (calls == 1L) return(FALSE)
        if (calls == 2L) return(real_rename(from, to))
        stop("simulated interrupted state replacement")
      },
      .package = "hvtiRtemplates"
    ),
    "simulated interrupted state replacement"
  )

  expect_identical(.read_provenance_state(root)$value, "old")
  expect_true(file.exists(path))
})

test_that("post-render persists replacement intent before publishing", {
  root <- make_hook_study(withr::local_tempdir())
  .install_provenance_hooks(root)
  source <- file.path(root, "managed.qmd")
  output <- file.path(root, "managed.html")
  writeLines("hvtiRtemplates:::.embed_provenance()", source)
  state <- .provenance_pre_render(root, inputs = source)
  payload <- c(
    hvtiRutilities::capture_provenance("managed", data = list(), cfg = hvtiRutilities::study_config(root)),
    list(source = "managed.qmd", .hvti_render_id = state$render_id)
  )
  writeLines(.provenance_html(payload), output)
  observed <- NULL

  expect_error(
    testthat::with_mocked_bindings(
      .provenance_post_render(root, outputs = output),
      publish_provenance = function(...) {
        observed <<- .read_provenance_state(root)
        stop("simulated publication crash")
      },
      .package = "hvtiRutilities"
    ),
    "simulated publication crash"
  )

  expect_identical(
    unlist(observed$replacement_started, use.names = FALSE),
    .provenance_normalize_path(hvtiRutilities::provenance_path(output))
  )
})

test_that("abandoned recovery withholds a prior sidecar when its output changed", {
  root <- make_hook_study(withr::local_tempdir())
  .install_provenance_hooks(root)
  source <- file.path(root, "managed.qmd")
  output <- file.path(root, "managed.html")
  writeLines("hvtiRtemplates:::.embed_provenance()", source)
  writeLines("old html", output)
  prior <- c(
    hvtiRutilities::capture_provenance("managed", data = list(), cfg = hvtiRutilities::study_config(root)),
    list(source = "managed.qmd")
  )
  hvtiRutilities::publish_provenance(output, prior)
  state <- .provenance_pre_render(root, inputs = source)
  sidecar <- hvtiRutilities::provenance_path(output)
  backup <- state$sidecar_backups[[1L]]$backup
  prior_record <- jsonlite::read_json(backup, simplifyVector = FALSE)
  writeLines("new html", output)

  expect_warning(.recover_abandoned_render(root), backup, fixed = TRUE)

  expect_false(file.exists(sidecar))
  expect_true(file.exists(backup))
  expect_false(file.exists(.provenance_state_path(root)))
  expect_false(identical(prior_record$output$sha256, digest::digest(output, algo = "sha256", file = TRUE)))

  current <- .provenance_pre_render(root, inputs = source)
  expect_length(current$sidecar_backups, 0L)
  expect_true(file.exists(.provenance_state_path(root)))
})

test_that("committed abandoned recovery tolerates already removed backups", {
  root <- make_hook_study(withr::local_tempdir())
  .install_provenance_hooks(root)
  source <- file.path(root, "managed.qmd")
  output <- file.path(root, "managed.html")
  writeLines("hvtiRtemplates:::.embed_provenance()", source)
  writeLines("old html", output)
  prior <- c(
    hvtiRutilities::capture_provenance("managed", data = list(), cfg = hvtiRutilities::study_config(root)),
    list(source = "managed.qmd")
  )
  hvtiRutilities::publish_provenance(output, prior)
  state <- .provenance_pre_render(root, inputs = source)
  writeLines("new html", output)
  current <- c(
    hvtiRutilities::capture_provenance("managed", data = list(), cfg = hvtiRutilities::study_config(root)),
    list(source = "managed.qmd")
  )
  sidecar <- .provenance_normalize_path(hvtiRutilities::provenance_path(output))
  hvtiRutilities::publish_provenance(output, current)
  current_bytes <- readBin(sidecar, "raw", n = file.info(sidecar)$size)
  state$replacement_started <- list(sidecar)
  state$committed <- TRUE
  .write_json_atomic(state, .provenance_state_path(root))
  unlink(state$sidecar_backups[[1L]]$backup)

  .recover_abandoned_render(root)

  expect_identical(readBin(sidecar, "raw", n = file.info(sidecar)$size), current_bytes)
  expect_false(file.exists(.provenance_state_path(root)))
})

abandon_before_replacement <- function(root) {
  .install_provenance_hooks(root)
  source <- file.path(root, "managed.qmd")
  output <- file.path(root, "managed.html")
  writeLines("hvtiRtemplates:::.embed_provenance()", source)
  writeLines("old html", output)
  prior <- c(
    hvtiRutilities::capture_provenance("managed", data = list(), cfg = hvtiRutilities::study_config(root)),
    list(source = "managed.qmd")
  )
  hvtiRutilities::publish_provenance(output, prior)
  state <- .provenance_pre_render(root, inputs = source)
  list(
    source = source,
    state = state,
    sidecar = .provenance_normalize_path(hvtiRutilities::provenance_path(output)),
    backup = state$sidecar_backups[[1L]]$backup
  )
}

test_that("uncommitted recovery clears state when backup and unreplaced sidecar are both gone", {
  root <- make_hook_study(withr::local_tempdir())
  run <- abandon_before_replacement(root)
  unlink(c(run$backup, run$sidecar))

  expect_warning(.recover_abandoned_render(root), "No prior sidecar remains", fixed = TRUE)

  expect_false(file.exists(.provenance_state_path(root)))
  expect_false(file.exists(run$sidecar))
  current <- .provenance_pre_render(root, inputs = run$source)
  expect_length(current$sidecar_backups, 0L)
})

test_that("uncommitted recovery keeps an unreplaced sidecar whose backup is gone", {
  root <- make_hook_study(withr::local_tempdir())
  run <- abandon_before_replacement(root)
  bytes <- readBin(run$sidecar, "raw", n = file.info(run$sidecar)$size)
  unlink(run$backup)

  expect_warning(.recover_abandoned_render(root), "The sidecar was left as it is", fixed = TRUE)

  expect_identical(readBin(run$sidecar, "raw", n = file.info(run$sidecar)$size), bytes)
  expect_false(file.exists(.provenance_state_path(root)))
})

test_that("uncommitted recovery withholds an unreplaced sidecar whose backup is gone and output changed", {
  root <- make_hook_study(withr::local_tempdir())
  run <- abandon_before_replacement(root)
  writeLines("new html", file.path(root, "managed.html"))
  unlink(run$backup)

  expect_warning(.recover_abandoned_render(root), "recorded output hash does not match", fixed = TRUE)

  expect_false(file.exists(run$sidecar))
  expect_false(file.exists(.provenance_state_path(root)))
})

test_that("uncommitted recovery still refuses a replaced sidecar whose backup is gone", {
  root <- make_hook_study(withr::local_tempdir())
  run <- abandon_before_replacement(root)
  run$state$replacement_started <- list(run$sidecar)
  .write_json_atomic(run$state, .provenance_state_path(root))
  unlink(run$backup)

  error <- expect_error(.recover_abandoned_render(root), "The recovery backup is missing.", fixed = TRUE)
  expect_no_match(conditionMessage(error), "Original bytes remain", fixed = TRUE)
  expect_true(file.exists(.provenance_state_path(root)))
})

test_that("committed abandoned recovery removes surviving backups without rollback", {
  root <- make_hook_study(withr::local_tempdir())
  .install_provenance_hooks(root)
  source <- file.path(root, "managed.qmd")
  output <- file.path(root, "managed.html")
  writeLines("hvtiRtemplates:::.embed_provenance()", source)
  writeLines("old html", output)
  prior <- c(
    hvtiRutilities::capture_provenance("managed", data = list(), cfg = hvtiRutilities::study_config(root)),
    list(source = "managed.qmd")
  )
  hvtiRutilities::publish_provenance(output, prior)
  state <- .provenance_pre_render(root, inputs = source)
  writeLines("new html", output)
  current <- c(
    hvtiRutilities::capture_provenance("managed", data = list(), cfg = hvtiRutilities::study_config(root)),
    list(source = "managed.qmd")
  )
  sidecar <- .provenance_normalize_path(hvtiRutilities::provenance_path(output))
  hvtiRutilities::publish_provenance(output, current)
  current_bytes <- readBin(sidecar, "raw", n = file.info(sidecar)$size)
  backup <- state$sidecar_backups[[1L]]$backup
  state$replacement_started <- list(sidecar)
  state$committed <- TRUE
  .write_json_atomic(state, .provenance_state_path(root))

  .recover_abandoned_render(root)

  expect_identical(readBin(sidecar, "raw", n = file.info(sidecar)$size), current_bytes)
  expect_false(file.exists(backup))
  expect_false(file.exists(.provenance_state_path(root)))
})

test_that("a locked prior-state fallback cannot displace committed primary state", {
  root <- make_hook_study(withr::local_tempdir())
  .install_provenance_hooks(root)
  source <- file.path(root, "managed.qmd")
  output <- file.path(root, "managed.html")
  writeLines("hvtiRtemplates:::.embed_provenance()", source)
  writeLines("old html", output)
  prior <- c(
    hvtiRutilities::capture_provenance("managed", data = list(), cfg = hvtiRutilities::study_config(root)),
    list(source = "managed.qmd")
  )
  hvtiRutilities::publish_provenance(output, prior)
  state <- .provenance_pre_render(root, inputs = source)
  writeLines("new html", output)
  current <- c(
    hvtiRutilities::capture_provenance("managed", data = list(), cfg = hvtiRutilities::study_config(root)),
    list(source = "managed.qmd")
  )
  sidecar <- .provenance_normalize_path(hvtiRutilities::provenance_path(output))
  hvtiRutilities::publish_provenance(output, current)
  current_bytes <- readBin(sidecar, "raw", n = file.info(sidecar)$size)
  state$replacement_started <- list(sidecar)
  state$committed <- TRUE
  state_path <- .provenance_state_path(root)
  .write_json_atomic(state, state_path)
  previous <- .provenance_prior_state_path(state_path)
  stale <- state
  stale$committed <- FALSE
  jsonlite::write_json(stale, previous, auto_unbox = TRUE, null = "null", pretty = TRUE)
  real_unlink <- .unlink_provenance_state

  expect_error(
    testthat::with_mocked_bindings(
      .recover_abandoned_render(root),
      .unlink_provenance_state = function(path) {
        if (identical(path, previous)) return(1L)
        real_unlink(path)
      },
      .package = "hvtiRtemplates"
    ),
    previous,
    fixed = TRUE
  )
  expect_true(file.exists(state_path))
  expect_true(file.exists(previous))
  expect_identical(readBin(sidecar, "raw", n = file.info(sidecar)$size), current_bytes)

  .recover_abandoned_render(root)
  next_state <- .provenance_pre_render(root, inputs = source)

  expect_identical(readBin(sidecar, "raw", n = file.info(sidecar)$size), current_bytes)
  expect_length(next_state$sidecar_backups, 1L)
})

test_that("multi-sidecar recovery retries after a later restore fails", {
  root <- make_hook_study(withr::local_tempdir())
  .install_provenance_hooks(root)
  sources <- file.path(root, c("one.qmd", "two.qmd"))
  outputs <- file.path(root, c("one.html", "two.html"))
  sidecars <- vapply(outputs, hvtiRutilities::provenance_path, character(1L))
  for (i in seq_along(sources)) {
    writeLines("hvtiRtemplates:::.embed_provenance()", sources[[i]])
    writeLines(paste("old", i), outputs[[i]])
    prior <- c(
      hvtiRutilities::capture_provenance("managed", data = list(), cfg = hvtiRutilities::study_config(root)),
      list(source = basename(sources[[i]]))
    )
    hvtiRutilities::publish_provenance(outputs[[i]], prior)
  }
  state <- .provenance_pre_render(root, inputs = sources)
  unlink(sidecars)
  real_restore <- .restore_provenance_file
  calls <- 0L

  expect_error(
    testthat::with_mocked_bindings(
      .recover_abandoned_render(root),
      .restore_provenance_file = function(...) {
        calls <<- calls + 1L
        if (calls == 2L) stop("second restore locked")
        real_restore(...)
      },
      .package = "hvtiRtemplates"
    ),
    "second restore locked"
  )
  expect_true(all(file.exists(vapply(state$sidecar_backups, `[[`, character(1L), "backup"))))
  expect_true(file.exists(.provenance_state_path(root)))

  .recover_abandoned_render(root)

  expect_true(all(file.exists(sidecars)))
  for (i in seq_along(outputs)) {
    restored <- jsonlite::read_json(sidecars[[i]], simplifyVector = FALSE)
    expect_identical(restored$output$sha256, digest::digest(outputs[[i]], algo = "sha256", file = TRUE))
  }
  expect_false(any(file.exists(vapply(state$sidecar_backups, `[[`, character(1L), "backup"))))
  expect_false(file.exists(.provenance_state_path(root)))
})

test_that("pre-render cleans an abandoned backup when the sidecar is unchanged", {
  root <- make_hook_study(withr::local_tempdir())
  .install_provenance_hooks(root)
  source <- file.path(root, "managed.qmd")
  output <- file.path(root, "managed.html")
  writeLines("hvtiRtemplates:::.embed_provenance()", source)
  writeLines("old html", output)
  prior <- c(
    hvtiRutilities::capture_provenance("managed", data = list(), cfg = hvtiRutilities::study_config(root)),
    list(source = "managed.qmd")
  )
  hvtiRutilities::publish_provenance(output, prior)

  abandoned <- .provenance_pre_render(root, inputs = source)
  current <- .provenance_pre_render(root, inputs = source)

  expect_false(file.exists(abandoned$sidecar_backups[[1L]]$backup))
  expect_true(file.exists(current$sidecar_backups[[1L]]$backup))
  expect_length(list.files(root, pattern = "-backup-", recursive = TRUE, all.files = TRUE), 1L)
})

test_that("pre-render recovers an abandoned sidecar before starting another render", {
  root <- make_hook_study(withr::local_tempdir())
  .install_provenance_hooks(root)
  source <- file.path(root, "managed.qmd")
  output <- file.path(root, "managed.html")
  writeLines("hvtiRtemplates:::.embed_provenance()", source)
  writeLines("old html", output)
  prior <- c(
    hvtiRutilities::capture_provenance("managed", data = list(), cfg = hvtiRutilities::study_config(root)),
    list(source = "managed.qmd")
  )
  hvtiRutilities::publish_provenance(output, prior)
  sidecar <- hvtiRutilities::provenance_path(output)
  prior_bytes <- readBin(sidecar, "raw", n = file.info(sidecar)$size)

  abandoned <- .provenance_pre_render(root, inputs = source)
  unlink(sidecar)
  current <- .provenance_pre_render(root, inputs = source)

  expect_identical(readBin(sidecar, "raw", n = file.info(sidecar)$size), prior_bytes)
  restored <- jsonlite::read_json(sidecar, simplifyVector = FALSE)
  expect_identical(restored$output$sha256, digest::digest(output, algo = "sha256", file = TRUE))
  expect_false(file.exists(abandoned$sidecar_backups[[1L]]$backup))
  expect_true(file.exists(current$sidecar_backups[[1L]]$backup))
})

test_that("a successful unmanaged render retires the source's old sidecar", {
  root <- make_hook_study(withr::local_tempdir())
  .install_provenance_hooks(root)
  source <- file.path(root, "ordinary.qmd")
  output <- file.path(root, "ordinary.html")
  writeLines("ordinary source", source)
  writeLines("ordinary html", output)
  prior <- c(
    hvtiRutilities::capture_provenance("ordinary", data = list(), cfg = hvtiRutilities::study_config(root)),
    list(source = "ordinary.qmd")
  )
  hvtiRutilities::publish_provenance(output, prior)

  state <- .provenance_pre_render(root, inputs = source)
  .provenance_post_render(root, outputs = output)

  expect_false(file.exists(hvtiRutilities::provenance_path(output)))
  expect_false(file.exists(state$sidecar_backups[[1L]]$backup))
})

test_that("frozen HTML retains its execution payload when the source is unchanged", {
  root <- make_hook_study(withr::local_tempdir())
  .install_provenance_hooks(root)
  config <- read_quarto_config(root)
  .write_quarto_config(within(config, execute <- list(freeze = TRUE)), file.path(root, "_quarto.yml"))
  source <- file.path(root, "managed.qmd")
  output <- file.path(root, "managed.html")
  writeLines("hvtiRtemplates:::.embed_provenance()", source)
  writeLines("old html", output)
  prior <- c(
    hvtiRutilities::capture_provenance("managed", data = list(), cfg = hvtiRutilities::study_config(root)),
    list(source = "managed.qmd")
  )
  hvtiRutilities::publish_provenance(output, prior)
  # The original render stored its execution results here; Quarto reuses them.
  dir.create(file.path(root, "_freeze", "managed"), recursive = TRUE)
  state <- .provenance_pre_render(root, inputs = source)
  payload <- c(
    hvtiRutilities::capture_provenance("managed", data = list(), cfg = hvtiRutilities::study_config(root)),
    list(
      source = "managed.qmd",
      .hvti_render_id = "original-render",
      .hvti_source_sha256 = unlist(state$source_sha256, use.names = FALSE)[[1L]]
    )
  )
  original_rendered <- payload$rendered
  writeLines(.provenance_html(payload), output)

  .provenance_post_render(root, outputs = output)

  record <- jsonlite::read_json(hvtiRutilities::provenance_path(output), simplifyVector = FALSE)
  expect_identical(record$rendered, original_rendered)
  expect_false(file.exists(state$sidecar_backups[[1L]]$backup))
})

test_that("a second concurrent render in one study stops without touching the first", {
  root <- make_hook_study(withr::local_tempdir())
  .install_provenance_hooks(root)
  first <- list(pid = 101L, created = "1.000000")
  second <- list(pid = 202L, created = "2.000000")
  source <- file.path(root, "managed.qmd")
  writeLines("hvtiRtemplates:::.embed_provenance()", source)

  testthat::with_mocked_bindings(
    .provenance_pre_render(root, inputs = source),
    .provenance_render_owner = function() first,
    .package = "hvtiRtemplates"
  )
  state_before <- .provenance_file_state(.provenance_state_path(root))

  expect_error(
    testthat::with_mocked_bindings(
      .provenance_pre_render(root, inputs = source),
      .provenance_render_owner = function() second,
      .provenance_owner_alive = function(owner) TRUE,
      .package = "hvtiRtemplates"
    ),
    "Another Quarto render is in progress in this study [(]process 101,"
  )
  expect_identical(.provenance_file_state(.provenance_state_path(root)), state_before)
  expect_identical(jsonlite::read_json(file.path(.provenance_lock_path(root), "owner.json")), first)
})

test_that("a render held off by another names the job it is rendering and who started it", {
  # The 2026-11-23 training: "process 101" told nobody which job to wait for, or whose it was.
  root <- make_hook_study(withr::local_tempdir())
  .install_provenance_hooks(root)
  first <- list(pid = 101L, created = "1.000000")
  second <- list(pid = 202L, created = "2.000000")
  dir.create(file.path(root, "distributions"))
  source <- file.path(root, "distributions", "ac.dead.hz.qmd")
  writeLines("hvtiRtemplates:::.embed_provenance()", source)
  testthat::with_mocked_bindings(
    .provenance_pre_render(root, inputs = source),
    .provenance_render_owner = function() first,
    .render_user = function() "jdoe",
    .package = "hvtiRtemplates"
  )
  second_render <- function() {
    testthat::with_mocked_bindings(
      .provenance_pre_render(root, inputs = source),
      .provenance_render_owner = function() second,
      .provenance_owner_alive = function(owner) TRUE,
      .render_user = function() "penny",
      .package = "hvtiRtemplates"
    )
  }
  err <- tryCatch(second_render(), error = conditionMessage)
  expect_match(err, "(process 101, rendering distributions/ac.dead.hz.qmd for jdoe)", fixed = TRUE)
  # The calls name the job by its full path, so they work from any directory.
  job <- encodeString(file.path(normalizePath(root, winslash = "/"), "distributions", "ac.dead.hz.qmd"), quote = '"')
  expect_match(err, paste0("job_status(", job, ")"), fixed = TRUE)
  expect_match(err, paste0("cancel_job(", job, ")"), fixed = TRUE)
  # A note left by an earlier owner is not read as this one's: after a takeover the
  # lock may hold the last render's note until the new owner writes its own.
  about <- file.path(.provenance_lock_path(root), "about.json")
  note <- jsonlite::read_json(about)
  note$pid <- 999L
  jsonlite::write_json(note, about, auto_unbox = TRUE)
  err <- tryCatch(second_render(), error = conditionMessage)
  expect_match(err, "in progress in this study (process 101). Wait", fixed = TRUE)
  expect_no_match(err, "jdoe", fixed = TRUE)
})

test_that("a held-off render names the output_file run of the job holding the lock", {
  # run_job(output_file =) keys the run on the output; a hint without it sends
  # job_status() and cancel_job() to the job's default run.
  root <- make_hook_study(withr::local_tempdir())
  .install_provenance_hooks(root)
  first <- list(pid = 101L, created = "1.000000")
  second <- list(pid = 202L, created = "2.000000")
  dir.create(file.path(root, "distributions"))
  source <- file.path(root, "distributions", "ac.dead.hz.qmd")
  writeLines("hvtiRtemplates:::.embed_provenance()", source)
  withr::with_envvar(c(HVTI_OUTPUT_FILE = "ac.dead.hz.M1000.html"), testthat::with_mocked_bindings(
    .provenance_pre_render(root, inputs = source),
    .provenance_render_owner = function() first,
    .package = "hvtiRtemplates"
  ))
  err <- withr::with_envvar(c(HVTI_OUTPUT_FILE = NA), tryCatch(testthat::with_mocked_bindings(
    .provenance_pre_render(root, inputs = source),
    .provenance_render_owner = function() second,
    .provenance_owner_alive = function(owner) TRUE,
    .package = "hvtiRtemplates"
  ), error = conditionMessage))
  job <- encodeString(file.path(normalizePath(root, winslash = "/"), "distributions", "ac.dead.hz.qmd"), quote = '"')
  expect_match(err, paste0("job_status(", job, ', output_file = "ac.dead.hz.M1000.html")'), fixed = TRUE)
  expect_match(err, paste0("cancel_job(", job, ', output_file = "ac.dead.hz.M1000.html")'), fixed = TRUE)
})

test_that("a held lock's hint reaches the holder's run from a directory outside the study", {
  # render_job() may be called from any directory, and a study-relative path in the
  # hint resolved against the reader's working directory, not the study.
  root <- make_hook_study(withr::local_tempdir())
  .install_provenance_hooks(root)
  first <- list(pid = 101L, created = "1.000000")
  second <- list(pid = 202L, created = "2.000000")
  dir.create(file.path(root, "distributions"))
  source <- file.path(root, "distributions", "ac.dead.hz.qmd")
  writeLines("hvtiRtemplates:::.embed_provenance()", source)
  out <- "ac.dead.hz.M1000.html"
  # The job's own run and the output_file run, told apart by their states.
  yaml::write_yaml(list(state = "cancelled"), .run_files(source)$status)
  yaml::write_yaml(list(state = "finished", job = basename(source), output_file = out),
                   .run_files(.run_key(source, out))$status)
  withr::with_envvar(c(HVTI_OUTPUT_FILE = out), testthat::with_mocked_bindings(
    .provenance_pre_render(root, inputs = source),
    .provenance_render_owner = function() first,
    .package = "hvtiRtemplates"
  ))
  err <- withr::with_envvar(c(HVTI_OUTPUT_FILE = NA), tryCatch(testthat::with_mocked_bindings(
    .provenance_pre_render(root, inputs = source),
    .provenance_render_owner = function() second,
    .provenance_owner_alive = function(owner) TRUE,
    .package = "hvtiRtemplates"
  ), error = conditionMessage))
  status_call <- regmatches(err, regexpr("job_status[(][^)]*[)]", err))
  cancel_call <- regmatches(err, regexpr("cancel_job[(][^)]*[)]", err))
  expect_length(status_call, 1L)
  expect_identical(sub("^cancel_job", "job_status", cancel_call), status_call)
  # Run as printed, from a directory outside the study, the call reads the holder's run.
  st <- withr::with_dir(withr::local_tempdir(), {
    eval(parse(text = sub("[)]$", ", quiet = TRUE)", status_call)), envir = asNamespace("hvtiRtemplates"))
  })
  expect_identical(st$state, "finished")
})

test_that("a released lock leaves nothing behind, its heartbeat stopped first (#723)", {
  root <- withr::local_tempdir()
  me <- list(pid = 101L, created = "1.000000")
  lock <- .provenance_lock_path(root)
  removed <- character()
  local_mocked_bindings(.provenance_render_owner = function() me,
                        .unlink_dir = function(path) {
                          # The heartbeat's file is gone before any folder is removed, so its loop has ended.
                          expect_false(file.exists(.provenance_heartbeat_path(path, me)))
                          # The takeover sentinel goes through the same seam (#830); this test is about the lock.
                          if (!startsWith(basename(path), basename(.provenance_takeover_path(lock)))) {
                            removed <<- c(removed, path)
                          }
                          unlink(path, recursive = TRUE)
                        })
  .acquire_provenance_lock(root)
  .release_provenance_lock(root)
  expect_false(dir.exists(lock))
  expect_length(Sys.glob(paste0(lock, ".released-*")), 0L)
  # The lock is renamed aside before it is removed, so its name is free whatever the removal meets.
  expect_length(removed, 1L)
  expect_true(startsWith(removed, paste0(lock, ".released-")))
})

test_that("a release whose folder a share holds open still frees the lock for the next render (#723)", {
  # On the lri share a file still open as the lock was removed stayed as .nfsXXXX, the folder with it, and the
  # empty, ownerless lock left behind refused every later render as "in progress".
  root <- withr::local_tempdir()
  me <- list(pid = 101L, created = "1.000000")
  nxt <- list(pid = 202L, created = "2.000000")
  lock <- .provenance_lock_path(root)
  held <- 99L
  local_mocked_bindings(.race_sleep = function(s) NULL,
                        .unlink_dir = function(path) {
                          unlink(path, recursive = TRUE)
                          if (held > 0L) {
                            held <<- held - 1L
                            dir.create(path)
                            writeLines("", file.path(path, ".nfs0000000000000001"))
                          }
                        })
  testthat::with_mocked_bindings({
    .acquire_provenance_lock(root)
    .release_provenance_lock(root)
  }, .provenance_render_owner = function() me, .package = "hvtiRtemplates")
  expect_false(dir.exists(lock))
  aside <- Sys.glob(paste0(lock, ".released-*"))
  expect_length(aside, 1L)
  # The next render takes the lock at once, and its release clears the folder the share has let go of.
  held <- 0L
  testthat::with_mocked_bindings({
    expect_true(.acquire_provenance_lock(root))
    .release_provenance_lock(root)
  }, .provenance_render_owner = function() nxt, .package = "hvtiRtemplates")
  expect_false(dir.exists(lock))
  expect_length(Sys.glob(paste0(lock, ".released-*")), 0L)

  # The waits come after the sentinel is gone: a render that takes the freed lock meanwhile releases it in full.
  held <- 99L
  raced <- FALSE
  local_mocked_bindings(.race_sleep = function(s) {
    if (!raced) {
      raced <<- TRUE
      testthat::with_mocked_bindings({
        expect_true(.acquire_provenance_lock(root))
        .release_provenance_lock(root)
      }, .provenance_render_owner = function() nxt, .package = "hvtiRtemplates")
      expect_false(dir.exists(lock))
      expect_false(dir.exists(.provenance_takeover_path(lock)))
    }
  })
  testthat::with_mocked_bindings({
    .acquire_provenance_lock(root)
    .release_provenance_lock(root)
  }, .provenance_render_owner = function() me, .package = "hvtiRtemplates")
  expect_true(raced)
  expect_false(dir.exists(lock))
  local_mocked_bindings(.race_sleep = function(s) NULL)
  held <- 0L
  testthat::with_mocked_bindings({
    .acquire_provenance_lock(root)
    .release_provenance_lock(root)
  }, .provenance_render_owner = function() me, .package = "hvtiRtemplates")
  expect_length(Sys.glob(paste0(lock, ".released-*")), 0L)

  # A share that lets go within the waits leaves nothing.
  held <- 2L
  testthat::with_mocked_bindings({
    .acquire_provenance_lock(root)
    .release_provenance_lock(root)
  }, .provenance_render_owner = function() me, .package = "hvtiRtemplates")
  expect_false(dir.exists(lock))
  expect_length(Sys.glob(paste0(lock, ".released-*")), 0L)
})

test_that("a release never moves a sentinel it did not make, and names an old one with the lock (#830)", {
  root <- withr::local_tempdir()
  me <- list(pid = 101L, created = "1.000000")
  lock <- .provenance_lock_path(root)
  sentinel <- .provenance_takeover_path(lock)
  local_mocked_bindings(.race_sleep = function(s) NULL, .provenance_render_owner = function() me)
  .acquire_provenance_lock(root)
  dir.create(sentinel)
  # Fresh and empty: a takeover may have claimed it a moment ago, so the release leaves the lock to it, quietly.
  expect_silent(.release_provenance_lock(root))
  expect_true(dir.exists(lock))
  # Old and empty, or old with a holder's token: either holder may be suspended mid-takeover, so neither is moved, and
  # both are named for a person to delete, with the lock.
  for (token in list(NULL, "takeover-holder")) {
    if (!is.null(token)) writeLines(token, file.path(sentinel, "token"))
    Sys.setFileTime(sentinel, Sys.time() - 600)
    w <- conditionMessage(expect_warning(.release_provenance_lock(root), "could not release"))
    expect_match(w, sentinel, fixed = TRUE)
    expect_match(w, paste0("delete ", lock), fixed = TRUE)
    expect_true(dir.exists(lock))
    expect_true(dir.exists(sentinel))
    expect_length(Sys.glob(paste0(sentinel, ".released-*")), 0L)
  }
  expect_identical(readLines(file.path(sentinel, "token")), "takeover-holder")
})

test_that("a takeover suspended before its token and after its last check of it keeps one owner (#830)", {
  # The interleaving from #895's review: the takeover claims the sentinel and is suspended past its age before writing
  # its token; the owner releases. Then it resumes, passes its last token check and is suspended again before writing
  # its owner; the owner releases again and a third render tries to start. The lock must never be freed beneath it.
  root <- withr::local_tempdir()
  owner <- list(pid = 101L, created = "1.000000")
  taker <- list(pid = 202L, created = "2.000000")
  third <- list(pid = 303L, created = "3.000000")
  lock <- .provenance_lock_path(root)
  sentinel <- .provenance_takeover_path(lock)
  .acquire_provenance_lock(root, owner = owner)
  real_create <- .create_provenance_lock
  real_write <- .write_provenance_owner
  third_checks <- FALSE
  paused <- character()
  release_and_try_third <- function() {
    .release_provenance_lock(root, owner)
    expect_true(dir.exists(lock))
    expect_identical(jsonlite::read_json(file.path(lock, "owner.json")), owner)
    third_checks <<- TRUE
    expect_error(.acquire_provenance_lock(root, owner = third), "Another Quarto render is in progress in this study")
    third_checks <<- FALSE
  }
  local_mocked_bindings(
    .race_sleep = function(s) NULL,
    .provenance_owner_alive = function(o) !identical(o, owner) || third_checks,
    .create_provenance_lock = function(path) {
      made <- real_create(path)
      if (made && identical(path, sentinel) && !"before-token" %in% paused) {
        paused <<- c(paused, "before-token")
        Sys.setFileTime(sentinel, Sys.time() - 600)
        expect_warning(release_and_try_third(), "could not release")
        expect_true(dir.exists(sentinel))
        expect_length(Sys.glob(paste0(sentinel, ".released-*")), 0L)
      }
      made
    },
    .write_provenance_owner = function(o, path) {
      if (identical(o, taker) && !"after-check" %in% paused) {
        paused <<- c(paused, "after-check")
        release_and_try_third()
      }
      real_write(o, path)
    }
  )
  expect_true(.acquire_provenance_lock(root, owner = taker))
  expect_identical(paused, c("before-token", "after-check"))
  expect_identical(jsonlite::read_json(file.path(lock, "owner.json")), taker)
  expect_false(dir.exists(sentinel))
})

test_that("a release whose sentinel a takeover writes into leaves the lock to the takeover (#830)", {
  # A takeover that claimed the sentinel before a person deleted it writes its token into the release's, once it
  # resumes. The release must see its token gone and leave the lock, not move it from under the takeover.
  root <- withr::local_tempdir()
  me <- list(pid = 101L, created = "1.000000")
  lock <- .provenance_lock_path(root)
  sentinel <- .provenance_takeover_path(lock)
  local_mocked_bindings(.race_sleep = function(s) NULL, .provenance_render_owner = function() me)
  .acquire_provenance_lock(root)
  real_owner <- .read_provenance_owner
  resumed <- FALSE
  local_mocked_bindings(.read_provenance_owner = function(path) {
    if (!resumed && file.exists(file.path(sentinel, "token"))) {
      resumed <<- TRUE
      writeLines("takeover-resumed", file.path(sentinel, "token"))
    }
    real_owner(path)
  })
  .release_provenance_lock(root)
  expect_true(resumed)
  expect_identical(jsonlite::read_json(file.path(lock, "owner.json")), me)
  expect_identical(readLines(file.path(sentinel, "token")), "takeover-resumed")
})

test_that("a sentinel the share holds open is still gone once its release is over (#830)", {
  # The token file held open as .nfsXXXX kept the sentinel's folder, as it kept the lock's in #723.
  root <- withr::local_tempdir()
  me <- list(pid = 101L, created = "1.000000")
  lock <- .provenance_lock_path(root)
  sentinel <- .provenance_takeover_path(lock)
  held <- 2L
  tried <- character()
  local_mocked_bindings(.race_sleep = function(s) NULL, .provenance_render_owner = function() me,
                        .unlink_dir = function(path) {
                          unlink(path, recursive = TRUE)
                          if (startsWith(basename(path), basename(sentinel))) {
                            tried <<- c(tried, path)
                            if (held > 0L) {
                              held <<- held - 1L
                              dir.create(path)
                              writeLines("", file.path(path, ".nfs0000000000000001"))
                            }
                          }
                        })
  .acquire_provenance_lock(root)
  .release_provenance_lock(root)
  expect_gt(length(tried), 2L)
  expect_false(dir.exists(lock))
  expect_false(dir.exists(sentinel))
  expect_length(Sys.glob(paste0(sentinel, ".released-*")), 0L)
  # A share that never lets go within the waits still frees the sentinel's name, and the next release clears the rest.
  held <- 99L
  .acquire_provenance_lock(root)
  .release_provenance_lock(root)
  expect_false(dir.exists(sentinel))
  expect_length(Sys.glob(paste0(sentinel, ".released-*")), 1L)
  held <- 0L
  .acquire_provenance_lock(root)
  .release_provenance_lock(root)
  expect_false(dir.exists(lock))
  expect_length(Sys.glob(paste0(sentinel, ".released-*")), 0L)
})

test_that("renders run to completion on a share that holds the sentinel open leave neither lock nor sentinel (#830)", {
  # On the lri share: a render that finished normally left an empty sentinel, and the next one's release then left its lock.
  root <- make_hook_study(withr::local_tempdir())
  .install_provenance_hooks(root)
  lock <- .provenance_lock_path(root)
  sentinel <- .provenance_takeover_path(lock)
  tried <- character()
  local_mocked_bindings(.race_sleep = function(s) NULL,
                        .unlink_dir = function(path) {
                          held <- startsWith(basename(path), basename(sentinel)) && !path %in% tried
                          if (startsWith(basename(path), basename(sentinel))) tried <<- c(tried, path)
                          unlink(path, recursive = TRUE)
                          if (held) {
                            dir.create(path)
                            writeLines("", file.path(path, ".nfs0000000000000001"))
                          }
                        })
  source <- file.path(root, "ordinary.qmd")
  output <- file.path(root, "ordinary.html")
  writeLines("ordinary source", source)
  for (i in 1:2) {
    writeLines("ordinary html", output)
    .provenance_pre_render(root, inputs = source)
    expect_true(dir.exists(lock))
    .provenance_post_render(root, outputs = output)
    expect_false(dir.exists(lock))
    expect_false(dir.exists(sentinel))
  }
  expect_gt(length(tried), 0L)
})

test_that("a lock whose render has exited is taken over", {
  root <- withr::local_tempdir()
  dead <- list(pid = 101L, created = "1.000000")
  live <- list(pid = 202L, created = "2.000000")
  testthat::with_mocked_bindings(.acquire_provenance_lock(root), .provenance_render_owner = function() dead,
                                 .package = "hvtiRtemplates")

  testthat::with_mocked_bindings(
    expect_true(.acquire_provenance_lock(root)),
    .provenance_render_owner = function() live,
    .provenance_owner_alive = function(owner) FALSE,
    .package = "hvtiRtemplates"
  )
  expect_identical(jsonlite::read_json(file.path(.provenance_lock_path(root), "owner.json")), live)
  expect_false(dir.exists(.provenance_takeover_path(.provenance_lock_path(root))))
})

# A rename that moves the lock directory itself fails the test: the canonical
# lock must never be moved, or a third render can claim the path while a
# possibly live owner is displaced.
lock_never_moves <- function(lock) {
  real_rename <- .rename_provenance_file
  function(from, to) {
    if (identical(normalizePath(from, mustWork = FALSE), normalizePath(lock, mustWork = FALSE))) {
      stop("the lock directory was moved")
    }
    real_rename(from, to)
  }
}

test_that("a render that judged a dead owner too late refuses, and a third cannot enter while the new owner lives", {
  root <- withr::local_tempdir()
  dead <- list(pid = 101L, created = "1.000000")
  first <- list(pid = 202L, created = "2.000000")
  second <- list(pid = 303L, created = "3.000000")
  third <- list(pid = 404L, created = "4.000000")
  testthat::with_mocked_bindings(.acquire_provenance_lock(root), .provenance_render_owner = function() dead,
                                 .package = "hvtiRtemplates")
  lock <- .provenance_lock_path(root)
  real_create <- .create_provenance_lock
  third_tried <- FALSE
  # The second render judged the dead owner dead. Before it claims the sentinel,
  # the first has taken the lock over, and a third render tries to start.
  racing_create <- function(path) {
    if (identical(path, .provenance_takeover_path(lock)) && !third_tried) {
      third_tried <<- TRUE
      testthat::with_mocked_bindings(
        expect_true(.acquire_provenance_lock(root)),
        .provenance_render_owner = function() first,
        .package = "hvtiRtemplates"
      )
      expect_true(dir.exists(lock))
      testthat::with_mocked_bindings(
        expect_error(.acquire_provenance_lock(root), "Another Quarto render is in progress in this study"),
        .provenance_render_owner = function() third,
        .package = "hvtiRtemplates"
      )
    }
    real_create(path)
  }
  testthat::with_mocked_bindings(
    expect_error(.acquire_provenance_lock(root),
                 "Another Quarto render took over this study's stale render lock first (process 202)", fixed = TRUE),
    .provenance_render_owner = function() second,
    .provenance_owner_alive = function(owner) !identical(owner, dead),
    .create_provenance_lock = racing_create,
    .rename_provenance_file = lock_never_moves(lock),
    .package = "hvtiRtemplates"
  )
  expect_true(third_tried)
  expect_identical(jsonlite::read_json(file.path(lock, "owner.json")), first)
  expect_false(dir.exists(.provenance_takeover_path(lock)))
})

test_that("two takeovers of one dead owner's lock are serialized: the second refuses while the first holds it", {
  root <- withr::local_tempdir()
  dead <- list(pid = 101L, created = "1.000000")
  first <- list(pid = 202L, created = "2.000000")
  second <- list(pid = 303L, created = "3.000000")
  testthat::with_mocked_bindings(.acquire_provenance_lock(root), .provenance_render_owner = function() dead,
                                 .package = "hvtiRtemplates")
  lock <- .provenance_lock_path(root)
  real_write <- .write_provenance_owner
  second_tried <- FALSE
  # Both renders judged the owner dead. The second arrives while the first holds
  # the sentinel, about to write its owner.
  racing_write <- function(owner, owner_path) {
    if (!second_tried) {
      second_tried <<- TRUE
      testthat::with_mocked_bindings(
        expect_error(.acquire_provenance_lock(root), "is taking over this study's stale render lock"),
        .provenance_render_owner = function() second,
        .package = "hvtiRtemplates"
      )
    }
    real_write(owner, owner_path)
  }
  testthat::with_mocked_bindings(
    expect_true(.acquire_provenance_lock(root)),
    .provenance_render_owner = function() first,
    .provenance_owner_alive = function(owner) FALSE,
    .write_provenance_owner = racing_write,
    .rename_provenance_file = lock_never_moves(lock),
    .package = "hvtiRtemplates"
  )
  expect_true(second_tried)
  expect_identical(jsonlite::read_json(file.path(lock, "owner.json")), first)
  expect_false(dir.exists(.provenance_takeover_path(lock)))
})

test_that("a takeover sentinel is never cleared by age: an old one refuses and is named for a person to delete", {
  root <- withr::local_tempdir()
  dead <- list(pid = 101L, created = "1.000000")
  live <- list(pid = 202L, created = "2.000000")
  testthat::with_mocked_bindings(.acquire_provenance_lock(root), .provenance_render_owner = function() dead,
                                 .package = "hvtiRtemplates")
  lock <- .provenance_lock_path(root)
  sentinel <- .provenance_takeover_path(lock)
  dir.create(sentinel)
  # Fresh: another render may be mid-takeover, so this one waits.
  testthat::with_mocked_bindings(
    expect_error(.acquire_provenance_lock(root), "is taking over this study's stale render lock. Wait a moment"),
    .provenance_render_owner = function() live,
    .provenance_owner_alive = function(owner) FALSE,
    .package = "hvtiRtemplates"
  )
  # Old: still refused, and the message says what to delete and when.
  Sys.setFileTime(sentinel, Sys.time() - 600)
  testthat::with_mocked_bindings(
    expect_error(.acquire_provenance_lock(root), paste0("delete the directory ", sentinel), fixed = TRUE),
    .provenance_render_owner = function() live,
    .provenance_owner_alive = function(owner) FALSE,
    .package = "hvtiRtemplates"
  )
  expect_true(dir.exists(sentinel))
  expect_identical(jsonlite::read_json(file.path(lock, "owner.json")), dead)
})

test_that("a takeover suspended past the sentinel's age keeps its claim: the next render refuses, one owner results", {
  root <- withr::local_tempdir()
  dead <- list(pid = 101L, created = "1.000000")
  first <- list(pid = 202L, created = "2.000000")
  second <- list(pid = 303L, created = "3.000000")
  testthat::with_mocked_bindings(.acquire_provenance_lock(root), .provenance_render_owner = function() dead,
                                 .package = "hvtiRtemplates")
  lock <- .provenance_lock_path(root)
  sentinel <- .provenance_takeover_path(lock)
  real_write <- .write_provenance_owner
  second_tried <- FALSE
  # The first render has passed its checks and is suspended before writing its
  # owner, long enough for its sentinel to look abandoned. The second arrives.
  paused_write <- function(owner, owner_path) {
    if (!second_tried) {
      second_tried <<- TRUE
      Sys.setFileTime(sentinel, Sys.time() - 600)
      testthat::with_mocked_bindings(
        expect_error(.acquire_provenance_lock(root), paste0("delete the directory ", sentinel), fixed = TRUE),
        .provenance_render_owner = function() second,
        .provenance_owner_alive = function(owner) FALSE,
        .package = "hvtiRtemplates"
      )
      expect_identical(jsonlite::read_json(owner_path), dead)
    }
    real_write(owner, owner_path)
  }
  testthat::with_mocked_bindings(
    expect_true(.acquire_provenance_lock(root)),
    .provenance_render_owner = function() first,
    .provenance_owner_alive = function(owner) FALSE,
    .write_provenance_owner = paused_write,
    .rename_provenance_file = lock_never_moves(lock),
    .package = "hvtiRtemplates"
  )
  expect_true(second_tried)
  expect_identical(jsonlite::read_json(file.path(lock, "owner.json")), first)
  expect_false(dir.exists(sentinel))
})

test_that("an old lock whose render never wrote its owner file refuses and is named for a person to delete", {
  root <- withr::local_tempdir()
  live <- list(pid = 202L, created = "2.000000")
  lock <- .provenance_lock_path(root)
  dir.create(lock, recursive = TRUE)
  # Young: its render has only just created it.
  testthat::with_mocked_bindings(
    expect_error(.acquire_provenance_lock(root), paste0(
      "Another Quarto render is in progress in this study (its render lock has no owner recorded yet). Wait for it ",
      "to finish, then render again. If no Quarto render is running in this study, render again in a minute, and ",
      "the lock it left will be named for you to delete."
    ), fixed = TRUE),
    .provenance_render_owner = function() live,
    .package = "hvtiRtemplates"
  )
  Sys.setFileTime(lock, Sys.time() - 600)
  testthat::with_mocked_bindings(
    expect_error(.acquire_provenance_lock(root), paste0(
      "no owner file and is over a minute old: a render stopped between creating the lock and recording itself. ",
      "Check that no Quarto render is running in this study, on this node or any other, then delete the directory ", lock
    ), fixed = TRUE),
    .provenance_render_owner = function() live,
    .rename_provenance_file = lock_never_moves(lock),
    .package = "hvtiRtemplates"
  )
  expect_false(file.exists(file.path(lock, "owner.json")))
  expect_false(dir.exists(.provenance_takeover_path(lock)))
})

test_that("a render suspended between creating the lock and recording itself keeps it: a taker refuses", {
  root <- withr::local_tempdir()
  creator <- list(pid = 202L, created = "2.000000")
  taker <- list(pid = 303L, created = "3.000000")
  lock <- .provenance_lock_path(root)
  real_create <- .create_provenance_lock
  taker_tried <- FALSE
  paused_create <- function(path) {
    made <- real_create(path)
    if (made && identical(path, lock) && !taker_tried) {
      taker_tried <<- TRUE
      Sys.setFileTime(lock, Sys.time() - 600)
      testthat::with_mocked_bindings(
        expect_error(.acquire_provenance_lock(root), "no owner file and is over a minute old", fixed = TRUE),
        .provenance_render_owner = function() taker,
        .create_provenance_lock = real_create,
        .package = "hvtiRtemplates"
      )
      expect_false(file.exists(file.path(lock, "owner.json")))
    }
    made
  }
  testthat::with_mocked_bindings(
    expect_true(.acquire_provenance_lock(root)),
    .provenance_render_owner = function() creator,
    .create_provenance_lock = paused_create,
    .package = "hvtiRtemplates"
  )
  expect_true(taker_tried)
  expect_identical(jsonlite::read_json(file.path(lock, "owner.json")), creator)
})

test_that("an owner judged stopped that releases during a takeover leaves the lock to the taker, and no third enters", {
  root <- withr::local_tempdir()
  stalled <- list(pid = 101L, created = "1.000000", host = "elsewhere.invalid")
  taker <- list(pid = 202L, created = "2.000000")
  third <- list(pid = 303L, created = "3.000000")
  testthat::with_mocked_bindings(.acquire_provenance_lock(root), .provenance_render_owner = function() stalled,
                                 .start_provenance_heartbeat = function(lock, owner) invisible(NULL),
                                 .package = "hvtiRtemplates")
  lock <- .provenance_lock_path(root)
  real_write <- .write_provenance_owner
  raced <- FALSE
  # The taker has judged the stalled owner gone and holds the sentinel. The stalled render finishes and releases,
  # and a third render starts.
  paused_write <- function(owner, owner_path) {
    if (!raced) {
      raced <<- TRUE
      testthat::with_mocked_bindings(.release_provenance_lock(root), .provenance_render_owner = function() stalled,
                                     .package = "hvtiRtemplates")
      expect_true(dir.exists(lock))
      testthat::with_mocked_bindings(
        expect_error(.acquire_provenance_lock(root), "Another Quarto render"),
        .provenance_render_owner = function() third,
        .provenance_lock_held = function(owner, lock) FALSE,
        .package = "hvtiRtemplates"
      )
    }
    real_write(owner, owner_path)
  }
  testthat::with_mocked_bindings(
    expect_true(.acquire_provenance_lock(root)),
    .provenance_render_owner = function() taker,
    .provenance_lock_held = function(owner, lock) FALSE,
    .write_provenance_owner = paused_write,
    .package = "hvtiRtemplates"
  )
  expect_true(raced)
  expect_identical(jsonlite::read_json(file.path(lock, "owner.json")), taker)
  expect_false(dir.exists(.provenance_takeover_path(lock)))
})

test_that("the owning render re-enters its lock and post-render releases it", {
  root <- withr::local_tempdir()
  owner <- list(pid = 101L, created = "1.000000")
  testthat::local_mocked_bindings(.provenance_render_owner = function() owner, .package = "hvtiRtemplates")

  expect_true(.acquire_provenance_lock(root))
  expect_false(.acquire_provenance_lock(root))
  expect_error(.provenance_post_render(root, outputs = character()), "did not create render state")
  expect_false(dir.exists(.provenance_lock_path(root)))
})

test_that("the render owner is the live process that launched this one", {
  owner <- .provenance_render_owner()
  expect_true(.provenance_owner_alive(owner))
  expect_false(.provenance_owner_alive(list(pid = owner$pid, created = "0.000000")))
})

test_that("the render owner records its host, and a host's own dead owner is still dead", {
  owner <- .provenance_render_owner()
  expect_identical(owner$host, Sys.info()[["nodename"]])
  expect_false(.provenance_owner_alive(list(pid = owner$pid, created = "0.000000", host = owner$host)))
})

test_that("an owner on another host is taken as alive, and a lock with no host keeps the local check", {
  # The pid and start time would read as dead here; another host's process cannot be checked from this one.
  expect_true(.provenance_owner_alive(list(pid = 101L, created = "1.000000", host = "elsewhere.invalid")))
  expect_false(.provenance_owner_alive(list(pid = 101L, created = "1.000000")))
})

test_that("a render on another host keeps its lock and its state", {
  root <- make_hook_study(withr::local_tempdir())
  .install_provenance_hooks(root)
  first <- list(pid = 101L, created = "1.000000", host = "elsewhere.invalid")
  second <- list(pid = 202L, created = "2.000000", host = Sys.info()[["nodename"]])
  source <- file.path(root, "managed.qmd")
  writeLines("hvtiRtemplates:::.embed_provenance()", source)

  testthat::with_mocked_bindings(
    .provenance_pre_render(root, inputs = source),
    .provenance_render_owner = function() first,
    .package = "hvtiRtemplates"
  )
  state_before <- .provenance_file_state(.provenance_state_path(root))

  expect_error(
    testthat::with_mocked_bindings(
      .provenance_pre_render(root, inputs = source),
      .provenance_render_owner = function() second,
      .package = "hvtiRtemplates"
    ),
    "[(]process 101 on elsewhere[.]invalid, rendering managed[.]qmd"
  )
  expect_identical(.provenance_file_state(.provenance_state_path(root)), state_before)
  expect_identical(jsonlite::read_json(file.path(.provenance_lock_path(root), "owner.json")), first)
})

test_that("a console run stops at provenance and says to render the job", {
  # The template passes knitr::current_input(dir = TRUE), which is NULL when a
  # study author steps through chunks in the console rather than rendering.
  err <- expect_error(.embed_provenance(NULL, data = list()), class = "hvtiRtemplates_not_rendered")
  expect_match(conditionMessage(err), "render the job", fixed = TRUE)
  expect_match(conditionMessage(err), "hvtiRtemplates::render_job()", fixed = TRUE)
  expect_no_match(conditionMessage(err), "add_job", fixed = TRUE)
})

test_that("a console run stops before the study configuration is read", {
  # cfg is a promise. Forcing it from a working directory outside the study
  # would stop with study_config()'s own error and hide the advice to render.
  expect_error(
    .embed_provenance(NULL, data = list(), cfg = stop("cfg was read")),
    class = "hvtiRtemplates_not_rendered"
  )
})

test_that("a render outside the study project keeps the hooks message", {
  root <- make_hook_study(withr::local_tempdir())
  withr::local_envvar(QUARTO_PROJECT_DIR = NA)
  input <- file.path(root, "cohort-eda-dc-general.qmd")
  writeLines(c("---", "format: html", "---"), input)

  err <- expect_error(.embed_provenance(input, data = list(), cfg = hvtiRutilities::study_config(root)))
  expect_false(inherits(err, "hvtiRtemplates_not_rendered"))
  expect_match(conditionMessage(err), "must be rendered through its configured Quarto study project", fixed = TRUE)
})
