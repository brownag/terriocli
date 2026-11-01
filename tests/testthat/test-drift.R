# Read one minimal help fixture.
drift_help <- function(name) {
  readLines(
    testthat::test_path("fixtures/help-drift", paste0(name, ".txt")),
    warn = FALSE
  )
}

# The base tree: a dashed command, a nested command, the root and mcp.
drift_fixture_tree <- function() {
  list(
    `_root` = drift_help("_root"),
    `update-raster` = drift_help("update-raster"),
    `vsi delete` = drift_help("vsi-delete"),
    mcp = drift_help("mcp")
  )
}

# Replace the first line containing `from` (fixed match).
sub_line <- function(x, from, to) {
  i <- grep(from, x, fixed = TRUE)[1]
  stopifnot(!is.na(i))
  x[i] <- sub(from, to, x[i], fixed = TRUE)
  x
}

# Insert option lines just before the `-h, --help` entry.
add_option <- function(x, lines) {
  i <- grep("^  -h, --help", x)[1]
  stopifnot(!is.na(i))
  append(x, lines, after = i - 1L)
}

# Drop an option entry (head line plus its continuation lines).
drop_option <- function(x, flag) {
  start <- grep(paste0("--", flag, "([[:space:]]|$)"), x)[1]
  stopifnot(!is.na(start))
  rest <- seq.int(start + 1L, length(x))
  next_head <- rest[grepl("^ {1,6}\\S", x[rest])][1]
  end <- if (is.na(next_head)) length(x) else next_head - 1L
  x[-seq.int(start, end)]
}

# Mock processx::run; `stdout` maps a help path (space separated, "" for the
# root) to the help text it prints. Mirrors mock_run() in test-binary.R.
mock_help_run <- function(stdout, status = 0L, env = parent.frame()) {
  counter <- new.env(parent = emptyenv())
  counter$n <- 0L
  testthat::local_mocked_bindings(
    run = function(command, args = NULL, ...) {
      counter$n <- counter$n + 1L
      path <- paste(setdiff(args, "--help"), collapse = " ")
      if (!nzchar(path)) {
        path <- "<root>"
      }
      out <- stdout[[path]]
      if (is.null(out)) {
        stop("unexpected help call: ", path)
      }
      list(status = status, stdout = paste(out, collapse = "\n"), stderr = "")
    },
    .package = "processx",
    .env = env
  )
  counter
}

test_that("capture_help_key recovers root, dashed and nested keys", {
  expect_identical(.capture_help_key(drift_help("_root")), "_root")
  expect_identical(.capture_help_key(drift_help("update-raster")), "update-raster")
  expect_identical(.capture_help_key(drift_help("vsi-delete")), "vsi delete")
  expect_identical(.capture_help_key(drift_help("vsi")), "vsi")
})

test_that("capture_help_key errors without a Usage line", {
  expect_error(
    .capture_help_key("no usage here"),
    "No `Usage:` line",
    fixed = TRUE
  )
})

test_that("read_help_tree keys files by their parsed usage", {
  tree <- .read_help_tree(testthat::test_path("fixtures/help-drift"))
  expect_type(tree, "list")
  expect_setequal(
    names(tree),
    c("_root", "mcp", "update-raster", "vsi delete", "vsi")
  )
  expect_type(tree[["vsi delete"]], "character")
  expect_identical(.capture_help_key(tree[["update-raster"]]), "update-raster")
})

test_that("read_help_tree errors on a missing or empty directory", {
  expect_error(
    .read_help_tree(tempfile("missing-help-tree")),
    "does not exist",
    fixed = TRUE
  )
  expect_error(
    .read_help_tree(withr::local_tempdir()),
    "No `*.txt`",
    fixed = TRUE
  )
})

test_that("capture_help_tree writes one file per visited key", {
  texts <- list(
    drift_help("_root"),
    drift_help("update-raster"),
    drift_help("vsi"),
    drift_help("vsi-delete"),
    drift_help("mcp")
  )
  names(texts) <- c("<root>", "update-raster", "vsi", "vsi delete", "mcp")
  counter <- mock_help_run(texts)
  out <- withr::local_tempdir()

  keys <- .capture_help_tree("fake-terrio", out)

  expect_identical(
    keys,
    c("_root", "update-raster", "vsi", "vsi delete", "mcp")
  )
  expect_identical(counter$n, 5L)
  expect_setequal(
    list.files(out),
    c("_root.txt", "update-raster.txt", "vsi.txt", "vsi-delete.txt", "mcp.txt")
  )
  expect_identical(
    .read_help_tree(out)[["vsi delete"]],
    drift_help("vsi-delete")
  )
})

test_that("capture_help_tree stops on a non-zero help status", {
  mock_help_run(setNames(list(drift_help("_root")), "<root>"), status = 1L)
  expect_error(
    .capture_help_tree("fake-terrio", withr::local_tempdir()),
    "exited 1",
    fixed = TRUE
  )
})

test_that("diff reports a command added", {
  base <- drift_fixture_tree()
  new <- base
  new[["alpha"]] <- drift_help("vsi")

  d <- .diff_help_trees(base, new)

  expect_identical(d$commands_added, "alpha")
  expect_identical(d$commands_removed, character())
  expect_equal(nrow(d$changed), 0L)
  expect_false(.drift_is_empty(d))
})

test_that("diff reports a command removed", {
  base <- drift_fixture_tree()
  new <- base[setdiff(names(base), "update-raster")]

  d <- .diff_help_trees(base, new)

  expect_identical(d$commands_removed, "update-raster")
  expect_identical(d$commands_added, character())
  expect_equal(nrow(d$changed), 0L)
})

test_that("diff reports an option added", {
  base <- drift_fixture_tree()
  new <- base
  new[["update-raster"]] <- add_option(
    base[["update-raster"]],
    c("      --new-opt <VALUE>", "          A new option")
  )

  d <- .diff_help_trees(base, new)

  expect_identical(d$options_added, "update-raster --new-opt")
  expect_identical(d$options_removed, character())
  expect_equal(nrow(d$changed), 0L)
})

test_that("diff reports an option removed", {
  base <- drift_fixture_tree()
  new <- base
  new[["update-raster"]] <- drop_option(base[["update-raster"]], "geometry")

  d <- .diff_help_trees(base, new)

  expect_identical(d$options_removed, "update-raster --geometry")
  expect_identical(d$options_added, character())
  expect_equal(nrow(d$changed), 0L)
})

test_that("diff reports a changed default value", {
  base <- drift_fixture_tree()
  new <- base
  new[["update-raster"]] <- sub_line(
    base[["update-raster"]],
    "[default: nearest]",
    "[default: bilinear]"
  )

  d <- .diff_help_trees(base, new)
  row <- d$changed[d$changed$field == "--resampling.default_value", ]

  expect_equal(nrow(d$changed), 1L)
  expect_identical(row$command, "update-raster")
  expect_identical(row$old, "nearest")
  expect_identical(row$new, "bilinear")
})

test_that("diff reports a changed description", {
  base <- drift_fixture_tree()
  new <- base
  new[["update-raster"]] <- sub_line(
    base[["update-raster"]],
    "Write a raster into an existing GeoTIFF, reprojected to its grid",
    "Write a raster into an existing GeoTIFF"
  )

  d <- .diff_help_trees(base, new)
  row <- d$changed[d$changed$field == "description", ]

  expect_equal(nrow(d$changed), 1L)
  expect_identical(row$command, "update-raster")
  expect_identical(row$old, "Write a raster into an existing GeoTIFF, reprojected to its grid")
  expect_identical(row$new, "Write a raster into an existing GeoTIFF")
})

test_that("diff reports changed required and nargs", {
  base <- drift_fixture_tree()

  req <- base
  req[["update-raster"]] <- sub_line(
    base[["update-raster"]],
    "Usage: terrio update-raster [OPTIONS] <INPUT> <OUTPUT>",
    "Usage: terrio update-raster [OPTIONS] [INPUT] <OUTPUT>"
  )
  dr <- .diff_help_trees(base, req)
  row <- dr$changed[dr$changed$field == "position:0.required", ]
  expect_equal(nrow(dr$changed), 1L)
  expect_identical(row$old, "TRUE")
  expect_identical(row$new, "FALSE")

  nar <- base
  nar[["update-raster"]] <- sub_line(
    base[["update-raster"]],
    "--resampling <RESAMPLING>",
    "--resampling <X> <Y>"
  )
  dn <- .diff_help_trees(base, nar)
  nrow_nargs <- dn$changed[dn$changed$field == "--resampling.nargs", ]
  expect_equal(nrow(dn$changed), 1L)
  expect_identical(nrow_nargs$old, "1")
  expect_identical(nrow_nargs$new, "2")
})

test_that("diff keeps a parse failure as data", {
  base <- drift_fixture_tree()
  new <- base
  new[["update-raster"]] <- "no usage here"

  d <- .diff_help_trees(base, new)

  expect_equal(nrow(d$parse_failed), 1L)
  expect_identical(d$parse_failed$command, "update-raster")
  expect_identical(d$parse_failed$side, "new")
  expect_true(nzchar(d$parse_failed$message))
  expect_identical(d$commands_added, character())
  expect_equal(nrow(d$changed), 0L)
  expect_false(.drift_is_empty(d))
})

test_that("diff excludes root and mcp from parsing but flags them", {
  base <- drift_fixture_tree()
  new <- base
  new[["_root"]] <- c(base[["_root"]], "An extra root line")
  new[["mcp"]] <- c(base[["mcp"]], "An extra mcp line")

  d <- .diff_help_trees(base, new)

  expect_identical(d$commands_added, character())
  expect_identical(d$commands_removed, character())
  expect_identical(d$options_added, character())
  expect_identical(d$options_removed, character())
  expect_equal(nrow(d$changed), 0L)
  expect_equal(nrow(d$parse_failed), 0L)
  expect_true(d$root_changed)
  expect_true(d$mcp_changed)
  expect_false(.drift_is_empty(d))
  expect_false(any(grepl(
    "_root|mcp",
    c(d$commands_added, d$commands_removed, d$options_added, d$options_removed)
  )))
})

test_that("identical trees produce an empty diff and No drift.", {
  base <- drift_fixture_tree()

  d <- .diff_help_trees(base, base)

  expect_identical(d$commands_added, character())
  expect_identical(d$commands_removed, character())
  expect_identical(d$options_added, character())
  expect_identical(d$options_removed, character())
  expect_equal(nrow(d$changed), 0L)
  expect_equal(nrow(d$parse_failed), 0L)
  expect_false(d$root_changed)
  expect_false(d$mcp_changed)
  expect_true(.drift_is_empty(d))
  expect_identical(.format_drift(d, "ref", "new"), "No drift.")
})

test_that("format_drift renders commands added for a non-empty diff", {
  base <- drift_fixture_tree()
  new <- base
  new[["alpha"]] <- drift_help("vsi")

  md <- .format_drift(.diff_help_trees(base, new), "ref", "new")

  expect_true(any(grepl("## Commands added", md, fixed = TRUE)))
  expect_false(identical(md, "No drift."))
})
