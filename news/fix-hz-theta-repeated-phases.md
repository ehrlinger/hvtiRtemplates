* `hz_theta()` and the `hz` and `hm` listing tables read a phase by its type, not its name, so a model with two phases of
  one type, such as the two early phases of a 3- or 4-phase model, now builds `theta0` and reports it. Where more than
  one phase has a value, it is named with its phase, `THALF.early2 = 3`; a bare name still reads the one phase that has
  it, and a bare name two phases share stops with the names to use. Every table takes a phase's SAS letter from its type,
  so a second early phase is E in the Parameter Estimate Summary too, kept as its own block after the first. A phase is
  labeled Early, Constant or Late only when its name is its type, and otherwise by its own name. The refit's `theta0`
  line and the alternative-model check write the suffixed names. Raised at the 2026-12-14 R training.
* A phase name must be letters, digits and underscores, starting with a letter (a dot would split a theta name in the
  wrong place, and `early-2` would not parse in the refit's `theta0` line), and two phase names may not differ only in
  case. A `"hazard"`-type phase, which PROC HAZARD has no counterpart for, now stops the listing tables;
  one named `early` was read as a cdf phase before.
