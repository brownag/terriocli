
<!-- README.md is generated from README.Rmd. Edit README.Rmd, then re-render. -->

# terriocli

<!-- badges: none yet -->

terriocli is an R interface to the
[terrio](https://github.com/opengeos/terrio) command-line tool for
terrain and raster/vector processing. It is built for people and for
agents that need to call terrio safely.

## What and why

- **No C dependencies.** terriocli calls the terrio binary as a separate
  process with `processx`. Nothing is compiled, and R does not link
  GDAL, PROJ or GEOS.
- **Mutation safety.** Every argument carries an access mode. Writes to
  existing outputs and in-place edits are refused unless you opt in, and
  in-place targets can be backed up first. See
  [Guardrails](#guardrails).
- **Lineage.** The lazy job, pipeline and export design follows
  [gdalcli](https://github.com/brownag/gdalcli), the R frontend for
  GDAL’s unified
  151. terriocli applies the same ideas to terrio.

## Installation

terrio is a separate binary. Install it with `terrio_install()`, which
supports three methods:

``` r
# 1. GitHub release (default). The checksum is verified.
terrio_install()

# 2. Build from source with cargo. Pass a git revision with `ref`.
terrio_install(method = "cargo", ref = "v0.7.0")

# 3. Python environment with pip. Sets the session option terriocli.terrio_bin.
terrio_install(method = "pip")
```

Check what terriocli will use:

``` r
terrio_bin()
terrio_version()
terrio_check_version(minimum = "0.5.0")
```

`terrio_bin()` looks, in order, at the option `terriocli.terrio_bin`,
the `TERRIO_BIN` environment variable, the `PATH`, and the cache
directory.

## Quick start

A job is a validated command plus its arguments. Building one runs
nothing.

``` r
job <- terrio_warp(
  input = "sample_clay_content.tif",
  output = "clay_4326.tif",
  t_srs = "EPSG:4326"
)
job
#> <terrio_job>
#> Command: terrio warp sample_clay_content.tif clay_4326.tif --t-srs EPSG:4326
#> Access:
#>   input (read_only): sample_clay_content.tif
#>   output (create_or_overwrite): clay_4326.tif
```

Look at the exact command line before running it:

``` r
terrio_command_line(job)
#> [1] "terrio warp sample_clay_content.tif clay_4326.tif --t-srs EPSG:4326"
```

A dry run returns the same command without executing it, and it runs the
access checks:

``` r
terrio_run(job, dry_run = TRUE)
#> <terrio_result>
#> Command: terrio warp sample_clay_content.tif clay_4326.tif --t-srs EPSG:4326
#> Status: dry run (not executed)
#> Outputs:
#>   clay_4326.tif
```

To execute, call `terrio_run(job)`. It needs the terrio binary:

``` r
res <- terrio_run(job)
res
```

## Pipelines

Pipe jobs with `|>`. A wrapper whose first unmatched formal receives the
piped job extends the pipeline, and each step’s output feeds the next.

``` r
p <- terrio_warp(input = "sample_clay_content.tif", t_srs = "EPSG:4326") |>
  terrio_dem(mode = "hillshade")
```

Intermediate outputs of a pipeline live in a temporary directory, so
printing a pipeline or its command line is not shown here. Run it with
`terrio_run(p)` (needs the binary).

``` r
terrio_run(p)
terrio_command_line(p)
```

`as_gdalg_json()` exports the pipeline as a streamed GDAL 3.11
`.gdalg.json` that GDAL’s own tools can read. No binary is needed.

``` r
gdalg <- as_gdalg_json(p)
cat(gdalg)
#> {
#>   "type": "gdal_streamed_alg",
#>   "command_line": "gdal raster pipeline read sample_clay_content.tif ! reproject --dst-crs EPSG:4326 ! hillshade",
#>   "relative_paths_relative_to_this_file": false
#> }
```

Steps without a GDAL equivalent are an error, never silently dropped.

## Guardrails

Each dataset argument has an access mode, taken from the usage spec:

| Access mode           | Meaning                                         | What the guard does                                                                 |
|-----------------------|-------------------------------------------------|-------------------------------------------------------------------------------------|
| `none`                | Not a dataset, or no file access.               | Nothing.                                                                            |
| `read_only`           | Input dataset.                                  | Must exist (checked for local paths).                                               |
| `create_or_overwrite` | Output dataset.                                 | Refused if it exists, unless `.overwrite = TRUE`.                                   |
| `update_in_place`     | Changes an existing dataset.                    | Refused unless `.allow_update = TRUE`. Target must exist. Backed up with `.backup`. |
| `conditional_update`  | In place unless its “create” argument is given. | Refused unless `.allow_update = TRUE`, when it updates.                             |
| `destructive_fs`      | Deletes, moves or syncs files.                  | Refused unless `.allow_update = TRUE`. Never backed up.                             |

`terrio_run()` takes three switches. Each defaults to a session option:

| Argument        | Option                      | Default | Effect                                       |
|-----------------|-----------------------------|---------|----------------------------------------------|
| `.allow_update` | `terriocli.allow_in_place`  | `FALSE` | Permit in-place mutation.                    |
| `.overwrite`    | `terriocli.allow_overwrite` | `FALSE` | Permit replacing existing outputs.           |
| `.backup`       | `terriocli.backup_on_write` | `FALSE` | Back up in-place targets before they change. |

``` r
# Refused: the output exists and .overwrite is FALSE.
terrio_run(job)

# Allowed for this call only.
terrio_run(job, .overwrite = TRUE)

# Or for the whole session.
options(terriocli.allow_overwrite = TRUE, terriocli.backup_on_write = TRUE)
```

A wrapper argument named `overwrite` or `append` is terrio’s own
layer-level flag, passed to terrio. The run guard is `.overwrite` on
`terrio_run()`. When such a flag is set and the output already exists,
the call is an in-place update and needs `.allow_update = TRUE`
(`.overwrite` is not enough). On a new output it just creates the file.

## Agent tool schemas

Each command can be described as a tool for an agent, in MCP or OpenAI
function format:

``` r
names(terrio_tool_schema("warp"))
#> [1] "name"        "description" "inputSchema" "annotations"
length(terrio_tool_schemas())
#> [1] 125
head(terrio_commands(), 10)
#>       command   family read_only mutates_in_place idempotent
#> 1        info     meta      TRUE            FALSE       TRUE
#> 2    identify     meta      TRUE            FALSE       TRUE
#> 3      mdinfo multidim      TRUE            FALSE       TRUE
#> 4      mdread multidim      TRUE            FALSE       TRUE
#> 5   mdconvert multidim     FALSE            FALSE       TRUE
#> 6     convert   manage     FALSE            FALSE      FALSE
#> 7     formats     meta      TRUE            FALSE       TRUE
#> 8         crs      crs      TRUE            FALSE       TRUE
#> 9   rasterize   raster     FALSE            FALSE       TRUE
#> 10 polygonize   raster     FALSE            FALSE      FALSE
```

Write all schemas to a file:

``` r
write_tool_schemas("terrio_tools.json", provider = "openai")
```

## terra and sf handoff

`as_terra()` and `as_sf()` read a terrio result, or a job or pipeline,
into the matching R object. Both need the optional packages `terra` and
`sf`.

``` r
r <- as_terra(job)                # runs the job, returns a SpatRaster
v <- as_sf(terrio_run(vector_job)) # reads the result's output as an sf object
```

## Version

terriocli is pinned to terrio 0.7.0 at commit f24cd158 (tag `v0.7.0`; the spec file’s
`terrio_version` and `terrio_commit`). The wrappers are generated from
that spec.

The upstream proposal for the machine-readable `--json-usage` output and
MCP mutation semantics is at
<https://github.com/opengeos/terrio/issues/386>.

The usage spec contract is described in
[docs/spec-format.md](https://github.com/brownag/terriocli/blob/main/docs/spec-format.md).

## Package options

The package reads these options. Set them with `options()`, or in
`.Rprofile`:

- `terriocli.terrio_bin`: path to the terrio executable.
- `terriocli.spec_path`: path to a different usage spec JSON.
- `terriocli.allow_in_place`: default for `.allow_update`.
- `terriocli.allow_overwrite`: default for `.overwrite`.
- `terriocli.backup_on_write`: default for `.backup`.

## License and attribution

terriocli is released under the MIT license
(`License: MIT + file LICENSE`).

The wrapper documentation is derived from terrio’s help text. terrio is
copyright Qiusheng Wu and terrio contributors, MIT licensed. The
attribution is in [`inst/COPYRIGHTS`](inst/COPYRIGHTS).
