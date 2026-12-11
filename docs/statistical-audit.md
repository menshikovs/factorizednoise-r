# Axial parity and Gaussian controls

## Finite-dimensional comparison

Section 8.2 of the final article gives the exact conditional-covariance second moment in equation (7),
the ideal square-correlation ratio in equation (8), and the two-scale asymptotic expression in equation (9).
For a common shift at fixed rank, let `a = (1 + (-1)^m J)/(d R)` and
`q = a ((n - 1)^2 mu^2 + (n - 1) nu)/n^2`.
The four predictions are:

- Fixed-rank dimension limit `a`.
- Asymptotic with the phase term `a + nu/(2 mu^2 n)`. The remainder contains other terms of order
  `1/(R n)`, including the effects of the shared-axis count `n - 1` and the finite denominator.
- Finite approximation `(nu/n + 2 q)/(2 mu^2 + 3 nu/n)`, with both conditional cumulants set to zero.
- Exact ideal ratio `(nu/n + 2 q + kappa_xy)/(2 mu^2 + 3 nu/n + kappa_xx)`
  for the original marked input law.

At Scalar rank one, `n = 12` and even lag, the finite approximation is 0.7481232999 by independent
adaptive phase integration. The cumulants bring the ideal ratio to 0.7424249087. In comparison,
the fixed-rank limit is 0.8758961531 and the asymptotic expression with phase is 0.9094487107.
The two finite values are inside the new pointwise 95% interval. [Final article](https://doi.org/10.5281/zenodo.25058208)

For Scalar, set `rho = (-1)^m J`, `eta = 2 J - 1` and `c4 = integral chi(s)^4 ds` over the real line.
The fourth harmonics of the independent unmarked factors yield
`kappa_xx = c4 (eta^(n - 1) - 3)/(2 R n)` and
`kappa_xy = (n - 1)c4 (rho eta^(n - 2) - 2 - rho)/(2 R n^2)`.
Only `n - 1` axes can share marks at a far axial lag. The repository test integrates the
two-grade overlap and variance moments directly and recomputes the Scalar cumulants using
adaptive quadrature. The original research files `research/phase20_mathematical_audit.md`
and `research/phase22b_multiaxial_rank_audit.md` contain the fourth-moment derivations.
The historical exact mark and tensor checks were rerun with
`python/phase21d_verify.py`, `python/phase22b_multiaxial_check.py`, and
`python/phase22b_octonion_check.py`. Quaternion and Octonion use their own marked-law
cumulants from the Phase XX audit. The Octonion rank extension assumes independent ideal trees.

## Seeded measurements

The study draws 16,384 independently sampled 64-bit seeds with replacement and independent
common shifts per configuration. Within each draw the observations share the seed and shift.
The base point is `(0.5, ..., 0.5)`, the lag is on axis one, and each configuration has a separate
R RNG seed recorded in the CSV. The intervals are pointwise 95% percentile intervals from
999 bootstrap resamples of the paired squares. Run `Rscript inst/examples/gallery.R` against
the installed package to regenerate the CSV and the gallery.
[Full precision data](gallery/10_axial_parity.csv) ? [Figure](gallery/10_axial_parity.png)

| Dimension | Lag | Fixed-rank limit | Asymptotic with phase | Finite, cumulants omitted | Finite, exact ideal | Seeded | 95% interval |
|---:|---:|---:|---:|---:|---:|---:|:---|
| 8 | 2 | 0.8759 | 0.9262 | 0.6934 | 0.6836 | 0.6558 | [0.6324, 0.6757] |
| 12 | 2 | 0.8759 | 0.9094 | 0.7481 | 0.7424 | 0.7414 | [0.7234, 0.7590] |
| 32 | 2 | 0.8759 | 0.8885 | 0.8248 | 0.8233 | 0.8337 | [0.8184, 0.8473] |
| 128 | 2 | 0.8759 | 0.8790 | 0.8627 | 0.8625 | 0.8503 | [0.8359, 0.8653] |
| 512 | 2 | 0.8759 | 0.8767 | 0.8726 | 0.8725 | 0.8758 | [0.8613, 0.8876] |
| 8 | 3 | 0.1241 | 0.1744 | 0.1358 | 0.1147 | 0.1162 | [0.0933, 0.1390] |
| 12 | 3 | 0.1241 | 0.1577 | 0.1322 | 0.1168 | 0.1244 | [0.1023, 0.1463] |
| 32 | 3 | 0.1241 | 0.1367 | 0.1273 | 0.1208 | 0.1240 | [0.1021, 0.1473] |
| 128 | 3 | 0.1241 | 0.1272 | 0.1249 | 0.1232 | 0.1185 | [0.0977, 0.1378] |
| 512 | 3 | 0.1241 | 0.1249 | 0.1243 | 0.1239 | 0.1052 | [0.0859, 0.1248] |

The finite ideal prediction is inside nine of the ten pointwise intervals. At `n = 8` and lag 2,
the interval is [0.6324, 0.6757] and the exact ideal value is 0.6836. The ten intervals have no
simultaneous coverage guarantee. The cause of the residual at that configuration is unresolved.

## Gaussian controls

`fgn_gaussian_control()` samples centered Gaussian values on finite observation sets. The stationary
control factorizes the ideal covariance matrix once. The Gaussian-gradient control draws a common
lattice shift for each realization and factorizes that shift's conditional covariance. Both have
unconditional covariance `K_n`. At the far axial pairs their square correlations are 0 and
`nu/(2 n mu^2 + 3 nu)`, respectively. The covariance vignette runs a seeded comparison against
both controls.

For `m` observations in `n` dimensions the dense construction costs roughly `O(m^2 n)`,
plus `O(m^3)` per eigendecomposition and `O(m^2)` covariance storage. The API caps `m` at 512.
Eigenvalues within `64 * eps * m * max(abs(eigenvalues))` of zero are set to zero. A more negative
value raises an error. Repeated points and zero-variance observations can give singular kernels.
