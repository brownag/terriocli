# Mapper for terrio's versioned `--json-usage` document (schema 0.1). The
# wrapper carries `schema_version`/`unstable`/`program`/`version` and one
# recursive `command` tree. Each command becomes one spec <Usage>
# (docs/spec-format.md). Like the help parser this is a parser-level draft:
# access modes, geotypes, families and semantics are placeholders until the
# overrides apply. Base R plus jsonlite. No I/O.

# Arguments every command carries for the catalog/help plumbing. The help
# parser drops `--help`/`--version`; the catalog-only flag goes too so the
# draft describes command arguments only.
.native_metadata_arg <- function(a) {
  identical(a$name, "json_usage") ||
    (!is.null(a$action) &&
      a$action %in% c("help", "help_short", "help_long", "version"))
}

# The registry key for an `unknown` argument is the command key plus the clap
# id, e.g. `sort.method`. Without a command the pair cannot be named, so the
# argument keeps failing closed.
.native_fallback_key <- function(a, command) {
  if (is.null(command) || is.null(a$name)) {
    NA_character_
  } else {
    paste0(command, ".", a$name)
  }
}

# Every `unknown`-typed argument in a command tree, keyed `command.arg`, in
# document order. Used to reject stale registry entries before mapping.
.native_unknown_ids <- function(tree) {
  ids <- character()
  for (key in names(tree)) {
    node <- tree[[key]]
    if (length(node$subcommands)) {
      next
    }
    for (a in node$arguments) {
      if (!.native_metadata_arg(a) && identical(a$type, "unknown")) {
        ids <- c(ids, paste0(key, ".", a$name))
      }
    }
  }
  ids
}

#' Walk a `--json-usage` document depth first, keyed by command path
#'
#' Internal. Returns `key -> node` in document order, where `key` is the
#' command path after the program (`"warp"`, `"vsi delete"`). The root is
#' `"_root"`. Accepts the v0.1 wrapper or a bare command node.
#' @noRd
.native_tree <- function(doc) {
  root <- if (!is.null(doc$command)) doc$command else doc
  out <- list()
  seen <- character()

  walk <- function(node) {
    p <- unlist(node$path, use.names = FALSE)
    if (is.null(p) || !length(p)) {
      stop("Native command node has no `path`.", call. = FALSE)
    }
    key <- if (length(p) <= 1L) "_root" else paste(p[-1], collapse = " ")
    if (key %in% seen) {
      stop("Duplicate command key `", key, "` in usage document.", call. = FALSE)
    }
    seen <<- c(seen, key)
    out[[key]] <<- node
    for (child in node$subcommands) {
      walk(child)
    }
  }

  walk(root)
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
#' `command` is the flattened command key used in error messages and in the
#' `command.arg` lookup into `fallbacks`, a named character vector of explicitly
#' resolved spec types for `unknown` payload types.
#' @noRd
.native_arg <- function(a, position, command = NULL, fallbacks = character()) {
  positional <- !is.null(a$position)
  short <- if (is.null(a$short) || !nzchar(a$short)) NULL else paste0("-", a$short)
  long <- if (is.null(a$long) || !nzchar(a$long)) NULL else paste0("--", a$long)
  flag <- if (!is.null(long)) long else short

  types <- c(
    number = "real", integer = "integer", boolean = "boolean",
    string = "string", path = "string"
  )
  raw_type <- if (is.null(a$type)) "string" else a$type
  type <- unname(types[raw_type])
  if (identical(raw_type, "unknown")) {
    # An explicit exception only, never an inferred type. `.native_spec()`
    # rejects entries that do not name a real `unknown` argument.
    key <- .native_fallback_key(a, command)
    if (!is.na(key) && key %in% names(fallbacks)) {
      type <- unname(fallbacks[[key]])
    }
  }
  if (length(type) != 1L || is.na(type)) {
    stop("Unknown native argument type `", raw_type, "` for argument `",
         if (is.null(a$name)) "" else a$name, "`",
         if (!is.null(command)) paste0(" in command `", command, "`") else "",
         ".", call. = FALSE)
  }

  name <- if (!is.null(long)) {
    gsub("-", "_", sub("^-+", "", long))
  } else if (!is.null(short)) {
    sub("^-+", "", short)
  } else {
    value_names <- unlist(a$value_names, use.names = FALSE)
    if (length(value_names)) .help_key(value_names[[1]]) else .help_key(a$name)
  }

  aliases <- unique(c(
    short, long,
    if (length(a$short_aliases)) {
      paste0("-", unlist(a$short_aliases, use.names = FALSE))
    },
    if (length(a$long_aliases)) {
      paste0("--", unlist(a$long_aliases, use.names = FALSE))
    }
  ))
  aliases <- as.list(unname(aliases))

  # Native `num_args` is clap's values-per-occurrence. Flag actions take no
  # values; a boolean value parser (`action: "set"` with a non-zero maximum)
  # still takes one. An unbounded maximum has no fixed arity, so keep the help
  # convention of one value per occurrence. The other spec count fields are
  # occurrence bounds, not value counts: positionals 1/1, options 0/1, and
  # options required by the payload 1/1.
  action <- if (is.null(a$action)) "" else a$action
  num <- a$num_args
  max_values <- if (is.null(num) || is.null(num$max)) NULL else as.integer(num$max)
  is_flag <- action %in% c("set_true", "set_false") ||
    (identical(type, "boolean") && (is.null(max_values) || max_values == 0L))
  if (is_flag) {
    nargs <- 0L
  } else if (is.null(max_values)) {
    nargs <- 1L
  } else {
    min_values <- if (is.null(num$min)) 0L else as.integer(num$min)
    nargs <- if (min_values == max_values) max_values else min_values
  }
  min_count <- if (positional || isTRUE(a$required)) 1L else 0L

  # D-48: an `append` option with a unit or unbounded value maximum repeats.
  # Fixed multi-value appends (`te`, `tr`, `bounds`) keep `nargs = k`.
  repeatable <- identical(action, "append") &&
    (is.null(max_values) || max_values == 1L)
  max_count <- if (repeatable) 2147483647L else 1L

  default_value <- NULL
  if (!is_flag) {
    dflt <- unlist(a$default, use.names = FALSE)
    if (length(dflt)) {
      default_value <- if (length(dflt) == 1L) dflt[[1]] else as.list(unname(dflt))
    }
  }

  value_names <- unlist(a$value_names, use.names = FALSE)
  metavar <- if (is_flag || !length(value_names)) {
    NULL
  } else {
    paste(value_names, collapse = " ")
  }

  .new_arg(
    name,
    flag = flag,
    aliases = aliases,
    type = type,
    geo_type = if (positional) "string" else type,
    access_mode = if (positional) "read_only" else "none",
    create_when_arg_present = NULL,
    update_when_arg_present = list(),
    description = if (is.null(a$description)) "" else a$description,
    required = isTRUE(a$required),
    positional = positional,
    position = if (positional) as.integer(position) else NULL,
    nargs = nargs,
    repeatable = repeatable,
    min_count = min_count,
    max_count = max_count,
    metavar = metavar,
    default_value = default_value,
    choices = as.list(unlist(a$choices, use.names = FALSE))
  )
}

#' Map one native command node to a spec Usage
#'
#' Internal. `key` is the command path after the program. Groups (nodes with
#' subcommands) carry `subalgorithms` and no arguments. Flat `arguments` land
#' in `input_arguments` as a draft; the override layer owns the final buckets.
#' @noRd
.native_usage <- function(node, key, fallbacks = character()) {
  subs <- node$subcommands
  group <- length(subs) > 0L

  counter <- 0L
  args <- list()
  for (a in if (group) list() else node$arguments) {
    if (.native_metadata_arg(a)) {
      next
    }
    pos <- NULL
    if (!is.null(a$position)) {
      pos <- counter
      counter <- counter + 1L
    }
    args[[length(args) + 1L]] <- .native_arg(a, pos, key, fallbacks)
  }

  path <- unlist(node$path, use.names = FALSE)
  full_path <- if (length(path)) paste(path, collapse = " ") else paste("terrio", key)

  list(
    name = sub("^.* ", "", key),
    full_path = full_path,
    description = if (is.null(node$description)) "" else node$description,
    family = NA_character_,
    input_arguments = args,
    output_arguments = list(),
    input_output_arguments = list(),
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
#' a kept descendant are included. `fallbacks` maps explicit `command.arg`
#' exceptions for `unknown` payload types to spec types; every key must name an
#' `unknown` argument in the document or it is a stale exception. Overrides are
#' applied later.
#' @noRd
.native_spec <- function(doc, keep, fallbacks = character()) {
  tree <- .native_tree(doc)
  stale <- setdiff(names(fallbacks), .native_unknown_ids(tree))
  if (length(stale)) {
    stop(
      "Native type fallback keys do not name unknown-typed arguments in the ",
      "usage document:\n",
      paste0("  - ", stale, collapse = "\n"),
      call. = FALSE
    )
  }
  keys <- .native_key_set(names(tree), keep)
  commands <- lapply(keys, function(k) .native_usage(tree[[k]], k, fallbacks))
  names(commands) <- keys
  list(commands = commands)
}
