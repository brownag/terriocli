# Draft: upstream issue for opengeos/terrio (plain-language version)

> Status: draft, not filed. Plain-language rewrite of `UPSTREAM_ISSUE_DRAFT.md`, same content. Basis: `/home/andrew/AI/research/Terrio json-usage and TerrioMeta Feasibility.md` (sections D, F, G, H). PR 1 is already written on terrio branch `feat/cli-json-usage` (seven commits on `origin/main`, not pushed). Counts checked on that branch on 2026-10-31 (92 top-level, 144 leaf commands). Re-count before filing.

---

### Title: feat(cli): machine-readable command usage (`--json-usage`) with a versioned terrio schema

Hi @giswqs, thanks for terrio. One binary with no native libraries makes research and teaching easy to reproduce.

I'd like terrio to describe its own commands in JSON, with a version.

Today the only description is `--help`, which is written for people. The MCP tool list gives each command its help text and one `args: string[]` field, with nothing per argument. Wrappers, doc generators, test harnesses and agents all have to scrape help text, and that breaks when the wording changes.

#### Proposal

**1. `terrio [cmd …] --json-usage`** prints the command's name, path, description and subcommands. For each argument it prints the name, flag, type, default, choices, whether it's required, and how many values it takes.

- At the root it prints every command: 92 top-level and 144 leaf commands today, counting the subcommands of `vsi` (including `vsi sozip`), `lineref` and `filter`. It skips `mcp` and `help`, as the MCP tool list does.
- It reads the clap definitions through the same `commands()` that `mcp.rs` uses, so the two lists can't drift apart.
- An argument's `type` is `string`, `integer`, `number`, `boolean`, `path` or `unknown`. The value parser's `type_id()` gives the first four. Positionals are all `String`, so `path` needs a small side table.
- It works without positional arguments: `terrio vsi sync --json-usage`. A clap `exclusive` flag can't cover the root or group commands, so an argv pre-scan runs next to `cmd::calc::rewrite_args`, before `Cli::try_parse_from`.
- Two cases need tests: variadic positionals (`warp`, `mosaic`), and `--json-usage` passed as an argument's value.
- It opens no dataset and does no I/O.

**2. A versioned terrio schema, marked unstable.** The output carries `"schema_version": "0.1"`, and a JSON Schema file in the repo documents it.

The layout follows GDAL's `--json-usage` (`GDALAlgorithm::GetUsageAsJSON`). No GDAL code is copied, so `NOTICE` doesn't change. I'd add one line to `docs/acknowledgements.md`, apart from the list of ported GDAL code.

It won't match GDAL exactly. GDAL's usage JSON has no version, changed between 3.11 and 3.13, and can't say whether an argument is opened for update. Anyone who needs GDAL's layout can convert terrio's output.

**3. Follow-up PR: what each command changes.** A table would replace the `READ_ONLY` list in `mcp.rs`. For each command it records whether it reads, creates, updates in place or deletes, and whether it's idempotent. When the answer depends on a flag (`--output`, `--update`, `--append`, `--overwrite`) or on output equal to input, the table gives the rule.

A test fails if a command is missing. `--json-usage` reports the effects, and `terrio mcp` derives `readOnlyHint`, `destructiveHint` and `idempotentHint` from them. Today `pixel-info` writes only with `--output` and `vsi list` writes nothing, yet both are marked destructive. The in-place safety tests in #289 could check against the same table.

One question for later: MCP sets hints per tool, and `vsi` is one tool, so `vsi list` gets the same hints as `vsi delete`. `lineref` mixes too: `create` and `get-subline` write, `get-pos` and `get-coord` only print. Every `filter` operation writes, so it can stay one tool. GDAL makes each `vsi` operation its own algorithm (`gdal vsi list`, `gdal vsi delete`) but records no effects for any of them. Splitting the mixed groups would change the MCP tool list, so I'd raise that separately, if at all.

#### Where it appears

- The Python package's `terrio` command calls the same entry point (`terrio_cli::run_as`), so it gets the flag too.
- It's not a Python or JavaScript function. The bindings already publish their own signatures.
- It's not an MCP tool. `tools/list` still describes each command for MCP.

#### Things it could feed later

The catalog would be the one machine-readable source. Each of these could be built from the same command walk. None is in PR 1.

- Shell completions and man pages (`clap_complete`, `clap_mangen`) for the packages to ship.
- A check that the hand-written `docs/cli.md` matches the commands, or a reference generated with `clap-markdown`.
- A [usage spec](https://usage.jdx.dev) (KDL, `clap_usage`) or Fig spec (`clap_complete_fig`) for tools that read those. Neither is versioned JSON, so they don't replace the catalog.
- A public `terrio_cli::command()` that returns the `clap::Command` for Rust programs.
- Per-argument MCP `inputSchema`s. That changes the contract set in PR #110, so I'd raise it only if MCP clients need it.

#### Not proposed

- No change to the MCP tool contract (`args: string[]`, PR #110).
- No new crate or dependency in PR 1. Tests check leaf coverage and required keys with `serde_json`. The branch adds about 930 lines across 12 files, most of them Rust and tests.
- No pipeline metadata until a `terrio pipeline` command exists.

#### Questions

- Is a terrio schema OK, or should it follow GDAL's layout exactly?
- Is `--json-usage` a good name, or would you prefer `terrio usage --json`? Any preference for the schema name?
- Do you want any of the items under "Things it could feed later", as follow-ups or separate issues?

If this works for you, PR 1 includes:

- `--json-usage` and the schema file;
- tests that every leaf command has the required keys, plus a `python/tests/test_cli.py` case through the Python package;
- a `docs/cli.md` section and a `ROADMAP.md` entry;
- the `docs/contributing.md` checks: `cargo fmt --all -- --check`, workspace Clippy with `-D warnings`, `cargo test --workspace`, the wasm32 build, `cargo doc` with `-D warnings`, the Rust 1.90 check and `pre-commit run --all-files`.
