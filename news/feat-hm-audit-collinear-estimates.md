* `hm`'s covariate audit (`tbl-audit`) gains a `next_step` column saying what each candidate needs: `None`, `Check`
  (the rule cannot decide, such as a small whole-number column that may be a count or a set of categories) or `Remove`
  (part of the response, or the patient identifier). An `action` taken automatically, a factor converted to numbers,
  is starred.
* `hm`'s collinearity screen (`tbl-collinear`) reports pairs from |r| = 0.90 rather than only at 0.99, each in a tier
  (0.90 to 0.95, 0.95 to 0.99, 0.99 or more), so a near-duplicate is visible when the model has room for few
  covariates.
* `hm`'s covariate estimates (`tbl-estimates`) carry a `phase` column and are sorted within phase by the hazard ratio per
  IQR, either side of 1, rather than across phases by the raw coefficient, whose size depends on the covariate's units.
* `hm`'s fitting-scale table is headed "On the fitting scale, with Wald tests", as `hz`'s is, and says that its shape
  rows are on the scales of `hz`'s table of that name, and how they relate to `hz`'s natural-scale table.
