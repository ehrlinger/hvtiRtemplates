* `ac` reads the built data in the hazard chain while `hz` reads `imputed_mean`, the mean-imputed data an `mi` job
  made from it. `hp` accepts that pair: when `hz`'s dataset is registered as made from the data `ac` read, it reads
  both jobs' rows again and checks they hold the same patients with the same `TIME` and `EVENT`, and stops if not.
  `ac`, `hm`, `hm`'s first and check pass notes and the hazard pipeline article say so.
  Each job's data, read again, must also be the version its saved output records, so data registered again since
  `ac` or `hz` ran stop `hp` even when the patients and counts agree.
