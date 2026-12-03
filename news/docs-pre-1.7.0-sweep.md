* The documentation is checked against the code before the 1.7.0 release. The README lists every template
  `migrate_job()` can prefill, which had stopped at the four `dc` jobs while the `ac`, `bd`, `bh`, `bl`, `br`,
  `hm`, `hp`, `hs-setup`, `hz`, `lg` and `lm` converters shipped, and says that any other template still migrates as
  its scaffold. It names `cm` among the qualified prefixes and links the three pipeline articles and the
  `vars.sas` article. `inst/templates/README.md` marks `bd`, `cm-match` and `cm-cox` as in flight, as the catalog
  does, describes `cm-match` as a 1:1 or 1:k match, and lists `cm-cox`'s figures. `lp-mirror` no longer calls its
  hvtiRpropensity and hvtiPlotR minimums the package's floors, which are higher, and `template_catalog()`'s
  help cites `nb-boostmtree_fit` as its `deprecated_by` example.
* The articles name `nb-boostmtree_fit` for the long fit rather than the deprecated `nb-boostmtree`, no longer
  describe `vt-fit` in the fit and explain pipeline, and record `cm-match` as the match job in the `vars.sas`
  design. "From SAS descriptive jobs to R" places trends jobs in `descriptive/`, shows the report's "The data this
  job read" table, and says a `dc-tables` job stops only on an analysis set the study has not written. The
  legacy-migration page names the adoption tutorial by its title and sends a new study to its own.
