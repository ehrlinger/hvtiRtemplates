# Legacy multiple-imputation jobs migrate into an mi job. The corpus holds one
# shape, counted over /studies on 2026-12-14: a datasets/mult_imput.sas that
# defines %mult_imput(in_im=, out_im=, numimput=5) around one PROC MI, which the
# analysis jobs %include and call, and which pool their fits with PROC MIANALYZE.
# 223 of the 226 PROC MI steps sit in that macro. 91 draw by FCS, chained
# equations as mice draws, and 80 by MCMC from a multivariate normal model.
#
# Read from the one PROC MI step: the dataset (DATA=), the seed, the number of
# completed datasets (NIMPUTE=), FCS's iterations (NBITER=), a single BY column
# (GROUP_BY), and the VAR list, split by the registered dataset into the columns
# with missing values (IMPUTE) and the complete ones (PREDICTORS). A value read
# from %mult_imput's own defaults keeps its EDIT: marker, since a call can pass
# another. MCMC, TRANSFORM, MINIMUM=, MAXIMUM= and ROUND= are not carried: mice
# has no equivalent, and a region that cannot be read exactly keeps the
# template's text and marker.

.mi_regions <- c("mi-data", "mi-impute", "mi-predictors", "mi-method")

.migrate_mi <- function(evidence, template) {
  inline <- .sas_inline_data(evidence$source)
  evidence$source <- inline$source
  st <- .gfup_statements(evidence$source)
  code <- tolower(trimws(gsub("[[:space:]]+", " ", st$code)))
  active <- !st$comment & nzchar(code)
  none <- data.frame(line = integer(), text = character(), reason = character())
  record <- function(line, text, reason) data.frame(line = line, text = text, reason = reason)
  rows <- new.env(parent = emptyenv())
  rows$translated <- rows$unresolved <- rows$ignored <- none
  add <- function(kind, i, reason) rows[[kind]] <- rbind(rows[[kind]], record(st$line[i], st$text[i], reason))

  # The template's own text of a region, and of one choice in it: a choice is
  # the comment block and assignment that a blank line separates from the next.
  original <- function(name) {
    begin <- match(paste0("# MIGRATE-BEGIN: ", name), trimws(template))
    end <- match(paste0("# MIGRATE-END: ", name), trimws(template))
    template[seq.int(begin + 1L, end - 1L)]
  }
  choice <- function(region, variable) {
    lines <- original(region)
    group <- cumsum(!nzchar(trimws(lines)))
    hit <- unique(group[grepl(paste0("^", variable, "[[:space:]]*<-"), lines)])
    lines[group == hit & nzchar(trimws(lines))]
  }
  regions <- stats::setNames(vapply(.mi_regions, function(r) paste(original(r), collapse = "\n"), character(1L)),
                             .mi_regions)
  finish <- function() {
    for (r in names(regions)) parse(text = regions[[r]])
    .sas_inline_result(list(regions = regions, translated = rows$translated, unresolved = rows$unresolved,
                            ignored = rows$ignored), inline)
  }

  heads <- which(active & grepl("^proc mi( |$)", code))
  if (!length(heads)) stop("mi migration requires a PROC MI step.", call. = FALSE)
  if (length(heads) > 1L) {
    for (i in heads) {
      add("unresolved", i, "The job holds more than one PROC MI step, and which one this job replaces is the author's choice.")
    }
    return(finish())
  }
  head <- heads[[1L]]
  ends <- which(active & seq_along(code) > head & grepl("^(run|quit|proc [a-z]+|data [a-z_]|data$|%mend)\\b", code))
  last <- if (length(ends)) ends[[1L]] else length(code)
  block <- setdiff(which(active & seq_along(code) > head & seq_along(code) < last), head)

  # Macro context: the %macro that encloses the step, and its parameters'
  # defaults, which stand for a call this file does not make.
  opened <- which(active & seq_along(code) < head & grepl("^%macro [a-z_]", code))
  closed <- which(active & seq_along(code) < head & grepl("(^|[[:space:]])%mend\\b", code))
  macro <- NULL
  if (length(opened) > length(closed)) {
    def <- code[[opened[[length(opened)]]]]
    params <- if (grepl("\\(", def)) sub("^[^(]*\\((.*)\\)[^)]*$", "\\1", def) else ""
    parts <- trimws(strsplit(params, ",", fixed = TRUE)[[1L]])
    named <- grepl("=", parts, fixed = TRUE)
    macro <- list(name = sub("^%macro ([a-z_][a-z0-9_]*).*$", "\\1", def),
                  params = trimws(sub("=.*$", "", parts[nzchar(parts)])),
                  defaults = stats::setNames(trimws(sub("^[^=]*=", "", parts[named])),
                                             trimws(sub("=.*$", "", parts[named]))))
  }
  # Which statements sit inside a %macro definition: a %let there runs only when the macro is called.
  depth <- 0L
  in_macro <- logical(length(code))
  for (j in seq_along(code)) {
    if (!active[[j]]) next
    if (grepl("^%macro [a-z_]", code[[j]])) depth <- depth + 1L
    in_macro[[j]] <- depth > 0L
    if (grepl("(^|[[:space:]])%mend\\b", code[[j]]) && depth > 0L) depth <- depth - 1L
  }
  # A %IF or %DO in the step, or one open around it, decides at run time which
  # statements SAS sees, so no choice is read from it.
  macro_open <- if (!is.null(macro)) opened[[length(opened)]] else 0L
  around <- which(active & seq_along(code) > macro_open & seq_along(code) < head)
  open_do <- sum(grepl("%do\\b", code[around])) - sum(grepl("^%end\\b", code[around]))
  if (open_do > 0L || any(grepl("^%(if|else|do|end)\\b", code[block]))) {
    add("unresolved", head, paste("A %IF or %DO in or around the PROC MI step decides at run time which statements SAS",
                                  "ran, so every choice keeps its marker."))
    return(finish())
  }
  lets <- which(active & grepl("^%let ", code))
  let_name <- sub("^%let ([a-z_][a-z0-9_]*) ?=.*$", "\\1", code[lets])
  # A macro's references resolve when it runs, not where it is written, so a
  # step inside one reads a %let as it stands at each call in this file.
  calls <- if (!is.null(macro)) which(active & !in_macro & grepl(paste0("^%", macro$name, "\\b"), code)) else integer()
  # A call of the enclosing macro in this file passes its own values, which the defaults do not stand for.
  params <- if (!is.null(macro)) macro$params else character()
  if (length(calls)) macro$defaults <- character()
  # Another %include, CALL SYMPUT, PROC SQL's INTO : or %SYMDEL can redefine a
  # macro variable, so a value is read only when none of them appears.
  redefines <- any(active & grepl("^%inc(lude)?\\b|\\bcall symputx? ?\\(|\\binto ?:|^%symdel\\b", code))
  # A value as written, or a macro variable resolved: list(value, from), from
  # being "literal", "default" (the macro's) or "let"; NULL when unresolved.
  resolve <- function(value) {
    value <- trimws(value)
    if (!grepl("&", value, fixed = TRUE)) return(list(value = value, from = "literal"))
    if (redefines || !grepl("^&[a-z_][a-z0-9_]*\\.?$", value)) return(NULL)
    name <- sub("^&([a-z_][a-z0-9_]*)\\.?$", "\\1", value)
    if (!is.null(macro) && name %in% names(macro$defaults)) {
      out <- macro$defaults[[name]]
      return(if (nzchar(out) && !grepl("&", out, fixed = TRUE)) list(value = out, from = "default"))
    }
    # A parameter shadows any %let of its name; its value is the call's.
    if (name %in% params) return(NULL)
    # One %let of the name in the whole file, in open code, ahead of the step
    # or, in a macro, of every call of it here; any other leaves it unresolved.
    def <- lets[let_name == name]
    if (length(def) != 1L || in_macro[[def]]) return(NULL)
    # A macro this file never calls runs from a job that can set the name again first, so no %let is read.
    if (!is.null(macro) && !length(calls)) return(NULL)
    if (if (is.null(macro)) def > head else any(def > calls)) return(NULL)
    out <- trimws(sub("^%let [a-z_][a-z0-9_]* ?= ?", "", code[[def]]))
    if (!nzchar(out) || grepl("&", out, fixed = TRUE)) NULL else list(value = out, from = "let")
  }
  from_default <- function(x) {
    paste0("# EDIT: read from %", macro$name, "'s default ", x, "; a call can pass another value, so confirm it ",
           "against the calls in the analysis jobs.")
  }
  used <- function(x) if (x$from == "literal") "read from the PROC MI statement" else "resolved from its macro variable"

  # The PROC MI statement's options. MINIMUM=, MAXIMUM= and ROUND= take lists,
  # so they are cut out whole before the rest is split into words.
  options <- sub("^proc mi ?", "", code[[head]])
  bounds <- regmatches(options, gregexpr("\\b(minimum|maximum|round) ?= ?[-+0-9. ]+", options))[[1L]]
  options <- trimws(gsub("\\b(minimum|maximum|round) ?= ?[-+0-9. ]+", " ", options))
  opts <- list()
  tokens <- regmatches(options, gregexpr("[a-z_]+ ?= ?[^ ]+|[^ ]+", options))[[1L]]
  for (token in tokens) {
    key <- trimws(sub("=.*$", "", token))
    opts[[key]] <- if (grepl("=", token, fixed = TRUE)) trimws(sub("^[^=]*=", "", token)) else TRUE
  }
  known <- c("data", "seed", "nimpute", "out", "minmaxiter", "noprint", "simple")
  odd <- setdiff(names(opts), known)
  if (length(bounds)) {
    add("unresolved", head, paste("MINIMUM=, MAXIMUM= or ROUND= bounds the imputed values. mice has no bounds; its",
                                  "predictive mean matching draws only observed values, which keeps them in range."))
  }
  if (length(odd)) {
    add("unresolved", head, paste0("PROC MI option(s) not carried: ", paste(toupper(odd), collapse = ", "), "."))
  }

  # The statements of the step. One the converter does not read is reported, never dropped.
  kind <- sub("^([a-z]+).*$", "\\1", code[block])
  read <- c("class", "fcs", "mcmc", "monotone", "em", "var", "by", "transform", "freq", "mnar", "where")
  for (j in block[!kind %in% read]) add("unresolved", j, "A PROC MI statement this job does not carry.")
  statement <- function(k) block[kind == k]
  stmt <- function(k) {
    at <- statement(k)
    if (length(at) == 1L) sub(paste0("^", k, " ?"), "", code[[at]]) else if (length(at)) NA_character_ else NULL
  }

  # DATASET.
  dataset <- NULL
  data_opt <- if (is.character(opts$data)) resolve(opts$data)
  # A WHERE statement or a dataset option filters or renames the rows read, which DATASET alone does not say.
  filtered <- "where" %in% kind || grepl("\\(", options)
  # A DATA step, an OUT= or a CREATE TABLE anywhere in the file that writes the
  # member PROC MI reads means its input is not the registered file as it stands.
  member_of <- function(x) sub("^.*[.]", "", x)
  read_member <- if (!is.null(data_opt)) member_of(data_opt$value) else NA_character_
  written <- unlist(lapply(which(active & seq_along(code) != head), function(j) {
    x <- code[[j]]
    out <- character()
    if (grepl("^data [a-z_&]", x)) {
      out <- strsplit(trimws(gsub("\\([^()]*(\\([^()]*\\)[^()]*)*\\)", " ", sub("^data ", "", x))), " +")[[1L]]
    }
    out <- c(out, sub("^.*\\bout ?= ?", "", regmatches(x, gregexpr("\\bout ?= ?[a-z_&][a-z0-9_.&]*", x))[[1L]]))
    sql <- "(create (table|view)|delete from|insert into|update) [a-z_&][a-z0-9_.&]*|\\bbase ?= ?[a-z_&][a-z0-9_.&]*"
    out <- c(out, sub("^.*(create (table|view)|delete from|insert into|update|base ?=) ?", "",
                      regmatches(x, gregexpr(sql, x))[[1L]]))
    # PROC SORT with no OUT= sorts, and with NODUPKEY dedups, its DATA= in place.
    if (grepl("^proc sort\\b", x) && !grepl("\\bout ?=", x)) {
      out <- c(out, sub("^.*\\bdata ?= ?", "", regmatches(x, gregexpr("\\bdata ?= ?[a-z_&][a-z0-9_.&]*", x))[[1L]]))
    }
    member_of(out)
  }))
  # An %include can do any of that unseen, and OBS= or FIRSTOBS= caps the rows every step reads.
  narrowed <- any(active & grepl("^%inc(lude)?\\b|^options\\b.*\\b(obs|firstobs) ?=", code))
  prepared <- !is.na(read_member) && (read_member %in% written || narrowed)
  if (filtered) {
    add("unresolved", head, paste("A WHERE statement or a dataset option on DATA= limits the rows PROC MI read; set",
                                  "WHERE or ANALYSIS_SET to match, so DATASET keeps its marker."))
    data_opt <- NULL
  } else if (prepared) {
    add("unresolved", head, paste("The job writes or narrows the dataset PROC MI reads (a DATA step, OUT=, PROC SQL,",
                                  "PROC APPEND, an in-place PROC SORT, OBS= or an %include), so its rows or columns may",
                                  "differ from the registered file; DATASET and the VAR split keep their markers until",
                                  "the R job prepares the same cohort."))
    data_opt <- NULL
  } else if (is.null(data_opt)) {
    add("unresolved", head, "DATA= names no dataset this job can read, or one set by a macro variable it cannot resolve.")
  } else {
    member <- sub("^.*[.]", "", data_opt$value)
    selection <- .dc_tables_dataset(evidence$root, member)
    if (is.na(selection$dataset)) {
      add("unresolved", head, selection$reason)
    } else {
      dataset <- selection
      regions[["mi-data"]] <- paste(c(
        "# The registered dataset named by the SAS job's PROC MI DATA= option.",
        if (data_opt$from == "default") from_default("IN_IM="),
        if (grepl(".", data_opt$value, fixed = TRUE)) {
          paste0("# EDIT: DATA= names the library ", sub("[.].*$", "", data_opt$value), "; confirm it holds the registered ",
                 "file and not an older copy of the same name.")
        },
        paste0("DATASET <- ", encodeString(selection$dataset, quote = '"'))
      ), collapse = "\n")
      add("translated", head, paste("DATA=,", used(data_opt), "and matched to the registered dataset", selection$dataset))
    }
  }

  # IMPUTE and PREDICTORS, from the VAR list split by the data.
  var <- stmt("var")
  plain <- "^[a-z_][a-z0-9_]{0,31}$"
  if (is.null(var)) {
    add("unresolved", head, "No VAR statement: PROC MI then uses every numeric column, which this job does not guess.")
  } else if (is.na(var)) {
    add("unresolved", statement("var"), "More than one VAR statement.")
  } else {
    columns <- strsplit(trimws(var), " ", fixed = TRUE)[[1L]]
    at <- statement("var")
    if (!length(columns) || any(!grepl(plain, columns)) || anyDuplicated(columns)) {
      add("unresolved", at, "The VAR list holds a variable range, a name list or a macro variable, or a column twice.")
    } else if (is.null(dataset)) {
      add("unresolved", at, "The VAR list cannot be split into IMPUTE and PREDICTORS without the registered dataset.")
      regions[["mi-impute"]] <- paste(c(paste0("# The SAS job's VAR list, every column its imputation model used: ",
                                               paste(columns, collapse = " "), "."), original("mi-impute")), collapse = "\n")
    } else {
      data <- dataset$data
      found <- names(data)[match(columns, tolower(names(data)))]
      absent <- columns[is.na(found)]
      found <- found[!is.na(found)]
      missing <- found[vapply(data[found], anyNA, logical(1L))]
      complete <- setdiff(found, missing)
      quote_r <- function(x) if (length(x)) paste0("c(", paste(encodeString(x, quote = '"'), collapse = ", "), ")") else "character(0)"
      wrap <- function(x) strwrap(x, width = 115L, prefix = "#   ", initial = "# ")
      if (!length(missing)) {
        add("unresolved", at, "No column in the VAR list has a missing value in the registered dataset.")
      } else {
        regions[["mi-impute"]] <- paste(c(
          "# The SAS job's VAR columns with a missing value in the registered dataset.",
          "# EDIT: confirm no outcome column is here: TIME and EVENT below are never imputed.",
          if (length(absent)) wrap(paste0("EDIT: in the SAS VAR list but not in the dataset, so not carried: ",
                                          paste(absent, collapse = " "), ". A column vars.sas made belongs in VARS.")),
          paste0("IMPUTE <- ", quote_r(missing))
        ), collapse = "\n")
        regions[["mi-predictors"]] <- paste(c(
          "# The SAS job's VAR columns with no missing value: they inform the draws and are not filled.",
          "# EDIT: confirm TIME and EVENT are not here: the job adds them to the draws itself and refuses them twice.",
          if (length(absent)) wrap(paste0("EDIT: a complete column vars.sas made may belong here too; the SAS VAR list ",
                                          "named these, which the dataset lacks: ", paste(absent, collapse = " "), ".")),
          paste0("PREDICTORS <- ", quote_r(complete))
        ), collapse = "\n")
        add("translated", at, paste0("VAR, split by the registered dataset: ", length(missing), " to impute, ",
                                     length(complete), " complete", if (length(absent)) paste0(", ", length(absent), " absent")))
        if (length(absent)) {
          add("unresolved", at, paste0(length(absent), " VAR column(s) not in the registered dataset, named in the job beside ",
                                       "IMPUTE: a column vars.sas made belongs in VARS."))
        }
      }
    }
  }

  # METHOD, M, MAXIT, SEED and GROUP_BY.
  method <- list(METHOD = choice("mi-method", "METHOD"), M = choice("mi-method", "M"),
                 MAXIT = choice("mi-method", "MAXIT"), SEED = choice("mi-method", "SEED"),
                 GROUP_BY = choice("mi-method", "GROUP_BY"))
  fcs <- stmt("fcs")
  mcmc <- c(statement("mcmc"), statement("monotone"))
  if (!is.null(fcs) && !is.na(fcs) && !length(mcmc)) {
    method$METHOD <- c("# PROC MI's FCS statement: chained equations, as mice draws them.", 'METHOD <- "mice"')
    reason <- "FCS, chained equations, carried as METHOD \"mice\"."
    nbiter <- regmatches(fcs, regexpr("\\bnbiter ?= ?[0-9]+", fcs))
    if (length(nbiter)) {
      n <- as.integer(sub("^.*= ?", "", nbiter))
      method$MAXIT <- c(paste0("# FCS NBITER=", n, ", the SAS job's iterations before each completed dataset."),
                        "# EDIT: confirm MAXIT: mice runs it for each of the M datasets, so a large NBITER= is slow.",
                        paste0("MAXIT <- ", n, "L"))
      reason <- paste(reason, "NBITER= carried as MAXIT.")
    }
    add("translated", statement("fcs"), reason)
    if (grepl("\\b(logistic|reg|regpmm|discrim|regression|predmean)\\b", fcs)) {
      add("ignored", statement("fcs"), paste("The per-column methods: mice chooses each column's by its type, so a",
                                             "factor column is drawn by logistic or polytomous regression."))
    }
  } else {
    at <- if (length(mcmc)) mcmc else head
    add("unresolved", at, paste("The SAS job draws by MCMC from a multivariate normal model, PROC MI's default when no",
                                "FCS statement is given. mice draws by chained equations, a different model, so",
                                "METHOD keeps its EDIT: marker."))
  }
  for (k in intersect(c("em", "class", "transform", "freq", "mnar", "by"), kind)) {
    at <- statement(k)
    if (k == "em") add("ignored", at, "EM's settings start the MCMC chain, which mice does not use.")
    if (k == "class") add("ignored", at, "CLASS marks categorical columns; in R a column's type does, so make them factors.")
    if (k == "transform") {
      add("unresolved", at, paste("TRANSFORM imputes on a transformed scale. Make the transformed column in VARS and",
                                  "impute it by its own name, as the comment above IMPUTE says."))
    }
    if (k %in% c("freq", "mnar")) add("unresolved", at, paste0(toupper(k), " is not carried: the mi job has no equivalent."))
    if (k == "by") {
      by <- stmt("by")
      column <- if (!is.null(dataset) && !is.na(by)) names(dataset$data)[match(by, tolower(names(dataset$data)))]
      if (!is.na(by) && grepl(plain, by) && length(column) && !is.na(column)) {
        method$GROUP_BY <- c("# PROC MI's BY column: each group is imputed from its own patients.",
                             paste0("GROUP_BY <- ", encodeString(column, quote = '"')))
        add("translated", at, "BY, carried as GROUP_BY.")
      } else if (!is.na(by) && grepl(plain, by)) {
        add("unresolved", at, "The BY column cannot be matched to the registered dataset, so GROUP_BY keeps its marker.")
      } else {
        add("unresolved", at, "BY names more than one column; GROUP_BY takes one.")
      }
    }
  }
  nimpute <- if (!is.null(opts$nimpute) && !isTRUE(opts$nimpute)) resolve(opts$nimpute)
  if (is.null(opts$nimpute)) {
    add("unresolved", head, paste("No NIMPUTE=: PROC MI's default was 5 before SAS/STAT 14.1 and 25 since, and the job",
                                  "does not say which release ran it; read M from the SAS listing."))
  } else if (!is.null(nimpute) && grepl("^[0-9]+$", nimpute$value) && as.integer(nimpute$value) == 1L) {
    add("unresolved", head, paste("NIMPUTE=1 makes one completed dataset, which is single imputation; the mi job",
                                  "takes M of at least 2, so M keeps its marker."))
  } else if (!is.null(nimpute) && grepl("^[0-9]+$", nimpute$value) && as.integer(nimpute$value) >= 2L) {
    method$M <- c(paste0("# PROC MI's NIMPUTE=, ", used(nimpute), "."),
                  if (nimpute$from == "default") from_default("NUMIMPUT="), paste0("M <- ", nimpute$value, "L"))
    add("translated", head, paste("NIMPUTE=,", used(nimpute), "and carried as M."))
  } else {
    add("unresolved", head, "NIMPUTE= is set by a macro variable this job cannot resolve.")
  }
  seed <- if (is.character(opts$seed)) resolve(opts$seed)
  if (!is.null(seed) && grepl("^[0-9]+$", seed$value) && as.numeric(seed$value) > 0) {
    method$SEED <- c("# PROC MI's SEED=. R draws differently from SAS, so the completed data differ either way.",
                     if (seed$from == "default") from_default("SEED="), paste0("SEED <- ", seed$value))
    add("translated", head, paste("SEED=,", used(seed), "and carried as SEED."))
  } else {
    add("unresolved", head, "No positive SEED= this job can read: SAS then seeds from the clock.")
  }
  regions[["mi-method"]] <- paste(utils::head(unlist(lapply(method, function(x) c(x, "")), use.names = FALSE), -1L),
                                  collapse = "\n")
  finish()
}
