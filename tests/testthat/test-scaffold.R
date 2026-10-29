test_that("sample data files are installed in inst/extdata", {
  clay <- system.file("extdata", "sample_clay_content.tif", package = "terriocli")
  polys <- system.file("extdata", "sample_mapunit_polygons.gpkg", package = "terriocli")
  expect_true(nzchar(clay))
  expect_true(file.exists(clay))
  expect_true(nzchar(polys))
  expect_true(file.exists(polys))
})
