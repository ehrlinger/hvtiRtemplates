* `hz` and `hm` now say near the top of the report what runs next and in what order:
  `hz`, then the `hm` selection runner (`hm.<subject>.<type>.runner.R`, which writes
  `hm-selection.rds`), then `hm`. `hm` says to run the runner before rendering, and both
  say that `bh` runs beside `hm` and is not a step `hm` depends on.
* `ac`'s manuscript figure titles its at-risk row "Number at risk".
* `hz` explains its checks in the report, not only in the code: what the seed probes start from and how to read
  `vs_reported`, what the `noconserve` refit shows and how to read `excess` and the expected-events table, what
  each estimates column means, and what the fit-against-the-data figures and their 68% bands are for. The
  "As the SAS listing prints them" table is now "On the fitting scale, with Wald tests". When `ALT_PHASES` is
  NULL the report now says the alternative-model check was skipped, and that a constant phase is tested only when
  one is named there.
* Optional chunks a study may edit carry an `optional-` label, so the editor's chunk outline lists them beside the
  `edit-` chunks: `ac`'s `optional-derive` (was `derive`) and `hz`'s `optional-alt-model-choices` (was
  `alt-model-choices`). A job upgraded across the rename lists the old label for review.

- The README's job instructions, the `ac` and `hz` headers, *Work a job* and the gallery now say how to find the work in
  a job: search `EDIT:` for what you must change and `optional-` for what you may. Each run sheet's outline names the
  template's `optional-` chunks, and `hm`'s sheet now says to run the selection runner before rendering rather than
  calling it optional. The gallery's opening paragraph gives the `ac`, `hz`, runner, `hm` order.
