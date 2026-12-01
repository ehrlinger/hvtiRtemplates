- P values the templates print themselves now have no leading zero (`.039`, `<.001`, `>.9`), as the journals print
  them and as `hvtiRtables` tables already did. That covers `ac`'s table of tests of equal survival, which printed the
  raw value to four places, and the O/E panel titles in `vt-fit` and `hs-concordance`, which printed `p 0.013` and now
  print `P .013`. The digits match `hvtiRtables`. A test fails if a template prints a P value with `format.pval()` again.
- `ac`'s `PLOT_MAX` comment says to judge where a figure stops by the number of patients at risk, not a percentage of
  the cohort, and that JTCVS asks for at least 10 at risk at the last time plotted.
