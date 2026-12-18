* A method article for the mixed-model template, *Mixed models: what the mm template does*, on the package site under
  Methods. Five made-up patients measured four times show why a patient's repeated measurements raise the standard
  error of a level and lower that of a change over time; it then says what each section of the report shows, the five
  covariance structures and how to choose between them, the degrees of freedom behind the p-values and the dropout a
  mixed model cannot correct, and lists the study choices. The template links to it from its opening paragraphs, and
  the README lists it.
* The `mm` report now has a heading over each section, with a short note on what to look for: the measurements per
  patient, the time terms read through the course, a correlation near 1, a slope variance at the boundary (not by
  itself evidence that the slopes do not vary), the structure comparison, degrees of freedom that can move a p-value
  across 0.05 against `PROC MIXED`, and the dropout that pulls the late course toward the patients who stayed.
