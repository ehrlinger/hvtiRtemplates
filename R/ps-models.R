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
    # The patients each fit analyzed: a fit drops a row missing any of its covariates, so a saturated model can
    # rest on fewer patients than the parsimonious one.
    n <- vapply(fits[[nm]]$models, function(m) as.integer(stats::nobs(m)), integer(1L))
    if (length(n) != nrow(a)) stop("The ", nm, " model's association table and its fits disagree.", call. = FALSE)
    out <- data.frame(model = nm, covariates = length(covariates[[nm]]), imputation = imputation, n = n, c = a$c)
    if (nrow(a) > 1L) {
      out <- rbind(out, data.frame(model = nm, covariates = length(covariates[[nm]]), imputation = "mean",
                                   n = NA_integer_, c = mean(a$c)))
    }
    out
  })
  out <- do.call(rbind, rows)
  rownames(out) <- NULL
  out
}

# The two models' study choices, checked where the settings are, before any
# data are read: SATURATED names each added covariate once and none already in
# the model, and SCORE_MODEL is "saturated", "parsimonious" or, in a draft,
# NULL. Returns the model whose score is saved, NULL while it is not chosen.
.ps_model_choices <- function(saturated, predictors, treatment, score_model, strict = .strict_render()) {
  if (!is.character(saturated) || anyNA(saturated) || anyDuplicated(saturated) ||
        length(intersect(saturated, c(predictors, treatment)))) {
    stop("SATURATED must name each added covariate once, and none already in PREDICTORS or TREATMENT.", call. = FALSE)
  }
  if (is.null(score_model)) {
    if (strict) {
      stop("SCORE_MODEL is not set. A final render needs it: render a draft, read the C-statistics of the two ",
           "models, and set SCORE_MODEL to \"saturated\" or \"parsimonious\".", call. = FALSE)
    }
    return(NULL)
  }
  if (!is.character(score_model) || length(score_model) != 1L || !score_model %in% c("saturated", "parsimonious")) {
    stop("SCORE_MODEL must be \"saturated\" or \"parsimonious\".", call. = FALSE)
  }
  if (identical(score_model, "saturated") && !length(saturated)) {
    stop("SCORE_MODEL is \"saturated\" and SATURATED names no covariate, so there is no saturated model. Name its ",
         "added covariates in SATURATED, or set SCORE_MODEL <- \"parsimonious\".", call. = FALSE)
  }
  score_model
}

# Whether the models' fits analyzed different patients in any imputation: the
# C-statistics then compare cohorts as well as covariates.
.ps_models_differ_in_n <- function(c_table) {
  rows <- c_table[c_table$imputation != "mean" | is.na(c_table$imputation), , drop = FALSE]
  key <- ifelse(is.na(rows$imputation), "", rows$imputation)
  any(vapply(split(rows$n, key), function(n) length(unique(n)) > 1L, logical(1L)))
}
