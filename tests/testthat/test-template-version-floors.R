# A template's own version check is the first thing a study author meets when a
# package is too old, so it must never ask for less than DESCRIPTION does. Below
# the floor, the check passes and the render fails later, on a call whose message
# names no version. One rule holds for every template: a check is at the floor or
# above it.

# The floors DESCRIPTION declares, keyed by package.
declared_floors <- function() {
  desc <- utils::packageDescription("hvtiRtemplates", fields = c("Imports", "Suggests"))
  deps <- trimws(unlist(strsplit(paste(unlist(desc), collapse = ","), ",")))
  deps <- deps[grepl(">=", deps, fixed = TRUE)]
  stats::setNames(sub(".*>=\\s*([0-9.-]+).*", "\\1", deps), trimws(sub("\\s*\\(.*", "", deps)))
}

# Every version check in the templates under `dir`: `packageVersion("pkg") < "v"`,
# and the `c("pkg", "v")` pairs of a `for (.floor in list(...))` loop.
template_version_checks <- function(dir) {
  files <- list.files(dir, "\\.qmd$", recursive = TRUE, full.names = TRUE)
  out <- lapply(files, function(f) {
    src <- readLines(f, warn = FALSE)
    direct <- regmatches(src, gregexpr('packageVersion\\("[A-Za-z0-9.]+"\\) < "[0-9.-]+"', src))
    # The whole list(...) call, however many lines it is wrapped over.
    blocks <- regmatches(paste(src, collapse = "\n"),
                         gregexpr("\\.floor in list\\((?:[^()]|\\([^()]*\\))*\\)", paste(src, collapse = "\n"), perl = TRUE))
    loops <- regmatches(unlist(blocks), gregexpr('c\\("[A-Za-z0-9.]+", *"[0-9.-]+"\\)', unlist(blocks)))
    hits <- c(unlist(direct), unlist(loops))
    if (length(hits) == 0L) return(NULL)
    data.frame(file = basename(f),
               package = sub('^[^"]*"([^"]+)".*$', "\\1", hits),
               version = sub('^.*"([0-9.-]+)"\\)?$', "\\1", hits))
  })
  do.call(rbind, out)
}

below_floor <- function(checks, floors) {
  checks <- checks[checks$package %in% names(floors), , drop = FALSE]
  low <- package_version(checks$version) < package_version(floors[checks$package])
  checks[low, , drop = FALSE]
}

test_that("no template checks a package below its DESCRIPTION floor", {
  floors <- declared_floors()
  checks <- template_version_checks(system.file("templates", package = "hvtiRtemplates"))
  # The scan must find the checks it exists to guard, or it passes on nothing.
  expect_gt(sum(checks$package %in% names(floors)), 50L)
  low <- below_floor(checks, floors)
  expect_identical(nrow(low), 0L,
                   label = paste(sprintf("%s checks %s %s", low$file, low$package, low$version), collapse = "; "))
})

test_that("the floor check fires on a template below the floor", {
  dir <- withr::local_tempdir()
  writeLines(c('if (utils::packageVersion("hvtiPlotR") < "2.0.0") stop("old")',
               'for (.floor in list(c("hvtiRtemplates", "0.0.1"),',
               '                   c("varPro", "1.0.0"))) {}',
               'if (utils::packageVersion("cluster") < "99.0.0") stop("above")'),
             file.path(dir, "xx.qmd"))
  low <- below_floor(template_version_checks(dir),
                     c(hvtiPlotR = "2.8.26", varPro = "3.3.0", cluster = "2.1.8"))
  expect_setequal(low$package, c("hvtiPlotR", "varPro"))
})

# A check at DESCRIPTION's floor stops with a message that says so. When the floor moves, every check moves with
# it, and a message reading "needs 2.8.29 for hv_group_palette()" would credit the new release with a feature an
# older one shipped. Naming the floor as the package floor keeps the message true whatever the feature's age.
test_that("a template's hvtiPlotR check at the package floor names it as the package floor", {
  floor <- declared_floors()[["hvtiPlotR"]]
  files <- list.files(system.file("templates", package = "hvtiRtemplates"), "\\.qmd$", recursive = TRUE, full.names = TRUE)
  msgs <- unlist(lapply(files, function(f) {
    src <- readLines(f, warn = FALSE)
    hit <- grep(paste0("needs hvtiPlotR >= ", gsub(".", "\\.", floor, fixed = TRUE), "\\b"), src, value = TRUE)
    if (length(hit)) paste0(basename(f), ": ", trimws(hit))
  }))
  expect_gt(length(msgs), 15L)
  bare <- msgs[!grepl(paste0(">= ", floor, " (the package floor)"), msgs, fixed = TRUE)]
  expect_identical(length(bare), 0L, label = paste(bare, collapse = "; "))
})
