# nm: the repeated ordinal template. lm_chunk() in helper-lm.R is generic over a template's source.

# The parameters the synthetic cohort is drawn from, on the fitting scale: cut-points theta_0..theta_2 (grades
# 0..3), coefficients on x1 and x2, the random-intercept SD, and the %decompos early shape. Invented numbers.
nm_truth <- list(theta = c(-1, 0.5, 2), e = c(0.5, -0.8), sigma = 2,
                 shape = c(thalf_log = log(1.5), nu = 1, m = 0))

# A synthetic cohort drawn from the model of the design note's section 3: n patients with 2 to 6 visits at times
# in (0.05, 6], a grade 0..3 at each, a patient random intercept of SD `sigma` (0 drops it), two numeric
# predictors, and g1(t) the density of hzr_decompos() at `shape`.
nm_data <- function(n = 300L, sigma = nm_truth$sigma, shape = nm_truth$shape, seed = 11L) {
  withr::local_seed(seed)
  per <- sample(2:6, n, replace = TRUE)
  id <- rep(seq_len(n), per)
  time <- unlist(lapply(per, function(k) sort(stats::runif(k, 0.05, 6))))
  x1 <- rep(stats::rnorm(n), per)
  x2 <- rep(rep(0:1, length.out = n), per)
  u <- rep(stats::rnorm(n, 0, sigma), per)
  lg <- log(TemporalHazard::hzr_decompos(time, exp(shape[["thalf_log"]]), shape[["nu"]], shape[["m"]])$g)
  lin <- nm_truth$e[[1L]] * x1 + nm_truth$e[[2L]] * x2 + lg + u
  cum <- vapply(nm_truth$theta, function(th) stats::plogis(th + lin), numeric(length(lin)))
  r <- stats::runif(length(lin))
  grade <- rowSums(r > cum)
  data.frame(ccfid = id, time = time, x1 = x1, x2 = x2, grade = as.integer(grade))
}

# The functions the template's nm-helpers chunk defines, in an environment of their own.
nm_helpers <- function() {
  src <- readLines(template_path("nm"), warn = FALSE)
  env <- new.env(parent = globalenv())
  eval(parse(text = lm_chunk(src, "nm-helpers")), envir = env)  # nolint: object_usage_linter.
  env
}

nm_early <- function(estimate = c()) {
  c(as.list(nm_truth$shape), list(estimate = estimate))
}

# Scaffold an nm job in a fresh study holding `data`, work its EDIT: markers and render it.
nm_render_fixture <- function(choices = character(), data = nm_data(n = 120L), key = c("ccfid", "time"),
                              .local_envir = parent.frame()) {
  root <- tempfile("nm-study-")
  withr::defer(unlink(root, recursive = TRUE), envir = .local_envir)
  suppressMessages(hvtiRutilities::study_setup(root, study = "Synthetic nm study", study_tracker_id = 42L, renv = FALSE))
  utils::write.csv(data, file.path(hvtiRutilities::study_dir("datasets", root), "built.csv"), row.names = FALSE)
  suppressMessages(hvtiRutilities::register_data(root = root, file = "built.csv", role = "study",
                                                 population = "Synthetic cohort", key_cols = key))
  job <- add_job("nm", "outcome", "prevalence", root = root)
  lines <- gsub("EDIT:", "REVIEWED:", readLines(job, warn = FALSE), fixed = TRUE)
  defaults <- c('PREDICTORS <- c("x1", "x2")', "EARLY <- list(thalf_log = log(1.5), nu = 1, m = 0, estimate = c())")
  for (replacement in c(defaults, choices)) {
    key <- sub(" .*", "", replacement)
    hit <- which(grepl(paste0("^", key, " <- "), lines))
    stopifnot(length(hit) >= 1L)
    lines[hit[1L]] <- replacement
  }
  writeLines(lines, job)
  quarto::quarto_render(job, execute_dir = dirname(job), quiet = TRUE)
  list(root = root, job = job, output = sub("[.]qmd$", ".html", job))
}

# The SAS macro %decompos's G (capgt) and g (gt), transcribed case by case from its source in the macro library,
# as the test oracle of the design note's section 11.7. It is not the engine's code: the template calls
# TemporalHazard::hzr_decompos().
sas_decompos <- function(time, thalf, nu, m) {
  mm1 <- if (m != 0) -(1 / m) - 1
  num1 <- if (nu != 0) -(1 / nu) - 1
  if (m > 0 && nu > 0) {
    rho <- nu * thalf * (((2^m - 1) / m)^nu)
    bt <- nu * time / rho
    btnu <- 1 + m * bt^(-1 / nu)
    list(G = btnu^(-1 / m), g = btnu^mm1 * bt^num1 / rho)
  } else if (m == 0 && nu > 0) {
    rho <- nu * thalf * log(2)^nu
    bt <- nu * time / rho
    btnu <- bt^(-1 / nu)
    capgt <- exp(-btnu)
    list(G = capgt, g = capgt * bt^num1 / rho)
  } else if (m < 0 && nu > 0) {
    rho <- nu * thalf / ((1 - 2^m)^(-nu) - 1)
    bt <- 1 + nu * time / rho
    btnu <- 1 - bt^(-1 / nu)
    list(G = btnu^(-1 / m), g = -(btnu^mm1) * bt^num1 / (m * rho))
  } else if (m < 0 && nu == 0) {
    rho <- -thalf / log(1 - 2^m)
    bt <- exp(-time / rho)
    btm <- 1 - bt
    list(G = btm^(-1 / m), g = -(btm^mm1) * bt / (m * rho))
  } else if (m > 0 && nu < 0) {
    rho <- -nu * thalf * ((2^m - 1)^nu)
    bt <- -nu * time / rho
    btnu <- 1 + m * bt^(-1 / nu)
    list(G = 1 - btnu^(-1 / m), g = btnu^mm1 * bt^num1 / rho)
  } else if (m == 0 && nu < 0) {
    rho <- -nu * thalf * log(2)^nu
    bt <- -nu * time / rho
    btnu <- bt^(-1 / nu)
    list(G = 1 - exp(-btnu), g = exp(-btnu) * bt^num1 / rho)
  } else {
    stop("undefined in the macro")
  }
}
