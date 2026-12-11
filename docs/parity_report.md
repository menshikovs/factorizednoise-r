# Cross-language numerical parity report

Reference: `crates/factorized-noise/tests/data/golden_v2.json` of the FGN repository (SHA-256
`d27cad5d0f7b3ed6162fc373fed0c32ad80093ca4e84b92f9b71e6dcdfccb426`), copied unchanged to `inst/extdata/`.
Contents: 820 single-point cases (scalar rank 1/2/3/4/7/16/100, quaternion rank 1/2/3/4/7/16/100, octonion; dimensions up to
129; boundary and extreme valid coordinates; seeds including 0 and the top of the u64 range) and 12 cache sequences
(400 edits each, with checkpoints). Tests: `tests/testthat/test-golden.R`.

Local result (Windows 11 x86-64, R 4.6.1, Rtools45, Rust stable 1.100.1, target `x86_64-pc-windows-gnu`):

| Check | Result |
|---|---|
| value, `fgn_sample`, gradient (all 820 cases, tolerance 1e-12) | pass |
| batch values / gradients / both vs golden, row order, dims | pass |
| 12 cache sequences, one-based axes, all checkpoints | pass |
| strict bitwise (`FGN_STRICT_BITS=1`), scalar and octonion | **bit-identical** (0 of 491 differ) |
| strict bitwise, quaternion | not bit-identical: 174 of 329 differ, max abs difference 1.44e-15; within the 1e-12 contract |
| known value `ScalarNoise(42,4).sample([0.137,0.271,0.419])` | 0.2768263850384108, equal to the Python/Rust packages |

The quaternion differences are expected: the quaternion model uses libm trigonometry; the golden vectors come from an
MSVC build while the R package on Windows is linked with the MinGW (`windows-gnu`) toolchain. Tolerances were not loosened
(1e-12 is the existing documented contract). Other platforms are verified only by the CI workflows
(`R-CMD-check.yml`, `strict-bits.yml`); results exist only if those have run (see `FINAL_REPORT.md`).
