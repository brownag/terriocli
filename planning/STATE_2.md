# STATE 2 -- terriocli spec drift check

Resume point for orchestration 2. Plan: `EXECUTION_PLAN_2.md`. Worker prompt: `PROMPT_TEMPLATE_2.md`.
Circled goal: `G1` in `GOALS.md`. Branch: `feat/terriocli-core` (existing; not pushed, no remote).

## Baseline (record before wave 1)

- [x] Tests with the pinned binary, 2026-10-31:
      `TERRIO_BIN=$PWD/.development/bin/terrio Rscript -e 'devtools::test()'`
      -> FAIL 0 / WARN 0 / SKIP 0 / PASS 625
- [x] Pinned binary: `.development/bin/terrio` -> `terrio 0.5.0` (main @ 48844b1)
- [x] P1: re-run on the branch tip `cf2627e` before W1 -> FAIL 0 / WARN 0 / SKIP 0 / PASS 625
- [x] P2: terrio `v0.6.0` (`704f4d6`) built at `/home/andrew/AI/terrio-targets/v0.6.0` (worktree
      `/home/andrew/AI/terrio-v0.6.0`) -> `/home/andrew/AI/terrio-targets/v0.6.0/debug/terrio`,
      `terrio 0.6.0`, no `--json-usage` (H6 confirmed), built 2026-10-31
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
| 2.2.1 | `make capture` and `make drift` | 2 | 2.1.1, 2.1.2 | done (12cc6df) |
| 2.2.2 | `tests/testthat/test-drift.R` | 2 | 2.1.1 | done (0098ea5) |
| 2.3.1 | Capture `v0.6.0` and write the re-pin worklist | 3 | 2.1.2, 2.2.1, 2.2.2 | done (77893dd) |

Wave status: W1 done · W2 done · W3 done · **orchestration 2 complete**

## Wave-end verification log

<!-- per wave: full test counts, R CMD check result (errors/warnings/notes), commit SHAs -->

- **W1** (2026-10-31): `TERRIO_BIN=$PWD/.development/bin/terrio Rscript -e 'devtools::test()'` -> FAIL 0 /
  WARN 0 / SKIP 0 / PASS 625. `R CMD check --no-manual`: Status OK (0/0/0). Orchestrator re-ran the
  full capture independently: 130 keys, `diff -r` against `planning/ref2/help-48844b1` clean.
  Commits: e2a4932 (plan), 6ee3a0c (2.1.2), 204a047 (2.1.1), ab5dbc3 (spec fix: scoped negation).
  Task 2.1.2 found a real spec bug -- `!help-*/` also un-ignored the superseded `help-661ca01/` tree.
- **W2** (2026-10-31): `devtools::test()` -> FAIL 0 / WARN 0 / SKIP 0 / PASS 697; `devtools::test(filter = "drift")`
  alone -> PASS 72. `R CMD check --no-manual`: Status OK (0/0/0). Orchestrator re-ran the acceptance:
  capture into a fresh dir -> 130 files, `diff -r` clean; `make drift REF=48844b1` -> `No drift.`, exit 0.
  Commits: 12cc6df (2.2.1), 0098ea5 (2.2.2).
  Orchestrator doc fix: `make drift` does not need `TERRIO_BIN` (it reads text trees), so the Makefile
  help line and `AGENTS.md` now say `REF=` / `NEW=` / `OLD=` instead.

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

## 2.2.1

- Status: done, commit 12cc6df. `build/capture_help.R` (guards `TERRIO_BIN` for unset/missing/
  non-executable; `OUT` defaults to `planning/ref2/help-$REF`; stops when neither is set);
  `build/drift.R` (`OLD` defaults to the committed baseline, `NEW` to `help-$REF`; early stop when
  neither names a directory; `OUT` parent created; `quit()` 0/1 on emptiness). No diff logic in
  `build/` (H1).
- `Makefile`: `capture`/`drift` recipes plus help lines and the GNU-make variable comment. `spec`,
  `regen`, `docs`, `test`, `check`, `clean` untouched; `check` does not include drift (D-18).
- Verified by orchestrator: capture -> 130 files, `diff -r` clean; `make drift REF=48844b1` -> exit 0,
  `No drift.`; `make drift NEW=<copy with warp.txt removed>` -> exit 2 listing `- warp`; bare
  `make drift` -> `Set REF or NEW to the help tree to compare.`
- Deviation (orchestrator): the `AGENTS.md` and `make help` lines claimed drift needs `TERRIO_BIN`.
  It does not -- it reads text trees. Both now say `REF=` / `NEW=` / `OLD=`.

## 2.2.2

- Status: done, commit 0098ea5. `tests/testthat/test-drift.R` (17 `test_that` blocks) and five
  minimal fixtures under `tests/testthat/fixtures/help-drift/`; deliberately independent of the real
  captures in `fixtures/help/`, which stay untouched.
- Coverage: key recovery (root, dashed, nested, missing `Usage:`), `.read_help_tree()` keys and both
  error paths, `.capture_help_tree()` with `local_mocked_bindings()` on `processx::run` (walk order,
  filenames, non-zero status), one test per diff class, parse failure on one side,
  `_root`/`mcp` excluded but flagged, identical trees -> `No drift.`, non-empty markdown heading.
- `devtools::test(filter = "drift")` -> FAIL 0 / WARN 0 / SKIP 0 / PASS 72 (orchestrator re-ran).
- Deviation: named empty list elements (`list("" = x)`) are a parse error in R, so the `processx::run`
  mock uses an explicit `<root>` sentinel and maps a bare `--help` to the root help file.
- Gotcha: fixtures must satisfy the strict parser (two-space separators, `<META>` tokens,
  `[default: ...]`); a fixture that only tests key recovery still needs a valid `Usage:` line.

## 2.3.1

- Status: done, commit 77893dd. `planning/ref2/drift-704f4d6.md` (81 lines): 25 commands added, 0
  removed, 4 options added, 0 removed, 2 changed descriptions, 0 parse failures, root changed, MCP
  unchanged. Capture at `.development/help-704f4d6/` (155 files, ignored, not committed -- D-25).
- `v0.6.0` adds: attach-palette, check, check-coverage, clean-coverage, dataset-copy, dataset-delete,
  dataset-files, dataset-rename, gpkg-repack, gpkg-validate, layer-algebra, mdmosaic,
  palette-to-rgb, parquet-create-metadata, pipeline, retile, rgb-to-palette, simplify-coverage, tile,
  vector-clip, and the `vsi sozip` group with create/list/optimize/validate.
- Options added: `convert --kmz-resource`, `info --oo`, `validate-cog --full-check`/`--profile`.
- All 25 are absent from `build/access_overrides.json`. Orchestrator note added to the worklist:
  `vsi sozip` is a group and groups need no override, so **24 leaves** need classification in G2.
- Verified by orchestrator: 155-file capture, drift re-run to a scratch file reproduces the counts,
  `make drift` exit 2, worklist staged alone, baseline untouched.
- Gotcha for G2: `--oo` and `--kmz-resource` are new *options* on existing commands; the changed
  `convert --oo`/`--lco` descriptions mention HEC-RAS and GeoJSON ID fields, which is the re-split
  description work G3 covers.
- Orchestration 2 closed: `PASS 697`, `R CMD check` Status OK.
