* `hm`'s stage 1 now holds each shape at the `hz` job's estimate. It held the
  values `hz`'s phases were declared with, its starting values, because naming a
  shape in `fixed` holds the value the phase carries and `hz` saves its phases as
  specified. An `hm` job rendered before this fix screened its covariates against
  the wrong shapes: render it again, and expect its stage 1 estimates to change.
