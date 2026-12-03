- `hz` no longer says that its events at a time of zero, fitted as interval-censored rows, turn Conservation
  of Events off. TemporalHazard 1.3.2, the version this package requires, conserves interval- and
  left-censored rows, each as one event at its upper bound, as HAZARD does (TemporalHazard#750). The
  comment above the conservation table now says so, and the warning raised when conservation is not
  applied no longer blames those rows.
