architectures <- function(out) {
  models <- list("Scalar"=fgn_scalar(2026),"Quaternion"=fgn_quaternion(2026),
                 "Octonion Tree"=fgn_octonion(2026))
  panels <- lapply(models,function(noise) fgn_heightmap(noise,192,168,scale=.028,
    dimension=8,fixed=c(.0,.0,.27,.39,.61,.77,.49,.21),origin=c(.11,.34)))
  invisible(lapply(panels,check_grid,dims=c(168,192)))
  draw_textures(panels,names(panels),file.path(out,"images","architectures.png"),
                 heading="Same coordinates, three architectures")
}
