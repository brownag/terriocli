# Overrides merge and validation for the spec Usage shape (docs/spec-format.md).
# The parser (spec_parse.R) gives drafts; build/access_overrides.json supplies
# the access modes, families and semantics. Base R only. No I/O.

.dataset_geo_types <- c(
  "raster_dataset", "vector_dataset", "pointcloud_dataset", "any_dataset", "path"
)
.access_modes <- c(
  "none", "read_only", "create_or_overwrite", "update_in_place",
  "conditional_update", "destructive_fs"
)
.strong_modes <- c("update_in_place", "conditional_update", "destructive_fs")
.geo_types <- c(
  "string", "integer", "real", "boolean", "raster_dataset", "vector_dataset",
  "pointcloud_dataset", "any_dataset", "crs", "bounding_box", "path"
)
.arg_types <- c("string", "integer", "real", "boolean", "dataset")
.families <- c("raster", "vector", "pointcloud", "multidim", "manage", "vsi", "crs", "meta")
.arg_fields <- c(
  "name", "flag", "aliases", "type", "geo_type", "access_mode",
  "create_when_arg_present", "update_when_arg_present", "description",
  "required", "positional", "position", "nargs", "repeatable", "min_count",
  "max_count", "metavar", "default_value", "choices"
)

# Access-mode defaults (coordinator ruling 1, fails closed): a positional not
# named in an override keeps the parser's `read_only`, so an unclassified
# dataset gets an existence check, not a silent overwrite. An option not named
# keeps `none`. Group parents (`ov` NULL) get `family` NULL and are not validated.
#' Merge one command's overrides into its parsed Usage
#' @noRd
.apply_overrides <- function(usage, ov) {
  if (is.null(ov)) {
    usage["family"] <- list(NULL)
    return(usage)
  }
  if (is.null(ov$family)) {
    stop("Override for `", usage$full_path, "` has no `family`.", call. = FALSE)
  }

  parsed <- c(usage$input_arguments, usage$output_arguments, usage$input_output_arguments)
  is_pos <- vapply(parsed, function(a) isTRUE(a$positional), logical(1))
  pos <- parsed[is_pos]
  pos <- pos[order(vapply(pos, function(a) as.integer(a$position), integer(1)))]
  opts <- parsed[!is_pos]

  if (!is.null(ov$positionals)) {
    old <- pos
    pos <- lapply(seq_along(ov$positionals), function(i) {
      o <- ov$positionals[[i]]
      if (is.null(o$name)) {
        stop("Positional override ", i, " for `", usage$full_path, "` has no `name`.", call. = FALSE)
      }
      tpl <- if (i <= length(old)) old[[i]] else .blank_arg(o$name)
      tpl$name <- o$name
      tpl$positional <- TRUE
      tpl$position <- i - 1L
      .patch_arg(tpl, o[setdiff(names(o), "name")])
    })
  }

  all <- c(pos, opts)
  all_names <- vapply(all, function(a) a$name, character(1))
  unknown <- setdiff(names(ov$args), all_names)
  if (length(unknown)) {
    stop("Override for `", usage$full_path, "` names unknown args: ",
         paste0("`", unknown, "`", collapse = ", "), call. = FALSE)
  }
  for (nm in names(ov$args)) {
    idx <- which(all_names == nm)
    all[[idx]] <- .patch_arg(all[[idx]], ov$args[[nm]])
  }

  all <- lapply(all, function(a) {
    if (a$geo_type %in% .dataset_geo_types) {
      a$type <- "dataset"
    } else if (identical(a$type, "dataset")) {
      a$type <- "string"
    }
    a
  })

  if (!is.null(ov$semantics)) {
    usage$semantics <- utils::modifyList(as.list(usage$semantics), ov$semantics)
  }
  usage$family <- ov$family
  b <- .bucket_args(all)
  usage$input_arguments <- b$input
  usage$output_arguments <- b$output
  usage$input_output_arguments <- b$input_output
  usage
}

#' Validate one merged Usage; stop with every problem found
#'
#' Group parents (`family` NULL) are skipped. Warnings are not used: a weak
#' basis (`update_when_arg_present`) accepts `mutates_in_place` TRUE or FALSE.
#' @noRd
.validate_usage <- function(usage) {
  if (is.null(usage$family)) {
    return(invisible(usage))
  }
  label <- if (is.null(usage$full_path)) usage$name else usage$full_path
  probs <- character()
  add <- function(msg) probs <<- c(probs, msg)

  all <- c(usage$input_arguments, usage$output_arguments, usage$input_output_arguments)
  arg_names <- vapply(all, function(a) a$name, character(1))

  if (!usage$family %in% .families) {
    add(sprintf("family `%s` is not a valid family", as.character(usage$family)))
  }
  for (a in all) {
    who <- paste0("arg `", a$name, "`")
    if (!a$access_mode %in% .access_modes) {
      add(sprintf("%s: access_mode `%s` is not valid", who, a$access_mode))
    }
    if (!a$geo_type %in% .geo_types) {
      add(sprintf("%s: geo_type `%s` is not valid", who, a$geo_type))
    }
    if (!a$type %in% .arg_types) {
      add(sprintf("%s: type `%s` is not valid", who, a$type))
    }
    if (identical(a$access_mode, "conditional_update") && is.null(a$create_when_arg_present)) {
      add(sprintf("%s: conditional_update needs create_when_arg_present", who))
    }
    cw <- a$create_when_arg_present
    if (!is.null(cw) && !cw %in% arg_names) {
      add(sprintf("%s: create_when_arg_present `%s` names no arg", who, cw))
    }
    for (u in unlist(a$update_when_arg_present)) {
      if (!u %in% arg_names) {
        add(sprintf("%s: update_when_arg_present `%s` names no arg", who, u))
      }
    }
  }

  positions <- sort(as.integer(unlist(lapply(
    Filter(function(a) isTRUE(a$positional), all), function(a) a$position
  ))))
  if (!identical(positions, seq_along(positions) - 1L)) {
    add("positional positions must be contiguous from 0")
  }

  outputs <- length(usage$output_arguments) + length(usage$input_output_arguments)
  if (isTRUE(usage$semantics$read_only) && outputs > 0L) {
    add("read_only is TRUE but the command has output or update args")
  }

  strong <- any(vapply(all, function(a) a$access_mode %in% .strong_modes, logical(1)))
  weak <- any(vapply(all, function(a) length(a$update_when_arg_present) > 0L, logical(1)))
  mutates <- isTRUE(usage$semantics$mutates_in_place)
  if (strong && !mutates) {
    add("mutates_in_place is FALSE but an arg is update_in_place, conditional_update or destructive_fs")
  }
  if (!strong && !weak && mutates) {
    add("mutates_in_place is TRUE but no arg modifies in place")
  }

  if (length(probs)) {
    stop(paste0("Invalid usage `", label, "`:\n",
                paste0("  - ", probs, collapse = "\n")), call. = FALSE)
  }
  invisible(usage)
}

#' Compare terrio command keys with an overrides list
#'
#' Returns the keys with no override (`missing`) and the override keys that
#' are not terrio commands (`extra`). `_comment` is ignored.
#' @noRd
.check_override_keys <- function(command_keys, ov) {
  keys <- setdiff(names(ov), "_comment")
  list(
    missing = setdiff(command_keys, keys),
    extra = setdiff(keys, command_keys)
  )
}

# Split args into the three buckets by access_mode, keeping order.
.bucket_args <- function(args) {
  mode <- vapply(args, function(a) a$access_mode, character(1))
  list(
    input = unname(args[mode %in% c("none", "read_only")]),
    output = unname(args[mode == "create_or_overwrite"]),
    input_output = unname(args[mode %in% .strong_modes])
  )
}

# A positional with every spec field present, used when an override adds one
# that the parser did not see.
.blank_arg <- function(name) {
  list(
    name = name, flag = NULL, aliases = list(), type = "string",
    geo_type = "string", access_mode = "read_only",
    create_when_arg_present = NULL, update_when_arg_present = list(),
    description = "", required = FALSE, positional = TRUE, position = NULL,
    nargs = 1L, repeatable = FALSE, min_count = 0L, max_count = 1L,
    metavar = NULL, default_value = NULL, choices = list()
  )
}

# Set each field of `patch` on `arg`. NULL values are kept as NULL elements.
.patch_arg <- function(arg, patch) {
  for (f in names(patch)) {
    if (!f %in% .arg_fields) {
      stop("Unknown arg field `", f, "` in override.", call. = FALSE)
    }
    arg[f] <- list(patch[[f]])
  }
  arg
}
