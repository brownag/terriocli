# Spec format

The spec file `inst/specs/terrio_usage.json` describes every terrio command that terriocli wraps. Wrappers, argument validation, and the MCP and OpenAI tool schemas are all generated from it. This page is the contract for that file.

The spec is pinned to terrio **main @ 48efb49** (`terrio 0.6.0`), built from the v0.1
`--json-usage` catalog.

## Spec sources

Native usage JSON is the default source. `make spec` runs `build/build_specs.R`, which calls the
selected binary once with `--json-usage` and maps the v0.1 document (`schema_version: "0.1"`,
`program`, `version`, one recursive `command` tree). The resulting spec records
`source: "json-usage"`.

`TERRIO_USAGE_SOURCE=help` is the explicit alternate. It walks the binary's `--help` text and records
`source: "help-parse"`. There is no automatic fallback: if the binary rejects `--json-usage`, emits
non-JSON output, or reports a `schema_version` other than `0.1`, the build stops with an error naming
the status or observed value and pointing at `TERRIO_USAGE_SOURCE=help`. The native mapper only
produces parser-level drafts; policy such as `family`, `semantics`, `geo_type`, and `access_mode`
comes from the overrides file (below).

## File shape

```json
{
  "terrio_version": "0.6.0",
  "terrio_commit": "48efb49",
  "source": "json-usage",
  "generated": "2026-11-01",
  "commands": { "<key>": <Usage>, "...": "..." }
}
```

- `<key>` is the command path after `terrio`, space-separated: `"warp"`, `"vsi delete"`, `"filter smrf"`.
- Group parents (`filter`, `vsi`, `lineref`) appear with `subalgorithms` and no arguments.
- `source` is `"json-usage"` for the default native build and `"help-parse"` for the explicit
  `TERRIO_USAGE_SOURCE=help` alternate.

## Usage (one per command)

```json
{
  "name": "update-raster",
  "full_path": "terrio update-raster",
  "description": "<first paragraph of help>",
  "family": "raster",
  "input_arguments": [<Arg>],
  "output_arguments": [<Arg>],
  "input_output_arguments": [<Arg>],
  "subalgorithms": [{"name": "...", "description": "..."}],
  "semantics": {"idempotent": true, "mutates_in_place": true, "read_only": false, "pipeline_streamable": false}
}
```

- `name` is the leaf command name, as GDAL does it (`"delete"` for `vsi delete`).
- `family` is one of `raster`, `vector`, `pointcloud`, `multidim`, `manage`, `vsi`, `crs`, `meta`.
- `semantics` drives the MCP annotations and the runtime guardrails.

## Arg

```json
{
  "name": "t_srs",
  "flag": "--t-srs",
  "aliases": ["--t-srs"],
  "type": "string",
  "geo_type": "crs",
  "access_mode": "none",
  "create_when_arg_present": null,
  "update_when_arg_present": [],
  "description": "...",
  "required": false,
  "positional": false,
  "position": null,
  "nargs": 1,
  "repeatable": false,
  "min_count": 0,
  "max_count": 1,
  "metavar": "CRS",
  "default_value": null,
  "choices": []
}
```

| Field | Meaning |
|---|---|
| `name` | R-safe snake_case. From the long flag, else the metavar (lower-cased). |
| `flag` | Long flag, or `null` for positionals. |
| `aliases` | Every spelling, including short flags and `[alias: ...]` entries. |
| `type` | GDAL base type: `string`, `integer`, `real`, `boolean`, or `dataset`. |
| `geo_type` | `string`, `integer`, `real`, `boolean`, `raster_dataset`, `vector_dataset`, `pointcloud_dataset`, `any_dataset`, `crs`, `bounding_box`, or `path`. |
| `access_mode` | `none`, `read_only`, `create_or_overwrite`, `update_in_place`, `conditional_update`, or `destructive_fs`. |
| `create_when_arg_present` | `conditional_update` only. Name of the argument whose presence makes the call a pure read (for example `"output"`). |
| `update_when_arg_present` | `create_or_overwrite` only. Flags that turn the call into an in-place update (for example `["append", "overwrite"]`). |
| `position` | 0-based order among positionals; `null` for options. |
| `nargs` | Values per occurrence (the metavar count). `0` for boolean flags. |
| `repeatable` | The option may occur several times, or the positional is variadic. |
| `min_count`, `max_count` | GDAL compatibility. An unbounded maximum is `2147483647`. |
| `choices` | Allowed values. Empty when the help lists names only in prose. |

## Buckets

The `access_mode` of each argument sets its bucket.

| access_mode | Bucket |
|---|---|
| `create_or_overwrite` | `output_arguments` |
| `update_in_place`, `conditional_update`, `destructive_fs` | `input_output_arguments` |
| `read_only`, `none` | `input_arguments` |

## Rendering rules (`job.R`)

Used to turn a job into a command line.

- Positionals are emitted by `position`.
- Options are emitted in spec order.
- A `boolean` emits its flag only when `TRUE`.
- `nargs > 1` emits one occurrence with `nargs` separate tokens.
- `repeatable` emits one occurrence per element. A variadic positional places its elements in order.
- Otherwise a vector longer than one collapses with `","`.
- `NULL` and `FALSE` are omitted.

## Overrides file

`build/access_overrides.json` is hand-curated and not generated, and it is the policy authority:
whatever the source, it decides `family`, `semantics`, dataset `geo_type`s, and `access_mode`s.
Every non-group command key must appear in it. The source supplies parser-level defaults, and the
overrides replace them:

```json
{
  "warp": {
    "family": "raster",
    "semantics": {"idempotent": true, "mutates_in_place": false, "read_only": false, "pipeline_streamable": true},
    "positionals": [
      {"name": "input", "geo_type": "raster_dataset", "access_mode": "read_only", "required": true, "repeatable": true, "min_count": 1, "max_count": 2147483647},
      {"name": "output", "geo_type": "raster_dataset", "access_mode": "create_or_overwrite", "required": true}
    ],
    "args": {"cutline": {"geo_type": "vector_dataset", "access_mode": "read_only"}}
  }
}
```

- `positionals` (optional) replaces the parsed positionals, in order.
- `args` patches named options.
- Arguments not listed default to `access_mode: "none"` with a parser-inferred `geo_type`.

## Native type fallbacks

The v0.1 catalog reports `type: "unknown"` for a few clap arguments whose parsers carry a textual
grammar. `build/native_type_fallbacks.json` is the hand-curated exception registry and is the only
way those arguments can be mapped:

```json
{
  "sort.method": {
    "type": "string",
    "reason": "Method value_enum."
  }
}
```

- Keys are the exact `command.arg` pair (`"overlay.operation"`, not a bare argument name).
- Every entry is `{type, reason}`; `type` must be in the spec type vocabulary and `reason` must say
  why the payload cannot type the argument.
- Registry keys must name real `unknown`-typed arguments in the document; stale keys are errors.
- An `unknown` argument not listed here stays a hard error naming the command and argument. Types are
  never guessed from the argument name, help text, or neighbouring arguments.
