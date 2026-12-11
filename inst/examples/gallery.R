# Reproducible visual gallery for factorizednoise (base graphics only; no heavy dependencies).
#   Rscript inst/examples/gallery.R [output_dir]
# Every image is produced from fixed seeds; rerunning gives the same pictures on the same platform.
library(factorizednoise)
args <- commandArgs(trailingOnly = TRUE)
out <- if (length(args)) args[[1]] else "docs/gallery"
dir.create(out, showWarnings = FALSE, recursive = TRUE)
gray <- gray.colors(256, start = 0, end = 1)
terrain <- hcl.colors(256, "Terrain")
png_to <- function(name, w = 900, h = 600, ...) png(file.path(out, name), width = w, height = h, res = 110, ...)
show <- function(m, col = gray, main = "") {
  image(t(m)[, nrow(m):1], col = col, axes = FALSE, asp = nrow(m) / ncol(m), main = main, useRaster = TRUE)
}

# 1. Textures: fbm, ridged, turbulence ---------------------------------------------------------------
n <- fgn_scalar(2026, rank = 4)
png_to("01_textures.png", 1200, 420); par(mfrow = c(1, 3), mar = c(0.5, 0.5, 2, 0.5))
for (mode in c("fbm", "ridged", "turbulence")) {
  show(fgn_texture(n, 256, 256, scale = 0.03, octaves = 5, mode = mode, dimension = 3), main = mode)
}
dev.off()

# 2. Heightmaps ---------------------------------------------------------------------------------------
png_to("02_heightmaps.png", 1000, 500); par(mfrow = c(1, 2), mar = c(0.5, 0.5, 2, 0.5))
h <- fgn_heightmap(n, 256, 256, scale = 0.02, octaves = 6, dimension = 3)
show(h, terrain, "fgn_heightmap (fbm, 6 octaves)")
contour(t(h)[, nrow(h):1], nlevels = 18, drawlabels = FALSE, axes = FALSE, asp = 1, main = "contours")
dev.off()

# 3. 3D landscape --------------------------------------------------------------------------------------
png_to("03_landscape.png", 1000, 700); par(mar = c(0, 0, 1, 0))
h <- fgn_heightmap(n, 90, 90, scale = 0.035, octaves = 5, dimension = 3)
zc <- (h[-1, -1] + h[-1, -ncol(h)] + h[-nrow(h), -1] + h[-nrow(h), -ncol(h)]) / 4
cols <- terrain[cut(zc, 256, labels = FALSE)]
persp(seq_len(90), seq_len(90), h, theta = 35, phi = 40, expand = 0.35, col = cols, border = NA,
      shade = 0.6, ltheta = 120, box = FALSE, main = "3D landscape (base R persp)")
dev.off()

# 4. Volume slices ----------------------------------------------------------------------------------------
vol <- fgn_volume(n, 96, 96, 6, scale = 0.04, octaves = 3)
png_to("04_volume_slices.png", 1200, 420); par(mfrow = c(1, 6), mar = c(0.3, 0.3, 1.5, 0.3))
for (k in 1:6) show(vol[k, , ], main = paste("z =", k))
dev.off()

# 5. High-dimensional planes: same 2-D plane through a 32-D field, different fixed coordinates -----------------
n32 <- fgn_scalar(7, rank = 4)
png_to("05_highdim_planes.png", 1200, 420); par(mfrow = c(1, 4), mar = c(0.3, 0.3, 2, 0.3))
for (offset in c(0, 0.6, 1.3, 2.1)) {
  fixed <- rep(0.5, 32); fixed[7] <- offset
  show(fgn_texture(n32, 160, 160, scale = 0.04, fixed = fixed, dimension = 32), main = sprintf("axis 7 = %.1f", offset))
}
dev.off()

# 6. Loops: frames of a seamless time circle ----------------------------------------------------------------
lp <- fgn_loop(n, 96, 96, frames = 12, scale = 0.04, dimension = 4, radius = 0.6)
png_to("06_loop_frames.png", 1200, 640); par(mfrow = c(2, 6), mar = c(0.3, 0.3, 1.5, 0.3))
for (f in 1:12) {
  fr <- lp[, , f]; show((fr - min(lp)) / diff(range(lp)), main = paste("frame", f))
}
dev.off()

# 7. Architecture comparison ------------------------------------------------------------------------------------
png_to("07_architectures.png", 1200, 420); par(mfrow = c(1, 3), mar = c(0.3, 0.3, 2, 0.3))
for (ctor in c("fgn_scalar", "fgn_quaternion", "fgn_octonion")) {
  nz <- if (ctor == "fgn_octonion") fgn_octonion(5) else get(ctor)(5, 2)
  show(fgn_texture(nz, 200, 200, scale = 0.05, dimension = 8), main = sub("fgn_", "", ctor))
}
dev.off()

# 8. Rank comparison ----------------------------------------------------------------------------------------------
png_to("08_ranks.png", 1200, 420); par(mfrow = c(1, 4), mar = c(0.3, 0.3, 2, 0.3))
for (r in c(1, 2, 8, 64)) show(fgn_texture(fgn_scalar(5, r), 200, 200, scale = 0.05, dimension = 8), main = paste("rank", r))
dev.off()

# 9. Covariance: ideal theory vs seeded ensemble (axial lags and a diagonal) ---------------------------------------
hs <- seq(0, 2.2, by = 0.1)
nc <- fgn_scalar(11, rank = 2)
emp <- fgn_empirical_covariance(nc, cbind(hs, 0, 0), B = 3000, rng_seed = 1)
dia <- fgn_empirical_covariance(nc, cbind(hs, hs, hs) / sqrt(3), B = 3000, rng_seed = 2)
png_to("09_covariance.png", 1000, 600); par(mar = c(4, 4, 3, 1))
plot(hs, emp$theory, type = "l", lwd = 2, xlab = "lag h", ylab = "Cov(F(x), F(x+h))", ylim = range(c(emp$cov, emp$theory, dia$cov, dia$theory, 0)),
     main = "Ideal stationary covariance vs seeded ensemble (B = 3000, rank 2)")
points(hs, emp$cov, pch = 19, col = "#1b6ca8")
lines(hs, dia$theory, lwd = 2, lty = 2); points(hs, dia$cov, pch = 17, col = "#c0392b")
arrows(hs, emp$cov - 2 * emp$se, hs, emp$cov + 2 * emp$se, length = 0.02, angle = 90, code = 3, col = "#1b6ca8")
legend("topright", c("theory, axial", "ensemble, axial", "theory, diagonal (n = 3)", "ensemble, diagonal"),
       lty = c(1, NA, 2, NA), pch = c(NA, 19, NA, 17), col = c("black", "#1b6ca8", "black", "#c0392b"), bty = "n")
dev.off()

# 10. Axial Parity Law -------------------------------------------------------------------------------------------------
source(system.file("examples", "axial-parity-study.R", package = "factorizednoise"), local = TRUE)
study <- axial_parity_audit()
write.csv(study, file.path(out, "10_axial_parity.csv"), row.names = FALSE)
png_to("10_axial_parity.png", 1200, 690); par(mfrow = c(1, 2), mar = c(4, 4, 3, 1), oma = c(4, 0, 1, 0))
cols <- c("#71717A", "#835193", "#C25B18", "#167865", "#1B6CA8")
types <- c(3, 4, 2, 1)
for (lag in c(2, 3)) {
  panel <- study[study$lag == lag, ]
  curves <- panel[c("leading_asymptotic", "asymptotic_with_phase",
                    "finite_without_cumulants", "finite_exact")]
  ylim <- range(curves, panel$lower, panel$upper) + c(-1, 1) * 0.015
  matplot(panel$n, curves, log = "x", xaxt = "n", type = "l", lty = types,
          lwd = 2, col = cols, ylim = ylim, xlab = "Dimension n",
          ylab = "Correlation of squared values", main = paste("Scalar rank 1, axial lag", lag))
  axis(1, at = panel$n, labels = panel$n)
  arrows(panel$n, panel$lower, panel$n, panel$upper, length = 0.04, angle = 90, code = 3, col = cols[5])
  points(panel$n, panel$measured, pch = 19, col = cols[5])
  if (lag == 2) {
    legend("bottomright", c("Fixed-rank limit", "Asymptotic with phase", "Finite, cumulants omitted",
                            "Finite, including cumulants", "Seeded, 95% bootstrap"),
           col = cols, lty = c(types, NA), lwd = 2, pch = c(rep(NA, 4), 19), bty = "n", cex = 0.86)
  }
}
mtext("16,384 independent seed-and-shift draws per configuration; 999 paired bootstrap resamples",
      side = 1, outer = TRUE, line = 1)
dev.off()

# 11. Spatial energy ------------------------------------------------------------------------------------------------------
ne <- fgn_scalar(9, rank = 2)
e <- fgn_energy(ne, n = 16, B = 400, points = 800, rng_seed = 3)
law <- attr(e, "law")
png_to("11_spatial_energy.png", 1000, 600); par(mar = c(4, 4, 3, 1))
hist(e, breaks = 30, freq = FALSE, col = "#bcd4e6", border = "white", xlab = "spatial energy of one axial scan",
     main = "Energy fluctuates between scans (non-ergodic): seeded vs chi-square limit law")
x <- seq(min(e), max(e), length.out = 300); dof <- 2 * 2
lines(x, dchisq(x * dof / law$mean, dof) * dof / law$mean, lwd = 2, col = "#c0392b")
abline(v = law$mean, lty = 2)
legend("topright", c("seeded scans (n = 16)", "limit law (mu/(dR)) chi^2_{dR}"), fill = c("#bcd4e6", NA), border = NA,
       lty = c(NA, 1), col = c(NA, "#c0392b"), bty = "n")
dev.off()

# 12. Gaussian limits (limit simulators, not finite-dimensional samplers) --------------------------------------------------
tt <- seq(0, 8, length.out = 321)
ax <- fgn_limit_axial(tt, R = 1, B = 5, rng_seed = 1)
hy <- fgn_limit_hybrid(tt, R = 2, retained = 1, B = 5, rng_seed = 2)
zz <- seq(0, 6, length.out = 241)
jc <- fgn_limit_joint(zz, retained = 1, shift = "common", B = 4, rng_seed = 3)
ji <- fgn_limit_joint(zz, retained = 1, shift = "independent", B = 4, rng_seed = 3)
png_to("12_gaussian_limits.png", 1200, 800); par(mfrow = c(2, 2), mar = c(4, 4, 3, 1))
matplot(tt, t(ax), type = "l", lty = 1, xlab = "t", ylab = "Y(t)", main = "axial Gaussian mixture (R = 1)")
matplot(tt, t(hy), type = "l", lty = 1, xlab = "z", ylab = "W(z)", main = "hybrid limit (retained row + diffuse wave)")
matplot(zz, t(jc), type = "l", lty = 1, xlab = "z", ylab = "", main = "joint limit, common shift (phase mixture)")
matplot(zz, t(ji), type = "l", lty = 1, xlab = "z", ylab = "", main = "joint limit, independent shifts")
dev.off()
cat("wrote", length(list.files(out, "\\.png$")), "images to", out, "\n")
