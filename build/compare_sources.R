# Parity run: compare the help-parse and --json-usage specs of one terrio
# binary, field by field, and the wrappers generated from each spec. Run from
# the package root:
#   TERRIO_BIN=/path/to/terrio TERRIO_COMMIT=<sha> Rscript build/compare_sources.R
# Optional:
#   KEYS="warp,vsi delete" (default: every key in build/access_overrides.json)
# Exits 0 when the two specs only differ in allowlisted ways, 1 otherwise.
# Not part of the installed package. Tests must not source this file.

devtools::load_all(quiet = TRUE)

arg_fields <- c(
  "name", "flag", "aliases", "type", "geo_type", "access_mode",
  "create_when_arg_present", "update_when_arg_present", "description",
  "required", "positional", "position", "nargs", "repeatable", "min_count",
  "max_count", "metavar", "default_value", "choices"
)
cmd_fields <- c("description", "family", "semantics", "subalgorithms")

bin <- Sys.getenv("TERRIO_BIN")
if (!nzchar(bin) || !file.exists(bin)) {
  stop("Set TERRIO_BIN to the terrio binary.", call. = FALSE)
}
commit <- Sys.getenv("TERRIO_COMMIT", unset = "")
if (!nzchar(commit)) commit <- "unknown"

keys_raw <- Sys.getenv("KEYS", unset = "")
keys <- if (nzchar(keys_raw)) {
  k <- trimws(strsplit(keys_raw, ",", fixed = TRUE)[[1]])
  k[nzchar(k)]
} else {
  ov_all <- jsonlite::read_json("build/access_overrides.json",
                                simplifyVector = FALSE)
  setdiff(names(ov_all), "_comment")
}
if (!length(keys)) {
  stop("No keys to compare.", call. = FALSE)
}

scratch <- Sys.getenv("SCRATCH", unset = ".development/3.6.1")
dir.create(scratch, recursive = TRUE, showWarnings = FALSE)

write_spec <- function(spec, path) {
  jsonlite::write_json(spec, path, auto_unbox = TRUE, pretty = TRUE,
                       null = "null")
}

version <- trimws(processx::run(bin, "--version", error_on_status = FALSE)$stdout)

cat("Building help-parse spec...\n")
help <- .build_spec(bin, "help", keys, commit)
cat("Building json-usage spec...\n")
native <- .build_spec(bin, "native", keys, commit)

# Guard against a silently under-parsed help spec: terrio 0.6.0's `--help`
# uses clap's long layout, which R/spec_parse.R does not understand yet.
count_args <- function(spec) {
  sum(vapply(spec$commands, function(u) {
    length(u$input_arguments) + length(u$output_arguments) +
      length(u$input_output_arguments)
  }, integer(1)))
}
help_nargs <- count_args(help)
native_nargs <- count_args(native)
cat("args: help ", help_nargs, ", native ", native_nargs, "\n", sep = "")
if (native_nargs > 0L && help_nargs * 2L < native_nargs) {
  stop(
    "The built help spec has ", help_nargs, " arguments but the native spec has ",
    native_nargs, " (fewer than half).\n",
    "R/spec_parse.R understands only terrio 0.5.0's condensed `--help` layout; ",
    "this binary prints clap's long layout (description on following lines, ",
    "blank lines between entries, `[default: ...]` in its own block).\n",
    "Fix the parser; do not weaken this guard.",
    call. = FALSE
  )
}

help_path <- file.path(scratch, "help.json")
native_path <- file.path(scratch, "native.json")
write_spec(help, help_path)
write_spec(native, native_path)

# ---- key sets -------------------------------------------------------------

is_group <- function(u) is.null(u$family) && length(u$subalgorithms) > 0L
help_keys <- names(help$commands)
native_keys <- names(native$commands)

cat("keys: help ", length(help_keys), " (", sum(!vapply(help$commands, is_group, logical(1))),
    " leaves), native ", length(native_keys), " (",
    sum(!vapply(native$commands, is_group, logical(1))), " leaves)\n", sep = "")
if (!setequal(help_keys, native_keys)) {
  stop(
    "The two sources produced different command key sets.\n",
    "  only in help: ", paste(setdiff(help_keys, native_keys), collapse = ", "), "\n",
    "  only in native: ", paste(setdiff(native_keys, help_keys), collapse = ", "),
    call. = FALSE
  )
}
cat("same key set: yes\n")

# ---- delta table ----------------------------------------------------------

absent <- structure(list(), class = "parity_absent")

fmt_value <- function(v) {
  out <- if (inherits(v, "parity_absent")) {
    "<absent>"
  } else if (is.null(v)) {
    "<null>"
  } else if (is.list(v)) {
    if (!length(v)) {
      "[]"
    } else {
      paste0("[", paste(vapply(v, fmt_value, character(1)), collapse = ","), "]")
    }
  } else if (length(v) != 1L) {
    paste(vapply(v, fmt_value, character(1)), collapse = ",")
  } else if (is.na(v)) {
    "<na>"
  } else if (is.character(v)) {
    paste0("\"", v, "\"")
  } else {
    as.character(v)
  }
  gsub("[\t\r\n]", " ", out)
}

norm_arg <- function(a) {
  list(
    values = stats::setNames(
      lapply(arg_fields, function(f) if (f %in% names(a)) a[[f]] else NULL),
      arg_fields
    ),
    missing = setdiff(arg_fields, names(a))
  )
}

# The intended allowlist; everything else that differs is `differs`.
is_intended <- function(field, help_value, native_value, native_arg) {
  if (identical(field, "aliases")) {
    return(TRUE)
  }
  if (field %in% c("type", "geo_type")) {
    return(identical(help_value, "string") &&
             is.character(native_value) && length(native_value) == 1L &&
             native_value %in% c("real", "integer"))
  }
  if (identical(field, "repeatable")) {
    mc <- native_arg$max_count
    return(is.null(mc) || (is.numeric(mc) && length(mc) == 1L && mc > 1))
  }
  FALSE
}

rows <- list()
add_row <- function(command, argument, field, help_value, native_value, class) {
  rows[[length(rows) + 1L]] <<- list(
    command = command,
    argument = argument,
    field = field,
    help = fmt_value(help_value),
    native = fmt_value(native_value),
    class = class
  )
}

for (key in native_keys) {
  hu <- help$commands[[key]]
  nu <- native$commands[[key]]

  for (f in cmd_fields) {
    hv <- if (f %in% names(hu)) hu[[f]] else absent
    nv <- if (f %in% names(nu)) nu[[f]] else absent
    cl <- if (identical(hv, nv)) "same" else "differs"
    add_row(key, "<command>", f, hv, nv, cl)
  }

  ha <- c(hu$input_arguments, hu$output_arguments, hu$input_output_arguments)
  na <- c(nu$input_arguments, nu$output_arguments, nu$input_output_arguments)
  hnames <- vapply(ha, function(a) a$name, character(1))
  nnames <- vapply(na, function(a) a$name, character(1))
  hmap <- stats::setNames(ha, hnames)
  nmap <- stats::setNames(na, nnames)

  for (an in c(nnames, setdiff(hnames, nnames))) {
    harg <- if (an %in% hnames) hmap[[an]] else NULL
    narg <- if (an %in% nnames) nmap[[an]] else NULL

    if (is.null(harg)) {
      nn <- norm_arg(narg)
      for (f in arg_fields) {
        add_row(key, an, f, absent, nn$values[[f]], "differs")
      }
      next
    }
    if (is.null(narg)) {
      hn <- norm_arg(harg)
      for (f in arg_fields) {
        add_row(key, an, f, hn$values[[f]], absent, "native-missing")
      }
      next
    }

    hn <- norm_arg(harg)
    nn <- norm_arg(narg)
    for (f in arg_fields) {
      hmiss <- f %in% hn$missing
      nmiss <- f %in% nn$missing
      hv <- if (hmiss) absent else hn$values[[f]]
      nv <- if (nmiss) absent else nn$values[[f]]
      cl <- if (nmiss) {
        "native-missing"
      } else if (hmiss) {
        "differs"
      } else if (identical(hv, nv)) {
        "same"
      } else if (is_intended(f, hv, nv, narg)) {
        "intended"
      } else {
        "differs"
      }
      add_row(key, an, f, hv, nv, cl)
    }
  }
}

delta <- data.frame(
  command = vapply(rows, `[[`, character(1), "command"),
  argument = vapply(rows, `[[`, character(1), "argument"),
  field = vapply(rows, `[[`, character(1), "field"),
  help = vapply(rows, `[[`, character(1), "help"),
  native = vapply(rows, `[[`, character(1), "native"),
  class = vapply(rows, `[[`, character(1), "class"),
  stringsAsFactors = FALSE
)
utils::write.table(delta, file.path(scratch, "delta.tsv"), sep = "\t",
                   quote = FALSE, row.names = FALSE)

field_counts <- table(factor(delta$class,
                             levels = c("same", "intended", "differs",
                                        "native-missing")))
cat("\nDiffering spec rows (command | argument | field | help | native | class):\n")
interesting <- delta[delta$class != "same", , drop = FALSE]
if (nrow(interesting)) {
  print(interesting, row.names = FALSE)
} else {
  cat("(none)\n")
}

# ---- wrapper diff ---------------------------------------------------------

gen_wrappers <- function(spec_path, tag) {
  d <- tempfile(paste0("wrappers-", tag, "-"))
  .generate_wrappers(spec_path, d)
  d
}

cat("\nRegenerating wrappers from both specs...\n")
help_dir <- gen_wrappers(help_path, "help")
native_dir <- gen_wrappers(native_path, "native")
help_files <- list.files(help_dir, pattern = "^terrio_.*\\.R$")
native_files <- list.files(native_dir, pattern = "^terrio_.*\\.R$")
if (length(help_files) != length(native_files)) {
  stop("Wrapper counts differ: help ", length(help_files),
       ", native ", length(native_files), call. = FALSE)
}
cat("wrapper files: ", length(help_files), " each\n", sep = "")

parse_hunks <- function(lines) {
  hunks <- list()
  cur <- NULL
  for (ln in lines) {
    if (startsWith(ln, "@@")) {
      if (!is.null(cur)) hunks[[length(hunks) + 1L]] <- cur
      cur <- character()
    } else if (!is.null(cur) && (startsWith(ln, "+") || startsWith(ln, "-"))) {
      if (!startsWith(ln, "+++") && !startsWith(ln, "---")) {
        cur <- c(cur, ln)
      }
    }
  }
  if (!is.null(cur)) hunks[[length(hunks) + 1L]] <- cur
  hunks
}

hunk_class <- function(hunk) {
  ok <- grepl("^(\\+|-)#'", hunk) & grepl("Type:", hunk, fixed = TRUE)
  if (length(hunk) && all(ok)) "intended" else "differs"
}

wrapped <- character()
wrapper_counts <- c(intended = 0L, differs = 0L)
changed_files <- 0L
all_files <- sort(union(help_files, native_files))
for (f in all_files) {
  hp <- file.path(help_dir, f)
  np <- file.path(native_dir, f)
  if (f %in% help_files && f %in% native_files &&
      identical(readLines(hp, warn = FALSE), readLines(np, warn = FALSE))) {
    next
  }
  changed_files <- changed_files + 1L
  if (!file.exists(hp) || !file.exists(np)) {
    wrapper_counts[["differs"]] <- wrapper_counts[["differs"]] + 1L
    wrapped <- c(wrapped, paste0("--- only one side: ", f))
    next
  }
  d <- system2("diff", c("-u", shQuote(hp), shQuote(np)),
               stdout = TRUE, stderr = TRUE)
  wrapped <- c(wrapped, paste0("### ", f), d, "")
  hunks <- parse_hunks(d)
  if (!length(hunks)) {
    wrapper_counts[["differs"]] <- wrapper_counts[["differs"]] + 1L
    next
  }
  for (h in hunks) {
    cl <- hunk_class(h)
    wrapper_counts[[cl]] <- wrapper_counts[[cl]] + 1L
  }
}

writeLines(wrapped, file.path(scratch, "wrapper-diff.txt"))

wrappers_identical <- changed_files == 0L && wrapper_counts[["differs"]] == 0L

cat("\n==== summary ====\n")
cat("binary: ", version, " (", bin, ")\n", sep = "")
cat("commit: ", commit, "\n", sep = "")
cat("keys: ", length(native_keys), " (",
    sum(!vapply(native$commands, is_group, logical(1))), " leaves, ",
    sum(vapply(native$commands, is_group, logical(1))), " groups)\n", sep = "")
cat("fields same=", field_counts[["same"]],
    " intended=", field_counts[["intended"]],
    " differs=", field_counts[["differs"]],
    " native-missing=", field_counts[["native-missing"]], "\n", sep = "")
cat("wrapper files: ", length(help_files), " each\n", sep = "")
cat("wrappers identical: ", if (wrappers_identical) "yes" else "no",
    " (changed files=", changed_files,
    ", hunks intended=", wrapper_counts[["intended"]],
    ", differs=", wrapper_counts[["differs"]], ")\n", sep = "")

ok <- field_counts[["differs"]] == 0L && wrapper_counts[["differs"]] == 0L
cat("exit: ", if (ok) 0L else 1L, "\n", sep = "")
quit(status = if (ok) 0L else 1L)
