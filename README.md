# factorizednoise

Native R bindings to the Rust implementation of **Factorized Gradient Noise (FGN)**: a family of lattice gradient
noises whose evaluation cost and analytical gradient are *linear* in the dimension and which support incremental
coordinate updates. The sampler is the published Rust crate [`factorized-noise`](https://github.com/menshikovs/factorized-noise)
(version 0.1.0, pinned and vendored); it is not re-implemented in R, and no Python is involved.

Article: Meņšikovs, *Factorized Gradient Noise*, DOI [10.5281/zenodo.25058208](https://doi.org/10.5281/zenodo.25058208)
(the Zenodo record is the owner's; its availability is outside this package).

> Status: version 0.1.0, distributed from GitHub and R-universe. **Not on CRAN** and not intended for CRAN.

## Motivation

Ordinary gradient noise (Perlin-style) costs `2^n` lattice corners in `n` dimensions. FGN factorizes the lattice sum, so
the value and gradient in dimension `n` cost `O(n * rank)`, and changing one coordinate of a cached point costs `O(rank)`.
That makes noise in tens, hundreds or thousands of dimensions practical, e.g. as a high-dimensional parameter space whose
2-D or 3-D slices are textures, terrains and animations.

## Installation

You need a Rust toolchain (`cargo`, `rustc >= 1.74`; see <https://rustup.rs>). On Windows also install Rtools and add the
GNU target once: `rustup target add x86_64-pc-windows-gnu`. Python is not needed, and the Rust dependencies are vendored,
so the build does not need a network connection.

```r
# from GitHub
install.packages("remotes")
remotes::install_github("menshikovs/factorizednoise-r")

# from R-universe (once the registry entry has been added by the owner and the first build has finished)
install.packages("factorizednoise", repos = c("https://menshikovs.r-universe.dev", "https://cloud.r-project.org"))
```

R-universe serves prebuilt binaries for supported platforms when available; otherwise the package compiles from source.

## Quick start

```r
library(factorizednoise)

noise <- fgn_scalar(seed = 42, rank = 4)           # also fgn_quaternion(seed, rank), fgn_octonion(seed)
fgn_sample(noise, c(0.137, 0.271, 0.419))         # 0.2768263850384108, the same value as the Python and Rust packages
fgn_value_gradient(noise, c(0.137, 0.271, 0.419))

pts <- matrix(runif(3000 * 64, 0, 10), 3000, 64)   # rows are observations, columns are dimensions
v <- fgn_sample_batch(noise, pts)                   # one native call, row order preserved

cache <- fgn_cache(noise, runif(64))                # O(rank) coordinate updates
fgn_update(cache, axis = 5, value = 1.25)           # axes are one-based; the cache is mutated in place
fgn_value(cache)
```

Seeds are unsigned 64-bit integers. Doubles are accepted only up to `2^53 - 1`; larger seeds must be passed as a decimal
or `0x` hexadecimal *string* (`fgn_scalar("18446744073709551615")`), and are always reported as decimal strings.

## Mathematical architecture

* **Scalar:** a two-component (complex-like) state, `d = 2`.
* **Quaternion:** a four-component state, `d = 4`.
* **Octonion tree:** an eight-component state, `d = 8`, implemented for rank one only (higher octonion ranks appear
  in the article as predictions, not as a sampler).
* `rank` is the number of independently shifted copies combined in one field (a *common* lattice shift for the native sampler).

## Procedural generation

`fgn_texture()`, `fgn_heightmap()`, `fgn_volume()`, `fgn_slice()`, `fgn_loop()` evaluate 2-D/3-D slices of a field of any
dimension in bounded-memory blocks; `fgn_fbm()`, `fgn_ridged()`, `fgn_turbulence()` compose octaves. Octave sums, ridge
transforms and `abs()` are nonlinear: **the covariance and limit laws of the base field are not claimed for them.**

![gallery](docs/gallery/01_textures.png)

More images: `docs/gallery/` (regenerate with `Rscript inst/examples/gallery.R`).

## Statistics and theory

* `fgn_constants()`, `fgn_kernels()`, `fgn_covariance()`: ideal stationary and phase-conditional covariance of the article.
* `fgn_axial_parity()`: the fixed-rank limit, phase-corrected asymptotic expression, and finite ideal ratios
  with and without averaged fourth cumulants for integer axial lags `|m| >= 2`.
* `fgn_gaussian_control()`: finite observation draws from the ideal stationary Gaussian or common-shift
  Gaussian-gradient control.
* `fgn_ensemble()`, `fgn_empirical_covariance()`, `fgn_square_correlation()`, `fgn_variogram()`, `fgn_energy()`,
  `fgn_parity_study()`: **measurements of the seeded implementation** with a documented shift protocol. These are ensemble
  statistics over derived seeds and random shifts; single-realization spatial statistics are different objects and
  ergodicity is not assumed.
* `fgn_limit_axial()`, `fgn_limit_hybrid()`, `fgn_limit_joint()`: simulators of the Gaussian *limit laws*. They are not
  finite-dimensional FGN samplers.

The [axial parity audit](docs/statistical-audit.md) compares finite ideal ratios with independent
seed-and-shift measurements and bootstrap intervals.

## Limitations

* Coordinates must satisfy `|x| <= 2^40`; dimension and rank are at most 65536.
* Caches are not serializable, and are tied to the R session that created them.
* `rank > 1` octonion fields do not exist in the sampler; independent rank shifts are emulated by averaging independent
  rank-one samplers (`fgn_ensemble(shift = "independent")`).
* No quaternion axial-limit simulator (the knot law is not explicit in the article).
* Tested locally on Windows x86-64 with R 4.6.1 and Rtools45. Other platforms are covered by the GitHub Actions workflows
  in `.github/workflows/`; see `FINAL_REPORT.md` for the results that actually exist.

## Reproducibility and numerical guarantees

Values and gradients reproduce the historical v2 golden vectors of the Rust crate (`inst/extdata/golden_v2.json`, 820
point cases and 12 cache sequences): bitwise for the scalar and octonion models when `FGN_STRICT_BITS=1` (verified on Windows x86-64 GNU), and within an
absolute tolerance of `1e-12` for the quaternion model (libm trigonometry differs in the last bit between toolchains). Seeds and shifts in all studies are explicit, so every figure and table is
reproducible with the checked-in scripts (`inst/examples/gallery.R`, `benchmarks/run_benchmarks.R`).

## Citation

`citation("factorizednoise")` and `CITATION.cff`. The Zenodo DOI above is that of the article/software archive of the FGN
project; this R package has no separate archived software record yet.

## Licenses

MIT, see `LICENSE`. Vendored Rust crates and their licenses are listed in `inst/THIRD_PARTY_NOTICES.md`.

## AI-assisted development disclosure

The FGN research was assisted by ChatGPT/Codex. This R package was developed with the assistance of Claude (Anthropic).
AI systems are not authors; the author is responsible for the content, and results are verified by the checked-in tests and scripts.
