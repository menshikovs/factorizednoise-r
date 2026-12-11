pt <- c(0.137, 0.271, 0.419)

test_that("constructors validate and print", {
  s <- fgn_scalar(42, 4)
  expect_s3_class(s, "fgn_noise")
  expect_identical(fgn_seed(s), "42")
  expect_identical(fgn_rank(s), 4L)
  expect_identical(fgn_model(s), "scalar")
  expect_output(print(s), "scalar")
  expect_identical(fgn_rank(fgn_octonion(1)), 1L)
  expect_error(fgn_scalar(1, 0), "rank")
  expect_error(fgn_scalar(1, -1))
  expect_error(fgn_scalar(1, NA))
  expect_error(fgn_scalar(1, 65537))
  expect_error(fgn_scalar(1, 1.5))
  expect_error(fgn_quaternion(1, Inf))
  expect_no_error(fgn_scalar(1, 65536))
  expect_no_error(fgn_scalar(1, 1))
})

test_that("seeds are exact over the full u64 range", {
  expect_identical(fgn_seed(fgn_scalar("18446744073709551615")), "18446744073709551615")
  expect_identical(fgn_seed(fgn_scalar("0xffffffffffffffff")), "18446744073709551615")
  expect_identical(fgn_seed(fgn_scalar(0)), "0")
  expect_identical(fgn_seed(fgn_scalar(2L)), "2")
  expect_identical(fgn_seed(fgn_scalar(2^53 - 1)), "9007199254740991")
  expect_error(fgn_scalar(2^53), "string")
  expect_error(fgn_scalar(2^60), "string")
  expect_error(fgn_scalar("18446744073709551616"))
  expect_error(fgn_scalar("-1"))
  expect_error(fgn_scalar(-1))
  expect_error(fgn_scalar(0.5))
  expect_error(fgn_scalar(NA))
  expect_error(fgn_scalar(NaN))
  expect_error(fgn_scalar(Inf))
  expect_error(fgn_scalar(NA_character_))
  expect_error(fgn_scalar("abc"))
  expect_error(fgn_scalar(c(1, 2)))
  a <- fgn_scalar("18446744073709551615", 2)
  b <- fgn_scalar("18446744073709551614", 2)
  expect_false(fgn_sample(a, pt) == fgn_sample(b, pt))
})

test_that("known value matches the Python and Rust implementations", {
  expect_equal(fgn_sample(fgn_scalar(42, 4), pt), 0.2768263850384108, tolerance = 1e-13)
})

test_that("point validation", {
  n <- fgn_scalar(1)
  expect_error(fgn_sample(n, numeric(0)))
  expect_error(fgn_sample(n, c(0.1, NA)), "coordinate 2")
  expect_error(fgn_sample(n, c(0.1, NaN)), "coordinate 2")
  expect_error(fgn_sample(n, c(Inf, 0)), "coordinate 1")
  expect_error(fgn_sample(n, "a"))
  expect_error(fgn_sample(n, c(2^40 + 1, 0)))
  expect_error(fgn_sample(n, list(1, 2)))
  expect_error(fgn_sample(1, pt))
  expect_error(fgn_sample(list(model = "scalar"), pt))
})

test_that("coordinate limits are inclusive and finite", {
  lim <- fgn_limits()
  expect_equal(lim$coordinate_limit, 2^40)
  expect_equal(lim$max_dimension, 65536)
  for (model in c("scalar", "quaternion", "octonion")) {
    n <- make_model(model, 5, 1)
    expect_true(is.finite(fgn_sample(n, c(2^40, -2^40))))
    expect_true(is.finite(fgn_sample(n, c(-2^40, 2^40, 0))))
    expect_error(fgn_sample(n, c(nextafter_up <- 2^40 * (1 + 2^-52), 0)))
  }
})

test_that("batch layout: rows are observations, order preserved, no per-row calls needed", {
  n <- fgn_quaternion(7, 3)
  set.seed(1)
  m <- matrix(runif(60 * 5, -50, 50), 60, 5)
  b <- fgn_sample_batch(n, m)
  one <- vapply(seq_len(nrow(m)), function(i) fgn_sample(n, m[i, ]), numeric(1))
  expect_identical(b, one)
  perm <- rev(seq_len(60))
  expect_identical(fgn_sample_batch(n, m[perm, ]), rev(b))
  g <- fgn_gradient_batch(n, m)
  expect_identical(dim(g), dim(m))
  vg <- fgn_value_gradient(n, m[7, ])
  expect_identical(g[7, ], vg$gradient)
  both <- fgn_value_gradient_batch(n, m)
  expect_identical(both$value, b)
  expect_identical(both$gradient, g)
  # column-major input given as a non-contiguous view
  big <- cbind(m, 1)
  expect_identical(fgn_sample_batch(n, big[, 1:5]), b)
  # dimnames
  mm <- m
  rownames(mm) <- paste0("p", 1:60)
  expect_identical(names(fgn_sample_batch(n, mm)), rownames(mm))
})

test_that("batch inputs: empty, single row, integer, bad", {
  n <- fgn_scalar(3, 2)
  expect_identical(fgn_sample_batch(n, matrix(0, 0, 3)), numeric(0))
  g0 <- fgn_gradient_batch(n, matrix(0, 0, 3))
  expect_identical(dim(g0), c(0L, 3L))
  expect_length(fgn_sample_batch(n, matrix(c(1, 2, 3), 1)), 1L)
  expect_identical(fgn_sample_batch(n, matrix(1:6, 2)), fgn_sample_batch(n, matrix(as.numeric(1:6), 2)))
  expect_error(fgn_sample_batch(n, c(1, 2, 3)))
  expect_error(fgn_sample_batch(n, matrix(0, 3, 0)))
  bad <- matrix(0.5, 4, 3); bad[3, 2] <- NA
  expect_error(fgn_sample_batch(n, bad), "row 3, column 2")
  bad[3, 2] <- Inf
  expect_error(fgn_sample_batch(n, bad), "row 3, column 2")
  expect_error(fgn_sample_batch(n, matrix("a", 2, 2)))
  expect_error(fgn_sample_batch(n, data.frame(a = 1, b = 2)), NA)
})

test_that("large batches cross the chunk boundary consistently", {
  n <- fgn_scalar(9, 1)
  set.seed(2)
  m <- matrix(runif(70000 * 2), 70000, 2)
  b <- fgn_sample_batch(n, m)
  idx <- c(1L, 4097L, 65536L, 65537L, 70000L)
  expect_identical(b[idx], vapply(idx, function(i) fgn_sample(n, m[i, ]), numeric(1)))
})

test_that("value-gradient is consistent with finite differences", {
  for (model in c("scalar", "quaternion", "octonion")) {
    n <- make_model(model, 11, 2 - (model == "octonion"))
    p <- c(0.31, 1.27, 2.43)
    g <- fgn_gradient(n, p)
    h <- 1e-6
    fd <- vapply(1:3, function(i) { a <- p; b <- p; a[i] <- a[i] + h; b[i] <- b[i] - h
      (fgn_sample(n, a) - fgn_sample(n, b)) / (2 * h) }, numeric(1))
    expect_equal(g, fd, tolerance = 1e-5)
  }
})

test_that("with_seed derives a new sampler without mutating", {
  n <- fgn_scalar(1, 2)
  m <- fgn_with_seed(n, 99)
  expect_identical(fgn_seed(n), "1")
  expect_identical(fgn_seed(m), "99")
  expect_identical(fgn_rank(m), 2L)
  expect_identical(fgn_sample(m, pt), fgn_sample(fgn_scalar(99, 2), pt))
})

test_that("determinism", {
  expect_identical(fgn_sample(fgn_scalar(5, 3), pt), fgn_sample(fgn_scalar(5, 3), pt))
  expect_false(identical(fgn_sample(fgn_scalar(5, 3), pt), fgn_sample(fgn_scalar(6, 3), pt)))
})

test_that("high dimensions work up to the maximum", {
  n <- fgn_scalar(1, 1)
  p <- rep(0.25, 65536)
  expect_true(is.finite(fgn_sample(n, p)))
  expect_error(fgn_sample(n, rep(0.25, 65537)))
})
