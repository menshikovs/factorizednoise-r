# IEEE-754 bit pattern ("0x%016x") <-> double, platform independent.
hex_to_double <- function(h) {
  h <- sub("^0x", "", h)
  bytes <- vapply(seq(1, 15, by = 2), function(i) strtoi(substr(h, i, i + 1), 16L), integer(1))
  readBin(as.raw(rev(bytes)), "double", n = 1L, endian = "little")
}
double_to_hex <- function(x) {
  r <- rev(writeBin(x, raw(), endian = "little"))
  paste0("0x", paste(sprintf("%02x", as.integer(r)), collapse = ""))
}
golden <- local({
  cache <- NULL
  function() {
    if (is.null(cache)) {
      path <- system.file("extdata", "golden_v2.json", package = "factorizednoise")
      cache <<- jsonlite::fromJSON(path, simplifyVector = FALSE)
    }
    cache
  }
})
make_model <- function(model, seed, rank) {
  switch(model,
    scalar = fgn_scalar(seed, rank),
    quaternion = fgn_quaternion(seed, rank),
    octonion = fgn_octonion(seed))
}
strict_bits <- identical(Sys.getenv("FGN_STRICT_BITS"), "1")
TOL <- 1e-12
same_double <- function(model, got, want) {
  # Quaternion values depend on libm trigonometry: the R package is built for x86_64-pc-windows-gnu (MinGW) on Windows,
  # while the golden file comes from an MSVC build, so quaternion is always compared with the documented 1e-12 tolerance.
  if (strict_bits && model != "quaternion") {
    identical(double_to_hex(got), double_to_hex(want))
  } else {
    abs(got - want) <= TOL
  }
}
