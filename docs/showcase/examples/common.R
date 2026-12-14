library(factorizednoise)

make_dirs <- function(out) {
  for (dir in c("interactive", "images", "animations")) {
    dir.create(file.path(out, dir), recursive = TRUE, showWarnings = FALSE)
  }
}

check_grid <- function(x, dims) {
  stopifnot(identical(as.integer(dim(x)), as.integer(dims)), all(is.finite(x)),
            diff(range(x)) > 0)
}

palette_scale <- function(colors, stops = seq(0, 1, length.out = length(colors))) {
  Map(list, stops, colors)
}

terrain_colors <- palette_scale(
  c("#122f39", "#345644", "#678254", "#a19575", "#7c7771", "#d4d8d2", "#fcfbef"),
  c(0, .13, .30, .49, .63, .80, 1))

art_colors <- grDevices::colorRampPalette(c("#13202e", "#174655", "#497b76",
                                           "#a8ac72", "#efdca4"))(256)

hide_axis <- function() list(visible = FALSE, showspikes = FALSE)

scene_plot <- function(plot, eye, aspect, bg = "#111d29") {
  plotly::layout(plot, paper_bgcolor = bg, plot_bgcolor = bg,
                 margin = list(l = 0, r = 0, t = 0, b = 0),
                 scene = list(bgcolor = bg, xaxis = hide_axis(), yaxis = hide_axis(),
                              zaxis = hide_axis(), aspectmode = "manual",
                              aspectratio = as.list(stats::setNames(aspect, c("x", "y", "z"))),
                              camera = list(eye = as.list(stats::setNames(eye, c("x", "y", "z"))))))
}

save_scene <- function(p, out, slug, title) {
  # Plotly.R builds the figure. Embed its Plotly.js runtime so the HTML is
  # a single offline file, with no Pandoc, CDN, or running R session.
  runtime <- system.file("htmlwidgets/lib/plotlyjs/plotly-latest.min.js", package = "plotly")
  stopifnot(nzchar(runtime))
  javascript <- rawToChar(readBin(runtime, "raw", n = file.info(runtime)$size))
  Encoding(javascript) <- "UTF-8"
  built <- plotly::plotly_build(p)
  built$x <- built$x[c("data", "layout")]
  fig <- as.character(plotly::plotly_json(built, jsonedit = FALSE, pretty = FALSE))
  stopifnot(jsonlite::validate(fig))
  script_safe <- function(x) gsub("</script", "<\\/script", x, ignore.case = TRUE)
  html <- c(
    '<!doctype html><html lang="en"><head><meta charset="utf-8">',
    '<meta name="viewport" content="width=device-width, initial-scale=1">',
    paste0("<title>", title, " | factorizednoise</title>"),
    '<style>body{margin:0;background:#111d29;color:#e5ebe8;font:16px system-ui}header{box-sizing:border-box;height:78px;padding:12px 24px}h1{font-size:21px;margin:0 0 4px}p{margin:0;color:#b9c9ce;font-size:13px}#scene{width:100%;height:calc(100vh - 78px)}</style></head>',
    paste0("<body><header><h1>", title, "</h1><p>Drag to rotate. Scroll to zoom. Precomputed FGN geometry.</p></header>"),
    '<div id="scene" aria-label="Interactive 3D scene"></div><script>',
    script_safe(javascript), "</script>",
    '<script type="application/json" id="figure">', script_safe(fig), '</script><script>',
    'const f=JSON.parse(document.getElementById("figure").textContent);',
    'Plotly.newPlot("scene",f.data,f.layout,{responsive:true,displaylogo:false,scrollZoom:true})',
    '.then(g=>{g.dataset.ready="true"}).catch(e=>{document.body.dataset.error=String(e);console.error(e)});',
    '</script></body></html>'
  )
  writeLines(enc2utf8(html), file.path(out, "interactive", paste0(slug, ".html")), useBytes = TRUE)
}

texture_raster <- function(z, limits) {
  t <- pmin(1, pmax(0, (z - limits[1]) / diff(limits)))
  as.raster(matrix(art_colors[1L + floor(255 * t)], nrow(z), ncol(z)))
}

draw_textures <- function(panels, labels, path, limits = c(-.55, .55), width = 1260,
                          height = 440, heading = NULL) {
  ragg::agg_png(path, width = width, height = height, background = "#111d29")
  on.exit(dev.off())
  par(mfrow = c(1, length(panels)), mar = c(.3, .3, 1.8, .3),
      oma = c(.5, .5, if (is.null(heading)) 0 else 2, .5), family = "sans", bg = "#111d29")
  for (i in seq_along(panels)) {
    plot.new()
    plot.window(c(0, 1), c(0, 1), xaxs = "i", yaxs = "i")
    rasterImage(texture_raster(panels[[i]], limits), 0, 0, 1, 1, interpolate = TRUE)
    if (nzchar(labels[i])) title(labels[i], col.main = "#e5ebe8", cex.main = 1.15, line = .25)
  }
  if (!is.null(heading)) mtext(heading, outer = TRUE, line = .3, col = "#e5ebe8", font = 2)
}

save_animation <- function(frames, out, slug, labels, width, height) {
  magick <- Sys.which("magick")
  if (!nzchar(magick)) stop("Install ImageMagick and put magick on PATH to render GIFs.")
  tmp <- tempfile("fgn-animation-")
  dir.create(tmp)
  on.exit(unlink(tmp, recursive = TRUE))
  paths <- vapply(seq_len(dim(frames[[1]])[3]), function(i) {
    path <- file.path(tmp, sprintf("%03d.png", i))
    draw_textures(lapply(frames, function(x) x[, , i]), labels, path, width = width, height = height)
    path
  }, character(1))
  gif <- file.path(out, "animations", paste0(slug, ".gif"))
  stopifnot(system2(magick, c("-delay", "8", shQuote(paths), "-loop", "0", "-layers",
                            "Optimize", shQuote(gif))) == 0L)
  file.copy(paths[1], file.path(out, "images", paste0(slug, ".png")), overwrite = TRUE)
}
