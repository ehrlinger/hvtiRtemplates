# The hazard chain reads its data through read_job_data(). hz and ac choose the
# rows; hm, hp and hs rebuild hz's rows from the selection its hand-off records
# and stop when their own settings differ. dev/specs/2026-09-29-template-data-contract-design.md.

# What each downstream job reads, and where its data chunk takes the selection from.
downstream_reads <- list(hm = "hz.rds", hp = c("ac.rds", "hz.rds"), `hs-setup` = "hm.rds")

test_that("the hazard test data is fixed and leaves the session's random numbers alone", {
  withr::local_seed(1)
  before <- .Random.seed
  expect_identical(hazard_data(), hazard_data())
  expect_identical(.Random.seed, before)
})

# ---- #177: the counts are typed once, in hz, and checked downstream ----------

test_that("hm, hp and hs take their counts from upstream and declare none of their own", {
  for (prefix in names(hazard_cohort_gates)) {
    src <- readLines(hazard_template(prefix), warn = FALSE)
    expect_false(any(grepl("^EXPECTED\\s*<-", src)), info = prefix)
    expect_false(any(grepl("assert_cohort(", src, fixed = TRUE)), info = prefix)
    expect_true(any(grepl("hvtiRtemplates:::.check_upstream_cohort(d, ", src, fixed = TRUE)), info = prefix)
  }
})

test_that("hp stops when ac and hz chose different rows", {
  root <- hazard_study()
  lineage <- hazard_lineage(root)
  hazard_upstream(root, lineage)
  # Only the rows differ: the cohort counts alone are stopped by an earlier check.
  ac <- hazard_lineage(root, where = quote(age >= 18))
  ac$cohort <- lineage$cohort
  hazard_save(list(overall = data.frame(time_col = 1)), ac, hazard_set_path(root, "ac.rds"))
  expect_error(hazard_downstream("hp", root), "ac and hz handoffs read different data")
})

test_that("hp names an ac.rds saved before the data contract, rather than calling the rows different", {
  root <- hazard_study()
  lineage <- hazard_lineage(root)
  hazard_upstream(root, lineage)
  ac <- lineage
  ac$selection <- NULL
  hazard_save(list(overall = data.frame(time_col = 1)), ac, hazard_set_path(root, "ac.rds"))
  err <- expect_error(hazard_downstream("hp", root), "ac\\.rds.*predates the data contract")
  expect_match(conditionMessage(err), "Rerun the ac job with the current template")
  expect_no_match(conditionMessage(err), "read different data")
})

# ---- #203: no saved hazard object carries a patient identifier --------------

test_that("ac, hz, hm and hs keyed on MRN save no MRN anywhere in their files", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("hvtiRlifetables", minimum_version = "0.1.2")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  withr::local_package("hvtiRlifetables")
  data <- hazard_data(id = "MRN")
  root <- hazard_study(data)
  env <- hazard_chain_run(root, data)
  # The ID fell back to MRN, which the data read names in lower case, and the jobs read it.
  expect_identical(attr(env$job_data$record, "selection")$id, "mrn")
  expect_true("mrn" %in% names(env$d))
  for (file in c("ac.rds", "hz.rds", "hm.rds", "hs.rds")) {
    expect_false(hazard_file_holds_any(root, file, data$MRN), info = file)
  }
  # The search finds what is there: every MRN in the data as the jobs read it.
  expect_true(all(vapply(data$MRN, function(v) hazard_bytes_hold(serialize(env$d, NULL), v), logical(1L))))
  # hm's model still carries what hs predicts from.
  expect_true(all(c("iv_dead", "dead", "x1", "age") %in% names(readRDS(hazard_set_path(root, "hm.rds"))$reported$data$frame)))
})

test_that("hm saves no MRN when its chunks run outside the global environment", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("hvtiRlifetables", minimum_version = "0.1.2")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  withr::local_package("hvtiRlifetables")
  data <- hazard_data(id = "MRN")
  root <- hazard_study(data)
  # A chunk environment that is not the global one is serialized in full, with
  # every object in it, `d` and its MRN column included, unless hm's fit does
  # not refer to it.
  env <- hazard_chain_run(root, data, hm_env = new.env(parent = globalenv()))
  expect_true("mrn" %in% names(env$d))
  expect_false(hazard_file_holds_any(root, "hm.rds", data$MRN))
})

test_that("hm offers each covariate only to the phases whose block names it (#171)", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("hvtiRlifetables", minimum_version = "0.1.2")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  withr::local_package("hvtiRlifetables")
  data <- hazard_data()
  root <- hazard_study(data)
  # hazard_chain_run() offers x1 to both phases and age to the late one only.
  env <- hazard_chain_run(root, data, hm_env = new.env(parent = globalenv()))
  for (fit in list(env$stage1, env$stage2)) {
    cf <- names(coef(fit))
    expect_true(all(c("early.x1", "late.x1", "late.age") %in% cf))
    expect_false("early.age" %in% cf)
  }

  # A block for a phase the hz fit does not have stops rather than vanishing.
  env$COVARIATES <- list(early = "x1", middle = "age")
  expect_error(hazard_run("hm", "edit-fit", env), "phases the hz fit does not have: middle")

  # Two entries for one phase, or entries with no phase, would lose covariates.
  for (bad in list(list(early = "x1", early = "age"), list("x1", "age"), list(early = "x1", "age"))) {
    env$COVARIATES <- bad
    expect_error(hazard_run("hm", "edit-fit", env), "Name every COVARIATES entry by its phase, once each")
  }
})

test_that("hm with no SAS job asks for its covariate lists rather than reading a missing file (#178)", {
  skip_if_not_installed("hvtiRutilities")
  env <- new.env(parent = globalenv())
  env$SAS_JOB <- NULL
  expect_error(hazard_run("hm", "edit-covariates", env), "list COVARIATES")
})

test_that("hz's convergence table keeps its rows when a fit leaves a field out", {
  # A multiphase fit carries no iteration count (#168); a missing field must
  # show as "not reported", not change the row count and stop the render.
  src <- readLines(template_path("hz"), warn = FALSE)
  at <- which(trimws(src) == "#| label: tbl-convergence")
  chunk <- parse(text = src[(at + 1L):(at + which(src[(at + 1L):length(src)] == "```")[1L] - 1L)])
  env <- new.env(parent = globalenv())
  env$fit_det <- list(fit = list(objective = -10, converged = TRUE, rcond = 0.1, pd = TRUE))
  out <- as.character(eval(chunk, env))
  expect_identical(sum(grepl("not reported", out, fixed = TRUE)), 2L)
  expect_identical(sum(grepl("evaluations", out, fixed = TRUE)), 2L)
  env$fit_det$fit$counts <- c("function" = 6L, gradient = 1L)
  out <- as.character(eval(chunk, env))
  expect_false(any(grepl("not reported", out, fixed = TRUE)))
})

test_that("hz's start probes move only the free parameters (#169)", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  withr::local_package("TemporalHazard")
  env <- hz_probe_env()
  held <- c("late.log_tau", "late.gamma", "late.alpha")
  expect_identical(env$theta_names[!env$free], held)
  at <- match(held, env$theta_names)
  expect_identical(unname(env$probes[, at]), matrix(env$theta0[at], 3L, length(at), byrow = TRUE))
  # Every free position does move, so the probes still test the starting point.
  free_cols <- env$probes[, env$free, drop = FALSE]
  expect_true(all(apply(free_cols, 2L, function(x) length(unique(x)) == 3L)))
})

test_that("hz stops on a start probe that moves a fixed parameter (#169)", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  withr::local_package("TemporalHazard")
  env <- hz_probe_env()
  # The probes as they stood before #169, moving every position.
  src <- readLines(hazard_template("hz"), warn = FALSE)
  at <- which(trimws(src) == "#| label: edit-multistart")
  chunk <- src[(at + 1L):(at + which(src[(at + 1L):length(src)] == "```")[1L] - 1L)]
  edited <- sub("^probes <- .*$", "probes <- rbind(theta0, theta0 + 0.5, theta0 - 0.5)", chunk)
  expect_false(identical(edited, chunk))
  expect_error(eval(parse(text = edited), env),
               "A probe moves a fixed parameter \\(late\\.log_tau, late\\.gamma, late\\.alpha\\)")
})

test_that("hm's stage 1 holds every shape of each phase (rollup review, 1.2.6)", {
  # make_phases(TRUE) read names(ph$par), a field an hzr_phase does not have,
  # so stage 1 held nothing beyond hz's own fixed set and fitted stage 2's model.
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  withr::local_package("TemporalHazard")
  src <- readLines(hazard_template("hm"), warn = FALSE)
  at <- grep("^make_phases <- function", src)
  end <- at + match("}", src[-seq_len(at)])
  env <- new.env()
  env$hz_art <- list(phases = list(
    early = hzr_phase("cdf", t_half = 1, nu = 1, m = 1),
    late  = hzr_phase("g3", tau = 1, gamma = 1, alpha = 1, eta = 1, fixed = c("tau", "gamma", "alpha")),
    derived = hzr_phase("g3", tau = 1, gamma = 1, eta = 1, constraint = "alpha_gamma_eta"),
    flat = hzr_phase("constant")
  ))
  # coef() of the hz fit, the estimates stage 1 holds the shapes at. The values
  # are the SAS reference jobs' hm shapes, none of them a phase's starting value.
  env$hz_fit <- list(coefficients = c(
    early.log_mu = -2, early.log_t_half = log(2.5), early.nu = 1.438631, early.m = -2.15596,
    late.log_mu = -3, late.log_tau = log(1), late.gamma = 1, late.alpha = 1, late.eta = 0.716051,
    derived.log_mu = -4, derived.log_tau = log(1.5), derived.gamma = 2, derived.eta = 0.8,
    flat.log_mu = -5
  ))
  eval(parse(text = src[at:end]), env)
  held <- env$make_phases(TRUE)
  expect_setequal(held$early$fixed, c("t_half", "nu", "m"))
  expect_setequal(held$late$fixed, c("tau", "gamma", "alpha", "eta"))
  # A shape a constraint derives is computed, and may not be named in `fixed`.
  expect_setequal(held$derived$fixed, c("tau", "gamma", "eta"))
  expect_length(held$flat$fixed, 0L)
  # Held at hz's ESTIMATES, on the natural scale, not at the phases' starting
  # values: naming a shape in `fixed` alone held its starting value (PR #685).
  expect_equal(held$early$t_half, 2.5)
  expect_equal(held$early$nu, 1.438631)
  expect_equal(held$early$m, -2.15596)
  expect_equal(held$late$eta, 0.716051)
  expect_equal(held$derived$tau, 1.5)
  expect_equal(held$derived$gamma, 2)
  # Stage 2 is hz's phases as they are.
  expect_identical(env$make_phases(FALSE), env$hz_art$phases)
})

# ---- hp saves its three figures as PNG and PDF (design 5, 2026-10-07) ---------

test_that("hp saves each figure as a PNG and a PDF, and FIGURES keeps only the publication copies it names", {
  skip_on_cran()
  skip_if_not_installed("ragg")
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("hvtiPlotR", minimum_version = "2.8.25")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  fit <- hz_fit_run("fit-deterministic")$fit_det
  data <- hazard_data()
  run_figures <- function(choices) {
    env <- hazard_env(hazard_study(data))
    hazard_run("hp", c("set", "edit-study-choices"), env, choices)
    env$fit <- fit
    env$d <- data
    env$TIME <- "iv_dead"
    env$EVENT <- "dead"
    env$km <- life_table(data, "iv_dead", "dead", conf_level = 0.68268948)
    env$t_max <- 5
    # Horizons inside follow-up, so the gate has nothing to warn of.
    env$years <- c(1, 2, 5)
    utils::capture.output(hazard_run("hp", c("grid", "tbl-followup-gate", "predict", "figure-setup", "fig-survival",
                                             "fig-hazard", "fig-phases"), env))
    list.files(dirname(env$set_path("graphs", "x")))
  }
  figures <- c("hp-survival", "hp-hazard", "hp-phases")
  expect_setequal(run_figures(list()), c(paste0(figures, ".png"), paste0(figures, ".pdf")))
  # The report embeds every PNG, so each is written; only the named figure gets its PDF.
  expect_setequal(run_figures(list(FIGURES = "hp-survival")), c(paste0(figures, ".png"), "hp-survival.pdf"))
  expect_setequal(run_figures(list(SAVE_FIGURES = FALSE)), paste0(figures, ".png"))
  expect_identical(grDevices::dev.cur(), c("null device" = 1L))
})

test_that("hm stops on a missing covariate, naming the column and its count (#174)", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("hvtiRlifetables", minimum_version = "0.1.2")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  withr::local_package("hvtiRlifetables")
  data <- hazard_data()
  # ac and hz do not use age, so they fit; hm does, and before #174 it failed
  # with "Predictor rows must match the length of 'time'", naming neither.
  data$age[c(3L, 30L, 90L)] <- NA
  root <- hazard_study(data)
  expect_error(hazard_chain_run(root, data),
               "^3 of 160 rows have a missing value in the model's variables: age \\(3\\)[.] Resolve them")
})

test_that("hs-setup derives the life-table indicators from a female column and a race factor (#183)", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("hvtiRlifetables", minimum_version = "0.1.2")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  withr::local_package("hvtiRlifetables")
  data <- hazard_data()
  hazard_chain_run(hazard_study(data), data)
  reference <- get("population", envir = globalenv())

  # The same patients, coded as a study might: `female`, and a race factor.
  recoded <- data
  recoded$female <- 1L - recoded$male
  recoded$race <- factor(ifelse(recoded$other == 1L, c("Black", "Asian")[1L + seq_len(nrow(data)) %% 2L], "White"))
  recoded$male <- recoded$other <- NULL
  hazard_chain_run(hazard_study(recoded), recoded,
                   hs_choices = list(MALE_COL = "female", MALE_LEVEL = 0, OTHER_COL = "race",
                                     OTHER_LEVELS = c("Black", "Asian")))
  expect_identical(get("population", envir = globalenv()), reference)
  strata <- attr(get(".other", envir = globalenv()), "mapping")
  expect_identical(strata$value, c("Asian", "Black", "White"))
  expect_identical(strata$counted_as, c("non-white", "non-white", "white"))
})

test_that("hz holds a fixed parameter at its phase's value, not theta0's (TemporalHazard#743)", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  phases <- list(
    early = TemporalHazard::hzr_phase("cdf", t_half = 1, nu = 1, m = 1),
    late  = TemporalHazard::hzr_phase("g3", tau = 2, gamma = 1, alpha = 1, eta = 1.3,
                                      fixed = c("tau", "gamma", "alpha", "eta"))
  )
  # theta0 disagrees with the phases on two fixed values: tau (log scale) and eta (natural).
  theta0 <- c(log(1), log(1), 1, 1, log(1), log(1), 1, 1, 1)
  env <- hz_fit_run(last = "fit-deterministic", choices = list(phases = phases, theta0 = theta0))
  at <- match(c("late.log_tau", "late.eta"), env$theta_names)
  expect_equal(unname(env$theta0[at]), c(log(2), 1.3))
  # With alpha held at 1, TemporalHazard refits the g3 phase in an equivalent form: tau goes into mu and
  # gamma * eta into gamma. The product is what the phase's eta fixes, and the unfilled theta0 gives 1.
  cf <- coef(env$fit_det)
  expect_equal(unname(cf[["late.gamma"]] * cf[["late.eta"]]), 1.3)
  expect_equal(unname(cf[["late.eta"]]), 1)
  # The estimates table reads as PROC HAZARD's listing does after the same hold: TAU 1, the product in
  # GAMMA, ETA 1, all three fixed.
  hazard_run("hz", "estimates", env)
  late <- env$est[env$est$phase == "late", ]
  expect_identical(late$parameter, c("TAU", "GAMMA", "ALPHA", "ETA", "MUL"))
  expect_equal(late$estimate[1:4], c(1, 1.3, 1, 1))
  expect_identical(late$fixed, c("Yes", "Yes", "Yes", "Yes", ""))
  held <- env$held_values
  expect_identical(held$parameter, c("late.log_tau", "late.gamma", "late.alpha", "late.eta"))
  expect_equal(held$held_at, c(2, 1, 1, 1.3))
  expect_equal(held$theta0_had, c(1, 1, 1, 1))
  # A free parameter keeps theta0's value as its start.
  expect_equal(unname(env$theta0[match("early.nu", env$theta_names)]), 1)
})

test_that("hz says what to do about its starting-value probes, from their results", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  env <- hz_fit_run(last = "tbl-multistart")
  expect_true(all(vapply(env$probe_fits, Negate(is.null), logical(1))))
  verdict <- function(gap, converged = !is.na(gap)) {
    env$probe_table$vs_reported <- gap
    env$probe_table$converged <- converged
    paste(utils::capture.output(hazard_run("hz", "multistart-verdict", env)), collapse = "\n")
  }
  out <- verdict(c(0, 0.5, 0))
  expect_match(out, "not the best optimum found", fixed = TRUE)
  expect_match(out, "Probe 2 reached", fixed = TRUE)
  # The re-seed is probe 2's own estimates, in theta0's order, as R that runs.
  code <- regmatches(out, regexpr("theta0 <- c\\([^`]*\\)", out))
  pasted <- new.env()
  eval(parse(text = code), envir = pasted)
  expect_equal(pasted$theta0, unname(coef(env$probe_fits[[2L]])), tolerance = 1e-6)
  expect_false(grepl("did not converge either", out, fixed = TRUE))
  # A better probe that did not converge is still a restart to try, and says it is not an optimum.
  expect_match(verdict(c(0, 0.5, 0), c(TRUE, FALSE, TRUE)), "did not converge either", fixed = TRUE)

  out <- verdict(c(0, -0.5, 0))
  expect_match(out, "is not the only one", fixed = TRUE)
  expect_false(grepl("theta0 <- c(", out, fixed = TRUE))
  # A lower probe that stopped early found no optimum, and the starting values are not cleared either.
  out <- verdict(c(0, -0.5, 0), c(TRUE, FALSE, TRUE))
  expect_false(grepl("is not the only one", out, fixed = TRUE))
  expect_false(grepl("did not matter", out, fixed = TRUE))
  expect_match(out, "1 of 3 probes did not converge", fixed = TRUE)

  # Probes that tie without converging clear nothing.
  out <- verdict(c(0, 1e-5, -1e-5), c(FALSE, FALSE, FALSE))
  expect_false(grepl("did not matter", out, fixed = TRUE))
  expect_match(out, "3 of 3 probes did not converge", fixed = TRUE)
  converged <- env$fit_det$fit$converged
  env$fit_det$fit$converged <- FALSE
  out <- verdict(c(0, 1e-5, -1e-5))
  expect_match(out, "The reported fit did not converge", fixed = TRUE)
  expect_false(grepl("did not matter", out, fixed = TRUE))
  env$fit_det$fit$converged <- converged

  out <- verdict(c(0, 1e-5, -1e-5))
  expect_match(out, "did not matter", fixed = TRUE)

  out <- verdict(c(0, NA, 0))
  expect_match(out, "did not matter", fixed = TRUE)
  expect_match(out, "1 of 3 probes did not fit", fixed = TRUE)
  out <- verdict(c(NA, NA, NA))
  expect_match(out, "has tested nothing", fixed = TRUE)
  expect_false(grepl("did not matter", out, fixed = TRUE))
})

test_that("hz reports each phase's share of the hazard, flags an unused one, and shows what the fit held", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  env <- hz_fit_run(last = "fit-deterministic")
  run <- function() {
    paste(utils::capture.output(hazard_run("hz", c("tbl-phase-share", "phase-verdict"), env)), collapse = "\n")
  }
  out <- run()
  expect_match(out, "Every phase carries part of the hazard", fixed = TRUE)
  expect_false(grepl("What the fit held", out, fixed = TRUE))

  env$fit_det$fit$phase_share$share[env$fit_det$fit$phase_share$phase == "late"] <- 0.001
  env$fit_det$fit$held <- list(list(mechanism = "g3_alpha_one", detail = "tau is held at 1"))
  out <- run()
  expect_match(out, "Phase `late` carries almost none of the hazard", fixed = TRUE)
  expect_match(out, "Refit without it", fixed = TRUE)
  expect_match(out, "**g3_alpha_one**: tau is held at 1", fixed = TRUE)
  expect_false(grepl("Every phase carries", out, fixed = TRUE))
})

test_that("hz compares the reported model with an alternative, by half the chi-square p for one added phase", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  env <- hz_fit_run(last = "fit-deterministic")
  # The table is a knit_child(), which outside a render opens a device and a figure folder of its own.
  local_child_chunks()
  # Off by default: nothing is fitted, and the report says the check was skipped (2026-12-07 check-in).
  out <- paste(utils::capture.output(hazard_run("hz", c("optional-alt-model-choices", "alt-model", "alt-verdict"), env)),
               collapse = "\n")
  expect_match(out, "No alternative model was fitted", fixed = TRUE)
  expect_false(grepl("preferred", out, fixed = TRUE))
  expect_false(exists("fit_alt", envir = env, inherits = FALSE))

  hazard_run("hz", "optional-alt-model-choices", env)
  env$ALT_PHASES <- c(env$phases, list(constant = hzr_phase("constant")))
  env$ALT_THETA <- c(env$theta0, log(0.01))
  out <- paste(suppressWarnings(utils::capture.output(hazard_run("hz", c("alt-model", "alt-verdict"), env))),
               collapse = "\n")
  expect_identical(env$alt$free[2L] - env$alt$free[1L], 1L)
  # The table names each model's estimated and held parameters, not only their count.
  expect_false(grepl("MUC", env$alt$estimated[[1L]], fixed = TRUE))
  expect_match(env$alt$estimated[[2L]], "MUC", fixed = TRUE)
  expect_identical(lengths(strsplit(env$alt$estimated, ", ", fixed = TRUE)), env$alt$free)
  lr <- 2 * (env$alt$logLik[2L] - env$alt$logLik[1L])
  expect_match(out, sprintf("p = %.4g, half the chi-square p", stats::pchisq(lr, 1, lower.tail = FALSE) / 2),
               fixed = TRUE)
  expect_match(out, "model is preferred", fixed = TRUE)

  # Not nested by one mu: a constant phase added AND a shared phase's fixed value changed. One parameter still
  # separates them, but no chi-square applies.
  late <- env$phases$late
  late$gamma <- 2
  env$ALT_PHASES <- c(list(early = env$phases$early, late = late), list(constant = hzr_phase("constant")))
  out <- paste(suppressWarnings(utils::capture.output(hazard_run("hz", c("alt-model", "alt-verdict"), env))),
               collapse = "\n")
  expect_identical(env$alt$free[2L] - env$alt$free[1L], 1L)
  expect_match(out, "no chi-square applies; the choice is by AIC", fixed = TRUE)
  # The alternative is held at ALT_PHASES' fixed value, not at ALT_THETA's, which still says gamma = 1.
  expect_equal(env$alt_theta[[match("late.gamma", hzr_theta_names(env$ALT_PHASES))]], 2)

  # A fit that did not converge gives no verdict.
  env$fit_det$fit$converged <- FALSE
  env$ALT_PHASES <- c(env$phases, list(constant = hzr_phase("constant")))
  out <- paste(suppressWarnings(utils::capture.output(hazard_run("hz", c("alt-model", "alt-verdict"), env))),
               collapse = "\n")
  expect_match(out, "The comparison is inconclusive", fixed = TRUE)
  expect_false(grepl("preferred", out, fixed = TRUE))
})

test_that("hz's phase-share table says so rather than stopping when the fit reports no shares", {
  skip_on_cran()
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  env <- hz_fit_run(last = "fit-deterministic")
  env$fit_det$fit$phase_share <- NULL
  out <- paste(utils::capture.output(hazard_run("hz", c("tbl-phase-share", "phase-verdict"), env)), collapse = "\n")
  expect_identical(env$phase_share$phase, names(env$phases))
  expect_match(out, "The fit reported no phase shares", fixed = TRUE)
  expect_false(grepl("Every phase carries", out, fixed = TRUE))
})

test_that(".hm_pass_file() names each pass's file and refuses anything else", {
  expect_identical(.hm_pass_file("first"), "hm-first.rds")
  expect_identical(.hm_pass_file("check"), "hm-check.rds")
  expect_identical(.hm_pass_file("final"), "hm.rds")
  for (bad in list("Final", c("first", "check"), NA_character_, 1, NULL)) {
    expect_error(.hm_pass_file(bad), "PASS must be \"first\", \"check\" or \"final\"", fixed = TRUE)
  }
})

test_that(".hm_pass_dataset() says which data a pass fits, and warns off the data the workflow means", {
  first <- .hm_pass_dataset("first", "imputed_mean")
  expect_match(first, "callout-note", fixed = TRUE)
  expect_match(first, "This pass fits `imputed_mean`", fixed = TRUE)
  for (pass in c("first", "check")) {
    off <- .hm_pass_dataset(pass, "built")
    expect_match(off, "callout-warning", fixed = TRUE)
    expect_match(off, "This pass fits `built`, not `imputed_mean`", fixed = TRUE)
    expect_match(off, "set `DATASET <- \"imputed_mean\"` in the hz job", fixed = TRUE)
  }
  # The final pass pools the multiply imputed data, whatever hz fitted, and names both.
  for (ds in c("built", "imputed_mean")) {
    final <- .hm_pass_dataset("final", ds)
    expect_match(final, "callout-note", fixed = TRUE)
    expect_match(final, "The final pass pools the imputations in `imputed_mi`", fixed = TRUE)
    expect_match(final, paste0("The stage fits are on `", ds, "`"), fixed = TRUE)
  }
  expect_match(.hm_pass_dataset("final", "built", "mi_dead"), "pools the imputations in `mi_dead`", fixed = TRUE)
  expect_error(.hm_pass_dataset("Final", "built"), "PASS must be")
  # IMPUTED NULL: the final pass fits hz's rows and pools nothing.
  unpooled <- .hm_pass_dataset("final", "segments", NULL)
  expect_match(unpooled, "The final pass fits `segments` and pools nothing", fixed = TRUE)
  expect_false(grepl("Rubin", unpooled, fixed = TRUE))
  expect_match(.hm_pass_dataset("first", "imputed_mean", NULL), "This pass fits `imputed_mean`", fixed = TRUE)
  expect_error(.hm_pass_dataset("final", "built", c("a", "b")), "IMPUTED must name one registered dataset")
  expect_error(.hm_pass_dataset("final", "built", NA_character_), "or be NULL")
})

test_that(".bh_ranking() keeps the frequency table's ranking columns, and refuses one without them", {
  freq <- data.frame(phase = "early", variable = "age", n = 3L, pct = 75, mc_error = 2, near_threshold = FALSE,
                     retained = TRUE, extra = 1)
  r <- .bh_ranking(freq, 50, 4L, TRUE)
  expect_identical(names(r$ranking), setdiff(names(freq), "extra"))
  expect_identical(r[c("retain_pct", "n_boot", "complete")], list(retain_pct = 50, n_boot = 4L, complete = TRUE))
  expect_error(.bh_ranking(freq["phase"], 50, 4L, TRUE), "no column variable, n, pct")
})

test_that(".ranking_beside_model() marks each ranked candidate the phase's COVARIATES name", {
  ranking <- data.frame(phase = c("early", "early", "late"), variable = c("x1", "age", "x1"), pct = c(40, 90, 60))
  out <- .ranking_beside_model(ranking, list(early = "x1", late = character(0)))
  expect_identical(out$variable, c("age", "x1", "x1"))
  expect_identical(out$in_model, c(FALSE, TRUE, FALSE))
})

test_that(".check_ranking_data() refuses a ranking from other data, rows or patients than hz's", {
  hz <- list(data = list(list(sha256 = "a")), selection = list(where = NULL, key_hash = "k1"))
  expect_true(.check_ranking_data(hz, hz))
  expect_error(.check_ranking_data(list(data = list(list(sha256 = "b")), selection = list()), hz),
               "bh ranked its candidates on other data than hz fitted: bh read b and hz read a")
  expect_error(.check_ranking_data(list(data = hz$data, selection = list(where = "age >= 18", key_hash = "k1")), hz),
               "other rows than hz fitted: bh's WHERE is age >= 18 and hz's is none")
  # The message shows WHERE as a report may, masked, never the value the contract hides.
  masked <- list(data = hz$data, selection = list(where = "iv_echo < 5", where_shown = "iv_echo < <value>"))
  expect_error(.check_ranking_data(masked, hz))
  err <- tryCatch(.check_ranking_data(masked, hz), error = conditionMessage)
  expect_match(err, "bh's WHERE is iv_echo < <value> and hz's is none", fixed = TRUE)
  expect_no_match(err, "< 5", fixed = TRUE)
  # The same datasets and WHERE over other patients: the key hash decides, and is never printed.
  other <- list(data = hz$data, selection = list(where = NULL, key_hash = "k2"))
  expect_error(.check_ranking_data(other, hz))
  err <- tryCatch(.check_ranking_data(other, hz), error = conditionMessage)
  expect_match(err, "bh ranked its candidates on other patients than hz fitted", fixed = TRUE)
  expect_no_match(err, "k1|k2")
  # A record with no key hash cannot be checked, and says which job to run again.
  expect_error(.check_ranking_data(list(data = hz$data, selection = list(where = NULL)), hz),
               "records no fingerprint of the patients it read.*Run bh's runner again")
  expect_error(.check_ranking_data(hz, list(data = hz$data, selection = list(where = NULL))),
               "records no fingerprint of the patients it read.*Run hz again")
  expect_identical(.where_shown(list(where = "iv_echo < 5", where_shown = "iv_echo < <value>")), "iv_echo < <value>")
  expect_identical(.where_shown(list(where = NULL)), character(0))
  # A WHERE recorded as a call or a list of calls reads as the same text.
  expect_identical(.where_text(quote(age >= 18)), "age >= 18")
  expect_identical(.where_text(list(quote(age >= 18), "male == 1")), c("age >= 18", "male == 1"))
  expect_identical(.where_text(NULL), character(0))
})

test_that(".check_selection_hz() refuses an hm-selection.rds screened on another hz.rds", {
  hz <- list(path = "estimates/dead-hz/hz.rds", role = "hazard-shape-model", sha256 = "h1")
  read_it <- list(artifacts = list(list(path = "datasets/x.csv", sha256 = "d1"), hz))
  expect_true(.check_selection_hz(read_it, hz))
  # hz ran again after hm's selection runner: the same path, another checksum.
  expect_error(.check_selection_hz(read_it, utils::modifyList(hz, list(sha256 = "h2"))),
               "hm-selection.rds was not screened on this hz.rds.*Run hm's selection runner again")
  # Another set's hz.rds.
  expect_error(.check_selection_hz(read_it, utils::modifyList(hz, list(path = "estimates/dead-rf/hz.rds"))),
               "was not screened on this hz.rds")
  expect_error(.check_selection_hz(list(artifacts = list()), hz), "was not screened on this hz.rds")
})

# The tests above are cheap and run everywhere, CRAN included. The rest of this file is among the slowest in a
# CRAN-mode check, so it runs only with NOT_CRAN=true, as on CI and in devtools::test(), to keep
# R CMD check --as-cran under CRAN's 10-minute budget.
testthat::skip_on_cran()

test_that("hm, hp and hs rebuild hz's rows and take its TIME and EVENT", {
  data <- hazard_data()
  root <- hazard_study(data)
  hazard_upstream(root, hazard_lineage(root, where = quote(age >= 18), time = "iv_dead", event = "dead"))
  for (prefix in names(downstream_reads)) {
    env <- hazard_downstream(prefix, root)
    expect_identical(env$d$ccfid, data$ccfid[data$age >= 18], info = prefix)
    expect_identical(env$TIME, "iv_dead", info = prefix)
    expect_identical(env$EVENT, "dead", info = prefix)
    expect_identical(attr(env$job_data$record, "selection")$where, "age >= 18", info = prefix)
  }
})

test_that("a downstream WHERE, TIME or EVENT that differs from hz's stops the job, naming both", {
  root <- hazard_study()
  hazard_upstream(root, hazard_lineage(root, where = quote(age >= 18)))
  for (prefix in names(downstream_reads)) {
    expect_error(hazard_downstream(prefix, root, list(WHERE = quote(age >= 65))),
                 "WHERE here \\(age >= 65\\) differs from the upstream job's \\(age >= 18\\)", info = prefix)
    expect_error(hazard_downstream(prefix, root, list(TIME = "iv_other")),
                 "TIME here \\(iv_other\\) differs from the upstream job's \\(iv_dead\\)", info = prefix)
    expect_error(hazard_downstream(prefix, root, list(EVENT = "other")),
                 "EVENT here \\(other\\) differs from the upstream job's \\(dead\\)", info = prefix)
    # Set to the upstream value, a setting only confirms it.
    expect_silent(hazard_downstream(prefix, root, list(WHERE = quote(age >= 18), TIME = "iv_dead")))
  }
})

test_that("a downstream job stops on an upstream fit saved before the data contract", {
  root <- hazard_study()
  lineage <- hazard_lineage(root)
  lineage$selection <- NULL
  hazard_upstream(root, lineage)
  for (prefix in names(downstream_reads)) {
    expect_error(hazard_downstream(prefix, root), "predates the data contract", info = prefix)
  }
})

test_that("a downstream job passes on the upstream counts and stops on others, naming both", {
  data <- hazard_data()
  root <- hazard_study(data)
  lineage <- hazard_lineage(root, where = quote(age >= 18))
  cc <- hvtiRutilities::cohort_counts(data[data$age >= 18, ], event_col = "dead", time_col = "iv_dead")
  expect_identical(lineage$cohort, cc)
  hazard_upstream(root, lineage)
  for (prefix in names(hazard_cohort_gates)) {
    env <- expect_no_error(hazard_cohort_gate(prefix, root))
    if (prefix != "hp") expect_identical(env$cc, cc, info = prefix)
  }
  # Same rows, but upstream counted one more event: the data changed under it.
  lineage$cohort$n_events <- cc$n_events + 1L
  lineage$cohort$n_censored <- cc$n_censored - 1L
  hazard_upstream(root, lineage)
  for (prefix in names(hazard_cohort_gates)) {
    err <- expect_error(hazard_cohort_gate(prefix, root), info = prefix)
    msg <- conditionMessage(err)
    expect_match(msg, paste0("The upstream job \\(", if (prefix == "hs-setup") "hm" else "hz", "\\.rds\\)"), info = prefix)
    expect_match(msg, sprintf("counted N=%d / events=%d / censored=%d", cc$n, cc$n_events + 1L, cc$n_censored - 1L),
                 fixed = TRUE, info = prefix)
    expect_match(msg, sprintf("this job counts N=%d / events=%d / censored=%d", cc$n, cc$n_events, cc$n_censored),
                 fixed = TRUE, info = prefix)
  }
})

test_that("a downstream job stops on an upstream fit that records no counts", {
  root <- hazard_study()
  lineage <- hazard_lineage(root)
  lineage$cohort <- list(n = lineage$cohort$n)
  hazard_upstream(root, lineage)
  for (prefix in names(hazard_cohort_gates)) {
    expect_error(hazard_cohort_gate(prefix, root), "records no cohort counts", info = prefix)
  }
})

test_that("a downstream job stops on saved counts that are not whole and non-negative", {
  # as.integer() truncates, so a saved n of 3.7 used to pass against a count of 3.
  root <- hazard_study()
  lineage <- hazard_lineage(root)
  bad <- list(fraction = lineage$cohort$n + 0.7, infinite = Inf, negative = -1)
  for (kind in names(bad)) {
    broken <- lineage
    broken$cohort$n <- bad[[kind]]
    hazard_upstream(root, broken)
    for (prefix in names(hazard_cohort_gates)) {
      expect_error(hazard_cohort_gate(prefix, root), "not whole, non-negative numbers \\(n\\)",
                   info = paste(prefix, kind))
    }
  }
})

test_that("hp takes ac on the built data beside hz on the mean-imputed data made from it", {
  root <- hp_mean_chain()
  env <- hazard_downstream("hp", root)
  expect_identical(env$.ac_hz_data, "derived")
  expect_identical(attr(env$job_data$record, "selection")$dataset, "imputed_mean")
  expect_identical(nrow(env$d), nrow(hazard_data()))
})

test_that("hp stops when hz's dataset records no dataset it was made from", {
  root <- hp_mean_chain(parents = NULL)
  expect_error(hazard_downstream("hp", root), "which records no dataset it was made from", fixed = TRUE)
})

test_that("hp stops when hz's dataset was made from another dataset than ac read", {
  data <- hazard_data()
  root <- hp_mean_chain()
  utils::write.csv(data, file.path(hvtiRutilities::study_dir("datasets", root), "other.csv"), row.names = FALSE)
  suppressWarnings(suppressMessages(hvtiRutilities::register_data(root = root, file = "other.csv", dataset = "other",
                                                                  role = "named")))
  hazard_save(list(overall = data.frame(time = 1)), hazard_lineage(root, dataset = "other"),
              hazard_set_path(root, "ac.rds"))
  expect_error(hazard_downstream("hp", root), "ac read `other`, and hz read `imputed_mean`, which was made from `built`",
               fixed = TRUE)
})

test_that("hp stops when the mean-imputed data changed an outcome, though the counts agree", {
  # One death and one censored patient trade outcomes: the counts, rows and
  # patients all match, and only the row check sees it.
  swap <- function(d) {
    i <- c(which(d$dead == 1L)[[1L]], which(d$dead == 0L)[[1L]])
    d$dead[i] <- d$dead[rev(i)]
    d
  }
  root <- hp_mean_chain(alter = swap)
  err <- expect_error(hazard_downstream("hp", root), "do not hold the same patients with the same iv_dead and dead")
  ids <- as.character(hazard_data()$ccfid)
  expect_false(any(vapply(ids, grepl, logical(1L), conditionMessage(err), fixed = TRUE)))
})

test_that("hp stops when the built data changed after ac ran, though the patients and counts agree", {
  # ac's life table is saved; then the built data are rebuilt with one death
  # and one censored patient trading outcomes and registered again, and the
  # mean-imputed data are made from the new version for hz. Both current reads
  # agree with each other, so only the check against ac.rds's record sees it.
  data <- hazard_data()
  root <- hazard_study(data)
  hazard_save(list(overall = data.frame(time = 1)), hazard_lineage(root), hazard_set_path(root, "ac.rds"))
  i <- c(which(data$dead == 1L)[[1L]], which(data$dead == 0L)[[1L]])
  data$dead[i] <- data$dead[rev(i)]
  datasets <- hvtiRutilities::study_dir("datasets", root)
  utils::write.csv(data, file.path(datasets, "built.csv"), row.names = FALSE)
  suppressWarnings(suppressMessages(withr::with_dir(root, hvtiRutilities::update_manifest(dataset = "study"))))
  built <- read_job_data(hvtiRutilities::study_config(root), id_col = "ccfid")$data
  saveRDS(built, file.path(datasets, "imputed_mean.rds"))
  suppressWarnings(suppressMessages(hvtiRutilities::register_data(
    root = root, file = "imputed_mean.rds", dataset = "imputed_mean", role = "named", kind = "combined",
    parents = "study"
  )))
  hazard_save(list(deterministic = list(ok = TRUE)), hazard_lineage(root, dataset = "imputed_mean"),
              hazard_set_path(root, "hz.rds"))
  expect_error(hazard_downstream("hp", root), "The data the ac job read have changed since it ran", fixed = TRUE)
})

test_that("hp stops when hz's mean-imputed data were registered again after hz ran", {
  root <- hp_mean_chain()
  hz <- hazard_lineage(root, dataset = "imputed_mean")
  hz$data[[1L]]$sha256 <- strrep("0", 64L)
  hazard_save(list(deterministic = list(ok = TRUE)), hz, hazard_set_path(root, "hz.rds"))
  expect_error(hazard_downstream("hp", root), "The data the hz job read have changed since it ran", fixed = TRUE)
})

# ---- hz's fits, run as a render runs them --------------------------------------

test_that("hz passes hazard() no control element it ignores (#172)", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("numDeriv")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  env <- hz_fit_run()
  expect_true(all(c("fit_det", "probe_ll", "fit_nc") %in% ls(env)))
  expect_false(any(grepl("with no effect", env$.warnings, fixed = TRUE)))
})

test_that("hz's start probes hold every shape a fixed = \"shapes\" phase fixes (#169)", {
  # hzr_phase() expands the "shapes" shorthand into the phase's shape names when
  # the phase is built (since at least TemporalHazard 1.2.8, the floor hz checks),
  # so `held` sees names, never the literal. Raised by Codex on #256; this holds
  # that expansion to account should it ever stop.
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  withr::local_package("TemporalHazard")
  env <- hz_probe_env()
  env$phases <- list(
    early = hzr_phase("cdf", t_half = 1, nu = 1, m = 1, fixed = "shapes"),
    late  = hzr_phase("g3", tau = 1, gamma = 1, alpha = 1, eta = 1, fixed = "shapes")
  )
  env$theta_names <- hzr_theta_names(env$phases)
  utils::capture.output(hazard_run("hz", "edit-multistart", env))
  expect_identical(env$theta_names[env$free], c("early.log_mu", "late.log_mu"))
  held <- env$theta_names[!env$free]
  at <- match(held, env$theta_names)
  expect_identical(unname(env$probes[, at]), matrix(env$theta0[at], 3L, length(at), byrow = TRUE))
})

# ---- #175: a time of zero or below stops ac and hz at the cohort ---------------

test_that("ac keeps a time of zero and stops on a negative time, naming the fix (#175)", {
  withr::local_package("hvtiRutilities")
  clean <- hazard_data()
  zero <- clean
  zero$iv_dead[1:3] <- 0
  negative <- clean
  negative$iv_dead[4] <- -0.1
  # A death on the day of operation is data, not an error: hz fits it on (0, one day].
  env <- expect_counts_warning(cohort_run("ac", zero))
  expect_identical(env$cc$n, nrow(zero))
  err <- expect_counts_warning(expect_error(cohort_run("ac", negative), "iv_dead has 1 negative time\\(s\\)"))
  expect_match(conditionMessage(err), "Correct them in the dataset build")
})

test_that("hz stops on a censored time of zero or a negative time, and keeps an event at zero (#175)", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  clean <- hazard_data()
  expect_identical(cohort_run("hz", clean)$cc$n, nrow(clean))
  censored <- clean
  censored$iv_dead[which(clean$dead == 0)[1:2]] <- 0
  negative <- clean
  negative$iv_dead[4] <- -0.1
  err <- expect_counts_warning(
    expect_error(cohort_run("hz", censored), "iv_dead has 2 censored time\\(s\\) of exactly zero and 0 negative")
  )
  expect_match(conditionMessage(err), "Correct them in the dataset build")
  expect_counts_warning(
    expect_error(cohort_run("hz", negative), "iv_dead has 0 censored time\\(s\\) of exactly zero and 1 negative")
  )
  # A death at zero is not an error: hz fits it on (0, ONE_DAY] and says so (test-time-zero.R).
  events <- clean
  events$iv_dead[which(clean$dead == 1)[1:2]] <- 0
  expect_counts_warning(expect_warning(env <- cohort_run("hz", events), "2 event\\(s\\) at a iv_dead of exactly zero"))
  expect_identical(sum(env$.zero), 2L)
})

test_that("ZERO_EVENT_TIME fits an event at zero as an exact event there, and the report says either way", {
  # The 2026-12-07 review: interval censoring stays the default, a study choice can bypass it as
  # the SAS jobs hard-coded a death on the table, and the report shows a warning a reader cannot miss.
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  clean <- hazard_data()
  at_zero <- which(clean$dead == 1)[1:2]
  events <- clean
  events$iv_dead[at_zero] <- 0
  run <- function(data, choices = list()) {
    root <- hazard_study(data)
    env <- hazard_env(root)
    cc <- hvtiRutilities::cohort_counts(data, event_col = "dead", time_col = "iv_dead")
    expected <- list(EXPECTED = list(n = cc$n, n_events = cc$n_events, n_censored = cc$n_censored))
    hazard_run("hz", c("set", "edit-study-choices"), env, c(expected, choices))
    env$.out <- utils::capture.output(hazard_run("hz", c("tbl-data", "tbl-cohort", "zero-time-notice"), env))
    env
  }
  half_day <- 0.5 / 365.2425
  expect_counts_warning(expect_warning(env <- run(events, list(ZERO_EVENT_TIME = half_day)), "moved to ZERO_EVENT_TIME"))
  expect_false(any(env$.zero))
  expect_identical(env$.zero_n, 2L)
  expect_equal(env$d$iv_dead[env$d$iv_dead < 1 / 365.2425 & env$d$dead == 1], rep(half_day, 2))
  expect_true(any(grepl("callout-warning", env$.out, fixed = TRUE)))
  expect_true(any(grepl("they are moved to `ZERO_EVENT_TIME`", env$.out, fixed = TRUE)))
  # The default fits them on (0, ONE_DAY], and the callout names the choice that changes it.
  expect_counts_warning(expect_warning(env <- run(events), "2 event\\(s\\) at a iv_dead of exactly zero"))
  expect_identical(sum(env$.zero), 2L)
  expect_true(any(grepl("set `ZERO_EVENT_TIME` in the study choices", env$.out, fixed = TRUE)))
  # No event at zero, no callout.
  env <- run(clean)
  expect_identical(env$.zero_n, 0L)
  expect_false(any(grepl("callout-warning", env$.out, fixed = TRUE)))
  # More than a day is not a time of zero.
  expect_counts_warning(expect_error(run(events, list(ZERO_EVENT_TIME = 2 / 365.2425)), "ZERO_EVENT_TIME must be NULL"))
})

test_that("hz's expected counts are optional, as ac's are, and still stop an unreconciled cohort when given", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  env <- hz_fit_run(last = "tbl-cohort", choices = list(EXPECTED = NULL))
  expect_null(env$EXPECTED)
  expect_identical(env$cc$n, nrow(hazard_data()))
  bad <- list(n = 1L, n_events = 1L, n_censored = 0L)
  expect_error(hz_fit_run(last = "tbl-cohort", choices = list(EXPECTED = bad)), "cohort gate")
})

test_that("hm's first and check passes save files of their own and leave the final hm.rds alone", {
  # The hm workflow plan (2026-12-08): hm is one job rendered as a first pass, a
  # check pass after bh, and a final pass, and only the final pass writes the
  # hm.rds that the hs jobs read.
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("hvtiRlifetables")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  withr::local_package("hvtiRlifetables")
  local_child_chunks()
  data <- hazard_data()
  root <- hazard_study(data)
  # hm in an environment of its own: hs-setup, run after it, flattens COVARIATES.
  env <- hazard_chain_run(root, data, hm_env = new.env(parent = globalenv()))
  final <- hazard_set_path(root, "hm.rds")
  expect_identical(readRDS(final)$pass, "final")
  before <- tools::md5sum(final)
  for (pass in c("first", "check")) {
    env$PASS <- pass
    out <- utils::capture.output(suppressWarnings(
      hazard_run("hm", c("pass", "pass-data", "edit-fit", "edit-reported", "tbl-calibration", "selection", "save"), env)
    ))
    # The chain's hz fits the dataset "study", so each of these passes warns that it is not on imputed_mean.
    expect_true(any(grepl("This pass fits `study`, not `imputed_mean`", out, fixed = TRUE)))
    if (pass == "first") {
      expect_true(any(grepl("not run", out, fixed = TRUE)))
    } else {
      expect_true(any(grepl("Not in this pass: the selection runner's screen", out, fixed = TRUE)))
      expect_false(env$.sel_used)
    }
    saved <- readRDS(hazard_set_path(root, paste0("hm-", pass, ".rds")))
    expect_identical(saved$pass, pass)
    expect_true(any(grepl(paste0("It saves `hm-", pass, ".rds`"), out, fixed = TRUE)))
    expect_true(any(grepl("read only the final pass's `hm.rds`", out, fixed = TRUE)))
    expect_identical(tools::md5sum(final), before)
  }
})

test_that("hm's check pass prints bh's ranking beside its covariates, and refuses one from other rows", {
  skip_if_not_installed("TemporalHazard", minimum_version = "1.2.8")
  skip_if_not_installed("hvtiRlifetables")
  withr::local_package("TemporalHazard")
  withr::local_package("hvtiRutilities")
  withr::local_package("hvtiRlifetables")
  local_child_chunks()
  data <- hazard_data()
  root <- hazard_study(data)
  env <- hazard_chain_run(root, data, hm_env = new.env(parent = globalenv()))
  path <- hazard_set_path(root, "bh-ranking.rds")
  ranking <- .bh_ranking(data.frame(phase = c("early", "late", "late"), variable = c("x1", "age", "male"),
                                    n = c(4L, 3L, 1L), pct = c(100, 75, 25), mc_error = 0, near_threshold = FALSE,
                                    retained = c(TRUE, TRUE, FALSE)), 50, 4L, TRUE)
  run <- function() {
    env$PASS <- "check"
    utils::capture.output(suppressWarnings(hazard_run("hm", c("pass", "bh-ranking"), env)))
  }
  expect_error(run(), "The check pass prints bh's ranking, and there is no bh-ranking.rds")
  hazard_save(ranking, hazard_lineage(root), path)
  out <- run()
  expect_identical(env$.ranking_cap, "bh's ranking over 4 replicates, retained at 50%, beside this pass's covariates")
  # COVARIATES are list(early = "x1", late = c("x1", "age")).
  expect_identical(env$bh_ranking$variable, c("x1", "age", "male"))
  expect_identical(env$bh_ranking$in_model, c(TRUE, TRUE, FALSE))
  # Not in another pass.
  env$PASS <- "first"
  out <- utils::capture.output(hazard_run("hm", "bh-ranking", env))
  expect_true(any(grepl("Not in this pass: `bh`'s ranking", out, fixed = TRUE)))
  # A ranking of other rows is refused.
  hazard_save(ranking, hazard_lineage(root, where = quote(age >= 18)), path)
  expect_error(run(), "bh ranked its candidates on other rows than hz fitted: bh's WHERE is age >= 18 and hz's is none")
})
