# EXECUTION PLAN 3 -- native usage parity

Orchestration 3. Circled goal `G19` from `planning/GOALS.md`.
Orchestration 2 stays as history; this plan consumes its `make capture` / `make drift` tooling.

## 1. Goal and scope

**Goal.** Establish exactly what changes if terriocli stops parsing `--help` and reads terrio's native
`--json-usage` instead. For one binary, build both specs, compare them field by field, regenerate the
wrappers from each, and classify every difference as *intended* (native is more precise), *mapper bug*
(to fix), or *upstream gap* (to record). The output is a defensible answer to D-02 -- "swapping the
parser must not change generated wrappers" -- which today is simply assumed.

**Why the criterion changed.** The help parser infers an option's type from its `[default: ...]`
string, so `warp --tr` is `string`. Native declares it `number`. That single difference class affects
roughly 670 options, so byte-identical wrappers are arithmetically impossible and would be the wrong
target anyway: the native type is the correct one, and it fixes a known backlog item. Parity therefore
means "identical except an enumerated allowlist", not "identical".

**In scope.**

- `R/spec_native.R`: map one `--json-usage` document into spec `Usage` objects.
- `R/spec_build.R`: one place that builds a spec from either source.
- `build/build_specs.R` becomes a thin wrapper; `TERRIO_USAGE_SOURCE` selects the source.
- `make spec-native`, `build/compare_sources.R`, `planning/ref2/native-usage-gap.md`.
- Tests for the mapper and the builder, with a fixture payload and no binary.

**Out of scope.**

- Any change in `/home/andrew/AI/terrio`. The gap list is a deliverable for G20, not a patch.
- Re-pinning, reclassifying commands, or changing `build/access_overrides.json` (G2).
- Switching the default source. `make spec` keeps parsing help until a release ships the flag (G11).
- Moving `family`, `semantics`, `access_mode`, `geo_type` out of the override file (D-31).
- MCP schema changes, CI, ADRs, vignettes.

**Verbatim constraints from the user.**

- "Compare against the same binary" -- parity is measured between help-parse and native for one
  `TERRIO_BIN`, never against the committed `48844b1` spec.
- "Filter to the 125 classified commands" -- no new classification in this plan.

## 2. Decision log (2026-10-31)

| ID | Decision | Why |
| --- | --- | --- |
| D-27 | Parity compares help-parse vs native for the **same binary**. Deltas against the committed spec are reported separately as pin drift. | User choice. Isolates mapper correctness from the 47-commit pin gap. |
| D-28 | Both sources filter to the 125 keys in `build/access_overrides.json` plus the group parents that contain them. The 25 new v0.6.0 commands are skipped. | User choice. `build_specs.R` already refuses unclassified commands; classifying them is G2. |
| D-29 | Mapping and building logic live in `R/spec_native.R` and `R/spec_build.R`; `build/*.R` stay thin. | `AGENTS.md` forbids tests sourcing `build/`; same split as `R/drift.R`. |
| D-30 | `TERRIO_USAGE_SOURCE` defaults to `help`. Unset behaviour of `make spec` must stay byte-identical for the pinned 0.5.0 binary. | D-02: the swap waits for a release (G11). |
| D-31 | `build/access_overrides.json` stays the owner of `family`, `semantics`, `access_mode` and `geo_type` patches. The mapper emits parser-equivalent placeholders, never policy. | Consumer policy, not CLI facts; keeps the upstream PR to mechanical fields. |
| D-32 | This plan never edits the terrio checkout. Findings go to `planning/ref2/native-usage-gap.md` for G20. | Keeps the plan single-repo and reviewable. |
| D-33 | **Serial execution: one worker at a time.** Waves 2-4 each hold a single task. | `.development/` is gitignored (binary and dump are invisible in worktrees), and `devtools::load_all()` in one worker can load `R/spec_build.R` while another writes it. Supersedes the 2-concurrent rule for this orchestration. |
| D-34 | Parity is a **normalized spec comparison plus an allowlisted wrapper diff**, not a bare `diff -r`. Allowlist classes: precise numeric `type`/`geo_type`, missing `aliases`, missing `repeatable` on open-count options. | A wrapper-only diff cannot see `flag`/`nargs`/`geo_type`/`repeatable`, which `R/job.R` and `R/mcp_schema.R` consume. |
| D-35 | The mapper emits parser-equivalent types for paths (`string`), letting overrides promote to `dataset`. | `.apply_overrides()` resets `dataset` back to `string` unless `geo_type` is a dataset type; promoting in the mapper would silently break parity. |
| D-36 | **Re-scope:** terrio 0.6.0's clap long `--help` layout is in scope. `R/spec_parse.R` learns it (task 3.5.1) before the parity run (3.6.1). The build keeps using `--help`, never `-h`. | `-h` prints truncated descriptions, which would silently degrade every wrapper description. The parser must handle what terrio actually prints, and G2 is blocked by the same gap. |

## 3. Recon notes and hazards

Verified 2026-10-31 against the branch binary (`f39700f`, rebased on `origin/main` `0baba2f`):

- Native arg keys: `name`, `flag`, `positional`, `required`, `type`, `description`, `category`,
  `metavar`, `min_count`, `max_count`, `choices`, `default` -- all optional except `name`/`positional`.
- Native command keys: `name`, `full_path` (**array**, e.g. `["terrio","vsi","delete"]`),
  `description`, `sub_algorithms`, `input_arguments`, `output_arguments`, `input_output_arguments`.
- The tree has **155 nodes / 150 leaves** and groups `lineref`, `filter`, `vsi`, `sozip` (the last is
  nested at `vsi sozip`); the committed spec has 128 / 125.
- `build/access_overrides.json`: every entry has `family` and `semantics`; `access_mode`/`geo_type`/
  `repeatable` appear on all 235 positional entries and on 28 option patches. **No `aliases` key
  exists anywhere**, and options never carry `repeatable`.
- `R/generate.R` reads `positional`, `position`, `name`, `type`, `description`, `default_value`,
  `choices`, `access_mode`, `family`, `semantics`. It never reads `aliases`, `flag`, `nargs`,
  `repeatable`, `required`, `geo_type`, `metavar`, `min_count`, `max_count`.
- `R/job.R` renders from `flag`, `nargs`, `repeatable`; `R/mcp_schema.R` reads `repeatable`,
  `min_count`, `max_count`, `nargs`, `geo_type`.
- `--tr` is native `type: number`, `min_count: 2`, `max_count: 2`; the committed spec has
  `type: string`, `nargs: 2`.
- `terrio <cmd> --json-usage` returns just that subtree; a bare call returns the whole tree.

Hazards:

- **H1 -- the binary is unreleased and moving.** `f39700f`, 2 commits behind `origin/main`. Record the
  SHA in `STATE_3.md`; every number is reported against it.
- **H2 -- 150 vs 125.** Unfiltered, `build_specs.R` stops on "Commands with no override". The filter
  must run **before** `.check_override_keys()`, on both sources.
- **H3 -- group parents.** Keep only group nodes with a kept leaf: `vsi`, `lineref`, `filter`. Drop
  `vsi sozip` (no kept leaf) and never emit `_root`. The same rule must apply to both sources, or the
  key sets differ for a reason that is not the mapper's.
- **H4 -- argument names differ.** Clap ids are dash-separated (`t-srs`); spec names are R-safe
  (`t_srs`). Positionals use the metavar, lower-cased, with each non-alphanumeric run collapsed to `_`
  (mirroring `.help_key()`), falling back to the clap id when there is no metavar. All 125 commands
  have positional overrides, so this only matters for correctness of the mapper contract.
- **H5 -- type vocabulary.** `number` -> `real`, `integer` -> `integer`, `boolean` -> `boolean`,
  `string`/`path` -> `string` (D-35). This is the one **expected** wrapper delta: options whose help
  text had no numeric default become `real`/`integer`.
- **H6 -- `default` is polymorphic.** Absent for booleans, a string for one default, an array for
  several.
- **H7 -- booleans return early.** `argument_json()` omits `metavar`/`min_count`/`max_count`/`choices`
  for `SetTrue`/`SetFalse`; emit `nargs = 0`, `min_count = 0`, `max_count = 1` (parser-equivalent).
- **H8 -- count fields mean different things.** Native `min_count`/`max_count` are clap `num_args`
  (**values per occurrence**); the spec's `min_count`/`max_count` are **occurrence bounds** (0/1 for
  options). The mapper must derive `nargs` from native and emit spec occurrence bounds that mirror
  `.parse_terrio_help()`, or every scalar option reports a false difference. Unbounded native maxima
  (`null`) map to `2147483647L` only where a value range is being described.
- **H9 -- positional indices are global.** `edit` and `crs` carry positionals in more than one bucket.
  Number positionals with a single counter across `input_arguments` -> `input_output_arguments` ->
  `output_arguments`, in document order, or `.validate_usage()` sees duplicate positions.
- **H10 -- the gap report is gitignored.** `planning/ref2/.gitignore` allows only `help-48844b1/` and
  `drift-*.md`. Task 3.4.1 must add `!native-usage-gap.md` or the deliverable is silently untracked.
- **H11 -- regression guard.** With `TERRIO_USAGE_SOURCE` unset and the 0.5.0 binary, `make spec
  SPEC_OUT=...` must reproduce the committed `inst/specs/terrio_usage.json` apart from `generated`.
  Always use `SPEC_OUT` so the committed spec is never rewritten.
- **H12 -- `choices` is sparse.** It appears only for `value_enum`/`PossibleValuesParser` arguments;
  string-coded enums such as `--resampling` carry only `default: "near"` and no `choices`. The mapper
  must handle both shapes, and the gap report must list the string-coded enums as a coverage gap
  (this is terrio GOALS G8 on the upstream side).
- **H13 -- terrio 0.6.0 changed the `--help` layout.** `--help` now prints clap's *long* form: the
  flag line carries no description, the description sits on following indented lines, `[default: ...]`
  and `[possible values: ...]` occupy their own blocks, and entries are separated by blank lines.
  `-h` still prints the old condensed form, but with truncated descriptions. `R/spec_parse.R` must
  learn the long layout from `--help`; switching the build to `-h` would silently degrade every
  wrapper description. Task 3.5.1 fixes the parser; 3.6.1 re-runs parity.

## 4. Wave table

| Wave | Theme | Tasks | Depends on |
| --- | --- | --- | --- |
| 1 | Mapper | 3.1.1 `R/spec_native.R` | pre-wave P1-P3 |
| 2 | Source switch | 3.2.1 `R/spec_build.R`, `build_specs.R`, `Makefile`, `AGENTS.md` | 3.1.1 |
| 3 | Mapper tests | 3.2.2 `test-spec_native.R` + fixtures | 3.1.1 |
| 4 | Parity harness | 3.4.1 `build/compare_sources.R`, `test-spec_build.R`, `planning/ref2/.gitignore` | 3.2.1, 3.2.2 |
| 5 | **Re-scoped: long help layout** | 3.5.1 `R/spec_parse.R` + long-layout fixtures | 3.4.1 |
| 6 | Prove it | 3.6.1 parity run + `native-usage-gap.md` | 3.5.1 |
| 7 | **Re-scoped again: count-field mapping** | 3.7.1 fix `.native_arg()` counts, re-run parity, update the report | 3.6.1 |

**Re-scope record (2026-10-31).** Task 3.4.1 aborted the parity run: terrio 0.6.0 prints clap's *long*
`--help` layout, and `R/spec_parse.R` only understands the 0.5.0 condensed layout. Measured on the
125-key set: help 651 args vs native 1974, 106 of 128 commands mismatched, 1333 args present only
natively; a read-only `-h` walk parses 1973/1974. `--help` is what the spec is built from, so this is
a parser gap, not a mapper bug. The table gained 3.5.1 (parser) and 3.6.1 (the original parity run and
report); 3.4.1 keeps the harness and unit tests it had already completed. See H13.

Waves are serial by D-33, so no file-disjointness constraint binds. Each wave still owns one task's
files exclusively; no two tasks edit the same path (checked against §5 scopes).

Pre-wave steps (orchestrator):

- **P1** record the branch binary path and SHA in `STATE_3.md`:
  `/home/andrew/AI/terrio-targets/main/debug/terrio`, `terrio 0.6.0`, branch `f39700f`.
- **P2** record the green baseline (`PASS 697`, `R CMD check` OK at `997fc4e`) and re-run it on the
  branch tip before wave 1.
- **P3** save the reference dump: `terrio --json-usage > .development/usage-f39700f.json` (done:
  913 KB, `schema_version` 0.1, 155 nodes / 150 leaves). Workers read it instead of re-running.

## 5. Task specs

### 3.1.1 -- `R/spec_native.R`: map a `--json-usage` document to spec Usages

- **Repo:** `/home/andrew/AI/terriocli`
- **Files in scope:** create `R/spec_native.R`. Scratch: `.development/3.1.1/`.
- **Depends on:** nothing.
- **Spec:** internal, dot-prefixed, `@noRd`, base R plus `jsonlite`. No exports, no new Imports.
  Five functions:

  - `.native_tree(doc)`: depth-first walk of `sub_algorithms`, returning `key -> node` where key is
    `paste(node$full_path[-1], collapse = " ")`; the root (empty path) is key `"_root"`. Keys are
    unique; stop with `call. = FALSE` on a duplicate.

  - `.native_key_set(keys, keep)`: `keys` in document order; keep leaves in `keep`, plus only group
    nodes with a kept descendant; never `"_root"` (H3). Returns the filtered key vector.

  - `.native_arg(a, position)`: one spec `Arg`. Rules: `name` per H4; `flag` = `a$flag` or `NULL`;
    `aliases` = `list(a$flag)` when non-NULL else `list()`; `type` per H5; `geo_type` = the mapped
    type for options and `"string"` for positionals (parser-equivalent, D-31); `access_mode` =
    `"none"` for options, `"read_only"` for positionals; `position` = the passed integer for
    positionals, `NULL` otherwise; `nargs` = `min_count` when it equals `max_count` and is non-zero,
    `1` when either is missing at that value, `0` for booleans (H7); `repeatable` = `FALSE`;
    `min_count`/`max_count` per H7/H8; `metavar` (`NULL` when absent); `description` (empty string
    when absent); `required` (`TRUE` for positionals, else `a$required %||% FALSE`);
    `positional`; `default_value` per H6; `choices` (empty list when absent);
    `create_when_arg_present` = `NULL`; `update_when_arg_present` = `list()`.

  - `.native_usage(node, key, doc_order)`: one `Usage`. `name` = last key word; `full_path` =
    `paste("terrio", key)` (root would be `"terrio"`, but the root is never emitted); `description`;
    `family` = `NA_character_`; `semantics` = the same placeholder list `.parse_terrio_help()` uses;
    `subalgorithms` from child `name`/`description`; arguments bucketed from the native buckets with a
    **single global positional counter** in the order input -> input_output -> output (H9).

  - `.native_spec(doc, keep)`: `list(commands = <named list>)` in `.native_key_set()` order; groups
    carry `subalgorithms` and no arguments.
- **Constraints:** do not touch `R/spec_parse.R`, `R/spec_overrides.R`, `build/`, or any wrapper. Do
  not apply overrides here -- `.apply_overrides()` stays the only place that does.
- **Anchors:** `R/spec_parse.R` (arg construction, the placeholder `semantics` list, `.help_key`);
  `R/spec_overrides.R` (`.apply_overrides`, field names); `docs/spec-format.md` §Arg.
- **Acceptance:**
  ```
  Rscript -e 'devtools::load_all(quiet=TRUE);
    doc <- jsonlite::read_json("/home/andrew/AI/terriocli/.development/usage-f39700f.json",
                               simplifyVector = FALSE);
    tr <- .native_tree(doc);
    stopifnot(identical(tr[["_root"]]$name, "terrio"));
    keys <- .native_key_set(names(tr), c("warp", "vsi delete"));
    stopifnot(identical(keys, c("warp", "vsi", "vsi delete")));   # document order, parent kept
    sp <- .native_spec(doc, c("warp", "vsi delete"));
    stopifnot(identical(names(sp$commands), keys));
    w <- sp$commands[["warp"]];
    stopifnot(identical(w$full_path, "terrio warp"));
    a <- Filter(function(x) identical(x$name, "tr"), w$input_arguments)[[1]];
    stopifnot(identical(a$flag, "--tr"), identical(a$type, "real"), identical(a$nargs, 2L),
              identical(a$geo_type, "real"));
    b <- Filter(function(x) identical(x$name, "resampling"), w$input_arguments)[[1]];
    stopifnot(identical(b$default_value, "near"), length(b$choices) == 0L);
    cat("ok\n")'
  ```
  Prints `ok`; exit 0. (Adjust the expected key order only if you can show the document order
  differs; do not sort.)
- **Targeted test:** the acceptance command (reads the saved dump; no binary call).

### 3.2.1 -- `TERRIO_USAGE_SOURCE`: build the spec from either source

- **Repo:** `/home/andrew/AI/terriocli`
- **Files in scope:** create `R/spec_build.R`; edit `build/build_specs.R`, `Makefile`, `AGENTS.md`.
  Scratch: `.development/3.2.1/`.
- **Depends on:** 3.1.1.
- **Spec:**
  - `R/spec_build.R`:
    - `.help_spec(bin, keys = NULL)`: the walk and parse currently inlined in `build/build_specs.R`
      (root help, `.list_subcommands()` recursion skipping `help`/`mcp`, `.parse_terrio_help()`), with
      group parents kept as today. When `keys` is non-NULL, apply H3's rule identically to the native
      side (leaves in `keys`, groups with a kept descendant, no `_root`).
    - `.native_spec_from_bin(bin, keys = NULL)`: one `processx::run(bin, "--json-usage")`, stop with a
      clear message on non-zero status, `jsonlite::read_json(simplifyVector = FALSE)`, then
      `.native_spec()`.
    - `.build_spec(bin, source = c("help", "native"), keys = NULL, commit = "unknown")`: dispatch;
      filter by `keys` **before** validation (H2); intersect the override set with `keys` when `keys`
      is non-NULL so `.check_override_keys()` does not report the unbuilt commands as `extra`;
      `.apply_overrides()` per command (group parents with `NULL`); `.validate_usage()`;
      `.check_override_keys()` on the leaves.
    - `.spec_document(commands, version, commit, source, date = Sys.Date())`: the wrapper object with
      `terrio_version`, `terrio_commit`, `source`, `generated`, `commands`. `source` is
      `"help-parse"` or `"json-usage"`.
  - `build/build_specs.R`: becomes thin -- `devtools::load_all(quiet = TRUE)`; read `TERRIO_BIN`,
    `TERRIO_COMMIT`, `TERRIO_USAGE_SOURCE` (default `help`), optional `TERRIO_SPEC_KEYS`
    (comma-separated, empty = all), optional `SPEC_OUT` (default
    `inst/specs/terrio_usage.json`); build, write with the same `jsonlite::write_json(...)` arguments
    (`auto_unbox = TRUE, pretty = TRUE, null = "null"`); message the path actually written.
  - `Makefile`: `spec-native` target that runs the same script with `TERRIO_USAGE_SOURCE=native`; add
    to `help`. `spec` unchanged.
  - `AGENTS.md`: one line for `make spec-native`, stating it is a parity tool and that `make spec`
    stays help-parsed until G11.
- **Constraints:** `make spec` with `TERRIO_USAGE_SOURCE` unset must be byte-identical to today (H11)
  -- same key order, same write arguments, same `source: "help-parse"`. Do not edit
  `build/access_overrides.json`. Never write `inst/specs/` during acceptance; use `SPEC_OUT`.
- **Anchors:** `build/build_specs.R:1-94`; `R/spec_overrides.R` (`.apply_overrides`,
  `.validate_usage`, `.check_override_keys`); `Makefile` (`spec`, `help`).
- **Acceptance:**
  ```
  mkdir -p .development/3.2.1
  TERRIO_BIN=/home/andrew/AI/terriocli/.development/bin/terrio TERRIO_COMMIT=48844b1 \
    SPEC_OUT=.development/3.2.1/spec-help.json make spec
  diff .development/3.2.1/spec-help.json inst/specs/terrio_usage.json | grep -c '"generated"'   # 2
  diff <(grep -v '"generated"' .development/3.2.1/spec-help.json) \
       <(grep -v '"generated"' inst/specs/terrio_usage.json) > /dev/null && echo "H8 ok"
  TERRIO_BIN=/home/andrew/AI/terrio-targets/main/debug/terrio \
    TERRIO_USAGE_SOURCE=native TERRIO_SPEC_KEYS="warp,vsi delete" \
    SPEC_OUT=.development/3.2.1/native-small.json make spec-native
  Rscript -e 'x <- jsonlite::read_json(".development/3.2.1/native-small.json", simplifyVector = FALSE);
              stopifnot(identical(names(x$commands), c("warp", "vsi", "vsi delete")),
                        identical(x$source, "json-usage")); cat("ok\n")'
  make help | grep -q '^  spec-native'
  git status --porcelain inst/specs/   # empty
  ```
  Run under `bash` (the `diff <(...)` forms are bash-only). The `spec-help.json` comparison is done
  after removing the `generated` line from both sides; `grep -c` must report exactly 2.
- **Targeted test:** the acceptance block.

### 3.2.2 -- `tests/testthat/test-spec_native.R`

- **Repo:** `/home/andrew/AI/terriocli`
- **Files in scope:** create `tests/testthat/test-spec_native.R` and
  `tests/testthat/fixtures/json-usage/` (a small saved payload). Scratch: `.development/3.2.2/`.
- **Depends on:** 3.1.1.
- **Spec:** unit tests over a fixture document covering: a leaf with positionals and options; a group
  with two subcommands; a boolean flag (no `metavar`/counts); a multi-value option (`--tr`); a
  defaulted enum with `choices` and one without (H12); a dashed flag id (`--t-srs`); an argument with
  `max_count: null`; a
  command excluded by the key filter; a positional with a two-word metavar. Assertions:
  `.native_tree()` keys and `_root`; `.native_key_set()` document order, group retention (H3),
  `_root` exclusion; `.native_arg()` name derivation (H4), type mapping (H5), `nargs`/counts (H7/H8),
  `default_value` shape (H6), `aliases`, `geo_type`; `.native_usage()` bucket placement and the global
  positional counter (H9); `.native_spec()` command set and group shape.
- **Constraints:** no binary, no network, no `build/` sourcing; writes only under `tempdir()`;
  do not edit `R/spec_native.R` -- if the API is wrong, ask in `## Questions`.
- **Anchors:** `tests/testthat/test-drift.R` (fixture and mocking style); `tests/testthat/helper-specs.R`;
  `docs/spec-format.md` §Arg.
- **Acceptance:** `Rscript -e 'devtools::test(filter = "spec_native")'` -> FAIL 0 / SKIP 0, PASS >= 14.
- **Targeted test:** the same command.

### 3.4.1 -- Parity harness and builder tests (done)

- **Status: done 2026-10-31, commit ea676be.** Delivered `build/compare_sources.R`,
  `tests/testthat/test-spec_build.R` (21 assertions) and the `!native-usage-gap.md` negation in
  `planning/ref2/.gitignore`.
- **Superseded here:** the original steps 3 (run the parity) and 4 (write the gap report) moved to
  **3.6.1** after the re-scope recorded in §4. Steps 1, 2 and 5 below are the delivered scope; the
  harness gained an early guard that stops with an explicit message when the built help spec has
  fewer than half the native argument count (the H13 symptom).
- **Repo:** `/home/andrew/AI/terriocli`
- **Files in scope:** create `build/compare_sources.R`, `tests/testthat/test-spec_build.R`;
  edit `planning/ref2/.gitignore`. Scratch: `.development/3.4.1/`.
- **Depends on:** 3.2.1, 3.2.2.
- **Spec:**
  1. `planning/ref2/.gitignore`: add `!native-usage-gap.md` so the deliverable is tracked (H10).
  2. `build/compare_sources.R` (`devtools::load_all()`), env `TERRIO_BIN` (required), `TERRIO_COMMIT`
     (default `unknown`), `KEYS` (default: the `build/access_overrides.json` keys). Steps:
     - build both specs with `.build_spec()` into `.development/3.4.1/{help,native}.json`;
     - assert both have the same command key set; print it, and stop with a clear message if they
       differ;
     - normalize every command/arg to the 19 spec fields and emit a delta table
       `command | argument | field | help | native | class`, where `class` is `same`, `intended`
       (allowlisted), `differs` or `native-missing`;
     - regenerate wrappers from each into two `tempfile()` dirs via
       `.generate_wrappers(spec_path, out_dir)`; assert each produced the same number of
       `terrio_*.R` files; compute the textual diff; classify each differing hunk as `intended` when
       every changed line in it is a roxygen line containing `Type:`, else `differs`;
     - print a summary (`keys`, `fields same/intended/differs`, `wrappers identical yes/no`) and exit
       0 when there are no `differs` entries, 1 otherwise.
     - The allowlist for `intended` is explicit in code: `type`/`geo_type` on an argument whose native
       type is `number` or `integer` while help says `string`; `aliases` (native has no short flags);
       `repeatable` on an argument whose native `max_count` is `null` or `> 1`.
  3. Run it against the branch binary; record the exact exit code and counts.
  4. `planning/ref2/native-usage-gap.md` with these exact headings, in order:
     `## Binary`, `## Summary`, `## Fields`, `## Wrapper diff`, `## For the upstream PR`.
     `## Fields` is a table with one row per spec field, `supplied`/`derivable`/`not supplied`, and
     where it is owned (mapper, overrides, or upstream). `## For the upstream PR` lists only what
     terrio must add, each with the terriocli consequence if it is not added. Every number must come
     from the run.
  5. `tests/testthat/test-spec_build.R`: builder-level tests with no binary -- `.spec_document()`
     shape and `source` mapping, key filtering before validation (H2), override intersection with
     `TERRIO_SPEC_KEYS`, and `.build_spec()` rejecting an unknown source with `call. = FALSE`.
- **Constraints:** do not edit `build/access_overrides.json`, `inst/specs/`, `R/spec_parse.R`,
  `R/spec_native.R`, `R/spec_build.R`, the wrappers, or anything in `/home/andrew/AI/terrio`. If a
  difference is a genuine mapper bug, report it in `## Questions`; do not adjust the mapper (out of
  scope) and do not widen the allowlist to make the run green.
- **Anchors:** `R/spec_build.R`, `R/spec_native.R`, `R/generate.R` (`.generate_wrappers`);
  `planning/ref2/drift-704f4d6.md` (report style); `docs/spec-format.md` §Arg.
- **Acceptance:**
  ```
  rc=0
  TERRIO_BIN=/home/andrew/AI/terrio-targets/main/debug/terrio TERRIO_COMMIT=f39700f \
    Rscript build/compare_sources.R || rc=$?
  echo "exit=$rc"
  test -s planning/ref2/native-usage-gap.md
  for h in '## Binary' '## Summary' '## Fields' '## Wrapper diff' '## For the upstream PR'; do
    grep -q "^$h" planning/ref2/native-usage-gap.md || echo "missing: $h";
  done
  Rscript -e 'devtools::test(filter = "spec_build")'   # FAIL 0, SKIP 0
  test -z "$(git status --porcelain inst/specs/ R/terrio_*.R)"
  git check-ignore -q planning/ref2/native-usage-gap.md && echo "STILL IGNORED (H10)" || echo "tracked"
  ```
  `exit=1` is acceptable **only if** the report's `## Summary` states that count and `## Fields`
  explains every `differs` row. `exit=0` must be accompanied by `differs == 0` in the report.
- **Targeted test:** the acceptance block.

### 3.5.1 -- `R/spec_parse.R` understands clap's long `--help` layout

- **Repo:** `/home/andrew/AI/terriocli`
- **Files in scope:** edit `R/spec_parse.R`, `tests/testthat/test-spec_parse.R`; create
  `tests/testthat/fixtures/help-long/` (2-3 captures from the 0.6.0 branch binary). Scratch:
  `.development/3.5.1/`.
- **Depends on:** 3.4.1.
- **Spec:** terrio 0.6.0 prints clap's long layout (H13). Support both layouts in
  `.parse_terrio_help()`:
  - an argument or option entry may have its label line alone, with the description on the following
    indented lines, and entries separated by blank lines;
  - `[default: ...]` and `[possible values: ...]` may appear as their own indented blocks after the
    description, and must feed `default_value` and `choices` exactly as the condensed form does;
  - multi-line descriptions join with a single space; a blank line inside an entry must not truncate
    the description.
  Keep the condensed (0.5.0) path byte-identical: the committed captures must parse to the same
  values as today.
  Capture three commands with the branch binary directly (`as-features`, `warp`, `vsi delete`) into
  `tests/testthat/fixtures/help-long/`; the condensed fixtures already in `tests/testthat/fixtures/help/`
  remain the regression path.
- **Constraints:** do not change the spec field names or the semantics of the condensed layout. Do not
  edit `build/`, the overrides, the wrappers, or `inst/specs/`. Do not touch `R/spec_native.R` or
  `R/spec_build.R`.
- **Anchors:** `R/spec_parse.R` (`.help_args`, `.help_option_lines`, `.help_block`, `.help_lines`);
  `tests/testthat/test-spec_parse.R` (187 assertions, the regression baseline);
  `tests/testthat/fixtures/help/` (condensed captures).
- **Acceptance:**
  ```
  Rscript -e 'devtools::test(filter = "spec_parse")'          # FAIL 0, SKIP 0, PASS >= 187
  mkdir -p .development/3.5.1
  TERRIO_BIN=/home/andrew/AI/terriocli/.development/bin/terrio TERRIO_COMMIT=48844b1 \
    SPEC_OUT=.development/3.5.1/help-050.json make spec
  diff <(grep -v '"generated"' .development/3.5.1/help-050.json) \
       <(grep -v '"generated"' inst/specs/terrio_usage.json) > /dev/null && echo "0.5.0 unchanged"
  TERRIO_BIN=/home/andrew/AI/terrio-targets/main/debug/terrio \
    TERRIO_USAGE_SOURCE=help TERRIO_SPEC_KEYS="$KEYS" \
    SPEC_OUT=.development/3.5.1/help-060.json make spec
  Rscript -e 'x <- jsonlite::read_json(".development/3.5.1/help-060.json", simplifyVector = FALSE);
    n <- sum(vapply(x$commands, function(u)
           length(u$input_arguments) + length(u$output_arguments) +
           length(u$input_output_arguments), integer(1)));
    cat("entries:", length(x$commands), "args:", n, "\n");
    stopifnot(length(x$commands) >= 128, n > 1900)'      # 0.5.0 has 1969
  ```
  Both builds must succeed; the 0.5.0 spec must be unchanged; the 0.6.0 help build must produce at
  least 128 entries and well over 1900 arguments (the pre-fix count was 651).
- **Targeted test:** `devtools::test(filter = "spec_parse")` plus the acceptance block.

### 3.6.1 -- Parity run and the gap report

- **Repo:** `/home/andrew/AI/terriocli`
- **Files in scope:** edit `build/compare_sources.R` (only if the run needs it); create
  `planning/ref2/native-usage-gap.md`. Scratch: `.development/3.6.1/`.
- **Depends on:** 3.5.1.
- **Spec:** the original 3.4.1 steps 3 and 4, plus the questions resolved in `STATE_3.md`:
  1. Run `build/compare_sources.R` against the branch binary and record the exact exit code, counts
     and the `-version` string.
  2. `planning/ref2/native-usage-gap.md` with exactly `## Binary`, `## Summary`, `## Fields`,
     `## Wrapper diff`, `## For the upstream PR`, in that order. `## Fields` has one row per spec
     field with `supplied`/`derivable`/`not supplied` and the owner (mapper, overrides, upstream).
     `## For the upstream PR` lists only what terrio must add, with the terriocli consequence.
  3. Report every `differs` row. The three known residual command mismatches from the worker's `-h`
     probe (`crs` `s`/`t` vs `s_coord_epoch`/`t_coord_epoch`, `dem` bucket placement, `sieve`
     numeric flags `-4`/`-8`) are expected to appear if 3.5.1 did not cover them; record them rather
     than patching the mapper.
- **Constraints:** do not edit `R/spec_parse.R`, `R/spec_native.R`, `R/spec_build.R`,
  `R/generate.R`, `build/access_overrides.json`, `inst/specs/`, the wrappers, or anything in
  `/home/andrew/AI/terrio`. Do not widen the D-34 allowlist to make the run green.
- **Anchors:** `build/compare_sources.R`; `planning/ref2/drift-704f4d6.md` (report style);
  `R/spec_build.R`; `docs/spec-format.md` §Arg.
- **Acceptance:** the original 3.4.1 block (steps 3-4), unchanged:
  ```
  rc=0
  TERRIO_BIN=/home/andrew/AI/terrio-targets/main/debug/terrio TERRIO_COMMIT=f39700f \
    Rscript build/compare_sources.R || rc=$?
  echo "exit=$rc"; echo "rc=$rc" > .development/3.6.1/rc
  test -s planning/ref2/native-usage-gap.md
  for h in '## Binary' '## Summary' '## Fields' '## Wrapper diff' '## For the upstream PR'; do
    grep -q "^$h" planning/ref2/native-usage-gap.md || echo "missing: $h";
  done
  Rscript -e 'devtools::test(filter = "spec_build")'   # FAIL 0, SKIP 0
  test -z "$(git status --porcelain inst/specs/ R/terrio_*.R)"
  git check-ignore -q planning/ref2/native-usage-gap.md && echo "STILL IGNORED (H10)" || echo "tracked"
  ```
  `exit=1` is acceptable **only if** `## Summary` states the `differs` count and `## Fields` explains
  every `differs` row. `exit=0` requires `differs == 0`. `missing:` lines are failures.
- **Targeted test:** the acceptance block.

### 3.7.1 -- Correct the count-field mapping and re-run parity

- **Repo:** `/home/andrew/AI/terriocli`
- **Files in scope:** edit `R/spec_native.R`, `tests/testthat/test-spec_native.R`,
  `planning/ref2/native-usage-gap.md`. Scratch: `.development/3.7.1/`.
- **Depends on:** 3.6.1.
- **Why:** the 3.6.1 run reported 1974 `differs` rows, 1697 of them `min_count`/`max_count`. The
  mapper treated native `min_count`/`max_count` (clap `num_args`: **values per occurrence**) as the
  spec's `min_count`/`max_count` (**occurrence bounds**). That is a mapper defect, not a payload gap,
  and it must be fixed before the gap report informs G20.
- **Spec:**
  - `.native_arg()`: derive `nargs` from native (`min == max` -> that value; `min < max` -> `min`;
    absent -> `1`; boolean -> `0`). Emit spec `min_count`/`max_count` as occurrence bounds matching
    `.parse_terrio_help()` for the same shape: options `0`/`1`, positionals `1`/`1`, booleans
    `0`/`1`. Keep `repeatable = FALSE` (overrides still patch positionals).
  - Where native is unbounded (`max_count: null`) and the value is being described as a range, keep
    `2147483647L` in `nargs` only; never in the occurrence fields.
  - Update the mapper tests to pin the new convention, including a scalar option, a fixed-arity
    option (`--tr` 2/2), a variadic positional (`paths` 2/null), and a boolean.
  - Re-run `build/compare_sources.R`, then update `planning/ref2/native-usage-gap.md` numbers and the
    `## Fields` explanations. Do not change the report's structure, its five headings, or the
    "Known residuals" paragraph.
- **Constraints:** do not edit `R/spec_parse.R`, `R/spec_build.R`, `R/generate.R`,
  `build/compare_sources.R`, `build/access_overrides.json`, `inst/specs/`, the wrappers, or anything
  in `/home/andrew/AI/terrio`. Do not widen the D-34 allowlist. If a `differs` row remains after the
  fix, it stays in the report with its cause.
- **Anchors:** `R/spec_native.R` `.native_arg()`; `R/spec_parse.R` (the count fields it emits for
  options, positionals and booleans); `docs/spec-format.md` §Arg; `tests/testthat/test-spec_native.R`.
- **Acceptance:**
  ```
  Rscript -e 'devtools::test(filter = "spec_native")'    # FAIL 0, SKIP 0, PASS >= 87
  mkdir -p .development/3.7.1
  rc=0
  TERRIO_BIN=/home/andrew/AI/terrio-targets/main/debug/terrio TERRIO_COMMIT=f39700f \
    Rscript build/compare_sources.R || rc=$?
  echo "exit=$rc"
  grep -c $'\tdiffers$' .development/3.6.1/delta.tsv    # pre-fix count, for the report
  grep -c $'\tdiffers$' .development/3.7.1/delta.tsv    # post-fix count
  test -s planning/ref2/native-usage-gap.md
  for h in '## Binary' '## Summary' '## Fields' '## Wrapper diff' '## For the upstream PR'; do
    grep -q "^$h" planning/ref2/native-usage-gap.md || echo "missing: $h";
  done
  test -z "$(git status --porcelain inst/specs/ R/terrio_*.R)"
  ```
  The `min_count`/`max_count` `differs` rows must drop to zero (or be explained individually), and the
  report must state both the pre-fix and post-fix counts.
- **Targeted test:** `devtools::test(filter = "spec_native")` plus the acceptance block.

## 6. Wave-end checks (orchestrator)

- After W1: `devtools::test()` still 697 PASS; `R CMD check --no-manual` 0/0.
- After W2: 697 PASS; re-run H11 with `SPEC_OUT` yourself; `R CMD check` 0/0.
- After W3: 697 + new tests; `R CMD check` 0/0.
- After W4: harness and builder tests green; `R CMD check` 0/0.
- After W5: `devtools::test(filter = "spec_parse")` green; 0.5.0 spec unchanged (re-run yourself);
  the 0.6.0 help build succeeds with >1900 arguments.
- After W6: same, plus the W6 acceptance block and the observed exit code.
- One commit per task, conventional message, no wave numbers.
- `STATE_3.md` is orchestrator-owned; workers report text only.
