# STATE 8 -- Runtime guardrails for in-place writes (G8)

Orchestration 8. Plan: `planning/EXECUTION_PLAN_8.md`. Worker skeleton: `planning/PROMPT_TEMPLATE_8.md`.
Resume from this file: the wave board below is the source of truth.

## Baseline (record before wave 1)

- [x] `git status` clean. HEAD: `91af6212c38d66622197efa3fbd2790bc192c490`
- [x] Full suite with the pinned binary: `TERRIO_BIN=/home/andrew/AI/terriocli/.development/bin/terrio make test`.
      Expected 1252 pass, 0 fail, 0 skip (STATE_7 closeout). Actual: 1252 pass, 0 fail, 0 skip.
- [x] `make check` before wave 1: `Status: OK`. Actual: `Status: OK`.
- [x] `origin/main` = `5e4eb27`; local `main` is 1 ahead (`91af621`, planning commit, not pushed). Recorded 2026-11-08.

## Wave board

| Wave | Task | Title | Status |
| --- | --- | --- | --- |
| 1 | 8.1.1 | `terrio_check_version(bin =)` | done (925b1c1) |
| 1 | 8.1.2 | Lock directory, retry ledger and refusal in `guardrails.R` | done (575e3d5) |
| 2 | 8.2.1 | Wire lock, ledger and `bin` into `terrio_run()` | done (edbbfb4; integration test fix 6dd3728) |
| 3 | 8.3.1 | Restore backups after a failed in-place run | done (968d3d1) |
| 4 | 8.4.1 | Closeout: docs, full checks, GOALS update | done (orchestrator; make docs, make test 1320/0/0, make check OK) |

Execution is serial by wave. Wave 1 tasks touch disjoint files and may run in parallel.

## Wave gates

- [x] After wave 1: `Rscript -e 'devtools::test(filter = "binary|guardrails")'` passes.
- [x] After wave 2: `Rscript -e 'devtools::test(filter = "run")'` passes; full `make test` 0 fail, 0 skip.
- [x] After wave 3: `Rscript -e 'devtools::test(filter = "run")'` passes; full `make test` 0 fail, 0 skip.
- [x] Closeout: `make docs`; `make test` 0 fail; `make check` `Status: OK`; GOALS.md G8 done.

## Task reports

<!-- Workers append "## <id>" sections here, at most 15 lines each. -->

## 8.1.1 -- done (commit 925b1c1)

- Status: done. Verified by orchestrator (diff re-read, targeted tests rerun).
- Files: `R/binary.R` 114-125 (roxygen `@param bin`; signature `bin = terrio_bin()`; `terrio_version(bin)`);
  `tests/testthat/test-binary.R` 178-210 (three tests: bin passthrough, mismatch warns with bin, default
  bin via `terriocli.terrio_bin` option).
- Test: `Rscript -e 'devtools::test(filter = "binary")'` FAIL 0 | WARN 0 | SKIP 1 | PASS 22. The skip is the
  integration test (needs `TERRIO_BIN`).
- Deviations: tests pass `minimum = "0.5.0"` and point `terriocli.spec_path` at a missing file, so the spec
  default (0.7.0) does not add warnings. Test (b) mocks `terrio_version`, not `processx::run`.
- Gotchas: `R/run.R:15` still calls `terrio_check_version()` with no `bin` (fixed in 8.2.1). `man/` needs
  `make docs` (orchestrator).

## 8.1.2 -- done (commit 575e3d5)

- Status: done. Verified by orchestrator (diff re-read, targeted tests rerun).
- Files: `R/guardrails.R` 69-126 (`.lock_path`, `.acquire_locks`, `.release_locks`, `.job_key`, `.ledger`,
  `.ledger_seen`, `.ledger_record`); 169-265 (`validate_access_intent` gains `retry`, `lock`, `break_lock`;
  returns `locks`). `tests/testthat/test-guardrails.R` new tests after line 193.
- Test: `Rscript -e 'devtools::test(filter = "guardrails")'` FAIL 0 | WARN 0 | SKIP 0 | PASS 49.
- Deviations: one extra test (backup failure releases locks, mocks `.backup_targets`).
- Decisions applied: locks whenever `lock` TRUE and in-place local targets (regardless of `backup`);
  `update_in_place` and `destructive_fs` both locked and counted; ledger refusal before locks and backups;
  backup failure releases locks and re-raises; `.job_key` hashes args as passed.
- Gotchas: caller must `.release_locks(res$locks)` after the run; 8.2.1 must `.ledger_record()` after a run.

## 8.2.1 -- done (not committed)

- Status: done. Targeted tests pass; orchestrator to review diff and commit.
- Files: `R/run.R` 15 (`terrio_check_version(bin = bin)`); 27-45 (`.inplace_local_job` helper); 89-112 (generic and
  method gain `.break_lock`, `.retry`, roxygen params 60-66); 123-144 (validate call, `on.exit` lock release,
  ledger `on.exit` after `attempted <- TRUE`). `tests/testthat/test-run.R` 200-end (`.reset_ledger`,
  `.non_idempotent_spec`, 7 new tests).
- Test: `Rscript -e 'devtools::test(filter = "run")'` FAIL 0 | WARN 0 | SKIP 2 | PASS 59. Skips are the
  two integration tests (need `TERRIO_BIN`).
- Deviations: (a) extra test "a failed attempt still counts for the retry ledger" (covers the processx-error
  ledger rule); (b) dry run passes `retry = .retry || isTRUE(dry_run)` per coordinator answer 1, with a test.
- Grep: no positional `dry_run` calls in `R/`, `tests/`, `build/`. `R/pipeline.R:170` and `R/interop.R` pass named args.
- Gotchas: (1) `test-pipeline.R` and `test-integration.R` were not run; pipeline in-place steps now take locks and
  record the ledger, so run `filter = "pipeline"` before closeout. (2) `man/` stale until `make docs`.
  (3) `.reset_ledger()` is needed in any test that runs the same non-idempotent job twice.

## 8.3.1
- Status: done. Targeted tests pass; orchestrator to review diff and commit.
- Files: `R/guardrails.R` 51-66 (`.backup_targets` returns named vector: original -> backup); 68-93 (`.restore_backups`,
  stops `terriocli_restore_error` with `failed`/`backups` fields, keeps all backups); 295 (`validate_access_intent` returns named backups).
  `R/run.R` 146-152 (processx tryCatch: restore, re-raise `stop(e)`); 154-164 (non-zero: restore, restore error replaces run error with status);
  166-171 (run error message "Targets were restored from backups. Backups kept:"; result gets `unname(backups)`).
  `tests/testthat/test-run.R` 176 (message regex updated); 386-end (`.mock_processx_garbage`, `.restore_fixture`, 5 new tests, incl. dir-as-backup restore failure with `file.copy` precondition check).
  `tests/testthat/test-guardrails.R` 279-end (4 new tests: names, restore copy-back, restore failure keeps backups, empty input).
- Test: `Rscript -e 'devtools::test(filter = "run|guardrails")'` FAIL 0 | WARN 0 | SKIP 2 | PASS 143. Skips are the two integration tests (need `TERRIO_BIN`).
- Deviations: (a) plan step 3 said unname in `validate_access_intent`; instead it keeps names so `terrio_run` can restore by original name, and `terrio_run` unnames `result$backups` (result still holds plain paths). (b) Restore failure test uses a directory in place of a backup (coordinator answer 3), not chmod. (c) Extra tests for dry run and successful run keeping backups.
- Gotchas: (1) `.backup_targets` and `check$backups` are now named; any new caller must `unname()` before exposing paths. (2) `test-pipeline.R` (in-place steps with `.backup`) now also restores on failure; not run here. Run `filter = "pipeline"` before closeout. (3) `test-run.R` changed on disk during this task (another agent); my appends sit after its content.

## Closeout (orchestrator)

- `make docs`: regenerated `man/terrio_check_version.Rd`, `man/terrio_run.Rd`, `man/validate_access_intent.Rd`. `NAMESPACE` unchanged.
- `TERRIO_BIN=.development/bin/terrio make test`: FAIL 0 | WARN 0 | SKIP 0 | PASS 1320 (baseline 1252).
- `make check`: `Status: OK`.
- `planning/GOALS.md`: G8 moved to Done; G6 and G7 unblocked; no goal circled.
- Deviation (orchestrator): `tests/testthat/test-integration.R` expectation updated. The identical second `rename-layer` now
  gets `terriocli_retry_error` (D3); `.retry = TRUE` still reaches `terriocli_run_error`. Out of the 8.2.1 file scope; flagged here.
- Behavior note: exported `validate_access_intent()` returns `backups` as a named vector (names = originals). The
  roxygen type is still `<character>`. `terrio_run()` results still have unnamed paths.
- Not pushed. Local `main` is ahead of `origin/main` (planning commit, 8.x task commits). Push needs explicit user approval.
