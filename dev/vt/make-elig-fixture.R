# Pins the eligibility vt-fit gave before eligibility moved to vt-eligibility (2026-12-02),
# so a test can hold the new job to the same flags. Run once, from the package root, on the
# template as it stood on main at c20b0eb:
#   Rscript dev/vt/make-elig-fixture.R
# Synthetic data only (helper-vt.R's vt_data()). The fixture study's key is thrown away with it,
# so the IDs are mapped back to vt_data()'s synthetic ccfid (1 to 300) before saving.
suppressMessages(devtools::load_all(quiet = TRUE))
env <- new.env(parent = globalenv())
testthat::source_test_helpers("tests/testthat", env = env)
local({
  rule_b <- utils::modifyList(vt_choices, list(ELIGIBILITY = c("gower", "isolation"), GOWER_REFERENCE = 0.99,
                                               ISOLATION_CUTOFF = 0.975))
  fit <- vt_fit_first(choices = rule_b, labels = c("setup", "edit-study-choices", "tbl-data", "predictors",
                                                   "ood", "eligibility"))
  raw <- vt_data()$ccfid
  digest <- vt_digest(fit, raw)
  key <- function(x) raw[match(x, digest)]
  dec <- fit$.elig
  dec$ID <- key(dec$ID)
  rows <- fit$.elig_rows[c("ID", "method", "arm", "distance", "reference", "in_distribution")]
  rows$ID <- key(rows$ID)
  saveRDS(list(decision = dec[order(dec$ID), ], rows = rows[order(rows$method, rows$arm, rows$ID), ],
               choices = rule_b[c("ELIGIBILITY", "GOWER_REFERENCE", "ISOLATION_CUTOFF", "PREDICTORS", "NTREE", "SEED")]),
          "tests/testthat/fixtures/vt-elig-before-split.rds", version = 2)
}, envir = env)
