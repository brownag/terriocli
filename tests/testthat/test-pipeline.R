# Write fixture_spec() to a temp file and point terriocli.spec_path at it.
# (Copied from test-run.R: helpers are not shared across test files.)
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

test_that(".terrio_call pipes a job and leaves the input unset in the step", {
  .local_fixture_spec()
  out <- withr::local_tempfile(fileext = ".tif")
  w <- new_terrio_job("warp", list(input = .sample_tif(), t_srs = "EPSG:4326"))
  p <- .terrio_call("translate", list(input = w, ot = "Float32", output = out))
  expect_s3_class(p, "terrio_pipeline")
  expect_equal(p$piped, c(FALSE, TRUE))
  expect_false("input" %in% names(p$steps[[2]]$args))

  plan <- .plan_pipeline(p)
  path <- plan$jobs[[1]]$args$output
  expect_equal(basename(path), "step01_warp.tif")
  expect_equal(plan$jobs[[2]]$args$input, path)
  expect_equal(plan$assigned, c(TRUE, FALSE))
})

test_that(".terrio_call extends a pipeline with another step", {
  .local_fixture_spec()
  out <- withr::local_tempfile(fileext = ".tif")
  w <- new_terrio_job("warp", list(input = .sample_tif()))
  p <- .terrio_call("translate", list(input = w, output = withr::local_tempfile(fileext = ".tif")))
  p3 <- .terrio_call("translate", list(input = p, output = out))
  expect_equal(p3$piped, c(FALSE, TRUE, TRUE))
  expect_length(p3$steps, 3L)
})

test_that("terrio_pipeline auto-wires an unset input", {
  .local_fixture_spec()
  out <- withr::local_tempfile(fileext = ".tif")
  w <- new_terrio_job("warp", list(input = .sample_tif()))
  p <- terrio_pipeline(w, new_terrio_job("translate", list(output = out)))
  expect_equal(p$piped, c(FALSE, TRUE))
  expect_false("input" %in% names(p$steps[[2]]$args))
})

test_that("terrio_pipeline keeps a set input as given", {
  .local_fixture_spec()
  out <- withr::local_tempfile(fileext = ".tif")
  w <- new_terrio_job("warp", list(input = .sample_tif()))
  p <- terrio_pipeline(w, new_terrio_job("translate", list(input = .sample_tif(), output = out)))
  expect_equal(p$piped, c(FALSE, FALSE))
  expect_equal(p$steps[[2]]$args$input, .sample_tif())
})

test_that("update-raster mid-chain errors with the verbatim message", {
  .local_fixture_spec()
  out <- withr::local_tempfile(fileext = ".tif")
  existing <- withr::local_tempfile(fileext = ".tif")
  file.create(existing)
  msg <- "Step 1 \\('update-raster'\\) mutates in-place and cannot be an intermediate pipeline node\\."
  u <- new_terrio_job("update-raster", list(input = .sample_tif(), output = existing))
  expect_error(terrio_pipeline(u, new_terrio_job("translate", list(output = out))), msg)
  expect_error(.terrio_call("translate", list(input = u, output = out)), msg)
})

test_that("update-raster as the final step is accepted", {
  .local_fixture_spec()
  existing <- withr::local_tempfile(fileext = ".tif")
  file.create(existing)
  w <- new_terrio_job("warp", list(input = .sample_tif()))
  u <- new_terrio_job("update-raster", list(output = existing))
  p <- terrio_pipeline(w, u)
  expect_equal(p$piped, c(FALSE, TRUE))
})

test_that("a non-final step with no output is refused", {
  .local_fixture_spec()
  out <- withr::local_tempfile(fileext = ".tif")
  i <- new_terrio_job("info", list(input = .sample_tif()))
  expect_error(terrio_pipeline(i, new_terrio_job("translate", list(output = out))),
               class = "terriocli_pipeline_error")
})

test_that("pipeline renders one line per step joined with &&", {
  .local_fixture_spec()
  out <- withr::local_tempfile(fileext = ".tif")
  w <- new_terrio_job("warp", list(input = .sample_tif()))
  p <- terrio_pipeline(w, new_terrio_job("translate", list(output = out)))
  cl <- terrio_command_line(p)
  lines <- strsplit(cl, " &&\n", fixed = TRUE)[[1]]
  expect_length(lines, 2L)
  expect_match(lines[1], "^terrio warp ")
  expect_match(lines[2], "^terrio translate ")
  expect_true(grepl("step01_warp.tif", lines[2], fixed = TRUE))
  out_print <- capture.output(print(p))
  expect_true(out_print[1] == "<terrio_pipeline>")
})

test_that("dry run returns one NA result per step without the binary", {
  .local_fixture_spec()
  testthat::local_mocked_bindings(
    terrio_bin = function(...) stop("terrio_bin must not be called"),
    .env = environment()
  )
  calls <- .mock_processx(env = environment())
  out <- withr::local_tempfile(fileext = ".tif")
  w <- new_terrio_job("warp", list(input = .sample_tif()))
  p <- terrio_pipeline(w, new_terrio_job("translate", list(output = out)))
  res <- terrio_run(p, dry_run = TRUE)
  expect_s3_class(res, "terrio_result")
  steps <- attr(res, "steps")
  expect_length(steps, 2L)
  expect_true(all(is.na(vapply(steps, function(s) s$status, integer(1)))))
  expect_true(grepl("step01_warp.tif", steps[[2]]$command_line, fixed = TRUE))
  expect_length(calls$run, 0L)
})

test_that("an existing final output is refused before any step runs", {
  .local_fixture_spec()
  .mock_bin()
  calls <- .mock_processx(env = environment())
  existing <- withr::local_tempfile(fileext = ".tif")
  file.create(existing)
  w <- new_terrio_job("warp", list(input = .sample_tif()))
  p <- terrio_pipeline(w, new_terrio_job("translate", list(output = existing)))
  expect_error(terrio_run(p, dry_run = TRUE), class = "terriocli_overwrite_error")
  expect_error(terrio_run(p), class = "terriocli_overwrite_error")
  expect_length(calls$run, 0L)
})

test_that("execution runs steps in order and forces overwrite on intermediates", {
  .local_fixture_spec()
  .mock_bin()
  calls <- .mock_processx(env = environment())
  out <- withr::local_tempfile(fileext = ".tif")
  w <- new_terrio_job("warp", list(input = .sample_tif()))
  p <- terrio_pipeline(w, new_terrio_job("translate", list(output = out)))
  # Pre-create the intermediate: it must be overwritable and the step must still run.
  plan <- .plan_pipeline(p)
  file.create(plan$jobs[[1]]$args$output)

  res <- terrio_run(p)
  expect_s3_class(res, "terrio_result")
  expect_length(attr(res, "steps"), 2L)
  expect_length(calls$run, 2L)
  expect_true("warp" %in% calls$run[[1]]$args)
  expect_true("translate" %in% calls$run[[2]]$args)
  expect_true(any(grepl("step01_warp.tif", calls$run[[2]]$args, fixed = TRUE)))
})

test_that("warp to EPSG:4326 then translate to Float32 writes the final file", {
  skip_if_no_terrio()
  final <- withr::local_tempfile(fileext = ".tif")
  w <- new_terrio_job("warp", list(input = .sample_tif(), t_srs = "EPSG:4326"))
  p <- .terrio_call("translate", list(input = w, ot = "Float32", output = final))
  res <- terrio_run(p)
  expect_equal(res$status, 0L)
  expect_true(file.exists(final))
})

test_that("a final step with no output gets an assigned tempdir path", {
  .local_fixture_spec()
  w <- new_terrio_job("warp", list(input = .sample_tif()))
  p <- terrio_pipeline(w, new_terrio_job("translate", list()))
  plan <- .plan_pipeline(p)
  path <- plan$jobs[[2]]$args$output
  expect_equal(basename(path), "step02_translate.tif")
  expect_true(startsWith(dirname(path), file.path(tempdir(), "terriocli")))
  expect_equal(plan$assigned, c(TRUE, TRUE))
})

test_that("an assigned final output that already exists is overwritten, not refused", {
  .local_fixture_spec()
  .mock_bin()
  calls <- .mock_processx(env = environment())
  p <- terrio_pipeline(new_terrio_job("translate", list(input = .sample_tif())))
  path <- .plan_pipeline(p)$jobs[[1]]$args$output
  expect_equal(basename(path), "step01_translate.tif")
  file.create(path)
  res <- terrio_run(p)
  expect_s3_class(res, "terrio_result")
  expect_length(calls$run, 1L)
})

test_that("a piped dem step is wired into its dataset input, not `mode`", {
  withr::local_options(terriocli.spec_path = NULL)
  src <- "a.tif"
  p <- terrio_pipeline(
    new_terrio_job("warp", list(input = src, t_srs = "EPSG:4326")),
    new_terrio_job("dem", list(mode = "hillshade", output = "hs.tif"))
  )
  expect_true(p$piped[2])
  jobs <- .plan_pipeline(p)$jobs
  expect_identical(jobs[[2]]$args$mode, "hillshade")
  expect_identical(jobs[[2]]$args$input, jobs[[1]]$args$output)
})

# In-place-only fixture: `overviews` has one dataset positional, and it is
# update_in_place. It has no output, so it can only close a pipeline (D-50).
.overviews_spec <- function() {
  spec <- fixture_spec()
  spec$commands[["overviews"]] <- .fx_command(
    name = "overviews",
    full_path = "terrio overviews",
    family = "raster",
    description = "Build overviews in place",
    semantics = list(idempotent = TRUE, mutates_in_place = TRUE,
                     read_only = FALSE, pipeline_streamable = FALSE),
    args = list(
      .fx_arg("input", type = "dataset", geo_type = "raster_dataset",
              access_mode = "update_in_place", description = "The raster to update",
              required = TRUE, positional = TRUE, position = 0L, min_count = 1L,
              metavar = "INPUT")
    )
  )
  spec
}

# Stub the binary and the subprocess, so terrio_run.terrio_job runs for real
# (backup and guardrail logic included) without terrio. Records every call.
.mock_terrio_run <- function(env = parent.frame()) {
  calls <- new.env(parent = emptyenv())
  calls$run <- 0L
  fake <- function(command, args = character(), ...) {
    calls$run <- calls$run + 1L
    list(status = 0L, stdout = "", stderr = "")
  }
  testthat::local_mocked_bindings(terrio_bin = function(...) "terrio-fake", .env = env)
  testthat::local_mocked_bindings(.check_version_once = function(bin) invisible(NULL), .env = env)
  testthat::local_mocked_bindings(run = fake, .package = "processx", .env = env)
  calls
}

test_that("an in-place-only final step accepts piped input and runs (D-50)", {
  .local_fixture_spec(spec = .overviews_spec())
  calls <- .mock_terrio_run()
  w <- new_terrio_job("warp", list(input = .sample_tif()))
  o <- new_terrio_job("overviews", list())
  p <- terrio_pipeline(w, o)
  expect_equal(p$piped, c(FALSE, TRUE))
  # The warp output is a pipeline tempfile: the in-place step needs it to exist.
  target <- .plan_pipeline(p)$jobs[[1]]$args$output
  file.create(target)
  res <- terrio_run(p, .allow_update = TRUE)
  expect_length(attr(res, "steps"), 2L)
  expect_equal(calls$run, 2L)
})

test_that("an in-place step in the intermediate position still errors (D-50)", {
  .local_fixture_spec(spec = .overviews_spec())
  msg <- "Step 1 \\('overviews'\\) mutates in-place and cannot be an intermediate pipeline node\\."
  o <- new_terrio_job("overviews", list(input = .sample_tif()))
  w <- new_terrio_job("warp", list())
  expect_error(terrio_pipeline(o, w), msg)
})

test_that("an in-place final step on a pipeline tempfile writes no .bak- file (D-51)", {
  .local_fixture_spec(spec = .overviews_spec())
  .mock_terrio_run()
  w <- new_terrio_job("warp", list(input = .sample_tif()))
  p <- terrio_pipeline(w, new_terrio_job("overviews", list()))
  target <- .plan_pipeline(p)$jobs[[1]]$args$output
  file.create(target)
  withr::local_options(terriocli.backup_on_write = TRUE)
  res <- terrio_run(p, .allow_update = TRUE)
  expect_length(attr(res, "steps")[[2]]$backups, 0L)
  expect_length(list.files(dirname(target), pattern = "\\.bak-"), 0L)
})

test_that("an in-place step on a user input keeps its backup and still needs allow_in_place (D-51)", {
  .local_fixture_spec(spec = .overviews_spec())
  .mock_terrio_run()
  user <- withr::local_tempfile(fileext = ".tif")
  file.copy(.sample_tif(), user)
  job <- new_terrio_job("overviews", list(input = user))
  expect_error(terrio_run(job, .allow_update = FALSE, .backup = TRUE),
               class = "terriocli_in_place_error")
  res <- terrio_run(job, .allow_update = TRUE, .backup = TRUE)
  expect_length(res$backups, 1L)
  expect_true(file.exists(res$backups[[1]]))
  expect_match(basename(res$backups[[1]]), "\\.bak-")
})
