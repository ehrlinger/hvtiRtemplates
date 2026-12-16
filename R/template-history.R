# The texts of every template as it stood on `main` since add_job() began
# stamping its jobs (d3b741e, 2026-10-12), so upgrade_job() can find the text a
# job was copied from. dev/template-history/build.R reads git and calls
# .history_from_states(); nothing at run time touches git. See
# dev/specs/2026-10-22-upgrade-job-merge-design.md, decisions 2 and 3.

# `states` is one list(version, date, files) per commit build.R reads, its files
# the templates, runners and the study's vars.R: HEAD's
# first-parent commits and, on a bump branch that merged main, main's own
# first-parent commits up to the merge (.history_walk()). Each state's
# `files` is a named list of each template's raw bytes by its path. Every commit
# counts, not only those that touch a template: a bump commit that changes none
# still maps their texts to the new version, which a job scaffolded just after
# it stamps. Each text is stored once, by its SHA-256; the index keeps every
# (template, version, text) seen, with the first and last commit date.
.history_from_states <- function(states) {
  texts <- list()
  rows <- list()
  for (s in states) {
    for (path in names(s$files)) {
      raw <- s$files[[path]]
      sha <- digest::digest(raw, algo = "sha256", serialize = FALSE)
      if (is.null(texts[[sha]])) texts[[sha]] <- rawToChar(raw)
      rows[[length(rows) + 1L]] <- data.frame(template = .history_name(path), file = path,
                                              version = s$version, sha256 = sha, date = s$date)
    }
  }
  seen <- do.call(rbind, rows)
  key <- paste(seen$template, seen$version, seen$sha256)
  first <- !duplicated(key)
  index <- seen[first, c("template", "file", "version", "sha256")]
  # The dates are git's ISO 8601 with the committer's offset, -04:00 in summer and -05:00 in winter, so they are
  # compared as times: as strings, 2026-11-01T01:30:00-04:00 sorts after 2026-11-01T01:10:00-05:00, 40 minutes later.
  when <- .history_time(seen$date)
  if (anyNA(when)) stop("commit dates that are not ISO 8601: ", paste(unique(seen$date[is.na(when)]), collapse = ", "),
                        call. = FALSE)
  index$first <- seen$date[tapply(seq_along(key), key, function(i) i[which.min(when[i])])[key[first]]]
  index$last <- seen$date[tapply(seq_along(key), key, function(i) i[which.max(when[i])])[key[first]]]
  rownames(index) <- NULL
  list(texts = texts, index = index)
}

# The name the index keeps a text under: a template's display name, such as
# dc.general, or, for an R file add_job() or add_vars() copies into a study, a
# runner or vars.R, its file name, as that file's stamp names it.
.history_name <- function(path) {
  ifelse(grepl("[.]qmd$", path), .template_display_name(path), basename(path))
}

# Seconds since the epoch for git's ISO 8601 dates, such as 2026-11-01T01:30:00-04:00, offset included. A bare
# date, as the tests write, is read as midnight UTC.
.history_time <- function(x) {
  stamp <- sub("([+-][0-9]{2}):([0-9]{2})$", "\\1\\2", sub("Z$", "+0000", x))
  out <- as.numeric(as.POSIXct(stamp, format = "%Y-%m-%dT%H:%M:%S%z", tz = "UTC"))
  bare <- is.na(out)
  out[bare] <- as.numeric(as.POSIXct(x[bare], format = "%Y-%m-%d", tz = "UTC"))
  out
}

# The commits build.R reads, in `order` (git's topological order of every commit to HEAD): those on any of the
# first-parent paths given, HEAD's and main's up to where HEAD last merged it. main's own commits are not on HEAD's
# first-parent path once a bump branch merges main in, and without them a text main served at the old version is
# found only under the new one.
.history_walk <- function(order, ...) {
  order[order %in% unlist(list(...), use.names = FALSE)]
}

.history_state <- new.env(parent = emptyenv())

# The shipped archive, read once per session. A test names another file with
# the option `hvtiRtemplates.template_history`.
.template_history <- function() {
  path <- getOption("hvtiRtemplates.template_history",
                    system.file("extdata", "template-history.rds", package = "hvtiRtemplates"))
  if (!identical(.history_state$path, path)) {
    if (!nzchar(path) || !file.exists(path)) stop("the template archive is missing: ", path, call. = FALSE)
    .history_state$value <- readRDS(path)
    .history_state$path <- path
  }
  .history_state$value
}

.text_lines <- function(text) {
  lines <- strsplit(text, "\r?\n")[[1L]]
  if (!length(lines)) character() else lines
}

# The texts a job stamped `template version [sha256]` may have been copied
# from, each list(sha256, lines, first), oldest first. A hash names at most one
# text; without one, every text the index lists for that template at that
# version is a candidate. The installed template counts too: a job scaffolded
# from `main` after a template changed has that text's hash before the next
# bump rebuilds the archive. Empty when there is none.
.base_candidates <- function(template, version, sha256, history = .template_history(),
                             current = .current_template(template)) {
  ix <- history$index[history$index$template == template, , drop = FALSE]
  ix <- if (is.na(sha256)) ix[ix$version == version, , drop = FALSE] else ix[ix$sha256 == sha256, , drop = FALSE]
  ix <- ix[!duplicated(ix$sha256), , drop = FALSE]
  ix <- ix[order(.history_time(ix$first)), , drop = FALSE]
  out <- lapply(seq_len(nrow(ix)), function(i) {
    list(sha256 = ix$sha256[[i]], lines = .text_lines(history$texts[[ix$sha256[[i]]]]), first = ix$first[[i]])
  })
  wanted <- !is.null(current) &&
    if (is.na(sha256)) identical(current$version, version) else identical(current$sha256, sha256)
  if (wanted && !current$sha256 %in% ix$sha256) {
    # The newest text there is, so it goes last.
    out[[length(out) + 1L]] <- list(sha256 = current$sha256, lines = .text_lines(current$text), first = NA_character_)
  }
  out
}

# The installed text of a template, as list(sha256, text, version), or NULL
# for a template this install does not have.
.current_template <- function(template) {
  rows <- template_list()
  file <- rows$file[rows$name == template]
  if (length(file) != 1L || !file.exists(file)) return(NULL)
  raw <- readBin(file, "raw", file.size(file))
  list(sha256 = digest::digest(raw, algo = "sha256", serialize = FALSE), text = rawToChar(raw),
       version = as.character(utils::packageVersion("hvtiRtemplates")))
}
