# Project Goals (`planning/GOALS.md`)

Last Updated: 2026-11-07
Source State: `STATE_7.md`, `STATE_6.md`, `planning/GOALS.md` (2026-11-01), `planning/BACKLOG.md`, full workspace audit (2026-11-07).

Selection heuristic: unblocking leverage, system-wide value, cost of delay, 24h feasibility.
Custom weight agreed with the user: **upstream work ranks higher** than the default heuristic would
put it.

Audit findings (2026-11-07):
- `origin` is configured (`https://github.com/brownag/terriocli.git`). Orchestration 7 pushes `main` to it (D2).
- `.github/workflows/R-CMD-check.yml` exists: an `R CMD check` job and a binary-backed test job that builds terrio v0.7.0 with cargo.
- `docs/decisions/` exists with two ADRs (`0001-repeatable-argument-vector-rule.md`, `0002-variadic-positional-slots.md`).
- No vignettes. No wrapper carries `@examples` (0 of 150).
- The pinned terrio is v0.7.0 (`f24cd158`), tag `v0.7.0`.

## Circled Goal (Active)

None. G4 is done (see Done). The next circled goal is chosen at the next planning pass.

## Sequenced Goals (Dependency DAG)

- **[G5]** Every wrapper carries a guarded `@examples`, so `R CMD check` passes with examples and no
  binary present.
  - Depends on: G4

- **[G5]** Every wrapper carries a guarded `@examples`, so `R CMD check` passes with examples and no
  binary present.
  - Depends on: G4 (done)

## Independent Backlog

- **[G8]** In-place writes take an advisory lock, non-idempotent retries are refused, failed-run
  backups have a defined restore-or-clean policy, and `terrio_check_version(bin = )` exists.
  - No dependencies. Largest open runtime safety gap.

- **[G6]** `docs/decisions/` records the remaining contract ADRs: access-mode contract, overwrite
  refusal, and the help-parse stopgap. ADR 0001 and 0002 exist.

- **[G7]** Vignettes exist for guardrails, pipelines/`.gdalg.json`, and agent use. None exist yet.

- **[G9]** `.gdalg.json` round-trips: value transforms (`tr`, `ts`, `resampling`, `outsize`,
  `projwin`, `scale`, `srcwin`, dem `compute_edges`), import back into a pipeline, VRT intermediates.

## Deferred

- **[G14]** `file://` counts as remote and `destructive_fs` has no remote exemption.
  - Trigger: real remote use exposes a problem.
- **[G15]** `inst/specs/terrio_usage.json` is minified (1.5 MB today, tarball 132 KB).
  - Trigger: CRAN submission, or the spec's tarball share grows past a few hundred KB.

## Blocked / External Watch

- **[G10]** A terrio tagged release ships `--json-usage`.
  - Status: Blocked / External Watch
  - Reason: nothing in this repo can compress it. Tracks a tagged release only. Local integration
    already uses the tested catalog at v0.7.0 (G21).
- **[PR 2]** Upstream per-command effects table (read / create / update / delete, flag-dependent).
  - Status: Blocked / External Watch
  - Reason: needs the terrio maintainer. The handoff prompt is `planning/TERRIO_EFFECTS_AGENT_PROMPT.md`
    for a separately authorized terrio session.

## Done

- **[G4]** Remote, `main` as default, and CI running `R CMD check` plus binary-backed tests.
  - Status: done (2026-11-07, orchestration 7), first CI run on `origin/main` green: https://github.com/brownag/terriocli/actions/runs/42404578603. Decisions: D1 (build terrio with cargo, cached),
    D2 (push `main` directly), D8 (CI written after the spec refresh).
  - Note: the `.github` directory is excluded from the package build (`.Rbuildignore`), so `R CMD check` is `Status: OK`.
- **[G2]** Spec and wrappers rebuilt from terrio v0.7.0 (`f24cd158`), new leaves classified (`preview`).
  - Status: done (2026-11-07, orchestration 7). Evidence: `.development/v070-gap.md`.
  - The pin moved from 0.6.0 to v0.7.0 by user decision D3, which superseded the plan to use `ad70d852`.
- **[G3]** Re-split positionals are described in roxygen and tool schemas, and numeric types are kept.
  - Status: done (2026-11-07, orchestration 7). Numeric types were already correct: the spec uses `real` for native `number`.
- **[G21]** `make spec` builds from native `--json-usage` by default. Crosswalk and effects handoff delivered.
  - Status: done (2026-11-01, orchestration 4). Evidence: `planning/ref3/json-usage-effects-crosswalk.md`.
- **[G19]** Native `--json-usage` parity with the help-parse spec, with an allowlisted delta (D-34).
  - Status: done (2026-10-31, orchestration 3). Evidence: `planning/ref2/native-usage-gap.md`.
- **[G20]** Initial upstream usage PR filed.
  - Status: done by terrio PR #461, merged 2026-11-01.
- **[G1]** Spec drift is reproducible (`make capture`, `make drift`).
  - Status: done (2026-10-31, orchestration 2). Evidence: `planning/ref2/drift-704f4d6.md`.

## Pruned

- **[G11]** Read the spec from a released terrio tag by default.
  - Status: Superseded by G21 (user decision, 2026-11-01). The default now uses the tested native catalog.
- **[G12]** Derive MCP annotations from an upstream effects table.
  - Status: Pruned (2026-10-31, after G19).
  - Reason: access modes and semantics are consumer policy, not CLI facts (D-31). An upstream table would duplicate `build/access_overrides.json`.
- **[G16]** Zero-copy Arrow/`wk` handoff to terra and sf.
  - Status: Pruned
  - Reason: needs upstream streaming output that does not exist.
- **[G17]** roxyschema/roctools roclet integration for tool schemas.
  - Status: Pruned
  - Reason: schemas are registry-driven and work; the roclet is not mature enough to depend on.
- **[G18]** Key-for-key parity with GDAL's usage JSON.
  - Status: Pruned
  - Reason: already rejected upstream (terrio GOALS G11); compatibility is not the aim.
