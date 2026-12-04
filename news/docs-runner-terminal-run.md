* Every runner (`bh`, `bl`, `br`, `bc` and `hm`) now says, in its header, to start it from a terminal on the
  server with `nohup` and `Rscript` from the study root, not with `source()` in an RStudio console. A runner
  takes hours, and a sourced run ends with the RStudio or Posit Workbench session at a time limit or a dropped
  connection, and that run saves nothing. The templates README ("Run a runner from a terminal on the server")
  gives the command and why each part of it matters, and the hazard pipeline article points to it for `hm`.
