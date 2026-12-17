* `sid-clusters` no longer overwrites registered clusters on a draft render with `K <- NULL`. Without K, `REFERENCE`
  sets no letters and `COLLAPSE` writes no `G<K>`, so such a render used to replace the file a later `JOIN` job reads
  and register it again. It now writes and registers the letters only when K is set, and says so when it is not; the
  `C<K>` and `G<K>` an earlier final render registered stay as they were.
