# template_list() keeps the list it builds until a template or the catalog changes. Kept on CRAN: it is cheap, and
# test-templates.R, which checks the list itself, is not.

test_that("the template list is kept until a template changes, even by an edit that keeps size and time", {
  ns <- asNamespace("hvtiRtemplates")
  cache <- ns$.template_list_cache
  saved <- as.list(cache)
  withr::defer({
    rm(list = ls(cache), envir = cache)
    list2env(saved, envir = cache)
  })
  dir <- withr::local_tempdir()
  installed <- system.file("templates", package = "hvtiRtemplates")
  from <- list.files(installed, pattern = "[.]qmd$", full.names = TRUE, recursive = TRUE)[1:2]
  file.copy(from, dir)
  catalog <- file.path(dir, "templates.json")
  file.copy(system.file("extdata", "templates.json", package = "hvtiRtemplates"), catalog)

  first <- ns$.cached_template_list(dir, catalog)
  expect_identical(first$file, sort(file.path(dir, basename(from))))
  key <- cache$key
  expect_identical(ns$.cached_template_list(dir, catalog), first)
  expect_identical(cache$key, key)

  # One byte changed, the size and modification time put back, as `cp -p` or `rsync -t` can leave them.
  target <- file.path(dir, basename(from[[1L]]))
  when <- file.mtime(target)
  bytes <- readBin(target, "raw", file.size(target))
  bytes[[1L]] <- if (bytes[[1L]] == as.raw(0x41)) as.raw(0x42) else as.raw(0x41)
  writeBin(bytes, target)
  Sys.setFileTime(target, when)
  expect_identical(file.mtime(target), when)
  ns$.cached_template_list(dir, catalog)
  expect_false(identical(cache$key, key))

  # A template added or removed is seen too.
  key <- cache$key
  unlink(target)
  expect_identical(nrow(ns$.cached_template_list(dir, catalog)), 1L)
  expect_false(identical(cache$key, key))
})
