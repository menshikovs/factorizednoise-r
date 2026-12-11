#' Create an FGN sampler
#'
#' Factorized Gradient Noise (FGN) is a family of lattice gradient noises whose cost grows linearly with the
#' dimension of the input. The three constructors correspond to the three architectures of the FGN
#' article (Menšikovs, 2026, <doi:10.5281/zenodo.25058208>):
#'
#' * `fgn_scalar()` is the scalar complex-phase architecture of rank `rank`;
#' * `fgn_quaternion()` is the quaternion (Hopf, S^3) architecture of rank `rank`;
#' * `fgn_octonion()` is the Octonion Tree, which is a **rank-one** model and takes no rank.
#'
#' A sampler is a small immutable value: it stores the model, the seed and the rank, and every evaluation is
#' computed by the Rust core. Equal samplers give bit-identical results.
#'
#' @section Seeds:
#' The seed is a 64-bit unsigned integer. R numbers cannot represent the whole range, so three forms are
#' accepted and none of them can lose precision silently:
#'
#' * an R integer (`42L`);
#' * a whole, non-negative double **below 2^53** (`42`, `1e15`); larger doubles are rejected because they
#'   can no longer identify one integer;
#' * a character string with a decimal number (`"18446744073709551615"`) or a hexadecimal number
#'   (`"0xFFFFFFFFFFFFFFFF"`), covering the full range `0` to `2^64 - 1`.
#'
#' [fgn_seed()] returns the seed as the canonical decimal string.
#'
#' @section Domain:
#' Points need finite coordinates with absolute value at most `2^40`; the dimension and the rank are at most
#' 65536. The field is zero at integer lattice nodes and has a C2 quintic fade, as described in the numerical
#' contract of the Rust crate.
#'
#' @param seed Seed, see the section *Seeds*.
#' @param rank Number of factorized components (a whole number from 1 to 65536).
#' @return An object of class `fgn_noise` (and `fgn_scalar`, `fgn_quaternion` or `fgn_octonion`), a list with
#'   the elements `model`, `seed` (decimal string) and `rank`.
#' @seealso [fgn_sample()], [fgn_sample_batch()], [fgn_cache()]
#' @references Menšikovs, A. (2026). *Factorized Gradient Noise: Algorithms, Applications and Mathematical
#'   Foundations*. Zenodo. <https://doi.org/10.5281/zenodo.25058208>
#' @examples
#' noise <- fgn_scalar(seed = 42, rank = 4)
#' fgn_sample(noise, c(0.137, 0.271, 0.419))
#'
#' # the full 64-bit seed range through strings
#' fgn_quaternion("18446744073709551615", rank = 2)
#'
#' fgn_octonion(7)
#' @name fgn_noise
NULL

#' @rdname fgn_noise
#' @export
fgn_scalar <- function(seed, rank = 1L) {
  make_noise("scalar", seed, rank)
}

#' @rdname fgn_noise
#' @export
fgn_quaternion <- function(seed, rank = 1L) {
  make_noise("quaternion", seed, rank)
}

#' @rdname fgn_noise
#' @export
fgn_octonion <- function(seed) {
  make_noise("octonion", seed, 1L)
}

make_noise <- function(model, seed, rank) {
  if (missing(seed)) stop("`seed` is required", call. = FALSE)
  fields <- native(native_noise, model, seed, rank)
  new_noise(model, fields$seed, fields$rank)
}

#' Properties of a sampler
#'
#' @param noise A sampler created by [fgn_scalar()], [fgn_quaternion()] or [fgn_octonion()].
#' @return `fgn_seed()` returns the seed as a decimal string (the exact unsigned 64-bit value), `fgn_rank()`
#'   the rank as an integer and `fgn_model()` the architecture name (`"scalar"`, `"quaternion"` or
#'   `"octonion"`).
#' @examples
#' noise <- fgn_quaternion("0xFF", rank = 3)
#' fgn_seed(noise)
#' fgn_rank(noise)
#' fgn_model(noise)
#' @export
fgn_seed <- function(noise) {
  check_noise(noise)
  noise$seed
}

#' @rdname fgn_seed
#' @export
fgn_rank <- function(noise) {
  check_noise(noise)
  noise$rank
}

#' @rdname fgn_seed
#' @export
fgn_model <- function(noise) {
  check_noise(noise)
  noise$model
}

#' Same model and rank, different seed
#'
#' @param noise A sampler.
#' @param seed The new seed (see [fgn_noise] for the accepted forms).
#' @return A new sampler.
#' @examples
#' fgn_with_seed(fgn_scalar(1, rank = 2), "9007199254740993")
#' @export
fgn_with_seed <- function(noise, seed) {
  check_noise(noise)
  new_noise(noise$model, native(native_with_seed, noise$model, seed, noise$rank), noise$rank)
}

#' Constants of the numerical contract
#'
#' @return A list with `coordinate_limit` (`2^40`, the largest absolute coordinate), `max_dimension` and
#'   `max_rank`.
#' @examples
#' fgn_limits()
#' @export
fgn_limits <- function() {
  native(native_limits)
}

model_title <- c(
  scalar = "Scalar (complex phase)",
  quaternion = "Quaternion (Hopf S^3)",
  octonion = "Octonion Tree (rank one)"
)

#' @export
format.fgn_noise <- function(x, ...) {
  rank <- if (x$model == "octonion") "" else paste0(", rank ", x$rank)
  paste0("<", class(x)[1L], "> seed ", x$seed, rank)
}

#' @export
print.fgn_noise <- function(x, ...) {
  cat("<", class(x)[1L], "> Factorized Gradient Noise: ", model_title[[x$model]], "\n", sep = "")
  cat("  seed: ", x$seed, "\n", sep = "")
  cat("  rank: ", x$rank, if (x$model == "octonion") " (fixed)" else "", "\n", sep = "")
  invisible(x)
}

#' @export
as.character.fgn_noise <- function(x, ...) {
  format(x)
}

#' @export
all.equal.fgn_noise <- function(target, current, ...) {
  if (!is_noise(current)) return("`current` is not an FGN sampler")
  if (identical(unclass(target)[c("model", "seed", "rank")], unclass(current)[c("model", "seed", "rank")])) {
    TRUE
  } else {
    "samplers differ in model, seed or rank"
  }
}
