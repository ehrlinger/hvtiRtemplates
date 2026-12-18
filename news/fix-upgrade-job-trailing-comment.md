* `upgrade_job()` keeps a comment written after a choice on its own line, such as `TREESIZE <- 25  # chosen by the
  search`, in place of any comment the template has there. It used to keep the value and drop the comment, losing the
  record of why the value was chosen. Where the template's line goes on with code, the comment moves to a line of its
  own above the choice. A comment an older version of the template wrote there gives way to the current template's.
