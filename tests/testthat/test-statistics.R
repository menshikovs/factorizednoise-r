test_that("ensembles are reproducible, restore the RNG and respect shift modes", {
  n <- fgn_scalar(3, 2)
  p <- rbind(c(0, 0), c(1, 0.5))
  set.seed(99); before <- runif(1); set.seed(99)
  a <- fgn_ensemble(n, p, 50, rng_seed = 1)
  expect_identical(runif(1), before)                 # global RNG stream untouched
  expect_identical(a, fgn_ensemble(n, p, 50, rng_seed = 1))
  expect_false(identical(a, fgn_ensemble(n, p, 50, rng_seed = 2)))
  expect_identical(dim(a), c(50L, 2L))
  none <- fgn_ensemble(n, p, 5, shift = "none")
  expect_identical(none[1, ], fgn_sample_batch(fgn_with_seed(n, 3), p))
  ind <- fgn_ensemble(n, p, 20, shift = "independent", rng_seed = 1)
  expect_identical(dim(ind), c(20L, 2L))
  expect_error(fgn_ensemble(n, p, 0))
  expect_error(fgn_ensemble(n, p, 5, shift = "x"))
})

test_that("empirical covariance is consistent with the stationary kernel (within Monte-Carlo error)", {
  n <- fgn_scalar(7, 2)
  lags <- rbind(c(0, 0, 0), c(0.5, 0, 0), c(1, 0.5, 0), c(2, 0, 0))
  r <- fgn_empirical_covariance(n, lags, B = 4000, rng_seed = 11)
  expect_identical(nrow(r), 4L)
  z <- abs(r$cov - r$theory) / r$se
  expect_true(all(z < 5))                           # generous: avoids a flaky test
  expect_true(all(c("cov", "se", "theory", "h1") %in% names(r)))
})

test_that("square correlation returns estimate, interval and the ideal prediction", {
  n <- fgn_scalar(11)
  r <- fgn_square_correlation(n, n = 6, lag = 2, B = 600, bootstrap = 49, rng_seed = 3)
  expect_gte(r$ci[2], r$ci[1])
  expect_s3_class(r$prediction, "fgn_parity")
  expect_gt(r$estimate, -1); expect_lt(r$estimate, 1)
  expect_identical(r, fgn_square_correlation(n, n = 6, lag = 2, B = 600, bootstrap = 49, rng_seed = 3))
  expect_null(fgn_square_correlation(n, n = 6, lag = 2, B = 50, bootstrap = 0, rng_seed = 3)$ci)
  expect_error(fgn_square_correlation(n, n = 6, lag = 1, B = 50))
  expect_error(fgn_square_correlation(n, n = 6, lag = 2, axis = 7, B = 50))
})

test_that("variogram: ensemble matches theory statistically, spatial is labelled as single-realization", {
  n <- fgn_scalar(5, 2)
  v <- fgn_variogram(n, n = 3, distances = c(0, 0.5, 1, 2), B = 3000, rng_seed = 1)
  expect_equal(v$gamma[1], 0)
  expect_equal(v$gamma, v$theory, tolerance = 0.15)
  s <- fgn_variogram(n, n = 3, distances = c(0.25, 1), type = "spatial", points = 300)
  expect_false("theory" %in% names(s))
  expect_true(all(s$gamma >= 0))
  expect_error(fgn_variogram(n, n = 3, distances = -1))
})

test_that("energy: ensemble mean near mu, one value per realization", {
  n <- fgn_scalar(9, 2)
  e <- fgn_energy(n, n = 10, B = 60, points = 300, rng_seed = 2)
  expect_length(e, 60L)
  expect_true(all(e > 0))
  expect_lt(abs(mean(e) - fgn_constants()[["mu"]]) / (sd(e) / sqrt(60)), 5)
  expect_identical(e, fgn_energy(n, n = 10, B = 60, points = 300, rng_seed = 2))
})

test_that("parity study table", {
  tab <- fgn_parity_study(models = c("scalar", "octonion"), ranks = c(1, 2), n = 5, lags = 2:3, B = 100,
                          bootstrap = 0, rng_seed = 1)
  expect_false(any(tab$model == "octonion" & tab$rank != 1))
  expect_true(all(c("measured", "leading", "exact_no_cumulants") %in% names(tab)))
})

test_that("limit simulators: shapes, reproducibility, marginal variance mu", {
  z <- seq(0, 4, length.out = 41)
  a <- fgn_limit_axial(z, R = 2, B = 4, rng_seed = 1)
  expect_identical(a, fgn_limit_axial(z, R = 2, B = 4, rng_seed = 1))
  expect_identical(dim(a), c(4L, 41L))
  mu <- fgn_constants()[["mu"]]
  for (model in c("scalar", "octonion")) {
    d <- fgn_limit_axial(0.3, R = 2, model = model, B = 6000, rng_seed = 2)
    expect_equal(var(d[, 1]), mu, tolerance = 0.1)
  }
  expect_identical(dim(fgn_limit_hybrid(z, R = 2, B = 3, rng_seed = 1)), c(3L, 41L))
  h <- fgn_limit_hybrid(z[1], R = 3, B = 4000, rng_seed = 3)
  expect_equal(var(h[, 1]), mu, tolerance = 0.15)
  expect_error(fgn_limit_hybrid(z, Sigma = matrix(c(1, 2, 2, 1), 2)))
  c1 <- fgn_limit_joint(z, retained = 1, shift = "common", B = 2, rng_seed = 1)
  i1 <- fgn_limit_joint(z, retained = 1, shift = "independent", B = 2, rng_seed = 1)
  expect_identical(dim(c1), c(2L, 41L)); expect_identical(dim(i1), c(2L, 41L))
  expect_false(is.null(attr(c1, "phase")))
  expect_error(fgn_limit_joint(seq(0, 1, length.out = 1600)))
  expect_error(fgn_limit_axial(z, R = 0))
})
