# End-to-end tests: generated wrappers, the real spec and the pinned terrio binary.
# Every test works on a copy of the sample data in a fresh temp directory.
# Binary tests call skip_if_no_terrio(); the rest need no binary.

# Copy an inst/extdata sample into `dir` and return the copy's path.
.copy_sample <- function(name, dir) {
  dest <- file.path(dir, name)
  file.copy(system.file("extdata", name, package = "terriocli"), dest)
  dest
}

test_that("terrio_info(json = TRUE) runs and returns parsed JSON", {
  skip_if_no_terrio()
  withr::local_options(terriocli.spec_path = NULL)
  dir <- withr::local_tempdir()
  src <- .copy_sample("sample_clay_content.tif", dir)
  res <- terrio_run(terrio_info(input = src, json = TRUE))
  expect_equal(res$status, 0L)
  expect_false(is.null(res$json))
})

test_that("terrio_warp |> terrio_translate runs to the final file", {
  skip_if_no_terrio()
  withr::local_options(terriocli.spec_path = NULL)
  dir <- withr::local_tempdir()
  src <- .copy_sample("sample_clay_content.tif", dir)
  final <- file.path(dir, "final.tif")
  p <- terrio_warp(src, t_srs = "EPSG:4326") |>
    terrio_translate(ot = "Float32", output = final)
  expect_s3_class(p, "terrio_pipeline")
  res <- terrio_run(p)
  expect_equal(res$status, 0L)
  expect_true(file.exists(final))
})

test_that("rename-layer is refused in place, then runs with .allow_update; a second run fails", {
  skip_if_no_terrio()
  withr::local_options(terriocli.spec_path = NULL)
  skip_if_not_installed("sf")
  dir <- withr::local_tempdir()
  gpkg <- .copy_sample("sample_mapunit_polygons.gpkg", dir)
  job <- terrio_rename_layer(
    input = gpkg,
    input_layer = "sample_mapunit_polygons",
    output_layer = "mu"
  )
  expect_error(terrio_run(job), class = "terriocli_in_place_error")
  expect_equal(sf::st_layers(gpkg)$name, "sample_mapunit_polygons")

  res <- terrio_run(job, .allow_update = TRUE, .backup = TRUE)
  expect_equal(res$status, 0L)
  expect_gte(length(res$backups), 1L)
  expect_true(all(file.exists(res$backups)))
  expect_equal(sf::st_layers(gpkg)$name, "mu")

  # Non-idempotent: the identical second run is refused by the session ledger.
  expect_error(terrio_run(job, .allow_update = TRUE), class = "terriocli_retry_error")
  # With .retry = TRUE it runs, and fails because the old layer is gone.
  expect_error(
    terrio_run(job, .allow_update = TRUE, .retry = TRUE),
    class = "terriocli_run_error"
  )
})

test_that("edit-raster nodata is gated, then runs with .backup = TRUE", {
  skip_if_no_terrio()
  withr::local_options(terriocli.spec_path = NULL)
  dir <- withr::local_tempdir()
  src <- .copy_sample("sample_clay_content.tif", dir)
  job <- terrio_edit_raster(input = src, nodata = "-9999")
  expect_error(terrio_run(job), class = "terriocli_in_place_error")

  res <- terrio_run(job, .allow_update = TRUE, .backup = TRUE)
  expect_equal(res$status, 0L)
  expect_gte(length(res$backups), 1L)
  expect_true(all(file.exists(res$backups)))
  expect_true(all(grepl("\\.bak-", res$backups)))
})

test_that("repeated terrio_convert refuses to overwrite unless .overwrite = TRUE", {
  skip_if_no_terrio()
  withr::local_options(terriocli.spec_path = NULL)
  dir <- withr::local_tempdir()
  src <- .copy_sample("sample_clay_content.tif", dir)
  out <- file.path(dir, "converted.tif")
  job <- terrio_convert(input = src, output = out)

  res <- terrio_run(job)
  expect_equal(res$status, 0L)
  expect_true(file.exists(out))

  expect_error(terrio_run(job), class = "terriocli_overwrite_error")

  res2 <- terrio_run(job, .overwrite = TRUE)
  expect_equal(res2$status, 0L)
})

test_that("tool schema for update-raster carries the spec's annotations", {
  withr::local_options(terriocli.spec_path = NULL)
  s <- terrio_tool_schema("update-raster")
  expect_equal(s$name, "terrio_update_raster")
  expect_equal(
    s$annotations,
    list(readOnlyHint = FALSE, destructiveHint = TRUE,
         idempotentHint = TRUE, openWorldHint = TRUE)
  )
  expect_type(s$inputSchema, "list")
})

test_that("the warp -> translate pipeline exports a GDAL-valid .gdalg.json", {
  skip_if(!nzchar(Sys.which("gdal")))
  withr::local_options(terriocli.spec_path = NULL)
  dir <- withr::local_tempdir()
  src <- .copy_sample("sample_clay_content.tif", dir)
  p <- terrio_warp(src, t_srs = "EPSG:4326") |>
    terrio_translate(ot = "Float32", output = file.path(dir, "final.tif"))
  path <- file.path(dir, "pipeline.gdalg.json")
  as_gdalg_json(p, file = path)
  expect_equal(
    jsonlite::fromJSON(path)$command_line,
    paste0("gdal raster pipeline read ", src,
           " ! reproject --dst-crs EPSG:4326 ! set-type --ot Float32")
  )
  out <- processx::run("gdal", c("raster", "info", path), error_on_status = FALSE)
  expect_equal(out$status, 0L)
})

test_that("terrio_check_version() against the real spec emits no warning", {
  skip_if_no_terrio()
  withr::local_options(terriocli.spec_path = NULL)
  expect_no_warning(terrio_check_version())
})
