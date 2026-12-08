# Spreads labels that stand at one place on a figure's axis apart, so none prints over another:
# the ac figure names each curve where it ends, and curves that end close together would
# otherwise print their names over each other. `y` holds where each label would stand on its
# own, in the axis's units; the labels keep the order of `by`, sit at least `gap` apart, and stay
# inside `lower` to `upper`, each moving as little as the others allow. `by` is what each label
# names, such as where its curve ends, and defaults to `y`: a label set off its curve, above one
# and below another, must still stand in its curves' order, or it names the wrong curve. Labels already `gap`
# apart do not move. Where `lower` to `upper` cannot hold them all `gap` apart, they share the
# room evenly. A label `y` gives as NA stays NA.
#
# Returns the new positions, in the order of `y`.
.spread_labels <- function(y, gap, lower = -Inf, upper = Inf, by = y) {
  out <- y
  ok <- which(!is.na(y) & !is.na(by))
  out[is.na(by)] <- NA
  n <- length(ok)
  if (n == 0L) return(out)
  ord <- ok[order(by[ok], y[ok])]
  v <- pmin(pmax(y[ord], lower), upper)
  if (n > 1L && (upper - lower) < gap * (n - 1L)) {
    out[ord] <- seq(lower, upper, length.out = n)
    return(out)
  }
  # Clusters of labels closer than `gap`, or out of `by`'s order, are pooled and centered on their mean, the
  # placement that moves them least, and a pooled cluster that then reaches its
  # neighbor merges with it, until every label stands clear of the next.
  start <- seq_len(n)
  mean_y <- v
  size <- rep(1L, n)
  k <- 0L
  for (i in seq_len(n)) {
    k <- k + 1L
    start[k] <- i
    mean_y[k] <- v[i]
    size[k] <- 1L
    while (k > 1L && .cluster_bottom(mean_y[k], size[k], gap) <
             .cluster_bottom(mean_y[k - 1L], size[k - 1L], gap) + size[k - 1L] * gap) {
      mean_y[k - 1L] <- (mean_y[k - 1L] * size[k - 1L] + mean_y[k] * size[k]) / (size[k - 1L] + size[k])
      size[k - 1L] <- size[k - 1L] + size[k]
      k <- k - 1L
    }
  }
  pos <- unlist(lapply(seq_len(k), function(j) .cluster_bottom(mean_y[j], size[j], gap) + gap * (seq_len(size[j]) - 1L)))
  # The panel's edges push the whole stack back in; the room was checked above, so one
  # pass from each side leaves every label inside it and still `gap` apart.
  for (i in seq_len(n)) pos[i] <- max(pos[i], lower + gap * (i - 1L), if (i > 1L) pos[i - 1L] + gap)
  for (i in rev(seq_len(n))) pos[i] <- min(pos[i], upper - gap * (n - i), if (i < n) pos[i + 1L] - gap)
  out[ord] <- pos
  out
}

# The lowest label of `size` labels `gap` apart, centered on `center`.
.cluster_bottom <- function(center, size, gap) center - gap * (size - 1L) / 2
