# Project Goals (`planning/GOALS.md`)

Last Updated: 2026-10-31
Source State: `STATE_1.md`, `STATE_2.md`, `STATE_3.md`, `BACKLOG.md`, plus a fresh read of
`/home/andrew/AI/terrio` (`feat/cli-json-usage1` at `f39700f`, rebased on `origin/main` `0baba2f`).

Selection heuristic: unblocking leverage, system-wide value, cost of delay, 24h feasibility.
Custom weight agreed with the user: **upstream work ranks higher** than the default heuristic would
put it.

Status (after orchestration 3): **G19 is done.** The native build path works and parity is quantified.
Headline: D-02's "swapping the parser must not change generated wrappers" is **false** -- 122 of 125
wrappers change, overwhelmingly because native declares types the help parser could only guess and
because command descriptions differ by a trailing period (clap `about` vs `long_about`). The payload's
real gaps are short-flag aliases, `repeatable`, string-coded enum `choices`, and value ranges.
`planning/ref2/native-usage-gap.md` has the full accounting. Found and fixed on the way: terrio
0.6.0's long `--help` layout was unparseable, so nothing could be re-pinned at all.

Next ranking decision: **G2** (v0.6.0 re-pin, now unblocked), **G20** (file the upstream PR with its
scope corrected by the gap report), or **G4** (remote and CI).

## Circled Goal (Active)

- **[G19]** terriocli's spec is buildable from native `terrio --json-usage` for every mechanically
  derivable field, with `family`, `semantics`, `access_mode` and `geo_type` supplied by
  `build/access_overrides.json`, proven by regenerating every wrapper identically from both sources for
  the same binary; the fields the payload cannot supply are a documented list for the upstream PR.
  - Why now: the branch's payload is a clap dump, not the format the upstream draft promises. It has
    no `aliases`/short flags, no `repeatable`, no `access_mode`, no `geo_type`, no `family` and no
    `semantics` (verified against `crates/terrio-cli/src/usage.rs::argument_json`, 2026-10-31). The
    draft's D-02 promise -- "swapping the parser for native output must not change generated
    wrappers" -- is therefore false today, and false in a second, benign way: the help parser infers
    types from `[default: ...]`, so native `number`/`integer` declarations change roughly 670 option
    types. Proving which changes are intended and which are gaps decides whether the upstream PR is a
    mechanical-field task or a weeks-long per-command metadata task, and it makes G11 a config flip.
  - Exit criteria: `TERRIO_USAGE_SOURCE=native` builds the spec from one `--json-usage` call; for the
    same `TERRIO_BIN`, the native and help-parse specs agree on every field except an explicit
    allowlist (precise numeric `type`/`geo_type`, missing `aliases`, missing `repeatable` on
    open-count options), and the wrapper diff contains only those allowlisted differences;
    `planning/ref2/native-usage-gap.md` records each unavailable field and the decision taken;
    unit tests over a fixture payload, no binary; full suite and `R CMD check` green.
  - First action: dump `--json-usage` from the branch binary and map `warp` end to end into its
    current spec entry. Half-proven already: every mechanical field reproduces except `aliases` and
    `repeatable`.
  - Out of scope: any change in `/home/andrew/AI/terrio`; switching the default source (stays
    help-parse until a release ships the flag); G2's re-pin.
  - **Status: done (2026-10-31, orchestration 3).** `TERRIO_USAGE_SOURCE=native` builds the spec from
    one call; parity is measured field by field and in regenerated wrappers: `differs` 279,
    `native-missing` 38, of which only 76 are true payload gaps on `crs`/`sieve`; every remaining row
    is explained in `planning/ref2/native-usage-gap.md`. The "identical wrappers" criterion was
    replaced by an allowlisted delta (D-34) because native types are strictly more precise.

## Sequenced Goals (Dependency DAG)

- **[G20]** The upstream usage PR is filed from the rebased branch with a description that matches
  what `--json-usage` actually supplies (mechanical fields now; policy fields explicitly deferred).
  - Depends on: G19 (its gap list is the PR's scope statement)
  - Outward-facing: needs explicit user go-ahead before pushing or opening.

- **[G11]** The spec build reads native `--json-usage` from a released terrio tag by default, with the
  override file still applied for policy fields.
  - Depends on: G19, G10

- **[G2]** Spec and wrappers are rebuilt from terrio `v0.6.0` (`704f4d6`), with the 24 new leaves from
  `planning/ref2/drift-704f4d6.md` classified in `build/access_overrides.json`.
  - Depends on: G19 (otherwise the re-pin is repeated twice)
  - Note: `origin/main` is already 2 commits past the branch base and carries six more commands than
    v0.6.0, so this stays a moving target.

- **[G3]** Re-split positionals (warp, mosaic, dem, concat, pansharpen, raster-index, vector-index,
  gti-create `input`) are described correctly in roxygen and tool schemas, and numeric options report
  numeric types.
  - Depends on: G2
  - Note: native usage already fixes the numeric-type half (`--tr` is `number`, not `string`).

- **[G8]** In-place writes take an advisory lock, non-idempotent retries are refused, failed-run
  backups have a defined restore-or-clean policy, and `terrio_check_version(bin = )` exists.
  - Depends on: none.

- **[G5]** Every wrapper carries a guarded `@examples`, so `R CMD check` passes with examples and no
  binary present.
  - Depends on: G2, G4

- **[G12]** terriocli derives MCP annotations from an upstream effects table instead of its own
  overrides.
  - Depends on: nothing (pruned).

## Independent Backlog

- **[G4]** The repo has a remote, `main` as the default branch, and green CI running `R CMD check`
  plus binary-backed tests against a pinned terrio build. One user decision outstanding (where the
  remote lives). No remote is configured; `master` is 34 commits behind `feat/terriocli-core`.
- **[G6]** `docs/decisions/` records the access-mode contract, overwrite refusal, fail-closed
  positionals and the help-parse stopgap as ADRs (`docs/decisions/` does not exist yet).
- **[G7]** Vignettes exist for guardrails, pipelines/`.gdalg.json`, and agent use.
- **[G9]** `.gdalg.json` round-trips: value transforms (`tr`, `ts`, `resampling`, `outsize`,
  `projwin`, `scale`, `srcwin`, dem `compute_edges`), import back into a pipeline, VRT intermediates.

## Deferred

- **[G14]** `file://` counts as remote and `destructive_fs` has no remote exemption.
  - Trigger: real remote use exposes a problem.
- **[G15]** `inst/specs/terrio_usage.json` is minified (1.5 MB today, tarball 132 KB).
  - Trigger: CRAN submission, or the spec's tarball share grows past a few hundred KB.

## Blocked / External Watch

- **[G10]** A terrio release ships `--json-usage` (needs G20 merged and tagged).
  - Status: Blocked / External Watch
  - Reason: nothing in this repo can compress it. Gates G11 and G12.

## Pruned

- **[G16]** Zero-copy Arrow/`wk` handoff to terra and sf.
  - Status: Pruned
  - Reason: needs upstream streaming output that does not exist.
- **[G17]** roxyschema/roctools roclet integration for tool schemas.
  - Status: Pruned
  - Reason: schemas are registry-driven and work; the roclet is not mature enough to depend on.
- **[G18]** Key-for-key parity with GDAL's usage JSON.
  - Status: Pruned
  - Reason: already rejected upstream (terrio GOALS G11); compatibility is not the aim.
- **[G1]** Spec drift is reproducible.
  - Status: Done (2026-10-31, orchestration 2)
  - Reason: `make capture` / `make drift` shipped; `planning/ref2/drift-704f4d6.md` produced.

- **[G12]** terriocli derives MCP annotations from an upstream effects table.
  - Status: Pruned (2026-10-31, after G19)
  - Reason: the parity run confirms `--json-usage` carries no access modes, no semantics and no
    command family, and those are consumer policy rather than CLI facts. Keeping them in
    `build/access_overrides.json` is the correct design, not a stopgap (D-31). An upstream effects
    table would duplicate the file for no gain.
