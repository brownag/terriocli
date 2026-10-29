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
| 4.1 | Build terrio_usage.json | 4 | 3.3, 3.4 | done (b22441a, orchestrator) |
| 4.2 | Lazy pipeline | 4 | 3.1 | done (577777c) |
| 4.3 | Agent tool schemas | 4 | 2.3 | done (9b66d8c) |
| 4.4 | terra/sf file handoff | 4 | 3.1 | done (ac576c8) |
| 5.1 | Wrapper generator + generated wrappers | 5 | 4.1, 4.2 | done (080b295) |
| 5.2 | .gdalg.json export + step map | 5 | 4.2 | done (423c6ea) |
| 6.1 | End-to-end integration tests | 6 | 5.1, 5.2 | done (a82cc59) |
| 6.2 | README, NEWS, package doc | 6 | 5.1, 5.2 | done (30e4ce6) |

Wave status: W1 done · W2 done · W3 done · W4 done · W5 done · W6 done

## Wave-end verification log

<!-- per wave: full test counts, R CMD check result (errors/warnings/notes), commit SHAs -->

- **W1** (2026-10-29): `TERRIO_BIN=$PWD/.development/bin/terrio Rscript -e 'devtools::test()'` -> FAIL 0 / WARN 0 / SKIP 0 / PASS 4. `R CMD build .` OK (R CMD check starts at W2). Commits: b920306 (plan re-pin), 39f1d23 (1.1), 4001533 (1.3). 1.2 dropped (D-15).
- **W2** (2026-10-29): `devtools::test()` with TERRIO_BIN -> FAIL 0 / WARN 0 / SKIP 0 / PASS 271. `R CMD check --no-manual`: 0 errors, 0 warnings, 1 NOTE (Imports `digest`, `utils` not yet used; 3.2 uses both). First check had a WARNING for the non-standard `License:` (inherited from gdalcli); fixed by orchestrator: `License: MIT + file LICENSE`, `Copyright:` field, COPYRIGHTS moved to `inst/COPYRIGHTS` (D-11 amended). Commits: 92fad99 (2.2), 9e3b529 (2.3), 5eefb58 (2.2/2.3 integration fix), 87fe23d (2.4), d2c5cb9 (2.1), plus license fix.
- **W3** (2026-10-29): `devtools::test()` with TERRIO_BIN -> FAIL 0 / WARN 0 / SKIP 0 / PASS 415. `R CMD check --no-manual`: Status OK (0/0/0). Trial `make spec` (TERRIO_COMMIT=48844b1) on the merged code: 128 entries (125 + 3 groups), in-place set matches §3; output not committed (4.1's deliverable). Commits: 1eacbe5 (3.1), cf6f088 (3.2), a23d624 (3.3), c708d9f (3.4).
- **W4** (2026-10-29): `devtools::test()` with TERRIO_BIN -> FAIL 0 / WARN 0 / SKIP 0 / PASS 520. `R CMD check --no-manual`: Status OK. Tarball 132K. End-to-end check (real spec + binary): `terrio_pipeline(warp t_srs=EPSG:4326, translate ot=Float32) |> as_terra()` -> SpatRaster EPSG:4326 FLT4S; rerun OK; mid-chain update-raster refused verbatim. Commits: b22441a (4.1), 9b66d8c (4.3), ac576c8 (4.4), 577777c (4.2).
- **W5** (2026-10-29): `devtools::test()` with TERRIO_BIN -> FAIL 0 / WARN 0 / SKIP 0 / PASS 598. `R CMD check --no-manual`: Status OK (first 5.1 check had 4 WARNINGs + 1 NOTE: non-ASCII literals in R/generate.R and double-escaped `%` -> fixed by worker on FAILED VERIFICATION). `make regen` in the main checkout reproduces the 125 wrappers byte-identically. End-to-end via wrappers: `terrio_warp(src, t_srs=) |> terrio_translate(ot=)` -> pipeline; `as_gdalg_json(terrio_warp(...))` -> `gdal raster pipeline read <src> ! reproject --dst-crs EPSG:4326`; `terrio_rename_layer(gpkg, input_layer=, output_layer=)` refused (`terriocli_in_place_error`), then runs with `.allow_update`/`.backup` and returns the backup path. Commits: 55e1564 (orchestrator fix: `.pipe_input_arg()`/`.first_input_arg()` pick the lowest-position DATASET positional, so dem `mode` is never wired; found by the 5.2 worker), 423c6ea (5.2), 080b295 (5.1).
- **W6 / final** (2026-10-29): `devtools::test()` with TERRIO_BIN -> FAIL 0 / WARN 0 / SKIP 0 / PASS 625; without TERRIO_BIN -> SKIP 11 / PASS 595 (binary-gated tests skip cleanly). `R CMD check --no-manual`: Status OK. Tarball ships README.md, NEWS.md, inst/COPYRIGHTS; excludes planning/, .claude/, .development/, README.Rmd/html. Commits: d8086f1 (.Rbuildignore README.html), a82cc59 (6.1), 30e4ce6 (6.2). Orchestration 1 complete.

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

## 4.1

- Status: done by the orchestrator (deviation: a build run, no code to write, so no worker). Commit b22441a.
- `TERRIO_BIN=$PWD/.development/bin/terrio TERRIO_COMMIT=48844b1 make spec` -> `inst/specs/terrio_usage.json`, 128 entries (125 commands + 3 group parents), 1.4 MB. Acceptance command passes (commit 48844b1, rename-layer conditional_update, vsi delete mutates, warp output in output_arguments, count = overrides + 3). No override-name fixes needed.
- Follow-up (not blocking): warp `input` keeps the parsed combined-positional description ("The input rasters, then the output path"); add `description` overrides for re-split positionals (warp, mosaic, dem, concat, pansharpen, ...) in a later orchestration.

## 4.2

- Status: done, commit 577777c. `devtools::test(filter = "pipeline")`: no binary SKIP 1 / PASS 41; with TERRIO_BIN PASS 43.
- Files: R/pipeline.R (`.pipe_input_arg` (position-0 input), `.pipe_output_arg` (first positional output/in-place arg), `.new_pipeline`, `.check_chain`, `.terrio_call(command, args)`, exported `terrio_pipeline(...)`, `.plan_pipeline`, `terrio_command_line.terrio_pipeline`, `print.terrio_pipeline`, `terrio_run.terrio_pipeline`); tests/testthat/test-pipeline.R.
- Shape: `list(steps = <terrio_job list>, piped = <logical>)`, class `terrio_pipeline`. A piped step's position-0 input is unset in its args; wiring only in `.plan_pipeline()`. `terrio_pipeline()` auto-wires step i>1 whose position-0 input is unset.
- Paths: any step (final included) with an unset primary output gets `tempdir()/terriocli/<sha1 of list(command, args) per step>/stepNN_<cmd>.<ext>`; assigned paths run with `.overwrite = TRUE`; caller-supplied outputs keep caller flags.
- Run: pre-flight `validate_access_intent()` on every step (piped input dropped; also on dry run); returns the last `terrio_result` with attr `steps`.
- Orchestrator revisions: digest over stored jobs (not rendered lines); no job objects inside args; auto-wire; renamed helpers (collision with interop.R `.first_input_arg`); final-step default output.
- Gotchas for 5.1/5.2: generated wrappers call `.terrio_call("<key>", args)`. Mid-chain `mutates_in_place` error is unclassed (verbatim blueprint message); non-final step with no output -> `terriocli_pipeline_error`.

## 4.3

- Status: done, commit 9b66d8c. `devtools::test(filter = "mcp_schema")`: PASS 42. Real spec: 125 MCP and 125 OpenAI schemas; round-trip through `toJSON(auto_unbox = TRUE)`.
- Files: R/mcp_schema.R (exported `terrio_tool_schema(command, provider)`, `terrio_tool_schemas(provider, commands)`, `write_tool_schemas(path, provider)`; internal `.schema_prop`, `.schema_input`, `.is_group`, ...); tests/testthat/test-mcp_schema.R.
- Rules: name `terrio_<key with - and space -> _>`; repeatable -> array (minItems when min_count > 0, maxItems when bounded); non-repeatable nargs > 1 -> array with min = max = nargs; `default` coerced only for integer/real; `x-access-mode`, `x-geo-type`; annotations from semantics, openWorldHint TRUE; OpenAI description suffixes. Group parent -> error "is a command group, not a tool". Unnamed list in spec order.

## 4.4

- Status: done, commit ac576c8. `devtools::test(filter = "interop")`: no binary SKIP 1 / PASS 19; with TERRIO_BIN PASS 20.
- Files: R/interop.R (generics `as_terra()`, `as_sf()` with default / terrio_job / terrio_result / character methods; internal `.first_input_arg`, `.first_output_arg`, `.set_default_output`, `.kind_of`, `.result_path`, `.require_pkg`); tests/testthat/test-interop.R.
- Rules: jobs dispatch on output geo_type, results/paths on extension (raster tif/tiff/vrt/nc/img/asc; vector gpkg/shp/fgb/geojson/json/parquet; case-insensitive). Job without output -> `.default_output_path()` in a fresh `tempfile("terrio_")` dir. Dry-run or no-output results error. `default` method runs `terrio_run()` and errors (no recursion) if no `terrio_result` (works for pipelines, verified).

## 5.1

- Status: done, commit 080b295. `devtools::test(filter = "generate_wrappers")`: PASS 41. 125 `R/terrio_*.R` files, ASCII-only, parse, byte-identical on regeneration.
- Files: R/generate.R (`.generate_wrappers(spec_path, out_dir)` plus `.gen_*` helpers: escape, transliterate (\u escapes), title, formal (`opt_` prefix for non-syntactic names), join, render); build/generate_wrappers.R (`make regen`); tests/testthat/test-generate_wrappers.R; R/terrio_*.R (generated, header-guarded; stale generated files are deleted on regeneration).
- Wrapper shape: formals = positionals by position, then options in `.all_args()` order; values default NULL, booleans FALSE; body collects non-missing args keyed by SPEC name (`opt_8` -> `"8"`) and calls `.terrio_call("<key>", args)`. Roxygen: title, description + Access/Idempotent lines, `@param` "<desc>. Type: ... Default: ... Access: ...", `@family terrio_<family>`, `@return` links `new_terrio_job()`/`terrio_pipeline()`, `@export`.
- Orchestrator revision (FAILED VERIFICATION): `%` is not escaped (roxygen markdown escapes it; `\%` became an Rd comment); non-ASCII literals in the generator replaced with \u escapes; ". " joins description and "Type:".
- Formals for 6.1: `terrio_warp(input, output, s_srs, t_srs, tr, te, ...)`; `terrio_rename_layer(input, output, format, input_layer, output_layer, ..., overwrite)`; `terrio_edit_raster(input, crs, bbox, geotransform, gcp, nodata, unset_nodata, ...)`; `terrio_polygonize(input, output, band, field, nln, opt_8, ...)`; `terrio_info(input, json, stats, hist, layer, driver)`. Piping a job into a wrapper's first unmatched formal extends a pipeline (`prev |> terrio_dem(mode = "hillshade")`).

## 5.2

- Status: done, commit 423c6ea. `devtools::test(filter = "gdalg")`: PASS 33 (GDAL 3.11.4 integration: `gdal raster info` accepts exported warp and dem-hillshade `.gdalg.json`).
- Files: R/gdalg.R (exported `as_gdalg_json(pipeline, file = NULL)`; `.gdalg_step_map()` (cached), `.gdalg_source_arg()`, `.gdalg_arg_tokens()`, `.gdalg_job_steps()`, `.gdalg_pipeline_type()`, `.gdalg_quote()`); inst/specs/gdal_step_map.json; tests/testthat/test-gdalg.R.
- Map shape: `{"<key>": {"steps": [{"gdal_step", "pipeline", "always"?, "args": {"<terrio arg>": "<gdal flag>" | "@positional"}}]}}`, plus `{"modes": {...}}` for dem. Mapped: warp -> reproject (s_srs, t_srs, te, te_srs, et, src/dstnodata, tap, wo, to); translate -> select (band) / set-type (ot); unscale; reclassify; buffer -> `geom buffer`; make-valid -> `geom make-valid`; singlepart -> `geom explode-collections`; sql (query positional); dem hillshade/slope/aspect/roughness/tpi/tri (flag-to-flag; alg -> --gradient-alg/--algorithm).
- Unmapped on purpose (classed `terriocli_gdalg_error`): calc, sieve, fill-nodata, nodata-to-alpha, dem color-relief (no GDAL 3.11 step); output-side options (format, compress, co, ...); value-transform args (warp tr/ts/resampling (`near` vs `nearest`), translate outsize/projwin/scale/srcwin, dem compute_edges/variants, convert select). Multi-value args are comma-joined.
- Gotchas: a step with no mapped args supplied and no `always` emits nothing (e.g. bare translate -> "No GDAL steps were emitted" when alone). Mixed raster/vector pipelines error.

## 6.1

- Status: done, commit a82cc59. `TERRIO_BIN=$PWD/.development/bin/terrio Rscript -e 'devtools::test(filter = "integration")'`: 8 tests, PASS 27, SKIP 0 (re-run by orchestrator in the main checkout; `inst/extdata` unmodified).
- Cases (generated wrappers + real spec + pinned binary, sample copies in `withr::local_tempdir()`): `terrio_info(json = TRUE)`; `terrio_warp |> terrio_translate` to a final file; rename-layer refused (`terriocli_in_place_error`) -> runs with `.allow_update`/`.backup` -> layer renamed (sf::st_layers) -> identical rerun fails `terriocli_run_error` (non-idempotent); edit-raster nodata gated + backup; convert overwrite refusal then `.overwrite = TRUE`; `terrio_tool_schema("update-raster")` annotations; pipeline `.gdalg.json` accepted by `gdal raster info`; `terrio_check_version()` silent.

## 6.2

- Status: done, commit 30e4ce6. Files: README.Rmd, README.md (rendered under `load_all()`; no local paths; pin read inline from `.terrio_spec_meta()`; issue #386 linked), NEWS.md, R/terriocli-package.R (`@section Options:`).
- Orchestrator revision: the README says a wrapper `overwrite`/`append` argument is terrio's layer-level flag; on an existing output it is an in-place update needing `.allow_update = TRUE` (`.overwrite` is not enough). Worker first wrote the opposite after checking the flag args instead of the output arg's `update_when_arg_present` (36 output args carry it); verified in code before correcting.
- Orchestrator: added `^README\.html$` to .Rbuildignore (d8086f1).

## Follow-ups (next orchestration)

- Description overrides for re-split positionals (warp/mosaic `input` keeps "The input rasters, then the output path"; also dem, concat, pansharpen, ...).
- Re-pin when terrio v0.6.0 ships or opengeos/terrio#386 lands (swap help-parse for `--json-usage`; D-02, D-15).
- `.gdalg.json`: value-transform mappings (warp tr/ts/resampling `near`->`nearest`, translate outsize/projwin/scale, dem compute_edges/variants), `.gdalg.json` import (out of scope here).
- Optional: run adr-distillation (access-mode contract, overwrite refusal, help-parse stopgap, fail-closed positionals) into docs/decisions/.

