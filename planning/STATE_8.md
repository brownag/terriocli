# STATE 8 -- Runtime guardrails for in-place writes (G8)

Orchestration 8. Plan: `planning/EXECUTION_PLAN_8.md`. Worker skeleton: `planning/PROMPT_TEMPLATE_8.md`.
Resume from this file: the wave board below is the source of truth.

## Baseline (record before wave 1)

- [ ] `git status` clean. HEAD (record): ____
- [ ] Full suite with the pinned binary: `TERRIO_BIN=/home/andrew/AI/terriocli/.development/bin/terrio make test`.
      Expected 1252 pass, 0 fail, 0 skip (STATE_7 closeout). Actual: ____
- [ ] `make check` before wave 1: `Status: OK` expected. Actual: ____
- [ ] `origin/main` = local `main` (0 ahead). Record: ____

## Wave board

| Wave | Task | Title | Status |
| --- | --- | --- | --- |
| 1 | 8.1.1 | `terrio_check_version(bin =)` | pending |
| 1 | 8.1.2 | Lock directory, retry ledger and refusal in `guardrails.R` | pending |
| 2 | 8.2.1 | Wire lock, ledger and `bin` into `terrio_run()` | pending |
| 3 | 8.3.1 | Restore backups after a failed in-place run | pending |
| 4 | 8.4.1 | Closeout: docs, full checks, GOALS update | pending (orchestrator) |

Execution is serial by wave. Wave 1 tasks touch disjoint files and may run in parallel.

## Wave gates

- [ ] After wave 1: `Rscript -e 'devtools::test(filter = "binary|guardrails")'` passes.
- [ ] After wave 2: `Rscript -e 'devtools::test(filter = "run")'` passes; full `make test` 0 fail, 0 skip.
- [ ] After wave 3: `Rscript -e 'devtools::test(filter = "run")'` passes; full `make test` 0 fail, 0 skip.
- [ ] Closeout: `make docs`; `make test` 0 fail; `make check` `Status: OK`; GOALS.md G8 done.

## Task reports

<!-- Workers append "## <id>" sections here, at most 15 lines each. -->
