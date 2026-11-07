# STATE 6 -- Repeatable rule and the variadic `dem` input

Orchestration 6. Plan: `planning/EXECUTION_PLAN_6.md`. Worker skeleton: `planning/PROMPT_TEMPLATE_6.md`.
Resume from this file: the wave board below is the source of truth.

## Baseline (record before wave 1)

- [ ] HEAD recorded: `d1c35bc` on `main` (verify with `git rev-parse --short HEAD`).
- [ ] Working tree clean (`git status --short` empty, except planning files for orchestration 6).
- [ ] Pinned binary present and reports terrio 0.6.0:
      `/home/andrew/AI/terrio-targets/json-usage-v0.1/release/terrio --version`.
- [ ] Full suite with `TERRIO_BIN` set: `make test`. Record `____ pass, ____ fail, ____ skip`. Expected
      1237 pass, 0 fail, 0 skip.
- [ ] `make check` status before wave 1: `____` (expected OK).

## Wave board

| Wave | Task | Title | Status |
| --- | --- | --- | --- |
| 1 | 6.1.1 | Narrow invariant 4 to options (D-61) | pending |
| 2 | 6.2.1 | Repeatable `@param` text; regenerate wrappers (D-60) | pending |
| 3 | 6.3.1 | Pin `dem` `input` as a variadic slot (D-62) | pending |

Execution is serial. Run in the order above; one task at a time.

## Wave gates

- [ ] After wave 2: `git diff -- R/terrio_*.R` changes only repeatable-argument `@param` lines (6.2.1 a–b).
- [ ] After wave 3: full `make test` green; count recorded against baseline.
- [ ] Closeout (orchestrator only): `make docs` (man/ update for the new `@param` text), then
      `make test` and `make check`.

## Task reports

<!-- Workers append "## <id>" sections here, at most 15 lines each. -->
