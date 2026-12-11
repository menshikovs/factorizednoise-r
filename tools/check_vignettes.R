# Check source builds across platforms, including omitted vignette output.
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 1L)
expected <- sub("[.]Rmd$", ".html", list.files("vignettes", pattern = "[.]Rmd$"))
stopifnot(length(expected) == 6L)
html <- utils::untar(args[1L], list = TRUE)
html <- basename(grep("^factorizednoise/inst/doc/[^/]+[.]html$", html, value = TRUE))
stopifnot(identical(sort(html), sort(expected)))
message("Built all six HTML vignettes: ", paste(sort(html), collapse = ", "))
