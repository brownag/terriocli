# Mapper for terrio's native `--json-usage` document. Each command becomes one
# spec <Usage> (docs/spec-format.md). Like the help parser this is a
# parser-level draft: access modes, families and geo types are placeholders
# until the overrides apply. Base R plus jsonlite. No I/O.

#' Walk a `--json-usage` document depth first, keyed by command path
#'
#' Internal. Returns `key -> node` in document order, where `key` is the
#' command path after `terrio` (`"warp"`, `"vsi delete"`). The root is `"_root"`.
#' @noRd
.native_tree <- function(doc) {
  out <- list()
  seen <- character()

  walk <- function(node) {
    p <- unlist(node$full_path, use.names = FALSE)
    key <- if (length(p) <= 1L) "_root" else paste(p[-1], collapse = " ")
    if (key %in% seen) {
      stop("Duplicate command key `", key, "` in usage document.", call. = FALSE)
    }
    seen <<- c(seen, key)
    out[[key]] <<- node
    for (child in node$sub_algorithms) {
      walk(child)
    }
  }

  walk(doc)
  out
}

#' Filter native command keys to a kept leaf set
#'
#' Internal. `keys` is in document order. Leaves in `keep` survive, as do group
#' nodes with a kept descendant (H3); `"_root"` never does.
#' @noRd
.native_key_set <- function(keys, keep) {
  keys <- setdiff(keys, "_root")
  if (!length(keys)) {
    return(character())
  }
  keep <- unlist(keep, use.names = FALSE)
  kept <- vapply(keys, function(k) {
    k %in% keep || any(startsWith(keep, paste0(k, " ")))
  }, logical(1), USE.NAMES = FALSE)
  keys[kept]
}

#' Map one native argument to a spec Arg
#'
#' Internal. `position` is the 0-based positional index, or `NULL` for options.
#' @noRd
.native_arg <- function(a, position) {
  positional <- isTRUE(a$positional)
  flag <- if (is.null(a$flag)) NULL else a$flag

  types <- c(
    number = "real", integer = "integer", boolean = "boolean",
    string = "string", path = "string"
  )
  raw_type <- if (is.null(a$type)) "string" else a$type
  type <- unname(types[raw_type])
  if (length(type) != 1L || is.na(type)) {
    stop("Unknown native argument type `", raw_type, "` for `",
         if (is.null(a$name)) "" else a$name, "`.", call. = FALSE)
  }

  name <- if (positional) {
    if (!is.null(a$metavar) && nzchar(a$metavar)) {
      .help_key(a$metavar)
    } else {
      .help_key(a$name)
    }
  } else {
    gsub("-", "_", sub("^-+", "", if (is.null(flag)) a$name else flag))
  }

  # Native `min_count`/`max_count` are clap `num_args`: values per occurrence.
  # The spec's count fields are occurrence bounds, not value counts, so the
  # native counts only feed `nargs`; the spec counts mirror `.parse_terrio_help()`
  # for the same shape: options 0/1 (1/1 when the option is required),
  # positionals 1/1, booleans 0/1.
  if (identical(type, "boolean")) {
    nargs <- 0L
    min_count <- 0L
  } else {
    if (is.null(a$max_count)) {
      # Unbounded maximum: no fixed arity to describe, so keep the help
      # convention of one value per occurrence. The unbounded range is carried
      # by `repeatable`/`max_count` after the overrides apply.
      nargs <- 1L
    } else {
      min_values <- if (is.null(a$min_count)) 0L else as.integer(a$min_count)
      max_values <- as.integer(a$max_count)
      nargs <- if (min_values == max_values) max_values else min_values
    }
    min_count <- if (positional || isTRUE(a$required)) 1L else 0L
  }
  max_count <- 1L

  list(
    name = name,
    flag = flag,
    aliases = if (is.null(flag)) list() else list(flag),
    type = type,
    geo_type = if (positional) "string" else type,
    access_mode = if (positional) "read_only" else "none",
    create_when_arg_present = NULL,
    update_when_arg_present = list(),
    description = if (is.null(a$description)) "" else a$description,
    required = if (positional) TRUE else isTRUE(a$required),
    positional = positional,
    position = if (positional) as.integer(position) else NULL,
    nargs = nargs,
    repeatable = FALSE,
    min_count = min_count,
    max_count = max_count,
    metavar = a$metavar,
    default_value = a$default,
    choices = if (is.null(a$choices)) list() else as.list(a$choices)
  )
}

#' Map one native command node to a spec Usage
#'
#' Internal. `key` is the command path after `terrio`. Groups (nodes with
#' children) carry `subalgorithms` and no arguments.
#' @noRd
.native_usage <- function(node, key) {
  subs <- node$sub_algorithms
  group <- length(subs) > 0L

  counter <- 0L
  bucket <- function(args) {
    out <- lapply(args, function(a) {
      pos <- NULL
      if (isTRUE(a$positional)) {
        pos <- counter
        counter <<- counter + 1L
      }
      .native_arg(a, pos)
    })
    unname(out)
  }
  get_args <- function(field) {
    if (group || is.null(node[[field]])) list() else node[[field]]
  }

  inputs <- bucket(get_args("input_arguments"))
  input_outputs <- bucket(get_args("input_output_arguments"))
  outputs <- bucket(get_args("output_arguments"))

  list(
    name = sub("^.* ", "", key),
    full_path = paste("terrio", key),
    description = if (is.null(node$description)) "" else node$description,
    family = NA_character_,
    input_arguments = inputs,
    output_arguments = outputs,
    input_output_arguments = input_outputs,
    subalgorithms = lapply(subs, function(s) {
      list(
        name = s$name,
        description = if (is.null(s$description)) "" else s$description
      )
    }),
    semantics = list(
      idempotent = NA,
      mutates_in_place = FALSE,
      read_only = FALSE,
      pipeline_streamable = FALSE
    )
  )
}

#' Map a `--json-usage` document to a spec command list
#'
#' Internal. `keep` is the set of leaf command keys to build; group parents with
#' a kept descendant are included. Overrides are applied later.
#' @noRd
.native_spec <- function(doc, keep) {
  tree <- .native_tree(doc)
  keys <- .native_key_set(names(tree), keep)
  commands <- lapply(keys, function(k) .native_usage(tree[[k]], k))
  names(commands) <- keys
  list(commands = commands)
}
