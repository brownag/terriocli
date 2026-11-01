# Help-tree drift: capture a terrio binary's `--help` tree to text files, read
# it back by command key, and report the semantic difference between two trees.
# Base R plus processx. Parsing is always delegated to .parse_terrio_help().

# Local, dependency-free way to turn text into lines for writeLines() that
# keeps the on-disk file byte-identical to the binary's stdout (no extra
# trailing newline). .help_lines() is already used by the parser.
#' @noRd
.capture_help_key <- function(text) {
  lines <- .help_lines(text)
  u <- grep("^Usage:", lines)[1]
  if (is.na(u)) {
    stop("No `Usage:` line in help text.", call. = FALSE)
  }
  usage <- trimws(sub("^Usage:\\s*", "", lines[u]))
  usage <- sub("^terrio(\\s+|$)", "", usage)
  toks <- strsplit(trimws(usage), "\\s+")[[1]]
  if (!length(toks)) {
    return("_root")
  }
  keep <- character()
  for (tok in toks) {
    if (!grepl("^[a-z0-9][a-z0-9_-]*$", tok)) {
      break
    }
    keep <- c(keep, tok)
  }
  if (!length(keep)) "_root" else paste(keep, collapse = " ")
}

#' @noRd
.capture_help_tree <- function(bin, out_dir) {
  if (!dir.exists(out_dir)) {
    dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  }

  run_help <- function(words) {
    res <- processx::run(bin, c(words, "--help"), error_on_status = FALSE)
    if (res$status != 0L) {
      stop("`terrio ", paste(words, collapse = " "), " --help` exited ",
           res$status, call. = FALSE)
    }
    res$stdout
  }

  keys <- character()
  write_help <- function(text) {
    key <- .capture_help_key(text)
    path <- file.path(out_dir, paste0(gsub(" ", "-", key, fixed = TRUE), ".txt"))
    writeLines(.help_lines(text), path)
    keys <<- c(keys, key)
    invisible(key)
  }

  walk <- function(words, text) {
    subs <- setdiff(.list_subcommands(text), "help")
    for (s in subs) {
      path <- c(words, s)
      child <- run_help(path)
      write_help(child)
      if (length(setdiff(.list_subcommands(child), "help")) > 0L) {
        walk(path, child)
      }
    }
  }

  root <- run_help(character())
  write_help(root)
  walk(character(), root)

  invisible(keys)
}

#' @noRd
.read_help_tree <- function(dir) {
  if (!dir.exists(dir)) {
    stop("Help tree directory does not exist: ", dir, call. = FALSE)
  }
  files <- list.files(dir, pattern = "\\.txt$", full.names = TRUE)
  if (!length(files)) {
    stop("No `*.txt` help files in: ", dir, call. = FALSE)
  }
  out <- list()
  for (f in files) {
    lines <- readLines(f, warn = FALSE)
    out[[.capture_help_key(lines)]] <- lines
  }
  out
}

# Empty result rows, kept here so every return shape is stable.
#' @noRd
.drift_changed_frame <- function() {
  data.frame(
    command = character(), field = character(),
    old = character(), new = character(),
    stringsAsFactors = FALSE
  )
}

#' @noRd
.drift_failed_frame <- function() {
  data.frame(
    command = character(), side = character(), message = character(),
    stringsAsFactors = FALSE
  )
}

# One scalar as a comparable character; NULL becomes NA.
#' @noRd
.drift_value <- function(x) {
  if (is.null(x) || !length(x)) {
    return(NA_character_)
  }
  as.character(x[[1L]])
}

# Arguments of one parsed usage, keyed by their stable identity.
#' @noRd
.drift_args <- function(usage) {
  args <- c(usage$input_arguments, usage$output_arguments,
            usage$input_output_arguments)
  out <- list()
  for (a in args) {
    id <- if (!is.null(a$flag)) a$flag else paste0("position:", a$position)
    out[[id]] <- a
  }
  out
}

# Parse one side of the tree, keeping failures as data instead of aborting.
#' @noRd
.drift_parse_side <- function(tree, keys, side) {
  parsed <- list()
  failed <- list()
  for (key in keys) {
    res <- tryCatch(
      .parse_terrio_help(tree[[key]], key),
      error = function(e) e
    )
    if (inherits(res, "error")) {
      failed[[length(failed) + 1L]] <- list(
        command = key, side = side, message = conditionMessage(res)
      )
    } else {
      parsed[[key]] <- res
    }
  }
  list(parsed = parsed, failed = failed)
}

#' @noRd
.diff_help_trees <- function(old, new) {
  old_keys <- setdiff(names(old), c("_root", "mcp"))
  new_keys <- setdiff(names(new), c("_root", "mcp"))

  commands_added <- sort(setdiff(new_keys, old_keys))
  commands_removed <- sort(setdiff(old_keys, new_keys))
  common <- sort(intersect(old_keys, new_keys))

  old_side <- .drift_parse_side(old, common, "old")
  new_side <- .drift_parse_side(new, common, "new")

  failed_rows <- c(old_side$failed, new_side$failed)
  if (length(failed_rows)) {
    parse_failed <- data.frame(
      command = vapply(failed_rows, function(r) r$command, character(1)),
      side = vapply(failed_rows, function(r) r$side, character(1)),
      message = vapply(failed_rows, function(r) r$message, character(1)),
      stringsAsFactors = FALSE
    )
  } else {
    parse_failed <- .drift_failed_frame()
  }

  fields <- c("name", "description", "type", "default_value", "required",
              "repeatable", "nargs")
  options_added <- character()
  options_removed <- character()
  changed <- list()

  compared <- sort(intersect(names(old_side$parsed), names(new_side$parsed)))
  for (key in compared) {
    ou <- old_side$parsed[[key]]
    nu <- new_side$parsed[[key]]
    oargs <- .drift_args(ou)
    nargs <- .drift_args(nu)

    is_option <- function(args, id) !is.null(args[[id]]$flag)
    added <- Filter(function(id) is_option(nargs, id),
                    setdiff(names(nargs), names(oargs)))
    if (length(added)) {
      options_added <- c(options_added, paste(key, added))
    }
    removed <- Filter(function(id) is_option(oargs, id),
                      setdiff(names(oargs), names(nargs)))
    if (length(removed)) {
      options_removed <- c(options_removed, paste(key, removed))
    }

    od <- .drift_value(ou$description)
    nd <- .drift_value(nu$description)
    if (!identical(od, nd)) {
      changed[[length(changed) + 1L]] <- data.frame(
        command = key, field = "description", old = od, new = nd,
        stringsAsFactors = FALSE
      )
    }

    for (id in intersect(names(oargs), names(nargs))) {
      oa <- oargs[[id]]
      na <- nargs[[id]]
      for (f in fields) {
        ov <- .drift_value(oa[[f]])
        nv <- .drift_value(na[[f]])
        if (!identical(ov, nv)) {
          changed[[length(changed) + 1L]] <- data.frame(
            command = key, field = paste0(id, ".", f),
            old = ov, new = nv, stringsAsFactors = FALSE
          )
        }
      }
    }
  }

  changed <- if (length(changed)) {
    do.call(rbind, changed)
  } else {
    .drift_changed_frame()
  }
  rownames(changed) <- NULL

  list(
    commands_added = commands_added,
    commands_removed = commands_removed,
    options_added = sort(options_added),
    options_removed = sort(options_removed),
    changed = changed,
    parse_failed = parse_failed,
    root_changed = !identical(old[["_root"]], new[["_root"]]),
    mcp_changed = !identical(old[["mcp"]], new[["mcp"]])
  )
}

#' @noRd
.drift_is_empty <- function(diff) {
  length(diff$commands_added) == 0L &&
    length(diff$commands_removed) == 0L &&
    length(diff$options_added) == 0L &&
    length(diff$options_removed) == 0L &&
    nrow(diff$changed) == 0L &&
    nrow(diff$parse_failed) == 0L &&
    !isTRUE(diff$root_changed) &&
    !isTRUE(diff$mcp_changed)
}

# Append one `## Heading` section with `- ` bullets, only when non-empty.
#' @noRd
.drift_section <- function(lines, heading, items) {
  if (!length(items)) {
    return(lines)
  }
  c(lines, "", paste0("## ", heading), paste0("- ", items))
}

#' @noRd
.format_drift <- function(diff, from, to) {
  if (.drift_is_empty(diff)) {
    return("No drift.")
  }

  yesno <- function(x) if (isTRUE(x)) "yes" else "no"
  lines <- c(
    paste0("# Drift: ", from, " -> ", to),
    "",
    "| Class | Count |",
    "| --- | --- |",
    paste0("| Commands added | ", length(diff$commands_added), " |"),
    paste0("| Commands removed | ", length(diff$commands_removed), " |"),
    paste0("| Options added | ", length(diff$options_added), " |"),
    paste0("| Options removed | ", length(diff$options_removed), " |"),
    paste0("| Changed | ", nrow(diff$changed), " |"),
    paste0("| Parse failures | ", nrow(diff$parse_failed), " |"),
    paste0("| Root changed | ", yesno(diff$root_changed), " |"),
    paste0("| MCP changed | ", yesno(diff$mcp_changed), " |")
  )

  lines <- .drift_section(lines, "Commands added", diff$commands_added)
  lines <- .drift_section(lines, "Commands removed", diff$commands_removed)
  lines <- .drift_section(lines, "Options added", diff$options_added)
  lines <- .drift_section(lines, "Options removed", diff$options_removed)

  changed <- if (nrow(diff$changed)) {
    paste0(
      "`", diff$changed$command, "` `", diff$changed$field, "`: `",
      diff$changed$old, "` -> `", diff$changed$new, "`"
    )
  } else {
    character()
  }
  lines <- .drift_section(lines, "Changed", changed)

  failed <- if (nrow(diff$parse_failed)) {
    paste0(
      "`", diff$parse_failed$command, "` (", diff$parse_failed$side, "): ",
      diff$parse_failed$message
    )
  } else {
    character()
  }
  lines <- .drift_section(lines, "Parse failures", failed)

  lines
}
