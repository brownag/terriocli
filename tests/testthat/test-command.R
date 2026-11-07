test_that("positionals are sorted by position across all buckets", {
  u <- list(
    input_arguments = list(
      list(name = "factors", positional = TRUE, position = 2, type = "integer"),
      list(name = "src", positional = TRUE, position = 0, type = "dataset")
    ),
    output_arguments = list(list(name = "dst", positional = TRUE, position = 1, type = "dataset")),
    input_output_arguments = list(list(name = "flag", positional = FALSE, position = NULL))
  )
  nms <- vapply(.cmd_positionals(u), function(a) a$name, character(1))
  expect_equal(nms, c("src", "dst", "factors"))
})

test_that("primary input returns the in-place arg for an in-place-only command", {
  u <- list(
    input_arguments = list(),
    output_arguments = list(),
    input_output_arguments = list(list(name = "input", positional = TRUE, position = 0,
                                       type = "dataset"))
  )
  expect_equal(.cmd_primary_input(u)$name, "input")
  expect_equal(.cmd_primary_output(u)$name, "input")
})

test_that("primary input is NULL when there is no dataset positional", {
  u <- list(
    input_arguments = list(list(name = "factors", positional = TRUE, position = 0,
                                type = "integer")),
    output_arguments = list(),
    input_output_arguments = list()
  )
  expect_null(.cmd_primary_input(u))
  expect_null(.cmd_primary_output(u))
})

test_that("primary output picks the lowest-position output, not an earlier in-place arg", {
  # Same shape as edit / clean-collar: in-place input at 0, output at 1 (D-52).
  u <- list(
    input_arguments = list(),
    output_arguments = list(list(name = "output", positional = TRUE, position = 1,
                                 type = "dataset")),
    input_output_arguments = list(list(name = "input", positional = TRUE, position = 0,
                                       type = "dataset"))
  )
  expect_equal(.cmd_primary_output(u)$name, "output")
  expect_equal(.cmd_primary_input(u)$name, "input")
})

test_that("primary output falls back to the in-place target when no output exists", {
  u <- list(
    input_arguments = list(),
    output_arguments = list(),
    input_output_arguments = list(list(name = "output", positional = TRUE, position = 1,
                                       type = "dataset"),
                                  list(name = "input", positional = TRUE, position = 0,
                                       type = "dataset"))
  )
  expect_equal(.cmd_primary_output(u)$name, "input")
  expect_equal(.cmd_primary_input(u)$name, "input")
})

test_that("options and flatten split the buckets", {
  u <- list(
    input_arguments = list(list(name = "src", positional = TRUE, position = 0,
                                 type = "dataset"),
                           list(name = "crs", positional = FALSE, type = "string")),
    output_arguments = list(),
    input_output_arguments = list()
  )
  expect_equal(vapply(.cmd_all_args(u), function(a) a$name, character(1)), c("src", "crs"))
  expect_equal(vapply(.cmd_options(u), function(a) a$name, character(1)), "crs")
})

test_that("group rule matches the MCP schema rule", {
  expect_true(.cmd_is_group(list(subalgorithms = list("x"), family = "filter")))
  expect_true(.cmd_is_group(list(subalgorithms = list(), family = NULL)))
  expect_false(.cmd_is_group(list(subalgorithms = list(), family = "raster")))
})

test_that("wrapper and MCP names; pipeline command maps to its reserved names", {
  expect_equal(.cmd_fn_name("warp"), "terrio_warp")
  expect_equal(.cmd_fn_name("vsi delete"), "terrio_vsi_delete")
  expect_equal(.cmd_fn_name("pipeline"), "terrio_pipeline")
  expect_equal(.cmd_mcp_name("pipeline"), "terrio_pipeline_cmd")
  expect_equal(.cmd_mcp_name("vsi delete"), "terrio_vsi_delete")
})

test_that("reserved wrapper names are a character vector with no duplicates", {
  r <- .reserved_wrapper_names()
  expect_type(r, "character")
  expect_false(anyDuplicated(r) > 0L)
  expect_true("terrio_pipeline" %in% r)
})
