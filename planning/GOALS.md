# Project Goals (`planning/GOALS.md`)

Last Updated: 2026-10-31
Source State: `STATE_1.md`, `STATE_2.md`, `BACKLOG.md`, `EXECUTION_PLAN_1.md`, plus a fresh read of the
`/home/andrew/AI/terrio` checkout (v0.6.0 tagged 2026-10-31, branch `feat/cli-json-usage1`).

Status (2026-10-31): **G1 is done** -- orchestration 2 shipped `make capture` / `make drift`, committed
the 130-file baseline, and produced `planning/ref2/drift-704f4d6.md` (25 commands added, 4 options
added, 2 changed; 24 leaves need classification). The next ranking decision is between G13 (upstream-
weighted, prototype the native usage build path) and G2 (the v0.6.0 re-pin the worklist unlocks).

Selection heuristic: unblocking leverage, system-wide value, cost of delay, 24h feasibility.
Custom weight agreed with the user: **upstream work ranks higher** than the default heuristic would
put it, so goals that prepare or prove the `--json-usage` swap sit above their natural position.

## Circled Goal (Active)

- **[G1]** Spec drift is reproducible: a committed capture script recaptures help for a given terrio
  commit and `make drift` reports added, removed and changed commands and options against
  `planning/ref2/`, failing on any drift.
  - Why now: every future re-pin (G2) becomes a diff review instead of a manual audit. The pin is
    already 47 commits behind `v0.6.0`, so the audit cost grows daily. The same script is the
    "`docs/cli.md` drift check" listed as a complement to the upstream usage PR, so it pays into the
    weighted upstream track as well.
  - Exit criteria: `make capture REF=<ref> OUT=<dir>` rebuilds a `help-<ref>/` tree byte-identically;
    `make drift REF=<ref>` reports added/removed commands, added/removed options, and changed
    type/default/required/repeatable/nargs/description, failing on drift; `make drift` against
    `48844b1` reports zero drift (self-check); `make drift` against `704f4d6` writes
    `planning/ref2/drift-704f4d6.md`; `devtools::test(filter = "drift")` covers the change classes on
    fixtures with no binary.
  - Known limits: `access_mode` cannot drift in help text (it lives in `build/access_overrides.json`,
    so that is G2); the `v0.6.0` capture itself is not committed, only its worklist.
  - **Status: done (2026-10-31).** `make capture` reproduces the 130-file baseline byte-for-byte,
    `make drift` reports 25 added commands / 4 added options / 2 changed descriptions against
    `v0.6.0`, and `devtools::test(filter = "drift")` covers every change class (72 tests). See
    `STATE_2.md`. Nothing is circled until the next selection.
  - First action: nothing to prove first — the capture contract is already validated. The 0.5.0
    dev binary reproduces `planning/ref2/help-48844b1/warp.txt` byte-identically (checked
    2026-10-31), and `build/build_specs.R` already contains the tree-walking `run_help`/`read_tree`
    logic to lift out. Start by extracting that walk into `build/capture_help.R`.

## Sequenced Goals (Dependency DAG)

- **[G13]** The spec build can read native `--json-usage` end to end, prototyped against a local
  build of `feat/cli-json-usage1`, with the per-command delta against the help-parsed spec recorded.
  - Depends on: G1 (needs the diff to state the delta)
  - Why high: this is the upstream-weighted track. Doing it now means the swap is a config flip,
    not a project, the day the tag ships.

- **[G2]** Spec and wrappers are rebuilt from terrio `v0.6.0` (`704f4d6`), with every command added
  since `48844b1` classified in `build/access_overrides.json`, and suite plus `R CMD check` green.
  - Depends on: G1
  - Note: a second rebuild follows G11. Accept that cost knowingly; the alternative is shipping a
    spec pinned two releases back.

- **[G3]** Every generated wrapper's roxygen and every MCP tool schema describe re-split positionals
  correctly (warp, mosaic, dem, concat, pansharpen, raster-index, vector-index, gti-create `input`)
  and report numeric types for numeric options.
  - Depends on: G2

- **[G11]** The spec build reads native `--json-usage` from a released terrio tag instead of parsing
  help text, with `build/access_overrides.json` still applied for effects.
  - Depends on: G13, G10

- **[G8]** In-place writes take an advisory lock, non-idempotent retries are refused, failed-run
  backups have a defined restore-or-clean policy, and `terrio_check_version(bin = )` exists.
  - Depends on: none. Remaining risk work from `BACKLOG.md` §3.

- **[G5]** Every wrapper carries a guarded `@examples`, so `R CMD check` passes with examples and no
  binary present.
  - Depends on: G2, G4

- **[G12]** Upstream has a per-command effects table; terriocli derives annotations from it and drops
  `build/access_overrides.json`.
  - Depends on: G10

## Independent Backlog

- **[G4]** The repo has a remote, `main` as the default branch, and green CI running `R CMD check`
  plus binary-backed tests against a pinned terrio build. One user decision outstanding (where the
  remote lives). No remote is configured today; `master` is 33 commits behind `feat/terriocli-core`.
- **[G6]** `docs/decisions/` records the access-mode contract, overwrite refusal, fail-closed
  positionals and the help-parse stopgap as ADRs (`docs/decisions/` does not exist yet).
- **[G7]** Vignettes exist for guardrails, pipelines/`.gdalg.json`, and agent use.
- **[G9]** `.gdalg.json` round-trips: value transforms (`tr`, `ts`, `resampling`, `outsize`,
  `projwin`, `scale`, `srcwin`, dem `compute_edges`), import back into a pipeline, VRT intermediates.

## Deferred

- **[G14]** `file://` counts as remote and `destructive_fs` has no remote exemption.
  - Trigger: real remote use exposes a problem.
- **[G15]** `inst/specs/terrio_usage.json` is minified (1.4 MB today, tarball 132 KB).
  - Trigger: CRAN submission, or the spec's tarball share grows past a few hundred KB.

## Blocked / External Watch

- **[G10]** Upstream `--json-usage` PR is merged and released in a terrio tag.
  - Status: Blocked / External Watch
  - Reason: authored in `/home/andrew/AI/terrio` under its own `planning/GOALS.md` (G17); needs a
    rebase on `origin/main` (`ed377dc`, 8 commits ahead) and the user's go-ahead to push. Nothing in
    this repo can compress it. Gates G11 and G12.

- **[G11-note]** Every spec rebuild between now and G10 is throwaway.
  - Status: accepted cost, not a goal

## Pruned

- **[G16]** Zero-copy Arrow/`wk` handoff to terra and sf.
  - Status: Pruned
  - Reason: needs upstream streaming output that does not exist.
- **[G17]** roxyschema/roctools roclet integration for tool schemas.
  - Status: Pruned
  - Reason: schemas are registry-driven and work; the roclet is not mature enough to depend on.
- **[G18]** Key-for-key parity with GDAL's usage JSON.
  - Status: Pruned
  - Reason: already rejected upstream as a goal (terrio GOALS G11); compatibility is not the aim.
