# The one file in the job folder's _archive/ that matches, by the job's stem;
# upgrade_job() names both files <stem>.<stamp>.
archived <- function(job, suffix) {
  f <- Sys.glob(file.path(dirname(job), "_archive", paste0(sub("[.]qmd$", "", basename(job)), ".[0-9]*", suffix)))
  stopifnot(length(f) == 1L)
  f
}
upgrade_report <- function(job) archived(job, "-upgrade.md")

# As though the template had moved since the job was written: an upgrade then
# has something to change, whichever release the suite runs on.
local_template_moved <- function(env = parent.frame()) {
  real <- hvtiRtemplates:::.upgrade_lines
  moves <- 0L
  testthat::local_mocked_bindings(.upgrade_lines = function(old, new, ...) {
    moves <<- moves + 1L
    upgraded <- real(old, new, ...)
    upgraded$lines <- c(upgraded$lines, paste("<!-- moved", moves, "-->"))
    upgraded
  }, .package = "hvtiRtemplates", .env = env)
}

# An rfs-fit job copied from the v1.3.0 template, before #303 folded its four
# setup chunks into one, with a study's choices made in it.
old_rfs_job <- function(root) {
  lines <- readLines(testthat::test_path("fixtures-upgrade", "rfs-fit-v1.3.0.qmd"), warn = FALSE)
  edits <- c(
    # Resolved: the marker above DATASET is deleted, as an analyst would.
    "^# EDIT: the registered dataset" = "# the registered dataset this job reads.",
    "^DATASET <- " = 'DATASET <- "built_r"',
    # Unresolved: PREDICTORS keeps its marker, and spans two lines.
    "^PREDICTORS <- " = 'PREDICTORS <- c("age", "female",\n                "lvmassi")',
    "^NTREE <- " = "NTREE <- 250",
    # A choice the current template does not have.
    "^SEED\\s+<- " = "SEED  <- 7\nOLD_KNOB <- 3"
  )
  for (pattern in names(edits)) {
    i <- grep(pattern, lines)
    stopifnot(length(i) == 1L)
    lines[i] <- edits[[pattern]]
  }
  # An analyst-added chunk.
  lines <- c(lines, "", "```{r}", "#| label: my-checks", "stopifnot(TRUE)", "```")
  path <- file.path(root, "analyses", "dead-rfs-rfs-fit.qmd")
  writeLines(unlist(strsplit(lines, "\n", fixed = TRUE)), path)
  path
}

test_that("choices are read from header-labeled chunks, beside calls that are not assignments", {
  lines <- c("```{r edit-study-choices, echo = FALSE}", "utils::head(1)", "DATASET <- \"x\"", "```",
             "```{r echo = FALSE}", "KEEP <- 1", "```")
  ch <- .job_choices(lines)
  expect_identical(ch$name, "DATASET")
  expect_identical(.qmd_chunks(lines)$label, c("edit-study-choices", NA))
})

test_that("an edit chunk that does not parse stops the upgrade rather than dropping its choices", {
  lines <- c("```{r}", "#| label: edit-study-choices", "DATASET <- (", "```")
  expect_error(.job_choices(lines), "does not parse")
})

test_that("a dangling link where the job would go is refused, and nothing is written through it", {
  skip_on_os("windows")
  root <- migration_study_fixture()
  path <- old_rfs_job(root)
  outside <- file.path(withr::local_tempdir(), "escaped.qmd")
  file.symlink(outside, file.path(root, "analyses", "rfs.fit.dead.rfs.qmd"))
  expect_error(upgrade_job(path), "another copy of this job")
  expect_false(file.exists(outside))
  expect_true(file.exists(path))
})

test_that("choices are read from four-backtick fences and quoted labels", {
  old <- c("````{r}", "#| label: \"edit-study-choices\"", "DATASET <- \"chosen\"", "````")
  new <- c("```{r}", "#| label: edit-study-choices", "DATASET <- \"built\"", "```")
  expect_identical(.upgrade_lines(old, new)$lines[[3L]], "DATASET <- \"chosen\"")
})

test_that("a marker still open in the old job stays open when the template has none there", {
  token <- paste0("ED", "IT", ":")
  old <- c("```{r}", "#| label: edit-study-choices", paste("#", token, "pick a seed"), "SEED <- 7", "```")
  new <- c("```{r}", "#| label: edit-study-choices", "SEED <- 1", "```")
  out <- .upgrade_lines(old, new)$lines
  i <- grep("^SEED <- 7$", out)
  expect_true(grepl(token, out[[i - 1L]], fixed = TRUE))
})

test_that("a lower-case choice in edit-study-choices is carried when the template has it", {
  # Asked 2026-12-10: upgrading an hz job put the template's phases and theta0 back.
  old <- c("```{r}", "#| label: edit-study-choices", "phases <- list(early = 2)", "theta0 <- c(a = 5,", "  b = 6)",
           "stray <- 1", ".hidden <- 9", "DATASET <- \"x\"", "```",
           "```{r}", "#| label: edit-start", "theta0 <- theta0 * 2", "```")
  new <- c("```{r}", "#| label: edit-study-choices", "phases <- list(early = 1)", "theta0 <- c(a = 1, b = 1)",
           ".hidden <- 0", "fresh <- 0", "DATASET <- \"built\"", "```",
           "```{r}", "#| label: edit-start", "theta0 <- theta0 * 3", "```")
  u <- .upgrade_lines(old, new)
  expect_identical(u$lines[3:5], c("phases <- list(early = 2)", "theta0 <- c(a = 5,", "  b = 6)"))
  expect_true(".hidden <- 0" %in% u$lines)
  expect_true("fresh <- 0" %in% u$lines)
  # Only the study-choices chunk reads lower case: edit-start is still code.
  expect_true("theta0 <- theta0 * 3" %in% u$lines)
  # A lower-case name only one side has is code, not a choice set aside.
  expect_false(any(grepl("stray", u$lines, fixed = TRUE)))
  expect_identical(sort(u$carried), c("DATASET", "phases", "theta0"))
  expect_identical(nrow(u$unplaced), 0L)
  expect_identical(u$new, character())
  # A runner reads upper case only.
  r <- .upgrade_runner_lines(c("fit <- 2", "N <- 3"), c("fit <- 1", "N <- 1"))
  expect_identical(r$lines, c("fit <- 1", "N <- 3"))
})

test_that("two statements on one line carry only the choice the template has", {
  token <- paste0("ED", "IT", ":")
  old <- c("```{r}", "#| label: edit-study-choices", "NTREE <- 250; OLD_KNOB <- 3", "```")
  new <- c("```{r}", "#| label: edit-study-choices", "NTREE <- 1000", "```")
  u <- .upgrade_lines(old, new)
  expect_identical(u$lines[[3L]], "NTREE <- 250")
  expect_false(any(grepl("^OLD_KNOB", u$lines)))
  expect_true("# OLD_KNOB <- 3" %in% u$lines)
  expect_identical(u$unplaced$name, "OLD_KNOB")
  expect_true(any(grepl(token, u$lines, fixed = TRUE)))
})

test_that("a choice keeps the study's comment at the end of its line", {
  # Found 2026-12-18: upgrading the waitlist forest's fits dropped "# chosen by the search" and "# seed check".
  token <- paste0("ED", "IT", ":")
  old <- c("```{r}", "#| label: edit-study-choices", "TREESIZE <- 25  # chosen by the search, 2026-12-11",
           "SEED  <- 20261212  # seed check", "NTREE <- 500", "MTRY <- 4  # study note",
           "theta <- c(a = 1,", "  b = 2)  # from the SAS fit", "```")
  new <- c("```{r}", "#| label: edit-study-choices", "TREESIZE <- NULL", "SEED  <- 1  # template note",
           paste("NTREE <- 1000  #", token, "trees"), "MTRY <- NULL; FRESH <- 0",
           "theta <- c(a = 0, b = 0)", "```")
  out <- .upgrade_lines(old, new)$lines
  # The study's comment comes across, in place of any the template has there.
  expect_true("TREESIZE <- 25  # chosen by the search, 2026-12-11" %in% out)
  expect_true("SEED  <- 20261212  # seed check" %in% out)
  expect_false(any(grepl("template note", out, fixed = TRUE)))
  expect_identical(out[grep("^theta", out) + 0:1], c("theta <- c(a = 1,", "  b = 2)  # from the SAS fit"))
  # No study comment: the template's line stays, its resolved marker removed.
  expect_true("NTREE <- 500  # trees" %in% out)
  # Code after the choice on the template's line is kept, and the study's note moves to a line of its own above.
  i <- match("MTRY <- 4; FRESH <- 0", out)
  expect_false(is.na(i))
  expect_identical(out[[i - 1L]], "# study note")
  # A `;` before the comment is a separator, not code.
  u <- .upgrade_lines(c("```{r}", "#| label: edit-study-choices", "DEPTH <- 3; # depth note", "```"),
                      c("```{r}", "#| label: edit-study-choices", "DEPTH <- NULL", "```"))$lines
  expect_identical(u[[3L]], "DEPTH <- 3  # depth note")
})

test_that("an end-of-line comment upgrade_job() replaces or keeps on its own judgment is named in the report", {
  token <- paste0("ED", "IT", ":")
  wrap <- function(...) c("```{r}", "#| label: edit-study-choices", ..., "```")
  # The study's note wins over the current template's; the template's wording it replaced is named for review.
  u <- .upgrade_lines(wrap("SEED <- 7  # seed check"), wrap("SEED <- 1  # must be odd since v3"))
  expect_true("SEED <- 7  # seed check" %in% u$lines)
  expect_identical(u$endnotes$SEED, 3L)
  expect_identical(u$endnote_text$SEED, "# must be odd since v3")
  expect_true(any(grepl("must be odd since v3", .choice_notes(u), fixed = TRUE)))
  # An old comment still carrying the marker is template wording, archived or not: the current wording stands.
  u <- .upgrade_lines(wrap(paste("X <- 1  #", token, "choose")), wrap(paste("X <- NULL  #", token, "choose, in days")))
  expect_true(paste("X <- 1  #", token, "choose, in days") %in% u$lines)
  expect_false(any(grepl("choose$", u$lines)))
  expect_length(u$endnotes, 0L)
  # A `;` before the template's comment is a separator on the template's side too.
  u <- .upgrade_lines(wrap("X <- 1 # mine"), wrap("X <- NULL; # tmpl"))
  expect_true("X <- 1 # mine" %in% u$lines)
  expect_false(any(u$lines == "# mine"))
  expect_identical(u$endnote_text$X, "# tmpl")
  # Code after the choice on the old line does not hide the study's comment at its end.
  u <- .upgrade_lines(wrap("X <- 1; foo() # mine"), wrap("X <- NULL"))
  expect_true("X <- 1  # mine" %in% u$lines)
  expect_length(u$endnotes, 0L)
})

test_that("an end-of-line comment an older template wrote gives way to the current template's", {
  # The old template's inline guidance, its marker resolved by the study, is the template's wording, not the study's:
  # a correction in the current template stands. The archive is a fake one, read as upgrade_job() reads the real one.
  token <- paste0("ED", "IT", ":")
  base <- c("```{r}", "#| label: edit-study-choices", paste("N_STRATA <- 5  #", token, "old guidance"),
            "LABEL <- \"a # not a comment\"", "```")
  history <- list(index = data.frame(template = "zz.fake", sha256 = "s1"), texts = list(s1 = paste(base, collapse = "\n")))
  prose <- .template_prose("zz.fake", history)
  expect_true("# old guidance" %in% prose[["edit-study-choices"]])
  expect_false(any(grepl("not a comment", prose[["edit-study-choices"]], fixed = TRUE)))
  old <- c("```{r}", "#| label: edit-study-choices", "N_STRATA <- 10  # old guidance", "SEED <- 7  # seed check", "```")
  new <- c("```{r}", "#| label: edit-study-choices", paste("N_STRATA <- 5  #", token, "corrected guidance"),
           "SEED <- 1", "```")
  out <- .upgrade_lines(old, new, prose)$lines
  expect_true("N_STRATA <- 10  # corrected guidance" %in% out)
  expect_false(any(grepl("old guidance", out, fixed = TRUE)))
  # A comment no archived text wrote is still the study's.
  expect_true("SEED <- 7  # seed check" %in% out)
})

test_that("a renamed template's prose takes in the texts archived under its old name", {
  # The archive indexes each text by the name its file had then, so a job copied before a rename
  # has its template's comments under the old name. Unread, they would be reported as the study's.
  renames <- data.frame(from = "zz-old", to = "zz-new", from_folder = "analyses", note = "A test note.",
                        stringsAsFactors = FALSE)
  local_mocked_bindings(.template_renames = function() renames)
  text <- paste("```{r}", "#| label: edit-knob", "# Prose from before the rename.", "KNOB <- 1", "```", sep = "\n")
  history <- list(texts = list(a = text), index = data.frame(template = "zz.old", sha256 = "a"))
  expect_identical(.template_prose("zz.new", history)[["edit-knob"]], "# Prose from before the rename.")
  expect_null(.template_prose("zz.other", history)[["edit-knob"]])
})

# The pair an upgrade before 1.5.1 left beside the job: the old job as
# <job>.qmd.pre-upgrade and the report as <stem>-upgrade.md, written at `when`.
legacy_pair <- function(job, when) {
  backup <- paste0(job, ".pre-upgrade")
  report <- sub("[.]qmd$", "-upgrade.md", job)
  writeLines("the old job", backup)
  writeLines("the old report", report)
  # The old job keeps its last edit's time through the rename, a day earlier.
  Sys.setFileTime(report, as.POSIXct(when))
  Sys.setFileTime(backup, as.POSIXct(when) - 86400)
  c(backup = backup, report = report)
}

# A study job that reports through a hand-added stopgap, `.bm_progress()`, defined in the job. The template now
# reports through the job's own `get(".job")$progress()`, and an upgrade must leave exactly that one reporter.
nb_stopgap_job <- function(root, helper_in) {
  job <- add_job("nb", subject = "lvef", type = "boost", root = root, qualifier = "boostmtree_fit")
  lines <- readLines(job)
  fit <- grep('progress = get(".job")$progress("iteration")', lines, fixed = TRUE)
  stopifnot(length(fit) == 1L)
  lines[[fit]] <- sub('get(".job")$progress("iteration")', 'get(".bm_progress")("fit")', lines[[fit]], fixed = TRUE)
  helper <- ".bm_progress <- function(label) function(step, steps) cat(label, step, steps, '\\n', file = stderr())"
  chunks <- hvtiRtemplates:::.qmd_chunks(lines)
  target <- if (helper_in == "edit") "edit-study-choices" else "fit"
  at <- chunks$close[chunks$label == target]
  stopifnot(length(at) == 1L)
  lines <- append(lines, helper, after = at - 1L)
  writeLines(lines, job)
  job
}

test_that(".read_stamp() reads a stamp with and without its template hash", {
  sha <- strrep("a1", 32L)
  new <- c("---", "title: x", "---", "", paste0("<!-- hvtiRtemplates: nb.boostmtree 1.5.0 sha256:", sha, " -->"))
  s <- hvtiRtemplates:::.read_stamp(new)
  expect_identical(s[c("line", "template", "version", "sha256")],
                   list(line = 5L, template = "nb.boostmtree", version = "1.5.0", sha256 = sha))
  old <- hvtiRtemplates:::.read_stamp("<!-- hvtiRtemplates: nb.boostmtree 1.4.1 -->")
  expect_identical(old$version, "1.4.1")
  expect_identical(old$sha256, NA_character_)
  expect_null(hvtiRtemplates:::.read_stamp(c("---", "---", "no stamp")))
})

test_that("an older template's prompt and placeholder, untouched, are not carried", {
  old <- readLines(testthat::test_path("fixtures-upgrade", "rfs-fit-v1.3.0.qmd"), warn = FALSE)
  u <- .upgrade_lines(old, readLines(template_path("rfs", "fit")))
  expect_identical(u$description$status, "open")
  expect_false("Replaces `analyses/<job>`: describe its outcome and candidate predictors here." %in% u$lines)
  expect_length(grep("^<!-- EDIT: name the job", u$lines), 1L)
})

# A study's rationale above a choice, written between the template's comment and
# the assignment, as COMMENCE wrote its own above PREDICTORS.
rationale <- c("# Study note: the excluded variables are the ones missing in most patients,",
               "# and imputing them would carry more noise than signal.")

with_rationale <- function(job, name = "PREDICTORS", note = rationale) {
  lines <- readLines(job)
  i <- grep(paste0("^", name, " <- "), lines)
  writeLines(c(lines[seq_len(i - 1L)], note, lines[-seq_len(i - 1L)]), job)
  i
}

# Records each path upgrade_job() asks the editor to open.
local_editor <- function(env = parent.frame()) {
  opened <- new.env()
  opened$paths <- character()
  testthat::local_mocked_bindings(.open_in_editor = function(path) {
    opened$paths <- c(opened$paths, path)
    invisible(path)
  }, .package = "hvtiRtemplates", .env = env)
  opened
}

test_that("an upgraded runner that changed does not carry FINISHED <- TRUE", {
  # Rollup review of 1.7.4: a finished runner kept FINISHED <- TRUE through an
  # upgrade that brought new choices, so submit_job() would run it unreviewed.
  token <- paste0("ED", "IT", ":")
  tmpl <- c(paste("#", token, "set FINISHED to TRUE once every marker below is worked."), "FINISHED <- FALSE",
            "if (!FINISHED) stop(\"unfinished\")", "N_BOOT <- 100L", paste("#", token, "a new choice."), "NEW <- 1",
            "run(N_BOOT, NEW)")
  old <- c("# set FINISHED to TRUE once every marker below is worked.", "FINISHED <- TRUE",
           "if (!FINISHED) stop(\"unfinished\")", "N_BOOT <- 40L", "run(N_BOOT)")
  dir <- withr::local_tempdir()
  staged <- file.path(dir, "new.runner.R")
  runner <- file.path(dir, "job.runner.R")
  writeLines(tmpl, staged)
  writeLines(old, runner)
  r <- .upgrade_runner(runner, staged, runner)
  expect_true(r$changed)
  expect_identical(grep("^FINISHED <- ", r$lines, value = TRUE), "FINISHED <- FALSE")
  at <- grep("^FINISHED <- ", r$lines)
  expect_true(grepl(token, r$lines[[at - 1L]], fixed = TRUE))
  expect_identical(grep("^N_BOOT <- ", r$lines, value = TRUE), "N_BOOT <- 40L")
  expect_identical(r$u$reset, "FINISHED")
  expect_false("FINISHED" %in% r$u$carried)
  report <- .runner_report(r, file.path(dir, "old"), dir)
  expect_true(any(grepl("`FINISHED` is reset to `FALSE`", report, fixed = TRUE)))
  # A runner already current keeps FINISHED <- TRUE: nothing changed under it.
  writeLines(sub("FINISHED <- FALSE", "FINISHED <- TRUE", sub(paste0("^# ", token, " set"), "# set", tmpl)), runner)
  same <- .upgrade_runner(runner, staged, runner)
  expect_false(same$changed)
  expect_null(same$u$reset)
  # A runner never finished has nothing to reset, and its report says nothing about it (review of #800).
  writeLines(sub("FINISHED <- TRUE", "FINISHED <- FALSE", old), runner)
  open <- .upgrade_runner(runner, staged, runner)
  expect_true(open$changed)
  expect_null(open$u$reset)
  expect_false(any(grepl("is reset to", .runner_report(open, file.path(dir, "old"), dir), fixed = TRUE)))
  # A runner only renamed from its pre-2026-10 name, its code current, keeps TRUE (review of #800).
  legacy <- file.path(dir, "job-runner.R")
  writeLines(sub("FINISHED <- FALSE", "FINISHED <- TRUE", sub(paste0("^# ", token, " set"), "# set", tmpl)), legacy)
  moved <- .upgrade_runner(legacy, staged, file.path(dir, "moved.runner.R"))
  expect_true(moved$changed)
  expect_null(moved$u$reset)
  expect_identical(grep("^FINISHED <- ", moved$u$lines, value = TRUE), "FINISHED <- TRUE")
})

test_that("a migration marker the archive lacks is the template's, not a study comment", {
  # A marker pair added to a template since the last bump is in no archived
  # text, so the prose list cannot vouch for it.
  new <- c("```{r}", "#| label: edit-study-choices", "# MIGRATE-BEGIN: x", "A <- 1", "# MIGRATE-END: x", "",
           "# The B choice.", "B <- 2", "```")
  old <- sub("^A <- 1$", "A <- 3", new)
  out <- hvtiRtemplates:::.upgrade_lines(old, new, list("edit-study-choices" = "The B choice."))
  expect_identical(out$lines, old)
  expect_length(unlist(out$comments), 0L)
})

test_that("add_job() records the commit hvtiRtemplates was installed from on a line of its own", {
  local_template_moved()
  sha <- strrep("0123456789", 4L)
  local_mocked_bindings(.github_spec = function(p) paste0("ehrlinger/hvtiRtemplates@", sha))
  root <- migration_study_fixture()
  job <- readLines(add_job("dc", "cohort", "eda", root = root, qualifier = "general"))
  stamp <- hvtiRtemplates:::.read_stamp(job)
  install <- hvtiRtemplates:::.read_install(job)
  expect_identical(install$line, stamp$line + 1L)
  expect_identical(install[c("spec", "repo", "sha")],
                   list(spec = paste0("ehrlinger/hvtiRtemplates@", sha), repo = "ehrlinger/hvtiRtemplates", sha = sha))
  # The stamp line is the one older installs read, unchanged.
  expect_match(job[[stamp$line]], "^<!-- hvtiRtemplates: dc\\.general [0-9.]+ sha256:[0-9a-f]{64} -->$")
})

test_that("an install that recorded no commit is stamped unknown, and an old job has no install line", {
  line <- hvtiRtemplates:::.install_stamp(NA_character_)
  expect_identical(line, "<!-- hvtiRtemplates-install: unknown -->")
  old <- c("---", "title: x", "---", "", paste0("<!-- hvtiRtemplates: nb.boostmtree 1.5.0 sha256:", strrep("a1", 32L), " -->"))
  expect_identical(hvtiRtemplates:::.read_install(c(old, line))[c("line", "spec", "repo", "sha")],
                   list(line = 6L, spec = "unknown", repo = NA_character_, sha = NA_character_))
  expect_null(hvtiRtemplates:::.read_install(old))
  # Only the line under the stamp is read: a copy further down, or a name that is not a repository's, is not.
  known <- paste0("<!-- hvtiRtemplates-install: ehrlinger/hvtiRtemplates@", strrep("ab", 20L), " -->")
  expect_null(hvtiRtemplates:::.read_install(c(old, "", known)))
  expect_null(hvtiRtemplates:::.read_install(c(old, sub("ehrlinger/", "../", known, fixed = TRUE))))
  expect_null(hvtiRtemplates:::.read_install(c(old, sub("ehrlinger/", "-x/", known, fixed = TRUE))))
  expect_identical(hvtiRtemplates:::.read_stamp(c(old, line)), hvtiRtemplates:::.read_stamp(old))
})

test_that("the upgrade report's commands quote what they take from the job, and name no unsafe template", {
  sha <- strrep("ab", 20L)
  stamp <- paste0("<!-- hvtiRtemplates: x;rm$(id) 1.7.7 sha256:", strrep("9", 64L), " -->")
  old <- c("---", "title: x", "---", "", stamp, paste0("<!-- hvtiRtemplates-install: ehrlinger/hvtiRtemplates@", sha, " -->"))
  note <- hvtiRtemplates:::.no_base_note(old, "no.such.template")
  commands <- grep("^    git ", note, value = TRUE)
  expect_length(commands, 2L)
  expect_false(any(grepl("rm|\\$\\(", commands)))
  expect_identical(commands[[1L]], paste0("    git show '", sha, ":inst/templates/FOLDER/TEMPLATE.qmd'"))
  expect_identical(commands[[2L]], paste0("    git ls-tree -r --name-only '", sha, "' | grep -F -e 'TEMPLATE.qmd'"))
  # A template renamed since: the search names the file under the stamp's name as well as the current one.
  old[[5L]] <- sub("x;rm$(id)", "dc.oldname", old[[5L]], fixed = TRUE)
  commands <- grep("^    git ", hvtiRtemplates:::.no_base_note(old, "dc.general"), value = TRUE)
  expect_match(commands[[1L]], "^    git show '[0-9a-f]+:inst/templates/[^']*/dc-general\\.qmd'$")
  expect_identical(commands[[2L]],
                   paste0("    git ls-tree -r --name-only '", sha, "' | grep -F -e 'dc-general.qmd' -e 'dc-oldname.qmd'"))
})

# The tests above are cheap and run everywhere, CRAN included. The rest of this file is among the slowest in a
# CRAN-mode check, so it runs only with NOT_CRAN=true, as on CI and in devtools::test(), to keep
# R CMD check --as-cran under CRAN's 10-minute budget.
testthat::skip_on_cran()

test_that("an old rfs-fit job upgrades with its choices intact", {
  root <- migration_study_fixture()
  path <- old_rfs_job(root)
  job <- upgrade_job(path)
  lines <- readLines(job)

  # The current name, and the old job kept in _archive/ under a name nothing renders.
  expect_identical(basename(job), "rfs.fit.dead.rfs.qmd")
  expect_false(file.exists(path))
  expect_match(basename(archived(path, ".pre-upgrade")), "^dead-rfs-rfs-fit[.][0-9]{8}-[0-9]{6}[.]pre-upgrade$")

  # The current template's shape: one setup chunk, no guard chunks.
  expect_length(grep("^#\\| label: setup$", lines), 1L)
  expect_length(grep("^#\\| label: (guard-edits|guard-partial|set)$", lines), 0L)

  # Each choice carried, multi-line values included.
  expect_identical(grep("^DATASET <- ", lines, value = TRUE), 'DATASET <- "built_r"')
  i <- grep("^PREDICTORS <- ", lines)
  expect_identical(lines[i:(i + 1L)], c('PREDICTORS <- c("age", "female",', '                "lvmassi")'))
  expect_identical(grep("^NTREE <- ", lines, value = TRUE), "NTREE <- 250")
  expect_identical(grep("^SEED\\s+<- ", lines, value = TRUE), "SEED  <- 7")
  expect_identical(grep("^(SUBJECT|TYPE)\\s+<- ", lines, value = TRUE), c('SUBJECT <- "dead"', 'TYPE    <- "rfs"'))

  # A marker the analyst resolved stays resolved; one left open stays open.
  token <- paste0("ED", "IT", ":")
  expect_false(any(grepl(token, lines[grep("^DATASET <- ", lines) - 1L], fixed = TRUE)))
  pred <- grep("^PREDICTORS <- ", lines)
  block <- lines[max(which(!grepl("^#", lines[seq_len(pred - 1L)]))):(pred - 1L)]
  expect_true(any(grepl(token, block, fixed = TRUE)))

  # The unplaced choice is in the job, commented out under a marker.
  i <- grep("^# OLD_KNOB <- 3$", lines)
  expect_length(i, 1L)
  expect_true(grepl(token, lines[[i - 1L]], fixed = TRUE))

  # Every R chunk still parses.
  chunks <- .qmd_chunks(lines)
  for (k in seq_len(nrow(chunks))) {
    expect_no_error(parse(text = lines[(chunks$open[[k]] + 1L):(chunks$close[[k]] - 1L)]))
  }
})

test_that("the upgrade report lists every choice by name and quotes no value", {
  root <- migration_study_fixture()
  job <- upgrade_job(old_rfs_job(root))
  report <- readLines(upgrade_report(job))
  section <- function(title) {
    from <- which(report == paste("##", title)) + 1L
    to <- c(grep("^## ", report), length(report) + 1L)
    report[from:(to[to > from][1L] - 1L)]
  }
  expect_true(all(c("- `DATASET`", "- `PREDICTORS`", "- `NTREE`", "- `SEED`") %in% section("Carried")))
  expect_true(any(grepl("^- `OLD_KNOB`, old line [0-9]+$", section("Not placed"))))
  expect_true(any(grepl("`my-checks`.*not in the current template", section("Review"))))
  expect_true(any(grepl("not recorded", report)))
  expect_false(any(grepl("built_r|lvmassi", report)))
})

test_that("upgrade_job() never overwrites an archived file and names a job it cannot read", {
  root <- migration_study_fixture()
  path <- old_rfs_job(root)
  local_mocked_bindings(.upgrade_stamp = function() "20261023-120000")
  dir.create(file.path(root, "analyses", "_archive"))
  # One file of the stamp's pair taken moves the whole pair to the next suffix.
  held <- file.path(root, "analyses", "_archive", "dead-rfs-rfs-fit.20261023-120000.pre-upgrade")
  writeLines("held", held)
  upgrade_job(path)
  expect_identical(readLines(held), "held")
  expect_identical(sort(list.files(dirname(held))),
                   c("dead-rfs-rfs-fit.20261023-120000-2.pre-upgrade", "dead-rfs-rfs-fit.20261023-120000.pre-upgrade",
                     "rfs.fit.dead.rfs.20261023-120000-2-upgrade.md"))

  odd <- file.path(root, "analyses", "notes.qmd")
  writeLines("x", odd)
  expect_error(upgrade_job(odd), "does not name a template")
})

test_that("add_job() stamps its job and upgrade_job() reads the stamp", {
  local_template_moved()
  root <- migration_study_fixture()
  job <- add_job("dc", "cohort", "eda", root = root, qualifier = "general")
  version <- as.character(utils::packageVersion("hvtiRtemplates"))
  sha <- digest::digest(file = template_path("dc", "general"), algo = "sha256")
  expect_true(paste0("<!-- hvtiRtemplates: dc.general ", version, " sha256:", sha, " -->") %in% readLines(job))
  lines <- sub('^DATASET <- "built"', 'DATASET <- "built_r"', readLines(job))
  writeLines(lines, job)
  upgraded <- upgrade_job(job)
  expect_identical(upgraded, normalizePath(job, winslash = "/"))
  expect_identical(grep("^DATASET <- ", readLines(upgraded), value = TRUE), 'DATASET <- "built_r"')
  report <- readLines(upgrade_report(upgraded))
  expect_true(any(grepl(paste0("came from: ", version, "$"), report)))
})

test_that("upgrade_job() refuses when another spelling of the job exists", {
  root <- migration_study_fixture()
  path <- old_rfs_job(root)
  file.create(file.path(root, "analyses", "rfs.fit.dead.rfs.qmd"))
  expect_error(upgrade_job(path), "another copy of this job")
  expect_true(file.exists(path))
})

# Review of #313, at d3b741e: nine cases, one test each.

test_that("the report names marker lines and never quotes them", {
  local_template_moved()
  # dc-tables marks WORD_FILE inline, so a value left unresolved shares its
  # line with the marker the report lists.
  root <- migration_study_fixture()
  job <- add_job("dc", "cohort", "eda", root = root, qualifier = "tables")
  lines <- readLines(job)
  i <- grep("^WORD_FILE <- ", lines)
  lines[[i]] <- sub('"dc-tables.docx"', '"x99999123.docx"', lines[[i]], fixed = TRUE)
  writeLines(lines, job)
  upgraded <- upgrade_job(job)
  expect_true(any(grepl("x99999123", readLines(upgraded), fixed = TRUE)))
  report <- readLines(upgrade_report(upgraded))
  expect_false(any(grepl("x99999123", report, fixed = TRUE)))
})

test_that("an upgraded job keeps the old job's permissions", {
  skip_on_os("windows")
  root <- migration_study_fixture()
  path <- old_rfs_job(root)
  Sys.chmod(path, "600", use_umask = FALSE)
  umask <- Sys.umask("022")
  withr::defer(Sys.umask(umask))
  job <- upgrade_job(path)
  expect_identical(format(file.info(job)$mode), "600")
  expect_identical(format(file.info(upgrade_report(job))$mode), "600")
})

test_that("upgrade_job() keeps an hz job's phases and starting values", {
  root <- migration_study_fixture()
  job <- add_job("hz", "dead", "hz", root = root, open = FALSE)
  lines <- readLines(job)
  token <- paste0("ED", "IT", ":")
  at <- grep("^phases <- list\\($", lines)
  expect_length(at, 1L)
  end <- at + which(lines[-seq_len(at)] == ")")[[1L]]
  lines <- c(lines[seq_len(at - 1L)],
             "phases <- list(", "  early = hzr_phase(\"cdf\", t_half = 0.2, nu = 1, m = 0, fixed = \"m\"),",
             "  constant = hzr_phase(\"constant\")", ")", lines[-seq_len(end)])
  at <- grep("^theta0 <- \"curve\"$", lines)
  expect_length(at, 1L)
  end <- at + which(!grepl("^\\s", lines[-seq_len(at)]))[[1L]] - 1L
  lines <- c(lines[seq_len(at - 1L)], "theta0 <- hvtiRtemplates:::.hz_theta(phases, MUE = 0.3, THALF = 0.2, MUC = 0.01)",
             lines[-seq_len(end)])
  lines <- sub(paste0("^# ", token, " phases and the fixed set on each."), "# phases and the fixed set on each.", lines)
  writeLines(lines, job)
  local_template_moved()
  upgraded <- upgrade_job(job, open = FALSE)
  out <- readLines(upgraded)
  at <- grep("^phases <- list\\($", out)
  expect_identical(out[at + 1:2], lines[grep("^phases <- list\\($", lines) + 1:2])
  expect_identical(grep("^theta0 <- hvtiRtemplates", out, value = TRUE),
                   "theta0 <- hvtiRtemplates:::.hz_theta(phases, MUE = 0.3, THALF = 0.2, MUC = 0.01)")
  expect_true("# phases and the fixed set on each." %in% out)
  report <- readLines(upgrade_report(upgraded))
  carried <- report[seq(which(report == "## Carried"), which(report == "## Not placed"))]
  expect_true(all(c("- `phases`", "- `theta0`") %in% carried))
  expect_false(any(grepl("`edit-study-choices`.*code other than its choices differs", report)))
})

test_that("code in an edit chunk of an unstamped job is kept, with the template's chunk flagged", {
  # Asked 2026-12-10: such code used to come from the template and be named in the report only.
  root <- migration_study_fixture()
  path <- old_rfs_job(root)
  lines <- readLines(path)
  i <- grep("^NTREE <- ", lines)
  lines <- append(lines, "d <- subset(d, age >= 18)", after = i)
  writeLines(lines, path)
  upgraded <- upgrade_job(path)
  expect_true("d <- subset(d, age >= 18)" %in% readLines(upgraded))
  report <- readLines(upgrade_report(upgraded))
  expect_true(any(grepl("^- `edit-study-choices`: the template this job was copied from is not known", report)))
})

test_that("a job under a renamed template moves to its folder, created if the study lacks it", {
  root <- migration_study_fixture()
  job <- add_job("dc", "cohort", "eda", root = root, qualifier = "trends")
  old <- file.path(root, "graphs", "dp.trends.cohort.eda.qmd")
  file.rename(job, old)
  unlink(file.path(root, "descriptive"), recursive = TRUE)
  # The old name is the job's own, so it maps to dc-trends without a warning.
  expect_no_warning(upgraded <- upgrade_job(old))
  expect_identical(basename(dirname(upgraded)), "descriptive")
  expect_identical(basename(upgraded), "dc.trends.cohort.eda.qmd")
  # The old job is archived beside the job it became, not in the folder it left.
  expect_length(Sys.glob(file.path(root, "descriptive", "_archive", "dp.trends.cohort.eda.*.pre-upgrade")), 1L)
  expect_false(dir.exists(file.path(root, "graphs", "_archive")))
})

test_that("a vt.fit and a vt.explain job upgrade to the survival names, in the folder they are in", {
  root <- migration_study_fixture()
  for (stage in c("fit", "explain")) {
    job <- add_job("vt", "dead", "vt", root = root, qualifier = paste0("survival_", stage))
    old <- file.path(dirname(job), paste0("vt.", stage, ".dead.vt.qmd"))
    file.rename(job, old)
    expect_no_warning(upgraded <- upgrade_job(old))
    expect_identical(basename(upgraded), paste0("vt.survival_", stage, ".dead.vt.qmd"))
    expect_identical(basename(dirname(upgraded)), basename(dirname(old)))
    expect_false(file.exists(old))
  }
})

test_that("an upgrade leaves the job folder holding the job alone", {
  root <- migration_study_fixture()
  path <- old_rfs_job(root)
  before <- setdiff(list.files(file.path(root, "analyses"), all.files = TRUE, no.. = TRUE), basename(path))
  job <- upgrade_job(path)
  after <- list.files(file.path(root, "analyses"), all.files = TRUE, no.. = TRUE)
  expect_setequal(after, c(before, basename(job), "_archive"))
  # The two files of one upgrade share its stamp.
  stamp <- sub("^.*[.]([0-9]{8}-[0-9]{6})-upgrade[.]md$", "\\1", basename(upgrade_report(job)))
  expect_true(file.exists(file.path(dirname(job), "_archive", paste0("dead-rfs-rfs-fit.", stamp, ".pre-upgrade"))))
})

test_that("a job upgrades again without moving the last upgrade's files aside", {
  local_template_moved()
  root <- migration_study_fixture()
  job <- add_job("dc", "cohort", "eda", root = root, qualifier = "general")
  local_mocked_bindings(.upgrade_stamp = function() "20261020-101300")
  upgrade_job(job)
  local_mocked_bindings(.upgrade_stamp = function() "20261023-121500")
  upgrade_job(job)
  expect_identical(sort(list.files(file.path(dirname(job), "_archive"))),
                   c("dc.general.cohort.eda.20261020-101300-upgrade.md",
                     "dc.general.cohort.eda.20261020-101300.pre-upgrade",
                     "dc.general.cohort.eda.20261023-121500-upgrade.md",
                     "dc.general.cohort.eda.20261023-121500.pre-upgrade"))
})

test_that("upgrades within one second each keep their pair", {
  local_template_moved()
  # An upgrade finishes well inside a second, so back-to-back upgrades share a stamp.
  root <- migration_study_fixture()
  job <- add_job("dc", "cohort", "eda", root = root, qualifier = "general")
  local_mocked_bindings(.upgrade_stamp = function() "20261023-121500")
  for (i in 1:3) upgrade_job(job)
  expect_identical(sort(list.files(file.path(dirname(job), "_archive"))),
                   sort(c(paste0("dc.general.cohort.eda.20261023-121500", c("", "-2", "-3"), ".pre-upgrade"),
                          paste0("dc.general.cohort.eda.20261023-121500", c("", "-2", "-3"), "-upgrade.md"))))
})

test_that("a job already current is left alone, and the message says so", {
  root <- migration_study_fixture()
  job <- add_job("dc", "cohort", "eda", root = root, qualifier = "general")
  writeLines(sub('^DATASET <- "built"', 'DATASET <- "built_r"', readLines(job)), job)
  before <- readLines(job)
  expect_message(out <- upgrade_job(job), "already current with its template; nothing changed", fixed = TRUE)
  expect_identical(out, normalizePath(job, winslash = "/"))
  expect_identical(readLines(job), before)
  expect_false(dir.exists(file.path(dirname(job), "_archive")))
})

test_that("an upgrade names the two files it archived", {
  local_template_moved()
  root <- migration_study_fixture()
  job <- add_job("dc", "cohort", "eda", root = root, qualifier = "general")
  local_mocked_bindings(.upgrade_stamp = function() "20261102-120000")
  said <- capture_messages(upgrade_job(job))
  said <- said[grepl("upgraded", said, fixed = TRUE)]
  expect_length(said, 1L)
  expect_match(said, "dc.general.cohort.eda.20261102-120000.pre-upgrade", fixed = TRUE)
  expect_match(said, "dc.general.cohort.eda.20261102-120000-upgrade.md", fixed = TRUE)
})

test_that("a job already current still moves an older upgrade's pair, and adds none", {
  root <- migration_study_fixture()
  job <- add_job("dc", "cohort", "eda", root = root, qualifier = "general")
  before <- readLines(job)
  backup <- paste0(job, ".pre-upgrade")
  report <- sub("[.]qmd$", "-upgrade.md", job)
  writeLines("the old job", backup)
  writeLines("the old report", report)
  expect_message(upgrade_job(job), "moved to", fixed = TRUE)
  expect_identical(readLines(job), before)
  expect_false(file.exists(backup) || file.exists(report))
  expect_length(list.files(file.path(dirname(job), "_archive")), 2L)
})

test_that("an upgrade moves the pair an older upgrade left beside the job into _archive/", {
  local_template_moved()
  # The old upgrade refused to run while its pair was there, so studies hold
  # them beside the job, and some hold hand-renamed copies made to get past it.
  root <- migration_study_fixture()
  job <- add_job("dc", "cohort", "eda", root = root, qualifier = "general")
  legacy <- legacy_pair(job, "2026-10-20 10:13:00")
  hand <- paste0(job, ".pre-upgrade-20261020")
  writeLines("an analyst's copy", hand)
  local_mocked_bindings(.upgrade_stamp = function() "20261023-121500")
  upgrade_job(job)
  expect_false(any(file.exists(legacy)))
  arch <- file.path(dirname(job), "_archive")
  # The report's time is the old upgrade's, so the pair takes it; the old
  # job's own time is its last edit, which file.rename() kept.
  expect_identical(readLines(file.path(arch, "dc.general.cohort.eda.20261020-101300.pre-upgrade")), "the old job")
  expect_identical(readLines(file.path(arch, "dc.general.cohort.eda.20261020-101300-upgrade.md")), "the old report")
  expect_true(file.exists(file.path(arch, "dc.general.cohort.eda.20261023-121500.pre-upgrade")))
  # A file the analyst named is theirs, and stays where they put it.
  expect_identical(readLines(hand), "an analyst's copy")
})

test_that("a legacy pair whose archived name is taken keeps both, under a suffix", {
  root <- migration_study_fixture()
  job <- add_job("dc", "cohort", "eda", root = root, qualifier = "general")
  arch <- file.path(dirname(job), "_archive")
  dir.create(arch)
  writeLines("already archived", file.path(arch, "dc.general.cohort.eda.20261020-101300.pre-upgrade"))
  legacy_pair(job, "2026-10-20 10:13:00")
  local_mocked_bindings(.upgrade_stamp = function() "20261023-121500")
  upgrade_job(job)
  expect_identical(readLines(file.path(arch, "dc.general.cohort.eda.20261020-101300.pre-upgrade")),
                   "already archived")
  expect_identical(readLines(file.path(arch, "dc.general.cohort.eda.20261020-101300-2.pre-upgrade")), "the old job")
  expect_identical(readLines(file.path(arch, "dc.general.cohort.eda.20261020-101300-2-upgrade.md")), "the old report")
})

test_that("a legacy pair split across a rename keeps one stamp", {
  # An old upgrade that renamed the job left the old job under the old
  # spelling and the report under the new; they are still one upgrade's pair.
  root <- migration_study_fixture()
  job <- add_job("dc", "cohort", "eda", root = root, qualifier = "general")
  legacy <- legacy_pair(job, "2026-10-20 10:13:00")
  old_spelling <- file.path(dirname(job), "cohort-eda-dc-general.qmd.pre-upgrade")
  file.rename(legacy[["backup"]], old_spelling)
  local_mocked_bindings(.upgrade_stamp = function() "20261023-121500")
  upgrade_job(job)
  arch <- file.path(dirname(job), "_archive")
  expect_identical(readLines(file.path(arch, "cohort-eda-dc-general.20261020-101300.pre-upgrade")), "the old job")
  expect_identical(readLines(file.path(arch, "dc.general.cohort.eda.20261020-101300-upgrade.md")), "the old report")
})

test_that("a legacy old job without its report is archived under its own time", {
  root <- migration_study_fixture()
  job <- add_job("dc", "cohort", "eda", root = root, qualifier = "general")
  legacy <- legacy_pair(job, "2026-10-19 08:00:00")
  unlink(legacy[["report"]])
  local_mocked_bindings(.upgrade_stamp = function() "20261023-121500")
  upgrade_job(job)
  expect_identical(readLines(file.path(dirname(job), "_archive", "dc.general.cohort.eda.20261018-080000.pre-upgrade")),
                   "the old job")
})

test_that("two legacy pairs that would share an archived name stop the upgrade before anything moves", {
  # A job moved below its stage folder and its canonical path are both spellings
  # of it, and their pairs have the same file names.
  root <- migration_study_fixture()
  job <- add_job("dc", "cohort", "eda", root = root, qualifier = "general")
  nested <- file.path(dirname(job), "nested", basename(job))
  dir.create(dirname(nested))
  file.rename(job, nested)
  here <- legacy_pair(nested, "2026-10-20 10:13:00")
  there <- legacy_pair(job, "2026-10-20 10:13:00")
  writeLines("the canonical old job", there[["backup"]])
  expect_error(upgrade_job(nested), "would be archived under one name", fixed = TRUE)
  expect_identical(readLines(here[["backup"]]), "the old job")
  expect_identical(readLines(there[["backup"]]), "the canonical old job")
  expect_true(all(file.exists(c(here, there))))
  expect_length(list.files(file.path(dirname(job), "_archive"), pattern = "20261020"), 0L)
})

test_that("a legacy file under an old spelling that resolves outside the study is not moved", {
  skip_on_os("windows")
  root <- migration_study_fixture()
  job <- add_job("dc", "cohort", "eda", root = root, qualifier = "trends")
  # dc-trends was dp-trends, under graphs/; make graphs/ a link out of the study.
  outside <- withr::local_tempdir()
  unlink(file.path(root, "graphs"), recursive = TRUE)
  file.symlink(outside, file.path(root, "graphs"))
  stray <- file.path(outside, "dp.trends.cohort.eda.qmd.pre-upgrade")
  writeLines("not this study's", stray)
  expect_error(upgrade_job(job), "resolves outside the study root", fixed = TRUE)
  expect_identical(readLines(stray), "not this study's")
})

test_that("upgrade_job() installs the study's provenance hooks", {
  root <- migration_study_fixture()
  path <- old_rfs_job(root)
  unlink(file.path(root, "_quarto.yml"))
  upgrade_job(path)
  config <- readLines(file.path(root, "_quarto.yml"))
  expect_true(any(grepl("pre-render", config, fixed = TRUE)))
  expect_true(any(grepl("post-render", config, fixed = TRUE)))
})

test_that("upgrading a job with a hand-added progress stopgap leaves the template's one reporter", {
  # A helper the study defined in an edit chunk is the study's code, and is kept (asked 2026-12-10); the
  # call to it was in the template's `fit` chunk, which the template's text replaces.
  for (helper_in in c("edit", "fit")) {
    root <- migration_study_fixture()
    job <- nb_stopgap_job(root, helper_in)
    stopifnot(any(grepl(".bm_progress", readLines(job), fixed = TRUE)))
    upgraded <- readLines(upgrade_job(job))
    code <- upgraded[!grepl("^\\s*#", upgraded)]
    # No stopgap runs: nothing calls the helper, and only a helper in an edit chunk is kept.
    expect_false(any(grepl('get(".bm_progress")', code, fixed = TRUE)), info = helper_in)
    expect_identical(sum(grepl(".bm_progress", code, fixed = TRUE)), if (helper_in == "edit") 1L else 0L,
                     info = helper_in)
    # The boostmtree() call reports once, through the job.
    expect_identical(sum(grepl("progress = ", code, fixed = TRUE)), 1L, info = helper_in)
    expect_identical(length(grep('progress = get(".job")$progress("iteration")', code, fixed = TRUE)), 1L, info = helper_in)
    # Nothing is left as a comment that could be uncommented into a second reporter either.
    expect_false(any(grepl('get(".bm_progress")', upgraded, fixed = TRUE)), info = helper_in)
  }
})

test_that("an empty report section reads None, never a blank entry", {
  local_template_moved()
  root <- migration_study_fixture()
  # Nothing unplaced and nothing new: the current template against its own copy.
  job <- upgrade_job(add_job("dc", "cohort", "eda", root = root, qualifier = "general"))
  report <- readLines(upgrade_report(job))
  section <- function(title) {
    from <- which(report == paste("##", title)) + 1L
    to <- c(grep("^## ", report), length(report) + 1L)
    report[from:(to[to > from][1L] - 1L)]
  }
  expect_true("None." %in% section("Not placed"))
  expect_true("None." %in% section("New"))
  expect_false(any(grepl("``|line $", report)))
})

test_that("the job's own description is carried in place of the template's comment", {
  local_template_moved()
  root <- migration_study_fixture()
  job <- add_job("dc", "cohort", "eda", root = root, qualifier = "general")
  token <- paste0("ED", "IT", ":")
  lines <- readLines(job)
  i <- grep(paste0("^<!-- ", token, " name the job"), lines)
  expect_length(i, 1L)
  lines <- c(lines[seq_len(i - 1L)], "This job replaces the cohort's", "first look, `old/eda.sas`.", lines[-i])
  writeLines(lines, job)
  upgraded <- readLines(upgrade_job(job))
  expect_length(grep("^This job replaces the cohort's$", upgraded), 1L)
  expect_false(any(grepl(paste0("^<!-- ", token, " name the job"), upgraded)))
  report <- readLines(upgrade_report(job))
  expect_true(any(grepl("^Carried from the old job", report)))
  expect_false(any(grepl("first look", report)))
})

test_that("a description still unwritten stays the template's comment, written once", {
  root <- migration_study_fixture()
  job <- upgrade_job(add_job("dc", "cohort", "eda", root = root, qualifier = "general"))
  token <- paste0("ED", "IT", ":")
  expect_length(grep(paste0("^<!-- ", token, " name the job"), readLines(job)), 1L)
})

test_that("a description is carried from a job scaffolded before add_job() stamped it", {
  root <- migration_study_fixture()
  path <- old_rfs_job(root)
  lines <- readLines(path)
  i <- grep("^<!-- EDIT: name the job", lines)
  lines <- c(lines[seq_len(i - 1L)], "Replaces `rf.dead.sas`, on every candidate.", lines[-(i:(i + 2L))])
  writeLines(lines, path)
  upgraded <- readLines(upgrade_job(path))
  expect_length(grep("^Replaces `rf.dead.sas`, on every candidate[.]$", upgraded), 1L)
  expect_false(any(grepl("^<!-- EDIT: name the job", upgraded)))
})

test_that("comment lines a study added above a choice are carried and listed for review", {
  local_template_moved()
  root <- migration_study_fixture()
  job <- add_job("dc", "cohort", "eda", root = root, qualifier = "general")
  lines <- readLines(job)
  i <- grep("^DATASET <- ", lines)
  lines <- c(lines[seq_len(i - 1L)], "# The day-level set, same-day pairs averaged;", "# see datasets/bd.day.R.",
             lines[-seq_len(i - 1L)])
  writeLines(lines, job)
  report <- readLines(upgrade_report(upgrade_job(job)))
  expect_true(any(grepl(paste0("^- `DATASET`, old lines ", i, ", ", i + 1L, ": comment .*, carried$"), report)))
  expect_false(any(grepl("same-day", report)))
  # Only DATASET: the template's own comments above a choice are not listed.
  expect_length(grep("^- `[A-Z_]+`, old line", report), 1L)
})

test_that("a rewritten placeholder line after the comment is carried as the description", {
  root <- migration_study_fixture()
  job <- add_job("dc", "cohort", "general", root = root, qualifier = "general")
  lines <- readLines(job)
  i <- grep("^<!-- EDIT: name the job", lines)
  j <- grep("^Replaces `descriptive/dc.general`[.]$", lines)
  expect_identical(j, i + 2L)
  lines[[j]] <- "Replaces `descriptive/dc.cohort.sas`."
  writeLines(lines[-i], job)
  upgraded <- readLines(upgrade_job(job))
  expect_length(grep("^Replaces `descriptive/dc.cohort.sas`[.]$", upgraded), 1L)
  expect_false(any(grepl("^Replaces `descriptive/dc.general`[.]$|^<!-- EDIT: name the job", upgraded)))
})

test_that("an older template's wording of the comment, untouched, is still open", {
  root <- migration_study_fixture()
  job <- add_job("dc", "cohort", "eda", root = root, qualifier = "general")
  lines <- readLines(job)
  i <- grep("^<!-- EDIT: name the job", lines)
  lines[[i]] <- "<!-- EDIT: say which job this replaces. -->"
  writeLines(lines, job)
  upgraded <- readLines(upgrade_job(job))
  expect_length(grep("^<!-- EDIT: name the job", upgraded), 1L)
  expect_false(any(grepl("say which job", upgraded)))
  report <- readLines(upgrade_report(job))
  expect_true(any(grepl("^Old lines [0-9]+-[0-9]+ still carry a marker", report)))
})

test_that("a job whose template had no comment there keeps the current template's", {
  root <- migration_study_fixture()
  job <- add_job("dc", "cohort", "eda", root = root, qualifier = "general")
  lines <- readLines(job)
  i <- grep("^<!-- EDIT: name the job", lines)
  writeLines(lines[-(i:(i + 1L))], job)
  upgraded <- readLines(upgrade_job(job))
  expect_length(grep("^<!-- EDIT: name the job", upgraded), 1L)
  report <- readLines(upgrade_report(job))
  expect_true(any(grepl("^Not found in the old job", report)))
})

test_that("template prose reworded since the old job is never read as its description", {
  # Two template versions whose introductions differ, as after a template edit.
  old <- readLines(template_path("nb", "boostmtree_fit"))
  new <- old
  k <- grep("^An `nb-boostmtree_fit` job fits", new)
  new[[k]] <- sub("fits boosted", "fits and validates boosted", new[[k]], fixed = TRUE)
  u <- .upgrade_lines(old, new)
  expect_identical(u$description$status, "not found")
  expect_true(new[[k]] %in% u$lines)
  expect_false(old[[k]] %in% u$lines)
  # The same, with a description the study wrote: still the current introduction.
  i <- grep("^<!-- EDIT: name the job", old)
  written <- c(old[seq_len(i - 1L)], "Replaces `nb.lvef.Boostmtree`.", old[-(i:(i + 2L))])
  u <- .upgrade_lines(written, new)
  expect_true(new[[k]] %in% u$lines)
  expect_false(old[[k]] %in% u$lines)
})

test_that("a study's comment above a carried choice is carried into the upgraded job, directly above it", {
  local_template_moved()
  root <- migration_study_fixture()
  job <- add_job("vp", "dead", "svd", root = root, qualifier = "fit")
  i <- with_rationale(job)
  upgraded <- readLines(upgrade_job(job))
  at <- grep("^PREDICTORS <- ", upgraded)
  expect_identical(upgraded[at - 2:1], rationale)
  # Written once, not doubled above the template's comment.
  expect_length(grep("^# Study note:", upgraded), 1L)
  report <- readLines(upgrade_report(job))
  expect_true(any(grepl(paste0("^- `PREDICTORS`, old lines ", i, ", ", i + 1L, ": comment .*, carried$"), report)))
  expect_false(any(grepl("Study note|imputing", report)))
})

test_that("a job whose only edit is a comment above a choice is already current", {
  root <- migration_study_fixture()
  job <- add_job("vp", "dead", "svd", root = root, qualifier = "fit")
  with_rationale(job)
  before <- readLines(job)
  expect_message(upgrade_job(job), "already current")
  expect_identical(readLines(job), before)
})

test_that("an older template's wording above a choice is template prose, and is not carried", {
  local_template_moved()
  old_wording <- "# EDIT: the candidate predictors, as an older template worded them."
  current <- readLines(template_path("vp", "fit"))
  i <- grep("^PREDICTORS <- ", current)
  archived_text <- paste(c(current[seq_len(i - 1L)], old_wording, current[-seq_len(i - 1L)]), collapse = "\n")
  sha <- digest::digest(archived_text, algo = "sha256", serialize = FALSE)
  history <- list(texts = stats::setNames(list(archived_text), sha),
                  index = data.frame(template = "vp.fit", file = "inst/templates/30_analyses/vp-fit.qmd",
                                     version = "1.5.2", sha256 = sha, first = "2026-10-30T00:00:00-04:00",
                                     last = "2026-10-30T00:00:00-04:00"))
  archive <- withr::local_tempfile(fileext = ".rds")
  saveRDS(history, archive)
  withr::local_options(hvtiRtemplates.template_history = archive)
  root <- migration_study_fixture()
  job <- add_job("vp", "dead", "svd", root = root, qualifier = "fit")
  with_rationale(job, note = c(sub("^# EDIT: ", "# ", old_wording), rationale))
  # Unstamped, as a job from that older text would be: its stamp would name that text as the base, and the
  # merge would then drop the old wording itself.
  writeLines(grep("^<!-- hvtiRtemplates: ", readLines(job), value = TRUE, invert = TRUE), job)
  upgraded <- readLines(upgrade_job(job))
  expect_false(any(grepl("as an older template worded them", upgraded)))
  at <- grep("^PREDICTORS <- ", upgraded)
  expect_identical(upgraded[at - 2:1], rationale)
})

test_that("a study's comment set off from its choice by a blank line is carried, not dropped unseen", {
  local_template_moved()
  root <- migration_study_fixture()
  job <- add_job("vp", "dead", "svd", root = root, qualifier = "fit")
  lines <- readLines(job)
  i <- grep("^PREDICTORS <- ", lines)
  top <- i - 1L
  while (grepl("^#", lines[[top]])) top <- top - 1L
  # Above the template's comment, a blank line between, and one between the
  # comment and the assignment too.
  lines <- c(lines[seq_len(top)], rationale, "", lines[(top + 1L):(i - 1L)], "", lines[-seq_len(i - 1L)])
  writeLines(lines, job)
  upgraded <- readLines(upgrade_job(job))
  # The merge keeps it where the study wrote it, above the template's comment.
  at <- grep("^# Study note:", upgraded)
  expect_length(at, 1L)
  expect_identical(upgraded[at + 0:2], c(rationale, ""))
  report <- readLines(upgrade_report(job))
  expect_true(any(grepl(paste0("^- `PREDICTORS`, old lines ", top + 1L, ", ", top + 2L, ": comment .*, carried$"),
                        report)))
})

test_that("an old template comment above a resolved choice is not carried as the study's", {
  # #510 rewrote the comments above sid-stability's REPEATS and SEED_OFFSET. A
  # job copied from the earlier text, its two markers resolved, must take the
  # new comments and drop the old ones, which only the archive can tell apart
  # from an analyst's own: neither old block carries a marker any more. A note
  # the analyst wrote there is theirs and stays.
  history <- hvtiRtemplates:::.template_history()
  # A stale archive is the defect itself, so it fails here rather than skipping.
  rows <- history$index[history$index$template == "sid.stability", , drop = FALSE]
  expect_gt(nrow(rows), 0L)
  old <- hvtiRtemplates:::.text_lines(history$texts[[rows$sha256[[order(rows$first)[[1L]]]]]])
  expect_true(any(grepl("SEED_OFFSET \\+ r, so", old)))

  for (pattern in c("^# EDIT: the number of refits", "^# EDIT: where the refit seeds start")) {
    i <- grep(pattern, old)
    old[i] <- sub("EDIT: ", "", old[i], fixed = TRUE)
  }
  old <- sub("^SUBJECT\\s+<- .*", 'SUBJECT <- "cohort"', old)
  old <- sub("^TYPE\\s+<- .*", 'TYPE <- "sid"', old)
  old <- append(old, "# Our note: 50 refits matched the earlier run.", grep("^REPEATS <- ", old))

  root <- migration_study_fixture()
  path <- file.path(root, "analyses", "sid.stability.cohort.sid.qmd")
  writeLines(old, path)
  lines <- readLines(upgrade_job(path))

  expect_false(any(grepl("SEED_OFFSET \\+ r, so", lines)))
  expect_false(any(grepl("full SID forest once", lines)))
  expect_true(any(grepl("SEED_OFFSET \\+ \\(r - 1\\) \\* M \\+ 1", lines)))
  expect_true(any(grepl("^# Our note: 50 refits matched the earlier run[.]$", lines)))
})

test_that("upgrade_job() opens the upgraded job, and never its staging copy", {
  local_template_moved()
  opened <- local_editor()
  root <- migration_study_fixture()
  job <- add_job("dc", "cohort", "eda", root = root, qualifier = "general", open = FALSE)
  expect_identical(opened$paths, character())
  upgraded <- suppressMessages(upgrade_job(job))
  expect_identical(opened$paths, upgraded)
})

test_that("upgrade_job() opens a job already current, unless open = FALSE", {
  opened <- local_editor()
  root <- migration_study_fixture()
  job <- add_job("dc", "cohort", "eda", root = root, qualifier = "general", open = FALSE)
  expect_message(same <- upgrade_job(job), "already current")
  expect_identical(opened$paths, same)
  expect_message(upgrade_job(job, open = FALSE), "already current")
  expect_identical(opened$paths, same)
})

test_that("upgrade_job() upgrades the job's runner with it, carrying the runner's choices", {
  # Asked 2026-12-09: upgrading a bh job left its runner as it was.
  root <- migration_study_fixture()
  job <- add_job("bh", "dead", "hz", root = root, open = FALSE)
  runner <- sub("[.]qmd$", ".runner.R", job)
  expect_true(file.exists(runner))
  old <- readLines(runner)
  # The study's choices: one resolved, with a note of its own, and one the current runner lacks.
  at <- grep("^N_BOOT <- ", old)
  old[at] <- "N_BOOT <- 40L"
  old <- append(old, "# Forty, so each chunk finishes overnight.", after = at - 1L)
  old <- sub("^# EDIT: this run's chunk", "# this run's chunk", old)
  old <- sub("^CHUNK <- 1L$", "CHUNK <- 3L\nOLD_RUNNER_KNOB <- 2", old)
  # As though the template's runner had moved since: a line of code it no longer has. A runner from before
  # add_job() stamped runners has no known base, so that line is not kept; a stamped runner's would be.
  old <- c(old[!grepl("^# hvtiRtemplates", old)], "stray_old_code <- TRUE")
  writeLines(unlist(strsplit(old, "\n", fixed = TRUE)), runner)

  upgraded <- upgrade_job(job, open = FALSE)
  lines <- readLines(runner)
  expect_identical(grep("^N_BOOT <- ", lines, value = TRUE), "N_BOOT <- 40L")
  expect_true("# Forty, so each chunk finishes overnight." %in% lines)
  expect_identical(grep("^CHUNK <- ", lines, value = TRUE), "CHUNK <- 3L")
  token <- paste0("ED", "IT", ":")
  expect_false(any(grepl(paste0("^# ", token, " this run's chunk"), lines)))
  i <- grep("^# OLD_RUNNER_KNOB <- 2$", lines)
  expect_length(i, 1L)
  expect_true(grepl(token, lines[[i - 1L]], fixed = TRUE))
  expect_false(any(grepl("stray_old_code", lines, fixed = TRUE)))
  expect_identical(grep("^(SUBJECT|TYPE)\\s+<- ", lines, value = TRUE), c('SUBJECT <- "dead"', 'TYPE    <- "hz"'))
  expect_no_error(parse(text = lines))
  # The old runner is archived under the job's stamp, and the report has a Runner section.
  kept <- Sys.glob(file.path(dirname(job), "_archive", paste0(sub("[.]R$", "", basename(runner)), ".*.pre-upgrade")))
  expect_length(kept, 1L)
  expect_true(any(grepl("stray_old_code", readLines(kept), fixed = TRUE)))
  report <- readLines(upgrade_report(upgraded))
  from <- which(report == "## Runner")
  expect_length(from, 1L)
  runner_part <- report[from:length(report)]
  expect_true("- `N_BOOT`" %in% runner_part)
  expect_true(any(grepl("^- `OLD_RUNNER_KNOB`, old line [0-9]+$", runner_part)))
  expect_true(any(grepl("^- `N_BOOT`, old line", runner_part)))
  expect_false(any(grepl("40L|stray", report)))
})

test_that("upgrade_job() gives a job without a runner the template's", {
  root <- migration_study_fixture()
  job <- add_job("bh", "dead", "hz", root = root, open = FALSE)
  runner <- sub("[.]qmd$", ".runner.R", job)
  unlink(runner)
  upgraded <- upgrade_job(job, open = FALSE)
  expect_identical(readLines(runner), readLines(sub("[.]qmd$", ".runner.R",
                                                    add_job("bh", "dead", "hz", root = migration_study_fixture(),
                                                            open = FALSE))))
  report <- readLines(upgrade_report(upgraded))
  expect_true(any(grepl("had no runner beside it", report, fixed = TRUE)))
})

test_that("upgrade_job() leaves the job and its runner as they were when the runner cannot be archived", {
  # Review of #778: the rollback removed the runner at its own path though it had never moved.
  root <- migration_study_fixture()
  job <- add_job("bh", "dead", "hz", root = root, open = FALSE)
  runner <- sub("[.]qmd$", ".runner.R", job)
  old_job <- readLines(job)
  old <- readLines(runner)
  old <- c(old[!grepl("^# hvtiRtemplates", old)], "stray_old_code <- TRUE")
  writeLines(old, runner)
  local_mocked_bindings(.move_file = function(from, to) FALSE)
  expect_error(upgrade_job(job, open = FALSE), "could not set the old runner aside")
  expect_identical(readLines(runner), old)
  expect_identical(readLines(job), old_job)
  expect_length(Sys.glob(file.path(dirname(job), "_archive", "*")), 0L)
})

test_that("a job whose template text the archive lacks names its install commit in the upgrade report", {
  local_template_moved()
  sha <- strrep("fedcba9876", 4L)
  root <- migration_study_fixture()
  job <- add_job("dc", "cohort", "eda", root = root, qualifier = "general")
  lines <- readLines(job)
  # A text no archive holds, as from a branch install, and code the study added in its choices chunk.
  lines <- sub("sha256:[0-9a-f]{64}", paste0("sha256:", strrep("9", 64L)), lines)
  at <- grep("^<!-- hvtiRtemplates-install: ", lines)
  lines[[at]] <- paste0("<!-- hvtiRtemplates-install: ehrlinger/hvtiRtemplates@", sha, " -->")
  i <- grep('^DATASET <- "built"', lines)
  writeLines(append(lines, "d_extra <- 1", after = i), job)
  report <- readLines(upgrade_report(upgrade_job(job, open = FALSE)))
  expect_true(any(grepl("is not known", report)))
  expect_true(any(grepl(paste0("Its install line records ehrlinger/hvtiRtemplates@", sha), report, fixed = TRUE)))
  expect_true(any(grepl(paste0("^    git show '", sha, ":inst/templates/[^']*\\.qmd'$"), report)))
  expect_true(any(grepl(paste0("^    git ls-tree -r --name-only '", sha, "' \\| grep -F -e 'dc-general\\.qmd'$"), report)))
  # Without the install line, as for a job scaffolded before 1.7.7, the report is as it was.
  job2 <- add_job("dc", "cohort2", "eda", root = root, qualifier = "general")
  lines <- readLines(job2)
  lines <- sub("sha256:[0-9a-f]{64}", paste0("sha256:", strrep("9", 64L)), lines)
  lines <- lines[!grepl("^<!-- hvtiRtemplates-install: ", lines)]
  i <- grep('^DATASET <- "built"', lines)
  writeLines(append(lines, "d_extra <- 1", after = i), job2)
  report <- readLines(upgrade_report(upgrade_job(job2, open = FALSE)))
  expect_true(any(grepl("is not known", report)))
  expect_false(any(grepl("git show|install line|archive of template texts", report)))
})

test_that("a reinstall alone leaves a job current: its install line stays as it was", {
  # Review of #853 at bf4585fa: the upgrade staged the current install's line, so a reinstall from another
  # commit, or a job from before the line existed, made a current job "out of date".
  install <- function(sha) {
    local_mocked_bindings(.github_spec = function(p) paste0("ehrlinger/hvtiRtemplates@", sha), .env = parent.frame())
  }
  root <- migration_study_fixture()
  install(strrep("a", 40L))
  job <- add_job("dc", "cohort", "eda", root = root, qualifier = "general")
  before <- readLines(job)
  expect_message(upgrade_job(job, open = FALSE), "already current")
  install(strrep("b", 40L))
  expect_message(upgrade_job(job, open = FALSE), "already current")
  expect_identical(readLines(job), before)
  # A job from before the install line existed gains none, and stays current.
  writeLines(before[!grepl("^<!-- hvtiRtemplates-install: ", before)], job)
  expect_message(upgrade_job(job, open = FALSE), "already current")
  expect_false(any(grepl("^<!-- hvtiRtemplates-install: ", readLines(job))))
  expect_false(dir.exists(file.path(dirname(job), "_archive")))
})

test_that("add_job() stamps a job's runner on R comment lines naming the runner it copied", {
  local_mocked_bindings(.github_spec = function(p) paste0("ehrlinger/hvtiRtemplates@", strrep("d", 40L)))
  job <- add_job("bh", "dead", "hz", root = migration_study_fixture(), open = FALSE)
  lines <- readLines(sub("[.]qmd$", ".runner.R", job))
  src <- system.file("runners", "bh-runner.R", package = "hvtiRtemplates")
  stamp <- hvtiRtemplates:::.read_stamp(lines, r = TRUE)
  expect_identical(stamp[c("line", "template", "sha256")],
                   list(line = 1L, template = "bh-runner.R", sha256 = digest::digest(file = src, algo = "sha256")))
  expect_identical(lines[[2L]], paste0("# hvtiRtemplates-install: ehrlinger/hvtiRtemplates@", strrep("d", 40L)))
  expect_identical(hvtiRtemplates:::.strip_r_stamp(lines)$lines,
                   hvtiRtemplates:::.set_marker_lines(readLines(src), "dead", "hz", src))
  # A job's reader does not take a runner's stamp, nor a runner's reader a stamp below the first code.
  expect_null(hvtiRtemplates:::.read_stamp(lines))
  expect_null(hvtiRtemplates:::.read_stamp(c("x <- 1", lines), r = TRUE))
  expect_null(hvtiRtemplates:::.read_stamp(sub("bh-runner.R", "../bh-runner.R", lines, fixed = TRUE), r = TRUE))
})

test_that("the archive of template texts names a runner and vars.R by their file names", {
  files <- list("inst/templates/10_data/dc-general.qmd" = charToRaw("a"), "inst/runners/bh-runner.R" = charToRaw("b"),
                "inst/study/vars.R" = charToRaw("c"))
  states <- list(list(version = "1.7.6", date = "2026-12-01", files = files))
  expect_setequal(hvtiRtemplates:::.history_from_states(states)$index$template, c("dc.general", "bh-runner.R", "vars.R"))
})

test_that("upgrade_job() keeps a study's edit to a stamped runner's code and takes the template's change", {
  # Asked 2026-12-16 (1.7.7): a runner's code edits were dropped on upgrade, every non-choice line the template's.
  study <- function(x) append(x, "d <- d[d$keep, ]  # the study's own subset", after = grep("^d <- up[$]job_data", x))
  j <- local_runner_from_archive(study)
  upgraded <- upgrade_job(j$job, open = FALSE)
  lines <- readLines(j$runner)
  expect_true("d <- d[d$keep, ]  # the study's own subset" %in% lines)
  expect_true("hz_art <- hz_read$value" %in% lines)
  expect_false(any(grepl('hz_read[["value"]]', lines, fixed = TRUE)))
  expect_false(any(grepl(paste0("ED", "IT:"), lines, fixed = TRUE) & grepl("upgrade_job()", lines, fixed = TRUE)))
  expect_identical(hvtiRtemplates:::.read_stamp(lines, r = TRUE)$sha256,
                   digest::digest(file = system.file("runners", "bh-runner.R", package = "hvtiRtemplates"),
                                  algo = "sha256"))
  expect_no_error(parse(text = lines))
  report <- readLines(upgrade_report(upgraded))
  expect_true(any(grepl("merged with the runner it was copied from", report, fixed = TRUE)))
  expect_true(any(grepl("Your edits were kept, with the template's changes around them.", report, fixed = TRUE)))
})

test_that("upgrade_job() marks a line of a stamped runner that the study and the template both changed", {
  both <- function(x) sub('^hz_art <- hz_read\\[\\["value"\\]\\]$', 'hz_art <- hz_read[["value"]][1L]', x)
  j <- local_runner_from_archive(both)
  report <- readLines(upgrade_report(upgrade_job(j$job, open = FALSE)))
  lines <- readLines(j$runner)
  at <- which(lines == 'hz_art <- hz_read[["value"]][1L]')
  expect_length(at, 1L)
  expect_match(lines[[at + 1L]], "upgrade_job\\(\\): you and the template both changed")
  expect_true("# hz_art <- hz_read$value" %in% lines)
  expect_true(any(grepl("in 1 place the template changed the same code", report, fixed = TRUE)))
})

test_that("a stamped runner whose text the archive lacks upgrades as an unstamped one, and says where git has it", {
  # Review of #866 at d65b735b: merged as one chunk with no base, an unedited runner kept its old code with the
  # whole current runner commented out below it, 249 lines made 498.
  local_mocked_bindings(.github_spec = function(p) paste0("ehrlinger/hvtiRtemplates@", strrep("e", 40L)))
  j <- local_runner_from_archive(sha = strrep("9", 64L))
  before <- readLines(j$runner)
  report <- readLines(upgrade_report(upgrade_job(j$job, open = FALSE)))
  lines <- readLines(j$runner)
  src <- system.file("runners", "bh-runner.R", package = "hvtiRtemplates")
  expect_identical(hvtiRtemplates:::.strip_r_stamp(lines)$lines,
                   hvtiRtemplates:::.set_marker_lines(readLines(src), "dead", "hz", src))
  expect_length(lines, length(before))
  expect_false(any(grepl("upgrade_job():", lines, fixed = TRUE)))
  expect_identical(hvtiRtemplates:::.read_stamp(lines, r = TRUE)$sha256, digest::digest(file = src, algo = "sha256"))
  expect_true(any(grepl("with a text this install's archive does not hold", report, fixed = TRUE)))
  expect_true(paste0("    git show '", strrep("e", 40L), ":inst/runners/bh-runner.R'") %in% report)
})

test_that("a stamped runner carries its notes and choices, sets aside one not placed and resets FINISHED", {
  # Review of #866: the tests of these ran on unstamped runners only.
  study <- function(x) {
    at <- grep("^N_BOOT <- ", x)
    x[at] <- "N_BOOT <- 40L"
    x <- append(x, "# Forty, so each chunk finishes overnight.", after = at - 1L)
    x <- sub("^CHUNK <- 1L$", "CHUNK <- 3L", x)
    x <- append(x, "OLD_RUNNER_KNOB <- 2", after = grep("^CHUNK <- 3L$", x))
    sub("^FINISHED <- FALSE$", "FINISHED <- TRUE", x)
  }
  j <- local_runner_from_archive(study)
  old <- readLines(j$runner)
  report <- readLines(upgrade_report(upgrade_job(j$job, open = FALSE)))
  lines <- readLines(j$runner)
  expect_identical(grep("^N_BOOT <- ", lines, value = TRUE), "N_BOOT <- 40L")
  expect_identical(grep("^CHUNK <- ", lines, value = TRUE), "CHUNK <- 3L")
  expect_true("# Forty, so each chunk finishes overnight." %in% lines)
  # The template changed a line, so the runner changed, and FINISHED is the template's again.
  expect_true("hz_art <- hz_read$value" %in% lines)
  expect_identical(grep("^FINISHED <- ", lines, value = TRUE), "FINISHED <- FALSE")
  expect_true(any(grepl("`FINISHED` is reset to `FALSE`", report, fixed = TRUE)))
  i <- grep("^# OLD_RUNNER_KNOB <- 2$", lines)
  expect_length(i, 1L)
  expect_true(grepl(paste0("ED", "IT", ":"), lines[[i - 1L]], fixed = TRUE))
  # Old line numbers are the old runner file's own, stamp lines counted.
  expect_true(paste0("- `OLD_RUNNER_KNOB`, old line ", grep("^OLD_RUNNER_KNOB <- 2$", old)) %in% report)
  expect_true(paste0("- `N_BOOT`, old line ", grep("^# Forty", old)) %in% report)
  expect_no_error(parse(text = lines))
})

test_that("a stamp goes after a shebang, and every stamp pair in a header is taken out", {
  f <- withr::local_tempfile(lines = c("#!/usr/bin/env Rscript", "# a runner", "x <- 1"))
  src <- withr::local_tempfile(lines = "x <- 1")
  hvtiRtemplates:::.stamp_r_file(f, "bh-runner.R", src)
  lines <- readLines(f)
  expect_identical(lines[[1L]], "#!/usr/bin/env Rscript")
  expect_identical(hvtiRtemplates:::.read_stamp(lines, r = TRUE)$line, 2L)
  twice <- append(lines, lines[2:3], after = 4L)
  s <- hvtiRtemplates:::.strip_r_stamp(twice)
  expect_identical(s$lines, c("#!/usr/bin/env Rscript", "# a runner", "x <- 1"))
  expect_identical(s$head, lines[2:3])
  expect_identical(s$kept, c(1L, 4L, 7L))
})

test_that("a runner whose code is current is left as it is, stamped or not, whatever the install", {
  install <- function(sha) {
    local_mocked_bindings(.github_spec = function(p) paste0("ehrlinger/hvtiRtemplates@", sha), .env = parent.frame())
  }
  install(strrep("a", 40L))
  job <- add_job("bh", "dead", "hz", root = migration_study_fixture(), open = FALSE)
  runner <- sub("[.]qmd$", ".runner.R", job)
  before <- readLines(runner)
  install(strrep("b", 40L))
  expect_message(upgrade_job(job, open = FALSE), "already current")
  expect_identical(readLines(runner), before)
  # A runner from before runners were stamped gains no stamp when nothing else would change.
  writeLines(before[-(1:2)], runner)
  expect_message(upgrade_job(job, open = FALSE), "already current")
  expect_identical(readLines(runner), before[-(1:2)])
  expect_false(dir.exists(file.path(dirname(job), "_archive")))
})

test_that("after the FINISHED reset, an unstamped runner's report gives the old file's line numbers", {
  # Found in review of #866: the reset reran the carry without the FINISHED line, so every old line below it was
  # reported one short. On main since the reset was added.
  token <- paste0("ED", "IT", ":")
  tmpl <- c(paste("#", token, "set FINISHED to TRUE once every marker below is worked."), "FINISHED <- FALSE",
            "if (!FINISHED) stop(\"unfinished\")", "N_BOOT <- 100L", "run(N_BOOT)")
  old <- c("# set FINISHED to TRUE once every marker below is worked.", "FINISHED <- TRUE",
           "if (!FINISHED) stop(\"unfinished\")", "# the study's note", "N_BOOT <- 40L", "OLD_KNOB <- 1",
           "run(N_BOOT, OLD_KNOB)")
  dir <- withr::local_tempdir()
  staged <- file.path(dir, "new.runner.R")
  runner <- file.path(dir, "job.runner.R")
  writeLines(tmpl, staged)
  writeLines(old, runner)
  r <- .upgrade_runner(runner, staged, runner)
  expect_identical(r$u$reset, "FINISHED")
  report <- .runner_report(r, file.path(dir, "old"), dir)
  expect_true("- `OLD_KNOB`, old line 6" %in% report)
  expect_true("- `N_BOOT`, old line 4" %in% report)
})

test_that("a version bump alone leaves a job current: a stamp naming the same text keeps its version", {
  # Review of 1.7.7: after the history rebuild a job whose template text was unchanged differed only on its
  # stamp's version, so upgrade_job() rewrote every job and wrote an _archive pair for each. 1.7.5 stands in
  # for any version but this install's.
  root <- migration_study_fixture()
  job <- add_job("dc", "cohort", "eda", root = root, qualifier = "general")
  lines <- readLines(job)
  at <- hvtiRtemplates:::.read_stamp(lines)$line
  lines[[at]] <- sub(" [0-9.]+ sha256:", " 1.7.5 sha256:", lines[[at]])
  writeLines(lines, job)
  before <- readBin(job, "raw", file.size(job))
  expect_message(upgrade_job(job, open = FALSE), "already current with its template; nothing changed", fixed = TRUE)
  expect_identical(readBin(job, "raw", file.size(job)), before)
  expect_false(dir.exists(file.path(dirname(job), "_archive")))
  # A stamp naming another text is still out of date.
  lines[[at]] <- sub("sha256:[0-9a-f]{64}", paste0("sha256:", strrep("0", 64L)), lines[[at]])
  writeLines(lines, job)
  suppressMessages(upgrade_job(job, open = FALSE))
  expect_true(dir.exists(file.path(dirname(job), "_archive")))
})

test_that("a version bump alone leaves a runner current: its stamp keeps the version it names", {
  root <- migration_study_fixture()
  job <- add_job("bh", "dead", "hz", root = root, open = FALSE)
  runner <- sub("[.]qmd$", ".runner.R", job)
  lines <- readLines(runner)
  at <- hvtiRtemplates:::.read_stamp(lines, r = TRUE)$line
  lines[[at]] <- sub(" [0-9.]+ sha256:", " 1.7.5 sha256:", lines[[at]])
  # The study's own code is kept as it is, too.
  lines <- append(lines, "d <- d[d$keep, ]  # the study's own subset", after = grep("^d <- up[$]job_data", lines))
  writeLines(lines, runner)
  before <- readBin(runner, "raw", file.size(runner))
  expect_message(upgrade_job(job, open = FALSE), "already current with its template; nothing changed", fixed = TRUE)
  expect_identical(readBin(runner, "raw", file.size(runner)), before)
  expect_false(dir.exists(file.path(dirname(job), "_archive")))
})
