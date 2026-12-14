clouds <- function(out) {
  axes <- list(seq(-1.45,1.45,length.out=57), seq(-.9,.9,length.out=39),
               seq(-.60,.60,length.out=29))
  g <- as.matrix(do.call(expand.grid, axes))
  x <- g[,1]; y <- g[,2]; z <- g[,3]
  perturb <- fgn_fbm(fgn_scalar(7007, rank=3),
    sweep(g*2.35,2,c(.47,.33,.79),"+"), octaves=5, gain=.55, normalization="sum")
  lobe <- function(a,b,c, rx,ry,rz) 1-((x-a)/rx)^2-((y-b)/ry)^2-((z-c)/rz)^2
  profile <- pmax(lobe(-.64,.01,-.08,.72,.69,.34), lobe(.05,.07,.07,.76,.68,.49),
                  lobe(.67,-.10,-.04,.63,.54,.35), lobe(.24,-.31,-.17,.77,.48,.28))
  density <- pmax(0, profile + .84*perturb)
  check_grid(array(density,lengths(axes)), lengths(axes))
  p <- plotly::plot_ly(x=round(x,4),y=round(y,4),z=round(z,4),value=round(density,4),
    type="volume",isomin=.11,isomax=.94,opacity=.19,surface=list(count=16),
    opacityscale=list(list(0,.08),list(.30,.39),list(.67,.78),list(1,1)),
    colorscale=palette_scale(c("#91b4d2","#b5cbe2","#e9e9e3","#fff5db")),
    caps=list(x=list(show=FALSE),y=list(show=FALSE),z=list(show=FALSE)),
    showscale=FALSE,hoverinfo="skip")
  save_scene(scene_plot(p,c(.76,-1.15,.48),c(1.52,1,.65),"#233b58"),
             out,"clouds","Cumulus volume")
}
