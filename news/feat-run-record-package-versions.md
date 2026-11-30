- Every report now records the version of each package its job's `setup` chunk attaches, checks for, or sets a
  floor on, in a **Packages** row of the "About this run" table and under `reproducibility$packages` in the
  embedded provenance. Until now a report named only hvtiRtemplates' version, so an `hz` report could not say
  which TemporalHazard fitted it except in its Methods sentence. A package that is not installed reads "not
  installed". A job with no `setup` chunk records none.
