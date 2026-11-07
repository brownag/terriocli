# Project Goals (`planning/GOALS.md`)

Last Updated: 2026-11-07
Source State: `STATE_7.md`, `planning/GOALS.md` (2026-11-07 pass 1), `planning/BACKLOG.md`. Re-ranked by a bounded pass over those files, not a full workspace audit.

Selection heuristic: unblocking leverage, system-wide value, cost of delay, 24h feasibility.
Custom weight agreed with the user: **upstream work ranks higher** than the default heuristic would
put it.

Audit findings (2026-11-07):
- `origin` is configured (`https://github.com/brownag/terriocli.git`). Orchestration 7 pushes `main` to it (D2).
- `.github/workflows/R-CMD-check.yml` exists: an `R CMD check` job and a binary-backed test job that builds terrio v0.7.0 with cargo.
- `docs/decisions/` exists with two ADRs (`0001-repeatable-argument-vector-rule.md`, `0002-variadic-positional-slots.md`).
- No vignettes. No wrapper carries `@examples`.
- The pinned terrio is v0.7.0 (`f24cd158`), tag `v0.7.0`.

## Circled Goal (Active)

- **[G8]** In-place writes are guarded at runtime: they take an advisory lock, non-idempotent retries are
  refused, failed-run backups have a defined restore-or-clean policy, and `terrio_check_version()` takes
  `bin =`.
  - Why now: largest open runtime safety gap, with no dependencies. G6 (the overwrite-refusal ADR) and
    G7 (the guardrails vignette) both describe behavior that G8 will change, so they wait for it.
  - Exit criteria: unit tests (no binary needed, per AGENTS.md) cover each of the four behaviors. The
    lock is released on error. `R CMD check` `Status: OK`. Targeted: `Rscript -e 'devtools::test(filter = "run|guardrails|binary")'`.
  - Files in scope: `R/guardrails.R` (idempotency, overwrite gate), `R/run.R` (backup write and failed-run
    handling, `.backup` option), `R/binary.R` (`terrio_check_version`, line 115, currently takes only
    `minimum`), new tests under `tests/testthat/`. Not in scope: generated `R/terrio_*.R`, the spec.
  - Critical path: (1) read `R/guardrails.R` and `R/run.R` for the existing gate and backup code and
    write the policy decisions as a short list; (2) add `bin =` to `terrio_check_version` with a test that
    mocks the binary; (3) add the advisory lock with a test that a second writer is refused; (4) refuse
    retries of non-idempotent calls; (5) define and implement the backup policy after a failed run.
  - Open decisions for the user (answer before (3) and (5), or accept the defaults): lock file location
    and stale-lock rule; whether failed-run backups are restored automatically or only listed.
  - First action: read `R/guardrails.R` and `R/run.R` and list the existing in-place gate and backup code.

## Sequenced Goals (Dependency DAG)

- **[G5]** Every wrapper carries a guarded `@examples`, so `R CMD check` passes with examples and no
  binary present.
  - Depends on: G4 (done). Ready now. Next after G8, or in parallel if the user prefers a quick win.
  - Why second: small and mechanical. Its value is CRAN readiness, which has no goal yet.

- **[G6]** `docs/decisions/` records the remaining contract ADRs: access-mode contract, overwrite
  refusal, and the help-parse stopgap. ADR 0001 and 0002 exist.
  - Depends on: G8 (the overwrite-refusal and in-place decisions should record G8's final behavior).

- **[G7]** Vignettes exist for guardrails, pipelines/`.gdalg.json`, and agent use. None exist yet.
  - Depends on: G8 (the guardrails vignette documents G8's behavior).

## Independent Backlog

- **[G9]** `.gdalg.json` round-trips: value transforms (`tr`, `ts`, `resampling`, `outsize`,
  `projwin`, `scale`, `srcwin`, dem `compute_edges`), import back into a pipeline, VRT intermediates.
  - Partly external: native `terrio pipeline` is upstream opengeos/terrio#289. The value-transform
    mapping is internal work and can start without it.

## Deferred

- **[G14]** `file://` counts as remote and `destructive_fs` has no remote exemption.
  - Trigger: real remote use exposes a problem.
- **[G15]** `inst/specs/terrio_usage.json` is minified (1.5 MB today, tarball 132 KB).
  - Trigger: CRAN submission, or the spec's tarball share grows past a few hundred KB.

## Blocked / External Watch

- **[PR 2]** Upstream per-command effects table (read / create / update / delete, flag-dependent).
  - Status: Blocked / External Watch. Upstream work, which the user weights highest.
  - Reason: needs the terrio maintainer. The handoff prompt is `planning/TERRIO_EFFECTS_AGENT_PROMPT.md`
    for a separately authorized terrio session. Unblocks: a smaller `build/access_overrides.json`.
  - Trigger: the user authorizes a terrio session.

## Done

- **[G10]** A terrio tagged release ships `--json-usage`.
  - Status: done in practice. terrio v0.7.0 ships it, and G21 uses it. Watch the next tag only.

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
