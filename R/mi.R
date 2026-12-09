# Helpers for the mi template (inst/templates/00_datasets/mi.qmd), which fills missing values by mean or multiple
# imputation and writes the completed data as a named dataset. They live here, not in the template, so the rules the
# report rests on are tested once rather than copied into each study's job.

# The Nelson-Aalen cumulative hazard at each patient's own follow-up time: the predictor for a survival outcome that
# White and Royston (2009, doi:10.1002/sim.3618) recommend beside the event indicator, rather than the raw time.
# At a time with several events and censorings, the events count first, as in survival::survfit().
.nelson_aalen <- function(time, event) {
  if (!is.numeric(time) || anyNA(time)) stop("The follow-up time must be numeric with no missing value.", call. = FALSE)
  event <- as.logical(event)
  if (anyNA(event)) stop("The event indicator must have no missing value.", call. = FALSE)
  at <- sort(unique(time[event]))
  if (!length(at)) return(rep(0, length(time)))
  deaths <- tabulate(match(time[event], at), length(at))
  at_risk <- length(time) - findInterval(at, sort(time), left.open = TRUE)
  c(0, cumsum(deaths / at_risk))[findInterval(time, at) + 1L]
}

# Which of the columns named for imputation are filled: one with more than `max_missing` of its values missing is left
# out, unless `keep_sparse` names it. One row per column, in the order given.
.mi_screen <- function(d, impute, max_missing, keep_sparse = character()) {
  n_missing <- vapply(d[impute], function(x) sum(is.na(x)), 0L)
  fraction <- if (nrow(d)) n_missing / nrow(d) else rep(0, length(impute))
  over <- fraction > max_missing
  decision <- ifelse(!over, "imputed", ifelse(impute %in% keep_sparse, "imputed (named in KEEP_SPARSE)", "left out"))
  decision[n_missing == 0L] <- "nothing to fill"
  data.frame(variable = impute, missing = unname(n_missing), percent = round(100 * unname(fraction), 1),
             decision = decision, row.names = NULL)
}

# Transform first, then impute (von Hippel 2009, doi:10.1111/j.1467-9531.2009.01217.x): a column a vars action
# derived is imputed itself, never recomputed from its imputed input afterwards. So a derived column that has missing
# values and whose input is imputed must be imputed too; otherwise the job would leave it missing where its input is
# filled, and the only way to complete it would be the passive recomputation this rule forbids.
.mi_check_transforms <- function(actions, d, imputed) {
  acts <- unlist(unname(actions), recursive = FALSE)
  # A single action record is a list whose elements are its fields, so a bare one is wrapped.
  if (!is.null(acts[["action"]])) acts <- list(acts)
  for (act in acts) {
    into <- intersect(act[["into"]], names(d))
    inputs <- intersect(act[["inputs"]], imputed)
    if (!length(into) || !length(inputs)) next
    left <- into[vapply(d[into], anyNA, NA) & !into %in% imputed]
    if (length(left)) {
      stop("`", inputs[[1L]], "` is imputed, and `", left[[1L]], "`, which the vars action ", act[["action"]], "() ",
           "derives from it, has missing values and is not. Add `", left[[1L]], "` to IMPUTE: a transformed column is ",
           "imputed itself, not recomputed from its imputed input.", call. = FALSE)
    }
  }
  invisible(TRUE)
}

# Fill `vars` in `d`, within each level of `group` when it is given. Returns the completed data with one indicator
# column per imputed variable, named with `prefix`, that is TRUE where the value was filled. For multiple imputation
# the data are stacked, `m` completed copies one after the other, numbered in `.imp`, each in the order of `d`.
# Predictors constant within a group cannot inform its draws, and mice would drop them with a warning, so they are
# left out of that group's call.
.mi_impute <- function(d, vars, method, m, maxit, seed, predictors, group = NULL, prefix = "ms_") {
  clash <- intersect(c(paste0(prefix, vars), ".row", ".imp"), names(d))
  if (length(clash)) {
    stop("The data already have ", ngettext(length(clash), "a column", "columns"), " named ", toString(clash),
         ", which this job adds. Rename ", ngettext(length(clash), "it", "them"), " in the build, or drop ",
         ngettext(length(clash), "it", "them"), " there if ", ngettext(length(clash), "it is", "they are"),
         " a SAS missingness flag this job now writes.", call. = FALSE)
  }
  rows <- if (is.null(group)) list(seq_len(nrow(d))) else unname(split(seq_len(nrow(d)), d[[group]], drop = TRUE))
  fits <- list()
  parts <- list()
  for (i in seq_along(rows)) {
    sub <- d[rows[[i]], , drop = FALSE]
    rownames(sub) <- NULL
    if (identical(method, "mean")) {
      fit <- hvtiRimputation::impute_mean(sub, vars = vars, cc_vars = vars)
      part <- hvtiRimputation::imputed_data(fit)
      part <- cbind(part, hvtiRimputation::imputation_indicators(fit, prefix = prefix))
      part$.row <- rows[[i]]
    } else {
      use <- predictors[vapply(sub[predictors], function(x) length(unique(x)) > 1L, NA)]
      fit <- hvtiRimputation::impute_multiple(
        sub, vars = vars, m = m, cc_vars = vars, maxit = maxit, seed = seed, predictors = use,
        method = if (identical(method, "rf")) stats::setNames(rep("rf", length(vars)), vars)
      )
      long <- hvtiRimputation::imputed_data(fit, imputation = "long")
      flags <- hvtiRimputation::imputation_indicators(fit, prefix = prefix)[long$.id, , drop = FALSE]
      part <- cbind(long[setdiff(names(long), ".id")], flags)
      part$.row <- rows[[i]][long$.id]
    }
    fits[[i]] <- fit
    parts[[i]] <- part
  }
  out <- do.call(rbind, parts)
  out <- out[if (identical(method, "mean")) order(out$.row) else order(out$.imp, out$.row), , drop = FALSE]
  out$.row <- NULL
  rownames(out) <- NULL
  if (!identical(method, "mean")) out <- out[c(setdiff(names(out), ".imp"), ".imp")]
  list(data = out, fits = fits)
}

# The completed data must keep every observed value and fill every missing one of the imputed columns, in each of the
# `m` copies. A check of the result, not of the code path, so it holds whatever the imputation package does.
.mi_check_completed <- function(before, after, vars, m = 1L) {
  n <- nrow(before)
  if (nrow(after) != n * m) {
    stop("The completed data have ", nrow(after), " rows, not ", n, " rows times ", m, " imputation(s).", call. = FALSE)
  }
  if (".imp" %in% names(after) && !identical(sort(unique(after$.imp)), seq_len(m))) {
    stop("The completed data hold imputations ", toString(sort(unique(after$.imp))), ", not 1 to ", m, ".", call. = FALSE)
  }
  for (v in vars) {
    was <- rep(before[[v]], times = m)
    now <- after[[v]]
    seen <- !is.na(was)
    if (anyNA(now)) stop("`", v, "` still has missing values after imputation.", call. = FALSE)
    if (!identical(as.character(now[seen]), as.character(was[seen]))) {
      stop("Imputation changed observed values of `", v, "`.", call. = FALSE)
    }
  }
  invisible(TRUE)
}
