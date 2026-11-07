# Argument record constructor for the spec Usage shape (docs/spec-format.md).
# `.new_arg()` returns the 19-field record in `.arg_fields` order, with the
# `.blank_arg()` defaults, and enforces the construction invariants. Base R only.

# Derived R formal for a spec argument name, matching `.arg_formal()` (the rule
# is the one in `.gen_formal()`, R/generate.R): the name itself when it is
# already syntactic, else `opt_<name>`.
.arg_formal <- function(name) {
  if (identical(make.names(name), name)) name else paste0("opt_", name)
}

# Build one argument record. `...` holds named overrides of the defaults; an
# unknown field name is an error. `formal` is not stored: `.arg_formal()` derives it.
.new_arg <- function(name, ...) {
  if (!is.character(name) || length(name) != 1L || is.na(name) || !nzchar(name)) {
    stop("`name` must be a single non-empty string.", call. = FALSE)
  }
  overrides <- list(...)
  if (length(overrides) && (is.null(names(overrides)) || any(!nzchar(names(overrides))))) {
    stop("All `.new_arg()` overrides must be named.", call. = FALSE)
  }
  unknown <- setdiff(names(overrides), .arg_fields)
  if (length(unknown)) {
    stop("Unknown arg field `", unknown[[1]], "` in `.new_arg()`.", call. = FALSE)
  }

  arg <- list(
    name = name, flag = NULL, aliases = list(), type = "string",
    geo_type = NULL, access_mode = "read_only",
    create_when_arg_present = NULL, update_when_arg_present = list(),
    description = "", required = FALSE, positional = TRUE, position = NULL,
    nargs = 1L, repeatable = FALSE, min_count = 0L, max_count = 1L,
    metavar = NULL, default_value = NULL, choices = list()
  )
  for (f in names(overrides)) {
    arg[f] <- list(overrides[[f]])
  }
  # geo_type defaults to type when not given (invariant 3). Positionals may keep
  # the parser convention geo_type = "string" for any type.
  if (is.null(arg$geo_type)) {
    arg["geo_type"] <- list(arg$type)
  }
  if (identical(arg$type, "dataset")) {
    if (!arg$geo_type %in% .dataset_geo_types) {
      stop("A dataset argument `", name, "` needs a dataset geo_type, got `",
           arg$geo_type, "`.", call. = FALSE)
    }
  } else if (!identical(arg$geo_type, arg$type) &&
             !(isTRUE(arg$positional) && identical(arg$geo_type, "string"))) {
    stop("Argument `", name, "` has geo_type `", arg$geo_type,
         "` but type `", arg$type, "`; they must match unless type is `dataset`.",
         call. = FALSE)
  }

  # Invariant 4: repeatable implies an unbounded count (D-48). The bound and
  # fixed-nargs errors apply to options only (D-61); a repeatable positional may
  # be a variadic slot with a finite max_count and nargs > 1.
  if (isTRUE(arg$repeatable)) {
    if (!("max_count" %in% names(overrides))) {
      arg["max_count"] <- list(2147483647L)
    } else if (!isTRUE(arg$positional) &&
               !identical(as.integer(arg$max_count), 2147483647L)) {
      stop("Repeatable argument `", name, "` must have an unbounded max_count.",
           call. = FALSE)
    }
    if (!isTRUE(arg$positional) && is.numeric(arg$nargs) && length(arg$nargs) == 1L &&
        !is.na(arg$nargs) && arg$nargs > 1) {
      stop("Repeatable argument `", name, "` cannot have fixed nargs = ",
           arg$nargs, ".", call. = FALSE)
    }
  }
  arg
}
