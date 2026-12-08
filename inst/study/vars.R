# The study's vars pieces: what SAS's vars.sas did, as small named functions.
#
# A job lists the names of the pieces it wants, in the order they run, in its VARS
# study choice, and read_job_data() runs them on the whole study dataset, after the identifiers are
# dropped and before the job's WHERE. A mean or a missingness rate a piece computes
# therefore sees every built row, as SAS's %vars did before a job subset its data.
#
# Each piece takes the data and returns it. Write columns only through the
# hvtiRdatabuild vars actions (transform_ln() and its siblings), which record what
# they did: a piece that adds or removes rows, adds a column no action names, or
# changes a value that is not missing is stopped, naming the piece. Corrections go in
# the study's overlay and patient removals in the build, never here.
#
# A downstream job reruns the pieces its upstream job ran and stops if what they
# did, or the values they wrote, changed. After an edit here, rerun the jobs that
# use the piece you edited.

# Transforms. Scale and offset are the study's constants, set here and never computed
# from the data: a constant taken from the cohort, such as its mean age, changes when
# the data change and moves every estimate with it. The defaults (scale = 1,
# offset = 0) are the SAS %ln macro's.
vars_transforms <- function(d) {
  d |>
    hvtiRdatabuild::transform_ln("age")  # EDIT: one call per column vars.sas log-transforms, with its scale = and offset =.
}

# Every piece, in order, for a job that wants them all: VARS names "vars_all". A job
# that needs less lists only the pieces it wants. Not named vars(), which would hide
# ggplot2's vars() in every job of the study.
vars_all <- function(d) {
  d |>
    vars_transforms()
}
