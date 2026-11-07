# STATE 7 -- CI, terrio v0.7.0 spec refresh, and re-split positionals

Orchestration 7. Plan: `planning/EXECUTION_PLAN_7.md`. Worker skeleton: `planning/PROMPT_TEMPLATE_7.md`.
Resume from this file: the wave board below is the source of truth.

## Baseline (record before wave 1)

- [ ] `git status` clean. `planning/GOALS.md` update committed (`docs(planning): ...`). Record HEAD:
- [ ] Pinned binary (`.development/bin/terrio`, 0.6.0, `48efb49`) reports `terrio 0.6.0`.
- [ ] Full suite with the pinned binary: `TERRIO_BIN=/home/andrew/AI/terriocli/.development/bin/terrio make test`.
      Expected 1251 pass, 0 fail, 0 skip (STATE_6 closeout). Record the actual count:
- [ ] `make check` status before wave 1 (`Status: OK` expected). Record:
- [ ] `origin/main` = `3808ee5`. Local `main` ahead by N (record N):
- [ ] `.github/` absent.

## Wave board

| Wave | Task | Title | Status |
| --- | --- | --- | --- |
| 1 | 7.1.1 | Build v0.7.0 binary and gap report | pending |
| 2 | 7.2.1 | Classify new and changed leaves | pending |
| 2 | 7.2.2 | Register new `unknown` types (if any) | pending |
| 3 | 7.3.1 | Rebuild spec and regenerate wrappers at v0.7.0 | pending |
| 4 | 7.4.1 | G3: positional descriptions and numeric check | pending |
| 5 | 7.5.1 | Fix suites broken by v0.7.0 | pending |
| 6 | 7.6.1 | CI workflow (check + binary-backed tests) | pending |
| 6 | 7.6.2 | README pin to v0.7.0 | pending |
| 7 | 7.7.1 | Closeout: docs, full checks, push, first CI run | pending |

Execution is serial by wave. Within wave 2 and wave 6, tasks may run in parallel (disjoint files).
Run the other waves one task at a time.

## Wave gates

- [ ] After wave 1: `.development/v070-gap.md` exists; `terrio-0.7.0 --version` = `terrio 0.7.0`.
- [ ] After wave 2: `make spec` with the 0.7.0 binary and `SPEC_OUT` under `.development/` completes
      with no unclassified-command error.
- [ ] After wave 3: `make regen` idempotent (md5 before and after a second run); `git diff --stat` recorded.
- [ ] After wave 4: re-split positional descriptions updated; `--tr` is `number` in the spec.
- [ ] After wave 5: full `make test` with the 0.7.0 binary is 0 fail, 0 skip. Count recorded.
- [ ] After wave 6: YAML parses; no `48844b1` in `README.md`.
- [ ] Closeout (orchestrator only): `make docs`; `make test`; `make check` Status OK; push; first CI
      run on `origin/main` green. Record run URL.

## Task reports

<!-- Workers append "## <id>" sections here, at most 15 lines each. -->
