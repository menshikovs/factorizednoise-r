# Seeded ensembles and empirical statistics.
#
# These functions *measure* the seeded implementation. They estimate ensemble statistics by averaging
# over derived seeds and random lattice shifts. They are not exact statements about the ideal independent
# nodal model of the article, and statistics measured along one spatial realization (fgn_variogram(type =
# "spatial"), fgn_energy()) are not ensemble statistics: ergodicity is not assumed anywhere.

with_rng_seed <- function(rng_seed, code) {
  if (is.null(rng_seed)) return(code)
  if (!is.numeric(rng_seed) || length(rng_seed) != 1L || !is.finite(rng_seed)) {
    stop("`rng_seed` must be a single finite number", call. = FALSE)
  }
  had <- exists(".Random.seed", envir = globalenv(), inherits = FALSE)
  if (had) old <- get(".Random.seed", envir = globalenv())
  on.exit({
    if (had) assign(".Random.seed", old, envir = globalenv()) else rm(".Random.seed", envir = globalenv())
  })
  set.seed(rng_seed)
  code
}

#' Seeded ensembles of shifted FGN fields
#'
#' Draws `B` independent realizations of the seeded field at the given points and returns them as a matrix.
#' This is the basic simulation tool behind [fgn_empirical_covariance()], [fgn_square_correlation()],
#' [fgn_variogram()] and [fgn_parity_study()].
#'
#' @section Protocol:
#' Draw `b` (`b = 0, ..., B - 1`) uses the seed `(seed + 0x9E3779B97F4A7C15 * b) mod 2^64` of `noise`, computed
#' exactly, and a shift `U` drawn uniformly from `[0, 2)^n` with R's random number generator (`rng_seed` makes
#' it reproducible and restores the previous generator state afterwards). The value at point `p` is the
#' sampler evaluated at `p + U`. The lattice period of the nodal law is two, so this is the shifted field of
#' the article. The seeded hash is *not* the ideal independent model; the ensemble statistics illustrate it
#' and are subject to Monte-Carlo error of order `1 / sqrt(B)`.
#'
#' * `shift = "common"`: one shift per draw, the field is the native rank-`R` sampler of `noise`.
#' * `shift = "independent"`: **not a native rank-`R` sampler.** The field is
#'   `R^(-1/2) * sum_r F_r(p + U_r)` over `R` independent rank-one samplers of the same model with derived seeds
#'   and independent shifts `U_r`, which is the independent-rank-shift protocol of the article built from the
#'   public rank-one sampler.
#' * `shift = "none"`: no shift (`U = 0`).
#'
#' @param noise A sampler; its model, rank and seed define the ensemble.
#' @param points Numeric matrix, one point per row (the dimension is `ncol(points)`).
#' @param B Number of draws.
#' @param shift `"common"`, `"independent"` or `"none"`.
#' @param rng_seed Seed for R's random number generator (shifts).
#' @return A `B x nrow(points)` numeric matrix; row `b` is one draw.
#' @examples
#' noise <- fgn_scalar(1, rank = 2)
#' pts <- rbind(c(0, 0, 0, 0), c(2, 0, 0, 0))
#' draws <- fgn_ensemble(noise, pts, B = 200, rng_seed = 1)
#' dim(draws)
#' colMeans(draws^2)   # near the stationary variance fgn_constants()[["mu"]]
#' @export
fgn_ensemble <- function(noise, points, B = 1000, shift = c("common", "independent", "none"),
                         rng_seed = NULL) {
  check_noise(noise)
  shift <- match.arg(shift)
  points <- as_points(points)
  B <- as_count(B, "B")
  n <- ncol(points)
  with_rng_seed(rng_seed, {
    out <- matrix(0, nrow = B, ncol = nrow(points))
    ranks <- if (shift == "independent") noise$rank else 1L
    for (b in seq_len(B)) {
      if (shift == "independent") {
        acc <- numeric(nrow(points))
        for (r in seq_len(ranks)) {
          one <- noise
          one$rank <- 1L
          one$seed <- native(native_octave_seed, noise$seed, (b - 1) * ranks + (r - 1))
          u <- stats::runif(n, 0, 2)
          q <- points + matrix(u, nrow(points), n, byrow = TRUE)
          acc <- acc + native(native_batch, one$model, one$seed, 1L, q, 0L)
        }
        out[b, ] <- acc / sqrt(ranks)
      } else {
        drawn <- noise
        drawn$seed <- native(native_octave_seed, noise$seed, b - 1)
        q <- points
        if (shift == "common") q <- q + matrix(stats::runif(n, 0, 2), nrow(points), n, byrow = TRUE)
        out[b, ] <- native(native_batch, drawn$model, drawn$seed, drawn$rank, q, 0L)
      }
    }
    out
  })
}

check_dimension_base <- function(base, n) {
  if (is.null(base)) return(rep(0.5, n))
  base <- as_point(base, "base")
  if (length(base) != n) stop("`base` must have length ", n, call. = FALSE)
  base
}

#' Empirical covariance of a seeded ensemble
#'
#' Estimates `Cov(F(x), F(x + h))` for each lag `h` by averaging over `B` shifted seeded draws (see
#' [fgn_ensemble()] for the protocol). The default estimator is the **uncentered second moment**
#' `mean(X * Y)`, because the ideal field has mean zero; `centered = TRUE` subtracts the sample means. The
#' reported standard error is the Monte-Carlo error `sd(X * Y) / sqrt(B)`. The `theory` column is the ideal
#' stationary covariance of [fgn_covariance()]; agreement is statistical, not exact.
#'
#' This is an **ensemble** statistic (over seeds and shifts), not a spatial average over one realization.
#'
#' @param noise A sampler (model, rank and base seed).
#' @param lags A matrix with one lag vector per row (all of the same length `n`), or a vector for `n = 1`.
#' @param base Base point `x` (length `n`; default `0.5` in every coordinate).
#' @param centered Use the centered sample covariance.
#' @inheritParams fgn_ensemble
#' @return A data frame with one row per lag: `cov`, `se`, `theory` and the lag components `h1, h2, ...`.
#' @examples
#' noise <- fgn_scalar(7, rank = 2)
#' lags <- rbind(c(0, 0, 0), c(0.5, 0, 0), c(1, 0.5, 0), c(2, 0, 0))
#' fgn_empirical_covariance(noise, lags, B = 400, rng_seed = 1)
#' @export
fgn_empirical_covariance <- function(noise, lags, base = NULL, B = 1000,
                                     shift = c("common", "independent", "none"), centered = FALSE,
                                     rng_seed = NULL) {
  check_noise(noise)
  shift <- match.arg(shift)
  lags <- if (is.null(dim(lags))) matrix(lags, ncol = 1L) else as_points(lags, "lags")
  n <- ncol(lags)
  base <- check_dimension_base(base, n)
  points <- rbind(base, sweep(lags, 2L, base, "+"))
  ens <- fgn_ensemble(noise, points, B, shift, rng_seed)
  x <- ens[, 1L]
  rows <- lapply(seq_len(nrow(lags)), function(l) {
    y <- ens[, 1L + l]
    prod <- if (centered) (x - mean(x)) * (y - mean(y)) else x * y
    data.frame(cov = mean(prod), se = stats::sd(prod) / sqrt(B), theory = fgn_covariance(lags[l, ]))
  })
  out <- do.call(rbind, rows)
  lag_df <- as.data.frame(lags)
  names(lag_df) <- paste0("h", seq_len(n))
  cbind(lag_df, out)
}

#' Empirical square correlation along an axis
#'
#' Estimates `Corr(X^2, Y^2)` for `X = F(x)` and `Y = F(x + m e_j)` from `B` shifted seeded draws (see
#' [fgn_ensemble()]): the Pearson correlation of the squared values over the ensemble. The confidence
#' interval is a nonparametric percentile bootstrap over the draws (`bootstrap` resamples; the bootstrap
#' random numbers come from `rng_seed`, so the interval is reproducible). The ideal prediction of
#' [fgn_axial_parity()] is returned for comparison; the seeded implementation is **not** claimed to
#' coincide with it.
#'
#' @inheritParams fgn_empirical_covariance
#' @param n Dimension of the field.
#' @param lag Axial lag `m` (a whole number with `|m| >= 2`, so that the prediction is defined).
#' @param axis One-based axis along which the lag acts.
#' @param bootstrap Number of bootstrap resamples (0 disables the interval).
#' @return A list with `estimate`, `ci` (95% percentile interval or `NULL`), `B`, `prediction` (an
#'   [fgn_axial_parity()] object) and the protocol.
#' @examples
#' noise <- fgn_scalar(11, rank = 1)
#' fgn_square_correlation(noise, n = 6, lag = 2, B = 400, bootstrap = 99, rng_seed = 3)
#' @export
fgn_square_correlation <- function(noise, n, lag, axis = 1, base = NULL, B = 2000,
                                   shift = c("common", "independent"), bootstrap = 499, rng_seed = NULL) {
  check_noise(noise)
  shift <- match.arg(shift)
  n <- as_count(n, "n", min = 2)
  axis <- as_axes(axis)
  if (length(axis) != 1L || axis < 1L || axis > n) stop("`axis` must be one axis between 1 and ", n, call. = FALSE)
  prediction <- fgn_axial_parity(lag, n, noise$rank, noise$model, shift = shift)
  base <- check_dimension_base(base, n)
  shifted <- base
  shifted[axis] <- shifted[axis] + lag
  ens <- fgn_ensemble(noise, rbind(base, shifted), B, shift, rng_seed)
  x2 <- ens[, 1L]^2
  y2 <- ens[, 2L]^2
  estimate <- stats::cor(x2, y2)
  ci <- NULL
  if (bootstrap > 0) {
    ci <- with_rng_seed(if (is.null(rng_seed)) NULL else rng_seed + 1, {
      reps <- vapply(seq_len(bootstrap), function(i) {
        idx <- sample.int(B, B, replace = TRUE)
        stats::cor(x2[idx], y2[idx])
      }, numeric(1))
      stats::quantile(reps, c(0.025, 0.975), names = FALSE)
    })
  }
  list(estimate = estimate, ci = ci, B = B, prediction = prediction, shift = shift,
       protocol = list(model = noise$model, rank = noise$rank, seed = noise$seed, n = n, lag = lag, axis = axis,
                       base = base, bootstrap = bootstrap, rng_seed = rng_seed))
}

#' Empirical variogram
#'
#' The semivariogram `gamma(h) = (1/2) E[(F(x + h) - F(x))^2]`.
#'
#' * `type = "ensemble"` averages over `B` shifted seeded draws at one base point (as
#'   [fgn_empirical_covariance()]). For the ideal stationary model `gamma(h) = mu - K_n(h)`, returned as
#'   `theory`.
#' * `type = "spatial"` uses **one** realization (the seed of `noise`, no shift) and averages
#'   `(F(p + t u + h u) - F(p + t u))^2 / 2` over `points` positions `t` along the direction `u` (the
#'   `axis`). It is a spatial statistic of that realization; it estimates the ensemble variogram only if
#'   the relevant ergodicity holds, which is **not assumed** (for a fixed single axis the full-field action is
#'   not ergodic when the dimension exceeds one, see the article).
#'
#' @inheritParams fgn_empirical_covariance
#' @param n Dimension of the field.
#' @param distances Non-negative lag distances along `axis`.
#' @param axis One-based axis of the lag.
#' @param type `"ensemble"` or `"spatial"`.
#' @param points Number of positions for `type = "spatial"`.
#' @param spacing Distance between positions for `type = "spatial"`.
#' @return A data frame with `distance`, `gamma` and (for ensembles) `theory`.
#' @examples
#' noise <- fgn_scalar(5, rank = 2)
#' fgn_variogram(noise, n = 3, distances = c(0.25, 0.5, 1, 2), B = 300, rng_seed = 1)
#' fgn_variogram(noise, n = 3, distances = c(0.25, 0.5, 1, 2), type = "spatial", points = 400)
#' @export
fgn_variogram <- function(noise, n, distances, axis = 1, base = NULL, type = c("ensemble", "spatial"), B = 1000,
                          points = 1000, spacing = 0.37, shift = c("common", "independent", "none"),
                          rng_seed = NULL) {
  check_noise(noise)
  type <- match.arg(type)
  shift <- match.arg(shift)
  n <- as_count(n, "n")
  axis <- as_axes(axis)
  if (length(axis) != 1L || axis < 1L || axis > n) stop("`axis` must be one axis between 1 and ", n, call. = FALSE)
  if (!is.numeric(distances) || anyNA(distances) || any(distances < 0)) {
    stop("`distances` must be non-negative numbers", call. = FALSE)
  }
  base <- check_dimension_base(base, n)
  if (type == "ensemble") {
    lags <- matrix(0, length(distances), n)
    lags[, axis] <- distances
    pts <- rbind(base, sweep(lags, 2L, base, "+"))
    ens <- fgn_ensemble(noise, pts, B, shift, rng_seed)
    gamma <- vapply(seq_along(distances), function(i) 0.5 * mean((ens[, 1L + i] - ens[, 1L])^2), numeric(1))
    theory <- fgn_constants()[["mu"]] - vapply(seq_along(distances), function(i) fgn_covariance(lags[i, ]), numeric(1))
    return(data.frame(distance = distances, gamma = gamma, theory = theory))
  }
  points <- as_count(points, "points", min = 2)
  positions <- (seq_len(points) - 1) * spacing
  gamma <- vapply(distances, function(h) {
    a <- matrix(base, points, n, byrow = TRUE)
    a[, axis] <- base[axis] + positions
    b <- a
    b[, axis] <- b[, axis] + h
    0.5 * mean((native(native_batch, noise$model, noise$seed, noise$rank, b, 0L) -
                  native(native_batch, noise$model, noise$seed, noise$rank, a, 0L))^2)
  }, numeric(1))
  data.frame(distance = distances, gamma = gamma)
}

#' Spatial energy of axial scans
#'
#' The spatial energy of one scan along an axis, `(1/T) integral_0^T F(p + t e_j)^2 dt`, evaluated as the
#' mean of the squared field over `points` equally spaced positions (Riemann sum of spacing `spacing`,
#' `T = points * spacing`). One value is returned per realization: realization `b` uses the derived seed
#' `(seed + 0x9E3779B97F4A7C15 * b) mod 2^64` and a common random shift (as in [fgn_ensemble()]).
#'
#' The ensemble mean of the energy is the variance `mu`, but the energy **varies between scans**: for the
#' axial limit of the article it is distributed as `(mu / (d R)) chi^2_{dR}` ([fgn_energy_law()]), so a single
#' long scan does not reveal the ensemble variance. The comparison is with the *limit* law (large dimension,
#' long scans); finite-dimension seeded scans match it only approximately.
#'
#' @inheritParams fgn_variogram
#' @param B Number of realizations.
#' @return A numeric vector of `B` energies; the attribute `law` holds [fgn_energy_law()] for the sampler.
#' @examples
#' noise <- fgn_scalar(9, rank = 2)
#' e <- fgn_energy(noise, n = 12, B = 50, points = 400, rng_seed = 2)
#' c(mean = mean(e), sd = sd(e), theory_sd = sqrt(attr(e, "law")$variance))
#' @export
fgn_energy <- function(noise, n, axis = 1, B = 100, points = 2000, spacing = 0.37, base = NULL,
                       rng_seed = NULL) {
  check_noise(noise)
  n <- as_count(n, "n")
  axis <- as_axes(axis)
  if (length(axis) != 1L || axis < 1L || axis > n) stop("`axis` must be one axis between 1 and ", n, call. = FALSE)
  points <- as_count(points, "points", min = 2)
  B <- as_count(B, "B")
  base <- check_dimension_base(base, n)
  out <- with_rng_seed(rng_seed, {
    vapply(seq_len(B), function(b) {
      u <- stats::runif(n, 0, 2)
      q <- matrix(base + u, points, n, byrow = TRUE)
      q[, axis] <- q[, axis] + (seq_len(points) - 1) * spacing
      seed <- native(native_octave_seed, noise$seed, b - 1)
      mean(native(native_batch, noise$model, seed, noise$rank, q, 0L)^2)
    }, numeric(1))
  })
  attr(out, "law") <- fgn_energy_law(noise$rank, noise$model)
  out
}

#' Reproducible study: measured versus predicted axial square correlation
#'
#' Runs [fgn_square_correlation()] over a grid of architectures, ranks and axial lags and returns the
#' measurements next to the ideal predictions of [fgn_axial_parity()]. This is the *architecture comparison*,
#' *rank comparison* and *axial parity* simulation in one table, and with `shift` set to `"common"` and
#' `"independent"` it also compares common versus independent rank shifts.
#'
#' **Seeded measurements and ideal predictions are different things.** The `measured` columns come from the seeded
#' hash implementation averaged over `B` draws. The ideal columns are `leading_asymptotic`,
#' `asymptotic_with_phase` (also `leading`), `exact_no_cumulants` (the finite-dimensional
#' approximation) and `finite_exact` (including averaged conditional cumulants).
#' Octonion rows exist only for `rank = 1`, the only rank the sampler implements.
#'
#' @param models Architectures to compare.
#' @param ranks Ranks to compare.
#' @param n Dimension.
#' @param lags Axial lags (whole numbers, `|m| >= 2`).
#' @param B Draws per configuration.
#' @param shift `"common"` or `"independent"`.
#' @param seed Base seed of every sampler (derived seeds differ per draw).
#' @param bootstrap Bootstrap resamples for the interval.
#' @param rng_seed Reproducibility seed for the shifts and the bootstrap.
#' @return A data frame with one row per configuration.
#' @examples
#' fgn_parity_study(models = c("scalar", "quaternion"), ranks = 1, n = 6, lags = 2:3, B = 200,
#'                  bootstrap = 49, rng_seed = 1)
#' @export
fgn_parity_study <- function(models = c("scalar", "quaternion"), ranks = c(1, 4), n = 8, lags = c(2, 3),
                             B = 2000, shift = c("common", "independent"), seed = 1, bootstrap = 199,
                             rng_seed = 1) {
  shift <- match.arg(shift)
  rows <- list()
  for (model in models) {
    for (rank in ranks) {
      if (model == "octonion" && rank != 1) next
      sampler <- make_noise(model, seed, rank)
      for (lag in lags) {
        res <- fgn_square_correlation(sampler, n, lag, B = B, shift = shift, bootstrap = bootstrap,
                                      rng_seed = rng_seed)
        rows[[length(rows) + 1L]] <- data.frame(
          model = model, rank = rank, n = n, lag = lag, shift = shift, B = B,
          measured = res$estimate,
          lower = if (is.null(res$ci)) NA_real_ else res$ci[1L],
          upper = if (is.null(res$ci)) NA_real_ else res$ci[2L],
          leading = res$prediction$leading,
          exact_no_cumulants = res$prediction$ratio_without_cumulants,
          leading_asymptotic = res$prediction$leading_asymptotic,
          asymptotic_with_phase = res$prediction$asymptotic_with_phase,
          finite_exact = res$prediction$ratio_exact
        )
      }
    }
  }
  do.call(rbind, rows)
}
