test_that("defaults cover all 19 fields in .arg_fields order", {
  arg <- .new_arg("foo")
  expect_identical(names(arg), .arg_fields)
  expect_length(arg, 19L)
  expect_identical(arg$name, "foo")
  expect_null(arg$flag)
  expect_identical(arg$aliases, list())
  expect_identical(arg$type, "string")
  expect_identical(arg$geo_type, "string")
  expect_identical(arg$access_mode, "read_only")
  expect_null(arg$create_when_arg_present)
  expect_identical(arg$update_when_arg_present, list())
  expect_identical(arg$description, "")
  expect_false(arg$required)
  expect_true(arg$positional)
  expect_null(arg$position)
  expect_identical(arg$nargs, 1L)
  expect_false(arg$repeatable)
  expect_identical(arg$min_count, 0L)
  expect_identical(arg$max_count, 1L)
  expect_null(arg$metavar)
  expect_null(arg$default_value)
  expect_identical(arg$choices, list())
})

test_that("formal matches the generator rule", {
  expect_identical(.arg_formal("contour.3d"), "contour.3d")
  expect_identical(.arg_formal("sieve.4"), "sieve.4")
  expect_identical(.arg_formal("cluster.2d"), "cluster.2d")
  expect_identical(.arg_formal("3d"), "opt_3d")
  expect_identical(.arg_formal("foo"), "foo")
})

test_that("name is stored as given", {
  expect_identical(.new_arg("contour.3d")$name, "contour.3d")
  expect_identical(.new_arg("3d")$name, "3d")
})

test_that("geo_type defaults to type and must match unless type is dataset", {
  arg <- .new_arg("n", type = "integer")
  expect_identical(arg$geo_type, "integer")
  expect_error(.new_arg("n", type = "integer", geo_type = "real"),
               "must match", fixed = TRUE)
  expect_error(.new_arg("d", type = "dataset", geo_type = "string"),
               "dataset geo_type", fixed = TRUE)
  ds <- .new_arg("d", type = "dataset", geo_type = "raster_dataset")
  expect_identical(ds$geo_type, "raster_dataset")
  expect_error(.new_arg("d", type = "dataset"), "dataset geo_type", fixed = TRUE)
})

test_that("positional keeps the geo_type string convention for a real type", {
  arg <- .new_arg("coords", type = "real", geo_type = "string", positional = TRUE)
  expect_identical(arg$geo_type, "string")
  expect_identical(arg$type, "real")
})

test_that("non-positional real type with geo_type string is rejected", {
  expect_error(.new_arg("coords", type = "real", geo_type = "string", positional = FALSE),
               "must match", fixed = TRUE)
})

test_that("repeatable with unbounded count is accepted", {
  arg <- .new_arg("bands", repeatable = TRUE)
  expect_true(arg$repeatable)
  expect_identical(arg$max_count, 2147483647L)
  arg2 <- .new_arg("bands", repeatable = TRUE, max_count = 2147483647L)
  expect_identical(arg2$max_count, 2147483647L)
})

test_that("repeatable positional keeps a finite max_count and variadic nargs", {
  arg <- .new_arg("bands", repeatable = TRUE, max_count = 2L, nargs = 2L)
  expect_true(arg$positional)
  expect_identical(arg$max_count, 2L)
  expect_identical(arg$nargs, 2L)
})

test_that("repeatable option with a bounded max_count or fixed nargs is rejected", {
  expect_error(.new_arg("bands", repeatable = TRUE, positional = FALSE, max_count = 3L),
               "unbounded", fixed = TRUE)
  expect_error(.new_arg("te", repeatable = TRUE, positional = FALSE, nargs = 2L),
               "fixed nargs", fixed = TRUE)
})

test_that("unknown and unnamed overrides are rejected", {
  expect_error(.new_arg("x", bogus = 1), "Unknown arg field", fixed = TRUE)
  expect_error(.new_arg("x", 1), "must be named", fixed = TRUE)
})
