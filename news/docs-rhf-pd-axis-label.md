* The `rhf-explain` partial dependence figure's axis now reads "Value held fixed across follow-up", and its reading note
  says what that means: each value replaces every sampled patient's own history for the whole of follow-up, the other
  predictors keep their observed values, and each line is one point of follow-up. For a predictor that changes within a
  patient, read the shape, not the height.
