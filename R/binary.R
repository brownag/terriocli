# Internal wrapper so tests can mock PATH lookup.
.which <- function(x) Sys.which(x)

# Package-level cache for version lookups, keyed by normalized binary path.
.terrio_state <- new.env(parent = emptyenv())
.terrio_state$versions <- list()

.terrio_cache_dir <- function() {
  tools::R_user_dir("terriocli", "cache")
}

.terrio_exe_name <- function() {
  if (.Platform$OS.type == "windows") "terrio.exe" else "terrio"
}

.is_executable <- function(path) {
  nzchar(path) &&
    file.exists(path) &&
    !dir.exists(path) &&
    file.access(path, 1) == 0
}

#' Locate the terrio binary
#'
#' Searches, in order: the option `terriocli.terrio_bin`, the environment
#' variable `TERRIO_BIN`, the `terrio` found on `PATH`, and finally
#' `bin/terrio` (`terrio.exe` on Windows) under the terriocli cache directory.
#' The first candidate that exists and is executable wins.
#'
#' @param required If `TRUE` (default), an error is raised when no binary is
#'   found. If `FALSE`, `NULL` is returned instead.
#'
#' @return The path to the terrio executable, or `NULL` when `required = FALSE`
#'   and no binary is found.
#'
#' @export
terrio_bin <- function(required = TRUE) {
  candidates <- c(
    getOption("terriocli.terrio_bin"),
    Sys.getenv("TERRIO_BIN", unset = ""),
    .which("terrio"),
    file.path(.terrio_cache_dir(), "bin", .terrio_exe_name())
  )
  candidates <- candidates[nzchar(candidates)]

  for (candidate in candidates) {
    if (.is_executable(candidate)) {
      return(candidate)
    }
  }

  if (!required) {
    return(NULL)
  }
  stop(
    "terrio binary not found; run terrio_install() or set TERRIO_BIN",
    call. = FALSE
  )
}

#' Get the version of the terrio binary
#'
#' Runs `terrio --version` and parses the version number. Results are cached
#' per normalized binary path for the rest of the session.
#'
#' @param bin Path to the terrio executable. Defaults to [terrio_bin()].
#'
#' @return A `numeric_version`, for example `numeric_version("0.5.0")`.
#'
#' @export
terrio_version <- function(bin = terrio_bin()) {
  key <- normalizePath(bin, mustWork = FALSE)
  cached <- .terrio_state$versions[[key]]
  if (!is.null(cached)) {
    return(cached)
  }

  res <- processx::run(bin, "--version", error_on_status = FALSE)
  if (res$status != 0) {
    stop(
      sprintf("`%s --version` exited with status %d", bin, res$status),
      call. = FALSE
    )
  }

  match <- regmatches(
    res$stdout,
    regexpr("[0-9]+\\.[0-9]+(\\.[0-9]+)*", res$stdout)
  )
  if (length(match) == 0) {
    stop(
      sprintf("Could not parse a version from `%s --version`", bin),
      call. = FALSE
    )
  }

  version <- numeric_version(match[1])
  .terrio_state$versions[[key]] <- version
  version
}

#' Check the terrio binary version
#'
#' Warns when the binary's major.minor version differs from `minimum`'s
#' major.minor version. Patch-level differences are ignored.
#'
#' @param minimum Version to compare against, as a string or
#'   `numeric_version`. Defaults to the `terrio_version` recorded in the spec
#'   metadata, if the spec registry is available. If neither is available, no
#'   comparison is made.
#'
#' @param bin Path to the terrio executable to inspect. Defaults to
#'   [terrio_bin()].
#'
#' @return The binary version, invisibly.
#'
#' @export
terrio_check_version <- function(minimum = NULL, bin = terrio_bin()) {
  current <- terrio_version(bin)

  if (is.null(minimum)) {
    minimum <- tryCatch(.terrio_spec_meta()$terrio_version, error = function(e) NULL)
  }

  if (!is.null(minimum)) {
    want <- numeric_version(as.character(minimum))
    major_minor <- function(v) unlist(v)[1:2]
    if (!identical(major_minor(current), major_minor(want))) {
      warning(
        sprintf(
          "terrio version %s differs from expected %s (major.minor mismatch)",
          format(current), format(want)
        ),
        call. = FALSE
      )
    }
  }

  invisible(current)
}
