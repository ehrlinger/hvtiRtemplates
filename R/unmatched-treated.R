# The treated patients a match kept beside the ones it left out, for cm-match's "Who was left out" table. The match
# estimates the effect in the patients it kept, so the ones it dropped say whom the estimate does not describe.

# The fewest patients in a group before it is described. Below it a mean is close to one patient's own value, and it
# says little about the group.
.unmatched_min <- 5L

# `treated` holds the scored treated patients, one row each, with `match` (1 matched, 0 not) and `ps`. `covariates` are
# the propensity model's terms. Returns one row per variable, or per level of a categorical one, as text to print.
.unmatched_treated <- function(treated, covariates) {
  out <- treated$match == 0L
  n <- c(sum(!out), sum(out))
  heads <- c("Variable", paste0(c("Matched", "Unmatched"), " (n = ", n, ")"), "Std. difference")
  if (n[2L] == 0L || min(n) < .unmatched_min) {
    why <- if (n[2L] == 0L) {
      "Every treated patient was matched"
    } else {
      paste("Not described: fewer than", .unmatched_min, "patients in a group")
    }
    return(stats::setNames(data.frame(why, "", "", ""), heads))
  }
  rows <- list(c("Propensity score", .mean_sd(treated$ps, out, 2L), .unmatched_smd(treated$ps, out, "gaussian_cols")))
  for (v in covariates) {
    x <- treated[[v]]
    if (is.logical(x) || (is.numeric(x) && all(x %in% c(0, 1, NA)))) {
      rows <- c(rows, list(c(v, .count_pct(x == 1, out), .unmatched_smd(as.integer(x), out, "binary_cols"))))
    } else if (is.numeric(x)) {
      rows <- c(rows, list(c(v, .mean_sd(x, out, 1L), .unmatched_smd(x, out, "gaussian_cols"))))
    } else {
      x <- as.factor(x)
      # A categorical variable has one standardized difference, over its levels together: on its first row.
      smd <- .unmatched_smd(x, out, "categorical_cols")
      lv <- levels(droplevels(x))
      rows <- c(rows, lapply(seq_along(lv), function(i) {
        c(paste0(v, ": ", lv[i]), .count_pct(x == lv[i], out), if (i == 1L) smd else "")
      }))
    }
  }
  stats::setNames(as.data.frame(do.call(rbind, rows)), heads)
}

# "mean (SD)" of `x` in the matched, then the unmatched, with any missing values counted.
.mean_sd <- function(x, out, digits) {
  vapply(split(x, factor(out, c(FALSE, TRUE))), function(v) {
    f <- formatC(c(mean(v, na.rm = TRUE), stats::sd(v, na.rm = TRUE)), format = "f", digits = digits)
    paste0(f[1L], " (", f[2L], ")", .n_missing(v))
  }, "", USE.NAMES = FALSE)
}

# "n (%)" of the TRUE values of `x`, in the matched and then the unmatched.
.count_pct <- function(x, out) {
  vapply(split(x, factor(out, c(FALSE, TRUE))), function(v) {
    paste0(sum(v, na.rm = TRUE), " (", formatC(100 * mean(v, na.rm = TRUE), format = "f", digits = 0L), "%)", .n_missing(v))
  }, "", USE.NAMES = FALSE)
}

.n_missing <- function(v) if (anyNA(v)) paste0(", ", sum(is.na(v)), " missing") else ""

# Unmatched minus matched, by the form ps_stddiff() uses for the variable's type. It has no value when the groups share
# too few levels, or do not vary; ps_stddiff() warns of the first under the name `x`, which no reader would know, so the
# table says it instead.
.unmatched_smd <- function(x, out, type) {
  args <- list(data.frame(x = x, out = out), treatment_col = "out", treated_level = TRUE)
  args[[type]] <- "x"
  smd <- suppressWarnings(do.call(hvtiRpropensity::ps_stddiff, args))$tables$stddiff$stddiff[1L]
  if (is.finite(smd)) formatC(smd, format = "f", digits = 3L) else "not estimable"
}
