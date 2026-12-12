# Release checklist for factorizednoise 0.1.0

**READY**. The corrected package matrix passed 7/7 and the strict matrix passed 4/4.

## Verified locally on Windows 11 x64

- [x] Independently reproduced the finite Scalar axial ratio and checked the historical cumulant calculations.
- [x] Measured five dimensions at even and odd lags with independently sampled seeds and common shifts.
- [x] Verified both Gaussian controls, including singular covariance matrices and reproducible draws.
- [x] Built the source package and verified all six HTML vignettes inside it.
- [x] Ran `R CMD check --no-manual` with vignette rebuilding. Status OK (0 errors, 0 warnings, 0 notes).
- [x] Ran the installed-package tests in a fresh library. 544 expectations in 51 test blocks, 0 failures, skips, errors or warnings.
- [x] Rechecked 820 golden points and 12 cache sequences under the existing tolerance and strict-bit contract.
- [x] Ran Rust formatting and Clippy with warnings denied.
- [x] Scanned the tarball and the freshly installed package with `tools/scan_artifact.R`.
- [x] Regenerated the 12 gallery images and the axial-parity CSV.
- [x] Preserved the raw benchmark data and verified the interpretation of the ambient comparison.
- [x] Rebuilt the source tarball and verified its SHA-256 against `SHA256SUMS`.
- [x] Checked the prepared release selector and read the live R-universe registry. No registry modification was performed.
- [x] Committed the verified audit locally.

## GitHub source and CI

- [x] Reviewed the complete outgoing history and compressed vendor sources.
- [x] Published the reviewed source to GitHub `main` and verified the commit SHA.
- [x] Verified the rendered README, three gallery images, repository description and topics.
- [x] Passed six-vignette builds, clean installs, installed suites, golden tests, full R checks and artifact scans on Windows and Linux (release and oldrel) and Apple Silicon (release).
- [x] Passed strict golden tests on Windows, Linux and Apple Silicon.
- [x] Verified the signed CRAN R 4.6.2 Intel setup, six HTML vignettes, ordinary R CMD check, clean installed suite, both artifact scans and strict golden tests on macOS Intel.

[Package checks](https://github.com/menshikovs/factorizednoise-r/actions/runs/48959487345) · [Strict golden checks](https://github.com/menshikovs/factorizednoise-r/actions/runs/48959507082)

## Future release verification

- [ ] R-universe build and installation from the future published release.

No release tag, GitHub Release, registry modification or CRAN submission was performed.
