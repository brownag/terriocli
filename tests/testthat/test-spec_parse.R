find_arg <- function(args, name) {
  hit <- Filter(function(a) identical(a$name, name), args)
  testthat::expect_length(hit, 1L)
  hit[[1]]
}

fixture_help_long <- function(name) {
  readLines(testthat::test_path("fixtures/help-long", paste0(name, ".txt")),
            warn = FALSE)
}

test_that("warp: one repeatable paths positional with min_count 2", {
  u <- .parse_terrio_help(fixture_help("warp"), "warp")
  expect_equal(u$name, "warp")
  expect_equal(u$full_path, "terrio warp")
  expect_equal(u$description, "Reproject and resample rasters (like gdalwarp)")
  pos <- Filter(function(a) isTRUE(a$positional), u$input_arguments)
  expect_length(pos, 1L)
  expect_equal(pos[[1]]$name, "paths")
  expect_true(pos[[1]]$repeatable)
  expect_equal(pos[[1]]$min_count, 2L)
  expect_equal(pos[[1]]$max_count, 2147483647L)
  expect_equal(pos[[1]]$position, 0L)
  expect_match(pos[[1]]$description, "^The input rasters, then the output path")
})

test_that("warp: --tr takes two values and -r/--resampling defaults to near", {
  u <- .parse_terrio_help(fixture_help("warp"), "warp")
  tr <- find_arg(u$input_arguments, "tr")
  expect_equal(tr$nargs, 2L)
  expect_equal(tr$metavar, "XRES YRES")
  expect_equal(tr$flag, "--tr")
  rs <- find_arg(u$input_arguments, "resampling")
  expect_equal(rs$default_value, "near")
  expect_equal(unlist(rs$aliases), c("-r", "--resampling"))
  expect_false(grepl("[default:", rs$description, fixed = TRUE))
  fmt <- find_arg(u$input_arguments, "format")
  expect_true("--of" %in% unlist(fmt$aliases))
  expect_equal(find_arg(u$input_arguments, "kernel_version")$default_value, "3.12")
  expect_equal(find_arg(u$input_arguments, "kernel_version")$type, "real")
})

test_that("options carry access_mode none and no positional role", {
  u <- .parse_terrio_help(fixture_help("warp"), "warp")
  for (a in u$input_arguments) {
    if (!isTRUE(a$positional)) {
      expect_equal(a$access_mode, "none")
      expect_false(a$repeatable)
    }
  }
  expect_equal(u$semantics$mutates_in_place, FALSE)
  expect_true(is.na(u$semantics$idempotent))
  expect_true(is.na(u$family))
  expect_length(u$output_arguments, 0L)
  expect_length(u$input_output_arguments, 0L)
})

test_that("rename-layer: optional OUTPUT at position 1, --nln is an alias", {
  u <- .parse_terrio_help(fixture_help("rename-layer"), "rename-layer")
  out <- find_arg(u$input_arguments, "output")
  expect_true(out$positional)
  expect_equal(out$position, 1L)
  expect_false(out$required)
  expect_equal(out$min_count, 0L)
  expect_equal(out$max_count, 1L)
  expect_equal(out$access_mode, "read_only")
  ol <- find_arg(u$input_arguments, "output_layer")
  expect_true(all(c("--output-layer", "--nln") %in% unlist(ol$aliases)))
  expect_equal(ol$metavar, "NAME")
  inl <- find_arg(u$input_arguments, "input_layer")
  expect_true(all(c("-l", "--input-layer", "--layer") %in% unlist(inl$aliases)))
  inp <- find_arg(u$input_arguments, "input")
  expect_true(inp$required)
  expect_equal(inp$position, 0L)
})

test_that("info: --json is a boolean flag", {
  u <- .parse_terrio_help(fixture_help("info"), "info")
  js <- find_arg(u$input_arguments, "json")
  expect_equal(js$type, "boolean")
  expect_equal(js$nargs, 0L)
  expect_null(js$metavar)
  expect_equal(find_arg(u$input_arguments, "layer")$metavar, "LAYERS")
})

test_that("_root: subalgorithms contain rename-layer and not help", {
  u <- .parse_terrio_help(fixture_help("_root"), "_root")
  nms <- vapply(u$subalgorithms, function(s) s$name, character(1))
  expect_true("rename-layer" %in% nms)
  expect_false("help" %in% nms)
  expect_equal(u$full_path, "terrio")
  expect_equal(.list_subcommands(fixture_help("_root"))[1], "info")
  expect_false("help" %in% .list_subcommands(fixture_help("_root")))
  expect_true("centroid" %in% nms)
  centroid <- u$subalgorithms[[which(nms == "centroid")]]$description
  expect_false(grepl("[alias", centroid, fixed = TRUE))
})

test_that("edit-raster parses every option except -h/--help", {
  lines <- fixture_help("edit-raster")
  u <- .parse_terrio_help(lines, "edit-raster")
  n_flag_lines <- sum(grepl("^\\s+(-\\w, )?--", lines)) - 1L
  opts <- Filter(function(a) !isTRUE(a$positional), u$input_arguments)
  expect_length(opts, n_flag_lines)
  expect_equal(n_flag_lines, 17L)
  inp <- find_arg(u$input_arguments, "input")
  expect_equal(inp$min_count, 1L)
})

test_that("dem: mode, input, output in order; output repeatable", {
  u <- .parse_terrio_help(fixture_help("dem"), "dem")
  pos <- Filter(function(a) isTRUE(a$positional), u$input_arguments)
  expect_equal(vapply(pos, function(a) a$name, character(1)),
               c("mode", "input", "output"))
  expect_true(pos[[3]]$repeatable)
  expect_equal(pos[[1]]$description, "The processing: hillshade, slope, aspect, color-relief, TRI, TPI or roughness")
  expect_equal(pos[[2]]$description, "The input DEM, then (for color-relief) the color file, then the output path")
  expect_equal(pos[[3]]$description, "")
  expect_equal(find_arg(u$input_arguments, "band")$type, "integer")
})

test_that("pixel-info: [X Y]... is optional and repeatable", {
  u <- .parse_terrio_help(
    c("Query pixels", "", "Usage: terrio pixel-info [OPTIONS] <INPUT> [X Y]...", "",
      "Arguments:", "  <INPUT>   The raster", "  [X Y]...  Positions", "", "Options:",
      "  -h, --help  Print help"),
    "pixel-info"
  )
  xy <- find_arg(u$input_arguments, "x_y")
  expect_false(xy$required)
  expect_true(xy$repeatable)
  expect_equal(xy$min_count, 0L)
  expect_equal(xy$position, 1L)
})

test_that("required options from the Usage line are required with min_count 1", {
  u <- .parse_terrio_help(
    c("Buffer", "", "Usage: terrio buffer [OPTIONS] --distance <DISTANCE> <INPUT> <OUTPUT>", "",
      "Arguments:", "  <INPUT>   In", "  <OUTPUT>  Out", "", "Options:",
      "      --distance <DISTANCE>  The distance [alias: --dist]", "      --tap  Flat"),
    "buffer"
  )
  d <- find_arg(u$input_arguments, "distance")
  expect_true(d$required)
  expect_equal(d$min_count, 1L)
  expect_equal(unlist(d$aliases), c("--distance", "--dist"))
  expect_equal(find_arg(u$input_arguments, "input")$position, 0L)
  expect_equal(find_arg(u$input_arguments, "output")$position, 1L)
})

test_that("tags are stripped and choices, defaults and types are inferred", {
  u <- .parse_terrio_help(
    c("Sort", "", "Usage: terrio sort [OPTIONS] <INPUT> <OUTPUT>", "", "Options:",
      "      --method <METHOD>  Hilbert or strtree [default: hilbert] [possible values: hilbert, strtree]",
      "      --band <BAND>      The band [default: 1]",
      "      --zero              Zero it",
      "      --long <LONG>      Long help that",
      "          continues here [aliases: lg, lng]",
      "      --nodata <NODATA>  Value"),
    "sort"
  )
  m <- find_arg(u$input_arguments, "method")
  expect_equal(m$description, "Hilbert or strtree")
  expect_equal(unlist(m$choices), c("hilbert", "strtree"))
  expect_equal(m$default_value, "hilbert")
  expect_equal(m$type, "string")
  expect_equal(find_arg(u$input_arguments, "band")$type, "integer")
  expect_equal(find_arg(u$input_arguments, "band")$default_value, "1")
  expect_equal(find_arg(u$input_arguments, "zero")$type, "boolean")
  lg <- find_arg(u$input_arguments, "long")
  expect_equal(lg$description, "Long help that continues here")
  expect_true(all(c("lg", "lng") %in% unlist(lg$aliases)))
  expect_equal(find_arg(u$input_arguments, "nodata")$type, "string")
  expect_null(find_arg(u$input_arguments, "nodata")$default_value)
})

test_that("reserved R words get a trailing underscore", {
  u <- .parse_terrio_help(
    c("X", "", "Usage: terrio x [OPTIONS]", "", "Options:",
      "      --if <IF>  A", "      --for  B"),
    "x"
  )
  expect_equal(vapply(u$input_arguments, function(a) a$name, character(1)),
               c("if_", "for_"))
})

test_that("group parents have no arguments and list their subcommands", {
  txt <- c("Filter things", "", "Usage: terrio filter <COMMAND>", "", "Commands:",
           "  smrf    Classify ground [alias: sm]", "  help    Print help", "",
           "Options:", "  -h, --help  Print help")
  u <- .parse_terrio_help(txt, "filter")
  expect_length(u$input_arguments, 0L)
  expect_equal(vapply(u$subalgorithms, function(s) s$name, character(1)), "smrf")
  expect_equal(u$subalgorithms[[1]]$description, "Classify ground")
  expect_equal(.list_subcommands(txt), "smrf")
})

test_that("subcommand path sets name and full_path", {
  u <- .parse_terrio_help(
    c("Delete", "", "Usage: terrio vsi delete [OPTIONS] <PATH>", "", "Arguments:",
      "  <PATH>  The file", "", "Options:", "  -r, --recursive  Recurse"),
    "vsi delete"
  )
  expect_equal(u$name, "delete")
  expect_equal(u$full_path, "terrio vsi delete")
  expect_equal(find_arg(u$input_arguments, "recursive")$aliases[[1]], "-r")
})

test_that("every captured fixture parses without error", {
  for (f in c("warp", "info", "update-raster", "rename-layer", "convert",
              "translate", "vsi-delete", "dem", "edit-raster", "_root")) {
    path <- if (f == "vsi-delete") "vsi delete" else f
    u <- .parse_terrio_help(fixture_help(f), path)
    expect_type(u, "list")
  }
})

test_that("short-only options are parsed; their values are not positionals", {
  u <- .parse_terrio_help(
    c("Get pos", "", "Usage: terrio lineref get-pos [OPTIONS] --parts <PATH> -x <X> -y <Y>", "",
      "Options:",
      "      --parts <PATH>        The parts",
      "  -x <X>                    The X coordinate (-x)",
      "  -y <Y>                    The Y coordinate (-y)",
      "      --json                Print JSON",
      "  -h, --help                Print help"),
    "lineref get-pos"
  )
  expect_length(Filter(function(a) isTRUE(a$positional), u$input_arguments), 0L)
  x <- find_arg(u$input_arguments, "x")
  expect_equal(x$flag, "-x")
  expect_true(x$required)
  expect_equal(x$nargs, 1L)
  expect_equal(x$description, "The X coordinate (-x)")
  expect_equal(length(u$input_arguments), 4L)
})

test_that("convert: options from every options section are parsed, in order", {
  lines <- fixture_help("convert")
  u <- .parse_terrio_help(lines, "convert")
  opts <- Filter(function(a) !isTRUE(a$positional), u$input_arguments)
  n_lines <- sum(grepl("^\\s+(-\\w, )?--", lines)) -
    sum(grepl("^\\s+(-\\w, )?--(help|version)\\b", lines))
  expect_equal(length(opts), n_lines)
  flags <- vapply(opts, function(a) a$flag, character(1))
  expect_true("--bounds" %in% flags)
  expect_true("--z-range" %in% flags)
  expect_false(any(c("--help", "--version") %in% flags))
  # The Options: block comes first, then the other sections in file order.
  main_block <- .help_block(lines, "Options:")
  main_flags <- sub("^\\s+(-\\w, )?(--[a-z][a-z-]*).*$", "\\2",
                    main_block[grepl("^\\s+(-\\w, )?--", main_block)])
  main_flags <- main_flags[!(main_flags %in% c("--help", "--version"))]
  expect_equal(flags[seq_along(main_flags)], main_flags)
})

test_that("a group with no arguments does not crash on the name map", {
  u <- .parse_terrio_help(c("Mcp", "", "Usage: terrio mcp", "", "Options:",
                            "  -h, --help  Print help"), "mcp")
  expect_length(u$input_arguments, 0L)
})

test_that("long layout: as-features parses every entry across blank separators", {
  u <- .parse_terrio_help(fixture_help_long("as-features"), "as-features")
  args <- u$input_arguments
  pos <- Filter(function(a) isTRUE(a$positional), args)
  expect_equal(vapply(pos, function(a) a$name, character(1)),
               c("input", "output"))
  expect_equal(pos[[1]]$description, "The input raster")
  expect_equal(pos[[2]]$description, "The output vector dataset")
  gt <- find_arg(args, "geometry_type")
  expect_equal(gt$default_value, "none")
  expect_equal(gt$description, paste("The geometry of the features: none",
    "(an attribute table), point (pixel centres) or polygon (pixel squares)"))
  expect_false(grepl("[default:", gt$description, fixed = TRUE))
  ol <- find_arg(args, "output_layer")
  expect_equal(ol$default_value, "pixels")
  expect_true("--nln" %in% unlist(ol$aliases))
  expect_equal(find_arg(args, "skip_nodata")$type, "boolean")
  expect_equal(find_arg(args, "include_xy")$type, "boolean")
  expect_length(Filter(function(a) !isTRUE(a$positional), args), 9L)
})

test_that("long layout: vsi delete parses label-only entries", {
  u <- .parse_terrio_help(fixture_help_long("vsi-delete"), "vsi delete")
  expect_equal(find_arg(u$input_arguments, "path")$description,
               "The file or directory to delete")
  rec <- find_arg(u$input_arguments, "recursive")
  expect_equal(rec$flag, "--recursive")
  expect_equal(rec$aliases[[1]], "-r")
  expect_equal(find_arg(u$input_arguments, "quiet")$aliases[[1]], "-q")
  expect_equal(find_arg(u$input_arguments, "json")$type, "boolean")
  expect_equal(find_arg(u$input_arguments, "stats")$description,
               "Print the HTTP requests sent and bytes received to standard error")
  expect_length(Filter(function(a) !isTRUE(a$positional), u$input_arguments), 4L)
})

test_that("long layout: warp keeps nargs, defaults and positional counts", {
  u <- .parse_terrio_help(fixture_help_long("warp"), "warp")
  pos <- Filter(function(a) isTRUE(a$positional), u$input_arguments)
  expect_length(pos, 1L)
  expect_equal(pos[[1]]$name, "paths")
  expect_equal(pos[[1]]$min_count, 2L)
  expect_equal(pos[[1]]$description,
               "The input rasters, then the output path. `@FILE` reads input paths from FILE, one per line")
  tr <- find_arg(u$input_arguments, "tr")
  expect_equal(tr$nargs, 2L)
  expect_equal(tr$metavar, "XRES YRES")
  expect_equal(find_arg(u$input_arguments, "resampling")$default_value, "near")
  kv <- find_arg(u$input_arguments, "kernel_version")
  expect_equal(kv$default_value, "3.12")
  expect_equal(kv$type, "real")
})

test_that("long layout: an empty line inside an entry does not truncate it", {
  u <- .parse_terrio_help(
    c("X", "", "Usage: terrio x [OPTIONS] <INPUT>", "", "Arguments:",
      "  <INPUT>", "          The first line", "", "          The second line", "",
      "Options:",
      "      --mode <MODE>", "          Pick a mode", "", "          [default: a]",
      "          [possible values: a, b]", "",
      "      --flag", "          Toggle it", "",
      "      --other", "          Other"),
    "x"
  )
  expect_equal(find_arg(u$input_arguments, "input")$description,
               "The first line The second line")
  m <- find_arg(u$input_arguments, "mode")
  expect_equal(m$description, "Pick a mode")
  expect_equal(m$default_value, "a")
  expect_equal(unlist(m$choices), c("a", "b"))
  expect_equal(find_arg(u$input_arguments, "flag")$description, "Toggle it")
  expect_equal(find_arg(u$input_arguments, "other")$description, "Other")
})

test_that("help records and .blank_arg are built by .new_arg", {
  u <- .parse_terrio_help(fixture_help_long("warp"), "warp")
  args <- c(u$input_arguments, u$output_arguments, u$input_output_arguments)
  expect_gt(length(args), 0L)
  for (a in args) {
    expect_identical(names(a), .arg_fields)
  }
  expect_identical(.blank_arg("x"), .new_arg("x"))
})
