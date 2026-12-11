# Internal helpers: argument validation shared by the sampling, cache and procedural layers.

fgn_models <- c("scalar", "quaternion", "octonion")

is_noise <- function(x) inherits(x, "fgn_noise")

check_noise <- function(noise, arg = "noise") {
  if (!is_noise(noise)) {
    stop("`", arg, "` must be an FGN sampler created by fgn_scalar(), fgn_quaternion() or fgn_octonion()",
         call. = FALSE)
  }
  invisible(noise)
}

new_noise <- function(model, seed, rank) {
  structure(
    list(model = model, seed = seed, rank = as.integer(rank)),
    class = c(paste0("fgn_", model), "fgn_noise")
  )
}

# One point: a plain numeric vector (names are ignored).
as_point <- function(point, arg = "point") {
  if (is.factor(point) || !is.numeric(point)) {
    stop("`", arg, "` must be a numeric vector", call. = FALSE)
  }
  if (length(dim(point)) > 1L) {
    stop("`", arg, "` must be a vector, not a matrix; use the *_batch() functions for several points",
         call. = FALSE)
  }
  if (!length(point)) {
    stop("`", arg, "` must have at least one coordinate", call. = FALSE)
  }
  as.double(unname(point))
}

# A batch: rows are observations, columns are dimensions.
as_points <- function(points, arg = "points") {
  if (is.data.frame(points)) {
    if (!all(vapply(points, is.numeric, logical(1)))) {
      stop("`", arg, "` must contain only numeric columns", call. = FALSE)
    }
    points <- as.matrix(points)
  }
  if (is.null(dim(points)) || length(dim(points)) != 2L) {
    stop("`", arg, "` must be a numeric matrix with one observation per row and one dimension per column; ",
         "use fgn_sample() for a single point", call. = FALSE)
  }
  if (is.factor(points) || !is.numeric(points)) {
    stop("`", arg, "` must be numeric", call. = FALSE)
  }
  if (!is.double(points)) storage.mode(points) <- "double"
  points
}

as_scalar_number <- function(x, arg, finite = TRUE) {
  if (!is.numeric(x) || length(x) != 1L || (finite && !is.finite(x))) {
    stop("`", arg, "` must be a single finite number", call. = FALSE)
  }
  as.double(x)
}

as_count <- function(x, arg, min = 1) {
  if (!is.numeric(x) || length(x) != 1L || !is.finite(x) || x != floor(x) || x < min) {
    stop("`", arg, "` must be a single whole number >= ", min, call. = FALSE)
  }
  as.double(x)
}

# One-based axes, validated as whole numbers (the native layer checks the bounds).
as_axes <- function(axes, arg = "axes") {
  if (!is.numeric(axes) || anyNA(axes) || any(!is.finite(axes)) || any(axes != floor(axes))) {
    stop("`", arg, "` must be whole numbers (axes are numbered from 1)", call. = FALSE)
  }
  if (any(abs(axes) > .Machine$integer.max)) {
    stop("`", arg, "` contains an index that is too large", call. = FALSE)
  }
  as.integer(axes)
}

# Calls a native routine and re-signals its errors with the calling R function as the error call, so that
# messages read `Error in fgn_sample(...)` instead of naming an internal routine.
native <- function(routine, ...) {
  caller <- sys.call(-1L)
  tryCatch(routine(...), error = function(e) stop(simpleError(conditionMessage(e), caller)))
}
