* `rm-linear`'s note on its estimates table said imputed data are tested on Rubin's degrees of freedom. They are tested
  on Barnard and Rubin's, as `mice::pool()` computes them, which `PROC MIANALYZE` gives only with `EDF=` set; the
  note now says so, as the regression method article does.
