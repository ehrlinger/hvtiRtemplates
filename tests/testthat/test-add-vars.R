test_that("add_vars() writes the study's R/vars.R and refuses to overwrite it", {
  root <- withr::local_tempdir()
  suppressMessages(hvtiRutilities::study_setup(root, "Vars", 1L, adopt = TRUE, cleanup = FALSE, renv = FALSE))
  path <- add_vars(root)
  expect_identical(path, file.path(root, "R", "vars.R"))
  expect_true(file.exists(path))
  writeLines("# edited", path)
  expect_error(add_vars(root), "already exists.*never overwritten")
  expect_identical(readLines(path), "# edited")
})

test_that("the vars.R template defines vars_transforms() and vars(), and marks its study line", {
  path <- system.file("study", "vars.R", package = "hvtiRtemplates", mustWork = TRUE)
  env <- new.env()
  sys.source(path, envir = env)
  expect_true(is.function(env$vars_transforms))
  expect_true(is.function(env$vars_all))
  expect_length(grep("EDIT:", readLines(path)), 1L)
})

test_that("the template's pieces run through read_job_data(vars =)", {
  # 0.3.8 is the first with transform_ln(), and the Suggests floor.
  skip_if_not_installed("hvtiRdatabuild", "0.3.8")
  root <- withr::local_tempdir()
  suppressMessages(hvtiRutilities::study_setup(root, "Vars", 1L, adopt = TRUE, cleanup = FALSE, renv = FALSE))
  d <- data.frame(ccfid = 1:4, age = c(50, 60, NA, 70))
  utils::write.csv(d, file.path(hvtiRutilities::study_dir("datasets", root), "built.csv"), row.names = FALSE)
  suppressMessages(hvtiRutilities::register_data(root = root, file = "built.csv"))
  cfg <- hvtiRutilities::study_config(start = root)
  sys.source(add_vars(root), envir = environment())
  out <- read_job_data(cfg, id_col = "ccfid", where = quote(age >= 55), vars = "vars_all")
  expect_equal(out$data$age_ln, log(c(60, 70)))
  expect_match(out$record$value[out$record$step == "Vars"], "transform_ln\\(`age`, scale = 1, offset = 0\\) -> `age_ln`, 3 set")
})

test_that("add_vars() stamps R/vars.R as add_job() stamps a job, on R comment lines", {
  root <- withr::local_tempdir()
  suppressMessages(hvtiRutilities::study_setup(root, "Vars", 1L, adopt = TRUE, cleanup = FALSE, renv = FALSE))
  local_mocked_bindings(.github_spec = function(p) paste0("ehrlinger/hvtiRtemplates@", strrep("c", 40L)))
  lines <- readLines(add_vars(root))
  src <- system.file("study", "vars.R", package = "hvtiRtemplates")
  stamp <- hvtiRtemplates:::.read_stamp(lines, r = TRUE)
  expect_identical(stamp[c("line", "template", "sha256")],
                   list(line = 1L, template = "vars.R", sha256 = digest::digest(file = src, algo = "sha256")))
  expect_identical(hvtiRtemplates:::.read_install(lines, r = TRUE)$sha, strrep("c", 40L))
  expect_identical(lines[-(1:2)], readLines(src))
})
