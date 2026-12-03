# upgrade_job()'s split of a vt-fit job written before eligibility had a job of its own
# (vt-eligibility, 2026-12-02). The old jobs are copied from main's template as it stood
# then, fixtures-upgrade/vt-fit-v1.6.3.qmd, with a study's choices made in them.

old_vt_job <- function(root, edits = list()) {
  lines <- readLines(testthat::test_path("fixtures-upgrade", "vt-fit-v1.6.3.qmd"), warn = FALSE)
  edits <- c(list(
    "^SUBJECT <- " = 'SUBJECT <- "morph"',
    "^ARM <- " = 'ARM <- "treatment"                          # the treatment arm.',
    "^ELIGIBILITY <- " = 'ELIGIBILITY <- c("gower", "isolation")',
    "^GOWER_REFERENCE <- " = "GOWER_REFERENCE <- 0.99",
    "^ISOLATION_CUTOFF <- " = "ISOLATION_CUTOFF <- 0.975",
    "^AGE_CAP <- " = "AGE_CAP <- c(age = 90)",
    "^PREDICTORS <- " = 'PREDICTORS <- c("age", "female",\n                "lvmassi")               # used when VP_SET is NULL.',
    "^NTREE <- " = "NTREE <- 500",
    "^SEED <- " = "SEED <- 7"
  ), edits)
  for (pattern in names(edits)) {
    i <- grep(pattern, lines)
    stopifnot(length(i) == 1L)
    lines[i] <- edits[[pattern]]
  }
  path <- file.path(root, "analyses", "vt.fit.morph.vt.qmd")
  writeLines(unlist(strsplit(lines, "\n", fixed = TRUE)), path)
  path
}

# As in test-upgrade-job.R: the one archived file matching the job's stem.
archived <- function(job, suffix) {
  f <- Sys.glob(file.path(dirname(job), "_archive", paste0(sub("[.]qmd$", "", basename(job)), ".*", suffix)))
  stopifnot(length(f) == 1L)
  f
}
upgrade_report <- function(job) archived(job, "-upgrade.md")
choice_line <- function(lines, name) grep(paste0("^", name, "\\s*<- "), lines, value = TRUE)
marked_above <- function(lines, name) {
  i <- grep(paste0("^", name, "\\s*<- "), lines)
  grepl(paste0("ED", "IT", ":"), lines[[i - 1L]], fixed = TRUE)
}
expect_chunks_parse <- function(lines) {
  chunks <- .qmd_chunks(lines)
  for (k in seq_len(nrow(chunks))) {
    testthat::expect_no_error(parse(text = lines[(chunks$open[[k]] + 1L):(chunks$close[[k]] - 1L)]))
  }
}

test_that("an old vt-fit job splits: its eligibility choices go to a vt-eligibility job beside it", {
  root <- migration_study_fixture()
  path <- old_vt_job(root)
  before <- readLines(path)
  expect_message(job <- upgrade_job(path, open = FALSE), "render it first", fixed = TRUE)
  fit <- readLines(job)
  elig_path <- file.path(root, "analyses", "vt.eligibility.morph.vt.qmd")
  expect_true(file.exists(elig_path))
  elig <- readLines(elig_path)

  # The eligibility job carries each eligibility choice and the shared ones, with their values.
  expect_identical(choice_line(elig, "ELIGIBILITY"), 'ELIGIBILITY <- c("gower", "isolation")')
  expect_identical(choice_line(elig, "GOWER_REFERENCE"), "GOWER_REFERENCE <- 0.99")
  expect_identical(choice_line(elig, "ISOLATION_CUTOFF"), "ISOLATION_CUTOFF <- 0.975")
  expect_identical(choice_line(elig, "AGE_CAP"), "AGE_CAP <- c(age = 90)")
  expect_identical(choice_line(elig, "ARM"), 'ARM <- "treatment"                          # the treatment arm.')
  # A carried choice keeps the template's own trailing comment, as every upgrade does.
  expect_match(choice_line(elig, "SEED"), "^SEED <- 7\\s")
  expect_identical(grep("^(SUBJECT|TYPE)\\s+<- ", elig, value = TRUE), c('SUBJECT <- "morph"', 'TYPE    <- "vt"'))
  # vt-fit judged on PREDICTORS when ELIGIBILITY_VARS was NULL, so they become the variables, under a marker.
  i <- grep("^ELIGIBILITY_VARS <- ", elig)
  expect_length(i, 1L)
  expect_identical(elig[i:(i + 1L)], c('ELIGIBILITY_VARS <- c("age", "female",', '                "lvmassi")'))
  expect_true(marked_above(elig, "ELIGIBILITY_VARS"))
  # NTREE grew the propensity forest the comparison used, so it becomes PS_NTREE.
  expect_identical(choice_line(elig, "PS_NTREE"), "PS_NTREE <- 500")
  # Nothing only vt-fit has lands in the eligibility job, placed or commented.
  expect_length(grep("^#?\\s*(TIME|STATUS|NTREE|HORIZON|PREDICTORS) <- ", elig), 0L)

  # The vt-fit job keeps its own choices, drops the eligibility ones, and reads the set under a marker.
  expect_match(choice_line(fit, "NTREE"), "^NTREE <- 500\\s")
  expect_identical(grep("^PREDICTORS <- ", fit, value = TRUE), 'PREDICTORS <- c("age", "female",')
  expect_length(grep("^#?\\s*(ELIGIBILITY|COMBINE|GOWER_REFERENCE|ISOLATION_CUTOFF|AGE_CAP|ORDINAL) <- ", fit), 0L)
  expect_identical(choice_line(fit, "ELIG_SET"), 'ELIG_SET <- "morph-vt"')
  expect_true(marked_above(fit, "ELIG_SET"))

  # The upgraded job takes vt-fit's new name, vt-survival_fit, in the same folder; the old job is
  # archived whole under its own name, and the report under the job it became has the split.
  expect_identical(basename(job), "vt.survival_fit.morph.vt.qmd")
  expect_identical(basename(dirname(job)), "analyses")
  expect_false(file.exists(path))
  expect_identical(readLines(archived(path, ".pre-upgrade")), before)
  report <- readLines(upgrade_report(job))
  expect_true("## Split" %in% report)
  expect_true(any(grepl("vt.eligibility.morph.vt.qmd", report, fixed = TRUE)))
  expect_chunks_parse(fit)
  expect_chunks_parse(elig)
})

test_that("a vt-fit job that judged eligibility alone becomes the vt-eligibility job", {
  root <- migration_study_fixture()
  path <- old_vt_job(root, list("^TIME <- " = "TIME <- NULL", "^STATUS <- " = "STATUS <- NULL"))
  expect_message(job <- upgrade_job(path, open = FALSE), "no vt-survival_fit job was written", fixed = TRUE)
  expect_identical(basename(job), "vt.eligibility.morph.vt.qmd")
  expect_false(file.exists(path))
  expect_length(list.files(file.path(root, "analyses"), pattern = "^vt[.](survival_)?fit"), 0L)
  elig <- readLines(job)
  expect_identical(choice_line(elig, "ELIGIBILITY"), 'ELIGIBILITY <- c("gower", "isolation")')
  expect_true(marked_above(elig, "ELIGIBILITY_VARS"))
  expect_length(grep("^#?\\s*(TIME|STATUS) <- ", elig), 0L)
  # The old job is archived under its own name; the report under the job it became.
  expect_true(file.exists(archived(path, ".pre-upgrade")))
  expect_true(any(grepl("judged eligibility alone", readLines(upgrade_report(job)), fixed = TRUE)))
  expect_chunks_parse(elig)
})

test_that("a screen in VP_SET stays the eligibility job's variable source", {
  root <- migration_study_fixture()
  path <- old_vt_job(root, list("^VP_SET <- " = 'VP_SET <- "dead-vp"'))
  upgrade_job(path, open = FALSE)
  elig <- readLines(file.path(root, "analyses", "vt.eligibility.morph.vt.qmd"))
  expect_identical(choice_line(elig, "VP_SET"), 'VP_SET <- "dead-vp"')
  expect_identical(choice_line(elig, "ELIGIBILITY_VARS"), "ELIGIBILITY_VARS <- NULL")
  expect_true(marked_above(elig, "ELIGIBILITY_VARS"))
})

test_that("an ELIGIBILITY_VARS the job named is carried as it was, with no marker added", {
  root <- migration_study_fixture()
  path <- old_vt_job(root, list("^ELIGIBILITY_VARS <- " = 'ELIGIBILITY_VARS <- c("age", "bmi")'))
  upgrade_job(path, open = FALSE)
  elig <- readLines(file.path(root, "analyses", "vt.eligibility.morph.vt.qmd"))
  expect_identical(choice_line(elig, "ELIGIBILITY_VARS"), 'ELIGIBILITY_VARS <- c("age", "bmi")')
  expect_length(grep("upgrade_job() set this", elig[seq_len(grep("^ELIGIBILITY_VARS <- ", elig))], fixed = TRUE), 0L)
})

test_that("an existing vt-eligibility job stops the split, and nothing moves", {
  root <- migration_study_fixture()
  path <- old_vt_job(root)
  taken <- file.path(root, "analyses", "vt.eligibility.morph.vt.qmd")
  writeLines("mine", taken)
  before <- readLines(path)
  expect_error(upgrade_job(path, open = FALSE), "eligibility choices of this vt-fit job have nowhere to go", fixed = TRUE)
  expect_identical(readLines(path), before)
  expect_identical(readLines(taken), "mine")
  expect_false(dir.exists(file.path(root, "analyses", "_archive")))
})

test_that("a current vt-survival_fit job upgrades as one job", {
  root <- migration_study_fixture()
  job <- add_job("vt", "morph", "vt", root = root, qualifier = "survival_fit", open = FALSE)
  expect_message(upgrade_job(job, open = FALSE), "already current with its template; nothing changed", fixed = TRUE)
  expect_false(file.exists(file.path(root, "analyses", "vt.eligibility.morph.vt.qmd")))
})
