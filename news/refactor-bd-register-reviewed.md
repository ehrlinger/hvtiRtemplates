* `bd` registers through the same review gate as `cm-match`, so the gate that refuses a render nobody reviewed is
  written once. What `bd` registers, and when, is unchanged. Its refusals read slightly differently: a working file
  rewritten after the render is now "the file changed after this render wrote it", and a draft report naming other
  bytes no longer adds that a registering render's own report names none. A study registered under another file is
  now refused before the render's other checks, so chunks run by hand in such a study name the file, not the render.
