# Project Goals (`planning/GOALS.md`)

Last Updated: 2026-11-01
Source State: `STATE_1.md`, `STATE_2.md`, `STATE_3.md`, `BACKLOG.md`, current repository audit, and
terrio issues [#386](https://github.com/opengeos/terrio/issues/386) and [#461](https://github.com/opengeos/terrio/pull/461).

Selection heuristic: unblocking leverage, system-wide value, cost of delay, 24h feasibility.
Custom weight agreed with the user: **upstream work ranks higher** than the default heuristic would
put it.

Status (after orchestration 3 and terrio PR #461): **G19 is done; the first-stage `--json-usage`
catalog and v0.1 schema are merged upstream.** Orchestration 4 wired that catalog into the default
spec build, classified every current leaf, and delivered the effects crosswalk and handoff prompt
(G21 done). The remaining proposal is second-stage command-effects metadata: conditional
mutation/idempotency rules shared with MCP hints. `build/access_overrides.json` contains the
downstream policy model; the crosswalk reconciles it against terrio's current `READ_ONLY` logic and
MCP behavior.
Headline: D-02's "swapping the parser must not change generated wrappers" is **false** -- 122 of 125
wrappers change, overwhelmingly because native declares types the help parser could only guess and
because command descriptions differ by a trailing period (clap `about` vs `long_about`). The payload's
real gaps are short-flag aliases, `repeatable`, string-coded enum `choices`, and value ranges.
`planning/ref2/native-usage-gap.md` has the full accounting. Found and fixed on the way: terrio
0.6.0's long `--help` layout was unparseable, so nothing could be re-pinned at all.

Next focus: **G2** (the terrio v0.6.0 spec refresh) as a separate local goal, plus handing
`planning/TERRIO_EFFECTS_AGENT_PROMPT.md` to a separately authorized terrio session. G21 is done;
its crosswalk (`planning/ref3/json-usage-effects-crosswalk.md`) is the evidence base for the
second-stage effects proposal.

## Circled Goal (Active)

- **[G21]** terriocli uses terrio's native `--json-usage` catalog as its default spec source, and
  dogfooding that integration produces an evidence-backed crosswalk and bounded follow-up design
  for terrio's second-stage command-effects metadata.
  - Why now: terrio PR #461 delivered the initial catalog and schema, while explicitly leaving
    mutation/idempotency metadata and conditional effects as a follow-up. `build/access_overrides.json`
    already represents access modes, conditional updates, output behavior, and semantics across the
    classified commands. Issue #386 was closed by #461, so preparation targets the remaining proposal
    rather than repeating the initial catalog work.
  - Exit criteria: `make spec` defaults to native JSON usage while the policy overrides remain
    authoritative; the default fails closed when an older terrio binary lacks `--json-usage`;
    every leaf in the recorded current terrio catalog is classified; generated spec/wrappers and
    tests validate against that recorded terrio revision;
    a tracked crosswalk compares terriocli overrides with terrio CLI/MCP behavior and identifies
    unmapped, conflicting, and mixed-group cases (including `vsi` and `lineref`); a bounded effects
    model, coverage requirements, behavioral tests, and follow-up proposal outline are prepared;
    a separate-session terrio coding-agent prompt is delivered. No terrio source changes or external
    submission occur in this orchestration.
  - First action: build/use terrio at the recorded current-main revision and run the existing native
    spec path to expose incompatibilities with the merged v0.1 catalog.
  - Scope: terriocli integration, dogfood evidence, crosswalk, and a handoff prompt only. The user's
    decision supersedes G11's former requirement to wait for a released tag before switching the
    default source; the pinned tested revision must be recorded for reproducibility.
  - **Status: done (2026-11-01, orchestration 4).** `make spec` builds from `--json-usage` by default
    (terrio 0.6.0 at `48efb49`) and fails closed with a `TERRIO_USAGE_SOURCE=help` hint if the binary
    cannot answer; `build/access_overrides.json` classifies all 150 leaves and stays the policy
    authority. The spec (154 entries) and 150 wrappers were regenerated from that revision; the 11
    `unknown` catalog types are resolved through the explicit
    `build/native_type_fallbacks.json` registry. Full suite 942 pass; `R CMD check --no-manual`
    Status OK. `planning/ref3/json-usage-effects-crosswalk.md` maps all 150 leaves across the
    catalog, overrides, and terrio MCP hints (including `vsi`/`lineref` mixed groups) and records the
    bounded follow-up; `planning/TERRIO_EFFECTS_AGENT_PROMPT.md` is the separate-session handoff. No
    terrio file changed and no external submission was made. Observed terrio HEAD had moved to
    `93d8917` (catalog 0.1.1) by closeout; effects remain unimplemented there.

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

- **[G2]** Spec and wrappers are rebuilt from terrio `v0.6.0` (`704f4d6`), with the 24 new leaves from
  `planning/ref2/drift-704f4d6.md` classified in `build/access_overrides.json`.
  - Depends on: G19 (otherwise the re-pin is repeated twice)
  - Note: upstream has moved beyond v0.6.0; refresh drift evidence and select the intended release or
    revision before executing this goal.

- **[G3]** Re-split positionals (warp, mosaic, dem, concat, pansharpen, raster-index, vector-index,
  gti-create `input`) are described correctly in roxygen and tool schemas, and numeric options report
  numeric types.
  - Depends on: G2
  - Note: native usage already fixes the numeric-type half (`--tr` is `number`, not `string`).

- **[G11]** The spec build reads native `--json-usage` from a released terrio tag by default, with the
  override file still applied for policy fields.
  - Status: Superseded by G21 (user decision, 2026-11-01): switch the default to the tested native
    catalog before requiring a tagged release; record the exact upstream revision and retain policy
    overrides. G10 is no longer a prerequisite for local integration.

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

- **[G20]** The initial upstream usage PR is filed with scope corrected by the parity report.
  - Status: Done by terrio PR #461, merged 2026-11-01. Mutation/idempotency effects remain a distinct
    follow-up represented by G21.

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

- **[G10]** A terrio release ships `--json-usage`.
  - Status: Blocked / External Watch
  - Reason: nothing in this repo can compress it. Gates G11. Note: G21 switched the default to the
    tested unreleased catalog at `48efb49`, so this now tracks a tagged release rather than blocking
    local integration.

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
