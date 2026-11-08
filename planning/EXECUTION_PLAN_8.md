# Execution Plan 8 -- Runtime guardrails for in-place writes (G8)

Orchestration 8. State: `planning/STATE_8.md`. Worker skeleton: `planning/PROMPT_TEMPLATE_8.md`.
Source goal: `planning/GOALS.md` **G8** (circled). It unblocks G6 (overwrite-refusal ADR) and G7
(guardrails vignette), both of which document the behavior this plan sets.

## Goal & Scope

**Goal (GOALS G8, user's terms):** in-place writes are guarded at runtime: they take an advisory
lock, non-idempotent retries are refused, failed-run backups are restored, and
`terrio_check_version()` takes `bin =`.

**In scope**
- `terrio_check_version(minimum = NULL, bin = terrio_bin())` in `R/binary.R`.
- A lock directory per in-place local target, acquired before backups are written and released on
  exit (including on error).
- A session retry ledger: an identical non-idempotent in-place job on the same target is refused the
  second time unless `.retry = TRUE`.
- Restore on failure: when an in-place run fails, each backup is copied back over its original. The
  backup file is kept.
- New `terrio_run()` arguments `.break_lock` and `.retry`.
- Unit tests for each behavior, with no binary needed.

**Out of scope**
- Changes to generated wrappers `R/terrio_*.R`, the spec, or `NAMESPACE` by hand. Roxygen tags only.
- `destructive_fs` backups (existing rule: not backed up; unchanged).
- Remote paths: locks and restores apply to local targets only, as the backup code does today.
- Cross-machine locking (NFS, Windows semantics). The lock is a local directory.
- G6 (ADR for the overwrite refusal) and G7 (vignettes). They follow this goal.
- Upstream terrio work.

**Verbatim constraints from the user**
- "Lock directory (Recommended)" for the advisory lock: no new dependency.
- "Refuse and name the lock": a stale lock is never broken silently. It is broken only by
  `.break_lock = TRUE` on that call.
- "Same job, same session": track each in-place job for the R session. Refuse a second identical
  non-idempotent in-place job on the same target after the first one ran, whether it succeeded or
  failed, unless `.retry = TRUE`.
- "Restore on failure, keep backup": if terrio exits non-zero, copy each backup back over its target
  and keep the backup file. A restore failure is reported loudly and the backup is kept.
- "Add .break_lock and .retry": both default to the safe behavior and follow the existing
  `.allow_update` / `.overwrite` naming.
- Exit criteria from GOALS: unit tests cover all four behaviors; the lock is released on error;
  `R CMD check` `Status: OK`.

## Decision log (dated)

- **D1 (2026-11-07, user):** advisory lock = lock directory `<target>.terriocli-lock/`, created with
  `dir.create()` (atomic), removed in `on.exit()`. No `filelock` dependency. Why: AGENTS.md says to
  avoid new dependencies without a reason, and base R has no portable file lock.
- **D2 (2026-11-07, user):** a stale lock (left by a crashed R process) is refused with an error that
  names the lock path and its age. It is broken only by `.break_lock = TRUE` on that call. Why: never
  break a live write silently.
- **D3 (2026-11-07, user):** non-idempotent retry = an identical job (same command, same argument
  values, same in-place targets) run again in the same R session after the first ran, whether it
  succeeded or failed. Refused unless `.retry = TRUE`. Idempotent commands are never refused by this
  rule. Why: `semantics$idempotent` is metadata today, and a session ledger is the smallest check that
  catches an accidental rerun.
- **D4 (2026-11-07, user):** on a failed in-place run, every backup is copied back over its original
  and the backup file is kept. A restore failure stops with class `terriocli_restore_error`, names
  the file, and keeps all backups. Why: a half-written target is worse than a restored one, and the
  backup is the evidence.
- **D5 (2026-11-07, user):** new `terrio_run()` arguments `.break_lock = FALSE` and `.retry = FALSE`.
  The user approved this public API.
- **D6 (default, not asked):** `terrio_check_version()` keeps its warn-only behavior on a major.minor
  mismatch. Only the binary it inspects changes. Why: the bug is the wrong binary, not the severity.
- **D7 (default, not asked):** unit tests mock `processx::run` and `terrio_version` with
  `testthat::local_mocked_bindings()`. No test needs the terrio binary, per AGENTS.md. Lock tests use
  `withr::local_tempdir()`.
- **D8 (default, not asked):** no active ADR is superseded. `docs/decisions/` has ADRs 0001 and 0002
  only, and neither covers in-place writes. The ADR for this behavior is G6, which runs after this goal.

## Recon log (facts from the repo, 2026-11-07)

- `R/guardrails.R` (162 lines): `.free_backup_name` (40), `.backup_targets` (53, copies each target
  and its sidecars `.ovr`, `.aux.xml`, `-wal`, `-shm` to `<file>.bak-<timestamp>`), and
  `validate_access_intent` (95). It returns `list(ok = TRUE, backups = ...)` and creates backups
  inside the call. Backups are made before the binary runs.
- `R/run.R` (183 lines): `.check_version_once` (10) calls `terrio_check_version()` with no `bin`, so it
  checks the default binary, not the one it runs. `terrio_run.terrio_job` (79) calls
  `validate_access_intent(backup = isTRUE(.backup) && !dry_run)`, then `processx::run` (around line
  112). On non-zero status it stops with `terriocli_run_error` and lists the backups.
- `R/binary.R` (137 lines): `terrio_version(bin = terrio_bin())` (71) already takes `bin`.
  `terrio_check_version(minimum = NULL)` (115) does not.
- Run state: `.terrio_run_state` (run.R:6) is an environment with `checked`. The retry ledger goes in
  the same environment, under a new key.
- `digest` is already in `Imports`, so a job key can use `digest::digest()` without a new dependency.
- Tests: `tests/testthat/test-guardrails.R` (validate_access_intent; fixture `fixture_spec()`),
  `test-run.R` (mocks `processx` with `local_mocked_bindings`, lines 30 and 47), `test-binary.R`.
- No test currently exercises the lock, the ledger, or restore.
- Baseline (STATE_7 closeout): `make test` 1252 pass, 0 fail, 0 skip. `make check` `Status: OK`.

## Wave table

| Wave | Task | Title | Repo | Depends on | Files (must edit / can create) |
| --- | --- | --- | --- | --- | --- |
| 1 | 8.1.1 | `terrio_check_version(bin =)` | terriocli | -- | must `R/binary.R`, `tests/testthat/test-binary.R` |
| 1 | 8.1.2 | Lock directory, retry ledger, refusal | terriocli | -- | must `R/guardrails.R`, `tests/testthat/test-guardrails.R` |
| 2 | 8.2.1 | Wire lock, ledger and `bin` into `terrio_run()` | terriocli | 8.1.1, 8.1.2 | must `R/run.R`, `tests/testthat/test-run.R` |
| 3 | 8.3.1 | Restore backups after a failed in-place run | terriocli | 8.2.1 | must `R/run.R`, `R/guardrails.R`, `tests/testthat/test-run.R`, `tests/testthat/test-guardrails.R` |
| 4 | 8.4.1 | Closeout (orchestrator only) | terriocli | 8.3.1 | orchestrator only: `man/`, `NAMESPACE`, `planning/` |

Disjointness check:
- Wave 1: `R/binary.R` vs `R/guardrails.R` (and their test files). Disjoint.
- Waves 2 and 3 are single-task waves. Both edit `R/run.R`, so they run serially.
- Wave 3 also edits `R/guardrails.R`, which wave 1 changed; it is serial, so no collision.

## Task specs

### 8.1.1 -- `terrio_check_version(bin =)`

- **Files in scope:** must edit `R/binary.R` and `tests/testthat/test-binary.R`. Nothing else.
- **Depends on:** none.
- **Spec:**
  1. Change the signature at `R/binary.R:115` to `terrio_check_version(minimum = NULL, bin = terrio_bin())`.
  2. Replace `current <- terrio_version()` (line 116) with `current <- terrio_version(bin)`.
  3. Add a roxygen `@param bin` line: the terrio binary to inspect. Default: `terrio_bin()`.
     Do not edit `man/` (orchestrator runs `make docs`).
  4. Keep the warning and return value unchanged (D6).
  5. Tests in `test-binary.R`: (a) with `terrio_version` mocked via `local_mocked_bindings()`, a call
     with `bin = "/x/terrio"` passes that path through; (b) a mismatch still warns; (c) the default
     still resolves `terrio_bin()`.
- **Anchors:** `R/binary.R:71` (`terrio_version(bin = terrio_bin())`), `R/binary.R:115`
  (`terrio_check_version`), `R/binary.R:116` (the `terrio_version()` call to change).
- **Reference implementation:** `terrio_version` at `R/binary.R:71`. Mirror its `bin` argument.
- **Constraints:** no other function in `R/binary.R` changes. `R/run.R` is not touched here; the
  caller fix is in 8.2.1.
- **Acceptance:**
  - Test (a) proves `bin` reaches `terrio_version`.
  - `Rscript -e 'devtools::test(filter = "binary")'` passes.
- **Test command:** `Rscript -e 'devtools::test(filter = "binary")'`.
- **Commit:** `fix(binary): let terrio_check_version inspect a given binary`.

### 8.1.2 -- Lock directory, retry ledger, refusal

- **Files in scope:** must edit `R/guardrails.R` and `tests/testthat/test-guardrails.R`. Nothing else.
- **Depends on:** none.
- **Spec:**
  1. **Lock helpers** (new, dot-prefixed, after `.backup_targets`):
     - `.lock_path(target)`: `paste0(normalizePath(target, mustWork = FALSE), ".terriocli-lock")`.
     - `.acquire_locks(targets, break_lock = FALSE)`: for each target, `dir.create(lock)`. If it
       exists and `break_lock` is TRUE, remove it and create it again. If it exists and `break_lock`
       is FALSE, release every lock acquired so far, then stop with class `terriocli_lock_error`.
       The message names the lock path and its age (`difftime` since `file.info(lock)$mtime`), and
       suggests `.break_lock = TRUE`. Return the lock paths.
     - `.release_locks(locks)`: `unlink(locks, recursive = TRUE)`. Silent on missing paths.
  2. **Ledger helpers**: `.job_key(usage, args)` returns `digest::digest(list(usage$full_path,
     args))`. `.ledger_seen(key)` and `.ledger_record(key)` use `.terrio_run_state$ledger`, an
     environment created on first use. Keep the existing `checked` key untouched.
  3. **`validate_access_intent`** gains two arguments: `retry = FALSE` and `lock = FALSE`.
     - If the command is non-idempotent (`!idempotent`), has an in-place target
       (`update_in_place` or `destructive_fs` on a local path), `retry` is FALSE, and
       `.ledger_seen(.job_key(usage, args))` is TRUE, stop with class `terriocli_retry_error`. The
       message names the command and the targets and suggests `.retry = TRUE`.
     - If `lock` is TRUE and there are in-place local targets, call `.acquire_locks(targets)`. This
       happens whether or not `backup` is TRUE: every in-place write is locked. Acquire before
       `.backup_targets()` runs, and only when `backup` is TRUE. Return the locks in the result: `list(ok = TRUE, backups = ..., locks = ...)`.
       If `lock` is FALSE, `locks` is `character(0)`.
     - Pass `break_lock` through: add a `break_lock = FALSE` argument.
     - Update roxygen for the new arguments (no `man/` edit).
  4. **Do not record the ledger here.** Recording happens after the run, in 8.2.1.
- **Anchors:** `R/guardrails.R:40` (`.free_backup_name`), `:53` (`.backup_targets`), `:95`
  (`validate_access_intent`), the `mode %in% c("update_in_place", "destructive_fs")` branch (about line 135).
- **Reference implementation:** the `terriocli_in_place_error` pattern in `validate_access_intent`
  (about line 120): `errorCondition(message, class = ...)`.
- **Constraints:** keep the existing error classes and messages. Do not change the default result
  when `lock` and `retry` are at their defaults, except that `locks` is added.
- **Acceptance:**
  - A second `.acquire_locks` on the same target without `break_lock` errors with class
    `terriocli_lock_error`; with `break_lock = TRUE` it succeeds.
  - Release removes the lock directory; a failed partial acquire releases the earlier locks.
  - The ledger refuses the second identical non-idempotent in-place job; `retry = TRUE` allows it;
    an idempotent command is never refused.
  - Existing guardrail tests still pass.
- **Test command:** `Rscript -e 'devtools::test(filter = "guardrails")'`.
- **Commit:** `feat(guardrails): add lock directories and a retry ledger for in-place writes`.

### 8.2.1 -- Wire lock, ledger and `bin` into `terrio_run()`

- **Files in scope:** must edit `R/run.R` and `tests/testthat/test-run.R`. Nothing else.
- **Depends on:** 8.1.1 (uses `bin` in `terrio_check_version`), 8.1.2 (lock and ledger helpers).
- **Spec:**
  1. `.check_version_once(bin)` (line 10): call `terrio_check_version(bin = bin)`.
  2. `terrio_run.terrio_job` (line 79) and its generic `terrio_run` (line 67): add `.break_lock = FALSE`
     and `.retry = FALSE` after `.backup`. Add roxygen `@param` lines for both. Do not edit `man/`.
  3. In the method, call `validate_access_intent(..., retry = .retry, lock = !isTRUE(dry_run),
     break_lock = .break_lock)`. Hold `check$locks` for the run.
  4. Wrap the rest in `on.exit(.release_locks(check$locks), add = TRUE)`, so locks release on error.
     Dry runs take no locks.
  5. After `processx::run` (line 112) or on a failed run, record the ledger key when the job is a
     non-idempotent in-place job: `.ledger_record(.job_key(x$spec, x$args))`. Record whether the run
     succeeded or failed.
  6. Keep the existing `terriocli_run_error` path unchanged.
- **Anchors:** `R/run.R:10` (`.check_version_once`), `:67` (`terrio_run`), `:79` (method), `:94`
  (`backups <- check$backups`), `:112` (`processx::run`).
- **Constraints:** do not change restore behavior here (8.3.1). Do not change `dry_run` output shape.
- **Acceptance:**
  - With `processx::run` mocked to return status 0, a lock is held during the run and released after;
    it is also released when `processx::run` errors.
  - A second identical non-idempotent in-place run in one session is refused unless `.retry = TRUE`.
  - `.check_version_once` passes the given binary to `terrio_check_version` (mock and check the
    argument).
  - `Rscript -e 'devtools::test(filter = "run")'` passes.
- **Test command:** `Rscript -e 'devtools::test(filter = "run")'`.
- **Commit:** `feat(run): hold in-place locks and refuse non-idempotent retries`.

### 8.3.1 -- Restore backups after a failed in-place run

- **Files in scope:** must edit `R/run.R`, `R/guardrails.R`, `tests/testthat/test-run.R`,
  `tests/testthat/test-guardrails.R`. Nothing else.
- **Depends on:** 8.2.1.
- **Spec:**
  1. `.backup_targets()` (`R/guardrails.R:53`) returns a named character vector: the names are the
     original files (including sidecars), the values are the backup paths. The returned value is
     still shown to the user as backup paths. Update `validate_access_intent` and any caller that
     uses `backups` (`R/run.R`) to keep working.
  2. `.restore_backups(backups)`: for each name/value pair, `file.copy(value, name, overwrite = TRUE)`.
     Collect failures. If any copy fails, stop with class `terriocli_restore_error` naming the failed
     file and the backup, and keep every backup file. On success, the backups stay on disk.
  3. In `terrio_run.terrio_job`, wrap `processx::run` in `tryCatch`. On a non-zero status or an
     error from `processx::run`, call `.restore_backups(check$backups)` before the error is raised.
     The `terriocli_run_error` message says the targets were restored and lists the kept backups.
  4. A dry run restores nothing.
- **Anchors:** `R/guardrails.R:53` (`.backup_targets`), `:40` (`.free_backup_name`), `R/run.R:112`
  (`processx::run`), `R/run.R` error block (about line 115).
- **Reference implementation:** the existing `.backup_targets` copy-and-check pattern (lines 53-68).
- **Constraints:** keep `result$backups` as paths. Keep all backups on disk after a failed run.
  `destructive_fs` remains unbacked (not restored).
- **Acceptance:**
  - Mock `processx::run` to return status 1 after writing garbage to the target. The target's bytes
    equal the original afterwards, and the backup file still exists.
  - Mock a restore failure (an unreadable backup): error class `terriocli_restore_error`, every
    backup still exists.
  - A successful run keeps the backup and does not restore.
  - `Rscript -e 'devtools::test(filter = "run|guardrails")'` passes.
- **Test command:** `Rscript -e 'devtools::test(filter = "run|guardrails")'`.
- **Commit:** `feat(run): restore in-place targets from backups after a failed run`.

### 8.4.1 -- Closeout (orchestrator only)

- **Repo:** terriocli. **Orchestrator only** (workers do not run these).
- **Files in scope:** `man/`, `NAMESPACE`, `planning/GOALS.md`, `planning/STATE_8.md`.
- **Depends on:** 8.3.1.
- **Spec:**
  1. `make docs` (new `@param` lines for `bin`, `.break_lock`, `.retry`). Commit `man/` and `NAMESPACE`
     if changed.
  2. `TERRIO_BIN=/home/andrew/AI/terriocli/.development/bin/terrio make test` and `make check`. Both
     must be green.
  3. Update `planning/GOALS.md`: G8 done; G6 and G7 unblocked (move G8 out of Circled). Choose the next
     circled goal in a later `/magic-wand` pass.
  4. Commit `planning/GOALS.md` and `planning/STATE_8.md` (`docs(planning): record orchestration 8`).
  5. Push `main` only with explicit user approval for this push (not durably authorized: D2 covered
     orchestration 7 only).
- **Acceptance:** `make test` 0 fail, 0 skip; `make check` `Status: OK`.
- **Test command:** `make test` and `make check`.
- **Commit:** `docs(planning): record orchestration 8`.

## Hazards (from recon)

- Locks are created inside the target's directory. A target in a read-only directory cannot be
  locked, and the error must say so (it comes from `dir.create`).
- `file.copy(overwrite = TRUE)` on restore can leave a partial file if interrupted. Restore failures
  keep the backups, which is why D4 keeps them.
- `.terrio_run_state` is process-local. The retry ledger does not survive an R restart, and the plan
  says so in the roxygen (D3).
- Worker worktrees cannot see gitignored `.development/`. Use absolute paths.
- Workers do not run `devtools::document()`. Only the orchestrator runs `make docs`.
- Set options and env vars only with `withr::local_options()` and `withr::local_envvar()` in tests.
- No co-author trailers on commits or PRs (global CLAUDE.md).
