# A P value as the house prints it: no leading zero (.013, <.001, >.9), as
# AMA style and the typeset JTCVS tables print them. The digits follow
# hvtiRtables' tables, which use gtsummary::style_pvalue(digits = 1) with the
# zero dropped, so a P value in a table and in a figure title read alike. It is
# written in base R here because gtsummary is not a dependency of this package.
# NA, and a value outside [0, 1], print as NA rather than as a number.
.format_p <- function(p) {
  out <- rep(NA_character_, length(p))
  ok <- !is.na(p) & p >= 0 & p <= 1
  q <- p[ok]
  out[ok] <- ifelse(q > 0.9, ">0.9",
                    ifelse(round(q, 1) >= 0.2, formatC(q, digits = 1, format = "f"),
                           ifelse(round(q, 2) >= 0.1, formatC(q, digits = 2, format = "f"),
                                  ifelse(q >= 0.001, formatC(q, digits = 3, format = "f"), "<0.001"))))
  sub("^([<>]?)0\\.", "\\1.", out)
}
