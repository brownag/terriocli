# STATE 7 -- CI, terrio v0.7.0 spec refresh, and re-split positionals

Orchestration 7. Plan: `planning/EXECUTION_PLAN_7.md`. Worker skeleton: `planning/PROMPT_TEMPLATE_7.md`.
Resume from this file: the wave board below is the source of truth.

## Baseline (record before wave 1)

- [x] `git status` clean. HEAD = `9ef4fd3`.
- [x] Pinned binary (`.development/bin/terrio`, 0.6.0, `48efb49`) reports `terrio 0.6.0`.
- [x] Full suite with the pinned binary: `TERRIO_BIN=/home/andrew/AI/terriocli/.development/bin/terrio make test`.
      Expected 1251 pass, 0 fail, 0 skip (STATE_6 closeout). Actual: 1251 pass, 0 fail, 0 skip (log: `/home/andrew/AI/terrio-targets/baseline-test.log`).
- [x] `make check` before wave 1: `Status: OK`.
- [x] `origin/main` = `3808ee5`. Local `main` ahead by 29 (0 behind).
- [x] `.github/` absent.

## Wave board

| Wave | Task | Title | Status |
| --- | --- | --- | --- |
| 1 | 7.1.1 | Build v0.7.0 binary and gap report | done |
| 2 | 7.2.1 | Classify new and changed leaves | done (`1fc43e2`) |
| 2 | 7.2.2 | Register new `unknown` types (if any) | done (no change needed) |
| 3 | 7.3.1 | Rebuild spec and regenerate wrappers at v0.7.0 | done (`e297fdd`) |
| 4 | 7.4.1 | G3: positional descriptions and numeric check | done (`b0be48e`) |
| 5 | 7.5.1 | Fix suites broken by v0.7.0 | done (no fix needed) |
| 6 | 7.6.1 | CI workflow (check + binary-tests) | done (`1df7b46`) |
| 6 | 7.6.2 | README pin to v0.7.0 | done (`0b0431c`) |
| 7 | 7.7.1 | Closeout: docs, full checks, push, first CI run | in progress |

Execution is serial by wave. Within wave 2 and wave 6, tasks may run in parallel (disjoint files).
Run the other waves one task at a time.

## Wave gates

- [x] After wave 1: `.development/v070-gap.md` exists; `terrio-0.7.0 --version` = `terrio 0.7.0`.
- [x] After wave 2: `make spec` with the 0.7.0 binary completes (155 entries), no unclassified-command error.
- [x] After wave 3: `make regen` idempotent (md5 identical on second run); 151 files changed, 1 new (`R/terrio_preview.R`), 0 removed.
- [x] After wave 4: re-split positional descriptions updated; `tr` is `real` in the spec (see 7.4.1 for why, not `number`).
- [x] After wave 5: full `make test` with 0.7.0 binary: 1252 pass, 0 fail, 0 skip.
- [x] After wave 6: YAML parses; no `48844b1` in `README.md` or `README.Rmd`.
- [x] Closeout (orchestrator only): `make docs` done; `make test` 1252/0/0 done; `make check` `Status: OK` done.
      Pushed `main` to `origin` (`3808ee5..5f424e2`, then `ab3945a`). First run `42404516934` failed with no jobs
      (workflow used `runner.temp` in job-level `env`). Fixed forward in `ab3945a`. Green run: https://github.com/brownag/terriocli/actions/runs/42404578603 (check: success, test: success).

## Task reports

<!-- Workers append "## <id>" sections here, at most 15 lines each. -->

## 7.1.1
- Status: done. Built terrio v0.7.0 from a `git archive` extract at `/home/andrew/AI/terrio-targets/v0.7.0` (tag peels to `f24cd158`). terrio repo untouched.
- Files: `.development/bin/terrio-0.7.0`, `.development/usage-v0.7.0.json`, `.development/v070-gap.md`, `.development/gap_v070.R`.
- Build: `cargo build -p terrio-cli --release`, 1m 22s on 32 cores, log at `/home/andrew/AI/terrio-targets/v0.7.0-build.log`.
- Gap: old leaves 154, new 151; added 1 (`preview`); removed leaves 0 (the four keys are group nodes); changed 14; unknown-typed args 11 (all already registered).
- Deviation: the old native 0.6.0 catalog is not stored, so the old side is the committed spec. Argument counts exclude hidden args, `help`, and `version`.

## 7.2.1
- Status: done, commit `1fc43e2`. Added the `preview` override (family `meta`, input read_only, `-o` output create_or_overwrite).
- Changed leaves needed no override edit: the existing positional and option overrides still match the 0.7.0 catalog.
- Tests: `spec_overrides` 53 pass, 0 fail.

## 7.2.2
- Status: no change needed. All 11 `unknown` args are already keys in `build/native_type_fallbacks.json`.

## 7.3.1
- Status: done, commit `e297fdd`. Kept `.development/bin/terrio-0.6.0`; installed 0.7.0 as `.development/bin/terrio`.
- Spec: `terrio_commit` = `f24cd158b18bc53e84b21b8c024db0e44fc44f1c`, 155 entries.
- `make regen` idempotent (md5 identical). 151 files changed, +693/-171 lines in `inst/specs` and `R/terrio_*.R`. New wrapper `R/terrio_preview.R`; 0 removed.
- `@param` lines: 13 added, 5 removed.
- Test change: `test-spec-contract.R` pinned count of repeatable options 282 -> 284. The two new ones are `preview --bands` and `preview --layer`, both `Vec` options.
- Tests: `generate_wrappers|spec-contract` all pass.

## 7.4.1
- Status: done, commit `b0be48e`. Added `description` to 9 positional overrides (8 commands; `pansharpen` has two). Input-only text; the output positional has no catalog description, so it is unchanged.
- The `description` key is already in `.arg_fields`, so `.patch_arg` needed no change.
- Numeric check: `warp --tr` is `real` in the spec, not `number`. The spec vocabulary maps native `number` to `real` (`R/spec_native.R:108`), and the 0.6.0 spec did the same. The plan's acceptance wording is wrong, so no change was made.
- Grep acceptance: `The input rasters, then the output path` in `R/terrio_warp.R` = 0.
- Tests: `spec_overrides|spec-contract` pass.

## 7.5.1
- Status: done, no fix needed. Full suite with 0.7.0: 1252 pass, 0 fail, 0 skip (baseline 1251 at 0.6.0; +1 from the new `preview` tests).

## 7.6.1
- Status: done, commit `1df7b46`. `.github/workflows/R-CMD-check.yml` with `check` and `test` jobs.
- `TERRIO_REF` is pinned once in `env`. The `test` job builds terrio via `terrio_install(method = "cargo", ref, dest)` with `pkgload::load_all()`, caches cargo and the build, and sets `TERRIO_BIN` via `$GITHUB_ENV`.
- Deviation: `actions/checkout@v4` instead of the skill's `@v3`, for the current major version.
- YAML parses. `TERRIO_BIN` appears only in the `test` job.

## 7.6.2
- Status: done, commit `0b0431c`. Install example now `ref = "v0.7.0"` (README.md:37, README.Rmd:44). Pin note (README.md:215) is "terrio 0.7.0 at commit f24cd158 (tag `v0.7.0`...)".
- Deviation from the plan's grep wording: `f24cd158` appears once (the pin note), not twice, because the install example uses the tag, per D4.

## 7.7.1 (closeout)
- `make docs`: exit 0. Changed `NAMESPACE` (+`export(terrio_preview)`) and 20 `man/` files; new `man/terrio_preview.Rd`.
- `make test` (0.7.0 binary): 1252 pass, 0 fail, 0 skip.
- `make check`: first run `Status: 1 NOTE` (hidden directory `.github` in the tarball). Fixed by adding `^\.github$` to `.Rbuildignore`; rerun `Status: OK`.
- GOALS.md: G4, G2, G3 moved to Done; the stale "no remote" audit note removed.
- Fix forward: `ab3945a ci: read runner paths in step env, not job env`. Run `42404578603` green.
