# Backlog -- deferred and future work for terriocli

Collected 2026-10-29 after orchestration 1 finished (branch `feat/terriocli-core`, 29 commits, `R CMD check` OK).
Sources: `EXECUTION_PLAN_1.md` §1 out of scope and decision log (D-xx), `STATE_1.md` (reports and follow-ups),
`planning/tasks/*.todo.md` (worker "Discovered" notes), `INITIAL_PROMPT.md`, `UPSTREAM_ISSUE_DRAFT.md`,
and opengeos/terrio#386. Each item names its source. Candidate plan groupings are at the end.

## 1. Upstream terrio (`--json-usage`)

The maintainer replied on opengeos/terrio#386: "These are great suggestions. I am all for making the tools
more agent friendly. Please feel free to submit PRs." The proposal is accepted in principle.

- **PR 1: `terrio [cmd ...] --json-usage`** with a versioned schema (`schema_version`), the JSON Schema file,
  leaf-coverage tests, a Python CLI test, `docs/cli.md` and `ROADMAP.md` entries, and the full
  `docs/contributing.md` check list. Scope and risks are in `UPSTREAM_ISSUE_DRAFT.md` (variadic positionals
  `warp`/`mosaic`; a literal `--json-usage` passed as a value; argv pre-scan shared with `calc` rewriting).
  Open questions to settle with the maintainer: schema name, flag vs `terrio usage --json`, GDAL layout
  strictness. (Source: `UPSTREAM_ISSUE_DRAFT.md`, #386.)
- **PR 2: per-command effects table** replacing the `READ_ONLY` list in `mcp.rs` (read / create / update in place /
  delete, with flag-dependent rules), so `--json-usage` reports effects and `terrio mcp` derives
  `readOnlyHint`/`destructiveHint`/`idempotentHint` from them. `build/access_overrides.json` is a ready-made
  draft of that table for 125 commands. (Source: `UPSTREAM_ISSUE_DRAFT.md` proposal item 3; 3.4.)
- **MCP hints for mixed groups**: `vsi`, `lineref` and `filter` are one MCP tool each, so `vsi list` gets the
  same hints as `vsi delete`. This is a later MCP-contract question, after PR 2. (Source: `UPSTREAM_ISSUE_DRAFT.md`.)
- **Complements** (separate follow-ups, only if welcome): shell completions and man pages, a `docs/cli.md`
  drift check, usage/Fig specs, a public `terrio_cli::command()`, per-argument MCP `inputSchema`s.
  (Source: `UPSTREAM_ISSUE_DRAFT.md`.)
- **Choose the draft to file from**: `UPSTREAM_ISSUE_DRAFT.md` and the plain-language `UPSTREAM_ISSUE_DRAFT_LEXUS.md`
  carry the same content. Keep one as the PR description source.

## 2. Spec: re-pin, native usage, data quality

- **Swap the help parser for native `--json-usage`** once PR 1 lands. The generated wrappers must not change
  (D-02). Revisit the §4 contract for `schema_version` and coarse `type` values (D-15). Keep
  `build/access_overrides.json` until PR 2 provides effects upstream.
- **Re-pin terrio.** The pin is main @ 48844b1 (`terrio 0.5.0`). Main is 5 commits ahead (8784457, 2026-10-29,
  including #372 raster palette conversion and #378 dataset read checks). Open PRs #382 (dataset files and
  sidecars), #384 (GeoPackage repack), #395, #376 and #373 add commands that will need classification;
  #382 and #384 are likely to mutate files in place. Re-pin to v0.6.0 when it ships (D-03).
- **Drift check**: script the help recapture (`capture.sh` from this session) plus a diff against `planning/ref2/`,
  so a re-pin lists new, removed and changed commands and options before overrides are edited. (New.)
- **Description overrides for re-split positionals**: warp/mosaic `input` keeps the parsed text "The input
  rasters, then the output path". The same applies to dem, concat, gti-create, raster-index, vector-index and
  pansharpen. This shows in generated docs and tool schemas. (Source: `STATE_1.md` 4.1, 4.3 review.)
- **Ambiguous classifications to revisit**: `calc`, `xyz`, `enhance` have optional `[OUTPUT]` (stdout or a
  side file otherwise); `enhance --config` is read or written depending on `--equalize` (set to `none`);
  `clean-collar`/`nearblack` in place without OUTPUT. (Source: 1.3.4 Discovered; 3.4 review.)
- **Numeric types**: options without a numeric default parse as `string` (e.g. `warp --tr`), so tool schemas
  say `string` for numbers. Add `type` overrides or take types from native usage. (Source: 3.3 gotchas.)
- **`pipeline_streamable` vs GDAL**: the flag records terrio semantics; `nodata-to-alpha` is streamable in the
  spec but has no GDAL 3.11 step. Decide whether a separate "gdal-exportable" property is useful. (Source: 5.2 Discovered.)
- **Spec size**: `inst/specs/terrio_usage.json` is 1.4 MB (tarball 132 KB). Watch it for CRAN; minify if needed.

## 3. Runtime and guardrails

- **Runtime idempotency enforcement** (e.g. refusing retries of non-idempotent calls). Idempotency is
  metadata only today. (Source: plan §1 out of scope.)
- **Advisory lockfiles** for in-place writes. Only backup-on-write exists. (Source: plan §1 out of scope, D-09.)
- **`overwrite`/`append` naming hazard**: a wrapper's `overwrite` argument is terrio's layer-level flag, while
  the run guard is `.overwrite`. The README explains it; consider a clearer message when an
  `update_when_arg_present` flag triggers the in-place gate. (Source: 1.6.1 Discovered; 6.2 revision.)
- **Backups after a failed run** stay on disk and are only listed in the error message. Decide whether to
  restore or clean them up. (Source: 3.1 plan risks.)
- **`terrio_check_version()`** can only check the binary `terrio_bin()` picks; add a `bin` argument.
  (Source: 1.3.1 Discovered.)
- **Remote paths**: `file://` counts as remote (no existence check), and `destructive_fs` has no remote
  exemption. Both are as specified; review with real remote use. (Source: 2.4 risks.)

## 4. Pipelines and `.gdalg.json`

- **`.gdalg.json` import** back into a terrio pipeline. (Source: plan §1 out of scope, D-05.)
- **Value-transform mappings**: warp `tr` (one value vs GDAL `xres,yres`), `ts`, `resampling` (`near` vs
  `nearest`); translate `outsize`, `projwin` (corner order), `scale`, `srcwin`; dem `compute_edges`
  (inverse of `--no-edges`) and variants; convert `select`. GDAL `color-map` and `scale` steps for dem
  color-relief and translate `scale`. (Source: 5.2 plan Q4, Discovered.)
- **Steps with no GDAL 3.11 equivalent**: calc, sieve, fill-nodata, nodata-to-alpha, dem color-relief. Recheck
  against newer GDAL. (Source: 5.2.)
- **Bare `translate`** (no mapped options) emits no GDAL step and errors. Consider a no-op. (Source: 5.2 review.)
- **VRT intermediates** instead of tempfiles. (Source: plan §1 out of scope; `INITIAL_PROMPT.md` §C.)
- **Native `terrio pipeline` / `.gdalg.json`** upstream (opengeos/terrio#289); pipeline metadata in
  `--json-usage` waits for it. (Source: plan §1 out of scope, D-05.)

## 5. Interop and agent schemas

- **Zero-copy handoff** (Arrow, IPC, `wk` helpers) to terra/sf/wk. Needs upstream streaming output.
  (Source: plan §1 out of scope, D-06.)
- **roxyschema / roctools roclet** integration for schemas. Schemas are registry-driven today.
  (Source: plan §1 out of scope, D-07; `INITIAL_PROMPT.md` §D.)

## 6. Packaging and project

- **Merge the work**: `feat/terriocli-core` is not merged or pushed. The repo has `master` and no `main`,
  although tooling expects `main` (P1 note). Decide the default branch, then open a PR.
- **CI**: GitHub Actions for test and check, with the pinned binary built or downloaded in CI.
  (Source: plan §1 out of scope.)
- **Vignettes** (guardrails, pipelines, agent use). (Source: plan §1 out of scope.)
- **CRAN readiness**: generated wrappers have no `@examples`; examples need `\dontrun{}` or a binary check.
  Spec size (above).
- **ADRs**: run adr-distillation for the access-mode contract, overwrite refusal, the help-parse stopgap,
  fail-closed positionals, and in-place `--append`/`--overwrite`. (Source: `PROMPT_TEMPLATE_1.md` milestone note.)
- **License field**: D-11 was amended (`MIT + file LICENSE`, `Copyright:` field, `inst/COPYRIGHTS`) to pass
  `R CMD check`. Confirm, or revert to gdalcli's form and accept the warning. (Source: `STATE_1.md` W2.)

## 7. Process lessons (for the next orchestration)

- Worker worktrees cannot see gitignored paths (`planning/ref2/`, `.development/`); give absolute paths.
- Parallel tasks met at seams more than once: `.terrio_spec_meta()` field names (2.2/2.3), the helper name
  collision (4.2/4.4), and the dem `mode` wiring (4.2, found in 5.2). Name shared helpers in the plan, and give
  cross-task contracts their own tests.
- Run `R CMD check` before accepting generated documentation: roxygen escaping failed only at Rd level (5.1).

## Candidate groupings for future plans

1. **Upstream PR 1** (Rust, opengeos/terrio): `--json-usage` (§1).
2. **Spec refresh**: drift check, re-pin to current main or v0.6.0, classify new commands, description and type
   overrides (§2).
3. **Native usage swap** after PR 1 lands, then upstream PR 2 effects (§1, §2).
4. **Hardening and release**: guardrail follow-ups, CI, vignettes, examples, ADRs, branch merge (§3, §6).
5. **GDALG v2**: value transforms, import, VRT intermediates (§4).
