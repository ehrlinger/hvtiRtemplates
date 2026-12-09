# hp draws ac's life table over hz's fit, so the two must describe the same
# patients with the same TIME and EVENT. Usually they read the same data. In the
# hazard chain they need not: ac describes the study's built data, and hz fits
# the mean-imputed data an mi job made from it, which keeps every row and never
# fills the outcome. So the rows, time and event hz fitted are ac's own, and
# hp checks that they are rather than trusting it.

# The identity of each dataset a hand-off records reading. Stops on a record
# that lacks one of the fields.
.hp_source_identity <- function(records) {
  required <- c("dataset", "path", "bytes", "sha256")
  lapply(records, function(record) {
    if (!is.list(record) || !all(required %in% names(record))) {
      stop("The ac and hz handoffs have incomplete source data lineage. Rebuild both upstream jobs.", call. = FALSE)
    }
    record[required]
  })
}

# How ac's data relates to hz's: "same" when both read the same data, "derived"
# when hz read a dataset registered as made from the datasets ac read (ac's
# dataset and its JOIN), as an mi job registers imputed_mean. Stops otherwise.
# `cfg` is the study configuration; `ac` and `hz` are the hand-offs' lineages.
# A "derived" pair must still pass .hp_check_same_rows() once hz's rows are read.
.hp_ac_hz_data <- function(cfg, ac, hz) {
  if (identical(.hp_source_identity(ac$data), .hp_source_identity(hz$data))) return("same")
  ac_sel <- ac$selection
  hz_sel <- hz$selection
  if (is.null(ac_sel) || is.null(hz_sel)) {
    stop("The ac and hz handoffs have incompatible source data lineage. Rebuild both from the same source data.",
         call. = FALSE)
  }
  canonical <- function(x) unique(sub("^built$", "study", as.character(x)))
  read <- canonical(c(ac_sel$dataset, ac_sel$join))
  hz_dataset <- canonical(hz_sel$dataset)
  made <- if (identical(hz_dataset, "study")) NULL else canonical(unlist(cfg$additional_datasets[[hz_dataset]]$parents))
  if (!length(made) || !setequal(made, read)) {
    shown <- function(x) paste0("`", sub("^study$", "built", sort(x)), "`", collapse = ", ")
    stop("The ac and hz handoffs have incompatible source data lineage: ac read ", shown(read), ", and hz read `",
         sub("^study$", "built", hz_dataset), "`",
         if (length(made)) paste0(", which was made from ", shown(made)) else ", which records no dataset it was made from",
         ". Name the same DATASET in both, or let ac read the data hz's dataset was made from, and rerun both.",
         call. = FALSE)
  }
  "derived"
}

# A selection as hp compares ac's with hz's: whole when both read the same data,
# and without the dataset when hz's was made from ac's.
.hp_selection <- function(selection, relation) {
  if (identical(relation, "derived")) selection[setdiff(names(selection), "dataset")] else selection
}

# In the derived case each job's data are read again, from the data registered
# now. They must be the data the job's hand-off records it read, or a dataset
# re-registered since with the same patients and counts but other values would
# pass the row check while the saved life table or fit still describes the old
# ones. `job_data` is the read; `recorded` the hand-off's data records; `job`
# names the job. Compared on dataset, size and SHA-256, not path, so a study
# moved to another folder still compares.
.hp_check_read_current <- function(job_data, recorded, job) {
  fields <- c("dataset", "bytes", "sha256")
  identity <- function(records) {
    lapply(.hp_source_identity(records), function(r) lapply(r[fields], as.character))
  }
  now <- c(list(job_data$provenance), if (!is.null(job_data$provenance_join)) list(job_data$provenance_join))
  if (!identical(identity(now), identity(recorded))) {
    stop("The data the ", job, " job read have changed since it ran: the registered data are now another version. ",
         "Rerun the ", job, " job, then this one.", call. = FALSE)
  }
  invisible(TRUE)
}

# hz's rows and ac's must hold the same patients with the same TIME and EVENT.
# `ac` and `hz` are the rows each job read; `id`, `time` and `event` name the
# columns. No message names a patient.
.hp_check_same_rows <- function(ac, hz, id, time, event) {
  cols <- c(id, time, event)
  sorted <- function(d) {
    d <- as.data.frame(d)[cols]
    d <- d[do.call(order, unname(as.list(d))), , drop = FALSE]
    lapply(d, function(x) if (is.factor(x)) as.character(x) else as.vector(x))
  }
  if (!all(cols %in% names(ac)) || !all(cols %in% names(hz)) || nrow(ac) != nrow(hz) ||
        !isTRUE(all.equal(sorted(ac), sorted(hz), check.attributes = FALSE))) {
    stop("ac read its data and hz read the data made from it, and the two do not hold the same patients with the ",
         "same ", time, " and ", event, ". Rebuild hz's dataset from the data ac read, with its mi job, then rerun hz ",
         "and this job.", call. = FALSE)
  }
  invisible(TRUE)
}
