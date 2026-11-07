# Unit tests for the native v0.1 `--json-usage` mapper. The fixture is a
# captured, cut-down wrapper document: root, sort (unknown type), validate-cog
# (defaults/choices), the nested vsi/sozip group and warp (multi-value and
# aliases). No binary is needed.

native_fixture <- function() {
  jsonlite::fromJSON(
    testthat::test_path("fixtures/json-usage/v0.1.json"),
    simplifyVector = FALSE
  )
}

native_tree <- function() {
  .native_tree(native_fixture())
}

# Native argument by clap id, not the mapped spec name.
native_find_arg <- function(node, name) {
  hit <- Filter(function(a) identical(a$name, name), node$arguments)
  hit[[1]]
}

test_that("native_tree flattens the v0.1 wrapper in document order", {
  tree <- native_tree()

  expect_identical(
    names(tree),
    c(
      "_root", "sort", "validate-cog", "vsi", "vsi delete", "vsi sozip",
      "vsi sozip create", "warp"
    )
  )
  expect_identical(tree[["_root"]]$name, "terrio")
  expect_identical(tree[["_root"]]$path, list("terrio"))
  expect_identical(tree[["vsi sozip create"]]$name, "create")
  expect_identical(
    tree[["vsi sozip create"]]$path,
    list("terrio", "vsi", "sozip", "create")
  )
  expect_identical(tree[["warp"]]$name, "warp")
})

test_that("native_tree accepts a bare command node", {
  tree <- .native_tree(native_fixture()$command)

  expect_identical(names(tree)[[1]], "_root")
  expect_identical(names(tree)[[2]], "sort")
})

test_that("native_tree stops on a duplicate command key", {
  leaf <- function(path, name) {
    list(
      name = name,
      path = as.list(path),
      description = name,
      subcommands = list(),
      arguments = list()
    )
  }
  doc <- list(command = leaf(c("terrio"), "terrio"))
  doc$command$subcommands <- list(
    leaf(c("terrio", "dup"), "dup"),
    leaf(c("terrio", "dup"), "dup")
  )

  expect_error(
    .native_tree(doc),
    "Duplicate command key `dup`",
    fixed = TRUE
  )
})

test_that("native_key_set keeps document order and ancestor groups", {
  keys <- names(native_tree())

  expect_identical(
    .native_key_set(keys, "vsi sozip create"),
    c("vsi", "vsi sozip", "vsi sozip create")
  )
  expect_identical(.native_key_set(keys, "validate-cog"), "validate-cog")
  expect_identical(
    .native_key_set(keys, c("warp", "vsi delete")),
    c("vsi", "vsi delete", "warp")
  )
  expect_identical(.native_key_set(keys, character()), character())
  expect_false("_root" %in% .native_key_set(keys, keys))
  expect_false("sort" %in% .native_key_set(keys, "warp"))
})

test_that("native_arg derives flags, aliases and names from the v0.1 fields", {
  delete <- native_tree()[["vsi delete"]]

  recursive <- .native_arg(native_find_arg(delete, "recursive"), NULL, "vsi delete")
  expect_identical(recursive$name, "recursive")
  expect_identical(recursive$flag, "--recursive")
  expect_identical(
    recursive$aliases,
    list("-r", "--recursive", "-R")
  )
  expect_false(recursive$positional)
  expect_null(recursive$position)

  path <- .native_arg(native_find_arg(delete, "path"), 0L, "vsi delete")
  expect_identical(path$name, "path")
  expect_null(path$flag)
  expect_identical(path$aliases, list())
  expect_true(path$positional)
  expect_identical(path$position, 0L)

  # A variadic positional with several value names takes the first as its key.
  create <- native_tree()[["vsi sozip create"]]
  input <- .native_arg(native_find_arg(create, "paths"), 0L, "vsi sozip create")
  expect_identical(input$name, "input")
  expect_identical(input$metavar, "INPUT OUTPUT")

  warp <- native_tree()[["warp"]]
  format <- .native_arg(native_find_arg(warp, "format"), NULL, "warp")
  expect_identical(format$name, "format")
  expect_identical(format$flag, "--format")
  expect_identical(format$aliases, list("-f", "--format", "--of"))

  overview <- .native_arg(native_find_arg(warp, "overview"), NULL, "warp")
  expect_identical(overview$aliases, list("--overview", "--ovr"))
  expect_identical(overview$flag, "--overview")
})

test_that("native_arg maps the v0.1 type vocabulary and fails closed", {
  mapped <- function(type) {
    .native_arg(
      list(name = "x", long = "x", type = type),
      NULL, "cmd"
    )$type
  }

  expect_identical(mapped("number"), "real")
  expect_identical(mapped("integer"), "integer")
  expect_identical(mapped("boolean"), "boolean")
  expect_identical(mapped("string"), "string")
  expect_identical(mapped("path"), "string")

  expect_error(
    .native_arg(
      list(name = "method", long = "method", type = "unknown"),
      NULL, "sort"
    ),
    "Unknown native argument type `unknown` for argument `method` in command `sort`.",
    fixed = TRUE
  )

  # The failure travels through the command mapper too (D-40).
  expect_error(
    .native_usage(native_tree()[["sort"]], "sort"),
    "Unknown native argument type `unknown` for argument `method` in command `sort`.",
    fixed = TRUE
  )
})

test_that("native_arg maps value counts and requiredness", {
  tree <- native_tree()
  warp <- tree[["warp"]]
  delete <- tree[["vsi delete"]]

  tap <- .native_arg(native_find_arg(warp, "tap"), NULL, "warp")
  expect_identical(tap$nargs, 0L)
  expect_identical(tap$min_count, 0L)
  expect_identical(tap$max_count, 1L)
  expect_null(tap$metavar)

  tr <- .native_arg(native_find_arg(warp, "tr"), NULL, "warp")
  expect_identical(tr$nargs, 2L)
  expect_identical(tr$min_count, 0L)
  expect_identical(tr$max_count, 1L)

  path <- .native_arg(native_find_arg(delete, "path"), 0L, "vsi delete")
  expect_identical(path$nargs, 1L)
  expect_identical(path$min_count, 1L)
  expect_identical(path$max_count, 1L)
  expect_true(path$required)

  # Unbounded `num_args.max` keeps the help convention of one value.
  create <- tree[["vsi sozip create"]]
  input <- .native_arg(native_find_arg(create, "paths"), 0L, "vsi sozip create")
  expect_identical(input$nargs, 1L)
  expect_identical(input$min_count, 1L)

  # Bounded ranges use the minimum; required options are occurrence-required.
  scale <- .native_arg(
    list(
      name = "scale", long = "scale", type = "number",
      num_args = list(min = 0, max = 4)
    ),
    NULL, "cmd"
  )
  expect_identical(scale$nargs, 0L)
  expect_identical(scale$min_count, 0L)

  required <- .native_arg(
    list(
      name = "array", long = "array", type = "string", required = TRUE,
      num_args = list(min = 1, max = 1)
    ),
    NULL, "cmd"
  )
  expect_identical(required$nargs, 1L)
  expect_identical(required$min_count, 1L)

  # A count action takes no values.
  count <- .native_arg(
    list(
      name = "verbose", short = "v", type = "integer", action = "count",
      num_args = list(min = 0, max = 0)
    ),
    NULL, "cmd"
  )
  expect_identical(count$nargs, 0L)
  expect_identical(count$flag, "-v")

  # A boolean value parser with a non-zero maximum is not a bare flag.
  bool_value <- .native_arg(
    list(
      name = "keep_lower_dimension_geometries",
      long = "keep-lower-dimension-geometries", type = "boolean",
      action = "set", num_args = list(min = 1, max = 1),
      value_names = list("KEEP")
    ),
    NULL, "layer-algebra"
  )
  expect_identical(bool_value$type, "boolean")
  expect_identical(bool_value$nargs, 1L)
  expect_identical(bool_value$metavar, "KEEP")
  expect_null(bool_value$default_value)
})

test_that("native_arg maps defaults, choices and metavars", {
  tree <- native_tree()

  validate <- .native_usage(tree[["validate-cog"]], "validate-cog")
  profile <- Filter(function(a) a$name == "profile", validate$input_arguments)[[1]]
  expect_identical(profile$default_value, "rio-cogeo")
  expect_identical(profile$choices, list("rio-cogeo", "gdal"))
  expect_identical(profile$type, "string")
  expect_identical(profile$geo_type, "string")
  expect_identical(profile$access_mode, "none")
  expect_identical(profile$metavar, "PROFILE")
  expect_false(profile$required)

  full_check <- Filter(function(a) a$name == "full_check", validate$input_arguments)[[1]]
  expect_identical(full_check$default_value, "auto")
  expect_identical(full_check$choices, list("auto", "yes", "no"))

  warp <- tree[["warp"]]
  resampling <- .native_arg(native_find_arg(warp, "resampling"), NULL, "warp")
  expect_identical(resampling$default_value, "near")
  expect_identical(resampling$choices, list())

  tap <- .native_arg(native_find_arg(warp, "tap"), NULL, "warp")
  expect_null(tap$default_value)

  # An empty native default maps to NULL; several values stay a list.
  empty <- .native_arg(
    list(name = "x", long = "x", type = "string", default = list()),
    NULL, "cmd"
  )
  expect_null(empty$default_value)

  tiled <- .native_arg(
    list(
      name = "tile_size", long = "tile-size", type = "integer",
      num_args = list(min = 2, max = 2), default = list("256", "256")
    ),
    NULL, "warp"
  )
  expect_identical(tiled$default_value, list("256", "256"))
})

test_that("native_usage drops the catalog and help plumbing arguments", {
  tree <- native_tree()

  expect_length(.native_usage(tree[["_root"]], "_root")$input_arguments, 0L)

  validate <- .native_usage(tree[["validate-cog"]], "validate-cog")
  expect_identical(
    vapply(validate$input_arguments, `[[`, "", "name"),
    c("input", "strict", "profile", "full_check", "json")
  )

  delete <- .native_usage(tree[["vsi delete"]], "vsi delete")
  expect_identical(
    vapply(delete$input_arguments, `[[`, "", "name"),
    c("path", "recursive", "quiet", "json", "stats")
  )

  create <- .native_usage(tree[["vsi sozip create"]], "vsi sozip create")
  expect_identical(
    vapply(create$input_arguments, `[[`, "", "name"),
    c("input", "recursive", "junk_paths", "enable_sozip", "quiet")
  )

  warp <- .native_usage(tree[["warp"]], "warp")
  expect_identical(
    vapply(warp$input_arguments, `[[`, "", "name"),
    c("paths", "tr", "tap", "resampling", "overview", "ot", "cutline", "format")
  )
})

test_that("native_usage keeps positionals and options in document order", {
  warp <- .native_usage(native_tree()[["warp"]], "warp")

  expect_identical(warp$input_arguments[[1]]$name, "paths")
  expect_true(warp$input_arguments[[1]]$positional)
  expect_identical(warp$input_arguments[[1]]$position, 0L)
  expect_true(all(vapply(
    warp$input_arguments[-1],
    function(a) is.null(a$position),
    logical(1)
  )))
  expect_length(warp$input_arguments, 8L)
})

test_that("native_usage describes groups with empty argument buckets", {
  tree <- native_tree()
  vsi <- .native_usage(tree[["vsi"]], "vsi")

  expect_identical(vsi$name, "vsi")
  expect_identical(vsi$full_path, "terrio vsi")
  expect_length(vsi$input_arguments, 0L)
  expect_length(vsi$input_output_arguments, 0L)
  expect_length(vsi$output_arguments, 0L)
  expect_identical(
    vapply(vsi$subalgorithms, `[[`, "", "name"),
    c("delete", "sozip")
  )
  expect_true(is.na(vsi$family))
  expect_identical(
    vsi$semantics,
    list(
      idempotent = NA,
      mutates_in_place = FALSE,
      read_only = FALSE,
      pipeline_streamable = FALSE
    )
  )

  sozip <- .native_usage(tree[["vsi sozip"]], "vsi sozip")
  expect_identical(sozip$full_path, "terrio vsi sozip")
  expect_identical(vapply(sozip$subalgorithms, `[[`, "", "name"), "create")
  expect_length(sozip$input_arguments, 0L)
})

test_that("native_spec selects leaves and keeps their ancestor groups", {
  spec <- .native_spec(
    native_fixture(),
    c("warp", "vsi delete", "vsi sozip create", "validate-cog")
  )

  expect_identical(
    names(spec$commands),
    c("validate-cog", "vsi", "vsi delete", "vsi sozip", "vsi sozip create", "warp")
  )
  expect_false("sort" %in% names(spec$commands))

  counts <- vapply(
    spec$commands,
    function(u) length(u$input_arguments),
    integer(1)
  )
  expect_identical(
    counts,
    c(
      "validate-cog" = 5L, "vsi" = 0L, "vsi delete" = 5L,
      "vsi sozip" = 0L, "vsi sozip create" = 5L, "warp" = 8L
    )
  )

  warp <- spec$commands[["warp"]]
  expect_identical(warp$name, "warp")
  expect_identical(warp$full_path, "terrio warp")
  expect_identical(warp$input_arguments[[1]]$name, "paths")

  create <- spec$commands[["vsi sozip create"]]
  expect_identical(create$name, "create")
  expect_identical(create$full_path, "terrio vsi sozip create")

  expect_error(
    .native_spec(native_fixture(), "sort"),
    "Unknown native argument type `unknown` for argument `method` in command `sort`.",
    fixed = TRUE
  )
  empty <- .native_spec(native_fixture(), character())$commands
  expect_length(empty, 0L)
  expect_identical(names(empty), character())
})

test_that("native_usage does not mutate its input node", {
  node <- native_tree()[["warp"]]

  first <- .native_usage(node, "warp")
  second <- .native_usage(node, "warp")

  expect_identical(first, second)
  expect_identical(node$arguments[[1]]$name, "paths")
})

test_that("native_arg resolves only explicitly registered unknown types", {
  method <- list(
    name = "method", long = "method", type = "unknown",
    choices = list("hilbert", "strtree")
  )

  resolved <- .native_arg(method, NULL, "sort", c("sort.method" = "string"))
  expect_identical(resolved$type, "string")
  expect_identical(resolved$geo_type, "string")
  expect_identical(resolved$choices, list("hilbert", "strtree"))

  # A registry is an exact `command.arg` exception, never a blanket switch.
  expect_error(
    .native_arg(method, NULL, "overlay", c("sort.method" = "string")),
    "Unknown native argument type `unknown` for argument `method` in command `overlay`.",
    fixed = TRUE
  )
  expect_error(
    .native_arg(method, NULL, "sort", c("sort.other" = "string")),
    "Unknown native argument type `unknown` for argument `method` in command `sort`.",
    fixed = TRUE
  )
  # Without a command the pair cannot be named, so it cannot be resolved.
  expect_error(
    .native_arg(method, NULL, NULL, c("sort.method" = "string")),
    "Unknown native argument type `unknown` for argument `method`.",
    fixed = TRUE
  )
})

test_that("native_usage and native_spec apply registered unknown types", {
  usage <- .native_usage(
    native_tree()[["sort"]], "sort", c("sort.method" = "string")
  )
  method <- Filter(function(a) a$name == "method", usage$input_arguments)[[1]]
  expect_identical(method$type, "string")
  expect_identical(method$choices, list("hilbert", "strtree"))
  expect_identical(method$default_value, "hilbert")
  expect_identical(method$nargs, 1L)

  spec <- .native_spec(
    native_fixture(), "sort", c("sort.method" = "string")
  )
  expect_identical(names(spec$commands), "sort")
  expect_identical(
    spec$commands[["sort"]]$input_arguments[[1]]$type,
    "string"
  )

  # An unlisted `unknown` still fails with command and argument named (D-40).
  expect_error(
    .native_spec(native_fixture(), "sort"),
    "Unknown native argument type `unknown` for argument `method` in command `sort`.",
    fixed = TRUE
  )
})

test_that("native_spec rejects fallback keys that are not unknown arguments", {
  # Known non-unknown argument: a stale exception.
  expect_error(
    .native_spec(
      native_fixture(), "warp", c("validate-cog.profile" = "string")
    ),
    paste0(
      "Native type fallback keys do not name unknown-typed arguments in the ",
      "usage document:\n  - validate-cog.profile"
    ),
    fixed = TRUE
  )

  # Absent argument: also stale, and the key is named.
  expect_error(
    .native_spec(native_fixture(), "warp", c("nope.missing" = "string")),
    "  - nope.missing",
    fixed = TRUE
  )

  # Validation covers the whole document, so an unknown outside `keep` is a
  # valid (not stale) registry key.
  spec <- .native_spec(
    native_fixture(), "warp", c("sort.method" = "string")
  )
  expect_identical(names(spec$commands), "warp")
})

test_that("native_arg marks unit and unbounded append options repeatable", {
  sort <- native_tree()[["sort"]]
  layer <- .native_arg(native_find_arg(sort, "layers"), NULL, "sort")
  expect_true(layer$repeatable)
  expect_identical(layer$max_count, 2147483647L)
  expect_identical(layer$nargs, 1L)

  create <- native_tree()[["vsi sozip create"]]
  paths <- .native_arg(native_find_arg(create, "paths"), 0L, "vsi sozip create")
  expect_true(paths$repeatable)
  expect_identical(paths$max_count, 2147483647L)
  expect_identical(paths$nargs, 1L)
})

test_that("native_arg keeps fixed multi-value append options non-repeatable", {
  warp <- native_tree()[["warp"]]
  tr <- .native_arg(native_find_arg(warp, "tr"), NULL, "warp")
  expect_false(tr$repeatable)
  expect_identical(tr$nargs, 2L)
  expect_identical(tr$max_count, 1L)

  te <- .native_arg(
    list(
      name = "te", long = "te", type = "number", action = "append",
      num_args = list(min = 4, max = 4)
    ),
    NULL, "cmd"
  )
  expect_false(te$repeatable)
  expect_identical(te$nargs, 4L)
  expect_identical(te$max_count, 1L)
})

test_that("native_arg leaves non-append options non-repeatable", {
  warp <- native_tree()[["warp"]]
  tap <- .native_arg(native_find_arg(warp, "tap"), NULL, "warp")
  expect_false(tap$repeatable)
  expect_identical(tap$max_count, 1L)

  delete <- native_tree()[["vsi delete"]]
  path <- .native_arg(native_find_arg(delete, "path"), 0L, "vsi delete")
  expect_false(path$repeatable)
  expect_identical(path$max_count, 1L)
})
