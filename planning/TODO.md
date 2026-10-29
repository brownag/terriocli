# TODO

## Goal
Apply the two-axis code-review fixes (Standards and Spec) to `planning/UPSTREAM_ISSUE_DRAFT.md` and commit them.

## Tasks

### 1. Factual corrections
- [x] Surfaces: say that the Python `terrio` command calls the same CLI entry point (`terrio_cli::run_as`), not "the same `run`".
- [x] Argument `type`: remove "Clap doesn't name a value parser's Rust type". Say that `string`/`integer`/`number`/`boolean` come from the value parser's `type_id()`, that `path` needs a small side table because positionals are all `String`, and that anything else is `unknown`.
- [x] #110: refer to it as the MCP args contract PR (it is a merged PR, not an issue).

### 2. Standards fixes
- [x] PR 1 validation list: add `cargo test --workspace`, the wasm32 build, `cargo doc` with `-D warnings`, the MSRV 1.90 check and `pre-commit run --all-files`, following `docs/contributing.md`.
- [x] PR 1 tests: add a `python/tests/test_cli.py` case for `terrio --json-usage` through the Python package.
- [x] Surfaces: say that `tools/list` stays the MCP surface for command descriptions.
- [x] Acknowledgements: say the credit is a "follows GDAL's layout" line, as for GEOS, not an entry in the list of GDAL code attributed in `NOTICE`.
- [x] argv pre-scan: say it shares the `calc` rewrite's pre-parse step instead of adding a second special case.

### 3. Risks (from research §G)
- [x] Add the risks: variadic positionals (`warp`, `mosaic`), and a literal `--json-usage` passed as an argument value.

### 4. Final check and commit
- [x] Re-read the whole draft for consistency and keep its voice; no follow-up details or other-interface additions (not selected).
- [x] Commit `planning/UPSTREAM_ISSUE_DRAFT.md` and `planning/TODO.md` with a conventional `docs(planning):` message.

## Notes
- Decisions: keep `schema_version` and the JSON Schema file, with tests checking required keys with `serde_json` (no new dependency); exact types through `type_id`; of the dropped research items, add only the risks.
- This replaces the previous completed plan (G1–G8) in `planning/TODO.md`.
- Edits are limited to `~/AI/terriocli/planning/`; nothing in the terrio repo changes.
