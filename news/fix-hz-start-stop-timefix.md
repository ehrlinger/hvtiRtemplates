* `hz`: a start/stop job no longer stops in its Kaplan-Meier figure with "aeqSurv exception, an interval has
  effective length 0" when a segment is only nanoseconds long. The fit used such a segment as it was, but `survival`'s
  tie rounding gave it zero length; the overlay now draws with `timefix = FALSE`, from the rows the fit used.
