caves <- function(out) {
  axes <- list(seq(-1.6,1.6,length.out=67), seq(-1,1,length.out=45),
               seq(-.76,.76,length.out=35))
  g <- as.matrix(do.call(expand.grid, axes))
  x <- g[,1]; y <- g[,2]; z <- g[,3]
  cloud <- fgn_fbm(fgn_scalar(1918, rank=3),
    sweep(g*2.15, 2, c(.23,.42,.71), "+"), octaves=4, gain=.55, normalization="sum")
  yline <- .32*sin(2.5*x)
  tunnel <- sqrt((y-yline)^2 + (1.22*(z-.10*sin(3*x)))^2) - .21
  branch <- sqrt((y- .66*x-.12)^2 + (1.25*(z+.05))^2) - .18
  chamber <- sqrt(((x+.56)*.78)^2 + ((y+.25)*.99)^2 + (1.14*z)^2) - .46
  endcap <- sqrt(((x-.81)*.80)^2 + ((y-.24)*.95)^2 + (1.23*z)^2) - .35
  density <- pmin(tunnel,branch,chamber,endcap) + .28*cloud
  check_grid(array(density, lengths(axes)), lengths(axes))
  stopifnot(min(density)<0, max(density)>0)
  p <- plotly::plot_ly(x=round(x,4),y=round(y,4),z=round(z,4),value=round(density,5),
    type="isosurface",isomin=0,isomax=.00005,surface=list(count=1),
    caps=list(x=list(show=FALSE),y=list(show=FALSE),z=list(show=FALSE)),
    lighting=list(ambient=.36,diffuse=.87,specular=.13,roughness=.69),
    lightposition=list(x=-80,y=-100,z=160), colorscale=palette_scale(c("#a96e48","#dbb085")),
    showscale=FALSE,hoverinfo="skip")
  save_scene(scene_plot(p,c(.91,-.97,.87),c(1.5,.95,.66)),
             out,"caves","Subterranean chambers")
}
