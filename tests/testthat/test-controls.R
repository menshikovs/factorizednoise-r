test_that("controls handle singular kernels, separate their laws, and restore the RNG", {
  points <- rbind(c(0, 0), c(0, 0), c(2, 0))
  set.seed(389)
  state <- .Random.seed
  stationary <- fgn_gaussian_control(points, B = 6000, rng_seed = 711)
  gradient <- fgn_gaussian_control(points, "gaussian_gradient", B = 6000, rng_seed = 712)
  expect_identical(.Random.seed, state)
  for (draws in list(stationary, gradient)) {
    expect_equal(draws[, 1L], draws[, 2L], tolerance = 1e-12)
    expect_lt(abs(cov(draws)[1L, 3L]), 0.008)
    expect_lt(abs(var(draws[, 1L]) - fgn_constants()[["mu"]]), 0.01)
  }
  expect_lt(abs(cor(stationary^2)[1L, 3L]), 0.07)
  k <- fgn_constants()
  theory <- k[["nu"]] / (4 * k[["mu"]]^2 + 3 * k[["nu"]])
  expect_lt(abs(cor(gradient^2)[1L, 3L] - theory), 0.07)
  expect_identical(fgn_gaussian_control(matrix(0, 0, 2), B = 1), matrix(0, 1, 0))
  expect_error(fgn_gaussian_control(matrix(NA_real_, 1, 1)), "finite points")
  expect_error(fgn_gaussian_control(matrix(0, 513, 1)), "512")
  expect_error(factorizednoise:::gaussian_factor(matrix(c(1, 2, 2, 1), 2)),
               "positive semidefinite")
})
