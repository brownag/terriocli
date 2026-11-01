# Native `--json-usage` gap report

All numbers below are from the post-fix parity run captured in
`.development/3.7.1/` (`run.log`, `delta.tsv`, `wrapper-diff.txt`), run with
`SCRATCH=.development/3.7.1`. The pre-fix counts come from the 3.6.1 run in
`.development/3.6.1/`, which is left untouched so both runs can be cited. The
run is reproducible with the acceptance command in
`planning/EXECUTION_PLAN_3.md` §3.7.1 plus `SCRATCH=<dir>`.

## Binary

| Item | Value |
| --- | --- |
| `TERRIO_BIN` | `/home/andrew/AI/terrio-targets/main/debug/terrio` |
| `--version` | `terrio 0.6.0` |
| `TERRIO_COMMIT` | `f39700f` |
| Harness | `build/compare_sources.R` (`SCRATCH` selects the output dir) |
| Exit code | `1` (`.development/3.7.1/rc`) |
| Keys | 128 (125 leaves, 3 groups; `same key set: yes`) |
| Arguments | help 1982, native 1984 |
| Wrapper files | 125 generated from each spec |

## Summary

| Class | Count |
| --- | --- |
| Fields `same` | 36465 |
| Fields `intended` | 1464 |
| Fields `differs` | 279 |
| Fields `native-missing` | 38 |
| Wrapper files changed | 122 of 125 |
| Wrapper hunks `intended` | 95 |
| Wrapper hunks `differs` | 240 |
| Wrappers identical | no |

Pre-fix (`.development/3.6.1/delta.tsv`, same binary): `same` 34770,
`intended` 1464, `differs` 1974, `native-missing` 38, exit `1`. Post-fix
(`.development/3.7.1/delta.tsv`): `differs` 279, exit `1`. The 1695-row
reduction is the count-field fix; the remaining 279 are itemised under
`## Fields`.

The 76 rows on the four native-only arguments (`crs s_coord_epoch`,
`crs t_coord_epoch`, `sieve 4`, `sieve 8`; 19 fields each) and the 38
`native-missing` rows (`crs s`, `crs t`) are the known `crs`/`sieve` residuals.
The other 203 `differs` rows are findings from this run:

| Group | Rows (pre-fix → post-fix) |
| --- | --- |
| `min_count`/`max_count` on shared args | 1697 → 0 |
| `nargs` on shared args | 0 → 2 |
| `type`/`geo_type` on shared args | 78 → 78 |
| `description` | 112 → 112 |
| `metavar` on shared args | 8 → 8 (6 general + `dem`'s 2) |
| `subalgorithms` order | 3 → 3 |
| **Total shared** | **1896 → 203** |

## Fields

Status is what the native `--json-usage` document supplies to the mapper;
`owner` is where the spec value is produced. Counts are rows in `delta.tsv`.

| Field | Status | Owner | same | intended | differs | native-missing |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| `name` | derivable (from `flag`, else `metavar`/`name`) | mapper | 1980 | 0 | 4 | 2 |
| `flag` | supplied | mapper | 1980 | 0 | 4 | 2 |
| `aliases` | derivable (long flag only; no short flags) | mapper | 1775 | 205 | 4 | 2 |
| `type` | supplied (`number`/`integer`/`boolean`/`string`/`path`) | mapper | 1311 | 630 | 43 | 2 |
| `geo_type` | not supplied (defaults to `type`) | overrides | 1312 | 629 | 43 | 2 |
| `access_mode` | not supplied (defaults `none`/`read_only`) | overrides | 1980 | 0 | 4 | 2 |
| `create_when_arg_present` | not supplied | overrides | 1980 | 0 | 4 | 2 |
| `update_when_arg_present` | not supplied | overrides | 1980 | 0 | 4 | 2 |
| `description` (arg) | supplied (clap `help`, not `long_help`) | mapper | 1978 | 0 | 6 | 2 |
| `required` | supplied | mapper | 1980 | 0 | 4 | 2 |
| `positional` | supplied | mapper | 1980 | 0 | 4 | 2 |
| `position` | derivable (mapper counter) | mapper | 1980 | 0 | 4 | 2 |
| `nargs` | derivable (native value counts; unbounded -> `1`) | mapper | 1978 | 0 | 6 | 2 |
| `repeatable` | not supplied (defaults `FALSE`) | overrides | 1980 | 0 | 4 | 2 |
| `min_count` | derivable (`num_args` minimum + `required`) | mapper | 1980 | 0 | 4 | 2 |
| `max_count` | derivable (occurrence bound, always `1`) | mapper | 1980 | 0 | 4 | 2 |
| `metavar` | supplied | mapper | 1972 | 0 | 12 | 2 |
| `default_value` | supplied (from polymorphic `default`) | mapper | 1980 | 0 | 4 | 2 |
| `choices` | supplied (sparse) | mapper | 1980 | 0 | 4 | 2 |
| `description` (command) | supplied (clap `about`, not `long_about`) | mapper | 18 | 0 | 110 | 0 |
| `family` | not supplied | overrides | 128 | 0 | 0 | 0 |
| `semantics` | not supplied | overrides | 128 | 0 | 0 | 0 |
| `subalgorithms` | supplied (from `sub_algorithms`) | mapper | 125 | 0 | 3 | 0 |

### Where the 279 `differs` rows come from

**`min_count` (4 rows) and `max_count` (4 rows).** The mapper now reads native
`min_count`/`max_count` as clap `num_args` (values per occurrence), feeds them
only into `nargs`, and emits the spec's occurrence bounds the way
`.parse_terrio_help()` does: `1`/`1` for positionals, `1`/`1` for required
options, `0`/`1` for other options and booleans, where `required` is native's
own `required` field. Pre-fix the mapper copied the native counts into the spec
fields: 1456 `min_count` and 249 `max_count` `differs` rows (1452 + 245 on
shared arguments, 4 + 4 on the four native-only arguments). Post-fix the only
rows left are those 4 + 4 on `crs s_coord_epoch`/`t_coord_epoch` and
`sieve 4`/`8`, whose help side is absent; they belong to the native-only
argument residual, not to the convention.

**`nargs` (6 rows, 2 new).** 1978 same, 4 on the four native-only arguments, and
2 shared arguments where the native payload describes a *value range* rather
than a fixed arity: `translate scale` (`num_args` 0..4 -> `nargs 0`, help 1) and
`dem input` (`num_args` 2..3 -> `nargs 2`, help 1). An unbounded maximum
(`max_count: null`, 12 variadic positionals such as `warp paths` 2..) keeps
`nargs 1`, the help convention, because a fixed `nargs` cannot express a range
and picking the minimum would change how `.apply_overrides()`-inherited
positionals render (`paths` would take two values per occurrence instead of one
repeatable). The two remaining rows are recorded here, not patched: they are a
payload shape the spec cannot represent.

**`type` (43 rows) and `geo_type` (43 rows).** 39 shared arguments plus the
4 native-only arguments. Shared rows:

| Pattern | Rows | Arguments |
| --- | ---: | --- |
| help `integer`, native `real` | 36 | `contour offset`, `clean snap_grid`, `dem z_factor`, `viewshed oz`/`tz`/`md`, `fill-nodata max_distance`, `grid power`/`a_nodata`, `vector-grid zoffset`/`zmultiply`, `filter smrf cell`/`cut`, `filter outlier radius`/`multiplier`, `filter voxelcenternearestneighbor cell`, `filter pmf cell_size`/`max_window_size`/`slope`, `filter csf cloth_resolution`, `filter elm cell`/`threshold`, `filter hag_nn max_distance`, `filter crop distance`, `filter decimation step`, `filter splitter length`/`buffer`, `filter cluster tolerance`, `filter dbscan eps`, `filter approximatecoplanar thresh1`/`thresh2`, `filter radialdensity radius`, `filter zsmooth radius`/`medianpercent`, `filter mad k`, `filter hexbin edge_length` |
| help `real`, native `string` | 2 | `warp kernel_version`, `dem kernel_version` |
| help `integer`, native `string` | 1 | `xyz skip` |

The 4 native-only `type`/`geo_type` rows are `crs s_coord_epoch`/`t_coord_epoch`
(`real`) and `sieve 4`/`8` (`boolean`). The D-34 allowlist covers only
help `string` → native `real`/`integer` (630 `type`, 629 `geo_type` intended
rows); these 39 shared rows fall outside it. Cause: help infers `type` from a
numeric default, native reports clap's declared type.

**`description` (116 rows).** 110 command descriptions differ only by a
trailing period (help `"... ."`, native `"..."`), e.g. `convert`, `crs`,
`vsi list`. 2 are `overviews factors` and `overviews input`, whose descriptions
are swapped between the two positionals. 4 are the native-only `crs` epochs and
`sieve -4`/`-8` arguments. The trailing-period cause is verified in the branch
source: `crates/terrio-cli/src/usage.rs` serializes `c.get_about()` and
`a.get_help()` (clap's short text), while `--help` renders `long_about` /
`long_help`, which carry the final period.

**`metavar` (12 rows).** 8 shared: `concat`/`raster-index`/`gti-create`/
`vector-index` `input` (`INPUT OUTPUT` vs `INPUT... OUTPUT`), `dem input`
(`INPUT` vs `INPUT OUTPUT`), `dem output` (`OUTPUT` vs `<null>`), `overviews
factors` and `overviews input` (`FACTORS`/`INPUT` swapped). 4 native-only:
`crs s_coord_epoch`/`t_coord_epoch` (`YEAR`), `sieve 4`/`8` (`<null>`).

**The 14 fields with exactly 4 rows each** (`name`, `flag`, `aliases`,
`access_mode`, `create_when_arg_present`, `update_when_arg_present`,
`required`, `positional`, `position`, `repeatable`, `default_value`,
`choices`, `min_count`, `max_count`) are entirely the four native-only
arguments `crs s_coord_epoch`, `crs t_coord_epoch`, `sieve 4`, `sieve 8`; each
argument contributes one row per field.

**`subalgorithms` (3 rows).** `lineref`, `filter` and `vsi` list the same
children in a different order in help and native (`create`/`get-coord`/
`get-pos` for `lineref`; the 42 `filter` children; `list`/`copy`/`delete`/
`move`/`sync`/`sozip` for `vsi`).

**`native-missing` (38 rows).** `crs s` and `crs t` exist only in the help
text; native exposes `s_coord_epoch`/`t_coord_epoch` instead (19 fields each).

**Known residuals (causes).** `crs` (38 `native-missing` + 38 `differs` rows):
help names `--s`/`--t` where native names `--s_coord_epoch`/`--t_coord_epoch`,
so the two argument sets cannot match. `dem` (2 `metavar` rows): native's
`input` positional advertises `INPUT OUTPUT` and `output` has no metavar, while
help splits `INPUT` and `OUTPUT`; bucket placement itself agrees (both sides
put `output` in `output_arguments`). `sieve` (38 `differs` rows): native
exposes short-only flags `-4`/`-8`, which the help parser's letter-only short
flag pattern never matches.

**`crs` and `sieve` are terriocli parser gaps, not payload gaps.** The branch
`crs --help` prints `--s_coord_epoch`/`--t_coord_epoch` (the source defines
`long = "s_coord_epoch"`, `visible_alias = "s-coord-epoch"`), and `sieve --help`
prints `-4`/`-8`; `R/spec_parse.R` matches `--[A-Za-z0-9-]*` and `-[A-Za-z]`
only, so it truncates the underscore flag to `--s`/`--t` and skips numeric
short flags. They remain residuals because this task may not edit the parser.

## Wrapper diff

125 wrapper files were generated from each spec; 122 differ. `wrapper-diff.txt`
contains 335 hunks: 95 `intended` and 240 `differs`. The count-field fix does
not reach the generator -- `R/generate.R` never reads `nargs`,
`min_count`/`max_count` or `repeatable` -- so these numbers are identical to
the pre-fix run.

| Cause | Hunks |
| --- | ---: |
| Allowlisted `Type:` changes (all changed lines are roxygen `Type:` lines; 1542 changed lines) | 95 intended |
| `@title`/description trailing period (106 files) plus `overviews` (title, description, swapped `@param input`/`@param factors`, `levels` type) | 107 differs |
| Argument order: `filter` subcommands, `enhance`, `grid` (43 files × 3 hunks) | 129 differs |
| Argument names: `terrio_crs.R` (`s`/`t` → `s_coord_epoch`/`t_coord_epoch`), `terrio_sieve.R` (`-4`/`-8` added) | 4 differs |

`terrio_dem.R` has 3 hunks: 1 title/description `differs` and 2 allowlisted
`Type:` `intended`; its `metavar` rows do not reach the generator.

**Known residuals.** Three known 0.6.0 mismatches remain and are not
terriocli payload gaps: (1) `crs` exposes `s`/`t` in help but
`s_coord_epoch`/`t_coord_epoch` in native (38 `native-missing` + 38 `differs`
rows; 2 hunks in `terrio_crs.R`); (2) `dem`'s native `input` metavar absorbs
`OUTPUT` (`INPUT OUTPUT` vs help `INPUT`, and native `output` has no metavar;
2 `metavar` differs rows, no wrapper hunk); (3) `sieve`'s numeric short flags
`-4`/`-8` are not parsed from help (38 `differs` rows; 2 hunks in
`terrio_sieve.R`). Per the task these are recorded here rather than patched.

## For the upstream PR

Only additions terrio must make; each with its terriocli consequence. The
`crs`/`sieve` residuals are excluded: they are parser gaps on this side.

- **Long help text in `description`.** `usage.rs` serializes `c.get_about()`
  and `a.get_help()` (clap's short text), while `--help` renders `long_about` /
  `long_help`. Consequence: 110 command and 2 argument `differs` rows (the 112
  trailing-period/`overviews` rows) and 107 wrapper hunks; native-sourced
  wrappers lose the final period. Emit `get_long_about().or(get_about())` and
  `get_long_help().or(get_help())`, or both fields.
- **Value ranges are not representable as `nargs`.** Native `min_count`/
  `max_count` describe `num_args`, which may be a range (`0..=4` for
  `translate --scale`, `2..=3` for `dem input`, `2..` for the 12 variadic
  positionals). The spec's `nargs` is a single value count. Consequence: 2
  `nargs` `differs` rows and any native-sourced spec loses the range; the
  unbounded cases keep the help convention (`nargs 1`) because the alternative
  changes how 12 commands render their positionals. Supply the range in a form
  the spec can carry, or document that `min_count`/`max_count` are the value
  range and `repeatable` the occurrences.
- **`repeatable` is not supplied.** The payload has no repeatable flag; it can
  only be inferred from `num_args` (`max_count: null` or `> 1`), which conflates
  values per occurrence with occurrences. Consequence: a native-sourced spec
  defaults every option to `FALSE` and relies on `build/access_overrides.json`
  to patch all 235 positionals; option repetition cannot be recovered.
- **Short flags in the usage document.** Native `flag` carries only the long
  spelling; 205 `aliases` rows are allowlisted as `intended` for that reason.
  Consequence: a native-sourced spec drops every short alias; the generated
  wrappers ignore `aliases`, so the loss is confined to the spec/MCP surface.
- **String-coded enum `choices`.** `choices` appears only for clap
  `PossibleValuesParser` arguments; string-coded enums such as `--resampling`
  carry a `default` and no allowed-value list. Consequence: a native-sourced
  spec has no enum for them, so the MCP schema cannot constrain those values.
- **Stable argument order.** 43 wrappers (the `filter` subcommands, `enhance`,
  `grid`) have three ordering hunks each because native lists the shared
  options in a different position from help. Consequence: 129 wrapper hunks and
  R function signatures/`@param` blocks whose order depends on the source.
- **`overviews` positional descriptions and metavars.** Native attaches the
  decimation-factor description and `FACTORS` metavar to `input`, and
  `The GeoTIFF`/`INPUT` to `factors`. Consequence: 2 `description` and
  2 `metavar` `differs` rows, and one wrapper hunk that documents the wrong
  argument.
