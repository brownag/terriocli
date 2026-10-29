# Draft: upstream issue for opengeos/terrio

> Status: draft, not filed. Basis: `/home/andrew/AI/research/Terrio json-usage and TerrioMeta Feasibility.md` (sections D, F, G, H). Counts and code references verified against terrio `main` at 661ca01; re-check if `main` has moved before filing.

---

### Title: feat(cli): machine-readable command usage (`--json-usage`) with a versioned terrio schema

Hi @giswqs, thanks for terrio. A single binary with no native libraries in the default build is a big help for reproducible research and teaching.

I wrote `gdalcli`, an R package that wraps GDAL's unified CLI, and I'm now working on R bindings for terrio (`terriocli`/`rterrio`, aimed at `terra`/`sf`/`wk` users). To generate R functions and argument checks, I need a machine-readable description of every command. `terrio mcp` already builds its tool list by walking `Cli::command()` (`crates/terrio-cli/src/mcp.rs`). This proposal exposes the same walk on the CLI.

#### Proposal

1. **`terrio [cmd …] --json-usage`** prints a JSON description of the command: name, path, description, subcommands, and each argument's name, flag, type, default, choices, whether it is required, and how many values it takes.
   - At the root it prints the whole catalog: 76 top-level commands and 124 leaf commands, counting `vsi`, `lineref` and `filter` subcommands. Like the MCP tool list, it leaves out `mcp` and `help`.
   - It reuses the walk in `mcp.rs` (`commands()`) instead of adding a second one, so the catalog and the MCP tool list can't drift apart.
   - An argument's `type` is a coarse kind: `string`, `integer`, `number`, `boolean` or `path`, and `unknown` when clap can't tell. Clap doesn't expose a value parser's Rust type by name, and many arguments are strings checked inside the command.
   - It works without positional arguments (e.g. `terrio vsi sync --json-usage`). A small argv pre-scan runs before `Cli::try_parse_from`, like the existing `calc` rewrite. A clap `exclusive` flag alone doesn't cover the root or group commands.
   - It opens no dataset and does no I/O.
2. **terrio's own schema, versioned and marked unstable.** The output includes `"schema_version": "0.1"`, and a JSON Schema file lives in the repo to document the format for consumers. The layout is modelled on GDAL's `--json-usage` (`GDALAlgorithm::GetUsageAsJSON`), credited in `docs/acknowledgements.md`; no GDAL code is copied. It is not meant to be GDAL-conforming: GDAL's usage JSON is unversioned, has changed between 3.11 and 3.13, and has no field for whether an argument is opened for update. Tools that want GDAL's layout can convert terrio's output on their side; I'd do that in `terriocli`.
3. **Follow-up (separate PR): per-command effects.** This would replace the `READ_ONLY` list in `mcp.rs` with a table covering every command:
   - whether it is read-only, creates output, updates in place or deletes, including rules for when that depends on a flag (`--output`, `--update`, `--append`, `--overwrite`) or on output equalling input;
   - whether it is idempotent.

   A test would fail if any command is missing from the table. `--json-usage` would then report these effects, and `terrio mcp` would compute `readOnlyHint`/`destructiveHint`/`idempotentHint` from them. That improves today's hints: `pixel-info` writes a file only with `--output`, and `vsi list` writes nothing, yet both are currently marked destructive. It also gives the in-place safety tests in #289 one list to check against.

   One question belongs with that follow-up, not this issue: `vsi` is one MCP tool, so `vsi list` inherits the hints of `vsi delete`. Splitting `vsi` into one tool per operation would change the MCP tool list, so I'd raise it separately, if at all.

#### Surfaces

- The Python package's `terrio` command runs the same `run`, so it gets `--json-usage` too.
- It isn't a Python or JavaScript API function. The bindings already expose their own signatures.
- It isn't an MCP tool. MCP clients already get each command's `--help` as its description.

#### Not proposed

- No change to the MCP tool contract (`args: string[]`, #110).
- No new crate or dependency. Tests check leaf coverage and required keys with `serde_json` assertions. This is about 200–400 lines in `crates/terrio-cli`.
- No pipeline metadata until a `terrio pipeline` command exists.

#### Open questions

- Is a terrio-specific schema OK, or would you rather follow GDAL's layout strictly?
- Naming: is `--json-usage` fine, or would you prefer something like `terrio usage --json`? Any preference for the schema name?

I'm happy to open PR 1 if this sounds reasonable. It would include:

- `--json-usage` with the schema file;
- tests: every leaf command is described, and the required keys are present;
- a `docs/cli.md` section and a `ROADMAP.md` entry;
- validation with `cargo fmt --all -- --check`, workspace Clippy with `-D warnings`, and `cargo test -p terrio-cli`.
