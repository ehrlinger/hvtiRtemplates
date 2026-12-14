* The template gallery link on the package site works again. The 2026-12-11 gallery was published from a folder named
  `site`, so it was served at `site/` and `gallery/index.html` was a 404. `dev/gallery/publish.sh` now always packs the
  gallery under `gallery/`, whatever the folder it is given is called, and the site build stops with an error on an
  archive with another top folder, or one that unpacks no report files, instead of building without the gallery.
