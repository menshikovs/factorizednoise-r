# Showcase verification

The eight R examples ran with factorizednoise 0.1.0 under R 4.6.1 (Windows x64), Plotly 4.12.1, jsonlite 2.0.0, ragg 1.5.2 and ImageMagick 7.1.2-34. The scripts checked array dimensions, finiteness and nonconstant sampled data. A second run reproduced all four standalone HTML files and both GIFs byte for byte.

| Output | Observed result |
|---|---|
| Terrain, planet, caves, clouds | Four 1440 × 864 PNG previews and four offline WebGL pages. Chrome loaded each from disk. Drag and wheel events changed each camera, and the pages fetched no external assets |
| High dimensions | 36 frames at 756 × 289, with both a 16D and a 128D field |
| Seamless texture | 40 frames at 480 × 390. The maximum absolute endpoint error was (3.33\times10^{-16}), below the (10^{-12}) check |
| Architecture and rank | 1260 × 440 PNGs with matched coordinates and color limits |
| Shiny | With Shiny 1.14.0, a server test verified that changing the third coordinate recalculated the 100 × 100 grid |

The PNG and GIF files decoded successfully. The README and gallery local link targets were checked. All non-installation R snippets in the README executed. The existing testthat suites passed against the installed package, covering API, caches, controls, golden fixtures, procedural functions, statistics and theory. The prior scientific gallery remains available in `docs/gallery`.

The showcase is contained in the existing repository-only `docs/` area. The README retains the scientific notes, citations, licensing and AI-development disclosure. The HTML gallery can be opened locally and is ready to be served under `docs/showcase/` when GitHub Pages is enabled by the owner.
