pt <- c(0.137, 0.271, 0.419)

test_that("cache value equals direct evaluation after updates", {
  for (model in c("scalar", "quaternion", "octonion")) {
    n <- make_model(model, 21, if (model == "octonion") 1 else 3)
    cache <- fgn_cache(n, pt)
    expect_equal(fgn_value(cache), fgn_sample(n, pt), tolerance = 1e-13)
    fgn_update(cache, 3, 1.419)
    expect_equal(fgn_value(cache), fgn_sample(n, c(pt[1:2], 1.419)), tolerance = 1e-12)
    expect_identical(fgn_coordinates(cache), c(pt[1:2], 1.419))
  }
})

test_that("update is one-based, mutates in place and returns the cache invisibly", {
  n <- fgn_scalar(1, 2)
  cache <- fgn_cache(n, pt)
  expect_invisible(fgn_update(cache, 1, 0.5))
  expect_identical(fgn_coordinates(cache)[1], 0.5)
  alias <- cache
  fgn_update(alias, 2, 9)
  expect_identical(fgn_coordinates(cache)[2], 9)   # documented reference semantics
  expect_error(fgn_update(cache, 0, 1))
  expect_error(fgn_update(cache, 4, 1))
  expect_error(fgn_update(cache, 1.5, 1))
  expect_error(fgn_update(cache, NA, 1))
  expect_error(fgn_update(cache, 1, NA))
  expect_error(fgn_update(cache, 1, Inf))
  expect_error(fgn_update(cache, 1, 2^41))
  expect_error(fgn_update(cache, c(1, 2), 1))
})

test_that("failed update leaves the cache unchanged", {
  cache <- fgn_cache(fgn_scalar(2, 2), pt)
  before <- fgn_value(cache)
  try(fgn_update(cache, 1, NaN), silent = TRUE)
  expect_identical(fgn_value(cache), before)
  expect_identical(fgn_coordinates(cache), pt)
})

test_that("batch updates are atomic and ordered", {
  n <- fgn_quaternion(3, 2)
  cache <- fgn_cache(n, pt)
  before <- fgn_value(cache)
  expect_error(fgn_update_batch(cache, c(1, 2, 5), c(0.1, 0.2, 0.3)))
  expect_identical(fgn_value(cache), before)
  expect_identical(fgn_coordinates(cache), pt)
  expect_error(fgn_update_batch(cache, c(1, 2), c(0.1, NA)))
  expect_identical(fgn_coordinates(cache), pt)
  expect_error(fgn_update_batch(cache, c(1, 2), 0.1))
  fgn_update_batch(cache, c(1, 2, 1), c(0.4, 0.5, 0.6))   # later edit of axis 1 wins
  expect_identical(fgn_coordinates(cache), c(0.6, 0.5, pt[3]))
  expect_equal(fgn_value(cache), fgn_sample(n, c(0.6, 0.5, pt[3])), tolerance = 1e-12)
  expect_no_error(fgn_update_batch(cache, integer(0), numeric(0)))
})

test_that("clones are independent", {
  n <- fgn_scalar(4, 3)
  a <- fgn_cache(n, pt)
  b <- fgn_clone(a)
  fgn_update(b, 1, 3.3)
  expect_identical(fgn_coordinates(a), pt)
  expect_false(identical(fgn_value(a), fgn_value(b)))
  fgn_update(a, 2, 1.1)
  expect_identical(fgn_coordinates(b)[2], pt[2])
})

test_that("rebuild is idempotent and consistent after many updates", {
  n <- fgn_scalar(5, 2)
  cache <- fgn_cache(n, rep(0.3, 16))
  set.seed(3)
  for (i in 1:2000) fgn_update(cache, sample.int(16, 1), runif(1, -30, 30))
  drift <- abs(fgn_value(cache) - fgn_sample(n, fgn_coordinates(cache)))
  expect_lt(drift, 1e-9)
  v <- fgn_rebuild(cache)
  expect_equal(fgn_value(cache), fgn_sample(n, fgn_coordinates(cache)), tolerance = 1e-13)
})

test_that("caches survive garbage collection and are released", {
  n <- fgn_scalar(6, 2)
  keep <- fgn_cache(n, pt)
  for (i in 1:300) { tmp <- fgn_cache(n, rep(0.1 * i, 50)); fgn_update(tmp, 3, 1) }
  rm(tmp); gc(); gc()
  expect_identical(fgn_coordinates(keep), pt)
  expect_equal(fgn_value(keep), fgn_sample(n, pt), tolerance = 1e-13)
  expect_no_error({ x <- fgn_clone(keep); rm(keep); gc(); fgn_value(x) })
})

test_that("serialized or invalid cache pointers give controlled errors", {
  cache <- fgn_cache(fgn_scalar(7), pt)
  restored <- unserialize(serialize(cache, NULL))
  expect_error(fgn_value(restored), "invalid FGN cache")
  expect_error(fgn_update(restored, 1, 1), "invalid FGN cache")
  expect_error(fgn_coordinates(restored), "invalid FGN cache")
  expect_error(fgn_clone(restored), "invalid FGN cache")
  expect_error(fgn_rebuild(restored), "invalid FGN cache")
  expect_output(print(restored), "INVALID")
  expect_error(fgn_value(list()))
  expect_error(fgn_value(NULL))
  expect_error(fgn_value(1))
  fake <- cache; fake$ptr <- NULL
  expect_error(fgn_value(fake))
  fake$ptr <- 1L
  expect_error(fgn_value(fake))
  saved <- tempfile(fileext = ".rds"); on.exit(unlink(saved))
  saveRDS(cache, saved)
  expect_error(fgn_value(readRDS(saved)), "invalid FGN cache")
  expect_output(print(cache), "dimension")
  expect_true(is.finite(fgn_value(cache)))   # the original is unaffected
})

test_that("cache creation validates inputs", {
  expect_error(fgn_cache(fgn_scalar(1), numeric(0)))
  expect_error(fgn_cache(fgn_scalar(1), c(1, NA)))
  expect_error(fgn_cache(1, pt))
})
