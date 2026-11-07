# STATE 5 -- Command module and `.new_arg` constructor

Orchestration 5. Plan: `planning/EXECUTION_PLAN_5.md`. Worker skeleton: `planning/PROMPT_TEMPLATE_5.md`.
Resume from this file: the wave board below is the source of truth.

## Baseline (record before wave 1)

- [x] HEAD recorded: `a43ca45` on `main`.
- [x] Working tree: tracked files clean. The three planning files for orchestration 5 are untracked.
- [x] Pinned binary present and reports terrio 0.6.0.
- [x] Full suite run with `TERRIO_BIN` set to the pinned binary: **942 pass, 0 fail, 0 skip**
      (log: `.development/baseline_test_bin.log`). Without `TERRIO_BIN`: 912 pass, 0 fail, 11 skip.
      The binary-backed tests only run when `TERRIO_BIN` is set, so the baseline uses it.
- [x] `planning/tasks/` exists.
- [x] `docs/decisions/` confirmed absent (no ADR constrains this plan).

## Wave board

| Wave | Task | Title | Status |
| --- | --- | --- | --- |
| 1 | 5.1.1 | `.new_arg()` constructor and invariants | done |
| 2 | 5.2.1 | Native path adopts `.new_arg`; restore repeatable (D-48) | done (`67e1fe4`) |
| 2 | 5.2.2 | Help path and override patcher adopt `.new_arg` | done (`b8d847f`) |
| 3 | 5.3.1 | Drop name patch; regenerate spec and wrappers | pending |
| 4 | 5.4.1 | Command module (`R/command.R`) | pending |
| 5 | 5.5.1 | Pipeline, gdalg, interop onto Command module; in-place final step | pending |
| 5 | 5.5.2 | Run and job onto Command module; primary output | pending |
| 6 | 5.5.3 | Registry, guardrails, mcp_schema, generate onto Command module | pending |
| 7 | 5.6.1 | Shipped-spec contract tests | pending |

Execution is serial (D-58). Run in the order above; within a wave, one task at a time.

## Wave gates

- [ ] After wave 3: `git diff -- R/terrio_*.R` shows only repeatable-option changes (5.3.1 a–b).
- [ ] After wave 6: `make regen` is a no-op (5.5.3 a).
- [ ] After wave 7: full `make test` green; count recorded against baseline.
- [ ] Closeout (orchestrator only): `make check` (`R CMD build` and `R CMD check`).
      `make docs` only if an `@export` was added (none planned).

## Task reports

<!-- Workers append "## <id>" sections here, at most 15 lines each. -->

## 5.1.1

- Status: done. Commit `f8a9230`.
- Files: `R/arg.R` (new, 67 lines): `.new_arg(name, ...)`, `.arg_formal(name)`.
  `tests/testthat/test-arg.R` (new, 69 lines).
- Tests: `devtools::test(filter = "arg")`: 40 pass, 0 fail.
- Deviation for 5.3.1: `formal` is not a record field. The record stays at the 19 `.arg_fields`.
  `.arg_formal(name)` derives the formal, matching `.gen_formal` (`R/generate.R:49`). 5.3.1 must
  call `.arg_formal()` instead of reading a `formal` field.
- Orchestrator answers to the worker's questions: formal matches the generator; geo_type
  defaults to type (non-dataset must equal type, dataset must be a dataset geo type); defaults
  follow `.blank_arg`; no vocabulary checks; `...` overrides, unknown names rejected.
- Gotcha: no `count` field exists in `.arg_fields`. The plan's count/max_count rule reduces to
  `max_count`.

## Blocker found in wave 3 (orchestrator)

- `make spec` on the pinned 0.6.0 binary fails: "Argument 'coords' has geo_type 'string' but type
  'real'". Cause: `.new_arg()` invariant 3 (`R/arg.R`) rejects the convention that positionals
  always have `geo_type = "string"` (`R/spec_native.R:195`, `R/spec_parse.R:240`).
- This regression came from 5.2.1 (`67e1fe4`), which routed native args through `.new_arg`. The
  orchestrator approved a check that the fixture positionals were all string-typed, but the real
  catalog has a `real` positional. That was a wrong call.
- Fix (in flight): invariant 3 allows `geo_type = "string"` for positionals only. Options keep
  `geo_type = type`. Change scoped to `R/arg.R` and `tests/testthat/test-arg.R` (5.1.1 files).
- Wave 3 (5.3.1) stays paused until the fix is verified.

## 5.3.1 (wave 3)

- Status: done with a deviation. Commit `bb4045a`: generator uses `.arg_formal()`, the spec is
  regenerated (301 `repeatable: true` entries; no `name` changes), and `terrio_commit` is
  `48efb49`. The first rebuild wrote `unknown` because `TERRIO_COMMIT` was not set; rebuilt with it.
- Deviation: the wrapper diff is empty. `R/terrio_*.R` regenerates byte-identical. The generator
  never reads `repeatable` or `max_count`, so acceptance (a) and (b) (repeatable signature
  changes) cannot hold. The plan assumed a change the generator never makes.
- Open decision for the user: should repeatable options change the R wrapper signatures? If yes,
  `R/generate.R` needs a rule for repeatable formals. That affects 5.5.3 acceptance.
- Tests: `devtools::test(filter = "generate_wrappers|spec_build")`: 111 pass, 0 fail.

## 5.2.1

- Status: done, not committed.
- Files: `R/spec_native.R` (`.native_arg` now returns `.new_arg(...)`; `repeatable` = append with unit or unbounded max; `max_count` 2147483647L when repeatable). `tests/testthat/test-spec_native.R` (3 new named tests).
- Tests: `devtools::test(filter = "spec_native")`: 142 pass, 0 fail.
- Positional check: all 6 fixture positionals map to type `"string"`. None hit the geo_type invariant. Nothing to stop on.
- Deviation: test uses command `sort` for `layers` (`--layer`); it is not under `warp`.

## 5.2.2

- Status: done, not committed.
- Files: `R/spec_parse.R` (`.help_positionals` and `.help_options` records now built by `.new_arg`; `.help_fix_names` kept per Q1). `R/spec_overrides.R` (`.blank_arg` is `.new_arg(name)`). `tests/testthat/test-spec_parse.R` (1 new named test).
- Tests: `devtools::test(filter = "spec_parse|spec_overrides")`: 320 pass, 0 fail, 0 warn.
- Baseline: `.help_args`/`.parse_terrio_help` output over all 18 fixtures identical to pre-edit dump (`.development/baseline_5_2_2.rds` vs `after_5_2_2.rds`).
- Deviation: spec premise on `.help_fix_names` was wrong; kept per orchestrator answer to Q1.

## Closeout (orchestrator)

- Waves 1-7 done. Commits: 5.1.1 `f8a9230` (+ fix `a5867a5`), 5.2.1 `67e1fe4`, 5.2.2 `b8d847f`,
  5.3.1 `bb4045a`, 5.4.1 `2d0eb7d`, 5.5.1 `392290f`, 5.5.2 `f83f7fb`, 5.5.3 `dd35d3a`,
  mcp-defaults fix `cf5829b`, 5.6.1 `c442f94` (+ check-compat fix `d1c35bc`).
- `make test` (pinned binary): 1237 pass, 0 fail, 0 warn (baseline was 942).
- `make check`: Status OK.
- Open decisions for the user:
  1. Repeatable options do not change R wrapper signatures. The generator never reads
     `repeatable`/`max_count`. D-48 acceptance (a)/(b) for 5.3.1 is unmet by design.
  2. Positional `input` (color-relief) has `nargs = 2` and `repeatable = TRUE`, which breaks the
     constructor's own invariant. Its origin is not yet traced.
- Discovered: the generator's `is_group` closure (`&&`) differs from `.cmd_is_group` (`||`).
  Left unchanged.
- Behaviour change (D-52): interop default output path changes for six in-place commands
  (clean-collar, dataset-rename, edit, nearblack, rename-layer, vsi move).
- Coverage gap: the `_cmd` "is also taken" error branch in `R/generate.R` is unreachable with the
  real reserved set; its old mocked test was removed.
- Fixed in flight: `.new_arg` positional geo_type rule (`a5867a5`); MCP default arrays (`cf5829b`).
