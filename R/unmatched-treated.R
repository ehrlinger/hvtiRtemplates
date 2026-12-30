# The treated patients a match kept beside the ones it left out, for cm-match's "Who was left out" table. The match
# estimates the effect in the patients it kept, so the ones it dropped say whom the estimate may not describe.

# The fewest patients with a value before a group's variable is described. Below it a mean is close to one patient's own
# value. It is a rule for the group, not the cell: a count of 1 within a larger group is shown, as bd shows its small
# cells.
.unmatched_min <- 5L

# `d` holds the scored patients, one row each, with `match` (1 matched, 0 not) and `ps`; `treated` marks the treated ones,
# the only ones described. `covariates` are the propensity model's terms, typed on every row of `d`, as ps_match() types
# them for the balance table. Returns one row per variable, or per level of a categorical one, as text to print.
.unmatched_treated <- function(d, treated, covariates) {
  out <- d$match[treated] == 0L
  n <- c(sum(!out), sum(out))
  heads <- c("Variable", paste0(c("Matched", "Unmatched"), " (n = ", n, ")"), "Std. difference")
  if (n[2L] == 0L) return(stats::setNames(data.frame("Every treated patient was matched", "", "", ""), heads))
  rows <- list(c("Propensity score", .mean_sd(d$ps[treated], out, 2L), .unmatched_smd(d$ps[treated], out, "gaussian_cols")))
  for (v in covariates) {
    all_x <- d[[v]]
    x <- all_x[treated]
    if (is.logical(all_x) || (is.numeric(all_x) && all(all_x %in% c(0, 1, NA)))) {
      rows <- c(rows, list(c(v, .count_pct(x == 1, out), .unmatched_smd(as.integer(x), out, "binary_cols"))))
    } else if (is.numeric(all_x)) {
      rows <- c(rows, list(c(v, .mean_sd(x, out, 1L), .unmatched_smd(x, out, "gaussian_cols"))))
    } else {
      # factor() drops the unused levels, and a missing value held as a level of its own.
      x <- factor(x)
      # One standardized difference for the variable, on its first row. Its size only, as in the balance table:
      # ps_stddiff() signs two levels by the last one, which is not the row it is printed on, and gives more than two
      # no direction.
      smd <- .unmatched_smd(x, out, "categorical_cols")
      rows <- c(rows, lapply(seq_along(levels(x)), function(i) {
        c(paste0(v, ": ", levels(x)[i]), .count_pct(x == levels(x)[i], out), if (i == 1L) smd else "")
      }))
    }
  }
  stats::setNames(as.data.frame(do.call(rbind, rows)), heads)
}

# `describe` of the values of `x` in the matched and then the unmatched, with any missing values counted.
.by_matched <- function(x, out, describe) {
  vapply(split(x, factor(out, c(FALSE, TRUE))), function(v) {
    ok <- v[!is.na(v)]
    paste0(if (length(ok) < .unmatched_min) paste("fewer than", .unmatched_min) else describe(ok),
           if (length(ok) < length(v)) paste0(", ", length(v) - length(ok), " missing"))
  }, "", USE.NAMES = FALSE)
}

# "mean (SD)", to at least `digits` decimals and to enough for two figures of a small SD.
.mean_sd <- function(x, out, digits) {
  s <- stats::sd(x, na.rm = TRUE)
  if (is.finite(s) && s > 0) digits <- max(digits, ceiling(-log10(s)) + 1L)
  .by_matched(x, out, function(v) {
    f <- formatC(c(mean(v), stats::sd(v)), format = "f", digits = digits)
    paste0(f[1L], " (", f[2L], ")")
  })
}

# "n (%)" of the TRUE values of `x`.
.count_pct <- function(x, out) {
  .by_matched(x, out, function(v) paste0(sum(v), " (", formatC(100 * mean(v), format = "f", digits = 0L), "%)"))
}

# Unmatched minus matched, by the form ps_stddiff() uses for the variable's type; for a categorical variable, the size
# alone. It has no value when a group is too small to describe, when the groups share too few levels, or when neither
# varies and they differ. ps_stddiff() warns of the second under the name `x`, which no reader would know, so the table
# says it instead.
.unmatched_smd <- function(x, out, type) {
  ok <- !is.na(x)
  if (min(sum(ok & !out), sum(ok & out)) < .unmatched_min) return("not estimable")
  smd <- if (length(unique(x[ok])) == 1L) {
    0
  } else {
    args <- list(data.frame(x = x, out = out), treatment_col = "out", treated_level = TRUE)
    args[[type]] <- "x"
    suppressWarnings(do.call(hvtiRpropensity::ps_stddiff, args))$tables$stddiff$stddiff[1L]
  }
  if (type == "categorical_cols") smd <- abs(smd)
  if (is.finite(smd)) formatC(smd, format = "f", digits = 3L) else "not estimable"
}
