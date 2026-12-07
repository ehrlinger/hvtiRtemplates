* `hz`'s log-log plots of the cumulative hazard (`fig-cumhaz-log`, `fig-phase-components`) draw a decade the same length
  on both axes and add a dashed slope-1 line through the fit, so a slope reads as a shape: parallel to the line is a
  constant hazard, flatter a falling one, steeper a rising one. The phase panels now share one y scale, which a fixed
  aspect ratio needs; it runs down to the lowest data point rather than to the far tail of a phase's curve.
* `hz` draws observed against expected events (`fig-observed-expected`) beside its expected-minus-observed figure, on
  one scale with the line of agreement, as `hm` draws its calibration. Both captions now spell out the sign: above the
  line in the new figure, or below zero in the other, the model expects fewer events than were observed.
