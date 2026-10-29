test_that(".terrio_triple maps the six release targets", {
  expect_identical(
    .terrio_triple(list(sysname = "Linux", machine = "x86_64")),
    list(triple = "x86_64-unknown-linux-musl", ext = ".tar.gz")
  )
  expect_identical(
    .terrio_triple(list(sysname = "Linux", machine = "aarch64")),
    list(triple = "aarch64-unknown-linux-musl", ext = ".tar.gz")
  )
  expect_identical(
    .terrio_triple(list(sysname = "Darwin", machine = "x86_64")),
    list(triple = "x86_64-apple-darwin", ext = ".tar.gz")
  )
  expect_identical(
    .terrio_triple(list(sysname = "Darwin", machine = "arm64")),
    list(triple = "aarch64-apple-darwin", ext = ".tar.gz")
  )
  expect_identical(
    .terrio_triple(list(sysname = "Windows", machine = "x86-64")),
    list(triple = "x86_64-pc-windows-msvc", ext = ".zip")
  )
  expect_identical(
    .terrio_triple(list(sysname = "Windows", machine = "ARM64")),
    list(triple = "aarch64-pc-windows-msvc", ext = ".zip")
  )
})

test_that(".terrio_triple errors on unsupported OS and architecture", {
  expect_error(
    .terrio_triple(list(sysname = "SunOS", machine = "x86_64")),
    "Unsupported operating system"
  )
  expect_error(
    .terrio_triple(list(sysname = "Linux", machine = "ppc64le")),
    "Unsupported architecture"
  )
})

test_that(".verify_sha256 accepts a matching checksum", {
  file <- withr::local_tempfile()
  writeLines("payload", file)
  sha_file <- withr::local_tempfile()
  writeLines(paste(digest::digest(file = file, algo = "sha256"), basename(file)), sha_file)
  expect_no_error(.verify_sha256(file, sha_file))
  expect_true(file.exists(file))
})

test_that(".verify_sha256 errors and deletes both files on mismatch", {
  file <- withr::local_tempfile()
  writeLines("payload", file)
  sha_file <- withr::local_tempfile()
  writeLines(paste(strrep("0", 64), basename(file)), sha_file)
  expect_error(.verify_sha256(file, sha_file), "checksum mismatch")
  expect_false(file.exists(file))
  expect_false(file.exists(sha_file))
})

test_that(".latest_version strips the leading v from the release tag", {
  testthat::local_mocked_bindings(
    fromJSON = function(...) list(tag_name = "v0.5.0"),
    .package = "jsonlite"
  )
  expect_identical(.latest_version(), "0.5.0")
})

# Build a release-shaped tarball: one top-level dir holding the binary and licenses.
make_fake_release <- function(name, env = parent.frame()) {
  root <- withr::local_tempdir(.local_envir = env)
  dir <- file.path(root, name)
  dir.create(dir)
  writeLines("#!/bin/sh", file.path(dir, "terrio"))
  for (f in c("LICENSE", "NOTICE", "LICENSE-THIRD-PARTY.md", "README.md")) {
    writeLines(f, file.path(dir, f))
  }
  archive <- file.path(root, paste0(name, ".tar.gz"))
  withr::with_dir(root, {
    utils::tar(archive, files = name, compression = "gzip", tar = "internal")
  })
  archive
}

linux_sys <- list(sysname = "Linux", machine = "x86_64")
linux_name <- "terrio-cli-v0.5.0-x86_64-unknown-linux-musl"

# Serve `archive` for the archive URL and a matching (or given) .sha256 file.
mock_release_download <- function(archive, sha = NULL, env = parent.frame()) {
  if (is.null(sha)) {
    sha <- digest::digest(file = archive, algo = "sha256")
  }
  testthat::local_mocked_bindings(
    .sys_info = function() linux_sys,
    .download = function(url, destfile) {
      if (endsWith(url, ".sha256")) {
        writeLines(paste(sha, basename(archive)), destfile)
      } else {
        file.copy(archive, destfile, overwrite = TRUE)
      }
      invisible(destfile)
    },
    .env = env
  )
  invisible(NULL)
}

test_that("release install verifies, copies binary and licenses, and makes binary executable", {
  skip_on_os("windows")
  dest <- withr::local_tempdir()
  archive <- make_fake_release(linux_name)
  mock_release_download(archive)

  bin <- suppressMessages(terrio_install("0.5.0", method = "release", dest = dest))

  expect_identical(bin, file.path(dest, "bin", "terrio"))
  expect_true(file.exists(bin))
  expect_identical(unname(file.access(bin, 1)), 0L)
  expect_true(all(file.exists(file.path(
    dest, "licenses", c("LICENSE", "NOTICE", "LICENSE-THIRD-PARTY.md")
  ))))
  expect_false(file.exists(file.path(dest, "licenses", "README.md")))
})

test_that("sha mismatch errors and removes the downloaded files", {
  dest <- withr::local_tempdir()
  archive <- make_fake_release(linux_name)
  seen <- character()
  testthat::local_mocked_bindings(
    .sys_info = function() linux_sys,
    .download = function(url, destfile) {
      seen <<- c(seen, destfile)
      if (endsWith(url, ".sha256")) {
        writeLines(paste(strrep("0", 64), basename(archive)), destfile)
      } else {
        file.copy(archive, destfile, overwrite = TRUE)
      }
      invisible(destfile)
    },
    .extract = function(archive, exdir) stop("should not extract")
  )
  expect_error(
    suppressMessages(terrio_install("0.5.0", method = "release", dest = dest)),
    "checksum mismatch"
  )
  expect_length(seen, 2L)
  expect_false(any(file.exists(seen)))
  expect_false(file.exists(file.path(dest, "bin", "terrio")))
})

# Mock processx::run and record each call's command and args.
mock_processx_run <- function(env = parent.frame()) {
  rec <- new.env(parent = emptyenv())
  rec$calls <- list()
  testthat::local_mocked_bindings(
    run = function(command, args = character(), ...) {
      rec$calls[[length(rec$calls) + 1L]] <- list(command = command, args = args)
      list(status = 0L)
    },
    .package = "processx",
    .env = env
  )
  rec
}

test_that("cargo install passes --rev <ref> and the install root", {
  dest <- withr::local_tempdir()
  rec <- mock_processx_run()

  bin <- suppressMessages(
    terrio_install("0.5.0", method = "cargo", ref = "abc123", dest = dest)
  )

  call <- rec$calls[[1]]
  expect_identical(call$command, "cargo")
  expect_identical(call$args[1:3], c("install", "--git", "https://github.com/opengeos/terrio"))
  expect_identical(call$args[which(call$args == "--rev") + 1L], "abc123")
  expect_false("--tag" %in% call$args)
  expect_identical(call$args[which(call$args == "--root") + 1L], dest)
  expect_identical(tail(call$args, 1L), "terrio-cli")
  expect_identical(bin, file.path(dest, "bin", .terrio_exe_name()))
})

test_that("cargo install uses --tag v<version> when no ref is given", {
  rec <- mock_processx_run()
  dest <- withr::local_tempdir()

  suppressMessages(terrio_install("0.5.0", method = "cargo", dest = dest))

  args <- rec$calls[[1]]$args
  expect_identical(args[which(args == "--tag") + 1L], "v0.5.0")
  expect_false("--rev" %in% args)
})

test_that("cargo install for latest passes neither --rev nor --tag", {
  rec <- mock_processx_run()
  dest <- withr::local_tempdir()

  suppressMessages(terrio_install("latest", method = "cargo", dest = dest))

  args <- rec$calls[[1]]$args
  expect_false("--rev" %in% args)
  expect_false("--tag" %in% args)
})

# Mock the reticulate venv calls and record the package specs requested.
mock_reticulate <- function(env = parent.frame()) {
  rec <- new.env(parent = emptyenv())
  rec$specs <- character()
  testthat::local_mocked_bindings(
    virtualenv_create = function(envname, ...) envname,
    virtualenv_install = function(envname, packages, ...) {
      rec$specs <- c(rec$specs, packages)
      invisible(NULL)
    },
    .package = "reticulate",
    .env = env
  )
  rec
}

test_that("pip install pins terrio==<version> in a venv and sets the session option", {
  skip_if_not_installed("reticulate")
  dest <- withr::local_tempdir()
  withr::local_options(terriocli.terrio_bin = NULL)
  rec <- mock_reticulate()

  bin <- suppressMessages(terrio_install("0.5.0", method = "pip", dest = dest))

  expect_identical(rec$specs, "terrio==0.5.0")
  expect_identical(bin, .pip_bin_path(dest))
  expect_identical(getOption("terriocli.terrio_bin"), bin)
  expect_false(file.exists(file.path(dest, "bin", .terrio_exe_name())))
})

test_that("pip install for latest requests unpinned terrio", {
  skip_if_not_installed("reticulate")
  dest <- withr::local_tempdir()
  withr::local_options(terriocli.terrio_bin = NULL)
  rec <- mock_reticulate()

  suppressMessages(terrio_install("latest", method = "pip", dest = dest))

  expect_identical(rec$specs, "terrio")
})

test_that("an existing binary is kept unless force is TRUE", {
  dest <- withr::local_tempdir()
  bin <- file.path(dest, "bin", .terrio_exe_name())
  dir.create(dirname(bin), recursive = TRUE)
  file.create(bin)
  rec <- mock_processx_run()

  expect_message(
    res <- terrio_install("0.5.0", method = "cargo", dest = dest),
    "already installed"
  )
  expect_identical(res, bin)
  expect_length(rec$calls, 0L)

  suppressMessages(terrio_install("0.5.0", method = "cargo", dest = dest, force = TRUE))
  expect_length(rec$calls, 1L)
})

test_that("pip install warns that ref is ignored", {
  skip_if_not_installed("reticulate")
  dest <- withr::local_tempdir()
  withr::local_options(terriocli.terrio_bin = NULL)
  mock_reticulate()

  expect_warning(
    suppressMessages(terrio_install("0.5.0", method = "pip", ref = "abc", dest = dest)),
    "only used when method"
  )
})
