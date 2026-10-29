# Lazy pipelines: chained terrio jobs. The previous step's primary output feeds
# the next step's first positional input. A piped step keeps that input unset
# in its job args and is marked in `piped`; the wiring happens in .plan_pipeline().

# The lowest-position positional dataset input, or NULL. Non-dataset
# positionals (e.g. dem's `mode`) are skipped, so the previous output is never
# wired into them.
.pipe_input_arg <- function(spec) {
  ins <- Filter(function(a) isTRUE(a$positional) && identical(a$type, "dataset"),
                spec$input_arguments)
  if (length(ins) == 0L) {
    return(NULL)
  }
  ins[[which.min(vapply(ins, function(a) as.numeric(a$position), numeric(1)))]]
}

# The first positional of the output (then in-place) arguments, or NULL.
.pipe_output_arg <- function(spec) {
  for (a in c(spec$output_arguments, spec$input_output_arguments)) {
    if (isTRUE(a$positional)) {
      return(a)
    }
  }
  NULL
}

.new_pipeline <- function(steps, piped) {
  structure(list(steps = steps, piped = piped), class = "terrio_pipeline")
}

# Blueprint checks, run whenever a pipeline is built or extended.
.check_chain <- function(p) {
  n <- length(p$steps)
  for (i in seq_len(n)) {
    cmd <- p$steps[[i]]$command
    if (i < n && isTRUE(p$steps[[i]]$spec$semantics$mutates_in_place)) {
      stop(sprintf("Step %d ('%s') mutates in-place and cannot be an intermediate pipeline node.",
                   i, cmd), call. = FALSE)
    }
    if (i < n && p$piped[i + 1L] && is.null(.pipe_output_arg(p$steps[[i]]$spec))) {
      stop(errorCondition(
        sprintf("Step %d ('%s') has no output to pass to the next step.", i, cmd),
        class = "terriocli_pipeline_error"
      ))
    }
  }
  invisible(p)
}

# Called by the generated wrappers. A job or pipeline in the first positional
# input extends a pipeline; anything else builds a plain job.
.terrio_call <- function(command, args = list()) {
  spec <- terrio_spec(command)
  a <- .pipe_input_arg(spec)
  up <- if (!is.null(a)) args[[a$name]] else NULL
  if (!inherits(up, c("terrio_job", "terrio_pipeline"))) {
    return(new_terrio_job(command, args))
  }
  args[[a$name]] <- NULL
  step <- new_terrio_job(command, args)
  prev <- if (inherits(up, "terrio_pipeline")) up else terrio_pipeline(up)
  .check_chain(.new_pipeline(c(prev$steps, list(step)), c(prev$piped, TRUE)))
}

#' Chain terrio Jobs into a Pipeline
#'
#' Each job after the first has its position-0 input wired to the previous
#' step's primary output when that input is unset. A set input is kept as given.
#'
#' @param ... `terrio_job` objects, in order.
#'
#' @return A `terrio_pipeline`.
#' @export
terrio_pipeline <- function(...) {
  steps <- list(...)
  if (length(steps) == 0L) {
    stop("A pipeline needs at least one terrio_job.", call. = FALSE)
  }
  bad <- !vapply(steps, inherits, logical(1), what = "terrio_job")
  if (any(bad)) {
    stop(sprintf("Pipeline step %d is not a terrio_job.", which(bad)[1]), call. = FALSE)
  }
  piped <- rep(FALSE, length(steps))
  for (i in seq_along(steps)[-1L]) {
    a <- .pipe_input_arg(steps[[i]]$spec)
    if (!is.null(a) && is.null(steps[[i]]$args[[a$name]])) {
      piped[i] <- TRUE
    }
  }
  .check_chain(.new_pipeline(steps, piped))
}

# Resolve every step without running anything. Piped inputs get the previous
# primary output; intermediate outputs without a value get deterministic
# tempfile paths. Returns the resolved jobs and which outputs were assigned.
.plan_pipeline <- function(p) {
  n <- length(p$steps)
  key <- digest::digest(lapply(p$steps, function(j) list(j$command, j$args)),
                        algo = "sha1")
  dir <- file.path(tempdir(), "terriocli", key)
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)

  jobs <- p$steps
  assigned <- rep(FALSE, n)
  prev_out <- NULL
  for (i in seq_len(n)) {
    job <- jobs[[i]]
    in_arg <- .pipe_input_arg(job$spec)
    if (p$piped[i]) {
      job$args[[in_arg$name]] <- prev_out
    }
    out_arg <- .pipe_output_arg(job$spec)
    if (!is.null(out_arg) && is.null(job$args[[out_arg$name]])) {
      in_val <- job$args[[in_arg$name]]
      if (!is.null(in_val)) {
        ext <- tools::file_ext(.default_output_path(job$spec, as.character(in_val)[1], dir))
        path <- file.path(dir, sprintf("step%02d_%s.%s", i,
                                       gsub("[- ]", "_", job$command), ext))
        job$args[[out_arg$name]] <- path
        assigned[i] <- TRUE
      }
    }
    prev_out <- if (!is.null(out_arg)) job$args[[out_arg$name]] else NULL
    jobs[[i]] <- job
  }
  list(jobs = jobs, assigned = assigned)
}

#' Render a terrio Pipeline as Command Lines
#'
#' @describeIn terrio_command_line Render a `terrio_pipeline`, one line per step
#'   joined with `" &&\n"`.
#' @export
terrio_command_line.terrio_pipeline <- function(x, ...) {
  jobs <- .plan_pipeline(x)$jobs
  paste(vapply(jobs, terrio_command_line, character(1)), collapse = " &&\n")
}

#' Print a terrio Pipeline
#'
#' @param x A `terrio_pipeline`.
#' @param ... Unused.
#'
#' @return `x`, invisibly.
#' @export
print.terrio_pipeline <- function(x, ...) {
  cmd <- tryCatch(
    terrio_command_line(x),
    error = function(e) sprintf("<incomplete: %s>", conditionMessage(e))
  )
  cat("<terrio_pipeline>\n")
  cat(cmd, "\n", sep = "")
  invisible(x)
}

#' @rdname terrio_run
#' @export
terrio_run.terrio_pipeline <- function(x,
                                       ...,
                                       .allow_update = getOption("terriocli.allow_in_place", FALSE),
                                       .overwrite = getOption("terriocli.allow_overwrite", FALSE),
                                       .backup = getOption("terriocli.backup_on_write", FALSE),
                                       dry_run = FALSE,
                                       echo = FALSE) {
  plan <- .plan_pipeline(x)
  jobs <- plan$jobs
  n <- length(jobs)
  overwrite_for <- function(i) if (plan$assigned[i]) TRUE else .overwrite

  # Pre-flight: validate every step before any step runs. The piped input is
  # dropped because it does not exist until the previous step has run.
  for (i in seq_len(n)) {
    job <- jobs[[i]]
    args <- job$args
    if (x$piped[i]) {
      args[[.pipe_input_arg(job$spec)$name]] <- NULL
    }
    validate_access_intent(usage = job$spec, args = args,
                           allow_update = .allow_update,
                           overwrite = overwrite_for(i),
                           backup = FALSE)
  }

  results <- vector("list", n)
  for (i in seq_len(n)) {
    job <- jobs[[i]]
    if (isTRUE(dry_run)) {
      results[[i]] <- .new_terrio_result(terrio_command_line(job), NA_integer_, "", "",
                                         .job_outputs(job), character(0), NULL)
    } else {
      results[[i]] <- terrio_run(job,
                                 .allow_update = .allow_update,
                                 .overwrite = overwrite_for(i),
                                 .backup = .backup,
                                 dry_run = FALSE,
                                 echo = echo)
    }
  }
  res <- results[[n]]
  attr(res, "steps") <- results
  res
}
