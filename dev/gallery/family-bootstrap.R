# Bootstrap variable selection family: bl (logistic), br (linear) and bc (Cox).
# bh, the multiphase hazard screen, is a step of the hm workflow and renders
# with it, in family-hazard.R; it uses bootstrap_run() from here. These
# templates REPORT on a screen; they do not run one. add_job() writes each
# report's companion runner beside it, <prefix>.<subject>.<type>.runner.R,
# and each job's prepare() works that
# runner as a study author would: it sets the runner's study choices
# (FINISHED <- TRUE among them), runs it with Rscript from inside the study,
# and leaves the bag where the report reads it, under the job's own set in
# estimates/. The runner reads its rows through read_job_data() and records
# the selection in the bag, which the report prints. A real screen is a
# thousand replicates over a hundred or more candidates and runs for hours;
# these run in minutes at most, so every frequency below carries a
# Monte-Carlo error of several points.
#
# bc screens death, as family-00-survival.R redraws it: an early phase
# carried by age, creatinine and heart failure, and a constant phase carried
# by age, heart failure, ejection fraction and diabetes. This family adds the
# two outcomes the other screens need, each with known drivers so a reader can
# check the frequencies against the truth:
#   vent       prolonged ventilation: age, heart failure, LV ejection fraction;
#   icu_hours  hours in intensive care: age, heart failure, diabetes.
# Not los: family-rf.R draws its own los, and a later family's column silently
# replaces an earlier one's of the same name.

# ---- Outcomes ----------------------------------------------------------------
bootstrap_columns <- function(d) {
  n <- nrow(d)
  withr::with_seed(20260930, {
    d$vent <- stats::rbinom(n, 1L, stats::plogis(-1.6 + 0.05 * (d$age - 58) + 0.9 * d$hx_chf - 0.04 * (d$lvef - 55)))
    d$icu_hours <- round(pmax(4, 24 + 0.6 * (d$age - 58) + 14 * d$hx_chf + 10 * d$hx_dm + stats::rnorm(n, 0, 18)))
  })
  attr(d$vent, "label") <- "Prolonged ventilation"
  attr(d$icu_hours, "label") <- "Hours in intensive care"
  d
}

# ---- The runner --------------------------------------------------------------
# The candidate pools: the true drivers of each outcome among a few that drive
# nothing, so the frequencies separate. creat_pr is missing for 8% of the
# cohort; boot_select()'s fitters drop those rows per replicate.
bootstrap_pool <- c("age", "female", "bmi", "hx_chf", "hx_dm", "nyha_pr", "lvef", "plvmassi")
bootstrap_death_pool <- c("age", "hx_chf", "lvef", "hx_dm", "creat_pr", "female", "bmi", "plvmassi")

r_vector <- function(x) paste0("c(", paste0("\"", x, "\"", collapse = ", "), ")")

# The runner add_job() wrote beside a report.
bootstrap_runner <- function(job) sub("[.]qmd$", ".runner.R", job)

# Run a runner as its header says to: with Rscript, from inside the study.
# `env` adds environment variables to that one run. Stops with the runner's
# own last lines when it fails.
bootstrap_run <- function(runner, env = character()) {
  out <- withr::with_dir(dirname(runner), suppressWarnings(system2(
    file.path(R.home("bin"), "Rscript"), shQuote(basename(runner)), stdout = TRUE, stderr = TRUE, env = env
  )))
  status <- attr(out, "status")
  if (!is.null(status) && status != 0L) {
    stop(basename(runner), " failed:\n", paste(utils::tail(out, 15L), collapse = "\n"), call. = FALSE)
  }
  invisible(out)
}

# The runner's study choices common to bl, br and bc: finished, the cohort's
# identifier, the pool, and a small run.
bootstrap_runner_choices <- function(pool, n_rep, seed) {
  list(
    "^FINISHED <- FALSE$" = "FINISHED <- TRUE",
    "^POOL <- c\\(\"age\", \"female\"\\)$" = paste("POOL <-", r_vector(pool)),
    "^ID <- \"ccfid\"$" = "ID <- \"patient_id\"",
    "^N_REP <- 1000$" = sprintf("N_REP <- %d", n_rep),
    "^SEED <- 20260101$" = sprintf("SEED <- %d", seed)
  )
}

# A boot_select() screen, as the bl, br and bc runners make it: one run, one
# file, <BOOT_PREFIX>.rds under the template's default prefix.
bootstrap_select <- function(choices) {
  force(choices)
  function(root, job) {
    runner <- bootstrap_runner(job)
    set_choices(runner, choices)
    bootstrap_run(runner)
  }
}

# The choices a boot_select() report needs: the run's size, and a cluster
# naming terms the screen carries. A member no replicate selected is refused
# rather than reported as 0%, so each cluster names drivers.
bootstrap_choices <- function(n_rep, cluster) {
  list(
    "^EXPECT_BOOT <- " = sprintf("EXPECT_BOOT <- %dL   # Demo: boot_select(n_rep = %d)", n_rep, n_rep),
    "^  Age = c\\(\"age\", \"ln_age\"\\)$" = cluster
  )
}

# ---- The jobs ----------------------------------------------------------------
gallery_family(
  "bootstrap",
  columns = bootstrap_columns,
  jobs = list(
    bl = list(
      subject = "vent", type = "boot",
      prepare = bootstrap_select(c(bootstrap_runner_choices(bootstrap_pool, 100L, 101L),
                                   list("^OUTCOME <- \"outcome\"$" = "OUTCOME <- \"vent\""))),
      choices = bootstrap_choices(100L, "  Heart = c(\"hx_chf\", \"lvef\")")
    ),
    br = list(
      subject = "icu", type = "boot",
      prepare = bootstrap_select(c(bootstrap_runner_choices(bootstrap_pool, 100L, 102L),
                                   list("^OUTCOME <- \"outcome\"$" = "OUTCOME <- \"icu_hours\""))),
      choices = bootstrap_choices(100L, "  History = c(\"hx_chf\", \"hx_dm\")")
    ),
    # A Cox model has no intercept, so the runner's BASE names a screened
    # term. Age is selected in every replicate, so its default "age" stands
    # in; its row leaves the frequency table, and the SD check watches it.
    # TIME and EVENT default to iv_dead and dead already.
    bc = list(
      subject = "dead", type = "boot",
      prepare = bootstrap_select(bootstrap_runner_choices(bootstrap_death_pool, 100L, 103L)),
      choices = bootstrap_choices(100L, "  Heart = c(\"hx_chf\", \"lvef\")")
    )
  )
)
