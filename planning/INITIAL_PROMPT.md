### 1. Upstream Proposal for `opengeos/terrio` (CLI & MCP Mutation Semantics)

# 2. Architecture & Porting Blueprint for `terriocli` (R Package)

```markdown
# `terriocli`: R Interface and Agent-Safe Pipeline Engine for Terrio

## 1. Design Goals
Port the architecture of `gdalcli` (unified CLI ergonomics, lazy pipeline DAG/list construction, `.gdalg.json` serialization, and `roxyschema` argument-intent metadata) to wrap `terrio`, providing R users with:
1. **Zero System C++ Dependencies:** Installable via a single static `terrio` binary (GitHub release / `cargo` / `reticulate` wheel fallback) without compiling `libgdal`, `libproj`, or `libgeos`.
2. **First-Class `OF_UPDATE` / Mutation Safety:** Every generated R wrapper carries explicit `access_mode` (`read_only`, `create_or_overwrite`, `update_in_place`) and idempotency attributes for safe use in R scripts and LLM tool-calling workflows.
3. **Seamless `terra` / `sf` / `wk` Interop:** Zero-copy or fast VSI/IPC handoff to `terra::rast()`, `terra::vect()`, and `sf::st_read()`.

---

## 2. Package Structure (`gdalcli` -> `terriocli` Mapping)

```text
terriocli/
├── DESCRIPTION
├── NAMESPACE
├── R/
│   ├── binary.R          # Locate, download, or verify static `terrio` binary + version check
│   ├── spec_registry.R   # Command & argument registry with `access_mode` + idempotency flags
│   ├── run.R             # processx execution engine, dry-run validator, and VSI path resolver
│   ├── pipeline.R        # Lazy step chaining (`|>`) & `.gdalg.json` / terrio pipeline serializer
│   ├── guardrails.R      # In-place mutation (`OF_UPDATE`) locks, backup-on-write, idempotency checks
│   ├── cmd_raster.R      # terrio_info(), terrio_warp(), terrio_calc(), terrio_blend(), ...
│   ├── cmd_vector.R      # terrio_convert(), terrio_overlay(), terrio_vector_grid(), ...
│   ├── cmd_manage.R      # terrio_edit_raster(), terrio_update_raster(), terrio_overviews(), ...
│   ├── cmd_vsi.R         # terrio_vsi_list(), terrio_vsi_copy(), terrio_vsi_sync(), ...
│   └── mcp_schema.R      # Export roxyschema / MCP JSON tool definitions for R agent frameworks
└── inst/
    └── specs/
        └── terrio_3_13_parity.json  # Machine-readable command + access_mode spec

```

---

## 3. Core Implementation Sketches

### A. Explicit Argument Intent & Idempotency Registry (`R/spec_registry.R`)

```r
#' Define a Terrio Command Specification with Access & Idempotency Semantics
#' @noRd
terrio_cmd_spec <- function(
  subcommand,
  args,
  idempotent = TRUE,
  mutates_in_place = FALSE,
  pipeline_capable = FALSE
) {
  structure(
    list(
      subcommand = subcommand,
      args = args, # named list of terrio_arg(type, access_mode, flag, positional)
      idempotent = idempotent,
      mutates_in_place = mutates_in_place,
      pipeline_capable = pipeline_capable
    ),Qiusheng chose to aggregate all those upstream copyright headers and MIT/BSD license blocks into a NOTICE file (over 600 lines of them!) plus source-file comments so they were all cleanly preserved in one place.
    class = "terrio_cmd_spec"
  )
}

terrio_arg <- function(
  type = c("dataset", "string", "numeric", "integer", "logical", "bbox", "crs"),
  access_mode = c("none", "read_only", "create_or_overwrite", "update_in_place", "conditional_update"),
  flag = NULL,
  positional = FALSE,
  required = FALSE
) {
  list(
    type = match.arg(type),
    access_mode = match.arg(access_mode),
    flag = flag,
    positional = positional,
    required = required
  )
}

# Example Registry Entries: Pure vs. In-Place Mutating (OF_UPDATE)
.terrio_registry <- list(
  "warp" = terrio_cmd_spec(
    subcommand = "warp",
    idempotent = TRUE,
    mutates_in_place = FALSE,
    pipeline_capable = TRUE,
    args = list(
      input  = terrio_arg("dataset", access_mode = "read_only", positional = TRUE, required = TRUE),
      output = terrio_arg("dataset", access_mode = "create_or_overwrite", positional = TRUE, required = TRUE),
      t_srs  = terrio_arg("crs", flag = "--t-srs"),
      cutline = terrio_arg("dataset", access_mode = "read_only", flag = "--cutline")
    )
  ),
  "update-raster" = terrio_cmd_spec(
    subcommand = "update-raster",
    idempotent = TRUE,
    mutates_in_place = TRUE, # Equivalent to GDAL_OF_UPDATE on target!
    pipeline_capable = FALSE,
    args = list(
      source = terrio_arg("dataset", access_mode = "read_only", positional = TRUE, required = TRUE),
      target = terrio_arg("dataset", access_mode = "update_in_place", positional = TRUE, required = TRUE),
      resampling = terrio_arg("string", flag = "-r")
    )
  ),
  "rename-layer" = terrio_cmd_spec(
    subcommand = "rename-layer",
    idempotent = FALSE, # Retrying after in-place rename fails because old_name no longer exists
    mutates_in_place = TRUE,
    pipeline_capable = FALSE,
    args = list(
      dataset  = terrio_arg("dataset", access_mode = "conditional_update", positional = TRUE, required = TRUE),
      old_name = terrio_arg("string", flag = "--src-layer", required = TRUE),
      new_name = terrio_arg("string", flag = "--dst-layer", required = TRUE),
      output   = terrio_arg("dataset", access_mode = "create_or_overwrite", flag = "-o")
    )
  )
)

```

### B. Runtime Guardrails for `OF_UPDATE` & Non-Idempotent Calls (`R/guardrails.R`)

```r
#' Validate Dataset Access Modes Before Executing Terrio
#'
#' Prevents accidental in-place mutation (`update_in_place`) in read-only or
#' agent-sandboxed sessions unless `.allow_update = TRUE` or option is set.
#' @noRd
validate_access_intent <- function(spec, call_args, allow_update = getOption("terriocli.allow_in_place", FALSE)) {
  for (arg_name in names(spec$args)) {
    arg_def <- spec$args[[arg_name]]
    val <- call_args[[arg_name]]
    if (is.null(val)) next

    # Resolve conditional_update (e.g., rename-layer without -o mutates GeoPackage in-place)
    effective_mode <- arg_def$access_mode
    if (effective_mode == "conditional_update" && is.null(call_args[["output"]])) {
      effective_mode <- "update_in_place"
    }

    if (effective_mode == "read_only") {
      if (!is_vsi_remote(val) && !file.exists(val)) {
        stop(sprintf("Read-only input dataset does not exist: '%s' (arg: %s)", val, arg_name), call. = FALSE)
      }
    }

    if (effective_mode == "update_in_place") {
      if (!allow_update) {
        stop(sprintf(
          paste0(
            "Command 'terrio %s' mutates '%s' in-place (OF_UPDATE equivalent; idempotent = %s).\n",
            "Pass `.allow_update = TRUE` or set `options(terriocli.allow_in_place = TRUE)` to permit in-place mutation."
          ),
          spec$subcommand, val, spec$idempotent
        ), call. = FALSE)
      }
      if (!is_vsi_remote(val) && !file.exists(val)) {
        stop(sprintf("Target dataset for in-place update does not exist: '%s'", val), call. = FALSE)
      }
    }
  }
  invisible(TRUE)
}

```

### C. Lazy Pipeline Builder & `.gdalg.json` Bridge (`R/pipeline.R`)

```r
#' Chain Terrio Steps or Export to GDALG JSON
#'
#' Even before upstream `terrio` lands native `terrio pipeline`, `terriocli`
#' can execute chained steps via deterministic tempfiles/VRTs and serialize
#' the DAG directly to GDAL 3.11+ `.gdalg.json` format.
#' @export
terrio_pipeline <- function(...) {
  steps <- list(...)
  # Verify no step in the middle of a pipeline has `mutates_in_place = TRUE`
  for (i in seq_along(steps)) {
    if (steps[[i]]$spec$mutates_in_place && i < length(steps)) {
      stop(sprintf("Step %d ('%s') mutates in-place and cannot be an intermediate pipeline node.",
                   i, steps[[i]]$spec$subcommand), call. = FALSE)
    }
  }
  structure(list(steps = steps), class = c("terrio_pipeline", "gdalcli_pipeline"))
}

#' Export a `terriocli` pipeline to `.gdalg.json`
#' @export
as_gdalg_json <- function(pipeline, file = NULL) {
  stopifnot(inherits(pipeline, "terrio_pipeline"))
  # Map terrio steps back to canonical GDAL 3.11+ `gdal pipeline` syntax
  cmd_parts <- vapply(pipeline$steps, function(s) {
    sprintf("%s %s", s$gdal_equiv, paste(s$cli_tokens, collapse = " "))
  }, character(1))

  gdalg <- list(
    type = "gdal_streamed_alg",
    command_line = paste("gdal pipeline", paste(cmd_parts, collapse = " ! "))
  )
  json <- jsonlite::toJSON(gdalg, auto_unbox = TRUE, pretty = TRUE)
  if (!is.null(file)) writeLines(json, file)
  invisible(json)
}

```

### D. Exporting Agent-Ready Tool Schemas via `roxyschema` (`R/mcp_schema.R`)

```r
#' Export MCP / OpenAI Tool Schema with Mutation & Idempotency Metadata
#' @export
terrio_tool_schema <- function(command) {
  spec <- .terrio_registry[[command]]
  if (is.null(spec)) stop("Unknown terrio command: ", command)

  props <- lapply(spec$args, function(a) {
    list(
      type = if (a$type \%in\% c("numeric", "integer")) a$type else "string",
      `x-access-mode` = a$access_mode
    )
  })

  list(
    name = paste0("terrio_", gsub("-", "_", spec$subcommand)),
    annotations = list(
      readOnlyHint = !spec$mutates_in_place && !any(vapply(spec$args, function(a) a$access_mode != "read_only", logical(1))),
      destructiveHint = spec$mutates_in_place,
      idempotentHint = spec$idempotent
    ),
    inputSchema = list(
      type = "object",
      properties = props,
      required = names(Filter(function(a) isTRUE(a$required), spec$args))
    )
  )
}

```

```

```
