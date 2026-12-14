terrain <- function(out) {
  n <- 176L
  axis <- seq(-1, 1, length.out = n)
  x <- matrix(rep(axis, each = n), n, n)
  y <- t(x)
  noise <- fgn_scalar(2026, rank = 4)
  detail <- fgn_heightmap(noise, n, n, scale = .012, octaves = 6, dimension = 3,
                          fixed = c(`3` = .41), origin = c(.37, .82),
                          mode = "ridged", gain = .53, normalization = "sum")
  check_grid(detail, c(n, n))
  stopifnot(identical(detail, fgn_heightmap(noise, n, n, scale = .012, octaves = 6,
    dimension = 3, fixed = c(`3` = .41), origin = c(.37, .82), mode = "ridged",
    gain = .53, normalization = "sum")))
  spine <- exp(-4.2 * (x + .42*y - .17*sin(4*y))^2) *
    exp(-.72 * (y - .10)^2)
  basin <- exp(-24 * (x - .52 + .18*y)^2) * exp(-.8 * (y + .45)^2)
  h <- .08 + 1.08 * detail * spine - .16 * basin
  h <- pmax(h, .075)
  check_grid(h, c(n, n))
  p <- plotly::plot_ly(x = axis, y = axis, z = round(h, 5), type = "surface",
    colorscale = terrain_colors, cmin = .075, cmax = .87, showscale = FALSE,
    lighting = list(ambient = .50, diffuse = .78, specular = .07, roughness = .78),
    lightposition = list(x = -90, y = -150, z = 130), hoverinfo = "skip")
  save_scene(scene_plot(p, c(.87,-1.02,.73), c(1,1,.43)),
             out, "terrain", "Alpine ridgeline")
}
