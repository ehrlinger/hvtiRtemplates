# Two ways a template name retires, both driven by the catalog rather than by a
# name in the code. A template marked `deprecated_by` still ships and warns. A
# template listed under `renamed` is gone from disk, and its old name is an
# error naming the new one; jobs and legacy sources that carry the old name are
# still recognized. dp-eda and dp-trends were renamed dc-eda and dc-trends on
# 2026-10-10, and their old names warned until they were removed. dp-gfup, deprecated in favor of
# dc-gfup in 1.3.0, dp-postage, deprecated in favor of dp-eda in 1.2.3, and
# nb-boostmtree, deprecated in favor of nb-boostmtree_fit in 1.6.3, are removed.

# The value of `expr`, and every warning it raised, muffled.
caught_warnings <- function(expr) {
  caught <- list()
  value <- withCallingHandlers(expr, warning = function(w) {
    caught[[length(caught) + 1L]] <<- w
    invokeRestart("muffleWarning")
  })
  list(value = value, warnings = caught)
}

test_that("the catalog lists the four renames, and marks nothing deprecated", {
  renames <- hvtiRtemplates:::.template_renames()
  expect_identical(renames$from, c("dp-eda", "dp-trends", "vt-fit", "vt-explain"))
  expect_identical(renames$to, c("dc-eda", "dc-trends", "vt-survival_fit", "vt-survival_explain"))
  expect_identical(renames$from_folder, c("descriptive", "graphs", "analyses", "analyses"))
  shipped <- sub(".", "-", template_list()$name, fixed = TRUE)
  expect_true(all(renames$to %in% shipped))
  expect_false(any(renames$from %in% shipped))
  catalog <- template_catalog()
  marked <- catalog[!is.na(catalog$deprecated_by), ]
  expect_identical(nrow(marked), 0L)
})

test_that("an old name is an error naming the new one, from every entry point", {
  for (q in c("eda", "trends")) {
    for (name in list(c("dp", q), paste0("dp.", q), paste0("dp-", q))) {
      expect_error(do.call(template_path, as.list(name)),
                   paste0("^dp[.]", q, " was renamed dc[.]", q, "[.] Renamed on 2026-10-10.*upgrade_job\\(\\)[.]$"),
                   info = paste(name, collapse = " "))
    }
  }
  root <- migration_study_fixture(NULL)
  expect_error(add_job("dp.trends", "cohort", "eda", root = root), "dp[.]trends was renamed dc[.]trends")
  expect_error(add_job("dp", "cohort", "eda", root = root, qualifier = "eda"), "dp[.]eda was renamed dc[.]eda")
  expect_error(suppressMessages(open_job("dp", "other", "eda", root = root, qualifier = "trends")),
               "dp[.]trends was renamed dc[.]trends")
  # Nothing was written under either name.
  expect_length(list.files(root, "[.]qmd$", recursive = TRUE), 0L)
})

test_that("migrate_job() refuses an old name the caller passes, and maps one a legacy source carries", {
  root <- migration_study_fixture("dc-trends")
  source <- file.path(root, "graphs", "dp.trends.sas")
  expect_error(migrate_job(source, "cohort", "eda", "dp", "trends", root = root),
               "^migrate_job\\(\\): dp[.]trends was renamed dc[.]trends")
  expect_error(migrate_job(source, "cohort", "eda", prefix = "dp", root = root), "dp[.]trends was renamed dc[.]trends")
  expect_false(file.exists(file.path(root, "descriptive", "dc.trends.cohort.eda.qmd")))

  # The corpus names its trends jobs dp.trends.*, and always will: that name is
  # the source's, not the caller's, so it maps to dc-trends without a word.
  got <- caught_warnings(migrate_job(source, "cohort", "eda", root = root))
  expect_length(Filter(function(w) inherits(w, "hvtiRtemplates_deprecated"), got$warnings), 0L)
  expect_identical(normalizePath(got$value), normalizePath(file.path(root, "descriptive", "dc.trends.cohort.eda.qmd")))
  # The converter that ran is dc-trends's: the source's year rule reached the job.
  expect_true("dc_data$year <- floor(dc_data$iv_opyrs) + 1985" %in% readLines(got$value))
  # Naming only the qualifier leaves the prefix to the source's name, so it maps silently too.
  root <- migration_study_fixture("dc-trends")
  source <- file.path(root, "graphs", "dp.trends.sas")
  got <- caught_warnings(migrate_job(source, "cohort", "eda", qualifier = "trends", root = root))
  expect_length(Filter(function(w) inherits(w, "hvtiRtemplates_deprecated"), got$warnings), 0L)
  expect_identical(normalizePath(got$value), normalizePath(file.path(root, "descriptive", "dc.trends.cohort.eda.qmd")))
})

# A dp.trends job scaffolded before the rename sits in graphs/. Its name is the
# one study authors and saved outputs know, so it is opened, not duplicated.
test_that("an existing dp.trends job is opened under the new name, and never duplicated", {
  for (stem in c("dp.trends.cohort.eda", "cohort-eda-dp-trends")) {
    s <- list(root = migration_study_fixture(NULL))
    s$old <- file.path(s$root, "graphs", paste0(stem, ".qmd"))
    file.copy(template_path("dc.trends"), s$old)
    expect_message(opened <- open_job("dc", "cohort", "eda", root = s$root, qualifier = "trends"),
                   "already exists; opening it unchanged")
    expect_identical(normalizePath(opened), normalizePath(s$old), info = stem)
    expect_error(add_job("dc.trends", "cohort", "eda", root = s$root),
                 "already exists as '[^']*graphs/[^']*dp[.-]trends[^']*', under the template's name before it was renamed")
    expect_false(file.exists(file.path(s$root, "descriptive", "dc.trends.cohort.eda.qmd")), info = stem)
  }
  # A different set is a different job, and scaffolds in descriptive as usual.
  made <- suppressMessages(open_job("dc", "other", "eda", root = s$root, qualifier = "trends"))
  expect_identical(normalizePath(made), normalizePath(file.path(s$root, "descriptive", "dc.trends.other.eda.qmd")))
})

test_that("migrate_job() refuses to write a second copy of an existing dp.trends job", {
  root <- migration_study_fixture("dc-trends")
  old <- file.path(root, "graphs", "dp.trends.cohort.eda.qmd")
  file.copy(template_path("dc.trends"), old)
  expect_error(migrate_job(file.path(root, "graphs", "dp.trends.sas"), "cohort", "eda", "dc", "trends", root = root),
               "under the template's name before it was renamed")
  expect_false(file.exists(file.path(root, "descriptive", "dc.trends.cohort.eda.qmd")))
})

test_that("an existing dp.trends job in graphs still renders, with its figures embedded", {
  skip_on_cran()
  skip_if_not_installed("quarto")
  skip_if_not(quarto::quarto_available())
  # A migrated job carries real choices for the fixture's data. Moved to where
  # and as what a dp-trends job was scaffolded, it is the job a study holds.
  root <- migration_study_fixture("dc-trends")
  job <- migrate_job(file.path(root, "graphs", "dp.trends.sas"), "cohort", "eda", "dc", "trends", root = root)
  .resolve_fixture_markers(job, readLines(testthat::test_path("fixtures-migration", "dc-trends", "review-markers.txt")))
  old <- file.path(root, "graphs", "dp.trends.cohort.eda.qmd")
  expect_true(file.rename(job, old))
  quarto::quarto_render(old, execute_dir = dirname(old), quiet = TRUE)
  html <- sub("[.]qmd$", ".html", old)
  expect_true(file.exists(html))
  figures <- file.path(root, "graphs", "cohort-eda", c("dc-trends-hx_chf-all.png", "dc-trends-lvmassi-all.png"))
  expect_true(all(file.exists(figures)))
  # Each figure link resolved from graphs/, so each image was embedded.
  expect_gte(lengths(regmatches(paste(readLines(html, warn = FALSE), collapse = "\n"),
                                gregexpr("data:image/png;base64", paste(readLines(html, warn = FALSE), collapse = "\n")))), 2L)
  expect_true(file.exists(sub("[.]qmd$", ".provenance.json", old)))
})

test_that("dp-gfup is removed, and asking for it names dc.gfup", {
  root <- migration_study_fixture(NULL)
  calls <- list(quote(add_job("dp.gfup", "cohort", "eda", root = root)),
                quote(add_job("dp", "cohort", "eda", root = root, qualifier = "gfup")),
                quote(open_job("dp", "cohort", "eda", root = root, qualifier = "gfup")),
                quote(template_path("dp", "gfup")),
                quote(template_path("dp-gfup")))
  for (call in calls) {
    expect_error(eval(call), "dp.gfup was removed in 1.3.1; use dc.gfup, which draws the same goodness-of-follow-up panels",
                 fixed = TRUE, info = deparse(call))
  }
  expect_length(list.files(root, "gfup", recursive = TRUE), 0L)
  expect_false("dp.gfup" %in% template_list()$name)
  expect_false(file.exists(file.path(system.file("templates", package = "hvtiRtemplates"), "40_graphs", "dp-gfup.qmd")))
})

test_that("the removed dp-postage names dc.eda, and dt names bd", {
  root <- migration_study_fixture(NULL)
  for (call in list(quote(add_job("dp.postage", "cohort", "eda", root = root)),
                    quote(add_job("dp", "cohort", "eda", root = root, qualifier = "postage")),
                    quote(template_path("dp", "postage")))) {
    expect_error(eval(call), "dp.postage was removed in 1.3.1; use dc.eda with SECTIONS", fixed = TRUE, info = deparse(call))
  }
  expect_error(add_job("dt", "cohort", "check", root = root), "dt was removed in 1.5.5; its checks are the Checks section of bd",
               fixed = TRUE)
  expect_length(list.files(root, "postage", recursive = TRUE), 0L)
  expect_false("dp.postage" %in% template_list()$name)
})

test_that("a supported template does not warn", {
  root <- migration_study_fixture(NULL)
  expect_no_warning(template_path("dc", "eda"))
  expect_no_warning(template_path("dc.trends"))
  expect_no_warning(add_job("dc", "cohort", "eda", root = root, qualifier = "eda"))
})

test_that("the deprecation warning follows the catalog, whichever template it marks", {
  catalog <- template_catalog()
  catalog$deprecated_by[catalog$prefix == "ac"] <- "hz"
  catalog$deprecation_note[catalog$prefix == "ac"] <- "A test note."
  local_mocked_bindings(template_catalog = function() catalog)
  expect_warning(template_path("ac"), "ac is deprecated in favor of hz. A test note.", fixed = TRUE)
  catalog$deprecated_by <- NA_character_
  expect_no_warning(template_path("dc", "gfup"))
})

test_that("a rename follows the catalog's renamed list, whichever name it retires", {
  renames <- data.frame(from = "zz-gfup", to = "dc-gfup", from_folder = "graphs", note = "A test note.",
                        stringsAsFactors = FALSE)
  local_mocked_bindings(.template_renames = function() renames)
  expect_error(template_path("zz.gfup"), "zz.gfup was renamed dc.gfup. A test note.", fixed = TRUE)
  expect_error(template_path("dp.trends"), "unknown template: dp[.]trends[.] Qualified 'trends': dc[.]trends")
})

test_that("vt.fit and vt.explain stop with an error naming the survival templates", {
  root <- migration_study_fixture(NULL)
  for (stage in c("fit", "explain")) {
    expect_error(template_path("vt", stage), paste0("vt.", stage, " was renamed vt.survival_", stage, "."), fixed = TRUE)
    expect_error(add_job("vt", "dead", "vt", root = root, qualifier = stage, open = FALSE),
                 paste0("vt.", stage, " was renamed vt.survival_", stage, "."), fixed = TRUE)
    expect_error(open_job("vt", "dead", "vt", root = root, qualifier = stage),
                 paste0("vt.", stage, " was renamed vt.survival_", stage, "."), fixed = TRUE)
  }
})

test_that("nb-boostmtree is removed, and asking for it names what replaced it", {
  root <- migration_study_fixture(NULL)
  calls <- list(quote(add_job("nb.boostmtree", "lvef", "boost", root = root)),
                quote(add_job("nb", "lvef", "boost", root = root, qualifier = "boostmtree")),
                quote(open_job("nb", "lvef", "boost", root = root, qualifier = "boostmtree")),
                quote(template_path("nb", "boostmtree")),
                quote(template_path("nb-boostmtree")))
  for (call in calls) {
    expect_error(eval(call), "nb.boostmtree was removed in 1.7.0; use nb.boostmtree_fit for the fit and nb.boostmtree_explain",
                 fixed = TRUE, info = deparse(call))
  }
  expect_length(list.files(root, "boostmtree", recursive = TRUE), 0L)
  expect_false("nb.boostmtree" %in% template_list()$name)
  expect_false(file.exists(file.path(system.file("templates", package = "hvtiRtemplates"), "30_analyses", "nb-boostmtree.qmd")))
})

test_that("every removed name in the catalog errors with its own note", {
  removals <- hvtiRtemplates:::.template_removals()
  expect_setequal(removals$name, c("dp-gfup", "dp-postage", "dt", "nb-boostmtree"))
  expect_true(all(nzchar(removals$note)))
  # The folder is where open_job() looks for a job already written from it.
  expect_true(all(removals$folder %in% hvti_taxonomy()$folder))
  expect_true(all(grepl("^[0-9]+[.][0-9]+[.][0-9]+$", removals$version)))
  for (i in seq_len(nrow(removals))) {
    name <- sub("-", ".", removals$name[[i]], fixed = TRUE)
    expect_error(template_path(removals$name[[i]]),
                 paste0(name, " was removed in ", removals$version[[i]], "; ", removals$note[[i]]),
                 fixed = TRUE, info = name)
  }
})

test_that("the removal error follows the catalog, and a removed name is never a rename", {
  removals <- data.frame(name = "zz-gfup", version = "9.9.9", folder = "graphs", note = "use dc.gfup (a test note).",
                         stringsAsFactors = FALSE)
  local_mocked_bindings(.template_removals = function() removals)
  expect_error(template_path("zz.gfup"), "zz.gfup was removed in 9.9.9; use dc.gfup (a test note).", fixed = TRUE)
  # Without its entry the name is merely unknown: the note is what tells an author where to go.
  local_mocked_bindings(.template_removals = function() removals[0, ])
  expect_error(template_path("zz.gfup"), "unknown template: zz[.]gfup")
  # A removed name maps to nothing, so a job carrying it is never read as another template's.
  expect_false(any(hvtiRtemplates:::.template_renames()$from %in% hvtiRtemplates:::.template_removals()$name))
  # A name on disk is never refused as removed.
  on_disk <- data.frame(name = "dc-gfup", version = "9.9.9", folder = "descriptive", note = "x", stringsAsFactors = FALSE)
  local_mocked_bindings(.template_removals = function() on_disk)
  expect_no_error(template_path("dc.gfup"))
})

test_that("a removed list entry missing a field stops, naming the entry", {
  path <- withr::local_tempfile(fileext = ".json")
  writeLines('{"templates": [], "removed": [{"name": "zz-a", "version": "1.0.0", "folder": "graphs", "note": "x"},
             {"name": "zz-b", "version": "1.0.0", "note": "x"}]}', path)
  expect_error(hvtiRtemplates:::.template_removals(path), "removed entry 2 (name 'zz-b') needs one non-empty string for 'folder'",
               fixed = TRUE)
  writeLines('{"templates": [], "removed": [{"name": "zz-a", "version": ["1.0.0", "2.0.0"], "folder": "graphs", "note": "x"}]}',
             path)
  expect_error(hvtiRtemplates:::.template_removals(path), "removed entry 1 (name 'zz-a') needs one non-empty string for 'version'",
               fixed = TRUE)
})

# A job written from nb-boostmtree before its removal, in the study's analyses folder.
removed_nb_job <- function(root, name = "nb.boostmtree.lvef.boost.qmd") {
  job <- file.path(hvtiRutilities::study_dir("analyses", root = root), name)
  dir.create(dirname(job), recursive = TRUE, showWarnings = FALSE)
  writeLines(c("---", "title: x", "---", "", "<!-- hvtiRtemplates: nb.boostmtree 1.6.3 -->", "", "a study's edits"), job)
  job
}

test_that("open_job() opens a job already written from a removed template, as it stands", {
  for (name in c("nb.boostmtree.lvef.boost.qmd", "lvef-boost-nb-boostmtree.qmd")) {
    root <- migration_study_fixture(NULL)
    job <- removed_nb_job(root, name)
    before <- unname(tools::md5sum(job))
    expect_warning(out <- open_job("nb.boostmtree", "lvef", "boost", root = root),
                   "nb.boostmtree was removed in 1.7.0; use nb.boostmtree_fit", fixed = TRUE, class = "hvtiRtemplates_removed")
    expect_identical(normalizePath(out), normalizePath(job), info = name)
    expect_identical(unname(tools::md5sum(job)), before, info = name)
    expect_identical(list.files(dirname(job)), name, info = name)
    # Another set of the same template has no job, and is still refused.
    expect_error(open_job("nb.boostmtree", "lvef", "other", root = root), "nb.boostmtree was removed in 1.7.0", fixed = TRUE)
  }
  # Any other selection error keeps open_job()'s own prefix.
  expect_error(open_job("nb.boostmtree", "lvef", "boost", root = root, qualifier = "x"),
               "open_job(): template selection: name the template by its full name", fixed = TRUE)
})

test_that("import_job() refuses a removed template's job and says it still renders where it is", {
  from <- migration_study_fixture(NULL)
  to <- migration_study_fixture(NULL)
  job <- removed_nb_job(from)
  expect_error(import_job(job, root = to), "nb.boostmtree was removed in 1.7.0", fixed = TRUE)
  expect_error(import_job(job, root = to), "cannot import this job; render it in its own study", fixed = TRUE)
  expect_length(list.files(to, "boostmtree", recursive = TRUE), 0L)
})

test_that("upgrade_job() on a job from a removed template stops with the note and leaves the job alone", {
  root <- migration_study_fixture(NULL)
  dir.create(file.path(root, "analyses"), showWarnings = FALSE)
  job <- file.path(root, "analyses", "nb.boostmtree.lvef.boost.qmd")
  writeLines(c("---", "title: x", "---", "", "<!-- hvtiRtemplates: nb.boostmtree 1.6.3 -->", "", "a study's edits"), job)
  before <- unname(tools::md5sum(job))
  expect_error(upgrade_job(job), "nb.boostmtree was removed in 1.7.0", fixed = TRUE)
  expect_identical(unname(tools::md5sum(job)), before)
  expect_identical(list.files(dirname(job)), basename(job))
})

test_that("migrate_job() writes a deprecated template's source from its replacement, with the note", {
  catalog <- template_catalog()
  at <- catalog$prefix == "rfc" & !is.na(catalog$qualifier) & catalog$qualifier == "fit"
  catalog$deprecated_by[at] <- "rfr-fit"
  catalog$deprecation_note[at] <- "A test note."
  local_mocked_bindings(template_catalog = function() catalog)
  root <- migration_study_fixture(NULL)
  dir.create(file.path(root, "analyses"), showWarnings = FALSE)
  source <- file.path(root, "analyses", "rfc.fit.lvef.sas")
  writeLines(c("* rfc fit job;", "data a; set b; run;"), source)
  got <- caught_warnings(migrate_job(source, "lvef", "boost", prefix = "rfc", qualifier = "fit", root = root))
  dep <- Filter(function(w) inherits(w, "hvtiRtemplates_deprecated"), got$warnings)
  expect_length(dep, 1L)
  expect_match(conditionMessage(dep[[1L]]), "written from rfr.fit instead. A test note.", fixed = TRUE)
  expect_match(basename(got$value), "^rfr[.]fit[.]lvef[.]boost[.]qmd$")
})
