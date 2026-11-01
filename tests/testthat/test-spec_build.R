# Tests for the spec builder (R/spec_build.R). No binary, no build/ sourcing:
# the help walk and `terrio --version` are mocked, and the overrides file is a
# temporary fixture under a temporary working directory.

# A package root with a fake build/access_overrides.json; the caller's working
# directory is switched to it and restored at the end of the test.
build_root <- function(overrides, env = parent.frame()) {
  root <- withr::local_tempdir(.local_envir = env)
  dir.create(file.path(root, "build"), recursive = TRUE)
  jsonlite::write_json(overrides, file.path(root, "build", "access_overrides.json"),
                       auto_unbox = TRUE, pretty = TRUE, null = "null")
  withr::local_dir(root, .local_envir = env)
  invisible(root)
}

# A minimal post-override Usage: one boolean option, no positionals.
fake_usage <- function(name) {
  .fx_command(
    name = name,
    full_path = paste("terrio", name),
    family = "raster",
    description = paste("The", name, "command"),
    semantics = list(
      idempotent = TRUE, mutates_in_place = FALSE,
      read_only = FALSE, pipeline_streamable = FALSE
    ),
    args = list(
      .fx_arg("verbose", flag = "--verbose", type = "boolean",
              geo_type = "boolean", nargs = 0L)
    )
  )
}

# Mock .help_spec with the documented contract: keys filters before parsing.
mock_help_spec <- function(commands, env = parent.frame()) {
  forced <- commands
  testthat::local_mocked_bindings(
    .help_spec = function(bin, keys = NULL) {
      out <- forced
      if (!is.null(keys)) {
        out <- out[.native_key_set(names(out), keys)]
      }
      list(commands = out)
    },
    .package = "terriocli",
    .env = env
  )
}

# Mock the binary: only `--version` is reached once .help_spec is mocked.
mock_version_run <- function(env = parent.frame()) {
  testthat::local_mocked_bindings(
    run = function(command, args = NULL, ...) {
      if (!identical(args, "--version")) {
        stop("unexpected binary call: ", paste(args, collapse = " "))
      }
      list(status = 0L, stdout = "terrio 0.6.0\n", stderr = "")
    },
    .package = "processx",
    .env = env
  )
}

test_that("spec_document has the documented shape and maps the source", {
  cmds <- list(warp = fake_usage("warp"))
  doc <- .spec_document(cmds, "0.6.0", "f39700f", "help",
                        date = as.Date("2026-10-31"))

  expect_identical(
    names(doc),
    c("terrio_version", "terrio_commit", "source", "generated", "commands")
  )
  expect_identical(doc$terrio_version, "0.6.0")
  expect_identical(doc$terrio_commit, "f39700f")
  expect_identical(doc$generated, "2026-10-31")
  expect_identical(doc$commands, cmds)
  expect_identical(doc$source, "help-parse")

  # Both the builder tokens and the serialized values are accepted.
  expect_identical(.spec_document(list(), "1", "c", "native")$source, "json-usage")
  expect_identical(.spec_document(list(), "1", "c", "help-parse")$source, "help-parse")
  expect_identical(.spec_document(list(), "1", "c", "json-usage")$source, "json-usage")
})

test_that("spec_document rejects an unknown source without a call", {
  cnd <- tryCatch(
    .spec_document(list(), "1", "c", "bogus"),
    error = identity
  )
  expect_s3_class(cnd, "error")
  expect_match(conditionMessage(cnd), "Unknown spec source")
  expect_null(conditionCall(cnd))
})

test_that("build_spec filters keys before checking overrides (H2)", {
  build_root(list(warp = list(family = "raster")))
  mock_help_spec(list(warp = fake_usage("warp"), zzz = fake_usage("zzz")))
  mock_version_run()

  # `zzz` has no override, but it is filtered out before .check_override_keys().
  spec <- .build_spec("fake-terrio", "help", keys = "warp", commit = "abc123")
  expect_identical(names(spec$commands), "warp")
  expect_identical(spec$source, "help-parse")
  expect_identical(spec$terrio_version, "0.6.0")
  expect_identical(spec$terrio_commit, "abc123")
})

test_that("build_spec without keys reports the unclassified command", {
  build_root(list(warp = list(family = "raster")))
  mock_help_spec(list(warp = fake_usage("warp"), zzz = fake_usage("zzz")))
  mock_version_run()

  expect_error(
    .build_spec("fake-terrio", "help", keys = NULL),
    "Commands with no override:\\n  - zzz"
  )
})

test_that("build_spec intersects the override set with the kept keys", {
  # "other" is in the override file but is not a built command. Without the
  # intersection .check_override_keys() would report it as `extra`.
  build_root(list(
    warp = list(family = "raster"),
    other = list(family = "vector")
  ))
  mock_help_spec(list(warp = fake_usage("warp")))
  mock_version_run()

  spec <- .build_spec("fake-terrio", "help", keys = "warp")
  expect_identical(names(spec$commands), "warp")
})

test_that("build_spec rejects an unknown source without a call", {
  cnd <- tryCatch(
    .build_spec("fake-terrio", source = "bogus"),
    error = identity
  )
  expect_s3_class(cnd, "error")
  expect_match(conditionMessage(cnd), "must be one of")
  expect_null(conditionCall(cnd))
})
