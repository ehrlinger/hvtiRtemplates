* `hz`'s Model Specifications table now carries PROC HAZARD's marks. `Used` is the start Fit 1
  began from, read with `TemporalHazard::hzr_conserve_info()`, so each rate that Conservation of
  Events scaled carries `*`, and the conserved rate reads `Yes #` in `Estimated?`. The table
  moves to just after Fit 1, since both marks come from the fit. `hz` needs TemporalHazard 1.4.1
  or later for this, and says so if an older version is installed.
