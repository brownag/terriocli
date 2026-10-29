# Spec registry: loads the terrio usage spec once and caches it per path.

.terriocli_state <- new.env(parent = emptyenv())

# Load the spec at getOption("terriocli.spec_path"); reload when the path changes.
.terrio_registry <- function() {
  path <- getOption(
    "terriocli.spec_path",
    system.file("specs/terrio_usage.json", package = "terriocli")
  )
  if (!is.character(path) || length(path) != 1L || !nzchar(path) || !file.exists(path)) {
    stop(sprintf("terrio spec not found: '%s'", paste(path, collapse = " ")), call. = FALSE)
  }
  if (!identical(.terriocli_state$path, path) || is.null(.terriocli_state$spec)) {
    .terriocli_state$spec <- jsonlite::read_json(path, simplifyVector = FALSE)
    .terriocli_state$path <- path
  }
  .terriocli_state$spec
}

# Spec-level metadata, under the spec file's own field names.
.terrio_spec_meta <- function() {
  spec <- .terrio_registry()
  list(
    terrio_version = spec$terrio_version,
    terrio_commit = spec$terrio_commit,
    source = spec$source
  )
}

# All arguments of a usage: input, output, then input_output buckets.
.all_args <- function(usage) {
  c(usage$input_arguments, usage$output_arguments, usage$input_output_arguments)
}

#' Look Up One terrio Command in the Spec
#'
#' @param command Command key after `terrio`, space-separated, e.g. `"warp"`
#'   or `"vsi delete"`.
#'
#' @return The command's usage object (a named list).
#' @export
terrio_spec <- function(command) {
  commands <- .terrio_registry()$commands
  if (!is.character(command) || length(command) != 1L || is.na(command) ||
      !command %in% names(commands)) {
    stop(sprintf("Unknown terrio command: '%s'", paste(command, collapse = " ")),
         call. = FALSE)
  }
  commands[[command]]
}

#' List terrio Commands and Their Semantics
#'
#' @return A data.frame with one row per spec key and columns `command`,
#'   `family`, `read_only`, `mutates_in_place`, `idempotent`. Missing fields
#'   are `NA`.
#' @export
terrio_commands <- function() {
  commands <- .terrio_registry()$commands
  sem <- function(u, field) {
    v <- u$semantics[[field]]
    if (is.null(v)) NA else v
  }
  data.frame(
    command = names(commands),
    family = unname(vapply(commands, function(u) {
      if (is.null(u$family)) NA_character_ else u$family
    }, character(1))),
    read_only = unname(vapply(commands, sem, logical(1), field = "read_only")),
    mutates_in_place = unname(vapply(commands, sem, logical(1), field = "mutates_in_place")),
    idempotent = unname(vapply(commands, sem, logical(1), field = "idempotent")),
    stringsAsFactors = FALSE,
    row.names = NULL
  )
}
