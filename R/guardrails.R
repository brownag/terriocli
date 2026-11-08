# Runtime guardrails for dataset access modes. Pure file logic: no terrio
# binary is needed. Operates on one command's Usage object (see
# docs/spec-format.md) and a named list of the call's argument values.

# Archive members (`archive.zip!member`) are judged by the part before `!`.
.local_part <- function(x) {
  sub("!.*$", "", x)
}

.is_remote_path <- function(x) {
  x <- .local_part(x)
  grepl("^/vsi", x) | grepl("^[a-z0-9+]+://", x) | grepl("^GDAL:", x)
}

# Resolve a conditional or append/overwrite-gated mode to the effective mode
# for this call. `value` is the single path being checked. An update flag on a
# create_or_overwrite arg only means in-place when the target already exists
# locally or is remote, so `convert --append new.gpkg` still creates the file.
.effective_access <- function(arg, args, value) {
  mode <- arg$access_mode
  if (identical(mode, "conditional_update")) {
    cw <- arg$create_when_arg_present
    if (is.null(cw) || is.null(args[[cw]])) {
      return("update_in_place")
    }
    return("read_only")
  }
  if (identical(mode, "create_or_overwrite")) {
    flags <- unlist(arg$update_when_arg_present)
    flag_set <- any(vapply(flags, function(nm) isTRUE(args[[nm]]), logical(1)))
    target_exists <- .is_remote_path(value) || file.exists(.local_part(value))
    if (flag_set && target_exists) {
      return("update_in_place")
    }
  }
  mode
}

# First free `<f>.bak-<ts>`, then `<f>.bak-<ts>-1`, `-2`, ... Never reuses a name.
.free_backup_name <- function(f, ts) {
  base <- paste0(f, ".bak-", ts)
  dest <- base
  i <- 0L
  while (file.exists(dest)) {
    i <- i + 1L
    dest <- paste0(base, "-", i)
  }
  dest
}

# Copy each target and its existing sidecars to a fresh backup name.
# Returns a named character vector: names are the original files, values are
# the backup paths. Never overwrites an existing file.
.backup_targets <- function(paths) {
  ts <- format(Sys.time(), "%Y%m%d%H%M%S")
  backups <- character(0)
  for (p in paths) {
    candidates <- c(p, paste0(p, c(".ovr", ".aux.xml")), paste0(p, c("-wal", "-shm")))
    for (f in candidates[file.exists(candidates)]) {
      dest <- .free_backup_name(f, ts)
      if (!file.copy(f, dest, overwrite = FALSE)) {
        stop(sprintf("Backup of '%s' to '%s' failed.", f, dest), call. = FALSE)
      }
      backups[f] <- dest
    }
  }
  backups
}

# Copy each backup back over its original. Names are originals, values are
# backups. Collects failures and stops with `terriocli_restore_error` if any
# copy fails. Backups are never removed.
.restore_backups <- function(backups) {
  if (length(backups) == 0L) {
    return(invisible(TRUE))
  }
  originals <- names(backups)
  if (is.null(originals)) {
    stop("Internal error: backups must be a named vector (original = backup).", call. = FALSE)
  }
  ok <- vapply(seq_along(backups), function(i) {
    isTRUE(suppressWarnings(file.copy(backups[[i]], originals[[i]], overwrite = TRUE)))
  }, logical(1))
  if (!all(ok)) {
    failed <- sprintf("  '%s' (backup: '%s')", originals[!ok], unname(backups)[!ok])
    stop(errorCondition(
      paste0(
        "Restoring from backup failed for:\n", paste(failed, collapse = "\n"),
        "\nAll backups are kept on disk; restore them by hand."
      ),
      class = "terriocli_restore_error",
      failed = originals[!ok],
      backups = unname(backups)
    ))
  }
  invisible(TRUE)
}

# Advisory lock for a target: a directory beside it, created atomically.
.lock_path <- function(target) {
  paste0(normalizePath(target, mustWork = FALSE), ".terriocli-lock")
}

# Create one lock directory per target. An existing lock is refused unless
# `break_lock` is TRUE. On refusal, locks acquired so far are released.
.acquire_locks <- function(targets, break_lock = FALSE) {
  locks <- character(0)
  for (t in targets) {
    lock <- .lock_path(t)
    if (dir.exists(lock)) {
      if (isTRUE(break_lock)) {
        unlink(lock, recursive = TRUE)
      } else {
        .release_locks(locks)
        age <- difftime(Sys.time(), file.info(lock)$mtime)
        stop(errorCondition(
          sprintf(paste0(
            "Target '%s' is locked by lock directory '%s' (age: %s).\n",
            "If no other terriocli run is active, pass `.break_lock = TRUE` to remove it."
          ), t, lock, format(age)),
          class = "terriocli_lock_error"
        ))
      }
    }
    dir.create(lock)
    locks <- c(locks, lock)
  }
  locks
}

# Remove lock directories. Missing paths are ignored.
.release_locks <- function(locks) {
  unlink(locks, recursive = TRUE)
  invisible(NULL)
}

# Retry ledger: keys of jobs already run in this R session.
.job_key <- function(usage, args) {
  digest::digest(list(usage$full_path, args))
}

.ledger <- function() {
  if (is.null(.terrio_run_state$ledger)) {
    .terrio_run_state$ledger <- new.env(parent = emptyenv())
  }
  .terrio_run_state$ledger
}

.ledger_seen <- function(key) {
  exists(key, envir = .ledger(), inherits = FALSE)
}

.ledger_record <- function(key) {
  assign(key, TRUE, envir = .ledger())
  invisible(NULL)
}

#' Validate Dataset Access Intent Before Running terrio
#'
#' Checks each dataset argument of a call against its effective access mode.
#' `read_only` inputs must exist. `create_or_overwrite` outputs that already
#' exist are refused unless `overwrite` is TRUE. In-place mutation
#' (`update_in_place`, and `destructive_fs`) is refused unless `allow_update`
#' is TRUE. Remote outputs only warn, because existence cannot be checked.
#'
#' Modes are resolved per call: `conditional_update` is in-place when its
#' `create_when_arg_present` argument is absent, and `create_or_overwrite` is
#' in-place when any `update_when_arg_present` flag is TRUE.
#'
#' With `backup = TRUE`, each permitted local in-place target is copied, with
#' its existing sidecars, to `<file>.bak-<timestamp>`. Backups never overwrite.
#' Name collisions get `-1`, `-2`, ... appended. `destructive_fs` is not backed up.
#'
#' With `lock = TRUE`, each local in-place target (`update_in_place` or
#' `destructive_fs`) gets an advisory lock directory `<file>.terriocli-lock`.
#' Locks are taken before any backup is made. A held lock is refused unless
#' `break_lock = TRUE`. The caller releases the returned locks after the run.
#'
#' A non-idempotent command whose in-place job was already run in this R
#' session is refused unless `retry = TRUE`. Idempotent commands are never
#' refused by this rule. The run ledger is recorded after the run, not here.
#'
#' @param usage One command's Usage object from the spec.
#' @param args Named list of argument values for the call.
#' @param allow_update Permit in-place mutation. Defaults to
#'   `getOption("terriocli.allow_in_place", FALSE)`.
#' @param overwrite Permit replacing existing outputs. Defaults to
#'   `getOption("terriocli.allow_overwrite", FALSE)`.
#' @param backup Back up in-place targets before they change. Defaults to
#'   `getOption("terriocli.backup_on_write", FALSE)`.
#' @param retry Permit re-running a non-idempotent in-place job already run in
#'   this session.
#' @param lock Take advisory lock directories on local in-place targets.
#' @param break_lock Remove existing lock directories instead of refusing them.
#'   Only meaningful with `lock = TRUE`.
#' @return Invisibly, `list(ok = TRUE, backups = <character>, locks = <character>)`.
#'   `locks` is `character(0)` when `lock` is FALSE.
#' @export
validate_access_intent <- function(usage,
                                   args,
                                   allow_update = getOption("terriocli.allow_in_place", FALSE),
                                   overwrite = getOption("terriocli.allow_overwrite", FALSE),
                                   backup = getOption("terriocli.backup_on_write", FALSE),
                                   retry = FALSE,
                                   lock = FALSE,
                                   break_lock = FALSE) {
  cmd <- sub("^terrio ", "", usage$full_path)
  idempotent <- isTRUE(usage$semantics$idempotent)
  backup_targets <- character(0)
  inplace_targets <- character(0)

  for (arg in .cmd_all_args(usage)) {
    if (identical(arg$access_mode, "none")) next
    values <- args[[arg$name]]
    if (is.null(values)) next
    for (v in as.character(values)) {
      mode <- .effective_access(arg, args, v)
      remote <- .is_remote_path(v)
      local <- .local_part(v)
      exists <- !remote && file.exists(local)

      if (mode == "read_only") {
        if (!remote && !exists) {
          stop(errorCondition(
            sprintf("Read-only input dataset does not exist: '%s' (arg: %s)", v, arg$name),
            class = "terriocli_missing_input_error"
          ))
        }
      } else if (mode == "create_or_overwrite") {
        if (remote) {
          warning(sprintf("Output '%s' (arg: %s) is remote; existence cannot be checked.",
                          v, arg$name), call. = FALSE)
        } else if (exists && !isTRUE(overwrite)) {
          stop(errorCondition(
            sprintf(paste0(
              "Output already exists: '%s' (arg: %s). ",
              "Pass `.overwrite = TRUE` or set `options(terriocli.allow_overwrite = TRUE)` to replace it."
            ), v, arg$name),
            class = "terriocli_overwrite_error"
          ))
        }
      } else if (mode %in% c("update_in_place", "destructive_fs")) {
        if (!isTRUE(allow_update)) {
          stop(errorCondition(
            sprintf(paste0(
              "Command 'terrio %s' mutates '%s' in-place (OF_UPDATE equivalent; idempotent = %s).\n",
              "Pass `.allow_update = TRUE` or set `options(terriocli.allow_in_place = TRUE)` to permit in-place mutation."
            ), cmd, v, idempotent),
            class = "terriocli_in_place_error"
          ))
        }
        if (mode == "update_in_place" && !remote) {
          if (!exists) {
            stop(errorCondition(
              sprintf("Target dataset for in-place update does not exist: '%s'", v),
              class = "terriocli_missing_input_error"
            ))
          }
          backup_targets <- c(backup_targets, local)
        }
        if (!remote) {
          inplace_targets <- c(inplace_targets, local)
        }
      }
    }
  }

  if (!idempotent && length(inplace_targets) > 0 && !isTRUE(retry) &&
      .ledger_seen(.job_key(usage, args))) {
    stop(errorCondition(
      sprintf(paste0(
        "Command 'terrio %s' was already run with these arguments in this session ",
        "and is not idempotent. Targets: %s.\n",
        "Pass `.retry = TRUE` to run it again."
      ), cmd, paste0("'", inplace_targets, "'", collapse = ", ")),
      class = "terriocli_retry_error"
    ))
  }

  locks <- character(0)
  if (isTRUE(lock) && length(inplace_targets) > 0) {
    locks <- .acquire_locks(unique(inplace_targets), break_lock = break_lock)
  }

  backups <- character(0)
  if (isTRUE(backup) && length(backup_targets) > 0) {
    backups <- tryCatch(
      .backup_targets(backup_targets),
      error = function(e) {
        .release_locks(locks)
        stop(e)
      }
    )
  }
  invisible(list(ok = TRUE, backups = backups, locks = locks))
}
