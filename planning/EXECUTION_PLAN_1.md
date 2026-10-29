# EXECUTION PLAN 1 -- terriocli: R interface and agent-safe pipeline engine for terrio

Orchestration 1. Executed by **wave-orchestration**. Worker prompt: `PROMPT_TEMPLATE_1.md`.
State/resume file: `STATE_1.md`. Seed input: `planning/INITIAL_PROMPT.md`.

---

## 1. Goal & Scope

### Goal
Port the architecture of `gdalcli` (unified CLI ergonomics, lazy job/pipeline construction,
`.gdalg.json` serialization, argument-intent metadata) to wrap **terrio** (opengeos/terrio,
pure-Rust GDAL-style CLI), giving R users:
1. **No system C++ dependencies**: a single static `terrio` binary, located or installed by the
   package (GitHub release, `cargo`, or `pip`/reticulate wheel).
2. **First-class `OF_UPDATE` / mutation safety**: every generated wrapper carries explicit
   per-argument `access_mode` (`read_only`, `create_or_overwrite`, `update_in_place`,
   `conditional_update`, `destructive_fs`) and command-level idempotency, enforced by R-side
   guardrails, for safe use in scripts and LLM tool-calling workflows.
3. **terra / sf interop** by file handoff.
Plus: a draft **upstream proposal** to terrio for `terrio <cmd> --json-usage` (GDAL-compatible
usage JSON extended with `access_mode` + `semantics`) and accurate MCP annotations.

### In scope
- W-A Package scaffold (DESCRIPTION, MIT + COPYRIGHTS, Makefile, AGENTS.md, test infra, sample data).
- ~~W-B Upstream proposal draft~~ -- dropped (D-15): the proposal was filed as opengeos/terrio#386.
- W-C Spec pipeline: clap-help parser -> spec JSON in the *proposed upstream shape*, merged with a
  hand-curated overrides file -> `inst/specs/terrio_usage.json`, built from terrio main @ 48844b1.
- W-D Runtime core: binary locate/version/install, registry, `terrio_job`, CLI rendering,
  guardrails (in-place gate, overwrite refusal, opt-in backup), `terrio_run()` with dry-run.
- W-E Generated wrappers: one `R/terrio_<cmd>.R` per command (~100: 78 top-level minus `mcp`/`help`
  and group parents, plus `filter`, `vsi`, `lineref` subcommands), lazy `terrio_job` return.
- W-F Lazy pipeline (`|>` chaining, tempfile execution, mid-chain in-place rejection, shell render)
  and `.gdalg.json` export via a terrio->gdal step map.
- W-G Agent tool schemas (MCP + OpenAI) generated from the registry; terra/sf file handoff;
  README/NEWS; end-to-end integration tests.

### Out of scope (explicit deferrals)
- Filing the upstream issue/PR on opengeos/terrio (user files it after review); implementing it in Rust.
- `.gdalg.json` **import** back into a terrio pipeline.
- Zero-copy / Arrow / IPC handoff to terra/sf/wk (needs upstream streaming output); `wk` helpers.
- roxyschema / `roctools` roclet integration (registry-driven schemas only, no dependency).
- Advisory lockfiles for in-place writes (backup-on-write only).
- GitHub Actions / CI workflows.
- Tracking terrio main HEAD automatically; re-pinning to v0.6.0 happens in a later orchestration.
- Vignettes.
- VRT intermediates in pipelines (tempfiles only).
- Runtime idempotency enforcement (e.g. refusing retries): idempotency is metadata, surfaced in job printing, guardrail messages and tool schemas.
- Inheriting gdalcli's `gdalcli_pipeline` class (the blueprint's `c("terrio_pipeline", "gdalcli_pipeline")`): gdalcli methods would misdispatch on terrio jobs; class is `terrio_pipeline` only.

### Verbatim constraints from the input (INITIAL_PROMPT.md)
- "Installable via a single static `terrio` binary (GitHub release / `cargo` / `reticulate` wheel fallback) without compiling `libgdal`, `libproj`, or `libgeos`."
- "Every generated R wrapper carries explicit `access_mode` (`read_only`, `create_or_overwrite`, `update_in_place`) and idempotency attributes for safe use in R scripts and LLM tool-calling workflows."
- "Pass `.allow_update = TRUE` or set `options(terriocli.allow_in_place = TRUE)` to permit in-place mutation."
- "Verify no step in the middle of a pipeline has `mutates_in_place = TRUE`" -> "Step %d ('%s') mutates in-place and cannot be an intermediate pipeline node."
- "can execute chained steps via deterministic tempfiles/VRTs and serialize the DAG directly to GDAL 3.11+ `.gdalg.json` format." (`type = "gdal_streamed_alg"`, `command_line = "gdal ... pipeline ..."`)
- Tool schema: `name = paste0("terrio_", gsub("-", "_", subcommand))`, `annotations` with `readOnlyHint`, `destructiveHint`, `idempotentHint`; properties carry `x-access-mode`.
- Input line 62 (stray sentence, interpreted as a licensing note): "Qiusheng chose to aggregate all those upstream copyright headers and MIT/BSD license blocks into a NOTICE file ... so they were all cleanly preserved in one place." -> D-11.
- User (grilling): "make sure we use latest terrio tho" -> D-03.
- User-supplied upstream design: `planning/UPSTREAM_JSON_USAGE_DESIGN.md` (verbatim; source for task 1.2 and the spec contract §4).

---

## 2. Decision log (2026-10-28)

| ID | Decision | Why |
| --- | --- | --- |
| D-01 | Wrap terrio's **real** command set at the pinned commit; no hypothetical commands anywhere. | User: "real set no need to put hypothetical commands anywhere". Latest main already has update-raster, rename-layer, edit-raster, overviews, vsi, blend. |
| D-02 | Machine-readable usage is proposed **upstream** (`--json-usage`); until it lands, terriocli **parses clap `--help`** into the same JSON shape, plus `build/access_overrides.json` for semantics. Swapping the parser for native output later must not change generated wrappers. | User: "we need to propose this as an upstream fix"; chose help-parse stopgap. |
| D-03 | Target **terrio main @ 48844b1** (re-pinned 2026-10-29 from 661ca01 at the user's request, to match the upstream issue draft; was 661ca01 on 2026-10-28) for spec generation; `terrio_install()` defaults to the latest GitHub release, with `ref=` to build a commit via cargo. Spec records version + commit; runtime warns on version mismatch. Re-pin when v0.6.0 ships. | User: "make sure we use latest terrio"; chose pinned SHA now, release later. |
| D-04 | Upstream proposal = **draft doc only** (`docs/upstream/terrio-json-usage.md`), built from the user's Rust design, corrected against real flags. Not filed by the plan. | User: "draft consider ..." + design text. Filing is outward-facing. |
| D-05 | Pipeline: lazy chain + tempfile execution + **`.gdalg.json` export** through `inst/specs/gdal_step_map.json`; unmapped steps error clearly. No import. | User choice. |
| D-06 | Interop: **file handoff** (`as_terra()`, `as_sf()`); terra/sf in Suggests. | User choice. |
| D-07 | Tool schemas: **registry-driven, no roctools dependency** (jsonlite only). | User choice. |
| D-08 | Existing local outputs (`create_or_overwrite`) are **refused unless `.overwrite = TRUE`** or `options(terriocli.allow_overwrite = TRUE)`; remote outputs warn. In-place modes gated by `.allow_update` / `terriocli.allow_in_place`. | terrio silently replaces outputs (verified: convert/translate twice, rc=0). User choice. |
| D-09 | Permitted in-place runs: **opt-in backup** (`.backup = TRUE` / `terriocli.backup_on_write`) of local target + known sidecars; no locks. | User choice. |
| D-10 | Install paths: **release (sha256-verified) + cargo (`ref`/tag) + pip via reticulate venv**. Lookup: option `terriocli.terrio_bin` -> env `TERRIO_BIN` -> PATH -> `tools::R_user_dir("terriocli","cache")`. No downloads at load or in tests. | User: "All three". |
| D-11 | Licensing: `License: MIT + file LICENSE` plus `Copyright: See file inst/COPYRIGHTS ...` (amended 2026-10-29: gdalcli's `MIT + file LICENSE + file COPYRIGHTS` fails R CMD check with a non-standard-license WARNING, which D-14 forbids; attribution content unchanged, file moved to `inst/COPYRIGHTS` so it installs); COPYRIGHTS credits terrio (Qiusheng Wu and contributors, MIT) for generated docs and points to terrio's NOTICE; `terrio_install()` keeps the release's LICENSE/NOTICE/LICENSE-THIRD-PARTY.md beside the binary. | User choice; input line 62. |
| D-12 | API: generated **lazy `terrio_job`** wrappers, **one file per command** `R/terrio_<cmd>.R` (AUTO-GENERATED header), grouped by `@family`; `terrio_run()` executes; piping a job into a wrapper extends a pipeline. | User choice. |
| D-13 | Workers: **haiku**, max **4** concurrent, worktree isolation when a wave has >1 task; escalation rung 2 -> **sonnet**. | User choice. |
| D-14 | Acceptance: per wave `devtools::test()` fully green (integration tests `skip_if_no_terrio()`, run against the pinned binary) and, from wave 2 on, `R CMD check --no-manual` 0 errors / 0 warnings at wave end. No CI. | User choice. |
| D-15 | **Task 1.2 dropped** (2026-10-29). The upstream proposal evolved in `planning/UPSTREAM_ISSUE_DRAFT.md` and is posted as https://github.com/opengeos/terrio/issues/386. Keep it in sight: when it gets feedback or lands, revisit the §4 contract (e.g. `schema_version`, coarse `type`) and swap the help parser for native output (D-02). README links the issue. | User: "drop for now but keep the idea in sight". |

---

## 3. Recon log (facts, 2026-10-28)

- **This repo** (`/home/andrew/AI/terriocli`): empty git repo, branch `master`, no commits, only `planning/`. No AGENTS.md, no `docs/decisions/` (no ADRs to honor). Baseline: no suites exist.
- **Toolchain**: R 4.6.1; installed: processx, jsonlite, yyjsonr, testthat, terra, sf, wk, roxygen2, devtools, rlang, cli, digest, nanoarrow, reticulate, withr(*). `gdal` 3.11.4 on PATH (GDALG driver available -> can validate `.gdalg.json`). `cargo` on PATH. (*withr: verify in pre-wave P3.)
- **terrio main @ 48844b1** (re-pinned 2026-10-29; `.development/terrio-src`, `cargo build --release -p terrio-cli` OK): `terrio --version` -> `terrio 0.5.0` (unchanged from 661ca01, so the version string alone cannot tell the two apart). Help diff vs 661ca01: only the new read-only `identify` command (`identify [OPTIONS] <INPUTS>...`) and `_root.txt`. 78 top-level commands (incl. `mcp`, `help`), groups with subcommands: `filter` (25), `vsi` (list, copy, delete, move, sync), `lineref`. All help text captured: `planning/ref2/help-48844b1/<cmd>.txt` and `<group>-<sub>.txt` (130 files, `_root.txt` = top-level). MCP `tools/list` captured: `planning/ref2/mcp_tools_list_48844b1.json` (77 tools; each `inputSchema` is one `args: string[]`; annotations `readOnlyHint=ro, destructiveHint=!ro, idempotentHint=ro`, `crates/terrio-cli/src/mcp.rs:375`).
- **Latest release** v0.5.0 (2026-10-24): assets `terrio-cli-v<V>-<triple>.{tar.gz|zip}` + `.sha256`, triples `x86_64|aarch64-unknown-linux-musl`, `x86_64|aarch64-apple-darwin`, `x86_64|aarch64-pc-windows-msvc` (.zip). Tarball root dir `terrio-cli-v<V>-<triple>/` holds `terrio`, `LICENSE`, `NOTICE`, `LICENSE-THIRD-PARTY.md`, `README.md`.
- **PyPI** `terrio` wheel (abi3) declares console script `terrio=terrio.__main__:main` -> `pip install terrio` puts `terrio` in the venv's `bin/` (`Scripts/` on Windows).
- **clap help format**: sections `Usage:`, `Arguments:`, `Options:`, `Commands:` (groups). Options as `  -s, --long <META> [<META2>...]  text` with continuation lines indented; long help puts text on following lines. Bracket tags at end of text: `[alias: ...]` (94), `[aliases: ...]` (6), `[default: ...]` (76), `[possible values: ...]` (2). Combined/variadic positionals exist: `warp <PATHS> <PATHS>...` ("inputs, then the output"), `mosaic <PATHS> <PATHS>...`, `dem <MODE> <INPUT> <OUTPUT>...` -> positional roles need overrides.
- **Silent overwrite**: `terrio convert a.gpkg o.gpkg` twice and `translate a.tif o.tif` twice both exit 0.
- **In-place / conditional commands** (from help text; re-checked at 48844b1, unchanged): `edit-raster <INPUT>` (in place), `update-raster <INPUT> <OUTPUT>` ("The destination GeoTIFF, updated in place"), `update <INPUT> <OUTPUT>` ("The existing dataset to update (in place)"), `overviews` (in place or .ovr sidecar), `rename-layer <INPUT> [OUTPUT]` and `edit <INPUT> [OUTPUT]` (GeoPackage in place without OUTPUT), `clean-collar`/`nearblack <INPUT> [OUTPUT]` (`--update` in place without OUTPUT). Layer-level `--append`/`--overwrite` into an existing output: 37 vector commands (grep `^\s+--(append|overwrite)` in help dir). `vsi delete`, `vsi move` destructive; `vsi sync` is non-deleting at 661ca01 ("nothing is deleted", no `--delete`), so copy/sync targets are `create_or_overwrite`. Optional `[OUTPUT]` also on `calc`, `enhance`, `xyz` (check help: stdout/other behavior).
- **gdalcli reference** (`/home/andrew/workspace/gdalcli`, v0.6.2): generator `build/generate_gdal_api.R` (3051 lines -- grep, don't read); generated wrapper pattern `R/gdal_raster_reproject.R` (header lines 1-6, body ~44-140: `new_args` collection with `missing()`, piped-job detection, `.arg_mapping`); job class `R/core-gdal_job.R` (`new_gdal_job` :87, `print.gdal_job` :142); pipeline `R/core-gdal_pipeline.R` (`new_gdal_pipeline` :41, `render_gdal_pipeline` :685, `render_shell_script` :826); run `R/core-gdal_run.R` (`gdal_job_run` :82, checkpoint helpers :1158+); gdalg `R/core-gdalg-transpiler.R` (`.quote_argument` :29, `.job_to_rfc104_step` :143, `.pipeline_to_rfc104_command` :222, `.pipeline_to_gdalg_spec` :277), `R/core-gdalg-io.R` (`gdalg_write` :71); discovery/version `R/core-gdal-discovery.R` (`gdal_check_version` :217); `COPYRIGHTS`, `Makefile`, `tests/testthat/setup.R`. Sample data: `inst/extdata/sample_clay_content.tif` (8.5 KB, EPSG:5070), `sample_mapunit_polygons.gpkg` (106 KB).
- **GDAL parity map**: `planning/ref2/terrio_issue_289.md` (terrio command -> `gdal raster|vector <cmd>` equivalents; seed for the gdal step map).
- Skills referenced: `/home/andrew/.claude/skills/git-workflow-standards/SKILL.md`.

---

## 4. Spec JSON contract (shared by all tasks -- the "proposed upstream shape")

File `inst/specs/terrio_usage.json`:
```json
{
  "terrio_version": "0.5.0",
  "terrio_commit": "48844b1",
  "source": "help-parse",          // later: "json-usage"
  "generated": "2026-10-28",
  "commands": { "<key>": <Usage>, ... }
}
```
`<key>` = command path after `terrio`, space-separated: `"warp"`, `"vsi delete"`, `"filter smrf"`.
Group parents (`filter`, `vsi`, `lineref`) are present with `subalgorithms` and no arguments.

`<Usage>` (GDAL `--json-usage` fields + extensions; one object per command):
```json
{
  "name": "update-raster", "full_path": "terrio update-raster",
  "description": "<first paragraph of help>",
  "family": "raster",                       // raster|vector|pointcloud|multidim|manage|vsi|crs|meta
  "input_arguments": [<Arg>], "output_arguments": [<Arg>], "input_output_arguments": [<Arg>],
  "subalgorithms": [{"name": "...", "description": "..."}],
  "semantics": {"idempotent": true, "mutates_in_place": true, "read_only": false, "pipeline_streamable": false}
}
```
Buckets by `access_mode`: `create_or_overwrite` -> output_arguments; `update_in_place`,
`conditional_update`, `destructive_fs` -> input_output_arguments; `read_only`, `none` -> input_arguments.

`<Arg>`:
```json
{
  "name": "t_srs",                 // R-safe snake_case; from long flag, else metavar (lower-cased)
  "flag": "--t-srs",               // null for positionals
  "aliases": ["--t-srs"],          // every spelling incl. short and [alias: ...]
  "type": "string",                // GDAL base: string|integer|real|boolean|dataset
  "geo_type": "crs",               // string|integer|real|boolean|raster_dataset|vector_dataset|pointcloud_dataset|any_dataset|crs|bounding_box|path
  "access_mode": "none",           // none|read_only|create_or_overwrite|update_in_place|conditional_update|destructive_fs
  "create_when_arg_present": null, // conditional_update only: arg name whose presence makes it a pure read (e.g. "output")
  "update_when_arg_present": [],   // create_or_overwrite only: flags that turn it into update_in_place (e.g. ["append","overwrite"])
  "description": "...",
  "required": false, "positional": false,
  "position": null,                // 0-based order among positionals (null for options)
  "nargs": 1,                      // values per occurrence (metavar count; 0 for boolean flags)
  "repeatable": false,             // option may occur multiple times / positional is variadic
  "min_count": 0, "max_count": 1,  // GDAL compat; unbounded = 2147483647
  "metavar": "CRS",
  "default_value": null,
  "choices": []
}
```
CLI rendering rules (job.R): positionals by `position`; options in spec order; `boolean`
-> emit flag iff TRUE; `nargs > 1` -> one occurrence with `nargs` separate tokens;
`repeatable` -> one occurrence per element (variadic positional: elements in place);
otherwise a length>1 vector collapses with `","`. `NULL`/`FALSE` -> omitted.

`build/access_overrides.json` (hand-curated; every non-group command key MUST appear):
```json
{
  "warp": {
    "family": "raster",
    "semantics": {"idempotent": true, "mutates_in_place": false, "read_only": false, "pipeline_streamable": true},
    "positionals": [   // optional: full replacement of parsed positionals, in order
      {"name": "input",  "geo_type": "raster_dataset", "access_mode": "read_only", "required": true, "repeatable": true, "min_count": 1, "max_count": 2147483647},
      {"name": "output", "geo_type": "raster_dataset", "access_mode": "create_or_overwrite", "required": true}
    ],
    "args": { "cutline": {"geo_type": "vector_dataset", "access_mode": "read_only"} }
  }
}
```
Unlisted args default to `access_mode: "none"`, parser-inferred `geo_type`.

---

## 5. Hazards (read before every wave)

- **Workers run only their targeted tests.** Full `devtools::test()`, `R CMD build`, `R CMD check` and `devtools::document()` are orchestrator verification steps, even when a spec's acceptance mentions them.
- **Nothing under `build/` may be sourced by tests** (`.Rbuildignore` excludes it); testable logic lives in `R/`.
- **NAMESPACE and man/ are orchestrator-owned.** Workers add roxygen `@export` tags but never run
  `devtools::document()` and never edit `NAMESPACE` or `man/`. Tests run under `devtools::test()`
  (load_all exports everything). After merging each task, the orchestrator runs
  `Rscript -e 'devtools::document()'` and includes the result in that task's commit.
- **terrio binary for tests**: `TERRIO_BIN=$PWD/.development/bin/terrio` (pinned 48844b1 build, untracked).
  Integration tests must call `skip_if_no_terrio()` (helper from 1.1). Unit tests must not need the binary
  (mock with `testthat::local_mocked_bindings()`).
- **No network in tests.** Install/download code is tested with mocked bindings only.
- **Roxygen markdown escaping** in generated docs: help text contains `%`, `[...]` tags, backslashes,
  braces and backticks. `%` -> `\%`; `[` / `]` -> `\[` / `\]`; `\` -> `\\`; unbalanced `{`/`}` escaped.
- **Options in tests**: always `withr::local_options()` / `withr::local_envvar()`; never set globally.
- **Large reference file**: `build/generate_gdal_api.R` in gdalcli is 3051 lines -- grep anchors only.
- **Group parents** (`filter`, `vsi`, `lineref`) and `mcp`, `help` get no wrappers.
- **Tests run serially** (testthat default; no shared ports). Orchestrator runs full suites serially at wave end.
- **Temp/scratch**: `.development/` (gitignored, created in 1.1). Never write scratch under `R/`, `inst/`, `tests/`.
- Commit discipline: see `PROMPT_TEMPLATE_1.md` (git-workflow-standards; no wave/task numbers in messages).

---

## 6. Pre-wave steps (orchestrator, before wave 1)

- **P1** (adapted 2026-10-29: the repo already has planning commits on `master`, and no `main` branch exists) `git checkout -b feat/terriocli-core` from `master`; all task commits land on that branch (git-workflow-standards: never commit work on main). Worker worktrees branch from it.
- **P2** Install the pinned binary from `.development/terrio-src` (checked out at 48844b1). If gone: `git clone https://github.com/opengeos/terrio .development/terrio-src && git -C .development/terrio-src checkout 48844b1 && cargo build --release -p terrio-cli --manifest-path .development/terrio-src/Cargo.toml` and copy `target/release/terrio` to `.development/bin/terrio`. Recapture help (`planning/ref2/help-48844b1/`, one `--help` per command, `<group>-<sub>.txt`, `_root.txt`) and the MCP `tools/list` (`planning/ref2/mcp_tools_list_48844b1.json`). Verify `.development/bin/terrio --version` == `terrio 0.5.0` and `.development/bin/terrio rename-layer --help` exits 0.
- **P3** `Rscript -e 'stopifnot(requireNamespace("withr"))'`; record versions in STATE_1.md baseline.

---

## 7. Wave table

| Wave | Theme | Tasks (parallel) | Depends on |
| --- | --- | --- | --- |
| 1 | Foundation | 1.1 scaffold · ~~1.2~~ (dropped, D-15) · 1.3 spec contract doc + test fixtures | P1-P3 |
| 2 | Core primitives | 2.1 help parser · 2.2 binary locate/version · 2.3 registry + job + render · 2.4 guardrails | W1 |
| 3 | Execution + spec build | 3.1 terrio_run · 3.2 terrio_install · 3.3 overrides merge + build script · 3.4 access overrides data (needs 2.1 names) | W2 |
| 4 | Spec artifact + composition | 4.1 build `terrio_usage.json` · 4.2 pipeline · 4.3 tool schemas · 4.4 terra/sf handoff | W3 |
| 5 | Surfaces | 5.1 wrapper generator + generated wrappers · 5.2 `.gdalg.json` export + step map | W4 |
| 6 | Integration + docs | 6.1 end-to-end integration tests · 6.2 README/NEWS/package doc | W5 |

File-disjointness per wave (verified against §8 scopes): W1 {DESCRIPTION, LICENSE*, COPYRIGHTS, Makefile, AGENTS.md, .gitignore, .Rbuildignore, R/terriocli-package.R, tests/testthat.R, tests/testthat/helper-terrio.R, inst/extdata/*} | {docs/upstream/*} | {docs/spec-format.md, tests/testthat/helper-specs.R, tests/testthat/fixtures/help/*}. W2 {R/spec_parse.R, test-spec_parse.R} | {R/binary.R, test-binary.R} | {R/registry.R, R/job.R, test-job.R} | {R/guardrails.R, test-guardrails.R}. W3 {R/run.R, test-run.R} | {R/install.R, test-install.R} | {R/spec_overrides.R, build/build_specs.R, test-spec_overrides.R} | {build/access_overrides.json}. W4 {inst/specs/terrio_usage.json; build/access_overrides.json fixes} | {R/pipeline.R, test-pipeline.R} | {R/mcp_schema.R, test-mcp_schema.R} | {R/interop.R, test-interop.R}. W5 {R/generate.R, build/generate_wrappers.R, R/terrio_*.R, test-generate_wrappers.R} | {R/gdalg.R, inst/specs/gdal_step_map.json, test-gdalg.R}. W6 {tests/testthat/test-integration.R} | {README.Rmd, README.md, NEWS.md, R/terriocli-package.R}.
Note: `R/terrio_*.R` (5.1) must not collide with core files -- core files never use the `terrio_` filename prefix.

---

## 8. Task specs

Common to all tasks: repo `/home/andrew/AI/terriocli`; scratch in `.development/`;
targeted test command `Rscript -e 'devtools::test(filter = "<name>")'` (filter = test file stem
without `test-`). Read `AGENTS.md` (from wave 2 on) and §4/§5 of this plan.

### Task 1.1 -- Package scaffold
- **Depends on**: P1-P3
- **Files in scope** -- create: `DESCRIPTION`, `LICENSE`, `LICENSE.md`, `COPYRIGHTS`, `.gitignore`, `.Rbuildignore`, `Makefile`, `AGENTS.md`, `R/terriocli-package.R`, `tests/testthat.R`, `tests/testthat/helper-terrio.R`, `tests/testthat/test-scaffold.R`, `inst/extdata/sample_clay_content.tif`, `inst/extdata/sample_mapunit_polygons.gpkg` (copied from gdalcli). Do not touch: `planning/`, `NAMESPACE`, `man/`.
- **Spec**: Package `terriocli`, Version 0.0.0.9000, Title "R Interface and Agent-Safe Pipeline Engine for 'terrio'", Authors@R as gdalcli's (Andrew Brown, aut/cre, ORCID 0000-0002-4565-533X). `License: MIT + file LICENSE + file COPYRIGHTS`. Depends R (>= 4.1). Imports: processx (>= 3.8.0), jsonlite, digest, tools, utils. Suggests: testthat (>= 3.0.0), withr, terra, sf, reticulate, devtools. `SystemRequirements: terrio (static binary; see terrio_install())`. `Config/testthat/edition: 3`, `Roxygen: list(markdown = TRUE)`, URL/BugReports github.com/brownag/terriocli. `LICENSE` = CRAN two-line (`YEAR: 2026`, `COPYRIGHT HOLDER: terriocli authors`); `LICENSE.md` full MIT. `COPYRIGHTS`: pattern gdalcli's file -- generated wrapper documentation derives from terrio help text (Copyright Qiusheng Wu and terrio contributors, MIT, https://github.com/opengeos/terrio); terrio's own NOTICE lists upstream GDAL/PROJ/PDAL/GEOS credits and is kept beside installed binaries. `.gitignore`: `.development/`, `.Rproj.user`, `*.tar.gz`, `terriocli.Rcheck/`. `.Rbuildignore`: `^planning$`, `^build$`, `^docs$`, `^\.development$`, `^Makefile$`, `^AGENTS\.md$`, `^README\.Rmd$`, `^terriocli_.*\.tar\.gz$`, `^terriocli\.Rcheck$`. `Makefile` targets (pattern gdalcli Makefile): `spec` (`Rscript build/build_specs.R`), `regen` (`Rscript build/generate_wrappers.R`), `docs` (`devtools::document()`), `test`, `check` (`R CMD build . && R CMD check --no-manual terriocli_*.tar.gz`), `clean`. `AGENTS.md` (<=60 lines): layout (core files `R/<topic>.R`, generated `R/terrio_<cmd>.R` never hand-edited), spec contract pointer `docs/spec-format.md`, test commands, `TERRIO_BIN` usage, NAMESPACE/man ownership rule, no network in tests, style (base R + processx/jsonlite; `stop(..., call. = FALSE)`; internal helpers dot-prefixed). `R/terriocli-package.R`: `"_PACKAGE"` doc block only. `helper-terrio.R`: `skip_if_no_terrio()` = skip unless `Sys.getenv("TERRIO_BIN")` is an executable file (do not depend on R/binary.R). `test-scaffold.R`: one test that `inst/extdata` files exist via `system.file(..., package = "terriocli")`.
- **Anchors**: gdalcli `DESCRIPTION`, `COPYRIGHTS`, `Makefile` (targets at lines 51-162).
- **Reference implementation**: gdalcli's DESCRIPTION/COPYRIGHTS/Makefile.
- **Acceptance**: `Rscript -e 'devtools::test(filter = "scaffold")'` passes (1 test). The orchestrator runs `devtools::document()` and `R CMD build .` at verification.

### Task 1.2 -- Upstream proposal draft (terrio `--json-usage` + MCP mutation semantics)
- **DROPPED (D-15)**: superseded by opengeos/terrio#386. Spec kept below for reference only; do not run.
- **Depends on**: P1
- **Files in scope** -- create: `docs/upstream/terrio-json-usage.md`. Read only: `planning/UPSTREAM_JSON_USAGE_DESIGN.md`, `planning/ref2/help-48844b1/*.txt`, `planning/ref2/mcp_tools_list_48844b1.json`, `planning/ref2/terrio_issue_289.md`.
- **Spec**: A GitHub-issue-ready markdown draft (not filed). Sections: (1) Problem: MCP tools expose one `args: string[]` and binary annotations (`destructiveHint = !readOnly`, `idempotentHint = readOnly`, mcp.rs:375) so agents cannot tell a new-output command from an in-place edit; clients (terriocli, gdalcli users) must scrape help text. (2) Proposal: global `--json-usage` emitting GDAL 3.11+ `GetUsageAsJSON`-compatible fields + per-arg `access_mode`/`geo_type` + command `semantics`, via clap `CommandFactory` introspection + `TerrioCommandMeta` overlay trait -- use the user's Rust design, applying the four corrections at the end of `UPSTREAM_JSON_USAGE_DESIGN.md` (real `rename-layer` flags; MCP is help-derived not separate; real `update-raster` usage; flat `access_mode` + `create_when_arg_present`, plus `destructive_fs`), and adding, explicitly labelled as terriocli additions to the user's design: `update_when_arg_present` (for layer-level `--append/--overwrite`) and the render fields terriocli needs so that native output can replace the help parser without changing wrappers (D-02): `flag`, `position`, `nargs`, `repeatable`, `metavar`, and command-level `family` -- i.e. the full §4 Arg/Usage field list. (3) MCP: derive `readOnlyHint/destructiveHint/idempotentHint` from semantics; optionally structured `inputSchema` per arg. (4) Proposed classification table for every **mutating** command (from §3 recon list: edit-raster, update-raster, update, overviews, rename-layer, edit, clean-collar, nearblack, vsi delete/move (destructive_fs) and vsi copy/sync (create_or_overwrite targets; sync is non-deleting at 661ca01, unlike the design's `sync --delete`), and the `--append/--overwrite` vector commands as one row) with access_mode per dataset arg and idempotent yes/no + one-line reason. (5) Relation to #289 (`gdal pipeline` / `.gdalg.json` missing; `pipeline_streamable`). (6) Compatibility: additive, no behavior change. Keep the user's design voice; no claims about terrio internals beyond the cited files.
- **Anchors**: `grep -n "in place\|updated in place\|\[OUTPUT\]" planning/ref2/help-48844b1/*.txt`; `UPSTREAM_JSON_USAGE_DESIGN.md` "## Corrections".
- **Acceptance**: file exists; contains headings for all 6 sections; every command named in §3 "In-place / conditional commands" appears in the table: `for c in edit-raster update-raster "update " overviews rename-layer "edit " clean-collar nearblack "vsi delete" "vsi move"; do grep -q "$c" docs/upstream/terrio-json-usage.md || echo MISSING $c; done` prints nothing. `! grep -qE -- '--src-layer|--dst-layer' docs/upstream/terrio-json-usage.md`; the update-raster example uses the real usage `<INPUT> <OUTPUT>` and the 14 resampling names from `planning/ref2/help-48844b1/update-raster.txt` (`grep -q cubicspline`).

### Task 1.3 -- Spec contract doc + shared test fixtures
- **Depends on**: P1
- **Files in scope** -- create: `docs/spec-format.md`, `tests/testthat/helper-specs.R`, `tests/testthat/fixtures/help/{warp,update-raster,rename-layer,edit-raster,info,dem,vsi-delete,convert,translate,_root}.txt` (copied verbatim from `planning/ref2/help-48844b1/`).
- **Spec**: `docs/spec-format.md` = §4 of this plan as package developer documentation (file shape, Arg fields, buckets, rendering rules, overrides file). `helper-specs.R` defines `fixture_spec()` returning an R list in the §4 shape (as `jsonlite::fromJSON(simplifyVector = FALSE)` would produce) with hand-written commands: `warp` (input repeatable read_only raster positional 0, output create_or_overwrite positional 1, `t_srs` `--t-srs` crs, `tr` `--tr` nargs 2 real, `cutline` read_only vector, `tap` boolean), `info` (read_only, `json` boolean, `layer` `-l/--layer` repeatable), `update-raster` (input read_only pos 0, output update_in_place pos 1, `resampling` `-r` default `nearest`, `choices: []` -- the help lists names only in prose, no `[possible values]` tag), `rename-layer` (input conditional_update create_when_arg_present "output" pos 0, output create_or_overwrite optional pos 1, `input_layer` `--input-layer`, `output_layer` `--output-layer`; semantics idempotent false), `convert` (output with `update_when_arg_present` ["append","overwrite"], booleans `append`, `overwrite`), `vsi delete` (path destructive_fs, `recursive` boolean), `translate` (input read_only raster pos 0, output create_or_overwrite raster pos 1, `ot` `--ot`, `outsize`/`tr` per help, `resampling` `-r`; pipeline_streamable true). `info` `layer` is `repeatable: true` (verified: `-l a -l b` accepted; `-l a,b` is one name) even though the help shows no `...` -- the fixture is the post-override shape. Each with correct `semantics` and `family`. Plus `fixture_help(name)` reading `test_path("fixtures/help", paste0(name, ".txt"))`. Flags/metavars must match the captured help files exactly.
- **Anchors**: §4; `planning/ref2/help-48844b1/{warp,update-raster,rename-layer,convert,info,vsi-delete}.txt`.
- **Acceptance**: `Rscript -e 'source("tests/testthat/helper-specs.R"); s <- fixture_spec(); stopifnot(length(s$commands) == 7, s$commands[["rename-layer"]]$semantics$idempotent == FALSE)'`; `for f in warp update-raster rename-layer edit-raster info dem vsi-delete convert translate _root; do cmp tests/testthat/fixtures/help/$f.txt planning/ref2/help-48844b1/$f.txt || echo DIFF $f; done` prints nothing.

### Task 2.1 -- clap help parser
- **Depends on**: 1.1, 1.3
- **Files in scope** -- create: `R/spec_parse.R`, `tests/testthat/test-spec_parse.R`.
- **Spec**: Internal `.parse_terrio_help(text, path)` -> one `<Usage>` (§4) with `access_mode` "none" for options, positional access_mode `"read_only"` placeholder (overrides fix it), `semantics` all NA/FALSE placeholders, `family` NA. Parse: description (text before `Usage:`), Usage line (positional order, `[X]` optional, `...` repeatable), `Arguments:` block, `Options:` block (short, long, metavars -> `nargs`, `...`/repeatable, multi-line descriptions joined, tags `[alias: ]`/`[aliases: ]` -> aliases, `[default: ]` -> default_value, `[possible values: ]` -> choices; strip tags from description), `Commands:` block -> `subalgorithms`. Drop `help`, `version`. `name`: long flag without `--`, `-`->`_`; positional from metavar lower-cased; R reserved words get `_` suffix. `type`/`geo_type` inference: boolean when no metavar; integer/real only when default parses so; else string. `min_count`/`max_count` from required/repeatable. Also `.list_subcommands(text)`. Option repeatability is only detectable when help shows `...`; clap append-style options (e.g. `info -l`) parse as non-repeatable and are fixed by overrides.
- **Anchors**: fixtures `tests/testthat/fixtures/help/*.txt`; §3 "clap help format".
- **Acceptance**: tests: warp has 2 positional entries from `<PATHS> <PATHS>...` (`<PATHS> <PATHS>...` -> one positional `paths`, `repeatable` TRUE, `min_count` 2; overrides split it later), `--tr` nargs 2, `-r/--resampling` default `near`; rename-layer `[OUTPUT]` optional positional 1, `--output-layer` aliases include `--nln`; info `--json` boolean; `_root` subalgorithms contains `rename-layer` and not `help`; edit-raster parses all options in its help (count = number of `^\s+(-\w, )?--` lines). `devtools::test(filter = "spec_parse")` green.

### Task 2.2 -- Binary locate + version check
- **Depends on**: 1.1
- **Files in scope** -- create: `R/binary.R`, `tests/testthat/test-binary.R`.
- **Spec**: Exported `terrio_bin(required = TRUE)`: option `terriocli.terrio_bin` -> env `TERRIO_BIN` -> `.which("terrio")` (internal wrapper of `Sys.which`, so tests can mock it) -> `.terrio_cache_dir()/bin/terrio[.exe]`; first existing executable wins; else error naming `terrio_install()` (or `NULL` when `required = FALSE`). Internal `.terrio_cache_dir()` = `tools::R_user_dir("terriocli", "cache")`. Exported `terrio_version(bin = terrio_bin())` -> `numeric_version` parsed from `terrio --version` (`terrio 0.5.0`) via `processx::run`. Exported `terrio_check_version(minimum = NULL)`: compares binary version to `minimum` or the spec's `terrio_version` (read with `.terrio_spec_meta()` if available -- guard with `exists()`, since registry lands in 2.3) and warns on major/minor mismatch; returns invisibly. Cache version per bin path in a package env.
- **Anchors**: gdalcli `R/core-gdal-discovery.R:217` (`gdal_check_version`).
- **Acceptance**: every precedence test starts with `withr::local_envvar(TERRIO_BIN = NA)` and `withr::local_options(terriocli.terrio_bin = NULL)` and mocks `.which`; unit tests with mocked `processx::run` and temp executable files (`file.create` + `Sys.chmod("0755")`) for precedence order and parse; one integration test under `skip_if_no_terrio()` asserting `terrio_version() >= "0.5.0"`. `devtools::test(filter = "binary")` green.

### Task 2.3 -- Registry, terrio_job, CLI rendering
- **Depends on**: 1.1, 1.3
- **Files in scope** -- create: `R/registry.R`, `R/job.R`, `tests/testthat/test-job.R`.
- **Spec**: registry.R: `.terrio_registry()` lazily loads `getOption("terriocli.spec_path", system.file("specs/terrio_usage.json", package = "terriocli"))` with `jsonlite::read_json(simplifyVector = FALSE)`, cached in a package env (reset when the option changes); `.terrio_spec_meta()` (version/commit/source); exported `terrio_spec(command)` (error "Unknown terrio command: ..."); exported `terrio_commands()` -> data.frame(command, family, read_only, mutates_in_place, idempotent). `.all_args(usage)` concatenates the three buckets (2.4 keeps its own private copy, `.usage_args()`, since both land in the same wave). Tests point the option at a tempfile written from `fixture_spec()`. job.R: `new_terrio_job(command, args)` validates arg names against spec (error listing unknown names), required args are checked only at run/render time; class `terrio_job` list(command, args, spec). `.render_cli_tokens(job)` -> character vector per §4 rendering rules (positionals by `position`, then options in spec order, using `flag`). Exported S3 generic `terrio_command_line(x, ...)` with method `terrio_command_line.terrio_job` -> single shell-quoted string `terrio <cmd> ...` (`shQuote` when needed); 4.2 adds the pipeline method in its own file. `print.terrio_job` shows command line + access summary (each dataset arg with its access_mode).
- **Anchors**: gdalcli `R/core-gdal_job.R` (`new_gdal_job` :87, `print.gdal_job` :142), `R/core-gdalg-transpiler.R:29` (`.quote_argument`).
- **Acceptance**: tests on fixture spec: warp with 2 inputs + `tr = c(10, 10)` renders `warp a.tif b.tif out.tif --tr 10 10`; `info` with `layer = c("a","b")` renders `-l`/`--layer` twice; `tap = FALSE` omitted; unknown arg errors; `vsi delete` renders `vsi delete path`. `devtools::test(filter = "job")` green.

### Task 2.4 -- Guardrails
- **Depends on**: 1.1, 1.3
- **Files in scope** -- create: `R/guardrails.R`, `tests/testthat/test-guardrails.R`.
- **Spec**: Internal `.usage_args(usage)` (concatenate the three buckets; do not call registry.R). Internal `.is_remote_path(x)`: TRUE for `^/vsi`, `^[a-z0-9+]+://`, `^GDAL:`; for `archive.zip!member` check the part before `!`. Internal `.effective_access(arg, args)`: `conditional_update` -> `update_in_place` when `args[[create_when_arg_present]]` is NULL, else `read_only`; `create_or_overwrite` -> `update_in_place` when any `update_when_arg_present` arg is TRUE. Exported `validate_access_intent(usage, args, allow_update = getOption("terriocli.allow_in_place", FALSE), overwrite = getOption("terriocli.allow_overwrite", FALSE), backup = getOption("terriocli.backup_on_write", FALSE))` (the blueprint name, now exported for agent frameworks): per dataset value (vectors elementwise): `read_only` local must exist; `create_or_overwrite` existing local -> error unless `overwrite` (message names `.overwrite = TRUE` / `options(terriocli.allow_overwrite = TRUE)`), remote -> warning; `update_in_place` and `destructive_fs` -> error unless `allow_update`, using the blueprint message verbatim ("Command 'terrio %s' mutates '%s' in-place (OF_UPDATE equivalent; idempotent = %s).\nPass `.allow_update = TRUE` or set `options(terriocli.allow_in_place = TRUE)` to permit in-place mutation."); `update_in_place` local target must exist. Signal classed conditions via `errorCondition(class = c("terriocli_in_place_error"|"terriocli_overwrite_error"|"terriocli_missing_input_error"))`. When `backup` and a permitted local in-place target: `.backup_targets(paths)` copies target + existing sidecars (`.ovr`, `.aux.xml`, `-wal`, `-shm`) to `<path>.bak-<YYYYmmddHHMMSS>` and returns backup paths. Return invisibly `list(ok = TRUE, backups = ...)`.
- **Anchors**: INITIAL_PROMPT.md lines 124-166 (`validate_access_intent` sketch).
- **Acceptance**: tests with `withr::local_tempdir()` + fixture spec: missing read-only input errors with class; existing output refused then allowed with `overwrite = TRUE`; update-raster refused, allowed with `allow_update = TRUE`; rename-layer without output refused, with output passes; convert `append = TRUE` on existing output requires allow_update; vsi delete gated; remote `s3://b/x.tif` skips existence; backup creates copies. `devtools::test(filter = "guardrails")` green.

### Task 3.1 -- terrio_run (execution, dry-run, results)
- **Depends on**: 2.2, 2.3, 2.4
- **Files in scope** -- create: `R/run.R`, `tests/testthat/test-run.R`.
- **Spec**: Exported generic `terrio_run(x, ..., .allow_update = getOption("terriocli.allow_in_place", FALSE), .overwrite = getOption("terriocli.allow_overwrite", FALSE), .backup = getOption("terriocli.backup_on_write", FALSE), dry_run = FALSE, echo = FALSE)` with method `terrio_run.terrio_job` (pipeline method arrives in 4.2). Steps: check required args; `validate_access_intent()`; render tokens; if `dry_run` return a `terrio_result` with `status = NA` and the command line (no binary needed); else `processx::run(terrio_bin(), tokens, error_on_status = FALSE, echo = echo)`; non-zero -> error with stderr tail (classed `terriocli_run_error`). `terrio_result` = list(command_line, status, stdout, stderr, outputs (paths of create/update args), backups, json = parsed stdout when the job has `json = TRUE`). `print.terrio_result`. Before the first non-dry-run execution per binary path per session, call `terrio_check_version()` (D-03; cache in the package env). Internal `.default_output_path(usage, input, dir)` (extension by output geo_type: raster `tif`, vector `gpkg`, pointcloud `laz`, else the input's extension) lives here for 4.2/4.4.
- **Anchors**: gdalcli `R/core-gdal_run.R:82-256` (`gdal_job_run`, `.serialize_gdal_job`).
- **Acceptance**: unit tests with mocked `processx::run` / `terrio_bin` (dry-run needs neither); integration tests (`skip_if_no_terrio()`, `withr::local_envvar` not needed -- TERRIO_BIN set by caller): `info` with `json = TRUE` on `system.file("extdata/sample_clay_content.tif", ...)` returns `json$type == "raster"`; `translate` to tempfile twice -> second errors with overwrite class, succeeds with `.overwrite = TRUE`. Job objects are built with `new_terrio_job()` against a registry pointed at `fixture_spec()` (which includes `translate`). `devtools::test(filter = "run")` green.

### Task 3.2 -- terrio_install (release, cargo, pip)
- **Depends on**: 2.2
- **Files in scope** -- create: `R/install.R`, `tests/testthat/test-install.R`.
- **Spec**: Exported `terrio_install(version = "latest", method = c("release", "cargo", "pip"), ref = NULL, dest = .terrio_cache_dir(), force = FALSE)`. `release`: resolve "latest" via `jsonlite::fromJSON("https://api.github.com/repos/opengeos/terrio/releases/latest")$tag_name`; `.terrio_triple(sysinfo = .sys_info())` (`.sys_info()` wraps `Sys.info()`) (Linux x86_64/aarch64 -> `-unknown-linux-musl`; Darwin x86_64/arm64 -> `-apple-darwin` (arm64 -> aarch64); Windows -> `-pc-windows-msvc`, `.zip`); download asset + `.sha256` via internal `.download(url, dest)` (wraps `utils::download.file(mode = "wb")`), verify with `digest::digest(file = , algo = "sha256")` (error on mismatch, delete file), extract via internal `.extract(archive, exdir)` (wraps `utils::untar`/`unzip`) to tempdir, copy `terrio[.exe]` to `dest/bin/` (chmod 0755) and `LICENSE`, `NOTICE`, `LICENSE-THIRD-PARTY.md` to `dest/licenses/` (D-11). `cargo`: `processx::run("cargo", c("install", "--git", "https://github.com/opengeos/terrio", if (!is.null(ref)) c("--rev", ref) else if (version != "latest") c("--tag", paste0("v", version)), "--root", dest, "terrio-cli"))`. `pip`: `reticulate::virtualenv_create(file.path(dest, "venv"))`, `reticulate::virtualenv_install(env, if (version == "latest") "terrio" else paste0("terrio==", version))`, the console script lands at `venv/bin/terrio` (`venv/Scripts/terrio.exe` on Windows); do not copy it (it is a Python entry point). Instead set `options(terriocli.terrio_bin = <that path>)` for the session and message the user how to persist it (`.Rprofile` or `TERRIO_BIN`). Skip if installed binary exists unless `force`. Returns path invisibly; message with version. Never runs at load.
- **Anchors**: §3 release asset names; `planning/ref2/help-48844b1/_root.txt` not needed.
- **Acceptance**: unit tests only (no network): mock the internal `.download`, `.extract`, `.sys_info` wrappers and `processx::run` / `reticulate::*` (`local_mocked_bindings(.package = ...)` for the latter); assert triple mapping for 6 platforms by passing `sysinfo` lists, sha mismatch errors and cleans up, cargo args contain `--rev <ref>`, licenses copied (fake tarball built in test with `utils::tar`). `devtools::test(filter = "install")` green.

### Task 3.3 -- Overrides merge + spec build script
- **Depends on**: 2.1
- **Files in scope** -- create: `R/spec_overrides.R`, `build/build_specs.R`, `tests/testthat/test-spec_overrides.R`.
- **Spec**: Internal `.apply_overrides(usage, ov)` per §4: replace positionals when `ov$positionals` given (keeping parsed descriptions by order where available), patch named args (`geo_type`, `access_mode`, `create_when_arg_present`, `update_when_arg_present`, `repeatable`), set `family` + `semantics`, recompute `type` (dataset geo_types -> `"dataset"`), re-bucket all args by access_mode. Internal `.validate_usage(usage)`: enums valid, positions contiguous from 0, `conditional_update` has `create_when_arg_present` naming an existing arg, `mutates_in_place` TRUE iff any arg is update_in_place/conditional_update/destructive_fs or has `update_when_arg_present` (warn-only for the last), `read_only` TRUE implies no output/update args. `build/build_specs.R`: `devtools::load_all()`; bin = `Sys.getenv("TERRIO_BIN")`; walk `_root` commands, recursing into groups; drop `help`, `mcp`; parse each `--help`; load `build/access_overrides.json`; **error listing every non-group command missing from overrides** and every override key not in terrio; apply + validate; write `inst/specs/terrio_usage.json` (`jsonlite::write_json(auto_unbox = TRUE, pretty = TRUE, null = "null")`) with meta (`terrio_version` from `--version`, `terrio_commit` from env `TERRIO_COMMIT`, default "unknown"; `source = "help-parse"`; date). Do not run the build script against the full overrides in this task (3.4 lands in parallel). Keep merge/validate logic in `R/spec_overrides.R` (shipped, testable under R CMD check); `build/` is excluded by `.Rbuildignore`, so no test may source anything under `build/`.
- **Anchors**: §4; gdalcli `build/generate_gdal_api.R` (grep `write_json\|load_all` only).
- **Acceptance**: unit tests on fixture help + an inline overrides list: warp positionals replaced into input(repeatable)/output; rename-layer input becomes conditional_update in input_output_arguments; validation catches a bad enum and a dangling create_when_arg_present. `Rscript -e 'parse(file = "build/build_specs.R")'` OK. `devtools::test(filter = "spec_overrides")` green.

### Task 3.4 -- Access overrides data (classification of every command)
- **Depends on**: 1.3 (contract), 2.1 (parser arg names)
- **Files in scope** -- create: `build/access_overrides.json`. Scratch: `.development/`.
- **Spec**: One entry per non-group command key at 48844b1 (all top-level except `filter`, `vsi`, `lineref` (groups), `help`, `mcp`; plus every `filter <sub>`, `vsi <sub>`, `lineref <sub>`) -- derive the list from `planning/ref2/help-48844b1/` file names (`<group>-<sub>.txt` -> `"<group> <sub>"`). Each: `family`, `semantics`, dataset arg `access_mode` + `geo_type`, and `positionals` replacement wherever usage has combined/variadic positionals (warp, mosaic, dem, and any `<PATHS>...`-style). Rules: a command is `read_only: true` only if its usage has no output positional/flag (candidates: `info`, `mdinfo`, `formats`, `crs`, `compare`, `pixel-info`, `validate-cog`, `vsi list`, `identify`; confirm each in its help). `is-valid` writes `<OUTPUT>`, so it is not read-only. New-output commands: inputs read_only, output create_or_overwrite, `idempotent: true` unless output depends on randomness/time (check help for `--seed`/sampling), `pipeline_streamable: true` only for single-input -> single-output raster/vector transforms. Vector commands with `--append`/`--overwrite`: output gets `update_when_arg_present: ["append","overwrite"]` (names as parsed: long flag without dashes) and `idempotent: false` (append duplicates). In-place set (§3): `edit-raster` input update_in_place idempotent true; `update-raster` output update_in_place idempotent true; `update` output update_in_place idempotent false for append-only/merge (mark false); `overviews` input update_in_place idempotent true; `rename-layer`/`edit` input conditional_update `create_when_arg_present: "output"`, rename-layer idempotent false, edit true; `clean-collar`/`nearblack` input conditional_update on `output`; `vsi delete` path destructive_fs idempotent true; `vsi move` source destructive_fs idempotent false; `vsi copy`/`sync` target create_or_overwrite. Arg names in `args`/`positionals` must equal parser names (long flag, `-`->`_`; positionals lower-cased metavar). Add `"_comment"` strings sparingly where a call was ambiguous.
- **Anchors**: `ls planning/ref2/help-48844b1/`; `grep -l -E "^\s+--(append|overwrite)" planning/ref2/help-48844b1/*.txt`; `grep -n "Usage:" planning/ref2/help-48844b1/*.txt`.
- **Acceptance**: `Rscript -e 'x <- jsonlite::read_json("build/access_overrides.json"); f <- sub("\\.txt$","",list.files("planning/ref2/help-48844b1")); f <- setdiff(f, c("_root","help","mcp","filter","vsi","lineref")); k <- sub("^(filter|vsi|lineref)-", "\\1 ", f); miss <- setdiff(k, names(x)); extra <- setdiff(setdiff(names(x), "_comment"), k); stopifnot(!length(miss), !length(extra)); m <- unlist(lapply(x, function(e) c(sapply(e$positionals, `[[`, "access_mode"), sapply(e$args, `[[`, "access_mode")))); stopifnot(all(m %in% c("none","read_only","create_or_overwrite","update_in_place","conditional_update","destructive_fs")))'` succeeds. Orchestrator spot-checks the in-place set against §3.

### Task 4.1 -- Build `inst/specs/terrio_usage.json`
- **Depends on**: 3.3, 3.4
- **Files in scope** -- create: `inst/specs/terrio_usage.json`; may edit: `build/access_overrides.json` (fix name mismatches only). Must not edit `R/`.
- **Spec**: Run `TERRIO_BIN=$PWD/.development/bin/terrio TERRIO_COMMIT=48844b1 make spec`. Fix override-name mismatches reported by the build (never change semantics without listing the change in the report). Spot-check: `rename-layer` input is `conditional_update`; `warp` output in `output_arguments`; `vsi delete` path `destructive_fs`; command count = `length(setdiff(names(overrides), "_comment")) + 3` groups.
- **Anchors**: build script error output.
- **Acceptance**: `Rscript -e 's <- jsonlite::read_json("inst/specs/terrio_usage.json"); stopifnot(s$terrio_commit == "48844b1", s$commands[["rename-layer"]]$input_output_arguments[[1]]$access_mode == "conditional_update", s$commands[["vsi delete"]]$semantics$mutates_in_place)'`. (Orchestrator confirms the full suite stays green at wave end.)

### Task 4.2 -- Lazy pipeline
- **Depends on**: 3.1
- **Files in scope** -- create: `R/pipeline.R`, `tests/testthat/test-pipeline.R`.
- **Spec**: Internal `.terrio_call(command, args)`: if the first positional arg value inherits `terrio_job`/`terrio_pipeline`, build/extend a pipeline (previous step's primary output feeds this step's first positional input) else `new_terrio_job()`. Exported `terrio_pipeline(...)` (jobs) with the blueprint check: any non-final step with `semantics$mutates_in_place` -> error "Step %d ('%s') mutates in-place and cannot be an intermediate pipeline node." Class `c("terrio_pipeline")`. `terrio_run.terrio_pipeline(...)`: for steps lacking an output, assign deterministic paths `file.path(tempdir(), "terriocli", <digest of command lines>, sprintf("step%02d_%s.%s", i, cmd, ext))` (extension from `.default_output_path()` in run.R); run each step via `terrio_run.terrio_job` passing the guard flags; return list of results (last one first-class: class `terrio_result`, with `steps` attribute). `print.terrio_pipeline`, `terrio_command_line.terrio_pipeline` -> one line per step joined with `" &&\n"` (shell render).
- **Anchors**: gdalcli `R/core-gdal_pipeline.R` (`new_gdal_pipeline` :41, `render_gdal_pipeline` :685, `render_shell_script` :826); `R/core-gdal_job.R:456` (`.build_pipeline_from_jobs`); INITIAL_PROMPT.md lines 170-189.
- **Acceptance**: fixture-spec tests (`translate` comes from `fixture_spec()`): warp-job |> translate-job wiring sets intermediate output; update-raster mid-chain errors with the verbatim message; dry_run pipeline returns command lines without binary; integration (skip_if_no_terrio): warp sample tif to EPSG:4326 then translate `--ot Float32` produces final file. `devtools::test(filter = "pipeline")` green.

### Task 4.3 -- Agent tool schemas (MCP + OpenAI)
- **Depends on**: 2.3 (registry), 4.1 not required (tests use fixtures)
- **Files in scope** -- create: `R/mcp_schema.R`, `tests/testthat/test-mcp_schema.R`.
- **Spec**: Exported `terrio_tool_schema(command, provider = c("mcp", "openai"))`: name `paste0("terrio_", gsub("[- ]", "_", command))`; description from spec; properties per arg: JSON type (`integer`; `real` -> `number`; `boolean`; else `string`), `nargs > 1` or repeatable -> `array` (`minItems`/`maxItems` when bounded), `enum` from choices, `default`, `description`, `x-access-mode`, `x-geo-type`; `required`. MCP form: `list(name, description, inputSchema, annotations = list(readOnlyHint = semantics$read_only, destructiveHint = semantics$mutates_in_place, idempotentHint = semantics$idempotent, openWorldHint = TRUE))` (openWorldHint matches terrio's own MCP tools). OpenAI form: `list(type = "function", name, description, parameters = inputSchema)` with annotations folded into description suffix ("Mutates datasets in place." / "Not idempotent."). Exported `terrio_tool_schemas(provider, commands = NULL)` (all non-group commands) and `write_tool_schemas(path, provider)` (`jsonlite::write_json(auto_unbox = TRUE, pretty = TRUE)`).
- **Anchors**: INITIAL_PROMPT.md lines 211-240 (blueprint sketch); `planning/ref2/mcp_tools_list_48844b1.json` (first tool, for MCP field names).
- **Acceptance**: fixture tests: `rename-layer` -> destructiveHint TRUE, idempotentHint FALSE; `info` -> readOnlyHint TRUE; `warp` `tr` -> array of 2 numbers; output JSON round-trips through `jsonlite::toJSON(auto_unbox = TRUE)` without error. `devtools::test(filter = "mcp_schema")` green.

### Task 4.4 -- terra / sf file handoff
- **Depends on**: 3.1
- **Files in scope** -- create: `R/interop.R`, `tests/testthat/test-interop.R`.
- **Spec**: Exported generics `as_terra(x, ...)` and `as_sf(x, ...)` with methods for `terrio_result` (use `outputs`), `terrio_job` (run first via `terrio_run(x, ...)`; if the job's output arg is empty, set `.default_output_path()` from run.R before running), `character` (path), and a `default` method that calls `terrio_run(x, ...)` and recurses on its result -- this covers pipelines once 4.2 lands without referencing pipeline code. `as_terra`: raster geo_type or `.tif/.vrt/.nc` -> `terra::rast()`, vector -> `terra::vect()`; `as_sf`: `sf::st_read(quiet = TRUE)`, error for rasters. `requireNamespace()` checks with clear errors (Suggests). Jobs are passed already-constructed; no wrapper functions needed.
- **Anchors**: none in gdalcli (new); `R/run.R` `terrio_result` fields.
- **Acceptance**: tests: character path methods on sample data (`skip_if_not_installed("terra")`/`"sf"`); job method under `skip_if_no_terrio()` with the `translate` fixture from `fixture_spec()` -> `terra::SpatRaster`; `as_sf` on a raster errors. `devtools::test(filter = "interop")` green.

### Task 5.1 -- Wrapper generator + generated wrappers
- **Depends on**: 4.1, 4.2
- **Files in scope** -- create: `R/generate.R` (internal generator core, ships with the package so tests run under R CMD check), `build/generate_wrappers.R` (thin script: `devtools::load_all(); .generate_wrappers("inst/specs/terrio_usage.json", "R")`), `tests/testthat/test-generate_wrappers.R`, `R/terrio_*.R` (generated output only). Must not hand-edit generated files or touch core `R/` files.
- **Spec**: `R/generate.R` defines internal `.generate_wrappers(spec_path, out_dir)`; `build/generate_wrappers.R` calls it to regenerate into `R/` (deleting stale `R/terrio_*.R` that carry the AUTO-GENERATED header first). One file per non-group command (skip `help`, `mcp`), name `terrio_<cmd with "-"/" " -> "_">`. Header: `# AUTO-GENERATED by build/generate_wrappers.R from inst/specs/terrio_usage.json (terrio <version> @ <commit>). Do not edit.` Roxygen: `@title` first sentence of description; `@description` full + "Access: ..." line summarizing dataset args' access modes + "Idempotent: yes/no"; `@param` per arg (description, type, default, choices, `access_mode`), escaped per §5; `@return` A [terrio_job] (or pipeline when piped); `@family terrio_<family>`; `@seealso [terrio_run()]`; `@export`. Formals: positionals in order, then options; value args default `NULL`, booleans `FALSE`. Body: collect non-missing args (`missing()` pattern) then `.terrio_call("<key>", args)`. Exclude formals whose name would clash (`...` not used).
- **Anchors**: gdalcli `R/gdal_raster_reproject.R` lines 1-6, 44-140; `build/generate_gdal_api.R` (grep `writeLines\|roxygen\|@param` only).
- **Acceptance**: tests run `.generate_wrappers(<fixture spec json in tempdir>, tempdir)` and `parse()` every file; rename-layer file contains `conditional_update` and `@export`; `[default` text escaped. Then `Rscript build/generate_wrappers.R` writes ~100 files; `Rscript -e 'devtools::load_all(); j <- terrio_warp("a.tif", "b.tif", t_srs = "EPSG:4326"); stopifnot(inherits(j, "terrio_job"))'` (use the formal names actually generated for warp's positionals). Orchestrator runs `devtools::document()` and `R CMD check --no-manual` (0 errors/warnings).

### Task 5.2 -- `.gdalg.json` export + terrio->gdal step map
- **Depends on**: 4.2
- **Files in scope** -- create: `R/gdalg.R`, `inst/specs/gdal_step_map.json`, `tests/testthat/test-gdalg.R`.
- **Spec**: `gdal_step_map.json`: `{ "<terrio key>": {"pipeline": "raster"|"vector", "gdal_step": "reproject", "args": {"<terrio arg name>": "--<gdal flag>" | null (drop) }, "notes": "..."} }`, seeded from `planning/ref2/terrio_issue_289.md` for commands that are GDAL 3.11 pipeline steps: raster (warp->reproject, translate subset: `ot`->set-type, `b`->select, `outsize`->resize, `projwin`->clip; calc, dem modes->hillshade/slope/aspect/roughness/tpi/tri, sieve, fill-nodata, reclassify, unscale, nodata-to-alpha), vector (convert reproject/filter/select, buffer, make-valid, singlepart->explode-collections, sql). Verify step names and flags against GDAL 3.11 (`gdal raster pipeline --help`, `gdal vector pipeline --help`, `gdal raster reproject --help`); unmapped args -> error. Exported `as_gdalg_json(pipeline, file = NULL)` (blueprint name): all steps must share one pipeline type and be mapped (else classed error naming the step/arg); `command_line = "gdal <type> pipeline read <input> ! <step args> ! ..."` (no write step; streamed), `list(type = "gdal_streamed_alg", command_line = ..., relative_paths_relative_to_this_file = FALSE)`; write when `file` given; return JSON string invisibly. Accepts a single `terrio_job` too.
- **Anchors**: gdalcli `R/core-gdalg-transpiler.R` (`.job_to_rfc104_step` :143, `.pipeline_to_rfc104_command` :222, `.pipeline_to_gdalg_spec` :277), `R/core-gdalg-io.R:71`; INITIAL_PROMPT.md lines 191-207.
- **Acceptance**: fixture tests (jobs built with `new_terrio_job()` against `fixture_spec()` -- generated wrappers land in the same wave and must not be used) for command_line strings and the unmapped-step error; integration (`skip_if(!nzchar(Sys.which("gdal")))`): export warp(EPSG:4326) of the sample tif to `x.gdalg.json` and `processx::run("gdal", c("raster", "info", "x.gdalg.json"))` exits 0. `devtools::test(filter = "gdalg")` green.

### Task 6.1 -- End-to-end integration tests
- **Depends on**: 5.1, 5.2
- **Files in scope** -- create: `tests/testthat/test-integration.R`.
- **Spec**: Using generated wrappers + real spec + `skip_if_no_terrio()`, sample data copied into `withr::local_tempdir()`: (1) `terrio_info(json = TRUE)`; (2) `terrio_warp` -> `terrio_translate` pipeline; (3) `terrio_rename_layer` on a gpkg copy with explicit `input_layer = "sample_mapunit_polygons"` and no output: refused, then succeeds with `.allow_update = TRUE`, second identical run errors (old layer gone) (non-idempotent, documented); (4) `terrio_edit_raster(nodata = ...)` gated + `.backup = TRUE` creates backup; (5) overwrite refusal on repeated `terrio_convert`; (6) `terrio_tool_schema("update-raster")` annotations; (7) `as_gdalg_json` of the pipeline from (2); (8) `terrio_check_version()` no warning against the spec. Use the parameter names the generator actually produced (read the generated files' formals, do not guess).
- **Anchors**: `R/terrio_rename_layer.R`, `R/terrio_edit_raster.R`, `R/terrio_warp.R` formals.
- **Acceptance**: `TERRIO_BIN=$PWD/.development/bin/terrio Rscript -e 'devtools::test(filter = "integration")'` green with 0 skips.

### Task 6.2 -- README, NEWS, package doc
- **Depends on**: 5.1, 5.2
- **Files in scope** -- create: `README.Rmd`, `README.md`, `NEWS.md`; edit: `R/terriocli-package.R`.
- **Spec**: README: what/why (no C deps, mutation safety, gdalcli lineage), install (`terrio_install()` three methods), quick start (lazy job, `terrio_run`, dry-run), pipeline + `as_gdalg_json`, guardrails table (access modes, options, `.allow_update`/`.overwrite`/`.backup`), agent schemas, terra/sf handoff, terrio version pin (the spec's `terrio_version` @ 48844b1) and the upstream proposal link (https://github.com/opengeos/terrio/issues/386), license/attribution. Render README.md with `rmarkdown::render("README.Rmd", output_format = "github_document")` -- chunks `eval = FALSE` unless they need no binary. NEWS: `# terriocli 0.0.0.9000` bullets. Package doc: options list (`terriocli.terrio_bin`, `terriocli.spec_path`, `terriocli.allow_in_place`, `terriocli.allow_overwrite`, `terriocli.backup_on_write`).
- **Anchors**: gdalcli `README.Rmd` headings (grep `^#`).
- **Acceptance**: README.md exists and renders; `grep -c "allow_in_place" README.md` >= 1; orchestrator `R CMD check --no-manual` 0 errors/0 warnings.
