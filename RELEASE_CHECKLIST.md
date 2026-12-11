# Release readiness checklist: factorizednoise 0.1.0

Legend: [x] done and verified locally, [ ] not done / owner action, [~] partial.

## Verified locally (Windows 11 x64, R 4.6.1, Rtools45, Rust 1.100.1)
- [x] `R CMD build` + `R CMD check --no-manual --ignore-vignettes`: Status OK (0 errors, 0 warnings, 0 notes)
- [x] 527 expectations in 49 tests, 0 failures, run from the installed package
- [x] golden vectors: all pass; scalar/octonion bit-identical, quaternion within 1e-12
- [x] source tarball and installed package scanned: no absolute paths, secrets, private e-mail, stray binaries
- [x] compiled DLL contains no build-machine paths (`--remap-path-prefix` via `tools/config.R`)
- [x] vendored crates: 13, lockfile checksum of `factorized-noise` equals the published crate
- [x] vignette code executes (knitr, no errors); 12 gallery images generated; benchmarks run with raw data

## Not verified (restrictions)
- [ ] Linux, macOS and Windows-oldrel builds: workflows are written but have **never run** (nothing is pushed)
- [ ] HTML vignette rendering: pandoc is not installed locally; CI installs it
- [ ] full `R CMD check` including vignettes
- [x] cargo fmt --check and clippy -D warnings pass locally (also run by CI job `rust-lint`)
- [ ] R-universe build

## Owner actions (nothing was done automatically)
1. Create the GitHub repository `menshikovs/factorizednoise-r` and push (`git remote add`, `git push`).
2. Watch `R-CMD-check` and `strict-bits` (manual) on all platforms; fix anything red.
3. Tag `v0.1.0` and create a GitHub Release.
4. Add `registry/packages.json.entry` to `menshikovs/menshikovs.r-universe.dev/packages.json`, **keeping `termr`**.
5. Check that the Zenodo record 10.5281/zenodo.25058208 is published before advertising the DOI.
