# Task for a coding agent in `/home/andrew/AI/terrio`: command effects metadata

You are starting a fresh session in the terrio repository. This prompt is a handoff. It describes
the goal, the boundary, and the process. It is **not** authorization to change code yet: your first
deliverable is a plan, and you must stop and wait for approval.

## Goal

Give `terrio --json-usage` and the `terrio mcp` server one shared, testable answer to: *does this
command write, does it destroy, and is it safe to retry?* Today the catalog carries no effects and
the MCP server hard-codes an 11-name `READ_ONLY` list, so every other tool is annotated destructive
and non-idempotent.

Concretely, when approved, the intended shape is:

- one effects table in code, keyed by command path, covering **every leaf command**;
- three fields published per leaf in the catalog: `effect` (`read` | `create` | `update_in_place` |
  `delete`), `idempotent` (bool), and `conditional_effects` (list of `{when_flag, effect}`);
- MCP `readOnlyHint` / `destructiveHint` / `idempotentHint` derived from that table instead of
  `READ_ONLY`, using the unconditional effect for conditional commands;
- docs and the golden catalog updated in the same change, with the catalog schema version bumped to
  the next patch after the current value (verify it; do not assume a number).

This mirrors the repository's own proposal: `planning/EXECUTION_PLAN_3.md` tasks 3.1-3.3,
`planning/GOALS.md` (G-effects, G-mcp-hints), and the unchecked item at `ROADMAP.md:25-30`. Read
those first; if the repository has moved past them, follow the repository, not this prompt.

## Repository boundary

- Work **only** in `/home/andrew/AI/terrio`.
- Do **not** edit, stage, clean, or otherwise modify `/home/andrew/AI/terriocli` or any other
  checkout. A separate session owns that repository; this task must not depend on it.
- The checkout may contain unrelated untracked files (for example `Makefile`, `TODO.md`,
  `docs/research/`). Leave them untouched. Do not clean the worktree.
- **No submission without explicit authorization.** Do not `git push`, open or update a pull
  request, file or comment on an issue, or publish anything, even if the change is complete and
  green. Stop at a local commit or a working-tree diff as instructed by the person supervising you.
- Do not fetch issues, pull requests, or documentation from the network to resolve ambiguity; read
  the repository. If a fact is only available online, record it as an open question.

## Step 0 — inspect before proposing anything

Report what you found, with file:line references, for at least:

1. `git status --short`, current branch, and `git log -1 --oneline`.
2. The catalog emitter: `crates/terrio-cli/src/usage.rs` (`describe`, `argument`, the
   `schema_version` constant) and `schemas/cli-usage-v0.1.schema.json`.
3. The golden test `crates/terrio-cli/tests/usage_golden.rs` and the golden file it compares.
4. The MCP tool builder: `crates/terrio-cli/src/mcp.rs` (`READ_ONLY`, `tool_list`, the annotation
   tests) and `crates/terrio-cli/tests/mcp.rs` (annotation assertions, especially the `vsi` one).
5. `docs/cli.md` "Machine-readable command catalog" (stability policy) and `docs/mcp.md`
   (read-only list and hint caveats).
6. `ROADMAP.md` "Machine-readable CLI metadata" and `planning/EXECUTION_PLAN_3.md` tasks 3.1-3.3.
7. Whether any effects table/module already exists (`grep -r "effect" crates/terrio-cli/src`).

Then state plainly whether the work is still unimplemented. Do not assume it is.

## Step 1 — plan, then stop

Write a plan that contains:

- the chosen module/table shape and the exact vocabulary, including how a conditional effect is
  represented and serialized (keep `access_mode`-style flat fields if that matches the catalog's
  conventions);
- how group commands (commands with subcommands) are handled — they must carry no effect;
- the list of leaves that need conditional effects, each with the flag and the two effects;
- how MCP hints are derived, including the rule for conditional commands and for tools that expose a
  mixed group;
- the schema version bump and the exact commands you will run to regenerate the golden file;
- the tests you will add (see below), named;
- anything you cannot decide from the repository, as numbered questions.

**Stop after the plan and wait for explicit approval.** Do not write code, do not run the generator,
do not modify the golden file before approval.

## Expected tests (behavior-based, not just table coverage)

Coverage alone is not enough; the tests must show that the declared effect matches what the command
actually does.

1. **Coverage:** every leaf command reachable from the command tree has exactly one effects entry;
   the failure message names the command path. Group nodes are excluded or explicitly rejected.
2. **Shape:** each entry's effect is in the vocabulary; each `when_flag` names a flag the catalog
   actually exposes for that command (a stale flag must fail).
3. **Conditional behavior** (temp directories, real runs where practical):
   - `pixel-info`: read without `--output`, create with it;
   - `nearblack`, `edit`, `clean-collar`, `rename-layer`: in-place without an output, create with one;
   - `tile`, `retile`: `--dry-run` is read-only; `--resume` fills an existing output directory;
   - `pipeline --overwrite` with no `--output`/`--save`: replaces the definition's own output.
4. **Idempotency behavior:** run the second identical call for the commands whose idempotency is
   currently a guess (`dataset-delete` on an absent dataset, `gpkg-repack` on a compact file,
   `vsi sozip optimize`, `tile`/`retile --resume`, `create --update`, `update-raster`, `overviews`,
   `edit-raster`) and assert the declared result — success-with-same-result or a refusal.
5. **Aliasing:** `convert in == out`, `dataset-copy src == dst`, and `vsi sozip create` where the
   last `PATHS` element equals an earlier one. `pixel-info` already refuses output alias input
   (`crates/terrio-cli/src/cmd/pixel_info.rs`); assert the documented outcome for the others rather
   than silence.
6. **Mixed groups:** for `vsi` and `lineref`, assert each leaf's effect and that the tool-level hint
   equals the documented projection (the most dangerous leaf effect).
7. **MCP derivation:** replace the hard-coded assertions (`mcp.rs` annotation test,
   `crates/terrio-cli/tests/mcp.rs`) with table-derived expectations.

Then run the repository's own full verification before reporting, exactly as its contributing docs
prescribe — at minimum the workspace test suite plus the catalog golden test and the MCP tests, and
the formatter/linter gates. Report the commands and their results verbatim.

## Design constraints

- **One source of truth.** The MCP hints must be derived; do not maintain a second list.
- **Keep the change bounded.** Do not add per-argument JSON Schema (`inputSchema`), do not split
  `vsi`/`lineref`/`filter` into separate tools, do not design pipeline step-level effects, do not add
  a streamability field, and do not change tool names or descriptions. Those are separate decisions.
- **Mixed groups keep one hint set per tool.** The hint is the worst case among the tool's leaves,
  and `docs/mcp.md` must say so. A per-subcommand hint would be a protocol contract change and is
  not authorized here.
- **No effect data in the CLI's help text.** Help stays help; effects come from the table.
- **Unknown is not read.** If you cannot decide a command's effect, leave it out of the plan and ask;
  do not default it to `read` or `create`.

## Facts to verify, not trust

These are recorded here so you can check them quickly; confirm each against the checkout before
relying on it:

- The catalog has no effect/idempotency/conditional fields today, and `docs/cli.md` says mutation and
  idempotency rules are outside the current version.
- `mcp.rs` sets `readOnlyHint = ro`, `destructiveHint = !ro`, `idempotentHint = ro` from
  `READ_ONLY`, which currently lists 11 commands.
- `vsi sozip create` takes a variadic `PATHS` whose last element is the output archive, and
  `--overwrite` means "replace an existing output (create adds to it otherwise; optimize refuses
  it)".
- `tile`/`retile` declare that the output directory must be new unless `--resume`.
- `pipeline --overwrite` with no output calls `plan.overwrite_output()`.
- `pixel-info` must already reject an output that equals its input or position dataset.

## Reporting back

Report: what you inspected, the plan (or the diff, once approved), the exact test commands and
results, any questions, and an explicit statement of what you did **not** do (no push, no PR, no
issue, no changes outside this repository). Keep it under 20 lines unless asked for detail.
