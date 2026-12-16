# One of the slowest files in a CRAN-mode check, so it runs only with NOT_CRAN=true, as on CI and in devtools::test(),
# to keep R CMD check --as-cran under CRAN's 10-minute budget.
testthat::skip_on_cran()

test_that("template_list() has the expected shape", {
  tl <- template_list()
  expect_s3_class(tl, "data.frame")
  expect_s3_class(tl, "hvti_template_list")
  expect_named(tl, c("name", "prefix", "qualifier", "folder", "title", "description", "call", "file"))
})

test_that("template_list() finds templates in taxonomy subfolders", {
  # Templates live one level down, under the taxonomy folder they scaffold into,
  # so the glob must recurse. A non-recursive glob would report zero templates
  # and every downstream test would pass vacuously.
  tl <- template_list()
  expect_true("ac" %in% tl$prefix)
  i <- match("ac", tl$prefix)
  # `folder` is the taxonomy name, with the directory's ordering digits
  # stripped: the template sits in `20_distributions/`.
  expect_equal(tl$folder[[i]], "distributions")
  expect_equal(tl$name[[i]], "ac")
})

test_that("template_list() reads folder from the directory, not the taxonomy", {
  # The filesystem is the authority on where a template lives. Joining through
  # hvti_taxonomy() instead would report the folder the prefix is *filed* under
  # even when the file sits somewhere else -- hiding exactly the mistake the
  # cross-check in test-taxonomy.R exists to catch.
  # `folder` is the directory with its ordering digits stripped, so this
  # compares against the stripped name rather than the raw one.
  tl <- template_list()
  expect_equal(tl$folder,
               hvtiRtemplates:::.folder_name(basename(dirname(tl$file))))
})

test_that("every listed template exists and every template file is listed", {
  tl <- template_list()
  dir <- system.file("templates", package = "hvtiRtemplates")
  skip_if(dir == "", "templates not installed")
  on_disk <- list.files(dir, pattern = "[.]qmd$", recursive = TRUE)
  expect_setequal(tl$file, file.path(dir, on_disk))
  expect_true(all(file.exists(tl$file)))
})

test_that("template_path() resolves a prefix", {
  expect_true(file.exists(template_path("ac")))
  expect_error(template_path("zz"), "unknown template")
})

test_that("every template prefix is in the taxonomy", {
  tl <- template_list()
  expect_true(all(tl$prefix %in% hvti_taxonomy()$prefix))
})

test_that(".template_fields() parses a structured template name", {
  # A template is named "<prefix>[-<qualifier>].qmd". The ordinal was dropped
  # on 2026-09-03: `NN` duplicated the directory and `MM` asserted an order
  # among a folder's templates that does not exist. The digits now live on the
  # directory.
  expect_equal(hvtiRtemplates:::.template_fields("ac.qmd")$prefix, "ac")
  expect_true(is.na(hvtiRtemplates:::.template_fields("ac.qmd")$qualifier))
  expect_equal(hvtiRtemplates:::.template_fields("rfs.qmd")$prefix, "rfs")
})

test_that(".template_fields() no longer accepts an ordinal", {
  # The old shape must not keep parsing, or a file left over from before the
  # 2026-09-03 change would be read as a template whose prefix is "03".
  expect_true(is.na(hvtiRtemplates:::.template_fields("03.01-ac.qmd")$prefix))
})

test_that(".folder_name() strips the directory's ordering digits", {
  expect_equal(hvtiRtemplates:::.folder_name("20_distributions"), "distributions")
  expect_equal(hvtiRtemplates:::.folder_name("90_estimates"), "estimates")
  # A directory with no numeric prefix is returned unchanged, so the function
  # is safe on a hand-made path.
  expect_equal(hvtiRtemplates:::.folder_name("distributions"), "distributions")
})

test_that(".template_fields() returns NA for a name it cannot parse", {
  # NA rather than an error: template_list() reports what is on disk, and a
  # stray file should not stop it. The unclassified-prefix test in
  # test-taxonomy.R is what turns an unparsed name into a build failure.
  # `ac.qmd` now PARSES, so it cannot stand for an unparseable name any more.
  expect_true(is.na(hvtiRtemplates:::.template_fields("README.md")$prefix))
  expect_true(is.na(hvtiRtemplates:::.template_fields("ac.Rmd")$prefix))
  expect_true(is.na(hvtiRtemplates:::.template_fields("a c.qmd")$prefix))
})

test_that("no two templates share a (prefix, qualifier) pair", {
  # This asserted "no two templates share a prefix" until 2026-09-02, because
  # `template_path()` and `add_job()` resolved with `match()`, which takes the
  # first hit silently. Both now resolve on the pair and error rather than
  # guess, so a prefix carrying several job types is the intended state and
  # the old form would have blocked the first one from landing. What must
  # still hold is that the PAIR is unique, since that is what identifies a
  # template. Raised by Copilot on #76.
  # Duplicated() on the two COLUMNS, not on a pasted key. paste() coerces
  # NA_character_ to the literal "NA", so an unqualified template would
  # collide with one qualified `NA`, which `[A-Za-z0-9_]+` permits. That is
  # the same NA-versus-string collapse this branch has already fixed twice,
  # and baking a sentinel into the test would hide it a third time.
  tl <- template_list()
  named <- tl[!is.na(tl$prefix), c("prefix", "qualifier"), drop = FALSE]
  expect_false(any(duplicated(named)))
})

test_that("a prefix is either wholly qualified or wholly unqualified", {
  # A mixed prefix would offer `<none>` in the ambiguity menu while
  # `.select_template()` has no way to ask for it, so the error would name a
  # choice the API cannot honor. Decomposing a prefix means naming every job
  # under it, not just the new ones.
  tl <- template_list()
  mixed <- vapply(
    split(tl$qualifier, tl$prefix),
    function(q) any(is.na(q)) && any(!is.na(q)),
    logical(1)
  )
  expect_false(any(mixed))
})

test_that("every installed template's name parses", {
  # .template_fields() returns NA rather than erroring on a name it cannot
  # parse, so a stray file does not stop template_list(). But nothing on disk
  # should actually BE that stray file: an unparseable template name is a real
  # defect, and letting it through as an NA prefix produces three confusing
  # downstream failures (the taxonomy folder check, the taxonomy cross-check,
  # and the "every template exists" check) instead of one test that names the
  # actual problem. This is that one test.
  tl <- template_list()
  expect_false(any(is.na(tl$prefix)),
               info = "a template file name did not match <prefix>[-<qualifier>].qmd")
})

test_that("every template directory carries ordering digits", {
  # The digits are what order the folders now that no filename carries them.
  # A directory without them sorts arbitrarily among the rest.
  dirs <- list.dirs(system.file("templates", package = "hvtiRtemplates"),
                    full.names = FALSE, recursive = FALSE)
  skip_if(length(dirs) == 0, "templates are not installed")
  expect_true(all(grepl("^[0-9]{2}_", dirs)),
              info = paste("undigited:", paste(dirs[!grepl("^[0-9]{2}_", dirs)],
                                               collapse = ", ")))
})

test_that("every template's setup chunk runs the EDIT: guard through .job_setup()", {
  # The EDIT: markers are only a convention until something checks them.
  # README.md claims a job still containing one has not been finished; the
  # guard .job_setup() runs is what makes that true. Issue #27: an unedited job
  # rendered green over a single dummy stratum because the derive chunk indexed
  # a placeholder column and R treats a zero-length index as a silent no-op.
  #
  # This test is what stops a FUTURE template shipping without the guard, or
  # carrying a copy of it that drifts from the package's: the guard is one
  # function now (it was about 30 lines pasted into every template).
  tl <- template_list()
  skip_if(nrow(tl) == 0L, "no templates installed")
  for (f in tl$file) {
    src <- readLines(f, warn = FALSE)
    info <- basename(f)
    expect_true(any(grepl("hvtiRtemplates:::.job_setup(SUBJECT, TYPE, envir = environment()", src, fixed = TRUE)),
                info = info)
    expect_false(any(grepl("unresolved", src, fixed = TRUE) & grepl("marker(s)", src, fixed = TRUE)), info = info)
    expect_false(any(grepl("label: guard-edits", src, fixed = TRUE)), info = info)
    # bd alone keeps a marker's source line out of its report and names no data in its box.
    keeps_source_out <- grepl("^\\.job <- .*\\(SUBJECT, TYPE, envir = environment\\(\\), show_markers = FALSE, ", src)
    expect_identical(any(keeps_source_out & grepl("box_data = FALSE\\)$", src)), identical(info, "bd.qmd"), info = info)
  }
})

test_that("the guard drafts by default and stops when strict", {
  # Runs the package's guard, so an inverted branch, a dropped banner, or an
  # unrecognized value that drafts instead of stopping fails here. The guard
  # reads the file being rendered, which a render supplies as
  # knitr::current_input() and this test mocks.
  skip_if_not_installed("knitr")
  job <- tempfile(fileext = ".qmd")
  local_mocked_bindings(current_input = function(...) job, .package = "knitr")
  old <- Sys.getenv("HVTI_TEMPLATE_STRICT", unset = NA)
  run <- function(strict, ...) {
    if (is.na(strict)) Sys.unsetenv("HVTI_TEMPLATE_STRICT") else Sys.setenv(HVTI_TEMPLATE_STRICT = strict)
    capture.output(hvtiRtemplates:::.guard_edits(...))
  }
  marker <- paste0("# ", paste0("ED", "IT", ":"), " choose the endpoint")

  # tryCatch(finally =) rather than withr, which this package does not suggest.
  tryCatch({
    writeLines("finished job", job)
    expect_silent(out <- run(NA))
    expect_length(out, 0L)

    writeLines(c("some prose", marker), job)
    for (v in list(NA, "0", "false", "no", "FALSE")) {
      expect_warning(out <- run(v), "Rendering as a draft")
      expect_true(any(grepl("DRAFT", out, fixed = TRUE)), info = v)
      expect_true(any(grepl("choose the endpoint", out, fixed = TRUE)), info = v)
      # bd's banner gives the marker COUNT only: its report shows no source, and a
      # marker line can sit beside an EXCLUDE rule that names a patient.
      suppressWarnings(console <- capture.output(out <- run(v, show_source = FALSE), type = "message"))
      expect_true(any(grepl("1 unresolved markers remain", out, fixed = TRUE)), info = v)
      expect_false(any(grepl("choose the endpoint", out, fixed = TRUE)), info = v)
      expect_true(any(grepl("choose the endpoint", console, fixed = TRUE)), info = v)
    }
    for (v in c("1", "true", "yes")) {
      expect_error(run(v), "unresolved", info = v)
    }
    expect_error(run("ture"), "HVTI_TEMPLATE_STRICT is 'ture'")
  }, finally = {
    unlink(job)
    if (is.na(old)) Sys.unsetenv("HVTI_TEMPLATE_STRICT") else Sys.setenv(HVTI_TEMPLATE_STRICT = old)
  })
})

test_that("no template writes the edit marker token literally", {
  # A regression test for a trap that is invisible on inspection. Quarto knits
  # through an intermediate and knitr::current_input() returns THAT file, so a
  # guard scanning it reads its own chunk too. A guard that searches for the
  # token as a bare string literal therefore matches its OWN source line, and
  # fires on every render, finished or not. Measured when the guard was
  # written: a probe found three markers in a file containing two.
  #
  # So the token must be constructed, e.g. paste0("ED", "IT", ":"), and no
  # template may contain the literal outside a genuine marker. A genuine marker
  # is followed by prose; the literal inside a grep()/gsub()/pattern argument
  # is not. This test will look pointless later. It is not: without it the
  # obvious "cleanup" edit silently makes every finished job unrenderable.
  tl <- template_list()
  skip_if(nrow(tl) == 0L, "no templates installed")
  tok <- paste0("ED", "IT", ":")
  for (f in tl$file) {
    src <- readLines(f, warn = FALSE)
    quoted <- grepl(paste0("[\"']", tok), src)
    expect_false(any(quoted),
                 info = paste0("template ", basename(f), " contains the marker ",
                               "token as a string literal at line(s) ",
                               paste(which(quoted), collapse = ", "),
                               " -- its guard will match its own source"))
  }
})

test_that("no template carries placeholder prose outside an EDIT marker", {
  # Resolving a marker deletes the marker. A placeholder sentence beside it, such
  # as "Describe the question here.", is ordinary prose and survives into the
  # rendered report (#182). Every placeholder belongs inside the marked comment.
  # `prose` is the document with its chunks and its comments removed, which is
  # what a finished report would still say.
  prose <- function(src) {
    txt <- paste(src, collapse = "\n")
    txt <- gsub("(?s)<!--.*?-->", "", txt, perl = TRUE)
    txt <- gsub("(?ms)^```.*?^```", "", txt, perl = TRUE)
    txt <- sub("(?s)^---.*?\n---\n", "", txt, perl = TRUE)
    # One line, so a sentence wrapped across two source lines is still one match.
    gsub("\\s+", " ", txt)
  }
  # A template path left as a slot; "Replaces `x`: describe ...", an instruction;
  # and the instruction sentences themselves.
  phrases <- c("<(job|outcome)>", "Replaces `[^`]*`:", "\\b(describe|paste) its\\b",
               "\\bdescribe the (question|phase structure) here", "\\bsay which (variant)?\\.",
               "\\bcompared here and the horizon", "\\blist the trend figures",
               # Any other instruction to the author that ends in "here".
               "\\b(describe|paste|name|state) [^.]{0,80}\\bhere\\b")
  placeholder <- paste(phrases, collapse = "|")
  found <- function(src) {
    txt <- prose(src)
    regmatches(txt, gregexpr(placeholder, txt, ignore.case = TRUE, perl = TRUE))[[1L]]
  }
  # The rule can fail: a placeholder left beside its marker is caught, wrapped
  # across lines or not, and the same sentence inside the marker is not.
  head <- c("---", "title: x", "---", "<!-- EDIT: say it. -->", "")
  expect_length(found(c(head, "Describe the question", "here.")), 1L)
  expect_length(found(c("---", "title: x", "---", "<!-- EDIT: say it. Describe the question here. -->", "", "Prose.")), 0L)
  tl <- template_list()
  skip_if(nrow(tl) == 0L, "no templates installed")
  for (f in tl$file) {
    expect_identical(found(readLines(f, warn = FALSE)), character(0), info = basename(f))
  }
})

test_that("the hvtiRutilities helpers templates call are declared and exported", {
  # The trigger this exists for: adding a template that calls a NEWER helper
  # silently leaves DESCRIPTION's `hvtiRutilities (>= x.y.z)` behind. An install
  # then satisfies DESCRIPTION and ships a template whose helper does not
  # exist -- and it fails at RENDER time, in a study, far from the install.
  #
  # This cannot check the version bound itself (CI installs the latest, not the
  # declared minimum). What it does is make the trigger loud: a template that
  # starts calling a helper outside this list fails here, and whoever adds it
  # is standing in the right place to ask whether DESCRIPTION needs bumping.
  declared <- c(
    "read_built", "study_config", "assert_cohort", "cohort_counts",  # >= 1.0.0
    "hvti_taxonomy", "sas_path",
    "sas_variable_block", "covariate_audit", "covariates_to_numeric",
    "imputed_levels", "pool_collinear_pairs", "selection_crowding",  # >= 1.1.4
    "concept_map", "verify_manifest", "proc_means",
    "study_dir", "proc_contents", "built_path", "study_root",  # >= 1.1.12
    "proc_freq",  # >= 1.2.0
    "followup_check",  # >= 1.4.1
    "study_abbreviations",  # >= 1.4.2
    "label_map", "get_label",
    "cache_fit", "capture_provenance", "provenance_data", "publish_provenance",  # >= 1.3.1
    "register_data", "update_manifest",  # >= 1.5.3 (claims bd's build record)
    "cache_would_fit",  # >= 1.5.11 (nb-boostmtree_fit's memory guard asks whether the fit will run)
    "declare_data",  # >= 1.5.12 (bd names its working file in _study.yml on a first render)
    "proc_print"  # >= 1.5.17 (bd's named checks print rows to the console only)
    # register_data() and declare_data() are called with file =, >= 1.5.20,
    # and every helper here takes its *_col(s) argument names, >= 1.5.24
  )
  skip_if_not_installed("hvtiRutilities")
  ns <- getNamespaceExports("hvtiRutilities")
  expect_true(all(declared %in% ns),
              info = paste("declared but not exported:",
                           paste(setdiff(declared, ns), collapse = ", ")))

  tl <- template_list()
  skip_if(nrow(tl) == 0L, "no templates installed")
  used <- character(0)
  for (f in tl$file) {
    src <- readLines(f, warn = FALSE)
    # CODE CHUNKS ONLY. Scanning the whole file matches prose too -- these
    # templates discuss `read_clinical_data()` in their narrative without
    # calling it -- and a test that fires on a comment is a test that gets
    # deleted.
    fence <- grepl("^```", src)
    in_chunk <- cumsum(fence) %% 2 == 1 & !fence
    code <- src[in_chunk]
    code <- sub("#.*$", "", code)          # and not in a code comment either
    # A name inside a longer one is not a call to it: `.cache_would_fit(` is this
    # package's own helper, not hvtiRutilities' cache_would_fit().
    hits <- gregexpr("(?<![A-Za-z0-9_.])[A-Za-z_][A-Za-z0-9_.]*(?=\\()", code, perl = TRUE)
    calls <- unlist(regmatches(code, hits))
    used <- c(used, intersect(unique(calls), ns))
  }
  expect_true(all(unique(used) %in% declared),
              info = paste("template calls an hvtiRutilities helper not in the",
                           "declared list -- check DESCRIPTION's version bound:",
                           paste(setdiff(unique(used), declared), collapse = ", ")))
})

test_that("a template calling register_data(file =) stops in setup below hvtiRutilities 1.5.24", {
  # A job copied into a study runs against that study's locked library, not this
  # package's DESCRIPTION floor. Below 1.5.20, register_data(file =) fails with
  # "unused argument" only when it is reached, after the job has written its
  # output, and below 1.5.24 so does key_cols =. Run each such template's real
  # setup chunk as 1.5.23 and require the stop there, before any output chunk.
  tl <- template_list()
  skip_if(nrow(tl) == 0L, "no templates installed")
  calls_file <- vapply(tl$file, function(f) {
    src <- readLines(f, warn = FALSE)
    fence <- grepl("^```", src)
    code <- sub("#.*$", "", src[cumsum(fence) %% 2 == 1 & !fence])
    grepl("(register_data|declare_data)\\([^)]*\\bfile\\s*=", paste(code, collapse = " "))
  }, logical(1))
  # A known positive: bd and sid-clusters, so a broken detector cannot pass empty.
  expect_true(all(c("bd.qmd", "sid-clusters.qmd") %in% basename(tl$file[calls_file])))
  for (f in tl$file[calls_file]) {
    src <- readLines(f, warn = FALSE)
    start <- grep("^#\\|\\s*label:\\s*setup\\s*$", src)[1L]
    expect_false(is.na(start), info = basename(f))
    end <- start + grep("^```\\s*$", src[-seq_len(start)])[1L] - 1L
    setup <- gsub('utils::packageVersion("hvtiRutilities")', 'package_version("1.5.23")',
                  src[start:end], fixed = TRUE)
    needs <- setdiff(.template_packages(f)$package, "hvtiRutilities")
    for (p in needs) skip_if_not_installed(p)
    withr::local_dir(withr::local_tempdir())
    expect_error(eval(parse(text = setup), envir = new.env(parent = globalenv())),
                 # 1.5.24 or later: sid-clusters needs 1.5.27 for the .rds it registers (#618).
                 "hvtiRutilities >= 1\\.5\\.(2[4-9]|[3-9][0-9])", info = basename(f))
  }
})

test_that("endpoint-driven templates own explicit cohort definitions", {
  # `_study.yml` registers a dataset; it cannot know which rows or endpoint a
  # later job will analyze. These templates must therefore carry the event,
  # time, and SAS-reconciled counts their own cohort gates use. Removing an
  # argument or restoring the old study-owned prose must make this contract
  # fail before an incomplete job can render as checked.
  tl <- template_list()
  template_code <- lapply(tl$file, function(f) {
    src <- readLines(f, warn = FALSE)
    fence <- grepl("^```", src)
    src[cumsum(fence) %% 2 == 1 & !fence]
  })
  helper_calls <- unlist(lapply(template_code, function(code) {
    code[grepl("\\b(assert_cohort|cohort_counts)\\(", code)]
  }), use.names = FALSE)
  count_calls <- helper_calls[grepl("\\bcohort_counts\\(", helper_calls)]
  assert_calls <- helper_calls[grepl("\\bassert_cohort\\(", helper_calls)]

  expect_true(all(grepl("time_col = [^,]+, event_col = [^)]+\\)", count_calls)),
              info = "every shipped cohort_counts() call needs its job event and time")
  expect_true(all(grepl("expected = [^,]+, time_col = [^,]+, event_col = [^)]+\\)", assert_calls)),
              info = "every shipped assert_cohort() call needs expected counts, event, and time")

  cohort_section <- function(src) {
    start <- grep("^## Cohort", src)
    stopifnot(length(start) == 1L)
    end <- grep("^## ", src)
    end <- end[end > start]
    src[seq.int(start, if (length(end)) end[[1L]] - 1L else length(src))]
  }

  # The first jobs of a hazard set. hm, hp and hs take these counts from the
  # upstream hand-off instead (#177), which test-hazard-chain.R asserts. Both
  # take them as optional, ac since the biostats team review (2026-10-21) and hz
  # since 2026-11-30 to match, and check them only when given.
  templates <- c(ac = "EVENT", hz = "EVENT")
  shipped <- c(
    ac = "^EXPECTED <- NULL$",
    hz = "^EXPECTED <- NULL$"
  )
  cohort <- vapply(names(templates), data_name, "")
  asserted <- c(ac = "^if \\(!is.null\\(EXPECTED\\)\\) ", hz = "^if \\(!is.null\\(EXPECTED\\)\\) ")
  for (prefix in names(templates)) {
    src <- readLines(hazard_template(prefix), warn = FALSE)
    event <- templates[[prefix]]
    info <- paste0(prefix, ".qmd")

    expect_true(any(grepl(shipped[[prefix]], src)), info = paste(info, "does not ship its expected counts as designed"))
    expect_true(any(grepl(
      paste0("^cc <- cohort_counts\\(", cohort[[prefix]], ", time_col = TIME, event_col = ", event, "\\)$"),
      src
    )), info = paste(info, "does not count its own event and time columns"))
    expect_true(any(grepl(
      paste0(asserted[[prefix]], "assert_cohort\\(", cohort[[prefix]], ", expected = EXPECTED, time_col = TIME, event_col = ",
             event, "\\)$"),
      src
    )), info = paste(info, "does not assert its own expected counts"))
    expect_false(grepl("_study[.]yml.*cohort|cohort.*_study[.]yml",
                       paste(cohort_section(src), collapse = " "), ignore.case = TRUE),
                 info = paste(info, "still describes the study registration as cohort authority"))
  }
})

test_that("the bh template reports through hvtiRbootstrap, not its own copy", {
  src <- readLines(template_path("bh"), warn = FALSE)
  code <- sub("#.*$", "", src)          # and not in a code comment either

  # The reporting layer is the point of Batch 2a: bl, br and bc are thin only
  # because these calls live in the package. A hand-edit that inlines one of
  # them back into this file makes four reports to hand-sync again.
  for (fn in c("boot_validate", "boot_provenance", "boot_seeds", "boot_dropped",
               "boot_health", "boot_frequencies", "boot_concepts")) {
    expect_true(any(grepl(paste0(fn, "("), code, fixed = TRUE)),
                info = paste(fn, "is not called by the bh template"))
  }

  # boot_health() reports and never stops, so the two refusals are the
  # template's own. A report that renders green over a screen which selected
  # nothing is the failure these prevent.
  expect_true(any(grepl("The screen selected NOTHING", code, fixed = TRUE)))
  expect_true(any(grepl("returned the SAME fit", code, fixed = TRUE)))
})

test_that("the thin bootstrap templates report through hvtiRbootstrap", {
  for (prefix in c("bl", "br", "bc")) {
    src <- readLines(template_path(prefix), warn = FALSE)
    # Comments stripped first. These templates NARRATE the reporting layer --
    # the setup chunk's version-floor comment names boot_bag() -- so matching
    # raw source would let a hand-edit delete a live call, leave the comment,
    # and keep this green.
    code <- sub("#.*$", "", src)

    for (fn in c("boot_validate", "boot_provenance", "boot_seeds",
                 "boot_dropped", "boot_health", "boot_frequencies",
                 "boot_concepts")) {
      expect_true(any(grepl(paste0(fn, "("), code, fixed = TRUE)),
                  info = paste(fn, "is not called by the", prefix, "template"))
    }

    # The refusals boot_health() cannot make for itself. It reports and never
    # stops, so a screen that selected nothing renders green without these.
    expect_true(any(grepl("selected NOTHING", code, fixed = TRUE)),
                info = paste(prefix, "lost the empty-screen refusal"))
    expect_true(any(grepl("returned the SAME fit", code, fixed = TRUE)),
                info = paste(prefix, "lost the flat-bootstrap refusal"))
  }
})

test_that("the thin bootstrap templates carry no phase dimension", {
  for (prefix in c("bl", "br", "bc")) {
    src <- readLines(template_path(prefix), warn = FALSE)
    fence <- grepl("^```", src)
    in_chunk <- cumsum(fence) %% 2 == 1 & !fence
    code <- sub("#.*$", "", src[in_chunk])

    # PHASE_OF must be NULL and must stay NULL. A splitting rule that matches
    # nothing still adds a phase column of empty strings, and every grouped
    # table would then group by a column that says nothing -- silently, since
    # no count changes and no error is raised.
    ph <- grep("^\\s*PHASE_OF\\s*<-", code, value = TRUE)
    expect_length(ph, 1L)
    expect_match(ph, "NULL", info = paste(prefix, "supplies a phase rule"))

    # No table may select or order by a phase column: with phase = NULL the
    # reporting layer returns none, so a reference is an error at render time.
    # `phase = PHASE_OF` is the argument, not a column, and is excluded.
    cols <- sub("phase = PHASE_OF", "", code, fixed = TRUE)
    expect_false(any(grepl("\\$phase|\"phase\"|~phase", cols)),
                 info = paste(prefix, "references a phase column"))
  }
})

test_that("the thin bootstrap templates read one screen, not pooled chunks", {
  # bh pools chunks because a hazard screen is days of compute. These are not,
  # and a chunked run is pooled in the RUNNER -- the only place that knows how
  # many chunks it launched. A template that grew a pooling branch has taken on
  # a decision it cannot make correctly.
  for (prefix in c("bl", "br", "bc")) {
    src <- readLines(template_path(prefix), warn = FALSE)
    fence <- grepl("^```", src)
    code <- sub("#.*$", "", src[cumsum(fence) %% 2 == 1 & !fence])
    expect_false(any(grepl("boot_pool_chunks(", code, fixed = TRUE)),
                 info = paste(prefix, "pools chunks in the template"))
    expect_true(any(grepl("BOOT_PREFIX", code, fixed = TRUE)),
                info = paste(prefix, "has no BOOT_PREFIX edit point"))
  }
})

# Pull the producer guard out of a template so it can be RUN, not just read.
# Every other template test here is static source analysis, and a static test
# could only assert that the words are present -- which would pass against a
# guard with its comparison inverted. This one is worth executing.
.producer_guard <- function(prefix) {
  src <- readLines(template_path(prefix), warn = FALSE)
  from <- grep('^\\.engine <- bag\\[\\["engine"\\]\\]', src)
  if (!length(from)) return(NULL)
  # Grow the block until it parses, rather than guessing where it ends. The
  # guard contains an inner `} else {` at column zero, so "the first line
  # starting with }" stops halfway through and yields a syntax error that
  # looks like a broken test rather than a truncated extraction.
  for (to in seq(from[[1L]], min(from[[1L]] + 40L, length(src)))) {
    got <- tryCatch(parse(text = src[from[[1L]]:to]), error = function(e) NULL)
    # Stop only once the block ENDS on the `if` that refuses the bag. Parsing
    # is not enough on its own: the two assignments above it parse cleanly by
    # themselves, and a block cut there evaluates without ever refusing
    # anything, so every expect_error below would fail for the wrong reason.
    if (!is.null(got) && length(got) >= 2L) {
      last <- got[[length(got)]]
      if (is.call(last) && identical(as.character(last[[1L]]), "if")) {
        return(got)
      }
    }
  }
  NULL
}

test_that("bl, br and bc refuse a bag PRODUCED below 0.9.3", {
  # The version guard at the top of each report checks the hvtiRbootstrap
  # installed HERE. That is not the one that matters: the report reads a bag
  # some runner wrote earlier, possibly under 0.9.2, where boot_select()
  # recorded `sle` and `sls` and then selected on AIC regardless.
  #
  # Such a bag survives 0.9.3's own documented migration -- renaming
  # boot$summary's `variable` to `parameter` -- and passes boot_validate(). It
  # would then render an AIC-selected screen underneath the entry and stay
  # criteria it never used, which is the single failure raising the floor was
  # meant to prevent. Found in review of #85, after the floor raise alone had
  # been called complete.
  for (prefix in c("bl", "br", "bc")) {
    guard <- .producer_guard(prefix)
    expect_false(is.null(guard), info = paste(prefix, "has no producer guard"))

    # NA and "" are in here because package_version(NA) does NOT error -- it
    # returns a length-1 NA, and comparing that gives NA, which makes the
    # guard's `if` crash rather than refuse. An unreadable engine field is the
    # case to refuse, not the case to fall over on.
    for (bad in list("0.9.2", "0.1.1", NULL, NA_character_, "", "garbage")) {
      env <- new.env(parent = baseenv())
      env$bag <- list(engine = bad)
      expect_error(eval(guard, env), "0\\.9\\.3",
                   info = paste(prefix, "accepted engine",
                                if (is.null(bad)) "NULL" else bad))
    }

    env <- new.env(parent = baseenv())
    env$bag <- list(engine = "0.9.3")
    expect_silent(eval(guard, env))
    env$bag <- list(engine = "0.10.0")
    expect_silent(eval(guard, env))
  }
})

test_that("bh has no producer guard, because its producer is TemporalHazard", {
  # bh's screen comes from hzr_bootstrap(), whose own stepwise has always
  # honored slentry and slstay. bag$engine there is not an hvtiRbootstrap
  # version at all, so a guard demanding >= 0.9.3 of it would refuse every
  # valid hazard bag.
  expect_null(.producer_guard("bh"))
})

test_that("DESCRIPTION's Suggests bounds match what the templates enforce", {
  # These two drifted apart for NINE releases. `hvtiRbootstrap (>= 0.1.1)`
  # entered DESCRIPTION at 1.0.13 while 04.05-bh.qmd's own guard demanded
  # 0.1.2, then 0.9.0 from 1.0.18. Nothing compared them: the bound is in
  # DESCRIPTION, the floor is a string inside a .qmd, and no check read both.
  #
  # A repomap would not have caught it either -- the generated maps list
  # Suggests with the version bounds stripped, and do not index
  # inst/templates/ at all, so neither side of this comparison appears in one.
  # packageDescription(), not read.dcf("../../DESCRIPTION"). The relative path
  # resolves under devtools::test(), which runs from tests/testthat, and NOT
  # under R CMD check, which tests an INSTALLED copy -- so the first version of
  # this test passed locally and errored in check.
  #
  # hvtiRlifetables repeated the first half of that: hs-setup.qmd called
  # us_cohort_curve(), new in 0.1.2, while DESCRIPTION did not name the package
  # at all. This test then skipped a missing bound, so it could not have said
  # so. A package listed here must now have both a template floor and a bound,
  # and either one missing FAILS.
  desc <- utils::packageDescription("hvtiRtemplates", fields = "Suggests")
  skip_if(is.na(desc) || is.null(desc), "Suggests is not readable here")

  for (pkg in c(
    "hvtiRbootstrap", "hvtiRlifetables", "hvtiPlotR", "hvtiRimputation",
    "hvtiRtables", "randomForestSRC", "ggRandomForests", "varPro",
    "ggBoostedTrees", "boostmtree"
  )) {
    floors <- package_version(character(0))
    pat <- paste0('packageVersion\\("', pkg, '"\\)\\s*<\\s*"[0-9.]+"')
    for (f in template_list()$file) {
      code <- sub("#.*$", "", readLines(f, warn = FALSE))
      hit <- unlist(regmatches(code, regexpr(pat, code)))
      if (length(hit)) {
        floors <- c(floors,
                    package_version(gsub('.*<\\s*"([0-9.]+)".*', "\\1", hit)))
      }
    }
    # No floor means a template's guard was dropped, or this list is stale.
    expect_gt(length(floors), 0L, label = paste("templates enforcing a", pkg, "floor"))

    bound <- regmatches(desc, regexpr(paste0(pkg, "\\s*\\(>=\\s*[0-9.]+\\)"), desc))
    expect_length(bound, 1L)
    if (length(floors) == 0L || length(bound) == 0L) next
    declared <- package_version(gsub("[^0-9.]", "", sub(".*>=", "", bound)))

    # The declared bound must be at least the highest floor any template
    # enforces. Lower means a study can satisfy DESCRIPTION and still be refused
    # by the template it just scaffolded, with the message arriving mid-render.
    expect_gte(declared, max(floors),
               label = paste0("DESCRIPTION declares ", pkg, " >= ", declared,
                              " but a template refuses below ", max(floors)))
  }

  # hvtiRdatabuild's floor is package code, not a template guard: read_job_data()
  # asks for it through .require_databuild(). dp-postage, the last template with
  # a guard of its own, was removed after 1.3.0.
  code <- paste(deparse(body(hvtiRtemplates:::.require_databuild)), collapse = " ")
  code_floor <- package_version(sub('.*version < "([0-9.]+)".*', "\\1", code))
  bound <- regmatches(desc, regexpr("hvtiRdatabuild\\s*\\(>=\\s*[0-9.]+\\)", desc))
  expect_length(bound, 1L)
  expect_gte(package_version(gsub("[^0-9.]", "", sub(".*>=", "", bound))), code_floor,
             label = "DESCRIPTION's hvtiRdatabuild bound")
})

# ---- qualifier ------------------------------------------------------------
# `graphs/dp` is trends, spaghetti, procs and more under one prefix, so a
# template name has to be able to say which. See
# dev/specs/2026-09-02-dp-dc-decomposition-design.md, which decided this.

test_that("dc-tables carries the registered-data and checked Word pipeline contract", {
  src <- readLines(template_path("dc", "tables"), warn = FALSE)
  fence <- grepl("^```", src)
  code <- sub("#.*$", "", src[cumsum(fence) %% 2 == 1 & !fence])
  for (required in c(
    "hvtiRtables::hv_tbl_summary(", "hvtiRtables::hv_man_table(",
    "hvtiRtables::hv_man_table_save(", "hvtiRtables::hv_check_docx(",
    'hvtiRtables::hv_table_style("manuscript", fill = MANUSCRIPT_FILL)', "layout = MANUSCRIPT_LAYOUT",
    'hvtiRtables::hv_table_style("report", fill = MANUSCRIPT_FILL)',
    "caption = MANUSCRIPT_CAPTION", "orientation = TABLE_ORIENTATION", "hv_check_docx(word_path, style = WORD_STYLE)",
    "prop_ci = PROP_CI, prop_ci_level = PROP_CI_LEVEL",
    'study_dir("documents"', "dataset = DATASET"
  )) expect_true(any(grepl(required, code, fixed = TRUE)), info = required)
})

test_that("dc-tables refuses PROP_CI's intervals in a manuscript-style Word table, before building it", {
  # hvtiRtables' manuscript style stops on a table carrying prop_ci intervals.
  # The template checks first, so the error names the choice to change.
  src <- readLines(template_path("dc", "tables"), warn = FALSE)
  from <- grep("^if \\(!is.character\\(WORD_STYLE\\)", src)
  to <- grep("^tbl <- hvtiRtables::hv_tbl_summary\\($", src)
  expect_length(from, 1L)
  expect_length(to, 1L)
  guard <- parse(text = src[from:(to - 1L)])
  run <- function(prop_ci, word_style) {
    eval(guard, list(PROP_CI = prop_ci, WORD_STYLE = word_style), baseenv())
  }
  expect_error(run("wilson", "manuscript"), "Set WORD_STYLE <- \"report\"", fixed = TRUE)
  expect_error(run("none", "Report"), "WORD_STYLE must be", fixed = TRUE)
  expect_error(run("Wilson", "manuscript"), "PROP_CI must be", fixed = TRUE)
  expect_error(run(NA_character_, "report"), "PROP_CI must be", fixed = TRUE)
  expect_no_error(run("wilson", "report"))
  expect_no_error(run("none", "manuscript"))
})

test_that("a qualified template name parses into three fields", {
  f <- hvtiRtemplates:::.template_fields("dc-trends.qmd")
  expect_equal(f$prefix, "dc")
  expect_equal(f$qualifier, "trends")
})

test_that("an unqualified name still parses, with qualifier NA", {
  # Every template shipped today is unqualified. NA and "" must stay
  # distinguishable: regexec returns "" for a group that did not participate,
  # which would read as a template qualified with the empty string.
  f <- hvtiRtemplates:::.template_fields("ac.qmd")
  expect_equal(f$prefix, "ac")
  expect_true(is.na(f$qualifier))
})

test_that("the prefix capture does not swallow the qualifier", {
  # It was `.+`, which is greedy, so "dc-trends.qmd" parsed as the single
  # prefix "dc-trends". That validates and is wrong.
  f <- hvtiRtemplates:::.template_fields("dc-trends.qmd")
  expect_false(identical(f$prefix, "dc-trends"))
})

test_that("a trailing separator with no qualifier is rejected", {
  f <- hvtiRtemplates:::.template_fields("dp-.qmd")
  expect_true(is.na(f$prefix))
})

test_that("template_list() reports a qualifier column", {
  expect_true("qualifier" %in% names(template_list()))
})

test_that("template_list()$call scaffolds its own template, every row", {
  # The column is only worth printing if pasting it works. Run each call
  # exactly as printed and check it wrote that template, under the subject and
  # type the call names.
  tl <- template_list()
  skip_if(nrow(tl) == 0L, "no templates installed")
  expect_false(anyNA(tl$call))
  expect_true(all(startsWith(tl$call, paste0('add_job("', tl$name, '", subject = "'))))
  dir <- withr::local_tempdir()
  for (i in seq_len(nrow(tl))) {
    call <- parse(text = tl$call[[i]])[[1L]]
    call$dir <- dir
    out <- withCallingHandlers(eval(call, asNamespace("hvtiRtemplates")),
                               hvtiRtemplates_deprecated = function(w) invokeRestart("muffleWarning"))
    expect_identical(basename(out), paste0(tl$name[[i]], ".", call$subject, ".", call$type, ".qmd"),
                     info = tl$name[[i]])
  }
})

test_that("template_list()$call is NA for a template add_job() cannot scaffold", {
  f <- withr::local_tempfile(fileext = ".qmd")
  writeLines(c('SUBJECT <- "cohort"', 'TYPE    <- "eda"'), f)
  expect_identical(.template_call(f), sprintf('add_job("%s", subject = "cohort", type = "eda")',
                                              sub("[.]qmd$", "", basename(f))))
  writeLines('SUBJECT <- "cohort"', f)
  expect_identical(.template_call(f), NA_character_)
})

test_that("template_list()$call reads any string literal and refuses what add_job() would", {
  # add_job() rewrites a single-quoted SUBJECT line as readily as a double-quoted
  # one, so the call must read it too. Raised by Codex on #239.
  f <- withr::local_tempfile(fileext = ".qmd")
  name <- sub("[.]qmd$", "", basename(f))
  writeLines(c("SUBJECT <- 'cohort'  # a comment", 'TYPE    <- "eda"'), f)
  expect_identical(.template_call(f), sprintf('add_job("%s", subject = "cohort", type = "eda")', name))
  call <- parse(text = .template_call(f))[[1L]]
  expect_identical(c(call$subject, call$type), c("cohort", "eda"))
  # Not one string add_job() accepts: no call, rather than one it refuses.
  for (bad in c('SUBJECT <- "co-hort"', 'SUBJECT <- paste0("co", "hort")', 'SUBJECT <- c("a", "b")',
                "SUBJECT <- NA_character_", 'SUBJECT <- "unterminated')) {
    writeLines(c(bad, 'TYPE    <- "eda"'), f)
    expect_identical(.template_call(f), NA_character_, info = bad)
  }
})

test_that(".select_template() refuses to guess when a prefix is ambiguous", {
  # The whole point. Taking the first row is how one `dp` bucket hid four job
  # types; an unanswered question must not get a confident answer.
  tl <- data.frame(
    prefix = c("dp", "dp", "ac"),
    qualifier = c("trends", "spaghetti", NA_character_),
    folder = c("graphs", "graphs", "distributions"),
    file = c("a.qmd", "b.qmd", "c.qmd"),
    stringsAsFactors = FALSE
  )
  expect_error(hvtiRtemplates:::.select_template(tl, "dp"),
               "carries 2 templates")
  expect_error(hvtiRtemplates:::.select_template(tl, "dp"), "trends")
  expect_error(hvtiRtemplates:::.select_template(tl, "dp"), "spaghetti")
})

test_that(".select_template() resolves a named qualifier, and rejects a wrong one", {
  tl <- data.frame(
    prefix = c("dp", "dp"), qualifier = c("trends", "spaghetti"), folder = c("graphs", "graphs"),
    file = c("a.qmd", "b.qmd"), stringsAsFactors = FALSE
  )
  expect_equal(hvtiRtemplates:::.select_template(tl, "dp", "trends")$file, "a.qmd")
  expect_error(hvtiRtemplates:::.select_template(tl, "dp", "nope"),
               "no template qualified")
})

test_that("a single unqualified template still resolves without a qualifier", {
  # Backwards compatibility for all nine shipped templates.
  tl <- data.frame(
    prefix = "ac", qualifier = NA_character_,
    folder = "distributions", file = "c.qmd", stringsAsFactors = FALSE
  )
  expect_equal(hvtiRtemplates:::.select_template(tl, "ac")$file, "c.qmd")
})

test_that(".select_template() refuses a (prefix, qualifier) pair that matches twice", {
  # Returning the first row here would be the same silent pick the function
  # exists to refuse, one level further in: the caller takes [[1L]] and never
  # learns there was a second.
  tl <- data.frame(
    prefix = c("dp", "dp"), qualifier = c("trends", "trends"), folder = c("graphs", "graphs"),
    file = c("a.qmd", "b.qmd"), stringsAsFactors = FALSE
  )
  expect_error(hvtiRtemplates:::.select_template(tl, "dp", "trends"),
               "must be unique")
})

test_that("a malformed qualifier is rejected before it is compared", {
  # `hit$qualifier == NA_character_` is NA, not FALSE, so an NA qualifier
  # produces NA-indexed rows and an error naming nothing useful; a length-2
  # qualifier recycles silently. add_job() screened its argument and
  # template_path() did not, so the guard belongs on the shared path.
  for (bad in list(NA_character_, c("a", "b"), "", 42, character(0))) {
    expect_error(template_path("ac", bad), "single non-empty, non-NA")
  }
})

test_that("a malformed prefix is rejected before it is compared", {
  # Validating `qualifier` and not its sibling is how a length-2 prefix
  # reaches `tl$prefix == prefix`, recycles, and selects rows nobody asked
  # for. The old match() path errored cleanly there.
  for (bad in list(NA_character_, c("ac", "hz"), "", 42, character(0))) {
    expect_error(template_path(bad), "single non-empty, non-NA")
  }
})

test_that("two unqualified templates are a duplicate pair, not a mixed prefix", {
  # `any(is.na())` alone reported these as mixed, which they are not: mixed
  # means both kinds present. Two faults, two fixes, so two messages.
  tl <- data.frame(
    prefix = c("dp", "dp"), qualifier = c(NA_character_, NA_character_), folder = c("graphs", "graphs"),
    file = c("a.qmd", "b.qmd"), stringsAsFactors = FALSE
  )
  expect_error(hvtiRtemplates:::.select_template(tl, "dp"),
               "unqualified templates")
  expect_error(hvtiRtemplates:::.select_template(tl, "dp"), "must be")
})

test_that("a genuinely mixed prefix still reports as mixed", {
  tl <- data.frame(
    prefix = c("dp", "dp"), qualifier = c(NA_character_, "trends"), folder = c("graphs", "graphs"),
    file = c("a.qmd", "b.qmd"), stringsAsFactors = FALSE
  )
  expect_error(hvtiRtemplates:::.select_template(tl, "dp", "trends"), "mixes")
})

test_that("no template resolves its root from _quarto.yml", {
  tl <- template_list()
  skip_if(nrow(tl) == 0L, "no templates installed")
  for (f in tl$file) {
    src <- readLines(f, warn = FALSE)
    expect_false(any(grepl("file.exists(\"_quarto.yml\")", src, fixed = TRUE)), info = basename(f))
    expect_true(any(grepl("hvtiRtemplates:::.job_setup(", src, fixed = TRUE)), info = basename(f))
  }
})

test_that("the root resolves to the study from any depth, and from the working directory outside a render", {
  # .job_setup() with knitr::current_input() mocked to a job file two levels
  # below the study, then with it NULL (interactive chunk execution) from a
  # working directory inside the study.
  skip_if_not_installed("knitr")
  root <- tempfile("root-lookup-")
  on.exit(unlink(root, recursive = TRUE), add = TRUE)
  suppressMessages(hvtiRutilities::study_setup(root, study = "Root lookup", study_tracker_id = 1L, renv = FALSE))
  root <- normalizePath(root)
  deep <- file.path(root, "30_analyses", "sub")
  dir.create(deep, recursive = TRUE)
  job <- file.path(deep, "cohort-eda-dc-general.qmd")
  writeLines("A finished job.", job)
  input <- job
  local_mocked_bindings(
    current_input = function(dir = FALSE) if (is.null(input)) NULL else if (isTRUE(dir)) input else basename(input),
    .package = "knitr"
  )
  setup_root <- function() {
    utils::capture.output(job <- hvtiRtemplates:::.job_setup("cohort", "eda", envir = new.env()))
    normalizePath(job$root)
  }
  old <- setwd(deep)
  tryCatch({
    expect_identical(setup_root(), root)
    input <- NULL
    expect_identical(setup_root(), root)
  }, finally = setwd(old))
})

test_that("the hz template reads theta names through TemporalHazard's exported API", {
  # .hzr_phase_theta_names() was internal and changed signature once
  # hzr_theta_names() was exported (TemporalHazard 1.2.8, temporal_hazard#186),
  # so reaching into the namespace stopped every hz render at the phases chunk.
  src <- readLines(template_path("hz"), warn = FALSE)
  code <- sub("#.*$", "", src)
  expect_false(any(grepl("hzr_phase_theta_names|getFromNamespace|TemporalHazard:::", code)))

  at <- grep("#| label: tbl-phases", src, fixed = TRUE)
  end <- at + which(src[(at + 1L):length(src)] == "```")[1L]
  chunk <- src[(at + 1L):(end - 1L)]
  expect_true(any(grepl("hzr_theta_names(phases)", chunk, fixed = TRUE)))

  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("knitr")
  env <- new.env()
  suppressPackageStartupMessages(library(TemporalHazard))
  local_mocked_bindings(kable = function(x, ...) x, .package = "knitr")
  choices_at <- grep("#| label: edit-study-choices", src, fixed = TRUE)
  choices_end <- choices_at + which(src[(choices_at + 1L):length(src)] == "```")[1L]
  eval(parse(text = src[(choices_at + 1L):(choices_end - 1L)]), envir = env)
  eval(parse(text = chunk), envir = env)
  expect_identical(env$theta_table$parameter, TemporalHazard::hzr_theta_names(env$phases))
  expect_gt(nrow(env$theta_table), 0L)
})

test_that("a chunk is labeled edit- exactly when it holds an EDIT marker", {
  # The labels make the editor's chunk outline a list of the work a job still
  # needs. That holds only in both directions: a marker in an unprefixed chunk
  # is missing from the list, and a prefixed chunk with no marker is a false
  # entry, which is why the guard is `guard-edits` and not `edit-guard`.
  tl <- template_list()
  skip_if(nrow(tl) == 0L, "no templates installed")
  tok <- paste0("ED", "IT", ":")
  for (f in tl$file) {
    src <- readLines(f, warn = FALSE)
    # The parser below reads only ```{r} and a bare ``` close. Any other fence
    # (indented, four backticks, {R}, a label in the header) would let a marker
    # slip past it silently, so an unrecognized fence fails here instead. A
    # reading note opens with the asis header GUIDE_HEADER matches (helper-guide.R)
    # and closes with a bare ``` like an R chunk. A note is prose and holds no
    # marker; the loop after the R chunks checks that.
    fences <- grep("^\\s*`{3,}", src)
    odd <- fences[!(src[fences] %in% c("```{r}", "```") | grepl(GUIDE_HEADER, src[fences]))]
    if (length(odd)) {
      fail(paste0(basename(f), " has a fence this test cannot read at line(s) ", paste(odd, collapse = ", ")))
      next
    }
    opens <- grep("^```\\{r\\}$", src)
    for (at in opens) {
      end <- at + match("```", src[-seq_len(at)])
      body <- src[(at + 1L):(end - 1L)]
      label <- sub("^#\\| label: *", "", grep("^#\\| label:", body, value = TRUE)[1L])
      where <- paste0(basename(f), " line ", at, " (", label, ")")
      if (any(grepl(tok, body, fixed = TRUE))) {
        expect_true(startsWith(label, "edit-"), info = paste(where, "holds a marker"))
      } else {
        expect_false(isTRUE(startsWith(label, "edit-")), info = paste(where, "holds none"))
      }
    }
    for (at in grep(GUIDE_HEADER, src)) {
      end <- at + match("```", src[-seq_len(at)])
      expect_false(any(grepl(tok, src[(at + 1L):(end - 1L)], fixed = TRUE)),
                   info = paste(basename(f), "line", at, "is a reading note holding a marker"))
    }
  }
})

# ---- template stem ---------------------------------------------------------
# A template can be named "dc.trends", as template_list() reports it in
# `name`, or by its filename stem, "dc-trends". A prefix never contains "." or
# "-", so the split is exact.

test_that(".select_template() resolves a template stem", {
  tl <- data.frame(
    prefix = c("dc", "dc", "ac"), qualifier = c("trends", "gfup", NA_character_),
    folder = c("descriptive", "descriptive", "distributions"),
    file = c("a.qmd", "b.qmd", "c.qmd"), stringsAsFactors = FALSE
  )
  expect_equal(hvtiRtemplates:::.select_template(tl, "dc-trends")$file, "a.qmd")
  expect_equal(hvtiRtemplates:::.select_template(tl, "dc.trends")$file, "a.qmd")
  expect_equal(hvtiRtemplates:::.select_template(tl, "ac")$file, "c.qmd")
  expect_error(hvtiRtemplates:::.select_template(tl, "dc-nope"), "no template qualified")
  expect_error(hvtiRtemplates:::.select_template(tl, "dc.nope"), "no template qualified")
  for (bad in c("dc-", "-trends", "dc-trends-x", "dc.", ".trends", "dc.trends.x", "dc.trends-x")) {
    expect_error(hvtiRtemplates:::.select_template(tl, bad), "not a template name", info = bad)
  }
})

test_that("a stem and a qualifier together are refused, not reconciled", {
  # Two answers to one question. Preferring either would silently discard the
  # other, even when they agree today.
  expect_error(template_path("dc-trends", "trends"), "not both")
  expect_error(template_path("dc-trends", "gfup"), "not both")
  expect_error(template_path("dc.trends", "trends"), "not both")
  expect_error(add_job("dc-trends", "cohort", "eda", root = tempdir(), qualifier = "trends"),
               "add_job\\(\\).*not both")
  # A malformed qualifier is reported as itself, not as a clash.
  for (bad in list(NA_character_, character(0), "")) {
    expect_error(template_path("dc-trends", bad), "single non-empty, non-NA")
  }
})

test_that("the choices on offer are shown by full name, the form a caller can type", {
  expect_error(template_path("dc"), "name one with `qualifier`, or by its full name")
  expect_error(template_path("dc"), "dc.trends", fixed = TRUE)
  expect_error(template_path("ac-foo"), "Available for this prefix: ac")
})

test_that("every shipped template resolves from its own stem", {
  tl <- template_list()
  for (i in seq_len(nrow(tl))) {
    # A deprecated template still resolves; test-deprecation.R covers its warning.
    path <- withCallingHandlers(template_path(tl$name[[i]]),
                                hvtiRtemplates_deprecated = function(w) invokeRestart("muffleWarning"))
    expect_equal(path, tl$file[[i]], info = tl$name[[i]])
  }
})

test_that("an unqualified hs is refused, naming every job type", {
  # hs carries several templates since hs-concordance shipped
  # (dev/specs/2026-09-30-hs-concordance-design.md), so a caller naming no
  # qualifier has not said which job they mean.
  tl <- template_list()
  expect_setequal(tl$name[tl$prefix == "hs"], c("hs.concordance", "hs.score", "hs.setup"))
  expect_error(template_path("hs"), "concordance")
  expect_error(template_path("hs"), "setup")
  expect_error(template_path("hs"), "score")
  expect_identical(basename(template_path("hs", qualifier = "setup")), "hs-setup.qmd")
  expect_identical(basename(template_path("hs", qualifier = "score")), "hs-score.qmd")
  expect_identical(basename(template_path("hs", qualifier = "concordance")), "hs-concordance.qmd")
  dir <- withr::local_tempdir()
  expect_error(add_job("hs", subject = "dead", type = "x", root = dir), "concordance")
})

test_that("template_list() prints its summary columns, and a selection as selected", {
  tl <- template_list()
  full <- capture.output(print(tl))
  header <- full[[1L]]
  expect_match(header, "name")
  expect_match(header, "folder")
  expect_no_match(header, "call|file")
  expect_match(full[[length(full)]], paste0("# ", nrow(tl), " templates. Read any column with $"), fixed = TRUE)
  capture.output(vis <- withVisible(print(tl)))
  expect_false(vis$visible)
  # The columns are still there to read.
  expect_true(all(c("call", "file") %in% names(tl)))
  expect_identical(tl$call[[1L]], template_list()$call[[1L]])

  # A selection of columns is the caller's, and prints whole.
  # Wide enough to wrap, so the `call` header need not be on the first line.
  picked <- capture.output(print(tl[, c("name", "call")]))
  expect_match(paste(picked, collapse = "\n"), "add_job\\(")
  expect_no_match(picked[[length(picked)]], "not shown")
  # A selection of rows keeps the compact view.
  rows <- capture.output(print(tl[1:2, ]))
  expect_no_match(rows[[1L]], "call")
  # ...and its own row names, so a printed row number can be typed back.
  dc <- tl[tl$prefix == "dc", ]
  shown <- capture.output(print(dc))
  expect_identical(sub(" .*$", "", trimws(shown[2:(nrow(dc) + 1L)])), rownames(dc))
})

test_that("template_list shows qualified templates with a period, and the call uses it", {
  tl <- template_list()
  row <- tl[!is.na(tl$qualifier) & tl$prefix == "dc" & tl$qualifier == "trends", ]
  expect_identical(row$name, "dc.trends")
  expect_match(row$call, '^add_job\\("dc[.]trends"')
  expect_false(any(grepl("-", tl$name, fixed = TRUE)))
  # Every name resolves under either spelling.
  for (i in seq_len(nrow(tl))) {
    dash <- sub(".", "-", tl$name[[i]], fixed = TRUE)
    path <- withCallingHandlers(template_path(dash),
                                hvtiRtemplates_deprecated = function(w) invokeRestart("muffleWarning"))
    expect_identical(path, tl$file[[i]], info = dash)
  }
})

test_that("template_list() says what each template is for, within the console's width", {
  # The 2026-11-11 training: the printed list named templates but did not say what
  # dc.eda, dc.tables and dc.general were, and widening the window did not help.
  tl <- template_list()
  expect_identical(tl$title[tl$name == "dc.eda"], "Descriptive plot: EDA report")
  expect_match(tl$description[tl$name == "dc.tables"], "formatted descriptive table")
  withr::local_options(width = 80)
  out <- capture.output(print(tl))
  expect_match(out[[1L]], "title")
  expect_no_match(out[[1L]], "prefix|qualifier|description")
  expect_true(all(nchar(out) <= 80L))
  expect_true(any(grepl("dc.general .*Descriptive: general", out)))
})

test_that("template_list() prints one block within any console width, narrowest first dropping folder, then title", {
  # Codex review on #524: at width 40 the listing split into two blocks, and the footer ran past 60.
  tl <- template_list()
  for (width in c(30L, 40L, 50L, 60L, 80L, 120L)) {
    withr::local_options(width = width)
    out <- capture.output(print(tl))
    expect_true(all(nchar(out) <= width), info = paste("width", width))
    # One header line: a data frame too wide for the console repeats its header, block by block.
    expect_length(grep("^ *name ", out), 1L)
    expect_identical(sum(grepl("dc.eda ", out, fixed = TRUE)), 1L)
  }
  withr::local_options(width = 120)
  expect_match(capture.output(print(tl))[[1L]], "name +folder +title")
  # Short names leave room for a title at 30; the whole list's longest do not.
  withr::local_options(width = 30)
  expect_match(capture.output(print(tl[tl$name %in% c("bd", "dc.eda"), ]))[[1L]], "name +title")
  expect_no_match(capture.output(print(tl))[[1L]], "title|folder")
})

test_that("template_list()'s print takes right = and an empty subset like any data frame", {
  # Codex review on #524: right = TRUE was passed twice, and no rows gave max() of nothing.
  tl <- template_list()
  expect_no_error(out <- capture.output(print(tl, right = TRUE)))
  expect_match(out[[1L]], "title")
  expect_no_warning(out <- capture.output(print(tl[FALSE, ])))
  expect_match(out[[length(out)]], "# 0 templates.", fixed = TRUE)
})

test_that("the dc templates read their cohort into dc_data, never a bare d", {
  templates <- template_list()
  files <- templates$file[startsWith(templates$name, "dc.")]
  expect_gte(length(files), 6L)
  for (file in files) {
    src <- readLines(file, warn = FALSE)
    expect_true(any(src == "dc_data <- job_data$data"), info = basename(file))
    expect_false(any(grepl("^\\s*d\\s*<-", src)), info = basename(file))
  }
})

test_that("data_name() maps every spelling of a dc template to dc_data", {
  for (x in c("dc", "dc.eda", "dc-eda", "dc-eda.qmd", "/x/10_descriptive/dc-tables.qmd")) {
    expect_identical(data_name(x), "dc_data", info = x)
  }
  expect_identical(data_name("ac"), "ac_data")
  expect_identical(data_name("hz"), "d")
  expect_identical(data_name("hs-setup.qmd"), "d")
})

test_that("a full name given with a qualifier names the templates under its prefix", {
  expect_error(hvtiRtemplates:::.split_template_name("nb-boostmtree", "fit"),
               "nb.boostmtree_fit", fixed = TRUE)
  expect_error(hvtiRtemplates:::.split_template_name("nb-boostmtree", "fit"),
               "Templates under 'nb':", fixed = TRUE)
})

test_that(".needs_study_dataset asks for the study dataset only when the job reads it", {
  expect_true(hvtiRtemplates:::.needs_study_dataset("built"))
  expect_true(hvtiRtemplates:::.needs_study_dataset("study"))
  expect_true(hvtiRtemplates:::.needs_study_dataset(NULL))
  expect_true(hvtiRtemplates:::.needs_study_dataset("echo", "cabg"))
  expect_false(hvtiRtemplates:::.needs_study_dataset("echo"))
  expect_false(hvtiRtemplates:::.needs_study_dataset("echo.csv"))
})

test_that("template_list() is built once and rebuilt when a template or the catalog changes", {
  ns <- asNamespace("hvtiRtemplates")
  cache <- ns$.template_list_cache
  withr::defer({
    rm(list = ls(cache), envir = cache)
  })
  first <- template_list()
  files <- first$file
  expect_identical(first, ns$.build_template_list(files))
  # A key that no longer matches the files, as after a template is edited, rebuilds the list rather than
  # returning what was kept.
  cache$key <- "stale"
  cache$list <- first[0L, ]
  expect_identical(template_list(), first)
  expect_false(identical(cache$key, "stale"))
})
