# factorizednoise 0.1.0

## Final scientific audit

- Axial parity now reports the fixed-rank limit, phase-corrected asymptotic,
  finite approximation, and exact ideal ratio with historical fourth cumulants.
- Added stationary Gaussian and common-shift Gaussian-gradient control sampling
  on finite observation sets, with a reproducible covariance comparison.
- Added independent seed-and-shift measurements with bootstrap intervals across
  five dimensions. The release workflow checks all six built HTML vignettes.

Initial version.

* Native R bindings (extendr) to the Rust crate `factorized-noise` 0.1.0: `fgn_scalar()`, `fgn_quaternion()`,
  `fgn_octonion()`; single-point and batch evaluation of values and analytical gradients; incremental coordinate
  caches with reference semantics (`fgn_cache()`, `fgn_update()`, `fgn_update_batch()`, ...).
* Exact 64-bit seeds (strings), documented representations.
* Procedural helpers: fbm, ridged, turbulence, textures, heightmaps, volumes, slices of high-dimensional fields, loops.
* Scientific layer: ideal covariance and Axial Parity Law, empirical statistics, reproducible simulation studies and
  functional-limit simulators.
* Cross-language verification against the golden vectors of the Rust crate.
* Source distribution from GitHub. R-universe installation is pending.
