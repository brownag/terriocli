# Write fixture_spec() to a temp file and point terriocli.spec_path at it.
# (Copied from test-job.R: helpers are not shared across test files.)
.local_fixture_spec <- function(env = parent.frame(), spec = fixture_spec()) {
  path <- withr::local_tempfile(fileext = ".json", .local_envir = env)
  jsonlite::write_json(spec, path, auto_unbox = TRUE, null = "null")
  withr::local_options(terriocli.spec_path = path, .local_envir = env)
  path
}

# Hand-made usage list: no spec file is read. Only the fields the builder uses.
.gdalg_usage <- function() {
  list(
    input_arguments = list(
      list(name = "mode", positional = TRUE, position = 0L, type = "string"),
      list(name = "input", positional = TRUE, position = 1L, type = "dataset"),
      list(name = "band", positional = FALSE, position = NULL, type = "integer")
    ),
    output_arguments = list(
      list(name = "output", positional = TRUE, position = 2L, type = "dataset")
    ),
    input_output_arguments = list()
  )
}

test_that("warp exports one reproject step with the expected command line", {
  .local_fixture_spec()
  job <- new_terrio_job("warp", list(input = "in.tif", t_srs = "EPSG:4326"))
  gdalg <- jsonlite::fromJSON(as_gdalg_json(job), simplifyVector = FALSE)
  expect_equal(gdalg$command_line,
               "gdal raster pipeline read in.tif ! reproject --dst-crs EPSG:4326")
})

test_that("a chain of warp then translate pipes the output into set-type", {
  .local_fixture_spec()
  p <- terrio_pipeline(
    new_terrio_job("warp", list(input = "in.tif", t_srs = "EPSG:4326")),
    new_terrio_job("translate", list(ot = "Float32"))
  )
  gdalg <- jsonlite::fromJSON(as_gdalg_json(p), simplifyVector = FALSE)
  expect_equal(gdalg$command_line,
               "gdal raster pipeline read in.tif ! reproject --dst-crs EPSG:4326 ! set-type --ot Float32")
})

test_that("an unmapped command errors with the class and the step named", {
  .local_fixture_spec()
  job <- new_terrio_job("info", list(input = "in.tif"))
  expect_error(as_gdalg_json(job), class = "terriocli_gdalg_error", regexp = "info")
})

test_that("an unmapped argument errors and is never dropped", {
  .local_fixture_spec()
  job <- new_terrio_job("warp", list(input = "in.tif", t_srs = "EPSG:4326", tr = c(10, 10)))
  expect_error(as_gdalg_json(job), class = "terriocli_gdalg_error", regexp = "'tr'")
})

test_that("a single job exports the same JSON as a one-step pipeline", {
  .local_fixture_spec()
  job <- new_terrio_job("warp", list(input = "in.tif", t_srs = "EPSG:4326"))
  expect_identical(as_gdalg_json(job), as_gdalg_json(terrio_pipeline(job)))
})

test_that("file = writes the JSON and returns it invisibly", {
  .local_fixture_spec()
  job <- new_terrio_job("warp", list(input = "in.tif", t_srs = "EPSG:4326"))
  path <- withr::local_tempfile(fileext = ".gdalg.json")
  expect_invisible(out <- as_gdalg_json(job, file = path))
  expect_equal(paste(readLines(path), collapse = "\n"), out)
  doc <- jsonlite::fromJSON(path)
  expect_equal(doc$type, "gdal_streamed_alg")
  expect_false(doc$relative_paths_relative_to_this_file)
})

test_that(".gdalg_pipeline_type() refuses mixed and empty pipelines", {
  expect_equal(.gdalg_pipeline_type(c("raster", "raster")), "raster")
  expect_error(.gdalg_pipeline_type(c("raster", "vector")), class = "terriocli_gdalg_error")
  expect_error(.gdalg_pipeline_type(character()), class = "terriocli_gdalg_error")
})

test_that("dem hillshade routes args to the hillshade step and maps flags", {
  entry <- .gdalg_step_map()$dem
  steps <- .gdalg_job_steps(
    "dem", .gdalg_usage(),
    list(mode = "hillshade", input = "in.tif", output = "out.tif",
         band = 1L, z_factor = 2L, az = "315", alt = "45", alg = "Horn"),
    entry
  )
  expect_length(steps, 1L)
  expect_equal(steps[[1]]$pipeline, "raster")
  expect_equal(steps[[1]]$tokens,
               c("hillshade", "-b", "1", "-z", "2", "--azimuth", "315",
                 "--altitude", "45", "--gradient-alg", "Horn"))
})

test_that("dem mode is matched case-insensitively and TRI maps to tri", {
  entry <- .gdalg_step_map()$dem
  steps <- .gdalg_job_steps("dem", .gdalg_usage(),
                            list(mode = "TRI", input = "in.tif", alg = "Riley"), entry)
  expect_equal(steps[[1]]$tokens, c("tri", "--algorithm", "Riley"))
})

test_that("dem aspect emits zero-for-flat only when TRUE", {
  entry <- .gdalg_step_map()$dem
  on <- .gdalg_job_steps("dem", .gdalg_usage(),
                         list(mode = "aspect", input = "in.tif", zero_for_flat = TRUE), entry)
  off <- .gdalg_job_steps("dem", .gdalg_usage(),
                          list(mode = "aspect", input = "in.tif", zero_for_flat = FALSE), entry)
  expect_equal(on[[1]]$tokens, c("aspect", "--zero-for-flat"))
  expect_equal(off[[1]]$tokens, "aspect")
})

test_that("dem refuses unmapped modes, unmapped args and a missing mode", {
  entry <- .gdalg_step_map()$dem
  expect_error(.gdalg_job_steps("dem", .gdalg_usage(),
                                list(mode = "color-relief", input = "in.tif"), entry),
               class = "terriocli_gdalg_error", regexp = "color-relief")
  expect_error(.gdalg_job_steps("dem", .gdalg_usage(),
                                list(mode = "hillshade", input = "in.tif", compute_edges = TRUE),
                                entry),
               class = "terriocli_gdalg_error", regexp = "compute_edges")
  expect_error(.gdalg_job_steps("dem", .gdalg_usage(),
                                list(mode = "roughness", input = "in.tif", alg = "Horn"), entry),
               class = "terriocli_gdalg_error", regexp = "'alg'")
  expect_error(.gdalg_job_steps("dem", .gdalg_usage(), list(input = "in.tif"), entry),
               class = "terriocli_gdalg_error", regexp = "needs a mode")
})

test_that("translate emits only the steps whose args are supplied, in order", {
  entry <- .gdalg_step_map()$translate
  both <- .gdalg_job_steps("translate", .gdalg_usage(),
                           list(input = "in.tif", band = 1L, ot = "Float32"), entry)
  expect_equal(vapply(both, function(s) s$tokens[1], character(1)), c("select", "set-type"))
  only_ot <- .gdalg_job_steps("translate", .gdalg_usage(), list(input = "in.tif", ot = "Byte"),
                              entry)
  expect_equal(only_ot[[1]]$tokens, c("set-type", "--ot", "Byte"))
  expect_error(.gdalg_job_steps("translate", .gdalg_usage(),
                                list(input = "in.tif", outsize = "50%"), entry),
               class = "terriocli_gdalg_error", regexp = "outsize")
})

test_that("sql passes its statement as a positional token, quoted only when needed", {
  entry <- .gdalg_step_map()$sql
  steps <- .gdalg_job_steps("sql", .gdalg_usage(),
                            list(input = "in.gpkg", query = "SELECT * FROM x"), entry)
  expect_equal(steps[[1]]$pipeline, "vector")
  expect_equal(steps[[1]]$tokens, c("sql", "SELECT * FROM x"))
  expect_equal(.gdalg_quote("EPSG:4326"), "EPSG:4326")
  expect_equal(.gdalg_quote("a b"), shQuote("a b"))
})

test_that("gdal_step_map.json loads and every mapped step names a GDAL pipeline type", {
  map <- .gdalg_step_map()
  expect_true(all(c("warp", "translate", "dem", "sql", "buffer") %in% names(map)))
  steps <- c(
    unlist(lapply(map[names(map) != "dem"], function(e) e$steps), recursive = FALSE),
    unlist(lapply(map$dem$modes, function(e) e$steps), recursive = FALSE)
  )
  pipes <- vapply(steps, function(s) s$pipeline, character(1))
  expect_true(all(pipes %in% c("raster", "vector")))
})

test_that("GDAL reads the exported warp GDALG without a write step", {
  skip_if(!nzchar(Sys.which("gdal")))
  withr::local_options(terriocli.spec_path = NULL)
  sample <- system.file("extdata", "sample_clay_content.tif", package = "terriocli")
  job <- new_terrio_job("warp", list(input = sample, t_srs = "EPSG:4326"))
  path <- withr::local_tempfile(fileext = ".gdalg.json")
  as_gdalg_json(job, file = path)
  res <- processx::run("gdal", c("raster", "info", path), error_on_status = FALSE)
  expect_equal(res$status, 0L)
})

test_that("GDAL reads the exported dem hillshade GDALG", {
  skip_if(!nzchar(Sys.which("gdal")))
  withr::local_options(terriocli.spec_path = NULL)
  sample <- system.file("extdata", "sample_clay_content.tif", package = "terriocli")
  job <- new_terrio_job("dem", list(mode = "hillshade", input = sample,
                                    z_factor = 2, az = "315", alt = "45", alg = "Horn"))
  path <- withr::local_tempfile(fileext = ".gdalg.json")
  as_gdalg_json(job, file = path)
  res <- processx::run("gdal", c("raster", "info", path), error_on_status = FALSE)
  expect_equal(res$status, 0L)
})

test_that("a pipeline exports the same .gdalg.json as before the Command move (D-52 parity)", {
  .local_fixture_spec()
  p <- terrio_pipeline(
    new_terrio_job("warp", list(input = "in.tif", t_srs = "EPSG:4326")),
    new_terrio_job("translate", list(ot = "Float32"))
  )
  expected <- paste0(
    "{\n",
    "  \"type\": \"gdal_streamed_alg\",\n",
    "  \"command_line\": \"gdal raster pipeline read in.tif ! reproject --dst-crs EPSG:4326 ! set-type --ot Float32\",\n",
    "  \"relative_paths_relative_to_this_file\": false\n",
    "}"
  )
  expect_identical(as_gdalg_json(p), expected)
})
