# STATE 3 -- native usage parity

Resume point for orchestration 3. Plan: `EXECUTION_PLAN_3.md`. Worker prompt: `PROMPT_TEMPLATE_3.md`.
Circled goal: `G19` in `GOALS.md`. Branch: `feat/terriocli-core` (no remote, not pushed).

## Baseline (record before wave 1)

- [x] Tests, 2026-10-31, at `997fc4e`:
      `TERRIO_BIN=$PWD/.development/bin/terrio Rscript -e 'devtools::test()'`
      -> FAIL 0 / WARN 0 / SKIP 0 / PASS 697
- [x] `R CMD check --no-manual`: Status OK at the end of orchestration 2
- [x] Pinned binary: `.development/bin/terrio` -> `terrio 0.5.0`, spec commit `48844b1`
- [x] **P1 branch binary**: `/home/andrew/AI/terrio-targets/main/debug/terrio` -> `terrio 0.6.0`,
      branch `feat/cli-json-usage1` at **`f39700f`** (rebased on `origin/main` `0baba2f`; 2 commits
      behind `origin/main` at the time of writing). Unreleased; every parity number is reported
      against this SHA.
- [x] P2: re-run on the branch tip `3fa5c12` before wave 1 -> FAIL 0 / WARN 0 / SKIP 0 / PASS 697
- [x] **P3**: reference dump saved to `.development/usage-f39700f.json` (913 KB, `schema_version`
      0.1, 155 nodes / 150 leaves). Gitignored; workers read it instead of re-running the binary.
- [x] Recon: `build/access_overrides.json` already carries `family`/`semantics` per command and
      `access_mode`/`geo_type`/`repeatable` per argument (D-31 needs no migration).
- [x] Recon: `R/generate.R` reads `positional`, `position`, `name`, `type`, `description`,
      `default_value`, `choices`, `access_mode`, `family`, `semantics`; it never reads `aliases`.

## Environment

- Two binaries are in play: the pinned 0.5.0 (regression checks) and the `f39700f` branch build
  (parity run). Never mix them in one comparison.
- `TERRIO_USAGE_SOURCE` is unset by default; `make spec` must stay help-parsed and byte-identical
  until G11.
- `make drift` still exists from orchestration 2 (dev targets only).

## Wave board

| Task | Title | Wave | Depends on | Status |
| --- | --- | --- | --- | --- |
| 3.1.1 | `R/spec_native.R`: map a `--json-usage` document to spec Usages | 1 | -- | done (b0c889b) |
| 3.2.1 | `TERRIO_USAGE_SOURCE`: build the spec from either source | 2 | 3.1.1 | done (a48e0dd) |
| 3.2.2 | `tests/testthat/test-spec_native.R` | 3 | 3.1.1 | done (40fe442) |
| 3.4.1 | Parity run and the gap report | 4 | 3.2.1, 3.2.2 | pending |

Wave status: W1 done · W2 done · W3 done · W4 pending

Execution is **serial** (D-33): `.development/` is gitignored, so the binary and the saved dump are
invisible in worktrees, and `devtools::load_all()` in one worker can load `R/spec_build.R` while
another writes it. No two workers run at once in this orchestration.

## Wave-end verification log

<!-- per wave: full test counts, R CMD check result (errors/warnings/notes), commit SHAs -->

- **W1** (2026-10-31): `TERRIO_BIN=$PWD/.development/bin/terrio devtools::test()` -> FAIL 0 / WARN 0 /
  SKIP 0 / PASS 697. `R CMD check --no-manual`: Status OK. Orchestrator re-ran the acceptance:
  155 native nodes, filtered keys `c("warp","vsi","vsi delete")`, full override set -> 128 entries
  (125 leaves + 3 groups), matching the committed spec count. Commit b0c889b.
- **W2** (2026-10-31): `devtools::test()` -> FAIL 0 / WARN 0 / SKIP 0 / PASS 697. `R CMD check
  --no-manual`: Status OK. H11 re-verified by the orchestrator (byte-identical apart from `generated`).
  Commit a48e0dd.
- **W3** (2026-10-31): `devtools::test()` -> FAIL 0 / WARN 0 / SKIP 0 / PASS 784; the drift and
  spec_native filters alone stay green. `R CMD check --no-manual`: Status OK. Commit 40fe442.

## Task reports

<!-- Orchestrator-owned. Copy each worker's ## <id> section here after verifying the task (<= 15 lines). -->

## 3.1.1

- Status: done, commit b0c889b. `R/spec_native.R` (174 lines, internal `@noRd` only, no new Imports):
  `.native_tree()` (pre-order DFS, `_root`, duplicate stop), `.native_key_set()` (document order,
  `_root` excluded, groups only with a kept descendant), `.native_arg()`, `.native_usage(node, key)`,
  `.native_spec()`.
- Verified by orchestrator: acceptance prints `ok`; 155 nodes; filtered key set is
  `c("warp","vsi","vsi delete")`; full override set yields 128 commands, matching the spec.
- Mapper emits parser-equivalent placeholders only -- `family` `NA`, placeholder `semantics`,
  `access_mode` `none`/`read_only`, `geo_type` = mapped type for options and `"string"` for
  positionals. No policy fields (D-31); overrides remain the only patch point.
- Positional indices: one global 0-based counter across input -> input_output -> output; `edit` gives
  `input@0`, `output@1`; `crs` gives `crs@0`, `coords@1`.
- Gotchas for 3.2.1: groups carry empty argument buckets and unfiltered `subalgorithms`; booleans get
  `nargs 0`, `min 0`, `max 1`, `metavar NULL`; `max_count: null` becomes `2147483647L`; the single
  array default (`retile --tile-size`) stays a list of strings.
- Deviations: `.native_usage()` takes two arguments, per the task block (the plan prose said three).

## 3.2.1

- Status: done, commit a48e0dd. `R/spec_build.R` (166 lines): `.help_spec(bin, keys)`,
  `.native_spec_from_bin(bin, keys)`, `.build_spec(bin, source, keys, commit)`,
  `.spec_document(commands, version, commit, source, date)`. `build/build_specs.R` is now a 40-line
  wrapper reading `TERRIO_BIN`, `TERRIO_COMMIT`, `TERRIO_USAGE_SOURCE`, `TERRIO_SPEC_KEYS`,
  `SPEC_OUT`; `make spec-native` added; one `AGENTS.md` line.
- H11 verified by orchestrator: `SPEC_OUT` rebuild from the 0.5.0 binary == committed spec apart from
  the `generated` line (exactly 2 diff lines, both that field); `inst/specs/` never modified.
- Native path verified by orchestrator: `TERRIO_SPEC_KEYS="warp,vsi delete"` -> keys
  `warp, vsi, vsi delete`, `source: "json-usage"`, `terrio_version: 0.6.0`, and overrides still apply
  (`warp` family `raster`, `--tr` type `real`, access `none`).
- `make spec-native` without keys against the 0.5.0 binary fails cleanly (`unexpected argument
  '--json-usage'`, exit 2, no output file).
- Gotcha for 3.4.1: the override set is intersected with the leaf filter before
  `.check_override_keys()`, so a partial build does not report the unbuilt commands as `extra`.
- `terrio --version` is called once per build, outside the source helpers.

## 3.2.2

- Status: done, commit 40fe442. `tests/testthat/test-spec_native.R` (12 `test_that` blocks) and
  `tests/testthat/fixtures/json-usage/minimal.json` (hand-written, independent of the 913 KB dump).
- Coverage: `.native_tree()` keys, document order and duplicate stop; `.native_key_set()` order, H3
  group retention, `_root` exclusion, empty keep; `.native_arg()` H4 names (long, short `-r`, two-word
  metavar, clap-id fallback), H5 type map plus unknown-type error, H7/H8 counts, H6 default shapes
  (string, array, absent), `choices` present/absent (H12), `aliases`, `geo_type`, `access_mode`,
  `required`; `.native_usage()` bucket placement, H9 global counter, group shape, input immutability;
  `.native_spec()` selection and group retention.
- `devtools::test(filter = "spec_native")` -> FAIL 0 / WARN 0 / SKIP 0 / PASS 87 (orchestrator re-ran).
- No `skip()`, no binary, no network, no writes.
- Gotcha for 3.4.1: the fixture proves the mapper contract only; real-document quirks (332
  `max_count: null` arguments, one array default) are exercised by the parity run, not here.
