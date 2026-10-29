# .gdalg.json export: maps terrio pipeline steps onto GDAL 3.11 pipeline steps
# through inst/specs/gdal_step_map.json. Anything unmapped is an error, never a
# silent drop. Output is streamed (read ! steps, no write step).

.gdalg_env <- new.env(parent = emptyenv())

# The step map, cached per file path.
.gdalg_step_map <- function() {
  path <- system.file("specs", "gdal_step_map.json", package = "terriocli")
  if (!nzchar(path)) {
    stop("gdal_step_map.json not found in the terriocli installation.", call. = FALSE)
  }
  if (!is.null(.gdalg_env$path) && identical(.gdalg_env$path, path)) {
    return(.gdalg_env$map)
  }
  map <- jsonlite::read_json(path, simplifyVector = FALSE)
  .gdalg_env$path <- path
  .gdalg_env$map <- map
  map
}

.gdalg_error <- function(msg) {
  stop(errorCondition(msg, class = "terriocli_gdalg_error"))
}

# The source of a pipeline: lowest-position positional input of type dataset.
.gdalg_source_arg <- function(usage) {
  ins <- Filter(function(a) isTRUE(a$positional) && identical(a$type, "dataset"),
                usage$input_arguments)
  if (length(ins) == 0L) {
    return(NULL)
  }
  ins[[which.min(vapply(ins, function(a) as.numeric(a$position), numeric(1)))]]
}

# Tokens for one supplied argument, given its map value (a flag, "@positional",
# or NULL). Booleans emit the flag only when TRUE. Values are comma-joined.
.gdalg_arg_tokens <- function(flag, value, name, command) {
  vals <- .format_values(value)
  if (identical(flag, "@positional")) {
    return(vals)
  }
  if (is.logical(value)) {
    if (length(value) != 1L || is.na(value)) {
      .gdalg_error(sprintf("Argument '%s' of 'terrio %s' must be TRUE or FALSE.", name, command))
    }
    return(if (value) flag else character())
  }
  c(flag, paste(vals, collapse = ","))
}

# Builds the GDAL steps for one terrio job from its usage, supplied args and
# map entry. Returns a list of list(pipeline = , tokens = ), one per emitted
# step, in declared order. A step is emitted when it is `always` or when one of
# its args is supplied.
.gdalg_job_steps <- function(command, usage, args, entry) {
  args <- as.list(args)
  skip <- c(
    if (!is.null(.gdalg_source_arg(usage))) .gdalg_source_arg(usage)$name,
    vapply(c(usage$output_arguments, usage$input_output_arguments),
           function(a) a$name, character(1))
  )
  if (!is.null(entry$modes)) {
    if (is.null(args$mode)) {
      .gdalg_error(sprintf("'terrio %s' needs a mode to choose a GDAL step.", command))
    }
    mode <- tolower(as.character(args$mode)[1])
    entry <- entry$modes[[mode]]
    if (is.null(entry)) {
      .gdalg_error(sprintf("'terrio %s' mode '%s' has no GDAL 3.11 pipeline step.",
                           command, mode))
    }
    skip <- c(skip, "mode")
  }
  args <- args[setdiff(names(args), skip)]

  mapped <- unique(unlist(lapply(entry$steps, function(s) names(s$args)), use.names = FALSE))
  bad <- setdiff(names(args), mapped)
  if (length(bad) > 0L) {
    .gdalg_error(sprintf("'terrio %s' argument '%s' has no GDAL 3.11 pipeline mapping.",
                         command, bad[1]))
  }

  out <- list()
  for (s in entry$steps) {
    use <- intersect(names(s$args), names(args))
    if (!isTRUE(s$always) && length(use) == 0L) {
      next
    }
    tokens <- c(
      strsplit(s$gdal_step, " ", fixed = TRUE)[[1]],
      unlist(lapply(use, function(n) {
        .gdalg_arg_tokens(s$args[[n]], args[[n]], n, command)
      }), use.names = FALSE)
    )
    out[[length(out) + 1L]] <- list(pipeline = s$pipeline, tokens = as.character(tokens))
  }
  out
}

# One pipeline type for all emitted steps.
.gdalg_pipeline_type <- function(pipelines) {
  if (length(pipelines) == 0L) {
    .gdalg_error("No GDAL steps were emitted; cannot determine the pipeline type.")
  }
  types <- unique(pipelines)
  if (length(types) > 1L) {
    .gdalg_error(sprintf("Pipeline mixes %s and %s steps; GDAL pipelines have one type.",
                         types[1], types[2]))
  }
  types
}

# Shell-quote a token only when it contains characters outside the safe set.
.gdalg_quote <- function(x) {
  if (grepl("^[a-zA-Z0-9/_.:=,+@%-]+$", x)) x else shQuote(x)
}

#' Export a terrio Pipeline to `.gdalg.json`
#'
#' Maps each step to GDAL 3.11 pipeline steps through the bundled step map and
#' writes a streamed GDALG document: `command_line` is
#' `gdal <type> pipeline read <input> ! <step> ... ` with no write step. Steps,
#' arguments or modes without a mapping are an error, not dropped.
#'
#' @param pipeline A `terrio_pipeline` or a single `terrio_job`.
#' @param file Optional path to write the JSON to.
#'
#' @return The JSON string, invisibly.
#' @export
as_gdalg_json <- function(pipeline, file = NULL) {
  if (inherits(pipeline, "terrio_job")) {
    pipeline <- terrio_pipeline(pipeline)
  }
  if (!inherits(pipeline, "terrio_pipeline")) {
    stop("`pipeline` must be a terrio_job or terrio_pipeline.", call. = FALSE)
  }
  jobs <- .plan_pipeline(pipeline)$jobs
  map <- .gdalg_step_map()

  steps <- list()
  for (i in seq_along(jobs)) {
    job <- jobs[[i]]
    entry <- map[[job$command]]
    if (is.null(entry)) {
      .gdalg_error(sprintf("Step %d ('terrio %s') has no GDAL 3.11 pipeline mapping.",
                           i, job$command))
    }
    steps <- c(steps, .gdalg_job_steps(job$command, job$spec, job$args, entry))
  }

  src <- .gdalg_source_arg(jobs[[1]]$spec)
  source_value <- if (!is.null(src)) jobs[[1]]$args[[src$name]] else NULL
  if (is.null(source_value)) {
    stop("The first step needs an input dataset to export as GDALG.", call. = FALSE)
  }
  type <- .gdalg_pipeline_type(vapply(steps, function(s) s$pipeline, character(1)))

  segments <- c(
    paste("read", .gdalg_quote(as.character(source_value)[1])),
    vapply(steps, function(s) paste(vapply(s$tokens, .gdalg_quote, character(1)),
                                    collapse = " "), character(1))
  )
  gdalg <- list(
    type = "gdal_streamed_alg",
    command_line = paste("gdal", type, "pipeline", paste(segments, collapse = " ! ")),
    relative_paths_relative_to_this_file = FALSE
  )
  json <- as.character(jsonlite::toJSON(gdalg, auto_unbox = TRUE, pretty = TRUE))
  if (!is.null(file)) {
    writeLines(json, file)
  }
  invisible(json)
}
