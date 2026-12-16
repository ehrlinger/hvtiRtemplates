* The test that no two files in `R/` define the same name skips where `R/` holds no source, as under `covr`, which
  runs the tests beside the installed package's `R/`; it failed there and stopped the coverage run. It now also reads
  a top-level `pkg::f()` call without stopping, and flags a name only when two files define it.
