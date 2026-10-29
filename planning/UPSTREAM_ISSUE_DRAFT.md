# Draft: upstream issue for opengeos/terrio

> Status: draft, not filed. Basis: `/home/andrew/AI/research/Terrio json-usage and TerrioMeta Feasibility.md` (sections D, F, G, H). Counts and code references checked against terrio `main` at 661ca01. Re-check them if `main` has moved before filing.

---

### Title: feat(cli): machine-readable command usage (`--json-usage`) with a versioned terrio schema

Hi @giswqs, thanks for terrio. A single binary with no native libraries in the default build helps a lot with reproducible research and teaching.

terrio has no machine-readable description of its commands. `--help` is written for people. The MCP tool list gives each command its help text and an `args: string[]` schema, with nothing about each argument. Anything built on top of the CLI has to scrape help text: wrappers in other languages, generated docs, argument checks, test harnesses, agents that need more than prose. Scraped help text breaks whenever its wording changes.

I'd like terrio to publish that description itself, with a version, so consumers can rely on it.

#### Proposal

1. **`terrio [cmd …] --json-usage`** prints a JSON description of the command: its name, path, description and subcommands. For each argument it gives the name, flag, type, default, choices, whether it is required, and how many values it takes.
   - At the root it prints the whole catalog: 76 top-level commands and 124 leaf commands, counting the `vsi`, `lineref` and `filter` subcommands. Like the MCP tool list, it leaves out `mcp` and `help`.
   - It is generated from the clap definitions. It shares `commands()` with `mcp.rs`, so the catalog and the MCP tool list stay in step.
   - An argument's `type` is a coarse kind: `string`, `integer`, `number`, `boolean`, `path` or `unknown`. Clap doesn't name a value parser's Rust type, and many arguments are strings that the command checks itself.
   - It works without positional arguments, e.g. `terrio vsi sync --json-usage`. A small argv pre-scan runs before `Cli::try_parse_from`, like the `calc` rewrite does. A clap `exclusive` flag alone can't handle the root or group commands.
   - It opens no dataset and does no I/O.
2. **A terrio schema, versioned and marked unstable.** The output includes `"schema_version": "0.1"`. A JSON Schema file in the repo documents the format.

   The layout follows GDAL's `--json-usage` (`GDALAlgorithm::GetUsageAsJSON`). I'd credit that in `docs/acknowledgements.md`; no GDAL code is copied.

   It doesn't aim to match GDAL exactly. GDAL's usage JSON has no version, changed between 3.11 and 3.13, and can't say whether an argument is opened for update. Tools that want GDAL's layout can convert terrio's output.
3. **Follow-up PR: per-command effects.** A table covering every command would replace the `READ_ONLY` list in `mcp.rs`. For each command it records:
   - whether it only reads, creates output, updates in place or deletes. Where that depends on a flag (`--output`, `--update`, `--append`, `--overwrite`) or on the output being the input, the table gives the rule;
   - whether it is idempotent.

   A test would fail if a command is missing. `--json-usage` would report the effects, and `terrio mcp` would derive `readOnlyHint`, `destructiveHint` and `idempotentHint` from them. Today `pixel-info` writes a file only with `--output`, and `vsi list` writes nothing, yet both are marked destructive. The table would also give the in-place safety tests in #289 one list to check.

   A question for that follow-up: `vsi` is one MCP tool, so `vsi list` gets the same hints as `vsi delete`. One tool per `vsi` operation would change the MCP tool list, so I'd raise it separately, if at all.

#### Surfaces

- The Python package's `terrio` command runs the same `run`, so it gets `--json-usage` too.
- It isn't a Python or JavaScript API function. The bindings already expose their own signatures.
- It isn't an MCP tool. MCP clients already get each command's `--help`.

#### Not proposed

- No change to the MCP tool contract (`args: string[]`, #110).
- No new crate or dependency. Tests check leaf coverage and required keys with `serde_json`. I expect about 200–400 lines in `crates/terrio-cli`.
- No pipeline metadata until a `terrio pipeline` command exists.

#### Open questions

- Is a terrio schema OK, or would you rather follow GDAL's layout strictly?
- Is `--json-usage` a good name, or would you prefer something like `terrio usage --json`? Do you have a preference for the schema name?

If this sounds reasonable, I'll open PR 1 with:

- `--json-usage` and the schema file;
- tests that every leaf command is described with the required keys;
- a `docs/cli.md` section and a `ROADMAP.md` entry;
- `cargo fmt --all -- --check`, workspace Clippy with `-D warnings`, and `cargo test -p terrio-cli` passing.
