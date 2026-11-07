# Contract tests over the shipped artifacts: inst/specs/terrio_usage.json,
# the committed R/terrio_*.R wrappers, and the MCP tool names. No binary, no
# network. Nothing under build/ is sourced.

# The spec is installed, so system.file() finds it under load_all() and R CMD check.
.contract_spec_path <- function() {
  system.file("specs", "terrio_usage.json", package = "terriocli")
}

# The committed wrapper sources exist only in the source tree. R CMD check runs
# the tests from an installed copy, where they are absent, so those tests skip.
.contract_r_dir <- function() {
  testthat::test_path("..", "..", "R")
}

.skip_without_r_sources <- function() {
  testthat::skip_if_not(dir.exists(.contract_r_dir()), "R sources not available (installed check)")
}

.contract_spec <- function() {
  jsonlite::read_json(.contract_spec_path(), simplifyVector = FALSE)
}

# Same group rule as .generate_wrappers(): groups are not tools or wrappers.
.contract_is_group <- function(u) {
  is.null(u$family) && length(u$subalgorithms) > 0L
}

# Non-group spec keys, excluding the generator's reserved help/mcp keys.
.contract_keys <- function(spec) {
  keys <- names(spec$commands)
  keep <- !vapply(spec$commands, .contract_is_group, logical(1)) &
    !keys %in% c("help", "mcp")
  keys[unname(keep)]
}

# Top-level `name <- function(...)` assignments in a file, parsed, not sourced.
.contract_defined_functions <- function(path) {
  exprs <- parse(file = path, keep.source = FALSE)
  out <- character(0)
  for (e in exprs) {
    if (is.call(e) && identical(e[[1]], as.name("<-")) &&
        is.name(e[[2]]) && is.call(e[[3]]) &&
        identical(e[[3]][[1]], as.name("function"))) {
      out <- c(out, as.character(e[[2]]))
    }
  }
  out
}

# Option entries only (positionals are out of D-48 scope).
.contract_options <- function(spec) {
  args <- unlist(lapply(spec$commands, function(u) u$input_arguments), recursive = FALSE)
  Filter(function(a) isFALSE(a$positional), args)
}

test_that("repeatable options are unbounded and counts match D-48", {
  opts <- .contract_options(.contract_spec())

  repeatable <- Filter(function(a) isTRUE(a$repeatable), opts)
  fixed_multi <- Filter(function(a) is.numeric(a$nargs) && a$nargs > 1 && isFALSE(a$repeatable), opts)

  # Implication 1: repeatable options carry the unbounded max.
  bad_max <- Filter(function(a) !identical(as.integer(a$max_count), 2147483647L), repeatable)
  expect_length(bad_max, 0L)

  # Implication 2: fixed multi-value options are not repeatable.
  bad_fixed <- Filter(function(a) isTRUE(a$repeatable), fixed_multi)
  expect_length(bad_fixed, 0L)

  # Exact counts: a regenerated spec that changes them fails here.
  # terrio v0.7.0 adds `preview --bands` and `preview --layer`, both repeatable Vec options.
  expect_length(repeatable, 284L)
  expect_length(fixed_multi, 245L)
})

test_that("dem input is the only repeatable positional with nargs > 1 (D-62)", {
  spec <- .contract_spec()

  # The dem input slot: a repeatable positional holding the DEM, the color file and the output.
  dem_input <- Filter(function(a) identical(a$name, "input"), spec$commands$dem$input_arguments)
  expect_length(dem_input, 1L)
  dem_input <- dem_input[[1]]
  expect_true(isTRUE(dem_input$positional))
  expect_true(isTRUE(dem_input$repeatable))
  expect_identical(as.integer(dem_input$nargs), 2L)
  expect_identical(as.integer(dem_input$max_count), 2L)
  expect_identical(as.integer(dem_input$min_count), 1L)

  # No other repeatable positional may take more than one value per occurrence.
  positional_repeatable <- Filter(
    function(a) isTRUE(a$positional) && isTRUE(a$repeatable),
    unlist(lapply(spec$commands, function(u) u$input_arguments), recursive = FALSE)
  )
  multi <- Filter(function(a) as.integer(a$nargs) > 1L, positional_repeatable)
  expect_length(multi, 1L)
  expect_identical(multi[[1]]$name, "input")
})

test_that("regenerating the shipped spec reproduces the committed wrappers byte-for-byte", {
  .skip_without_r_sources()
  out <- withr::local_tempdir()
  paths <- .generate_wrappers(.contract_spec_path(), out)

  committed <- list.files(.contract_r_dir(), pattern = "^terrio_.*\\.R$", full.names = TRUE)
  committed <- committed[vapply(committed, .gen_is_generated, logical(1))]

  expect_setequal(basename(paths), basename(committed))
  for (p in paths) {
    ref <- file.path(.contract_r_dir(), basename(p))
    expect_identical(readBin(p, "raw", file.size(p)), readBin(ref, "raw", file.size(ref)),
                     info = basename(p))
  }
})

test_that("MCP tool names match the wrapper function names", {
  .skip_without_r_sources()
  withr::local_options(terriocli.spec_path = .contract_spec_path())
  spec <- .contract_spec()
  keys <- .contract_keys(spec)

  schemas <- terrio_tool_schemas(provider = "mcp", commands = keys)
  mcp_names <- vapply(schemas, function(s) s$name, character(1))
  expect_identical(mcp_names, vapply(keys, .cmd_mcp_name, character(1), USE.NAMES = FALSE))

  # Expected wrapper name: base name, plus `_cmd` when it is reserved.
  expected <- vapply(keys, function(k) {
    fn <- .cmd_fn_name(k)
    if (fn %in% .reserved_wrapper_names()) paste0(fn, "_cmd") else fn
  }, character(1), USE.NAMES = FALSE)
  expect_identical(mcp_names, expected)

  # The names must be the functions the committed wrapper files define.
  defined <- unlist(lapply(
    list.files(.contract_r_dir(), pattern = "^terrio_.*\\.R$", full.names = TRUE),
    function(p) {
      if (!.gen_is_generated(p)) return(character(0))
      .contract_defined_functions(p)
    }
  ))
  expect_setequal(expected, defined)
})

test_that("the _cmd rename set is exactly the pipeline command", {
  spec <- .contract_spec()
  keys <- .contract_keys(spec)
  base <- vapply(keys, .cmd_fn_name, character(1), USE.NAMES = FALSE)
  renamed <- base[base %in% .reserved_wrapper_names()]
  expect_identical(renamed, "terrio_pipeline")
  expect_identical(.cmd_mcp_name("pipeline"), "terrio_pipeline_cmd")
})
