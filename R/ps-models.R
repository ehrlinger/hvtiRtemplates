# The parsimonious and saturated propensity models of lm-propensity_binary.
# The group fits both on the imputed data and compares their C-statistics
# before choosing which score to match on.

# The C-statistic of each fitted model, one row per imputation, and with
# several imputations a row with their mean. `fits` and `covariates` are lists
# named by model; a NULL fit, a model not fitted, is left out.
.ps_model_c <- function(fits, covariates) {
  fits <- Filter(Negate(is.null), fits)
  rows <- lapply(names(fits), function(nm) {
    a <- fits[[nm]]$tables$association
    if (!is.data.frame(a) || !"c" %in% names(a) || !nrow(a)) {
      stop("The ", nm, " model has no association table with a c column.", call. = FALSE)
    }
    imputation <- if ("imputation" %in% names(a)) as.character(a$imputation) else rep(NA_character_, nrow(a))
    out <- data.frame(model = nm, covariates = length(covariates[[nm]]), imputation = imputation, c = a$c)
    if (nrow(a) > 1L) {
      out <- rbind(out, data.frame(model = nm, covariates = length(covariates[[nm]]), imputation = "mean",
                                   c = mean(a$c)))
    }
    out
  })
  out <- do.call(rbind, rows)
  rownames(out) <- NULL
  out
}

# Which model's score is saved: SCORE_MODEL, which has no default. NULL is
# a job that has not chosen yet; "saturated" needs SATURATED to name a
# covariate, or there is no saturated model to take.
.ps_score_model <- function(score_model, saturated) {
  if (is.null(score_model)) return(NULL)
  if (!is.character(score_model) || length(score_model) != 1L || !score_model %in% c("saturated", "parsimonious")) {
    stop("SCORE_MODEL must be \"saturated\" or \"parsimonious\".", call. = FALSE)
  }
  if (identical(score_model, "saturated") && !length(saturated)) {
    stop("SCORE_MODEL is \"saturated\" and SATURATED names no covariate, so there is no saturated model. Name its ",
         "added covariates in SATURATED, or set SCORE_MODEL <- \"parsimonious\".", call. = FALSE)
  }
  score_model
}
