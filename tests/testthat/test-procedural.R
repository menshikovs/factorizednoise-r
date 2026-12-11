noise <- fgn_scalar(13, 2)
set.seed(4)
pts <- matrix(runif(40 * 3, 0, 5), 40, 3)

test_that("one octave equals the base field; defaults are not rescaled", {
  expect_identical(fgn_fbm(noise, pts, octaves = 1), fgn_sample_batch(noise, pts))
  expect_identical(fgn_turbulence(noise, pts, octaves = 1), abs(fgn_sample_batch(noise, pts)))
})

test_that("octave sums follow the documented formula", {
  s1 <- fgn_with_seed(noise, native_octave_seed(fgn_seed(noise), 1))
  want <- fgn_sample_batch(noise, pts) + 0.5 * fgn_sample_batch(s1, pts * 2)
  expect_equal(fgn_fbm(noise, pts, octaves = 2), want, tolerance = 1e-14)
  same <- fgn_sample_batch(noise, pts) + 0.5 * fgn_sample_batch(noise, pts * 2)
  expect_equal(fgn_fbm(noise, pts, octaves = 2, independent_octaves = FALSE), same, tolerance = 1e-14)
  fa <- pts; fa[, 2] <- fa[, 2] * 2
  want_fa <- fgn_sample_batch(noise, pts) + 0.5 * fgn_sample_batch(s1, fa)
  expect_equal(fgn_fbm(noise, pts, octaves = 2, frequency_axes = 2), want_fa, tolerance = 1e-14)
})

test_that("normalization and ridge transform", {
  raw <- fgn_fbm(noise, pts, octaves = 3)
  expect_equal(fgn_fbm(noise, pts, octaves = 3, normalization = "sum"), raw / 1.75, tolerance = 1e-14)
  expect_equal(fgn_fbm(noise, pts, octaves = 3, normalization = "rms"), raw / sqrt(1 + 0.25 + 0.0625),
               tolerance = 1e-14)
  v <- fgn_sample_batch(noise, pts)
  expect_equal(fgn_ridged(noise, pts, octaves = 1), pmax(1 - 1.75 * abs(v), 0)^2, tolerance = 1e-14)
  expect_error(fgn_fbm(noise, pts, normalization = "x"))
  expect_error(fgn_fbm(noise, pts, octaves = 0))
  expect_error(fgn_fbm(noise, pts, octaves = 65))
  expect_error(fgn_fbm(noise, pts, lacunarity = 0))
  expect_error(fgn_fbm(noise, pts, gain = -1))
  expect_error(fgn_fbm(noise, pts, frequency_axes = 4))
})

test_that("seed derivation wraps modulo 2^64 exactly", {
  expect_identical(native_octave_seed("0", 1), "11400714819323198485")
  expect_identical(native_octave_seed("18446744073709551615", 1), "11400714819323198484")
  expect_identical(native_octave_seed("5", 0), "5")
})

test_that("heightmap geometry: matrix[row = axes[2], col = axes[1]], Python conventions", {
  m <- fgn_heightmap(noise, width = 5, height = 3, scale = 0.3, dimension = 3, fixed = c("3" = 0.5))
  expect_identical(dim(m), c(3L, 5L))
  for (i in c(1, 5)) for (j in c(1, 3)) {
    expect_equal(m[j, i], fgn_sample(noise, c((i - 1) * 0.3, (j - 1) * 0.3, 0.5)), tolerance = 1e-14)
  }
  m2 <- fgn_heightmap(noise, 5, 3, scale = 0.3, dimension = 3, axes = c(2, 1), fixed = c("3" = 0.5))
  expect_equal(m2[1, 5], fgn_sample(noise, c(0, 4 * 0.3, 0.5)), tolerance = 1e-14)
  mo <- fgn_heightmap(noise, 2, 2, scale = 0.3, dimension = 3, origin = c(1, 2), fixed = c("3" = 0.5))
  expect_equal(mo[1, 1], fgn_sample(noise, c(1, 2, 0.5)), tolerance = 1e-14)
})

test_that("texture is min-max normalized, constant fields are handled", {
  tex <- fgn_texture(noise, 16, 12, scale = 0.2, dimension = 3)
  expect_identical(dim(tex), c(12L, 16L))
  expect_equal(range(tex), c(0, 1))
  raw <- fgn_texture(noise, 16, 12, scale = 0.2, dimension = 3, normalize = "none")
  expect_equal(tex, (raw - min(raw)) / diff(range(raw)), tolerance = 1e-14)
  expect_false(anyNA(fgn_texture(noise, 1, 1, dimension = 3)))
})

test_that("volume and slice indexing", {
  v <- fgn_volume(noise, width = 4, height = 3, depth = 2, scale = 0.25, dimension = 4)
  expect_identical(dim(v), c(2L, 3L, 4L))
  expect_equal(v[2, 3, 4], fgn_sample(noise, c(3 * 0.25, 2 * 0.25, 1 * 0.25, 0.5)), tolerance = 1e-14)
  sl <- fgn_slice(noise, sizes = c(3, 2), axes = c(2, 4), spacing = 0.5, dimension = 4,
                  fixed = c("1" = 1, "3" = 2))
  expect_identical(dim(sl), c(3L, 2L))
  expect_equal(sl[3, 2], fgn_sample(noise, c(1, 1, 2, 0.5)), tolerance = 1e-14)
})

test_that("grids are independent of the block size", {
  a <- fgn_heightmap(noise, 40, 30, scale = 0.07, dimension = 5, octaves = 3)
  b <- fgn_heightmap(noise, 40, 30, scale = 0.07, dimension = 5, octaves = 3, block_bytes = 4096)
  expect_identical(a, b)
})

test_that("loops are seamless and use the time circle", {
  lp <- fgn_loop(noise, 6, 5, frames = 8, scale = 0.2, dimension = 4)
  expect_identical(dim(lp), c(5L, 6L, 8L))
  ang <- 2 * pi * 3 / 8
  frame3 <- fgn_heightmap(noise, 6, 5, scale = 0.2, dimension = 4,
                          fixed = c("3" = 0.33 * cos(ang), "4" = 0.33 * sin(ang)))
  expect_equal(lp[, , 4], frame3, tolerance = 1e-14)
  expect_identical(fgn_loop(noise, 4, 4, frames = 5, dimension = 4)[, , 1],
                   fgn_heightmap(noise, 4, 4, dimension = 4, fixed = c("3" = 0.33, "4" = 0)))
  expect_error(fgn_loop(noise, 4, 4, frames = 4, time_axes = c(2, 3)))
})

test_that("grid validation", {
  expect_error(fgn_heightmap(noise, 0, 4))
  expect_error(fgn_heightmap(noise, 4, 4, scale = -1))
  expect_error(fgn_heightmap(noise, 4, 4, axes = c(1, 1)))
  expect_error(fgn_heightmap(noise, 4, 4, dimension = 1))
  expect_error(fgn_heightmap(noise, 4, 4, fixed = c(0.1, NA, 0.3), dimension = 3))
})
