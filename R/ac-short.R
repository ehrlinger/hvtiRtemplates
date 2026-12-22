# What the ac-short template calls. The analysis itself, survfit() and the figures, is written out in the job.

# Saves the overall life table to estimates/ac.rds, where hp reads it. The table comes from the rows
# read_job_data() returned, so it stops if `d` is no longer those rows, times and events: hp would then
# draw a different curve from the one this report shows. A set with a full ac job keeps that job's table,
# which may be weighted, and this says so. `full_job` is where that job would be.
.save_for_hp <- function(d, job_data, time, event, conf_level, path, full_job) {
  if (any(file.exists(full_job))) {
    message("ac.rds was not saved: this set has a full ac job, ", basename(full_job[file.exists(full_job)][[1L]]),
            ", which saves it for hp.")
    return(invisible(NULL))
  }
  read <- job_data$data
  read <- read[!is.na(read[[time]]) & !is.na(read[[event]]), , drop = FALSE]
  id <- attr(job_data$record, "selection")$id
  same <- nrow(d) == nrow(read) && setequal(as.character(d[[id]]), as.character(read[[id]]))
  if (same) {
    i <- match(as.character(d[[id]]), as.character(read[[id]]))
    same <- isTRUE(all.equal(d$time, as.numeric(read[[time]])[i])) &&
      isTRUE(all.equal(d$event, as.numeric(read[[event]])[i]))
  }
  if (!same) {
    stop("The patients, times or events in `d` were changed after the data were read, so hp would not match this ",
         "report. Exclude patients with `where` in read_job_data(), and correct times in the dataset build.",
         call. = FALSE)
  }
  km <- life_table(job_data$data, time, event, conf_level = conf_level)
  saveRDS(.attach_handoff_lineage(
    list(overall = km),
    data = list(job_data$provenance),
    analysis = list(time = list(variable = time), event = list(variable = event, event = 1L, censored = 0L)),
    cohort = hvtiRutilities::cohort_counts(job_data$data, time_col = time, event_col = event),
    selection = c(attr(job_data$record, "selection"), list(time = time, event = event))
  ), path)
  invisible(path)
}

# The warning box for numbers that could point to one patient: small groups, few patients at risk at
# `times`, an extreme follow-up time. It changes no number, and is silent when it finds nothing.
# `by` is the group shown, or several shown together; NULL is everyone.
.km_privacy_notice <- function(d, by = NULL, times = NULL, job_data) {
  selection <- attr(job_data$record, "selection")
  for (v in by) .refuse_display(v, .no_values(d, selection$id, selection$key), "by")
  d <- d[!is.na(d$time) & !is.na(d$event), , drop = FALSE]
  names(d)[names(d) == "time"] <- "follow-up time"
  group <- NULL
  if (length(by)) {
    group <- paste(by, collapse = " by ")
    d[[group]] <- if (length(by) == 1L) d[[by]] else interaction(d[by], drop = TRUE)
  }
  at_risk <- function(g, column) {
    if (is.null(times)) return(NULL)
    n <- unlist(lapply(if (is.null(g)) list(d) else split(d, d[[g]], drop = TRUE), function(x) {
      vapply(times, function(t) sum(x[["follow-up time"]] >= t), numeric(1L))
    }))
    .identifiability_counts(n, column, check = "at_risk")
  }
  .identifiability_notice(rbind(
    .identifiability_check(d, group, cells = group, extremes = "follow-up time", within = group),
    at_risk(NULL, "all patients"),
    if (!is.null(group)) at_risk(group, group)
  ))
}
