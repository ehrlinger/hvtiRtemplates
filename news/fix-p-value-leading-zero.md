- P values the templates print themselves now have no leading zero (`.039`, `<.001`, `>.9`), as the journals print
  them and as `hvtiRtables` tables already did. That covers `ac`'s table of tests of equal survival and `hm`'s selection
  path, which printed the raw value, and the O/E tables and panel titles in `vt-survival_fit` and `hs-concordance`, whose titles
  printed `p 0.013` and now print `P .013`. The digits match `hvtiRtables`. A test fails if a template prints a P value
  with `format.pval()`, or prints a P column without formatting it.
- `ac`'s `PLOT_MAX` comment says to judge where a figure stops by the number of patients at risk, not a percentage of
  the cohort, and that JTCVS asks for at least 10 at risk at the last time plotted.
