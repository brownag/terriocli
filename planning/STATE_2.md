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
| 2.1.1 | `R/drift.R`: capture, read and diff a help tree | 1 | -- | done (204a047) |
| 2.1.2 | Stage the `48844b1` help baseline | 1 | -- | done (6ee3a0c) |
| 2.2.1 | `make capture` and `make drift` | 2 | 2.1.1, 2.1.2 | pending |
| 2.2.2 | `tests/testthat/test-drift.R` | 2 | 2.1.1 | pending |
| 2.3.1 | Capture `v0.6.0` and write the re-pin worklist | 3 | 2.1.2, 2.2.1, 2.2.2 | pending |

Wave status: W1 done · W2 pending · W3 pending

## Wave-end verification log

<!-- per wave: full test counts, R CMD check result (errors/warnings/notes), commit SHAs -->

- **W1** (2026-10-31): `TERRIO_BIN=$PWD/.development/bin/terrio Rscript -e 'devtools::test()'` -> FAIL 0 /
  WARN 0 / SKIP 0 / PASS 625. `R CMD check --no-manual`: Status OK (0/0/0). Orchestrator re-ran the
  full capture independently: 130 keys, `diff -r` against `planning/ref2/help-48844b1` clean.
  Commits: e2a4932 (plan), 6ee3a0c (2.1.2), 204a047 (2.1.1), ab5dbc3 (spec fix: scoped negation).
  Task 2.1.2 found a real spec bug -- `!help-*/` also un-ignored the superseded `help-661ca01/` tree.

## Task reports

<!-- Orchestrator-owned. Copy each worker's ## <id> section here after verifying the task (<= 15 lines). -->

## 2.1.1

- Status: done, commit 204a047. `R/drift.R` (314 lines, internal `@noRd` only): `.capture_help_key()`,
  `.capture_help_tree()`, `.read_help_tree()`, `.diff_help_trees()`, `.drift_is_empty()`,
  `.format_drift()`. No new Imports, no exports, no `DESCRIPTION` change.
- Keys come from each file's `Usage:` line, never un-dashed filenames (D-22); `_root`/`mcp` excluded
  from the parsed diff and reported via `root_changed`/`mcp_changed` (D-21).
- `changed` is `command`/`field`/`old`/`new`; identity is `--flag.attribute`, `position:<i>.attribute`
  or the bare attribute. `options_*` use parsed flags. `access_mode` never compared (D-24).
- Verified by orchestrator: acceptance prints `No drift.` exit 0; capture into a fresh dir is
  byte-identical to the 130-file baseline; `.read_help_tree()` on an empty dir errors classless.

## 2.1.2

- Status: done, commit 6ee3a0c. `planning/ref2/.gitignore` now `*`, `!.gitignore`, `!help-48844b1/`,
  `!help-48844b1/*.txt`, `!drift-*.md`.
- Staged 131 explicit paths (.gitignore + 130 captures); nothing outside `planning/ref2/` staged;
  `help-661ca01/`, both `mcp_tools_list_*.json` and `terrio_issue_289.md` stay ignored.
- sha256 of all 130 files identical before and after staging.
- Deviation: none, apart from the spec fix below (orchestrator).
- Gotcha: `git check-ignore -v` exits 0 and echoes the negation line for an un-ignored path; the
  authoritative check is `git ls-files --others --exclude-standard`.
- Spec fix (orchestrator, ab5dbc3): the planned `!help-*/` wildcard re-included `help-661ca01/`
  (129 files) and broke acceptance 2. Scoped to `help-48844b1/`; a future baseline edits this file at
  re-pin time, which is the deliberate act D-18 describes.
