# Draft: upstream issue for opengeos/terrio

> Status: draft, not filed. Basis: `/home/andrew/AI/research/Terrio json-usage and TerrioMeta Feasibility.md` (sections D, F, G, H). Re-check counts against terrio `main` before filing (measured at 661ca01).

---

### Title: feat(cli): machine-readable command usage (`--json-usage`) with a versioned terrio schema

Hi @giswqs, thanks for terrio. A single binary with no native libraries in the default build is a big help for reproducible research and teaching.

I wrote `gdalcli`, an R package that wraps GDAL's unified CLI, and I'm now working on R bindings for terrio (`terriocli`/`rterrio`, aimed at `terra`/`sf`/`wk` users). To generate R functions and argument checks, I need a machine-readable description of every command. `terrio mcp` already builds its tool list by walking `Cli::command()` (`crates/terrio-cli/src/mcp.rs`). This proposal exposes the same walk on the CLI.

#### Proposal

1. **`terrio [cmd …] --json-usage`** prints a JSON description of the command: name, path, description, subcommands, and each argument's name, flag, type, default, choices, whether it is required, and how many values it takes.
   - At the root it prints the whole catalog: 76 top-level commands and 124 leaf commands, counting `vsi`, `lineref` and `filter` subcommands.
   - It works without positional arguments (e.g. `terrio vsi sync --json-usage`). A small argv pre-scan runs before `Cli::try_parse_from`, like the existing `calc` rewrite. A clap `exclusive` flag alone doesn't cover the root or group commands.
   - No dataset is opened, so it should take a few milliseconds.
2. **terrio's own schema, versioned and marked unstable.** The output includes `"schema_version": "0.1"`, and a JSON Schema file lives in the repo. The layout is modelled on GDAL's `--json-usage`, with credit to `GDALAlgorithm::GetUsageAsJSON`. It is not meant to be GDAL-conforming: GDAL's usage JSON is unversioned, has changed between 3.11 and 3.13, and has no field for whether an argument is opened for update. Tools that want GDAL's layout can convert terrio's output on their side; I'd do that in `terriocli`.
3. **Follow-up (separate PR): per-command effects.** This would replace the `READ_ONLY` list in `mcp.rs` with a table covering every command:
   - whether it is read-only, creates output, updates in place or deletes, including rules for when that depends on a flag (`--update`, `--append`, `--overwrite`) or on output equalling input;
   - whether it is idempotent.

   A test would fail if any command is missing from the table. `--json-usage` would then report these effects, and `terrio mcp` would compute `readOnlyHint`/`destructiveHint`/`idempotentHint` from them. That improves today's hints: query commands like `pixel-info` and `sql` are currently marked destructive. It also gives the in-place safety tests in #289 one list to check against.

#### Not proposed

- No change to the MCP tool contract (`args: string[]`, #110).
- No new crate or dependency; this is about 200–400 lines in `crates/terrio-cli`.
- No pipeline metadata until a `terrio pipeline` command exists.

#### Open questions

- Is a terrio-specific schema OK, or would you rather follow GDAL's layout strictly?
- Naming: is `--json-usage` fine, or would you prefer something like `terrio usage --json`? Any preference for the schema name?
- `vsi` is one MCP tool, so `vsi list` inherits destructive hints. Would you consider separate tools per `vsi` operation later?

I'm happy to open PR 1 (`--json-usage` with schema, tests and a `docs/cli.md` section) if this sounds reasonable.
