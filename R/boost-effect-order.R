# The predictors nb-boostmtree_explain draws partial effects for when
# EFFECT_VARIABLES is NULL: the first `n` of every predictor in `vimp`, best
# first.
#
# `vimp` is importance from ggBoostedTrees, one row per predictor, component
# (`main` or `interaction`, the predictor's interaction with time) and response
# component. Pooled over runs against shadow covariates (gg_boost_vimp() on a
# list of runs), a predictor is ranked by the largest share of runs in which
# any of its effects cleared that run's noise band, then by its largest median
# importance. A single run with no shadows has no band, so a predictor is
# ranked by its largest importance alone. Either way the time interaction
# counts as much as the main effect: ranking on main effects alone left out a
# predictor whose only signal was its interaction with time, which cleared its
# band in every run, and drew six whose main effects sat inside the noise.
# Ties fall back to the predictor's name, so the pick is the same every render.
.boost_effect_order <- function(vimp, n = 6L) {
  pooled <- "share" %in% names(vimp)
  score <- if (pooled) vimp$median_importance else vimp$importance
  variable <- as.character(vimp$variable)
  best <- function(x) if (all(is.na(x))) -Inf else max(x, na.rm = TRUE)
  vars <- sort(unique(variable))
  importance <- vapply(vars, function(v) best(score[variable == v]), numeric(1))
  share <- if (pooled) vapply(vars, function(v) best(vimp$share[variable == v]), numeric(1)) else rep(0, length(vars))
  utils::head(vars[order(-share, -importance, vars)], n)
}
