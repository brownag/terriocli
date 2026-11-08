# Write fixture_spec() to a temp file and point terriocli.spec_path at it.
# (Copied from test-job.R: helpers are not shared across test files.)
.local_fixture_spec <- function(env = parent.frame(), spec = fixture_spec()) {
  path <- withr::local_tempfile(fileext = ".json", .local_envir = env)
  jsonlite::write_json(spec, path, auto_unbox = TRUE, null = "null")
  withr::local_options(terriocli.spec_path = path, .local_envir = env)
  path
}

# Mock processx::run. The `--version` probe answers "terrio 0.5.0" and is
# counted separately. Every other call is recorded and answered with the given
# status, stdout and stderr. Returns an environment with the recorded calls.
.mock_processx <- function(status = 0L, stdout = "", stderr = "", env = parent.frame()) {
  calls <- new.env(parent = emptyenv())
  calls$version <- 0L
  calls$run <- list()
  fake <- function(command, args = character(), ...) {
    if (identical(args, "--version")) {
      calls$version <- calls$version + 1L
      return(list(status = 0L, stdout = "terrio 0.5.0\n", stderr = ""))
    }
    dots <- list(...)
    calls$run <- c(calls$run, list(list(
      command = command,
      args = args,
      echo = isTRUE(dots$echo)
    )))
    list(status = status, stdout = stdout, stderr = stderr)
  }
  testthat::local_mocked_bindings(run = fake, .package = "processx", .env = env)
  calls
}

# Fake binary path. terrio_bin() is mocked, so the file need not exist.
.mock_bin <- function(env = parent.frame()) {
  bin <- withr::local_tempfile(.local_envir = env)
  testthat::local_mocked_bindings(terrio_bin = function(...) bin, .env = env)
  bin
}

.sample_tif <- function() {
  system.file("extdata/sample_clay_content.tif", package = "terriocli")
}

test_that("dry run returns NA status and the command line without executing", {
  .local_fixture_spec()
  testthat::local_mocked_bindings(
    terrio_bin = function(...) stop("terrio_bin must not be called"),
    .env = environment()
  )
  calls <- .mock_processx(env = environment())
  job <- new_terrio_job("info", list(input = .sample_tif(), json = TRUE))
  res <- terrio_run(job, dry_run = TRUE)
  expect_s3_class(res, "terrio_result")
  expect_true(is.na(res$status))
  expect_equal(res$command_line, terrio_command_line(job))
  expect_match(res$command_line, "^terrio info ")
  expect_match(res$command_line, "--json$")
  expect_length(res$outputs, 0L)
  expect_null(res$json)
  expect_equal(calls$version, 0L)
  expect_length(calls$run, 0L)
})

test_that("dry run still refuses an existing output without overwrite", {
  .local_fixture_spec()
  .mock_bin()
  calls <- .mock_processx(env = environment())
  d <- withr::local_tempdir()
  existing <- file.path(d, "out.tif")
  file.create(existing)
  job <- new_terrio_job("translate", list(input = .sample_tif(), output = existing))
  expect_error(terrio_run(job, dry_run = TRUE), class = "terriocli_overwrite_error")
  expect_length(calls$run, 0L)
})

test_that("a missing read-only input errors before processx runs", {
  .local_fixture_spec()
  .mock_bin()
  calls <- .mock_processx(env = environment())
  d <- withr::local_tempdir()
  job <- new_terrio_job("translate", list(input = file.path(d, "nope.tif"),
                                          output = file.path(d, "o.tif")))
  expect_error(terrio_run(job), class = "terriocli_missing_input_error")
  expect_length(calls$run, 0L)
})

test_that("a missing required argument errors before processx runs", {
  .local_fixture_spec()
  .mock_bin()
  calls <- .mock_processx(env = environment())
  job <- new_terrio_job("translate", list(input = .sample_tif()))
  expect_error(terrio_run(job), "Missing required argument")
  expect_length(calls$run, 0L)
})

test_that("a successful run returns a result with json and outputs", {
  .local_fixture_spec()
  bin <- .mock_bin()
  calls <- .mock_processx(stdout = "{\"type\":\"raster\"}", env = environment())
  job <- new_terrio_job("info", list(input = .sample_tif(), json = TRUE))
  res <- terrio_run(job)
  expect_s3_class(res, "terrio_result")
  expect_equal(res$status, 0L)
  expect_equal(res$json$type, "raster")
  expect_length(res$backups, 0L)
  expect_equal(calls$run[[1]]$command, bin)
  expect_equal(calls$run[[1]]$args, c("info", .sample_tif(), "--json"))
})

test_that("outputs lists the set dataset output paths", {
  .local_fixture_spec()
  .mock_bin()
  .mock_processx(env = environment())
  d <- withr::local_tempdir()
  out <- file.path(d, "o.tif")
  job <- new_terrio_job("translate", list(input = .sample_tif(), output = out))
  res <- terrio_run(job)
  expect_equal(res$outputs, out)
})

test_that("echo is passed through to processx", {
  .local_fixture_spec()
  .mock_bin()
  calls <- .mock_processx(env = environment())
  job <- new_terrio_job("info", list(input = .sample_tif()))
  terrio_run(job, echo = TRUE)
  expect_true(calls$run[[1]]$echo)
})

test_that("the version check runs once per binary per session", {
  .local_fixture_spec()
  .mock_bin()
  calls <- .mock_processx(env = environment())
  job <- new_terrio_job("info", list(input = .sample_tif()))
  terrio_run(job)
  terrio_run(job)
  expect_equal(calls$version, 1L)
  expect_length(calls$run, 2L)
})

test_that("a non-zero exit errors with the run class and the stderr tail", {
  .local_fixture_spec()
  .mock_bin()
  stderr <- paste0("line ", 1:25, collapse = "\n")
  .mock_processx(status = 1L, stderr = stderr, env = environment())
  job <- new_terrio_job("info", list(input = .sample_tif()))
  err <- tryCatch(terrio_run(job), error = function(e) e)
  expect_s3_class(err, "terriocli_run_error")
  expect_equal(err$status, 1L)
  expect_equal(err$stderr, stderr)
  expect_equal(err$command_line, terrio_command_line(job))
  expect_match(conditionMessage(err), "line 25")
  expect_no_match(conditionMessage(err), "line 1\\b")
})

test_that("backups are reported on success and listed in the failure message", {
  .local_fixture_spec()
  .mock_bin()
  d <- withr::local_tempdir()
  target <- file.path(d, "t.tif")
  file.create(target)
  job <- new_terrio_job("update-raster", list(input = .sample_tif(), output = target))
  .mock_processx(env = environment())
  res <- terrio_run(job, .allow_update = TRUE, .backup = TRUE)
  expect_length(res$backups, 1L)
  expect_true(file.exists(res$backups))

  file.create(target)
  .mock_processx(status = 1L, stderr = "boom", env = environment())
  err <- tryCatch(
    terrio_run(job, .allow_update = TRUE, .backup = TRUE),
    error = function(e) e
  )
  expect_s3_class(err, "terriocli_run_error")
  expect_match(conditionMessage(err), "Backups written before the run")
})

test_that("print.terrio_result shows status and outputs", {
  .local_fixture_spec()
  .mock_bin()
  .mock_processx(env = environment())
  job <- new_terrio_job("info", list(input = .sample_tif()))
  dry <- terrio_run(job, dry_run = TRUE)
  out <- capture.output(print(dry))
  expect_true(any(grepl("dry run", out)))
  expect_true(any(grepl("^Command: terrio info", out)))
})

test_that("default output path takes the output geo_type extension and never equals the input", {
  .local_fixture_spec()
  d <- withr::local_tempdir()
  input <- file.path(d, "a.tif")
  tr <- terrio_spec("translate")
  out <- .default_output_path(tr, input, d)
  expect_equal(out, file.path(d, "a_translate.tif"))
  expect_false(identical(out, input))

  expect_equal(.default_output_path(tr, "d/a.jpg", "d"), "d/a_translate.tif")
  expect_equal(.default_output_path(terrio_spec("rename-layer"), "d/in.shp", "d"),
               "d/in_rename_layer.gpkg")
  expect_equal(.default_output_path(terrio_spec("convert"), "d/a.shp", "d"),
               "d/a_convert.shp")
  pc <- list(name = "x",
             output_arguments = list(list(name = "output", positional = TRUE, position = 0,
                                          type = "dataset", geo_type = "pointcloud_dataset")),
             input_output_arguments = list())
  expect_equal(.default_output_path(pc, "d/p.las", "d"), "d/p_x.laz")
})

test_that("default output path falls back to a non-positional output's geo_type", {
  d <- withr::local_tempdir()
  usage <- list(name = "pixel-info",
                output_arguments = list(list(name = "output", positional = FALSE,
                                             type = "dataset", geo_type = "vector_dataset")),
                input_output_arguments = list())
  expect_equal(.default_output_path(usage, "d/a.las", d),
               file.path(d, "a_pixel_info.gpkg"))
})

test_that("default output path uses an in-place positional as the primary output", {
  d <- withr::local_tempdir()
  usage <- list(name = "x", output_arguments = list(),
                input_output_arguments = list(list(name = "input", positional = TRUE,
                                                   position = 0, type = "dataset",
                                                   geo_type = "raster_dataset")))
  expect_equal(.default_output_path(usage, "d/a.jpg", d), file.path(d, "a_x.tif"))
})

test_that("default output path with no output slot keeps the input extension", {
  d <- withr::local_tempdir()
  usage <- list(name = "x", output_arguments = list(), input_output_arguments = list())
  expect_equal(.default_output_path(usage, "d/a.shp", d), file.path(d, "a_x.shp"))
})

test_that("info with json = TRUE on the sample raster returns json type raster", {
  skip_if_no_terrio()
  .local_fixture_spec()
  job <- new_terrio_job("info", list(input = .sample_tif(), json = TRUE))
  res <- terrio_run(job)
  expect_equal(res$json$type, "raster")
})

test_that("translate twice errors with the overwrite class, then succeeds with .overwrite", {
  skip_if_no_terrio()
  .local_fixture_spec()
  out <- withr::local_tempfile(fileext = ".tif")
  job <- new_terrio_job("translate", list(input = .sample_tif(), output = out))
  first <- terrio_run(job)
  expect_equal(first$status, 0L)
  expect_error(terrio_run(job), class = "terriocli_overwrite_error")
  second <- terrio_run(job, .overwrite = TRUE)
  expect_equal(second$status, 0L)
})

# Clear the session retry ledger for the test and again when it ends.
.reset_ledger <- function(env = parent.frame()) {
  .terrio_run_state$ledger <- NULL
  withr::defer(.terrio_run_state$ledger <- NULL, envir = env)
}

# Fixture spec in which update-raster is non-idempotent, so retries are refused.
.non_idempotent_spec <- function() {
  spec <- fixture_spec()
  spec$commands[["update-raster"]]$semantics$idempotent <- FALSE
  spec
}

test_that(".check_version_once passes the given bin to terrio_check_version", {
  .local_fixture_spec()
  bin <- withr::local_tempfile()
  seen <- NULL
  testthat::local_mocked_bindings(
    terrio_check_version = function(minimum = NULL, bin = terrio_bin()) {
      seen <<- bin
      invisible(NULL)
    },
    .env = environment()
  )
  .check_version_once(bin)
  expect_equal(seen, bin)
})

test_that("the in-place lock is held during the run and released after", {
  .local_fixture_spec()
  .mock_bin()
  d <- withr::local_tempdir()
  target <- file.path(d, "t.tif")
  file.create(target)
  lock <- .lock_path(target)
  held <- NA
  testthat::local_mocked_bindings(
    run = function(command, args = character(), ...) {
      if (identical(args, "--version")) {
        return(list(status = 0L, stdout = "terrio 0.5.0\n", stderr = ""))
      }
      held <<- dir.exists(lock)
      list(status = 0L, stdout = "", stderr = "")
    },
    .package = "processx",
    .env = environment()
  )
  job <- new_terrio_job("update-raster", list(input = .sample_tif(), output = target))
  terrio_run(job, .allow_update = TRUE)
  expect_true(held)
  expect_false(dir.exists(lock))
})

test_that("the in-place lock is released when processx errors", {
  .local_fixture_spec()
  .mock_bin()
  d <- withr::local_tempdir()
  target <- file.path(d, "t.tif")
  file.create(target)
  lock <- .lock_path(target)
  testthat::local_mocked_bindings(
    run = function(command, args = character(), ...) {
      if (identical(args, "--version")) {
        return(list(status = 0L, stdout = "terrio 0.5.0\n", stderr = ""))
      }
      stop("processx exploded")
    },
    .package = "processx",
    .env = environment()
  )
  job <- new_terrio_job("update-raster", list(input = .sample_tif(), output = target))
  expect_error(terrio_run(job, .allow_update = TRUE), "processx exploded")
  expect_false(dir.exists(lock))
})

test_that("a repeated non-idempotent in-place run is refused unless .retry is TRUE", {
  .reset_ledger()
  .local_fixture_spec(spec = .non_idempotent_spec())
  .mock_bin()
  .mock_processx(env = environment())
  d <- withr::local_tempdir()
  target <- file.path(d, "t.tif")
  file.create(target)
  job <- new_terrio_job("update-raster", list(input = .sample_tif(), output = target))
  expect_equal(terrio_run(job, .allow_update = TRUE)$status, 0L)
  expect_error(terrio_run(job, .allow_update = TRUE), class = "terriocli_retry_error")
  expect_equal(terrio_run(job, .allow_update = TRUE, .retry = TRUE)$status, 0L)
})

test_that("a failed attempt still counts for the retry ledger", {
  .reset_ledger()
  .local_fixture_spec(spec = .non_idempotent_spec())
  .mock_bin()
  d <- withr::local_tempdir()
  target <- file.path(d, "t.tif")
  file.create(target)
  job <- new_terrio_job("update-raster", list(input = .sample_tif(), output = target))
  testthat::local_mocked_bindings(
    run = function(command, args = character(), ...) {
      if (identical(args, "--version")) {
        return(list(status = 0L, stdout = "terrio 0.5.0\n", stderr = ""))
      }
      stop("processx exploded")
    },
    .package = "processx",
    .env = environment()
  )
  expect_error(terrio_run(job, .allow_update = TRUE), "processx exploded")
  expect_error(terrio_run(job, .allow_update = TRUE), class = "terriocli_retry_error")
})

test_that("a dry run is never refused by the retry ledger", {
  .reset_ledger()
  .local_fixture_spec(spec = .non_idempotent_spec())
  .mock_bin()
  .mock_processx(env = environment())
  d <- withr::local_tempdir()
  target <- file.path(d, "t.tif")
  file.create(target)
  job <- new_terrio_job("update-raster", list(input = .sample_tif(), output = target))
  expect_equal(terrio_run(job, .allow_update = TRUE)$status, 0L)
  dry <- terrio_run(job, .allow_update = TRUE, dry_run = TRUE)
  expect_true(is.na(dry$status))
  expect_match(dry$command_line, "^terrio update-raster ")
})
