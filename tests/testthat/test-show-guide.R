# show_guide() decides whether a job's "How to read this" notes appear. The
# design is dev/specs/2026-12-12-report-guide-design.md.

guide_root <- function(lines = NULL, .local_envir = parent.frame()) {
  root <- withr::local_tempdir(.local_envir = .local_envir)
  writeLines(c("study_name: synthetic", lines), file.path(root, "_study.yml"))
  root
}

test_that("draft, and no key at all, follow the render: shown in a draft, dropped in a final render", {
  for (lines in list(NULL, "report_guide: draft")) {
    root <- guide_root(lines)
    withr::with_envvar(c(HVTI_TEMPLATE_STRICT = NA), expect_true(show_guide(root)))
    withr::with_envvar(c(HVTI_TEMPLATE_STRICT = "1"), expect_false(show_guide(root)))
    withr::with_envvar(c(HVTI_TEMPLATE_STRICT = "false"), expect_true(show_guide(root)))
  }
})

test_that("always and never override the render", {
  always <- guide_root("report_guide: always")
  never <- guide_root("report_guide: never")
  for (strict in c(NA, "1")) {
    withr::with_envvar(c(HVTI_TEMPLATE_STRICT = strict), {
      expect_true(show_guide(always))
      expect_false(show_guide(never))
    })
  }
})

test_that("a value other than draft, always or never stops and names the three", {
  expect_error(show_guide(guide_root("report_guide: sometimes")), "draft, always or never")
  # YAML reads a bare no as FALSE; that is not one of the three either.
  expect_error(show_guide(guide_root("report_guide: no")), "draft, always or never")
  expect_error(show_guide(guide_root(c("report_guide:", "  - draft", "  - never"))), "draft, always or never")
})

test_that("a root with no _study.yml gets the draft default", {
  root <- withr::local_tempdir()
  withr::with_envvar(c(HVTI_TEMPLATE_STRICT = NA), expect_true(show_guide(root)))
  withr::with_envvar(c(HVTI_TEMPLATE_STRICT = "1"), expect_false(show_guide(root)))
})

test_that("root must be one path", {
  expect_error(show_guide(c("a", "b")), "one path")
  expect_error(show_guide(NA_character_), "one path")
  expect_error(show_guide(1), "one path")
})

test_that("only the report_guide key counts, and a _study.yml that is not key: value pairs stops", {
  withr::with_envvar(c(HVTI_TEMPLATE_STRICT = NA), expect_true(show_guide(guide_root("report_guidelines: never"))))
  root <- withr::local_tempdir()
  writeLines("just one word", file.path(root, "_study.yml"))
  expect_error(show_guide(root), "key: value pairs")
})

test_that("a _study.yml written as a YAML list stops rather than reading as no key", {
  root <- withr::local_tempdir()
  writeLines("- report_guide: never", file.path(root, "_study.yml"))
  expect_error(show_guide(root), "key: value pairs")
})

test_that("a _study.yml that is not valid YAML stops with a message naming the file", {
  root <- withr::local_tempdir()
  writeLines(c("study_name: a: b", "report_guide: never"), file.path(root, "_study.yml"))
  expect_error(show_guide(root), "is not valid YAML")
})

test_that("a bare yes or no says that YAML read it as a logical", {
  expect_error(show_guide(guide_root("report_guide: no")), "as a logical")
})
