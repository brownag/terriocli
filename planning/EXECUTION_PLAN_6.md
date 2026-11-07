# EXECUTION PLAN 6 -- Repeatable rule and the variadic `dem` input

Orchestration 6. Follow-up to orchestration 5 (`EXECUTION_PLAN_5.md`, closed with commit `d1c35bc`).
Executed by **wave-orchestration**. Worker skeleton: `PROMPT_TEMPLATE_6.md`. Resume point: `STATE_6.md`.

## 1. Goal and scope

**Goal.** Two loose ends from orchestration 5 become explicit rules:

1. **Repeatable formats.** Repeatable options accept a vector at runtime and the renderer emits one
   flag per value. The generated docs do not say so. Make the wrapper documentation state the rule.
2. **Color-relief positional.** `dem`'s positional `input` is a variadic slot (DEM plus color file for
   color-relief): `repeatable = TRUE`, `nargs = 2`, `max_count = 2`. The argument constructor forbids a
   bounded `max_count` on any repeatable argument, so the constructor's rule and the override data
   disagree. Resolve the rule and pin the data.

**In scope**
- Narrow the constructor invariant to options (D-48): a repeatable *option* must have an unbounded
  `max_count`; a repeatable *positional* may have a finite `max_count` (a variadic slot).
- Generated wrapper `@param` text for repeatable arguments: state that a vector is accepted and that
  each value is passed as its own flag (options) or token (positionals).
- Contract test pinning the `dem` `input` record as a variadic slot.
- Regeneration of `R/terrio_*.R` (docs-only change) and `man/` (orchestrator gate).

**Out of scope (explicit deferrals)**
- Any change to the generated spec (`inst/specs/terrio_usage.json`). The data already carries the
  intended record; only the rule changes.
- Any change to the wrapper *signature*. Decision 1: docs only.
- Splitting the color file into its own argument. Decision 2 rejected it (changes the `dem` signature).
- Any change to `R/job.R` rendering. It already emits repeated flags and repeated positional tokens.
- The `is_group` closure difference in `.generate_wrappers` (`&&` vs `||`). Left as is in
  orchestration 5; still deferred.
- Multi-value non-repeatable positionals. None exist in the shipped spec.

**Verbatim constraints from the user**
- "rule for repeatable formats" (orchestration 6 request).
- "resolve color-relief positional input issue" (orchestration 6 request).
- Keep terrio spelling of argument names (D-49, carried forward).

## 2. Decision log

| ID | Date | Decision | Why |
| --- | --- | --- | --- |
| D-60 | 2026-11-07 | Repeatable options keep their wrapper signature. Only the generated `@param` text changes: it states that a vector is accepted and repeats the flag per value. | User choice (Decision 1, docs only). The renderer already repeats the flag for a vector value (`R/job.R:68-71`), so no runtime change is needed. |
| D-61 | 2026-11-07 | Invariant 4 in `.new_arg()` is narrowed to options (D-48). A repeatable option must have unbounded `max_count`. A repeatable positional may have a bounded `max_count`, and is a variadic slot. Fixed `nargs > 1` options stay non-repeatable. | User choice (Decision 2, the variadic slot). The renderer already emits repeatable positionals as separate tokens (`R/job.R:59-60`). |
| D-62 | 2026-11-07 | `dem`'s `input` record (`repeatable = TRUE`, `nargs = 2`, `max_count = 2`) is the intended shape. It is pinned by a contract test, not changed. | Data is correct for color-relief. The conflict was only the constructor text. |
| D-63 | 2026-11-07 | The shipped spec is not regenerated for this orchestration. The spec is unchanged and the contract test pins it. | The only changed artifacts are rules and docs. |

## 3. Recon log (facts, not decisions)

- HEAD after orchestration 5 closeout: `d1c35bc` on `main`. Full suite with the pinned binary: 1237
  pass, 0 fail, 0 warn. `make check`: Status OK.
- The override for `dem` `input` lives in `build/access_overrides.json` (near line 826, the `dem`
  block). It applies `repeatable: true, min_count: 1, max_count: 2`. Its `_comment` says the variadic
  slot is deliberate.
- `.patch_arg()` (`R/spec_overrides.R:197`) writes override fields without calling `.new_arg()`. So the
  override data is not validated by the constructor today. The conflict is between the constructor's
  rule text and the data, not a failing build.
- `.new_arg()` invariant 4 (`R/arg.R`): a repeatable argument requires unbounded `max_count`, otherwise
  it errors. Test `tests/testthat/test-arg.R:70-73` asserts this for a bounded `max_count` and a fixed
  `nargs`.
- The shipped spec has exactly one repeatable positional with `nargs > 1`: `dem` `input`. Verified by
  jq over `input_arguments`.
- Wrapper `@param` text is built in `R/generate.R` near lines 94-106 (the `parts` vector, joined by
  `.gen_join`). The change adds one `parts` entry for repeatable arguments.
- Rendering: `R/job.R:45-73` (`.arg_tokens`). Positional repeatable returns separate tokens (line
  59-60). Option repeatable returns `rbind(flag, vals)` (line 68-71). Option `nargs > 1` returns
  `c(flag, vals)` with a length check (line 62-67).
- Contract tests: `tests/testthat/test-spec-contract.R` rule 1 is options-only and pins 282 and 245
  counts (orchestration 5 decision). Rule 2 (byte-identical regen) skips when R sources are absent
  (installed check).
- `make docs` (`Makefile:55-58`) runs `devtools::document()`. Orchestrator-only. Needed because the
  `@param` text feeds `man/`.
- Baseline before wave 1: full suite 1237 pass, 0 fail. Record in STATE_6.md.

**Hazards**
1. `R/terrio_*.R` is generated. Regenerate with `make regen`, never by hand.
2. `NAMESPACE` and `man/` are orchestrator-only (`make docs`). Workers do not run `devtools::document()`.
3. The spec is not regenerated here. Any `inst/specs/` diff is a stop condition.
4. The `@param` change must touch only repeatable arguments. Anything else in the wrapper diff is a
   regression.
5. Contract rule 2 requires the committed wrappers to match the regenerated output byte-for-byte. The
   wrapper regen in wave 2 and its commit must be in the same task.

## 4. Wave table

Waves are sequential. Tasks within a wave touch disjoint files, but execution is serial (as
orchestration 5, D-58 carried forward), so tasks run one at a time in order.

| Wave | Task | Title | Depends on | Files (must edit / can create) |
| --- | --- | --- | --- | --- |
| 1 | 6.1.1 | Narrow invariant 4 to options (D-61) | -- | edit `R/arg.R`, `tests/testthat/test-arg.R` |
| 2 | 6.2.1 | Repeatable `@param` text; regenerate wrappers (D-60) | 6.1.1 | edit `R/generate.R`, `tests/testthat/test-generate_wrappers.R`, `R/terrio_*.R` (regen) |
| 3 | 6.3.1 | Pin `dem` `input` as a variadic slot (D-62) | 6.1.1 | edit `tests/testthat/test-spec-contract.R` |

Dependency DAG: `6.1.1 -> {6.2.1, 6.3.1}`. Wave 2 and wave 3 are sequenced for serial execution; they
touch disjoint files.

## 5. Task specs

### Task 6.1.1 -- Narrow invariant 4 to options (D-61)

- **Repo:** terriocli. **Depends on:** none. **Wave:** 1.
- **Files in scope.** Must edit: `R/arg.R`, `tests/testthat/test-arg.R`. Can create: none. Temp: `.development/`.
- **Spec.** In `.new_arg()`, invariant 4 applies only when `positional` is FALSE.
  - Repeatable option: `max_count` must be unbounded (`2147483647L`). A bounded value errors (keep the
    existing message). A fixed `nargs > 1` option errors (keep the existing rule).
  - Repeatable positional: a finite `max_count` is allowed. Its `nargs` may be greater than 1 (a
    variadic slot). Do not error.
  - Keep the defaults and the other invariants unchanged.
- **Anchors.** `R/arg.R` (the invariant 4 block, near the `repeatable` check); `tests/testthat/test-arg.R:62-73`.
- **Reference implementation.** The existing invariant 4 block in `R/arg.R`.
- **Constraints.** Do not change the 19 `.arg_fields` defaults. Do not touch any other file. Do not edit `build/` or the spec.
- **Acceptance.** (a) A repeatable positional with `max_count = 2L` and `nargs = 2L` is accepted and keeps
  both values. (b) A repeatable option with `max_count = 3L` still errors. (c) A repeatable option with
  `nargs = 2L` still errors. (d) The existing `test-arg.R` assertions still pass, except the one for
  repeatable positionals, which is replaced by (a).
- **Targeted test:** `Rscript -e 'devtools::test(filter = "arg")'`.

### Task 6.2.1 -- Repeatable `@param` text; regenerate wrappers (D-60)

- **Depends on:** 6.1.1. **Wave:** 2.
- **Files in scope.** Must edit: `R/generate.R`, `tests/testthat/test-generate_wrappers.R`. Regenerated: `R/terrio_*.R`. Can create: none.
- **Spec.** In the `@param` builder (`R/generate.R` near lines 94-106), when `a$repeatable` is TRUE, add
  one `parts` entry: `Repeatable: pass a vector; each value is passed as its own flag.` For a
  positional, say `each value is passed as its own argument.` Do not change any other text. Then run
  `make regen` with the pinned binary, if needed. The spec is not rebuilt.
- **Anchors.** `R/generate.R:94-106`; `R/generate.R` `.generate_wrappers` (the write loop).
- **Reference implementation.** The existing `parts` entries (`Default`, `Choices`, `Access`) in the same block.
- **Constraints.** Do not run `make spec`. Do not edit `R/terrio_*.R` by hand. Do not run `make docs` (orchestrator-only). Do not edit `inst/specs/`.
- **Acceptance.** (a) `git diff -- R/terrio_*.R` changes only `@param` lines of repeatable arguments
  (every changed line is a `#' @param` line and the argument is repeatable in the spec). (b) No
  signature or body line changes. (c) `test-generate_wrappers.R` has a named test that a repeatable
  argument's `@param` text contains the repeat sentence, and a non-repeatable one does not. (d) The
  regen is byte-identical to a second regen (idempotent). (e) Contract rule 2 (byte-identical regen,
  `tests/testthat/test-spec-contract.R`) still passes.
- **Targeted test:** `Rscript -e 'devtools::test(filter = "generate_wrappers|spec-contract")'`.

### Task 6.3.1 -- Pin `dem` `input` as a variadic slot (D-62)

- **Depends on:** 6.1.1. **Wave:** 3.
- **Files in scope.** Must edit: `tests/testthat/test-spec-contract.R`. Can create: none.
- **Spec.** Add one named test to `test-spec-contract.R`: in `inst/specs/terrio_usage.json`, the `dem`
  command's `input_arguments` entry named `input` is positional, `repeatable = TRUE`, `nargs = 2`,
  `max_count = 2`, `min_count = 1`. Also assert that no other repeatable positional has `nargs > 1`.
  Use `jsonlite::read_json` with `simplifyVector = FALSE`, as the other contract tests do.
- **Anchors.** `tests/testthat/test-spec-contract.R` (the contract helpers, `.contract_spec()`); `inst/specs/terrio_usage.json` (`commands` -> `dem` -> `input_arguments`).
- **Reference implementation.** The rule 1 test in the same file.
- **Constraints.** No `TERRIO_BIN`. No `skip_if_no_terrio()`. Do not edit the spec or the wrappers.
- **Acceptance.** `env -u TERRIO_BIN Rscript -e 'devtools::test(filter = "spec-contract")'` passes with the
  new test and no skip.
- **Targeted test:** `env -u TERRIO_BIN Rscript -e 'devtools::test(filter = "spec-contract")'`.

## 6. Orchestrator gates (not worker tasks)

- Pre-wave-1: full `make test` with `TERRIO_BIN` set; record the count in STATE_6.md (expected 1237).
- After wave 2: `git diff --stat -- R/terrio_*.R` shows only repeatable-argument files; spot-check one
  diff for `@param`-only changes (acceptance 6.2.1 a).
- After wave 3: full `make test` green.
- Closeout (orchestrator only): `make docs` (updates `man/` for the new `@param` text; no `NAMESPACE`
  change expected). Confirm `git status` shows `man/` changes only for repeatable arguments. Then
  `make test` and `make check`.
- Escalation: wave-orchestration's ladder applies. Two failures on the same task go to a mid-tier model.
