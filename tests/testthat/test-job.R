# Write fixture_spec() to a temp file and point terriocli.spec_path at it.
# withr's env argument is the caller's frame, so the option lasts for that test.
.local_fixture_spec <- function(env = parent.frame(), spec = fixture_spec()) {
  path <- withr::local_tempfile(fileext = ".json", .local_envir = env)
  jsonlite::write_json(spec, path, auto_unbox = TRUE, null = "null")
  withr::local_options(terriocli.spec_path = path, .local_envir = env)
  path
}

test_that("spec meta uses the spec file's own field names", {
  .local_fixture_spec()
  meta <- .terrio_spec_meta()
  expect_equal(meta$terrio_version, "0.5.0")
  expect_equal(meta$terrio_commit, "48844b1")
  expect_equal(meta$source, "help-parse")
})

test_that("terrio_spec() returns a command and rejects unknown ones", {
  .local_fixture_spec()
  expect_equal(terrio_spec("warp")$name, "warp")
  expect_error(terrio_spec("nope"), "Unknown terrio command")
})

test_that("terrio_commands() returns one row per key with semantics", {
  .local_fixture_spec()
  cmds <- terrio_commands()
  expect_equal(names(cmds),
               c("command", "family", "read_only", "mutates_in_place", "idempotent"))
  expect_equal(nrow(cmds), 7L)
  expect_true(cmds$read_only[cmds$command == "info"])
  expect_equal(cmds$family[cmds$command == "vsi delete"], "vsi")
})

test_that("changing terriocli.spec_path reloads the cached spec", {
  .local_fixture_spec()
  expect_equal(.terrio_spec_meta()$terrio_version, "0.5.0")

  other <- fixture_spec()
  other$terrio_version <- "9.9.9"
  .local_fixture_spec(spec = other)
  expect_equal(.terrio_spec_meta()$terrio_version, "9.9.9")
})

test_that("a missing spec file errors clearly", {
  missing <- withr::local_tempfile(fileext = ".json")
  withr::local_options(terriocli.spec_path = missing)
  expect_error(terrio_spec("warp"), "terrio spec not found")
})

test_that("warp with two inputs and tr renders the acceptance command line", {
  .local_fixture_spec()
  job <- new_terrio_job("warp", list(input = c("a.tif", "b.tif"),
                                     output = "out.tif", tr = c(10, 10)))
  expect_equal(terrio_command_line(job), "terrio warp a.tif b.tif out.tif --tr 10 10")
})

test_that("numeric values render without scientific notation", {
  .local_fixture_spec()
  job <- new_terrio_job("warp", list(input = "a.tif", output = "out.tif",
                                     tr = c(100000, 0.5)))
  expect_equal(terrio_command_line(job), "terrio warp a.tif out.tif --tr 100000 0.5")
})

test_that("info with two layers repeats --layer", {
  .local_fixture_spec()
  job <- new_terrio_job("info", list(input = "a.tif", layer = c("a", "b")))
  expect_equal(terrio_command_line(job), "terrio info a.tif --layer a --layer b")
  expect_false("-l" %in% .render_cli_tokens(job))
})

test_that("boolean FALSE is omitted and TRUE emits the flag", {
  .local_fixture_spec()
  off <- new_terrio_job("warp", list(input = "a.tif", output = "out.tif", tap = FALSE))
  expect_false("--tap" %in% .render_cli_tokens(off))
  on <- new_terrio_job("warp", list(input = "a.tif", output = "out.tif", tap = TRUE))
  expect_equal(terrio_command_line(on), "terrio warp a.tif out.tif --tap")
})

test_that("vsi delete renders the subcommand and path", {
  .local_fixture_spec()
  job <- new_terrio_job("vsi delete", list(path = "x.tif"))
  expect_equal(terrio_command_line(job), "terrio vsi delete x.tif")
})

test_that("unknown argument names error and are listed", {
  .local_fixture_spec()
  expect_error(new_terrio_job("warp", list(bogus = 1)), "bogus")
})

test_that("missing required arg is allowed in new_terrio_job but fails at render", {
  .local_fixture_spec()
  job <- new_terrio_job("warp", list(input = "a.tif"))
  expect_s3_class(job, "terrio_job")
  expect_error(terrio_command_line(job), "output")
})

test_that("a value with spaces is shell-quoted", {
  .local_fixture_spec()
  job <- new_terrio_job("info", list(input = "my file.tif"))
  expect_equal(terrio_command_line(job), "terrio info 'my file.tif'")
})

test_that("print shows the command line and dataset access modes", {
  .local_fixture_spec()
  job <- new_terrio_job("warp", list(input = c("a.tif", "b.tif"), output = "out.tif"))
  out <- capture.output(print(job))
  expect_true(any(grepl("terrio warp a.tif b.tif out.tif", out, fixed = TRUE)))
  expect_true(any(grepl("input (read_only)", out, fixed = TRUE)))
  expect_true(any(grepl("output (create_or_overwrite)", out, fixed = TRUE)))
})

test_that("print of an incomplete job shows missing names without erroring", {
  .local_fixture_spec()
  job <- new_terrio_job("warp", list(input = "a.tif"))
  out <- capture.output(print(job))
  expect_true(any(grepl("<incomplete: missing output>", out, fixed = TRUE)))
})

test_that(".job_outputs returns set output and in-place dataset paths only", {
  .local_fixture_spec()
  job <- new_terrio_job("warp", list(input = "a.tif", output = "out.tif"))
  expect_equal(.job_outputs(job), "out.tif")

  spec <- list(
    input_arguments = list(),
    output_arguments = list(list(name = "dst", type = "dataset", positional = TRUE, position = 1)),
    input_output_arguments = list(list(name = "target", type = "dataset", positional = TRUE, position = 0))
  )
  job <- structure(list(command = "x", spec = spec,
                        args = list(target = "t.gpkg", dst = "d.gpkg")),
                   class = "terrio_job")
  expect_equal(.job_outputs(job), c("d.gpkg", "t.gpkg"))
  job$args$dst <- NULL
  expect_equal(.job_outputs(job), "t.gpkg")
})
