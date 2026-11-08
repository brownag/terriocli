# Create an executable file at `dir/name` and return its path.
make_exe <- function(dir = tempfile("exe"), name = "terrio") {
  dir.create(dir, showWarnings = FALSE, recursive = TRUE)
  path <- file.path(dir, name)
  file.create(path)
  Sys.chmod(path, "0755")
  path
}

# Clear TERRIO_BIN and the option, then mock PATH lookup and the cache dir.
# `which` is the value `.which()` returns; `cache` is the cache root.
isolate_bin <- function(which = "", cache = tempfile("cache"),
                        env = parent.frame()) {
  withr::local_envvar(TERRIO_BIN = NA, .local_envir = env)
  withr::local_options(terriocli.terrio_bin = NULL, .local_envir = env)
  testthat::local_mocked_bindings(
    .which = function(x) which,
    .terrio_cache_dir = function() cache,
    .env = env
  )
  invisible(NULL)
}

# A cache root that contains an executable at bin/terrio.
cache_with_exe <- function() {
  root <- tempfile("cache")
  make_exe(file.path(root, "bin"))
  root
}

test_that("option wins over env, PATH and cache", {
  opt <- make_exe()
  isolate_bin(which = make_exe(), cache = cache_with_exe())
  withr::local_envvar(TERRIO_BIN = make_exe())
  withr::local_options(terriocli.terrio_bin = opt)
  expect_identical(terrio_bin(), opt)
})

test_that("env wins over PATH and cache", {
  env_bin <- make_exe()
  isolate_bin(which = make_exe(), cache = cache_with_exe())
  withr::local_envvar(TERRIO_BIN = env_bin)
  expect_identical(terrio_bin(), env_bin)
})

test_that("PATH wins over cache", {
  wh <- make_exe()
  isolate_bin(which = wh, cache = cache_with_exe())
  expect_identical(terrio_bin(), wh)
})

test_that("cache dir is used when nothing else is set", {
  cache <- cache_with_exe()
  isolate_bin(which = "", cache = cache)
  expect_identical(terrio_bin(), file.path(cache, "bin", "terrio"))
})

test_that("a configured path that does not exist falls through", {
  env_bin <- make_exe()
  isolate_bin(which = "", cache = tempfile("empty"))
  withr::local_options(terriocli.terrio_bin = file.path(tempdir(), "missing-terrio"))
  withr::local_envvar(TERRIO_BIN = env_bin)
  expect_identical(terrio_bin(), env_bin)
})

test_that("a non-executable file is skipped", {
  dir <- tempfile("noexec")
  dir.create(dir)
  not_exec <- file.path(dir, "terrio")
  file.create(not_exec)
  Sys.chmod(not_exec, "0644")
  wh <- make_exe()
  isolate_bin(which = wh, cache = tempfile("empty"))
  withr::local_options(terriocli.terrio_bin = not_exec)
  expect_identical(terrio_bin(), wh)
})

test_that("empty strings are treated as unset", {
  wh <- make_exe()
  isolate_bin(which = wh, cache = tempfile("empty"))
  withr::local_envvar(TERRIO_BIN = "")
  expect_identical(terrio_bin(), wh)
})

test_that("required = FALSE returns NULL when nothing is found", {
  isolate_bin(which = "", cache = tempfile("empty"))
  expect_null(terrio_bin(required = FALSE))
})

test_that("required = TRUE errors and names terrio_install()", {
  isolate_bin(which = "", cache = tempfile("empty"))
  expect_error(terrio_bin(), "terrio_install()", fixed = TRUE)
})

# Mock processx::run with a fixed status and stdout. Returns a counter env.
mock_run <- function(stdout = "terrio 0.5.0\n", status = 0,
                     env = parent.frame()) {
  counter <- new.env(parent = emptyenv())
  counter$n <- 0L
  testthat::local_mocked_bindings(
    run = function(command, args = NULL, ...) {
      counter$n <- counter$n + 1L
      list(status = status, stdout = stdout, stderr = "")
    },
    .package = "processx",
    .env = env
  )
  counter
}

test_that("terrio_version parses 'terrio 0.5.0'", {
  mock_run("terrio 0.5.0\n")
  bin <- tempfile("bin-parse")
  expect_equal(terrio_version(bin), numeric_version("0.5.0"))
})

test_that("terrio_version errors on non-zero status", {
  mock_run("", status = 2)
  bin <- tempfile("bin-status")
  expect_error(terrio_version(bin), "exited with status 2", fixed = TRUE)
})

test_that("terrio_version errors on unparseable output", {
  mock_run("no version here\n")
  bin <- tempfile("bin-garbage")
  expect_error(terrio_version(bin), "Could not parse a version")
})

test_that("terrio_version caches per path", {
  counter <- mock_run("terrio 0.5.0\n")
  bin <- tempfile("bin-cache")
  terrio_version(bin)
  terrio_version(bin)
  expect_identical(counter$n, 1L)
})

test_that("terrio_check_version warns on major.minor mismatch", {
  mock_run("terrio 0.4.2\n")
  withr::local_options(terriocli.terrio_bin = make_exe())
  expect_warning(
    res <- terrio_check_version("0.5.0"),
    "major.minor mismatch"
  )
  expect_equal(res, numeric_version("0.4.2"))
})

test_that("terrio_check_version is silent on patch-only differences", {
  mock_run("terrio 0.5.1\n")
  withr::local_options(terriocli.terrio_bin = make_exe())
  expect_no_warning(terrio_check_version("0.5.0"))
})

test_that("terrio_check_version without a minimum or spec returns invisibly", {
  mock_run("terrio 0.5.0\n")
  withr::local_options(
    terriocli.terrio_bin = make_exe(),
    terriocli.spec_path = tempfile(fileext = ".json")
  )
  expect_no_warning(expect_invisible(terrio_check_version()))
})

test_that("terrio_check_version defaults to the spec's terrio_version", {
  mock_run("terrio 0.4.0\n")
  spec <- withr::local_tempfile(fileext = ".json")
  jsonlite::write_json(fixture_spec(), spec, auto_unbox = TRUE, null = "null")
  withr::local_options(terriocli.terrio_bin = make_exe(), terriocli.spec_path = spec)
  expect_warning(terrio_check_version(), "major.minor mismatch")
})

test_that("terrio_check_version passes bin through to terrio_version", {
  recorded <- new.env(parent = emptyenv())
  testthat::local_mocked_bindings(
    terrio_version = function(bin = terrio_bin()) {
      recorded$bin <- bin
      numeric_version("0.5.0")
    }
  )
  terrio_check_version("0.5.0", bin = "/x/terrio")
  expect_identical(recorded$bin, "/x/terrio")
})

test_that("terrio_check_version warns on mismatch for a given bin", {
  testthat::local_mocked_bindings(
    terrio_version = function(bin = terrio_bin()) numeric_version("0.4.2")
  )
  expect_warning(
    terrio_check_version("0.5.0", bin = "/x/terrio"),
    "major.minor mismatch"
  )
})

test_that("terrio_check_version defaults bin to terrio_bin()", {
  recorded <- new.env(parent = emptyenv())
  bin <- make_exe()
  withr::local_options(
    terriocli.terrio_bin = bin,
    terriocli.spec_path = tempfile(fileext = ".json")
  )
  testthat::local_mocked_bindings(
    terrio_version = function(bin = terrio_bin()) {
      recorded$bin <- bin
      numeric_version("0.5.0")
    }
  )
  terrio_check_version()
  expect_identical(recorded$bin, bin)
})

test_that("integration: pinned terrio reports >= 0.5.0", {
  skip_if_no_terrio()
  withr::local_options(terriocli.terrio_bin = NULL)
  expect_true(terrio_version() >= "0.5.0")
})
