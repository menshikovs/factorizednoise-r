mu <- fgn_constants()[["mu"]]

test_that("constants agree with the article and with independent integrate() references", {
  k <- fgn_constants()
  expect_equal(k[["J"]], 0.751792306139, tolerance = 1e-11)
  f <- function(t) 6 * t^5 - 15 * t^4 + 10 * t^3
  p0 <- function(t) (1 - f(t)) / sqrt((1 - f(t))^2 + f(t)^2)
  p1 <- function(t) f(t) / sqrt((1 - f(t))^2 + f(t)^2)
  H <- function(t) t^2 * p0(t)^2 + (1 - t)^2 * p1(t)^2
  mu_ref <- integrate(H, 0, 1, rel.tol = 1e-12)$value
  nu_ref <- integrate(function(t) (H(t) - mu_ref)^2, 0, 1, rel.tol = 1e-12)$value
  J_ref <- integrate(function(t) (p0(t)^2 - p1(t)^2)^2, 0, 1, rel.tol = 1e-12)$value
  d0 <- function(t) -30 * t^2 * (1 - t)^2 * f(t) / ((1 - f(t))^2 + f(t)^2)^1.5
  a_ref <- 2 * integrate(function(t) d0(t)^2, 0, 1, rel.tol = 1e-12)$value
  expect_equal(k[["mu"]], mu_ref, tolerance = 1e-11)
  expect_equal(k[["nu"]], nu_ref, tolerance = 1e-10)
  expect_equal(k[["J"]], J_ref, tolerance = 1e-11)
  expect_equal(k[["a_diff"]], a_ref, tolerance = 1e-9)
})

test_that("kernel identities", {
  expect_equal(fgn_kernels(0, "L"), 1, tolerance = 1e-12)       # psi has unit L2 norm
  expect_equal(fgn_kernels(0, "M"), mu, tolerance = 1e-12)
  expect_equal(fgn_kernels(c(-2, 2, 2.5, 5), "L"), rep(0, 4), tolerance = 1e-14)
  expect_equal(fgn_kernels(c(-2, 2, 3), "M"), rep(0, 3), tolerance = 1e-14)
  h <- c(0.1, 0.5, 1.3, 1.9)
  expect_equal(fgn_kernels(h, "L"), fgn_kernels(-h, "L"), tolerance = 1e-13)  # even
  s <- seq(0, 2, length.out = 401)[-401]
  expect_equal(mean(fgn_kernels(s, "H")), mu, tolerance = 1e-6)               # H integrates to mu over a period
  # L(h) by direct quadrature of psi
  Lq <- function(h) integrate(function(x) fgn_kernels(x, "psi") * fgn_kernels(x + h, "psi"), -3, 3,
                              rel.tol = 1e-10, subdivisions = 400)$value
  for (h in c(0.3, 1.1)) expect_equal(fgn_kernels(h, "L"), Lq(h), tolerance = 1e-7)
  expect_error(fgn_kernels(0, "nope"))
})

test_that("covariance: value, support, symmetry", {
  expect_equal(fgn_covariance(c(0, 0, 0)), mu, tolerance = 1e-12)
  expect_equal(fgn_covariance(c(2, 0, 0)), 0)
  expect_equal(fgn_covariance(c(0, -2.5, 0)), 0)
  h <- c(0.3, 1.1, 0.7)
  expect_equal(fgn_covariance(h), fgn_covariance(-h), tolerance = 1e-13)
  expect_equal(fgn_covariance(h), fgn_covariance(h[c(2, 3, 1)]), tolerance = 1e-13)
  expect_lt(abs(fgn_covariance(h)), mu)
  expect_error(fgn_covariance(c(NA, 1)))
  expect_error(fgn_covariance(numeric(0)))
})

test_that("phase-conditional covariance averages to the stationary one", {
  x <- c(0.2, 0.9); h <- c(0.4, 1.1)
  grid <- (seq_len(120) - 0.5) / 60
  acc <- 0
  for (u1 in grid) for (u2 in grid) acc <- acc + fgn_covariance(h, x = x, phase = c(u1, u2), type = "phase")
  expect_equal(acc / length(grid)^2, fgn_covariance(h), tolerance = 2e-4)
  expect_equal(fgn_covariance(c(0, 0), x = x, phase = c(0.3, 0.8), type = "phase"),
               fgn_covariance(c(0, 0), x = x, phase = c(0.3, 0.8), type = "phase"))
})

test_that("axial parity: formulas, regimes and rejections", {
  const <- fgn_constants()
  p <- fgn_axial_parity(2, 12, 1, "scalar")
  expect_equal(p$leading, (1 + const[["J"]]) / 2 + const[["nu"]] / (2 * mu^2 * 12), tolerance = 1e-12)
  q <- fgn_axial_parity(3, 12, 1, "scalar")
  expect_equal(q$leading, (1 - const[["J"]]) / 2 + const[["nu"]] / (2 * mu^2 * 12), tolerance = 1e-12)
  expect_gt(p$leading, q$leading)
  expect_equal(fgn_axial_parity(-2, 12, 1, "scalar")$leading, p$leading)
  expect_equal(fgn_axial_parity(2, 12, 4, "quaternion")$leading,
               (1 + const[["J"]]) / 16 + const[["nu"]] / (2 * mu^2 * 12), tolerance = 1e-12)
  expect_error(fgn_axial_parity(1, 12, 1, "scalar"))
  expect_error(fgn_axial_parity(0, 12, 1, "scalar"))
  expect_error(fgn_axial_parity(2.5, 12, 1, "scalar"))
  expect_error(fgn_axial_parity(NA, 12, 1, "scalar"))
  expect_error(fgn_axial_parity(2, 1, 1, "scalar"))
  expect_error(fgn_axial_parity(2, 12, 0, "scalar"))
  expect_output(print(p), "Axial Parity")
  big <- fgn_axial_parity(2, 1e6, 1, "scalar")$leading
  expect_equal(big, (1 + const[["J"]]) / 2, tolerance = 1e-5)
  expect_equal(fgn_axial_parity(2, 12, 4, "scalar", shift = "independent")$leading <
                 fgn_axial_parity(2, 12, 4, "scalar", shift = "common")$leading, TRUE)
})

test_that("energy law", {
  e <- fgn_energy_law(3, "scalar")
  expect_equal(e$mean, mu, tolerance = 1e-12)
  expect_equal(e$variance, 2 * mu^2 / (2 * 3), tolerance = 1e-12)
  expect_equal(fgn_energy_law(1, "octonion")$variance, 2 * mu^2 / 8, tolerance = 1e-12)
})

test_that("finite axial prediction agrees with independent phase integration", {
  # Use adaptive quadrature and the two-grade overlap for the shared axes.
  n <- 12
  weights <- function(t) {
    fade <- t^3 * (10 + t * (-15 + 6 * t))
    (1 - fade)^2 / ((1 - fade)^2 + fade^2)
  }
  phase_mean <- function(fun) integrate(fun, 0, 1, rel.tol = 1e-12)$value
  v <- function(t) t^2 * weights(t) + (1 - t)^2 * (1 - weights(t))
  mu <- phase_mean(v)
  v2 <- phase_mean(function(t) v(t)^2)
  shared_second <- ((n - 1) * v2 + (n - 1) * (n - 2) * mu^2) / n^2
  total_second <- (n * v2 + n * (n - 1) * mu^2) / n^2
  overlap <- phase_mean(function(t) weights(t)^2 + (1 - weights(t))^2)
  numerator <- total_second - mu^2 + 2 * overlap * shared_second
  denominator <- 3 * total_second - mu^2
  predicted <- fgn_axial_parity(2, n)
  expect_equal(predicted$ratio_without_cumulants, numerator / denominator, tolerance = 1e-12)
  expect_equal(predicted$leading_asymptotic, overlap, tolerance = 1e-12)

  # Average the fourth harmonic of the unmarked factors and the fourth
  # powers of the two displacement-weighted mark coefficients.
  harmonic <- phase_mean(function(t) 1 - 8 * weights(t) * (1 - weights(t)))
  c4 <- phase_mean(function(t) (t^2 * weights(t))^2 + ((1 - t)^2 * (1 - weights(t)))^2)
  rho <- 2 * overlap - 1
  diagonal <- c4 / n * (harmonic^(n - 1) / 2 - 1.5)
  mixed <- (n - 1) * c4 / n^2 * (rho * (harmonic^(n - 2) - 1) / 2 - 1)
  expect_equal(predicted$ratio_exact, (numerator + mixed) / (denominator + diagonal), tolerance = 1e-12)
  expect_true(is.na(fgn_axial_parity(2, n, d = 3)$ratio_exact))
})
