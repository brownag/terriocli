# Project Goals (`planning/GOALS.md`)

Last Updated: 2026-11-07
Source State: `STATE_6.md`, `planning/GOALS.md` (2026-11-01), `planning/BACKLOG.md`, full workspace audit (2026-11-07).

Selection heuristic: unblocking leverage, system-wide value, cost of delay, 24h feasibility.
Custom weight agreed with the user: **upstream work ranks higher** than the default heuristic would
put it.

Audit findings (2026-11-07):
- `origin` is configured (`https://github.com/brownag/terriocli.git`). Local `main` is 28 commits ahead of `origin/main`. Nothing is pushed yet.
- No `.github/workflows/` exists, so no CI runs.
- `docs/decisions/` exists with two ADRs (`0001-repeatable-argument-vector-rule.md`, `0002-variadic-positional-slots.md`).
- No vignettes. No wrapper carries `@examples` (0 of 150).
- The pinned terrio is 0.6.0 (`48efb49`). Observed terrio HEAD is `ad70d852` on `feat/cli-usage-stability`.
- Working tree is clean on `main` at `db54937`.

## Circled Goal (Active)

- **[G4]** The repo has a remote, `main` as the default branch, and green CI running `R CMD check`
  plus binary-backed tests against a pinned terrio build.
  - Why now: G5 (`@examples` in every wrapper) and the CRAN-readiness work wait on this. Nothing
    in the repo runs checks off the local machine, and 28 local commits are unpushed.
  - Exit criteria: the CI workflow is on `origin/main`, and its first run is green with
    `R CMD check` reporting `Status: OK`. The binary-backed test job either runs against the
    pinned terrio build or is explicitly skipped, with the reason recorded in this file.
  - First action: run `make check` locally to confirm `Status: OK`, then draft
    `.github/workflows/R-CMD-check.yml` with the `R CMD check` job only.
  - Scope: `.github/workflows/` (new), the pinned terrio revision record, `planning/GOALS.md`.
    Out of scope: any change in `/home/andrew/AI/terrio`.
  - Open decisions (user): (1) build terrio from the pinned revision in CI, or skip binary tests;
    (2) push the 28 unpushed commits (outward-facing, needs explicit approval).

## Sequenced Goals (Dependency DAG)

- **[G5]** Every wrapper carries a guarded `@examples`, so `R CMD check` passes with examples and no
  binary present.
  - Depends on: G4

- **[G3]** Re-split positionals (warp, mosaic, dem, concat, pansharpen, raster-index, vector-index,
  gti-create `input`) are described correctly in roxygen and tool schemas, and numeric options report
  numeric types.
  - Depends on: G2
  - Note: native usage already fixes the numeric-type half (`--tr` is `number`, not `string`).

- **[G2]** The spec and wrappers are rebuilt from the terrio release or revision selected for this
  refresh, with new leaves classified in `build/access_overrides.json`.
  - Depends on: a release or revision decision (user). The pin is already 0.6.0 (`48efb49`), and
    terrio HEAD has moved to `ad70d852`. Refresh the drift evidence (`make capture`, `make drift`)
    before executing.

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
    already uses the tested catalog at `48efb49` (G21).
- **[PR 2]** Upstream per-command effects table (read / create / update / delete, flag-dependent).
  - Status: Blocked / External Watch
  - Reason: needs the terrio maintainer. The handoff prompt is `planning/TERRIO_EFFECTS_AGENT_PROMPT.md`
    for a separately authorized terrio session.

## Done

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
