ranks <- function(out) {
  panels <- lapply(c(1L,4L,16L),function(rank) fgn_heightmap(fgn_scalar(2026,rank),
    192,168,scale=.028,dimension=8,fixed=c(.0,.0,.27,.39,.61,.77,.49,.21),origin=c(.11,.34)))
  invisible(lapply(panels,check_grid,dims=c(168,192)))
  draw_textures(panels,paste("Rank",c(1,4,16)),file.path(out,"images","ranks.png"),
                 heading="Scalar FGN at three ranks")
}
