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

test_that("build_spec defaults to native --json-usage", {
  build_root(list(warp = list(family = "raster")))
  testthat::local_mocked_bindings(
    .native_spec_from_bin = function(bin, keys = NULL) {
      expect_identical(bin, "fake-terrio")
      expect_null(keys)
      list(commands = list(warp = fake_usage("warp")))
    },
    .help_spec = function(...) stop("help source used by default"),
    .package = "terriocli"
  )
  mock_version_run()

  spec <- .build_spec("fake-terrio", commit = "abc123")
  expect_identical(spec$source, "json-usage")
  expect_identical(names(spec$commands), "warp")
  expect_identical(spec$terrio_version, "0.6.0")
  expect_identical(spec$terrio_commit, "abc123")
})

test_that("build_spec source = help is the explicit alternate", {
  build_root(list(warp = list(family = "raster")))
  testthat::local_mocked_bindings(
    .native_spec_from_bin = function(...) stop("native source used for help"),
    .help_spec = function(bin, keys = NULL) {
      list(commands = list(warp = fake_usage("warp")))
    },
    .package = "terriocli"
  )
  mock_version_run()

  spec <- .build_spec("fake-terrio", source = "help", keys = "warp")
  expect_identical(spec$source, "help-parse")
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

# Write a `build/native_type_fallbacks.json` registry and switch into it.
fallback_root <- function(registry, env = parent.frame()) {
  root <- withr::local_tempdir(.local_envir = env)
  dir.create(file.path(root, "build"), recursive = TRUE)
  jsonlite::write_json(
    registry, file.path(root, "build", "native_type_fallbacks.json"),
    auto_unbox = TRUE, pretty = TRUE, null = "null"
  )
  withr::local_dir(root, .local_envir = env)
  invisible(root)
}

# Captured v0.1 document text for the mocked `--json-usage` call.
native_usage_text <- function() {
  paste(
    readLines(testthat::test_path("fixtures/json-usage/v0.1.json")),
    collapse = "\n"
  )
}

test_that("native_fallbacks loads a flat command.arg registry", {
  fallback_root(list(
    "sort.method" = list(type = "string", reason = "Method value_enum."),
    "overlay.operation" = list(type = "string", reason = "OverlayOperation.")
  ))

  fb <- .native_fallbacks()
  expect_identical(
    fb,
    c("sort.method" = "string", "overlay.operation" = "string")
  )
  expect_identical(.native_fallbacks("build/native_type_fallbacks.json"), fb)
})

test_that("native_fallbacks rejects malformed entries", {
  malformed <- function(registry, pattern) {
    fallback_root(registry)
    expect_error(.native_fallbacks(), pattern, fixed = TRUE)
  }

  # The entry itself must be an object.
  malformed(list("sort.method" = "string"), "must be an object")

  # Only `type` and `reason` are entry keys.
  malformed(
    list("sort.method" = list(type = "string", reason = "x", policy = "y")),
    "has unknown entry key(s): `policy`"
  )

  # `type` must be one string in the spec vocabulary.
  malformed(
    list("sort.method" = list(type = 1, reason = "x")),
    "needs a `type` in the spec type vocabulary"
  )
  malformed(
    list("sort.method" = list(type = "float", reason = "x")),
    "needs a `type` in the spec type vocabulary"
  )
  malformed(
    list("sort.method" = list(reason = "x")),
    "needs a `type` in the spec type vocabulary"
  )

  # `reason` is required and non-empty.
  malformed(
    list("sort.method" = list(type = "string")),
    "needs a non-empty `reason`"
  )
  malformed(
    list("sort.method" = list(type = "string", reason = "")),
    "needs a non-empty `reason`"
  )

  # The registry itself must be an object, not an array.
  malformed(list("a", "b"), "must be an object keyed by `command.arg`")
})

test_that("native_fallbacks reports a missing registry", {
  root <- withr::local_tempdir()
  withr::local_dir(root)

  expect_error(.native_fallbacks(), "registry not found", fixed = TRUE)
})

test_that("native_spec_from_bin forwards the fallback registry", {
  testthat::local_mocked_bindings(
    run = function(command, args = NULL, ...) {
      if (!identical(args, "--json-usage")) {
        stop("unexpected binary call: ", paste(args, collapse = " "))
      }
      list(status = 0L, stdout = native_usage_text(), stderr = "")
    },
    .package = "processx"
  )

  spec <- .native_spec_from_bin(
    "fake-terrio", keys = "sort", fallbacks = c("sort.method" = "string")
  )
  expect_identical(names(spec$commands), "sort")
  method <- Filter(
    function(a) a$name == "method",
    spec$commands[["sort"]]$input_arguments
  )[[1]]
  expect_identical(method$type, "string")
  expect_identical(method$choices, list("hilbert", "strtree"))

  # Without the registry entry the same document still fails closed.
  expect_error(
    .native_spec_from_bin(
      "fake-terrio", keys = "sort", fallbacks = character()
    ),
    "Unknown native argument type `unknown` for argument `method` in command `sort`.",
    fixed = TRUE
  )
})

test_that("native_spec_from_bin selects leaves via subcommands in document order", {
  doc <- list(
    schema_version = "0.1",
    unstable = TRUE,
    program = "terrio",
    version = "0.6.0",
    command = list(
      name = "terrio",
      path = list("terrio"),
      arguments = list(),
      subcommands = list(
        list(
          name = "vsi",
          path = list("terrio", "vsi"),
          arguments = list(),
          subcommands = list(
            list(
              name = "delete",
              path = list("terrio", "vsi", "delete"),
              arguments = list(),
              subcommands = list()
            )
          )
        ),
        list(
          name = "warp",
          path = list("terrio", "warp"),
          arguments = list(),
          subcommands = list()
        )
      )
    )
  )
  testthat::local_mocked_bindings(
    run = function(command, args = NULL, ...) {
      if (!identical(args, "--json-usage")) {
        stop("unexpected binary call: ", paste(args, collapse = " "))
      }
      list(status = 0L, stdout = jsonlite::toJSON(doc, auto_unbox = TRUE),
           stderr = "")
    },
    .package = "processx"
  )

  spec <- .native_spec_from_bin("fake-terrio", keys = NULL, fallbacks = character())
  # Group parents survive, `_root` never does, and document order is kept.
  expect_identical(names(spec$commands), c("vsi", "vsi delete", "warp"))
  expect_identical(
    vapply(spec$commands[["vsi"]]$subalgorithms, function(s) s$name, character(1)),
    "delete"
  )
  expect_length(spec$commands[["warp"]]$subalgorithms, 0L)
})

test_that("native_spec_from_bin fails clearly on an old binary, no fallback", {
  testthat::local_mocked_bindings(
    run = function(command, args = NULL, ...) {
      list(
        status = 2L, stdout = "",
        stderr = "error: unexpected argument '--json-usage' found\n"
      )
    },
    .package = "processx"
  )

  cnd <- tryCatch(
    .native_spec_from_bin("old-terrio", keys = "warp", fallbacks = character()),
    error = identity
  )
  expect_s3_class(cnd, "error")
  expect_match(conditionMessage(cnd), "exited 2")
  expect_match(conditionMessage(cnd), "unexpected argument '--json-usage'", fixed = TRUE)
  expect_match(conditionMessage(cnd), "TERRIO_USAGE_SOURCE=help", fixed = TRUE)
  expect_null(conditionCall(cnd))
})

test_that("native_spec_from_bin rejects non-JSON output", {
  testthat::local_mocked_bindings(
    run = function(command, args = NULL, ...) {
      list(status = 0L, stdout = "Usage: terrio [OPTIONS] <COMMAND>\n", stderr = "")
    },
    .package = "processx"
  )

  expect_error(
    .native_spec_from_bin("fake-terrio", keys = "warp", fallbacks = character()),
    "did not emit valid JSON"
  )
})

test_that("native_spec_from_bin rejects an unsupported schema_version", {
  doc <- list(
    schema_version = "0.2",
    command = list(
      name = "terrio", path = list("terrio"),
      arguments = list(), subcommands = list()
    )
  )
  testthat::local_mocked_bindings(
    run = function(command, args = NULL, ...) {
      list(status = 0L, stdout = jsonlite::toJSON(doc, auto_unbox = TRUE), stderr = "")
    },
    .package = "processx"
  )

  expect_error(
    .native_spec_from_bin("fake-terrio", keys = NULL, fallbacks = character()),
    "Unsupported `terrio --json-usage` schema_version `0.2`",
    fixed = TRUE
  )
})

test_that("native_spec_from_bin defaults to the loaded registry", {
  testthat::local_mocked_bindings(
    .native_fallbacks = function(path = NULL) c("sort.method" = "string"),
    .package = "terriocli"
  )
  testthat::local_mocked_bindings(
    run = function(command, args = NULL, ...) {
      list(status = 0L, stdout = native_usage_text(), stderr = "")
    },
    .package = "processx"
  )

  spec <- .native_spec_from_bin("fake-terrio", keys = "sort")
  expect_identical(
    spec$commands[["sort"]]$input_arguments[[1]]$name,
    "input"
  )
  method <- Filter(
    function(a) a$name == "method",
    spec$commands[["sort"]]$input_arguments
  )[[1]]
  expect_identical(method$type, "string")
})
