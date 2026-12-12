# factorizednoise 0.1.0 final release audit

## READY

The release audit ran on Windows 11 x64 with R 4.6.1, Rtools45 and Rust 1.100.1.
GitHub Actions passed all seven package and Rust lint jobs and all four strict golden jobs,
including the macOS Intel jobs on R 4.6.2.

## Scientific findings

For Scalar rank one at `n = 12` and axial lag 2, the fixed-rank limit is 0.875896 and
the asymptotic expression retaining the common-phase term is 0.909449. Independent
adaptive quadrature of the variance profile and two-grade overlap gives 0.748123
for the finite ratio with both fourth cumulants omitted. The exact ideal ratio
including the averaged conditional cumulants is 0.742425. The seeded estimate is
0.741399 with a pointwise 95% bootstrap interval of [0.723396, 0.759031].
The comparison with the finite-dimensional theory accounts for the reported gap
at this configuration.

The audit used 16,384 independently sampled seeds and common shifts per configuration,
at dimensions 8, 12, 32, 128 and 512 and axial lags 2 and 3. Bootstrap intervals use
999 paired resamples per configuration. Nine of ten intervals contain the exact
ideal prediction. The cause of the residual at `n = 8`, lag 2 remains open.
[Methods and results](docs/statistical-audit.md) · [Gallery](docs/gallery/10_axial_parity.png)

`fgn_gaussian_control()` provides the stationary Gaussian control and the common-shift
Gaussian-gradient control. The latter is a Gaussian mixture with phase-conditional
covariance. The covariance vignette compares ordinary covariance and square correlations
for both controls and the seeded FGN ensemble. The API documents dense factorization
costs, a 512-observation cap and the eigenvalue tolerance for positive semidefinite kernels.
The fixed-rank diffuse and hybrid law identification for Quaternion and Octonion remains open.
The native Rust FGN source and golden data were preserved.

## Local verification

| Check | Windows x64 result |
|---|---|
| Source build | All six HTML vignettes built and verified in the tarball |
| `R CMD check --no-manual` | Status OK (0 errors, 0 warnings, 0 notes) |
| Installed-package tests | 544 expectations in 51 test blocks, 0 failures, skips, errors or warnings |
| Golden comparisons | 820 points and 12 cache sequences passed at the existing tolerance of 1e-12 |
| Strict golden comparisons | 263 expectations passed. Scalar and Octonion satisfy the bitwise checks. Quaternion is covered by the existing tolerance |
| Rust | `cargo fmt --all -- --check` and `cargo clippy --lib --locked --offline -- -D warnings` passed |
| Artifact scans | Source tarball and freshly installed package passed the checked-in scanner |
| Gallery | All 12 PNGs regenerated. The 11 other than axial parity reproduced byte for byte |

The 820 golden point values include 491 Scalar and Octonion values with identical bit patterns.
The largest Quaternion point-value difference was 1.44e-15, with 174 of 329 differing in their last bits. [Golden parity report](docs/parity_report.md)

Local Pandoc came from the existing RStudio installation. CI uses `setup-pandoc`, requires
Pandoc before building, and verifies that the six expected HTML files are present in each
source tarball. The Intel macOS job now uses `macos-15-intel`, which replaces the retired runner.
The vignette names begin with letters to meet R's portable filename checks.
[GitHub hosted runners](https://docs.github.com/en/actions/reference/runners/github-hosted-runners)

## Benchmarks

The measured timings and environment records were preserved. On the measured 2D and 3D workloads,
`ambient` is approximately ten times faster as an order-of-magnitude summary. Single-point timings
include the R-to-native boundary and, for the public entry point, R-side validation. Batched timings
amortize those costs and still include data handling. The high-dimensional FGN timings characterize
FGN scaling. The experiment provides no equivalent high-dimensional ambient timings.
[Benchmark results](benchmarks/RESULTS.md)

## GitHub publication and cross-platform validation

Source is public on [GitHub](https://github.com/menshikovs/factorizednoise-r) at
`9f77094e38ece73e416c75853e57d6b2d61d96d2` (114 tracked files, three preserved commits).
The initial README and all three embedded gallery images rendered successfully on GitHub.
The outgoing history and compressed vendor sources were scanned. The initial historical
report contains one generic absolute project path. No credentials, private home paths,
or compiled DLLs were found by the scan.

The [package matrix](https://github.com/menshikovs/factorizednoise-r/actions/runs/48830567204)
and [strict golden workflow](https://github.com/menshikovs/factorizednoise-r/actions/runs/48830558915)
validated that source commit. All completed package jobs built the six HTML vignettes with
Pandoc, ran the tests from a fresh install, and scanned the source tarball and installed package.
The [Linux Rust lint job](https://github.com/menshikovs/factorizednoise-r/actions/runs/48830567204/job/150143536593)
passed formatting and Clippy with warnings denied.

| Platform | R | R CMD check | Installed expectations | Golden vectors | HTML vignettes | Artifact scans |
|---|---|---|---:|---|---:|---|
| [Windows x86-64](https://github.com/menshikovs/factorizednoise-r/actions/runs/48830567204/job/150143537130) | 4.6.2 | OK | 544 | Pass | 6 | Pass |
| [Windows x86-64](https://github.com/menshikovs/factorizednoise-r/actions/runs/48830567204/job/150143537200) | 4.5.3 | OK | 544 | Pass | 6 | Pass |
| [Linux x86-64](https://github.com/menshikovs/factorizednoise-r/actions/runs/48830567204/job/150143537335) | 4.6.2 | OK | 544 | Pass | 6 | Pass |
| [Linux x86-64](https://github.com/menshikovs/factorizednoise-r/actions/runs/48830567204/job/150143537197) | 4.5.3 | OK | 544 | Pass | 6 | Pass |
| [macOS Apple Silicon](https://github.com/menshikovs/factorizednoise-r/actions/runs/48830567204/job/150143537427) | 4.6.2 | OK | 544 | Pass | 6 | Pass |
| [macOS Intel](https://github.com/menshikovs/factorizednoise-r/actions/runs/48830567204/job/150143537216) | 4.6.2 requested | Failed in R setup | Not run | Not run | Not run | Not run |

Each completed installed suite reported zero failures, skips, errors and warnings across
51 test blocks. The tolerance remains `1e-12` on all platforms. The strict workflow passed
263 golden expectations each on [Windows](https://github.com/menshikovs/factorizednoise-r/actions/runs/48830558915/job/150143542053),
[Linux](https://github.com/menshikovs/factorizednoise-r/actions/runs/48830558915/job/150143541424)
and [macOS Apple Silicon](https://github.com/menshikovs/factorizednoise-r/actions/runs/48830558915/job/150143542224).
The [Intel strict job](https://github.com/menshikovs/factorizednoise-r/actions/runs/48830558915/job/150143542227)
failed in R setup. The strict tests compare Scalar and Octonion bitwise and retain the
existing tolerance for Quaternion. The Ubuntu release build uploaded the
[source tarball](https://github.com/menshikovs/factorizednoise-r/actions/runs/48830567204/artifacts/16546843044).

The local Windows pre-push run repeated the source build, full check, installed tests, Rust lint,
strict golden tests, and both artifact scans successfully.

### macOS Intel setup remediation

On the original commit, the Intel package and strict jobs spent approximately 144 and 91
minutes in setup, respectively. Both failed in the same Homebrew command before R was
installed. The action's error names qpdf, but the command also installs pkgconfig,
checkbashisms and Ghostscript. Its ordinary log suppresses Homebrew's output, so the exact
failing formula is unconfirmed. Homebrew currently publishes no Intel macOS bottle for
qpdf or Ghostscript. The two independent failures reproduced the setup problem on the
same runner image, 20261207.0896.2. The two corrected runs used fresh Intel VMs.
[setup-r source](https://raw.githubusercontent.com/r-lib/actions/v2/setup-r/src/installer.ts) ·
[Upstream issue](https://github.com/r-lib/actions/issues/948) ·
[qpdf bottles](https://formulae.brew.sh/formula/qpdf) ·
[Ghostscript bottles](https://formulae.brew.sh/formula/ghostscript)

The Intel jobs install CRAN's signed R 4.6.2 x86-64 binary, verify the published checksum
and running architecture, and then use the action's existing-installation mode.
The package workflow performs ordinary R checks and builds HTML vignettes. The strict
workflow runs the installed golden tests. Both keep every matrix entry and the existing
numerical checks. R setup and dependency installation now have step timeouts, and
setup and check jobs have overall timeouts.
[CRAN Intel binary](https://cran.r-project.org/bin/macosx/) ·
[setup-r inputs](https://raw.githubusercontent.com/r-lib/actions/v2/setup-r/action.yml)

On workflow commit `8cd9ef60094725d34f9e51e9a039715dca212b89`, the corrected [package
matrix](https://github.com/menshikovs/factorizednoise-r/actions/runs/48959487345) passed
**7/7**, and the corrected [strict matrix](https://github.com/menshikovs/factorizednoise-r/actions/runs/48959507082)
passed **4/4**.

| Intel job | Verified result |
|---|---|
| [Package checks](https://github.com/menshikovs/factorizednoise-r/actions/runs/48959487345/job/150585120560) | R 4.6.2 x86-64. R CMD check status OK, six HTML vignettes, both artifact scans passed, 544 installed expectations with no failures, skips, errors or warnings. |
| [Strict golden checks](https://github.com/menshikovs/factorizednoise-r/actions/runs/48959507082/job/150585187533) | R 4.6.2 x86-64. 263 golden expectations passed with zero failures and errors using the existing bitwise and tolerance contract. |

## Artifacts and registry

- Source package `../factorizednoise-r-dist/factorizednoise_0.1.0.tar.gz`.
- SHA-256 `b2e28e4c3f7bcf60c8adc72be25249ff82b91cefed2be1d9807a58e27c1f7ae0`, recorded in `../factorizednoise-r-dist/SHA256SUMS`.
- The prepared R-universe entry uses `"*release"` to follow the latest GitHub release. The
  live registry was checked read-only and contained only `termr`. The selector was verified
  against its documentation. A future GitHub Release is required for it to resolve FGN-R.
  No registry modification was performed.
  [R-universe release tracking](https://docs.r-universe.dev/publish/set-up.html#tracking-custom-branches-or-releases)
  · [Live registry](https://github.com/menshikovs/menshikovs.r-universe.dev/blob/main/packages.json)
- The source repository was pushed to GitHub. No release tag, GitHub Release or CRAN submission was created.
