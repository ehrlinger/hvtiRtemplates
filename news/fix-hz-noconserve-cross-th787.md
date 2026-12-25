* The `hz` cross-start test no longer depends on TemporalHazard stalling. TemporalHazard#787's fix, merged without a
  version bump, lets the unconserved fits on its wide-interval data reach the unconserved maximum, so the stall the
  test was built on no longer occurs and `R CMD check` failed on 1.4.2 from 35caf00. The test now checks that `hz`
  reads that gap as the constraint with either build, and checks the stalled fit's verdict on a table of its shape.
  The template is unchanged.
