# Capture a terrio binary's --help tree to text files.
# Run from the package root:
#   TERRIO_BIN=/path/to/terrio REF=<ref> Rscript build/capture_help.R
# Not part of the installed package. Tests must not source this file.

devtools::load_all(quiet = TRUE)

bin <- Sys.getenv("TERRIO_BIN")
if (!nzchar(bin) || !file.exists(bin) || file.access(bin, 1) != 0) {
  stop("Set TERRIO_BIN to the terrio binary.", call. = FALSE)
}

ref <- Sys.getenv("REF")
out_dir <- Sys.getenv("OUT")
if (!nzchar(out_dir)) {
  if (!nzchar(ref)) {
    stop("Set REF (or OUT) to name the help tree to capture.", call. = FALSE)
  }
  out_dir <- file.path("planning/ref2", paste0("help-", ref))
}

keys <- .capture_help_tree(bin, out_dir)
message("Captured ", length(keys), " help entries to ", out_dir)
