migration_study_fixture <- function(kind = NULL, .local_envir = parent.frame(), edit_built = identity) {
  root <- withr::local_tempdir(.local_envir = .local_envir)
  folders <- c("datasets", "descriptive", "distributions", "analyses", "graphs", "documents", "estimates")
  for (folder in folders) dir.create(file.path(root, folder))
  i <- seq_len(40L)
  built <- data.frame(
    ccfid = 1000L + i,
    dead = i %% 2L, iv_dead = i / 10, iv_fup = i / 10 + 1,
    year = 2000L + i %% 10L, female = i %% 2L, race_grp = 1L + i %% 3L,
    repair = as.integer(i %% 3L == 0L), age = 40 + i, bmi = 20 + i / 10,
    treatment = i %% 2L,
    hx_chf = as.integer(i %% 4L == 0L), lvmassi = 80 + i,
    iv_opyrs = i + 0.25
  )
  if (identical(kind, "dp-postage")) {
    for (j in seq_len(5L)) built[[paste0("panel", j)]] <- i + j / 10
  }
  built <- edit_built(built)
  utils::write.csv(built, file.path(root, "datasets", "built.csv"), row.names = FALSE)
  utils::write.csv(built[1:24, ], file.path(root, "datasets", "complete_cases.csv"), row.names = FALSE)
  suppressMessages(hvtiRutilities::study_setup(
    root, study = "Synthetic legacy study", study_tracker_id = 42L,
    umbrella = "Synthetic fixture", owner = "hvtiRtemplates tests",
    irb_number = "SYNTHETIC", cvir_no = "SYNTHETIC", adopt = TRUE, cleanup = FALSE, renv = FALSE
  ))
  suppressMessages(hvtiRutilities::register_data(
    root = root, file = "built.csv",
    role = "study", population = "Synthetic full cohort"
  ))
  suppressMessages(hvtiRutilities::register_data(
    root = root, file = "complete_cases.csv",
    dataset = "complete_cases", role = "named", population = "Synthetic complete cases"
  ))
  if (!is.null(kind)) {
    fixture <- testthat::test_path("fixtures-migration", kind)
    if (!dir.exists(fixture)) stop("Missing migration fixture: ", kind)
    entries <- list.files(fixture, full.names = TRUE, all.files = TRUE, no.. = TRUE)
    folder <- if (identical(kind, "dc-trends")) "graphs" else "descriptive"
    for (entry in entries) {
      destination <- if (dir.exists(entry)) {
        root
      } else if (grepl("[.](rtf|docx)$", entry, ignore.case = TRUE)) {
        file.path(root, "documents")
      } else if (basename(entry) == "review-markers.txt") {
        root
      } else {
        file.path(root, folder)
      }
      if (!file.copy(entry, destination, recursive = dir.exists(entry))) stop("Could not copy migration fixture: ", kind)
    }
  }
  root
}

.resolve_fixture_markers <- function(job, markers) {
  if (any(!grepl("EDIT: .+", markers)) || any(!grepl("#|<!--", markers))) {
    stop("Fixture review markers must declare complete source lines containing an EDIT: comment.")
  }
  lines <- readLines(job, warn = FALSE)
  if (any(!markers %in% lines)) stop("A declared fixture review marker was not found in the migrated job.")
  hits <- lines %in% markers
  lines[hits] <- gsub("EDIT:", "REVIEWED:", lines[hits], fixed = TRUE)
  writeLines(lines, job)
}

render_migrated_fixture <- function(kind, root = NULL) {
  mapping <- list(
    "dc-tables" = c(prefix = "dc", qualifier = "tables", source = "descriptive/dc.tables.sas"),
    "dc-gfup" = c(prefix = "dc", qualifier = "gfup", source = "descriptive/dc.gfup.sas"),
    "dc-trends" = c(prefix = "dc", qualifier = "trends", source = "graphs/dp.trends.sas"),
    # The fixture keeps its legacy name; a legacy EDA report now migrates to dc-eda.
    "dp-postage" = c(prefix = "dc", qualifier = "eda", source = "descriptive/dp.postage.qmd")
  )
  if (length(kind) != 1L || is.na(kind) || !kind %in% names(mapping)) stop("Unknown migration fixture.")
  spec <- mapping[[kind]]
  if (is.null(root)) root <- migration_study_fixture(kind, .local_envir = parent.frame())
  source <- file.path(root, spec[["source"]])
  optional <- function(extension) {
    path <- sub("[.][^.]+$", paste0(".", extension), source)
    if (file.exists(path)) path else NULL
  }
  references <- list.files(file.path(root, "documents"), pattern = "[.](rtf|docx)$",
                           full.names = TRUE, ignore.case = TRUE)
  job <- migrate_job(
    source, "cohort", "eda", spec[["prefix"]], spec[["qualifier"]],
    lst_path = optional("lst"), log_path = optional("log"),
    reference_path = if (length(references)) references else NULL, root = root
  )
  declarations <- testthat::test_path("fixtures-migration", kind, "review-markers.txt")
  if (file.exists(declarations)) .resolve_fixture_markers(job, readLines(declarations, warn = FALSE))
  if (identical(kind, "dc-gfup")) {
    # The fixture's iv_opyrs runs to 40, so the template's 1990 origin would place
    # operations in 2030, which hv_followup_panels() refuses; the figure tests use
    # 1980 for the same reason.
    lines <- readLines(job, warn = FALSE)
    lines[grep("^ORIGIN_YEAR <- ", lines)] <- "ORIGIN_YEAR <- 1980"
    lines[grep("^OPDATE <- ", lines)] <- "OPDATE <- NULL"
    writeLines(lines, job)
  }
  quarto::quarto_render(job, execute_dir = dirname(job), quiet = TRUE)
  list(
    root = root, job = job, report = sub("[.]qmd$", "-migration.md", job),
    outputs = list.files(root, pattern = "[.](html|docx|png)$", recursive = TRUE, full.names = TRUE)
  )
}

render_all_migration_fixtures <- function() {
  kinds <- c("dc-tables", "dc-gfup", "dc-trends", "dp-postage")
  # Keep all four roots alive in the caller's scope for artifact inspection.
  caller <- parent.frame()
  roots <- lapply(kinds, migration_study_fixture, .local_envir = caller)
  stats::setNames(Map(render_migrated_fixture, kinds, roots), kinds)
}

# Scaffold a dc-gfup job in a synthetic study and replace whole lines by pattern.
scaffold_gfup <- function(edits, .local_envir = parent.frame(), edit_built = identity) {
  root <- migration_study_fixture(NULL, .local_envir = .local_envir, edit_built = edit_built)
  job <- add_job("dc", "cohort", "eda", root = root, qualifier = "gfup")
  lines <- readLines(job, warn = FALSE)
  for (pattern in names(edits)) {
    hit <- grep(pattern, lines)
    if (length(hit) != 1L) stop("Expected one line matching ", pattern)
    lines[hit] <- edits[[pattern]]
  }
  writeLines(lines, job)
  list(root = root, job = job)
}

# Scaffold any <prefix>-<qualifier> job as cohort-eda in a synthetic study,
# replace whole lines by pattern, and optionally move it into a subfolder of
# its taxonomy folder, the layout that once broke image embedding.
scaffold_job <- function(prefix, qualifier, edits, kind = NULL, root = NULL, subfolder = NULL,
                         .local_envir = parent.frame()) {
  if (is.null(root)) root <- migration_study_fixture(kind, .local_envir = .local_envir)
  job <- add_job(prefix, "cohort", "eda", root = root, qualifier = qualifier)
  lines <- readLines(job, warn = FALSE)
  for (pattern in names(edits)) {
    hit <- grep(pattern, lines)
    if (length(hit) != 1L) stop("Expected one line matching ", pattern)
    lines[hit] <- edits[[pattern]]
  }
  if (!is.null(subfolder)) {
    unlink(job)
    job <- file.path(dirname(job), subfolder, basename(job))
    dir.create(dirname(job))
  }
  writeLines(lines, job)
  list(root = root, job = job)
}
# A bh job whose runner was copied from an archived runner text that differs from the current runner in one
# line, `hz_art <- hz_read$value`, and stamped with that text's hash; `edit` is applied to the runner after.
local_runner_from_archive <- function(edit = identity, sha = NULL, env = parent.frame()) {
  src <- system.file("runners", "bh-runner.R", package = "hvtiRtemplates")
  current <- readLines(src)
  base <- sub("^hz_art <- hz_read[$]value$", 'hz_art <- hz_read[["value"]]', current)
  text <- paste0(paste(base, collapse = "\n"), "\n")
  hash <- digest::digest(text, algo = "sha256", serialize = FALSE)
  history <- list(texts = stats::setNames(list(text), hash),
                  index = data.frame(template = "bh-runner.R", file = "inst/runners/bh-runner.R", version = "1.7.5",
                                     sha256 = hash, first = "2026-12-01T00:00:00-05:00",
                                     last = "2026-12-01T00:00:00-05:00"))
  archive <- withr::local_tempfile(fileext = ".rds", .local_envir = env)
  saveRDS(history, archive)
  withr::local_options(hvtiRtemplates.template_history = archive, .local_envir = env)
  job <- add_job("bh", "dead", "hz", root = migration_study_fixture(.local_envir = env), open = FALSE)
  runner <- sub("[.]qmd$", ".runner.R", job)
  lines <- readLines(runner)
  lines[[1L]] <- paste0("# hvtiRtemplates: bh-runner.R 1.7.5 sha256:", if (is.null(sha)) hash else sha)
  lines <- sub("^hz_art <- hz_read[$]value$", 'hz_art <- hz_read[["value"]]', lines)
  writeLines(edit(lines), runner)
  list(job = job, runner = runner)
}
