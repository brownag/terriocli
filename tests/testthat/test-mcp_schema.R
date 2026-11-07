# Write fixture_spec() to a temp file and point terriocli.spec_path at it.
# withr's env argument is the caller's frame, so the option lasts for that test.
.local_fixture_spec <- function(env = parent.frame(), spec = fixture_spec()) {
  path <- withr::local_tempfile(fileext = ".json", .local_envir = env)
  jsonlite::write_json(spec, path, auto_unbox = TRUE, null = "null")
  withr::local_options(terriocli.spec_path = path, .local_envir = env)
  path
}

test_that("rename-layer is destructive and not idempotent in MCP annotations", {
  .local_fixture_spec()
  tool <- terrio_tool_schema("rename-layer")
  expect_equal(tool$name, "terrio_rename_layer")
  expect_true(tool$annotations$destructiveHint)
  expect_false(tool$annotations$idempotentHint)
  expect_false(tool$annotations$readOnlyHint)
  expect_true(tool$annotations$openWorldHint)
})

test_that("info is read-only in MCP annotations", {
  .local_fixture_spec()
  tool <- terrio_tool_schema("info")
  expect_true(tool$annotations$readOnlyHint)
  expect_false(tool$annotations$destructiveHint)
})

test_that("warp tr is an array of two numbers", {
  .local_fixture_spec()
  props <- terrio_tool_schema("warp")$inputSchema$properties
  expect_equal(props$tr$type, "array")
  expect_equal(props$tr$items$type, "number")
  expect_equal(props$tr$minItems, 2)
  expect_equal(props$tr$maxItems, 2)
  expect_equal(props$tr[["x-geo-type"]], "real")
})

test_that("choices become enum, and defaults, required and x-* fields are emitted", {
  .local_fixture_spec()
  schema <- terrio_tool_schema("warp")$inputSchema
  expect_true("input" %in% unlist(schema$required))
  expect_equal(schema$properties$input[["x-access-mode"]], "read_only")
  expect_null(schema$properties$cutline$default)
  upd <- terrio_tool_schema("update-raster")$inputSchema
  expect_equal(upd$properties$resampling$default, "nearest")
  arg <- .fx_arg("set_op", type = "string", choices = c("intersection", "union"))
  prop <- .schema_prop(arg)
  expect_equal(unlist(prop$enum), c("intersection", "union"))
  expect_equal(as.character(jsonlite::toJSON(prop$enum, auto_unbox = TRUE)),
               '["intersection","union"]')
})

test_that("integer and boolean args map to JSON types; booleans get no default", {
  flag <- .fx_arg("tap", type = "boolean", nargs = 0L, default_value = "false")
  expect_equal(.schema_prop(flag)$type, "boolean")
  expect_null(.schema_prop(flag)$default)
  num <- .fx_arg("n", type = "integer", default_value = "4")
  expect_equal(.schema_prop(num)$type, "integer")
  expect_identical(.schema_prop(num)$default, 4L)
  kept <- .fx_arg("txt", type = "integer", default_value = "auto")
  expect_equal(.schema_prop(kept)$default, "auto")
  pair <- .fx_arg("tile", type = "integer", nargs = 2L, default_value = c("256", "256"))
  expect_equal(.schema_prop(pair)$default, c("256", "256"))
})

test_that("vsi delete maps to a terrio_ name with underscores", {
  .local_fixture_spec()
  expect_equal(terrio_tool_schema("vsi delete")$name, "terrio_vsi_delete")
})

test_that("the pipeline command's MCP name is terrio_pipeline_cmd", {
  spec <- fixture_spec()
  spec$commands$pipeline <- spec$commands$warp
  .local_fixture_spec(spec = spec)
  expect_equal(terrio_tool_schema("pipeline")$name, "terrio_pipeline_cmd")
  expect_equal(terrio_tool_schema("pipeline", provider = "openai")$name,
               "terrio_pipeline_cmd")
})

test_that("OpenAI form folds annotations into the description", {
  .local_fixture_spec()
  tool <- terrio_tool_schema("rename-layer", provider = "openai")
  expect_equal(tool$type, "function")
  expect_equal(tool$name, "terrio_rename_layer")
  expect_match(tool$description, "Mutates datasets in place.", fixed = TRUE)
  expect_match(tool$description, "Not idempotent.", fixed = TRUE)
  expect_named(tool, c("type", "name", "description", "parameters"))
  info <- terrio_tool_schema("info", provider = "openai")
  expect_false(grepl("Mutates datasets", info$description, fixed = TRUE))
})

test_that("unknown and group commands error clearly", {
  .local_fixture_spec()
  expect_error(terrio_tool_schema("nope"), "Unknown terrio command")
  spec <- fixture_spec()
  spec$commands[["filter"]] <- list(name = "filter", full_path = "terrio filter",
                                    description = "", family = NULL,
                                    subalgorithms = list(list(name = "smrf", description = "")),
                                    input_arguments = list(), output_arguments = list(),
                                    input_output_arguments = list(), semantics = NULL)
  .local_fixture_spec(spec = spec)
  expect_error(terrio_tool_schema("filter"), "is a command group, not a tool")
})

test_that("terrio_tool_schemas() skips groups and honours commands", {
  spec <- fixture_spec()
  spec$commands[["filter"]] <- list(name = "filter", full_path = "terrio filter",
                                    description = "", family = NULL,
                                    subalgorithms = list(list(name = "smrf", description = "")),
                                    input_arguments = list(), output_arguments = list(),
                                    input_output_arguments = list(), semantics = NULL)
  .local_fixture_spec(spec = spec)
  all <- terrio_tool_schemas("mcp")
  expect_equal(length(all), 7L)
  expect_false("terrio_filter" %in% vapply(all, function(t) t$name, character(1)))
  some <- terrio_tool_schemas("mcp", commands = c("info", "warp"))
  expect_equal(vapply(some, function(t) t$name, character(1)), c("terrio_info", "terrio_warp"))
  expect_error(terrio_tool_schemas("mcp", commands = "nope"), "Unknown terrio command")
})

test_that("a zero-argument command renders properties as an object", {
  spec <- fixture_spec()
  spec$commands[["ping"]] <- spec$commands[["info"]]
  spec$commands[["ping"]]$name <- "ping"
  spec$commands[["ping"]]$input_arguments <- list()
  spec$commands[["ping"]]$output_arguments <- list()
  spec$commands[["ping"]]$input_output_arguments <- list()
  .local_fixture_spec(spec = spec)
  json <- jsonlite::toJSON(terrio_tool_schema("ping"), auto_unbox = TRUE)
  expect_match(as.character(json), '"properties":{}', fixed = TRUE)
})

test_that("every schema round-trips through toJSON(auto_unbox = TRUE)", {
  .local_fixture_spec()
  for (provider in c("mcp", "openai")) {
    schemas <- terrio_tool_schemas(provider)
    json <- jsonlite::toJSON(schemas, auto_unbox = TRUE)
    back <- jsonlite::fromJSON(as.character(json), simplifyVector = FALSE)
    expect_equal(length(back), 7L)
  }
})

test_that("write_tool_schemas() writes a file that reads back", {
  .local_fixture_spec()
  path <- withr::local_tempfile(fileext = ".json")
  out <- write_tool_schemas(path, provider = "mcp")
  expect_equal(out, path)
  back <- jsonlite::read_json(path, simplifyVector = FALSE)
  expect_equal(length(back), 7L)
  expect_equal(back[[1]]$name, "terrio_warp")
})
