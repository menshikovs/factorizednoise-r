# Procedural generation showcase

[Open the gallery](index.html). Each interactive scene is a standalone HTML file with Plotly.js embedded. Open the file in a WebGL-enabled browser, drag to rotate, and scroll to zoom. The optional Shiny app recalculates the field when its controls change.

## Reproduce from the repository root

Install [factorizednoise](../../README.md#install-from-github) first. The visualization packages are optional and are used by these repository examples.

```r
install.packages(c("plotly", "jsonlite", "ragg"))
```

Install [ImageMagick](https://imagemagick.org/script/download.php) and put `magick` on PATH for the two GIFs. Then run:

```sh
Rscript docs/showcase/examples/run.R all
```

The runner accepts one scene name in place of `all` and an optional second argument for the output directory.

| Scene name | Script | Method | Optional tools |
|---|---|---|---|
| `terrain` | [interactive-terrain.R](examples/interactive-terrain.R) | Rank-four Scalar FGN, six ridged octaves on a 176 × 176 fixed slice, with an authored mountain envelope and water level | Plotly, jsonlite |
| `planet` | [procedural-planet.R](examples/procedural-planet.R) | Cartesian 3D FGN on a connected sphere mesh. Wrapped faces and shared pole vertices avoid texture-coordinate seams | Plotly, jsonlite |
| `caves` | [procedural-caves.R](examples/procedural-caves.R) | Four octaves perturb branching tunnels and chambers in a 67 × 45 × 35 grid. Plotly extracts a near-zero isosurface. Positive density represents rock | Plotly, jsonlite |
| `clouds` | [volumetric-clouds.R](examples/volumetric-clouds.R) | Five octaves within a lobe envelope on a 57 × 39 × 29 grid. Plotly composites translucent isovalues from that volume | Plotly, jsonlite |
| `high_dimensions` | [high-dimensional-fields.R](examples/high-dimensional-fields.R) | 36 frames of 16D and 128D slices. Axes 1 and 2 form the view, and the final two axes trace a circle | ragg, ImageMagick |
| `seamless` | [seamless-animation.R](examples/seamless-animation.R) | 40 samples of a closed input path through a 6D field. Verifies the two endpoints numerically | ragg, ImageMagick |
| `architectures` | [architecture-comparison.R](examples/architecture-comparison.R) | Rank-one Scalar, Quaternion and Octonion Tree on identical 8D points | ragg |
| `ranks` | [rank-comparison.R](examples/rank-comparison.R) | Scalar ranks 1, 4 and 16 on the same points | ragg |

Both comparisons use seed 2026, spacing 0.028 and display limits of `[-0.55, 0.55]` without per-panel range fitting. Colors saturate outside the limits. Rank adds computation and averages the ideal independent contributions. These examples show individual seeded fields at matched settings.

### Regenerate the four 3D thumbnails

The HTML files contain the full scene. To reproduce the 1440 × 864 preview images and verify offline rendering and camera input, install the optional Python `websocket-client` package and use a Chromium-family browser:

```sh
python docs/showcase/examples/capture-previews.py --browser /path/to/chrome
```

### Regenerate terrain live

```r
install.packages("shiny")
```

```sh
Rscript docs/showcase/examples/shiny-terrain.R
```

### Scientific examples

The [existing scientific figures](../gallery) and [statistical audit](../statistical-audit.md) document covariance, the Axial Parity Law, spatial energy, functional limits and Gaussian controls. Regenerate those comparisons separately with [the installed gallery script](../../inst/examples/gallery.R). The artistic scenes use octave sums, remappings and geometry envelopes in addition to the base noise.

The interactive pages embed Plotly.js under its [MIT license](PLOTLY-LICENSE).
