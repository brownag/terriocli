# STATE 2 -- terriocli spec drift check

Resume point for orchestration 2. Plan: `EXECUTION_PLAN_2.md`. Worker prompt: `PROMPT_TEMPLATE_2.md`.
Circled goal: `G1` in `GOALS.md`. Branch: `feat/terriocli-core` (existing; not pushed, no remote).

## Baseline (record before wave 1)

- [x] Tests with the pinned binary, 2026-10-31:
      `TERRIO_BIN=$PWD/.development/bin/terrio Rscript -e 'devtools::test()'`
      -> FAIL 0 / WARN 0 / SKIP 0 / PASS 625
- [x] Pinned binary: `.development/bin/terrio` -> `terrio 0.5.0` (main @ 48844b1)
- [x] P1: re-run on the branch tip `cf2627e` before W1 -> FAIL 0 / WARN 0 / SKIP 0 / PASS 625
- [ ] P2: terrio `v0.6.0` (`704f4d6`) built at `/home/andrew/AI/terrio-targets/v0.6.0`;
      absolute binary path -> **TBD** (needed before wave 3 only)
- [x] P3: `withr`, `processx`, `jsonlite` present; no new dependency in this plan
- [x] P4: byte-identical replay on 2026-10-31 -- all 128 spec commands plus `mcp --help` and the root
      reproduce `planning/ref2/help-48844b1/` exactly (132/132)
- [x] Recon facts: the capture tree is 130 files (`_root.txt`, `mcp.txt`, 128 spec entries);
      `planning/ref2/.gitignore` is `*`, so the baseline is currently untracked; `help-661ca01/`
      (129 files) stays ignored
- [x] `v0.6.0` has no `crates/terrio-cli/src/usage.rs`; this plan contains no `--json-usage` work
- [x] `R CMD check`: clean at the end of orchestration 1; re-check at each wave end

## Environment

- W1 runs in `/home/andrew/AI/terriocli` itself, not a worktree (D-19): the capture tree is untracked
  until 2.1.2 lands.
- Binary paths are absolute everywhere: `/home/andrew/AI/terriocli/.development/bin/terrio` (0.5.0),
  plus the P2 path for wave 3.
- `make drift` exits 2 on drift because GNU make reports recipe failure as 2; `build/drift.R` exits 1.

## Wave board

| Task | Title | Wave | Depends on | Status |
| --- | --- | --- | --- | --- |
| 2.1.1 | `R/drift.R`: capture, read and diff a help tree | 1 | -- | pending |
| 2.1.2 | Stage the `48844b1` help baseline | 1 | -- | pending |
| 2.2.1 | `make capture` and `make drift` | 2 | 2.1.1, 2.1.2 | pending |
| 2.2.2 | `tests/testthat/test-drift.R` | 2 | 2.1.1 | pending |
| 2.3.1 | Capture `v0.6.0` and write the re-pin worklist | 3 | 2.1.2, 2.2.1, 2.2.2 | pending |

Wave status: W1 pending · W2 pending · W3 pending

## Wave-end verification log

<!-- per wave: full test counts, R CMD check result (errors/warnings/notes), commit SHAs -->

## Task reports

<!-- Orchestrator-owned. Copy each worker's ## <id> section here after verifying the task (<= 15 lines). -->
