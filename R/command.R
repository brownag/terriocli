# Command module: pure functions over one command's usage list (one entry of
# the spec's `commands`). No binary is needed. Positionals are sorted by
# `position`; the primary input and output feed pipelines and default paths.

# Lowest-position positional in `args`, optionally restricted to dataset-typed
# args. NULL when there is none. Ties keep list order.
.cmd_lowest_positional <- function(args, dataset = FALSE) {
  pos <- Filter(function(a) {
    isTRUE(a$positional) && (!dataset || identical(a$type, "dataset"))
  }, args)
  if (length(pos) == 0L) {
    return(NULL)
  }
  pos[[which.min(vapply(pos, function(a) as.numeric(a$position), numeric(1)))]]
}

# All arguments of a command, across the three buckets (input, output,
# in-place). Same order as the former `.all_args` and `.usage_args`.
.cmd_all_args <- function(usage) {
  c(usage$input_arguments, usage$output_arguments, usage$input_output_arguments)
}

# The non-positional arguments (options and flags).
.cmd_options <- function(usage) {
  Filter(function(a) !isTRUE(a$positional), .cmd_all_args(usage))
}

# Positional arguments across all buckets, sorted by position.
.cmd_positionals <- function(usage) {
  pos <- Filter(function(a) isTRUE(a$positional), .cmd_all_args(usage))
  pos[order(vapply(pos, function(a) as.numeric(a$position), numeric(1)))]
}

# The primary input: the lowest-position dataset positional among input and
# in-place arguments (in-place counts as input, D-50). NULL if none.
.cmd_primary_input <- function(usage) {
  .cmd_lowest_positional(c(usage$input_arguments, usage$input_output_arguments),
                         dataset = TRUE)
}

# The primary output (D-52). The lowest-position output positional wins; the
# in-place target is used only when no output positional exists. NULL if none.
.cmd_primary_output <- function(usage) {
  out <- .cmd_lowest_positional(usage$output_arguments)
  if (!is.null(out)) {
    return(out)
  }
  .cmd_lowest_positional(usage$input_output_arguments)
}

# Group parents (filter, vsi, lineref) carry subalgorithms and no arguments.
.cmd_is_group <- function(usage) {
  length(usage$subalgorithms) > 0L || is.null(usage$family)
}

# Base wrapper name for a spec key. The generator adds `_cmd` on collision.
.cmd_fn_name <- function(key) {
  paste0("terrio_", gsub("[- ]", "_", key))
}

# MCP tool name for a spec key. The pipeline-level command is
# `terrio_pipeline_cmd`, because `terrio_pipeline()` is hand-written (D-55).
.cmd_mcp_name <- function(key) {
  if (identical(key, "pipeline")) {
    return("terrio_pipeline_cmd")
  }
  paste0("terrio_", gsub("[- ]", "_", key))
}

# Explicit reserved set (D-54): the hand-written `terrio_*` functions in `R/`
# (non-generated files). A generated wrapper with one of these names is
# renamed by the generator. Keep in step with `grep '^terrio_' R/*.R`.
.reserved_wrapper_names <- function() {
  c(
    "terrio_bin",
    "terrio_check_version",
    "terrio_command_line",
    "terrio_commands",
    "terrio_install",
    "terrio_pipeline",
    "terrio_run",
    "terrio_spec",
    "terrio_tool_schema",
    "terrio_tool_schemas",
    "terrio_version"
  )
}
