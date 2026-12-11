# Ideal stationary FGN theory: interpolation kernels, constants, covariance and the Axial Parity Law.
# Definitions follow Section "Covariance and persistent dependence" of the FGN article
# (https://doi.org/10.5281/zenodo.25058208). Everything here describes the *ideal* model (independent
# nodal inputs); the seeded implementation illustrates it without assuming ideal independence.

# ---------------------------------------------------------------- quadrature ---

gauss_legendre <- local({
  cache <- list()
  function(n) {
    key <- as.character(n)
    if (is.null(cache[[key]])) {
      i <- seq_len(n - 1L)
      b <- i / sqrt(4 * i^2 - 1)
      jacobi <- matrix(0, n, n)
      jacobi[cbind(i, i + 1L)] <- b
      jacobi[cbind(i + 1L, i)] <- b
      e <- eigen(jacobi, symmetric = TRUE)
      ord <- order(e$values)
      cache[[key]] <<- list(x = e$values[ord], w = 2 * e$vectors[1, ord]^2)
    }
    cache[[key]]
  }
})

# integral of fun over [a, b] with `pieces` Gauss-Legendre panels of `order` nodes
integrate_gl <- function(fun, a, b, order = 48L) {
  gl <- gauss_legendre(order)
  half <- (b - a) / 2
  sum(gl$w * fun(a + half * (gl$x + 1))) * half
}

# --------------------------------------------------------------- the leaf kernels ---

fade <- function(t) 6 * t^5 - 15 * t^4 + 10 * t^3

# p0(t), p1(t): the normalized interpolation weights on [0, 1]
weights0 <- function(t) {
  f <- fade(t)
  (1 - f) / sqrt((1 - f)^2 + f^2)
}
weights1 <- function(t) {
  f <- fade(t)
  f / sqrt((1 - f)^2 + f^2)
}

# psi(s) = phi(s) / sqrt(sum_k phi(s - k)^2) = p0(|s|) on [-1, 1], zero elsewhere
psi <- function(s) {
  a <- abs(s)
  out <- numeric(length(s))
  inside <- a <= 1
  out[inside] <- weights0(a[inside])
  out
}

chi <- function(s) s * psi(s)

# H(s) = sum_k chi(s - k)^2, one-periodic with its only zero modulo one at the integers
periodic_h <- function(s) {
  t <- s - floor(s)
  t^2 * weights0(t)^2 + (1 - t)^2 * weights1(t)^2
}

constants_cache <- new.env(parent = emptyenv())

# derivative of p0 on (0, 1): -30 t^2 (1-t)^2 f / ((1-f)^2 + f^2)^(3/2)
dweights0 <- function(t) {
  f <- fade(t)
  -30 * t^2 * (1 - t)^2 * f / ((1 - f)^2 + f^2)^1.5
}

#' Constants of the ideal FGN model
#'
#' The constants that enter the covariance and the Axial Parity Law, evaluated by Gauss-Legendre quadrature
#' (accurate to about machine precision):
#'
#' * `mu` is the stationary variance, `mu = integral over [0,1] of H`, where `H(s) = sum_k chi(s - k)^2`
#'   is the one-periodic variance profile (it has a unique zero modulo one);
#' * `nu = integral over [0,1] of (H - mu)^2` is the variance of that profile over a uniform phase;
#' * `J = integral over [0,1] of (p0^2 - p1^2)^2` (the article states 0.751792306139...);
#' * `a_diff = integral over the real line of psi'(s)^2`, the diffusion constant of the Hessian-scale limit.
#'
#' Here `p0, p1` are the normalized quintic weights, `psi` the normalized interpolation kernel and
#' `chi(s) = s psi(s)`; see [fgn_kernels()].
#'
#' @return A named numeric vector `c(mu, nu, J, a_diff)`.
#' @references Menšikovs, A. (2026). *Factorized Gradient Noise: Algorithms, Applications and Mathematical
#'   Foundations*. <https://doi.org/10.5281/zenodo.25058208>, equations for `mu`, `nu`, `J` and `a_diff`.
#' @examples
#' fgn_constants()
#' @export
fgn_constants <- function() {
  if (is.null(constants_cache$value)) {
    h <- function(t) periodic_h(t)
    mu <- integrate_gl(h, 0, 1, 64L)
    nu <- integrate_gl(function(t) (h(t) - mu)^2, 0, 1, 64L)
    j <- integrate_gl(function(t) (weights0(t)^2 - weights1(t)^2)^2, 0, 1, 64L)
    a_diff <- 2 * integrate_gl(function(t) dweights0(t)^2, 0, 1, 64L)
    constants_cache$value <- c(mu = mu, nu = nu, J = j, a_diff = a_diff)
  }
  constants_cache$value
}

# autocorrelation integral of g over the real line at lag |h|, for g supported on [-1, 1]
autocorrelation <- function(g, h) {
  vapply(abs(h), function(lag) {
    if (lag >= 2) return(0)
    # pieces of g(s) g(s + lag) on s in [-1, 1 - lag]: breakpoints at -1, -lag, 0, 1 - lag
    knots <- sort(unique(c(-1, -lag, 0, 1 - lag)))
    knots <- knots[knots >= -1 & knots <= 1 - lag]
    total <- 0
    for (k in seq_len(length(knots) - 1L)) {
      if (knots[k + 1L] > knots[k]) {
        total <- total + integrate_gl(function(s) g(s) * g(s + lag), knots[k], knots[k + 1L], 40L)
      }
    }
    total
  }, numeric(1))
}

#' The interpolation kernels of the FGN covariance
#'
#' Numerical evaluation of the kernels of the ideal model:
#'
#' * `"psi"`: the normalized interpolation kernel, `psi(s) = phi(s) / sqrt(sum_k phi(s - k)^2)` with
#'   `phi(s) = 1 - f(|s|)` on `[-1, 1]` and the quintic fade `f(t) = 6t^5 - 15t^4 + 10t^3`;
#' * `"chi"`: `chi(s) = s psi(s)`, the displacement-weighted kernel;
#' * `"H"`: the one-periodic variance profile `H(s) = sum_k chi(s - k)^2`;
#' * `"L"`: the autocorrelation `L(h) = integral of psi(s) psi(s + h) ds` (`L(0) = 1`, zero for `|h| >= 2`);
#' * `"M"`: the autocorrelation `M(h) = integral of chi(s) chi(s + h) ds` (`M(0) = mu`);
#' * `"L0"`, `"M0"`: the phase-conditional versions `sum_k psi(s - k) psi(t - k)` and
#'   `sum_k chi(s - k) chi(t - k)` of two arguments `s` and `t`.
#'
#' `L` and `M` are computed by Gauss-Legendre quadrature on the smooth pieces of the integrand (all
#' breakpoints are integrated exactly), so they are accurate to about machine precision.
#'
#' @param x Numeric vector: the argument `s` (or the lag `h` for `"L"` and `"M"`).
#' @param which One of `"psi"`, `"chi"`, `"H"`, `"L"`, `"M"`, `"L0"`, `"M0"`.
#' @param y Second argument `t` for `"L0"` and `"M0"` (recycled against `x`).
#' @return A numeric vector.
#' @examples
#' fgn_kernels(c(0, 0.5, 1, 1.5), "L")
#' fgn_kernels(0, "M")           # equals the stationary variance mu
#' fgn_constants()[["mu"]]
#' fgn_kernels(seq(0, 1, 0.25), "H")
#' @export
fgn_kernels <- function(x, which = c("psi", "chi", "H", "L", "M", "L0", "M0"), y = NULL) {
  which <- match.arg(which)
  if (!is.numeric(x) || anyNA(x) || any(!is.finite(x))) stop("`x` must be finite numbers", call. = FALSE)
  if (which %in% c("L0", "M0")) {
    if (is.null(y)) stop("`y` is required for \"", which, "\"", call. = FALSE)
    if (!is.numeric(y) || anyNA(y) || any(!is.finite(y))) stop("`y` must be finite numbers", call. = FALSE)
    len <- max(length(x), length(y))
    x <- rep_len(x, len)
    y <- rep_len(y, len)
    g <- if (which == "L0") psi else chi
    out <- numeric(len)
    base <- floor(x)
    for (k in -2:3) {
      shift <- base + k
      out <- out + g(x - shift) * g(y - shift)
    }
    return(out)
  }
  switch(which,
    psi = psi(x),
    chi = chi(x),
    H = periodic_h(x),
    L = autocorrelation(psi, x),
    M = autocorrelation(chi, x)
  )
}

# sum over i of m[i] * prod_{l != i} l[l], without division (l may contain zeros)
marked_product <- function(m, l) {
  n <- length(l)
  prefix <- c(1, cumprod(l))[seq_len(n)]
  suffix <- rev(c(1, cumprod(rev(l))))[-1L]
  sum(m * prefix * suffix)
}

#' Ideal covariance of Factorized Gradient Noise
#'
#' The covariance of the **ideal** stationary model (independent nodal inputs), evaluated from the exact
#' normalized interpolation kernels of the article. Three different objects must not be confused:
#'
#' * **Ideal stationary covariance** (`type = "stationary"`, the default):
#'   `K_n(h) = (1/n) sum_i M(h_i) prod_{l != i} L(h_l)`, the covariance of the field averaged over the
#'   uniform lattice phase. `K_n(0) = mu`, and `K_n(h) = 0` as soon as one `|h_i| >= 2`. It holds for the
#'   common and for the independent rank shifts.
#' * **Covariance conditional on the lattice phase** (`type = "phase"`):
#'   `K_n^U(x, y) = (1/n) sum_i M0(z_i, w_i) prod_{l != i} L0(z_l, w_l)` with `z = x + U`, `w = y + U`
#'   (and `y = x + h`). It depends on the base point `x` and on the phase `U`, and it is **not** stationary.
#' * **Empirical seeded covariance**: what [fgn_empirical_covariance()] measures on the seeded
#'   implementation. It estimates the stationary covariance only on average over seeds and shifts.
#'
#' @param h A numeric vector of length `n` (one lag per coordinate) or a matrix with one lag vector per row.
#' @param x,phase Base point and lattice phase `U` (numeric vectors of length `n`), only for
#'   `type = "phase"`.
#' @param type `"stationary"` or `"phase"`.
#' @return A number (vector input) or a numeric vector with one value per row (matrix input).
#' @references Menšikovs, A. (2026), <https://doi.org/10.5281/zenodo.25058208>, Section "The common
#'   covariance and its Gaussian controls".
#' @seealso [fgn_kernels()], [fgn_empirical_covariance()], [fgn_axial_parity()]
#' @examples
#' fgn_covariance(c(0, 0, 0))                 # the variance mu
#' fgn_covariance(c(0.5, 0, 0))               # a half-lattice lag on one axis
#' fgn_covariance(c(2, 0.3, 0.1))             # zero: a lag of at least 2 on any axis
#'
#' # phase average of the conditional covariance equals the stationary one (one axis)
#' u <- (seq_len(2000) - 0.5) / 2000
#' mean(vapply(u, function(p) fgn_covariance(0.7, x = 0, phase = p, type = "phase"), 0))
#' fgn_covariance(0.7)
#' @export
fgn_covariance <- function(h, x = NULL, phase = NULL, type = c("stationary", "phase")) {
  type <- match.arg(type)
  if (is.null(dim(h))) {
    return(covariance_row(h, x, phase, type))
  }
  h <- as_points(h, "h")
  vapply(seq_len(nrow(h)), function(i) {
    covariance_row(h[i, ], if (is.matrix(x)) x[i, ] else x, if (is.matrix(phase)) phase[i, ] else phase, type)
  }, numeric(1))
}

covariance_row <- function(h, x, phase, type) {
  if (!is.numeric(h) || anyNA(h) || any(!is.finite(h)) || !length(h)) {
    stop("`h` must be a non-empty vector of finite lags", call. = FALSE)
  }
  n <- length(h)
  if (type == "stationary") {
    return(marked_product(fgn_kernels(h, "M"), fgn_kernels(h, "L")) / n)
  }
  if (is.null(x) || is.null(phase)) stop("`x` and `phase` are required for type = \"phase\"", call. = FALSE)
  if (length(x) != n || length(phase) != n) stop("`x` and `phase` must have the length of `h`", call. = FALSE)
  z <- x + phase
  phase_covariance_points(z, z + h)
}

phase_covariance_points <- function(z, w) {
  marked_product(fgn_kernels(z, "M0", w), fgn_kernels(z, "L0", w)) / length(z)
}

state_width <- c(scalar = 2L, quaternion = 4L, octonion = 8L)

#' The Axial Parity Law
#'
#' Theoretical square correlation `Corr(X^2, Y^2)` of the ideal field at two points `x` and `y = x + m e_j`
#' separated by a **far axial lag** `m` (a whole number with `|m| >= 2`), from Proposition "Axial Parity Law
#' for Factorized Gradient Noise" of the article.
#'
#' Let `d` be the state width (2, 4 and 8 for the scalar, quaternion and octonion architectures), `R` the rank,
#' `n` the dimension, `a_m = (1 + (-1)^m J) / d`. For a **common shift** the proposition gives
#' \eqn{E\,C^2 = \frac{a_m}{R n^2}((n-1)^2\mu^2 + (n-1)\nu)}{E C^2 = a_m / (R n^2) ((n-1)^2 mu^2 + (n-1) nu)}
#' (exact), and
#' \deqn{\mathrm{Corr}(X^2, Y^2) = \frac{\nu/n + 2 E C^2 + \bar\kappa_{xy}}{2\mu^2 + 3\nu/n + \bar\kappa_{xx}}
#'   = \frac{1 + (-1)^m J}{dR} + \frac{\nu}{2\mu^2 n} + O_d((Rn)^{-1} + n^{-2}).}{Corr = (nu/n + 2 E C^2 + kappa_xy) /
#'   (2 mu^2 + 3 nu/n + kappa_xx) = (1 + (-1)^m J)/(d R) + nu/(2 mu^2 n) + O(...).}
#' With **independent rank shifts** the terms `nu/n` and `3 nu/n` are divided by `R` and `E C^2` is unchanged
#' (the cumulant corrections are `1/R` times an average of single-rank corrections).
#'
#' The two-scale expansion in Section 8.2, equation (9), retains the phase contribution but leaves
#' other terms of order `1/(R n)` in its remainder. At fixed rank the phase term alone does not give
#' the full first-order correction. For modest dimensions use the finite-dimensional comparisons.
#'
#' The function returns:
#'
#' * `leading_asymptotic`: the fixed-rank limit;
#' * `asymptotic_with_phase`: the two displayed terms of equation (9) (`leading` is its existing alias);
#' * `expected_c2`: the exact value of `E C^2`;
#' * `ratio_without_cumulants`: the exact ratio **with the fourth-cumulant corrections `kappa` set to zero**;
#'   it differs from the true correlation by terms of order `1/(R n)`, bounded in the common-shift case by
#'   `cumulant_bound = (d + 3) / (R n)` for the concrete standardized marks (`M4 = d`) for each cumulant.
#'
#' The finite-dimensional ratio including averaged conditional cumulants is returned as `ratio_exact`
#' for the original Scalar, Quaternion and Octonion marked laws, with `kappa_xy` and `kappa_xx`.
#' These formulas use the historical fourth-moment audit. They apply to the ideal independent nodal
#' laws, including the independent-rank extension. An explicit width different from the selected
#' architecture's width leaves all three exact fields `NA`.
#'
#' @section Scope:
#' Lags with `|m| < 2` (including `m = 0` and non-integer lags), `n < 2` and non-integer `R`, `n` are rejected:
#' the law is only established for far axial pairs. The unconditional square correlation of the **seeded**
#' implementation is not claimed to equal these ideal predictions; compare with [fgn_square_correlation()].
#' The octonion tree is a rank-one model in the sampler; predictions for `rank > 1` with
#' `model = "octonion"` are theoretical (the mathematical rank extension averages independent trees) and are
#' reported with a `note`.
#'
#' @param lag Whole number `m` with `|m| >= 2`.
#' @param n Dimension (at least 2).
#' @param rank Rank `R`.
#' @param model `"scalar"`, `"quaternion"` or `"octonion"`; sets the state width `d`.
#' @param d Optional state width overriding `model` (a positive whole number).
#' @param shift `"common"` or `"independent"` rank shifts.
#' @return An object of class `fgn_parity`: a list with the elements `leading`, `expected_c2`,
#'   `leading_asymptotic`, `asymptotic_with_phase`, `ratio_without_cumulants`, `ratio_exact`,
#'   `kappa_xy`, `kappa_xx`, `cumulant_bound` (`NA` for independent shifts), the inputs and the constants.
#' @references Menšikovs, A. (2026), <https://doi.org/10.5281/zenodo.25058208>, Axial Parity Law.
#' @seealso [fgn_square_correlation()], [fgn_constants()]
#' @examples
#' fgn_axial_parity(lag = 2, n = 8, rank = 1, model = "scalar")
#' # odd lags have the opposite parity sign
#' c(even = fgn_axial_parity(2, 8, 1, "quaternion")$leading,
#'   odd  = fgn_axial_parity(3, 8, 1, "quaternion")$leading)
#' @export
fgn_axial_parity <- function(lag, n, rank = 1, model = c("scalar", "quaternion", "octonion"), d = NULL,
                             shift = c("common", "independent")) {
  model <- match.arg(model)
  shift <- match.arg(shift)
  if (!is.numeric(lag) || length(lag) != 1L || !is.finite(lag) || lag != floor(lag)) {
    stop("`lag` must be a single whole number", call. = FALSE)
  }
  if (abs(lag) < 2) {
    stop("unsupported lag ", lag, ": the Axial Parity Law is established for far axial lags |m| >= 2",
         call. = FALSE)
  }
  n <- as_count(n, "n", min = 2)
  rank <- as_count(rank, "rank")
  width <- if (is.null(d)) state_width[[model]] else as_count(d, "d")
  const <- fgn_constants()
  mu <- const[["mu"]]
  nu <- const[["nu"]]
  j <- const[["J"]]
  sign_m <- if (lag %% 2 == 0) 1 else -1
  a_m <- (1 + sign_m * j) / width
  c2 <- a_m / (rank * n^2) * ((n - 1)^2 * mu^2 + (n - 1) * nu)
  r_shift <- if (shift == "common") 1 else rank
  leading_asymptotic <- a_m / rank
  leading <- leading_asymptotic + nu / (2 * mu^2 * n * r_shift)
  numerator <- nu / (n * r_shift) + 2 * c2
  denominator <- 2 * mu^2 + 3 * nu / (n * r_shift)
  kappa <- c(xx = NA_real_, xy = NA_real_)
  if (width == state_width[[model]]) {
    kappa <- axial_cumulants(model, n, rank, j, sign_m)
  }
  note <- NULL
  if (is.null(d) && model == "octonion" && rank > 1) {
    note <- paste("rank > 1 for the octonion tree is a mathematical prediction (averaging independent",
                  "trees); the sampler implements rank one only")
  }
  structure(
    list(lag = lag, n = n, rank = rank, d = width, model = model, shift = shift,
         leading = leading, leading_asymptotic = leading_asymptotic,
         asymptotic_with_phase = leading, expected_c2 = c2,
         ratio_without_cumulants = numerator / denominator,
         ratio_exact = (numerator + kappa[["xy"]]) / (denominator + kappa[["xx"]]),
         kappa_xy = kappa[["xy"]], kappa_xx = kappa[["xx"]],
         cumulant_bound = if (shift == "common") (width + 3) / (rank * n) else NA_real_,
         constants = const, note = note),
    class = "fgn_parity"
  )
}

# Averaged conditional fourth cumulants from the research Phase XX mathematical
# audit, section on finite fourth moments. The two scale factors count all
# marked axes at one point and only shared marked axes at a distant axial pair.
axial_cumulants <- function(model, n, rank, j, sign_m) {
  if (is.null(constants_cache$c4)) {
    constants_cache$c4 <- 2 * integrate_gl(function(t) chi(t)^4, 0, 1, 64L)
  }
  c4 <- constants_cache$c4
  rho <- sign_m * j
  factors <- switch(model,
    scalar = {
      eta <- 2 * j - 1
      c(xx = (eta^(n - 1) - 3) / 2, xy = (rho * eta^(n - 2) - 2 - rho) / 2)
    },
    quaternion = c(xx = -1, xy = -(3 + rho) / 6),
    octonion = {
      alpha <- (5 * j - 1) / 4
      beta <- -(1 + j) / 4
      c(xx = 8 / 5 * alpha^(n - 1) + 4 * beta^(n - 1) - 3 / 5,
        xy = -(5 + rho) / 20 + 4 / 5 * rho * alpha^(n - 2))
    }
  )
  factors * c(c4 / (rank * n), (n - 1) * c4 / (rank * n^2))
}

#' @export
print.fgn_parity <- function(x, ...) {
  cat("<fgn_parity> Axial Parity Law (ideal model, ", x$shift, " shift)\n", sep = "")
  cat(sprintf("  lag m = %g, n = %d, rank R = %d, d = %d (%s)\n", x$lag, x$n, x$rank, x$d, x$model))
  cat(sprintf("  Fixed-rank dimension limit                            %.6f\n", x$leading_asymptotic))
  cat(sprintf("  Asymptotic with phase correction                      %.6f\n", x$asymptotic_with_phase))
  cat(sprintf("  E C^2 (exact)                                       : %.6g\n", x$expected_c2))
  cat(sprintf("  ratio with fourth cumulants set to zero             : %.6f\n", x$ratio_without_cumulants))
  if (!is.na(x$ratio_exact)) {
    cat(sprintf("  Finite-dimensional ratio including cumulants          %.6f\n", x$ratio_exact))
  }
  if (!is.na(x$cumulant_bound)) {
    cat(sprintf("  bound on each omitted cumulant                      : %.4g\n", x$cumulant_bound))
  }
  if (!is.null(x$note)) cat("  note: ", x$note, "\n", sep = "")
  invisible(x)
}

#' Theoretical spatial energy of an axial scan
#'
#' For the axial Gaussian limit the spatial energy of one scan,
#' `E_Y = lim (1/T) integral_0^T Y(t)^2 dt`, equals `(mu / (d R)) sum_r ||Z_r||^2` almost surely, hence
#' `E_Y ~ (mu / (d R)) chi^2_{dR}`: mean `mu`, variance `2 mu^2 / (d R)`. The energy is a **random variable that
#' differs between long scans**, so the fixed-rank axial process is not ergodic. This is a statement about the
#' limit law (ideal model, large dimension), not about every finite scene.
#'
#' @inheritParams fgn_axial_parity
#' @return A list with `mean`, `variance` and a `quantile` function of probability.
#' @references Menšikovs, A. (2026), <https://doi.org/10.5281/zenodo.25058208>, Section "Axial energy and
#'   loss of ergodicity".
#' @examples
#' e <- fgn_energy_law(rank = 4, model = "scalar")
#' e$mean
#' e$variance
#' e$quantile(c(0.05, 0.95))
#' @export
fgn_energy_law <- function(rank, model = c("scalar", "quaternion", "octonion"), d = NULL) {
  model <- match.arg(model)
  rank <- as_count(rank, "rank")
  width <- if (is.null(d)) state_width[[model]] else as_count(d, "d")
  mu <- fgn_constants()[["mu"]]
  dof <- width * rank
  list(mean = mu, variance = 2 * mu^2 / dof, df = dof, scale = mu / dof,
       quantile = function(p) mu / dof * stats::qchisq(p, dof))
}
