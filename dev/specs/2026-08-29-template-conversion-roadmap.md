# Template conversion roadmap

**Date:** 2026-08-29
**Status:** live — this document tracks work in progress
**Design:** `2026-08-29-template-conversion-roadmap-design.md`, which argues
every decision recorded here. Read it before changing anything.

The catalog records 55 template rows across 44 prefixes; 14 templates ship.
This is the queue for the rest, backed by `inst/extdata/templates.json` here.

## How to read this

**One template per prefix.** Variants become `EDIT:` markers inside the file,
not separate templates.

**Batched by family.** One design spec per family, then one implementation PR
per prefix off it. Batches 0 to 2 are decided; **3 and later are provisional**
and will be reordered as evidence arrives.

**Two counts, measuring different things.** *Breadth* counts studies using that
job type across every extension and is SAS-dominated — it measures how much a
template is worth. *R exemplars* counts studies with an R job of that type — it
measures how much precedent there is to extract from. A prefix can be wide and
precedent-free; `bd` is 1,134 and 15. Never conflate them.

**An em dash means unmeasured, not zero.** Nine prefixes have a measured zero R
exemplars, which is a finding, not a gap.

## Changing this document

Do not hand-edit the generated tables. Edit `inst/extdata/templates.json`,
then run:

```sh
python3 dev/specs/artifacts/roadmap_render.py
```

`check-roadmap-counts.py` fails the PR if the two disagree, or if a `shipped`
row has no template on disk.

<!-- BEGIN GENERATED -->

> Generated from this package's template catalog (`inst/extdata/templates.json`) by
> `artifacts/roadmap_render.py`. Do not hand-edit these tables —
> edit the catalog and re-render. CI checks the agreement.

**84 templates in scope**, of which 55 exist on disk.

## By family

### hazard-chain (batch 1)

| template | status | breadth | jobs | R exemplars | blocked on |
|---|---|---|---|---|---|
| `hs-setup` | shipped | 144 | 140 | 7 | — |
| `hm` | shipped | 383 | 373 | 2 | — |
| `hs-concordance` | shipped | — | 3 | 0 | — |
| `hs-score` | shipped | — | — | 0 | — |

### bootstrap (batches 0–2)

| template | status | breadth | jobs | R exemplars | blocked on |
|---|---|---|---|---|---|
| `bh` | shipped | 322 | 320 | 2 | — |
| `bc` | shipped | 16 | 16 | 0 | — |
| `bl` | shipped | 352 | 352 | 1 | — |
| `br` | shipped | 103 | 103 | 1 | — |
| `bq` | queued | 2 | 2 | 0 | hvtiRbootstrap#16 |

### bootstrap-ci (unscheduled)

| template | status | breadth | jobs | R exemplars | blocked on |
|---|---|---|---|---|---|
| `bn` | queued | 214 | 108 | 0 | — |

### plots (batch 3)

| template | status | breadth | jobs | R exemplars | blocked on |
|---|---|---|---|---|---|
| `dc-eda` | shipped | — | — | — | — |
| `dc-trends` | shipped | — | 80 | 75 | — |
| `dc-variable` | queued | — | 237 | 2 | — |
| `dp-procs` | queued | — | 35 | 0 | — |
| `dp-spaghetti` | queued | — | 40 | 40 | — |
| `hp` | **revisit** | 557 | 541 | 16 | — |
| `lp-mirror` | shipped | 636 | 310 | 186 | — |
| `mp` | queued | 82 | 41 | 4 | — |
| `np` | queued | 248 | 241 | 45 | — |
| `rp` | queued | 76 | 68 | 5 | — |
| `ce` | queued | 131 | 128 | 1 | hvtiPlotR#134 |
| `cp` | queued | 5 | 4 | 1 | hvtiPlotR#135 |
| `dc-boxplot` | queued | — | 9 | 2 | — |
| `fp` | queued | 19 | 11 | 11 | hvtiPlotR#133 |
| `gp` | queued | 50 | 50 | 2 | hvtiPlotR#136 |

### descriptive (batches 3–4)

| template | status | breadth | jobs | R exemplars | blocked on |
|---|---|---|---|---|---|
| `dc-general` | shipped | — | 759 | 1 | — |
| `dc-gfup` | shipped | — | 389 | 0 | — |
| `dc-tables` | shipped | — | 551 | 1 | — |
| `dc-dead` | queued | — | 171 | 0 | — |
| `lg` | shipped | 367 | 362 | 0 | — |
| `rg` | queued | 45 | 45 | 0 | — |
| `dc-stddiff` | shipped | — | 120 | 0 | — |

### machine-learning (unscheduled)

| template | status | breadth | jobs | R exemplars | blocked on |
|---|---|---|---|---|---|
| `nb-boostmlr` | queued | — | — | — | — |
| `nb-boostmtree` | shipped, deprecated for `nb-boostmtree_fit` | 21 | 18 | 19 | — |
| `nb-boostmtree_explain` | shipped | — | — | — | — |
| `nb-boostmtree_fit` | shipped | 21 | 18 | 19 | — |
| `rfc-explain` | shipped | — | — | — | — |
| `rfc-fit` | shipped | 19 | 11 | 12 | — |
| `rfr-explain` | shipped | — | — | — | — |
| `rfr-fit` | shipped | — | — | 6 | — |
| `rfs-explain` | shipped | — | — | — | — |
| `rfs-fit` | shipped | 25 | 9 | 10 | — |
| `rhf-explain` | *in flight* | — | — | — | — |
| `rhf-fit` | *in flight* | — | — | — | — |
| `sid-clusters` | *in flight* | — | — | — | — |
| `sid-fit` | *in flight* | — | — | — | — |
| `sid-stability` | *in flight* | — | — | — | — |
| `vp-dependence` | *in flight* | — | — | — | — |
| `vp-explain` | *in flight* | — | — | — | — |
| `vp-fit` | *in flight* | — | — | — | — |
| `vp-individual` | *in flight* | — | — | — | — |
| `vt-boostmtree_fit` | queued | — | — | — | — |
| `vt-categorical_fit` | queued | — | — | — | — |
| `vt-eligibility` | *in flight* | — | — | — | — |
| `vt-hazard_fit` | queued | — | — | — | — |
| `vt-mixed_model_fit` | queued | — | — | — | — |
| `vt-regression_fit` | queued | — | — | — | — |
| `vt-survival_explain` | *in flight* | — | — | — | — |
| `vt-survival_fit` | *in flight* | — | — | — | — |

### models (batch 6)

| template | status | breadth | jobs | R exemplars | blocked on |
|---|---|---|---|---|---|
| `cm-cox` | *in flight* | 35 | 35 | 2 | — |
| `cm-match` | *in flight* | 35 | 35 | 2 | — |
| `gm` | queued | 77 | 73 | 0 | — |
| `lm-balancing_count` | shipped | — | 549 | 0 | — |
| `lm-binary` | shipped | — | 1172 | 1 | — |
| `lm-checkpred` | shipped | — | 863 | 0 | — |
| `lm-nominal` | shipped | — | 524 | 0 | — |
| `lm-ordinal` | shipped | — | 535 | 0 | — |
| `lm-propensity_binary` | shipped | — | 1134 | 1 | — |
| `lm-propensity_nominal` | shipped | — | 1049 | 0 | — |
| `lm-propensity_ordinal` | shipped | — | 819 | 0 | — |
| `ls` | queued | 34 | 32 | 0 | — |
| `mm` | shipped | 59 | 56 | 1 | — |
| `nm` | queued | 122 | 121 | 1 | — |
| `rm-balancing_continuous` | shipped | — | 9 | 0 | — |
| `rm-linear` | shipped | — | 160 | 0 | — |

### distributions (batch 7)

| template | status | breadth | jobs | R exemplars | blocked on |
|---|---|---|---|---|---|
| `ac` | shipped | 756 | 745 | 16 | — |
| `cd` | queued | 202 | 190 | 6 | — |
| `hz` | shipped | 581 | 574 | 5 | — |
| `nd` | queued | 244 | 244 | 3 | — |

### datasets (batch 8)

| template | status | breadth | jobs | R exemplars | blocked on |
|---|---|---|---|---|---|
| `bd` | *in flight* | 1134 | 1094 | 15 | — |
| `mi` | queued | — | 18 | — | hvtiRimputation |
| `si` | queued | — | 1 | — | — |
| `vars` | queued | 959 | 912 | 2 | hvtiRdatabuild |

### documents (batch 9)

| template | status | breadth | jobs | R exemplars | blocked on |
|---|---|---|---|---|---|
| `ar` | *in flight* | 706 | 394 | 89 | — |

## By workflow

A workflow spans all template rows in this package. A member is complete when its template is shipped, being revisited, or in flight.

### hazard-chain — 7/7

Members: `ac`, `hm`, `hp`, `hs-concordance`, `hs-score`, `hs-setup`, `hz`

**Complete.**

### propensity-matching — 13/14

Members: `bd`, `bl`, `cm-cox`, `cm-match`, `dc-stddiff`, `hp`, `lm-balancing_count`, `lm-propensity_binary`, `lm-propensity_nominal`, `lm-propensity_ordinal`, `lp-mirror`, `rm-balancing_continuous`, `rm-linear`, `rp`

Outstanding: `rp`.

<!-- END GENERATED -->

## What is not tracked here

The **study-level assembly** — a bookdown report combining the templates a
study ran, for handoff to researchers — has no taxonomy prefix yet and so has
no row. It is a `new-prefix` intake item blocked on an `hvti_taxonomy()` PR in
`hvtiRutilities`, and it is the only genuinely terminal unit in the roadmap.
`ar` is **not** that thing: it writes up one analysis, named
`ar.<method>.<endpoint>`.
