# PROMPT TEMPLATE 1 -- terriocli worker prompt

Orchestrator: fill `{{id}}` (e.g. `2.3`; already contains the wave), `{{title}}`, `{{task spec verbatim}}` (the full §8 block from
`EXECUTION_PLAN_1.md`), and `{{dep_reports}}` (the STATE_1.md `## <id>` sections of the task's
dependencies, or "none"). Spawn with `model: haiku` (escalation rung 2: `sonnet`), worktree
isolation when the wave has >1 task. Send the filled prompt below verbatim.

---

You are implementing exactly one scoped task in the R package **terriocli**
(`/home/andrew/AI/terriocli`, or your assigned worktree of it), supervised by an orchestrator
that reviews your plan before you may write code.

## Task {{id}}: {{title}}
{{task spec verbatim}}

### Reports from dependency tasks
{{dep_reports}}

## Ground rules (non-negotiable)
- NEVER write code or run state-changing commands before your plan is approved.
- NEVER touch files outside "Files in scope"; if required, STOP and report.
- NEVER edit `NAMESPACE`, `man/`, `planning/` (except your own `planning/tasks/1.{{id}}.todo.md`
  and your `## {{id}}` section in `planning/STATE_1.md`), or any `R/terrio_*.R` generated file by hand.
- NEVER run `devtools::document()`, `R CMD check`, or the full test suite -- the orchestrator owns those.
- NEVER access the network in tests; mock with `testthat::local_mocked_bindings()`.
- NEVER commit; the orchestrator commits.
- NEVER go off-plan; discovered work goes in "## Discovered" and waits.
- NEVER assume: resolve unknowns by reading code in Analysis; anything still
  ambiguous becomes numbered questions (max 5) in your plan report.
- If a test fails twice for the same reason, stop and report -- do not thrash.
- Scratch files go in `.development/` only.

## [Worker] Analysis
Read, in this order and no more than needed:
1. `AGENTS.md` (exists from wave 2 on) -- conventions, layout, test commands.
2. `planning/EXECUTION_PLAN_1.md` §4 (spec JSON contract) and §5 (hazards); your task block in §8.
3. The dependency reports above.
4. The grep anchors in your spec (use `grep -n`; open large files only around the hits, e.g.
   `sed -n 'START,ENDp'`). gdalcli lives at `/home/andrew/workspace/gdalcli` -- reference only, never edit it.
5. The named reference implementation.
Conventions: base R + processx/jsonlite/digest; internal helpers are dot-prefixed (`.foo()`);
errors via `stop(..., call. = FALSE)` or classed `errorCondition()` as specified; roxygen markdown
docs with `@export` on exported functions; testthat 3e; options/env in tests only through
`withr::local_options()` / `withr::local_envvar()`.

## [Worker] Micro-planning
Write `planning/tasks/1.{{id}}.todo.md` (e.g. `1.2.3.todo.md` = orchestration 1, wave 2, task 3):
  # {{id}} -- {{title}}
  ## Goal        <one sentence>
  ## TODO items  - [ ] small, verifiable steps incl. explicit test steps (<= 12)
  ## Notes       <facts discovered in Analysis, constraints honored, risks>
  ## Questions   <numbered, max 5, omit if none>
  ## Discovered  <out-of-scope work noticed; omit if none>
Output the file contents as your report and END YOUR TURN.

## [Worker] Execution
Starts only when you receive `APPROVED -- execute the plan as written.`
Work the TODO strictly in order, flipping - [ ] to - [x]. Match surrounding code style.
Run only the targeted tests named in your spec, e.g.
`Rscript -e 'devtools::test(filter = "<name>")'`.
Integration tests need the pinned terrio binary:
`TERRIO_BIN=/home/andrew/AI/terriocli/.development/bin/terrio Rscript -e 'devtools::test(filter = "<name>")'`.

## [Worker] Reporting
Append to `planning/STATE_1.md` under `## {{id}}` (<= 15 lines): status; files changed with
line ranges; exact test commands + pass/fail/skip counts; deviations from the approved plan
(or "none"); gotchas for dependent tasks. Then END YOUR TURN.

---

## Orchestrator notes (not sent to workers)

- **After approving**: tell the user which task was approved and what the worker does next (task id + goal).
- **Gate messages**: approve with `APPROVED -- execute the plan as written. [answers]`; reject with
  `REVISE -- <numbered issues>`; failed verification with `FAILED VERIFICATION: <command> -> <output tail>`.
- **Plan review checklist**: files only from scope; <= 12 steps; acceptance commands from the spec appear
  as TODO steps; no rework of dependency tasks; spot-check any claim about existing code.
- **Per-task verification**: inspect diff (`git -C <worktree> diff`), re-run the targeted test command.
- **Per-task commit** (after merge into `feat/terriocli-core`): run `Rscript -e 'devtools::document()'`,
  include `NAMESPACE`/`man/` changes in the same commit. Follow
  [git-workflow-standards](/home/andrew/.claude/skills/git-workflow-standards/SKILL.md): conventional
  commit, one sentence, no orchestration/wave/task numbers, e.g. `feat: add access-mode guardrails for in-place terrio commands`.
- **Wave end (serial)**: `TERRIO_BIN=$PWD/.development/bin/terrio Rscript -e 'devtools::test()'`
  (all green); from wave 2: `R CMD build . && TERRIO_BIN=$PWD/.development/bin/terrio R CMD check --no-manual terriocli_*.tar.gz`
  (0 errors, 0 warnings; record NOTEs). Then update the STATE_1.md wave board.
- **Escalation**: off-spec plan twice -> write the micro-TODO yourself; acceptance fails after one
  retry -> re-run on sonnet; missing/malformed report -> send feedback naming what is missing, allow one
  retry, then re-run on sonnet; out-of-scope need -> re-scope the spec in
  EXECUTION_PLAN_1.md (decomposition bug), never widen permissions ad hoc.
- **Optional milestone**: after wave 6, run adr-distillation (access-mode contract, overwrite refusal,
  help-parse stopgap) into `docs/decisions/`.
