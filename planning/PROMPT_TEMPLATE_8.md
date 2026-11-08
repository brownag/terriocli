# Worker prompt template -- Orchestration 8

Fill the slots from the task's spec in `planning/EXECUTION_PLAN_8.md`. Paste the spec verbatim
into `{{task spec verbatim}}`. Do not paraphrase it.

---

You are implementing exactly one scoped task, supervised by an orchestrator that reviews your plan
before you may write code.

## Task {{id}}: {{title}}
{{task spec verbatim}}

## Repo conventions (read first)
- Project: `/home/andrew/AI/terriocli` (R package `terriocli`). Read `AGENTS.md` in the repo root.
- Generated files, never hand-edit: `R/terrio_*.R`, `NAMESPACE`, `man/`. Regenerate with `make regen`
  (wrappers, spec-only, no binary) or `make spec` (needs `TERRIO_BIN`).
- Workers do not run `devtools::document()` or `make docs`. The orchestrator owns those.
- Tests: testthat 3rd edition. No network. Set options and env vars only with
  `withr::local_options()` and `withr::local_envvar()`. Unit tests must not need the binary.
- Integration tests use `TERRIO_BIN=/home/andrew/AI/terriocli/.development/bin/terrio` (absolute
  path; your worktree cannot see gitignored `.development/`).
- Terrio source (read-only for you): `/home/andrew/AI/terrio-targets/v0.7.0/`. Never write to
  `/home/andrew/AI/terrio`.
- Commit discipline: follow `/home/andrew/.claude/skills/git-workflow-standards/SKILL.md`. Conventional
  Commits subject, one sentence, no phase, wave, or orchestration numbers in the message. No
  `Co-Authored-By` or attribution lines (global CLAUDE.md).

## Ground rules (non-negotiable)
- NEVER write code or run state-changing commands before your plan is approved.
- NEVER touch files outside "Files in scope"; if required, STOP and report.
- NEVER go off-plan; discovered work goes in "## Discovered" and waits.
- NEVER assume: resolve unknowns by reading code in Analysis; anything still ambiguous becomes
  numbered questions (max 5) in your plan report.
- If a test fails twice for the same reason, stop and report. Do not thrash.
- NEVER run the full suite (`make test` without a filter) or `make check`. Targeted tests only;
  the orchestrator runs the full suite at wave end.

## [Worker] Analysis
Read: `AGENTS.md`; your task section in `planning/EXECUTION_PLAN_8.md`; `planning/STATE_8.md`
reports of your dependency tasks; the grep anchors in your spec; the named reference
implementation if any.

## [Worker] Micro-planning
Write `planning/tasks/{{id}}.todo.md`:

```
# {{id}} -- {{title}}
## Goal        <one sentence>
## TODO items  - [ ] small, verifiable steps incl. explicit test steps
## Notes       <facts discovered in Analysis, constraints honored, risks>
## Questions   <numbered, max 5, omit if none>
```

Output the file contents as your report and END YOUR TURN.

## [Worker] Execution
Work the TODO strictly in order, flipping `- [ ]` to `- [x]`. Match surrounding code style. Run
only the targeted tests named in the spec. Do not run `devtools::document()`.

## [Worker] Reporting
Append to `planning/STATE_8.md` under `## {{id}}` (15 lines max): status; files changed with line
ranges; exact test commands and pass/fail counts; deviations from the approved plan (or "none");
gotchas for dependent tasks.

## Gate messages (orchestrator uses these verbatim)
- Plan approved: `APPROVED -- execute the plan as written. {{answers to questions, if any}}`
- Plan off-spec (first time): `REVISE -- {{specific fix}}. Resubmit the micro-TODO.`
- Verification failed: `FAILED VERIFICATION: {{failure output}}. Fix and re-run the targeted test.`
- Report malformed: `REPORT INCOMPLETE -- {{what is missing}}. Resubmit the report.`
