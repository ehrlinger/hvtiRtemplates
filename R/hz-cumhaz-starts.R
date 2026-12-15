# hz's Shape C start (#832): the PROC HAZARD "Systematic Method of Proceedure"
# reading of the cumulative hazard, done by rule instead of by eye.
#
# The notes lay a straight edge along the flat later portion of the cumulative
# hazard plot. Where it meets the vertical axis is MUE, the early phase's share;
# its slope is the later phase's rate (MUC for a constant phase, MUL for a late
# one); THALF is the time at which the curve reaches MUE / 2. This file does
# that with a continuous piecewise-linear fit through the origin, and reports
# what it read so the analyst can see the straight edge it drew.
#
# Three choices make the rule match the eye, each found by trying the
# alternative on avc and cabgkul (2026-12-15):
#   - the tail with under `min_risk` of the cohort at risk is dropped, as a
#     reader discounts the last few steps of a Kaplan-Meier curve (avc's last
#     point has one patient at risk and moves H from 0.35 to 1.35);
#   - the step function is read on a uniform grid in TIME, as a plot is, not at
#     the event times, where an early phase with most of the events would
#     outweigh the years after it;
#   - the line goes through the origin, so the first segment is the early phase.
# Promotion to TemporalHazard is ehrlinger/TemporalHazard#830.

# The Nelson-Aalen curve to read: one row per event time, the tail trimmed,
# with the end of the window read as attribute `t_end`.
.hz_cumhaz_curve <- function(time, event, min_risk) {
  if (anyNA(time) || anyNA(event)) {
    stop("The curve cannot be read with a missing time or event: ", sum(is.na(time) | is.na(event)),
         " rows have one.", call. = FALSE)
  }
  if (!all(event %in% c(0, 1))) {
    stop("The event must be 0 or 1 to read the curve; an interval-censored response needs a Turnbull ",
         "estimate, which hz does not compute. Give theta0 by hand.", call. = FALSE)
  }
  na <- as.data.frame(unclass(TemporalHazard::hzr_nelson(as.numeric(time), as.numeric(event))))
  na <- na[na$n_risk >= min_risk * length(time), c("time", "n_risk", "cumhaz")]
  # The window read runs to the last time at which `min_risk` of the cohort is
  # still at risk, censored patients counted, not to the last event: a stretch
  # of follow-up with no events is the flat portion the straight edge lies on.
  attr(na, "t_end") <- sort(as.numeric(time), decreasing = TRUE)[max(1L, ceiling(min_risk * length(time)))]
  # Ten event times at least, so a knot has points on both sides of it.
  if (nrow(na) < 10L) {
    stop("There are too few event times (", nrow(na), ") with at least ", format(100 * min_risk),
         "% of the cohort at risk to read the cumulative hazard. Give theta0 by hand.", call. = FALSE)
  }
  na
}

# The continuous piecewise-linear fit through the origin with `n_knots` knots
# (1 or 2) that best fits H on the grid g, searched over the grid points. The
# slopes are those of each segment in turn; `intercept` is where the line
# through the segment after the first knot meets t = 0, which is MUE.
.hz_curve_fit <- function(g, h, n_knots) {
  m <- length(g)
  basis <- function(k) cbind(g, vapply(k, function(kk) pmax(g - kk, 0), numeric(m)))
  pairs <- if (n_knots == 1L) {
    matrix(seq_len(m - 3L), ncol = 1L)
  } else {
    p <- expand.grid(i = seq_len(m - 4L), j = seq_len(m - 2L))
    as.matrix(p[p$j >= p$i + 2L, ])
  }
  best <- NULL
  for (r in seq_len(nrow(pairs))) {
    k <- g[pairs[r, ]]
    f <- stats::.lm.fit(basis(k), h)
    sse <- sum(f$residuals^2)
    if (is.null(best) || sse < best$sse) best <- list(sse = sse, knots = k, coef = f$coefficients)
  }
  slopes <- cumsum(best$coef)
  list(knots = best$knots, slopes = slopes, sse = best$sse,
       intercept = best$knots[[1L]] * (slopes[[1L]] - slopes[[2L]]),
       fitted = drop(basis(best$knots) %*% best$coef))
}

# Which shape the curve has, from its two-segment and three-segment fits:
#   "no_early" - no early phase: the straight edge's break is not early, or it
#                meets the axis at or below 0 (the notes' late-only case);
#   "rising"   - a third, rising phase: the last segment climbs clearly faster
#                than the middle one, and the extra knot buys a real fit;
#   "two"      - an early phase and one later phase, the usual case.
# `two` and `three` are .hz_curve_fit() results with 1 and 2 knots: `knots`,
# `slopes` (one per segment), `sse` and `intercept` (MUE off the line after the
# first knot). `t_max` is the end of the grid read, so a knot can be judged as
# a share of the follow-up read.
.hz_curve_shape <- function(two, three, t_max) {
  # The rule, measured 2026-12-15 on ten draws of 800
  # per simulated case, censored on (0, 120):
  #                    2-seg knot / t_max   3-seg SSE / 2-seg SSE   3-seg late / mid slope
  #   constant only    0.12 to 0.93         0.19 to 0.90            0.23 to 2.39
  #   early + const    0.01 to 0.02         0.11 to 0.85            0.30 to 3.05
  #   + rising         0.01 or 0.72-0.90    0.05 to 0.18            1.90 to 4.80
  #   avc              0.01                 0.45                    0.05     -> "two"
  #   cabgkul          0.01                 0.07                    1.88     -> "rising"
  # The 2-seg intercept alone does not find "no early phase": on constant-only
  # data it was positive in 9 of 10 draws (up to 0.47). The knot position does.
  # Rising must be decided before no_early: on 5 of 10 rising draws the 2-seg
  # fit put its knot on the late rise and read a negative MUE.
  # Two early + const draws (SSE ratio 0.11 and 0.15, slope ratio 2.2 and 2.4)
  # look rising; reading them as rising costs a small late phase, not a wrong MUE.
  # With the window run to the last time 10% are at risk (not the last event),
  # this rule read the same draws as: constant 10/10 no_early; early + const
  # 8/10 two, 2/10 rising; rising 9/10 rising, 1/10 no_early. avc reads two
  # (MUE 0.218, slope 0.00064), cabgkul rising.
  # Written as a product, not a ratio: a flat middle segment would make the ratio 0 / 0.
  mid <- three$slopes[[2L]]
  if (three$sse < 0.2 * two$sse && mid > 0 && three$slopes[[3L]] > 1.5 * mid && three$intercept > 0) return("rising")
  if (two$knots[[1L]] > 0.1 * t_max || two$intercept <= 0) return("no_early")
  "two"
}

#' The starting values the cumulative hazard suggests, by the notes' reading
#'
#' @param time,event The response, one row per patient; `event` 0 or 1.
#' @param min_risk The share of the cohort that must still be at risk for a
#'   point to be read. The tail below it is left out.
#' @param n_grid The number of points in time the curve is read at.
#' @return A list: `shape` ("two", "rising" or "no_early"); `values`, a named
#'   numeric vector of `MUE`, `THALF`, `slope` (the later phase's rate) and
#'   `MUL_rising` (a rising late phase's rate, as `hz_theta()` takes `MUL` for
#'   a g3 phase with `gamma * eta = 2`, NA unless rising), with `MUE` and
#'   `THALF` NA when there is no early phase; `curve`, the Nelson-Aalen points
#'   read; `grid`, the grid with both fitted lines, for the figure; and
#'   `two` and `three`, the fits themselves.
#' @noRd
.hz_cumhaz_starts <- function(time, event, min_risk = 0.1, n_grid = 100L) {
  curve <- .hz_cumhaz_curve(time, event, min_risk)
  g <- seq(0, attr(curve, "t_end"), length.out = n_grid + 1L)[-1L]
  h <- c(0, curve$cumhaz)[findInterval(g, curve$time) + 1L]
  two <- .hz_curve_fit(g, h, 1L)
  three <- .hz_curve_fit(g, h, 2L)
  shape <- .hz_curve_shape(two, three, max(g))
  pick <- if (shape == "rising") three else two
  mue <- if (shape == "no_early") NA_real_ else pick$intercept
  # With no early phase the later rate is the slope of the whole curve through the origin.
  slope <- if (shape == "no_early") sum(g * h) / sum(g^2) else pick$slopes[[2L]]
  thalf <- if (is.na(mue)) NA_real_ else curve$time[which(curve$cumhaz >= mue / 2)[1L]]
  # A flat or falling later line is no rate to start from, and an MUE / 2 the
  # curve never reaches has no THALF: say so here, not as hz_theta()'s refusal.
  if (!is.finite(slope) || slope <= 0 || (!is.na(mue) && is.na(thalf))) {
    stop("The cumulative hazard has no rising later portion to read a rate from (slope ", signif(slope, 3),
         ") within the follow-up where at least ", format(100 * min_risk), "% of the cohort is at risk. ",
         "Write theta0 with hz_theta().", call. = FALSE)
  }
  # A rising phase MUL * t^2 (gamma * eta = 2, tau = 1) carries what the curve
  # gains at its end over the middle line.
  mul_rising <- if (shape == "rising") {
    t_end <- max(g)
    max(h[[length(h)]] - (pick$intercept + slope * t_end), 0) / t_end^2
  } else {
    NA_real_
  }
  list(shape = shape,
       values = c(MUE = mue, THALF = thalf, slope = slope, MUL_rising = mul_rising),
       curve = curve,
       grid = data.frame(time = g, cumhaz = h, two = two$fitted, three = three$fitted),
       two = two, three = three)
}

# The reading as hz_theta() arguments for the model's phases: MUE and THALF for
# the early phase, the later slope as MUC for a constant phase or, with none, as
# MUL for a late one (linear at eta = 1), and a rising reading's MUL for a late
# phase when there is also a constant one. A shape the reading has no value for
# is left out, so it starts at its phase's value. Two phases of one kind take
# values named by phase (MUE.early2), which the reading cannot choose between.
.hz_curve_theta <- function(reading, phases) {
  kinds <- .hz_phase_kinds(phases)
  if (anyDuplicated(kinds[!is.na(kinds)])) {
    stop("The phases have more than one ", paste(unique(kinds[duplicated(kinds)]), collapse = " and "),
         " phase, so each value needs naming by phase (MUE.early2 = ...). Read the curve's figure and ",
         "write theta0 by hand.", call. = FALSE)
  }
  v <- reading$values
  # No early phase in the curve, but one in the model: MUE has no value to
  # read, and hz_theta() would start the early rate at 1, a cumulative hazard
  # of 1. It starts at 0.1, the neutral rate hazard() itself uses, with THALF
  # at hz_theta()'s default, and the warning says so. Whether to keep the
  # phase is a model question for the analyst, not one a start can settle.
  if ("early" %in% kinds && is.na(v[["MUE"]])) {
    warning("The cumulative hazard shows no early phase (later rate ", signif(v[["slope"]], 3), "), but the phases ",
            "include one. Its rate starts at 0.1, the neutral rate hazard() uses. Consider taking the early phase out ",
            "of `phases`, or, as the PROC HAZARD notes advise, fitting the late Weibull phase alone with every shape ",
            "free to see the hazard's shape.", call. = FALSE)
  }
  out <- list()
  if ("early" %in% kinds) {
    out <- if (is.na(v[["MUE"]])) list(MUE = 0.1) else list(MUE = v[["MUE"]], THALF = v[["THALF"]])
  }
  if ("constant" %in% kinds) {
    out$MUC <- v[["slope"]]
    if ("late" %in% kinds && !is.na(v[["MUL_rising"]])) out$MUL <- v[["MUL_rising"]]
  } else if ("late" %in% kinds) {
    out$MUL <- v[["slope"]]
  }
  out
}
