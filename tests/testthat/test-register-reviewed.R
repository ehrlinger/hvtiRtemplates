# Each refusal is a separate test so a regression names the gate it broke.
reg_study <- function(.local_envir = parent.frame()) {
  root <- tempfile("reg-study-")
  withr::defer(unlink(root, recursive = TRUE), envir = .local_envir)
  suppressMessages(hvtiRutilities::study_setup(root, study = "Synthetic", study_tracker_id = 42L, renv = FALSE))
  d <- data.frame(ccfid = 1:4, x = c(1, 2, 3, 4))
  utils::write.csv(d, file.path(root, "00_datasets", "built.csv"), row.names = FALSE)
  suppressMessages(hvtiRutilities::register_data(root = root, file = "built.csv", role = "study"))
  f <- file.path(hvtiRutilities::study_dir("datasets", root), "match_set.rds")
  saveRDS(transform(d, match = c(1L, 1L, 0L, 0L)), f)
  job <- file.path(root, "30_analyses", "cm.match.treatment.propensity.qmd")
  dir.create(dirname(job), showWarnings = FALSE)
  writeLines("", job)
  list(root = root, file = f, job = job, sha = digest::digest(f, algo = "sha256", file = TRUE))
}

reg_call <- function(s, ...) {
  args <- list(
    file = s$file, dataset = "match_set", in_path = s$job, partial = FALSE,
    checks_missing = character(), sha256 = s$sha, root = s$root, parents = "study"
  )
  # modifyList() would drop an override of NULL, which is what the "not a render" test passes.
  over <- list(...)
  args[names(over)] <- over
  do.call(hvtiRtemplates:::.register_reviewed, args)
}

test_that("outside a Quarto render nothing is registered", {
  s <- reg_study()
  expect_error(reg_call(s, in_path = NULL), "^register: this is not a Quarto render")
})

test_that("a partial render registers nothing", {
  s <- reg_study()
  expect_error(reg_call(s, partial = TRUE), "^register: this render is partial")
})

test_that("a render whose checks did not all run registers nothing, naming them", {
  s <- reg_study()
  expect_error(reg_call(s, checks_missing = c("check-ids", "check-match")), "check-ids, check-match")
})

test_that("with no draft report beside the job nothing is registered", {
  s <- reg_study()
  expect_error(reg_call(s), "^register: no draft report was found")
})

test_that("a draft report naming other bytes registers nothing", {
  s <- reg_study()
  writeLines(paste("sha256", strrep("0", 64)), sub("[.]qmd$", ".html", s$job))
  expect_error(reg_call(s), "^register: the draft report names other bytes")
})

test_that("a file rewritten after the render registers nothing", {
  s <- reg_study()
  writeLines(s$sha, sub("[.]qmd$", ".html", s$job))
  saveRDS(data.frame(ccfid = 9L), s$file)
  expect_error(reg_call(s), "^register: the file changed after this render wrote it")
})

test_that("a reviewed file is registered once, then as a new version", {
  s <- reg_study()
  writeLines(s$sha, sub("[.]qmd$", ".html", s$job))
  expect_identical(suppressMessages(reg_call(s)), "Registered as the named dataset match_set")
  expect_true("match_set" %in% names(hvtiRutilities::study_config(s$root, require_data = FALSE)$additional_datasets))
  expect_identical(suppressMessages(reg_call(s)), "Unchanged since the version registered: nothing to do")
})

test_that("a draft report in the project's output-dir is read too", {
  s <- reg_study()
  writeLines("project:\n  output-dir: _site", file.path(s$root, "_quarto.yml"))
  out <- file.path(s$root, "_site", "30_analyses")
  dir.create(out, recursive = TRUE)
  writeLines(s$sha, file.path(out, "cm.match.treatment.propensity.html"))
  withr::local_envvar(QUARTO_PROJECT_DIR = s$root)
  expect_identical(suppressMessages(reg_call(s)), "Registered as the named dataset match_set")
})

test_that("a dataset registered from another file is not updated from this one", {
  s <- reg_study()
  # match_set is already registered from a CSV; the reviewed file is the .rds this render wrote.
  csv <- file.path(dirname(s$file), "match_set.csv")
  utils::write.csv(data.frame(ccfid = 1:4, match = c(0L, 0L, 1L, 1L)), csv, row.names = FALSE)
  suppressMessages(hvtiRutilities::register_data(root = s$root, file = "match_set.csv", dataset = "match_set", role = "named"))
  writeLines(s$sha, sub("[.]qmd$", ".html", s$job))
  expect_error(reg_call(s), "^register: match_set is registered from match_set.csv, and this job wrote match_set.rds")
  expect_identical(hvtiRutilities::study_config(s$root, require_data = FALSE)$additional_datasets$match_set$built, "match_set.csv")
})

test_that("a registered dataset's parents must match this job's data selection", {
  s <- reg_study()
  writeLines(s$sha, sub("[.]qmd$", ".html", s$job))
  suppressMessages(reg_call(s))
  expect_error(reg_call(s, parents = c("study", "echo")),
               "^register: match_set was registered from study, and this job's data selection is echo, study")
  # "built" is a second name for "study", so the same selection spelled either way matches.
  expect_identical(suppressMessages(reg_call(s, parents = "built")), "Unchanged since the version registered: nothing to do")
})

# The study dataset, as bd registers it: dataset = "study" is _study.yml's `built`, not an additional dataset.
reg_first_study <- function(.local_envir = parent.frame()) {
  root <- tempfile("reg-first-")
  withr::defer(unlink(root, recursive = TRUE), envir = .local_envir)
  suppressMessages(hvtiRutilities::study_setup(root, study = "Synthetic", study_tracker_id = 42L, renv = FALSE))
  f <- file.path(hvtiRutilities::study_dir("datasets", root), "study_cohort.rds")
  saveRDS(data.frame(ccfid = 1:4, x = c(1, 2, 3, 4)), f)
  job <- file.path(root, "00_datasets", "bd.study.build.qmd")
  writeLines("", job)
  list(root = root, file = f, job = job, sha = digest::digest(f, algo = "sha256", file = TRUE))
}

test_that("the study dataset is registered as the study's, then as a new version of it", {
  s <- reg_first_study()
  writeLines(s$sha, sub("[.]qmd$", ".html", s$job))
  expect_identical(suppressMessages(reg_call(s, dataset = "study", parents = NULL)), "Registered as the study dataset")
  config <- hvtiRutilities::study_config(s$root, require_data = FALSE)
  expect_identical(config$built, "study_cohort.rds")
  expect_false("study" %in% names(config$additional_datasets))
  expect_identical(suppressMessages(reg_call(s, dataset = "study", parents = NULL)),
                   "Unchanged since the version registered: nothing to do")
  # A rebuild with other bytes, reviewed, is a new version of the study dataset.
  saveRDS(data.frame(ccfid = 1:5, x = c(1, 2, 3, 4, 5)), s$file)
  sha <- digest::digest(s$file, algo = "sha256", file = TRUE)
  writeLines(sha, sub("[.]qmd$", ".html", s$job))
  expect_identical(suppressMessages(reg_call(s, dataset = "study", parents = NULL, sha256 = sha)),
                   "Registered as a new version of the study dataset")
})

test_that("a study registered from another file is not updated from this one", {
  s <- reg_study()
  # The study is registered from built.csv; this render wrote match_set.rds.
  writeLines(s$sha, sub("[.]qmd$", ".html", s$job))
  expect_error(reg_call(s, dataset = "study", parents = NULL),
               "^register: study is registered from built.csv, and this job wrote match_set.rds")
  expect_identical(hvtiRutilities::study_config(s$root, require_data = FALSE)$built, "built.csv")
})
