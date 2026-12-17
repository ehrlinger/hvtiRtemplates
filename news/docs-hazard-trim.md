* The hazard templates' prose (`ac`, `hz`, `hm`, `hp` and the `hs-setup` and `hs-concordance` jobs) is trimmed to reading
  guidance and cautions. The explanation of the method lives in the method article on the package site. The code is unchanged.
* `hm`'s `conserve` comment now says what the shipped `FALSE` does: it fits without conservation of events, as a
  SAS model with `noconserve` does. Set it `TRUE` in both control lists when the SAS final model conserves events.
