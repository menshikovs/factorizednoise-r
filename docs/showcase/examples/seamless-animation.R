seamless <- function(out) {
  noise <- fgn_scalar(211, rank=3)
  width <- 130L
  height <- 100L
  frames <- 40L
  radius <- .44
  center <- c(.36,.83)
  fixed <- c(`5`=.74,`6`=.57)
  origin <- c(.17,.29)
  phase <- function(t) fgn_heightmap(noise,width,height,scale=.043,dimension=6,
    origin=origin, fixed=c(fixed,`3`=center[1]+radius*cos(t),`4`=center[2]+radius*sin(t)),
    octaves=2,normalization="sum")
  loop <- fgn_loop(noise,width,height,frames,radius=radius,center=center,fixed=fixed,
                   dimension=6,origin=origin,scale=.043,octaves=2,normalization="sum")
  check_grid(loop,c(height,width,frames))
  closure <- max(abs(phase(0)-phase(2*pi)))
  exact_first <- max(abs(loop[,,1]-phase(0)))
  stopifnot(closure < 1e-12, exact_first < 1e-12, max(abs(loop[,,10]-loop[,,1])) > .01)
  message(sprintf("Seamless loop closure: %.3g (first frame: %.3g)",closure,exact_first))
  save_animation(list(loop),out,"seamless","",width=480,height=390)
}
