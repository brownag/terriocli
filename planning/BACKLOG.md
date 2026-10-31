# Backlog -- deferred and future work for terriocli

Collected 2026-10-29 after orchestration 1 finished (branch `feat/terriocli-core`, 29 commits, `R CMD check` OK).
Updated 2026-10-31 for the terrio `feat/cli-json-usage` branch and terrio `origin/main` (be162dd).
Sources: `EXECUTION_PLAN_1.md` §1 out of scope and decision log (D-xx), `STATE_1.md` (reports and follow-ups),
`planning/tasks/*.todo.md` (worker "Discovered" notes), `INITIAL_PROMPT.md`, `UPSTREAM_ISSUE_DRAFT.md`,
and opengeos/terrio#386. Each item names its source. Candidate plan groupings are at the end.

## 1. Upstream terrio (`--json-usage`)

The maintainer replied on opengeos/terrio#386: "These are great suggestions. I am all for making the tools
more agent friendly. Please feel free to submit PRs." The user now has write access to opengeos/terrio.

**Status (2026-10-31): PR 1 is written locally and not pushed.** It lives in `/home/andrew/AI/terrio` on branch
`feat/cli-json-usage`. Seven commits sit directly on `origin/main` (be162dd):

- `b11a976` describe the command tree and arguments as JSON
- `d374b37` add a JSON Schema for the command usage format
- `141884c` print a command's description as JSON with `--json-usage`
- `325ee99` document `--json-usage` in `docs/cli.md`
- `96df780` check `--json-usage` output against the command tree and schema
- `3c0294a` check `terrio --json-usage` from the Python package
- `e117a4a` declare path arguments with `InputPath`, `OutputPath` and `InputOutputPath` types

The diff against `origin/main` is 12 files, +927/-1, with no Cargo changes. `ROADMAP.md`, `CHANGELOG.md` and
`docs/acknowledgements.md` are already updated. `usage::requested` runs before `Cli::try_parse_from`, next to
`cmd::calc::rewrite_args`. The two care cases from the draft (variadic `warp`/`mosaic`; a literal `--json-usage`
as a value) have tests. Output is `schema_version` "0.1" with 92 top-level and 144 leaf commands.
(Source: `git` on the terrio branch, 2026-10-31; `.development/usage-baseline.json` in the terrio checkout.)

**Not verified yet:** I have not run `cargo test`, Clippy, `cargo doc`, the wasm build or pre-commit on this
branch. The `docs/contributing.md` list is still to run.

Before filing:

- [ ] **Decide the uncommitted change** in `crates/terrio-cli/src/cmd/argtypes.rs`: `AsRef<Path>` and
  `AsRef<OsStr>` impls for the path types. No call site uses them yet. Fold it into `e117a4a` with a use, or drop it.
- [ ] **Open the PR from a clean base.** Cut a new branch at `origin/main` and cherry-pick the seven commits. Do not
  use local `main`: it is still at 48844b1, 31 commits behind. The current branch carries a merge commit (`487d2e4`).
- [ ] **Run the `docs/contributing.md` checks** on that branch: `cargo fmt --all -- --check`, workspace Clippy with
  `-D warnings`, `cargo test --workspace`, the wasm32 build, `cargo doc` with `-D warnings`, the Rust 1.90 check,
  `pre-commit run --all-files`, and the Python test.
- [ ] **Verify "follows GDAL's layout"** against GDAL's usage JSON before filing. The docs and the draft say the
  layout follows GDAL, and the branch puts `output` and `OutputPath` arguments in `input_output_arguments`, not in
  `output_arguments`. `output_arguments` is always empty. Either confirm GDAL does this or change the wording.
- [ ] **Decide the path-name fallback.** `PATH_ARGS` in `usage.rs` (about 22 names) still classifies paths by name.
  Only 7 call sites use the declared path types. Either migrate the rest and delete the list, or keep the list and
  say so in the PR.
- [ ] **Six arguments are `unknown`**: `footprint attribute`, `rename-layer replacement-character`, `raster-index`
  and `gti-create` `resolution` and `bbox`. Give them value parsers that report a type, or document `unknown` for them.
- [ ] **Pick the draft to file from**: `UPSTREAM_ISSUE_DRAFT.md` and the plain-language `UPSTREAM_ISSUE_DRAFT_LEXUS.md`
  carry the same content and both now have the 2026-10-31 counts. Keep one as the PR description source.
- [ ] **Open questions for the maintainer** (unchanged): schema name, `--json-usage` vs `terrio usage --json`, and
  GDAL layout strictness.

Follow-ups after PR 1:

- **PR 2: per-command effects table** replacing the `READ_ONLY` list in `mcp.rs` (read / create / update in place /
  delete, with flag-dependent rules), so `--json-usage` reports effects and `terrio mcp` derives
  `readOnlyHint`/`destructiveHint`/`idempotentHint` from them. `build/access_overrides.json` is a ready-made
  draft of that table for 125 commands. Recount: the branch now has 144 leaves, so the overrides need the new commands
  (`vsi sozip` is a nested group). (Source: `UPSTREAM_ISSUE_DRAFT.md` proposal item 3; 3.4.)
- **MCP hints for mixed groups**: `vsi`, `lineref` and `filter` are one MCP tool each, so `vsi list` gets the
  same hints as `vsi delete`. This is a later MCP-contract question, after PR 2. (Source: `UPSTREAM_ISSUE_DRAFT.md`.)
- **Complements** (separate follow-ups, only if welcome): shell completions and man pages, a `docs/cli.md`
  drift check, usage/Fig specs, a public `terrio_cli::command()`, per-argument MCP `inputSchema`s.
  (Source: `UPSTREAM_ISSUE_DRAFT.md`.)

## 2. Spec: re-pin, native usage, data quality

- **Swap the help parser for native `--json-usage`** once PR 1 is merged and shipped in a tagged release. The
  generated wrappers must not change (D-02). Revisit the §4 contract for `schema_version` and coarse `type` values
  (D-15). Keep `build/access_overrides.json` until PR 2 provides effects upstream. A local build of the branch can
  prototype the swap, but the spec should be built from a released tag.
- **Re-pin terrio.** The pin is still main @ 48844b1 (`terrio 0.5.0`). Terrio `origin/main` is now 31 commits past it
  (be162dd, 2026-10-31). The PRs this backlog listed as open have merged: #372 (palette), #373 (lazy mosaics),
  #376 (HEC-RAS), #378 (dataset read checks), #382 (dataset files), #384 (GeoPackage repack) and #395 (KML fill). These
  commands are no longer a forecast; they are a diff to classify. #383 was not checked. Latest tag is still `v0.5.0`;
  re-pin to v0.6.0 when it ships (D-03).
- **Drift check**: script the help recapture (`capture.sh` from this session) plus a diff against `planning/ref2/`,
  so a re-pin lists new, removed and changed commands and options before overrides are edited. (New.)
  The terrio checkout already has `.development/usage-baseline.json` (`--json-usage` output, 2026-10-31) and
  `.development/tools-baseline.json` (MCP `tools/list`). Both are gitignored, so the script must read them by absolute path.
- **Description overrides for re-split positionals**: warp/mosaic `input` keeps the parsed text "The input
  rasters, then the output path". The same applies to dem, concat, gti-create, raster-index, vector-index and
  pansharpen. This shows in generated docs and tool schemas. (Source: `STATE_1.md` 4.1, 4.3 review.)
- **Ambiguous classifications to revisit**: `calc`, `xyz`, `enhance` have optional `[OUTPUT]` (stdout or a
  side file otherwise); `enhance --config` is read or written depending on `--equalize` (set to `none`);
  `clean-collar`/`nearblack` in place without OUTPUT. (Source: 1.3.4 Discovered; 3.4 review.)
- **Numeric types**: options without a numeric default parse as `string` (e.g. `warp --tr`), so tool schemas
  say `string` for numbers. Add `type` overrides or take types from native usage. The branch's catalog already types
  these as `number`/`integer`, so the native swap fixes this. (Source: 3.3 gotchas.)
- **`pipeline_streamable` vs GDAL**: the flag records terrio semantics; `nodata-to-alpha` is streamable in the
  spec but has no GDAL 3.11 step. Decide whether a separate "gdal-exportable" property is useful. (Source: 5.2 Discovered.)
- **Spec size**: `inst/specs/terrio_usage.json` is 1.4 MB (tarball 132 KB). Watch it for CRAN; minify if needed.
  The command count is up, so the file will grow at the next re-pin.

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
  although tooling expects `main` (P1 note). Terrio's default branch is `main`, which is a data point for that
  decision. Decide the default branch, then open a PR.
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
- Check the sibling repo's branches before scoping upstream work. The `--json-usage` code, tests and docs were
  already on `feat/cli-json-usage` while this backlog still listed PR 1 as not started.
- Counts and PR statuses in drafts go stale within days. Re-count at filing time, and record the commit each count
  was taken from (the 77/125 counts were from 48844b1; the current ones are from be162dd plus the branch).

## Candidate groupings for future plans

1. **Upstream PR 1** (Rust, opengeos/terrio): clean branch from `origin/main`, the checks, PR (§1). The code exists;
   the work is review, cleanup and filing.
2. **Spec refresh**: drift check, re-pin to current main or v0.6.0, classify new commands, description and type
   overrides (§2).
3. **Native usage swap** after PR 1 is merged and released, then upstream PR 2 effects (§1, §2).
4. **Hardening and release**: guardrail follow-ups, CI, vignettes, examples, ADRs, branch merge (§3, §6).
5. **GDALG v2**: value transforms, import, VRT intermediates (§4).
