* `rhf-fit`'s tree-size warning now says what the events over 10 is: about one terminal node asked for per 10 events
  in the cohort. Each tree grows on about 63% of the patients, so at full size its nodes average about 6 events; a
  tree that stops short of that size has fewer, larger nodes. The `TREESIZE_UPPER` setting and the method article say
  that setting it lifts the search's refusal to run under 60 events, and its error shows a text value in quotes and an
  empty one as `numeric(0)`.
