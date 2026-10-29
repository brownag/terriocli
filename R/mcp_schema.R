# Agent tool schemas: MCP and OpenAI function-calling shapes built from the spec.

.schema_name <- function(command) {
  paste0("terrio_", gsub("[- ]", "_", command))
}

# Group parents (filter, vsi, lineref) carry subalgorithms and no arguments.
.is_group <- function(usage) {
  length(usage$subalgorithms) > 0L || is.null(usage$family)
}

.schema_type <- function(type) {
  switch(type,
    integer = "integer",
    real = "number",
    boolean = "boolean",
    "string"
  )
}

# Array bounds: repeatable args use the count fields (unbounded = 2147483647);
# non-repeatable nargs > 1 is exactly nargs values, so max_count is ignored.
.schema_prop <- function(arg) {
  item_type <- .schema_type(arg$type)
  prop <- list(type = item_type)
  if (isTRUE(arg$repeatable)) {
    prop <- list(type = "array", items = list(type = item_type))
    if (arg$min_count > 0) prop$minItems <- arg$min_count
    if (arg$max_count < 2147483647) prop$maxItems <- arg$max_count
  } else if (arg$nargs > 1) {
    prop <- list(type = "array", items = list(type = item_type),
                 minItems = arg$nargs, maxItems = arg$nargs)
  }
  if (length(arg$choices) > 0L) {
    enum <- if (identical(prop$type, "array")) {
      prop$items$enum <- as.list(arg$choices)
      NULL
    } else {
      as.list(arg$choices)
    }
    if (!is.null(enum)) prop$enum <- enum
  }
  if (!is.null(arg$default_value) && arg$type != "boolean") {
    default <- arg$default_value
    if (arg$type %in% c("integer", "real")) {
      num <- suppressWarnings(as.numeric(default))
      if (!is.na(num)) default <- if (arg$type == "integer") as.integer(num) else num
    }
    prop$default <- default
  }
  prop$description <- arg$description
  prop[["x-access-mode"]] <- arg$access_mode
  prop[["x-geo-type"]] <- arg$geo_type
  prop
}

.schema_input <- function(usage) {
  args <- .all_args(usage)
  props <- lapply(args, .schema_prop)
  names(props) <- vapply(args, function(a) a$name, character(1))
  if (length(props) == 0L) props <- structure(list(), names = character(0))
  required <- vapply(Filter(function(a) isTRUE(a$required), args),
                     function(a) a$name, character(1))
  list(
    type = "object",
    properties = props,
    required = as.list(required)
  )
}

.schema_description <- function(usage, provider) {
  desc <- usage$description
  if (provider == "mcp") return(desc)
  sem <- usage$semantics
  notes <- character(0)
  if (isTRUE(sem$mutates_in_place)) notes <- c(notes, "Mutates datasets in place.")
  if (isFALSE(sem$idempotent)) notes <- c(notes, "Not idempotent.")
  paste(c(desc, notes), collapse = " ")
}

#' Build an Agent Tool Schema for One terrio Command
#'
#' @param command Command key after `terrio`, space-separated, e.g. `"warp"`
#'   or `"vsi delete"`.
#' @param provider `"mcp"` for an MCP tool definition or `"openai"` for an
#'   OpenAI function definition.
#'
#' @return A named list ready for `jsonlite::toJSON(auto_unbox = TRUE)`.
#' @export
terrio_tool_schema <- function(command, provider = c("mcp", "openai")) {
  provider <- match.arg(provider)
  usage <- terrio_spec(command)
  if (.is_group(usage)) {
    stop(sprintf("'%s' is a command group, not a tool", command), call. = FALSE)
  }
  name <- .schema_name(command)
  input <- .schema_input(usage)
  sem <- usage$semantics
  description <- .schema_description(usage, provider)
  if (provider == "openai") {
    return(list(
      type = "function",
      name = name,
      description = description,
      parameters = input
    ))
  }
  list(
    name = name,
    description = description,
    inputSchema = input,
    annotations = list(
      readOnlyHint = sem$read_only,
      destructiveHint = sem$mutates_in_place,
      idempotentHint = sem$idempotent,
      openWorldHint = TRUE
    )
  )
}

#' Build Agent Tool Schemas for All terrio Commands
#'
#' @param provider `"mcp"` or `"openai"`.
#' @param commands Optional character vector of command keys. Default is every
#'   non-group command in spec order.
#'
#' @return An unnamed list of tool schemas in spec key order.
#' @export
terrio_tool_schemas <- function(provider = c("mcp", "openai"), commands = NULL) {
  provider <- match.arg(provider)
  if (is.null(commands)) {
    commands <- names(.terrio_registry()$commands)
  }
  commands <- Filter(function(cmd) !.is_group(terrio_spec(cmd)), commands)
  lapply(commands, terrio_tool_schema, provider = provider)
}

#' Write Agent Tool Schemas to a JSON File
#'
#' @param path Output file path.
#' @param provider `"mcp"` or `"openai"`.
#'
#' @return `path`, invisibly.
#' @export
write_tool_schemas <- function(path, provider = c("mcp", "openai")) {
  provider <- match.arg(provider)
  jsonlite::write_json(terrio_tool_schemas(provider), path,
                       auto_unbox = TRUE, pretty = TRUE)
  invisible(path)
}
