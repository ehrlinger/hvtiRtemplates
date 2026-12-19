* The `bd` end-to-end test no longer reads digits inside a commit hash as a leaked MRN. A report names each package
  installed from GitHub by its commit, and v1.7.8's holds `59123`, so hvtiR's family integration check failed against
  the release. The test now looks for the MRN only where a number starts.
