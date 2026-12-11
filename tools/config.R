# Note: Any variables prefixed with `.` are used for text
# replacement in the Makevars.in and Makevars.win.in

# check the packages MSRV first
source("tools/msrv.R")

# check DEBUG and NOT_CRAN environment variables
env_debug <- Sys.getenv("DEBUG")
env_not_cran <- Sys.getenv("NOT_CRAN")

# check if the vendored zip file exists
vendor_exists <- file.exists("src/rust/vendor.tar.xz")

is_not_cran <- env_not_cran != ""
is_debug <- env_debug != ""

if (is_debug) {
  # if we have DEBUG then we set not cran to true
  # CRAN is always release build
  is_not_cran <- TRUE
  message("Creating DEBUG build.")
}

if (!is_not_cran) {
  message("Building for CRAN.")
}

# we set cran flags only if NOT_CRAN is empty and if
# the vendored crates are present.
.cran_flags <- ifelse(
  !is_not_cran && vendor_exists,
  "-j 2 --offline",
  ""
)

# when DEBUG env var is present we use `--debug` build
.profile <- ifelse(is_debug, "", "--release")
.clean_targets <- ifelse(is_debug, "", "$(TARGET_DIR)")

# We specify this target when building for webR
webr_target <- "wasm32-unknown-emscripten"

# here we check if the platform we are building for is webr
is_wasm <- identical(R.version$platform, webr_target)

# print to terminal to inform we are building for webr
if (is_wasm) {
  message("Building for WebR")
}

# we check if we are making a debug build or not
# if so, the LIBDIR environment variable becomes:
# LIBDIR = $(TARGET_DIR)/{wasm32-unknown-emscripten}/debug
# this will be used to fill out the LIBDIR env var for Makevars.in
target_libpath <- if (is_wasm) "wasm32-unknown-emscripten" else NULL
cfg <- if (is_debug) "debug" else "release"

# used to replace @LIBDIR@
.libdir <- paste(c(target_libpath, cfg), collapse = "/")

# use this to replace @TARGET@
# we specify the target _only_ on webR
# there may be use cases later where this can be adapted or expanded
.target <- ifelse(is_wasm, paste0("--target=", webr_target), "")

# add panic exports only for WASM builds
.panic_exports <- ifelse(
  is_wasm,
  "CARGO_PROFILE_DEV_PANIC=\"abort\" CARGO_PROFILE_RELEASE_PANIC=\"abort\" ",
  ""
)


# ---- remap build-machine paths out of the compiled library ------------------------------------------------------
# rustc embeds source paths (panic locations, debug info). Map the build directory and the Rust sysroot to fixed names.
# Every spelling cargo may report is listed: with and without symlinks resolved, forward and back slashes, MSYS-style
# (/c/...) and both drive-letter cases on Windows. Paths containing spaces cannot be passed in RUSTFLAGS and are skipped.
remap_flag <- function(from, to) {
  if (!nzchar(from) || grepl("[[:space:]]", from)) return(character())
  paste0("--remap-path-prefix=", from, "=", to)
}
spellings <- function(path) {
  out <- path
  if (.Platform[["OS.type"]] == "windows") {
    w <- gsub("\\", "/", path, fixed = TRUE)
    drive <- regmatches(w, regexpr("^[A-Za-z]:", w))
    forms <- w
    if (length(drive)) {
      rest <- substring(w, 3L)
      forms <- c(w, paste0(toupper(drive), rest), paste0(tolower(drive), rest),
                 paste0("/", tolower(substr(drive, 1L, 1L)), rest))
    }
    out <- unique(c(forms, gsub("/", "\\", forms[!startsWith(forms, "/")], fixed = TRUE)))
  }
  unique(out)
}
build_dirs <- unique(c(spellings(normalizePath("src", winslash = "/", mustWork = FALSE)),
                       spellings(file.path(getwd(), "src"))))
old_path <- Sys.getenv("PATH")
Sys.setenv(PATH = paste(old_path, file.path(Sys.getenv("HOME"), ".cargo", "bin"), sep = .Platform[["path.sep"]]))
sysroot <- tryCatch(suppressWarnings(system2("rustc", c("--print", "sysroot"), stdout = TRUE, stderr = FALSE)),
                    error = function(e) character())
Sys.setenv(PATH = old_path)
sysroot <- if (length(sysroot) == 1L) sysroot else character()
flags <- c(unlist(lapply(build_dirs, remap_flag, to = "/factorizednoise-build")),
           unlist(lapply(if (length(sysroot)) spellings(sysroot) else character(), remap_flag, to = "/rust-sysroot")))
.remap_flags <- paste(unique(flags), collapse = " ")

# read in the Makevars.in file checking
is_windows <- .Platform[["OS.type"]] == "windows"

# if windows we replace in the Makevars.win.in
mv_fp <- ifelse(
  is_windows,
  "src/Makevars.win.in",
  "src/Makevars.in"
)

# set the output file
mv_ofp <- ifelse(
  is_windows,
  "src/Makevars.win",
  "src/Makevars"
)

# delete the existing Makevars{.win/.wasm}
if (file.exists(mv_ofp)) {
  message("Cleaning previous `", mv_ofp, "`.")
  invisible(file.remove(mv_ofp))
}

# read as a single string
mv_txt <- readLines(mv_fp)

# replace placeholder values
new_txt <- gsub("@CRAN_FLAGS@", .cran_flags, mv_txt) |>
  gsub("@PROFILE@", .profile, x = _) |>
  gsub("@CLEAN_TARGET@", .clean_targets, x = _) |>
  gsub("@LIBDIR@", .libdir, x = _) |>
  gsub("@TARGET@", .target, x = _) |>
  gsub("@PANIC_EXPORTS@", .panic_exports, x = _) |>
  gsub("@REMAP_FLAGS@", .remap_flags, x = _, fixed = TRUE)

message("Writing `", mv_ofp, "`.")
con <- file(mv_ofp, open = "wb")
writeLines(new_txt, con, sep = "\n")
close(con)

message("`tools/config.R` has finished.")
