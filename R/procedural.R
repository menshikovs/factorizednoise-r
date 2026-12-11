#' Procedural generation on top of FGN
#'
#' Evaluation helpers that compose the base field: octave sums (`fgn_fbm()`), ridged and turbulence
#' transforms, slices of high-dimensional fields on regular grids (`fgn_slice()`, `fgn_texture()`,
#' `fgn_heightmap()`, `fgn_volume()`) and seamless animation loops (`fgn_loop()`). Everything is a thin
#' R layer over [fgn_sample_batch()]: the base field and its normalization are never modified, grids are
#' evaluated in bounded-memory blocks, and the conventions follow the Python package of the same name.
#'
#' @section Important:
#' Octave sums, ridge transforms, `abs()` (turbulence) and any other nonlinear composition are **not** FGN
#' fields. The moment, covariance, continuity-class and limit properties established for the base fields
#' in the article are **not** inherited by `fgn_fbm()`, `fgn_ridged()` or `fgn_turbulence()` outputs. For
#' example, ridged and turbulence outputs are only Lipschitz-continuous, not differentiable where the base
#' field changes sign.
#'
#' @section Octaves:
#' Octave `o` (`o = 0, 1, ...`) contributes `gain^o * g(noise_o(lacunarity^o * p))`, where `g` is the
#' identity (`fbm`), `abs` (`turbulence`) or `max(ridge_offset - ridge_sharpness * |x|, 0)^ridge_power`
#' (`ridged`). With `independent_octaves = TRUE`, octave `o > 0` uses the seed
#' `(seed + 0x9E3779B97F4A7C15 * o) mod 2^64`, computed exactly in 64-bit arithmetic; octave 0 always uses
#' `noise`. `frequency_axes` (one-based) restricts the frequency scaling to those coordinates.
#' `normalization = "sum"` divides by the sum of the amplitudes (a magnitude bound heuristic) and `"rms"` by
#' the root of the sum of squared amplitudes; no unit-variance claim is made. By default nothing is rescaled.
#'
#' @param noise A sampler created by [fgn_scalar()], [fgn_quaternion()] or [fgn_octonion()].
#' @param points A numeric matrix, one observation per row and one dimension per column.
#' @param octaves Number of octaves (1 to 64).
#' @param lacunarity Frequency factor per octave (positive).
#' @param gain Amplitude factor per octave (non-negative).
#' @param frequency_axes `NULL` (scale every coordinate) or one-based axes to scale.
#' @param independent_octaves Use derived seeds for octaves after the first.
#' @param normalization `NULL`, `"sum"` or `"rms"`.
#' @param ridge_offset,ridge_sharpness,ridge_power Shape of the ridge transform.
#' @return A numeric vector with one value per row of `points`.
#' @examples
#' noise <- fgn_scalar(11, rank = 2)
#' pts <- cbind(x = seq(0.01, 3, length.out = 200), y = 0.5)
#' v <- fgn_fbm(noise, pts, octaves = 4, normalization = "sum")
#' range(v)
#' @name fgn_fbm
#' @export
fgn_fbm <- function(noise, points, octaves = 4, lacunarity = 2, gain = 0.5, frequency_axes = NULL,
                    independent_octaves = TRUE, normalization = NULL) {
  octave_sum(noise, as_points(points), "fbm", octaves, lacunarity, gain, frequency_axes,
             independent_octaves, normalization)
}

#' @rdname fgn_fbm
#' @export
fgn_ridged <- function(noise, points, octaves = 4, lacunarity = 2, gain = 0.5, frequency_axes = NULL,
                       independent_octaves = TRUE, normalization = NULL, ridge_offset = 1,
                       ridge_sharpness = 1.75, ridge_power = 2) {
  octave_sum(noise, as_points(points), "ridged", octaves, lacunarity, gain, frequency_axes,
             independent_octaves, normalization, ridge_offset, ridge_sharpness, ridge_power)
}

#' @rdname fgn_fbm
#' @export
fgn_turbulence <- function(noise, points, octaves = 4, lacunarity = 2, gain = 0.5, frequency_axes = NULL,
                           independent_octaves = TRUE, normalization = NULL) {
  octave_sum(noise, as_points(points), "turbulence", octaves, lacunarity, gain, frequency_axes,
             independent_octaves, normalization)
}

octave_options <- function(octaves, lacunarity, gain, normalization, ridge_offset, ridge_sharpness,
                           ridge_power) {
  octaves <- as_count(octaves, "octaves")
  if (octaves > 64) stop("`octaves` must be at most 64", call. = FALSE)
  lacunarity <- as_scalar_number(lacunarity, "lacunarity")
  gain <- as_scalar_number(gain, "gain")
  if (lacunarity <= 0) stop("`lacunarity` must be positive", call. = FALSE)
  if (gain < 0) stop("`gain` must be non-negative", call. = FALSE)
  amplitudes <- gain^(seq_len(octaves) - 1)
  factor <- 1
  if (!is.null(normalization)) {
    if (!is.character(normalization) || length(normalization) != 1L || !normalization %in% c("sum", "rms")) {
      stop("`normalization` must be NULL, \"sum\" or \"rms\"", call. = FALSE)
    }
    total <- if (normalization == "sum") sum(amplitudes) else sqrt(sum(amplitudes^2))
    if (total == 0) stop("amplitudes are all zero; cannot normalize", call. = FALSE)
    factor <- 1 / total
  }
  list(octaves = octaves, lacunarity = lacunarity, amplitudes = amplitudes, factor = factor,
       offset = as_scalar_number(ridge_offset, "ridge_offset"),
       sharpness = as_scalar_number(ridge_sharpness, "ridge_sharpness"),
       power = as_scalar_number(ridge_power, "ridge_power"))
}

octave_sum <- function(noise, points, kind, octaves, lacunarity, gain, frequency_axes, independent_octaves,
                       normalization, ridge_offset = 1, ridge_sharpness = 1.75, ridge_power = 2) {
  check_noise(noise)
  opts <- octave_options(octaves, lacunarity, gain, normalization, ridge_offset, ridge_sharpness, ridge_power)
  dimension <- ncol(points)
  if (!is.null(frequency_axes)) {
    frequency_axes <- as_axes(frequency_axes, "frequency_axes")
    if (any(frequency_axes < 1L | frequency_axes > dimension)) {
      stop("frequency axis out of bounds for dimension ", dimension, " (axes are numbered from 1)",
           call. = FALSE)
    }
  }
  total <- numeric(nrow(points))
  frequency <- 1
  for (o in seq_len(opts$octaves) - 1L) {
    octave_noise <- noise
    if (o > 0L && isTRUE(independent_octaves)) {
      octave_noise$seed <- native(native_octave_seed, noise$seed, o)
    }
    q <- points
    if (frequency != 1) {
      if (is.null(frequency_axes)) {
        q <- q * frequency
      } else {
        q[, frequency_axes] <- q[, frequency_axes] * frequency
      }
    }
    values <- native(native_batch, octave_noise$model, octave_noise$seed, octave_noise$rank, q, 0L)
    values <- switch(kind,
      fbm = values,
      turbulence = abs(values),
      ridged = pmax(opts$offset - opts$sharpness * abs(values), 0)^opts$power
    )
    total <- total + opts$amplitudes[o + 1L] * values
    frequency <- frequency * opts$lacunarity
  }
  if (opts$factor != 1) total <- total * opts$factor
  if (!is.null(rownames(points))) names(total) <- rownames(points)
  total
}

# ------------------------------------------------------------------- grids ---

default_fixed_value <- 0.5

grid_base <- function(dimension, varying, fixed) {
  base <- rep(default_fixed_value, dimension)
  if (is.null(fixed)) return(base)
  if (!is.numeric(fixed) && !is.list(fixed)) stop("`fixed` must be a named numeric vector or list", call. = FALSE)
  fixed <- unlist(fixed)
  if (!is.numeric(fixed) || anyNA(fixed) || any(!is.finite(fixed))) {
    stop("`fixed` must contain finite numbers", call. = FALSE)
  }
  if (is.null(names(fixed)) || any(names(fixed) == "")) {
    if (length(fixed) != dimension) {
      stop("an unnamed `fixed` must have one value per dimension (", dimension, ")", call. = FALSE)
    }
    return(as.double(unname(fixed)))
  }
  axis <- suppressWarnings(as.numeric(names(fixed)))
  if (anyNA(axis) || any(axis != floor(axis))) {
    stop("the names of `fixed` must be axis numbers, e.g. c(\"3\" = 0.5)", call. = FALSE)
  }
  if (any(axis < 1 | axis > dimension)) {
    stop("a fixed axis is out of bounds for dimension ", dimension, " (axes are numbered from 1)", call. = FALSE)
  }
  if (any(axis %in% varying)) stop("an axis cannot be both varying and fixed", call. = FALSE)
  base[axis] <- fixed
  base
}

fixed_extent <- function(fixed) {
  if (is.null(fixed)) return(0L)
  fixed <- unlist(fixed)
  if (is.null(names(fixed)) || any(names(fixed) == "")) return(length(fixed))
  as.integer(max(suppressWarnings(as.numeric(names(fixed))), 0, na.rm = TRUE))
}

grid_dimension <- function(dimension, axes, fixed) {
  needed <- max(max(axes), fixed_extent(fixed))
  if (is.null(dimension)) return(as.integer(needed))
  dimension <- as_count(dimension, "dimension")
  if (dimension < max(axes)) {
    stop("`dimension` ", dimension, " is too small for the varying axes (need ", max(axes), ")", call. = FALSE)
  }
  if (dimension < fixed_extent(fixed)) {
    stop("a fixed axis is out of bounds for dimension ", dimension, call. = FALSE)
  }
  as.integer(dimension)
}

check_grid_axes <- function(axes, count) {
  axes <- as_axes(axes)
  if (length(axes) != count) stop("expected ", count, " varying axes, got ", length(axes), call. = FALSE)
  if (anyDuplicated(axes) || any(axes < 1L)) stop("axes must be distinct positive integers", call. = FALSE)
  axes
}

per_axis <- function(x, count, arg) {
  if (!is.numeric(x) || anyNA(x) || any(!is.finite(x))) stop("`", arg, "` must be finite numbers", call. = FALSE)
  if (length(x) == 1L) return(rep(as.double(x), count))
  if (length(x) != count) stop("`", arg, "` must have 1 or ", count, " entries", call. = FALSE)
  as.double(x)
}

# Evaluates `field` on a regular grid in blocks. `sizes` are the dimensions of the result array;
# array dimension t runs along coordinate axis `axes[t]` at origin[t] + (index - 1) * spacing[t].
evaluate_grid <- function(sizes, axes, spacing, origin, base, field, block_bytes = 32 * 1024^2) {
  total <- prod(sizes)
  out <- numeric(total)
  dimension <- length(base)
  block <- max(1, min(total, floor(block_bytes / (8 * dimension * 3 + 64))))
  strides <- c(1, cumprod(sizes))[seq_along(sizes)]
  start <- 0
  while (start < total) {
    stop <- min(start + block, total)
    index <- seq(start, stop - 1)
    pts <- matrix(base, nrow = length(index), ncol = dimension, byrow = TRUE)
    for (t in seq_along(sizes)) {
      position <- (index %/% strides[t]) %% sizes[t]
      pts[, axes[t]] <- origin[t] + position * spacing[t]
    }
    out[start + seq_along(index)] <- field(pts)
    start <- stop
  }
  array(out, dim = sizes)
}

make_field <- function(noise, mode, octaves, lacunarity, gain, frequency_axes, independent_octaves,
                       normalization, ridge_offset, ridge_sharpness, ridge_power, varying) {
  if (is.null(mode)) {
    return(function(pts) native(native_batch, noise$model, noise$seed, noise$rank, pts, 0L))
  }
  mode <- match.arg(mode, c("fbm", "ridged", "turbulence"))
  octave_options(octaves, lacunarity, gain, normalization, ridge_offset, ridge_sharpness, ridge_power)
  if (is.null(frequency_axes)) frequency_axes <- varying
  function(pts) {
    octave_sum(noise, pts, mode, octaves, lacunarity, gain, frequency_axes, independent_octaves,
               normalization, ridge_offset, ridge_sharpness, ridge_power)
  }
}

#' Regular grids of a high-dimensional field
#'
#' `fgn_slice()` evaluates a field on an axis-aligned regular grid in any number of varying axes, holding the
#' other coordinates fixed. `fgn_texture()`, `fgn_heightmap()` and `fgn_volume()` are 2D and 3D shortcuts with
#' image-style orientation. All of them evaluate in blocks of at most `block_bytes` of coordinate data, so a
#' large grid never materializes the whole coordinate matrix.
#'
#' @section Coordinates:
#' Grid index `i` (counted from 0) along varying axis `axes[a]` is the coordinate
#' `origin[a] + i * spacing[a]` (`spacing = scale` for the 2D and 3D shortcuts). All other coordinates are
#' taken from `fixed`; unspecified coordinates default to `0.5`. `dimension` is the dimension of the field
#' being sliced (default: just large enough for the axes and for `fixed`). Axes are numbered from 1.
#'
#' `fixed` is either a numeric vector with one value per dimension or a **named** numeric vector or list whose
#' names are axis numbers, for example `fixed = c("3" = 0.25, "4" = 1.5)`.
#'
#' @section Orientation:
#' * `fgn_slice()` returns an array whose dimension `a` runs along `axes[a]` (like `outer()`).
#' * `fgn_texture()` and `fgn_heightmap()` return a `height x width` matrix: `m[j, i]` is the value at
#'   column `i` (along `axes[1]`) and row `j` (along `axes[2]`). To display it with `image()` use
#'   `image(seq_len(width), seq_len(height), t(m))`; row 1 is then at the bottom.
#' * `fgn_volume()` returns a `depth x height x width` array: `a[k, j, i]` with `i` along `axes[1]`,
#'   `j` along `axes[2]` and `k` along `axes[3]`.
#'
#' @section Memory:
#' The result needs `8 * prod(size)` bytes plus about `block_bytes` of working memory per octave; an
#' octave-composed grid evaluates the whole block once per octave.
#'
#' @section Important:
#' With `mode` set, the output is an octave composition and **not** an FGN field (see [fgn_fbm]).
#' `mode = NULL` in `fgn_slice()` samples the base field directly and ignores `octaves`.
#'
#' @inheritParams fgn_fbm
#' @param sizes Number of grid points along each varying axis.
#' @param axes One-based varying axes.
#' @param spacing,origin Grid spacing and first coordinate; a single number is recycled.
#' @param fixed Values of the non-varying coordinates, see the section *Coordinates*.
#' @param dimension Dimension of the sliced field.
#' @param mode `NULL` (base field, `fgn_slice()` only) or one of `"fbm"`, `"ridged"`, `"turbulence"`.
#' @param block_bytes Memory budget of the coordinate block.
#' @return An array (a matrix for `fgn_texture()` and `fgn_heightmap()`), see *Orientation*.
#' @seealso [fgn_loop()] for animations.
#' @examples
#' noise <- fgn_scalar(3, rank = 4)
#'
#' # a 2D slice of an 8-dimensional field, other coordinates held at 0.5
#' tex <- fgn_texture(noise, width = 64, height = 48, scale = 0.07, dimension = 8,
#'                    fixed = c("5" = 0.25, "8" = 1.5), octaves = 3)
#' dim(tex)
#' range(tex)
#'
#' vol <- fgn_volume(noise, width = 16, height = 16, depth = 8, scale = 0.1)
#' dim(vol)
#' @name fgn_grid
#' @export
fgn_slice <- function(noise, sizes, axes = seq_along(sizes), spacing = 1, origin = 0, fixed = NULL,
                      dimension = NULL, mode = NULL, octaves = 1, lacunarity = 2, gain = 0.5,
                      frequency_axes = NULL, independent_octaves = TRUE, normalization = NULL,
                      ridge_offset = 1, ridge_sharpness = 1.75, ridge_power = 2,
                      block_bytes = 32 * 1024^2) {
  check_noise(noise)
  sizes <- vapply(sizes, as_count, numeric(1), arg = "sizes")
  if (!length(sizes)) stop("`sizes` must not be empty", call. = FALSE)
  axes <- check_grid_axes(axes, length(sizes))
  dim <- grid_dimension(dimension, axes, fixed)
  base <- grid_base(dim, axes, fixed)
  field <- make_field(noise, mode, octaves, lacunarity, gain, frequency_axes, independent_octaves,
                      normalization, ridge_offset, ridge_sharpness, ridge_power, axes)
  evaluate_grid(sizes, axes, per_axis(spacing, length(sizes), "spacing"),
                per_axis(origin, length(sizes), "origin"), base, field, block_bytes)
}

image_grid <- function(noise, sizes_array_order, axes, scale, origin, fixed, dimension, mode, opts,
                       block_bytes) {
  check_noise(noise)
  scale <- as_scalar_number(scale, "scale")
  if (scale <= 0) stop("`scale` must be positive", call. = FALSE)
  # array dimension 1 is the slowest (last) coordinate axis, as in images
  array_axes <- rev(axes)
  dim <- grid_dimension(dimension, axes, fixed)
  base <- grid_base(dim, axes, fixed)
  field <- make_field(noise, mode, opts$octaves, opts$lacunarity, opts$gain, opts$frequency_axes,
                      opts$independent_octaves, opts$normalization, opts$ridge_offset,
                      opts$ridge_sharpness, opts$ridge_power, axes)
  evaluate_grid(sizes_array_order, array_axes, rep(scale, length(axes)), rev(origin), base, field,
                block_bytes)
}

grid_opts <- function(octaves, lacunarity, gain, frequency_axes, independent_octaves, normalization,
                      ridge_offset, ridge_sharpness, ridge_power) {
  list(octaves = octaves, lacunarity = lacunarity, gain = gain, frequency_axes = frequency_axes,
       independent_octaves = independent_octaves, normalization = normalization,
       ridge_offset = ridge_offset, ridge_sharpness = ridge_sharpness, ridge_power = ridge_power)
}

#' @rdname fgn_grid
#' @param width,height,depth Grid size.
#' @param scale Lattice distance between adjacent samples: features are about `1 / scale` samples wide.
#' @export
fgn_heightmap <- function(noise, width, height, scale = 0.02, octaves = 1, lacunarity = 2, gain = 0.5,
                          mode = "fbm", axes = c(1, 2), fixed = NULL, dimension = NULL, origin = c(0, 0),
                          independent_octaves = TRUE, normalization = NULL, ridge_offset = 1,
                          ridge_sharpness = 1.75, ridge_power = 2, block_bytes = 32 * 1024^2) {
  size <- c(as_count(height, "height"), as_count(width, "width"))
  opts <- grid_opts(octaves, lacunarity, gain, NULL, independent_octaves, normalization, ridge_offset,
                    ridge_sharpness, ridge_power)
  image_grid(noise, size, check_grid_axes(axes, 2), scale, per_axis(origin, 2, "origin"), fixed, dimension,
             mode, opts, block_bytes)
}

#' @rdname fgn_grid
#' @param normalize `"minmax"` rescales the texture to `[0, 1]` using its own minimum and maximum (a
#'   constant texture becomes all zeros); `"none"` leaves the values unchanged.
#' @export
fgn_texture <- function(noise, width, height, scale = 0.05, octaves = 1, lacunarity = 2, gain = 0.5,
                        mode = "fbm", axes = c(1, 2), fixed = NULL, dimension = NULL, origin = c(0, 0),
                        independent_octaves = TRUE, normalization = NULL, ridge_offset = 1,
                        ridge_sharpness = 1.75, ridge_power = 2, normalize = c("minmax", "none"),
                        block_bytes = 32 * 1024^2) {
  normalize <- match.arg(normalize)
  m <- fgn_heightmap(noise, width, height, scale, octaves, lacunarity, gain, mode, axes, fixed, dimension,
                     origin, independent_octaves, normalization, ridge_offset, ridge_sharpness, ridge_power,
                     block_bytes)
  if (normalize == "minmax") {
    lo <- min(m)
    hi <- max(m)
    m <- if (hi > lo) (m - lo) / (hi - lo) else m * 0
  }
  m
}

#' @rdname fgn_grid
#' @export
fgn_volume <- function(noise, width, height, depth, scale = 0.05, octaves = 1, lacunarity = 2, gain = 0.5,
                       mode = "fbm", axes = c(1, 2, 3), fixed = NULL, dimension = NULL,
                       origin = c(0, 0, 0), independent_octaves = TRUE, normalization = NULL,
                       ridge_offset = 1, ridge_sharpness = 1.75, ridge_power = 2,
                       block_bytes = 32 * 1024^2) {
  size <- c(as_count(depth, "depth"), as_count(height, "height"), as_count(width, "width"))
  opts <- grid_opts(octaves, lacunarity, gain, NULL, independent_octaves, normalization, ridge_offset,
                    ridge_sharpness, ridge_power)
  image_grid(noise, size, check_grid_axes(axes, 3), scale, per_axis(origin, 3, "origin"), fixed, dimension,
             mode, opts, block_bytes)
}

#' Seamless animation loops
#'
#' Two extra ("time") coordinates trace a circle, so the animation returns to its first frame and repeats
#' without a seam: the step from the last frame to the first equals every other step. Spatial axes, scale,
#' octaves, `mode`, `fixed` and the other arguments of [fgn_heightmap()] are forwarded.
#'
#' @inheritParams fgn_grid
#' @param width,height Size of each frame.
#' @param frames Number of frames.
#' @param time_axes Two one-based axes disjoint from the spatial `axes`, which hold the time circle
#'   (absolute coordinates; `fixed` does not apply to them).
#' @param radius,center Radius and centre of the circle in the time plane.
#' @param ... Further arguments of [fgn_heightmap()] (`scale`, `octaves`, `mode`, `axes`, `fixed`, ...).
#' @return An array of dimension `height x width x frames`; frame `k` is `result[, , k]` in the orientation of
#'   [fgn_heightmap()]. The result holds `8 * height * width * frames` bytes.
#' @examples
#' noise <- fgn_scalar(5, rank = 2)
#' anim <- fgn_loop(noise, width = 24, height = 16, frames = 12, scale = 0.08)
#' dim(anim)
#' # the loop closes: the step from the last to the first frame is of the same kind as the others
#' @export
fgn_loop <- function(noise, width, height, frames, time_axes = c(3, 4), radius = 0.33, center = c(0, 0), ...) {
  frames <- as_count(frames, "frames")
  time_axes <- check_grid_axes(time_axes, 2)
  args <- list(...)
  axes <- args$axes %||% c(1, 2)
  if (any(time_axes %in% as_axes(axes))) stop("`time_axes` must be disjoint from the spatial `axes`", call. = FALSE)
  center <- per_axis(center, 2, "center")
  radius <- as_scalar_number(radius, "radius")
  fixed <- args$fixed
  args$fixed <- NULL
  dimension <- args$dimension %||% max(c(axes, time_axes, fixed_extent(fixed)))
  args$dimension <- NULL
  first <- NULL
  out <- NULL
  for (f in seq_len(frames) - 1L) {
    angle <- 2 * pi * f / frames
    tfixed <- stats::setNames(c(center[1] + radius * cos(angle), center[2] + radius * sin(angle)),
                              as.character(time_axes))
    frame_fixed <- c(unlist(fixed), tfixed)
    if (!is.null(fixed) && (is.null(names(fixed)) || any(names(fixed) == ""))) {
      vector <- as.double(unlist(fixed))
      vector[time_axes] <- tfixed
      frame_fixed <- vector
    }
    frame <- do.call(fgn_heightmap, c(list(noise, width = width, height = height, fixed = frame_fixed,
                                          dimension = dimension), args))
    if (is.null(out)) out <- array(0, dim = c(dim(frame), frames))
    out[, , f + 1L] <- frame
  }
  out
}

`%||%` <- function(x, y) if (is.null(x)) y else x
