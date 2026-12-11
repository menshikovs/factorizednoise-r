#' Incremental coordinate evaluation
#'
#' An FGN cache stores a point and the intermediate state of the field there, so that changing a few
#' coordinates costs time proportional to the number of changes rather than to the dimension. After every
#' update the value equals a fresh evaluation at the stored point (the scalar cache within a documented
#' rounding tolerance and rebuilding itself periodically; the quaternion and octonion caches
#' bit-identically).
#'
#' @section Ownership and mutation:
#' A cache owns native Rust state behind an external pointer. **Updates modify the cache in place**:
#' [fgn_update()], [fgn_update_batch()] and [fgn_rebuild()] return the cache invisibly for chaining, but
#' they do not copy it, and every R variable that refers to the same cache sees the change. Use
#' [fgn_clone()] for an independent copy. The memory is released when the last reference is garbage
#' collected; no use-after-free is possible.
#'
#' A cache cannot be saved: after `saveRDS()`/`readRDS()`, or when a session is restored, the external
#' pointer is empty and every function reports a controlled error (`invalid FGN cache`). Re-create the cache
#' from the sampler and the coordinates ([fgn_coordinates()] before saving).
#'
#' @section Errors:
#' Invalid input never changes a cache: [fgn_update()] and [fgn_update_batch()] validate everything first.
#' A batch of updates is atomic and applied in input order, so repeated axes behave like successive calls.
#'
#' @param noise A sampler created by [fgn_scalar()], [fgn_quaternion()] or [fgn_octonion()].
#' @param point Initial coordinates (numeric vector, finite, absolute value at most `2^40`).
#' @param cache A cache created by `fgn_cache()` or `fgn_clone()`.
#' @param axis,axes One-based axis numbers (`1` is the first coordinate).
#' @param value,values New coordinate values.
#' @return `fgn_cache()` and `fgn_clone()`: an object of class `fgn_cache`. `fgn_update()`,
#'   `fgn_update_batch()` and `fgn_rebuild()`: the cache, invisibly. `fgn_value()`: the current value.
#'   `fgn_coordinates()`: the stored point.
#' @examples
#' noise <- fgn_scalar(1, rank = 2)
#' cache <- fgn_cache(noise, c(0.5, 0.5, 0.5, 0.5))
#' fgn_value(cache)
#'
#' fgn_update(cache, 3, 1.25)            # axis 3 is the third coordinate
#' fgn_value(cache)
#' fgn_sample(noise, fgn_coordinates(cache))   # a fresh evaluation agrees
#'
#' copy <- fgn_clone(cache)
#' fgn_update_batch(copy, c(1, 2), c(2.5, 0.75))
#' c(original = fgn_value(cache), copy = fgn_value(copy))
#' @name fgn_cache
NULL

#' @rdname fgn_cache
#' @export
fgn_cache <- function(noise, point) {
  check_noise(noise)
  point <- as_point(point)
  ptr <- native(native_cache_new, noise$model, noise$seed, noise$rank, point)
  new_cache(ptr)
}

new_cache <- function(ptr) {
  info <- native(native_cache_info, ptr)
  structure(
    list(ptr = ptr, model = info$model, seed = info$seed, rank = info$rank, dimension = info$dimension),
    class = "fgn_cache"
  )
}

check_cache <- function(cache) {
  if (!inherits(cache, "fgn_cache") || !is.list(cache) || is.null(cache$ptr)) {
    stop("`cache` must be an FGN cache created by fgn_cache()", call. = FALSE)
  }
  cache$ptr
}

#' @rdname fgn_cache
#' @export
fgn_update <- function(cache, axis, value) {
  ptr <- check_cache(cache)
  axis <- as_axes(axis)
  if (length(axis) != 1L) stop("`axis` must be a single axis; use fgn_update_batch()", call. = FALSE)
  native(native_cache_update, ptr, axis, as_scalar_number(value, "value", finite = FALSE))
  invisible(cache)
}

#' @rdname fgn_cache
#' @export
fgn_update_batch <- function(cache, axes, values) {
  ptr <- check_cache(cache)
  axes <- as_axes(axes)
  if (!is.numeric(values)) stop("`values` must be numeric", call. = FALSE)
  if (length(axes) != length(values)) {
    stop("`axes` and `values` must have the same length", call. = FALSE)
  }
  native(native_cache_update_many, ptr, axes, as.double(values))
  invisible(cache)
}

#' @rdname fgn_cache
#' @export
fgn_value <- function(cache) {
  native(native_cache_value, check_cache(cache))
}

#' @rdname fgn_cache
#' @export
fgn_coordinates <- function(cache) {
  native(native_cache_point, check_cache(cache))
}

#' @rdname fgn_cache
#' @export
fgn_rebuild <- function(cache) {
  native(native_cache_rebuild, check_cache(cache))
  invisible(cache)
}

#' @rdname fgn_cache
#' @export
fgn_clone <- function(cache) {
  new_cache(native(native_cache_clone, check_cache(cache)))
}

#' @export
print.fgn_cache <- function(x, ...) {
  cat("<fgn_cache> ", model_title[[x$model]], ", seed ", x$seed,
      if (x$model != "octonion") paste0(", rank ", x$rank), "\n", sep = "")
  state <- tryCatch(
    paste0("dimension ", x$dimension, ", value ", format(native(native_cache_value, x$ptr), digits = 15)),
    error = function(e) "INVALID: the native state is gone (restored from a saved object?)"
  )
  cat("  ", state, "\n", sep = "")
  invisible(x)
}
