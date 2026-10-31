# Draft: upstream issue for opengeos/terrio

> Status: draft, not filed. Basis: `/home/andrew/AI/research/Terrio json-usage and TerrioMeta Feasibility.md` (sections D, F, G, H). PR 1 is already written on terrio branch `feat/cli-json-usage` (seven commits on `origin/main`, not pushed; the checks below have not been run on it yet). Counts are from that branch on 2026-10-31: 92 top-level and 144 leaf commands (they were 77 and 125 at 48844b1). Re-check them if `origin/main` has moved before filing.

---

### Title: feat(cli): machine-readable command usage (`--json-usage`) with a versioned terrio schema

Hi @giswqs, thanks for terrio. A single binary with no native libraries in the default build helps a lot with reproducible research and teaching.

terrio has no machine-readable description of its commands. `--help` is written for people. The MCP tool list gives each command its help text and an `args: string[]` schema, with nothing about each argument. Anything built on top of the CLI has to scrape help text: wrappers in other languages, generated docs, argument checks, test harnesses, agents that need more than prose. Scraped help text breaks whenever its wording changes.

I'd like terrio to publish that description itself, with a version, so consumers can rely on it.

#### Proposal

1. **`terrio [cmd …] --json-usage`** prints a JSON description of the command: its name, path, description and subcommands. For each argument it gives the name, flag, type, default, choices, whether it is required, and how many values it takes.
   - At the root it prints the whole catalog: 92 top-level commands and 144 leaf commands today, counting the subcommands of `vsi` (including `vsi sozip`), `lineref` and `filter`. Like the MCP tool list, it leaves out `mcp` and `help`.
   - It is generated from the clap definitions. It shares `commands()` with `mcp.rs`, so the catalog and the MCP tool list stay in step.
   - An argument's `type` is `string`, `integer`, `number`, `boolean`, `path` or `unknown`. The first four come from the value parser's `type_id()`. `path` needs a small side table, because positionals are all `String`. Anything else is `unknown`.
   - It works without positional arguments, e.g. `terrio vsi sync --json-usage`. A small argv pre-scan runs in the same step as `cmd::calc::rewrite_args`, before `Cli::try_parse_from`, rather than as a second special case. A clap `exclusive` flag alone can't handle the root or group commands.
   - Two cases need care: variadic positionals (`warp`, `mosaic`), and a literal `--json-usage` passed as an argument's value, which the pre-scan must not take as the flag.
   - It opens no dataset and does no I/O.
2. **A terrio schema, versioned and marked unstable.** The output includes `"schema_version": "0.1"`. A JSON Schema file in the repo documents the format.

   The layout follows GDAL's `--json-usage` (`GDALAlgorithm::GetUsageAsJSON`). No GDAL code is copied, so it needs no `NOTICE` entry. I'd add a line to `docs/acknowledgements.md` saying the format follows GDAL's layout, kept apart from the list of ported GDAL code.

   It doesn't aim to match GDAL exactly. GDAL's usage JSON has no version, changed between 3.11 and 3.13, and can't say whether an argument is opened for update. Tools that want GDAL's layout can convert terrio's output.
3. **Follow-up PR: per-command effects.** A table covering every command would replace the `READ_ONLY` list in `mcp.rs`. For each command it records:
   - whether it only reads, creates output, updates in place or deletes. Where that depends on a flag (`--output`, `--update`, `--append`, `--overwrite`) or on the output being the input, the table gives the rule;
   - whether it is idempotent.

   A test would fail if a command is missing. `--json-usage` would report the effects, and `terrio mcp` would derive `readOnlyHint`, `destructiveHint` and `idempotentHint` from them. Today `pixel-info` writes a file only with `--output`, and `vsi list` writes nothing, yet both are marked destructive. The table would also give the in-place safety tests in #289 one list to check.

   A question for that follow-up: MCP hints are set per tool, and `vsi` is one tool, so `vsi list` gets the same hints as `vsi delete`. `lineref` has the same problem: `create` and `get-subline` write, while `get-pos` and `get-coord` only print. Every `filter` operation writes, so `filter` is fine as one tool. GDAL describes each `vsi` operation as its own algorithm (`gdal vsi list`, `gdal vsi delete`), but records no effects for any of them. Splitting the mixed groups into one tool per operation would change the MCP tool list, so I'd raise it separately, if at all.

#### Surfaces

- The Python package's `terrio` command calls the same CLI entry point (`terrio_cli::run_as`), so it gets `--json-usage` too.
- It isn't a Python or JavaScript API function. The bindings already expose their own signatures.
- It isn't an MCP tool. `tools/list` stays the MCP description of each command.

#### Complements, not replacements

The catalog would be the one machine-readable source. These could later be built from the same command walk, each for a different audience. None is part of PR 1:

- shell completions and man pages (`clap_complete`, `clap_mangen`), which the packages could ship;
- a check that `docs/cli.md`, written by hand, still matches the commands, or a reference generated with `clap-markdown`;
- a [usage spec](https://usage.jdx.dev) (KDL, `clap_usage`) or a Fig spec (`clap_complete_fig`) for tools that already read those formats. Neither is versioned JSON, so neither replaces the catalog;
- a public `terrio_cli::command()` returning the `clap::Command`, for Rust programs that want to walk it themselves;
- per-argument MCP `inputSchema`s derived from the catalog. That would change the contract set in PR #110, so I'd only raise it if MCP clients need it.

#### Not proposed

- No change to the MCP tool contract (`args: string[]`, set in PR #110).
- No new crate or dependency in PR 1. Tests check leaf coverage and required keys with `serde_json`. The branch adds about 930 lines across 12 files, most of them Rust and tests.
- No pipeline metadata until a `terrio pipeline` command exists.

#### Open questions

- Is a terrio schema OK, or would you rather follow GDAL's layout strictly?
- Is `--json-usage` a good name, or would you prefer something like `terrio usage --json`? Do you have a preference for the schema name?
- Would any of the complements above be welcome, and as follow-ups or separate issues?

If this sounds reasonable, PR 1 contains:

- `--json-usage` and the schema file;
- tests that every leaf command is described with the required keys, and a `python/tests/test_cli.py` case for `terrio --json-usage` through the Python package;
- a `docs/cli.md` section and a `ROADMAP.md` entry;
- the checks in `docs/contributing.md` (to run before filing): `cargo fmt --all -- --check`, workspace Clippy with `-D warnings`, `cargo test --workspace`, the wasm32 build, `cargo doc` with `-D warnings`, the Rust 1.90 check and `pre-commit run --all-files`.
