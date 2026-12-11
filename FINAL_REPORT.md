# FINAL REPORT: factorizednoise 0.1.0 (native R package)

## Classification: **READY WITH RESTRICTIONS**

Everything in the specification is implemented and verified **on one platform only** (Windows 11 x64, R 4.6.1, Rtools45,
Rust 1.100.1). The Linux and macOS builds and the Windows-oldrel build have never been run: the workflows exist but nothing
has been pushed. Local success is not cross-platform readiness. It becomes READY only after the GitHub Actions jobs listed
below are green. Nothing was published, pushed, tagged or released, and the owner's R-universe registry was not touched.

## Implemented functionality
* **Core:** extendr 0.9.0 bindings over the published Rust crate `factorized-noise` =0.1.0 (vendored; lockfile checksum
  `d70ef8eb...cf6cd` equals the published crate). No algorithm re-implemented; no Python/reticulate.
* **Sampling:** `fgn_scalar/quaternion/octonion`, `fgn_sample/gradient/value_gradient` and `*_batch`; exact u64 seeds
  (strings, `0x` hex, integers, doubles < 2^53, larger doubles rejected with guidance); validation of dimension, coordinates
  (|x| <= 2^40), rank, seed, NA/NaN/Inf; batches are one native call, chunked, order-preserving.
* **Caches:** `fgn_cache/update/update_batch/value/coordinates/rebuild/clone` (external pointers, reference semantics,
  atomic batch edits, controlled errors for serialized pointers, panics caught by extendr's `catch_unwind`).
* **Procedural:** `fgn_fbm/ridged/turbulence/slice/texture/heightmap/volume/loop`.
* **Science:** `fgn_constants/kernels/covariance/axial_parity/energy_law`; `fgn_ensemble/empirical_covariance/
  square_correlation/variogram/energy/parity_study`; limit simulators `fgn_limit_axial/hybrid/joint`.
* **Docs:** README, 6 vignettes, 43 Rd pages, `docs/architecture.md`, `docs/parity_report.md`, NEWS, `inst/CITATION`,
  `CITATION.cff`, `inst/THIRD_PARTY_NOTICES.md`, AI-development disclosure in the README.
* **Gallery:** 12 real images in `docs/gallery/` (`inst/examples/gallery.R`).

## Exported API (43)
`fgn_scalar fgn_quaternion fgn_octonion fgn_seed fgn_rank fgn_model fgn_with_seed fgn_limits fgn_sample fgn_gradient
fgn_value_gradient fgn_sample_batch fgn_gradient_batch fgn_value_gradient_batch fgn_cache fgn_update fgn_update_batch
fgn_value fgn_coordinates fgn_rebuild fgn_clone fgn_fbm fgn_ridged fgn_turbulence fgn_slice fgn_texture fgn_heightmap
fgn_volume fgn_loop fgn_constants fgn_kernels fgn_covariance fgn_axial_parity fgn_energy_law fgn_ensemble
fgn_empirical_covariance fgn_square_correlation fgn_variogram fgn_energy fgn_parity_study fgn_limit_axial fgn_limit_hybrid
fgn_limit_joint`

## Dependency versions
extendr-api =0.9.0 (rextendr 0.5.0 scaffolding), factorized-noise =0.1.0, 13 vendored crates (see
`inst/THIRD_PARTY_NOTICES.md`; all MIT/Apache-2.0 licensed), Rust >= 1.74 required (developed with 1.100.1, extendr
type-check also with 1.80.1), R >= 4.2.0 declared (only R 4.6.1 tested). Suggests: testthat, jsonlite, knitr, rmarkdown,
ggplot2, ambient, bench.

## Tests (actual)
49 `test_that` blocks, **527 expectations, 0 failures, 0 skipped, 0 warnings**, run both with `test_dir` against the installed
package and inside `R CMD check`. By file: api 83, cache 56, golden 263, procedural 42, statistics 42, theory 41.
Includes ownership/clone independence, GC stress, serialization/RDS restoration, atomic batches, seed range, boundaries
(2^40, rank 1 and 65536, dimension 65536), empty and NA input, chunk-boundary batches (70000 rows), finite-difference
gradients, independent `integrate()` reference values for mu, nu, J, a_diff, kernel identities, phase-average = stationary,
and statistical checks with generous bounds.

## Local build/check
`R CMD build` + `R CMD check --no-manual --ignore-vignettes`: **Status OK** (no errors, warnings or notes).
Source tarball (not byte-reproducible; hash of this build): `../factorizednoise-r-dist/factorizednoise_0.1.0.tar.gz`,
SHA-256 `ea86cc703d83088f19e7ab9be8cf04021926f529546756419d72ee7614d1759e`.
`cargo fmt --check` and `cargo clippy -D warnings`: clean. Tarball and installed package scanned by `tools/scan_artifact.R`:
no absolute paths, tokens, private addresses, stray binaries; licenses present. The compiled DLL initially embedded the build
user/home paths (the same class of problem as the Python wheels); fixed with `--remap-path-prefix` flags computed in
`tools/config.R`, then verified: zero path strings in the final DLL.

## Platform build results (actual)
| Platform | Result |
|---|---|
| Windows 11 x64, R 4.6.1, Rtools45, `x86_64-pc-windows-gnu` | built, checked, tested: OK |
| Windows R oldrel, Linux x64 (release, oldrel), macOS arm64, macOS x64 | **NOT RUN** (workflow `R-CMD-check.yml` written, never executed) |
| Linux/macOS Makevars path remapping | **untested** (written, same mechanism as Windows) |
Windows needed three Makevars fixes (linker name for Rust >= 1.100, `libgcc_eh` mock, `-lsynchronization`), recorded in
`docs/architecture.md`.

## Cross-language parity (actual, see `docs/parity_report.md`)
820 golden point cases + 12 cache sequences: all within the existing 1e-12 contract. Scalar and octonion are
**bit-identical** (0/491 differ). Quaternion: 174/329 differ in the last bits, max 1.44e-15, because this build uses the MinGW
toolchain while the golden file comes from an MSVC build (libm trigonometry). Tolerances were not loosened. Known value
0.2768263850384108 equals the Python/Rust packages.

## Benchmark findings (see `benchmarks/RESULTS.md`; one machine, 7 reps)
* Batch cost per row grows about linearly with dimension (0.22 us at d=2, 50.9 us at d=512, scalar rank 4).
* Native single calls are dominated by R-level overhead (about 22 us per validated call, about 3 us unvalidated); use batches.
* Cache updates cost about 9 us per R call independent of dimension, versus 56 us for full re-evaluation at d=512.
* `ambient` (d=2,3 only) is about 10x faster than this package there; no superiority claim is made.

## Honest caveats / unresolved
1. Platforms other than Windows x64 unverified (see above). Restriction for the classification.
2. Vignettes were not rendered to HTML (pandoc is not installed locally; a download of it was not permitted, so I did not
   obtain it). Their code runs without errors under knitr (checked), and CI installs pandoc. The local tarball was built with
   `--no-build-vignettes`; `R CMD check` with vignettes is unverified.
3. Seeded measurements differ from the ideal predictions at finite size (for example scalar rank 1, n=12, lags 2 to 7: measured
   correlation about 0.75 versus ideal leading term 0.91; `docs/gallery/10_axial_parity.png`). This is documented as a difference
   between the seeded hash and the ideal model, not claimed to vanish at any rate.
4. No quaternion axial-limit simulator (the knot law is not explicit in the article); no Gaussian-control vertex simulator;
   octonion rank > 1 exists only as a prediction in `fgn_axial_parity()`.
5. The R-universe build, the DOI resolvability of 10.5281/zenodo.25058208 and R-universe binary availability are outside
   what could be checked here.
6. `DESCRIPTION` states R >= 4.2.0, tested only on 4.6.1.

## Exact publication steps (owner)
1. Create the empty GitHub repository `menshikovs/factorizednoise-r` (public), then from `C:/programming_pj/factorizednoise-r`:
   `git remote add origin https://github.com/menshikovs/factorizednoise-r.git` and `git push -u origin main`.
2. Open the Actions tab. Wait for `R-CMD-check` (6 platform jobs plus `rust-lint`); also run `strict-bits` manually. Send me any
   red job logs. Do not proceed while anything is red.
3. When green, create the release: tag `v0.1.0`, GitHub Release (the R-universe entry builds the latest release).
4. In `menshikovs/menshikovs.r-universe.dev`, add the entry from `registry/packages.json.entry` to `packages.json`, keeping the
   existing `termr` entry exactly as is. Wait for the R-universe build and test
   `install.packages("factorizednoise", repos = c("https://menshikovs.r-universe.dev", "https://cloud.r-project.org"))`.
5. After publishing the Zenodo record, update the README wording if the DOI status changes.
