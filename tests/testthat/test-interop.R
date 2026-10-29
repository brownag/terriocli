# Write fixture_spec() to a temp file and point terriocli.spec_path at it.
# (Copied from test-job.R: helpers are not shared across test files.)
.local_fixture_spec <- function(env = parent.frame(), spec = fixture_spec()) {
  path <- withr::local_tempfile(fileext = ".json", .local_envir = env)
  jsonlite::write_json(spec, path, auto_unbox = TRUE, null = "null")
  withr::local_options(terriocli.spec_path = path, .local_envir = env)
  path
}

.sample_tif <- function() {
  system.file("extdata/sample_clay_content.tif", package = "terriocli")
}

.sample_gpkg <- function() {
  system.file("extdata/sample_mapunit_polygons.gpkg", package = "terriocli")
}

# Mock terrio_run(). Records the job it was given and returns a result whose
# output is `outputs`, so a read can succeed without the binary.
.capture_run <- function(env = parent.frame(), outputs = .sample_tif()) {
  seen <- new.env(parent = emptyenv())
  seen$called <- FALSE
  fake <- function(x, ...) {
    seen$called <- TRUE
    seen$job <- x
    .new_terrio_result("terrio fake", 0L, "", "", outputs, list(), NULL)
  }
  testthat::local_mocked_bindings(terrio_run = fake, .env = env)
  seen
}

test_that("as_terra() reads a raster path as SpatRaster", {
  skip_if_not_installed("terra")
  expect_s4_class(as_terra(.sample_tif()), "SpatRaster")
})

test_that("as_terra() reads a vector path as SpatVector", {
  skip_if_not_installed("terra")
  expect_s4_class(as_terra(.sample_gpkg()), "SpatVector")
})

test_that("as_sf() reads a vector path as sf", {
  skip_if_not_installed("sf")
  expect_s3_class(as_sf(.sample_gpkg()), "sf")
})

test_that("as_sf() on a raster path errors", {
  skip_if_not_installed("sf")
  expect_error(as_sf(.sample_tif()), "needs a vector dataset")
})

test_that("extension matching is case-insensitive", {
  skip_if_not_installed("terra")
  upper <- withr::local_tempfile(fileext = ".TIF")
  file.copy(.sample_tif(), upper)
  expect_s4_class(as_terra(upper), "SpatRaster")
})

test_that("an unknown extension errors", {
  expect_error(as_terra("data.xyz"), "Cannot tell raster from vector")
})

test_that("as_terra() on a translate job returns a SpatRaster", {
  skip_if_no_terrio()
  skip_if_not_installed("terra")
  .local_fixture_spec()
  job <- new_terrio_job("translate", list(input = .sample_tif(), ot = "Byte"))
  expect_s4_class(as_terra(job), "SpatRaster")
})

test_that("a job with no output gets a default output in a fresh temp dir", {
  skip_if_not_installed("terra")
  .local_fixture_spec()
  seen <- .capture_run(environment())
  job <- new_terrio_job("translate", list(input = .sample_tif()))
  expect_s4_class(as_terra(job), "SpatRaster")
  out <- seen$job$args$output
  expect_equal(basename(out), "sample_clay_content_translate.tif")
  expect_match(basename(dirname(out)), "^terrio_")
})

test_that("a job with an output already set keeps it", {
  skip_if_not_installed("terra")
  .local_fixture_spec()
  seen <- .capture_run(environment())
  job <- new_terrio_job("translate", list(input = .sample_tif(), output = "keep.tif"))
  as_terra(job)
  expect_equal(seen$job$args$output, "keep.tif")
})

test_that("a result with no outputs errors", {
  res <- .new_terrio_result("terrio info", 0L, "", "", character(), list(), NULL)
  expect_error(as_terra(res), "wrote no dataset outputs")
  expect_error(as_sf(res), "wrote no dataset outputs")
})

test_that("a dry-run result errors without reading", {
  res <- .new_terrio_result("terrio warp", NA_integer_, "", "",
                            .sample_tif(), list(), NULL)
  expect_error(as_terra(res), "dry run")
  expect_error(as_sf(res), "dry run")
})

test_that("a result reads its first output by extension", {
  skip_if_not_installed("terra")
  res <- .new_terrio_result("terrio translate", 0L, "", "",
                            c(.sample_tif(), .sample_gpkg()), list(), NULL)
  expect_s4_class(as_terra(res), "SpatRaster")
})

test_that("default errors when terrio_run() does not return a result", {
  testthat::local_mocked_bindings(terrio_run = function(x, ...) list(), .env = environment())
  x <- structure(list(), class = "my_pipeline")
  expect_error(as_terra(x), "did not return a terrio_result")
  expect_error(as_sf(x), "did not return a terrio_result")
})

test_that("as_sf() on a raster job errors before running the job", {
  .local_fixture_spec()
  seen <- .capture_run(environment())
  job <- new_terrio_job("translate", list(input = .sample_tif()))
  expect_error(as_sf(job), "needs a vector dataset")
  expect_false(seen$called)
})

test_that("dem default outputs are named after the dataset input, not `mode`", {
  withr::local_options(terriocli.spec_path = NULL)
  job <- new_terrio_job("dem", list(mode = "hillshade", input = "/data/elev.tif"))
  out <- .set_default_output(job)$args$output
  expect_identical(basename(out), "elev_dem.tif")
})
