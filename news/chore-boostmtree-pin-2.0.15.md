* The boostmtree pin moves from `v2.0.13-ccf` to `v2.0.15-ccf`, in `Remotes` and in the install line both
  nb-boostmtree templates print when boostmtree is too old, matching ggBoostedTrees 0.10.4. 2.0.14 adds out-of-bag
  curves on the time grid under `predict(use.cv.flag = TRUE)`; 2.0.15 documents that `na.impute` imputes again at
  every `predict()`. The templates' floor stays at boostmtree 2.0.13.
