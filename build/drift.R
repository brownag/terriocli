# Report the semantic difference between two captured terrio help trees.
# Run from the package root:
#   REF=<ref> Rscript build/drift.R
#   OLD=<dir> NEW=<dir> Rscript build/drift.R
# Not part of the installed package. Tests must not source this file.

devtools::load_all(quiet = TRUE)

old_dir <- Sys.getenv("OLD", unset = "planning/ref2/help-48844b1")

new_dir <- Sys.getenv("NEW")
if (!nzchar(new_dir)) {
  ref <- Sys.getenv("REF")
  if (nzchar(ref)) {
    new_dir <- file.path("planning/ref2", paste0("help-", ref))
  }
}
if (!nzchar(new_dir) || !dir.exists(new_dir)) {
  stop("Set REF or NEW to the help tree to compare.", call. = FALSE)
}

out_file <- Sys.getenv("OUT")

old <- .read_help_tree(old_dir)
new <- .read_help_tree(new_dir)
diff <- .diff_help_trees(old, new)
md <- .format_drift(diff, old_dir, new_dir)

writeLines(md)
if (nzchar(out_file)) {
  dir.create(dirname(out_file), recursive = TRUE, showWarnings = FALSE)
  writeLines(md, out_file)
}

quit(status = if (.drift_is_empty(diff)) 0L else 1L)
