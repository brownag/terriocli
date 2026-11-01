# STATE 4 -- native JSON usage dogfood and effects crosswalk

Resume point for orchestration 4. Plan: `EXECUTION_PLAN_4.md`. Worker prompt: `PROMPT_TEMPLATE_4.md`.
Circled goal: `G21` in `GOALS.md`. Repo: `/home/andrew/AI/terriocli`, branch `feat/terriocli-core`.

## Baseline and pre-wave checklist

- [x] Working tree includes user-requested modification to `planning/GOALS.md`; preserve it.
- [x] terriocli baseline: `TERRIO_BIN=$PWD/.development/bin/terrio Rscript -e 'devtools::test()'`
      -> FAIL 0 / WARN 0 / SKIP 0 / PASS 870.
- [x] terriocli starting commit: `3808ee5`.
- [x] terrio checkout observed at `48efb49` on `main`; unrelated untracked paths observed:
      `Makefile`, `TODO.md`, `docs/research/`. No changes made there.
- [x] P2 verified 2026-11-01: terrio HEAD = `48efb49b1680201be6cbb5fb9eaf7dfc2531b595` on `main`;
      untracked `Makefile`, `TODO.md`, `docs/research/` untouched.
- [x] P3 built at `CARGO_TARGET_DIR=/home/andrew/AI/terrio-targets/json-usage-v0.1`
      (`cargo build -p terrio-cli --release`); binary
      `/home/andrew/AI/terrio-targets/json-usage-v0.1/release/terrio`, `terrio 0.6.0`.
      Root `--json-usage` -> `schema_version` 0.1, `unstable` true, 155 command nodes
      (98 top-level children); root payload sha256 `7f3a77d75808c7dfb866595045ebc6672be0851728669d8169bc3e8bbcaffaf4`
      (2,006,656 bytes, saved `.development/p3/root-usage.json`). Nested `terrio vsi --json-usage`
      works (exit 0 and emits the full wrapper). Note: top-level `raster` is not a command.
- [x] P4 reconfirmed: processx 3.9.0, jsonlite 2.0.0, withr 3.0.3, devtools 2.5.2,
      testthat 3.3.2, roxygen2 8.1.0; baseline `FAIL 0 / WARN 0 / SKIP 0 / PASS 870`.

## Wave board

| Task | Title | Wave | Depends on | Status |
| --- | --- | --- | --- | --- |
| 4.1.1 | Map merged terrio v0.1 JSON usage | 1 | P1-P4 | done (`1a0f385`) |
| 4.1.2 | Resolve unknown native argument types through an explicit registry | 1 | 4.1.1 | done (`0b04885`) |
| 4.2.1 | Classify the complete current terrio command tree | 2 | 4.1.1, 4.1.2 | done (`491bd0a`) |
| 4.3.1 | Default to native usage and dogfood the full catalog | 3 | 4.1.1, 4.1.2, 4.2.1 | done (`9204c14`) |
| 4.3.2 | Resolve generated wrapper name collisions and regenerate wrappers | 3 | 4.3.1 | done (`3886d36`) |
| 4.4.1 | Produce the effects crosswalk and terrio coding-agent prompt | 4 | 4.3.1, 4.3.2 | done (`8f03b1b`) |

Re-scope 2026-11-01 (user-approved): D-47 adds task 4.3.2 because the `pipeline` leaf's generated
`terrio_pipeline` name collides with the exported constructor.

Re-scope 2026-11-01 (user-approved): D-45 adds task 4.1.2 (explicit unknown-type registry) because the
merged catalog reports `unknown` for 11 textual args in 9 leaves, which would block the 4.2.1/4.3.1
full-catalog acceptance under a blanket fail-closed rule. D-46 records committing on `main`.

## Wave-end verification log

- Wave 1 (2026-11-01): `spec_native` 126 pass, `spec_build` 38 pass; full suite run pending after
  wave 3 per plan §7. Commits `1a0f385`, `0b04885`. GOALS.md user change preserved (uncommitted).
- Wave 2 (2026-11-01): full suite 910 pass / 0 fail / 0 warn / 0 skip; native scratch build 154
  entries from 150 overrides. Commit `491bd0a`.
- Wave 3 (2026-11-01): `spec_build` 56, `generate_wrappers` 55, full suite **942 pass / 0 fail /
  0 warn / 0 skip** using `TERRIO_BIN=/home/andrew/AI/terrio-targets/json-usage-v0.1/release/terrio`;
  `R CMD build` + `R CMD check --no-manual` -> Status OK (0 errors/warnings/notes).
  Commits `9204c14`, `3886d36`. `.development/bin/terrio` updated to the 0.6.0 build (the old 0.5.0
  pin now trips the by-design version gate).
- Wave 4 (2026-11-01): report/prompt only; 150/150 leaf rows verified. Commit `8f03b1b` (plus
  planning docs `5ab2576`). GOALS.md G21 marked done; G10 left as external watch.
- Pre-wave drift note: P2 verified terrio HEAD `48efb49` at 11:20; by wave 4 it was `93d8917`
  (catalog 0.1.1). Built binary/spec remain pinned to `48efb49`; no retargeting.

## Task reports

### 4.1.1 -- Map merged terrio v0.1 JSON usage

- Status: done; commit `1a0f385`; targeted `devtools::test(filter = "spec_native")` -> 110 pass.
- `R/spec_native.R` maps the v0.1 wrapper (`command`/`subcommands`/`path`/flat `arguments`), filters
  metadata args (`help`/`version`/`json_usage`), maps aliases/nargs/defaults/choices/metavar, keeps
  draft buckets and placeholders, and fails closed on `unknown`.
- New fixture `tests/testthat/fixtures/json-usage/v0.1.json`; tests are fixture-only (no binary).
- Gotchas for 4.1.2/4.3.1: `R/spec_build.R::.native_spec_from_bin()` still walks `sub_algorithms`;
  `fixtures/json-usage/minimal.json` is now unused prototype input; absolute-path booleans and the
  11 `unknown` args need the registry/render policy.

### 4.1.2 -- Resolve unknown native argument types through an explicit registry

- Status: done; commit `0b04885`; `spec_native` 126 pass, `spec_build` 38 pass.
- `build/native_type_fallbacks.json` lists the 11 `unknown` pairs as `string` with terrio-source
  rationales; `R/spec_native.R` resolves only exact `command.arg` keys and rejects stale keys;
  `R/spec_build.R::.native_fallbacks()` validates the registry and `.native_spec_from_bin()` forwards it.
- Scratch full-catalog mapping over `.development/p3/root-usage.json`: 154 commands (150 leaves,
  4 groups), 11 fallbacks applied, 0 `unknown` remaining (317 boolean / 410 integer / 400 real /
  1058 string args).
- Gotcha for 4.3.1: leaf detection still uses `sub_algorithms`; the 4.4.1 crosswalk must record the
  upstream catalog gap (11 unknown types, only 2 with `choices`).

### 4.2.1 -- Classify the complete current terrio command tree

- Status: done; commit `491bd0a`; full suite 910 pass (0 fail/warn/skip).
- `build/access_overrides.json` now has 150 leaf overrides, 0 missing/0 extra; scratch native build
  (`SPEC_OUT=.development/4.2.1/spec-verify.json`) exits 0 with 154 entries (150 leaves, 4 groups),
  source `json-usage`, terrio 0.6.0 at `48efb49`.
- Families: raster 39, vector 41, pointcloud 42, manage 8, meta 6, multidim 4, vsi 9, crs 1;
  16 read-only leaves. `check` and `gpkg-validate` classified `meta`.
- No existing entry content changed; `calc`/`sample` arg names already match the mapped `--long`
  (`input`/`raster`), so the proposed renames were correctly not applied.
- Crosswalk follow-ups captured in `.development/4.2.1/crosswalk-followups.md` (pipeline embedded
  writes, tile/retile resume + secondary outputs, sozip variadic mixed-role output, idempotency
  questions, streamability assumptions) for task 4.4.1.

### 4.3.1 -- Default to native usage and dogfood the full catalog

- Status: done; commit `9204c14`; `spec_build` 56 pass. Native default + fail-closed hardening,
  `.native_spec_from_bin()` leaf detection fixed to `subcommands`, docs/AGENTS/Makefile updated.
- Tracked spec regenerated at terrio 0.6.0 / `48efb49` / `source: json-usage`: 154 entries
  (150 leaves + 4 groups), 0 `unknown` args.
- `make regen` blocked: generated `terrio_pipeline` collides with the exported pipeline constructor;
  resolved by D-47 in task 4.3.2. `R/terrio_*.R` still stale (125 files) until 4.3.2.
- Gotcha for 4.4.1: pre-existing `as-features` override classifies its `input` as `vector_dataset`
  although the command reads a raster (description: "The input raster"); record, do not reclassify here.

### 4.3.2 -- Resolve generated wrapper name collisions and regenerate wrappers

- Status: done; commit `3886d36`; `generate_wrappers` 55 pass.
- `.gen_fn_name()/.gen_taken()` plus a deterministic `_cmd` suffix; `@note` records the rename;
  suffixed-name and final-name duplicates still error.
- `make regen` twice: 150 wrappers, byte-identical; `R/terrio_pipeline_cmd.R` present,
  `R/terrio_pipeline.R` absent, `R/pipeline.R` untouched. `make docs` added 25 Rd files and 25
  NAMESPACE exports (including `terrio_pipeline_cmd`).

### 4.4.1 -- Produce the effects crosswalk and terrio coding-agent prompt

- Status: done; commit `8f03b1b`.
- `planning/ref3/json-usage-effects-crosswalk.md` (535 lines): 150-row leaf table (150 unique keys,
  0 missing/extra; wrapper column incl. `terrio_pipeline_cmd`), v0.1 field inventory (no effects),
  three-surface comparison, `vsi`/`lineref`/`filter` mixed groups, conditional/aliasing/idempotency
  cases, test matrix, bounded upstream model, 10 open questions, evidence index.
  Statuses: create 116, aligned-read 11, conditional 8, mixed-group-divergence 5, in-place 5,
  destructive 4, aliasing 1.
- `planning/TERRIO_EFFECTS_AGENT_PROMPT.md` (140 lines): plan-first handoff with repo boundary,
  inspect-first step, behavior-based test requirements, full-suite gate, and explicit no push/PR/issue.
- Findings reported, not fixed: `as-features` input typed `vector_dataset` though terrio reads a
  raster; terrio HEAD moved `48efb49` -> `93d8917` (catalog 0.1.1) during the orchestration
  (artifacts stay pinned to the dogfood snapshot).
