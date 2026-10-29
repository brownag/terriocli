# STATE 1 -- terriocli orchestration

Resume point for orchestration 1. Plan: `EXECUTION_PLAN_1.md`. Worker prompt: `PROMPT_TEMPLATE_1.md`.
Work branch: `feat/terriocli-core` (created in P1).

## Baseline (record before wave 1)

- [ ] P1 git: `main` root commit with `planning/`; branch `feat/terriocli-core` checked out
- [ ] P2 pinned binary: `.development/bin/terrio --version` -> `terrio 0.5.0` (main @ 661ca01); `rename-layer --help` OK
- [ ] P3 `withr` available
- Toolchain (recon 2026-10-28): R 4.6.1; GDAL 3.11.4 (`gdal` on PATH); cargo on PATH;
  processx, jsonlite, digest, testthat, terra, sf, reticulate, devtools, roxygen2 installed
- Suites: none exist (empty repo) -- the baseline is "no tests"; from wave 1 on, `devtools::test()` must stay fully green
- R CMD check: n/a until wave 2

## Wave board

| Task | Title | Wave | Depends on | Status |
| --- | --- | --- | --- | --- |
| 1.1 | Package scaffold | 1 | P1-P3 | pending |
| 1.2 | Upstream proposal draft | 1 | P1 | pending |
| 1.3 | Spec contract doc + test fixtures | 1 | P1 | pending |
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

Wave status: W1 pending · W2 pending · W3 pending · W4 pending · W5 pending · W6 pending

## Wave-end verification log

<!-- per wave: full test counts, R CMD check result (errors/warnings/notes), commit SHAs -->

## Task reports

<!-- Workers append `## <id>` sections here (<= 15 lines each). -->
