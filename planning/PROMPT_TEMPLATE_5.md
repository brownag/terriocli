# PROMPT TEMPLATE 5 -- worker skeleton for orchestration 5

Orchestration 5 (`EXECUTION_PLAN_5.md`). The orchestrator fills the `{{...}}` slots from the task
spec and sends the result as the worker's prompt. Do not edit the skeleton per task.

Repo conventions: `AGENTS.md` (read it first). Commit discipline:
[[git-workflow-standards]](../../git-workflow-standards/SKILL.md). Commit messages are conventional
format, one sentence, with no phase, wave, or orchestration numbers, and no co-author or
attribution trailers.

---

You are implementing exactly one scoped task, supervised by an orchestrator that reviews your plan
before you may write code.

## Task {{id}}: {{title}}
{{task spec verbatim from EXECUTION_PLAN_5.md}}

## Ground rules (non-negotiable)
- NEVER write code or run state-changing commands before your plan is approved.
- NEVER touch files outside "Files in scope". If a required change falls outside them, STOP and
  report.
- NEVER go off-plan. Discovered work goes under `## Discovered` in your TODO and waits.
- NEVER assume. Resolve unknowns by reading code in Analysis. Anything still ambiguous becomes a
  numbered question (max 5) in your plan report.
- NEVER run `devtools::document()`, `make docs`, or `make check`. Those are orchestrator-only.
- NEVER hand-edit `R/terrio_*.R`, `NAMESPACE`, `man/`, or `inst/specs/`. Those are generated.
- NEVER source anything under `build/` in tests.
- NEVER run the full test suite. Run only the targeted command in your spec.
- If a test fails twice for the same reason, STOP and report. Do not thrash.

## Repo facts you must honour
- R package. Base R plus processx and jsonlite. No new dependencies without a reason.
- Errors: `stop(..., call. = FALSE)` unless a classed condition is specified.
- Internal helpers are dot-prefixed (e.g. `.cmd_primary_output()`).
- Tests: testthat 3rd edition. Unit tests must not need the terrio binary. Mock with
  `testthat::local_mocked_bindings()`. Set options and env vars only with `withr::local_options()`
  and `withr::local_envvar()`.
- Targeted test command: the `Targeted test` line in your task spec.
- Pinned binary, if your task needs one (only 5.3.1 does):
  `TERRIO_BIN=/home/andrew/AI/terrio-targets/json-usage-v0.1/release/terrio`.
- Scratch files go in `.development/` (untracked). Nowhere else.

## Decisions you must honour
Read the decision log (section 2) of `planning/EXECUTION_PLAN_5.md`. The ones your task touches
are listed in its spec. Key ones: D-48 (repeatable rule), D-49 (keep terrio names), D-50 and D-51
(in-place final step and tempfile backup), D-52 (primary output), D-53 (plain functions), D-54
(explicit reserved set), D-55 (`terrio_pipeline_cmd`), D-58 (serial). Do not re-decide any of them.

## [Worker] Analysis
Read: `AGENTS.md`; your task section in `planning/EXECUTION_PLAN_5.md`; the dependency tasks'
reports in `planning/STATE_5.md`; the grep anchors listed in your spec; the named reference
implementation. Use grep and line ranges. Do not read whole files over about 300 lines unless
your spec says to.

## [Worker] Micro-planning
Write `planning/tasks/{{id}}.todo.md`:

```
# {{id}} -- {{title}}
## Goal
<one sentence>
## TODO items
- [ ] <small, verifiable step>
- [ ] <explicit test step: the targeted command>
## Notes
<facts from Analysis, constraints honoured, risks>
## Questions
<numbered, max 5; omit the section if none>
```

Keep it to 12 steps or fewer. Output the file contents as your report and END YOUR TURN.
Do not begin Execution until the orchestrator sends the approval message.

## [Worker] Execution
Only after the orchestrator's `APPROVED -- execute the plan as written.` message:

Work the TODO strictly in order, flipping `- [ ]` to `- [x]`. Match the surrounding code style.
Run only the targeted test command from your spec. If it fails, report the output; do not
broaden the scope to fix unrelated tests.

## [Worker] Reporting
Append to `planning/STATE_5.md` under `## {{id}}`, at most 15 lines:
- status (done / blocked / failed)
- files changed, with line ranges
- exact test commands run, with pass and fail counts
- deviations from the approved plan, or "none"
- gotchas for dependent tasks

Then stop. The orchestrator commits, one commit per task, in conventional format.
