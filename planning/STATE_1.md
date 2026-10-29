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
| 2.1 | clap help parser | 2 | 1.1, 1.3 | pending |
| 2.2 | Binary locate + version check | 2 | 1.1 | pending |
| 2.3 | Registry, terrio_job, CLI rendering | 2 | 1.1, 1.3 | pending |
| 2.4 | Guardrails | 2 | 1.1, 1.3 | pending |
| 3.1 | terrio_run | 3 | 2.2, 2.3, 2.4 | pending |
| 3.2 | terrio_install | 3 | 2.2 | pending |
| 3.3 | Overrides merge + spec build script | 3 | 2.1 | pending |
| 3.4 | Access overrides data | 3 | 1.3, 2.1 | pending |
| 4.1 | Build terrio_usage.json | 4 | 3.3, 3.4 | pending |
| 4.2 | Lazy pipeline | 4 | 3.1 | pending |
| 4.3 | Agent tool schemas | 4 | 2.3 | pending |
| 4.4 | terra/sf file handoff | 4 | 3.1 | pending |
| 5.1 | Wrapper generator + generated wrappers | 5 | 4.1, 4.2 | pending |
| 5.2 | .gdalg.json export + step map | 5 | 4.2 | pending |
| 6.1 | End-to-end integration tests | 6 | 5.1, 5.2 | pending |
| 6.2 | README, NEWS, package doc | 6 | 5.1, 5.2 | pending |

Wave status: W1 done · W2 pending · W3 pending · W4 pending · W5 pending · W6 pending

## Wave-end verification log

<!-- per wave: full test counts, R CMD check result (errors/warnings/notes), commit SHAs -->

- **W1** (2026-10-29): `TERRIO_BIN=$PWD/.development/bin/terrio Rscript -e 'devtools::test()'` -> FAIL 0 / WARN 0 / SKIP 0 / PASS 4. `R CMD build .` OK (R CMD check starts at W2). Commits: b920306 (plan re-pin), 39f1d23 (1.1), 4001533 (1.3). 1.2 dropped (D-15).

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

