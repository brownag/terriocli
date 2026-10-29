# Shared fixtures for spec-based tests. Shape follows the spec contract in
# docs/spec-format.md (section 4 of planning/EXECUTION_PLAN_1.md). The commands
# below are hand-written post-override values for terrio 0.5.0 @ 48844b1.

# Build one Arg with every spec field present. NULL fields are kept (list()
# does not drop them), matching jsonlite::fromJSON(simplifyVector = FALSE).
.fx_arg <- function(name,
                    flag = NULL,
                    aliases = list(),
                    type = "string",
                    geo_type = "string",
                    access_mode = "none",
                    create_when_arg_present = NULL,
                    update_when_arg_present = list(),
                    description = "",
                    required = FALSE,
                    positional = FALSE,
                    position = NULL,
                    nargs = 1L,
                    repeatable = FALSE,
                    min_count = 0L,
                    max_count = 1L,
                    metavar = NULL,
                    default_value = NULL,
                    choices = list()) {
  list(
    name = name,
    flag = flag,
    aliases = aliases,
    type = type,
    geo_type = geo_type,
    access_mode = access_mode,
    create_when_arg_present = create_when_arg_present,
    update_when_arg_present = update_when_arg_present,
    description = description,
    required = required,
    positional = positional,
    position = position,
    nargs = nargs,
    repeatable = repeatable,
    min_count = min_count,
    max_count = max_count,
    metavar = metavar,
    default_value = default_value,
    choices = choices
  )
}

# Build one command, sorting its args into the three buckets by access_mode:
# create_or_overwrite -> output; update_in_place, conditional_update,
# destructive_fs -> input_output; read_only, none -> input.
.fx_command <- function(name, full_path, family, description, semantics, args) {
  bucket <- vapply(args, function(a) {
    if (a$access_mode == "create_or_overwrite") {
      "output_arguments"
    } else if (a$access_mode %in% c("update_in_place", "conditional_update", "destructive_fs")) {
      "input_output_arguments"
    } else {
      "input_arguments"
    }
  }, character(1))
  pick <- function(b) unname(args[bucket == b])
  list(
    name = name,
    full_path = full_path,
    description = description,
    family = family,
    input_arguments = pick("input_arguments"),
    output_arguments = pick("output_arguments"),
    input_output_arguments = pick("input_output_arguments"),
    subalgorithms = list(),
    semantics = semantics
  )
}

fixture_spec <- function() {
  sem <- function(idempotent, mutates_in_place, read_only, pipeline_streamable) {
    list(
      idempotent = idempotent,
      mutates_in_place = mutates_in_place,
      read_only = read_only,
      pipeline_streamable = pipeline_streamable
    )
  }

  commands <- list()

  commands[["warp"]] <- .fx_command(
    name = "warp",
    full_path = "terrio warp",
    family = "raster",
    description = "Reproject and resample rasters (like gdalwarp)",
    semantics = sem(TRUE, FALSE, FALSE, TRUE),
    args = list(
      .fx_arg("input", type = "dataset", geo_type = "raster_dataset",
              access_mode = "read_only", description = "The input rasters, then the output path. `@FILE` reads input paths from FILE, one per line",
              required = TRUE, positional = TRUE, position = 0L, repeatable = TRUE,
              min_count = 1L, max_count = 2147483647L, metavar = "PATHS"),
      .fx_arg("output", type = "dataset", geo_type = "raster_dataset",
              access_mode = "create_or_overwrite", description = "The output path, after the input rasters",
              required = TRUE, positional = TRUE, position = 1L,
              min_count = 1L, max_count = 1L, metavar = "PATHS"),
      .fx_arg("t_srs", flag = "--t-srs", aliases = list("--t-srs"), type = "string", geo_type = "crs",
              description = "The output CRS: `EPSG:4326`, WKT, a PROJ string, or a file holding one. By default, the first input's",
              metavar = "CRS"),
      .fx_arg("tr", flag = "--tr", aliases = list("--tr"), type = "real", geo_type = "real",
              nargs = 2L, description = "The output resolution, in output CRS units",
              metavar = "XRES YRES"),
      .fx_arg("cutline", flag = "--cutline", aliases = list("--cutline"), type = "dataset",
              geo_type = "vector_dataset", access_mode = "read_only",
              description = "A vector file whose polygons mask the sources", metavar = "CUTLINE"),
      .fx_arg("tap", flag = "--tap", aliases = list("--tap"), type = "boolean", geo_type = "boolean",
              nargs = 0L, description = "Align the output extent on multiples of `--tr`")
    )
  )

  commands[["info"]] <- .fx_command(
    name = "info",
    full_path = "terrio info",
    family = "meta",
    description = "Summarize a raster, vector dataset or point cloud",
    semantics = sem(TRUE, FALSE, TRUE, FALSE),
    args = list(
      .fx_arg("input", type = "dataset", geo_type = "any_dataset", access_mode = "read_only",
              description = "The dataset: a path, URL, `s3://` or `gs://` object, or zip archive",
              required = TRUE, positional = TRUE, position = 0L, min_count = 1L, metavar = "INPUT"),
      .fx_arg("json", flag = "--json", aliases = list("--json"), type = "boolean", geo_type = "boolean",
              nargs = 0L, description = "Print JSON"),
      .fx_arg("layer", flag = "--layer", aliases = list("-l", "--layer"), type = "string",
              geo_type = "string", repeatable = TRUE, min_count = 0L, max_count = 2147483647L,
              description = "Only these layers of a vector dataset", metavar = "LAYERS")
    )
  )

  commands[["update-raster"]] <- .fx_command(
    name = "update-raster",
    full_path = "terrio update-raster",
    family = "raster",
    description = "Write a raster into an existing GeoTIFF, reprojected to its grid (like gdal raster update)",
    semantics = sem(TRUE, TRUE, FALSE, FALSE),
    args = list(
      .fx_arg("input", type = "dataset", geo_type = "raster_dataset", access_mode = "read_only",
              description = "The source raster", required = TRUE, positional = TRUE, position = 0L,
              min_count = 1L, metavar = "INPUT"),
      .fx_arg("output", type = "dataset", geo_type = "raster_dataset", access_mode = "update_in_place",
              description = "The destination GeoTIFF, updated in place", required = TRUE,
              positional = TRUE, position = 1L, min_count = 1L, metavar = "OUTPUT"),
      .fx_arg("resampling", flag = "--resampling", aliases = list("-r", "--resampling"),
              type = "string", geo_type = "string",
              description = "The resampling: nearest, bilinear, cubic, cubicspline, lanczos, average, rms, mode, min, max, med, q1, q3, sum",
              default_value = "nearest", choices = list(), metavar = "RESAMPLING")
    )
  )

  commands[["rename-layer"]] <- .fx_command(
    name = "rename-layer",
    full_path = "terrio rename-layer",
    family = "vector",
    description = "Rename vector layers, in place in GeoPackages or on output (like gdal vector rename-layer)",
    semantics = sem(FALSE, TRUE, FALSE, FALSE),
    args = list(
      .fx_arg("input", type = "dataset", geo_type = "vector_dataset",
              access_mode = "conditional_update", create_when_arg_present = "output",
              description = "The input vector dataset", required = TRUE, positional = TRUE,
              position = 0L, min_count = 1L, metavar = "INPUT"),
      .fx_arg("output", type = "dataset", geo_type = "vector_dataset",
              access_mode = "create_or_overwrite",
              description = "The output dataset. Without it, a GeoPackage input is changed in place",
              positional = TRUE, position = 1L, metavar = "OUTPUT"),
      .fx_arg("input_layer", flag = "--input-layer", aliases = list("-l", "--input-layer", "--layer"),
              type = "string", geo_type = "string",
              description = "The layer to rename to --output-layer (needed when there are several layers)",
              metavar = "INPUT_LAYER"),
      .fx_arg("output_layer", flag = "--output-layer", aliases = list("--output-layer", "--nln"),
              type = "string", geo_type = "string",
              description = "The new name of --input-layer, or of the only layer", metavar = "NAME")
    )
  )

  # convert mutates only via update_when_arg_present (append/overwrite); the
  # guardrails resolve that per call, and the 3.3 validator only warns for it.
  commands[["convert"]] <- .fx_command(
    name = "convert",
    full_path = "terrio convert",
    family = "manage",
    description = "Convert a dataset to another format, optionally reprojecting it. Point clouds convert to LAS, LAZ, COPC or vector point layers",
    semantics = sem(FALSE, FALSE, FALSE, TRUE),
    args = list(
      .fx_arg("input", type = "dataset", geo_type = "any_dataset", access_mode = "read_only",
              description = "The input dataset", required = TRUE, positional = TRUE, position = 0L,
              min_count = 1L, metavar = "INPUT"),
      .fx_arg("output", type = "dataset", geo_type = "any_dataset", access_mode = "create_or_overwrite",
              update_when_arg_present = list("append", "overwrite"),
              description = "The output path", required = TRUE, positional = TRUE, position = 1L,
              min_count = 1L, metavar = "OUTPUT"),
      .fx_arg("append", flag = "--append", aliases = list("--append"), type = "boolean", geo_type = "boolean",
              nargs = 0L,
              description = "Add the features to the layers of an existing output (a GeoPackage, or the tiles of a PMTiles or MBTiles archive)"),
      .fx_arg("overwrite", flag = "--overwrite", aliases = list("--overwrite"), type = "boolean",
              geo_type = "boolean", nargs = 0L,
              description = "Replace the layers of the same name in an existing output (other GeoPackage layers stay)")
    )
  )

  commands[["vsi delete"]] <- .fx_command(
    name = "delete",
    full_path = "terrio vsi delete",
    family = "vsi",
    description = "Delete a file, or a directory and its contents with -r (like `gdal vsi delete`). Refuses empty paths, roots, the home and current directories, whole buckets, archives and HTTP",
    semantics = sem(TRUE, TRUE, FALSE, FALSE),
    args = list(
      .fx_arg("path", type = "dataset", geo_type = "path", access_mode = "destructive_fs",
              description = "The file or directory to delete", required = TRUE, positional = TRUE,
              position = 0L, min_count = 1L, metavar = "PATH"),
      .fx_arg("recursive", flag = "--recursive", aliases = list("-r", "--recursive"), type = "boolean",
              geo_type = "boolean", nargs = 0L,
              description = "Delete a directory and everything below it")
    )
  )

  commands[["translate"]] <- .fx_command(
    name = "translate",
    full_path = "terrio translate",
    family = "raster",
    description = "Subset, resize, rescale or change the type of a raster (like gdal_translate)",
    semantics = sem(TRUE, FALSE, FALSE, TRUE),
    args = list(
      .fx_arg("input", type = "dataset", geo_type = "raster_dataset", access_mode = "read_only",
              description = "The input raster", required = TRUE, positional = TRUE, position = 0L,
              min_count = 1L, metavar = "INPUT"),
      .fx_arg("output", type = "dataset", geo_type = "raster_dataset", access_mode = "create_or_overwrite",
              description = "The output path", required = TRUE, positional = TRUE, position = 1L,
              min_count = 1L, metavar = "OUTPUT"),
      .fx_arg("ot", flag = "--ot", aliases = list("--ot"), type = "string", geo_type = "string",
              description = "The output data type (Byte, Int16, UInt16, Int32, UInt32, Float32, Float64...)",
              metavar = "OT"),
      .fx_arg("outsize", flag = "--outsize", aliases = list("--outsize"), type = "string",
              geo_type = "string", nargs = 2L,
              description = "The output size, in pixels or as a percentage (`50%`); 0 keeps the aspect ratio",
              metavar = "WIDTH HEIGHT"),
      .fx_arg("tr", flag = "--tr", aliases = list("--tr"), type = "real", geo_type = "real",
              nargs = 2L, description = "The output resolution", metavar = "XRES YRES"),
      .fx_arg("resampling", flag = "--resampling", aliases = list("-r", "--resampling"),
              type = "string", geo_type = "string", choices = list(),
              description = "Resampling when resizing: near, bilinear, cubic, cubicspline, lanczos, average, rms, mode",
              metavar = "RESAMPLING")
    )
  )

  list(
    terrio_version = "0.5.0",
    terrio_commit = "48844b1",
    source = "help-parse",
    generated = "2026-10-29",
    commands = commands
  )
}

fixture_help <- function(name) {
  readLines(testthat::test_path("fixtures/help", paste0(name, ".txt")), warn = FALSE)
}
