# Simulators of the Gaussian functional limits of the article.
#
# These draw from the *limit laws* (random Gaussian mixtures and waves). They are NOT samplers of the finite
# dimensional FGN field: nothing here calls the Rust core, and a draw must not be read as a field value of
# any finite model. They exist to visualize the limit theorems and to test them against the seeded ensembles.

# complex scalar leaf: knots b_k = s_k * i^k (fair signs), B(x) = p0(tau) b_k + p1(tau) b_{k+1}
scalar_leaf <- function(x, signs, first_knot) {
  k <- floor(x)
  tau <- x - k
  idx <- k - first_knot + 1L
  quarter <- c(1i, -1, -1i, 1)  # i^(k+1) for k = 0, 1, 2, 3 (i^k at index k + 1 below)
  power <- function(kk) c(1, 1i, -1, -1i)[(kk %% 4L) + 1L]
  weights0(tau) * signs[idx] * power(k) + weights1(tau) * signs[idx + 1L] * power(k + 1L)
}

check_rank_count <- function(R) as_count(R, "R")

#' Axial Gaussian mixture limit
#'
#' Draws paths of the axial functional limit (Theorem "Axial functional limit" of the article)
#' `Y(t) = sqrt(mu / R) sum_r <Z_r, B_r(t)>`, where `Z_r` are independent `N(0, I_d)` vectors and `B_r` are
#' independent retained unmarked leaf paths evaluated at the common phase `U + t`. Conditionally on the retained
#' paths `Y` is Gaussian, so unconditionally it is a **Gaussian mixture**: the conditional covariance
#' `(mu / R) sum_r <B_r(s), B_r(t)>` varies from draw to draw while the variance is always `mu`.
#'
#' The retained path laws used are those stated in the article for the ideal model: scalar knots `s_k i^k` with
#' fair signs `s_k` (`d = 2`) and, for the octonion tree, `d = 8` knot vectors with independent signs divided by
#' two on the four channels of the knot's parity grade. The quaternion knot law is not simulated here.
#' The draws are limit-law draws, **not** values of a finite-dimensional FGN sampler.
#'
#' @param t Numeric vector of positions along the moving axis.
#' @param R Rank.
#' @param model `"scalar"` or `"octonion"`.
#' @param B Number of draws.
#' @param rng_seed Seed for R's random number generator (restored afterwards).
#' @return A `B x length(t)` matrix; attributes `phase` (the common phase of each draw) and `model`.
#' @examples
#' paths <- fgn_limit_axial(seq(0, 6, length.out = 241), R = 1, B = 5, rng_seed = 1)
#' dim(paths)
#' # unconditional variance mu, with no dependence on R
#' draws <- fgn_limit_axial(0.3, R = 3, B = 4000, rng_seed = 2)
#' c(var(draws[, 1]), fgn_constants()[["mu"]])
#' @export
fgn_limit_axial <- function(t, R = 1, model = c("scalar", "octonion"), B = 100, rng_seed = NULL) {
  model <- match.arg(model)
  R <- check_rank_count(R)
  B <- as_count(B, "B")
  if (!is.numeric(t) || anyNA(t) || any(!is.finite(t))) stop("`t` must be finite numbers", call. = FALSE)
  mu <- fgn_constants()[["mu"]]
  d <- if (model == "scalar") 2L else 8L
  with_rng_seed(rng_seed, {
    out <- matrix(0, B, length(t))
    phase <- stats::runif(B, 0, 2)
    for (b in seq_len(B)) {
      x <- phase[b] + t
      first <- floor(min(x))
      count <- floor(max(x)) - first + 2L
      total <- numeric(length(t))
      for (r in seq_len(R)) {
        z <- stats::rnorm(d)
        if (model == "scalar") {
          signs <- sample(c(-1, 1), count + 1L, replace = TRUE)
          leaf <- scalar_leaf(x, signs, first)
          total <- total + z[1L] * Re(leaf) + z[2L] * Im(leaf)
        } else {
          k <- floor(x)
          tau <- x - k
          signs <- matrix(sample(c(-0.5, 0.5), 4L * (count + 1L), replace = TRUE), ncol = 4L)
          idx <- k - first + 1L
          even <- (k %% 2L) == 0L
          # the knot of parity grade g occupies channels 4g + 1..4g + 4
          contribute <- function(ix, w, par) {
            ch <- ifelse(par == 0L, 0L, 4L)
            rowsum_dot <- vapply(seq_along(ix), function(i) sum(z[ch[i] + 1:4] * signs[ix[i], ]), numeric(1))
            w * rowsum_dot
          }
          total <- total + contribute(idx, weights0(tau), k %% 2L) + contribute(idx + 1L, weights1(tau), (k + 1L) %% 2L)
        }
      }
      out[b, ] <- sqrt(mu / R) * total
    }
    attr(out, "phase") <- phase
    attr(out, "model") <- model
    out
  })
}

#' Hybrid functional limit: retained rows and a diffuse random wave
#'
#' Draws from the scalar hybrid limit (Theorem "Hybrid functional limit")
#' `W(z) = sqrt(2/R) Re sum_r Z_r exp(i omega_r' z) prod_j B_rj(U_j + l_j' z)`,
#' where `Z_r` are iid proper complex Gaussians with `E|Z_r|^2 = mu`, `omega_r ~ N(0, a_diff Sigma)` are iid
#' random frequencies, `B_rj` are independent scalar unmarked leaf paths and `U_j` are uniform phases shared
#' by all ranks. With no retained rows and `Sigma = I` this is a pure *diffuse random wave*.
#'
#' These are limit-law draws, **not** samples of a finite-dimensional FGN field.
#'
#' @param z Numeric matrix of observation points, one per row (`p` columns), or a vector for `p = 1`.
#' @param R Rank.
#' @param retained Matrix of retained rows `l_j`, one per row with `p` columns (default: none).
#' @param Sigma Diffuse Gram limit (a `p x p` positive semidefinite matrix; default identity).
#' @param B Number of draws.
#' @param rng_seed Seed for R's random number generator.
#' @return A `B x nrow(z)` matrix.
#' @examples
#' z <- seq(0, 8, length.out = 321)
#' waves <- fgn_limit_hybrid(z, R = 2, B = 3, rng_seed = 1)
#' dim(waves)
#' @export
fgn_limit_hybrid <- function(z, R = 1, retained = NULL, Sigma = NULL, B = 100, rng_seed = NULL) {
  R <- check_rank_count(R)
  B <- as_count(B, "B")
  z <- if (is.null(dim(z))) matrix(z, ncol = 1L) else as_points(z, "z")
  p <- ncol(z)
  Sigma <- if (is.null(Sigma)) diag(p) else Sigma
  if (!is.matrix(Sigma) || !all(dim(Sigma) == p) || !isTRUE(all.equal(Sigma, t(Sigma))) ||
      any(eigen(Sigma, symmetric = TRUE, only.values = TRUE)$values < -1e-10)) {
    stop("`Sigma` must be a symmetric positive semidefinite ", p, " x ", p, " matrix", call. = FALSE)
  }
  retained <- if (is.null(retained)) matrix(0, 0, p) else {
    if (is.null(dim(retained))) matrix(retained, ncol = p) else as_points(retained, "retained")
  }
  if (ncol(retained) != p) stop("`retained` must have ", p, " columns", call. = FALSE)
  k_ret <- nrow(retained)
  const <- fgn_constants()
  sigma_root <- sqrt(const[["a_diff"]]) * with(eigen(Sigma, symmetric = TRUE),
    vectors %*% diag(sqrt(pmax(values, 0)), p) %*% t(vectors))
  with_rng_seed(rng_seed, {
    out <- matrix(0, B, nrow(z))
    for (b in seq_len(B)) {
      phase <- stats::runif(k_ret, 0, 2)
      total <- numeric(nrow(z))
      for (r in seq_len(R)) {
        zr <- complex(real = stats::rnorm(1, sd = sqrt(const[["mu"]] / 2)),
                      imaginary = stats::rnorm(1, sd = sqrt(const[["mu"]] / 2)))
        omega <- as.numeric(sigma_root %*% stats::rnorm(p))
        wave <- exp(1i * as.numeric(z %*% omega))
        for (j in seq_len(k_ret)) {
          x <- phase[j] + as.numeric(z %*% retained[j, ])
          first <- floor(min(x))
          signs <- sample(c(-1, 1), floor(max(x)) - first + 3L, replace = TRUE)
          wave <- wave * scalar_leaf(x, signs, first)
        }
        total <- total + Re(zr * wave)
      }
      out[b, ] <- sqrt(2 / R) * total
    }
    out
  })
}

#' Joint dimension-rank Gaussian limit
#'
#' Draws centered Gaussian fields with the kernels of the joint dimension-rank theorem:
#'
#' * `shift = "common"` (a **retained-phase Gaussian mixture**): conditionally on the retained phases `U`
#'   the covariance is `mu exp(-a_diff h' Sigma h / 2) prod_j L0(U_j + l_j' z, U_j + l_j' w)`; every draw uses a
#'   fresh uniform `U`, so the unconditional law is a mixture of Gaussians with nonconstant conditional covariance
#'   when some `l_j` is nonzero;
#' * `shift = "independent"`: the deterministic kernel `mu exp(-a_diff h' Sigma h / 2) prod_j L(l_j' h)`.
#'
#' The fields are sampled on the grid `z` by factorizing the kernel matrix (eigendecomposition with negative
#' round-off clipped), so the cost is cubic in `nrow(z)`. These are limit-law draws and **not** samples of a
#' finite-dimensional FGN field.
#'
#' @inheritParams fgn_limit_hybrid
#' @param shift `"common"` or `"independent"`.
#' @return A `B x nrow(z)` matrix; the attribute `phase` holds the `U` of each draw for `shift = "common"`.
#' @examples
#' z <- seq(0, 6, length.out = 121)
#' common <- fgn_limit_joint(z, retained = 1, shift = "common", B = 3, rng_seed = 1)
#' indep <- fgn_limit_joint(z, retained = 1, shift = "independent", B = 3, rng_seed = 1)
#' dim(common)
#' @export
fgn_limit_joint <- function(z, retained = NULL, Sigma = NULL, shift = c("common", "independent"), B = 100,
                            rng_seed = NULL) {
  shift <- match.arg(shift)
  B <- as_count(B, "B")
  z <- if (is.null(dim(z))) matrix(z, ncol = 1L) else as_points(z, "z")
  p <- ncol(z)
  nz <- nrow(z)
  if (nz > 1500) stop("`z` has too many points for a dense kernel factorization (at most 1500)", call. = FALSE)
  Sigma <- if (is.null(Sigma)) diag(p) else Sigma
  if (!is.matrix(Sigma) || !all(dim(Sigma) == p)) stop("`Sigma` must be a ", p, " x ", p, " matrix", call. = FALSE)
  retained <- if (is.null(retained)) matrix(0, 0, p) else {
    if (is.null(dim(retained))) matrix(retained, ncol = p) else as_points(retained, "retained")
  }
  if (ncol(retained) != p) stop("`retained` must have ", p, " columns", call. = FALSE)
  const <- fgn_constants()
  diffs_x <- outer(seq_len(nz), seq_len(nz), function(i, j) i)  # row index helper
  gaussian_part <- function() {
    quad <- matrix(0, nz, nz)
    for (a in seq_len(p)) for (b in seq_len(p)) {
      quad <- quad + Sigma[a, b] * outer(z[, a], z[, a], "-") * outer(z[, b], z[, b], "-")
    }
    const[["mu"]] * exp(-0.5 * const[["a_diff"]] * quad)
  }
  base <- gaussian_part()
  retained_projection <- retained %*% t(z)   # k x nz
  sample_gaussian <- function(kernel) {
    e <- eigen((kernel + t(kernel)) / 2, symmetric = TRUE)
    root <- e$vectors %*% diag(sqrt(pmax(e$values, 0)), nz)
    as.numeric(root %*% stats::rnorm(nz))
  }
  independent_kernel <- NULL
  if (shift == "independent") {
    kernel <- base
    for (j in seq_len(nrow(retained))) {
      lagmat <- outer(retained_projection[j, ], retained_projection[j, ], "-")
      vals <- fgn_kernels(unique(round(as.numeric(lagmat), 12)), "L")
      lookup <- stats::setNames(vals, as.character(unique(round(as.numeric(lagmat), 12))))
      kernel <- kernel * matrix(lookup[as.character(round(as.numeric(lagmat), 12))], nz, nz)
    }
    independent_kernel <- kernel
  }
  with_rng_seed(rng_seed, {
    out <- matrix(0, B, nz)
    phases <- matrix(0, B, nrow(retained))
    for (b in seq_len(B)) {
      if (shift == "independent") {
        out[b, ] <- sample_gaussian(independent_kernel)
      } else {
        kernel <- base
        u <- stats::runif(nrow(retained), 0, 2)
        phases[b, ] <- u
        for (j in seq_len(nrow(retained))) {
          s <- u[j] + retained_projection[j, ]
          kernel <- kernel * matrix(fgn_kernels(rep(s, times = nz), "L0", rep(s, each = nz)), nz, nz)
        }
        out[b, ] <- sample_gaussian(kernel)
      }
    }
    if (shift == "common") attr(out, "phase") <- phases
    out
  })
}
