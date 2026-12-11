# Release checklist for factorizednoise 0.1.0

**READY WITH RESTRICTIONS** pending cross-platform CI.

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

## Release restrictions

- [ ] Actual cross-platform CI results for Windows oldrel, Linux release and oldrel, macOS arm64 and macOS Intel.
- [ ] R-universe build and installation from the published release.

The CI workflow installs Pandoc and checks the six exported HTML files on all matrix jobs.
The audit performed no push, publication, release tagging, registry modification or CRAN submission.
