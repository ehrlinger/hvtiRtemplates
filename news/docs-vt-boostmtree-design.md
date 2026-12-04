- `template_catalog()` lists five queued virtual-twins paths beside `vt-survival_fit`, which grows survival forests:
  `vt-hazard_fit` (a TemporalHazard parametric model per arm), `vt-boostmtree_fit` (a repeated-measures outcome,
  cross-fitted by patient), `vt-mixed_model_fit` (a repeated-measures outcome with a mixed-effects model),
  `vt-categorical_fit` (a binary or multiclass outcome) and `vt-regression_fit` (one continuous outcome). None is
  built yet. Qualifiers name the method and the stage, as `nb-boostmtree_fit` does.
