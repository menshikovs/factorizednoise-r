#' Evaluate an FGN field at one point
#'
#' `fgn_sample()` returns the field value, `fgn_gradient()` the exact analytical gradient (computed by reverse
#' differentiation in time linear in the dimension) and `fgn_value_gradient()` both from one evaluation.
#'
#' @param noise A sampler created by [fgn_scalar()], [fgn_quaternion()] or [fgn_octonion()].
#' @param point A numeric vector of finite coordinates with absolute value at most `2^40`. The dimension is
#'   `length(point)`, at most 65536.
#' @return `fgn_sample()`: a number. `fgn_gradient()`: a numeric vector of `length(point)`.
#'   `fgn_value_gradient()`: a list with elements `value` and `gradient`.
#' @seealso [fgn_sample_batch()] for many points, [fgn_cache()] for incremental evaluation.
#' @examples
#' noise <- fgn_scalar(7, rank = 4)
#' p <- c(0.137, 0.271, 0.419)
#' fgn_sample(noise, p)
#' fgn_gradient(noise, p)
#' str(fgn_value_gradient(noise, p))
#' @export
fgn_sample <- function(noise, point) {
  check_noise(noise)
  native(native_sample, noise$model, noise$seed, noise$rank, as_point(point))
}

#' @rdname fgn_sample
#' @export
fgn_gradient <- function(noise, point) {
  check_noise(noise)
  native(native_value_gradient, noise$model, noise$seed, noise$rank, as_point(point))$gradient
}

#' @rdname fgn_sample
#' @export
fgn_value_gradient <- function(noise, point) {
  check_noise(noise)
  native(native_value_gradient, noise$model, noise$seed, noise$rank, as_point(point))
}

#' Evaluate an FGN field at many points
#'
#' The matrix is processed natively in bounded-memory chunks by the batch kernels of the Rust core, so no
#' per-row call crosses the R boundary. Results are in input order and identical to evaluating each row with
#' [fgn_sample()] or [fgn_value_gradient()].
#'
#' @param noise A sampler created by [fgn_scalar()], [fgn_quaternion()] or [fgn_octonion()].
#' @param points A numeric matrix (or data frame of numeric columns) with **one observation per row and one
#'   dimension per column**. A matrix with zero rows returns an empty result.
#' @return `fgn_sample_batch()`: a numeric vector with one value per row (named like the row names, if any).
#'   `fgn_gradient_batch()`: a numeric matrix with the shape and dimnames of `points`.
#'   `fgn_value_gradient_batch()`: a list with elements `value` and `gradient`.
#' @section Errors:
#' The whole matrix is validated before any evaluation. The first invalid entry (missing, infinite, NaN or
#' beyond `2^40` in absolute value) is reported with its one-based row and column.
#' @examples
#' noise <- fgn_quaternion(3, rank = 2)
#' points <- matrix(c(0.1, 0.2, 0.3,
#'                    1.5, 2.5, 3.5), nrow = 2, byrow = TRUE)
#' fgn_sample_batch(noise, points)
#' fgn_gradient_batch(noise, points)
#' @export
fgn_sample_batch <- function(noise, points) {
  check_noise(noise)
  points <- as_points(points)
  values <- native(native_batch, noise$model, noise$seed, noise$rank, points, 0L)
  if (!is.null(rownames(points))) names(values) <- rownames(points)
  values
}

#' @rdname fgn_sample_batch
#' @export
fgn_gradient_batch <- function(noise, points) {
  check_noise(noise)
  points <- as_points(points)
  gradients <- native(native_batch, noise$model, noise$seed, noise$rank, points, 1L)
  dimnames(gradients) <- dimnames(points)
  gradients
}

#' @rdname fgn_sample_batch
#' @export
fgn_value_gradient_batch <- function(noise, points) {
  check_noise(noise)
  points <- as_points(points)
  out <- native(native_batch, noise$model, noise$seed, noise$rank, points, 2L)
  if (!is.null(rownames(points))) names(out$value) <- rownames(points)
  dimnames(out$gradient) <- dimnames(points)
  out
}
