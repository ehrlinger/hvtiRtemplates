# Observed against expected events for a random hazard forest, for rhf-explain.
#
# A forest's out-of-bag hazard is a step function on its time grid: constant on
# each segment (t[j-1], t[j]]. A patient's expected events over a stretch of
# follow-up are the hazard times the time they were at risk in it, summed over
# segments. Summed over a group of patients and set beside the events they had,
# that is a calibration check that needs no future covariates, which a forest on
# internal time-varying predictors (laboratory values, say) cannot supply.
#
# Follow-up runs to death or censoring. randomForestRHF predicts a segment's
# hazard from the predictors at its right end, so hazard.oob is NA for the
# segment a patient leaves in before its right end: the stretch where every death
# falls. Scored as zero it understates expected deaths. It is scored instead with
# the patient's out-of-bag hazard in the segment before, the last one the forest
# gave them. Predicting it from the last predictor values carried forward was
# tried on a real waitlist forest and rejected: predict() uses every tree,
# including those grown on the patient's own death, and the labs drawn as a
# patient dies are themselves a sign of dying, so that hazard ran a median 14
# times the out-of-bag one for the patients who died. A patient who leaves in the
# first segment has no segment before it, and that time is counted as unscored.
#
# Patients still at risk at `landmark` are ranked by their out-of-bag hazard in
# the segment holding it and cut into `groups` groups of equal size. Counting
# starts at the landmark. Everything returned is aggregate: counts, sums and
# rates by group, band and grid time, never a patient's row.

# The smallest group a rendered report may show: fewer patients than this and a
# group's curves and counts come close to describing individuals.
.rhf_oe_min_group <- 10L

# The rows of hazard.oob follow the sorted ensemble.id, not the order patients
# first appear in the data; forest$id is per row and carries the id as given,
# so it is matched on as.integer(), as gg_rhf() does. Two ids that read as the
# same integer would pair one patient's outcome with another's hazard, so the
# match must be one to one.
# The helper assumes each patient's start-stop rows are contiguous, which the
# carry-forward construction of the RHF data guarantees, so exposure runs from the
# first row's start to the last row's stop. If later data have gaps, built some other
# way than carry-forward, exposure and the risk sets must use the full start-stop
# intervals instead; until they do, a gap stops the helper rather than overstating
# time at risk. Overlapping rows add no time to that span and are not checked.
.rhf_patients <- function(forest) {
  haz <- forest$hazard.oob
  if (is.null(haz)) stop("The forest holds no out-of-bag hazard (hazard.oob).", call. = FALSE)
  ids <- forest$ensemble.id
  if (length(ids) != nrow(haz)) {
    stop("hazard.oob has ", nrow(haz), " rows for ", length(ids), " patients.", call. = FALSE)
  }
  rid <- as.integer(as.character(forest$id))
  given <- unique(as.character(forest$id))
  if (anyNA(rid) || length(unique(rid)) != length(given) || !setequal(unique(rid), ids)) {
    stop("The forest's ids do not match its ensemble.id one to one as integers, so its hazard cannot be paired ",
         "with its patients' follow-up.", call. = FALSE)
  }
  y <- forest$yvar
  o <- order(rid, y$start)
  n <- length(o)
  if (n > 1L) {
    same <- rid[o][-1L] == rid[o][-n]
    # The furthest stop of the patient's earlier rows, not only the previous row's, so
    # a short row nested inside a longer one is not read as a gap.
    prev_stop <- stats::ave(y$stop[o], rid[o], FUN = cummax)[-n]
    gap <- same & y$start[o][-1L] - prev_stop > 1e-9 * pmax(1, abs(prev_stop))
    if (any(gap)) {
      # Named by position in the forest, never by id: a forest grown on a study's own
      # ids keeps them, and this message can reach a render log.
      gapped <- unique(rid[o][-1L][gap])
      stop(length(gapped), " patient", if (length(gapped) > 1L) "s have" else " has",
           " a gap between consecutive rows (for example, the patient in row ", match(gapped[[1L]], ids),
           " of hazard.oob). This check assumes ",
           "contiguous, carry-forward counting-process rows, exposure running from the first start to the last ",
           "stop; data with gaps need the full start-stop intervals for exposure and risk sets.", call. = FALSE)
    }
  }
  key <- as.character(ids)
  # A patient may enter follow-up after time 0 (delayed entry): the first row's start.
  entry <- as.numeric(tapply(forest$yvar$start, rid, min)[key])
  exit <- as.numeric(tapply(forest$yvar$stop, rid, max)[key])
  event <- as.numeric(tapply(forest$yvar$event, rid, max)[key])
  if (anyNA(exit) || anyNA(event)) stop("A patient in hazard.oob has no rows in the forest's data.", call. = FALSE)
  # The segment each patient leaves in, when they leave before its right end, scored with
  # the hazard of the segment before it.
  g <- forest$time.interest
  j <- findInterval(exit, c(0, g), left.open = TRUE)
  partial <- j >= 1L & j <= length(g) & exit < g[pmax(1L, pmin(j, length(g)))]
  fill <- which(partial & j > 1L)
  fill <- fill[is.na(haz[cbind(fill, j[fill])])]
  filled <- matrix(FALSE, nrow(haz), ncol(haz))
  haz[cbind(fill, j[fill])] <- haz[cbind(fill, j[fill] - 1L)]
  filled[cbind(fill, j[fill])] <- !is.na(haz[cbind(fill, j[fill])])
  list(haz = haz, filled = filled, entry = entry, exit = exit, event = event)
}

# Expected events, and the time at risk with no out-of-bag hazard, summed over
# the patients in `haz`, from time `lo` to time `hi`, on grid `g`. A patient
# in the bag of every tree that reaches a segment has no out-of-bag hazard there;
# that time adds nothing to the expected events, so it is counted, not hidden.
.rhf_expected <- function(haz, exit, g, lo, hi, filled = matrix(FALSE, nrow(haz), ncol(haz))) {
  a <- c(0, g)[seq_along(g)]
  expected <- 0
  unscored <- 0
  carried <- 0
  for (j in seq_along(g)) {
    risk <- pmax(0, pmin(exit, g[[j]], hi) - pmax(a[[j]], lo))
    h <- haz[, j]
    expected <- expected + sum(ifelse(is.na(h) | risk == 0, 0, h * risk))
    unscored <- unscored + sum(risk[is.na(h)])
    carried <- carried + sum(risk[filled[, j]])
  }
  c(expected = expected, unscored = unscored, carried = carried)
}

.rhf_observed_expected <- function(forest, landmark = 0, groups = 4L, edges = NULL, bands = 5L,
                                   min_group = .rhf_oe_min_group) {
  p <- .rhf_patients(forest)
  g <- forest$time.interest
  if (!is.numeric(landmark) || length(landmark) != 1L || is.na(landmark) || landmark < 0 || landmark >= max(g)) {
    # The last grid time is the cohort's last death, so the message does not print it.
    stop("OE_LANDMARK must be one number from 0 up to, not including, the end of the forest's time grid.",
         call. = FALSE)
  }
  groups <- suppressWarnings(as.integer(groups))
  if (length(groups) != 1L || is.na(groups) || groups < 2L) stop("OE_GROUPS must be a whole number of 2 or more.", call. = FALSE)
  if (is.null(edges)) {
    bands <- suppressWarnings(as.integer(bands))
    if (length(bands) != 1L || is.na(bands) || bands < 1L) stop("OE_BANDS must be a whole number of 1 or more.", call. = FALSE)
  } else if (!is.numeric(edges)) {
    stop("OE_EDGES must be NULL or numbers, in the units of follow-up.", call. = FALSE)
  }

  # A landmark before the first grid time starts at it. Under the right-end rule a patient
  # has a first-segment hazard only if they reach the first grid time, so the patients
  # ranked there have all survived to it: counting their expected deaths before it, with
  # no deaths possible, would load the first band with time they could not die in.
  # Deaths before the first grid time are counted and reported instead.
  requested <- landmark
  if (landmark < g[[1L]]) landmark <- g[[1L]]
  if (landmark >= max(g)) {
    stop("The forest's time grid has a single time, so there is no follow-up after it to check.", call. = FALSE)
  }
  # Deaths after the requested landmark and at or before the first grid time, including
  # those of patients who entered after the requested landmark.
  deaths_before <- sum(p$event == 1 & p$entry < landmark & p$exit > requested & p$exit <= landmark)

  # Rank the patients at risk at the landmark by their hazard in the segment holding it.
  # At risk means already in follow-up: entered at or before the landmark and not yet
  # out. Every count below starts at the landmark or later, so for a ranked patient it
  # never includes time before they entered.
  j_l <- min(which(g > landmark))
  score <- p$haz[, j_l]
  in_follow_up <- p$entry <= landmark & p$exit > landmark
  ranked <- in_follow_up & !is.na(score)
  if (sum(ranked) < groups * min_group) {
    stop(sum(ranked), " patients can be ranked at OE_LANDMARK, too few for ", groups, " groups of at least ",
         min_group, ". Lower OE_GROUPS or move OE_LANDMARK earlier.", call. = FALSE)
  }
  # Ranks, not quantiles of the hazard, so ties do not merge groups.
  grp <- rep(NA_integer_, length(score))
  grp[ranked] <- as.integer(cut(rank(score[ranked], ties.method = "first"),
                                breaks = groups, labels = FALSE))
  cuts <- vapply(split(score[ranked], grp[ranked]), function(s) c(min(s), max(s)), numeric(2L))

  last <- max(g)
  t_grid <- c(landmark, g[g > landmark])
  # Disclosure: a group's curves run only to the last grid time or death at which at
  # least min_group of its patients are still in follow-up, and show no death with
  # fewer at risk, so no step in a figure stands for one identifiable patient. At risk
  # only falls with time, so that last time is where the curves stop. The bands and
  # the table are sums over whole bands and are not cut.
  cutoff <- vapply(seq_len(groups), function(k) {
    ek <- p$exit[grp %in% k]
    tk <- c(t_grid, ek[p$event[grp %in% k] == 1 & ek > landmark & ek <= last])
    max(tk[vapply(tk, function(t) sum(ek >= t), numeric(1L)) >= min_group])
  }, numeric(1L))

  # Bands: given edges, or `bands` bands holding about equal numbers of the ranked patients' events.
  # An automatic edge is drawn in the figures, so it must not point to one patient: each
  # quantile moves to the nearest grid time at or before every group's cutoff, where
  # every group still has min_group at risk. A grid time is itself a death time, but one
  # with at least min_group at risk in every group. Edges given in OE_EDGES are used as given.
  if (is.null(edges)) {
    dt <- p$exit[ranked & p$event == 1]
    # The interior quantiles only: the landmark and the last grid time close the bands.
    probs <- seq(0, 1, length.out = bands + 1L)[-c(1L, bands + 1L)]
    q <- if (length(dt) >= bands) stats::quantile(dt, probs, names = FALSE) else numeric()
    safe <- t_grid[t_grid > landmark & t_grid < last & t_grid <= min(cutoff)]
    edges <- if (length(safe)) unique(vapply(q, function(x) safe[which.min(abs(safe - x))], numeric(1L))) else numeric()
  }
  edges <- sort(unique(c(landmark, edges[edges > landmark & edges < last], last)))
  # Edges from OE_EDGES are the analyst's numbers, not the data's, and are kept. One
  # past a group's cutoff is drawn where fewer than min_group of that group are at
  # risk, so if it was copied from an event time it can point to one patient: warn. The
  # group's bands past it merge into its open band below, so none is shown with fewer.
  late <- edges[-c(1L, length(edges))] > min(cutoff)
  if (any(late)) {
    warning(sum(late), " OE_EDGES edge", if (sum(late) > 1L) "s fall" else " falls",
            " where fewer than ", min_group, " patients of a risk group remain at risk. ",
            "That group's bands after it are merged into one. Use round times, not event times, there.", call. = FALSE)
  }

  band_rows <- list()
  cum_rows <- list()
  step_rows <- list()
  for (k in seq_len(groups)) {
    pk <- which(grp == k)
    haz <- p$haz[pk, , drop = FALSE]
    filled <- p$filled[pk, , drop = FALSE]
    exit <- p$exit[pk]
    died <- p$event[pk] == 1
    ck <- cutoff[[k]]
    # A band is shown with the number of the group at risk as it begins, so the group keeps
    # only the interior edges with at least min_group still in follow-up past them. The
    # bands after the last one kept merge into one open band; its sums are unchanged.
    inner <- edges[-c(1L, length(edges))]
    edges_k <- c(edges[[1L]], inner[vapply(inner, function(e) sum(exit > e), numeric(1L)) >= min_group], last)
    for (b in seq_len(length(edges_k) - 1L)) {
      lo <- edges_k[[b]]
      hi <- edges_k[[b + 1L]]
      e <- .rhf_expected(haz, exit, g, lo, hi, filled)
      band_rows[[length(band_rows) + 1L]] <- data.frame(
        group = k, lo = lo, hi = hi, at_risk = sum(exit > lo),
        person_time = sum(pmax(0, pmin(exit, hi) - lo)), unscored_time = e[["unscored"]],
        carried_time = e[["carried"]],
        expected = e[["expected"]], observed = sum(died & exit > lo & exit <= hi)
      )
    }
    # Each grid segment's expected events from the landmark on, summed over the
    # group, then run along the grid: the value at a grid time is the total to it.
    a <- c(0, g)[seq_along(g)]
    per_seg <- vapply(seq_along(g), function(j) {
      risk <- pmax(0, pmin(exit, g[[j]]) - pmax(a[[j]], landmark))
      sum(ifelse(is.na(haz[, j]) | risk == 0, 0, haz[, j] * risk))
    }, numeric(1L))
    keep <- t_grid <= ck
    cum_rows[[k]] <- data.frame(
      group = k, time = t_grid[keep],
      expected = c(0, cumsum(per_seg)[g > landmark])[keep],
      observed = vapply(t_grid[keep], function(t) sum(died & exit > landmark & exit <= t), numeric(1L)),
      at_risk = vapply(t_grid[keep], function(t) sum(exit > t), numeric(1L))
    )
    # Observed deaths step at the times they happened, not at grid times: a wide
    # late segment would otherwise stack its deaths at its right end. Deaths with
    # fewer than min_group at risk are counted at the next shown time instead of drawn
    # at their own; past the cutoff the line stops.
    dt <- sort(exit[died & exit > landmark & exit <= ck])
    shown <- dt[vapply(dt, function(t) sum(exit >= t), numeric(1L)) >= min_group]
    n_by <- vapply(shown, function(t) sum(dt <= t), numeric(1L))
    step_rows[[k]] <- data.frame(group = k, time = c(landmark, shown, ck),
                                 observed = c(0, n_by, length(dt)))
  }
  bands_df <- do.call(rbind, band_rows)
  bands_df$ratio <- bands_df$expected / pmax(1, bands_df$observed)
  # The forest's mean hazard over the time it scored; NA where it scored none.
  scored <- bands_df$person_time - bands_df$unscored_time
  bands_df$predicted_rate <- ifelse(scored > 0, bands_df$expected / pmax(scored, .Machine$double.eps), NA_real_)
  bands_df$observed_rate <- bands_df$observed / bands_df$person_time
  # Exact Poisson 95% interval for the observed rate.
  bands_df$observed_lower <- ifelse(bands_df$observed == 0, 0,
                                    stats::qchisq(0.025, 2 * bands_df$observed) / 2) / bands_df$person_time
  bands_df$observed_upper <- stats::qchisq(0.975, 2 * (bands_df$observed + 1)) / 2 / bands_df$person_time
  # The last band runs to the last grid time, which is the cohort's last death, with
  # few at risk. Its sums keep all of that follow-up, but the time shown for its end,
  # drawn in the figure and printed in the table, is the group's cutoff, where at least
  # min_group of the group are still at risk. `open` marks the band, read "lo and after".
  bands_df$open <- bands_df$hi >= last
  bands_df$hi[bands_df$open] <- pmax(bands_df$lo[bands_df$open], cutoff[bands_df$group[bands_df$open]])

  # Kaplan-Meier by group from the landmark: the data alone, as aggregate steps.
  rlang::check_installed("survival", "to draw observed survival by risk group")
  km_fit <- survival::survfit(survival::Surv(rep(landmark, sum(ranked)), p$exit[ranked], p$event[ranked]) ~
                                factor(grp[ranked]))
  km_sum <- summary(km_fit, censored = FALSE)
  km <- data.frame(group = as.integer(sub(".*=", "", as.character(km_sum$strata))), time = km_sum$time,
                   survival = km_sum$surv, lower = km_sum$lower, upper = km_sum$upper, at_risk = km_sum$n.risk)
  km <- rbind(data.frame(group = seq_len(groups), time = landmark, survival = 1, lower = 1, upper = 1,
                         at_risk = as.numeric(tabulate(grp[ranked], groups))), km)
  # The same disclosure rule as the cumulative figure: no step with fewer than
  # min_group at risk, nothing past the group's cutoff, and each curve run on, level,
  # to the cutoff, a grid time, never one patient's exit.
  km <- km[km$at_risk >= min_group & km$time <= cutoff[km$group], ]
  tail_rows <- lapply(seq_len(groups), function(k) {
    kk <- km[km$group == k, ]
    if (cutoff[[k]] <= max(kk$time)) return(NULL)
    data.frame(group = k, time = cutoff[[k]], survival = utils::tail(kk$survival, 1),
               lower = utils::tail(kk$lower, 1), upper = utils::tail(kk$upper, 1),
               at_risk = sum(p$exit[grp %in% k] >= cutoff[[k]]))
  })
  km <- do.call(rbind, c(list(km), tail_rows))

  # Patients in follow-up at the landmark with no hazard to rank on. With the landmark
  # at or past the first grid time, a patient's exit segment is scored from the segment
  # before, so this is normally none; any are in neither the observed nor the expected
  # counts, and the report says so.
  unranked <- in_follow_up & !ranked
  # The edges as shown: the last is no later than the latest group cutoff, not the last death.
  shown_edges <- c(edges[-length(edges)], max(c(cutoff, edges[length(edges) - 1L])))
  cum_df <- do.call(rbind, cum_rows)
  steps_df <- do.call(rbind, step_rows)
  # Shown from the requested landmark. When counting moved to the first grid time, that
  # time is a death time, at the default the cohort's first, and printing it beside the
  # count of deaths before it would place a patient's death. Nothing is counted between
  # the two, so the ranked patients' curves are level there and start at the requested time.
  # A group's cutoff can be the first grid time itself, so every shown time equal to it moves.
  if (landmark > requested) {
    at_start <- function(x) replace(x, x == landmark, requested)
    shown_edges <- at_start(shown_edges)
    bands_df$lo <- at_start(bands_df$lo)
    bands_df$hi <- at_start(bands_df$hi)
    cum_df$time <- at_start(cum_df$time)
    steps_df$time <- at_start(steps_df$time)
    km$time <- at_start(km$time)
  }
  list(landmark = landmark, landmark_requested = requested, deaths_before_landmark = deaths_before,
       groups = groups, edges = shown_edges,
       n_at_risk = sum(in_follow_up), n_ranked = sum(ranked), cutoff = cutoff,
       n_unranked = sum(unranked), deaths_unranked = sum(unranked & p$event == 1),
       hazard_range = data.frame(group = seq_len(groups), lowest = cuts[1L, ], highest = cuts[2L, ]),
       unscored_share = sum(bands_df$unscored_time) / max(sum(bands_df$person_time), .Machine$double.eps),
       carried_share = sum(bands_df$carried_time) / max(sum(bands_df$person_time), .Machine$double.eps),
       bands = bands_df, cumulative = cum_df, observed_steps = steps_df, km = km)
}
