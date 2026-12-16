#' List the supported R job templates
#'
#' These templates are supported: they render, they are tested, and they are
#' the intended starting point for a new analysis job.
#'
#' A template is named `<prefix>.qmd`, or
#' `<prefix>-<qualifier>.qmd` where one prefix carries several job
#' types, and lives in a numbered directory named for the taxonomy folder it
#' scaffolds into, so `folder` is read from the tree rather than looked
#' up. A qualified template is shown, and selected, as `<prefix>.<qualifier>`,
#' e.g. `dc.trends`, the spelling a job's name uses; the file keeps its
#' dash, and `"dc-trends"` is still accepted as input. The directory's
#' leading digits order the folders and are stripped from
#' `folder`. The placement test requires the job catalog and skips when
#' it is absent. Its internal lookup helper uses the catalog's
#' `(prefix, qualifier)` row, falling back to
#' [hvti_taxonomy()] when the catalog or matching row is absent.
#' A separate test checks that every template directory names a taxonomy
#' folder, including when the catalog is absent.
#'
#' @return A data frame, of class `hvti_template_list`, with columns
#'   `name`, `prefix`,
#'   `qualifier`, `folder`, `title`, `description`,
#'   `call` and `file`. `title` and `description` say
#'   what the template is for, from the template catalog
#'   ([template_catalog()]), and are `NA` for a template it
#'   does not list.
#'   `call` is the [add_job()] call that scaffolds the
#'   template, with only the arguments it requires and runnable as printed,
#'   e.g. `add_job("dc.gfup", subject = "cohort", type = "eda")`. The
#'   `subject` and `type` shown are the template's own defaults;
#'   change them to name the job. `folder` is the
#'   taxonomy name with the directory's ordering digits stripped, so
#'   `20_distributions` reports as `distributions`.
#'   `qualifier` is `NA` for a prefix carrying a single template.
#'   Printed whole, it shows only `name`, `folder` and
#'   `title`, the title cut to fit the console's width, since the other
#'   columns would wrap every row. In a console too narrow for the three,
#'   `folder` is left out, then `title`. The other columns are still
#'   in the data, and a selection of columns prints as selected.
#' @export
#' @examples
#' tl <- template_list()
#' # Printed whole: name, folder and title.
#' tl
#'
#' # Every template, where its job is written, and the call that scaffolds it.
#' tl[, c("name", "folder", "call")]
#'
#' # Find a template by its qualifier, then copy its call: the follow-up jobs.
#' subset(tl, qualifier == "gfup", c(name, folder, call))
template_list <- function() {
  .cached_template_list(system.file("templates", package = "hvtiRtemplates"),
                        system.file("extdata", "templates.json", package = "hvtiRtemplates"))
}

# Building the list reads every template and the catalog, and migrate_job(), add_job() and template_path() each
# build it, three times in one migrate_job(). The list is kept while no template or catalog file has been added,
# removed or changed, which the key's paths and content hashes show: a hash, not a size and modification time, so
# an edit that keeps both, as a copy with `cp -p` can, is seen too.
.cached_template_list <- function(dir, catalog) {
  files <- if (nzchar(dir)) {
    list.files(dir, pattern = "[.]qmd$", full.names = TRUE, recursive = TRUE)
  } else {
    character(0)
  }
  watched <- c(files, catalog[nzchar(catalog)])
  key <- paste(watched, unname(tools::md5sum(watched)), collapse = "\n")
  if (identical(.template_list_cache$key, key)) return(.template_list_cache$list)
  tl <- .build_template_list(files)
  .template_list_cache$key <- key
  .template_list_cache$list <- tl
  tl
}

.template_list_cache <- new.env(parent = emptyenv())

.build_template_list <- function(files) {
  fields <- do.call(rbind, lapply(basename(files), .template_fields))
  if (is.null(fields)) {
    fields <- data.frame(prefix = character(0), qualifier = character(0),
                         stringsAsFactors = FALSE)
  }

  tl <- data.frame(
    name      = .template_display_name(files),
    prefix    = fields$prefix,
    qualifier = fields$qualifier,
    folder    = .folder_name(basename(dirname(files))),
    title     = .template_catalog_field(fields$prefix, fields$qualifier, "name"),
    description = .template_catalog_field(fields$prefix, fields$qualifier, "description"),
    call      = vapply(files, .template_call, character(1), USE.NAMES = FALSE),
    file      = files,
    stringsAsFactors = FALSE
  )
  class(tl) <- c("hvti_template_list", class(tl))
  tl
}

#' @rdname template_list
#' @param x A data frame returned by `template_list()`.
#' @param ... Passed to the data frame print method.
#' @export
print.hvti_template_list <- function(x, ...) {
  # The full listing prints what a reader scans to choose a template: its name,
  # its folder and what it is for. The title is cut to the console's width, since
  # widening the window does not rewrap a printed data frame (2026-11-11 training).
  # The other columns stay in the data. Any other selection of columns, such as
  # tl[, c("name", "call")], is one the caller asked for, and prints as is.
  if (!identical(names(x), .template_list_columns)) return(NextMethod())
  # Drop the class rather than rebuilding from a list, which would lose the
  # row names a row subset carries and renumber it 1..k.
  shown <- x
  class(shown) <- "data.frame"
  shown <- shown[.template_list_shown]
  shown$title[is.na(shown$title)] <- ""
  width <- getOption("width")
  footer <- strwrap(paste(nrow(x), "templates. Read any column with $, such as $description or $call."),
                    width = width - 2L, prefix = "# ")
  if (!nrow(shown)) {
    cat(footer, sep = "\n")
    return(invisible(x))
  }
  # A data frame wider than the console prints in blocks, one under the other, so
  # the columns are fitted to it: folder goes first when the title would have
  # fewer than 15 characters, then the title. Each column is padded to its widest
  # entry, a space before it, after the row names.
  wide <- function(v, heading) max(nchar(c(v, heading)))
  for (cols in list(c("name", "folder", "title"), c("name", "title"), "name")) {
    fixed <- setdiff(cols, "title")
    used <- max(nchar(rownames(shown))) + sum(vapply(fixed, function(k) wide(shown[[k]], k), numeric(1L))) +
      length(cols)
    room <- width - used - 1L
    if (!"title" %in% cols || room >= 15L) break
  }
  shown <- shown[cols]
  if ("title" %in% cols) {
    long <- nchar(shown$title) > room
    shown$title[long] <- paste0(substr(shown$title[long], 1L, room - 3L), "...")
  }
  # Left-aligned unless the caller says otherwise.
  args <- list(...)
  if (is.null(args$right)) args$right <- FALSE
  do.call(print, c(list(shown), args))
  cat(footer, sep = "\n")
  invisible(x)
}

.template_list_columns <- c("name", "prefix", "qualifier", "folder", "title", "description", "call", "file")
.template_list_shown <- c("name", "folder", "title")

# One catalog field for each (prefix, qualifier), NA where the catalog is absent
# or has no row for the template.
.template_catalog_field <- function(prefix, qualifier, field) {
  path <- system.file("extdata", "templates.json", package = "hvtiRtemplates")
  if (!length(prefix) || !nzchar(path)) return(rep(NA_character_, length(prefix)))
  rows <- .read_template_catalog(path)
  key <- function(p, q) paste(p, ifelse(is.na(q), "", q))
  have <- vapply(rows, function(r) key(r$prefix, if (is.null(r$qualifier)) NA else r$qualifier), character(1))
  value <- vapply(rows, function(r) if (is.null(r[[field]])) NA_character_ else as.character(r[[field]]), character(1))
  unname(value[match(key(prefix, qualifier), have)])
}

# The add_job() call that scaffolds `file`, runnable as printed. The full name
# selects the template on its own, qualified or not, so subject and type are
# the only other arguments add_job() requires. Their values are the template's
# own SUBJECT and TYPE lines, the ones add_job() rewrites, so the example is
# one that fits the template, and naming the arguments shows they are the
# caller's to change. NA where a template lacks exactly one of either line,
# which add_job() refuses to scaffold anyway, and where the line's value is not
# one string add_job() would accept as a field, so the call is never one that
# fails to parse or that add_job() refuses. The line is parsed, not matched, so
# 'single' and "double" quotes and a trailing comment all read the same.
# Raised by Codex on #239.
.template_call <- function(file) {
  txt <- readLines(file, warn = FALSE)
  value <- function(marker) {
    line <- grep(paste0("^", marker, "\\s+<- "), txt, value = TRUE)
    if (length(line) != 1L) return(NA_character_)
    expr <- tryCatch(parse(text = line, keep.source = FALSE), error = function(e) NULL)
    if (length(expr) != 1L) return(NA_character_)
    rhs <- expr[[1L]][[3L]]
    ok <- is.character(rhs) && length(rhs) == 1L && !is.na(rhs) && grepl("^[A-Za-z0-9_]+$", rhs)
    if (ok) rhs else NA_character_
  }
  subject <- value("SUBJECT")
  type <- value("TYPE")
  if (is.na(subject) || is.na(type)) return(NA_character_)
  sprintf('add_job("%s", subject = "%s", type = "%s")', .template_display_name(file), subject, type)
}

# A template's name as shown and accepted: its file stem with the qualifier
# joined by ".", so "dc-trends.qmd" shows as "dc.trends", the spelling a job's
# name uses. A template file is <prefix>[-<qualifier>].qmd and neither part
# contains "-", so the first dash is the only one.
.template_display_name <- function(file) {
  sub("-", ".", sub("[.]qmd$", "", basename(file)), fixed = TRUE)
}

#' Path to a supported template
#'
#' @param prefix Analysis prefix, e.g. `"ac"`, or a template's full name,
#'   e.g. `"dc.trends"` (or `"dc-trends"`), which carries its
#'   qualifier and leaves `qualifier` `NULL`. See
#'   [template_list()].
#' @param qualifier Job type within the prefix, e.g. `"trends"` for
#'   `dc`. Required only where a prefix carries more than one template;
#'   omitting it there is an error naming the choices, never a silent pick.
#' @return The full path, as `character(1)`. A template the catalog
#'   marks deprecated still resolves, with a warning naming its replacement.
#'   A template's name before a rename, such as `dp.trends`, now
#'   `dc.trends`, is an error naming the new name.
#' @export
#' @examples
#' template_path("ac")
#'
#' # A qualified template, by its full name or as prefix plus qualifier.
#' template_path("dc.gfup")
#' template_path("dc", qualifier = "gfup")
#'
#' # A prefix carrying several templates is never resolved by guessing: this
#' # is an error that lists the choices.
#' try(template_path("dc"))
template_path <- function(prefix, qualifier = NULL) {
  row <- .select_template(template_list(), prefix, qualifier)
  .warn_if_deprecated(row, "template_path")
  row$file[[1L]]
}

# The catalog's `renamed` list: one row per template name retired by a rename,
# with the name it became (`to`), the folder its jobs were written to under the
# old name (`from_folder`) and the sentence the warning ends with. Renaming a
# template, like deprecating one, is a catalog edit, so no template name is
# written into the code. Names are the file spelling, "dp-trends". Empty when
# the catalog is absent or lists none.
.template_renames <- function() {
  path <- system.file("extdata", "templates.json", package = "hvtiRtemplates")
  none <- data.frame(from = character(0), to = character(0), from_folder = character(0),
                     note = character(0), stringsAsFactors = FALSE)
  if (!nzchar(path)) return(none)
  rows <- jsonlite::fromJSON(path, simplifyVector = FALSE)$renamed
  if (!length(rows)) return(none)
  field <- function(f) vapply(rows, function(r) as.character(r[[f]]), character(1))
  data.frame(from = field("from"), to = field("to"), from_folder = field("from_folder"),
             note = field("note"), stringsAsFactors = FALSE)
}

# The rename retiring (prefix, qualifier), as a one-row data frame, or NULL.
# A name still on disk is never treated as an alias, so a template list that
# carries the old name, as a test's own list may, selects it as it stands.
.template_rename <- function(tl, prefix, qualifier) {
  if (is.null(qualifier)) return(NULL)
  if (any(!is.na(tl$prefix) & tl$prefix == prefix & !is.na(tl$qualifier) & tl$qualifier == qualifier)) {
    return(NULL)
  }
  renames <- .template_renames()
  hit <- renames[renames$from == paste0(prefix, "-", qualifier), , drop = FALSE]
  if (nrow(hit) == 1L) hit else NULL
}

# The catalog's `removed` list: one row per template taken out of the package,
# with the version that removed it, the folder its jobs were written to and the
# note its error ends with, which names what replaced it. Names are the file
# spelling, "dp-gfup". Empty when the catalog is absent or lists none.
.template_removals <- function(path = system.file("extdata", "templates.json", package = "hvtiRtemplates")) {
  fields <- c("name", "version", "folder", "note")
  none <- as.data.frame(stats::setNames(rep(list(character(0)), length(fields)), fields), stringsAsFactors = FALSE)
  if (!nzchar(path)) return(none)
  rows <- jsonlite::fromJSON(path, simplifyVector = FALSE)$removed
  if (!length(rows)) return(none)
  # Every template lookup reads this list, so an entry missing a field would
  # break them all with an error that names nothing; name the entry instead.
  for (i in seq_along(rows)) {
    bad <- fields[!vapply(fields, function(f) {
      v <- rows[[i]][[f]]
      is.character(v) && length(v) == 1L && !is.na(v) && nzchar(v)
    }, logical(1))]
    if (length(bad)) {
      stop("template catalog: removed entry ", i, " (name '", paste(rows[[i]]$name, collapse = ", "),
           "') needs one non-empty string for ", paste0("'", bad, "'", collapse = ", "), ".", call. = FALSE)
    }
  }
  field <- function(f) vapply(rows, function(r) r[[f]], character(1))
  as.data.frame(stats::setNames(lapply(fields, field), fields), stringsAsFactors = FALSE)
}

# The paths a job of a removed template was written to, in the period and dash
# spellings, that exist. `removed` is .template_removal()'s row. open_job()
# opens such a job as it stands rather than refuse it, since the note says it
# still renders.
.job_paths_removed <- function(removed, subject, type, root) {
  old <- .split_template_name(removed$name[[1L]])
  qualifier <- if (is.null(old$qualifier)) NA_character_ else old$qualifier
  row <- data.frame(prefix = old$prefix, qualifier = qualifier, folder = removed$folder[[1L]],
                    stringsAsFactors = FALSE)
  paths <- c(.job_path(row, subject, type, root), .job_path_legacy(row, subject, type, root))
  paths[file.exists(paths)]
}

# The removal of (prefix, qualifier), as a one-row data frame, or NULL. As for a
# rename, a name still on disk is never treated as removed.
.template_removal <- function(tl, prefix, qualifier) {
  name <- paste0(prefix, if (!is.null(qualifier) && !is.na(qualifier)) paste0("-", qualifier))
  on_disk <- !is.na(tl$prefix) & tl$prefix == prefix &
    if (is.null(qualifier) || is.na(qualifier)) is.na(tl$qualifier) else !is.na(tl$qualifier) & tl$qualifier == qualifier
  if (any(on_disk)) return(NULL)
  removals <- .template_removals()
  hit <- removals[removals$name == name, , drop = FALSE]
  if (nrow(hit) == 1L) hit else NULL
}

# A job's own file name keeps the template's name from before a rename, as a
# legacy SAS source does, and that name is the job's, not the caller's: it maps
# to the renamed template without a word, so an old job still upgrades and
# imports. `fields` is .job_template_fields()'s list; only prefix and qualifier
# change.
.job_fields_renamed <- function(fields, tl = template_list()) {
  renamed <- .template_rename(tl, fields$prefix, fields$qualifier)
  if (is.null(renamed)) return(fields)
  new <- .split_template_name(renamed$to)
  fields$prefix <- new$prefix
  fields$qualifier <- new$qualifier
  fields
}

# The paths a job of the selected row was written to under each name the
# template had before a rename: the period and dash spellings, in the folder
# the old name scaffolded into. add_job() refuses to write a second copy beside
# one, and open_job() opens it, as both do for the dash spelling.
.job_paths_renamed <- function(row, subject, type, root) {
  renames <- .template_renames()
  name <- paste0(row$prefix[[1L]], if (!is.na(row$qualifier[[1L]])) paste0("-", row$qualifier[[1L]]))
  renames <- renames[renames$to == name, , drop = FALSE]
  # character(0), not NULL, when nothing was renamed to this template: file.exists(NULL) is an error.
  as.character(unlist(lapply(seq_len(nrow(renames)), function(i) {
    old <- .split_template_name(renames$from[[i]])
    old_row <- data.frame(prefix = old$prefix, qualifier = old$qualifier, folder = renames$from_folder[[i]],
                          stringsAsFactors = FALSE)
    c(.job_path(old_row, subject, type, root), .job_path_legacy(old_row, subject, type, root))
  }), use.names = FALSE))
}

# The catalog row marking (prefix, qualifier) deprecated, or NULL. The marker
# is the catalog's `deprecated_by` field, so deprecating a template is a
# catalog edit and no template name is written into the code.
.template_deprecation <- function(prefix, qualifier = NULL) {
  catalog <- template_catalog()
  same <- if (is.null(qualifier) || is.na(qualifier)) {
    is.na(catalog$qualifier)
  } else {
    !is.na(catalog$qualifier) & catalog$qualifier == qualifier
  }
  hit <- catalog[!is.na(catalog$prefix) & catalog$prefix == prefix & same &
                   !is.na(catalog$deprecated_by), , drop = FALSE]
  if (nrow(hit) != 1L) return(NULL)
  list(name = if (is.na(hit$qualifier)) hit$prefix else paste0(hit$prefix, ".", hit$qualifier),
       deprecated_by = sub("-", ".", hit$deprecated_by, fixed = TRUE), note = hit$deprecation_note)
}

# Warn once when a selected template row is deprecated, naming the caller.
.warn_if_deprecated <- function(row, fn) {
  deprecated <- .template_deprecation(row$prefix[[1L]], row$qualifier[[1L]])
  if (is.null(deprecated)) return(invisible(NULL))
  .warn_deprecated(paste0(fn, "(): ", deprecated$name, " is deprecated in favor of ",
                          deprecated$deprecated_by, ". ", deprecated$note))
}

# The warning carries its own class, so a caller that has already warned, as
# open_job() has before it calls add_job(), can muffle the repeat.
.warn_deprecated <- function(message) {
  warning(structure(class = c("hvtiRtemplates_deprecated", "warning", "condition"),
                    list(message = message, call = NULL)))
}

# Resolve (prefix, qualifier) to exactly one template row, or stop.
#
# The rule is that ambiguity is an ERROR, not a default. A prefix carrying four
# templates and a caller naming none is a question the caller has not answered,
# and answering it for them by taking the first row is how `dp` came to look
# like one job type in the first place: `match()` returns the first hit and says
# nothing about the rest. See
# dev/specs/2026-09-02-dp-dc-decomposition-design.md section 8.
#
# `qualifier = NULL` is still accepted where the prefix has exactly one
# template, so existing unqualified calls keep their meaning.
#
# A template's name before a rename is refused, naming the new one. The old
# name selected the new template, with a warning, for the releases after the
# rename; the catalog's `renamed` list stays, so a job already written under
# the old name is still found (.job_paths_renamed()) and a legacy SAS source
# that carries it still migrates (.infer_template()).
#
# A removed template's name is refused with the catalog's note, which says what
# replaced it. The `removed` list is kept apart from `renamed` on purpose: a
# rename maps an old job to the new template, and a removed template's jobs
# must never be rewritten from a replacement that holds only part of them.
.select_template <- function(tl, prefix, qualifier = NULL) {
  .check_scalar_string("prefix", prefix)
  parts <- .split_template_name(prefix, qualifier)
  renamed <- .template_rename(tl, parts$prefix, parts$qualifier)
  if (!is.null(renamed)) {
    stop(sub("-", ".", renamed$from, fixed = TRUE), " was renamed ", sub("-", ".", renamed$to, fixed = TRUE),
         ". ", renamed$note, call. = FALSE)
  }
  removed <- .template_removal(tl, parts$prefix, parts$qualifier)
  if (!is.null(removed)) {
    # Classed, and carrying the entry, so open_job() can open a job already
    # written from it without parsing the message or the name again.
    stop(errorCondition(paste0(sub("-", ".", removed$name, fixed = TRUE), " was removed in ", removed$version, "; ",
                               removed$note),
                        class = "hvtiRtemplates_template_removed", removed = removed))
  }
  .select_template_row(tl, parts$prefix, parts$qualifier)
}

.select_template_row <- function(tl, prefix, qualifier = NULL) {
  # Validate before comparing. `hit$qualifier == NA_character_` is NA, not
  # FALSE, so an NA qualifier produces NA-indexed rows and an error that names
  # nothing useful; a length-2 qualifier recycles silently. `add_job()` screens
  # its argument, `template_path()` did not, and this is the shared path.
  # Raised by Copilot on #76.
  # `prefix` gets the same treatment as `qualifier`. Validating one argument
  # and not its sibling is how a length-2 prefix reaches `tl$prefix == prefix`,
  # recycles, and selects rows nobody asked for. The old `match()` path errored
  # cleanly there, so leaving it unchecked would be a regression as well as a
  # gap. Raised by Copilot on #76.
  .check_scalar_string("prefix", prefix)
  parts <- .split_template_name(prefix, qualifier)
  prefix <- parts$prefix
  qualifier <- parts$qualifier
  hit <- tl[!is.na(tl$prefix) & tl$prefix == prefix, , drop = FALSE]
  if (!nrow(hit)) {
    # A template removed from one prefix often has a namesake under another:
    # dp.gfup went, and dc.gfup draws the same figure. Naming it is the answer
    # the caller came for.
    same <- tl[!is.null(qualifier) & !is.na(tl$qualifier) & tl$qualifier %in% qualifier, , drop = FALSE]
    stop("unknown template: ", prefix,
         if (!is.null(qualifier)) paste0(".", qualifier),
         if (nrow(same)) paste0(". Qualified '", qualifier, "': ", .qualifier_menu(same)),
         if (nrow(tl)) {
           paste0(". Available: ",
                  paste(sort(unique(stats::na.omit(tl$prefix))), collapse = ", "))
         } else {
           ". No templates are installed yet."
         },
         call. = FALSE)
  }
  # A prefix half-decomposed is a broken estate, not a choice. The ambiguity
  # error below lists `<none>` for an unqualified row, and a caller cannot ask
  # for it: naming a qualifier filters to qualified rows, and naming none is
  # the ambiguity. Rather than invent an NA sentinel to select a row that
  # should not exist, say so. Raised by Copilot on #76.
  # `any(is.na())` alone called two UNQUALIFIED rows "mixed", which they are
  # not: that is a duplicate pair, a different fault with a different fix.
  # Mixed means BOTH kinds present. Raised by Copilot on #76.
  n_unqualified <- sum(is.na(hit$qualifier))
  if (n_unqualified > 0L && n_unqualified < nrow(hit)) {
    stop("prefix '", prefix, "' mixes qualified and unqualified templates: ",
         paste(basename(hit$file), collapse = ", "),
         ". Decomposing a prefix means naming every job under it.",
         call. = FALSE)
  }
  if (n_unqualified > 1L) {
    stop("prefix '", prefix, "' has ", n_unqualified,
         " unqualified templates; the (prefix, qualifier) pair must be ",
         "unique. Found: ", paste(basename(hit$file), collapse = ", "),
         call. = FALSE)
  }
  if (!is.null(qualifier)) {
    q <- hit[!is.na(hit$qualifier) & hit$qualifier == qualifier, , drop = FALSE]
    if (!nrow(q)) {
      stop("prefix '", prefix, "' has no template qualified '", qualifier,
           "'. Available for this prefix: ", .qualifier_menu(hit), call. = FALSE)
    }
    # A named pair matching more than once is a broken estate, not a choice.
    # Returning the first row here would be the same silent pick this function
    # exists to refuse, one level further in: the caller takes [[1L]] and never
    # learns there was a second. Raised by Copilot on #76.
    if (nrow(q) > 1L) {
      stop("prefix '", prefix, "' has ", nrow(q), " templates qualified '",
           qualifier, "'; the pair must be unique. Found: ",
           paste(basename(q$file), collapse = ", "), call. = FALSE)
    }
    return(q)
  }
  if (nrow(hit) > 1L) {
    stop("prefix '", prefix, "' carries ", nrow(hit),
         " templates; name one with `qualifier`, or by its full name. Available: ",
         .qualifier_menu(hit), call. = FALSE)
  }
  hit
}

# One non-empty, non-NA string, or stop. `hit$qualifier == NA_character_` is
# NA rather than FALSE, so an NA argument produces NA-indexed rows and an error
# naming nothing useful, and a length-2 argument recycles silently.
.check_scalar_string <- function(what, x) {
  if (length(x) != 1L || !is.character(x) || is.na(x) || !nzchar(x)) {
    stop("template selection: `", what, "` must be a single non-empty, ",
         "non-NA string. Got ", class(x)[[1L]], " of length ", length(x), ".",
         call. = FALSE)
  }
  invisible(x)
}

# The qualifiers on offer for a prefix, for an error message. An unqualified
# template is shown as NA rather than omitted, so a prefix holding one
# unqualified and two qualified templates reads as the three it is.
# Each is shown by its full name, "dc.trends", which is also a form a caller
# can type back.
.qualifier_menu <- function(hit) {
  paste(ifelse(is.na(hit$qualifier), hit$prefix, paste0(hit$prefix, ".", hit$qualifier)), collapse = ", ")
}

# Split a template's full name, "dc.trends", into prefix and qualifier, as
# template_list() reports it in `name`. The file's dash spelling, "dc-trends",
# is accepted too. A prefix may contain neither "." nor "-", so splitting at
# the first one is exact. A full name AND a qualifier are two
# answers to one question; refusing is safer than preferring either. The
# qualifier is validated first, so a bad one is reported as itself.
# `prefix` must already be a single string.
.split_template_name <- function(prefix, qualifier = NULL) {
  if (!is.null(qualifier)) .check_scalar_string("qualifier", qualifier)
  if (!grepl("[.-]", prefix)) return(list(prefix = prefix, qualifier = qualifier))
  if (!is.null(qualifier)) {
    # Name what exists under the prefix, so the caller can copy one back.
    hit <- template_list()
    hit <- hit[!is.na(hit$prefix) & hit$prefix == sub("[.-].*$", "", prefix), , drop = FALSE]
    stop("template selection: name the template by its full name ('", prefix,
         "') or as prefix plus qualifier, not both.",
         if (nrow(hit)) paste0(" Templates under '", hit$prefix[[1L]], "': ", .qualifier_menu(hit), "."),
         call. = FALSE)
  }
  if (!grepl("^[^.-]+[.-][^.-]+$", prefix)) {
    stop("template selection: '", prefix, "' is not a template name; ",
         "expected <prefix>.<qualifier>, e.g. 'dc.trends'.", call. = FALSE)
  }
  list(prefix = sub("[.-].*$", "", prefix), qualifier = sub("^[^.-]*[.-]", "", prefix))
}

# Parse a template file name into its fields.
#
# A template is named `<prefix>[-<qualifier>].qmd` and lives in a numbered
# taxonomy directory, `20_distributions/ac.qmd`. The name carries no ordinal.
#
# NOTE: The ordinal was dropped on 2026-09-03, see
# dev/specs/2026-09-03-template-identity-design.md. It was `<NN>.<MM>-`, where
# `NN` was the taxonomy folder's position and `MM` a key assigned once per
# folder. `NN` duplicated the directory the file already sits in, and `MM`
# asserted an order among templates in a folder that does not exist. The
# digits now live on the DIRECTORY, where they order the folders and are the
# thing rather than a copy of it.
#
# A name that does not match returns NA rather than erroring: `template_list()`
# reports what is on disk, and a stray file should not stop it. The "every
# template name parses" test in test-templates.R turns an unparsed name into a
# build failure.
.template_fields <- function(name) {
  m <- regmatches(
    name,
    regexec("^([A-Za-z0-9]+)(?:-([A-Za-z0-9_]+))?[.]qmd$", name)
  )[[1L]]
  if (length(m) != 3L) {
    return(data.frame(prefix = NA_character_, qualifier = NA_character_,
                      stringsAsFactors = FALSE))
  }
  data.frame(
    prefix = m[[2L]],
    # regexec returns "" for an optional group that did not participate. That
    # is a MATCH of an empty qualifier, not an absent one, and the two must
    # stay distinguishable.
    qualifier = if (nzchar(m[[3L]])) m[[3L]] else NA_character_,
    stringsAsFactors = FALSE
  )
}

# The taxonomy folder name for a numbered template directory.
#
# `20_distributions` -> `distributions`. The digits order the directories for
# anyone reading `inst/templates/`; the name after them is the taxonomy's, and
# it is what a study's own folders are called. A directory without the numeric
# prefix is returned unchanged, so the function is safe on a hand-made path.
.folder_name <- function(dir) sub("^[0-9]+_", "", dir)

# Qualified catalog rows take precedence over the prefix-wide taxonomy.
.template_folder_authority <- function(prefix, qualifier, catalog = NULL) {
  fallback <- hvti_taxonomy()$folder[match(prefix, hvti_taxonomy()$prefix)]
  if (is.null(catalog) || !nrow(catalog)) return(fallback)
  if (anyDuplicated(catalog[c("prefix", "qualifier")])) {
    dup <- catalog[duplicated(catalog[c("prefix", "qualifier")]), , drop = FALSE]
    names <- ifelse(is.na(dup$qualifier), dup$prefix, paste(dup$prefix, dup$qualifier, sep = "-"))
    stop("template catalog has more than one row for the same (prefix, qualifier): ",
         paste(names, collapse = ", "), call. = FALSE)
  }
  same_qualifier <- if (is.null(qualifier) || is.na(qualifier)) {
    is.na(catalog$qualifier)
  } else {
    !is.na(catalog$qualifier) & catalog$qualifier == qualifier
  }
  hit <- which(!is.na(catalog$prefix) & catalog$prefix == prefix & same_qualifier)
  if (!length(hit)) return(fallback)
  folder <- catalog$folder[hit]
  if (length(folder) != 1L || is.na(folder) || !nzchar(folder)) {
    stop("Matching job catalog row has no folder.", call. = FALSE)
  }
  folder
}
