# A fast check of the gallery's study choices: scaffold every gallery job into a
# synthetic study and apply its choices, as gallery.R does, but render nothing.
#
#   Rscript dev/gallery/check-choices.R
#
# Each choice is a pattern that must match exactly one line of the job it is
# typed into (set_choices() in dev/demo/demo-study.R). A template change that
# rewrites such a line, as #795 did to hz's theta0 and d8bceaea did to
# lm-propensity_binary's SCORE_MODEL, used to surface only 37 minutes into a
# release-day gallery build. This finds it in seconds, on the pull request that
# makes the change.
#
# Renders and runner runs are replaced by no-ops. A family's prepare() or
# finish() that then stops for want of a rendered report or a runner's output
# is noted and passed over, because that is the render's job to test, not this
# one's; any choice it applied before stopping has been checked. A pattern that
# matches no line or more than one stops the check, wherever it is applied.
# Exits 1 when any job's choices do not apply.

.gallery_dir <- local({
  here <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE))
  if (length(here)) dirname(here) else "dev/gallery"
})
source(file.path(.gallery_dir, "gallery.R"))

# The failure set_choices() raises when a pattern does not match exactly one line.
choice_drift <- function(e) grepl("expected one line matching", conditionMessage(e), fixed = TRUE)

# Nothing is rendered and no runner is run. The families look both up when
# their hooks run, so these definitions replace gallery.R's and the families'.
gallery_render <- function(job, ...) invisible(NULL)
bootstrap_run <- function(runner, env = character()) invisible(character())

stopped <- list()
# A hook that stops for any reason but a choice that does not apply is noted,
# not failed: without the reports and runner output it reads, it cannot finish.
tolerant <- function(hook, name, which) {
  if (is.null(hook)) return(NULL)
  function(root, job) {
    tryCatch(hook(root, job), error = function(e) {
      if (choice_drift(e)) stop(e)
      stopped[[paste(name, which)]] <<- conditionMessage(e)
    })
  }
}

root <- gallery_study(file.path(tempfile("gallery-choices-"), "study"))
jobs <- gallery_jobs()
missing <- gallery_missing(jobs)
done <- list()
failed <- character()
for (name in names(jobs)) {
  spec <- jobs[[name]]
  spec$prepare <- tolerant(spec$prepare, name, "prepare()")
  spec$finish <- tolerant(spec$finish, name, "finish()")
  res <- tryCatch(gallery_job(root, name, spec, done, jobs), error = function(e) e)
  if (inherits(res, "error")) {
    failed[[name]] <- conditionMessage(res)
  } else {
    done[[name]] <- res
  }
}

cat(sprintf("Gallery choices: %d of %d jobs scaffolded with their choices applied.\n",
            length(jobs) - length(failed), length(jobs)))
if (length(stopped)) {
  cat("\nHooks that stopped without a render (noted, not failed):\n")
  cat(sprintf("  %s: %s\n", names(stopped), vapply(stopped, function(m) strsplit(m, "\n")[[1L]][[1L]], "")), sep = "")
}
if (length(missing)) {
  cat("\nNo gallery job for shipped or in-flight template(s):", paste(missing, collapse = ", "), "\n")
}
if (length(failed)) {
  cat("\nJobs whose choices do not apply:\n")
  cat(sprintf("  %s: %s\n", names(failed), failed), sep = "")
}
if (length(failed) || length(missing)) quit(status = 1L)
