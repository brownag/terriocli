# Build inst/specs/terrio_usage.json from terrio's --json-usage document (the
# default) or, explicitly, from its --help output. Run from the package root:
#   TERRIO_BIN=/path/to/terrio Rscript build/build_specs.R
# Optional:
#   TERRIO_USAGE_SOURCE=native|help (default native; no automatic fallback)
#   TERRIO_SPEC_KEYS="warp,vsi delete" (default all commands)
#   SPEC_OUT=path/to/spec.json (default inst/specs/terrio_usage.json)
# Not part of the installed package. Tests must not source this file.

devtools::load_all(quiet = TRUE)

bin <- Sys.getenv("TERRIO_BIN")
if (!nzchar(bin) || !file.exists(bin)) {
  stop("Set TERRIO_BIN to the terrio binary.", call. = FALSE)
}

source <- Sys.getenv("TERRIO_USAGE_SOURCE", unset = "")
if (!nzchar(source)) source <- "native"

keys_raw <- Sys.getenv("TERRIO_SPEC_KEYS", unset = "")
keys <- if (nzchar(keys_raw)) {
  k <- trimws(strsplit(keys_raw, ",", fixed = TRUE)[[1]])
  k <- k[nzchar(k)]
  if (length(k)) k else NULL
} else {
  NULL
}

commit <- Sys.getenv("TERRIO_COMMIT", unset = "")
if (!nzchar(commit)) commit <- "unknown"

out <- Sys.getenv("SPEC_OUT", unset = "")
if (!nzchar(out)) out <- "inst/specs/terrio_usage.json"

spec <- .build_spec(bin, source = source, keys = keys, commit = commit)

dir.create(dirname(out), recursive = TRUE, showWarnings = FALSE)
jsonlite::write_json(spec, out,
                     auto_unbox = TRUE, pretty = TRUE, null = "null")
message("Wrote ", out, ": ", length(spec$commands), " entries")
