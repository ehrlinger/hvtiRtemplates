* The `hz` cross-start test no longer depends on TemporalHazard stalling. TemporalHazard#787's fix, merged without a
  version bump, let the unconserved fits on its wide-interval data reach the unconserved maximum at 35caf00, so the
  stall the test was built on did not occur and `R CMD check` failed on that build. The test now checks that `hz`
  reads that gap as the constraint with either build, and checks the stalled fit's verdict on a table of its shape.
  The template is unchanged.
* `hm`'s migration says when the screen's PROC HAZARD step uses SAS macros. TemporalHazard from #404 does not translate
  such a step, so a screen with `sle=&sle` has no fit to read, and the migration refused it as a job with no screen.
  The refusal now adds that the step uses SAS macros and to migrate the expanded step from a run with
  `options mprint;`. Its test accepts this and the earlier report, which read the screen and left `sle=` unread.
