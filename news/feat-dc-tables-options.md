* `dc-tables` lists what each choice does beside `COMPARE`, `CONTINUOUS_STAT` and `MANUSCRIPT_LAYOUT`, so no one has to
  look up `hvtiRtables::hv_tbl_summary()` to learn them. A migrated job lists each one's values beside it.
* `dc-tables` has a new setting, `OVERALL`. `FALSE` leaves the Overall column out of a table with `BY`, in the report
  and the Word file. It is `TRUE` as shipped, which is the table as it was.
* When `ID` is `ccfidu`, every report counts "rows on N operations" where it said "patients".
