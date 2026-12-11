# Benchmark results (this machine, this build)

Raw repetitions: `results/raw_timings.csv` (1960 timings, every repetition kept). Medians/min/max and per-item
microseconds: `results/summary.csv`. Environment: `results/environment.json` (Windows 11 x64, 20 logical cores, R 4.6.1,
package 0.1.0, ambient 1.0.3, 7 repetitions + 1 warm-up, wall-clock `bench::hires_time()`).
Reproduce: `Rscript benchmarks/run_benchmarks.R` (then `benchmarks/summarize.R` is applied automatically).
Single machine, single run, one thread: **no universal performance claim is made.**

## Findings (per-item times are medians, scalar rank 4 unless noted)

| Quantity | d=2 | d=8 | d=32 | d=128 | d=512 |
|---|---|---|---|---|---|
| `fgn_sample()` single call, R-level (us) | 9.9 | 10.7 | 13.2 | 22.5 | 57.4 |
| `fgn_sample_batch()` per row (us) | 0.22 | 0.79 | 3.2 | 12.7 | 50.9 |
| `fgn_cache()` creation (us) | 21.4 | 23.1 | 25.4 | 38.5 | 85.7 |
| `fgn_update()` one coordinate, R-level (us) | 9.6 | 10.4 | 9.8 | 9.4 | 8.5 |
| `fgn_update_batch()` per edit (us) | 0.55 | 0.57 | 0.50 | 0.43 | 0.21 |
| full re-evaluation `fgn_sample()` (us) | 10.4 | 10.2 | 13.1 | 22.2 | 56.4 |
| texture 128x128 per pixel (us) | 0.71 | 1.8 | 6.6 | 25.5 | 102 |

* Cost grows roughly linearly with dimension (batch rows: 0.79 -> 50.9 us from d=8 to d=512), consistent with the
  linear-cost design; this is a measurement, not a proof.
* Incremental update cost is flat in dimension (about 9 us per R call, dominated by R-level overhead), while full
  re-evaluation grows with dimension. The advantage of a cache therefore appears from roughly d >= 128 for
  single-call updates (22 us vs 9 us at d=128; 56 us vs 9 us at d=512) and earlier when edits are batched.
* The overhead group measures about 22 us for the validated single-point R API at d=2 and about 3 us
  for the internal R-to-native entry point. The latter still includes the call boundary and kernel computation.
  A one-point batch takes about 41 us, while a batch of 10^4 rows costs about 0.13 us per row.
  Batching amortizes call, validation and allocation costs. Per-row batch measurements also include data handling.
* Quaternion is the slowest architecture at high dimension (single sample d=512: about 1.57 ms at rank 4 vs 57 us
  scalar rank 4); octonion rank 1 is 136 us there.

## Comparison with `ambient` (dimensions 2 and 3 only)

`ambient` 1.0.3 `gen_perlin()` / `gen_simplex()` accept up to four coordinates, so only d = 2, 3 are comparable, and the
algorithms (and noise statistics) differ. Producing 10^5 values:

| | d=2 (us/value) | d=3 |
|---|---|---|
| ambient `gen_perlin` | 0.011 | 0.021 |
| ambient `gen_simplex` | 0.028 | 0.050 |
| factorizednoise scalar rank 1 | 0.138 | 0.201 |
| factorizednoise scalar rank 4 | 0.411 | 0.602 |

`ambient` is approximately ten times faster on the measured low-dimensional
workloads, as an order-of-magnitude summary. The specific ratio varies by
architecture, rank and routine (for example, about 9.4–12.0x for the measured
Perlin versus Scalar rank-one rows). The study measures FGN scaling separately
in higher dimensions. It contains no equivalent high-dimensional ambient
operation and supports no universal high-dimensional performance ranking.
