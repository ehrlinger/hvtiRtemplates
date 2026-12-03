* Every template's own version check now asks for at least the version `DESCRIPTION` declares. Thirty-two
  templates checked for less, some by several releases: `hz` for TemporalHazard 1.2.8 against a floor of
  1.3.2, `dc-trends` for hvtiPlotR 2.7.7 against 2.8.26, `bh` for hvtiRbootstrap 0.9.0 against 0.9.8. A check
  below the floor passes on a package the rest of the job cannot use, so the render fails later on a call whose
  message names no version. A new test fails when any template's check falls below its floor.
