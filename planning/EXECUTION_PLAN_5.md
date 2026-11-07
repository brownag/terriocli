# EXECUTION PLAN 5 -- Command module and `.new_arg` constructor

Orchestration 5. Source: candidates #1 and #2 of the 2026-11-05 architecture review
(`architecture-review-20261105.html`, not tracked). Executed by **wave-orchestration**.
Read `PROMPT_TEMPLATE_5.md` for the worker skeleton and `STATE_5.md` for the resume point.

## 1. Goal and scope

**Goal.** The spec never answers "which argument is the main input or output", so six runtime
modules each work it out for themselves and disagree. Build one **Command module** that answers
those questions from a `Usage`, and one **argument constructor** (`.new_arg()`) that owns the
argument record and its invariants for both spec parsers and the override patcher. Repeatable
options must survive the native path, which is now the default.

**In scope**
- Candidate #1: Command module (`R/command.R`) with `primary_input`, `primary_output`,
  positional sort, option/positional split, `is_group`, `fn_name`, `args`, and the reserved-name
  set. Consumers repointed: pipeline, gdalg, interop, run, job, registry, guardrails, mcp_schema,
  generate.
- Candidate #2: `.new_arg(name, ...)` (`R/arg.R`) with the 19-field record, R-safe derived
  formal name, `type`/`geo_type` invariant, and `nargs`/`repeatable`/`count` consistency. Native,
  help, and override paths go through it. Repeatable options restored on the native path.
- Regeneration of `inst/specs/terrio_usage.json` and the 150 `R/terrio_*.R` wrappers with the
  pinned binary.
- Fixes that fall out of #1: in-place-only commands accepted as the final pipeline step; one
  "primary output" rule.

**Out of scope (explicit deferrals)**
- Candidate #3 (shrink overrides to policy, match positionals by name). Deferred; depends on #2
  landing first.
- Candidate #4 (test against the shipped spec as a general fixture replacement). Only the
  contract-test slice in task 5.6.1 (D-57) is in scope; the fixture replacement is deferred.
- Candidate #5 (one CLI token renderer for jobs and GDALG). Deferred.
- Candidate #6 (retire the help-text parser; drift on native catalogs). Deferred. It is a product
  decision about older terrio binaries and needs its own ADR.
- `build/compare_sources.R` and the `make drift` tooling (D-56).
- Any change under `/home/andrew/AI/terrio` (terrio checkout). None in this orchestration.
- Re-pinning to a newer terrio revision (G2/G3). The pinned `0.6.0` binary is used as-is.
- Piped input for in-place commands as an *intermediate* node. Still refused (`pipeline.R:36`).

**Verbatim constraints from the user**
- "Keep terrio names" (D-49): spec argument names are not renamed.
- In-place commands "allow as final step" (D-50).
- Pipeline tempfile in-place targets: "Pipeline-owned, no backup" (D-51).
- Serial execution: "Serial, small worker model" (D-42, D-58).

## 2. Decision log

| ID | Date | Decision | Why |
| --- | --- | --- | --- |
| D-48 | 2026-11-05 | Options are repeatable only when the native action is `append` and num_args max is 1 or unbounded. Fixed multi-value options (te, tr, bounds) stay `nargs=k` and are not repeatable. Repeatable options get `max_count = 2147483647`. | Real catalog marks every Vec option `append`, including fixed-arity ones. Repeatability must follow arity, not the action alone. |
| D-49 | 2026-11-06 | Spec argument names keep terrio spelling (`contour.3d`, `cluster.2d`, `polygonize.8`, `sieve.4`, `sieve.8`). The generator's `opt_<name>` mapping stays. No MCP property renames. | Renaming breaks any agent already calling those options. Candidate #2's "R-safe names" is satisfied by a *derived* `formal` field computed in `.new_arg()`, not by rewriting `name`. |
| D-50 | 2026-11-06 | In-place-only commands may accept piped input as the **final** pipeline step. Intermediate in-place steps stay refused (`pipeline.R:36`). | User choice. Lets `overviews`, `edit`, etc. close a pipeline. |
| D-51 | 2026-11-06 | When the in-place target is a pipeline-owned tempfile: still require `allow_in_place`, but pass `backup = FALSE`. User-supplied in-place inputs keep today's backup and overwrite gates. | Tempfiles are disposable intermediates; `.bak-` copies of them add noise with no recovery value. |
| D-52 | 2026-11-06 | Primary output = lowest-position positional that is an output **or** an in-place target; NULL if none. `.default_output_path` uses it, replacing `outputs[[1]]`. | Matches today's behaviour for every existing output command, and gives D-50 steps a primary so they chain. |
| D-53 | 2026-11-06 | The Command module is plain dot-prefixed functions over the usage list in `R/command.R`. No S3 class. | House style (AGENTS.md: base R, dot-prefixed helpers, no new dependencies). |
| D-54 | 2026-11-06 | `.gen_taken` body sniffing (`generate.R:79`, `.terrio_call` grep) is replaced by an explicit declared reserved-name set. | Collision behaviour should be declared, not inferred from function bodies. |
| D-55 | 2026-11-06 | The MCP tool for the pipeline-level command is `terrio_pipeline_cmd`, reusing the generator's existing `_cmd` collision suffix. | Hand-written `terrio_pipeline()` exists. Uniform with the current rule. |
| D-56 | 2026-11-06 | `build/compare_sources.R` and `make drift` tooling are out of scope. | Not part of the installed package; AGENTS.md forbids tests sourcing `build/`. |
| D-57 | 2026-11-06 | Add shipped-spec contract tests: `repeatable` flags present per D-48; regenerating wrappers from `inst/specs/terrio_usage.json` reproduces the committed `R/terrio_*.R`. No binary needed. | Catches silent spec/wrapper drift that unit tests on fixtures miss. |
| D-58 | 2026-11-06 | Serial execution (as D-42); small worker model, escalating per the wave-orchestration ladder. | Shared generator, spec, and wrappers conflict under parallel edits. |
| D-59 | 2026-11-06 | (Orchestrator judgment, flagged for review) Candidate #2 is split across tasks 5.1.1 / 5.2.1 / 5.2.2 / 5.3.1 so that no single task exceeds 12 steps. | Right-sizing rule. |

## 3. Recon log (facts, not decisions)

- HEAD `a43ca45` on `main`. Working tree clean at plan start.
- Pinned dogfood binary: `/home/andrew/AI/terrio-targets/json-usage-v0.1/release/terrio`
  (terrio 0.6.0, `48efb49`). Required for `make spec` / `make regen`. Set `TERRIO_BIN` to it.
- Baseline: `make test` (`devtools::test()`) green at plan start. **Record the exact pass count in
  STATE_5.md before wave 1.** Sources disagree: `planning/GOALS.md` says 942 at orchestration 4;
  the recon run in the planning session recorded 870 with the count not printed. Resolve by
  running the suite once in pre-wave-1 and recording what it prints.
- ADRs: `docs/decisions/` does **not** exist (G6 not done). No accepted ADR constrains this plan.
  Nothing is superseded.
- Non-syntactic spec argument names: `contour.3d`, `filter cluster.2d`, `polygonize.8`,
  `sieve.4`, `sieve.8`. Generator maps them to `opt_<name>` formals today.
- In-place-only commands (no pipe input today): `clean-collar`, `dataset-delete`,
  `dataset-rename`, `edit`, `edit-raster`, `gpkg-repack`, `nearblack`, `overviews`,
  `rename-layer`, `vsi delete`, `vsi move`.
- Real catalog: clap marks every Vec option `append`, including `te`, `tr`, `bounds`.
- Shipped spec: **0 repeatable options** today. Native fixture has 6 `append` actions.
- Spec contains a key `"pipeline"` (2 hits in `inst/specs/terrio_usage.json`). **Task 5.4.1 must
  check what it is** before naming the MCP tool (D-55).
- Duplicated helpers (anchors, current line numbers):
  - Positional sort: `R/pipeline.R` `.pipe_input_arg` (8), `.pipe_output_arg` (18); `R/interop.R`
    `.first_output_arg` (32), `.first_input_arg` (42); `R/gdalg.R` `.gdalg_source_arg` (27);
    `R/job.R` position sort; `R/generate.R` `.gen_args` (55).
  - Primary output: `R/run.R` `.default_output_path` (160), `.job_outputs` (21).
  - Flatten to all args: `R/registry.R` `.all_args` (32); `R/guardrails.R` `.usage_args` (6).
  - Name / group rules: `R/mcp_schema.R` `.schema_name` (3), `.is_group` (8); `R/generate.R`
    `.gen_fn_name` (73), `.gen_taken` (79), `.gen_formal` (49).
  - Argument literals: `R/spec_native.R` `.native_arg` (101), `R/spec_parse.R` `.help_fix_names`
    (360), `R/spec_overrides.R` `.arg_fields` (19), `.blank_arg` (192).
- Test files that exist: `test-job.R`, `test-run.R`, `test-pipeline.R`, `test-gdalg.R`,
  `test-interop.R`, `test-guardrails.R`, `test-mcp_schema.R`, `test-generate_wrappers.R`,
  `test-spec_native.R`, `test-spec_parse.R`, `test-spec_overrides.R`, `test-spec_build.R`,
  `test-integration.R`, `helper-specs.R`, `helper-terrio.R`. The fixture helper is
  `tests/testthat/helper-specs.R`, which carries the hand-written 0.5.0 fixture.

**Hazards**
1. `R/terrio_*.R` and `inst/specs/terrio_usage.json` are generated. Never hand-edit; regenerate
   with `make regen` / `make spec`.
2. Workers must not run `devtools::document()`. `NAMESPACE` and `man/` are orchestrator-only.
   This plan adds no `@export` tags, so `make docs` is not expected to change them.
3. Unit tests must not need the binary and must not source `build/`. Contract tests (5.6.1)
   read `inst/specs/` and call functions in `R/`.
4. Regeneration with the pinned binary must change **only** the repeatable-option signatures and
   the derived formal names. Anything else in the wrapper diff is a regression.
5. `.new_arg()` must not rename `name` (D-49). Only the derived `formal` changes.

## 4. Wave table

Wave order is sequential. Tasks within a wave touch disjoint files, but execution is serial
(D-58), so a wave is run one task at a time in the listed order.

| Wave | Task | Title | Depends on | Files (must edit / can create) |
| --- | --- | --- | --- | --- |
| 1 | 5.1.1 | `.new_arg()` constructor and invariants | -- | create `R/arg.R`, `tests/testthat/test-arg.R` |
| 2 | 5.2.1 | Native path adopts `.new_arg`; restore repeatable (D-48) | 5.1.1 | edit `R/spec_native.R`, `tests/testthat/test-spec_native.R` |
| 2 | 5.2.2 | Help path and override patcher adopt `.new_arg` | 5.1.1 | edit `R/spec_parse.R`, `R/spec_overrides.R`, `tests/testthat/test-spec_parse.R`, `tests/testthat/test-spec_overrides.R` |
| 3 | 5.3.1 | Drop name patch; regenerate spec and wrappers | 5.2.1, 5.2.2 | edit `R/generate.R`, `tests/testthat/test-generate_wrappers.R`, `inst/specs/terrio_usage.json`, `R/terrio_*.R` (regen) |
| 4 | 5.4.1 | Command module (`R/command.R`) | 5.1.1, 5.3.1 | create `R/command.R`, `tests/testthat/test-command.R` |
| 5 | 5.5.1 | Pipeline, gdalg, interop onto Command module; in-place final step (D-50, D-51) | 5.4.1 | edit `R/pipeline.R`, `R/gdalg.R`, `R/interop.R`, `tests/testthat/test-pipeline.R`, `tests/testthat/test-gdalg.R`, `tests/testthat/test-interop.R` |
| 5 | 5.5.2 | Run and job onto Command module; primary output (D-52) | 5.4.1 | edit `R/run.R`, `R/job.R`, `tests/testthat/test-run.R`, `tests/testthat/test-job.R` |
| 6 | 5.5.3 | Registry, guardrails, mcp_schema, generate onto Command module; reserved set (D-54, D-55) | 5.4.1, 5.3.1 | edit `R/registry.R`, `R/guardrails.R`, `R/mcp_schema.R`, `R/generate.R`, `tests/testthat/test-guardrails.R`, `tests/testthat/test-mcp_schema.R`, `tests/testthat/test-generate_wrappers.R` |
| 7 | 5.6.1 | Shipped-spec contract tests (D-57) | 5.5.3 | create `tests/testthat/test-spec-contract.R` |

Wave 5 holds two tasks whose files are disjoint. Wave 6 is the last wave that edits `R/generate.R`.
Task 5.3.1 is the only one allowed to regenerate `R/terrio_*.R`. Any later wrapper change must be
justified in its report.

Dependency DAG: `5.1.1 -> {5.2.1, 5.2.2} -> 5.3.1 -> 5.4.1 -> {5.5.1, 5.5.2} -> 5.5.3 -> 5.6.1`.
(5.5.3 also depends on 5.3.1 directly; both are complete before it runs.)

## 5. Task specs

### Task 5.1.1 -- `.new_arg()` constructor and invariants

- **Repo:** terriocli. **Depends on:** none. **Wave:** 1.
- **Files in scope.** Must edit: none. Can create: `R/arg.R`, `tests/testthat/test-arg.R`.
  Temp scratch: `.development/`.
- **Spec.** Create `.new_arg(name, ...)` that returns the 19-field argument record used today by
  `.native_arg`, `.help_fix_names`, and `.blank_arg`. Fields and defaults come from
  `.arg_fields` in `R/spec_overrides.R:19`. Invariants, enforced at construction:
  1. `name` is stored as given (D-49). Never rewritten.
  2. `formal` is derived: `opt_` + the name with non-syntactic characters made syntactic. It is
     the R formal used by the generator. Derive it only if `name` is not already R-syntactic.
  3. `type` and `geo_type` are consistent (`geo_type` set only when `type` is a geo type).
  4. `repeatable` implies `count`/`max_count` unbounded (`max_count = 2147483647`, D-48); a
     `repeatable` argument with a fixed `nargs = k` (k > 1) is an error.
  5. Defaults for all 19 fields.
  Plain function, base R only (D-53 house style).
- **Anchors.** `R/spec_overrides.R:19` (`.arg_fields`), `:192` (`.blank_arg`);
  `R/spec_native.R:101` (`.native_arg`) for the native field order.
- **Reference implementation.** None needed; this is new code. Match the style of
  `R/spec_overrides.R` helpers (dot-prefixed, roxygen-free internal).
- **Constraints.** Do not edit any existing file. Do not change the generated spec.
- **Acceptance.** `tests/testthat/test-arg.R` covers: defaults for all 19 fields; `formal`
  derivation for `contour.3d`, `sieve.4`, `cluster.2d`, and an already-syntactic name; the
  `geo_type`/`type` invariant; repeatable with unbounded count accepted; repeatable with
  `nargs = 2` rejected.
- **Targeted test:** `Rscript -e 'devtools::test(filter = "arg")'`.

### Task 5.2.1 -- Native path adopts `.new_arg`; restore repeatable (D-48)

- **Depends on:** 5.1.1. **Wave:** 2.
- **Files in scope.** Must edit: `R/spec_native.R`, `tests/testthat/test-spec_native.R`.
  Can create: none. Temp: `.development/`.
- **Spec.** Replace the body of `.native_arg` (`R/spec_native.R:101`) with a call to `.new_arg`.
  Set `repeatable` per D-48: TRUE when native action is `append` **and** the num_args max is 1
  or unbounded; FALSE for fixed multi-value (`te`, `tr`, `bounds`), which stay `nargs = k`.
  Repeatable options get `max_count = 2147483647`. Remove the hard-coded
  `repeatable = FALSE` (candidate #2 names it).
- **Anchors.** `R/spec_native.R:101` (`.native_arg`); the `append` action handling is in the
  same function; `tests/testthat/test-spec_native.R` already loads the native fixture.
- **Reference implementation.** `.new_arg` from 5.1.1.
- **Constraints.** Do not touch `R/spec_parse.R` or `R/spec_overrides.R` (5.2.2). Do not
  rename any argument `name`.
- **Acceptance.** Native fixture: all 6 `append` actions with unbounded or unit max become
  `repeatable = TRUE`; `te`/`tr`/`bounds`-style fixed-arity entries stay `repeatable = FALSE`
  with `nargs = k`. Add these as named tests in `test-spec_native.R`.
- **Targeted test:** `Rscript -e 'devtools::test(filter = "spec_native")'`.

### Task 5.2.2 -- Help path and override patcher adopt `.new_arg`

- **Depends on:** 5.1.1. **Wave:** 2.
- **Files in scope.** Must edit: `R/spec_parse.R`, `R/spec_overrides.R`,
  `tests/testthat/test-spec_parse.R`, `tests/testthat/test-spec_overrides.R`. Can create: none.
- **Spec.** Route the help parser's argument records through `.new_arg`. Route `.blank_arg`
  (`R/spec_overrides.R:192`) through `.new_arg` so the third copy of the defaults is removed.
  Keep `.help_fix_names` (`R/spec_parse.R:360`) only if still needed; its name-fixing is now
  `formal` derivation in `.new_arg`, so remove it if it has no other callers. Do **not** change
  help-parser inference rules; this task is a structural refactor on that path.
- **Anchors.** `R/spec_parse.R:360` (`.help_fix_names`); `.help_positionals` at line 216 (its
  `positional = TRUE` record is at line 248); `.help_options` at line 262, called at line 339;
  `R/spec_overrides.R:19` (`.arg_fields`), `:192` (`.blank_arg`).
- **Reference implementation.** `.new_arg` from 5.1.1.
- **Constraints.** Do not touch `R/spec_native.R` (5.2.1). Do not change `build/` or
  `build/access_overrides.json`. The help path is kept and not retired (candidate #6 deferred).
- **Acceptance.** Existing `test-spec_parse.R` and `test-spec_overrides.R` pass unchanged, except
  for assertions that referred to removed helpers. Help-path output is identical for the help
  fixture, other than fields that `.new_arg` now defaults.
- **Targeted test:** `Rscript -e 'devtools::test(filter = "spec_parse|spec_overrides")'`.

### Task 5.3.1 -- Drop name patch; regenerate spec and wrappers

- **Depends on:** 5.2.1, 5.2.2. **Wave:** 3.
- **Files in scope.** Must edit: `R/generate.R`, `tests/testthat/test-generate_wrappers.R`
  (it calls `.gen_formal` and `.gen_taken` directly; update only the assertions the formal change
  affects), `inst/specs/terrio_usage.json` (regenerated), `R/terrio_*.R` (regenerated, 150
  files). Can create: none.
- **Spec.** Remove the generator's name patch: formal names now come from `.new_arg`'s `formal`
  field (`R/generate.R:49` `.gen_formal`, `:55` `.gen_args`). Then run
  `TERRIO_BIN=/home/andrew/AI/terrio-targets/json-usage-v0.1/release/terrio make spec` and
  `make regen`. Expected wrapper diff: repeatable options now accept multiple values; no other
  signature or body change.
- **Anchors.** `R/generate.R:49` (`.gen_formal`), `:55` (`.gen_args`).
- **Reference implementation.** `.gen_formal`'s current `opt_` mapping, which must still produce
  `opt_3d` etc. (D-49).
- **Constraints.** Never hand-edit `R/terrio_*.R`. Do not change any `name` in the spec (D-49).
  Do not run `make docs` (orchestrator-only).
- **Acceptance.** (a) `git diff --stat R/terrio_*.R` touches only commands with an `append`
  option; (b) `git diff -- R/terrio_*.R` shows no change other than the repeatable-option
  signatures and their documented parameters; (c) `inst/specs/terrio_usage.json` has the
  repeatable flags from D-48 and no `name` changes; (d) `test-generate_wrappers.R` passes;
  (e) the existing generated-name collision check (`R/generate.R`, the `anyDuplicated` stop
  around line 194) still fires on a duplicated name, which keeps the "unique names" invariant
  from candidate #2.
- **Targeted test:** `Rscript -e 'devtools::test(filter = "generate_wrappers|spec_build")'`.

### Task 5.4.1 -- Command module (`R/command.R`)

- **Depends on:** 5.1.1, 5.3.1. **Wave:** 4.
- **Files in scope.** Must edit: none. Can create: `R/command.R`, `tests/testthat/test-command.R`.
- **Spec.** Plain dot-prefixed functions over the usage list (D-53). Answer, from one `Usage`:
  - `.cmd_positionals(usage)`: positional args sorted by position (replaces the seven sort copies).
  - `.cmd_primary_input(usage)`: the lowest-position positional that is an input or in-place
    target (in-place counts as input, D-50). NULL if none.
  - `.cmd_primary_output(usage)`: lowest-position positional that is an output **or** in-place
    target; NULL if none (D-52).
  - `.cmd_options(usage)`, `.cmd_all_args(usage)`: option / flatten split (replaces `.all_args`
    and `.usage_args`).
  - `.cmd_is_group(usage)`: the group rule (`mcp_schema.R:8`).
  - `.cmd_fn_name(key)`: wrapper name, `terrio_` + key with `-` and space to `_`.
  - `.cmd_mcp_name(key)`: MCP tool name; returns `terrio_pipeline_cmd` for the pipeline-level
    command (D-55).
  - `.reserved_wrapper_names()`: explicit reserved set (D-54), consumed by the generator in 5.5.3.
- **Anchors.** `R/pipeline.R:8` (`.pipe_input_arg`), `:18` (`.pipe_output_arg`);
  `R/run.R:160` (`.default_output_path`); `R/mcp_schema.R:3` (`.schema_name`), `:8`
  (`.is_group`); `R/generate.R:73` (`.gen_fn_name`).
- **Pre-check (required before naming).** `inst/specs/terrio_usage.json` has a `"pipeline"`
  key (2 hits). Determine whether it is a spec command, a field, or a group, and record that in
  the report. The MCP-name rule in D-55 applies only if it is a command.
- **Reference implementation.** The current `.pipe_input_arg` / `.pipe_output_arg` logic, which
  the new functions must reproduce for every existing input.
- **Constraints.** Do not edit any consumer file (5.5.x). This task adds the module only.
- **Acceptance.** `test-command.R` uses fixture usages (no binary): positional sort order;
  primary input with an in-place-only command returns that command's in-place arg (fixes the
  bug in candidate #1); primary output picks the lowest-position output-or-in-place (D-52);
  `.cmd_fn_name` and `.cmd_mcp_name` produce `terrio_pipeline_cmd` for the pipeline command;
  `.reserved_wrapper_names()` returns a character vector with no duplicates.
- **Targeted test:** `Rscript -e 'devtools::test(filter = "command")'`.

### Task 5.5.1 -- Pipeline, gdalg, interop onto Command module; in-place final step

- **Depends on:** 5.4.1. **Wave:** 5.
- **Files in scope.** Must edit: `R/pipeline.R`, `R/gdalg.R`, `R/interop.R`,
  `tests/testthat/test-pipeline.R`, `tests/testthat/test-gdalg.R`,
  `tests/testthat/test-interop.R`. Can create: none.
- **Spec.**
  1. Replace `.pipe_input_arg`, `.pipe_output_arg` (`R/pipeline.R:8`, `:18`) with the Command
     module (`.cmd_primary_input`, `.cmd_primary_output`).
  2. D-50: allow an in-place-only command as the **final** pipeline step to take piped input.
     Keep the intermediate refusal at `R/pipeline.R:36` unchanged.
  3. D-51: in the run loop (`terrio_run.terrio_pipeline`, `R/pipeline.R:194`, currently
     `.backup = .backup`), pass `.backup = FALSE` when step `i` has piped input
     (`x$piped[i]` is TRUE). A piped input is always a pipeline-owned tempfile, because the
     only in-place step allowed is the final one (D-50). Keep `.allow_update` required. Steps
     with user-supplied input keep the `.backup` setting. The pre-flight call at `R/pipeline.R:181`
     already passes `backup = FALSE`; leave it. The guardrail is `validate_access_intent()`
     in `R/guardrails.R`, which takes `backup` as a parameter, so `R/guardrails.R` needs no edit.
  4. Replace `.gdalg_source_arg` (`R/gdalg.R:27`), `.first_output_arg` (`R/interop.R:32`),
     `.first_input_arg` (`R/interop.R:42`) with Command module calls.
- **Anchors.** `R/pipeline.R:36` (intermediate refusal), `:162` (`.backup` default), `:168`
  (`overwrite_for`), `:181` (pre-flight `backup = FALSE`, leave as is), `:194` (run-loop
  `.backup = .backup`, the D-51 change); `R/guardrails.R` `validate_access_intent()` (`backup`
  parameter, around line 101).
- **Reference implementation.** Existing `R/pipeline.R` tempfile assignment logic.
- **Constraints.** Do not edit `R/guardrails.R` (the `backup` parameter already exists). Do not
  change the overwrite gate for user-supplied outputs.
- **Acceptance.** (a) A pipeline whose last step is `overviews` (or another in-place-only
  command) with piped input runs; (b) the same pipeline with an in-place step in the
  intermediate position still errors with the existing message; (c) an in-place final step with
  a pipeline tempfile target writes no `.bak-` file; (d) an in-place step with a user-supplied
  input still makes a backup and still requires `allow_in_place`; (e) gdalg export of an existing
  pipeline produces identical `.gdalg.json` output. Add named tests covering a–e.
- **Targeted test:** `Rscript -e 'devtools::test(filter = "pipeline|gdalg|interop")'`.

### Task 5.5.2 -- Run and job onto Command module; primary output

- **Depends on:** 5.4.1. **Wave:** 5.
- **Files in scope.** Must edit: `R/run.R`, `R/job.R`, `tests/testthat/test-run.R`,
  `tests/testthat/test-job.R`. Can create: none.
- **Spec.** Replace `.default_output_path` (`R/run.R:160`) to use `.cmd_primary_output`
  (D-52). Replace `.job_outputs` (`R/run.R:21`) and the job position sort (`R/job.R`) with the
  Command module. In `R/job.R`, repoint the `.all_args` call(s) to `.cmd_all_args` now, so that
  5.5.3 can retire `.all_args` without touching `job.R`. Do not change run semantics otherwise.
- **Signature stability.** `.default_output_path(usage, input, dir)` and `.job_outputs(job)` are
  called from `R/pipeline.R` and `R/interop.R` (both 5.5.1 scope). Keep their signatures and return
  shapes unchanged, so 5.5.1 needs no change for them.
- **Anchors.** `R/run.R:21` (`.job_outputs`), `:160` (`.default_output_path`); `test-job.R:64`
  (the fixture that carries a `repeatable --layer`, referenced in the review; keep it passing).
- **Reference implementation.** Existing `.default_output_path` for the output-command case.
- **Constraints.** Do not edit `R/pipeline.R` or `R/gdalg.R` (5.5.1). Do not change job
  rendering (candidate #5 deferred).
- **Acceptance.** For every existing output command, `.default_output_path` returns the same
  path as before. An in-place command with no output slot gets NULL primary output. Job
  position ordering is unchanged for existing fixtures. `test-run.R` and `test-job.R` pass.
- **Targeted test:** `Rscript -e 'devtools::test(filter = "run|job")'`.

### Task 5.5.3 -- Registry, guardrails, mcp_schema, generate onto Command module

- **Depends on:** 5.4.1, 5.3.1. **Wave:** 6.
- **Files in scope.** Must edit: `R/registry.R`, `R/guardrails.R`, `R/mcp_schema.R`,
  `R/generate.R`, `tests/testthat/test-guardrails.R`, `tests/testthat/test-mcp_schema.R`,
  `tests/testthat/test-generate_wrappers.R`. Can create: none.
- **Spec.**
  1. `.all_args` (`R/registry.R:32`) and `.usage_args` (`R/guardrails.R:6`) → `.cmd_all_args`.
  2. `.schema_name` (`R/mcp_schema.R:3`) and `.is_group` (`:8`) → `.cmd_mcp_name` and
     `.cmd_is_group` (D-55).
  3. `R/generate.R`: replace `.gen_taken` body sniffing (`:79`) with membership in
     `.reserved_wrapper_names()` (D-54). Keep the `_cmd` suffixing rule (`:204-208`).
     `.gen_fn_name` (`:73`) → `.cmd_fn_name`.
- **Anchors.** `R/generate.R:73` (`.gen_fn_name`), `:79` (`.gen_taken`), `:193` (`fn_names`),
  `:204-208` (collision rename); `R/mcp_schema.R:3`, `:8`; `R/registry.R:32`;
  `R/guardrails.R:6`.
- **Reference implementation.** The current `_cmd` rename loop in `R/generate.R`.
- **Constraints.** Wrappers must not change: this task is refactor-only for the generator.
  Acceptance is a zero-diff regen. Do not re-run `make spec`.
- **Acceptance.** (a) `make regen` with the pinned binary (or the R-only generator path) leaves
  `git diff -- R/terrio_*.R` empty relative to the 5.3.1 commit; (b) `terrio_pipeline_cmd` is
  the MCP name for the pipeline command in `mcp_schema` output; (c) a hand-written function
  named like a generated wrapper still triggers the `_cmd` rename, and a name clash with
  `_cmd` still errors; (d) test-guardrails, test-mcp_schema, test-generate_wrappers pass.
- **Targeted test:** `Rscript -e 'devtools::test(filter = "guardrails|mcp_schema|generate_wrappers")'`.

### Task 5.6.1 -- Shipped-spec contract tests (D-57)

- **Depends on:** 5.5.3. **Wave:** 7.
- **Files in scope.** Must edit: none. Can create: `tests/testthat/test-spec-contract.R`.
- **Spec.** Contract tests over the shipped artifacts, with no binary and no network:
  1. Every option whose native action is `append` with unbounded or unit max, per D-48, is
     `repeatable = TRUE` in `inst/specs/terrio_usage.json`. Fixed-arity multi-value options
     are `repeatable = FALSE`.
  2. Regenerating wrappers from `inst/specs/terrio_usage.json` through the package's own
     generator (`R/generate.R`) reproduces the committed `R/terrio_*.R` byte-for-byte. Write to
     a tempdir with `withr::local_tempdir()`.
  3. Every MCP name equals the wrapper function name it describes (except the `_cmd` rename
     set, which is compared against `.reserved_wrapper_names()`).
- **Anchors.** `inst/specs/terrio_usage.json`; `R/generate.R` generator entry point (the
  `.generate_wrappers` function); `R/mcp_schema.R`.
- **Reference implementation.** `tests/testthat/test-generate_wrappers.R` for how the generator
  is invoked in tests.
- **Constraints.** Must not source anything under `build/` (AGENTS.md). Must not need
  `TERRIO_BIN`; use `skip_if_no_terrio()` only if a test truly requires it, and it should not.
  Set options/env only via `withr::local_options()` / `withr::local_envvar()`. Testthat 3e.
- **Acceptance.** `test-spec-contract.R` passes with no `TERRIO_BIN` set.
- **Targeted test:** `Rscript -e 'devtools::test(filter = "spec-contract")'`.

## 6. Orchestrator gates (not worker tasks)

- After **each** task: targeted test named in its spec; diff inspected against its file scope.
- After wave 3: `make regen` diff check (5.3.1 acceptance a–b).
- After wave 6: `make regen` must be a no-op (5.5.3 acceptance a).
- Pre-wave-1: full `make test`; record the count (see recon).
- Closeout: `make test` full suite green; `make check` (`R CMD build` + `R CMD check`) run by
  the orchestrator only. `make docs` only if a task added an `@export` (none planned).
- Escalation: wave-orchestration's ladder applies. Two failures on the same task go to a
  mid-tier model.
