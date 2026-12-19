# Repeated ordinal family: nm, an ordinal grade measured at repeated visits.
# It reads the nb family's echo series (nb_register_echo(), wrapped so the
# name is looked up at render time, as family-mm.R does) and adds a grade of
# valve regurgitation, 0 to 3, at each echo, registered as "echo_grade".
#
# The grade is simulated from the model the job fits: a cumulative logit with
# a patient random intercept (SD 1.5) and an early %decompos shape (half-time
# 1 year, nu 1, m 0) entering as log g1(t). History of heart failure raises
# the grade, so its coefficient comes out negative on the job's scale, where a
# positive coefficient means less of the outcome. Every number is simulated;
# no study appears here.

nm_register_grade <- function(root, job) {
  nb_register_echo(root, job)
  dir <- hvtiRutilities::study_dir("datasets", root)
  if (file.exists(file.path(dir, "echo_grade.rds"))) return(invisible())
  echo <- readRDS(file.path(dir, "echo.rds"))
  withr::with_seed(20261219, {
    ids <- unique(echo$patient_id)
    u <- stats::rnorm(length(ids), 0, 1.5)[match(echo$patient_id, ids)]
    log_g <- log(TemporalHazard::hzr_decompos(echo$iv_echo, 1, 1, 0)$g)
    lin <- 0.03 * (echo$age - 60) - 0.8 * echo$hx_chf + log_g + u
    cum <- vapply(c(-0.5, 1, 2.5), function(th) stats::plogis(th + lin), numeric(nrow(echo)))
    grade <- as.integer(rowSums(stats::runif(nrow(echo)) > cum))
  })
  echo$mr_grade <- grade
  attr(echo$mr_grade, "label") <- "Regurgitation grade at the echocardiogram (0 to 3)"
  saveRDS(echo, file.path(dir, "echo_grade.rds"))
  invisible(utils::capture.output(suppressMessages(hvtiRutilities::register_data(
    root = root, file = "echo_grade.rds", dataset = "echo_grade", role = "named",
    population = "Synthetic echocardiography series with a regurgitation grade, one row per visit"
  ))))
}

gallery_family(
  "nm",
  jobs = list(
    "nm" = list(subject = "mr", type = "prevalence", prepare = function(root, job) nm_register_grade(root, job), choices = list(
      "^DATASET <- \"built\"$" = "DATASET <- \"echo_grade\"",
      "^ID <- \"ccfid\"$" = "ID <- \"patient_id\"",
      "^OUTCOME <- " = "OUTCOME <- \"mr_grade\"",
      "^TIME <- \"time\"$" = "TIME <- \"iv_echo\"",
      "^PREDICTORS <- " = "PREDICTORS <- c(\"age\", \"hx_chf\")",
      "^PREDICT_AT <- NULL$" = "PREDICT_AT <- list(list(age = 60, hx_chf = 0), list(age = 60, hx_chf = 1))"
    ))
  )
)
