# Every file in R/ is sourced into one namespace, in collation order, so a name two files define at top level is
# not an error: the later file's definition silently replaces the earlier one. #851 did that to .iso_time(), and
# every render's run record became a number. This reads the source, which test_local() and devtools::test() run
# beside; an installed package keeps only the winning definition, so R CMD check skips it.

top_level_names <- function(file) {
  exprs <- parse(file, keep.source = FALSE)
  assigned <- vapply(exprs, function(e) {
    if (is.call(e) && length(e) == 3L && as.character(e[[1L]]) %in% c("<-", "=", "<<-") && is.symbol(e[[2L]])) {
      as.character(e[[2L]])
    } else {
      NA_character_
    }
  }, character(1))
  assigned[!is.na(assigned)]
}

test_that("no two files in R/ define the same top-level name", {
  dir <- testthat::test_path("..", "..", "R")
  testthat::skip_if_not(dir.exists(dir), "the package source's R/ is not beside the tests (R CMD check)")
  files <- list.files(dir, pattern = "[.][Rr]$", full.names = TRUE)
  defined <- lapply(files, top_level_names)
  where <- data.frame(name = unlist(defined), file = rep(basename(files), lengths(defined)))
  # The scan must find the definitions it exists to guard, or it passes on nothing.
  expect_gt(nrow(where), 500L)
  twice <- where[where$name %in% where$name[duplicated(where$name)], , drop = FALSE]
  twice <- twice[order(twice$name, twice$file), , drop = FALSE]
  expect_identical(nrow(twice), 0L,
                   label = paste(sprintf("%s in %s", twice$name, twice$file), collapse = "; "))
})
