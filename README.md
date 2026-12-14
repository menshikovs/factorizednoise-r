# factorizednoise

Gradient noise for R. Build terrain, planets, caves and clouds, or animate textures through fields with hundreds of coordinates.

[![R package checks](https://github.com/menshikovs/factorizednoise-r/actions/workflows/R-CMD-check.yml/badge.svg)](https://github.com/menshikovs/factorizednoise-r/actions/workflows/R-CMD-check.yml)
[![Install from GitHub](https://img.shields.io/badge/install-GitHub-246c64)](#install-from-github)
[![Documentation](https://img.shields.io/badge/docs-R%20reference-246c64)](man)

[![Alpine terrain generated from six ridged FGN octaves](docs/showcase/images/terrain.png)](docs/showcase/interactive/terrain.html)

[Open the gallery](docs/showcase/index.html) ? [Planet](docs/showcase/interactive/planet.html) ? [Caves](docs/showcase/interactive/caves.html) ? [Clouds](docs/showcase/interactive/clouds.html)

## Install from GitHub

Install a Rust toolchain with Cargo and Rust 1.74 or newer. Windows users also need the Rtools version that matches their R installation and the GNU Rust target (`rustup target add x86_64-pc-windows-gnu`). The source ships its Rust dependencies and requires no Python runtime.

```r
install.packages("remotes")
remotes::install_github("menshikovs/factorizednoise-r")
```

To build the six HTML vignettes during installation, install Pandoc and set `build_vignettes = TRUE`. The [release audit](FINAL_REPORT.md) records the platforms and R versions that have passed validation.

<details>
<summary>R-universe installation · pending</summary>

This command applies once the package appears in the author's R-universe.

```r
install.packages(
  "factorizednoise",
  repos = c("https://menshikovs.r-universe.dev", "https://cloud.r-project.org")
)
```

</details>

## Interactive terrain in R

```r
install.packages("plotly")  # optional, for interactive graphics
library(factorizednoise)

noise <- fgn_scalar(seed = 2026, rank = 4)
terrain <- fgn_heightmap(noise, 176, 176, scale = 0.02, octaves = 6,
                         dimension = 3, mode = "ridged")
plotly::plot_ly(z = terrain, type = "surface", colorscale = "Earth")
```

Drag to rotate and scroll to zoom. The showcase version adds a mountain envelope and custom materials. The HTML scenes carry their own Plotly runtime and display precomputed samples. The [optional Shiny example](docs/showcase/examples/shiny-terrain.R) recalculates the field when its controls change.

## Procedural generation examples

| Scene | Output |
|---|---|
| Mountain ridges | [Rotate the height map](docs/showcase/interactive/terrain.html) |
| Procedural planet | [Explore the Cartesian-sampled globe](docs/showcase/interactive/planet.html) |
| Caves | [Inspect a threshold surface in a 3D density field](docs/showcase/interactive/caves.html) |
| Clouds | [Rotate a translucent 3D volume](docs/showcase/interactive/clouds.html) |
| Seamless texture | [Play the loop](docs/showcase/animations/seamless.gif) |

```r
loop <- fgn_loop(fgn_scalar(211, rank = 3), 96, 72, frames = 32,
                 dimension = 4, radius = 0.44, scale = 0.05)
image(loop[, , 1], axes = FALSE, col = hcl.colors(128, "Viridis"))
```

Time runs around a circle in two hidden coordinates. Sample one period with the final endpoint omitted so the last-to-first frame is a single time step.

[Complete scripts, dependencies and reproduction commands](docs/showcase/README.md)

## High-dimensional noise

[![Preview of the 16D and 128D noise slices](docs/showcase/images/high-dimensions.png)](docs/showcase/animations/high-dimensions.gif)

The two views sweep spatial axes 1?2 and animate the last two axes. The seed and other coordinates stay fixed. Extra coordinates can control procedural states such as time or material settings.

### Six-coordinate clouds

A cloud density field can use six coordinates: three spatial coordinates, time, temperature, and humidity. Holding the final three coordinates fixed gives one 3D snapshot. Varying them generates smoothly changing procedural states in the same field. Temperature and humidity here are artist-controlled inputs to a density texture. Physical weather would require a separate model.

```r
cloud <- fgn_scalar(seed = 17, rank = 4)
cloud_density <- function(x, y, z, time, temperature, humidity) {
  input <- cbind(x, y, z, time, temperature, humidity)
  plogis(8 * fgn_sample_batch(cloud, input))
}
cloud_density(x = c(0.2, 0.4, 0.6), y = 0.3, z = 0.8,
              time = 0.1, temperature = 0.7, humidity = 0.6)
```

`fgn_texture()`, `fgn_heightmap()`, `fgn_volume()`, `fgn_slice()`, and `fgn_loop()`
generate views through a field. `fgn_fbm()`, `fgn_ridged()`, and `fgn_turbulence()`
combine or transform octaves.

![Slices through package-generated 3D fields](docs/gallery/04_volume_slices.png)

[Existing numerical gallery](docs/gallery) · [Procedural vignette](vignettes/fgn-02-high-dimensional-procedural.Rmd) · [Cache vignette](vignettes/fgn-03-incremental-evaluation.Rmd)

## FGN architectures and rank

There are three architectures. They share the ideal covariance kernel, while their distributions and their dependence between squared values can differ.

| Architecture | R constructor | Internal state | Ranks |
|---|---|---|---|
| Scalar | `fgn_scalar()` | Two components | 1–65,536 |
| Quaternion | `fgn_quaternion()` | Four components | 1–65,536 |
| Octonion Tree | `fgn_octonion()` | Eight components | 1 |

A higher rank combines more independent factors and increases evaluation cost. At a fixed rank, computing a value or its gradient scales linearly with dimension. Scalar caches support amortized constant-time coordinate edits with respect to dimension. Quaternion and Octonion Tree caches update along a tree path.

[Architecture comparison](docs/showcase/images/architectures.png) ? [Rank comparison](docs/showcase/images/ranks.png)

The comparisons use identical 8D observation points and a fixed display range of `[-0.55, 0.55]` across panels. Higher rank increases computation and averages independent contributions in the ideal model. These fixed-seed panels illustrate variation across configurations.

### Sample a field and its gradient

```r
library(factorizednoise)

noise <- fgn_scalar(seed = 42, rank = 4)
point <- c(0.137, 0.271, 0.419)
fgn_sample(noise, point)
fgn_value_gradient(noise, point)   # value and analytical derivative on each axis

set.seed(42)
points <- matrix(runif(1000 * 6), ncol = 6)
values <- fgn_sample_batch(noise, points)   # one point per row
gradients <- fgn_gradient_batch(noise, points)

cache <- fgn_cache(noise, points[1, ])
fgn_update(cache, axis = 5, value = 0.8)   # reuse the unchanged axes
fgn_value(cache)
```

## Study the field

- **Covariance and controls.** Use `fgn_covariance()` for the ideal kernel and `fgn_empirical_covariance()` for estimates from seeded draws. `fgn_gaussian_control()` samples stationary Gaussian and common-shift Gaussian-gradient reference ensembles on finite observation sets.
- **Axial Parity Law.** At far integer lags along one axis, values can have zero covariance while their squares remain correlated. Even and odd lags give different predictions. `fgn_axial_parity()` computes the ideal predictions. `fgn_square_correlation()` measures the seeded implementation with a bootstrap interval.
- **Spatial energy.** `fgn_energy()` measures the mean squared value along a scan across realizations. The axial limit predicts that this energy can vary between long scans. `fgn_energy_law()` gives the reference distribution.
- **Functional limits.** `fgn_limit_axial()`, `fgn_limit_hybrid()`, and `fgn_limit_joint()` simulate the established limiting families. These demonstrations have their own assumptions and apply only to the configurations documented by the package.

![Axial parity predictions and seeded estimates at even and odd lags](docs/gallery/10_axial_parity.png)

[Statistical audit](docs/statistical-audit.md) · [Covariance vignette](vignettes/fgn-04-random-fields-covariance.Rmd) · [Parity and energy vignette](vignettes/fgn-05-axial-parity-energy.Rmd) · [Functional limits vignette](vignettes/fgn-06-functional-limits.Rmd)

## Benchmarks and reproducibility

On the measured Windows x64 workloads, `ambient` was roughly ten times faster as an order-of-magnitude summary for the 2D and 3D comparisons. For example, the 2D Perlin benchmark took about 0.011 μs per value, and Scalar rank one took about 0.138 μs per value. In separate Scalar rank-four batch measurements, cost rose from 0.79 μs per row at 8 dimensions to 50.9 μs at 512. Those timings include the cost of the R interface and data handling. They describe the measured machine and workloads. [Benchmark methods and raw data](benchmarks/RESULTS.md)

The tests cover 820 historical golden points and 12 cache sequences with an absolute tolerance of `1e-12`. Scalar and Octonion also have strict bit checks. Quaternion results can differ in their last bits across math libraries while meeting the numerical contract. Exact seeds outside R's safe integer range can be passed as decimal or hexadecimal strings. The gallery and benchmark figures can be reproduced with `inst/examples/gallery.R` and `benchmarks/run_benchmarks.R`. [Golden vector report](docs/parity_report.md)

## Known limitations

- Coordinates must be finite and at most `2^40` in absolute value. Dimensions are capped at 65,536.
- Caches belong to the current R session. Serialize the sampler and coordinates if you need to rebuild a cache later.
- The ideal formulas apply to the base ensemble under the stated assumptions. Ridge and octave transforms change the statistics, and seeded finite experiments have sampling uncertainty.
- The fixed-rank diffuse and hybrid law identification for Quaternion and Octonion remains open. See the [functional limits vignette](vignettes/fgn-06-functional-limits.Rmd) for the implemented scope.

## Research, documentation, citation and licensing

Use `citation("factorizednoise")` or [CITATION.cff](CITATION.cff). The package is [MIT licensed](LICENSE), with [third-party notices](inst/THIRD_PARTY_NOTICES.md) for vendored dependencies.

[Procedural guide](docs/showcase/README.md) ? [Function reference](man) ? [Vignettes](vignettes)

[Research article](https://doi.org/10.5281/zenodo.25058208) · [Rust and Python source](https://github.com/menshikovs/factorized-noise) · [PyPI](https://pypi.org/project/factorized-noise/) · [crates.io](https://crates.io/crates/factorized-noise)

### AI-assisted development

ChatGPT and Codex assisted the original FGN research. Claude assisted development of the R package, and Codex assisted the scientific audit and publication preparation. The author is responsible for the package and its claims. The repository includes the scripts and checks used to verify results.
