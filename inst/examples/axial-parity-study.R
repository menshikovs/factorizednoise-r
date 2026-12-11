# Reproduce the independent seeded experiment used in gallery panel 10.
# Each configuration has its own RNG seed and draws fresh u64 seeds and shifts.
axial_parity_audit <- function(B = 16384L, bootstrap = 999L) {
  design <- expand.grid(n = c(8L, 12L, 32L, 128L, 512L), lag = c(2L, 3L))
  sampler <- fgn_scalar(0, rank = 1)
  rows <- lapply(seq_len(nrow(design)), function(i) {
    n <- design$n[i]
    lag <- design$lag[i]
    rng_seed <- 20261211L + i
    set.seed(rng_seed, kind = "Mersenne-Twister", normal.kind = "Inversion", sample.kind = "Rejection")
    words <- matrix(sample.int(65536L, 4L * B, replace = TRUE) - 1L, ncol = 4L)
    seeds <- sprintf("0x%04x%04x%04x%04x", words[, 1L], words[, 2L], words[, 3L], words[, 4L])
    squares <- vapply(seeds, function(seed) {
      x <- 0.5 + runif(n, 0, 2)
      y <- x
      y[1L] <- y[1L] + lag
      fgn_sample_batch(fgn_with_seed(sampler, seed), rbind(x, y))^2
    }, numeric(2))
    x2 <- squares[1L, ]
    y2 <- squares[2L, ]
    interval <- quantile(replicate(bootstrap, {
      pair <- sample.int(B, B, replace = TRUE)
      cor(x2[pair], y2[pair])
    }), c(0.025, 0.975), names = FALSE)
    ideal <- fgn_axial_parity(lag, n)
    data.frame(n, lag, B, bootstrap, rng_seed,
               leading_asymptotic = ideal$leading_asymptotic,
               asymptotic_with_phase = ideal$asymptotic_with_phase,
               finite_without_cumulants = ideal$ratio_without_cumulants,
               finite_exact = ideal$ratio_exact,
               measured = cor(x2, y2), lower = interval[1L], upper = interval[2L])
  })
  do.call(rbind, rows)
}
