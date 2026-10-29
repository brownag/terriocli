# Build inst/specs/terrio_usage.json from the terrio binary's --help output.
# Run from the package root:
#   TERRIO_BIN=/path/to/terrio Rscript build/build_specs.R
# Not part of the installed package. Tests must not source this file.

devtools::load_all(quiet = TRUE)

bin <- Sys.getenv("TERRIO_BIN")
if (!nzchar(bin) || !file.exists(bin)) {
  stop("Set TERRIO_BIN to the terrio binary.", call. = FALSE)
}

run_help <- function(words) {
  res <- processx::run(bin, c(words, "--help"), error_on_status = FALSE)
  if (res$status != 0L) {
    stop("`terrio ", paste(words, collapse = " "), " --help` exited ", res$status,
         call. = FALSE)
  }
  res$stdout
}

skip_words <- c("help", "mcp")

# Walk the command tree from the root. Each entry is keyed by its command path
# ("warp", "vsi delete"); `group` marks parents that only list subcommands.
read_tree <- function(words, text) {
  out <- list()
  for (s in setdiff(.list_subcommands(text), skip_words)) {
    path <- c(words, s)
    child <- run_help(path)
    key <- paste(path, collapse = " ")
    is_group <- length(setdiff(.list_subcommands(child), skip_words)) > 0L
    out[[key]] <- list(group = is_group, text = child)
    if (is_group) {
      out <- c(out, read_tree(path, child))
    }
  }
  out
}

tree <- read_tree(character(), run_help(character()))
cmd_keys <- names(Filter(function(e) !e$group, tree))

ov <- jsonlite::read_json("build/access_overrides.json", simplifyVector = FALSE)
cov <- .check_override_keys(cmd_keys, ov)
if (length(cov$missing) || length(cov$extra)) {
  msg <- character()
  if (length(cov$missing)) {
    msg <- c(msg, "Commands with no override:",
             paste0("  - ", cov$missing, collapse = "\n"))
  }
  if (length(cov$extra)) {
    msg <- c(msg, "Override keys that are not terrio commands:",
             paste0("  - ", cov$extra, collapse = "\n"))
  }
  stop(paste(msg, collapse = "\n"), call. = FALSE)
}

commands <- list()
for (key in names(tree)) {
  e <- tree[[key]]
  u <- .parse_terrio_help(e$text, key)
  if (e$group) {
    # Group parents carry subalgorithms only; their Usage `<COMMAND>` is not an arg.
    u$input_arguments <- list()
    u$output_arguments <- list()
    u$input_output_arguments <- list()
    commands[[key]] <- .apply_overrides(u, NULL)
  } else {
    commands[[key]] <- .validate_usage(.apply_overrides(u, ov[[key]]))
  }
}

ver <- processx::run(bin, "--version", error_on_status = FALSE)$stdout
m <- regmatches(ver, regexec("^terrio\\s+(\\S+)", ver))[[1]]
if (length(m) < 2L) {
  stop("Cannot read a version from `terrio --version`: ", ver, call. = FALSE)
}

commit <- Sys.getenv("TERRIO_COMMIT", unset = "")
if (!nzchar(commit)) commit <- "unknown"

spec <- list(
  terrio_version = m[2],
  terrio_commit = commit,
  source = "help-parse",
  generated = as.character(Sys.Date()),
  commands = commands
)

dir.create("inst/specs", recursive = TRUE, showWarnings = FALSE)
jsonlite::write_json(spec, "inst/specs/terrio_usage.json",
                     auto_unbox = TRUE, pretty = TRUE, null = "null")
message("Wrote inst/specs/terrio_usage.json: ", length(commands), " entries")
