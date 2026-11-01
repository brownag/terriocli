# EXECUTION PLAN 2 -- terriocli spec drift check

Orchestration 2. Circled goal `G1` from `planning/GOALS.md`.
Supersedes nothing; orchestration 1's plan stays as history.

## 1. Goal and scope

**Goal.** Make spec drift reproducible. Today a terrio re-pin means hand-diffing hundreds of help pages:
`planning/ref2/` holds the captures, but they are gitignored, the script that made them was never
committed, and the pin is already 47 commits behind terrio `v0.6.0`. After this plan, one command
recaptures a help tree for any terrio binary and a second command reports exactly which commands,
options and argument fields changed, failing when anything drifted. The v0.6.0 diff is the proof: it
is the worklist for the next plan.

**In scope.**

- `R/drift.R`: capture, read and diff a help tree, testable without a binary.
- `build/capture_help.R` and `build/drift.R`: thin CLI entry points (`devtools::load_all()`), plus
  `make capture` / `make drift` targets.
- Committing the `48844b1` baseline capture so workers and humans can see it.
- `tests/testthat/test-drift.R` with fixtures covering every change class.
- Capturing `v0.6.0` and committing `planning/ref2/drift-704f4d6.md` as the re-pin worklist.

**Out of scope.**

- Re-pinning the spec, regenerating wrappers, or editing `build/access_overrides.json` (that is G2).
- `--json-usage` in any form (no released terrio tag contains it).
- CI, `docs/decisions/`, examples, vignettes.
- Any change to `R/spec_parse.R` behaviour.
- Upstream-facing work (`G13`, `G11`, `G12`). G1 is circled partly because its capture/diff tooling is
  also the `docs/cli.md` drift check listed as a complement to the usage PR, but nothing here touches
  `/home/andrew/AI/terrio` or `docs/cli.md`.

**Verbatim constraints from the user.**

- "Commit the raw help tree" -- the baseline is the text captures, not a normalized format.
- "Include the v0.6.0 worklist" -- with the orchestrator building the `v0.6.0` binary, never a worker.
- "Standalone dev targets only" -- `make drift` must not enter `make check` or CI.
- "2 concurrent, disjoint files".

## 2. Decision log (2026-10-31)

| ID | Decision | Why |
| --- | --- | --- |
| D-16 | Commit `planning/ref2/help-48844b1/` (130 files, 540 KB) after un-ignoring it. No normalized snapshot format. | User choice. Fixes the worktree blindness in `BACKLOG.md` §7 with no new format to version. |
| D-17 | This plan includes the `v0.6.0` worklist. The orchestrator builds terrio at tag `v0.6.0` as a pre-wave step and passes the absolute binary path to the worker. | User choice. Workers never compile Rust. |
| D-18 | `make capture` / `make drift` are dev targets documented in `AGENTS.md`. They stay out of `make check`. | User choice. The baseline only moves at a deliberate re-pin. |
| D-19 | At most 2 concurrent workers, only on pairwise-disjoint files. Supersedes D-13's "max 4". Wave 1 runs in the **primary checkout**, not a worktree. | User choice; the capture chain is mostly serial, and wave 1 must see the currently-untracked capture tree. |
| D-20 | Drift logic lives in `R/drift.R` (internal, dot-prefixed, `@noRd`), with thin `build/*.R` wrappers. | `AGENTS.md`: "tests must not source" `build/`. Same split as `R/generate.R` + `build/generate_wrappers.R`. |
| D-21 | `_root.txt` and `mcp.txt` are captured but excluded from the semantic diff; a byte-level change flag is reported instead. | Root usage changes whenever a command is added, which would double-report every addition. |
| D-22 | Capture naming keeps the existing convention: space -> dash (`vsi delete` -> `vsi-delete.txt`), root -> `_root.txt`, built-in `help` skipped, `mcp` included. Keys for comparison are recovered from each file's `Usage:` line, never by reversing the dashes. | The 130-file tree must be reproducible byte-for-byte, and `update-raster` vs `vsi delete` makes dash reversal ambiguous. |
| D-23 | Acceptance follows D-14: `devtools::test()` fully green per wave, `R CMD check --no-manual` 0 errors / 0 warnings at wave end. | Inherited from orchestration 1. |
| D-24 | `access_mode` is **not** a drift class. Help text cannot carry it: positionals are always parsed `read_only` and options always `none` (`R/spec_parse.R`), with real access only in `build/access_overrides.json`. Access changes belong to G2. | Prevents the plan from advertising a change class it cannot detect. |
| D-25 | The `v0.6.0` capture is **not** committed; it goes to `.development/help-704f4d6/`. Only `planning/ref2/drift-704f4d6.md` is committed. | Keeps exactly one committed baseline (D-18) and avoids a second 540 KB tree for a worklist that `make capture` regenerates in seconds. |
| D-26 | Upstream weighting (user's custom criterion) is honored at the goal-graph level in `GOALS.md`, not by adding upstream tasks here. | Keeps this orchestration a single coherent tool-building cluster. |

## 3. Recon notes and hazards

Baseline (2026-10-31, orchestrator): `TERRIO_BIN=$PWD/.development/bin/terrio Rscript -e 'devtools::test()'`
-> **FAIL 0 / WARN 0 / SKIP 0 / PASS 625**. Binary is `terrio 0.5.0`.

Recon (2026-10-31, orchestrator, verified): replays all 128 spec commands plus `--help`, `mcp --help`
and the root against `.development/bin/terrio` -> **132/132 byte-identical** to the committed tree.
The capture contract is proven before anything is written.

- **H1 -- `build/` is not testable.** `AGENTS.md` forbids tests sourcing `build/`. All logic goes in
  `R/drift.R`; `build/*.R` only parses arguments and calls it (D-20).
- **H2 -- gitignored paths are invisible in worktrees.** `planning/ref2/.gitignore` contains `*`, and
  `.development/` is ignored at the repo root. Wave 1 therefore runs in
  `/home/andrew/AI/terriocli` itself (D-19). From wave 2 on the baseline is tracked, but every
  acceptance command still uses absolute paths for the binary and any ignored directory.
- **H3 -- the parser is strict.** `.parse_terrio_help()` calls `stop(call. = FALSE)` when there is no
  `Usage:` line (`R/spec_parse.R:18-20`). The diff must `tryCatch` per command and report
  `parse_failed` instead of aborting -- clap output changes are exactly what drift is meant to surface.
- **H4 -- two captures exist.** `help-48844b1/` (130 files) and `help-661ca01/` (129, superseded).
  Commit only the former; leave the latter ignored.
- **H5 -- capture shape.** `_root.txt` + `mcp.txt` + 128 spec entries (125 leaves + 3 groups:
  `vsi.txt`, `lineref.txt`, `filter.txt`) = 130 files. `build/build_specs.R:22` skips both `help` and
  `mcp` for the spec; capture skips only `help`.
- **H6 -- no native usage in any release.** `crates/terrio-cli/src/usage.rs` does not exist at tag
  `v0.6.0` (nor any tag). Some on-disk debug binaries do accept `--json-usage`, but none is built from a
  released tag, so none may be used here. Do not add a native-usage code path.
- **H7 -- overrides must not be touched.** `build/access_overrides.json` has 125 keys while the spec has
  128 entries (3 group parents). `build_specs.R:46-60` errors on missing or extra keys. The v0.6.0
  worklist is a *report*; classifying new commands is G2.
- **H8 -- fail clearly without a binary.** `make capture` and `make drift` must stop with a clear
  message when `TERRIO_BIN` is unset, missing, or not executable. `build/build_specs.R:9-11` only
  checks `file.exists`; use `file.access(bin, 1) == 0` as well.
- **H9 -- `make` exit codes.** GNU make returns **2** when a recipe fails, whatever the script returns.
  The contract is: `build/drift.R` exits 0 for no drift and 1 for drift; `make drift` exits 0 or
  non-zero. Acceptance must test `-ne 0`, never `-eq 1`.

## 4. Wave table

| Wave | Theme | Tasks | Depends on |
| --- | --- | --- | --- |
| 1 | Core API + committed baseline | 2.1.1 `R/drift.R` · 2.1.2 commit the `48844b1` capture | pre-wave P1-P4 |
| 2 | Entry points + tests | 2.2.1 build scripts, Makefile, AGENTS.md · 2.2.2 `test-drift.R` | 2.1.1, 2.1.2 |
| 3 | Prove it on v0.6.0 | 2.3.1 capture `v0.6.0` + write the worklist | 2.1.2, 2.2.1, 2.2.2 |

File-disjointness per wave (verified against §5 scopes):

- W1: `R/drift.R` vs `planning/ref2/.gitignore` (+ the git index). Disjoint. Both run in the primary
  checkout; 2.1.2 stages files, so they must not run in parallel worktrees.
- W2: `build/capture_help.R`, `build/drift.R`, `Makefile`, `AGENTS.md` vs `tests/testthat/test-drift.R`,
  `tests/testthat/fixtures/help-drift/`. Disjoint.
- W3: single task.

Pre-wave steps (orchestrator, not a worker):

- **P1** record the baseline above in `STATE_2.md`.
- **P2** build terrio at tag `v0.6.0` (`704f4d6`) into `/home/andrew/AI/terrio-targets/v0.6.0`
  (`git worktree add` in `/home/andrew/AI/terrio`, `CARGO_TARGET_DIR=/home/andrew/AI/terrio-targets/v0.6.0`,
  `cargo build -p terrio-cli`). Record the absolute `terrio` path in `STATE_2.md`. Do this before wave 1
  only if cheap; it is required before wave 3. If it fails for an environment reason, escalate to the
  user -- never substitute a binary that is not built from the tag.
- **P3** confirm `withr`, `processx`, `jsonlite` are installed (no new dependency).
- **P4** re-run the byte-identical replay (recon above) in the primary checkout and record the result in
  `STATE_2.md`; if any file differs, stop -- the capture contract assumption is broken.

## 5. Task specs

### 2.1.1 -- `R/drift.R`: capture, read and diff a help tree

- **Repo:** `/home/andrew/AI/terriocli`, **primary checkout** (not a worktree).
- **Files in scope:** create `R/drift.R`. Scratch: `.development/2.1.1/`.
- **Depends on:** nothing.
- **Spec:** Internal helpers, dot-prefixed, `@noRd`, base R plus `processx`. No new Imports.
  - `.capture_help_tree(bin, out_dir)`: walk the command tree from the root using
    `.list_subcommands()` on `<bin> --help`, skipping only `help`; write each help text to
    `file.path(out_dir, gsub(" ", "-", key, fixed = TRUE), ".txt")` with `writeLines()`, root as
    `_root.txt`. Use `processx::run(bin, c(words, "--help"), error_on_status = FALSE)` and stop with a
    clear message on non-zero status (mirror `build/build_specs.R:13-20`). Return the keys invisibly.
  - `.capture_help_key(text)`: the command key for one help text, read from its `Usage:` line
    (`"Usage: terrio vsi delete [OPTIONS]"` -> `"vsi delete"`; a `Usage:` line with no command word,
    i.e. the root `"Usage: terrio <COMMAND>"`, -> `"_root"`). Never invert the dashes in a filename
    (D-22).
  - `.read_help_tree(dir)`: named list key -> character vector of lines for every `*.txt`, keyed by
    `.capture_help_key()`. Error (`call. = FALSE`) if the directory is missing or has no `*.txt`.
  - `.diff_help_trees(old, new)`: both are named lists of help lines (as from `.read_help_tree`).
    Parse each with `.parse_terrio_help(text, key)` inside `tryCatch`; collect parse failures by side.
    Return a list with `commands_added`, `commands_removed` (character vectors of keys),
    `options_added`, `options_removed` (character `"<key> <flag-or-name>"`), `changed` (data.frame with
    `command`, `field`, `old`, `new` over `name`, `description`, `type`, `default_value`, `required`,
    `repeatable`, `nargs`), `parse_failed` (data.frame `command`, `side`, `message`), and
    `root_changed` / `mcp_changed` (logical, from byte comparison of the raw lines). `access_mode` is
    not compared (D-24). Exclude `_root` and `mcp` from the parsed comparison (D-21).
  - `.format_drift(diff, from, to)`: markdown with a `# Drift: <from> -> <to>` heading, a summary table
    of counts, then these exact headings for non-empty classes: `## Commands added`,
    `## Commands removed`, `## Options added`, `## Options removed`, `## Changed`,
    `## Parse failures`, each with `- ` bullets. An empty diff renders exactly `No drift.`
  - `.drift_is_empty(diff)`: TRUE when every class is empty.
- **Constraints:** do not touch `R/spec_parse.R`, `R/registry.R`, the generated wrappers, or
  `build/build_specs.R`. Do not export anything. Do not write your own help parser -- reuse
  `.parse_terrio_help()`.
- **Anchors:** `R/spec_parse.R` (`.list_subcommands`, `.parse_terrio_help`, `.help_lines`);
  `build/build_specs.R:13-45` (walk); `R/generate.R` (internal-helper style); `R/binary.R` (processx
  error handling).
- **Acceptance:**
  ```
  Rscript -e 'devtools::load_all(quiet=TRUE);
    d <- .read_help_tree("/home/andrew/AI/terriocli/planning/ref2/help-48844b1");
    stopifnot(length(d) == 130L);
    stopifnot("vsi delete" %in% names(d), "update-raster" %in% names(d));
    stopifnot(.drift_is_empty(.diff_help_trees(d, d)));
    cat(.format_drift(.diff_help_trees(d, d), "x", "x")); cat("\n")'
  ```
  Prints `No drift.`; exit 0; `Rscript -e 'devtools::load_all(quiet=TRUE)'` emits no warning.
- **Targeted test:** the acceptance command (no binary).

### 2.1.2 -- Stage the `48844b1` help baseline

- **Repo:** `/home/andrew/AI/terriocli`, **primary checkout** (not a worktree).
- **Files in scope:** edit `planning/ref2/.gitignore`; stage `planning/ref2/help-48844b1/`.
  Scratch: `.development/2.1.2/`.
- **Depends on:** nothing.
- **Spec:** replace the blanket `*` with rules that keep the committed baseline and future worklists
  tracked while everything else stays ignored:
  ```
  *
  !.gitignore
  !help-48844b1/
  !help-48844b1/*.txt
  !drift-*.md
  ```
  The help-tree negation is scoped to `help-48844b1/` on purpose: a wildcard would also un-ignore the
  superseded `help-661ca01/` tree (129 files), contradicting H4 and D-25. A future baseline is
  un-ignored by editing this file at re-pin time, which is the deliberate act D-18 describes.
  Stage `.gitignore` and exactly the 130 `.txt` files (`git add -f` if the negations need it). The
  orchestrator commits; do not run `git commit`.
- **Constraints:** do not stage `help-661ca01/`, `mcp_tools_list_*.json` or `terrio_issue_289.md` (H4).
  Do not modify any capture content.
- **Anchors:** `planning/ref2/.gitignore`; `git check-ignore -v planning/ref2/help-48844b1/warp.txt`.
- **Acceptance:**
  ```
  test "$(git ls-files planning/ref2/help-48844b1 | wc -l)" -eq 130
  test -z "$(git ls-files --others --exclude-standard planning/ref2)"
  test -z "$(git ls-files planning/ref2 | grep '\.json$')"
  ```
  All three exit 0; `git status --porcelain planning/ref2` lists only `A`-mode entries.
- **Targeted test:** the acceptance commands.

### 2.2.1 -- `make capture` and `make drift`

- **Repo:** `/home/andrew/AI/terriocli`
- **Files in scope:** create `build/capture_help.R`, `build/drift.R`; edit `Makefile`, `AGENTS.md`.
  Scratch: `.development/2.2.1/`.
- **Depends on:** 2.1.1, 2.1.2.
- **Spec:**
  - `build/capture_help.R`: `devtools::load_all(quiet = TRUE)`; read `TERRIO_BIN` (stop with the
    `build/build_specs.R:9-11` wording when unset, missing, or `file.access(bin, 1) != 0` -- H8),
    `OUT` (default `planning/ref2/help-$REF`), `REF` (stop if empty and `OUT` unset). Call
    `.capture_help_tree()`; message the count and the output directory.
  - `build/drift.R`: `devtools::load_all(quiet = TRUE)`; `OLD` (default
    `planning/ref2/help-48844b1`), `NEW` (default `planning/ref2/help-$REF`), optional `OUT` file
    (empty = stdout only). Read both trees, diff, print the markdown, `writeLines()` it when `OUT` is
    set, then `quit(status = if (.drift_is_empty(diff)) 0L else 1L)`.
  - `Makefile`: `capture` and `drift` phony targets. GNU make exports command-line variables to the
    recipe environment, which is how `REF=`/`OUT=` reach the scripts -- say so in a comment; do not add
    `export` plumbing. Add both targets to the `help` output. `make drift` will exit 2 on drift
    (H9); do not try to force 1. Leave `spec`, `regen`, `docs`, `test`, `check`, `clean` untouched.
  - `AGENTS.md`: two lines under `## Commands` for `make capture` and `make drift`, noting both need
    `TERRIO_BIN` and that `make drift` fails on drift.
- **Constraints:** do not add the targets to `check` (D-18). `build/*.R` must not contain diff logic
  (H1). `make spec` behaviour must not change.
- **Anchors:** `Makefile` (`spec`, `help`); `build/build_specs.R:1-21`; `AGENTS.md` `## Commands`.
- **Acceptance:**
  ```
  tmp=/home/andrew/AI/terriocli/.development/2.2.1/cap
  TERRIO_BIN=/home/andrew/AI/terriocli/.development/bin/terrio \
    make capture REF=48844b1 OUT="$tmp"
  test "$(ls "$tmp" | wc -l)" -eq 130
  diff -r /home/andrew/AI/terriocli/planning/ref2/help-48844b1 "$tmp"   # no output
  make drift REF=48844b1                                                 # exit 0, prints "No drift."
  make help | grep -E '^  (capture|drift)'
  ```
- **Targeted test:** the acceptance commands.

### 2.2.2 -- `tests/testthat/test-drift.R`

- **Repo:** `/home/andrew/AI/terriocli`
- **Files in scope:** create `tests/testthat/test-drift.R` and
  `tests/testthat/fixtures/help-drift/`. Scratch: `.development/2.2.2/`.
- **Depends on:** 2.1.1.
- **Spec:** unit tests for `.diff_help_trees()`, `.read_help_tree()`, `.capture_help_key()`,
  `.format_drift()`, `.drift_is_empty()`. One test per change class: command added, command removed,
  option added, option removed, changed default, changed description, changed `required`/`nargs`,
  parse failure on one side, `_root`/`mcp` excluded from the parsed diff but flagged, identical trees
  -> empty, and key recovery for a dashed command (`update-raster`) and a nested one (`vsi delete`).
  Assert on returned structures; check only `No drift.` in rendered markdown. Test
  `.capture_help_tree()` only with `testthat::local_mocked_bindings()` on `processx::run`, mirroring
  `mock_run` in `tests/testthat/test-binary.R`.
- **Constraints:** no test may write outside `tempdir()` (creating the fixtures is expected); no
  binary, no network; do not source `build/` (H1); do not edit `R/drift.R` -- if the API is wrong, ask
  in `## Questions`.
- **Anchors:** `tests/testthat/test-binary.R` (`mock_run`, `local_mocked_bindings` usage);
  `tests/testthat/helper-specs.R` (fixture style); `tests/testthat/test-spec_parse.R` (help fixtures).
- **Acceptance:**
  ```
  Rscript -e 'devtools::test(filter = "drift")'   # PASS >= 10, SKIP 0, FAIL 0
  ```
  Record the exact counts in the report.
- **Targeted test:** `devtools::test(filter = "drift")`.

### 2.3.1 -- Capture `v0.6.0` and write the re-pin worklist

- **Repo:** `/home/andrew/AI/terriocli`
- **Files in scope:** create `planning/ref2/drift-704f4d6.md`; create
  `.development/help-704f4d6/` (ignored, not committed -- D-25). Scratch: `.development/2.3.1/`.
- **Depends on:** 2.1.2, 2.2.1, 2.2.2. Requires the P2 binary path from `STATE_2.md`.
- **Spec:**
  1. `TERRIO_BIN=<P2 path> make capture REF=704f4d6 OUT=.development/help-704f4d6`.
  2. `make drift REF=704f4d6 NEW=.development/help-704f4d6 OUT=planning/ref2/drift-704f4d6.md`
     (expect a non-zero exit; that is the point). Run it as `if make ...; then echo NO-DRIFT; fi` so a
     shell that aborts on error still reaches the next step.
  3. Append a `## Classification needed` section listing every key in `commands_added` that is missing
     from `build/access_overrides.json`, as a markdown table `key | description | in overrides?`,
     computed in code (compare space-separated keys; 51 of 125 override keys contain spaces).
  4. Stage the worklist file. The orchestrator commits.
- **Constraints:** do not edit `build/access_overrides.json`, `inst/specs/`, generated wrappers, or
  `R/spec_parse.R` (H7). Do not recapture over `help-48844b1/` -- it stays exactly as committed. Do not
  commit `.development/help-704f4d6/` (D-25). If a v0.6.0 command's help fails to parse, record it as a
  finding; do not change the parser.
- **Anchors:** `planning/ref2/drift-704f4d6.md` (the file being written); `build/access_overrides.json`
  (keys only); `planning/BACKLOG.md` §2.
- **Acceptance:**
  ```
  test "$(ls /home/andrew/AI/terriocli/.development/help-704f4d6 | wc -l)" -ge 130
  test -s planning/ref2/drift-704f4d6.md
  if make drift REF=704f4d6 NEW=.development/help-704f4d6 >/dev/null 2>&1; then
    echo "unexpected: no drift" >&2; exit 1
  fi
  grep -q '^## Commands added' planning/ref2/drift-704f4d6.md
  grep -q '^## Classification needed' planning/ref2/drift-704f4d6.md
  test -z "$(git status --porcelain planning/ref2/help-48844b1)"
  ```
  Plus a manual cross-check recorded in the report: the `Commands added` count in the summary table
  equals the bullet count under that heading, and equals the classification table's row count plus the
  added commands already present in `build/access_overrides.json`.
- **Targeted test:** the acceptance block.

## 6. Wave-end checks (orchestrator)

- After W1: `devtools::test()` still 625 PASS; `R CMD check --no-manual` 0 errors / 0 warnings.
- After W2: `devtools::test()` 625 + drift tests, 0 fail; `R CMD check --no-manual` 0/0.
- After W3: same, plus the W3 acceptance block.
- One commit per task, conventional message, no wave or orchestration number. Run
  `devtools::document()` only if a task touched roxygen in `R/` (none should export anything).
- `STATE_2.md` is orchestrator-owned: workers report text, the orchestrator appends it. Two parallel
  workers must never edit the same tracked file.
