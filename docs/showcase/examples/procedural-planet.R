planet <- function(out) {
  rings <- 74L
  count <- 144L
  lon <- 2*pi*(seq_len(count)-1L)/count
  lat <- seq(-pi/2, pi/2, length.out = rings + 2L)[-c(1,rings+2L)]
  xyz <- rbind(c(0,0,-1), cbind(rep(cos(lon), rings)*rep(cos(lat), each=count),
    rep(sin(lon), rings)*rep(cos(lat), each=count), rep(sin(lat), each=count)), c(0,0,1))
  id <- matrix(seq_len(rings*count), nrow = count)
  next_lon <- c(2:count,1L)
  a <- as.vector(id[, -rings])
  b <- as.vector(id[next_lon, -rings])
  c <- as.vector(id[, -1L])
  d <- as.vector(id[next_lon, -1L])
  faces <- rbind(cbind(a,b,c), cbind(b,d,c),
                 cbind(0L,id[next_lon,1],id[,1]),
                 cbind(nrow(xyz)-1L,id[,rings],id[next_lon,rings]))
  # Each longitude wrap and each pole shares its existing vertex indices.
  stopifnot(nrow(faces) == 2L*count*rings, all(abs(rowSums(xyz^2)-1) < 1e-12))
  offset <- matrix(rep(c(.18,.37,.79), each=nrow(xyz)), ncol=3)
  noise <- fgn_scalar(1147, rank = 4)
  continents <- fgn_fbm(noise, 1.55 * xyz + offset, octaves = 5, gain = .5,
                        normalization = "sum")
  ridges <- fgn_ridged(fgn_scalar(4119, rank = 3), 4.1 * xyz + offset, octaves = 4,
                       gain = .55, normalization = "sum")
  relief <- continents + .034
  stopifnot(all(is.finite(relief)), any(relief > 0), any(relief < 0))
  land <- pmax(relief, 0)
  h <- .12 * land + .11 * (1 - exp(-10 * land)) * ridges^2
  climate <- abs(xyz[,3])
  tone <- pmin(1, pmax(0, (relief + .28) / .56))
  cols <- grDevices::colorRampPalette(c("#061c3a","#164368","#2e7180","#4a9a94",
                                       "#b7ba80","#597752","#465a43","#b5a58e","#f4eee4"))(256)
  tone <- ifelse(relief < 0, pmin(.47,tone*.94), .51+.45*pmin(1,land*2.9+ridges^2*.28))
  vertex <- cols[1L + floor(255*tone)]
  vertex[climate + 2.4*h > .97] <- "#d7e5df"
  pos <- xyz * (1 + h)
  p <- plotly::plot_ly(x=round(pos[,1],5), y=round(pos[,2],5), z=round(pos[,3],5),
    i=faces[,1],j=faces[,2],k=faces[,3],vertexcolor=vertex,type="mesh3d",flatshading=FALSE,
    lighting=list(ambient=.50,diffuse=.79,specular=.13,roughness=.66),
    lightposition=list(x=-120,y=-90,z=140),hoverinfo="skip")
  save_scene(scene_plot(p, c(.97,-1.08,.61), c(1,1,1), "#0e1b2b"),
             out, "planet", "Pelagic world")
}
