# A symmetric Gram matrix may be singular, for example with repeated points.
gaussian_factor <- function(covariance) {
  decomposition <- eigen(covariance, symmetric = TRUE)
  values <- decomposition$values
  tolerance <- 64 * .Machine$double.eps * nrow(covariance) * max(abs(values))
  if (any(values < -tolerance)) {
    stop("Gaussian control covariance is not positive semidefinite within tolerance", call. = FALSE)
  }
  keep <- values > tolerance
  sweep(decomposition$vectors[, keep, drop = FALSE], 2L, sqrt(values[keep]), "*")
}

control_covariance <- function(points, shift = NULL) {
  m <- nrow(points)
  if (!is.null(shift)) points <- sweep(points, 2L, shift, "+")
  covariance <- matrix(0, m, m)
  for (i in seq_len(m)) {
    for (j in seq_len(i)) {
      x <- points[i, ]
      y <- points[j, ]
      value <- if (is.null(shift)) covariance_row(y - x, NULL, NULL, "stationary") else
        phase_covariance_points(x, y)
      covariance[i, j] <- covariance[j, i] <- value
    }
  }
  covariance
}

#' Sample an ideal Gaussian control on a finite observation set
#'
#' The stationary control samples a zero-mean multivariate Gaussian with the
#' ideal FGN covariance [fgn_covariance()]. The Gaussian-gradient control
#' samples a fresh uniform shift on `[0, 2)^n` each draw, shared by every
#' observation in that draw, and uses the Gaussian covariance conditional on
#' that shift. This gives the law of the independent Gaussian lattice-gradient
#' interpolant without enumerating lattice vertices. Both controls have the
#' same unconditional covariance. The Gaussian-gradient control is a Gaussian
#' mixture, and its conditional variance generally changes with the shift.
#' These are ideal reference ensembles independent of the FGN hash samplers.
#'
#' @param points Numeric matrix or data frame with one finite point per row and
#'   one dimension per column. Coordinates must have absolute value at most
#'   `2^40`. At most 512 observations are supported.
#' @param type `"stationary"` or `"gaussian_gradient"`.
#' @param B Number of independent draws.
#' @param rng_seed Optional R RNG seed. The previous RNG state is restored when supplied.
#' @return A numeric matrix with `B` rows and one column per observation.
#' @section Computation:
#' For `m` observations in `n` dimensions the dense covariance takes roughly
#' `O(m^2 n)` work to assemble and `O(m^2)` storage. Its symmetric eigendecomposition
#' takes `O(m^3)` work. The stationary factor is reused across draws. The shifted
#' control recomputes both for every draw, so it is intended for small observation
#' sets. Eigenvalues within `64 * .Machine$double.eps * m * max(abs(eigenvalues))`
#' of zero are set to zero, including small negative roundoff. More negative
#' eigenvalues cause an error. Repeated points and zero-variance observations are
#' supported.
#' @examples
#' pts <- rbind(c(0, 0), c(2, 0))
#' x <- fgn_gaussian_control(pts, B = 500, rng_seed = 10)
#' y <- fgn_gaussian_control(pts, "gaussian_gradient", B = 500, rng_seed = 11)
#' rbind(stationary = c(cov(x)[1, 2], cor(x^2)[1, 2]),
#'       gaussian_gradient = c(cov(y)[1, 2], cor(y^2)[1, 2]))
#' @export
fgn_gaussian_control <- function(points, type = c("stationary", "gaussian_gradient"),
                                 B = 1000, rng_seed = NULL) {
  points <- as_points(points)
  type <- match.arg(type)
  B <- as_count(B, "B")
  m <- nrow(points)
  n <- ncol(points)
  if (m > 512L || n == 0L || any(!is.finite(points) | abs(points) > 2^40)) {
    stop("Supply at most 512 finite points with at least one dimension and |coordinate| <= 2^40",
         call. = FALSE)
  }
  with_rng_seed(rng_seed, {
    out <- matrix(0, B, m)
    if (!is.null(rownames(points))) colnames(out) <- rownames(points)
    if (m == 0L) return(out)
    if (type == "stationary") {
      factor <- gaussian_factor(control_covariance(points))
      if (ncol(factor) > 0L) {
        z <- matrix(stats::rnorm(B * ncol(factor)), nrow = B)
        out[,] <- tcrossprod(z, factor)
      }
    } else {
      for (b in seq_len(B)) {
        shift <- stats::runif(n, 0, 2)
        factor <- gaussian_factor(control_covariance(points, shift))
        if (ncol(factor) > 0L) out[b, ] <- factor %*% stats::rnorm(ncol(factor))
      }
    }
    out
  })
}
