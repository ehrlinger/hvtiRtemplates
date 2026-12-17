# Rebuild inst/extdata/template-history.rds from this repository's git history.
# Run from the repository root in the version-bump commit, beside
# `python3 .github/scripts/news.py collect`:
#
#   Rscript dev/template-history/build.R
#
# Reads every first-parent commit from d3b741e (the first that stamps its jobs)
# to HEAD, with no path filter, so a bump that changes no template still maps
# its texts to the new version. A bump branch that merged main in also reads
# main's own first-parent commits up to the merge (from origin/main and a local
# main, whichever exist), so a text main served before
# the bump keeps that version (on release/1.7.6, 8 texts main had at 1.7.5 were
# labelled only 1.7.6). This is the only place git is used; the
# installed package reads the archive with readRDS(). See
# dev/specs/2026-10-22-upgrade-job-merge-design.md, decision 2.

# The archive records the session's native encoding, and its texts are stored unmarked, so a
# build under a non-UTF-8 locale (LANG unset, C or POSIX) writes an archive that Windows reads
# as "embedded nul in string". That shipped once, on the 1.7.4 bump branch. Refuse it here.
if (!isTRUE(l10n_info()[["UTF-8"]])) {
  stop("build.R needs a UTF-8 locale, e.g. LANG=C.UTF-8 Rscript dev/template-history/build.R", call. = FALSE)
}

source("R/templates.R")
source("R/template-history.R")

git <- function(...) {
  out <- system2("git", c(...), stdout = TRUE)
  if (!is.null(attr(out, "status"))) stop("git ", paste(c(...), collapse = " "), " failed")
  out
}
blob <- function(id) {
  f <- tempfile()
  on.exit(unlink(f))
  status <- system2("git", c("cat-file", "blob", id), stdout = f)
  if (status != 0L) stop("git cat-file blob ", id, " failed")
  readBin(f, "raw", file.size(f))
}

# main's commits up to where HEAD last merged it, from every main ref this clone has: origin/main and a local
# main can each be behind the other, and a stale one would miss the commits past it. With neither, as in a clone
# without main, only HEAD's first-parent path is read, as before.
refs <- c("origin/main", "main")
refs <- refs[vapply(refs, function(ref) {
  length(suppressWarnings(system2("git", c("rev-parse", "--verify", "-q", ref), stdout = TRUE))) > 0L
}, logical(1))]
if (!length(refs)) message("No origin/main or main here: reading HEAD's first-parent commits only.")
paths <- lapply(refs, function(ref) {
  git("rev-list", "--first-parent", paste0("d3b741e~1..", git("merge-base", "HEAD", ref)))
})
commits <- do.call(.history_walk, c(
  list(git("rev-list", "--reverse", "--topo-order", "d3b741e~1..HEAD"), git("rev-list", "--first-parent", "d3b741e~1..HEAD")),
  paths
))
cache <- list()
states <- lapply(commits, function(commit) {
  version <- sub("^Version:\\s*", "", grep("^Version:", git("show", paste0(commit, ":DESCRIPTION")), value = TRUE))
  # The templates, and the R files add_job() and add_vars() copy into a study for editing, which upgrade_job()
  # merges as it merges a job.
  tree <- git("ls-tree", "-r", commit, "inst/templates", "inst/runners", "inst/study")
  tree <- tree[grepl("\tinst/templates/.*[.]qmd$|\tinst/runners/[^/]+-runner[.]R$|\tinst/study/vars[.]R$", tree)]
  ids <- sub("^\\S+ blob (\\S+)\t.*$", "\\1", tree)
  paths <- sub("^[^\t]+\t", "", tree)
  files <- lapply(ids, function(id) {
    if (is.null(cache[[id]])) cache[[id]] <<- blob(id)
    cache[[id]]
  })
  names(files) <- paths
  list(version = version, date = git("show", "-s", "--format=%cI", commit), files = files)
})
history <- .history_from_states(states)
saveRDS(history, "inst/extdata/template-history.rds", compress = "xz")
cat(length(commits), "commits,", length(history$texts), "texts,", nrow(history$index), "index rows,",
    file.size("inst/extdata/template-history.rds"), "bytes\n")
