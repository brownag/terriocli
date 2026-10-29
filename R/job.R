# terrio_job: a validated command plus arguments, rendered to CLI tokens.

#' Create a terrio Job
#'
#' Validates the command and argument names against the spec. Required
#' arguments are checked only when the job is rendered or run.
#'
#' @param command Command key, e.g. `"warp"` or `"vsi delete"`.
#' @param args Named list of argument values, keyed by the spec `name`.
#'
#' @return An object of class `terrio_job`: a list of `command`, `args`, `spec`.
#' @export
new_terrio_job <- function(command, args = list()) {
  spec <- terrio_spec(command)
  args <- as.list(args)
  if (length(args) > 0L && (is.null(names(args)) || any(!nzchar(names(args))))) {
    stop("`args` must be a named list.", call. = FALSE)
  }
  known <- vapply(.all_args(spec), function(a) a$name, character(1))
  unknown <- setdiff(names(args), known)
  if (length(unknown) > 0L) {
    stop(sprintf("Unknown argument(s) for 'terrio %s': %s",
                 command, paste(unknown, collapse = ", ")), call. = FALSE)
  }
  structure(list(command = command, args = args, spec = spec), class = "terrio_job")
}

# Names of required arguments with no value in the job.
.missing_required <- function(job) {
  req <- Filter(function(a) isTRUE(a$required), .all_args(job$spec))
  miss <- vapply(req, function(a) a$name, character(1))
  miss[vapply(miss, function(n) is.null(job$args[[n]]), logical(1))]
}

# Element-wise string conversion; avoids common-width padding and scientific notation.
.format_values <- function(x) {
  if (is.character(x)) {
    return(x)
  }
  vapply(x, function(v) format(v, scientific = FALSE, trim = TRUE, digits = 15),
         character(1), USE.NAMES = FALSE)
}

# Tokens for one argument value, per the rendering rules in docs/spec-format.md.
.arg_tokens <- function(a, value) {
  if (is.null(value)) {
    return(character())
  }
  if (identical(a$type, "boolean")) {
    if (!is.logical(value) || length(value) != 1L || is.na(value)) {
      stop(sprintf("Argument '%s' must be TRUE or FALSE.", a$name), call. = FALSE)
    }
    return(if (value) a$flag else character())
  }
  vals <- .format_values(value)
  if (length(vals) == 0L) {
    return(character())
  }
  if (isTRUE(a$positional)) {
    return(if (isTRUE(a$repeatable)) vals else paste(vals, collapse = ","))
  }
  if (!is.null(a$nargs) && a$nargs > 1L) {
    if (length(vals) != a$nargs) {
      stop(sprintf("Argument '%s' needs %d values, got %d.",
                   a$name, a$nargs, length(vals)), call. = FALSE)
    }
    return(c(a$flag, vals))
  }
  if (isTRUE(a$repeatable)) {
    return(as.vector(rbind(rep(a$flag, length(vals)), vals)))
  }
  c(a$flag, paste(vals, collapse = ","))
}

# Command words, positionals by position, then options in spec order. No `terrio` prefix.
.render_cli_tokens <- function(job) {
  miss <- .missing_required(job)
  if (length(miss) > 0L) {
    stop(sprintf("Missing required argument(s) for 'terrio %s': %s",
                 job$command, paste(miss, collapse = ", ")), call. = FALSE)
  }
  all <- .all_args(job$spec)
  is_pos <- vapply(all, function(a) isTRUE(a$positional), logical(1))
  pos <- all[is_pos]
  opts <- all[!is_pos]
  pos <- pos[order(vapply(pos, function(a) as.numeric(a$position), numeric(1)))]
  tokens <- c(
    strsplit(job$command, " ", fixed = TRUE)[[1]],
    unlist(lapply(pos, function(a) .arg_tokens(a, job$args[[a$name]])), use.names = FALSE),
    unlist(lapply(opts, function(a) .arg_tokens(a, job$args[[a$name]])), use.names = FALSE)
  )
  as.character(tokens)
}

# Shell-quote a token only when it contains characters outside the safe set.
.quote_token <- function(x) {
  if (grepl("^[a-zA-Z0-9/_.:=-]+$", x)) x else shQuote(x)
}

#' Render a terrio Job as a Command Line
#'
#' @param x An object to render.
#' @param ... Passed to methods.
#'
#' @return A single shell-quoted string, `terrio <command> ...`.
#' @export
terrio_command_line <- function(x, ...) {
  UseMethod("terrio_command_line")
}

#' @describeIn terrio_command_line Render a `terrio_job`.
#' @export
terrio_command_line.terrio_job <- function(x, ...) {
  tokens <- vapply(.render_cli_tokens(x), .quote_token, character(1), USE.NAMES = FALSE)
  paste(c("terrio", tokens), collapse = " ")
}

#' Print a terrio Job
#'
#' Shows the command line and the access mode of each supplied dataset
#' argument. An incomplete job prints the missing names instead of erroring.
#'
#' @param x A `terrio_job`.
#' @param ... Unused.
#'
#' @return `x`, invisibly.
#' @export
print.terrio_job <- function(x, ...) {
  miss <- .missing_required(x)
  cmd <- if (length(miss) > 0L) {
    sprintf("<incomplete: missing %s>", paste(miss, collapse = ", "))
  } else {
    terrio_command_line(x)
  }
  cat("<terrio_job>\n")
  cat("Command: ", cmd, "\n", sep = "")
  datasets <- Filter(function(a) identical(a$type, "dataset") && !is.null(x$args[[a$name]]),
                     .all_args(x$spec))
  if (length(datasets) > 0L) {
    cat("Access:\n")
    for (a in datasets) {
      cat(sprintf("  %s (%s): %s\n", a$name, a$access_mode,
                  paste(.format_values(x$args[[a$name]]), collapse = ", ")))
    }
  }
  invisible(x)
}
