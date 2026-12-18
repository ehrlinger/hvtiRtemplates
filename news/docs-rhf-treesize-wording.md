* `rhf-fit`'s tree-size warning now says what the events over 10 is: about one terminal node asked for per 10 events in
  the cohort. Each tree grows on about 63% of the patients and may stop short of that size, so its nodes average fewer
  than 10 events. The `TREESIZE_UPPER` setting and the method article say that setting it lifts the search's
  refusal to run under 60 events, and its error shows a text value in quotes and an empty one as `numeric(0)`.
