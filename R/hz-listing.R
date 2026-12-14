# The parameter tables a PROC HAZARD listing prints, built for the hz job: its
# Model Specifications, its Parameter Estimate Summary and its Estimates for
# Model Parameters. The templates default to the .lst layout so a reader moving
# between a SAS listing and an R report finds the same tables in the same shape.
#
# The phases are keyed on the template's names, early, constant and late, which
# are PROC HAZARD's three phases and its E, C and L prefixes.

.hz_sas_phase <- c(early = "Early", constant = "Constant", late = "Late")
.hz_sas_letter <- c(early = "E", constant = "C", late = "L")

# One row per parameter of each phase, in the listing's order. `r` is the
# parameter's name in TemporalHazard's theta (NA for DELTA, which R does not
# fit: its model is PROC HAZARD's at DELTA = 0), `index` the digit of its SAS
# theta name, and `log` whether that theta is the logarithm of its absolute value.
# L1 to L3 are labeled as TemporalHazard fits them; no listing read so far shows
# a free TAU, GAMMA or ALPHA, so how SAS labels one is not known.
.hz_sas_rows <- list(
  early = data.frame(sas = c("DELTA", "THALF", "NU", "M", "MUE"),
                     r = c(NA, "log_t_half", "nu", "m", "log_mu"),
                     index = c("1", "2", "3", "4", "0"),
                     label = c("", "Ln(Thalf)", "Ln(|Nu|)", "Ln(|M|)", "Ln(muE)"),
                     log = c(FALSE, TRUE, TRUE, TRUE, TRUE)),
  constant = data.frame(sas = "MUC", r = "log_mu", index = "0", label = "Ln(muC)", log = TRUE),
  late = data.frame(sas = c("TAU", "GAMMA", "ALPHA", "ETA", "MUL"),
                    r = c("log_tau", "gamma", "alpha", "eta", "log_mu"),
                    index = c("1", "2", "3", "4", "0"),
                    label = c("Ln(Tau)", "Gamma", "Alpha", "Ln(Eta)", "Ln(muL)"),
                    log = c(TRUE, FALSE, FALSE, TRUE, TRUE))
)

.hz_check_phase_names <- function(phases) {
  bad <- setdiff(names(phases), names(.hz_sas_phase))
  if (length(bad) || is.null(names(phases))) {
    stop("The phases must be named early, constant and late, as PROC HAZARD's are, to be read by their SAS ",
         "names. Found: ", paste(names(phases), collapse = ", "), ".", call. = FALSE)
  }
  invisible(phases)
}

#' Starting values for a multiphase hazard fit, by their SAS names
#'
#' Builds the `theta` vector that `TemporalHazard::hazard()` reads for a
#' multiphase fit from values named as a PROC HAZARD `PARMS` statement names them,
#' on the natural scale: `MUE`, `THALF`, `NU` and `M` for the early phase, `MUC`
#' for the constant phase, and `MUL`, `TAU`, `GAMMA`, `ALPHA` and `ETA` for the
#' late phase. It puts each value in the position `hazard()` reads and takes the
#' logarithm where `theta` holds one, so no position is counted and no `log()` is
#' written by hand. Wrapping the wrong element in `log()` produces a fit, not an
#' error.
#'
#' This is how the `hz` template's study choices write `theta0`, and the line the
#' `hz` report prints to restart a fit from its own estimates.
#'
#' @param phases A named list of `TemporalHazard::hzr_phase()` objects. The names
#'   must be `early`, `constant` and `late`, or a subset of them, as PROC HAZARD's
#'   three phases are named.
#' @param ... Starting values, each one finite number named by its SAS parameter;
#'   the names are not case sensitive. A shape not given starts at its phase's
#'   value, and a rate not given at 1. A rate or time scale must be above zero.
#'
#' @return A named numeric vector in the order and on the scale `hazard()` reads,
#'   named by `TemporalHazard::hzr_theta_names()`.
#'
#' @examples
#' if (requireNamespace("TemporalHazard", quietly = TRUE)) {
#'   phases <- list(
#'     early = TemporalHazard::hzr_phase("cdf", t_half = 0.08, nu = 1, m = 0, fixed = c("nu", "m")),
#'     late  = TemporalHazard::hzr_phase("g3", tau = 1, gamma = 1, alpha = 1, eta = 1,
#'                                       fixed = c("tau", "gamma", "alpha", "eta"))
#'   )
#'   hz_theta(phases, MUE = 0.036, THALF = 0.079, MUL = 0.091)
#' }
#' @export
hz_theta <- function(phases, ...) {
  if (!requireNamespace("TemporalHazard", quietly = TRUE)) {
    stop("theta0 needs TemporalHazard, which is not installed.", call. = FALSE)
  }
  .hz_check_phase_names(phases)
  given <- list(...)
  if (length(given) && (is.null(names(given)) || any(!nzchar(names(given))))) {
    stop("Every starting value must be named by its SAS parameter, e.g. THALF = 0.2.", call. = FALSE)
  }
  names(given) <- toupper(names(given))
  if (anyDuplicated(names(given))) {
    stop("A starting value is given twice: ", paste(unique(names(given)[duplicated(names(given))]), collapse = ", "),
         ".", call. = FALSE)
  }
  map <- do.call(rbind, lapply(names(phases), function(nm) {
    rows <- .hz_sas_rows[[nm]]
    rows <- rows[!is.na(rows$r), , drop = FALSE]
    data.frame(sas = rows$sas, theta = paste0(nm, ".", rows$r), log = rows$log & startsWith(rows$r, "log_"),
               default = vapply(sub("^log_", "", rows$r), function(p) {
                 if (p == "mu") 1 else as.numeric(phases[[nm]][[p]])
               }, numeric(1L)))
  }))
  unknown <- setdiff(names(given), map$sas)
  if (length(unknown)) {
    stop("No parameter of these phases is named ", paste(unknown, collapse = ", "), ". They take: ",
         paste(map$sas, collapse = ", "), ".", call. = FALSE)
  }
  ok <- vapply(given, function(v) is.numeric(v) && length(v) == 1L && is.finite(v), logical(1L))
  if (!all(ok)) {
    stop("Each starting value must be one finite number: ", paste(names(given)[!ok], collapse = ", "), ".",
         call. = FALSE)
  }
  value <- map$default
  at <- match(names(given), map$sas)
  value[at] <- unlist(given, use.names = FALSE)
  nonpos <- map$log & value <= 0
  if (any(nonpos)) {
    stop("A rate or time scale must be above zero: ", paste0(map$sas[nonpos], " = ", value[nonpos], collapse = ", "),
         ".", call. = FALSE)
  }
  value[map$log] <- log(value[map$log])
  theta <- stats::setNames(value, map$theta)
  theta_names <- TemporalHazard::hzr_theta_names(phases)
  if (!setequal(theta_names, names(theta))) {
    stop("These phases' theta (", paste(theta_names, collapse = ", "), ") is not the one their SAS names give (",
         paste(names(theta), collapse = ", "), ").", call. = FALSE)
  }
  theta[theta_names]
}

# The name hz jobs scaffolded before hz_theta() was exported call, through `:::`.
# Kept so those jobs render unchanged.
.hz_theta <- hz_theta

# RHO, as PROC HAZARD prints it beneath THALF: t_half * ((2^m - 1) / m)^nu,
# with (2^m - 1) / m read at its limit log(2) when m = 0. Matched to listings at
# m = 1 (RHO = THALF) and at m = 0 with nu < 0. Not formed for m < 0, where no
# listing has been checked, so the row is left out rather than guessed.
.hz_rho <- function(t_half, nu, m) {
  if (!is.finite(t_half) || !is.finite(nu) || !is.finite(m) || m < 0) return(NA_real_)
  base <- if (m == 0) log(2) else (2^m - 1) / m
  t_half * base^nu
}

# A number as PROC HAZARD prints it, in at most `width` characters: up to
# seven significant digits, fewer when the sign or exponent needs the room.
.sas_number <- function(x, width = 9L) {
  vapply(x, function(v) {
    if (is.na(v)) return("")
    for (d in 7:1) {
      s <- trimws(formatC(v, digits = d, format = "g"))
      if (nchar(s) <= width) return(s)
    }
    s
  }, character(1L), USE.NAMES = FALSE)
}

# Prob>|Z| as the listing prints it: four decimals, <.0001 below that.
.sas_p <- function(p) {
  ifelse(is.na(p), "", ifelse(p < 1e-4, "<.0001", sprintf("%.4f", p)))
}

# The phase label on a block's first row only, as the listing prints it.
.hz_phase_column <- function(phase) {
  first <- !duplicated(phase)
  ifelse(first, paste0(unname(.hz_sas_phase[phase]), ":"), "")
}

# Model Specifications: for each parameter, the value specified (theta0 as
# written), the value used (the start the fit began from), its SAS theta name,
# whether it is estimated, and its start on the theta scale. `conserved` names
# the phase whose rate Conservation of Events solves in closed form at every
# iteration, as TemporalHazard::hzr_conserve_info() reports it; PROC HAZARD
# marks that row's Estimated? with `#` (outcmod.c and friends). NULL marks none.
# Numeric columns stay numeric here; .hz_model_spec_display() formats them.
.hz_model_spec <- function(phases, specified, used, conserved = NULL) {
  .hz_check_phase_names(phases)
  do.call(rbind, lapply(names(phases), function(nm) {
    rows <- .hz_sas_rows[[nm]]
    fixed <- phases[[nm]]$fixed
    out <- lapply(seq_len(nrow(rows)), function(i) {
      r <- rows$r[[i]]
      theta_name <- paste0(.hz_sas_letter[[nm]], rows$index[[i]])
      if (is.na(r)) {
        return(data.frame(phase = nm, parameter = rows$sas[[i]], specified = 0, used = 0, theta = theta_name,
                          estimated = FALSE, start = NA_real_, closed_form = FALSE))
      }
      key <- paste0(nm, ".", r)
      nat <- function(theta) if (startsWith(r, "log_")) exp(theta[[key]]) else theta[[key]]
      est <- !(sub("^log_", "", r) %in% fixed)
      u <- nat(used)
      row <- data.frame(phase = nm, parameter = rows$sas[[i]], specified = nat(specified), used = u,
                        theta = if (est) paste0(theta_name, " = ", rows$label[[i]]) else theta_name,
                        estimated = est, start = if (!est) NA_real_ else if (rows$log[[i]]) log(abs(u)) else u,
                        closed_form = identical(r, "log_mu") && identical(nm, conserved))
      if (rows$sas[[i]] == "THALF") {
        rho <- function(theta) .hz_rho(nat(theta), theta[[paste0(nm, ".nu")]], theta[[paste0(nm, ".m")]])
        if (!is.na(rho(used))) {
          row <- rbind(row, data.frame(phase = nm, parameter = "RHO", specified = NA_real_, used = rho(used),
                                       theta = "", estimated = NA, start = NA_real_, closed_form = FALSE))
        }
      }
      row
    })
    do.call(rbind, out)
  }))
}

.hz_model_spec_display <- function(spec) {
  rho <- spec$parameter == "RHO"
  differs <- !rho & !is.na(spec$specified) & abs(spec$used - spec$specified) > 1e-12 * pmax(1, abs(spec$specified))
  data.frame(
    Phase = .hz_phase_column(spec$phase),
    Parameter = ifelse(rho, "(RHO", spec$parameter),
    Specified = .sas_number(spec$specified),
    Used = paste0(.sas_number(spec$used), ifelse(rho, ")", ifelse(differs, " *", ""))),
    Theta = spec$theta,
    `Estimated?` = ifelse(is.na(spec$estimated), "", ifelse(spec$estimated, ifelse(spec$closed_form, "Yes #", "Yes"), "No")),
    `Starting Value` = .sas_number(spec$start),
    check.names = FALSE
  )
}

# Estimates for Model Parameters: each parameter on its natural scale, as the
# fit holds it, with Fixed? from the fit's own phases. Those carry PROC HAZARD's
# hold at a late ALPHA fixed at 1 (TAU set to 1, GAMMA and ETA carried by one of
# the two), so the values read as SAS prints them. A rate has no Fixed? entry.
.hz_estimates <- function(fit) {
  phases <- fit$fit$phases
  if (is.null(phases)) phases <- fit$spec$phases
  .hz_check_phase_names(phases)
  cf <- stats::coef(fit)
  do.call(rbind, lapply(names(phases), function(nm) {
    rows <- .hz_sas_rows[[nm]]
    fixed <- phases[[nm]]$fixed
    out <- lapply(seq_len(nrow(rows)), function(i) {
      r <- rows$r[[i]]
      if (is.na(r)) return(data.frame(phase = nm, parameter = rows$sas[[i]], fixed = "Yes", estimate = 0))
      key <- paste0(nm, ".", r)
      value <- if (startsWith(r, "log_")) exp(cf[[key]]) else cf[[key]]
      p <- sub("^log_", "", r)
      row <- data.frame(phase = nm, parameter = rows$sas[[i]],
                        fixed = if (p == "mu") "" else if (p %in% fixed) "Yes" else "No", estimate = unname(value))
      if (rows$sas[[i]] == "THALF") {
        rho <- .hz_rho(value, cf[[paste0(nm, ".nu")]], cf[[paste0(nm, ".m")]])
        if (!is.na(rho)) row <- rbind(row, data.frame(phase = nm, parameter = "RHO", fixed = "", estimate = rho))
      }
      row
    })
    do.call(rbind, out)
  }))
}

.hz_estimates_display <- function(est) {
  rho <- est$parameter == "RHO"
  data.frame(
    Phase = .hz_phase_column(est$phase),
    Parameter = ifelse(rho, "(RHO", est$parameter),
    `Fixed?` = est$fixed,
    Estimate = paste0(.sas_number(est$estimate), ifelse(rho, ")", "")),
    check.names = FALSE
  )
}

# Parameter Estimate Summary: the free parameters on PROC HAZARD's theta scale,
# each phase's shapes first and its rate last (E2, E3, E0), as the listing
# orders them. `theta_sas` is the hz job's table, one row per free parameter.
.hz_summary_display <- function(theta_sas) {
  phase <- sub("\\..*$", "", theta_sas$parameter)
  idx <- substring(theta_sas$sas, 2L)
  ord <- order(match(phase, names(.hz_sas_phase)), idx == "0", idx)
  th <- theta_sas[ord, , drop = FALSE]
  data.frame(
    Phase = .hz_phase_column(phase[ord]),
    Parameter = ifelse(th$sas == "", th$parameter, th$sas),
    Estimate = .sas_number(th$estimate),
    `Std error` = .sas_number(th$se),
    Z = sprintf("%.3f", th$z),
    `Prob>|Z|` = .sas_p(th$p),
    check.names = FALSE
  )
}

# The study choices' theta0 line that restarts the job from a fit's estimates:
# each rate and each parameter `phases` leaves free, on the natural scale and
# named as hz_theta() takes them. A held parameter is left out, since
# hz_theta() takes it from its phase.
.hz_theta_call <- function(fit, phases) {
  .hz_check_phase_names(phases)
  est <- .hz_estimates(fit)
  keep <- vapply(seq_len(nrow(est)), function(i) {
    nm <- est$phase[[i]]
    row <- .hz_sas_rows[[nm]]
    r <- row$r[match(est$parameter[[i]], row$sas)]
    !is.na(r) && (r == "log_mu" || !(sub("^log_", "", r) %in% phases[[nm]]$fixed))
  }, logical(1L))
  args <- paste0(est$parameter[keep], " = ", signif(est$estimate[keep], 7))
  paste0("theta0 <- hvtiRtemplates::hz_theta(phases, ", paste(args, collapse = ", "), ")")
}

# SAS names for TemporalHazard theta names, e.g. early.log_t_half -> THALF; a
# name with no SAS counterpart is kept as it is.
.hz_sas_names <- function(theta_names) {
  phase <- sub("\\..*$", "", theta_names)
  par <- sub("^[^.]*\\.", "", theta_names)
  vapply(seq_along(theta_names), function(i) {
    rows <- .hz_sas_rows[[phase[[i]]]]
    if (is.null(rows)) return(theta_names[[i]])
    at <- match(par[[i]], rows$r)
    if (is.na(at)) theta_names[[i]] else rows$sas[[at]]
  }, character(1L))
}

# The hm job's Parameter Estimate Summary: the hz table's columns, with each
# phase's covariates after its shapes and rate, named by their column and
# carrying the column's label where the data has one, as a %final listing prints
# them. `theta_sas` is the hm job's table, already in the listing's order. A
# phase not named early, constant or late keeps its own name.
.hm_summary_display <- function(theta_sas) {
  phase <- theta_sas$phase
  first <- !duplicated(phase)
  name <- ifelse(is.na(.hz_sas_phase[phase]), phase, .hz_sas_phase[phase])
  out <- data.frame(
    Phase = ifelse(first, paste0(name, ":"), ""),
    Parameter = theta_sas$parameter,
    Label = theta_sas$label,
    Estimate = .sas_number(theta_sas$estimate),
    `Std error` = .sas_number(theta_sas$se),
    Z = sprintf("%.3f", theta_sas$z),
    `Prob>|Z|` = .sas_p(theta_sas$p),
    check.names = FALSE
  )
  if (!any(nzchar(out$Label))) out$Label <- NULL
  out
}

# The start TemporalHazard assembles for a fit given no theta, for the shapes
# and rates of `phases` (.hzr_phase_start()): each phase's shapes at the values
# it declares, on the scale hazard() fits them, and each rate at `mu_start`,
# 0.1 unless the fit was told otherwise. Named as coef() names them. hm's stage 1
# starts here, its held shapes at hz's estimates; Conservation of Events then
# rescales the rates inside the fit, which the fit does not report.
.hm_model_start <- function(phases, mu_start = 0.1) {
  .hz_check_phase_names(phases)
  unlist(lapply(names(phases), function(nm) {
    rows <- .hz_sas_rows[[nm]]
    rows <- rows[!is.na(rows$r), , drop = FALSE]
    v <- vapply(rows$r, function(r) {
      if (r == "log_mu") return(log(mu_start))
      p <- sub("^log_", "", r)
      x <- as.numeric(phases[[nm]][[p]])
      if (startsWith(r, "log_")) log(x) else x
    }, numeric(1L))
    stats::setNames(v, paste0(nm, ".", rows$r))
  }))
}
