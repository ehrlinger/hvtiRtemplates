# What hm and its companion selection runner share: the model hz fitted, with its
# shapes held at hz's estimates, and the response hz fitted. The runner screens the
# model hm then fits, so the two must build it the same way.

# hz's phases with every shape held at hz's estimate, as SAS holds them with
# `fixthalf fixnu fixm fixeta` while it screens covariates. `phases` are hz's
# phases as specified, with their STARTING values, and `est` is coef() of hz's fit.
.hold_hz_shapes <- function(phases, est) {
  # Every shape the phase's family has, as hzr_phase() expands fixed = "shapes":
  # g3 holds tau, gamma, alpha and eta, less one a `constraint` derives (it is
  # computed, and may not be named in `fixed`); cdf and hazard hold t_half, nu
  # and m; constant has none. A phase object has no `par` field to read them
  # from, and reading one held nothing, so stage 1 was stage 2.
  # A held shape is held at the value its phase declares, so each takes hz's
  # estimate here; naming it in `fixed` alone held the starting value.
  for (nm in names(phases)) {
    ph <- phases[[nm]]
    derived <- switch(if (is.null(ph$constraint)) "none" else ph$constraint,
                      alpha_gamma_eta = "alpha", eta_gamma = "eta", character(0))
    shapes <- switch(ph$type,
                     g3 = setdiff(c("tau", "gamma", "alpha", "eta"), derived),
                     cdf = , hazard = c("t_half", "nu", "m"),
                     character(0))
    for (s in shapes) {
      log_name <- paste0(nm, ".log_", s)
      ph[[s]] <- if (log_name %in% names(est)) exp(est[[log_name]]) else est[[paste0(nm, ".", s)]]
    }
    ph$fixed <- union(ph$fixed, shapes)
    phases[[nm]] <- ph
  }
  phases
}

# The response hz fitted, as a formula with `~ 1`, and the rows it is fitted on,
# for the selection runner. The hm report builds it in its edit-fit chunk, line
# for line, where an author can see and edit the formula; a change there belongs here too.
# An event at a time of zero is fitted on (0, one_day], as hz fitted it, since
# hazard() would drop a time of zero; `dd` then gains the interval's bounds.
# `event_weights` is WEIGHT as hz applied it (.sas_event_weights()), NULL without
# one. hazard() takes event weights on an interval row only under `objective`
# "sas", PROC HAZARD's own term for one; without an interval row the two
# objectives are the same. `weights` is the same vector under the name a runner
# copied into a study before 1.7.9 reads: without it that runner would screen
# unweighted and say nothing.
.hz_response <- function(dd, start, time, event, one_day, weight = NULL) {
  form <- stats::as.formula(paste0("Surv(", paste(c(start, time, event), collapse = ", "), ") ~ 1"))
  .check_surv_start(form, start, time, event)
  zero <- .zero_time_events(dd, time, event)
  if (any(zero)) {
    t <- as.numeric(dd[[time]])
    dd$.ic_lo <- ifelse(zero, 0, t)
    dd$.ic_hi <- ifelse(zero, one_day, ifelse(as.numeric(dd[[event]]) == 1, t, NA))
    form <- stats::as.formula("Surv(.ic_lo, .ic_hi, type = \"interval2\") ~ 1")
  }
  ew <- .sas_event_weights(dd, event, weight)
  list(form = form, data = dd, event_weights = ew, objective = if (is.null(ew)) "likelihood" else "sas", weights = ew)
}
