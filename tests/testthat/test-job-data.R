# read_job_data() steps on plain data frames. No identifier value appears in
# any message: the tests assert counts only.

d0 <- data.frame(
  ccfid = 1:6, MRN = 101:106, eMRN = 201:206, pt_mrn = 1:6,
  age = c(15, 40, 55, NA, 70, 80), hx_chf = c(0L, 1L, 1L, 0L, 1L, NA)
)

test_that("the ID is ccfid when present, else MRN, then eMRN, else a stop", {
  expect_identical(hvtiRtemplates:::.resolve_job_id(d0, "ccfid"),
                   list(id = "ccfid", fallback = FALSE))
  expect_identical(hvtiRtemplates:::.resolve_job_id(d0[-1], "ccfid"),
                   list(id = "MRN", fallback = TRUE))
  expect_identical(hvtiRtemplates:::.resolve_job_id(d0[c("eMRN", "age")], "ccfid"),
                   list(id = "eMRN", fallback = TRUE))
  expect_error(hvtiRtemplates:::.resolve_job_id(d0["age"], "ccfid"),
               "ID in edit-study-choices")
  # A non-default ID never falls back: the analyst named it.
  expect_error(hvtiRtemplates:::.resolve_job_id(d0, "randid"), "randid")
})

test_that("MRN and eMRN are dropped unless one is the ID; no other name is", {
  out <- hvtiRtemplates:::.drop_identifiers(d0, "ccfid")
  expect_setequal(out$dropped, c("MRN", "eMRN"))
  expect_true("pt_mrn" %in% names(out$data))
  expect_false(any(c("MRN", "eMRN") %in% names(out$data)))
  kept <- hvtiRtemplates:::.drop_identifiers(d0[-1], "MRN")
  expect_identical(kept$dropped, "eMRN")
  expect_true("MRN" %in% names(kept$data))
  lower <- d0
  names(lower)[2] <- "mrn"
  expect_true("mrn" %in% hvtiRtemplates:::.drop_identifiers(lower, "ccfid")$dropped)
})

test_that("SSNs, names, contact details and a ccfid that is not the ID are dropped by name", {
  people <- data.frame(
    randid = 1:3, ccfid = 11:13, SSN = 1:3, soc_sec_no = 1:3, social_security = 1:3,
    name = "x", first_name = "x", LName = "x", patient_name = "x", surname = "x",
    address = "x", street = "x", phone = "x", cell_phone = "x", email = "x",
    # Ordinary columns whose names only contain an identifier's.
    surgeon_name_code = 1:3, rename_flag = 1:3, phone_followup = 1:3, zip = 1:3, dob = 1:3
  )
  out <- hvtiRtemplates:::.drop_identifiers(people, "randid")
  expect_setequal(out$dropped, c("ccfid", "SSN", "soc_sec_no", "social_security", "name", "first_name", "LName",
                                 "patient_name", "surname", "address", "street", "phone", "cell_phone", "email"))
  expect_setequal(names(out$data), c("randid", "surgeon_name_code", "rename_flag", "phone_followup", "zip", "dob"))
  # The ID is kept whatever its name.
  expect_true("ccfid" %in% names(hvtiRtemplates:::.drop_identifiers(people[-1], "ccfid")$data))
  # So is a KEY column: a job keyed on ccfid under another ID still needs it.
  expect_true("ccfid" %in% names(hvtiRtemplates:::.drop_identifiers(people, "randid", key = "ccfid")$data))
})

test_that("a name or contact rule drops text only; ccfid, MRN and SSN names drop whatever they hold", {
  d <- data.frame(ccfid = 1:3, phone = c(0L, 1L, 1L), email = c(1, 0, 1), name = factor(c("a", "b", "c")),
                  address = "x", pt_ssn = 1:3, patient_social_security_no = 1:3, mrn = 1:3)
  out <- hvtiRtemplates:::.drop_identifiers(d, "ccfid")
  # A 0/1 contact-route indicator is not a phone number.
  expect_setequal(names(out$data), c("ccfid", "phone", "email"))
  expect_setequal(out$dropped, c("name", "address", "pt_ssn", "patient_social_security_no", "mrn"))
})

test_that("an SSN name with a number suffix is dropped however few values it holds", {
  d <- data.frame(ccfid = 1:3, ssn_num = 1:3, ssn_no = 1:3, SSNnumber = 1:3, pt_ssn_num = 1:3, ssn_numeric_flag = 1:3)
  out <- hvtiRtemplates:::.drop_identifiers(d, "ccfid")
  expect_setequal(out$dropped, c("ssn_num", "ssn_no", "SSNnumber", "pt_ssn_num"))
})

test_that("an SSN with a source qualifier and every masterid are dropped by name", {
  # One SSN per linked source, and masterid copies, as a built dataset carries them.
  d <- data.frame(ccfid = 1:3, ssn_base = 1:3, SSN_SSDI = 1:3, pt_ssn_base = 1:3, masterid = 1:3, masterid0 = 1:3,
                  MasterID1 = 1:3, master_id = 1:3, ssn_numeric_flag = 1:3, soc_secondary = 1:3, mastery = 1:3)
  out <- hvtiRtemplates:::.drop_identifiers(d, "ccfid")
  expect_setequal(out$dropped, c("ssn_base", "SSN_SSDI", "pt_ssn_base", "masterid", "masterid0", "MasterID1", "master_id"))
  expect_setequal(names(out$data), c("ccfid", "ssn_numeric_flag", "soc_secondary", "mastery"))
  # masterid is kept when it is the ID.
  expect_true("masterid" %in% names(hvtiRtemplates:::.drop_identifiers(d[-1], "masterid")$data))
})

test_that("an SSN with a number suffix and a source qualifier drops past a placeholder; an SSN indicator stays", {
  # A zero placeholder fails the value rule, so only the name can catch these.
  ssn <- c(100000001:100000011, 0)
  d <- data.frame(ccfid = 1:12, ssn_num_base = ssn, SSN_NO_SSDI = ssn, ssn_base = as.character(ssn),
                  ssn_missing = rep(0:1, 6), ssn_flag = rep(c("Y", "N"), 6), soc_sec_status = factor(rep(0:1, 6)),
                  ssn_valid = rep(c(TRUE, FALSE), 6))
  out <- hvtiRtemplates:::.drop_identifiers(d, "ccfid")
  expect_setequal(out$dropped, c("ssn_num_base", "SSN_NO_SSDI", "ssn_base"))
  expect_setequal(names(out$data), c("ccfid", "ssn_missing", "ssn_flag", "soc_sec_status", "ssn_valid"))
  expect_setequal(out$identifiers, out$dropped)
})

test_that("a contact indicator held as a factor or as 0/1 text stays; contact text does not", {
  d <- data.frame(ccfid = 1:3, phone = factor(c(0, 1, 1)), email = c("1", "0", NA), cell_phone = factor(c("Y", "N", "Y")),
                  home_phone = factor(c("216-555-0100", "216-555-0101", NA)), name = factor(c("a", "b", "c")))
  out <- hvtiRtemplates:::.drop_identifiers(d, "ccfid")
  expect_setequal(names(out$data), c("ccfid", "phone", "email", "cell_phone"))
  expect_setequal(out$dropped, c("home_phone", "name"))
})

test_that("the SSN value rule reads past blanks and unknowns, and leaves dates and zip codes alone", {
  set.seed(2)
  ssn <- sample(1e8:999999999, 12)
  hyphen <- sprintf("%03d-%02d-%04d", ssn %/% 1e6, (ssn %/% 1e4) %% 100, ssn %% 1e4)
  d <- data.frame(
    ccfid = 1:12,
    with_unknowns = c(hyphen[1:10], "", "UNK"),
    spaced = gsub("-", " ", hyphen),
    # Raw SAS datetimes, seconds since 1960, are nine-digit numbers for 1963 to 1991.
    surg_dttm = ssn, or_time = ssn, dt_adm = ssn,
    # Zip+4 is five digits then four, never three, two and four.
    zip4 = sprintf("%05d-%04d", 44100 + 1:12, 1:12),
    mixed_sep = sub("-", " ", hyphen),
    stringsAsFactors = FALSE
  )
  out <- hvtiRtemplates:::.drop_identifiers(d, "ccfid")
  expect_setequal(out$by_value, c("with_unknowns", "spaced"))
  expect_setequal(names(out$data), c("ccfid", "surg_dttm", "or_time", "dt_adm", "zip4", "mixed_sep"))
})

test_that("a column holding SSN-shaped values is dropped whatever its name", {
  set.seed(1)
  ssn <- sample(1e8:999999999, 12)
  shaped <- data.frame(
    ccfid = 1:12,
    hyphen = sprintf("%03d-%02d-%04d", 1:12 * 7, 1:12, 1:12 * 3),
    digits = sprintf("%09d", ssn),
    number = ssn,
    # An SSN held as a number loses its leading zeros, so some print with eight digits.
    leading_zero = c(ssn[1:9], 12345678, 23456789, 34567890),
    with_na = c(ssn[1:11], NA),
    # Not SSNs: too few values, eight-digit numbers, a measure, and text of another shape.
    code = rep(c(123456789, 234567891), 6),
    eight = 10000000 + 1:12,
    charge = ssn + 0.5,
    zip5 = sprintf("%05d", 44100 + 1:12),
    stringsAsFactors = FALSE
  )
  out <- hvtiRtemplates:::.drop_identifiers(shaped, "ccfid")
  expect_setequal(out$dropped, c("hyphen", "digits", "number", "leading_zero", "with_na"))
  expect_setequal(out$by_value, out$dropped)
  expect_setequal(names(out$data), c("ccfid", "code", "eight", "charge", "zip5"))
})

test_that("WHERE follows filter(): NA rows are dropped and counted, conditions apply in order", {
  none <- hvtiRtemplates:::.apply_where(d0, NULL)
  expect_identical(nrow(none$data), 6L)
  expect_identical(nrow(none$steps), 0L)
  one <- hvtiRtemplates:::.apply_where(d0, quote(age >= 18))
  expect_identical(one$data$ccfid, c(2L, 3L, 5L, 6L))
  expect_identical(one$steps$removed, 2L)
  expect_identical(one$steps$missing, 1L)
  two <- hvtiRtemplates:::.apply_where(d0, rlang::exprs(age >= 18, hx_chf == 1))
  expect_identical(two$data$ccfid, c(2L, 3L, 5L))
  expect_identical(two$steps$condition, c("age >= 18", "hx_chf == 1"))
  expect_identical(two$steps$removed, c(2L, 1L))
  expect_identical(two$steps$missing, c(1L, 1L))
  min_age <- 50
  expect_identical(hvtiRtemplates:::.apply_where(d0,
                                                 quote(age >= .env$min_age))$data$ccfid,
                   c(3L, 5L, 6L))
  expect_error(hvtiRtemplates:::.apply_where(d0, "age >= 18"), "WHERE must be NULL")
  expect_error(hvtiRtemplates:::.apply_where(d0, quote(age + 1)), "TRUE or FALSE")
})

test_that("rows must be unique on KEY; patients are counted on ID", {
  expect_identical(hvtiRtemplates:::.check_job_key(d0, "ccfid", "ccfid"),
                   list(rows = 6L, patients = 6L))
  long <- data.frame(ccfid = c(9001L, 9001L, 9002L), iv_echo = c(0.1, 1.2, 0.3))
  expect_identical(hvtiRtemplates:::.check_job_key(long, c("ccfid", "iv_echo"),
                                                   "ccfid"),
                   list(rows = 3L, patients = 2L))
  expect_error(hvtiRtemplates:::.check_job_key(long, "ccfid", "ccfid"),
               "1 value of KEY repeats")
  err <- tryCatch(hvtiRtemplates:::.check_job_key(long, "ccfid", "ccfid"),
                  error = conditionMessage)
  # Neither the repeated ID nor any other ID value reaches the message.
  expect_false(grepl("9001", err, fixed = TRUE))
  expect_false(grepl("9002", err, fixed = TRUE))
  expect_error(hvtiRtemplates:::.check_job_key(long, "visit", "ccfid"),
               "KEY names a column")
})

job_study <- function(data, .local_envir = parent.frame()) {
  root <- withr::local_tempdir(.local_envir = .local_envir)
  suppressMessages(hvtiRutilities::study_setup(root, "Job data", 1L, adopt = TRUE, cleanup = FALSE, renv = FALSE))
  utils::write.csv(data, file.path(hvtiRutilities::study_dir("datasets", root), "built.csv"), row.names = FALSE)
  suppressMessages(hvtiRutilities::register_data(root = root, file = "built.csv"))
  hvtiRutilities::study_config(start = root)
}

test_that("a joined read counts operations throughout when ID is ccfidu", {
  steps <- function(id, without = 9L, unvalued = 1L) {
    rec <- hvtiRtemplates:::.job_record(
      "dataset `study`", 60L, list(id = id, fallback = FALSE), character(), NULL, list(rows = 60L, patients = 60L),
      join = list(source = "dataset `labs`", rows = 80L, outside = 0L, steps = NULL, without = without, left_out = without,
                  rule = "last by lab_date", ignored = 2L, unvalued = unvalued)
    )
    stats::setNames(rec$value, rec$step)
  }
  rec <- steps("ccfidu")
  expect_identical(rec[["Cohort operations with no joined record"]],
                   "9, left out: a long join keeps the operations with records")
  expect_identical(rec[["Reduced to one row per operation"]], "last by lab_date")
  expect_identical(rec[["Joined records with no reduction value"]], "2, leaving 1 operation with no record chosen")
  expect_identical(steps("ccfidu", unvalued = 2L)[["Joined records with no reduction value"]],
                   "2, leaving 2 operations with no record chosen")
  expect_false(any(grepl("patient", c(rec, names(rec)))))
  rec <- steps("ccfid")
  expect_false(any(grepl("operation", c(rec, names(rec)))))
  expect_identical(rec[["Reduced to one row per patient"]], "last by lab_date")
})

test_that("the rows kept are counted on the unit ID names: operations for ccfidu, else patients", {
  d <- data.frame(ccfid = c(1L, 1L, 2L), ccfidu = c("a", "b", "c"), age = c(60, 62, 70))
  kept <- function(id, key = id) {
    record <- read_job_data(job_study(d), id_col = id, key_cols = key)$record
    record$value[record$step == "Rows kept"]
  }
  expect_identical(kept("ccfidu"), "3 rows on 3 operations")
  expect_identical(kept("ccfid", c("ccfid", "ccfidu")), "3 rows on 2 patients")
  expect_identical(hvtiRtemplates:::.unit_noun("CCFIDU"), "operations")
  expect_identical(hvtiRtemplates:::.unit_noun(NULL), "patients")
})

test_that("read_job_data() reads, selects and records what it did", {
  cfg <- job_study(d0)
  out <- read_job_data(cfg, id_col = "ccfid", where = rlang::exprs(age >= 18, hx_chf == 1))
  expect_identical(out$data$ccfid, c(2L, 3L, 5L))
  expect_false(any(c("MRN", "eMRN") %in% names(out$data)))
  expect_s3_class(out$record, "data.frame")
  expect_identical(names(out$record), c("step", "value"))
  expect_match(paste(out$record$value, collapse = " "), "3 rows on 3 patients")
  sel <- attr(out$record, "selection")
  expect_identical(sel$id, "ccfid")
  expect_identical(sel$key, "ccfid")
  expect_identical(sel$where, c("age >= 18", "hx_chf == 1"))
  expect_identical(out$provenance$dataset, "study")
  # No identifier value reaches the record.
  expect_false(any(grepl("\\b10[1-6]\\b|\\b20[1-6]\\b", out$record$value)))
})

test_that("KEY follows the ID when the ID falls back", {
  cfg <- job_study(d0[-1])
  out <- read_job_data(cfg, id_col = "ccfid")
  # hvtiRutilities::read_built() lowercases every column name, so the resolved
  # fallback identifier is "mrn", not the "MRN" it was written to disk under.
  expect_identical(attr(out$record, "selection")$id, "mrn")
  expect_identical(attr(out$record, "selection")$key, "mrn")
  expect_match(paste(out$record$value, collapse = " "), "fell back to mrn")
})

test_that("an analysis set the study has not built is named, with the fix", {
  # #173: on a freshly registered study, an ANALYSIS_SET of "eda" stopped with
  # provenance_artifact()'s "missing file: .../eda.parquet", which names neither
  # the setting nor the way out. Checked before hvtiRdatabuild is asked for, so a
  # study without it installed gets this message, not an install prompt.
  cfg <- job_study(d0)
  e <- expect_error(read_job_data(cfg, id_col = "ccfid", analysis_set = "eda"),
                    "ANALYSIS_SET names `eda`, an analysis set this study has not built")
  expect_match(conditionMessage(e), "ANALYSIS_SET <- NULL", fixed = TRUE)
  expect_no_match(conditionMessage(e), "provenance_artifact|missing file")
})

test_that("an analysis set with another dataset is refused", {
  cfg <- job_study(d0)
  expect_error(read_job_data(cfg, id_col = "ccfid", dataset = "other", analysis_set = "eda"), "written from the study dataset")
})

test_that("a DATASET naming an unregistered file reads it as a draft, loudly", {
  withr::local_envvar(HVTI_DATA = NA)
  old <- .run_state$draft_reasons
  withr::defer(.run_state$draft_reasons <- old)
  .run_state$draft_reasons <- character()
  cfg <- job_study(d0)
  saveRDS(transform(d0, AGE2 = age), file.path(hvtiRutilities::study_dir("datasets", cfg$root), "match_set.rds"))
  expect_warning(out <- read_job_data(cfg, id_col = "ccfid", dataset = "match_set.rds", where = quote(age >= 18)),
                 "not registered")
  expect_identical(out$data$ccfid, c(2L, 3L, 5L, 6L))
  # Named as read_built() would name them, so ID, KEY and WHERE read the same either way.
  expect_true("age2" %in% names(out$data))
  expect_true(isTRUE(out$provenance$working))
  expect_identical(out$provenance$dataset, "match_set.rds")
  # A complete record: the hand-off and the provenance block both validate it.
  expect_silent(hvtiRutilities:::.provenance_validate_records(list(out$provenance), "data"))
  notes <- out$record$value[out$record$step == "Note"]
  expect_match(notes[[1L]], "**Unregistered data.**", fixed = TRUE)
  expect_match(notes[[1L]], "register_data(\"match_set.rds\"", fixed = TRUE)
  expect_match(.run_state$draft_reasons, "match_set.rds", fixed = TRUE)
  # A repeated KEY points at the file, not at read_built(), which cannot read it.
  saveRDS(rbind(d0, d0[1, ]), file.path(hvtiRutilities::study_dir("datasets", cfg$root), "dup_set.rds"))
  e <- expect_error(suppressWarnings(read_job_data(cfg, id_col = "ccfid", dataset = "dup_set.rds")), "repeats")
  expect_match(conditionMessage(e), "read_clinical_data(", fixed = TRUE)
  expect_no_match(conditionMessage(e), "read_built(", fixed = TRUE)
})

test_that("a DATASET file is read in each format read_clinical_data() reads", {
  withr::local_envvar(HVTI_DATA = NA)
  old <- .run_state$draft_reasons
  withr::defer(.run_state$draft_reasons <- old)
  cfg <- job_study(d0)
  dir <- hvtiRutilities::study_dir("datasets", cfg$root)
  d <- d0
  utils::write.csv(d0, file.path(dir, "f.csv"), row.names = FALSE)
  # R data files are read from hvtiRutilities 1.5.27, the floor.
  save(d, file = file.path(dir, "f.rda"))
  save(d, file = file.path(dir, "f.RData"))
  files <- c("f.csv", "f.rda", "f.RData")
  if (requireNamespace("arrow", quietly = TRUE)) {
    arrow::write_parquet(d0, file.path(dir, "f.parquet"))
    files <- c(files, "f.parquet")
  }
  for (f in files) {
    out <- suppressWarnings(read_job_data(cfg, id_col = "ccfid", dataset = f))
    expect_identical(as.integer(out$data$ccfid), 1:6, label = f)
    expect_true(isTRUE(out$provenance$working), label = f)
  }
})

test_that("a DATASET file that is not in the datasets folder is named, with the fix", {
  cfg <- job_study(d0)
  e <- expect_error(read_job_data(cfg, id_col = "ccfid", dataset = "absent.rds"), "absent.rds")
  expect_match(conditionMessage(e), "datasets folder", fixed = TRUE)
  # A name without an extension is still a registered name, and unknown.
  expect_error(read_job_data(cfg, id_col = "ccfid", dataset = "absent"), "unknown dataset")
  # A path would leave the datasets folder, and its provenance could not be recorded.
  expect_error(read_job_data(cfg, id_col = "ccfid", dataset = "../built.csv"), "by its name alone")
})

test_that("the suggested registration never takes a reserved or registered name", {
  withr::local_envvar(HVTI_DATA = NA)
  old <- .run_state$draft_reasons
  withr::defer(.run_state$draft_reasons <- old)
  cfg <- job_study(d0)
  saveRDS(d0, file.path(hvtiRutilities::study_dir("datasets", cfg$root), "built.rds"))
  expect_warning(read_job_data(cfg, id_col = "ccfid", dataset = "built.rds"), "dataset = \"built_file\"", fixed = TRUE)
})

test_that("a final render refusing a hand-off from an unregistered file names register_data()", {
  local_mocked_bindings(.strict_render = function() TRUE)
  lineage <- list(data = list(list(dataset = "match_set.rds", path = "datasets/match_set.rds", working = TRUE)))
  # The call names a dataset: register_data() refuses role = "named" under the default "study".
  e <- expect_error(.check_handoff_working(lineage, "estimates/ac.rds", "the ac job"),
                    "register_data(\"match_set.rds\", dataset = \"match_set\", role = \"named\")", fixed = TRUE)
  expect_match(conditionMessage(e), "DATASET <- \"match_set\"", fixed = TRUE)
  expect_no_match(conditionMessage(e), "update_manifest", fixed = TRUE)
  lineage$data[[1L]]$dataset <- "study"
  expect_error(.check_handoff_working(lineage, "estimates/ac.rds", "the ac job"), "update_manifest", fixed = TRUE)
})

test_that("the suggested name keeps looking until it is free", {
  cfg <- list(additional_datasets = list(match_set = list(), match_set_file = list(), match_set_file2 = list()))
  expect_identical(.register_name("match_set.rds", cfg), "match_set_file3")
  expect_identical(.register_name("Match-Set.csv", NULL), "match_set")
  expect_identical(.register_name("study.rds", NULL), "study_file")
  expect_identical(.register_name("2024.rds", NULL), "d_2024")
})

test_that("a job outside a study is told to run study_setup()", {
  expect_error(hvtiRtemplates:::.find_study_root(withr::local_tempdir()), "study_setup")
})

test_that("a malformed _study.yml is not reported as a missing study", {
  root <- withr::local_tempdir()
  writeLines("a: [", file.path(root, "_study.yml"))
  sub <- file.path(root, "20_distributions")
  dir.create(sub)
  for (start in c(root, sub)) {
    err <- tryCatch(hvtiRtemplates:::.find_study_root(start), error = conditionMessage)
    expect_false(grepl("study_setup", err), info = start)
    expect_identical(err, tryCatch(hvtiRutilities::study_root(start), error = conditionMessage), info = start)
  }
})

test_that("a hand-off carries the selection, and older four-slot lineage still validates", {
  # Lineage saved outside a render carries no rendered_at. A .job_setup() earlier
  # in this session, in another test, must not stamp it: that ordering failed CI.
  stamp <- hvtiRtemplates:::.run_state$rendered_at
  assign("rendered_at", NULL, envir = hvtiRtemplates:::.run_state)
  withr::defer(assign("rendered_at", stamp, envir = hvtiRtemplates:::.run_state))
  sel <- list(dataset = "study", analysis_set = NULL, where = "age >= 18", id = "ccfid", key = "ccfid",
              rows = 3L, patients = 3L)
  obj <- hvtiRtemplates:::.attach_handoff_lineage(list(), data = list(list(dataset = "study")), selection = sel)
  expect_identical(attr(obj, "hvti_provenance")$selection, sel)
  old <- hvtiRtemplates:::.attach_handoff_lineage(list(), data = list(list(dataset = "study")))
  expect_identical(names(attr(old, "hvti_provenance")), c("data", "artifacts", "analysis", "cohort"))
  expect_silent(hvtiRtemplates:::.validate_handoff_lineage(old, "x.rds", "hz"))
  expect_silent(hvtiRtemplates:::.validate_handoff_lineage(obj, "x.rds", "hz"))
})

test_that("a downstream job's settings must agree with its upstream selection", {
  up <- list(where = "age >= 18", id = "ccfid", key = "ccfid", time = "iv_dead", event = "dead")
  expect_identical(hvtiRtemplates:::.check_upstream_selection(up, list(where = NULL, id = NULL))$where, "age >= 18")
  expect_error(hvtiRtemplates:::.check_upstream_selection(up, list(where = "age >= 65")),
               "WHERE.*age >= 65.*age >= 18")
  expect_error(hvtiRtemplates:::.check_upstream_selection(up, list(event = "reop")), "EVENT")
  expect_identical(hvtiRtemplates:::.check_upstream_selection(NULL, list(id = "ccfid"))$id, "ccfid")
})

test_that(".check_upstream_selection() ignores fields outside its known five", {
  out <- hvtiRtemplates:::.check_upstream_selection(list(rows = 10L, id = "ccfid"), list(rows = 5L))
  expect_identical(out$id, "ccfid")
  # A field the check does not compare is never overwritten: upstream wins.
  expect_identical(out$rows, 10L)
})

test_that(".check_upstream_selection() compares DATASET and ANALYSIS_SET too", {
  up <- list(dataset = "study", analysis_set = "eda", id = "ccfid", rows = 3L, patients = 3L)
  expect_error(hvtiRtemplates:::.check_upstream_selection(up, list(dataset = "other")), "DATASET")
  expect_error(hvtiRtemplates:::.check_upstream_selection(up, list(analysis_set = "late")), "ANALYSIS_SET")
  out <- hvtiRtemplates:::.check_upstream_selection(up, list(dataset = "study", analysis_set = NULL,
                                                             rows = 1L, patients = 1L))
  expect_identical(out$analysis_set, "eda")
  expect_identical(c(out$rows, out$patients), c(3L, 3L))
})

test_that(".check_upstream_selection() treats NULL settings as an empty list", {
  out <- hvtiRtemplates:::.check_upstream_selection(list(id = "ccfid"), NULL)
  expect_identical(out$id, "ccfid")
})

test_that(".check_upstream_selection() compares a real quote() or exprs() WHERE against the upstream string", {
  up <- list(where = "age >= 18")
  expect_identical(
    hvtiRtemplates:::.check_upstream_selection(up, list(where = quote(age >= 18)))$where,
    "age >= 18"
  )
  expect_error(
    hvtiRtemplates:::.check_upstream_selection(up, list(where = quote(age >= 65))),
    "WHERE.*age >= 65.*age >= 18"
  )
  up_two <- list(where = c("age >= 18", "hx_chf == 1"))
  expect_identical(
    hvtiRtemplates:::.check_upstream_selection(
      up_two, list(where = rlang::exprs(age >= 18, hx_chf == 1))
    )$where,
    c("age >= 18", "hx_chf == 1")
  )
  expect_error(
    hvtiRtemplates:::.check_upstream_selection(up_two, list(where = rlang::exprs(age >= 65, hx_chf == 1))),
    "WHERE"
  )
})

test_that(".read_upstream_job_data() stops on a hand-off with no single recorded selection", {
  expect_error(hvtiRtemplates:::.read_upstream_job_data(list(), list(data = list()), list(), source = "hz.rds"),
               "hz.rds.*predates.*disagreed")
  expect_error(hvtiRtemplates:::.read_upstream_job_data(list(), list(data = list()), list(), read = FALSE),
               "predates.*disagreed")
  # The default names the upstream job's template; a caller whose upstream is
  # not a template, such as a bootstrap report, says what to run instead.
  expect_error(hvtiRtemplates:::.read_upstream_job_data(list(), list(data = list()), list(), read = FALSE),
               "Rerun the upstream job with the current template, then rerun this one[.]$")
  expect_error(
    hvtiRtemplates:::.read_upstream_job_data(list(), list(data = list()), list(), read = FALSE,
                                             source = "the bootstrap bag bagging.rds",
                                             rerun = "Rerun the bootstrap runner."),
    "\\(the bootstrap bag bagging[.]rds\\) carries no single recorded data selection.*combined[.] Rerun the bootstrap runner[.]$"
  )
})

test_that(".read_upstream_job_data() rebuilds the upstream rows and returns the selection", {
  cfg <- job_study(d0)
  up <- read_job_data(cfg, id_col = "ccfid", where = rlang::exprs(age >= 18, hx_chf == 1))
  lineage <- list(selection = attr(up$record, "selection"))
  out <- hvtiRtemplates:::.read_upstream_job_data(cfg, lineage, list(where = NULL, id = NULL, key = NULL))
  expect_identical(names(out), c("job_data", "selection"))
  expect_identical(out$job_data$data$ccfid, c(2L, 3L, 5L))
  expect_identical(out$selection$where, c("age >= 18", "hx_chf == 1"))
  bare <- hvtiRtemplates:::.read_upstream_job_data(cfg, lineage, list(), read = FALSE)
  expect_identical(names(bare), "selection")
  expect_identical(bare$selection$rows, 3L)
  expect_error(hvtiRtemplates:::.read_upstream_job_data(cfg, lineage, list(dataset = "other")), "DATASET")
})

test_that(".read_upstream_job_data() stops when the rows it rebuilds are not the upstream cohort", {
  cfg <- job_study(d0)
  up <- read_job_data(cfg, id_col = "ccfid", where = quote(age >= 18))
  sel <- attr(up$record, "selection")
  sel$rows <- 99L
  expect_error(hvtiRtemplates:::.read_upstream_job_data(cfg, list(selection = sel), list()),
               "99 rows.*4 rows.*did not rebuild")
})

test_that(".mask_condition() hides the values of a condition on ID or KEY, and only those", {
  mask <- hvtiRtemplates:::.mask_condition
  expect_identical(mask(quote(ccfid != 9001), "ccfid"), "ccfid != <value>")
  expect_identical(mask(quote(ccfid %in% c(9001, 9002)), "ccfid"), "ccfid %in% c(<value>, <value>)")
  expect_identical(mask("CCFID == \"A9001\"", "ccfid"), "CCFID == <value>")
  expect_identical(mask(quote(age >= 18), "ccfid"), "age >= 18")
  expect_identical(mask(quote(iv_echo > 2.5), c("ccfid", "iv_echo")), "iv_echo > <value>")
  date_shown <- mask(rlang::expr(echo_date != !!as.Date("2020-01-03")), "echo_date")
  expect_identical(date_shown, "echo_date != <value>")
  expect_false(grepl("18264", date_shown, fixed = TRUE))
  expect_false(grepl("2020", date_shown, fixed = TRUE))
})

d_ids <- data.frame(ccfid = 9001:9006, age = c(15, 40, 55, NA, 70, 80))

# A WHERE on the patient identifier is refused: the selection saves each
# condition's exact text in every hand-off, so a filter on identifier values
# would put them in the job's output.
refusal <- function(expr) {
  tryCatch({
    force(expr)
    ""
  }, error = conditionMessage)
}

test_that("a WHERE on the ID stops before any row is filtered, and never prints its value", {
  cfg <- job_study(d_ids)
  for (where in list(quote(ccfid != 9001), quote(CCFID != 9001), rlang::exprs(age >= 18, ccfid != 9001),
                     quote(ccfid + 9001), quote(ccfid != nosuch + 9001), rlang::exprs(nosuch > 1, ccfid != 9001))) {
    err <- refusal(read_job_data(cfg, id_col = "ccfid", where = where))
    info <- paste(deparse(where), collapse = " ")
    expect_match(err, "patient identifier", info = info)
    expect_match(err, "`ccfid`", fixed = TRUE, info = info)
    expect_match(err, "saved.*output", info = info)
    expect_match(err, "dataset build.*analysis set", info = info)
    expect_false(grepl("9001", err, fixed = TRUE), info = info)
    # Checked before any condition runs, so a missing column is never looked up.
    expect_false(grepl("not found", err, fixed = TRUE), info = info)
  }
})

test_that("a WHERE on a dropped SSN or masterid stops and never prints its value; on an SSN indicator it runs", {
  ssn <- c(100000001:100000005, 0)
  cfg <- job_study(data.frame(ccfid = 9001:9006, ssn_base = ssn, masterid0 = 7000001:7000006,
                              ssn_missing = c(0, 1, 0, 1, 1, 1), age = c(15, 40, 55, NA, 70, 80)))
  for (where in list(quote(ssn_base == 100000005), quote(masterid0 != 7000002), quote(age > 18 & ssn_base > 0))) {
    err <- refusal(read_job_data(cfg, id_col = "ccfid", where = where))
    info <- paste(deparse(where), collapse = " ")
    expect_match(err, "patient identifier", info = info)
    expect_false(grepl("100000005|7000002", err), info = info)
    expect_false(grepl("not found", err, fixed = TRUE), info = info)
  }
  # A value equal to one, under another column's name, is refused as well.
  err <- refusal(read_job_data(cfg, id_col = "ccfid", where = quote(age != 100000003)))
  expect_match(err, "`ssn_base`", fixed = TRUE)
  expect_false(grepl("100000003", err, fixed = TRUE))
  out <- read_job_data(cfg, id_col = "ccfid", where = quote(ssn_missing == 1))
  expect_identical(nrow(out$data), 4L)
  expect_false(any(c("ssn_base", "masterid0") %in% names(out$data)))
})

test_that("a WHERE on MRN or eMRN stops even when neither is the ID, and on a fallback ID", {
  cfg <- job_study(d0)
  for (where in list(quote(MRN > 103), quote(emrn == 201), quote(EMRN %in% c(201, 202)))) {
    err <- refusal(read_job_data(cfg, id_col = "ccfid", where = where))
    expect_match(err, "patient identifier", info = deparse(where))
    expect_false(grepl("10[0-9]|20[0-9]", err), info = deparse(where))
  }
  fallback <- job_study(d0[-1])
  err <- refusal(read_job_data(fallback, id_col = "ccfid", where = quote(mrn != 101)))
  expect_match(err, "patient identifier")
  expect_false(grepl("101", err, fixed = TRUE))
  # pt_mrn is an ordinary column: its name only contains mrn.
  expect_identical(nrow(read_job_data(cfg, id_col = "ccfid", where = quote(pt_mrn > 3))$data), 3L)
})

test_that("a WHERE on a KEY column that is not the ID is still allowed, and shown masked", {
  long <- data.frame(ccfid = c(9001L, 9001L, 9002L), iv_echo = c(0.1, 6.2, 0.3))
  cfg <- job_study(long)
  out <- read_job_data(cfg, id_col = "ccfid", where = quote(iv_echo < 5), key_cols = c("ccfid", "iv_echo"))
  sel <- attr(out$record, "selection")
  expect_identical(sel$where, "iv_echo < 5")
  expect_identical(sel$where_shown, "iv_echo < <value>")
  expect_identical(sel$rows, 2L)
})

test_that("a KEY that repeats in a stale registered version says the source was rebuilt", {
  # Registered with a same-day repeat, then rebuilt unique but not registered:
  # the job reads the registered version, and the KEY error must say so, since
  # the out-of-date note it would otherwise carry is never shown.
  long <- data.frame(ccfid = c(9001L, 9001L, 9002L), dt_surg = c("2020-01-02", "2020-01-02", "2021-03-04"))
  cfg <- job_study(long)
  utils::write.csv(long[-2, ], file.path(hvtiRutilities::study_dir("datasets", cfg$root), "built.csv"),
                   row.names = FALSE)
  err <- tryCatch(read_job_data(cfg, id_col = "ccfid", key_cols = c("ccfid", "dt_surg")), error = conditionMessage)
  expect_match(err, "1 value of KEY repeats", fixed = TRUE)
  expect_match(err, "has changed since it was registered", fixed = TRUE)
  expect_match(err, "update_manifest()", fixed = TRUE)
  expect_false(grepl("9001", err, fixed = TRUE))
  # A current registration says so, and how to list the repeated rows.
  err <- tryCatch(read_job_data(job_study(long), id_col = "ccfid", key_cols = c("ccfid", "dt_surg")), error = conditionMessage)
  expect_false(grepl("has changed since", err, fixed = TRUE))
  expect_match(err, "registered version of `study` is current", fixed = TRUE)
  expect_false(grepl("9001", err, fixed = TRUE))
  # The suggested call names the job's study, so it lists the repeat when run
  # from outside that study, or inside another one.
  cfg <- job_study(long)
  withr::local_dir(job_study(data.frame(ccfid = 1:2))$root)
  err <- tryCatch(read_job_data(cfg, id_col = "ccfid", key_cols = c("ccfid", "dt_surg")), error = conditionMessage)
  call <- sub("^.*List the repeated rows with (.*) and correct them in the build\\.$", "\\1", err)
  expect_match(call, "^hvtiRutilities::duplicate_keys\\(")
  dk <- suppressMessages(eval(str2lang(call), baseenv()))
  expect_identical(dk$summary$repeated_keys, 1L)
})

test_that("a KEY that repeats in an unregistered file says the file holds it, and how to list it", {
  long <- data.frame(CCFID = c(9001L, 9001L, 9002L), DT_SURG = c("2020-01-02", "2020-01-02", "2021-03-04"))
  cfg <- job_study(data.frame(ccfid = 1:2))
  saveRDS(long, file.path(hvtiRutilities::study_dir("datasets", cfg$root), "long_set.rds"))
  err <- tryCatch(suppressWarnings(read_job_data(cfg, id_col = "ccfid", dataset = "long_set.rds",
                                                 key_cols = c("ccfid", "dt_surg"))),
                  error = conditionMessage)
  expect_match(err, "`long_set.rds` is an unregistered file, read as it stands, so the repeat is in the file itself",
               fixed = TRUE)
  expect_false(grepl("working build|registered version", err))
  expect_false(grepl("9001", err, fixed = TRUE))
  # The file's columns are upper case and the job's KEY lower case, as the job reads them; the call still runs.
  call <- sub("^.*List the repeated rows with (.*) and correct them in the file\\.$", "\\1", err)
  expect_match(call, "^hvtiRutilities::duplicate_keys\\(")
  # It reads the file as the job does, so it runs without read_clinical_data()'s convert_types warning.
  dk <- expect_no_warning(suppressMessages(eval(str2lang(call), baseenv())))
  expect_identical(dk$summary$repeated_keys, 1L)
})

test_that("a selection saved before the refusal is still shown masked, and rebuilding it names the file", {
  cfg <- job_study(d_ids)
  sel <- attr(read_job_data(cfg, id_col = "ccfid", where = quote(age >= 18))$record, "selection")
  # As an upstream job saved it before WHERE on the ID was refused.
  sel$where <- c("ccfid != 9001", "age >= 18")
  differs <- refusal(hvtiRtemplates:::.check_upstream_selection(sel, list(where = quote(ccfid != 9002))))
  expect_match(differs, "WHERE")
  expect_match(differs, "ccfid != <value>", fixed = TRUE)
  expect_false(grepl("900[12]", differs))
  rebuilt <- refusal(hvtiRtemplates:::.read_upstream_job_data(cfg, list(selection = sel), list(), source = "hz.rds"))
  expect_match(rebuilt, "hz.rds", fixed = TRUE)
  expect_match(rebuilt, "patient identifier")
  expect_match(rebuilt, "remove it from the upstream job's WHERE, then rerun the upstream job", fixed = TRUE)
  # The advice is given once, and not as though the condition were this job's.
  expect_false(grepl("remove the condition from WHERE", rebuilt, fixed = TRUE))
  expect_identical(lengths(regmatches(rebuilt, gregexpr("rerun the upstream job", rebuilt, ignore.case = TRUE))), 1L)
  expect_false(grepl("9001", rebuilt, fixed = TRUE))
})

test_that("an explicit ID or KEY matches its column ignoring case, as read_built() lowercases", {
  cfg <- job_study(d0[-1])
  out <- read_job_data(cfg, id_col = "MRN", key_cols = c("MRN", "AGE"))
  sel <- attr(out$record, "selection")
  expect_identical(sel$id, "mrn")
  expect_identical(sel$key, c("mrn", "age"))
  expect_false(grepl("fell back", paste(out$record$value, collapse = " ")))
})

test_that("an unknown column that differs from one only in case is named in the hint (#724)", {
  # read_built() lowercases the data's names, so D_recovered, typed as a CSV spells it, names no column.
  expect_identical(.column_case_hint(c("D_recovered", "absent"), c("age", "d_recovered")),
                   " Column names are read in lowercase: did you mean \"d_recovered\"?")
  expect_identical(.column_case_hint(c("AGE", "Age", "BMI"), c("age", "bmi")),
                   " Column names are read in lowercase: did you mean \"age\", \"bmi\"?")
  # A column the data keeps in its own case is not said to be read in lowercase.
  expect_identical(.column_case_hint("age", c("AGE", "bmi")), " Column names must match in case: did you mean \"AGE\"?")
  expect_identical(.column_case_hint("absent", c("age", "bmi")), "")
  expect_identical(.column_case_hint(character(), c("age", "bmi")), "")
})

test_that("every template that stops on a study choice's unknown column gives the lowercase hint (#724)", {
  qmd <- list.files(system.file("templates", package = "hvtiRtemplates"), "[.]qmd$", recursive = TRUE, full.names = TRUE)
  # sid-fit is not here: it lowercases VARS before its check, so case cannot be why a name is unknown.
  stops <- paste0("stop[(]\"(Unknown [A-Za-z -]*(column|variable)[(]s[)]|Not in the data this job read|",
                  "[A-Z_]+ not in the data|[A-Z_]+ names column[(]s[)] not in the (data|cohort)|",
                  "CANDIDATES names columns the cohort does not have)")
  checked <- 0L
  for (f in qmd) {
    lines <- readLines(f, warn = FALSE)
    for (at in grep(stops, lines)) {
      checked <- checked + 1L
      near <- paste(lines[at:min(at + 3L, length(lines))], collapse = "\n")
      expect(grepl(".column_case_hint(", near, fixed = TRUE),
             sprintf("%s:%d stops on an unknown column without .column_case_hint()", basename(f), at))
    }
  }
  # The scan found the stops it exists for, so a renamed message cannot pass it by finding none.
  expect_gte(checked, 20L)
})

test_that("a WHERE that fails to evaluate names the condition", {
  cfg <- job_study(d0)
  expect_error(read_job_data(cfg, id_col = "ccfid", where = quote(AGE > 1)), "WHERE condition `AGE > 1`: .*AGE")
})

test_that("settings are checked before any data is read", {
  cfg <- job_study(d0)
  # DATASET "absent" is not registered, so every error below must come from the
  # settings check, not the read.
  expect_error(read_job_data(cfg, id_col = "ccfid", dataset = "absent", where = "age >= 18"), "WHERE must be NULL")
  expect_error(read_job_data(cfg, id_col = "ccfid", dataset = "absent", analysis_set = c("a", "b")), "ANALYSIS_SET")
  expect_error(read_job_data(cfg, dataset = "absent", id_col = 1), "ID must name one column")
  expect_error(read_job_data(cfg, id_col = "ccfid", dataset = "absent", key_cols = 1), "KEY must be NULL or name")
  expect_error(read_job_data(cfg, id_col = "ccfid", dataset = ""), "DATASET")
})

test_that("an analysis set needs hvtiRdatabuild 0.3.0 or later", {
  expect_error(hvtiRtemplates:::.require_databuild(NULL), "hvtiRdatabuild 0.3.0")
  expect_error(hvtiRtemplates:::.require_databuild(package_version("0.2.4")), "0.3.0 or later.*0.2.4")
  expect_silent(hvtiRtemplates:::.require_databuild(package_version("0.3.0")))
})

test_that("read_job_data() reads an analysis set and keeps its attrition", {
  skip_if_not_installed("hvtiRdatabuild", "0.3.0")
  skip_if_not_installed("arrow")
  skip_if_not_installed("hvtiPlotR")
  cfg <- job_study(d0)
  cat("analysis_sets:\n  eda:\n    id: ccfid\n    vars: [ccfid, age, hx_chf]\n",
      "    exclude:\n      - reason: under 18\n        when: age < 18\n",
      sep = "", file = cfg$file, append = TRUE)
  suppressMessages(hvtiRdatabuild::write_analysis_set("eda", cfg))
  out <- read_job_data(cfg, id_col = "ccfid", analysis_set = "eda", where = quote(hx_chf == 1))
  expect_identical(as.integer(out$data$ccfid), c(2L, 3L, 5L))
  expect_identical(out$record$value[[1L]], "analysis set `eda` of the study dataset")
  expect_s3_class(out$attrition, "data.frame")
  expect_identical(out$attrition$reason, "under 18")
  expect_identical(as.integer(out$attrition$n_excluded), 1L)
  expect_identical(attr(out$record, "selection")$analysis_set, "eda")
  expect_null(read_job_data(cfg, id_col = "ccfid")$attrition)
})

test_that("a WHERE that reaches a column through .data is masked, and stops", {
  mask <- hvtiRtemplates:::.mask_condition
  for (cond in list(quote(.data[["ccfid"]] != 9001), quote(.data$ccfid != 9001), quote(.data[["CCFID"]] != 9001))) {
    shown <- mask(cond, "ccfid")
    expect_false(grepl("9001", shown, fixed = TRUE), info = shown)
    expect_match(shown, "<value>", fixed = TRUE)
  }
  # .data naming the ID, MRN or eMRN as a literal stops, ignoring case.
  cfg <- job_study(d_ids)
  for (where in list(quote(.data[["ccfid"]] != 9001), quote(.data$ccfid != 9001), quote(.data[["CCFID"]] + 9001))) {
    err <- refusal(read_job_data(cfg, id_col = "ccfid", where = where))
    expect_match(err, "patient identifier", info = deparse(where))
    expect_match(err, "`ccfid`", fixed = TRUE, info = deparse(where))
    expect_false(grepl("9001", err, fixed = TRUE), info = deparse(where))
  }
  err <- refusal(read_job_data(job_study(d0), id_col = "ccfid", where = quote(.data[["mrn"]] > 103)))
  expect_match(err, "patient identifier")
  expect_false(grepl("103", err, fixed = TRUE))
})

test_that("a WHERE that names an ordinary column through .data is allowed, and shown masked", {
  cfg <- job_study(d_ids)
  for (where in list(quote(.data$age >= 18), quote(.data[["age"]] >= 18))) {
    out <- read_job_data(cfg, id_col = "ccfid", where = where)
    expect_identical(out$data$ccfid, c(9002L, 9003L, 9005L, 9006L), info = deparse(where))
    # The masking still hides the values of any condition that uses .data.
    expect_match(attr(out$record, "selection")$where_shown, ">= <value>", fixed = TRUE, info = deparse(where))
  }
})

test_that("a WHERE whose .data column is not written literally stops, and asks for the name", {
  cfg <- job_study(d_ids)
  for (where in list(quote(.data[[paste0("cc", "fid")]] == 9001), quote(nrow(.data) > 9001))) {
    err <- refusal(read_job_data(cfg, id_col = "ccfid", where = where))
    expect_match(err, "name the column", info = deparse(where))
    expect_match(err, "patient identifier", info = deparse(where))
    expect_false(grepl("9001", err, fixed = TRUE), info = deparse(where))
  }
  # An index from outside the data is fixed in first, so it is judged by the column it names.
  nm <- "age"
  expect_identical(nrow(read_job_data(cfg, id_col = "ccfid", where = quote(.data[[nm]] >= 18))$data), 4L)
  nm <- "ccfid"
  err <- refusal(read_job_data(cfg, id_col = "ccfid", where = quote(.data[[nm]] == 9001)))
  expect_match(err, "patient identifier (`ccfid`)", fixed = TRUE)
  expect_false(grepl("9001", err, fixed = TRUE))
})

test_that("a WHERE that reaches the ID through an outside symbol or condition stops", {
  cfg <- job_study(d_ids)
  col <- quote(ccfid)
  filt <- quote(ccfid != 9001)
  for (where in list(quote(col != 9001), quote(filt), rlang::exprs(age >= 18, filt))) {
    err <- refusal(read_job_data(cfg, id_col = "ccfid", where = where))
    expect_match(err, "patient identifier (`ccfid`)", fixed = TRUE, info = deparse(where))
    expect_false(grepl("9001", err, fixed = TRUE), info = deparse(where))
  }
})

test_that("a WHERE that looks a column up by a string stops, and is masked", {
  cfg <- job_study(d_ids)
  lookups <- list(quote(get("ccfid") != 9001), quote(get0("ccfid") != 9001), quote(base::get("ccfid") != 9001),
                  quote(mget("ccfid")[[1]] != 9001), quote(eval(as.name("ccfid")) != 9001),
                  quote(eval(as.symbol("ccfid")) != 9001), quote(evalq(get("ccfid")) != 9001),
                  quote(eval(str2lang("ccfid")) != 9001), quote(eval(parse(text = "ccfid")[[1]]) != 9001),
                  quote(eval(str2expression("ccfid")[[1]]) != 9001), quote(eval(rlang::sym("ccfid")) != 9001),
                  quote(eval(sym("ccfid")) != 9001))
  for (where in lookups) {
    info <- paste(deparse(where), collapse = " ")
    err <- refusal(read_job_data(cfg, id_col = "ccfid", where = where))
    expect_match(err, "name the column", info = info)
    expect_false(grepl("9001", err, fixed = TRUE), info = info)
    shown <- hvtiRtemplates:::.mask_condition(where, "ccfid")
    expect_false(grepl("9001", shown, fixed = TRUE), info = info)
  }
  # A lookup that names the ID literally is refused for the ID itself.
  expect_match(refusal(read_job_data(cfg, id_col = "ccfid", where = quote(evalq(ccfid) != 9001))), "patient identifier (`ccfid`)",
               fixed = TRUE)
  # The masking change is for string lookups only: an ordinary condition stays readable.
  expect_identical(hvtiRtemplates:::.mask_condition(quote(age >= 18), "ccfid"), "age >= 18")
})

test_that("a WHERE that takes a data frame, list, environment or S4 object from outside stops, naming it", {
  cfg <- job_study(d_ids)
  lookup <- data.frame(ccfid = 9001:9003, age = c(10, 30, 50))
  for (where in list(quote(with(lookup, ccfid) != 9001), quote(with(lookup, age) > 20))) {
    info <- paste(deparse(where), collapse = " ")
    err <- refusal(read_job_data(cfg, id_col = "ccfid", where = where))
    expect_match(err, "`lookup`", fixed = TRUE, info = info)
    expect_match(err, "filter on a column of the data", info = info)
    # Nothing from the frame reaches the message, and nothing is saved.
    expect_false(grepl("9001|9002|9003|10, 30, 50|structure", err), info = info)
  }
  holder <- list(cut = 18)
  box <- new.env()
  fn <- function(x) x
  setClass("WhereBox", representation(x = "numeric"), where = environment())
  s4 <- methods::new("WhereBox", x = 18)
  for (where in list(quote(age > holder[["cut"]]), quote(age > get("cut", box)), quote(age > s4))) {
    err <- refusal(read_job_data(cfg, id_col = "ccfid", where = where))
    expect_match(err, "filter on a column of the data", info = paste(deparse(where), collapse = " "))
  }
  # A function name carries no data, so it is left as the name, not refused.
  allowed <- list(list(quote(sapply(age, fn) > 18), 4L, "sapply(age, fn) > 18"),
                  list(quote(sapply(age, round) > 1), 5L, "sapply(age, round) > 1"),
                  list(quote(mapply(max, age, age) > 50), 3L, "mapply(max, age, age) > 50"),
                  list(quote(Reduce(`|`, list(age > 50, age < 20))), 4L, "Reduce(`|`, list(age > 50, age < 20))"))
  for (case in allowed) {
    out <- read_job_data(cfg, id_col = "ccfid", where = case[[1L]])
    expect_identical(nrow(out$data), case[[2L]], info = case[[3L]])
    expect_identical(attr(out$record, "selection")$where, case[[3L]])
  }
})

test_that("an outside atomic value or language object still resolves as before", {
  d <- data.frame(dt = as.Date(c("2020-01-01", "2020-01-03")), g = factor(c("a", "b")), x = c(1, 2))
  cut <- as.Date("2020-01-02")
  level <- factor("b", levels = c("a", "b"))
  at <- as.POSIXct("2020-01-02", tz = "UTC")
  vals <- c(2, 3)
  cond <- quote(x > 1)
  expect_identical(nrow(.apply_where(d, quote(dt >= cut), environment())$data), 1L)
  expect_identical(nrow(.apply_where(d, quote(g == level), environment())$data), 1L)
  expect_identical(nrow(.apply_where(d, quote(as.POSIXct(dt) >= at), environment())$data), 1L)
  expect_identical(nrow(.apply_where(d, quote(x %in% vals), environment())$data), 1L)
  expect_identical(.apply_where(d, quote(cond), environment())$steps$condition, "x > 1")
  nothing <- NULL
  expect_identical(nrow(.apply_where(d, quote(is.null(nothing) & x > 1), environment())$data), 1L)
})

test_that("a function named by a string, or called from a call, is a lookup", {
  cfg <- job_study(d_ids)
  for (where in list(quote(do.call("get", list("ccfid")) != 9001), quote(match.fun("get")("ccfid") != 9001),
                     quote((function(x) x)(ccfid2) != 9001))) {
    info <- paste(deparse(where), collapse = " ")
    err <- refusal(read_job_data(cfg, id_col = "ccfid", where = where))
    expect_match(err, "name the column", info = info)
    expect_false(grepl("9001", err, fixed = TRUE), info = info)
    expect_false(grepl("9001", hvtiRtemplates:::.mask_condition(where, "ccfid"), fixed = TRUE), info = info)
  }
  # pkg::fn is a name, not a call computed at run time.
  expect_identical(hvtiRtemplates:::.mask_condition(quote(base::round(age) >= 18), "ccfid"), "base::round(age) >= 18")
  expect_identical(nrow(read_job_data(cfg, id_col = "ccfid", where = quote(base::round(age) >= 18))$data), 4L)
})

test_that("an alias of a lookup function is refused as that lookup, before anything is filtered", {
  alias <- get
  err <- refusal(.apply_where(data.frame(ccfid = 9001:9003), quote(alias("ccfid") != 9001), env = environment(),
                              cols = "ccfid", identifiers = c("ccfid", "mrn", "emrn")))
  expect_match(err, "name the column")
  expect_false(grepl("9001", err, fixed = TRUE))
})

d_long_ids <- data.frame(ccfid = 4730000001 + 0:5, age = c(15, 40, 55, NA, 70, 80))

test_that("a WHERE value that is also a patient identifier in the data is refused, however it is reached", {
  d <- d_long_ids
  d$id2 <- d$ccfid
  cfg <- job_study(d)
  f <- function(x) get(x)
  ids <- c(4730000001, 4730000002)
  for (where in list(quote(f("ccfid") != 4730000001), quote(id2 != 4730000001), quote(id2 %in% ids),
                     quote(age > 18 & id2 %in% c(5, 4730000002)))) {
    info <- paste(deparse(where), collapse = " ")
    err <- refusal(read_job_data(cfg, id_col = "ccfid", where = where))
    expect_match(err, "also a patient identifier in the data", info = info)
    expect_match(err, "`ccfid`", fixed = TRUE, info = info)
    expect_false(grepl("47300000", err, fixed = TRUE), info = info)
  }
  # A threshold that equals no identifier is allowed; NA never matches.
  expect_identical(nrow(read_job_data(cfg, id_col = "ccfid", where = quote(age > 60))$data), 2L)
  expect_identical(nrow(read_job_data(cfg, id_col = "ccfid", where = quote(!id2 %in% c(NA, 1)))$data), 6L)
})

test_that("a WHERE constant expression that evaluates to an identifier is refused before any row is filtered", {
  d <- data.frame(ccfid = 4730000001 + 0:2, id2 = 4730000001 + 0:2, age = c(50, 70, 80))
  cfg <- job_study(d)
  for (where in list(quote(id2 != 4730000000 + 1), quote(id2 != as.numeric("4730000001")),
                     quote(id2 %in% c(4730000000 + 1, 4730000000 + 2)))) {
    info <- paste(deparse(where), collapse = " ")
    err <- refusal(read_job_data(cfg, id_col = "ccfid", where = where))
    expect_match(err, "also a patient identifier in the data", info = info)
    expect_match(err, "`ccfid`", fixed = TRUE, info = info)
    expect_false(grepl("4730000001|4.73e", err), info = info)
  }
  # Nothing is filtered: the refusal comes from the check, before evaluation.
  expect_error(.apply_where(d, quote(id2 != 4730000000 + 1), environment(), cols = "ccfid",
                            identifiers = "ccfid", id_values = list(ccfid = .id_text(d$ccfid))),
               class = "hvtiRtemplates_where_identifier")
  chr <- data.frame(ccfid = paste0("A", 4730000001 + 0:2), id2 = paste0("A", 4730000001 + 0:2), age = c(50, 70, 80))
  err <- refusal(read_job_data(job_study(chr), id_col = "ccfid", where = quote(id2 != paste0("A47300", "00001"))))
  expect_match(err, "also a patient identifier in the data")
  expect_false(grepl("A4730000001", err, fixed = TRUE))
  # Thresholds computed from constants are allowed when they equal no identifier, or are short.
  expect_identical(nrow(read_job_data(cfg, id_col = "ccfid", where = quote(age > 60 + 5))$data), 2L)
  expect_identical(nrow(read_job_data(cfg, id_col = "ccfid", where = quote(age > 2000 + 26 - 1960))$data), 2L)
  expect_identical(nrow(read_job_data(cfg, id_col = "ccfid", where = quote(age < 2000 + 26))$data), 3L)
})

test_that("a refused WHERE executes nothing: the name checks run before any value is computed", {
  cfg <- job_study(d_ids)
  calls <- new.env()
  calls$n <- 0L
  f <- function() {
    calls$n <- calls$n + 1L
    1
  }
  expect_match(refusal(read_job_data(cfg, id_col = "ccfid", where = quote(ccfid != f()))), "patient identifier")
  expect_identical(calls$n, 0L)
  path <- withr::local_tempfile()
  file.create(path)
  expect_match(refusal(read_job_data(cfg, id_col = "ccfid", where = quote(ccfid != unlink(path)))), "patient identifier")
  expect_true(file.exists(path))
  # Across conditions too: a later refused condition stops before an earlier one is computed.
  expect_match(refusal(read_job_data(cfg, id_col = "ccfid", where = rlang::exprs(age > f(), ccfid != 9001))), "patient identifier")
  expect_identical(calls$n, 0L)
})

test_that("an allowed stateful WHERE call runs exactly once", {
  cfg <- job_study(d_ids)
  calls <- new.env()
  calls$n <- 0L
  cutoff <- function() {
    calls$n <- calls$n + 1L
    if (calls$n == 1L) 75 else 55
  }
  out <- read_job_data(cfg, id_col = "ccfid", where = quote(age > cutoff()))
  expect_identical(calls$n, 1L)
  expect_equal(out$data$age, 80)
})

test_that("the value check folds only base arithmetic, c(), paste and coercion, never a shadowed function", {
  flag <- new.env()
  flag$hit <- FALSE
  paste0 <- function(...) {
    flag$hit <- TRUE
    base::paste0(...)
  }
  found <- .where_constants(quote(id2 != paste0("47300", "00001")), data_cols = "id2", env = environment())
  expect_false(flag$hit)
  expect_false("4730000001" %in% found)
  # Unshadowed, the allowlisted functions fold.
  expect_true("4730000001" %in% .where_constants(quote(id2 != paste0("47300", "00001")), "id2", baseenv()))
  expect_true("4730000001" %in% .where_constants(quote(id2 != as.numeric("4730000001")), "id2", baseenv()))
  expect_true("4730000002" %in% .where_constants(quote(id2 %in% c(4730000000 + 1, (4730000000 + 2))), "id2",
                                                 baseenv()))
  # A call outside the allowlist is not folded, so its value is not seen.
  expect_false("4730000001" %in% .where_constants(quote(id2 != sum(4730000000, 1)), "id2", baseenv()))
})

test_that("a value transformed through a data column is allowed: the documented limit of the value check", {
  d <- data.frame(ccfid = 4730000001 + 0:2, id2 = 4730000001 + 0:2)
  out <- read_job_data(job_study(d), id_col = "ccfid", where = quote(id2 / 2 != 2365000000.5))
  expect_identical(nrow(out$data), 2L)
})

test_that("short identifiers do not collide with thresholds: hx_chf == 1 and age >= 18 are allowed with IDs 1..n", {
  cfg <- job_study(d0)
  expect_identical(read_job_data(cfg, id_col = "ccfid", where = rlang::exprs(age >= 18, hx_chf == 1))$data$ccfid, c(2L, 3L, 5L))
})

test_that("a copy column filtered on a 4-character ID value is allowed: the documented limit of the value check", {
  d <- d_ids
  d$id2 <- d$ccfid
  out <- read_job_data(job_study(d), id_col = "ccfid", where = quote(id2 != 9001))
  expect_identical(nrow(out$data), 5L)
})

test_that("an MRN or eMRN value is refused against any column, though those columns are dropped", {
  d <- data.frame(ccfid = 9001:9004, MRN = 7000001:7000004, eMRN = 8000001:8000004, score = c(7000001, 2, 3, 8000002))
  cfg <- job_study(d)
  # read_built() lowercases column names, so the columns are named mrn and emrn.
  for (case in list(list(quote(score != 7000001), "`mrn`"), list(quote(score != 8000002), "`emrn`"))) {
    err <- refusal(read_job_data(cfg, id_col = "ccfid", where = case[[1L]]))
    expect_match(err, "also a patient identifier in the data", info = case[[2L]])
    expect_match(err, case[[2L]], fixed = TRUE)
    expect_false(grepl("700000|800000", err), info = case[[2L]])
  }
})

test_that("a name that is not a column is not taken for the ID", {
  cfg <- job_study(d_ids)
  ccfid <- 18
  mrn <- c(1, 18)
  lst <- list(mrn = 18)
  # .env$ccfid and an outside mrn are fixed in as constants, so nothing names the ID.
  out <- read_job_data(cfg, id_col = "ccfid", where = quote(age > .env$ccfid))
  expect_identical(attr(out$record, "selection")$where, "age > 18")
  expect_identical(nrow(read_job_data(cfg, id_col = "ccfid", where = quote(age > .env[["ccfid"]]))$data), 4L)
  # Its value is still checked: an outside ccfid that is a patient's identifier is refused.
  ccfid <- 4730000001
  expect_match(refusal(read_job_data(job_study(d_long_ids), id_col = "ccfid", where = quote(age > .env$ccfid - 4730000000))),
               "also a patient identifier")
  expect_identical(nrow(read_job_data(cfg, id_col = "ccfid", where = quote(age > max(mrn)))$data), 4L)
  # An .env lookup that resolves to nothing is still not the ID column: it fails as an
  # unknown name, not as a refusal.
  for (where in list(quote(age > .env$emrn), quote(age > .env[["emrn"]]))) {
    err <- refusal(read_job_data(cfg, id_col = "ccfid", where = where))
    expect_match(err, "emrn", info = deparse(where))
    expect_false(grepl("patient identifier", err, fixed = TRUE), info = deparse(where))
  }
  # The right side of $ names a field, not a column.
  expect_identical(nrow(read_job_data(cfg, id_col = "ccfid", where = quote(age >= lst$mrn))$data), 4L)
})

test_that("a WHERE value from outside the data is fixed into the recorded condition", {
  cfg <- job_study(d0)
  upstream <- function(where) {
    min_age <- 60
    ids <- c(2L, 3L)
    read_job_data(cfg, id_col = "ccfid", where = where)
  }
  bare <- upstream(quote(age >= min_age))
  expect_identical(attr(bare$record, "selection")$where, "age >= 60")
  expect_identical(bare$data$ccfid, c(5L, 6L))
  dollar <- upstream(quote(age >= .env$min_age))
  expect_identical(attr(dollar$record, "selection")$where, "age >= 60")
  brackets <- upstream(quote(age >= .env[["min_age"]]))
  expect_identical(attr(brackets$record, "selection")$where, "age >= 60")
  # A function name in call position is never replaced; its arguments are.
  fn <- upstream(quote(round(age) >= min_age))
  expect_identical(attr(fn$record, "selection")$where, "round(age) >= 60")
  # A downstream job in an environment where min_age means something else, or
  # nothing, still rebuilds the upstream rows.
  for (lineage in list(list(selection = attr(bare$record, "selection")), list(selection = attr(dollar$record, "selection")))) {
    local({
      min_age <- 80
      out <- hvtiRtemplates:::.read_upstream_job_data(cfg, lineage, list())
      expect_identical(out$job_data$data$ccfid, c(5L, 6L))
    })
    expect_identical(hvtiRtemplates:::.read_upstream_job_data(cfg, lineage, list())$job_data$data$ccfid, c(5L, 6L))
  }
})

test_that("an outside value in a WHERE on the ID stops, and is never printed", {
  cfg <- job_study(d_ids)
  ids <- c(9001L, 9005L)
  err <- refusal(read_job_data(cfg, id_col = "ccfid", where = quote(!ccfid %in% ids)))
  expect_match(err, "patient identifier")
  expect_false(grepl("9001|9005", err))
})

test_that(".read_upstream_job_data() stops when the patients differ though the counts match", {
  cfg <- job_study(d_ids)
  up <- read_job_data(cfg, id_col = "ccfid", where = quote(age >= 18))
  sel <- attr(up$record, "selection")
  expect_match(sel$key_hash, "^[0-9a-f]{64}$")
  expect_identical(hvtiRtemplates:::.read_upstream_job_data(cfg, list(selection = sel), list())$job_data$data$ccfid,
                   c(9002L, 9003L, 9005L, 9006L))
  swapped <- d_ids
  swapped$ccfid[[2L]] <- 9999L
  cfg_swapped <- job_study(swapped)
  err <- tryCatch(hvtiRtemplates:::.read_upstream_job_data(cfg_swapped, list(selection = sel), list()),
                  error = conditionMessage)
  expect_match(err, "patients.*differ.*counts may match.*rerun the upstream job")
  expect_false(grepl("9999|900[0-9]", err))
  expect_false(grepl(sel$key_hash, err, fixed = TRUE))
  # An older selection with no key_hash is checked on its counts alone.
  older <- sel
  older$key_hash <- NULL
  expect_identical(nrow(hvtiRtemplates:::.read_upstream_job_data(cfg_swapped, list(selection = older), list())$job_data$data),
                   4L)
})

test_that("a value fixed into WHERE from outside the data rebuilds exactly", {
  cut <- 1 / 3
  d <- data.frame(x = c(cut, 0.3333333333333333, 0.34))
  steps <- .apply_where(d, quote(x >= cut), environment())
  expect_identical(eval(str2lang(steps$steps$condition)[[3L]]), cut)
})

test_that("a typed WHERE value keeps its short text", {
  steps <- .apply_where(data.frame(x = c(0.05, 0.2)), quote(x >= 0.1), environment())
  expect_identical(steps$steps$condition, "x >= 0.1")
})

test_that("a rebuilt but unregistered dataset is read, and the data table says so", {
  skip_if_not_installed("arrow")
  cfg <- job_study(data.frame(ccfid = 1:3, dead = c(1L, 0L, 0L)))
  path <- file.path(hvtiRutilities::study_dir("datasets", cfg$root), "built.csv")

  # Registered and unchanged: the Source row names the dated version, no note.
  out <- read_job_data(cfg, id_col = "ccfid")
  expect_match(out$record$value[out$record$step == "Source"], "built_[0-9]{8}[.]parquet")
  expect_false("Note" %in% out$record$step)

  # Rebuilt, not registered: the job reads the registered rows, the message
  # does not escape into the report, and the table names the call that fixes it.
  utils::write.csv(data.frame(ccfid = 1:4, dead = c(1L, 0L, 0L, 1L)), path, row.names = FALSE)
  expect_no_message(out <- read_job_data(cfg, id_col = "ccfid"))
  expect_identical(nrow(out$data), 3L)
  note <- out$record$value[out$record$step == "Note"]
  expect_length(note, 1L)
  expect_match(note, "update_manifest()", fixed = TRUE)
  expect_match(note, "built_[0-9]{8}[.]parquet")
  expect_match(out$record$value[out$record$step == "Source"], "built_[0-9]{8}[.]parquet")
  expect_identical(out$record$step[nrow(out$record)], "Note")

  # Registered: the next read is the new version, and the note is gone.
  withr::with_dir(cfg$root, suppressMessages(hvtiRutilities::update_manifest()))
  out <- read_job_data(cfg, id_col = "ccfid")
  expect_identical(nrow(out$data), 4L)
  expect_false("Note" %in% out$record$step)
  expect_match(out$record$value[out$record$step == "Source"], "built_[0-9]{8}_r2[.]parquet")
})

test_that("DATASET \"built\" reads the study dataset and records it as \"study\"", {
  cfg <- job_study(d0)
  out <- read_job_data(cfg, id_col = "ccfid", dataset = "built")
  expect_identical(out$data, read_job_data(cfg, id_col = "ccfid", dataset = "study")$data)
  expect_identical(attr(out$record, "selection")$dataset, "study")
  expect_identical(out$provenance$dataset, "study")
  # The report names the dataset as the job does; only the records are canonical.
  expect_match(out$record$value[out$record$step == "Source"], "dataset `built`", fixed = TRUE)
})

test_that("an upstream job's \"study\" agrees with a downstream \"built\", and the reverse", {
  up <- list(dataset = "study", analysis_set = NULL, id = "ccfid", rows = 3L, patients = 3L)
  expect_identical(hvtiRtemplates:::.check_upstream_selection(up, list(dataset = "built"))$dataset, "study")
  # A record written as "built" (hvtiRutilities 1.5.1 with an older template) agrees too.
  up$dataset <- "built"
  expect_identical(hvtiRtemplates:::.check_upstream_selection(up, list(dataset = "study"))$dataset, "study")
  expect_error(hvtiRtemplates:::.check_upstream_selection(up, list(dataset = "other")), "DATASET")
})

test_that("an analysis set may be read with DATASET \"built\"", {
  expect_no_error(hvtiRtemplates:::.check_job_settings("built", "eda", NULL, "ccfid", "ccfid"))
  expect_error(hvtiRtemplates:::.check_job_settings("other", "eda", NULL, "ccfid", "ccfid"),
               "written from the study dataset (\"built\")", fixed = TRUE)
})

# A study with a registered study dataset and an ancillary one beside it.
# Synthetic: identifiers 1 to 4, echo dates are day numbers.
join_study <- function(env = parent.frame(), echo_kind = "ancillary") {
  testthat::skip_if_not_installed("arrow")
  root <- file.path(withr::local_tempdir(.local_envir = env), "study")
  suppressMessages(hvtiRutilities::study_setup(root, "Join", 42L, renv = FALSE))
  dd <- hvtiRutilities::study_dir("datasets", root)
  utils::write.csv(data.frame(ccfid = 1:3, age = c(50, 60, 70), dt_surg = 100), file.path(dd, "built.csv"),
                   row.names = FALSE)
  utils::write.csv(data.frame(ccfid = c(1L, 1L, 2L, 4L), echo_date = c(95, 120, 95, 100), ef = c(50, 55, 45, 40),
                              mrn = c(9100001L, 9100001L, 9100002L, 9100004L)),
                   file.path(dd, "echo.csv"), row.names = FALSE)
  suppressMessages(hvtiRutilities::register_data(root = root, file = "built.csv", key_cols = "ccfid"))
  suppressMessages(hvtiRutilities::register_data(root = root, file = "echo.csv", dataset = "echo", role = "named",
                                                 kind = echo_kind, key_cols = c("ccfid", "echo_date")))
  hvtiRutilities::study_config(root)
}

test_that("a study's labels_overrides.yml labels the cohort and the joined columns, and the record counts them (#726)", {
  cfg <- join_study()
  # Without the file nothing is labeled and the record has no Labels row.
  plain <- read_job_data(cfg, id_col = "ccfid", join = "echo", keep_unjoined = TRUE)
  expect_false("Labels" %in% plain$record$step)
  expect_null(attr(plain$data$ef, "label", exact = TRUE))
  # Keys are matched ignoring case, since the data's names are read in lowercase (#724), and a key
  # the data lacks, as another job's joined column, is passed over without a word.
  writeLines(c("EF: Ejection fraction (%)", "age: Age at operation", "lvedd: Not in this job", "dt_surg: No"),
             file.path(cfg$root, "labels_overrides.yml"))
  expect_no_warning(out <- read_job_data(cfg, id_col = "ccfid", join = "echo", keep_unjoined = TRUE))
  expect_identical(attr(out$data$ef, "label", exact = TRUE), "Ejection fraction (%)")
  expect_identical(attr(out$data$age, "label", exact = TRUE), "Age at operation")
  # YAML's unquoted No is a label as written, not FALSE.
  expect_identical(attr(out$data$dt_surg, "label", exact = TRUE), "No")
  rec <- stats::setNames(out$record$value, out$record$step)
  expect_identical(rec[["Labels"]], "labels_overrides.yml, 3 applied")
  # The labels reach what a template's label check reads.
  lm <- hvtiRutilities::label_map(out$data)
  expect_identical(lm$label[lm$key == "ef"], "Ejection fraction (%)")
  # A label that is not one piece of text is refused, naming the variable, even when this job's data lacks it,
  # so a malformed file fails in every job alike.
  writeLines(c("lvedd:", "  - one", "  - two"), file.path(cfg$root, "labels_overrides.yml"))
  expect_error(read_job_data(cfg, id_col = "ccfid", join = "echo", keep_unjoined = TRUE),
               "labels_overrides.yml must give lvedd one label as text.", fixed = TRUE)
  # Two entries for one column, in different cases, would let the later one win without a word.
  writeLines(c("AGE: Age (years)", "age: Age at operation"), file.path(cfg$root, "labels_overrides.yml"))
  expect_error(read_job_data(cfg, id_col = "ccfid", join = "echo", keep_unjoined = TRUE),
               "labels_overrides.yml names age more than once, in different cases.", fixed = TRUE)
})

test_that("a job joins an ancillary dataset in long form and records the counts", {
  cfg <- join_study()
  # An old-style call, a long join with no keep_unjoined, says itself how many
  # patients it left out, so every report shows it, old study copies included (#613).
  expect_warning(out <- read_job_data(cfg, id_col = "ccfid", join = "echo"),
                 "1 cohort patient has no record in `echo`, and is left out", fixed = TRUE,
                 class = "hvtiRtemplates_unjoined")
  expect_identical(nrow(out$data), 3L)
  expect_setequal(names(out$data), c("ccfid", "echo_date", "ef", "age", "dt_surg"))
  rec <- stats::setNames(out$record$value, out$record$step)
  expect_match(rec[["Joined"]], "dataset `echo` \\(echo_[0-9]{8}[.]parquet\\), 4 rows read")
  expect_identical(rec[["Joined records outside the cohort"]], "1")
  # A long join, read as an old-style call with no keep_unjoined, keeps the
  # patients with records and says how many it left out (#613).
  expect_identical(rec[["Cohort patients with no joined record"]], "1, left out: a long join keeps the patients with records")
  expect_identical(rec[["Rows kept"]], "3 rows on 2 patients")
  expect_identical(out$unjoined, 1L)
  expect_false(attr(out$record, "selection")$keep_unjoined)
  kept <- read_job_data(cfg, id_col = "ccfid", join = "echo", keep_unjoined = TRUE)
  expect_identical(stats::setNames(kept$record$value, kept$record$step)[["Rows kept"]], "4 rows on 3 patients")
  expect_identical(kept$unjoined, 0L)
  expect_error(read_job_data(cfg, id_col = "ccfid", join = "echo", keep_unjoined = NA),
               "keep_unjoined must be NULL, TRUE or FALSE")
  expect_null(read_job_data(cfg, id_col = "ccfid")$unjoined)
  expect_match(rec[["Identifiers dropped"]], "`mrn`")
  expect_false("Note" %in% out$record$step)
  # The provenance names both datasets' versions.
  expect_identical(out$provenance$dataset, "study")
  expect_identical(out$provenance_join$dataset, "echo")
  expect_match(out$provenance_join$path, "echo_[0-9]{8}[.]parquet$")
  sel <- attr(out$record, "selection")
  expect_identical(sel$key, c("ccfid", "echo_date"))
  expect_identical(sel$join, "echo")
  expect_identical(sel$join_key, c("ccfid", "echo_date"))
  expect_null(sel$reduce)
  # No identifier value reaches the record.
  expect_false(any(grepl("91000", out$record$value)))
})

test_that("a read on ccfidu counts operations in its warning and its errors", {
  skip_if_not_installed("arrow")
  root <- file.path(withr::local_tempdir(), "study")
  suppressMessages(hvtiRutilities::study_setup(root, "Join", 42L, renv = FALSE))
  dd <- hvtiRutilities::study_dir("datasets", root)
  utils::write.csv(data.frame(ccfidu = 1:4, age = 50:53), file.path(dd, "built.csv"), row.names = FALSE)
  utils::write.csv(data.frame(ccfidu = c(1L, 1L, 2L), rec = 1:3, day = c(5, 5, 6), ef = 50:52), file.path(dd, "echo.csv"),
                   row.names = FALSE)
  suppressMessages(hvtiRutilities::register_data(root = root, file = "built.csv", key_cols = "ccfidu"))
  suppressMessages(hvtiRutilities::register_data(root = root, file = "echo.csv", dataset = "echo", role = "named",
                                                 kind = "ancillary", key_cols = c("ccfidu", "rec")))
  cfg <- hvtiRutilities::study_config(root)
  read <- function(...) read_job_data(cfg, id_col = "ccfidu", ...)
  expect_warning(read(join = "echo"), "2 cohort operations have no record in `echo`", fixed = TRUE)
  expect_error(read(join = "echo", reduce = list(rule = "first", by = "day")), "1 operation has more than one record")
  expect_error(read(dataset = "echo", one_row_per_patient = TRUE),
               "1 operation has more than one row in the data read (3 rows on 2 operations)", fixed = TRUE)
  before <- data.frame(ccfidu = c(1, 1, 2, 2))
  expect_error(hvtiRtemplates:::.check_whole_patients(before, before[c(1, 3), , drop = FALSE], "ccfidu"),
               "2 operations kept by WHERE")
})

test_that("a job reduces to one row per patient", {
  cfg <- join_study()
  out <- read_job_data(cfg, id_col = "ccfid", join = "echo", join_cols = "age",
                       reduce = list(rule = "nearest", by = "echo_date", to = "dt_surg"))
  expect_identical(nrow(out$data), 3L)
  expect_equal(out$data$ef, c(50, 45, NA))
  expect_setequal(names(out$data), c("ccfid", "age", "echo_date", "ef"))
  rec <- stats::setNames(out$record$value, out$record$step)
  expect_identical(rec[["Reduced to one row per patient"]], "nearest by echo_date to dt_surg")
  expect_identical(rec[["Cohort patients with no joined record"]], "1")
  expect_identical(attr(out$record, "selection")$key, "ccfid")
})

test_that("a job without a join reads exactly as before", {
  cfg <- join_study()
  out <- read_job_data(cfg, id_col = "ccfid")
  expect_null(out$provenance_join)
  expect_false(any(grepl("^Joined|Reduced", out$record$step)))
  expect_null(attr(out$record, "selection")$join)
  expect_identical(attr(out$record, "selection")$key, "ccfid")
  # Nor does its selection carry empty join fields, so it is identical to one saved before the join existed.
  expect_identical(names(attr(out$record, "selection")),
                   c("dataset", "analysis_set", "where", "where_shown", "id", "key", "rows", "patients", "key_hash"))
  again <- hvtiRtemplates:::.read_upstream_job_data(cfg, list(selection = attr(out$record, "selection")), list())
  expect_identical(attr(again$job_data$record, "selection"), attr(out$record, "selection"))
})

test_that("WHERE applies to the joined rows, and refuses the joined dataset's identifier values", without_unjoined_warning({
  cfg <- join_study()
  out <- read_job_data(cfg, id_col = "ccfid", join = "echo", where = quote(ef >= 50))
  expect_identical(nrow(out$data), 2L)
  expect_identical(attr(out$record, "selection")$where, "ef >= 50")
  # A value of the joined dataset's MRN, though it is dropped and the patient is outside the cohort.
  err <- tryCatch(read_job_data(cfg, id_col = "ccfid", join = "echo", where = quote(ef != 9100004)), error = conditionMessage)
  expect_match(err, "identifier")
  expect_no_match(err, "9100004")
}))

test_that("WHERE refuses the joined dataset's SSN by name and by value", without_unjoined_warning({
  testthat::skip_if_not_installed("arrow")
  root <- file.path(withr::local_tempdir(), "study")
  suppressMessages(hvtiRutilities::study_setup(root, "Join", 42L, renv = FALSE))
  dd <- hvtiRutilities::study_dir("datasets", root)
  utils::write.csv(data.frame(ccfid = 1:3, age = c(50, 60, 70)), file.path(dd, "built.csv"), row.names = FALSE)
  utils::write.csv(data.frame(ccfid = c(1L, 2L, 4L), echo_date = c(95, 95, 100), ef = c(50, 45, 40),
                              ssn_base = c(100000001, 100000002, 0)), file.path(dd, "echo.csv"), row.names = FALSE)
  suppressMessages(hvtiRutilities::register_data(root = root, file = "built.csv", key_cols = "ccfid"))
  suppressMessages(hvtiRutilities::register_data(root = root, file = "echo.csv", dataset = "echo", role = "named",
                                                 kind = "ancillary", key_cols = c("ccfid", "echo_date")))
  cfg <- hvtiRutilities::study_config(root)
  expect_false("ssn_base" %in% names(read_job_data(cfg, id_col = "ccfid", join = "echo")$data))
  for (where in list(quote(ssn_base == 100000002), quote(ef != 100000002))) {
    err <- refusal(read_job_data(cfg, id_col = "ccfid", join = "echo", where = where))
    info <- paste(deparse(where), collapse = " ")
    expect_match(err, "identifier", info = info)
    expect_false(grepl("100000002", err, fixed = TRUE), info = info)
    expect_false(grepl("not found", err, fixed = TRUE), info = info)
  }
}))

test_that("an unregistered key with no JOIN_KEY stops with both fixes", without_unjoined_warning({
  cfg <- join_study()
  y <- yaml::read_yaml(cfg$file)
  y$additional_datasets$echo$key <- NULL
  y$additional_datasets$echo$kind <- NULL
  yaml::write_yaml(y, cfg$file)
  cfg <- hvtiRutilities::study_config(cfg$root)
  err <- tryCatch(read_job_data(cfg, id_col = "ccfid", join = "echo"), error = conditionMessage)
  expect_match(err, "no registered key", fixed = TRUE)
  expect_match(err, "JOIN_KEY", fixed = TRUE)
  expect_match(err, "register_data", fixed = TRUE)
  out <- read_job_data(cfg, id_col = "ccfid", join = "echo", join_key_cols = c("ccfid", "echo_date"))
  expect_identical(nrow(out$data), 3L)
  expect_false("Note" %in% out$record$step)
}))

test_that("a joined dataset's key errors say when it was rebuilt since registration", {
  testthat::skip_if_not_installed("arrow")
  root <- file.path(withr::local_tempdir(), "study")
  suppressMessages(hvtiRutilities::study_setup(root, "Join", 42L, renv = FALSE))
  dd <- hvtiRutilities::study_dir("datasets", root)
  utils::write.csv(data.frame(ccfid = 1:3, age = c(50, 60, 70)), file.path(dd, "built.csv"), row.names = FALSE)
  echo <- data.frame(ccfid = c(1L, 1L, 2L), echo_date = c("2020-01-01", "2021-01-01", "2020-06-01"))
  utils::write.csv(echo, file.path(dd, "echo.csv"), row.names = FALSE)
  suppressMessages(hvtiRutilities::register_data(root = root, file = "built.csv", key_cols = "ccfid"))
  suppressMessages(hvtiRutilities::register_data(root = root, file = "echo.csv", dataset = "echo", role = "named",
                                                 kind = "ancillary", key_cols = c("ccfid", "echo_date")))
  # Rebuilt with a visit column, not registered: the job reads the version without it.
  echo$visit <- 1:3
  utils::write.csv(echo, file.path(dd, "echo.csv"), row.names = FALSE)
  cfg <- hvtiRutilities::study_config(root)
  err <- tryCatch(read_job_data(cfg, id_col = "ccfid", join = "echo", join_key_cols = c("ccfid", "visit")), error = conditionMessage)
  expect_match(err, "names a column it does not have: visit", fixed = TRUE)
  expect_match(err, "has changed since it was registered", fixed = TRUE)
  err <- tryCatch(read_job_data(cfg, id_col = "ccfid", join = "echo", join_key_cols = "ccfid"), error = conditionMessage)
  expect_match(err, "repeat on its key", fixed = TRUE)
  expect_match(err, "has changed since it was registered", fixed = TRUE)
})

test_that("a job KEY naming a joined column is kept though its values look like SSNs", {
  testthat::skip_if_not_installed("arrow")
  root <- file.path(withr::local_tempdir(), "study")
  suppressMessages(hvtiRutilities::study_setup(root, "Join", 42L, renv = FALSE))
  dd <- hvtiRutilities::study_dir("datasets", root)
  utils::write.csv(data.frame(ccfid = 1:3, age = c(50, 60, 70)), file.path(dd, "built.csv"), row.names = FALSE)
  # Twelve nine-digit record keys: enough distinct values for the SSN value rule.
  utils::write.csv(data.frame(ccfid = rep(1:3, 4), visit = rep(1:4, each = 3), record_key = 123456700L + 1:12,
                              ef = 40 + 1:12), file.path(dd, "echo.csv"), row.names = FALSE)
  suppressMessages(hvtiRutilities::register_data(root = root, file = "built.csv", key_cols = "ccfid"))
  suppressMessages(hvtiRutilities::register_data(root = root, file = "echo.csv", dataset = "echo", role = "named",
                                                 kind = "ancillary", key_cols = c("ccfid", "visit")))
  cfg <- hvtiRutilities::study_config(root)
  out <- read_job_data(cfg, id_col = "ccfid", join = "echo", key_cols = c("ccfid", "record_key"))
  expect_true("record_key" %in% names(out$data))
  expect_identical(attr(out$record, "selection")$key, c("ccfid", "record_key"))
  # Not named in KEY, the same column is dropped by its values.
  expect_false("record_key" %in% names(read_job_data(cfg, id_col = "ccfid", join = "echo")$data))
})

test_that("a JOIN_KEY that differs from the registered key is used and noted", without_unjoined_warning({
  cfg <- join_study()
  out <- read_job_data(cfg, id_col = "ccfid", join = "echo", join_key_cols = c("ccfid", "echo_date", "ef"))
  expect_identical(attr(out$record, "selection")$key, c("ccfid", "echo_date", "ef"))
  expect_match(out$record$value[out$record$step == "Note"], "JOIN_KEY .* differs from `echo`'s registered key")
  expect_error(read_job_data(cfg, id_col = "ccfid", join = "echo", join_key_cols = "ccfid"), "1 row of `echo` repeat on its key")
  expect_error(read_job_data(cfg, id_col = "ccfid", join = "echo", join_key_cols = c("ccfid", "nope")),
               "names a column it does not have: nope")
}))

test_that("a job key that differs from the registered key is noted", {
  cfg <- join_study()
  out <- read_job_data(cfg, id_col = "ccfid", key_cols = c("ccfid", "age"))
  expect_match(out$record$value[out$record$step == "Note"], "differs from the registered key")
  expect_false("Note" %in% read_job_data(cfg, id_col = "ccfid", key_cols = "CCFID")$record$step)
})

test_that("JOIN refuses a dataset that is not ancillary, and the dataset already read", {
  cfg <- join_study(echo_kind = "subset")
  expect_error(read_job_data(cfg, id_col = "ccfid", join = "echo"), "registered as a subset dataset.*ancillary")
  expect_error(read_job_data(cfg, id_col = "ccfid", join = "built"), "already reads")
  expect_error(read_job_data(cfg, id_col = "ccfid", dataset = "echo", join = "study"), "registered as a built dataset")
})

test_that("JOIN needs the cohort's identifier, by name, in the joined dataset", {
  cfg <- join_study()
  dd <- hvtiRutilities::study_dir("datasets", cfg$root)
  utils::write.csv(data.frame(pid = 1:2, v = 1:2), file.path(dd, "labs.csv"), row.names = FALSE)
  suppressMessages(hvtiRutilities::register_data(root = cfg$root, file = "labs.csv", dataset = "labs", role = "named",
                                                 kind = "ancillary", key_cols = "pid"))
  cfg <- hvtiRutilities::study_config(cfg$root)
  expect_error(read_job_data(cfg, id_col = "ccfid", join = "labs"), "has no `ccfid` column")
})

test_that("a KEY column neither the cohort nor the joined dataset has stops", {
  cfg <- join_study()
  expect_error(read_job_data(cfg, id_col = "ccfid", key_cols = "nope", join = "echo"), "KEY names a column")
})

test_that("join settings are checked before any data is read", {
  cfg <- join_study()
  expect_error(read_job_data(cfg, id_col = "ccfid", dataset = "absent", join = c("a", "b")), "JOIN must be NULL")
  expect_error(read_job_data(cfg, id_col = "ccfid", dataset = "absent", reduce = list(rule = "first", by = "d")),
               "apply only with JOIN")
  expect_error(read_job_data(cfg, id_col = "ccfid", dataset = "absent", join = "echo", reduce = "first"), "REDUCE must be NULL")
  expect_error(read_job_data(cfg, id_col = "ccfid", dataset = "absent", join = "echo", join_cols = 1), "JOIN_VARS must be NULL")
  expect_error(read_job_data(cfg, id_col = "ccfid", dataset = "absent", join = "echo", join_key_cols = ""), "JOIN_KEY must be NULL")
  expect_error(read_job_data(cfg, id_col = "ccfid", dataset = "absent", key_cols = character()), "KEY must be NULL or name")
})

test_that("a job that models one row per patient refuses a long join, before any data is read", {
  cfg <- join_study()
  # Neither dataset may be read before the refusal.
  testthat::local_mocked_bindings(
    .read_job_source = function(...) stop("data was read"),
    .read_registered = function(...) stop("data was read"),
    .package = "hvtiRtemplates"
  )
  err <- tryCatch(read_job_data(cfg, id_col = "ccfid", join = "echo", one_row_per_patient = TRUE), error = conditionMessage)
  expect_match(err, "JOIN names `echo`, keyed on ccfid, echo_date,", fixed = TRUE)
  expect_match(err, "one row per patient")
  expect_match(err, "A join keyed on ccfid alone needs no REDUCE.", fixed = TRUE)
  expect_match(err, "count every joined record as a patient")
  expect_match(err, "REDUCE <- list(rule = \"last\", by = \"<date>\")", fixed = TRUE)
  expect_match(err, "a template that takes repeated records")
  # It names the templates that take a long join, read from the templates themselves.
  expect_match(err, "such as dc-eda, dc-general, dc-tables, dc-trends, mm, nb-boostmtree_fit, nm or rhf-fit.", fixed = TRUE)
  expect_no_match(err, "gfup|dc-\\*|dp-\\*")
  expect_no_match(err, "data was read")
  expect_error(read_job_data(cfg, id_col = "ccfid", join = "echo", one_row_per_patient = NA),
               "one_row_per_patient must be TRUE or FALSE")
  expect_error(read_job_data(cfg, id_col = "ccfid", join = "echo", one_row_per_patient = "yes"), "one_row_per_patient must be")
})

test_that("WHERE may name a joined column that shares its name with a cohort column JOIN_VARS leaves out", without_unjoined_warning({
  skip_if_not_installed("arrow")
  root <- file.path(withr::local_tempdir(), "study")
  suppressMessages(hvtiRutilities::study_setup(root, "Shared name", 42L, renv = FALSE))
  dd <- hvtiRutilities::study_dir("datasets", root)
  # The cohort's ef is a baseline value; the echoes' ef is per record.
  utils::write.csv(data.frame(ccfid = 1:3, age = c(50, 60, 70), ef = c(1, 1, 1)), file.path(dd, "built.csv"),
                   row.names = FALSE)
  utils::write.csv(data.frame(ccfid = c(1L, 1L, 2L), echo_date = c(95, 120, 95), ef = c(50, 55, 45)),
                   file.path(dd, "echo.csv"), row.names = FALSE)
  suppressMessages(hvtiRutilities::register_data(root = root, file = "built.csv", key_cols = "ccfid"))
  suppressMessages(hvtiRutilities::register_data(root = root, file = "echo.csv", dataset = "echo", role = "named",
                                                 kind = "ancillary", key_cols = c("ccfid", "echo_date")))
  cfg <- hvtiRutilities::study_config(root)
  for (reduce in list(NULL, list(rule = "last", by = "echo_date"))) {
    out <- read_job_data(cfg, id_col = "ccfid", join = "echo", join_cols = "age", reduce = reduce, where = quote(ef >= 50))
    expect_true(all(out$data$ef >= 50, na.rm = TRUE))
  }
  # So may KEY: the cohort's ef is not carried, so KEY's ef is the joined one.
  out <- read_job_data(cfg, id_col = "ccfid", key_cols = c("ccfid", "ef"), join = "echo", join_cols = "age")
  expect_identical(attr(out$record, "selection")$key, c("ccfid", "ef"))
}))

test_that("the same join written two ways records the same selection", {
  cfg <- join_study()
  one <- read_job_data(cfg, id_col = "ccfid", join = "echo", join_cols = "age", reduce = list(rule = "first", by = "echo_date"))
  two <- read_job_data(cfg, id_col = "ccfid", join = "echo", join_cols = "AGE", reduce = list(by = "ECHO_DATE", rule = "first"))
  expect_identical(attr(one$record, "selection"), attr(two$record, "selection"))
  sel <- attr(one$record, "selection")
  expect_identical(sel$reduce, list(by = "echo_date", rule = "first"))
  expect_identical(sel$join_vars, "age")
  # A downstream setting written either way agrees with it.
  expect_no_error(hvtiRtemplates:::.check_upstream_selection(sel, list(reduce = list(rule = "first", by = "ECHO_DATE"))))
  # hp compares ac's and hz's selections whole, and its message names every setting that makes one.
  template_root <- system.file("templates", package = "hvtiRtemplates")
  if (!nzchar(template_root)) template_root <- testthat::test_path("..", "..", "inst", "templates")
  hp <- readLines(file.path(template_root, "40_graphs", "hp.qmd"), warn = FALSE)
  expect_true(any(grepl("JOIN, JOIN_VARS, REDUCE and JOIN_KEY", hp, fixed = TRUE)))
})

test_that("a job that models one row per patient refuses a long DATASET as it does a long join", {
  cfg <- join_study()
  # echo, read whole, is keyed on (ccfid, echo_date): patient 1 has two rows.
  err <- tryCatch(read_job_data(cfg, id_col = "ccfid", dataset = "echo", one_row_per_patient = TRUE), error = conditionMessage)
  expect_match(err, "This job models one row per patient", fixed = TRUE)
  expect_match(err, "1 patient has more than one row", fixed = TRUE)
  expect_match(err, "REDUCE", fixed = TRUE)
  expect_no_match(err, "9100001")
  expect_identical(nrow(read_job_data(cfg, id_col = "ccfid", dataset = "echo")$data), 4L)
  expect_identical(nrow(read_job_data(cfg, id_col = "ccfid", dataset = "echo", one_row_per_patient = TRUE,
                                      where = quote(echo_date < 100))$data),
                   2L)
})

test_that("a job that models one row per patient accepts a reduced join, and the default a long one", without_unjoined_warning({
  cfg <- join_study()
  out <- read_job_data(cfg, id_col = "ccfid", join = "echo", reduce = list(rule = "last", by = "echo_date"),
                       one_row_per_patient = TRUE)
  expect_identical(nrow(out$data), 3L)
  expect_identical(attr(out$record, "selection")$key, "ccfid")
  expect_identical(nrow(read_job_data(cfg, id_col = "ccfid", join = "echo")$data), 3L)
  # Without a join the setting changes nothing.
  expect_identical(read_job_data(cfg, id_col = "ccfid", one_row_per_patient = TRUE)$data, read_job_data(cfg, id_col = "ccfid")$data)
}))

test_that("a downstream job rebuilds a joined cohort, and its join settings must agree", without_unjoined_warning({
  cfg <- join_study()
  for (reduce in list(NULL, list(rule = "first", by = "echo_date"))) {
    up <- read_job_data(cfg, id_col = "ccfid", join = "echo", reduce = reduce)
    lineage <- list(selection = attr(up$record, "selection"))
    out <- hvtiRtemplates:::.read_upstream_job_data(cfg, lineage, list(key = NULL))
    expect_identical(out$job_data$data, up$data)
    expect_identical(attr(out$job_data$record, "selection")$key_hash, lineage$selection$key_hash)
  }
  sel <- lineage$selection
  expect_error(hvtiRtemplates:::.check_upstream_selection(sel, list(join = "labs")), "JOIN here")
  expect_error(hvtiRtemplates:::.check_upstream_selection(sel, list(reduce = list(rule = "last", by = "echo_date"))),
               "REDUCE here \\(last by echo_date\\) differs.*first by echo_date")
  same <- hvtiRtemplates:::.check_upstream_selection(sel, list(reduce = list(by = "echo_date", rule = "first")))
  expect_identical(same$reduce, sel$reduce)
  # A selection without the join fields read no join, so a join here cannot rebuild it.
  expect_error(hvtiRtemplates:::.check_upstream_selection(list(id = "ccfid"), list(reduce = list(rule = "first", by = "d"))),
               "REDUCE here \\(first by d\\) differs from the upstream job's \\(none\\)")
  plain <- attr(read_job_data(cfg, id_col = "ccfid")$record, "selection")
  expect_error(hvtiRtemplates:::.read_upstream_job_data(cfg, list(selection = plain), list(join = "echo")),
               "JOIN here \\(echo\\) differs from the upstream job's \\(none\\)")
  # Left NULL, as downstream templates leave them, they agree.
  expect_no_error(hvtiRtemplates:::.check_upstream_selection(plain, list(join = NULL, reduce = NULL)))
}))

test_that("a stale analysis set read in a draft is a note in the data table", {
  skip_if_not_installed("hvtiRdatabuild", "0.3.0")
  cfg <- job_study(d0)
  path <- file.path(hvtiRutilities::study_dir("datasets", cfg$root), "eda.parquet")
  writeLines("stand-in", path)
  testthat::local_mocked_bindings(
    read_analysis_set = function(name, cfg) {
      message(structure(class = c("hvtiRutilities_stale_analysis_set", "hvtiRutilities_out_of_date", "message",
                                  "condition"),
                        list(message = "analysis set `eda`: stale. This draft used the older cut.\n", call = NULL)))
      d0[d0$age >= 18 & !is.na(d0$age), c("ccfid", "age")]
    },
    .package = "hvtiRdatabuild"
  )
  expect_no_message(out <- read_job_data(cfg, id_col = "ccfid", analysis_set = "eda"))
  expect_identical(out$record$value[out$record$step == "Note"], "analysis set `eda`: stale. This draft used the older cut.")
})

test_that("a JOIN naming an unregistered dataset says so before anything is read", {
  cfg <- join_study()
  err <- tryCatch(read_job_data(cfg, id_col = "ccfid", dataset = "absent", join = "echos"), error = conditionMessage)
  expect_match(err, "`echos`, which is not registered in _study.yml (registered: echo)", fixed = TRUE)
  # Registration problems stop before the cohort is read: "absent" is never reached.
  expect_error(read_job_data(join_study(echo_kind = "subset"), id_col = "ccfid", dataset = "absent", join = "echo"), "subset dataset")
  expect_error(read_job_data(cfg, id_col = "ccfid", dataset = "absent", join = "echo", reduce = list(rule = "fist", by = "d")),
               "REDUCE needs rule")
  expect_error(read_job_data(cfg, id_col = "ccfid", dataset = "absent", join = "echo", reduce = list(rule = "nearest", by = "d")),
               "needs to = one column name")
})

test_that("WHERE may not name a cohort column JOIN_VARS leaves out", without_unjoined_warning({
  cfg <- join_study()
  age <- 0
  expect_error(read_job_data(cfg, id_col = "ccfid", join = "echo", join_cols = "dt_surg", where = quote(age >= 55)),
               "WHERE names age, a cohort column JOIN_VARS leaves out")
  out <- read_job_data(cfg, id_col = "ccfid", join = "echo", join_cols = c("dt_surg", "age"), where = quote(age >= 55))
  expect_identical(nrow(out$data), 1L)
}))

test_that("the data table shows the join before the WHERE that runs on its rows", without_unjoined_warning({
  cfg <- join_study()
  out <- read_job_data(cfg, id_col = "ccfid", join = "echo", where = quote(ef >= 50))
  steps <- out$record$step
  expect_lt(match("Joined", steps), match("`ef >= 50`", steps))
  expect_lt(match("`ef >= 50`", steps), match("Rows kept", steps))
}))

test_that("a downstream job rebuilds a joined cohort with the cohort key the upstream job used", without_unjoined_warning({
  cfg <- join_study()
  up <- read_job_data(cfg, id_col = "ccfid", key_cols = c("ccfid", "age"), join = "echo")
  sel <- attr(up$record, "selection")
  expect_identical(sel$cohort_key, c("ccfid", "age"))
  out <- hvtiRtemplates:::.read_upstream_job_data(cfg, list(selection = sel), list())
  expect_match(out$job_data$record$value[out$job_data$record$step == "Note"], "differs from the registered key")
  expect_null(attr(read_job_data(cfg, id_col = "ccfid")$record, "selection")$cohort_key)
}))

test_that("one handler turns an out-of-date message into a note, for a dataset and an analysis set alike", {
  stale <- function(text) {
    message(structure(class = c("hvtiRutilities_out_of_date", "message", "condition"),
                      list(message = paste0(text, "\n"), call = NULL)))
  }
  expect_no_message(read <- hvtiRtemplates:::.with_out_of_date_notes({
    stale("first")
    stale("first")
    stale("second")
    list(value = 1)
  }))
  expect_identical(read$value, 1)
  expect_identical(read$notes, c("first", "second"))
  # Any other message passes through.
  expect_message(hvtiRtemplates:::.with_out_of_date_notes(list(value = message("other"))), "other")
})

test_that("key = NULL, the default, reads the registered key, and the ID when none is registered", {
  expect_identical(attr(read_job_data(job_study(d0), id_col = "ccfid")$record, "selection")$key, "ccfid")
  root <- withr::local_tempdir()
  suppressMessages(hvtiRutilities::study_setup(root, "Registered key", 1L, adopt = TRUE, cleanup = FALSE, renv = FALSE))
  utils::write.csv(d0, file.path(hvtiRutilities::study_dir("datasets", root), "built.csv"), row.names = FALSE)
  suppressMessages(hvtiRutilities::register_data(root = root, file = "built.csv", key_cols = c("ccfid", "age")))
  out <- read_job_data(hvtiRutilities::study_config(start = root), id_col = "ccfid")
  expect_identical(attr(out$record, "selection")$key, c("ccfid", "age"))
  expect_false("Note" %in% out$record$step)
})

test_that("a KEY of the ID is compared with the registered key as the ID resolved, after an MRN fallback", {
  root <- withr::local_tempdir()
  suppressMessages(hvtiRutilities::study_setup(root, "Fallback", 1L, adopt = TRUE, cleanup = FALSE, renv = FALSE))
  utils::write.csv(d0[-1], file.path(hvtiRutilities::study_dir("datasets", root), "built.csv"), row.names = FALSE)
  suppressMessages(hvtiRutilities::register_data(root = root, file = "built.csv", key_cols = "mrn"))
  cfg <- hvtiRutilities::study_config(start = root)
  # KEY <- ID, with ID the default "ccfid", which falls back to the MRN the dataset is registered on.
  out <- read_job_data(cfg, id_col = "ccfid", key_cols = "ccfid")
  expect_identical(attr(out$record, "selection")$key, "mrn")
  expect_false("Note" %in% out$record$step)
  # A KEY that does differ is still noted.
  expect_match(read_job_data(cfg, id_col = "ccfid", key_cols = c("ccfid", "age"))$record$value, "differs from the registered key",
               all = FALSE)
})

test_that("with REDUCE, WHERE on joined columns filters the records before one is chosen", {
  cfg <- join_study()
  last <- list(rule = "last", by = "echo_date")
  # Patient 1's last echo has ef 55; the last with ef < 55 is the earlier one.
  out <- read_job_data(cfg, id_col = "ccfid", join = "echo", reduce = last, where = quote(ef < 55))
  expect_equal(out$data$ef, c(50, 45, NA))
  expect_equal(out$data$echo_date, c(95, 95, NA))
  rec <- stats::setNames(out$record$value, out$record$step)
  expect_identical(rec[["`ef < 55`"]], "removed 1")
  expect_identical(rec[["Cohort patients with no joined record"]], "1")
  # A patient whose every record is filtered out keeps a row, and is counted as having none.
  none <- read_job_data(cfg, id_col = "ccfid", join = "echo", reduce = last, where = quote(ef < 50))
  expect_equal(none$data$ef, c(NA, 45, NA))
  expect_identical(none$record$value[none$record$step == "Cohort patients with no joined record"], "2")
  # A condition on cohort columns filters patients, after the reduction, as before.
  both <- read_job_data(cfg, id_col = "ccfid", join = "echo", reduce = last, where = rlang::exprs(age >= 60, ef < 55))
  expect_identical(both$data$ccfid, 2:3)
  expect_equal(both$data$ef, c(45, NA))
  steps <- both$record$step
  order <- match(c("Joined", "`ef < 55`", "Cohort patients with no joined record", "Reduced to one row per patient",
                   "`age >= 60`", "Rows kept"), steps)
  expect_false(anyNA(order))
  expect_false(is.unsorted(order))
  sel <- attr(both$record, "selection")
  # Recorded as written, so a downstream WHERE in the same order agrees.
  expect_identical(sel$where, c("age >= 60", "ef < 55"))
  again <- hvtiRtemplates:::.read_upstream_job_data(cfg, list(selection = sel),
                                                    list(where = rlang::exprs(age >= 60, ef < 55)))
  expect_identical(again$job_data$data, both$data)
  # The joined dataset's identifier values are still refused.
  err <- tryCatch(read_job_data(cfg, id_col = "ccfid", join = "echo", reduce = last, where = quote(ef != 9100004)),
                  error = conditionMessage)
  expect_match(err, "identifier")
  expect_no_match(err, "9100004")
  # And a cohort column JOIN_VARS leaves out.
  expect_error(read_job_data(cfg, id_col = "ccfid", join = "echo", reduce = last, join_cols = "dt_surg", where = quote(ef < age)),
               "a cohort column JOIN_VARS leaves out")
})

test_that("a downstream job stops when REDUCE chose a different record for a patient", {
  cfg <- join_study()
  first <- attr(read_job_data(cfg, id_col = "ccfid", join = "echo", reduce = list(rule = "first", by = "echo_date"))$record,
                "selection")
  last <- attr(read_job_data(cfg, id_col = "ccfid", join = "echo", reduce = list(rule = "last", by = "echo_date"))$record, "selection")
  # The same patients and counts; patient 1's chosen echo differs.
  expect_identical(c(first$rows, first$patients), c(last$rows, last$patients))
  expect_false(identical(first$key_hash, last$key_hash))
  # As a rebuild sees it when the joined data changed under an upstream job.
  first$reduce <- last$reduce
  expect_error(hvtiRtemplates:::.read_upstream_job_data(cfg, list(selection = first), list()),
               "differ from the upstream job's")
})

test_that("a long join's count of patients left out shows in a knitted report, as a template's chunk renders it", {
  skip_on_cran()
  skip_if_not_installed("knitr")
  # A fresh R process, as a render is, with knitr's own chunk defaults and the
  # installed package, so nothing this test process set can hide or show it.
  skip_if_stale_install()
  cfg <- join_study()
  dir <- withr::local_tempdir()
  writeLines(c("```{r}", paste0("job_data <- hvtiRtemplates::read_job_data(hvtiRutilities::study_config(start = ",
                                deparse(cfg$root), "), id_col = \"ccfid\", join = \"echo\")"), "```"),
             file.path(dir, "x.Rmd"))
  # R_LIBS is set in this process for the child to inherit: on Windows system2()'s env argument reaches only
  # commands that read NAME=value from their command line, and Rscript does not.
  err <- file.path(dir, "stderr.txt")
  status <- withr::with_envvar(c(R_LIBS = paste(.libPaths(), collapse = .Platform$path.sep)),
                               withr::with_dir(dir, system2(file.path(R.home("bin"), "Rscript"),
                                                            c("-e", shQuote("knitr::knit('x.Rmd', 'x.md', quiet = TRUE)")),
                                                            stdout = FALSE, stderr = err)))
  expect_identical(status, 0L, info = paste(readLines(err, warn = FALSE), collapse = "\n"))
  out <- readLines(file.path(dir, "x.md"))
  # knitr wraps a long warning across "## " lines, so they are joined first.
  shown <- gsub("\\s+", " ", gsub("(^|\n)## ", " ", paste(out, collapse = "\n")))
  expect_match(shown, "Warning: 1 cohort patient has no record in `echo`, and is left out: a long join reads the joined records",
               fixed = TRUE)
})

test_that("a wide join, keyed on the ID alone, keeps every cohort patient (#613)", {
  cfg <- join_study()
  dd <- hvtiRutilities::study_dir("datasets", cfg$root)
  utils::write.csv(data.frame(ccfid = c(1L, 2L, 4L), age_echo = c(51, 61, 41)), file.path(dd, "age_echo.csv"),
                   row.names = FALSE)
  suppressMessages(hvtiRutilities::register_data(root = cfg$root, file = "age_echo.csv", dataset = "age_echo",
                                                 role = "named", kind = "ancillary", key_cols = "ccfid"))
  cfg <- hvtiRutilities::study_config(cfg$root)
  out <- read_job_data(cfg, id_col = "ccfid", join = "age_echo")
  rec <- stats::setNames(out$record$value, out$record$step)
  expect_identical(sort(out$data$ccfid), 1:3)
  expect_true(is.na(out$data$age_echo[out$data$ccfid == 3L]))
  expect_identical(rec[["Cohort patients with no joined record"]], "1")
  expect_identical(rec[["Rows kept"]], "3 rows on 3 patients")
  expect_identical(out$unjoined, 0L)
  # It adds columns and keeps one row per patient, so a job that models one row per patient takes it.
  fit <- read_job_data(cfg, id_col = "ccfid", join = "age_echo", one_row_per_patient = TRUE)
  expect_identical(fit$data, out$data)
  # Keyed on the ID however its case is written.
  expect_identical(read_job_data(cfg, id_col = "ccfid", join = "age_echo", join_key_cols = "CCFID",
                                 one_row_per_patient = TRUE)$data, out$data)
})

test_that("a downstream job rebuilds a long join as its upstream job read it", without_unjoined_warning({
  cfg <- join_study()
  for (keep in list(NULL, TRUE, FALSE)) {
    up <- attr(read_job_data(cfg, id_col = "ccfid", join = "echo", keep_unjoined = keep)$record, "selection")
    again <- hvtiRtemplates:::.read_upstream_job_data(cfg, list(selection = up), list())
    expect_identical(nrow(again$job_data$data), if (isTRUE(keep)) 4L else 3L)
  }
  # A selection saved before the field existed was an inner join, and rebuilds as one.
  old <- attr(read_job_data(cfg, id_col = "ccfid", join = "echo", keep_unjoined = TRUE)$record, "selection")
  old$keep_unjoined <- NULL
  old$rows <- 3L
  old$patients <- 2L
  old$key_hash <- NULL
  expect_identical(nrow(hvtiRtemplates:::.read_upstream_job_data(cfg, list(selection = old), list())$job_data$data), 3L)
  red <- attr(read_job_data(cfg, id_col = "ccfid", join = "echo", reduce = list(rule = "first", by = "echo_date"))$record,
              "selection")
  expect_null(red$keep_unjoined)
}))

test_that("a KEY naming a joined column is checked on the joined rows, so a visit time may live only there", without_unjoined_warning({
  cfg <- join_study()
  # echo_date is in the joined dataset and not the cohort, as a visit time is
  # for a repeated-measures job such as nb-boostmtree_fit.
  out <- read_job_data(cfg, id_col = "ccfid", key_cols = c("ccfid", "echo_date"), join = "echo")
  expect_identical(nrow(out$data), 3L)
  sel <- attr(out$record, "selection")
  expect_identical(sel$key, c("ccfid", "echo_date"))
  expect_identical(sel$cohort_key, c("ccfid", "echo_date"))
  # Matched ignoring case, as any KEY is.
  expect_identical(attr(read_job_data(cfg, id_col = "ccfid", key_cols = c("ccfid", "ECHO_DATE"), join = "echo")$record,
                        "selection")$key,
                   c("ccfid", "echo_date"))
  # A downstream job rebuilds it.
  again <- hvtiRtemplates:::.read_upstream_job_data(cfg, list(selection = sel), list())
  expect_identical(again$job_data$data, out$data)
  # A KEY that is not unique on the joined rows stops there: two records share echo_date 95.
  expect_error(read_job_data(cfg, id_col = "ccfid", key_cols = c("dt_surg", "echo_date"), join = "echo"), "values? of KEY repeat")
  expect_error(read_job_data(cfg, id_col = "ccfid", key_cols = c("ccfid", "nope"), join = "echo"),
               "KEY names a column this dataset does not have")
}))

# A study whose built dataset is `data`, registered on `key`.
stacked_study <- function(data, key, env = parent.frame()) {
  testthat::skip_if_not_installed("arrow")
  root <- file.path(withr::local_tempdir(.local_envir = env), "study")
  suppressMessages(hvtiRutilities::study_setup(root, "Stacked", 42L, renv = FALSE))
  utils::write.csv(data, file.path(hvtiRutilities::study_dir("datasets", root), "built.csv"), row.names = FALSE)
  suppressMessages(hvtiRutilities::register_data(root = root, file = "built.csv", key_cols = key))
  hvtiRutilities::study_config(root)
}

test_that("stacked imputations are one row per patient within each imputation", {
  d <- data.frame(ccfid = rep(1:4, 2L), imp = rep(1:2, each = 4L), age = c(50, 60, 70, 80, 51, 61, 71, 81))
  cfg <- stacked_study(d, key = c("ccfid", "imp"))
  out <- read_job_data(cfg, id_col = "ccfid", key_cols = c("ccfid", "imp"), one_row_per_patient = TRUE, imputation_col = "imp")
  expect_identical(nrow(out$data), 8L)
  # The record counts patients once and says how many imputations the rows are.
  rec <- stats::setNames(out$record$value, out$record$step)
  expect_identical(rec[["Rows kept"]], "8 rows on 4 patients, in 2 imputations")
  # The column is matched as KEY is, ignoring case.
  expect_identical(nrow(read_job_data(cfg, id_col = "ccfid", key_cols = c("ccfid", "imp"), one_row_per_patient = TRUE,
                                      imputation_col = "IMP")$data), 8L)
  # Stacked rows without the setting are still a long dataset.
  expect_error(read_job_data(cfg, id_col = "ccfid", key_cols = c("ccfid", "imp"), one_row_per_patient = TRUE), "more than one row")
  # And the default read says nothing about imputations.
  plain <- read_job_data(cfg, id_col = "ccfid", key_cols = c("ccfid", "imp"))$record
  expect_identical(plain$value[plain$step == "Rows kept"], "8 rows on 4 patients")
})

test_that("a patient repeated within one imputation, or with no imputation, is still refused", {
  # Patient 1 is twice in imputation 1: the visit column makes the rows unique.
  d <- data.frame(ccfid = c(1L, 1L, 2L, 1L, 2L), imp = c(1L, 1L, 1L, 2L, 2L), visit = c(1L, 2L, 1L, 1L, 1L), age = 50:54)
  cfg <- stacked_study(d, key = c("ccfid", "imp", "visit"))
  expect_error(read_job_data(cfg, id_col = "ccfid", key_cols = c("ccfid", "imp", "visit"), one_row_per_patient = TRUE,
                             imputation_col = "imp"),
               "This job models one row per patient.*1 patient has more than one row within an imputation")
  # A KEY of the ID and a visit, and no imputation, is a long dataset.
  long <- data.frame(ccfid = c(1L, 1L, 2L), visit = c(1L, 2L, 1L), age = 50:52)
  cfg <- stacked_study(long, key = c("ccfid", "visit"))
  expect_error(read_job_data(cfg, id_col = "ccfid", key_cols = c("ccfid", "visit"), one_row_per_patient = TRUE),
               "1 patient has more than one row in the data read (3 rows on 2 patients)", fixed = TRUE)
})

test_that("stacked imputations record the imputation column as the data spell it", {
  d <- data.frame(ccfid = rep(1:4, 2L), imp = rep(1:2, each = 4L), age = c(50, 60, 70, 80, 51, 61, 71, 81))
  cfg <- stacked_study(d, key = c("ccfid", "imp"))
  out <- read_job_data(cfg, id_col = "ccfid", key_cols = c("ccfid", "imp"), one_row_per_patient = TRUE, imputation_col = "IMP")
  expect_identical(attr(out$record, "selection")$imputation, "imp")
  # A downstream job rebuilds the rows from that selection, and keeps the field upstream recorded.
  sel <- attr(out$record, "selection")
  again <- hvtiRtemplates:::.read_upstream_job_data(cfg, list(selection = sel), list())
  expect_identical(again$selection$imputation, "imp")
  expect_identical(again$job_data$data, out$data)
  # A read without imputations records no field at all.
  plain <- read_job_data(cfg, id_col = "ccfid", key_cols = c("ccfid", "imp"))
  expect_false("imputation" %in% names(attr(plain$record, "selection")))
})

test_that("stacked integer64 IDs are paired by value, not by their bits", {
  skip_if_not_installed("bit64")
  skip_if_not_installed("arrow")
  # bit64 keeps the value in the bits of a double, which sprintf("%.0f") reads as nearly zero,
  # so every patient looked like the same one. Parquet is what hands R an integer64.
  i64_study <- function(data, key, env = parent.frame()) {
    root <- file.path(withr::local_tempdir(.local_envir = env), "study")
    suppressMessages(hvtiRutilities::study_setup(root, "Integer64", 42L, renv = FALSE))
    arrow::write_parquet(data, file.path(hvtiRutilities::study_dir("datasets", root), "built.parquet"))
    suppressMessages(hvtiRutilities::register_data(root = root, file = "built.parquet", key_cols = key))
    hvtiRutilities::study_config(root)
  }
  ids <- bit64::as.integer64(9100000000000 + 1:4)
  d <- data.frame(ccfid = rep(ids, 2L), imp = rep(1:2, each = 4L), age = c(50, 60, 70, 80, 51, 61, 71, 81))
  cfg <- i64_study(d, key = c("ccfid", "imp"))
  expect_s3_class(hvtiRutilities::read_built(cfg)$ccfid, "integer64")
  out <- read_job_data(cfg, id_col = "ccfid", key_cols = c("ccfid", "imp"), one_row_per_patient = TRUE, imputation_col = "imp")
  expect_identical(nrow(out$data), 8L)
  expect_identical(attr(out$record, "selection")$patients, 4L)
  # One patient twice in one imputation is still refused, and counted once.
  dup <- d
  dup$ccfid[2L] <- dup$ccfid[1L]
  dup$visit <- c(1L, 2L, rep(1L, 6L))
  cfg <- i64_study(dup, key = c("ccfid", "imp", "visit"))
  expect_error(read_job_data(cfg, id_col = "ccfid", key_cols = c("ccfid", "imp", "visit"), one_row_per_patient = TRUE,
                             imputation_col = "imp"),
               "1 patient has more than one row within an imputation")
  # A single dataset, with no imputation, keeps reading.
  cfg <- i64_study(d[1:4, c("ccfid", "age")], key = "ccfid")
  expect_identical(nrow(read_job_data(cfg, id_col = "ccfid", key_cols = "ccfid", one_row_per_patient = TRUE)$data), 4L)
  # Plain double and character IDs behave as before.
  for (conv in list(as.numeric, as.character)) {
    x <- d
    x$ccfid <- conv(bit64::as.character.integer64(x$ccfid))
    cfg <- stacked_study(x, key = c("ccfid", "imp"))
    expect_identical(nrow(read_job_data(cfg, id_col = "ccfid", key_cols = c("ccfid", "imp"), one_row_per_patient = TRUE,
                                        imputation_col = "imp")$data), 8L)
  }
})

test_that("a WHERE value equal to an integer64 identifier is refused", {
  skip_if_not_installed("bit64")
  skip_if_not_installed("arrow")
  # The guard compares WHERE's values with the identifiers' text. An integer64 MRN written as "0" matched nothing,
  # so the literal passed the guard and was saved in the recorded condition.
  root <- file.path(withr::local_tempdir(), "study")
  suppressMessages(hvtiRutilities::study_setup(root, "Integer64", 42L, renv = FALSE))
  ids <- bit64::as.integer64(123456789000 + 1:3)
  d <- data.frame(ccfid = ids, id2 = ids, age = c(50, 70, 80))
  arrow::write_parquet(d, file.path(hvtiRutilities::study_dir("datasets", root), "built.parquet"))
  suppressMessages(hvtiRutilities::register_data(file = "built.parquet", key_cols = "ccfid", root = root))
  cfg <- hvtiRutilities::study_config(root)
  err <- refusal(read_job_data(cfg, where = quote(id2 != 123456789001), id_col = "ccfid"))
  expect_match(err, "also a patient identifier in the data")
  expect_false(grepl("123456789001", err, fixed = TRUE))
  expect_identical(nrow(read_job_data(cfg, where = quote(age > 60), id_col = "ccfid")$data), 2L)
})

test_that("the imputation setting is checked", {
  d <- data.frame(ccfid = rep(1:2, 2L), imp = rep(1:2, each = 2L), age = 50:53)
  cfg <- stacked_study(d, key = c("ccfid", "imp"))
  for (bad in list(1, NA_character_, "", c("imp", "age"), character())) {
    expect_error(read_job_data(cfg, id_col = "ccfid", imputation_col = bad), "imputation must be NULL or name one column")
  }
  expect_error(read_job_data(cfg, id_col = "ccfid", key_cols = c("ccfid", "imp"), imputation_col = "nope"),
               "imputation names a column this dataset does not have: nope")
})

test_that("a missing imputation index, or an imputation column that is the ID, is refused", {
  d <- data.frame(ccfid = rep(1:2, 2L), imp = c(1L, 1L, NA, 2L), age = 50:53)
  cfg <- stacked_study(d, key = c("ccfid", "imp"))
  expect_error(read_job_data(cfg, id_col = "ccfid", key_cols = c("ccfid", "imp"), one_row_per_patient = TRUE, imputation_col = "imp"),
               "IMPUTATION names a column with 1 missing value.*Every row of stacked imputations needs its imputation index")
  d <- data.frame(ccfid = rep(1:2, 2L), imp = rep(1:2, each = 2L), age = 50:53)
  cfg <- stacked_study(d, key = c("ccfid", "imp"))
  expect_error(read_job_data(cfg, id_col = "ccfid", key_cols = c("ccfid", "imp"), one_row_per_patient = TRUE,
                             imputation_col = "ccfid"),
               "IMPUTATION names the patient ID column")
})

test_that("read_job_data() records the identifiers it dropped, and why a column was dropped by its values", {
  # Twelve patients: the value rule needs ten distinct values before it reads a shape.
  ssn <- 100000000 + 7919 * 1:12
  cfg <- job_study(data.frame(ccfid = 1:12, age = 50 + 1:12, ssn = ssn, tax_ref = ssn, pt_name = "x"))
  out <- read_job_data(cfg, id_col = "ccfid")
  expect_false(any(c("ssn", "tax_ref", "pt_name") %in% names(out$data)))
  dropped <- out$record$value[out$record$step == "Identifiers dropped"]
  for (col in c("ssn", "tax_ref", "pt_name")) expect_match(dropped, paste0("`", col, "`"), fixed = TRUE)
  notes <- out$record$value[out$record$step == "Note"]
  expect_true(any(grepl("`tax_ref`", notes, fixed = TRUE) & grepl("Social Security", notes, fixed = TRUE)))
  # A column dropped by its name needs no note: the name says why.
  expect_false(any(grepl("`ssn`", notes, fixed = TRUE)))
})

test_that("a working read is a draft, and the data table says so", {
  withr::local_envvar(HVTI_DATA = NA)
  old <- .run_state$draft_reasons
  withr::defer(.run_state$draft_reasons <- old)
  .run_state$draft_reasons <- character()
  signal <- function() {
    message(structure(class = c("hvtiRutilities_working_read", "message", "condition"),
                      list(message = "Read the working built.rds, not a registered version.\n", call = NULL)))
    list(value = data.frame(ccfid = 1:2), record = list(dataset = "study", path = "datasets/built.rds"))
  }
  read <- .with_out_of_date_notes(.with_working_read(signal()))
  expect_true(isTRUE(read$record$working))
  expect_match(read$notes[[1L]], "**Unregistered data.**", fixed = TRUE)
  expect_match(read$notes[[1L]], "update_manifest()", fixed = TRUE)
  expect_match(.run_state$draft_reasons, "unregistered", fixed = TRUE)
})

test_that("the note names the file from the message hvtiRutilities really signals", {
  skip_if_not(exists(".working_read_condition", asNamespace("hvtiRutilities")))
  withr::local_envvar(HVTI_DATA = NA)
  old <- .run_state$draft_reasons
  withr::defer(.run_state$draft_reasons <- old)
  real <- get(".working_read_condition", asNamespace("hvtiRutilities"))
  read <- .with_working_read({
    message(real("built.csv"))
    list(value = data.frame(ccfid = 1L), record = list(dataset = "study"))
  })
  expect_match(read$notes[[1L]], "read the working built.csv, which has no registered version", fixed = TRUE)
})

test_that("under HVTI_DATA=working the note names the setting, not registration", {
  old <- .run_state$draft_reasons
  withr::defer(.run_state$draft_reasons <- old)
  .run_state$draft_reasons <- character()
  withr::local_envvar(HVTI_DATA = "working")
  read <- .with_working_read({
    message(structure(class = c("hvtiRutilities_working_read", "message", "condition"),
                      list(message = "Read the working built.rds, not a registered version.\n", call = NULL)))
    list(value = data.frame(ccfid = 1L), record = list(dataset = "study"))
  })
  expect_true(isTRUE(read$record$working))
  expect_match(read$notes[[1L]], "**Working data.**", fixed = TRUE)
  expect_match(read$notes[[1L]], "Unset HVTI_DATA", fixed = TRUE)
  expect_no_match(read$notes[[1L]], "update_manifest", fixed = TRUE)
  expect_match(.run_state$draft_reasons, "HVTI_DATA=working", fixed = TRUE)
})

test_that("a registered read is left as it was", {
  read <- .with_working_read(list(value = data.frame(ccfid = 1L), record = list(dataset = "study")))
  expect_null(read$record$working)
  expect_null(read$notes)
})

test_that("a draft ac render reads an unregistered build and says so, and a final render refuses it", {
  skip_on_cran()
  skip_if_not_installed("quarto")
  skip_if_not(quarto::quarto_available())
  skip_if_not_installed("hvtiRutilities", "1.5.12")
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.12")
  skip_if_not_installed("hvtiPlotR", minimum_version = "2.7.0")
  skip_if_not_installed("patchwork")
  html <- render_unregistered_ac()  # nolint: object_usage_linter.
  expect_match(html, "Unregistered data.", fixed = TRUE)
  expect_match(html, "This run ended as a draft", fixed = TRUE)
  # The refusal is the gate's, raised by the first read: quiet = FALSE puts Quarto's message in the error.
  utils::capture.output(
    expect_error(render_unregistered_ac(final = TRUE, quiet = FALSE),  # nolint: object_usage_linter.
                 "is a final render, so it can")
  )
})

test_that("read_job_data(whole_patients = TRUE) refuses a WHERE that keeps part of a patient", {
  long <- data.frame(ccfid = c(1L, 1L, 1L, 2L, 2L, 3L), iv_start = c(0, 1, 2, 0, 1, 0),
                     iv_stop = c(1, 2, 3, 1, 2, 4), lab = c(5, 9, 5, 5, 5, 9), female = c(1, 1, 1, 0, 0, 1))
  cfg <- job_study(long)
  key <- c("ccfid", "iv_start")
  # A baseline column keeps or drops a patient whole.
  out <- read_job_data(cfg, id_col = "ccfid", where = quote(female == 1), key_cols = key, whole_patients = TRUE)
  expect_identical(sort(unique(out$data$ccfid)), c(1L, 3L))
  expect_identical(nrow(out$data), 4L)
  # A time-varying one keeps part of patient 1 (and drops patient 3 whole, which is fine).
  expect_error(read_job_data(cfg, id_col = "ccfid", where = quote(lab < 9), key_cols = key, whole_patients = TRUE),
               "1 patient kept by WHERE lost some of their rows")
  # The default changes nothing: the same WHERE keeps the partial patient.
  expect_identical(nrow(read_job_data(cfg, id_col = "ccfid", where = quote(lab < 9), key_cols = key)$data), 4L)
  # No WHERE, nothing to check.
  expect_identical(nrow(read_job_data(cfg, id_col = "ccfid", key_cols = key, whole_patients = TRUE)$data), 6L)
  expect_error(read_job_data(cfg, id_col = "ccfid", key_cols = key, whole_patients = NA), "whole_patients must be TRUE or FALSE")
})

test_that("whole_patients reads an integer64 ID by value, as Parquet hands one over", {
  skip_if_not_installed("bit64")
  skip_if_not_installed("arrow")
  # .id_text() writes every integer64 as "0", so counting rows per patient by text made one patient of all of them
  # and a WHERE that dropped a patient whole looked like one that cut a patient short.
  root <- file.path(withr::local_tempdir(), "study")
  suppressMessages(hvtiRutilities::study_setup(root, "Integer64", 42L, renv = FALSE))
  long <- data.frame(ccfid = bit64::as.integer64(9100000000000 + c(1, 1, 1, 2, 2, 3)), iv_start = c(0, 1, 2, 0, 1, 0),
                     iv_stop = c(1, 2, 3, 1, 2, 4), lab = c(5, 9, 5, 5, 5, 9), female = c(1, 1, 1, 0, 0, 1))
  arrow::write_parquet(long, file.path(hvtiRutilities::study_dir("datasets", root), "built.parquet"))
  suppressMessages(hvtiRutilities::register_data(root = root, file = "built.parquet", key_cols = c("ccfid", "iv_start")))
  cfg <- hvtiRutilities::study_config(root)
  key <- c("ccfid", "iv_start")
  out <- read_job_data(cfg, id_col = "ccfid", where = quote(female == 1), key_cols = key, whole_patients = TRUE)
  expect_identical(nrow(out$data), 4L)
  expect_error(read_job_data(cfg, id_col = "ccfid", where = quote(lab < 9), key_cols = key, whole_patients = TRUE),
               "1 patient kept by WHERE lost some of their rows")
})

test_that("read_job_data() carries a ps_bundle attribute through a WHERE and the identifier drop, and adds none otherwise (#675)", {
  skip_if_not_installed("arrow")
  root <- hazard_study(transform(hazard_data(), MRN = seq_len(nrow(hazard_data())) + 1000L))
  cfg <- hvtiRutilities::study_config(root)
  bundle <- list(file = "lm-propensity_binary.rds", sha256 = strrep("a", 64))
  real <- hvtiRtemplates:::.read_job_source
  testthat::local_mocked_bindings(
    .read_job_source = function(...) {
      read <- real(...)
      attr(read$value, "ps_bundle") <- bundle
      read
    },
    .package = "hvtiRtemplates"
  )
  d <- suppressWarnings(suppressMessages(read_job_data(cfg, id_col = "ccfid", where = quote(dead == 1L))))
  expect_lt(nrow(d$data), nrow(hazard_data()))
  expect_identical(attr(d$data, "ps_bundle", exact = TRUE), bundle)
  expect_false("MRN" %in% names(d$data))
  testthat::local_mocked_bindings(.read_job_source = real, .package = "hvtiRtemplates")
  plain <- suppressWarnings(suppressMessages(read_job_data(cfg, id_col = "ccfid")))
  expect_null(attr(plain$data, "ps_bundle", exact = TRUE))
})

test_that("a job that names a registered dataset reads it in a study with no study dataset (#795)", {
  testthat::skip_if_not_installed("arrow")
  root <- file.path(withr::local_tempdir(), "study")
  suppressMessages(hvtiRutilities::study_setup(root, "Named only", 42L, renv = FALSE))
  dd <- hvtiRutilities::study_dir("datasets", root)
  utils::write.csv(data.frame(ccfid = c(1L, 1L, 2L), t = c(1, 2, 1), y = c(1, 2, 3)), file.path(dd, "echo.csv"),
                   row.names = FALSE)
  suppressMessages(hvtiRutilities::register_data(root = root, file = "echo.csv", dataset = "echo", role = "named",
                                                 kind = "ancillary", key_cols = c("ccfid", "t")))
  expect_error(hvtiRutilities::study_config(root), "missing required key")
  cfg <- hvtiRutilities::study_config(root, require_data = hvtiRtemplates:::.needs_study_dataset("echo"))
  got <- suppressMessages(read_job_data(cfg, dataset = "echo", id_col = "ccfid", key_cols = c("ccfid", "t")))
  expect_identical(nrow(got$data), 3L)
  # The repair command a key repeat prints must run in this study too.
  hint <- hvtiRtemplates:::.key_repeat_hint(got, "echo", NULL, c("ccfid", "t"), cfg)
  expect_match(hint, "require_data = FALSE", fixed = TRUE)
  call <- regmatches(hint, regexpr("hvtiRutilities::duplicate_keys\\(.*\\)(?= and correct)", hint, perl = TRUE))
  expect_no_error(suppressMessages(eval(parse(text = call))))
  # The study dataset's command is unchanged.
  expect_no_match(hvtiRtemplates:::.key_repeat_hint(got, "built", NULL, "ccfid", cfg), "require_data")
})

test_that("every study_config() call in a template or runner says whether it needs the study dataset", {
  # The runners read their upstream through the same handoff calls, so they are checked too (review of #800).
  runners <- list.files(system.file("runners", package = "hvtiRtemplates"), pattern = "[.]R$", full.names = TRUE)
  expect_gt(length(runners), 0L)
  for (f in c(template_list()$file, runners)) {
    code <- readLines(f, warn = FALSE)
    # Every call, whichever study it opens: a handoff from another study is read the same way.
    calls <- grep("study_config(", code, fixed = TRUE, value = TRUE)
    expect_true(all(grepl("require_data =", calls, fixed = TRUE)), info = basename(f))
  }
})
