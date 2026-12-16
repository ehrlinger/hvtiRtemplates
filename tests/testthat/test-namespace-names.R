# Every file in R/ is sourced into one namespace, in collation order, so a name two files define at top level is
# not an error: the later file's definition silently replaces the earlier one. #851 did that to .iso_time(), and
# every render's run record became a number. This reads the source, which test_local() and devtools::test() run
# beside. An installed package keeps only the winning definition, so the test skips where R/ holds no .R files:
# under R CMD check there is no R/ beside the tests, and under covr R/ is the installed package's, with none.
#
# It sees definitions written `name <- function...`, `name = ...` or `name <<- ...` at top level, which is how every
# file in R/ defines its functions. It does not see assign(), definitions inside local({}), chained `a <- b <- ...`
# or a quoted name on the left; none is used in R/.

top_level_names <- function(file) {
  exprs <- parse(file, keep.source = FALSE)
  assigned <- vapply(exprs, function(e) {
    if (is.call(e) && length(e) == 3L && is.symbol(e[[1L]]) && as.character(e[[1L]]) %in% c("<-", "=", "<<-") &&
          is.symbol(e[[2L]])) {
      as.character(e[[2L]])
    } else {
      NA_character_
    }
  }, character(1))
  assigned[!is.na(assigned)]
}

test_that("no two files in R/ define the same top-level name", {
  dir <- testthat::test_path("..", "..", "R")
  files <- if (dir.exists(dir)) list.files(dir, pattern = "[.][Rr]$", full.names = TRUE) else character(0)
  testthat::skip_if(length(files) == 0L, "the package source's R/ is not beside the tests (R CMD check, covr)")
  defined <- lapply(files, top_level_names)
  where <- unique(data.frame(name = as.character(unlist(defined)), file = rep(basename(files), lengths(defined))))
  # The scan must find the definitions it exists to guard, or it passes on nothing.
  expect_gt(nrow(where), 500L)
  # A name defined twice in one file is that file's own business; only a name in two files is lost to collation.
  twice <- where[where$name %in% where$name[duplicated(where$name)], , drop = FALSE]
  twice <- twice[order(twice$name, twice$file), , drop = FALSE]
  expect_identical(nrow(twice), 0L,
                   label = paste(sprintf("%s in %s", twice$name, twice$file), collapse = "; "))
})
