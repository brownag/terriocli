# Execution: validate access intent, render tokens, run the terrio binary,
# and return a classed result. Dry runs stop before the binary is touched.

# Run-local state. Keys in `checked` are normalized binary paths whose version
# has already been checked this session.
.terrio_run_state <- new.env(parent = emptyenv())
.terrio_run_state$checked <- list()

# Check the binary version once per normalized path per session.
.check_version_once <- function(bin) {
  key <- normalizePath(bin, mustWork = FALSE)
  if (isTRUE(.terrio_run_state$checked[[key]])) {
    return(invisible(NULL))
  }
  terrio_check_version(bin = bin)
  .terrio_run_state$checked[[key]] <- TRUE
  invisible(NULL)
}

# Paths of the create and update dataset arguments that are set in the job.
.job_outputs <- function(job) {
  args <- c(job$spec$output_arguments, job$spec$input_output_arguments)
  out <- character(0)
  for (a in args) {
    if (identical(a$type, "dataset") && !is.null(job$args[[a$name]])) {
      out <- c(out, as.character(job$args[[a$name]]))
    }
  }
  out
}

# TRUE when the job is non-idempotent and has a local in-place target. This
# mirrors the in-place rule in validate_access_intent() for the ledger.
.inplace_local_job <- function(job) {
  if (isTRUE(job$spec$semantics$idempotent)) {
    return(FALSE)
  }
  for (arg in .cmd_all_args(job$spec)) {
    if (identical(arg$access_mode, "none")) next
    values <- job$args[[arg$name]]
    if (is.null(values)) next
    for (v in as.character(values)) {
      mode <- .effective_access(arg, job$args, v)
      if (mode %in% c("update_in_place", "destructive_fs") && !.is_remote_path(v)) {
        return(TRUE)
      }
    }
  }
  FALSE
}

.new_terrio_result <- function(command_line, status, stdout, stderr,
                               outputs, backups, json) {
  structure(
    list(
      command_line = command_line,
      status = status,
      stdout = stdout,
      stderr = stderr,
      outputs = outputs,
      backups = backups,
      json = json
    ),
    class = "terrio_result"
  )
}

#' Run a terrio Command
#'
#' Checks the job's dataset access intent, then runs the terrio binary with
#' `processx`. With `dry_run = TRUE`, the checks run but nothing is executed
#' and no backups are written.
#'
#' @param x A `terrio_job` (see [new_terrio_job()]).
#' @param ... Passed to methods.
#' @param .allow_update Permit in-place mutation. Defaults to
#'   `getOption("terriocli.allow_in_place", FALSE)`.
#' @param .overwrite Permit replacing existing outputs. Defaults to
#'   `getOption("terriocli.allow_overwrite", FALSE)`.
#' @param .backup Back up in-place targets before they change. Defaults to
#'   `getOption("terriocli.backup_on_write", FALSE)`.
#' @param .break_lock Remove an existing lock directory on an in-place target
#'   before taking it. Use only when no other process is writing the target.
#' @param .retry Run a non-idempotent in-place job again even though the same
#'   job already ran in this session.
#' @param dry_run If `TRUE`, return the command without running it.
#' @param echo Passed to `processx::run()`; echoes the child output.
#'
#' @return A `terrio_result`.
#' @export
terrio_run <- function(x,
                       ...,
                       .allow_update = getOption("terriocli.allow_in_place", FALSE),
                       .overwrite = getOption("terriocli.allow_overwrite", FALSE),
                       .backup = getOption("terriocli.backup_on_write", FALSE),
                       .break_lock = FALSE,
                       .retry = FALSE,
                       dry_run = FALSE,
                       echo = FALSE) {
  UseMethod("terrio_run")
}

#' @rdname terrio_run
#' @export
terrio_run.terrio_job <- function(x,
                                  ...,
                                  .allow_update = getOption("terriocli.allow_in_place", FALSE),
                                  .overwrite = getOption("terriocli.allow_overwrite", FALSE),
                                  .backup = getOption("terriocli.backup_on_write", FALSE),
                                  .break_lock = FALSE,
                                  .retry = FALSE,
                                  dry_run = FALSE,
                                  echo = FALSE) {
  tokens <- .render_cli_tokens(x)
  check <- validate_access_intent(
    usage = x$spec,
    args = x$args,
    allow_update = .allow_update,
    overwrite = .overwrite,
    backup = isTRUE(.backup) && !isTRUE(dry_run),
    retry = .retry || isTRUE(dry_run),
    lock = !isTRUE(dry_run),
    break_lock = .break_lock
  )
  on.exit(.release_locks(check$locks), add = TRUE)
  backups <- check$backups
  command_line <- terrio_command_line(x)
  outputs <- .job_outputs(x)

  if (isTRUE(dry_run)) {
    return(.new_terrio_result(command_line, NA_integer_, "", "", outputs, backups, NULL))
  }

  # Record the ledger key once the run is attempted, even if processx errors
  # part-way, because a partial in-place write may have happened.
  attempted <- FALSE
  if (.inplace_local_job(x)) {
    on.exit(if (attempted) .ledger_record(.job_key(x$spec, x$args)), add = TRUE)
  }

  bin <- terrio_bin()
  .check_version_once(bin)
  attempted <- TRUE
  # A processx error restores the targets, then re-raises the original error.
  # If the restore fails, its error replaces the original.
  res <- tryCatch(
    processx::run(bin, tokens, error_on_status = FALSE, echo = echo),
    error = function(e) {
      .restore_backups(backups)
      stop(e)
    }
  )

  if (res$status != 0L) {
    tryCatch(.restore_backups(backups), terriocli_restore_error = function(e) {
      stop(errorCondition(
        paste0(sprintf("terrio %s exited with status %d and the restore failed.\n",
                       x$command, res$status), conditionMessage(e)),
        class = "terriocli_restore_error",
        status = res$status,
        failed = e$failed,
        backups = e$backups
      ))
    })
    tail_lines <- utils::tail(strsplit(res$stderr, "\n", fixed = TRUE)[[1]], 20L)
    msg <- sprintf("terrio %s exited with status %d.\n%s",
                   x$command, res$status, paste(tail_lines, collapse = "\n"))
    if (length(backups) > 0L) {
      msg <- paste0(msg, "\nTargets were restored from backups. Backups kept:\n",
                    paste0("  ", unname(backups), collapse = "\n"))
    }
    stop(errorCondition(msg,
                        class = "terriocli_run_error",
                        status = res$status,
                        stderr = res$stderr,
                        command_line = command_line))
  }

  json <- if (isTRUE(x$args$json)) {
    jsonlite::fromJSON(res$stdout, simplifyVector = FALSE)
  } else {
    NULL
  }
  .new_terrio_result(command_line, res$status, res$stdout, res$stderr,
                     outputs, unname(backups), json)
}

#' Print a terrio Result
#'
#' @param x A `terrio_result`.
#' @param ... Unused.
#'
#' @return `x`, invisibly.
#' @export
print.terrio_result <- function(x, ...) {
  cat("<terrio_result>\n")
  cat("Command: ", x$command_line, "\n", sep = "")
  status <- if (is.na(x$status)) "dry run (not executed)" else as.character(x$status)
  cat("Status: ", status, "\n", sep = "")
  if (length(x$outputs) > 0L) {
    cat("Outputs:\n")
    cat(paste0("  ", x$outputs, "\n"), sep = "")
  }
  if (length(x$backups) > 0L) {
    cat("Backups:\n")
    cat(paste0("  ", x$backups, "\n"), sep = "")
  }
  if (nzchar(x$stdout)) {
    cat("Stdout (first lines):\n")
    cat(utils::head(strsplit(x$stdout, "\n", fixed = TRUE)[[1]], 5L), sep = "\n")
    cat("\n")
  }
  invisible(x)
}

# Default output path for a command: a file in `dir` named after the input and
# the command, with the extension taken from the output's geo_type.
.default_output_path <- function(usage, input, dir) {
  out <- .cmd_primary_output(usage)
  if (is.null(out)) {
    # No positional output or in-place target: fall back to the first output
    # argument, as before D-52, so non-positional outputs keep their extension.
    legacy <- c(usage$output_arguments, usage$input_output_arguments)
    out <- if (length(legacy) > 0L) legacy[[1]] else NULL
  }
  geo <- if (!is.null(out) && !is.null(out$geo_type)) out$geo_type else ""
  local_input <- .local_part(input)
  ext <- switch(geo,
    raster_dataset = "tif",
    vector_dataset = "gpkg",
    pointcloud_dataset = "laz",
    tools::file_ext(local_input)
  )
  stem <- tools::file_path_sans_ext(basename(local_input))
  cmd <- gsub("[- ]", "_", usage$name)
  name <- paste0(stem, "_", cmd)
  if (nzchar(ext)) {
    name <- paste0(name, ".", ext)
  }
  file.path(dir, name)
}
