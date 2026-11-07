# STATE 6 -- Repeatable rule and the variadic `dem` input

Orchestration 6. Plan: `planning/EXECUTION_PLAN_6.md`. Worker skeleton: `planning/PROMPT_TEMPLATE_6.md`.
Resume from this file: the wave board below is the source of truth.

## Baseline (record before wave 1)

- [x] HEAD recorded: `778693d` on `main` (two planning-doc commits after `d1c35bc`; no code change).
- [x] Working tree clean before wave 1.
- [x] Pinned binary present and reports terrio 0.6.0.
- [x] Full suite with `TERRIO_BIN` set: `make test`: 1237 pass, 0 fail, 0 skip.
- [x] `make check` status before wave 1: Status OK.

## Wave board

| Wave | Task | Title | Status |
| --- | --- | --- | --- |
| 1 | 6.1.1 | Narrow invariant 4 to options (D-61) | done (822d287) |
| 2 | 6.2.1 | Repeatable `@param` text; regenerate wrappers (D-60) | done (ce6b236) |
| 3 | 6.3.1 | Pin `dem` `input` as a variadic slot (D-62) | done (b78cd6a) |

Execution is serial. Run in the order above; one task at a time.

## Wave gates

- [x] After wave 2: `git diff -- R/terrio_*.R` changes only repeatable-argument `@param` lines (6.2.1 a–b).
- [x] After wave 3: full `make test` green; count recorded against baseline.
- [ ] Closeout (orchestrator only): `make docs` (man/ update for the new `@param` text), then
      `make test` and `make check`.

## Task reports

<!-- Workers append "## <id>" sections here, at most 15 lines each. -->

## 6.1.1
- Status: done.
- Files changed: R/arg.R:55-70 (invariant 4 block: bounded-max_count and fixed-nargs errors gated on `!isTRUE(arg$positional)`; default unbounded fill kept for all repeatables; comment cites D-61); tests/testthat/test-arg.R:70-80 (bounded-count rejection replaced by repeatable-positional accept test; both option error cases now pass `positional = FALSE`).
- Test: `Rscript -e 'devtools::test(filter = "arg")'` -> FAIL 0, PASS 46.
- Deviations: none.
- Gotchas for dependents: `.new_arg()` defaults `positional = TRUE`, so a repeatable with a bounded max_count or fixed nargs and no `positional = FALSE` is now accepted. Callers that need the option errors must pass `positional = FALSE`. Task 6.3.1 can rely on `dem` `input` (positional, nargs 2, max_count 2) being accepted.
- Not committed.

## 6.2.1
- Status: done.
- Files changed: R/generate.R:100-104 (repeatable `parts` entry after Access: "Repeatable: pass a vector; each value is passed as its own flag/argument"); tests/testthat/test-generate_wrappers.R:199-217 (new test "repeatable arguments document the repeat rule in their @param text"); R/terrio_*.R (regen, 122 files, only `#' @param` lines).
- Test: `Rscript -e 'devtools::test(filter = "generate_wrappers|spec-contract")'` -> FAIL 0, PASS 221 (run before regen: 1 contract failure from stale wrappers, expected; after regen: green, incl. byte-identical rule 2).
- `git diff --stat -- R/terrio_*.R`: 122 files changed, 301 insertions(+), 301 deletions(-). 301 equals the spec's repeatable argument count across input/output/io arguments.
- Acceptance: (a) all 301 changed lines are `#' @param` lines (checked with `git diff -U0`); (b) no signature/body changes; (d) idempotent (md5 before and after a second `make regen` identical); (e) contract rule 2 passes.
- Deviations: test-only corrections during execution. Formals are `tag`/`mode` (not `opt_*`), and `opt_8` is absent from `fixture_spec()`, so that assertion was dropped. No production or scope change.
- Gotchas for dependents: `make regen` needs no TERRIO_BIN (spec-only). 6.3.1 edits only test-spec-contract.R, so no wrapper impact. Docs (man/) are stale for these 301 params until the orchestrator runs `make docs`.
- Not committed.

## 6.3.1
- Status: done.
- Files changed: `tests/testthat/test-spec-contract.R` lines 76-98 (one new `test_that`, after the rule 1 test). No other file touched.
- Test: `env -u TERRIO_BIN Rscript -e 'devtools::test(filter = "spec-contract")'` -> FAIL 0, WARN 0, SKIP 0, PASS 168.
- Skips: none. No `TERRIO_BIN`, no `skip_if_no_terrio()`.
- Deviations from plan: none. The test checks the `dem` `input` entry (positional, repeatable, nargs 2, max 2, min 1), then that exactly one repeatable positional across all commands has nargs > 1.
- Debris: `tests/testthat/_problems/` removed. Not committed.
- Gotchas: none. The spec already matched D-62, so the test passes on current data without a spec change.

## Closeout (orchestrator)

- `make docs`: 122 `man/` files changed, 301 insertions and 301 deletions, all repeatable-argument `@param` lines. `NAMESPACE` unchanged.
- Full `make test` (pinned binary): 1251 pass, 0 fail, 0 skip (baseline 1237).
- `make check`: Status OK.
