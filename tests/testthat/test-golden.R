skip_if_not_installed("jsonlite")

test_that("golden file is the audited one", {
  path <- system.file("extdata", "golden_v2.json", package = "factorizednoise")
  expect_true(nzchar(path))
  expect_equal(length(golden()$cases), 820L)
  expect_equal(length(golden()$cache_sequences), 12L)
})

test_that("bit-pattern helpers round trip", {
  for (x in c(0, -0.5, 0.1, 1e300, 2^-1074)) expect_identical(hex_to_double(double_to_hex(x)), x)
  expect_identical(double_to_hex(1), "0x3ff0000000000000")
})

test_that("single-point values and gradients match the historical v2 vectors", {
  bad <- 0L
  for (case in golden()$cases) {
    point <- vapply(case$point, hex_to_double, numeric(1))
    want_v <- hex_to_double(case$value)
    want_g <- vapply(case$gradient, hex_to_double, numeric(1))
    noise <- make_model(case$model, case$seed, case$rank)
    vg <- fgn_value_gradient(noise, point)
    ok <- same_double(case$model, vg$value, want_v) &&
      same_double(case$model, fgn_sample(noise, point), want_v) &&
      all(mapply(function(g, w) same_double(case$model, g, w), vg$gradient, want_g)) &&
      length(fgn_gradient(noise, point)) == length(point)
    if (!ok) bad <- bad + 1L
  }
  expect_identical(bad, 0L)
})

test_that("batches (values, gradients, both) match the golden vectors, row order preserved", {
  groups <- list()
  for (case in golden()$cases) {
    key <- paste(case$model, case$seed, case$rank, length(case$point))
    groups[[key]] <- c(groups[[key]], list(case))
  }
  bad <- 0L
  for (items in groups) {
    first <- items[[1]]
    pts <- do.call(rbind, lapply(items, function(c) vapply(c$point, hex_to_double, numeric(1))))
    noise <- make_model(first$model, first$seed, first$rank)
    want <- vapply(items, function(c) hex_to_double(c$value), numeric(1))
    got <- fgn_sample_batch(noise, pts)
    both <- fgn_value_gradient_batch(noise, pts)
    gr <- fgn_gradient_batch(noise, pts)
    if (!all(mapply(function(g, w) same_double(first$model, g, w), got, want))) bad <- bad + 1L
    if (!identical(both$value, got) || !identical(both$gradient, gr)) bad <- bad + 1L
    if (!identical(dim(gr), dim(pts))) bad <- bad + 1L
  }
  expect_identical(bad, 0L)
})

test_that("cache sequences (one-based axes) reproduce the golden checkpoints", {
  for (seq in golden()$cache_sequences) {
    initial <- vapply(seq$initial, hex_to_double, numeric(1))
    cache <- fgn_cache(make_model(seq$model, seq$seed, seq$rank), initial)
    checkpoints <- setNames(vapply(seq$checkpoints, function(cp) hex_to_double(cp[[2]]), numeric(1)),
                            vapply(seq$checkpoints, function(cp) as.character(cp[[1]]), character(1)))
    expect_true(same_double(seq$model, fgn_value(cache), checkpoints[["0"]]))
    for (k in seq_along(seq$edits)) {
      edit <- seq$edits[[k]]
      fgn_update(cache, edit[[1]] + 1L, hex_to_double(edit[[2]]))
      key <- as.character(k)
      if (!is.na(checkpoints[key])) expect_true(same_double(seq$model, fgn_value(cache), checkpoints[[key]]))
    }
  }
})
