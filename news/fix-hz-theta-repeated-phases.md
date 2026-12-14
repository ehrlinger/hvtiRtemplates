* `hz_theta()` and the `hz` listing tables read a phase by its type, not its name, so a model with two phases of one type,
  such as the two early phases of a 3- or 4-phase model, now builds `theta0`. Where more than one phase has a value, it is
  named with its phase, `THALF.early2 = 3`; a bare name still reads the one phase that has it, and a bare name two phases
  share stops with the names to use. The Model Specifications and Estimates tables label such a phase by its own name, and
  the refit's `theta0` line writes the suffixed names. Raised at the 2026-12-14 R training.
