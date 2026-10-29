# Hand-off of terrio outputs to terra (rasters, vectors) and sf (vectors).
# Jobs dispatch on the output arg's geo_type; results and paths dispatch on
# the file extension, because a terrio_result carries no spec.

.raster_exts <- c("tif", "tiff", "vrt", "nc", "img", "asc")
.vector_exts <- c("gpkg", "shp", "fgb", "geojson", "json", "parquet")

# Stop with an install hint when a Suggests package is missing.
.require_pkg <- function(pkg) {
  if (!requireNamespace(pkg, quietly = TRUE)) {
    stop(sprintf("Package '%s' is required. Install it with install.packages(\"%s\").",
                 pkg, pkg), call. = FALSE)
  }
  invisible(TRUE)
}

# "raster" or "vector" from the extension of a path (case-insensitive).
.kind_of <- function(path) {
  ext <- tolower(tools::file_ext(.local_part(path)))
  if (ext %in% .raster_exts) {
    return("raster")
  }
  if (ext %in% .vector_exts) {
    return("vector")
  }
  stop(sprintf("Cannot tell raster from vector for '%s' (extension '%s').",
               path, ext), call. = FALSE)
}

# Positional output arg with the lowest position, from the output bucket
# and then the input_output bucket. NULL when the command has none.
.first_output_arg <- function(usage) {
  outs <- Filter(function(a) isTRUE(a$positional),
                 c(usage$output_arguments, usage$input_output_arguments))
  if (length(outs) == 0L) {
    return(NULL)
  }
  outs[[which.min(vapply(outs, function(a) as.numeric(a$position), numeric(1)))]]
}

# Positional dataset input arg with the lowest position (skips e.g. dem `mode`).
.first_input_arg <- function(usage) {
  ins <- Filter(function(a) isTRUE(a$positional) && identical(a$type, "dataset"),
                usage$input_arguments)
  if (length(ins) == 0L) {
    return(NULL)
  }
  ins[[which.min(vapply(ins, function(a) as.numeric(a$position), numeric(1)))]]
}

# "raster" or "vector" from the job's output geo_type; NA for anything else.
.job_geo_kind <- function(job) {
  out <- .first_output_arg(job$spec)
  geo <- if (is.null(out)) "" else out$geo_type
  switch(geo,
    raster_dataset = "raster",
    vector_dataset = "vector",
    NA_character_
  )
}

# Give a job without an output path a default one in a fresh temp directory.
.set_default_output <- function(job) {
  out <- .first_output_arg(job$spec)
  if (is.null(out) || !is.null(job$args[[out$name]])) {
    return(job)
  }
  inp <- .first_input_arg(job$spec)
  input <- if (is.null(inp)) NULL else job$args[[inp$name]]
  if (is.null(input)) {
    stop("Cannot pick a default output path: the job has no input to name it after.",
         call. = FALSE)
  }
  dir <- tempfile("terrio_")
  dir.create(dir, recursive = TRUE)
  job$args[[out$name]] <- .default_output_path(job$spec, as.character(input)[1], dir)
  job
}

# First output path of a result. Stops on dry runs and on runs with no outputs.
.result_path <- function(res) {
  if (is.na(res$status)) {
    stop("This was a dry run: nothing was written, so there is no output to read.",
         call. = FALSE)
  }
  if (length(res$outputs) == 0L) {
    stop("The command wrote no dataset outputs.", call. = FALSE)
  }
  res$outputs[[1]]
}

.read_terra <- function(path, kind) {
  .require_pkg("terra")
  if (identical(kind, "raster")) terra::rast(path) else terra::vect(path)
}

.read_sf <- function(path, kind) {
  .require_pkg("sf")
  if (identical(kind, "raster")) {
    stop(sprintf("as_sf() needs a vector dataset; '%s' is a raster.", path), call. = FALSE)
  }
  sf::st_read(path, quiet = TRUE)
}

#' Read a terrio Output with terra
#'
#' Reads a raster as `terra::rast()` and a vector as `terra::vect()`. Given a
#' `terrio_job`, the job runs first; with no output path set, a default is
#' written to a fresh temporary directory.
#'
#' @param x A `terrio_result`, `terrio_job`, file path, or any object that
#'   [terrio_run()] accepts. Results and paths use the file extension; jobs use
#'   the output argument's geo_type.
#' @param ... Passed to [terrio_run()] for jobs and other objects.
#'
#' @return A `SpatRaster` or `SpatVector`.
#' @export
as_terra <- function(x, ...) {
  UseMethod("as_terra")
}

#' @rdname as_terra
#' @export
as_terra.default <- function(x, ...) {
  res <- terrio_run(x, ...)
  if (!inherits(res, "terrio_result")) {
    stop("terrio_run() did not return a terrio_result; cannot hand off to terra.",
         call. = FALSE)
  }
  as_terra(res, ...)
}

#' @rdname as_terra
#' @export
as_terra.terrio_job <- function(x, ...) {
  .require_pkg("terra")
  kind <- .job_geo_kind(x)
  job <- .set_default_output(x)
  res <- terrio_run(job, ...)
  path <- .result_path(res)
  if (is.na(kind)) {
    kind <- .kind_of(path)
  }
  .read_terra(path, kind)
}

#' @rdname as_terra
#' @export
as_terra.terrio_result <- function(x, ...) {
  path <- .result_path(x)
  .read_terra(path, .kind_of(path))
}

#' @rdname as_terra
#' @export
as_terra.character <- function(x, ...) {
  if (length(x) != 1L || is.na(x)) {
    stop("as_terra() needs a single file path.", call. = FALSE)
  }
  .read_terra(x, .kind_of(x))
}

#' Read a terrio Output with sf
#'
#' Reads a vector with `sf::st_read(quiet = TRUE)`. Rasters are an error.
#' Given a `terrio_job`, the job runs first; with no output path set, a default
#' is written to a fresh temporary directory.
#'
#' @param x A `terrio_result`, `terrio_job`, file path, or any object that
#'   [terrio_run()] accepts.
#' @param ... Passed to [terrio_run()] for jobs and other objects.
#'
#' @return An `sf` object.
#' @export
as_sf <- function(x, ...) {
  UseMethod("as_sf")
}

#' @rdname as_sf
#' @export
as_sf.default <- function(x, ...) {
  res <- terrio_run(x, ...)
  if (!inherits(res, "terrio_result")) {
    stop("terrio_run() did not return a terrio_result; cannot hand off to sf.",
         call. = FALSE)
  }
  as_sf(res, ...)
}

#' @rdname as_sf
#' @export
as_sf.terrio_job <- function(x, ...) {
  .require_pkg("sf")
  if (identical(.job_geo_kind(x), "raster")) {
    stop("as_sf() needs a vector dataset; this job's output is a raster.", call. = FALSE)
  }
  job <- .set_default_output(x)
  res <- terrio_run(job, ...)
  path <- .result_path(res)
  .read_sf(path, .kind_of(path))
}

#' @rdname as_sf
#' @export
as_sf.terrio_result <- function(x, ...) {
  path <- .result_path(x)
  .read_sf(path, .kind_of(path))
}

#' @rdname as_sf
#' @export
as_sf.character <- function(x, ...) {
  if (length(x) != 1L || is.na(x)) {
    stop("as_sf() needs a single file path.", call. = FALSE)
  }
  .read_sf(x, .kind_of(x))
}
