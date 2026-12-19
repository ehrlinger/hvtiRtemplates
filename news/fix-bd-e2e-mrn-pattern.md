* The `bd` end-to-end test no longer reads digits inside a hash as a leaked MRN. The report names the
  hvtiRtemplates commit it was made with, and v1.7.8's holds `59123`, so hvtiR's family integration check failed
  against the release. The test now removes the report's commit and file hashes before it looks for an MRN, and
  also catches one written with a capital `E`.
