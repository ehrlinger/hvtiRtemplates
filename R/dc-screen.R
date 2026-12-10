# The screening checks of dc-general: each candidate variable against a binary
# group, usually the treatment a propensity model will predict, before any of
# them goes to a bootstrap or a model.

# GROUP and the screening thresholds, checked where the settings are. GROUP is
# NULL, no screen, or one column that is not also screened.
.dc_screen_choices <- function(group, sparse_n, missing_pct, surrogate_c, screened) {
  if (is.null(group)) return(invisible(NULL))
  if (!is.character(group) || length(group) != 1L || is.na(group) || !nzchar(group)) {
    stop("GROUP must be NULL or a single column name.", call. = FALSE)
  }
  if (group %in% screened) {
    stop("GROUP (", group, ") is also listed in CATEGORICAL or CONTINUOUS. A variable is not screened against ",
         "itself: take it out of those lists.", call. = FALSE)
  }
  number <- function(x, lo, hi) is.numeric(x) && length(x) == 1L && !is.na(x) && x >= lo && x <= hi
  if (!number(sparse_n, 1, Inf)) stop("SPARSE_N must be a single count of 1 or more.", call. = FALSE)
  if (!number(missing_pct, 0, 100)) stop("MISSING_PCT must be a single percent from 0 to 100.", call. = FALSE)
  if (!number(surrogate_c, 0.5, 1)) stop("SURROGATE_C must be a single C-statistic from 0.5 to 1.", call. = FALSE)
  invisible(group)
}

# The concordance of a score with a 0/1 outcome, ties counted half, from the
# Mann-Whitney statistic. NA when either outcome has no row.
.dc_screen_c <- function(score, y) {
  n1 <- sum(y == 1L)
  n0 <- sum(y == 0L)
  if (!n1 || !n0) return(NA_real_)
  r <- rank(score)
  (sum(r[y == 1L]) - n1 * (n1 + 1) / 2) / (n1 * n0)
}

# One row per variable: how well it is populated overall and in each group,
# how many values it takes, its smallest crosstab cell against the group, how
# nearly it alone separates the groups, and the flags those raise. `categorical`
# and `continuous` are lists of character vectors named by section, as the job's
# study choices give them.
.dc_screen <- function(data, group, categorical, continuous, sparse_n = 5, missing_pct = 30, surrogate_c = 0.9) {
  g <- data[[group]]
  levels <- sort(unique(g[!is.na(g)]))
  if (length(levels) != 2L) {
    stop("GROUP (", group, ") must take exactly two values; it takes ", length(levels), ".", call. = FALSE)
  }
  keep <- !is.na(g)
  y <- as.integer(g[keep] == levels[[2L]])
  labels <- as.character(levels)

  vars <- rbind(
    .dc_screen_vars(categorical, "categorical"),
    .dc_screen_vars(continuous, "continuous")
  )
  rows <- lapply(seq_len(nrow(vars)), function(i) {
    v <- vars$variable[[i]]
    x <- data[[v]]
    xg <- x[keep]
    seen <- !is.na(xg)
    miss <- c(sum(is.na(x)), vapply(0:1, function(k) sum(is.na(xg[y == k])), integer(1L)))
    size <- c(length(x), sum(y == 0L), sum(y == 1L))
    pct <- ifelse(size > 0L, 100 * miss / size, NA_real_)
    # Values are counted on the rows a model of GROUP can use, those with GROUP known, as the crosstab and the
    # C-statistic are: a variable constant on those rows carries nothing, whatever the others hold.
    distinct <- length(unique(xg[seen]))
    categorical <- vars$kind[[i]] == "categorical"
    smallest <- if (categorical && any(seen)) {
      min(table(factor(xg[seen]), factor(y[seen], levels = 0:1)))
    } else {
      NA_integer_
    }
    c_stat <- if (distinct >= 2L && length(unique(y[seen])) == 2L) {
      # A continuous variable is scored by its own value, in whichever direction separates. A categorical one
      # is scored by its value's share of the second group, after pooling the values fewer than sparse_n
      # patients hold into one: a value seen once or twice would otherwise score its own patients' groups, and
      # many such values would add up to a separation that is only noise. The C is apparent, in-sample, so it
      # is a screen for a question, not an estimate of discrimination.
      if (categorical) {
        .dc_screen_c(.dc_screen_pooled_share(as.character(xg[seen]), y[seen], sparse_n), y[seen])
      } else {
        c1 <- .dc_screen_c(xg[seen], y[seen])
        max(c1, 1 - c1)
      }
    } else {
      NA_real_
    }
    flags <- c(
      if (distinct == 0L) "empty",
      if (distinct == 1L) "single value",
      if (distinct > 0L && any(miss[2:3] == size[2:3] & size[2:3] > 0L)) "unpopulated in a group",
      # The threshold applies to each group, unrounded; the overall rate also counts rows with GROUP
      # missing, and is shown but not flagged.
      if (any(pct[2:3] > missing_pct, na.rm = TRUE)) paste0("over ", missing_pct, "% missing in a group"),
      if (!is.na(smallest) && distinct >= 2L && smallest < sparse_n) "sparse",
      if (!is.na(c_stat) && c_stat >= surrogate_c) "surrogate?"
    )
    data.frame(
      section = vars$section[[i]], variable = v, kind = vars$kind[[i]], values = distinct,
      missing = sprintf("%d (%.1f%%)", miss[[1L]], pct[[1L]]),
      missing_0 = if (is.na(pct[[2L]])) "" else sprintf("%.1f%%", pct[[2L]]),
      missing_1 = if (is.na(pct[[3L]])) "" else sprintf("%.1f%%", pct[[3L]]),
      smallest_cell = smallest, c = round(c_stat, 3), flags = paste(flags, collapse = "; "),
      stringsAsFactors = FALSE
    )
  })
  table <- if (length(rows)) do.call(rbind, rows) else data.frame()
  if (nrow(table)) {
    names(table)[names(table) == "missing_0"] <- paste0("missing, ", group, " = ", labels[[1L]])
    names(table)[names(table) == "missing_1"] <- paste0("missing, ", group, " = ", labels[[2L]])
  }
  list(table = table, levels = labels, n = c(sum(y == 0L), sum(y == 1L)), group_missing = sum(!keep))
}

# Each patient's share of the second group among the patients holding the same value, with the values
# fewer than min_n patients hold pooled into one.
.dc_screen_pooled_share <- function(x, y, min_n) {
  n <- stats::ave(y, x, FUN = length)
  # Every real value gains a prefix, so the pooled group cannot share a name with one.
  pooled <- ifelse(n < min_n, "rare", paste0("value=", x))
  stats::ave(y, pooled)
}

.dc_screen_vars <- function(groups, kind) {
  if (!length(unlist(groups, use.names = FALSE))) return(data.frame(section = character(), variable = character(), kind = character()))
  data.frame(
    section = rep(names(groups), lengths(groups)),
    variable = unlist(groups, use.names = FALSE),
    kind = kind,
    stringsAsFactors = FALSE
  )
}
