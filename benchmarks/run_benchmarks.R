# Benchmarks for factorizednoise. Raw timings and environment metadata are written to benchmarks/results/.
#   Rscript benchmarks/run_benchmarks.R [reps]
# Timings are wall-clock seconds measured with bench::hires_time(); every repetition is kept (nothing is averaged
# away). Results describe THIS machine, THIS build; they are not a universal performance claim.
suppressMessages({ library(factorizednoise); library(jsonlite) })
args <- commandArgs(trailingOnly = TRUE)
reps <- if (length(args)) as.integer(args[[1]]) else 7L
outdir <- "benchmarks/results"; dir.create(outdir, showWarnings = FALSE, recursive = TRUE)
now <- function() as.numeric(bench::hires_time())
rows <- list()
record <- function(group, op, model, rank, dim, n, expr_fun, inner = 1L) {
  message(format(Sys.time(), "%H:%M:%S"), " ", group, "/", op, " ", model, " r", rank, " d", dim)
  expr_fun()                                  # warm up
  for (r in seq_len(reps)) {
    t0 <- now(); for (i in seq_len(inner)) expr_fun(); t1 <- now()
    rows[[length(rows) + 1L]] <<- data.frame(group, op, model, rank, dim, n, inner, rep = r, seconds = t1 - t0)
  }
}
dims <- c(2, 3, 8, 32, 128, 512)
set.seed(1)
configs <- list(list("scalar", 1), list("scalar", 4), list("quaternion", 1), list("quaternion", 4), list("octonion", 1))
mk <- function(model, rank) switch(model, scalar = fgn_scalar(1, rank), quaternion = fgn_quaternion(1, rank), octonion = fgn_octonion(1))

for (cfg in configs) for (d in dims) {
  model <- cfg[[1]]; rank <- cfg[[2]]; nz <- mk(model, rank)
  p <- runif(d, 0, 10)
  record("single", "sample", model, rank, d, 1, function() fgn_sample(nz, p), inner = 200L)
  record("single", "value_gradient", model, rank, d, 1, function() fgn_value_gradient(nz, p), inner = 200L)
  nb <- if (d >= 128) 400L else 2000L
  m <- matrix(runif(nb * d, 0, 10), nb, d)
  record("batch", "sample_batch", model, rank, d, nb, function() fgn_sample_batch(nz, m))
  record("batch", "value_gradient_batch", model, rank, d, nb, function() fgn_value_gradient_batch(nz, m))
  record("cache", "create", model, rank, d, 1, function() fgn_cache(nz, p), inner = 20L)
  cache <- fgn_cache(nz, p)
  ax <- sample.int(d, 200, replace = TRUE); vals <- runif(200, 0, 10)
  record("cache", "update_x200", model, rank, d, 200, function() for (i in 1:200) fgn_update(cache, ax[i], vals[i]))
  record("cache", "update_batch_200", model, rank, d, 200, function() fgn_update_batch(cache, ax, vals))
  record("cache", "full_resample_x200", model, rank, d, 200, function() for (i in 1:200) fgn_sample(nz, p))
}
# procedural grids (scalar rank 4, quaternion rank 4)
for (cfg in list(list("scalar", 4), list("quaternion", 4))) for (d in dims) {
  nz <- mk(cfg[[1]], cfg[[2]])
  record("procedural", "texture_128x128", cfg[[1]], cfg[[2]], d, 16384, function() fgn_texture(nz, 128, 128, dimension = max(d, 2)))
  if (d >= 3) record("procedural", "volume_24x24x24", cfg[[1]], cfg[[2]], d, 13824, function() fgn_volume(nz, 24, 24, 24, dimension = d))
}
# native-call overhead, measured separately
nz <- fgn_scalar(1, 1); p2 <- c(0.3, 0.4)
record("overhead", "native_limits_noop", NA, NA, NA, 1, function() fgn_limits(), inner = 2000L)
record("overhead", "fgn_sample_dim2_validated", "scalar", 1, 2, 1, function() fgn_sample(nz, p2), inner = 2000L)
record("overhead", "native_sample_dim2_unvalidated", "scalar", 1, 2, 1, function() factorizednoise:::native_sample("scalar", "1", 1L, p2), inner = 2000L)
for (n in c(1, 10, 100, 1e3, 1e4, 1e5)) {
  m <- matrix(runif(n * 2, 0, 10), n, 2)
  record("overhead", "batch_dim2", "scalar", 1, 2, n, function() fgn_sample_batch(nz, m))
}
record("overhead", "R_loop_1e4_single_calls", "scalar", 1, 2, 1e4, function() for (i in 1:1e4) fgn_sample(nz, p2))
# ambient comparison (dimensions 2 and 3 only: ambient generates perlin/simplex noise up to 4D; the algorithms
# differ, so this compares throughput of producing N noise values, nothing about quality)
if (requireNamespace("ambient", quietly = TRUE)) {
  N <- 1e5
  for (d in 2:3) {
    pts <- matrix(runif(N * d, 0, 100), N, d)
    for (rank in c(1, 4)) { s <- fgn_scalar(1, rank)
      record("ambient", paste0("fgn_scalar_rank", rank), "scalar", rank, d, N, function() fgn_sample_batch(s, pts)) }
    cols <- lapply(seq_len(d), function(j) pts[, j])
    record("ambient", "ambient_gen_perlin", "ambient", NA, d, N, function() do.call(ambient::gen_perlin, c(cols, list(frequency = 1, seed = 1))))
    record("ambient", "ambient_gen_simplex", "ambient", NA, d, N, function() do.call(ambient::gen_simplex, c(cols, list(frequency = 1, seed = 1))))
  }
}
res <- do.call(rbind, rows)
write.csv(res, file.path(outdir, "raw_timings.csv"), row.names = FALSE)
env <- list(
  date = format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"),
  R = R.version.string, platform = R.version$platform,
  os = utils::sessionInfo()$running,
  cpu = Sys.getenv("PROCESSOR_IDENTIFIER", NA),
  cores = parallel::detectCores(),
  package = as.character(packageVersion("factorizednoise")),
  ambient = if (requireNamespace("ambient", quietly = TRUE)) as.character(packageVersion("ambient")) else NA,
  reps = reps, timer = "bench::hires_time (wall clock, seconds)",
  note = "per-row seconds = seconds / inner / n. Measured on one machine; not a universal claim.")
write_json(env, file.path(outdir, "environment.json"), auto_unbox = TRUE, pretty = TRUE)
source("benchmarks/summarize.R")
