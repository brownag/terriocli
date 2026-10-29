# STATE 1 -- terriocli orchestration

Resume point for orchestration 1. Plan: `EXECUTION_PLAN_1.md`. Worker prompt: `PROMPT_TEMPLATE_1.md`.
Work branch: `feat/terriocli-core` (created in P1).

## Baseline (record before wave 1)

- [x] P1 git: branch `feat/terriocli-core` created from `master` @ 241e8e1 (repo already had planning commits; no `main` branch)
- [x] P2 pinned binary: `.development/bin/terrio --version` -> `terrio 0.5.0` (main @ 48844b1, re-pinned from 661ca01 2026-10-29, D-03); `rename-layer --help` OK. Help recaptured to `planning/ref2/help-48844b1/` (130 files), MCP list to `planning/ref2/mcp_tools_list_48844b1.json` (77 tools); only change vs 661ca01 is the read-only `identify` command
- [x] P3 `withr` 3.0.3 available
- Toolchain (recon 2026-10-28): R 4.6.1; GDAL 3.11.4 (`gdal` on PATH); cargo on PATH;
  processx, jsonlite, digest, testthat, terra, sf, reticulate, devtools, roxygen2 installed
- Suites: none exist (empty repo) -- the baseline is "no tests"; from wave 1 on, `devtools::test()` must stay fully green
- R CMD check: n/a until wave 2

## Wave board

| Task | Title | Wave | Depends on | Status |
| --- | --- | --- | --- | --- |
| 1.1 | Package scaffold | 1 | P1-P3 | done (39f1d23) |
| 1.2 | Upstream proposal draft | 1 | P1 | dropped (D-15, opengeos/terrio#386) |
| 1.3 | Spec contract doc + test fixtures | 1 | P1 | done (4001533) |
| 2.1 | clap help parser | 2 | 1.1, 1.3 | done (d2c5cb9) |
| 2.2 | Binary locate + version check | 2 | 1.1 | done (92fad99, fix 5eefb58) |
| 2.3 | Registry, terrio_job, CLI rendering | 2 | 1.1, 1.3 | done (9e3b529) |
| 2.4 | Guardrails | 2 | 1.1, 1.3 | done (87fe23d) |
| 3.1 | terrio_run | 3 | 2.2, 2.3, 2.4 | done (1eacbe5) |
| 3.2 | terrio_install | 3 | 2.2 | done (cf6f088) |
| 3.3 | Overrides merge + spec build script | 3 | 2.1 | done (a23d624) |
| 3.4 | Access overrides data | 3 | 1.3, 2.1 | done (c708d9f) |
| 4.1 | Build terrio_usage.json | 4 | 3.3, 3.4 | pending |
| 4.2 | Lazy pipeline | 4 | 3.1 | pending |
| 4.3 | Agent tool schemas | 4 | 2.3 | pending |
| 4.4 | terra/sf file handoff | 4 | 3.1 | pending |
| 5.1 | Wrapper generator + generated wrappers | 5 | 4.1, 4.2 | pending |
| 5.2 | .gdalg.json export + step map | 5 | 4.2 | pending |
| 6.1 | End-to-end integration tests | 6 | 5.1, 5.2 | pending |
| 6.2 | README, NEWS, package doc | 6 | 5.1, 5.2 | pending |

Wave status: W1 done · W2 done · W3 done · W4 pending · W5 pending · W6 pending

## Wave-end verification log

<!-- per wave: full test counts, R CMD check result (errors/warnings/notes), commit SHAs -->

- **W1** (2026-10-29): `TERRIO_BIN=$PWD/.development/bin/terrio Rscript -e 'devtools::test()'` -> FAIL 0 / WARN 0 / SKIP 0 / PASS 4. `R CMD build .` OK (R CMD check starts at W2). Commits: b920306 (plan re-pin), 39f1d23 (1.1), 4001533 (1.3). 1.2 dropped (D-15).
- **W2** (2026-10-29): `devtools::test()` with TERRIO_BIN -> FAIL 0 / WARN 0 / SKIP 0 / PASS 271. `R CMD check --no-manual`: 0 errors, 0 warnings, 1 NOTE (Imports `digest`, `utils` not yet used; 3.2 uses both). First check had a WARNING for the non-standard `License:` (inherited from gdalcli); fixed by orchestrator: `License: MIT + file LICENSE`, `Copyright:` field, COPYRIGHTS moved to `inst/COPYRIGHTS` (D-11 amended). Commits: 92fad99 (2.2), 9e3b529 (2.3), 5eefb58 (2.2/2.3 integration fix), 87fe23d (2.4), d2c5cb9 (2.1), plus license fix.
- **W3** (2026-10-29): `devtools::test()` with TERRIO_BIN -> FAIL 0 / WARN 0 / SKIP 0 / PASS 415. `R CMD check --no-manual`: Status OK (0/0/0). Trial `make spec` (TERRIO_COMMIT=48844b1) on the merged code: 128 entries (125 + 3 groups), in-place set matches §3; output not committed (4.1's deliverable). Commits: 1eacbe5 (3.1), cf6f088 (3.2), a23d624 (3.3), c708d9f (3.4).

## Task reports

<!-- Workers append `## <id>` sections here (<= 15 lines each). -->

## 1.1

- Status: done, commit 39f1d23. Targeted test `devtools::test(filter = "scaffold")`: FAIL 0 / SKIP 0 / PASS 4 (re-run by orchestrator). `R CMD build .` OK; tarball excludes planning/docs/build/.claude/.development.
- Files: DESCRIPTION, LICENSE, LICENSE.md, COPYRIGHTS, .gitignore, .Rbuildignore, Makefile, AGENTS.md (45 lines), R/terriocli-package.R, tests/testthat.R, tests/testthat/{helper-terrio.R,test-scaffold.R}, inst/extdata/{sample_clay_content.tif,sample_mapunit_polygons.gpkg} (identical to gdalcli). Orchestrator ran `devtools::document()` -> NAMESPACE, man/terriocli-package.Rd.
- Deviations: `.claude/` in .gitignore and `^\.claude$` in .Rbuildignore (agent worktrees live there; approved).
- Gotchas: `skip_if_no_terrio()` lives in tests/testthat/helper-terrio.R and checks only `TERRIO_BIN`. Expect "Imports not imported from" NOTEs until core files use processx/jsonlite/digest. `make spec`/`make regen` fail until build/ scripts land (W3/W5).
- Worktrees: gitignored `planning/ref2/` and `.development/` are absent in worker worktrees; prompts must give absolute paths into the main checkout.

## 1.3

- Status: done, commit 4001533. Acceptance re-run by orchestrator: `source(helper-specs.R)` + stopifnot OK (7 commands, rename-layer idempotent FALSE); `cmp` loop vs `planning/ref2/help-48844b1/` prints nothing.
- Files: docs/spec-format.md (127 lines, pin 48844b1); tests/testthat/helper-specs.R (`.fx_arg()`, `.fx_command()` buckets args by access_mode, `fixture_spec()`, `fixture_help()`); tests/testthat/fixtures/help/{warp,update-raster,rename-layer,edit-raster,info,dem,vsi-delete,convert,translate,_root}.txt.
- Decisions (orchestrator answers): families `info`=meta, `convert`=manage; `convert` semantics idempotent F, mutates_in_place F (mutation only via `update_when_arg_present`, resolved by guardrails), streamable T; `warp` streamable T; multi-token metavars space-joined ("XRES YRES"); subcommand `name` is the leaf ("delete"), key "vsi delete", `full_path` "terrio vsi delete".
- Gotchas: fixtures are post-override subsets (spec-named args + required positionals), not every help flag. Dataset args have `type: "dataset"`. `fixture_help()` returns lines (`readLines`), not one string. NULL fields are kept as list elements (as `read_json(simplifyVector = FALSE)` gives for JSON null).
- Deviations: none.

## 2.2

- Status: done, commit 92fad99. `devtools::test(filter = "binary")`: no TERRIO_BIN SKIP 1 / PASS 18; with TERRIO_BIN SKIP 0 / PASS 19.
- Files: R/binary.R (`.which`, `.terrio_state` version cache keyed by normalized path, `.terrio_cache_dir`, `.terrio_exe_name`, `.is_executable`; exported `terrio_bin()`, `terrio_version()`, `terrio_check_version()`); tests/testthat/test-binary.R (helpers `make_exe`, `mock_run` mocks `processx::run` with `.package = "processx"`).
- Behaviour: missing/non-executable candidates fall through; warning on major.minor mismatch either direction.
- Orchestrator integration fix 5eefb58: `terrio_check_version()` reads `.terrio_spec_meta()$terrio_version` inside `tryCatch` (was `exists()` guard, which errored once 2.3 landed and no spec is installed). Added a test that the spec version is the default minimum.
- Gotcha for 3.1: `terrio_check_version()` is silent when no spec loads (no `inst/specs/` until 4.1).

## 2.3

- Status: done, commit 9e3b529. `devtools::test(filter = "job")`: PASS 27.
- Files: R/registry.R (`.terriocli_state` cache keyed on `terriocli.spec_path`; `.terrio_registry()`, `.terrio_spec_meta()` -> `terrio_version`/`terrio_commit`/`source`; `.all_args()`; exported `terrio_spec()`, `terrio_commands()`); R/job.R (`new_terrio_job()`, `.missing_required()`, `.format_values()`, `.arg_tokens()`, `.render_cli_tokens()`, `.quote_token()`, generic `terrio_command_line()` + `.terrio_job` method, `print.terrio_job`).
- Gotchas: `.render_cli_tokens()` returns command words without `terrio` (4.2 reuses). Required args are checked at render, not construction. Options render with the spec `flag` (long form). `nargs > 1` length mismatch errors. Numbers render per element without scientific notation. Test helper `.local_fixture_spec()` in test-job.R writes `fixture_spec()` to a tempfile and sets the option (copy the pattern; it is not in a helper file).

## 2.4

- Status: done, commit 87fe23d. `devtools::test(filter = "guardrails")`: PASS 33.
- Files: R/guardrails.R (`.usage_args`, `.local_part`, `.is_remote_path`, `.effective_access(arg, args, value)`, `.free_backup_name`, `.backup_targets`; exported `validate_access_intent(usage, args, allow_update, overwrite, backup)`); tests/testthat/test-guardrails.R.
- Orchestrator revisions: backups never overwrite (`-1`, `-2` suffixes); an update flag (`append`/`overwrite`) on `create_or_overwrite` means in-place only when the target exists locally or is remote, so `convert --append new.gpkg` creates.
- Gotchas: message uses the command key (`full_path` minus `terrio `). Classed conditions: `terriocli_in_place_error`, `terriocli_overwrite_error`, `terriocli_missing_input_error` (also for a missing in-place target). Remote outputs warn. Backups only for local in-place targets, after all checks pass. `file://` counts as remote.

## 2.1

- Status: done, commit d2c5cb9. `devtools::test(filter = "spec_parse")`: PASS 187 (no binary).
- Files: R/spec_parse.R (371 lines: `.parse_terrio_help(text, path)`, `.list_subcommands(text)`; base R); tests/testthat/test-spec_parse.R.
- Orchestrator revision: every options section is parsed (`Options:` first, then `Point cloud options:` (44 files) and `Vector options:` (1) in file order). Without it 787 option lines were dropped.
- Smoke (orchestrator re-checked): 130/130 captures parse; 1969 args; no duplicate names or flags within a command (the `make.unique` fallback never fires).
- Deviation (accepted): short-only options (`-x <X>`, `lineref get-pos`) parse with flag `-x`.
- Gotchas for 3.3/3.4: `path` arg is the space-separated command key (`"vsi delete"`); `name` = last word, `full_path` = `terrio <path>`. All args land in `input_arguments`; overrides re-bucket. Positionals get access_mode `read_only`, options `none`; semantics placeholders (idempotent NA). Combined positionals: warp `<PATHS> <PATHS>...` -> one `paths` (repeatable, min_count 2); `<INPUT... OUTPUT>` (concat, gti-create, raster-index, vector-index) -> `input_output`; dem `<MODE> <INPUT> <OUTPUT>...` -> mode, input, output (repeatable); pansharpen 3x `<PATHS>`; pixel-info `[X Y]...`; overviews `[FACTORS]...`; identify `<INPUTS>...`. Bare Usage options are `required`. Option `repeatable` always FALSE (overrides set it, e.g. info `layer`). `default_value` is the help string; `type` integer/real only when the default parses so. Empty positional descriptions: dem `output`, viewshed `output`.

## 3.1

- Status: done, commit 1eacbe5. `devtools::test(filter = "run")`: no binary SKIP 2 / PASS 43; with TERRIO_BIN PASS 47.
- Files: R/run.R (`terrio_run()` generic + `.terrio_job` method, `print.terrio_result`, `.default_output_path()`, `.terrio_run_state`, `.check_version_once()`, `.job_outputs()`, `.new_terrio_result()`); tests/testthat/test-run.R.
- Behaviour: render (required args) -> `validate_access_intent()` -> dry run returns status NA without touching the binary (validation still runs, backups off) -> version check once per binary path -> `processx::run`. Non-zero exit: `terriocli_run_error` (fields status, stderr, command_line; message has stderr tail and backup paths). `json` parsed (simplifyVector = FALSE) when `args$json` is TRUE.
- Orchestrator revision: `.default_output_path(usage, input, dir)` = `<input stem>_<usage$name, -/space -> _>.<ext>`, ext from first output geo_type (raster_dataset tif, vector_dataset gpkg, pointcloud_dataset laz, else input ext); never equals the input.
- Gotchas: `outputs` = set dataset args in output + input_output buckets. Mock helpers in test-run.R need `.env` when defined in a helper function.

## 3.2

- Status: done, commit cf6f088. `devtools::test(filter = "install")`: PASS 44 (no network, no binary).
- Files: R/install.R (`.sys_info`, `.download(url, destfile)`, `.extract`, `.terrio_triple` (6 targets incl. Windows ARM64), `.latest_version`, `.verify_sha256`, `.install_release`/`.install_cargo`/`.install_pip` -> `list(path, version)`, `.pip_bin_path`, `.use_pip_bin`; exported `terrio_install()`); tests/testthat/test-install.R.
- Behaviour: release verified by sha256 in a per-call tempdir before touching `dest`; licenses to `dest/licenses/`. Leading `v` stripped; `ref` with non-cargo warns; existing binary kept unless `force`; pip sets `options(terriocli.terrio_bin)` for the session and messages how to persist it.

## 3.3

- Status: done, commit a23d624. `devtools::test(filter = "spec_overrides")`: PASS 53.
- Files: R/spec_overrides.R (`.apply_overrides`, `.validate_usage`, `.check_override_keys`, `.bucket_args`, `.blank_arg`, `.patch_arg`); build/build_specs.R; tests/testthat/test-spec_overrides.R.
- Orchestrator rulings: unlisted positionals keep parser `read_only` (fails closed), unlisted options `none`; `path` is a dataset geo_type; unknown `update_when_arg_present` target errors; `mutates_in_place` FALSE with a strong basis errors, TRUE with no basis errors, weak basis only (update_when_arg_present) accepts either silently (D-08 / convert decision); group parents get `family: null`, no args, no validation.
- Gotchas: `positionals` override replaces all parsed positionals and inherits unspecified fields by slot index; `.patch_arg` errors on non-Arg fields (so `_comment` only at command level). Option `tr` stays type `string` (no numeric default).

## 3.4

- Status: done, commit c708d9f. Spec acceptance command passes; worker checks (`.development/overrides-gen/check_overrides.R`, untracked) pass; orchestrator trial build on merged 3.3 code: 128 entries, no validation errors.
- Files: build/access_overrides.json (125 entries). Generator scripts kept untracked in `.development/overrides-gen/`.
- Classification (orchestrator answers): vector `--append/--overwrite` outputs -> `update_when_arg_present` ["append","overwrite"] (layer-level overwrite keeps the file = in-place); `create` -> ["overwrite","update"]; dem `mode` none, `input` read_only repeatable max 2 (DEM + color file), `output` single; non-dataset positionals `none` (crs `crs`/`coords`, dem `mode`, overviews `factors`, pixel-info `xy`, vector-grid `algorithm`); `enhance --config` none; `calc --outfile`, `xyz [OUTPUT]`, `pixel-info -o` create_or_overwrite.
- Read-only (11): info, mdinfo, mdread, formats, crs, compare, validate-cog, identify, vsi list, lineref get-pos, lineref get-coord.
- In-place: edit-raster/overviews input, update-raster/update output update_in_place; rename-layer, edit, clean-collar, nearblack input conditional_update (cw=output); vsi delete path, vsi move source destructive_fs; vsi copy/sync destination create_or_overwrite.

