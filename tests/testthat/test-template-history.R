# The archive of shipped template texts upgrade_job() finds a job's base in.
# See dev/specs/2026-10-22-upgrade-job-merge-design.md, decisions 2 and 3.

state <- function(version, date, ...) {
  files <- lapply(list(...), function(x) charToRaw(paste0(paste(x, collapse = "\n"), "\n")))
  list(version = version, date = date, files = files)
}

test_that("a bump commit that changes no template maps the text to both versions", {
  states <- list(
    state("1.0.0", "2026-10-01", "inst/templates/30_analyses/nb-boostmtree.qmd" = c("a", "b")),
    state("1.0.0", "2026-10-02", "inst/templates/30_analyses/nb-boostmtree.qmd" = c("a", "B")),
    state("1.0.1", "2026-10-03", "inst/templates/30_analyses/nb-boostmtree.qmd" = c("a", "B"))
  )
  h <- hvtiRtemplates:::.history_from_states(states)
  expect_identical(length(h$texts), 2L)
  ix <- h$index[order(h$index$version, h$index$first), ]
  expect_identical(ix$template, rep("nb.boostmtree", 3L))
  expect_identical(ix$version, c("1.0.0", "1.0.0", "1.0.1"))
  expect_identical(ix$sha256[[2L]], ix$sha256[[3L]])
  expect_identical(h$texts[[ix$sha256[[3L]]]], "a\nB\n")
})

test_that("a bump branch that merged main reads main's own commits, so main's text keeps its old version", {
  # main: a (1.0.0) -> m1 changes the text (1.0.0) -> m2. The bump branch: a -> bump (1.0.1) -> merge of m2.
  order <- c("a", "m1", "bump", "m2", "merge")
  on_head <- c("a", "bump", "merge")
  on_main <- c("a", "m1", "m2")
  expect_identical(hvtiRtemplates:::.history_walk(order, on_head, on_main), order)
  expect_identical(hvtiRtemplates:::.history_walk(order, on_head), on_head)
  states <- list(
    a = state("1.0.0", "2026-10-01", "inst/templates/20_distributions/hp.qmd" = "old"),
    m1 = state("1.0.0", "2026-10-02", "inst/templates/20_distributions/hp.qmd" = "new"),
    bump = state("1.0.1", "2026-10-03", "inst/templates/20_distributions/hp.qmd" = "old"),
    m2 = state("1.0.0", "2026-10-04", "inst/templates/20_distributions/hp.qmd" = "new"),
    merge = state("1.0.1", "2026-10-05", "inst/templates/20_distributions/hp.qmd" = "new")
  )
  new_sha <- digest::digest(charToRaw("new\n"), algo = "sha256", serialize = FALSE)
  walked <- hvtiRtemplates:::.history_from_states(states[hvtiRtemplates:::.history_walk(order, on_head, on_main)])
  first_parent_only <- hvtiRtemplates:::.history_from_states(states[on_head])
  found <- function(h) {
    vapply(hvtiRtemplates:::.base_candidates("hp", "1.0.0", NA, history = h, current = NULL), `[[`, "", "sha256")
  }
  expect_true(new_sha %in% found(walked))
  expect_false(new_sha %in% found(first_parent_only))
  expect_identical(sort(walked$index$version[walked$index$sha256 == new_sha]), c("1.0.0", "1.0.1"))
})

test_that("first and last are the earliest and latest times when the offsets differ", {
  # 01:30 at -04:00 is 05:30 UTC, before 01:10 at -05:00, 06:10 UTC; as strings they sort the other way.
  early <- "2026-11-01T01:30:00-04:00"
  late <- "2026-11-01T01:10:00-05:00"
  expect_true(late < early)
  h <- hvtiRtemplates:::.history_from_states(list(
    state("1.0.0", late, "inst/templates/20_distributions/hp.qmd" = "a"),
    state("1.0.0", early, "inst/templates/20_distributions/hp.qmd" = "a")
  ))
  expect_identical(h$index$first, early)
  expect_identical(h$index$last, late)
  # Two texts at one version are offered oldest first by time, not by string.
  h <- hvtiRtemplates:::.history_from_states(list(
    state("1.0.0", early, "inst/templates/20_distributions/hp.qmd" = "a"),
    state("1.0.0", late, "inst/templates/20_distributions/hp.qmd" = "b")
  ))
  got <- hvtiRtemplates:::.base_candidates("hp", "1.0.0", NA, history = h, current = NULL)
  expect_identical(vapply(got, function(x) paste(x$lines, collapse = ""), ""), c("a", "b"))
  # A date that is not ISO 8601 stops the build rather than leaving first and last unordered.
  expect_error(
    hvtiRtemplates:::.history_from_states(list(state("1.0.0", "yesterday", "inst/templates/20_distributions/hp.qmd" = "a"))),
    "not ISO 8601: yesterday"
  )
})

test_that("the shipped archive's texts hash to their keys and cover every current template", {
  h <- hvtiRtemplates:::.template_history()
  for (sha in names(h$texts)) {
    expect_identical(digest::digest(charToRaw(h$texts[[sha]]), algo = "sha256", serialize = FALSE), sha)
  }
  expect_true(all(h$index$sha256 %in% names(h$texts)))
  expect_true(all(c("template", "file", "version", "sha256", "first", "last") %in% names(h$index)))
})

test_that(".base_candidates(): a hash names one text, a version its texts oldest first", {
  states <- list(
    state("1.0.0", "2026-10-01", "inst/templates/10_descriptive/dc-general.qmd" = "old"),
    state("1.0.0", "2026-10-02", "inst/templates/10_descriptive/dc-general.qmd" = "newer"),
    state("1.0.1", "2026-10-03", "inst/templates/10_descriptive/dc-general.qmd" = "newest")
  )
  h <- hvtiRtemplates:::.history_from_states(states)
  sha <- h$index$sha256[h$index$version == "1.0.1"]
  exact <- hvtiRtemplates:::.base_candidates("dc.general", "1.0.1", sha, history = h)
  expect_identical(length(exact), 1L)
  expect_identical(exact[[1L]]$lines, "newest")
  both <- hvtiRtemplates:::.base_candidates("dc.general", "1.0.0", NA_character_, history = h)
  expect_identical(vapply(both, function(x) x$lines, ""), c("old", "newer"))
  expect_identical(hvtiRtemplates:::.base_candidates("dc.general", "0.9.0", NA_character_, history = h), list())
  expect_identical(hvtiRtemplates:::.base_candidates("dc.general", "1.0.1", strrep("0", 64L), history = h), list())
})

test_that(".base_candidates() finds the installed template when the archive predates it", {
  # The archive is rebuilt only at a bump, so a job scaffolded from `main` after
  # a template changed carries a hash the archive lacks; the installed file has it.
  h <- hvtiRtemplates:::.history_from_states(list(
    state("1.0.0", "2026-10-01", "inst/templates/10_descriptive/dc-general.qmd" = "old")
  ))
  text <- "installed\n"
  current <- list(sha256 = digest::digest(charToRaw(text), algo = "sha256", serialize = FALSE), text = text,
                  version = "1.0.0")
  exact <- hvtiRtemplates:::.base_candidates("dc.general", "1.0.0", current$sha256, history = h, current = current)
  expect_identical(length(exact), 1L)
  expect_identical(exact[[1L]]$lines, "installed")
  # By version alone, the installed text is the newest candidate, after the archived one.
  both <- hvtiRtemplates:::.base_candidates("dc.general", "1.0.0", NA_character_, history = h, current = current)
  expect_identical(vapply(both, function(x) x$lines, ""), c("old", "installed"))
  # A different version, or another hash, does not take it.
  expect_identical(hvtiRtemplates:::.base_candidates("dc.general", "0.9.0", NA_character_, history = h,
                                                     current = current), list())
  expect_identical(hvtiRtemplates:::.base_candidates("dc.general", "1.0.0", strrep("0", 64L), history = h,
                                                     current = current), list())
})

test_that(".current_template() hashes the installed file", {
  cur <- hvtiRtemplates:::.current_template("dc.general")
  expect_identical(cur$sha256, digest::digest(file = template_path("dc", "general"), algo = "sha256"))
  expect_null(hvtiRtemplates:::.current_template("no.such"))
})
