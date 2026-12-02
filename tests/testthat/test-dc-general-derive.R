template <- system.file(
  "templates", "10_descriptive", "dc-general.qmd",
  package = "hvtiRtemplates"
)
if (!nzchar(template)) {
  template <- testthat::test_path(
    "..", "..", "inst", "templates", "10_descriptive", "dc-general.qmd"
  )
}
template_lines <- readLines(template, warn = FALSE)
derive_label <- grep("^#\\| label: derive$", template_lines)
derive_end <- derive_label + which(template_lines[-seq_len(derive_label)] == "```")[[1L]]
derive_code <- parse(text = template_lines[(derive_label + 1L):(derive_end - 1L)])

synthetic <- function() {
  data.frame(
    ccfid = 1001:1012,
    female = c(0, 1, 1, 0, NA, 1, 0, 0, 1, 1, 0, 1),
    age = c(61, 45, 70, 58, NA, 66, 52, 80, 39, 74, 69, 55),
    creat = c(1.1, 0.9, 1.4, 2.2, 1.0, NA, 0.8, 3.1, 1.2, 1.0, 1.7, 0.95),
    nyha = c("I", "II", "III", "II", "I", "IV", "II", "III", "I", "II", "II", "I")
  )
}

run_derive <- function(d = synthetic(),
                       categorical = list(Demography = c("female", "nyha")),
                       continuous = list(Demography = "age", Labs = "creat"),
                       corr_vars = c("age", "creat"),
                       id_col = NULL,
                       id = "ccfid") {
  # The derive chunk takes the identifier the data chunk resolved, from
  # read_job_data()'s record.
  record <- structure(data.frame(step = character(), value = character()), selection = list(id = id, key = id))
  env <- list2env(
    list(
      dc_data = d, CATEGORICAL = categorical, CONTINUOUS = continuous,
      CORR_VARS = corr_vars, ID_COL = id_col, job_data = list(record = record)
    ),
    parent = baseenv()
  )
  eval(derive_code, envir = env)
  env
}

test_that("extreme values never carry an identifier, and ID_COL sends it to the console", {
  off <- run_derive()
  extremes <- off$cdfs$Demography$age$extremes
  expect_named(extremes, c("end", "value"))
  expect_identical(extremes$end, rep(c("lowest", "highest"), each = 5L))
  expect_identical(extremes$value, c(39, 45, 52, 55, 58, 80, 74, 70, 69, 66))
  every_name <- unlist(lapply(off$cdfs, function(g) lapply(g, function(v) lapply(v, names))))
  expect_false("ccfid" %in% every_name)

  console <- utils::capture.output(on <- run_derive(id_col = "ccfid"), type = "message")
  expect_named(on$cdfs$Demography$age$extremes, c("end", "value"))
  expect_true(any(grepl("1009", console, fixed = TRUE)))
})

test_that("an unknown column stops and names every one", {
  expect_error(
    run_derive(
      categorical = list(Demography = c("female", "nope")),
      corr_vars = c("age", "zilch")
    ),
    "Unknown column\\(s\\): nope, zilch"
  )
})

test_that("a non-numeric continuous column stops", {
  expect_error(
    run_derive(continuous = list(Demography = c("age", "nyha"))),
    "Not numeric.*: nyha"
  )
})

test_that("contingency tables show missing values as their own level", {
  female <- run_derive()$freqs$Demography$female
  expect_identical(female$level, c("0", "1", "(missing)"))
  expect_identical(female$n, c(5L, 6L, 1L))
})

test_that("percentages are over non-missing rows, as SAS MISSPRINT computes them", {
  female <- run_derive()$freqs$Demography$female
  expect_identical(
    female$percent,
    c(round(100 * 5 / 11, 1), round(100 * 6 / 11, 1), NA_real_)
  )
})

test_that("the ID column is kept out of the overall statistics", {
  overall_vars <- run_derive()$overall_vars
  expect_false("ccfid" %in% overall_vars)
  expect_true("age" %in% overall_vars)
})

test_that("the resolved ID is kept out, not the ID as set", {
  # With no ccfid the data step falls back to MRN. Excluding the setting's
  # "ccfid" would stop on an unknown column and print each MRN's range.
  d <- synthetic()
  names(d)[names(d) == "ccfid"] <- "mrn"
  env <- run_derive(d = d, id = "mrn")
  expect_identical(env$.id, "mrn")
  expect_false("mrn" %in% env$overall_vars)
})

test_that("the ID named in CATEGORICAL, CONTINUOUS or CORR_VARS stops", {
  expect_error(
    run_derive(continuous = list(Demography = c("age", "ccfid"))),
    "The ID column cannot be summarized: ccfid"
  )
})

test_that("CATEGORICAL and CONTINUOUS must be lists with unique, non-empty names", {
  expect_error(
    run_derive(categorical = list(c("female", "nyha"))),
    "CATEGORICAL must be a list with a unique, non-empty name for every group\\."
  )
  expect_error(
    run_derive(continuous = stats::setNames(list("age", "creat"), c("Demography", "Demography"))),
    "CONTINUOUS must be a list with a unique, non-empty name for every group\\."
  )
})

test_that("ID_COL must be NULL or a single column name", {
  expect_error(
    run_derive(id_col = c("ccfid", "age")),
    "ID_COL must be NULL or a single column name\\."
  )
})

test_that("correlations list each distinct pair once, strongest first", {
  d <- synthetic()
  d$noise <- c(5, 1, 4, 2, 3, 6, 2, 5, 1, 4, 3, 6)
  corrs <- run_derive(d = d, corr_vars = c("age", "creat", "noise", "age"))$corrs

  expect_identical(nrow(corrs), 3L)
  expect_false(any(corrs$var1 == corrs$var2))
  expect_identical(anyDuplicated(paste(pmin(corrs$var1, corrs$var2), pmax(corrs$var1, corrs$var2))), 0L)
  expect_identical(order(-abs(corrs$r)), seq_len(nrow(corrs)))

  age_creat <- corrs[corrs$var1 == "age" & corrs$var2 == "creat", ]
  ok <- stats::complete.cases(d$age, d$creat)
  expect_equal(age_creat$r, stats::cor(d$age[ok], d$creat[ok]))
  expect_identical(age_creat$n, 10L)
})

test_that("quantiles follow SAS QNTLDEF=5", {
  creat <- run_derive()$cdfs$Labs$creat
  x <- synthetic()$creat
  expect_equal(creat$quantiles$percent, c(0, 1, 5, 10, 15, 50, 85, 90, 95, 99, 100))
  expect_equal(
    creat$quantiles$value,
    unname(stats::quantile(x, creat$quantiles$percent / 100, type = 2, na.rm = TRUE))
  )
  expect_identical(creat$summary$n, 11L)
  expect_identical(creat$summary$nmiss, 1L)

  # Hand-computed under SAS QNTLDEF=5, sorted non-missing values:
  # 0.8, 0.9, 0.95, 1.0, 1.0, 1.1, 1.2, 1.4, 1.7, 2.2, 3.1
  median <- creat$quantiles$value[creat$quantiles$percent == 50]
  p15 <- creat$quantiles$value[creat$quantiles$percent == 15]
  p85 <- creat$quantiles$value[creat$quantiles$percent == 85]
  expect_equal(median, 1.1)
  expect_equal(p15, 0.9)
  expect_equal(p85, 2.2)
})

test_that("an empty CORR_VARS skips the sweep without error", {
  corrs <- run_derive(corr_vars = character())$corrs
  expect_identical(nrow(corrs), 0L)
  expect_named(corrs, c("var1", "var2", "r", "n"))
})

# The Exploration chunks, parsed by label from the template, as derive_code is.
explore_chunk <- function(label) {
  at <- grep(paste0("^#\\| label: ", label, "$"), template_lines)
  end <- at + which(template_lines[-seq_len(at)] == "```")[[1L]]
  parse(text = template_lines[(at + 1L):(end - 1L)])
}
explore_labels <- c(rbind(paste0("explore-", 1:3), paste0("explore-", 1:3, "-table")))

test_that("dc-general's Exploration ships six switched-off chunks that save nothing and carry no EDIT marker", {
  from <- grep("^## Exploration$", template_lines)
  to <- grep("^#\\| label: provenance$", template_lines)
  expect_length(from, 1L)
  section <- template_lines[from:to]
  expect_false(any(grepl("save_figure\\(|record_exhibit\\(|EDIT:|label: (tbl|fig)-", section)))
  for (lab in explore_labels) {
    at <- grep(paste0("^#\\| label: ", lab, "$"), template_lines)
    expect_length(at, 1L)
    expect_identical(template_lines[at + 1L], "#| eval: false", info = lab)
  }
  # The slot it replaces is gone.
  expect_false(any(grepl("Other investigations", template_lines)))
})

test_that("a dc-general Exploration pair switched on prints a crosstab and a summary by group", {
  env <- run_derive()
  out <- utils::capture.output(for (lab in explore_labels[1:2]) print(eval(explore_chunk(lab), env)))
  # Untouched, the pair counts the first categorical column and summarizes the first continuous ones.
  expect_identical(env$.var, "female")
  expect_identical(env$.vars, "age")
  expect_true(any(grepl("female", out)))
  expect_true(any(grepl("age", out)))
  # With a grouping, the summary has a row per group.
  eval(quote({
    .x <- dc_data
    .x$older <- ifelse(.x$age >= 60, "60 and older", "under 60")
    .by <- "older"
  }), env)
  grouped <- eval(explore_chunk("explore-1-table"), env)
  expect_match(paste(grouped, collapse = "\n"), "60 and older", fixed = TRUE)
  expect_match(paste(grouped, collapse = "\n"), "under 60", fixed = TRUE)
  # A job with no categorical or continuous group still runs the pair, printing nothing for the empty side.
  none <- run_derive(categorical = list(), corr_vars = character())
  expect_no_error(utils::capture.output(for (lab in explore_labels[1:2]) eval(explore_chunk(lab), none)))
  expect_length(none$.var, 0L)
})

test_that("a dc-general Exploration pair refuses an identifier and flags a small group", {
  env <- run_derive()
  expect_error(env$explore_check(env$dc_data, cells = "female", by = "ccfid"), "identif")
  expect_error(env$explore_check(env$dc_data, cells = "ccfid"), "identif")
  sub <- env$dc_data
  sub$few <- ifelse(seq_len(nrow(sub)) <= 2L, "few", "many")
  note <- env$explore_check(sub, cells = "female", by = "few")
  expect_match(note, "`few`", fixed = TRUE)
  expect_match(note, "fewer than 5 patients", fixed = TRUE)
})
