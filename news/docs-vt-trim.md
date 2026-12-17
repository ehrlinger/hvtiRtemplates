* The virtual-twins templates' prose (`vt-eligibility`, `vt-survival_fit` and `vt-survival_explain`) is trimmed to reading
  guidance and cautions. The explanation of the method lives in the method article on the package site. The code is unchanged.
* `vt-survival_explain`'s "Reading the result" no longer points to a design note that does not ship; it points to the
  method article's account of what observed against expected can and cannot show.
* `vt-survival_fit` and the virtual-twins method article now say that the other arm's forest has training rows
  disjoint from the patients tested, which cannot show their deaths went unused upstream, and that O/E near 1 is
  agreement in aggregate, to be read beside the calibration fifths. `vt-eligibility` and the article now say that
  `outpro` drops only an unseen level's own column, so the score can still move, and that it has no flag for an
  unseen level.
