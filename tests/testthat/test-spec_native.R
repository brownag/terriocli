# Unit tests for the native `--json-usage` mapper. The fixture is a small
# hand-written document, independent of the pinned binary dump.

native_fixture <- function() {
  jsonlite::fromJSON(
    testthat::test_path("fixtures/json-usage/minimal.json"),
    simplifyVector = FALSE
  )
}

# First argument in any of a node's three buckets with the given flag.
native_find_arg <- function(node, flag) {
  args <- c(
    node$input_arguments,
    node$input_output_arguments,
    node$output_arguments
  )
  hit <- Filter(function(a) identical(a$flag, flag), args)
  hit[[1]]
}

test_that("native_tree keys follow document order and include the root", {
  tree <- .native_tree(native_fixture())

  expect_identical(
    names(tree),
    c("_root", "warp", "edit", "vsi", "vsi delete", "vsi sozip")
  )
  expect_identical(tree[["_root"]]$name, "terrio")
  expect_identical(tree[["warp"]]$name, "warp")
  expect_identical(tree[["vsi delete"]]$name, "delete")
})

test_that("native_tree stops on a duplicate command key", {
  leaf <- function(path, name) {
    list(
      name = name,
      full_path = as.list(path),
      description = name,
      sub_algorithms = list(),
      input_arguments = list(),
      input_output_arguments = list(),
      output_arguments = list()
    )
  }
  doc <- leaf(c("terrio"), "terrio")
  doc$sub_algorithms <- list(
    leaf(c("terrio", "dup"), "dup"),
    leaf(c("terrio", "dup"), "dup")
  )

  expect_error(
    .native_tree(doc),
    "Duplicate command key `dup`",
    fixed = TRUE
  )
})

test_that("native_key_set keeps document order and group parents", {
  keys <- names(.native_tree(native_fixture()))

  expect_identical(.native_key_set(keys, "vsi delete"), c("vsi", "vsi delete"))
  expect_identical(.native_key_set(keys, "warp"), "warp")
  expect_identical(
    .native_key_set(keys, c("warp", "vsi delete", "edit")),
    c("warp", "edit", "vsi", "vsi delete")
  )
  expect_identical(.native_key_set(keys, character()), character())
  expect_false("_root" %in% .native_key_set(keys, keys))
})

test_that("native_arg derives names from flags and metavars", {
  t_srs <- .native_arg(
    list(name = "t-srs", flag = "--t-srs", positional = FALSE, type = "string"),
    NULL
  )
  expect_identical(t_srs$name, "t_srs")

  paths <- .native_arg(
    list(name = "paths", positional = TRUE, type = "path", metavar = "INPUT PATHS"),
    0L
  )
  expect_identical(paths$name, "input_paths")

  fallback <- .native_arg(
    list(name = "some-arg", positional = TRUE, type = "string"),
    0L
  )
  expect_identical(fallback$name, "some_arg")

  short <- .native_arg(
    list(name = "recursive", flag = "-r", positional = FALSE, type = "boolean"),
    NULL
  )
  expect_identical(short$name, "r")
  expect_identical(short$aliases, list("-r"))
})

test_that("native_arg maps the native type vocabulary", {
  mapped <- function(type) {
    .native_arg(
      list(name = "x", flag = "--x", positional = FALSE, type = type),
      NULL
    )$type
  }

  expect_identical(mapped("number"), "real")
  expect_identical(mapped("integer"), "integer")
  expect_identical(mapped("boolean"), "boolean")
  expect_identical(mapped("string"), "string")
  expect_identical(mapped("path"), "string")

  expect_error(
    .native_arg(
      list(name = "x", flag = "--x", positional = FALSE, type = "float"),
      NULL
    ),
    "Unknown native argument type `float`",
    fixed = TRUE
  )
})

test_that("native_arg maps value counts to spec occurrence bounds", {
  warp <- .native_tree(native_fixture())[["warp"]]

  t_srs <- .native_arg(native_find_arg(warp, "--t-srs"), NULL)
  expect_identical(t_srs$nargs, 1L)
  expect_identical(t_srs$min_count, 0L)
  expect_identical(t_srs$max_count, 1L)

  tr <- .native_arg(native_find_arg(warp, "--tr"), NULL)
  expect_identical(tr$nargs, 2L)
  expect_identical(tr$min_count, 0L)
  expect_identical(tr$max_count, 1L)

  layer <- .native_arg(native_find_arg(warp, "--layer"), NULL)
  expect_identical(layer$nargs, 1L)
  expect_identical(layer$min_count, 0L)
  expect_identical(layer$max_count, 1L)

  tap <- .native_arg(native_find_arg(warp, "--tap"), NULL)
  expect_identical(tap$nargs, 0L)
  expect_identical(tap$min_count, 0L)
  expect_identical(tap$max_count, 1L)
  expect_null(tap$metavar)

  # Variadic positional (`num_args` 2..): the unbounded maximum has no fixed
  # arity, so nargs keeps the help convention of one value per occurrence.
  paths <- .native_arg(
    list(
      name = "paths", positional = TRUE, type = "path", metavar = "PATHS",
      min_count = 2, max_count = NULL
    ),
    0L
  )
  expect_identical(paths$nargs, 1L)
  expect_identical(paths$min_count, 1L)
  expect_identical(paths$max_count, 1L)
  expect_false(paths$repeatable)

  # Bounded value range (`num_args` 0..4): the value count is the minimum.
  scale <- .native_arg(
    list(
      name = "scale", flag = "--scale", positional = FALSE, type = "number",
      metavar = "SCALE", min_count = 0, max_count = 4
    ),
    NULL
  )
  expect_identical(scale$nargs, 0L)
  expect_identical(scale$min_count, 0L)
  expect_identical(scale$max_count, 1L)

  # Required options are occurrence-required in the help parser too (1/1).
  required <- .native_arg(
    list(
      name = "array", flag = "--array", positional = FALSE, type = "string",
      required = TRUE, metavar = "ARRAY", min_count = 1, max_count = 1
    ),
    NULL
  )
  expect_identical(required$nargs, 1L)
  expect_identical(required$min_count, 1L)
  expect_identical(required$max_count, 1L)

  output <- .native_arg(warp$output_arguments[[1]], 1L)
  expect_identical(output$nargs, 1L)
  expect_identical(output$min_count, 1L)
  expect_identical(output$max_count, 1L)
})

test_that("native_arg preserves default and choices shapes", {
  warp <- .native_tree(native_fixture())[["warp"]]

  resampling <- .native_arg(native_find_arg(warp, "--resampling"), NULL)
  expect_identical(resampling$default_value, "near")
  expect_identical(resampling$choices, list("near", "bilinear"))
  expect_identical(resampling$type, "string")
  expect_identical(resampling$geo_type, "string")
  expect_identical(resampling$aliases, list("--resampling"))
  expect_identical(resampling$access_mode, "none")
  expect_false(resampling$positional)
  expect_null(resampling$position)
  expect_false(resampling$required)

  ot <- .native_arg(native_find_arg(warp, "--ot"), NULL)
  expect_identical(ot$default_value, "Byte")
  expect_identical(ot$choices, list())

  tile_size <- .native_arg(native_find_arg(warp, "--tile-size"), NULL)
  expect_identical(tile_size$default_value, list("256", "256"))
  expect_identical(tile_size$type, "integer")

  tap <- .native_arg(native_find_arg(warp, "--tap"), NULL)
  expect_null(tap$default_value)
  expect_identical(tap$choices, list())
})

test_that("native_arg maps positionals to read-only string args", {
  output <- .native_arg(
    .native_tree(native_fixture())[["warp"]]$output_arguments[[1]],
    1L
  )

  expect_identical(output$name, "output")
  expect_null(output$flag)
  expect_identical(output$aliases, list())
  expect_identical(output$type, "string")
  expect_identical(output$geo_type, "string")
  expect_identical(output$access_mode, "read_only")
  expect_true(output$required)
  expect_true(output$positional)
  expect_identical(output$position, 1L)
})

test_that("native_usage buckets args and counts positions globally", {
  tree <- .native_tree(native_fixture())

  edit <- .native_usage(tree[["edit"]], "edit")
  expect_identical(edit$name, "edit")
  expect_identical(edit$full_path, "terrio edit")
  expect_length(edit$input_arguments, 1L)
  expect_length(edit$input_output_arguments, 1L)
  expect_length(edit$output_arguments, 1L)
  expect_identical(edit$input_arguments[[1]]$position, 0L)
  expect_identical(edit$input_output_arguments[[1]]$position, 1L)
  expect_identical(edit$output_arguments[[1]]$position, 2L)

  warp <- .native_usage(tree[["warp"]], "warp")
  expect_length(warp$input_arguments, 8L)
  expect_length(warp$input_output_arguments, 0L)
  expect_length(warp$output_arguments, 1L)
  expect_identical(warp$input_arguments[[1]]$position, 0L)
  expect_true(all(vapply(
    warp$input_arguments[-1],
    function(a) is.null(a$position),
    logical(1)
  )))
})

test_that("native_usage describes groups with empty argument buckets", {
  vsi <- .native_usage(.native_tree(native_fixture())[["vsi"]], "vsi")

  expect_identical(vsi$name, "vsi")
  expect_identical(vsi$full_path, "terrio vsi")
  expect_length(vsi$input_arguments, 0L)
  expect_length(vsi$input_output_arguments, 0L)
  expect_length(vsi$output_arguments, 0L)
  expect_identical(
    vapply(vsi$subalgorithms, `[[`, "", "name"),
    c("delete", "sozip")
  )
  expect_identical(
    vsi$subalgorithms[[1]]$description,
    "Delete a file or directory"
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
})

test_that("native_usage does not mutate its input node", {
  node <- .native_tree(native_fixture())[["edit"]]

  first <- .native_usage(node, "edit")
  second <- .native_usage(node, "edit")

  expect_identical(first, second)
  expect_identical(node$input_arguments[[1]]$name, "input")
})

test_that("native_spec selects leaves and keeps their group parents", {
  spec <- .native_spec(
    native_fixture(),
    c("warp", "edit", "vsi delete")
  )

  expect_identical(
    names(spec$commands),
    c("warp", "edit", "vsi", "vsi delete")
  )
  expect_false("vsi sozip" %in% names(spec$commands))

  vsi <- spec$commands[["vsi"]]
  expect_length(vsi$input_arguments, 0L)
  expect_identical(
    vapply(vsi$subalgorithms, `[[`, "", "name"),
    c("delete", "sozip")
  )

  warp <- spec$commands[["warp"]]
  expect_identical(warp$name, "warp")
  expect_length(warp$input_arguments, 8L)
  expect_identical(warp$input_arguments[[1]]$name, "input_paths")
  expect_identical(spec$commands[["edit"]]$output_arguments[[1]]$position, 2L)
})
