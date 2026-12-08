* `sid-clusters` and `sid-stability` record exhibits and a Methods paragraph for `ar` analysis reports, as `hz`, `ac`
  and `hp` do. `sid-clusters` records its Sankey and silhouette figures, its sizes, silhouette and collapse tables
  (saved unformatted under `documents/`) and, once K is set, a `methods` value with the patients, variables, K and
  cluster and group sizes. `sid-stability` records its agreement figure, its per-group stability table and, under
  `agreement-text`, the adjusted Rand index summary. Piloted in a study before it moved here.
* `sid-clusters` takes a new study choice, `ORDER_BY`: a numeric column whose median orders the clusters at each K, and
  the groups `COLLAPSE` makes, in every table and figure, smallest first. The Sankey stacks them the same way, and
  `sid-stability` lists its groups in that order, read from `sid-clusters.rds`. It changes no cluster and no letter.
  `NULL`, the default, lists clusters by letter as before.
* An `ar` report shows a table to three significant digits; whole numbers stay whole, entry by entry, and the saved file
  keeps every digit.
* `ar_paste_methods()` writes a job's Methods paragraph once, under the first item that cites the job. Its later items
  say "As in Item N." beneath their own review stamp, so a changed paragraph still calls out on each of them.
