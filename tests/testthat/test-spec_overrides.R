warp_usage <- function() {
  .parse_terrio_help(fixture_help("warp"), "warp")
}

warp_override <- function() {
  list(
    family = "raster",
    semantics = list(idempotent = TRUE, mutates_in_place = FALSE,
                     read_only = FALSE, pipeline_streamable = TRUE),
    positionals = list(
      list(name = "input", geo_type = "raster_dataset", access_mode = "read_only",
           required = TRUE, repeatable = TRUE, min_count = 1L, max_count = 2147483647L),
      list(name = "output", geo_type = "raster_dataset", access_mode = "create_or_overwrite",
           required = TRUE)
    ),
    args = list(cutline = list(geo_type = "vector_dataset", access_mode = "read_only"))
  )
}

arg_named <- function(args, name) {
  hit <- Filter(function(a) identical(a$name, name), args)
  testthat::expect_length(hit, 1L)
  hit[[1]]
}

test_that("warp: positionals replaced into input (repeatable) and output", {
  u <- .apply_overrides(warp_usage(), warp_override())
  inp <- arg_named(u$input_arguments, "input")
  expect_equal(inp$position, 0L)
  expect_true(inp$repeatable)
  expect_equal(inp$min_count, 1L)
  expect_equal(inp$access_mode, "read_only")
  expect_equal(inp$type, "dataset")
  expect_equal(inp$geo_type, "raster_dataset")
  # Description kept from the parsed positional at the same index.
  expect_match(inp$description, "^The input rasters, then the output path")
  out <- arg_named(u$output_arguments, "output")
  expect_equal(out$position, 1L)
  expect_equal(out$access_mode, "create_or_overwrite")
  expect_equal(out$type, "dataset")
  expect_false(any(vapply(u$input_arguments, function(a) identical(a$name, "paths"), logical(1))))
  expect_equal(u$family, "raster")
  expect_false(u$semantics$mutates_in_place)
  expect_true(u$semantics$pipeline_streamable)
})

test_that("warp: validate accepts the merged usage", {
  u <- .apply_overrides(warp_usage(), warp_override())
  expect_no_error(.validate_usage(u))
})

test_that("rename-layer: input patched to conditional_update lands in input_output_arguments", {
  u <- .parse_terrio_help(fixture_help("rename-layer"), "rename-layer")
  ov <- list(
    family = "vector",
    semantics = list(idempotent = FALSE, mutates_in_place = TRUE,
                     read_only = FALSE, pipeline_streamable = FALSE),
    args = list(
      input = list(geo_type = "vector_dataset", access_mode = "conditional_update",
                   create_when_arg_present = "output"),
      output = list(geo_type = "vector_dataset", access_mode = "create_or_overwrite")
    )
  )
  m <- .apply_overrides(u, ov)
  inp <- arg_named(m$input_output_arguments, "input")
  expect_equal(inp$access_mode, "conditional_update")
  expect_equal(inp$create_when_arg_present, "output")
  expect_equal(inp$type, "dataset")
  expect_length(Filter(function(a) identical(a$name, "input"), m$input_arguments), 0L)
  expect_no_error(.validate_usage(m))
})

test_that("type stays the parsed base type for non-dataset geo_types", {
  u <- .apply_overrides(warp_usage(), warp_override())
  # The parser gives `tr` the base type "string" (no numeric default); the
  # merge leaves a non-dataset arg's parsed type alone.
  tr <- arg_named(u$input_arguments, "tr")
  expect_equal(tr$type, "string")
  expect_equal(tr$geo_type, "string")
  cut <- arg_named(u$input_arguments, "cutline")
  expect_equal(cut$type, "dataset")
  expect_equal(cut$geo_type, "vector_dataset")
  expect_equal(cut$access_mode, "read_only")
})

test_that("unnamed positionals keep parser read_only and unnamed options keep none", {
  u <- .apply_overrides(warp_usage(), list(family = "raster",
    semantics = list(idempotent = TRUE, mutates_in_place = FALSE,
                     read_only = FALSE, pipeline_streamable = TRUE)))
  # No positionals override: the parsed `paths` stays read_only.
  paths <- arg_named(u$input_arguments, "paths")
  expect_equal(paths$access_mode, "read_only")
  expect_equal(arg_named(u$input_arguments, "tr")$access_mode, "none")
})

test_that("unknown arg name in args errors", {
  ov <- warp_override()
  ov$args <- list(no_such_arg = list(access_mode = "read_only"))
  expect_error(.apply_overrides(warp_usage(), ov), "no_such_arg")
})

test_that("group parents are returned unchanged with family NULL", {
  grp <- list(name = "vsi", full_path = "terrio vsi", description = "Group",
              family = NA_character_, input_arguments = list(),
              output_arguments = list(), input_output_arguments = list(),
              subalgorithms = list(list(name = "delete", description = "x")),
              semantics = NULL)
  g <- .apply_overrides(grp, NULL)
  expect_null(g$family)
  expect_length(g$input_arguments, 0L)
  expect_no_error(.validate_usage(g))
})

test_that("validation catches a bad access_mode enum", {
  u <- .apply_overrides(warp_usage(), warp_override())
  u$input_arguments[[1]]$access_mode <- "overwrite_maybe"
  expect_error(.validate_usage(u), "access_mode")
})

test_that("validation catches a dangling create_when_arg_present", {
  u <- .parse_terrio_help(fixture_help("rename-layer"), "rename-layer")
  ov <- list(
    family = "vector",
    semantics = list(idempotent = FALSE, mutates_in_place = TRUE,
                     read_only = FALSE, pipeline_streamable = FALSE),
    args = list(input = list(access_mode = "conditional_update",
                             create_when_arg_present = "nope"))
  )
  m <- .apply_overrides(u, ov)
  expect_error(.validate_usage(m), "nope")
})

test_that("validation: conditional_update without create_when_arg_present errors", {
  u <- .parse_terrio_help(fixture_help("rename-layer"), "rename-layer")
  ov <- list(
    family = "vector",
    semantics = list(idempotent = FALSE, mutates_in_place = TRUE,
                     read_only = FALSE, pipeline_streamable = FALSE),
    args = list(input = list(access_mode = "conditional_update"))
  )
  expect_error(.validate_usage(.apply_overrides(u, ov)), "create_when_arg_present")
})

test_that("validation: read_only usage with an output arg errors", {
  u <- .apply_overrides(warp_usage(), warp_override())
  u$semantics$read_only <- TRUE
  expect_error(.validate_usage(u), "read_only")
})

test_that("validation: a gap in positional positions errors", {
  u <- .apply_overrides(warp_usage(), warp_override())
  u$output_arguments[[1]]$position <- 2L
  expect_error(.validate_usage(u), "position")
})

test_that("mutates: strong basis with mutates_in_place FALSE errors", {
  u <- .parse_terrio_help(fixture_help("update-raster"), "update-raster")
  ov <- list(
    family = "raster",
    semantics = list(idempotent = TRUE, mutates_in_place = FALSE,
                     read_only = FALSE, pipeline_streamable = FALSE),
    args = list(output = list(access_mode = "update_in_place", geo_type = "raster_dataset"))
  )
  expect_error(.validate_usage(.apply_overrides(u, ov)), "mutates_in_place")
})

test_that("mutates: TRUE with no basis at all errors", {
  u <- .apply_overrides(warp_usage(), warp_override())
  u$semantics$mutates_in_place <- TRUE
  expect_error(.validate_usage(u), "mutates_in_place")
})

test_that("mutates: convert (weak basis only, FALSE) passes with no warning", {
  u <- .parse_terrio_help(fixture_help("convert"), "convert")
  ov <- list(
    family = "manage",
    semantics = list(idempotent = FALSE, mutates_in_place = FALSE,
                     read_only = FALSE, pipeline_streamable = TRUE),
    args = list(
      input = list(access_mode = "read_only", geo_type = "any_dataset"),
      output = list(access_mode = "create_or_overwrite", geo_type = "any_dataset",
                    update_when_arg_present = list("append", "overwrite")),
      append = list(geo_type = "boolean"),
      overwrite = list(geo_type = "boolean")
    )
  )
  m <- .apply_overrides(u, ov)
  expect_no_warning(.validate_usage(m))
  expect_length(m$output_arguments, 1L)
})

test_that("update_when_arg_present naming a nonexistent arg errors", {
  u <- .apply_overrides(warp_usage(), warp_override())
  u$output_arguments[[1]]$update_when_arg_present <- list("append")
  expect_error(.validate_usage(u), "append")
})

test_that("validation: a bad geo_type enum errors", {
  u <- .apply_overrides(warp_usage(), warp_override())
  u$input_arguments[[1]]$geo_type <- "rastr"
  expect_error(.validate_usage(u), "geo_type")
})

test_that(".check_override_keys reports missing and extra keys", {
  keys <- c("warp", "info", "vsi delete")
  ov <- list(warp = list(), extra_cmd = list(), `_comment` = "x")
  res <- .check_override_keys(keys, ov)
  expect_equal(res$missing, c("info", "vsi delete"))
  expect_equal(res$extra, "extra_cmd")
})

test_that(".check_override_keys is clean when keys match", {
  res <- .check_override_keys(c("warp"), list(warp = list()))
  expect_length(res$missing, 0L)
  expect_length(res$extra, 0L)
})
