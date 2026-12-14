command <- commandArgs(FALSE)
script <- normalizePath(sub("^--file=", "", grep("^--file=", command, value=TRUE)[1]))
here <- dirname(script)
args <- commandArgs(TRUE)
out <- if (length(args) >= 2) args[[2]] else dirname(here)
examples <- c(terrain="interactive-terrain", planet="procedural-planet", caves="procedural-caves",
              clouds="volumetric-clouds", high_dimensions="high-dimensional-fields",
              seamless="seamless-animation", architectures="architecture-comparison",
              ranks="rank-comparison")
selected <- if (length(args) == 0 || args[[1]] == "all") names(examples) else args[[1]]
stopifnot(all(selected %in% names(examples)))
source(file.path(here,"common.R"))
make_dirs(out)
for (example in selected) {
  if (example %in% names(examples)[1:4]) {
    stopifnot(requireNamespace("plotly", quietly=TRUE), requireNamespace("jsonlite", quietly=TRUE))
  } else {
    stopifnot(requireNamespace("ragg", quietly=TRUE))
  }
  source(file.path(here,paste0(examples[[example]],".R")))
  get(example, mode="function")(out)
  message("Completed ",example)
}
