# SID clustering: what sid-fit, sid-clusters and sid-stability do

Three templates group patients without an outcome, by SID clustering
(Mantero and Ishwaran, 2021) from the randomForestSRC package. `sid-fit`
fills missing values, grows the SID forest and saves the dissimilarity
between every pair of patients as `sid.rds`. `sid-clusters` reads that
file, cuts the patients into K clusters for each K in a range, gives the
clusters letters that keep their identity as K grows, and registers the
assignments so a later job can read them with `JOIN`. `sid-stability`
grows the forest again with new seeds and asks which reported clusters
come back. Run them in that order. All three are **in flight**: no study
has yet run `sid-fit` or `sid-clusters` end to end, and one study has
run the shape of `sid-stability`. To ask which variables separate the
clusters, a `vp-fit` job takes the cluster at K as a classification
outcome; see
[VarPro](https://ehrlinger.github.io/hvtiRtemplates/articles/method-vp.md).

## The mechanism in five steps

Two patients that keep landing in the same terminal nodes of a forest’s
trees are close. Step through it on nine made-up patients measured on
two variables, `x1` and `x2`, with five made-up trees. Every number in
the steps is computed from those values by the page.

![](data:image/svg+xml;base64,PHN2ZyBpZD0ic2lkeC1wbG90IiB2aWV3Ym94PSIwIDAgNzIwIDQ2MCIgcm9sZT0iaW1nIiBhcmlhLWxhYmVsPSJOaW5lIG1hZGUtdXAgcGF0aWVudHMgcGxvdHRlZCBieSB4MSBhbmQgeDIuIj48L3N2Zz4=)

The stepped diagram needs JavaScript. Its five steps are nine patients
on two variables; five trees, each cutting the plane into terminal
nodes; the distance, the share of trees that part two patients (0 for
patients 1, 2 and 3, 0.2 for patients 4 and 5, 0.4 and 0.6 from patient
9 to patients 4 and 7); PAM at K = 3, with medoids 1, 4 and 7; and the
elbow and silhouette over K = 1 to 6, where the average silhouette is
highest, 0.73, at K = 3.

The toy is an illustration, not randomForestSRC’s algorithm. Four things
differ. The `sidClustering()` help page (randomForestSRC 3.10.0)
describes the first and the sharpening; PAM is
[`cluster::pam()`](https://rdrr.io/pkg/cluster/man/pam.html):

- **The trees are grown, on stretched data.** SID shifts and staggers
  each variable so that their ranges do not overlap, forms every
  pairwise product of the staggered variables, and grows a multivariate
  forest that predicts the staggered variables from the products. A
  variable that tells clusters apart varies systematically across the
  data, and splits on the products can separate that variation. The
  number of products grows with the square of the number of variables,
  and a factor adds more.
- **A screening step comes first, before the variables are stretched.**
  With `SID_REDUCE <- TRUE`, the default, randomForestSRC scores each
  original variable by holdout importance, a forest telling the data
  from a copy with its columns permuted, and keeps those with importance
  above 0; only then does it build the staggered variables. If fewer
  than two pass, it keeps the top two anyway, so a variable kept that
  way is not evidence of structure. It is slow.
- **The distance is the package’s own, and sharpened.** The toy scores
  each tree 0 or 1: same terminal node or not. randomForestSRC’s forest
  distance also scores, within a tree, how far apart two patients’
  terminal nodes sit, so neighboring nodes count as closer than distant
  ones; one tree gives values between 0 and 1, not only 0 and 1. By
  default `sidClustering()` then applies a Euclidean distance to the
  forest distance (`dist.sharpen`), so the values `sid.rds` holds are
  not bounded by 0 and 1. Read them as relative.
- **PAM searches, it does not try every set.** The toy tries every set
  of medoids, which only nine patients allow. PAM’s build and swap steps
  search for a low objective without trying every set: usually, not
  always, the minimum.

## sid-fit: the dissimilarity

| Section | What it shows | What to look for |
|----|----|----|
| Cohort | The data read, and patients missing every clustering variable, dropped | The patients you meant, one row each |
| Missing values | The share of patients missing each clustering variable, and whether it was kept | Variables dropped for missingness or for having one value |
| Imputation | How many values each imputation filled | The count you expect for the data |
| The SID forest | What the forests were grown on: the variables, those treated as factors, those dropped, those the reduce step kept, the imputation and the patients; with `M` above 1, each imputation’s agreement with the mean distance | A reduce step that kept the variables you expect; agreement near 1 |
| Save | Code only: `sid.rds`, the distance with its settings | Nothing to read |

**There is no outcome.** `VARS` defines the clusters: two patients are
close when they are alike on these variables. Name measurements of the
thing being grouped, never an outcome. Clustering on survival and then
comparing survival by cluster answers its own question.

**A sparse variable is dropped, not imputed.** A variable missing in
more than `MAX_MISSING` of patients, 40% by default, is dropped and
listed, because an imputation that invents most of a column decides the
clusters it was meant to inform. A variable with one value is dropped
too, and a patient left with no clustering variable is dropped.

**The clusters are conditional on the imputation.** The forest needs
complete data. With one imputation the filled values are treated as
known. With `M` above 1, one forest grows on each imputation and their
distances are averaged, at `M` times the cost. The agreement table gives
each imputation’s correlation with the mean distance: near 1, the
imputations agree; well below, the missing values are shaping the
distance. With nothing missing, the forests differ only by their seeds,
and the table measures the forest’s own noise, not the imputation.

**The imputed values stay inside this job.** Whatever describes the
clusters later reads the study data, so it describes what was measured,
not what was imputed. `IMPUTE <- "none"` imputes nothing, for data
completed upstream: a variable over `MAX_MISSING` is still dropped, the
job stops if a kept clustering variable is missing anywhere, and it
needs `M = 1`.

**A seed reproduces a fit only on one thread and one randomForestSRC
version.** The template pins one thread, because the forest changes with
the thread count with every seed held fixed. From randomForestSRC 3.10.0
the same seed grows a different forest; `rfsrc.RNGversion()` selects the
old generator, to reproduce an earlier fit.

**`sid.rds` holds no identifiers and no forest.** Patients are named by
a study-keyed digest of their ID. The forests hold patient values and
nothing downstream reads them, so they are saved neither in `sid.rds`
nor in the caches. `SID_ARGS` cannot carry patient data (`x.no.sid`,
`case.wt`, `samp`) for the same reason.

## sid-clusters: choosing K and naming the clusters

| Section | What it shows | What to look for |
|----|----|----|
| The dissimilarity | The patients and the clustering variables read from `sid.rds` | The count `sid-fit` reported |
| Clustering over K | Code only: a fit at every K from 1 to `K_METRICS_MAX` or the top of `K_RANGE`, whichever is larger | Which metric and method ran, printed when not the default |
| Choosing K | The elbow and the average silhouette by K, and a table with the silhouette maximum marked | Where the elbow levels off; whether the silhouette agrees |
| Letters across K | Patients per cluster at each K by letter, the match to `REFERENCE`, small-cluster and identifiability notices, the Sankey, the lineage table and where each new cluster came from | Clusters that keep their letter and most of their patients |
| The solution at K | Each patient’s silhouette width, the average and share negative by cluster, a two-dimensional map, and the `COLLAPSE` groups | Few negative widths in each cluster |
| Reading the result | How to read the Sankey, the silhouette and the sizes, and which jobs take the clusters next | Nothing new: a summary of what to read |
| Save | The registered assignments, and the lines a later job uses to read them | The `JOIN` and `REDUCE` lines to copy |

**PAM, unless you ask for the tree.** PAM chooses K patients as medoids
and puts each patient with the nearest one, on the SID distance.
`CLUSTER_METHOD <- "hclust"` cuts one complete-linkage tree of the
distance at each K, which is what `sidClustering()` returns when given
`k`. `PAM_ON <- "profile"` runs PAM on the Euclidean distance between
patients’ rows of distances, a different metric that gives different
clusters. Both exist to reproduce an earlier analysis, not as better
choices, and `"hclust"` needs `PAM_ON <- "sid"`. Either method is
deterministic given the distance, so this job needs no seed and costs
seconds.

**K is a judgment, stated as one.** The elbow is the PAM objective, the
mean distance from each patient to its medoid, relative to one cluster;
under `"hclust"` it is the tree’s height at K clusters, the widest
cluster’s diameter. It always falls, so K is read where the fall levels
off. The metrics run past `K_RANGE` because an elbow is visible only
with points on both sides of it. The silhouette maximum is one
suggestion, not a rule. Leave `K <- NULL` for the first render: the
sections that need K are skipped and say so. A final render needs K. The
job hands on two things, and a draft hands on neither. The selected
solution in `sid-clusters.rds` is NULL, so a `vt` job that reads it
stops until K is set. The registered assignments, a letter column `C<K>`
for every K in `K_RANGE`, are written and registered only when K is set:
without K, `REFERENCE` sets no letters and `COLLAPSE` writes no `G<K>`,
so a draft rendered after a final one leaves the registered `C<K>` and
`G<K>` unchanged, and a draft before any final render registers nothing
to `JOIN`.

**Letters are names, not ranks.** PAM numbers its clusters arbitrarily.
At the first K the clusters take letters largest first; at each later K,
every cluster’s parent is the cluster at the K before that gives it most
of its patients, the largest child keeps the parent’s letter and its
siblings take new ones. `ORDER_BY` lists the clusters by their median of
a numeric column, which gives an order to read; it changes no cluster
and no letter.

**Read the lineage table across.** A cell such as `120: 95% to C` is 120
patients, 95% of whom are together in cluster C at the next K. About 90%
or more to its own letter is a cluster carried forward intact; about 50
to 70% is a split.

**Pinning letters.** `OVERRIDES` pins a letter to a PAM cluster number
at one K, a domain decision written down. The numbers come from
`sid-fit`’s forest, so after a refit they go stale. `REFERENCE` names an
earlier assignment, such as a published one, and matches the clusters at
K to its groups one to one by Jaccard index: the best remaining pair is
matched, both are set aside, and so on, and a table reports each match.
The matching is greedy, so a cluster can take its second-choice group’s
letter, or none: a cluster left over keeps the lineage rule’s letter.
Read the table before trusting a copied `COLLAPSE`. Patients the
reference does not assign are left out of the score, with a warning. Set
`REFERENCE` or `OVERRIDES` at K, not both.

**A `COLLAPSE` copied from another analysis needs that analysis’s
letters.** Without `REFERENCE` or `OVERRIDES` at K, it merges this
render’s lineage letters, which need not be the clusters the other
analysis named, and the job warns. With `REFERENCE` it may name only
letters a cluster matched, and stops otherwise.

**Separation and size.** A negative silhouette width means a patient is
closer to another cluster than to its own; a cluster with many is poorly
separated even when the average looks acceptable. The two-dimensional
map keeps only part of the distance, so clusters that overlap there may
still be separate. A cluster under `MIN_SIZE`, 20 by default, is
flagged: later per-cluster tables and a `vp-fit` need enough patients in
each.

**A cluster is a description, not a diagnosis.** It is a region of the
clustering variables where patients are alike, found without any
outcome. A `dc-tables` job describes the clusters by joining the
registered dataset; a job that models one row per patient also sets
`REDUCE` to keep the first record by the patient ID.

## sid-stability: what the data fix

| Section | What it shows | What to look for |
|----|----|----|
| The reported solution, The data the refits use | K, the groups, the settings from `sid-fit`, and how many values were filled from its imputations | The settings you reported; the job stops if the data changed |
| The refits | Code only: the refits, grown with `sid-fit`’s settings and new seeds, labels cached one file per refit | Nothing to read |
| Agreement with the reported groups | The adjusted Rand index (ARI) over refits; each group’s Jaccard, refits that found it and the `TRACK` share; the agreement figure | A high, single-peaked ARI; groups found in nearly every refit |
| Agreement with the reference | With a `REFERENCE`, the ARI and each reference group’s Jaccard | How closely the refits reproduce the earlier groups |
| Label-free agreement | The ARI of the raw cluster labels at each K, no matching; with `COLLAPSE`, before the merge | Whether a low refit clusters differently or was relabeled |
| When a group is not found | Where a lost group’s patients went | Which groups exchange patients |
| Co-association, The clusters before COLLAPSE | How often each pair is together, PAC, the mean within and between groups; with `COLLAPSE`, the clusters at K measured on their own | Dark diagonal blocks, a low PAC |
| Across K, Patient subsamples, Without the dropped variables | Each cluster’s median Jaccard at every K; with `BOOT_REPEATS`, the same on subsamples of patients; with `DROP_VARS`, the refits without those variables | Lineages that hold; groups that survive the drop |
| An alternative grouping, Groupings at another K | With `ALT_COLLAPSE`, another grouping of the clusters at K; with `ALT_K`, groupings of the clusters at `ALT_K_K`; each measured on the same refits and subsamples | Groups that hold as well as, or better than, the reported ones |
| Size-adjusted refits | With `SIZE_FREE_N`, refits whose `SIZE_FREE_VARS` are adjusted for `SIZE_VAR`, beside their twins; the eta-squared of `SIZE_VAR` across the clusters | Clusters that hold under the adjustment; one that is lost depends on it |
| Repeated imputation | With `IMPUTE_N`, refits on new imputations beside their twins; the ARI between twins against the ARI between seeds | Twins that agree about as well as two seeds do |
| Save | Code only: the agreement results, saved with patients named by ID digest | Nothing to read |

**This is the method’s own randomness only.** Each refit grows
`sid-fit`’s forests again on the same patients and the same completed
values, read from `sid-fit`’s caches and never imputed again, with new
seeds, and clusters them as `sid-clusters` did. The cohort is the same,
but a new seed still changes which patients each tree samples and which
splits it tries. A group that comes back across many seeds is fixed by
the data, not the draw; one that comes and goes depends on the forest’s
randomness. By default the imputation is not repeated, and other analyst
choices, K and the variable list, belong to sensitivity analyses. The
optional subsamples (`BOOT_REPEATS`, 0 by default) also change which
patients reach the forest: each grows the forests on a share of the
patients drawn without replacement, and measures each cluster on the
patients that draw holds.

**Matching first, then agreement.** Each refit cluster takes the letter
of the reported cluster it overlaps most, so several refit clusters may
take one letter and a group may be taken by none. A group no refit
cluster matched counts as Jaccard 0, so the median includes the refits
that lost it. When the ARI values fall in two sets with a gap of 0.15 or
more, the report says so; the label-free ARI then shows whether the low
set clusters the patients differently. With `COLLAPSE`, the group ARI is
on the merged groups and the label-free ARI on the clusters before the
merge, so the two can differ with no relabeling.

**The co-association needs no labels.** It is the share of refits that
put each pair together at K. PAC, the proportion of ambiguous
clustering, is the share of pairs whose co-association falls strictly
between the two `PAC_BAND` cutoffs: with the default band, pairs
together in more than 10% and fewer than 90% of refits. With
`PAC_BAND = c(0.4, 0.6)`, a pair together in 30% of refits does not
count.

**`DROP_VARS` answers circularity.** When a variable might build the
groups it is then used to describe, it repeats the refits without it,
and the table compares the two. It doubles the run time. `TRACK` follows
the share of one binary characteristic, or one level of a coded one, in
each group; it need not be a clustering variable.

**Four optional checks answer reviewers’ questions.** All are off by
default. `ALT_COLLAPSE` names another grouping of the clusters at K, and
`ALT_K` groupings of the clusters at another K, `ALT_K_K`. Both are
measured on the refits and subsamples already made, matching a refit’s
clusters to the letters first and then grouping them, so they grow
nothing. `SIZE_FREE_N` asks how much the clusters depend on inputs
indexed to body size: the first `SIZE_FREE_N` refit seeds are grown
again with each `SIZE_FREE_VARS` input replaced by its residual from a
linear fit of log(x) on log(`SIZE_VAR`), pooled over all patients, and
each is compared with its twin, the refit from the same seed on the
inputs as they are. The adjustment removes only that straight-line
association on the log scale: zeros, a curved association and the other
clustering variables can still carry size. So it measures sensitivity to
the adjustment, and a cluster lost under it is not shown to be a
body-size group. `IMPUTE_N` asks what the imputed values decide: each
draw fills the missing values again with `sid-fit`’s own imputation
call, M times as `sid-fit` does, changing only the seed, and is compared
with its twin. The ARI between twins measures the imputation alone; the
ARI between two refits on `sid-fit`’s imputations, the seed alone.

**It is slow.** Each refit grows all of `sid-fit`’s forests again: the
template records 50 refits of a 5000-tree forest on 774 patients taking
about 5.5 hours. Refits are cached one per file, so a stopped run
resumes and more refits reuse the ones made. Each patient subsample
costs about as much as a refit, so `BOOT_REPEATS <- 50` adds as much
again.

## Reading a new fit

1.  In `sid-fit`, the variables dropped and kept, how many values were
    imputed, and what the reduce step kept.
2.  With `M` above 1, agreement with the mean distance near 1.
3.  In `sid-clusters`, a first render with `K <- NULL`: the elbow, the
    silhouette and the sizes.
4.  Choose K and say why. Read the lineage table and the Sankey for
    clusters that hold across K.
5.  At K: no cluster under `MIN_SIZE`, and few negative silhouette
    widths in each cluster.
6.  If the letters must match an earlier analysis, set `REFERENCE` and
    read its Jaccard table before any `COLLAPSE`.
7.  In `sid-stability`, the ARI over refits, then each group’s Jaccard
    and how often it was found.
8.  For a group often lost, where its patients go, and the
    co-association between the groups that trade them.
9.  With `DROP_VARS`, whether the groups survive without the variables
    they are used to describe.
10. With `SIZE_FREE_N` or `IMPUTE_N`, whether the clusters come back
    under the size adjustment or on new imputations about as well as in
    their twins.

## The settings

Read from the templates when this site was built, so the defaults here
are the ones that ship.

### sid-fit

| Setting | Default | About |
|:---|:---|:---|
| `DATASET` | `"built"` | The dataset this job reads, by the name \_study.yml registers it under. |
| `ANALYSIS_SET` | `NULL` | A named subset of the study dataset, such as the CABG patients alone, saved by hvtiRdatabuild::write_analysis_set(), or NULL to read DATASET whole. |
| `WHERE` | `NULL` | Rows to keep, dplyr::filter() style, or NULL to keep every row. |
| `ID` | `"ccfid"` | The identifier of the unit this job counts, one column. |
| `KEY` | `ID` | What makes a row unique. Clustering is one row per patient. |
| `JOIN`, `JOIN_VARS`, `REDUCE`, `JOIN_KEY` | `NULL`, `NULL`, `NULL`, `NULL` | Optional, and needs no edit: NULL reads the cohort alone. |
| `VARS` | `c("age", "female", "hx_chf")` | The clustering variables. These DEFINE the clusters: two patients are close when they are alike on these. |
| `FACTORS` | `NULL` | Optionally, clustering variables to treat as categories rather than numbers, such as a graded degree (0 to 4) or a coded class (1 to 3). |
| `MAX_MISSING` | `0.4` | A variable missing in more than this share of patients is dropped and listed, not imputed. |
| `NTREE`, `SID_REDUCE` | `5000`, `TRUE` | The forest. NTREE = 5000 is what the studies behind this template used. |
| `SID_ARGS` | [`list()`](https://rdrr.io/r/base/list.html) | Optionally, other sidClustering() arguments by name, to match an analysis that set them. |
| `IMPUTE`, `M`, `MICE_MAXIT` | `"mice"`, `1`, `50` | How missing values are filled before the forest, which needs complete data. |
| `SEED` | `1024` | The seed. Imputation m and its forest use SEED + m - 1: it is part of each cache key, sets R’s generator for the call (cache_fit() runs it under that seed), and is handed to sidClustering() as `seed =`. |
| `REFIT` | `FALSE` | Set TRUE after changing a choice above. A cache whose inputs changed stops the render instead of returning the old result; TRUE recomputes only the caches that are out of date. |

### sid-clusters

| Setting | Default | About |
|:---|:---|:---|
| `K_RANGE` | `2:9` | The solutions to assign letters and draw in the Sankey, smallest K first. |
| `K` | `NULL` | The solution this study reports, one of K_RANGE. Leave NULL for the first render: the metrics and sizes below are how K is chosen, and every section that needs K is skipped, saying so. |
| `OVERRIDES` | [`list()`](https://rdrr.io/r/base/list.html) | Letters pinned by hand, by solution and PAM cluster number. |
| `REFERENCE` | `NULL` | Optionally, an earlier assignment of these patients, such as a published one, registered as a dataset keyed by the patient ID. |
| `COLLAPSE` | `NULL` | Optionally, groups made of clusters at K, written as an extra column G\<K\>. |
| `MIN_SIZE` | `20` | A cluster smaller than this at K is flagged. Later per-cluster tables and a vp-fit with the cluster as outcome need enough patients in each. |
| `ORDER_BY` | `NULL` | Optionally, a numeric column of the clustered data whose median orders the clusters for reading. |
| `K_METRICS_MAX` | `15` | How far the K metrics run. They are drawn beyond K_RANGE on purpose: an elbow is only visible with points on both sides of it. |
| `PAM_ON` | `"sid"` | What PAM clusters on. “sid”, the default, runs PAM on the SID distance itself, pam(as.dist(D), k). |
| `CLUSTER_METHOD` | `"pam"` | How the distance is cut into K clusters. “pam”, the default, is PAM as above. |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |

### sid-stability

| Setting | Default | About |
|:---|:---|:---|
| `REPEATS` | `50` | The number of refits. Each grows sid-fit’s whole set of forests again, so the job takes REPEATS times as long as sid-fit’s forests (50 refits of a 5000-tree forest on 774 patients took about 5.5 hours). |
| `SEED_OFFSET` | `100` | Where the refit seeds start. Refit r’s forests are seeded from SEED_OFFSET + (r - 1) \* M + 1, M seeds apiece. |
| `TRACK` | `NULL` | Optionally, a binary cohort column (0/1 or TRUE/FALSE) whose share is tracked in each reported group across the refits, such as the repair pathway when a group is known for it, or one level of a coded column. |
| `DROP_VARS` | `NULL` | Optionally, clustering variables to leave out in a second set of REPEATS refits, compared with the first. |
| `BOOT_REPEATS` | `0` | Optionally, the number of patient subsamples. Each grows sid-fit’s forests on a random BOOT_FRACTION of the patients, drawn without replacement, and clusters them as sid-clusters does, so it asks whether the clusters come back from other patients, not only from other seeds. |
| `BOOT_FRACTION` | `0.8` | The share of the patients in each subsample, a whole percentage such as 0.8 (the cache names carry it). |
| `ALT_COLLAPSE` | `NULL` | Optionally, an alternative grouping of the clusters at K, measured beside the reported groups on the same refits and subsamples: a named list with one entry per group, naming the letters it joins, such as ALT_COLLAPSE \<- list(`C+E` = c(“C”, “E”), `D+F+G` = c(“D”, “F”, “G”)) Letters not named stay as they are. |
| `ALT_K` | `NULL` | Optionally, groupings of the clusters at another K, ALT_K_K, each measured on the same refits and subsamples as ALT_COLLAPSE is at K: a named list of groupings, each written as ALT_COLLAPSE is, such as ALT_K \<- list(proposed = list(`E+I` = c(“E”, “I”), `D+F+G` = c(“D”, “F”, “G”))) No refit is grown again. |
| `ALT_K_K` | `NULL` | The K at which ALT_K’s groupings are measured, one of the K sid-clusters drew. |
| `SIZE_FREE_N` | `0` | Optionally, the number of size-adjusted refits. The first SIZE_FREE_N refit seeds are grown again with each SIZE_FREE_VARS input replaced by its residual from a linear fit of log(x) on log(SIZE_VAR), so each has a twin among the refits that differs only in that adjustment. |
| `SIZE_VAR` | `NULL` | The body-size column the size-adjusted refits regress on, such as body surface area at the measurement. |
| `SIZE_FREE_VARS` | `NULL` | The clustering variables to adjust for size, such as the measurements the build indexed to body size. |
| `SIZE_FREE_K` | `NULL` | The K at which the size-adjusted refits are measured, one of the K sid-clusters drew, such as the K where a group of small patients splits off. |
| `IMPUTE_N` | `0` | Optionally, the number of refits grown on new imputations. |
| `IMPUTE_SEED_OFFSET` | `5000` | Where the new imputations’ seeds start. Draw j’s imputation m is seeded IMPUTE_SEED_OFFSET + (j - 1) \* M + m. |
| `PAC_BAND` | `c(0.1, 0.9)` | The co-association band counted as ambiguous: a pair of patients clustered together in more than the first share of refits and fewer than the second (PAC, the proportion of ambiguous clustering). |
| `SAVE_FIGURES`, `FIGURES` | `TRUE`, `NULL` | Each figure is saved to graphs/ as a PNG (for Word) and a PDF (for the publisher); options(hvtiRtemplates.figure_tiff = TRUE) adds a TIFF, written through the ragg package. |
| `REFIT` | `FALSE` | Set TRUE after changing a choice above. A cache whose inputs changed stops the render instead of returning the old result; TRUE recomputes only the caches that are out of date. |
