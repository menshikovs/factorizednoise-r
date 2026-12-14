high_dimensions <- function(out) {
  noise <- fgn_scalar(8128, rank=2)
  frames <- 36L
  sample_trace <- function(d) {
    fixed <- .19 + ((37*seq_len(d)) %% 101)/110
    points <- expand.grid(seq(.13,4.63,length.out=120),seq(.27,3.27,length.out=82))
    result <- array(0,c(82L,120L,frames))
    for (i in seq_len(frames)) {
      t <- 2*pi*(i-1L)/frames
      fixed[c(d-1L,d)] <- c(.62+.51*cos(t),1.31+.51*sin(t))
      samples <- matrix(rep(fixed, each=nrow(points)), ncol=d)
      samples[,1:2] <- as.matrix(points)
      result[,,i] <- t(matrix(fgn_sample_batch(noise,samples),nrow=120))
    }
    check_grid(result,c(82,120,frames))
    stopifnot(max(abs(result[,,1]-result[,,12])) > .01)
    result
  }
  save_animation(list(sample_trace(16L),sample_trace(128L)),out,"high-dimensions",
                 c("16 dimensions","128 dimensions"),width=756,height=289)
}
