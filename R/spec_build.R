# Build spec commands from terrio's `--help` text or `--json-usage` document.
# The source helpers return parser-level drafts; .build_spec() owns filtering,
# overrides, validation and the spec wrapper. Base R plus processx and jsonlite.

#' Build spec commands from terrio's `--help` output
#'
#' Internal. Walks the command tree from the root, skipping `help` and `mcp`,
#' and parses every kept command with `.parse_terrio_help()`. Group parents keep
#' their subalgorithms but carry no arguments. When `keys` is non-NULL, only
#' those leaf commands and their ancestor groups are kept, in document order.
#' @noRd
.help_spec <- function(bin, keys = NULL) {
  run_help <- function(words) {
    res <- processx::run(bin, c(words, "--help"), error_on_status = FALSE)
    if (res$status != 0L) {
      stop("`terrio ", paste(words, collapse = " "), " --help` exited ", res$status,
           call. = FALSE)
    }
    res$stdout
  }

  skip_words <- c("help", "mcp")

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
  if (!is.null(keys)) {
    tree <- tree[.native_key_set(names(tree), keys)]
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
    }
    commands[[key]] <- u
  }
  list(commands = commands)
}

#' Load the explicit `unknown` native type fallback registry
#'
#' Internal. Reads the tracked `build/native_type_fallbacks.json` registry of
#' `command.arg -> {type, reason}` entries and returns a named character vector
#' of spec types. Fails on malformed entries so the mapper only ever resolves
#' types the registry spells out explicitly.
#' @noRd
.native_fallbacks <- function(path = "build/native_type_fallbacks.json") {
  if (!file.exists(path)) {
    stop("Native type fallback registry not found: ", path, call. = FALSE)
  }
  raw <- jsonlite::read_json(path, simplifyVector = FALSE)
  if (!is.list(raw) || (length(raw) && is.null(names(raw)))) {
    stop("Native type fallback registry must be an object keyed by ",
         "`command.arg`: ", path, call. = FALSE)
  }

  out <- character(length(raw))
  names(out) <- names(raw)
  for (i in seq_along(raw)) {
    key <- names(raw)[[i]]
    entry <- raw[[i]]
    if (!is.list(entry) || is.null(names(entry))) {
      stop("Native type fallback `", key, "` must be an object with `type` ",
           "and `reason`.", call. = FALSE)
    }
    extra <- setdiff(names(entry), c("type", "reason"))
    if (length(extra)) {
      stop("Native type fallback `", key, "` has unknown entry key(s): ",
           paste0("`", extra, "`", collapse = ", "), ".", call. = FALSE)
    }
    type <- entry$type
    if (!is.character(type) || length(type) != 1L || is.na(type) ||
        !type %in% .arg_types) {
      stop("Native type fallback `", key, "` needs a `type` in the spec type ",
           "vocabulary (", paste(.arg_types, collapse = ", "), ").",
           call. = FALSE)
    }
    reason <- entry$reason
    if (!is.character(reason) || length(reason) != 1L || is.na(reason) ||
        !nzchar(trimws(reason))) {
      stop("Native type fallback `", key, "` needs a non-empty `reason`.",
           call. = FALSE)
    }
    out[[i]] <- type
  }
  out
}

#' Build spec commands from terrio's `--json-usage` output
#'
#' Internal. Runs the binary once and maps the document with `.native_spec()`.
#' A NULL `keys` keeps every leaf command (nodes without `subcommands`, in
#' document order; the `_root` node never counts). `fallbacks` is the explicit
#' `command.arg` type registry for `unknown` payload types. A binary that
#' cannot answer `--json-usage`, or answers with a non-v0.1 document, is an
#' error: there is no automatic fallback to help parsing.
#' @noRd
.native_spec_from_bin <- function(bin, keys = NULL,
                                  fallbacks = .native_fallbacks()) {
  res <- processx::run(bin, "--json-usage", error_on_status = FALSE)
  if (res$status != 0L) {
    msg <- trimws(res$stderr)
    stop("`terrio --json-usage` exited ", res$status,
         if (nzchar(msg)) paste0(": ", msg) else ".",
         " This terrio build may not support the v0.1 usage catalog. ",
         "Use TERRIO_USAGE_SOURCE=help to build the spec from --help.",
         call. = FALSE)
  }

  doc <- tryCatch(
    jsonlite::fromJSON(res$stdout, simplifyVector = FALSE),
    error = function(e) {
      stop("`terrio --json-usage` did not emit valid JSON: ",
           conditionMessage(e),
           " Use TERRIO_USAGE_SOURCE=help to build the spec from --help.",
           call. = FALSE)
    }
  )
  schema <- doc$schema_version
  if (!is.null(schema) && !identical(as.character(schema), "0.1")) {
    stop("Unsupported `terrio --json-usage` schema_version `",
         as.character(schema), "`; this terriocli build supports `0.1`. ",
         "Use TERRIO_USAGE_SOURCE=help to build the spec from --help.",
         call. = FALSE)
  }
  if (is.null(doc$command)) {
    stop("`terrio --json-usage` did not emit a v0.1 usage document ",
         "(no `command` root). Use TERRIO_USAGE_SOURCE=help to build the ",
         "spec from --help.", call. = FALSE)
  }

  if (is.null(keys)) {
    tree <- .native_tree(doc)
    leaves <- vapply(
      tree, function(node) length(node$subcommands) == 0L, logical(1)
    )
    keys <- names(tree)[leaves & names(tree) != "_root"]
  }
  .native_spec(doc, keys, fallbacks)
}

#' Build a complete terrio spec from one source
#'
#' Internal. `native` is the default source (`--json-usage`); `help` is the
#' explicit alternate (`TERRIO_USAGE_SOURCE=help`). Filters before validation,
#' applies overrides per command, validates leaves and checks that the override
#' set matches the built leaves.
#' @noRd
.build_spec <- function(bin, source = c("native", "help"), keys = NULL,
                        commit = "unknown") {
  source <- if (length(source)) source[[1L]] else ""
  if (!is.character(source) || !source %in% c("help", "native")) {
    stop("`source` must be one of \"help\" or \"native\".", call. = FALSE)
  }

  built <- switch(
    source,
    help = .help_spec(bin, keys),
    native = .native_spec_from_bin(bin, keys)
  )
  commands <- built$commands
  is_group <- vapply(
    commands, function(u) length(u$subalgorithms) > 0L, logical(1)
  )
  leaves <- names(commands)[!is_group]

  ov <- jsonlite::read_json("build/access_overrides.json", simplifyVector = FALSE)
  if (!is.null(keys)) {
    ov <- ov[intersect(names(ov), leaves)]
  }

  for (key in names(commands)) {
    if (is_group[[key]]) {
      commands[[key]] <- .apply_overrides(commands[[key]], NULL)
    } else {
      commands[[key]] <- .validate_usage(
        .apply_overrides(commands[[key]], ov[[key]])
      )
    }
  }

  cov <- .check_override_keys(leaves, ov)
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

  ver <- processx::run(bin, "--version", error_on_status = FALSE)$stdout
  m <- regmatches(ver, regexec("^terrio\\s+(\\S+)", ver))[[1]]
  if (length(m) < 2L) {
    stop("Cannot read a version from `terrio --version`: ", ver, call. = FALSE)
  }

  .spec_document(commands, m[2], commit, source)
}

#' Assemble the spec wrapper document
#'
#' Internal. `source` may be the builder token (`help`, `native`) or the
#' serialized value (`help-parse`, `json-usage`).
#' @noRd
.spec_document <- function(commands, version, commit, source,
                           date = Sys.Date()) {
  source <- if (length(source)) source[[1L]] else ""
  source <- switch(
    source,
    help = "help-parse",
    native = "json-usage",
    "help-parse" = "help-parse",
    "json-usage" = "json-usage",
    stop("Unknown spec source `", source, "`.", call. = FALSE)
  )
  list(
    terrio_version = version,
    terrio_commit = commit,
    source = source,
    generated = as.character(date),
    commands = commands
  )
}
