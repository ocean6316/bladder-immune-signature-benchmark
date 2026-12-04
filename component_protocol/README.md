# Component protocol (post hoc, registered after the main results were known)

Tests whether published signatures contain components with opposing prognostic directions more often than random gene sets (Supplementary Methods, section 3, of the article).

- Frozen protocol v4 (git tag `routeF_frozen_20261103`) and its execution and deviation log (amendments D-1 and D-2), in Chinese: their checksums are listed in `data/reference/routeF_freeze_md5_20261103.csv`; the full texts are available from the corresponding author on request.
- `scripts/`: all scripts of the component protocol, run in numerical order; `lib_routeF*.R` are shared functions.
- `results/`: result tables for bladder cancer; the article uses the files with the date suffix `20261108b` (after amendment 2).
- `data/`: gene-level cell-source attribution, exclusion lists, signature list and single-cell dataset checksums for bladder cancer. The HGNC complete set (downloaded 3 November 2026) and the single-cell datasets are public and not redistributed.

The protocol was written for a design that also covered another cancer type; files for that part are not included in this repository.
