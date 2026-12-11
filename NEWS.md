# factorizednoise 0.1.0

First release.

* Native R bindings (extendr) to the Rust crate `factorized-noise` 0.1.0: `fgn_scalar()`, `fgn_quaternion()`,
  `fgn_octonion()`; single-point and batch evaluation of values and analytical gradients; incremental coordinate
  caches with reference semantics (`fgn_cache()`, `fgn_update()`, `fgn_update_batch()`, ...).
* Exact 64-bit seeds (strings), documented representations.
* Procedural helpers: fbm, ridged, turbulence, textures, heightmaps, volumes, slices of high-dimensional fields, loops.
* Scientific layer: ideal covariance and Axial Parity Law, empirical statistics, reproducible simulation studies and
  functional-limit simulators.
* Cross-language verification against the golden vectors of the Rust crate.
* Distribution: GitHub and R-universe. Not submitted to CRAN.
