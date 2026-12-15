# Starting values for a multiphase hazard fit, by their SAS names

Builds the `theta` vector that
[`TemporalHazard::hazard()`](https://ehrlinger.github.io/TemporalHazard/reference/hazard.html)
reads for a multiphase fit from values named as a PROC HAZARD `PARMS`
statement names them, on the natural scale: `MUE`, `THALF`, `NU` and `M`
for the early phase, `MUC` for the constant phase, and `MUL`, `TAU`,
`GAMMA`, `ALPHA` and `ETA` for the late phase. It puts each value in the
position `hazard()` reads and takes the logarithm where `theta` holds
one, so no position is counted and no
[`log()`](https://rdrr.io/r/base/Log.html) is written by hand. Wrapping
the wrong element in [`log()`](https://rdrr.io/r/base/Log.html) produces
a fit, not an error.

## Usage

``` r
hz_theta(phases, ...)
```

## Arguments

- phases:

  A named list of
  [`TemporalHazard::hzr_phase()`](https://ehrlinger.github.io/TemporalHazard/reference/hzr_phase.html)
  objects of type `"cdf"`, `"constant"` or `"g3"`, PROC HAZARD's early,
  constant and late phases. A name is letters, digits and underscores,
  starting with a letter (`early2` or `early_2`, not `early.2` or
  `early-2`), and no two names may differ only in case. `early`,
  `constant` and `late` read most like a listing.

- ...:

  Starting values, each one finite number named by its SAS parameter, or
  by its SAS parameter and phase (`MUE.early2`) where more than one
  phase has it; the names are not case sensitive. A shape not given
  starts at its phase's value, and a rate not given at 1. A rate or time
  scale must be above zero.

## Value

A named numeric vector in the order and on the scale `hazard()` reads,
named by
[`TemporalHazard::hzr_theta_names()`](https://ehrlinger.github.io/TemporalHazard/reference/hzr_theta_names.html).

## Details

This is how the `hz` template's study choices write `theta0`, and the
line the `hz` report prints to restart a fit from its own estimates.

A phase is read by its type: a `"cdf"` phase takes the early names, a
`"constant"` phase `MUC`, and a `"g3"` phase the late names. When two
phases share a type, as two early phases do in a 3- or 4-phase model, a
value is named with its phase after a dot, `THALF.early2 = 3`, because
the bare `THALF` would not say which. A bare name stays for a value only
one phase has.

## Examples

``` r
if (requireNamespace("TemporalHazard", quietly = TRUE)) {
  phases <- list(
    early = TemporalHazard::hzr_phase("cdf", t_half = 0.08, nu = 1, m = 0, fixed = c("nu", "m")),
    late  = TemporalHazard::hzr_phase("g3", tau = 1, gamma = 1, alpha = 1, eta = 1,
                                      fixed = c("tau", "gamma", "alpha", "eta"))
  )
  hz_theta(phases, MUE = 0.036, THALF = 0.079, MUL = 0.091)
}
#>     early.log_mu early.log_t_half         early.nu          early.m 
#>        -3.324236        -2.538307         1.000000         0.000000 
#>      late.log_mu     late.log_tau       late.gamma       late.alpha 
#>        -2.396896         0.000000         1.000000         1.000000 
#>         late.eta 
#>         1.000000 
```
