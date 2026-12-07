# What hm's covariate audit should say about each candidate. covariate_audit()
# reports what was done to a column; a reader also needs what to do about it,
# and which of the actions happened without anyone asking.

# `audit` is covariate_audit() of the candidates, `data` the rows it read,
# `response` the job's time, event and start columns, and `id` its patient
# identifier. Returns `audit` with each automatic action marked with a star and
# a `next_step` column, read in order: the first rule that applies is the one
# reported. "None" means nothing to do; "Check" means look, the rule cannot
# tell; "Remove" means the column cannot be a covariate.
.audit_next_step <- function(audit, data, response = character(0), id = NULL) {
  pool <- audit$variable
  automatic <- audit$action == "factor -> numeric, enters linearly"
  next_step <- vapply(seq_len(nrow(audit)), function(i) {
    v <- audit$variable[[i]]
    x <- data[[v]]
    if (startsWith(audit$action[[i]], "ERROR")) {
      return("Fix before fitting: the job stops here.")
    }
    if (v %in% response) {
      return("Remove: it is part of the response, and a covariate cannot predict the outcome from the outcome.")
    }
    if (!is.null(id) && v %in% id) {
      return("Remove: it is the patient identifier.")
    }
    if (startsWith(v, "iv_")) {
      return("Check: named as a follow-up interval. A covariate must be known at time zero.")
    }
    num <- suppressWarnings(as.numeric(as.character(x)))
    seen <- num[!is.na(num)]
    # Twenty rows, so a small set's integer measurement is not distinct by chance.
    if (length(seen) >= 20L && anyDuplicated(seen) == 0L && all(seen == round(seen))) {
      return("Check: every row has its own whole number, as an identifier does.")
    }
    if (is.na(audit$noninteger_levels[[i]])) {
      return("None: continuous.")
    }
    # One non-integer level is the imputed mean; several are ordinary values,
    # such as an inverse transform's, and fall through to the rules below.
    if (length(hvtiRutilities::imputed_levels(x)) == 1L) {
      flag <- paste0("ms_", v)
      return(if (flag %in% pool) {
        paste0("None: mean-imputed, as the SAS job fits it; ", flag, " carries the missingness.")
      } else {
        paste0("Check: looks mean-imputed, and ", flag, " is not offered beside it.")
      })
    }
    if (audit$n_levels[[i]] <= 2L) {
      return("None: two values enter as one contrast, as a two-level factor would.")
    }
    "Check: enters linearly, as a count or a score. Make it a factor if its values are categories, not amounts."
  }, character(1))
  audit$action <- ifelse(automatic, paste("\u2605", audit$action), audit$action)
  audit$next_step <- next_step
  audit
}
