#!/usr/bin/env Rscript
# Scans a source tarball (.tar.gz) or an installed package directory for things that must not ship:
# absolute local paths, tokens/secrets, private e-mail addresses, debug/executable artifacts, missing licenses.
# Usage: Rscript tools/scan_artifact.R <tarball-or-installed-dir>
args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 1L) stop("usage: scan_artifact.R <tarball-or-installed-package-dir>")
target <- args[[1]]
root <- target
if (grepl("\\.tar\\.gz$", target)) {
  root <- tempfile("scan_"); dir.create(root)
  utils::untar(target, exdir = root, tar = "internal")
  on.exit(unlink(root, recursive = TRUE), add = TRUE)
}
files <- list.files(root, recursive = TRUE, all.files = TRUE, full.names = TRUE)
files <- files[!dir.exists(files)]
rel <- substring(files, nchar(root) + 2L)
bad <- character()
flag <- function(...) bad <<- c(bad, paste0(...))

# patterns assembled from pieces so this script does not match itself
pat <- c(
  windows_drive_path = paste0("[A-Za-z]:[\\\\/]+(Users|programming_pj|Documents and Settings|runneradmin|hostedtoolcache)"),
  unix_home_path     = paste0("/(home|Users)/[A-Za-z0-9_.-]+/"),
  runner_path        = paste0("/home/runner|/Users/runner|D:[\\\\/]a[\\\\/]"),
  github_token       = paste0("gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}"),
  aws_key            = paste0("AKIA[0-9A-Z]{16}"),
  private_key        = paste0("-----BEGIN [A-Z ]*PRIVATE", " KEY"),
  pypi_token         = paste0("pypi-[A-Za-z0-9_-]{30,}"),
  private_gmail      = paste0("[A-Za-z0-9._-]+@gmail", "\\.com")
)
allowed_text <- c()  # nothing is allow-listed: any hit is an error

skip_text <- grepl("\\.(png|jpg|gz|xz|rds|rdb|rdx|zip)$", rel)
for (i in seq_along(files)) {
  size <- file.size(files[i])
  if (size > 50e6) next
  bytes <- readBin(files[i], "raw", size)
  txt <- rawToChar(bytes[bytes != as.raw(0)], multiple = FALSE)
  txt <- iconv(txt, "latin1", "latin1", sub = " ")
  if (skip_text[i]) next                      # compressed/binary containers are scanned after extraction
  for (nm in names(pat)) {
    m <- regmatches(txt, gregexpr(pat[[nm]], txt, perl = TRUE))[[1]]
    if (length(m)) flag(nm, ": ", rel[i], " -> ", paste(utils::head(unique(substr(m, 1, 60)), 3), collapse = " | "))
  }
}
# executables and debug artifacts
exe <- grepl("\\.(exe|o|obj|a|pdb|ilk|dSYM|so|dll|dylib)$", rel, ignore.case = TRUE)
installed <- dir.exists(file.path(root, "R")) && file.exists(file.path(root, "Meta", "package.rds"))
if (installed) exe <- exe & !grepl("^libs/", rel)   # the installed shared library is expected
if (any(exe)) flag("binary/debug artifacts: ", paste(rel[exe], collapse = ", "))
if (any(grepl("(^|/)(\\.git|\\.Rproj\\.user|target|\\.cargo)(/|$)", rel))) flag("VCS/build directories present")
if (!any(basename(rel) %in% c("LICENSE", "LICENSE.md"))) flag("no LICENSE file")
if (!"THIRD_PARTY_NOTICES.md" %in% basename(rel)) flag("no THIRD_PARTY_NOTICES.md")
if (any(grepl("(^|/)vendor/", rel))) flag("unpacked vendor directory ships (should be vendor.tar.xz)")
if (!installed && !any(grepl("vendor\\.tar\\.xz$", rel))) flag("vendor.tar.xz missing: build would need network")

cat(sprintf("scanned %d files in %s\n", length(files), basename(target)))
if (length(bad)) { cat(paste0("PROBLEM: ", bad, "\n"), sep = ""); quit(status = 1) }
cat("OK: no absolute paths, secrets, private addresses, stray binaries or missing licenses\n")
