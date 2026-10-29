# Thin wrappers so tests can mock the platform, network and archive steps.
.sys_info <- function() Sys.info()

.download <- function(url, destfile) {
  utils::download.file(url, destfile, mode = "wb", quiet = TRUE)
  invisible(destfile)
}

.extract <- function(archive, exdir) {
  if (grepl("\\.zip$", archive)) {
    utils::unzip(archive, exdir = exdir)
  } else {
    utils::untar(archive, exdir = exdir)
  }
  invisible(exdir)
}

# Map a Sys.info()-like list to the release target triple and archive suffix.
.terrio_triple <- function(sysinfo = .sys_info()) {
  sys <- sysinfo[["sysname"]]
  machine <- sysinfo[["machine"]]

  if (identical(sys, "Linux")) {
    suffix <- "unknown-linux-musl"
    ext <- ".tar.gz"
  } else if (identical(sys, "Darwin")) {
    suffix <- "apple-darwin"
    ext <- ".tar.gz"
  } else if (identical(sys, "Windows")) {
    suffix <- "pc-windows-msvc"
    ext <- ".zip"
  } else {
    stop(sprintf("Unsupported operating system '%s'", sys), call. = FALSE)
  }

  if (grepl("^(x86_64|x86-64|AMD64)$", machine, ignore.case = TRUE)) {
    arch <- "x86_64"
  } else if (grepl("^(arm64|aarch64)$", machine, ignore.case = TRUE)) {
    arch <- "aarch64"
  } else {
    stop(sprintf("Unsupported architecture '%s'", machine), call. = FALSE)
  }

  list(triple = paste0(arch, "-", suffix), ext = ext)
}

# Resolve the newest release version (without the leading "v").
.latest_version <- function() {
  tag <- jsonlite::fromJSON(
    "https://api.github.com/repos/opengeos/terrio/releases/latest"
  )$tag_name
  sub("^v", "", tag)
}

# Compare the file's sha256 with the first token of a `sha256sum` style file.
# On mismatch, both files are deleted before the error is raised.
.verify_sha256 <- function(file, sha_file) {
  first <- trimws(readLines(sha_file, warn = FALSE)[1])
  expected <- tolower(sub("\\s.*$", "", first))
  actual <- digest::digest(file = file, algo = "sha256")
  if (!identical(expected, actual)) {
    unlink(c(file, sha_file))
    stop(sprintf("checksum mismatch for %s", basename(file)), call. = FALSE)
  }
  invisible(TRUE)
}

# Download, verify and unpack a release archive into `dest`.
# Returns the installed binary path and the resolved version.
.install_release <- function(version, dest) {
  if (identical(version, "latest")) {
    version <- .latest_version()
  }
  target <- .terrio_triple()
  name <- sprintf("terrio-cli-v%s-%s", version, target$triple)
  base <- sprintf("https://github.com/opengeos/terrio/releases/download/v%s/", version)

  work <- tempfile("terrio-install-")
  dir.create(work)
  on.exit(unlink(work, recursive = TRUE), add = TRUE)

  archive <- file.path(work, paste0(name, target$ext))
  sha_file <- paste0(archive, ".sha256")
  .download(paste0(base, basename(archive)), archive)
  .download(paste0(base, basename(sha_file)), sha_file)
  .verify_sha256(archive, sha_file)

  exdir <- file.path(work, "unpacked")
  .extract(archive, exdir)
  src <- file.path(exdir, name)

  exe <- .terrio_exe_name()
  if (!file.exists(file.path(src, exe))) {
    stop(sprintf("release archive %s does not contain %s", name, exe), call. = FALSE)
  }

  bin_dir <- file.path(dest, "bin")
  lic_dir <- file.path(dest, "licenses")
  dir.create(bin_dir, recursive = TRUE, showWarnings = FALSE)
  dir.create(lic_dir, recursive = TRUE, showWarnings = FALSE)

  bin <- file.path(bin_dir, exe)
  file.copy(file.path(src, exe), bin, overwrite = TRUE)
  Sys.chmod(bin, "0755")
  file.copy(
    file.path(src, c("LICENSE", "NOTICE", "LICENSE-THIRD-PARTY.md")),
    lic_dir,
    overwrite = TRUE
  )

  list(path = bin, version = version)
}

# Build terrio from the git repository with cargo into `dest`.
.install_cargo <- function(version, ref, dest) {
  processx::run("cargo", c(
    "install", "--git", "https://github.com/opengeos/terrio",
    if (!is.null(ref)) {
      c("--rev", ref)
    } else if (version != "latest") {
      c("--tag", paste0("v", version))
    },
    "--root", dest, "terrio-cli"
  ))
  label <- if (is.null(ref)) version else ref
  list(path = file.path(dest, "bin", .terrio_exe_name()), version = label)
}

# Create a venv under `dest` and pip install terrio into it.
.install_pip <- function(version, dest) {
  venv <- file.path(dest, "venv")
  env <- reticulate::virtualenv_create(venv)
  reticulate::virtualenv_install(
    env,
    if (version == "latest") "terrio" else paste0("terrio==", version)
  )
  list(path = .pip_bin_path(dest), version = version)
}

# The console script is a Python entry point, so it is used in place, not copied.
.pip_bin_path <- function(dest) {
  venv <- file.path(dest, "venv")
  if (.Platform$OS.type == "windows") {
    file.path(venv, "Scripts", "terrio.exe")
  } else {
    file.path(venv, "bin", "terrio")
  }
}

# Point this session at a pip-installed binary and explain how to persist it.
.use_pip_bin <- function(bin) {
  options(terriocli.terrio_bin = bin)
  message(
    "terrio is available for this session via options(terriocli.terrio_bin).\n",
    "To persist it, add to ~/.Rprofile:\n",
    sprintf("  options(terriocli.terrio_bin = \"%s\")\n", bin),
    "or set the environment variable TERRIO_BIN to that path."
  )
  invisible(bin)
}

#' Install the terrio binary
#'
#' Installs terrio from a GitHub release (`method = "release"`, checksum
#' verified), with `cargo install` from the git repository (`"cargo"`), or
#' into a Python virtual environment with pip (`"pip"`). Nothing runs when
#' the package loads.
#'
#' Release and cargo installs place the binary at `dest/bin/terrio`
#' (`terrio.exe` on Windows); release installs also copy the license files to
#' `dest/licenses/`. The pip console script stays in its venv. For pip, the
#' session option `terriocli.terrio_bin` is set to it, and a message explains
#' how to persist it in `.Rprofile` or the `TERRIO_BIN` environment variable.
#'
#' @param version Release version such as `"0.5.0"` (a leading `v` is
#'   removed), or `"latest"` (the default).
#' @param method Install method: `"release"` (default), `"cargo"` or `"pip"`.
#' @param ref For `method = "cargo"`, a git revision passed as `--rev`.
#'   Ignored, with a warning, for other methods.
#' @param dest Installation root. Defaults to the terriocli cache directory.
#' @param force If `TRUE`, reinstall even when the binary already exists.
#'   Otherwise an existing binary is kept.
#'
#' @return The path to the installed binary, invisibly.
#'
#' @export
terrio_install <- function(version = "latest",
                           method = c("release", "cargo", "pip"),
                           ref = NULL,
                           dest = .terrio_cache_dir(),
                           force = FALSE) {
  method <- match.arg(method)
  if (!identical(version, "latest")) {
    version <- sub("^v", "", version)
  }
  if (!is.null(ref) && method != "cargo") {
    warning("`ref` is only used when method = \"cargo\"", call. = FALSE)
  }

  target <- if (method == "pip") {
    .pip_bin_path(dest)
  } else {
    file.path(dest, "bin", .terrio_exe_name())
  }

  if (file.exists(target) && !force) {
    message(sprintf(
      "terrio is already installed at %s (use force = TRUE to reinstall)", target
    ))
    res <- list(path = target, version = NA_character_)
  } else {
    res <- switch(
      method,
      release = .install_release(version, dest),
      cargo = .install_cargo(version, ref, dest),
      pip = .install_pip(version, dest)
    )
    message(sprintf("Installed terrio %s to %s", res$version, res$path))
  }

  if (method == "pip") {
    .use_pip_bin(res$path)
  }
  invisible(res$path)
}
