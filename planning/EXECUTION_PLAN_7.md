# Execution Plan 7 -- CI, terrio v0.7.0 spec refresh, and re-split positionals

Orchestration 7. State: `planning/STATE_7.md`. Worker skeleton: `planning/PROMPT_TEMPLATE_7.md`.
Source goals: `planning/GOALS.md` **G4** (circled), **G2** and **G3** (sequenced, pulled into this
orchestration by the user's decisions below).

## Goal & Scope

**Goal (user's terms):** the repo has a remote, `main` as the default branch, and green CI running
`R CMD check` plus binary-backed tests against a pinned terrio build. The pin moves to the latest
terrio tag, v0.7.0, and the spec and wrappers are rebuilt from it, which includes the re-split
positional and numeric-type work (G3).

**In scope**
- New CI workflow in `.github/workflows/`: an `R CMD check` job (no binary) and a binary-backed test
  job that builds terrio v0.7.0 with cargo, cached.
- Pin bump to terrio v0.7.0 (`f24cd158b18bc53e84b21b8c024db0e44fc44f1c`, the peeled commit of tag
  `v0.7.0`): classify new and changed leaves in `build/access_overrides.json`, rebuild
  `inst/specs/terrio_usage.json`, regenerate `R/terrio_*.R`, fix suites broken by the new binary.
- G3: description overrides for the eight re-split positionals (`warp`, `mosaic`, `dem`, `concat`,
  `pansharpen`, `raster-index`, `vector-index`, `gti-create` `input`); confirm numeric types come
  from native usage.
- README install example and pin note moved to v0.7.0.
- Push `main` to `origin` and verify the first CI run is green.

**Out of scope**
- Any change in `/home/andrew/AI/terrio` (source, branches, tags). Build from a `git archive`
  extract, not a worktree, so terrio's `.git` is not touched.
- G5 (`@examples` in wrappers), G6 (remaining ADRs), G7 (vignettes), G8 (guardrails), G9 (gdalg).
- Multi-OS CI matrix (default: `ubuntu-latest` only; see D7).
- Upstream effects work (PR 2).

**Verbatim constraints from the user**
- "Pin CI and README to v0.7.0 (latest tag), include the spec refresh."
- "Refresh plus G3 in the same goal."
- "Build pinned rev 48efb49 with cargo, cached" (superseded for the pin by v0.7.0; the cached-cargo
  strategy stands).
- "Push main directly, then fix CI forward."
- "Out of scope: any change in /home/andrew/AI/terrio."
- Exit criteria from GOALS: the CI workflow is on `origin/main`, and its first run is green with
  `R CMD check` `Status: OK`.

## Decision log (dated)

- **D1 (2026-11-07, user):** binary-backed tests run in CI by building terrio from source with cargo,
  cached. Not skipped, not a release download. Why: the integration contract is checked on every push
  against the exact revision the spec was built from.
- **D2 (2026-11-07, user):** publish by pushing `main` directly to `origin`, then fix CI forward if
  the first run is red. Why: user preference. Risk accepted: `origin/main` may be red for a short
  time. The push itself happens in task 7.7.1 only after the plan is approved.
- **D3 (2026-11-07, user):** pin = terrio v0.7.0 (`f24cd158b18bc53e84b21b8c024db0e44fc44f1c`).
  This supersedes GOALS G2's "v0.6.0 (`704f4d6`)" and makes G2's refresh part of this orchestration.
  Why: "bump to latest terrio". Observed public tags: `v0.6.1`, `v0.7.0`. v0.7.0 changes 165 files
  and 56 commits since `48efb49`, including the new `preview` command and new viewshed flags
  (`--om`, `--os`, and a default-valued third option; `--om` values NORMAL/DEM/GROUND make the
  others required). Expect a large wrapper diff.
- **D4 (2026-11-07, user):** README pin references move to v0.7.0 (`README.md` line 37 install
  example, line 215 pin note; `README.Rmd` too if it exists).
- **D5 (2026-11-07, user):** G3 is in this goal, not deferred. Why: user chose one goal over two.
  Consequence: G3 runs after the spec refresh, because both edit `build/access_overrides.json`.
- **D6 (default, not asked; change if you disagree):** the old binary stays at
  `.development/bin/terrio-0.6.0` as the reference for drift. The new binary becomes
  `.development/bin/terrio`.
- **D7 (default, not asked):** CI runs on `ubuntu-latest` with the release R. No OS matrix.
- **D8 (default, not asked):** CI is written after the spec refresh and suite fixes (wave 6), so the
  first push does not land a known-red workflow.

## Recon log (facts from the repo, 2026-11-07)

- Remote: `origin` = `https://github.com/brownag/terriocli.git`. `origin/main` = `3808ee5`. Local
  `main` = `db54937`, 28 commits ahead, 0 behind. `git ls-remote` succeeds, so the repo exists.
  GOALS.md's "no remote is configured" is stale; fix it in closeout.
- No `.github/` directory exists.
- Pinned binary: `.development/bin/terrio` reports `terrio 0.6.0` (`v0.6.0-21-g48efb49b`). It is
  gitignored, so CI cannot use it. CI must build terrio.
- Terrio source: `.development/terrio-src` is at `48844b1` (old), not `48efb49`. Do not reuse it for
  v0.7.0. Build from a fresh extract (task 7.1.1).
- Terrio toolchain: `cargo 1.99.1` locally, 32 cores. R 4.6.2.
- `R/install.R:115` `.install_cargo(version, ref, dest)` runs `cargo install --git ... --rev <ref>`;
  `terrio_install(method = "cargo", ref = )` is the entry point for CI.
- Baseline (STATE_6, closeout): `make test` with the pinned binary = 1251 pass, 0 fail, 0 skip.
  `make check` = `Status: OK`.
- Override file: `build/access_overrides.json` (150 leaves at 48efb49). `build/native_type_fallbacks.json`
  holds the `unknown`-type registry. `build/build_specs.R` requires `TERRIO_BIN`, honors
  `TERRIO_COMMIT` (else spec commit = `unknown`), `TERRIO_SPEC_KEYS`, and `SPEC_OUT`.
- Spec build internals: `R/spec_build.R` (`.build_spec` line 168, `.native_spec_from_bin` 117),
  `R/spec_native.R` (`.native_arg` 101, `.native_spec` 271), `R/spec_overrides.R` (`.apply_overrides`
  32, `.patch_arg` 197, `.check_override_keys` 172).
- Test anchors: `tests/testthat/helper-terrio.R` (`skip_if_no_terrio`), `test-spec_build.R`,
  `test-spec-contract.R`, `test-generate_wrappers.R`, `test-mcp_schema.R`, `test-spec_overrides.R`.
- Makefile: `make spec`, `make regen`, `make docs` (orchestrator only), `make test`, `make check`.
  `make regen` needs no binary.
- `.Rbuildignore` excludes `planning`, `build`, `docs`, `.development`, `Makefile`, `AGENTS.md`.
- Hazard: worker worktrees cannot see gitignored paths (`.development/`). Pass absolute paths.
- Hazard: `terrio` source tree is 1.3 GB; a fresh cargo build needs time. Cache `target/` in
  the extract directory, not in the repo.

## Wave table

| Wave | Task | Title | Repo | Depends on | Files (must edit / can create) |
| --- | --- | --- | --- | --- | --- |
| 1 | 7.1.1 | Build v0.7.0 binary and gap report | terriocli (+ scratch) | -- | can create `.development/bin/terrio-0.7.0`, `.development/usage-v0.7.0.json`, `.development/v070-gap.md` |
| 2 | 7.2.1 | Classify new and changed leaves | terriocli | 7.1.1 | must `build/access_overrides.json` |
| 2 | 7.2.2 | Register new `unknown` types (if any) | terriocli | 7.1.1 | must `build/native_type_fallbacks.json` |
| 3 | 7.3.1 | Rebuild spec and regenerate wrappers at v0.7.0 | terriocli | 7.2.1, 7.2.2 | must `inst/specs/terrio_usage.json`, `R/terrio_*.R`; can create `.development/bin/terrio`, `.development/terrio-0.6.0` |
| 4 | 7.4.1 | G3: positional descriptions and numeric check | terriocli | 7.3.1 | must `build/access_overrides.json`; may `R/spec_overrides.R`; regenerates `inst/specs/terrio_usage.json`, `R/terrio_*.R` |
| 5 | 7.5.1 | Fix suites broken by v0.7.0 | terriocli | 7.4.1 | must `tests/testthat/*.R`; may `R/*.R` (non-generated) |
| 6 | 7.6.1 | CI workflow (check + binary tests) | terriocli | 7.5.1 | can create `.github/workflows/R-CMD-check.yml` |
| 6 | 7.6.2 | README pin to v0.7.0 | terriocli | 7.5.1 | must `README.md`; may `README.Rmd` |
| 7 | 7.7.1 | Closeout: docs, full checks, push, first CI run | terriocli | 7.6.1, 7.6.2 | orchestrator only: `man/`, `NAMESPACE`, `planning/` |

Disjointness check:
- Wave 2: `build/access_overrides.json` vs `build/native_type_fallbacks.json`. Disjoint.
- Wave 6: `.github/workflows/` vs `README.md`/`README.Rmd`. Disjoint.
- Waves 3, 4, 5 are single-task waves. They share the spec and wrapper files, so they run serially.

## Task specs

### 7.1.1 -- Build v0.7.0 binary and gap report

- **Repo:** terriocli (reads terrio, writes nothing in terrio).
- **Files in scope:** can create `.development/bin/terrio-0.7.0`, `.development/usage-v0.7.0.json`,
  `.development/v070-gap.md`, and scratch under `/home/andrew/AI/terrio-targets/v0.7.0/`.
  Must not edit anything tracked.
- **Depends on:** none.
- **Spec:**
  1. Confirm the commit: `git -C /home/andrew/AI/terrio rev-parse 'v0.7.0^{}'` equals
     `f24cd158b18bc53e84b21b8c024db0e44fc44f1c`. If not, STOP and report.
  2. Extract with `git -C /home/andrew/AI/terrio archive f24cd158b18bc53e84b21b8c024db0e44fc44f1c | tar -x -C /home/andrew/AI/terrio-targets/v0.7.0`.
     Do not create a worktree; do not write to terrio's `.git`.
  3. Build: `cd /home/andrew/AI/terrio-targets/v0.7.0 && cargo build -p terrio-cli --release`.
     Copy `target/release/terrio` to `/home/andrew/AI/terriocli/.development/bin/terrio-0.7.0`.
  4. Run `.development/bin/terrio-0.7.0 --version` (expect `terrio 0.7.0`) and
     `.development/bin/terrio-0.7.0 --json-usage > .development/usage-v0.7.0.json`.
  5. Compute the gap against `build/access_overrides.json`: leaves in the new catalog with no
     override entry (added), override keys with no catalog leaf (removed), and leaves whose
     `argument`/`option` sets changed against the 48efb49 catalog (use
     `.development/usage-f39700f.json` or the `inst/specs/terrio_usage.json` copy as the old side,
     whichever parses). Also list every argument with type `unknown` in the new catalog.
  6. Write `.development/v070-gap.md` with four sections: added leaves, removed leaves, changed
     leaves, unknown types. Include counts at the top.
- **Anchors:** `R/spec_native.R:30` (`.native_unknown_ids`), `R/spec_native.R:52` (`.native_tree`),
  `R/spec_overrides.R:172` (`.check_override_keys`).
- **Acceptance:**
  - `.development/bin/terrio-0.7.0 --version` prints `terrio 0.7.0`.
  - `jsonlite::fromJSON(".development/usage-v0.7.0.json")` parses; `.development/v070-gap.md`
    exists with the four sections and the counts.
- **Test command:** none (no code change). Verification is the acceptance commands above.
- **Commit:** none (nothing tracked changed).

### 7.2.1 -- Classify new and changed leaves

- **Files in scope:** must edit `build/access_overrides.json`. Read `.development/v070-gap.md`.
  Must not edit anything else.
- **Depends on:** 7.1.1.
- **Spec:**
  1. For every leaf in "added leaves", add an override entry with the same shape as the existing
     ones (look at a neighbor entry, e.g. `pixel-info` or `vsi list`, for `family`, `semantics`,
     `positionals`/`options`, `access_mode`, `geo_type`). Classify by reading the leaf's help and
     its `execute` path in `/home/andrew/AI/terrio-targets/v0.7.0/crates/terrio-cli/src/cmd/`.
  2. For every leaf in "changed leaves", update only the fields the change affects. Do not
     reclassify unchanged fields.
  3. For every key in "removed leaves", delete the override entry only after confirming the
     command is gone from the new catalog.
  4. Use the existing `access_mode` vocabulary (`read_only`, `create`, `update_in_place`, `delete`,
     etc.). Do not invent new modes. If a leaf needs a mode not in the vocabulary, STOP and report.
  5. `preview` and `view` (new in v0.7.0) are read-only unless they take an output path. Check the
     `OutputPath` handling in `cmd/preview.rs`.
- **Anchors:** `build/access_overrides.json` (150 entries, top-level keys are command names);
  `R/spec_overrides.R:32` (`.apply_overrides`); `R/spec_overrides.R:172` (`.check_override_keys`).
- **Acceptance:**
  - `TERRIO_BIN=/home/andrew/AI/terriocli/.development/bin/terrio-0.7.0 SPEC_OUT=/home/andrew/AI/terriocli/.development/spec-check.json TERRIO_COMMIT=f24cd158b18bc53e84b21b8c024db0e44fc44f1c Rscript build/build_specs.R`
    completes with no unclassified-command error. (Writes only to `.development/`.)
  - `Rscript -e 'devtools::test(filter = "spec_overrides")'` passes.
- **Test command:** `Rscript -e 'devtools::test(filter = "spec_overrides")'`.
- **Commit:** `docs` or `feat` per conventional-commits, e.g. `feat(spec): classify terrio v0.7.0 leaves`.

### 7.2.2 -- Register new `unknown` types (if any)

- **Files in scope:** must edit `build/native_type_fallbacks.json` only.
- **Depends on:** 7.1.1.
- **Spec:**
  1. Read the "unknown types" section of `.development/v070-gap.md`.
  2. If empty, make no change and report `no change needed` in the task report.
  3. If not empty, add one entry per `command.arg` in the same shape as existing entries (`type` plus
     a `reason` citing the clap id and the value parser, as the file already does).
- **Anchors:** `build/native_type_fallbacks.json` (top of file for shape); `R/spec_build.R:66`
  (`.native_fallbacks`).
- **Acceptance:** `Rscript -e 'devtools::test(filter = "spec_build")'` passes, and
  `jsonlite::fromJSON("build/native_type_fallbacks.json")` parses.
- **Test command:** `Rscript -e 'devtools::test(filter = "spec_build")'`.
- **Commit:** `feat(spec): register unknown argument types for terrio v0.7.0` (or skip if no change).

### 7.3.1 -- Rebuild spec and regenerate wrappers at v0.7.0

- **Files in scope:** must edit `inst/specs/terrio_usage.json`, `R/terrio_*.R` (regenerated).
  Can create `.development/bin/terrio` (copy of the 0.7.0 binary) and `.development/terrio-0.6.0`
  (copy of the old binary, kept for drift). No other edits.
- **Depends on:** 7.2.1, 7.2.2.
- **Spec:**
  1. Keep the old binary: `cp .development/bin/terrio .development/bin/terrio-0.6.0`.
  2. Install the new binary: `cp .development/bin/terrio-0.7.0 .development/bin/terrio`.
  3. Build the spec:
     `TERRIO_BIN=/home/andrew/AI/terriocli/.development/bin/terrio TERRIO_COMMIT=f24cd158b18bc53e84b21b8c024db0e44fc44f1c make spec`.
  4. Regenerate: `make regen`. Run it a second time and confirm the output is byte-identical
     (md5 before and after), as in STATE_6 task 6.2.1.
  5. Record in the task report: `git diff --stat -- inst/specs R/terrio_*.R`, the count of new
     wrapper files (new commands), removed files, and the count of `#' @param` lines changed.
- **Anchors:** `build/build_specs.R` (env contract at the top); `build/generate_wrappers.R`;
  `R/generate.R` (wrapper template).
- **Acceptance:**
  - `make spec` and `make regen` complete with no error.
  - Second `make regen` is idempotent (md5 identical).
  - `Rscript -e 'devtools::test(filter = "generate_wrappers|spec-contract")'` passes.
- **Test command:** `Rscript -e 'devtools::test(filter = "generate_wrappers|spec-contract")'`.
- **Commit:** `feat(spec): rebuild spec and wrappers from terrio v0.7.0`. One commit for the
  generated output and the pin's commit field; do not mix the 7.2 overrides into it.
- **Escalation:** the wrapper diff will be large. If the reviewer cannot read it in one pass, the
  orchestrator should accept the commit on the count and idempotency checks plus the test run, not
  on line-by-line review.

### 7.4.1 -- G3: positional descriptions and numeric check

- **Files in scope:** must edit `build/access_overrides.json`. May edit `R/spec_overrides.R` only if
  the `description` key is not honored by `.patch_arg` (line 197). Regenerates
  `inst/specs/terrio_usage.json` and `R/terrio_*.R` via `make spec` and `make regen`.
- **Depends on:** 7.3.1.
- **Spec:** the re-split positionals (`warp`, `mosaic`, `dem`, `concat`, `pansharpen`,
  `raster-index`, `vector-index`, `gti-create` `input`) currently show descriptions parsed from the
  combined help text, e.g. warp/mosaic `input` reads "The input rasters, then the output path".
  1. Confirm the description is set by the native catalog, not the help parser (check the
     `description`/`help` field for `warp input` in `.development/usage-v0.7.0.json`).
  2. Add a per-positional `description` override for each of the eight entries in
     `build/access_overrides.json`, describing only the input (e.g. "The input rasters.").
     The output path gets its own positional entry if the catalog has one.
  3. If `.patch_arg` drops `description`, extend it to copy the key, with a test in
     `tests/testthat/test-spec_overrides.R`.
  4. Numeric check: `--tr` on `warp` must be `number` in the spec. If it is not, add a
     `build/native_type_fallbacks.json` entry only if the catalog has `unknown`; otherwise report the
     cause.
  5. Rebuild with `make spec` and `make regen` (same env as 7.3.1). Confirm the second regen is
     idempotent.
- **Anchors:** `R/spec_overrides.R:197` (`.patch_arg`), `R/spec_overrides.R:32` (`.apply_overrides`).
- **Acceptance:**
  - `Rscript -e 'devtools::test(filter = "spec_overrides|spec-contract")'` passes.
  - `grep -c "The input rasters, then the output path" R/terrio_warp.R` returns 0.
  - In `inst/specs/terrio_usage.json`, the `warp` option `tr` has `type` `number`.
- **Test command:** `Rscript -e 'devtools::test(filter = "spec_overrides|spec-contract")'`.
- **Commit:** `fix(spec): describe re-split positionals and keep numeric types`.

### 7.5.1 -- Fix suites broken by v0.7.0

- **Files in scope:** must edit `tests/testthat/*.R`. May edit `R/*.R` excluding generated
  `R/terrio_*.R`. Scratch under `.development/`.
- **Depends on:** 7.4.1.
- **Spec:**
  1. Run the full suite serially with the new binary:
     `TERRIO_BIN=/home/andrew/AI/terriocli/.development/bin/terrio make test`.
     Record the pass/fail/skip counts. Baseline at 48efb49 was 1251 pass.
  2. For each failure, classify it: (a) expected change in v0.7.0 behavior (update the
     expectation, e.g. new required flags on `viewshed --om`, new `preview` tool in the MCP list,
     new SQL functions); (b) a real regression in terriocli code (fix it in `R/` if in scope); (c)
     needs out-of-scope work (STOP and report, do not widen scope).
  3. If more than six test files fail, STOP after the triage list and split the fix into two tasks
     (7.5.1a/7.5.1b) with separate file lists. Do not edit beyond the triage list.
  4. Escalation: a failure that needs a second attempt goes to a mid-tier model, per the ladder.
- **Anchors:** `tests/testthat/helper-terrio.R` (`skip_if_no_terrio`); `tests/testthat/test-mcp_schema.R`
  (MCP tool list); `tests/testthat/test-spec-contract.R` (rule 1 and rule 2).
- **Acceptance:** full `make test` with the v0.7.0 binary is 0 fail, 0 skip (any skip must already
  exist in the baseline). Record the new pass count.
- **Test command:** `TERRIO_BIN=/home/andrew/AI/terriocli/.development/bin/terrio make test`.
- **Commit:** one per fix class, e.g. `test(spec): update expectations for terrio v0.7.0 viewshed flags`.

### 7.6.1 -- CI workflow (check + binary-backed tests)

- **Files in scope:** can create `.github/workflows/R-CMD-check.yml`. Nothing else.
- **Depends on:** 7.5.1.
- **Spec:** write one workflow file with two jobs, triggered on `push` to `main` and `pull_request`.
  1. Job `check` on `ubuntu-latest`: set up R (release), system deps, install package deps with
     `r-lib/actions/setup-r-dependencies` (or equivalent), run `make check`. This job must not set
     `TERRIO_BIN`.
  2. Job `test` on `ubuntu-latest`: set up R, set up Rust (stable, cargo), cache the cargo
     registry and a dedicated target directory keyed on `f24cd158b18bc53e84b21b8c024db0e44fc44f1c`.
     Build terrio with `Rscript -e 'terriocli::terrio_install(method = "cargo", ref = "f24cd158b18bc53e84b21b8c024db0e44fc44f1c", dest = "...")'`
     (check the `dest` argument's name in `R/install.R` before writing). Export `TERRIO_BIN` to that
     path and run `make test`.
  3. Pin the terrio commit in one place (an env var at the top of the workflow). Do not repeat the SHA.
  4. Read `~/.claude/skills/github-actions-ci/SKILL.md` before writing; follow its conventions.
- **Anchors:** `R/install.R:115` (`.install_cargo`), `R/install.R:188` (`terrio_install`);
  `Makefile` `check` and `test` targets.
- **Acceptance:** `python3 -c "import yaml,sys; yaml.safe_load(open('.github/workflows/R-CMD-check.yml'))"`
  exits 0. Confirm the two job names and that `TERRIO_BIN` appears only in the `test` job.
- **Test command:** the YAML parse above. The workflow cannot run locally; the first real run is
  task 7.7.1.
- **Commit:** `ci: add R CMD check and binary-backed test workflow`.

### 7.6.2 -- README pin to v0.7.0

- **Files in scope:** must edit `README.md` (lines 37, 215). May edit `README.Rmd` if it exists and
  holds the same text. Nothing else.
- **Depends on:** 7.5.1.
- **Spec:** replace `48844b1` with `v0.7.0` in the install example (`ref = ` shows the SHA) and
  update the pin note at line 215 to "terrio 0.7.0 at `f24cd158` (tag `v0.7.0`)". Keep the README
  wording otherwise unchanged. If `README.Rmd` exists, make the same edit and do not knit.
- **Anchors:** `README.md:37`, `README.md:215`.
- **Acceptance:** `grep -n "48844b1" README.md` returns no matches; `grep -n "f24cd158" README.md`
  returns the two lines.
- **Test command:** the two grep commands above.
- **Commit:** `docs(readme): pin terrio v0.7.0`.

### 7.7.1 -- Closeout: docs, full checks, push, first CI run

- **Repo:** terriocli. **Orchestrator only** (workers do not run these).
- **Files in scope:** `man/`, `NAMESPACE`, `planning/GOALS.md`, `planning/STATE_7.md`.
- **Depends on:** 7.6.1, 7.6.2.
- **Spec:**
  1. `make docs` (roxygen2 for the new `@param` text and any new man pages). Commit `man/` and
     `NAMESPACE` if changed.
  2. `TERRIO_BIN=/home/andrew/AI/terriocli/.development/bin/terrio make test` and `make check`.
     Both must be green. Record counts.
  3. Update `planning/GOALS.md`: G4 done; G2 done (pinned at v0.7.0); G3 done; the stale
     "no remote" note removed. Update `planning/STATE_7.md`.
  4. Commit `planning/GOALS.md` and `planning/STATE_7.md` (`docs(planning): record orchestration 7`).
  5. Push: `git push origin main`. Authorized by D2. The push is the only outward-facing step.
  6. Watch the first run: `gh run watch` (or `gh run list --limit 1` then `gh run view --log-failed`
     if red). If red, fix forward: a new task under a new wave, not an amend. Report the run URL.
- **Acceptance:** `make check` `Status: OK`; `make test` 0 fail; `git rev-list --count origin/main..main`
  is 0 after the push; the first CI run on `origin/main` is green on both jobs.
- **Test command:** `make test` and `make check` as above, then `gh run list --limit 1`.
- **Commit:** `docs(planning): record orchestration 7`.

## Hazards (from recon)

- The 1.3 GB terrio source: build in a fresh extract, not in `.development/terrio-src` (48844b1).
- CI cannot use `.development/bin/terrio` (gitignored). The workflow must build it.
- v0.7.0 changes `viewshed` (new `--om`/`--os` flags, `required_if_eq_any`) and adds `preview`.
  Expect generated-wrapper and test churn; wave 5 exists for this.
- Workers do not run `devtools::document()`. Only the orchestrator runs `make docs` (AGENTS.md).
- Set options and env vars only with `withr::local_options()` / `withr::local_envvar()` in tests.
- No co-author trailers on commits or PRs (global CLAUDE.md).
