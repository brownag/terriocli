# EXECUTION PLAN 4 -- native JSON usage dogfood and effects crosswalk

Orchestration 4. Circled goal `G21` from `planning/GOALS.md`.
This plan follows orchestration 3 (native/help parity prototype); it supersedes G11's former
released-tag gate by explicit user decision. It does not modify the terrio checkout.

## 1. Goal and scope

**Goal.** Wire terriocli to terrio's merged v0.1 `--json-usage` catalog as the default spec source,
classify the complete current terrio command catalog, and dogfood the result to expose consumer and
policy gaps. Use the evidence to prepare a bounded second-stage proposal for mutation/idempotency
effects shared with terrio MCP, including a prompt the user can hand to a coding agent in a separate
terrio session.

**In scope.**

- Adapt `R/spec_native.R` from the earlier prototype payload to the merged v0.1 tree (`command`,
  `subcommands`, `arguments`, `path`, `long`, `short`, aliases, `num_args`, and type vocabulary).
- Classify every leaf exposed by the selected current terrio revision in `build/access_overrides.json`.
- Make native JSON usage the default for `make spec`; fail closed if the selected binary does not
  support it. Keep help parsing available only by explicit `TERRIO_USAGE_SOURCE=help`.
- Regenerate the spec and wrappers from a recorded terrio revision and verify package tests/checks.
- Produce a tracked dogfood crosswalk against terriocli's access/semantics policy and terrio's MCP
  behavior, plus a bounded second-stage design and a separate-session terrio coding-agent prompt.

**Out of scope.**

- Any source, test, or documentation change in `/home/andrew/AI/terrio`; no PR, issue, push, or other
  external action. The agent prompt is a handoff only.
- Adding mutation/idempotency effects to terrio's v0.1 catalog or implementing terrio MCP changes.
- Switching or broadening the MCP tool contract in terriocli; changing `.gdalg.json`, runtime
  guardrails, CI, vignettes, or release/remote setup.
- Automatic fallback to help parsing. Unknown native argument types are not silently coerced.

**Verbatim user constraints and intent.**

- "wire up the new terrio jsonusage in terriocli so we can sortof dogfood and identify issues"
- "Classify all current commands"
- "Switch default"
- "Fail closed"
- "terriocli only but give me a prompt for a coding agent to start the terrio work in a different session"
- "yes, agree edit GOALS"

## 2. Decision log (2026-11-01)

| ID | Decision | Why |
| --- | --- | --- |
| D-37 | The native v0.1 catalog becomes the default spec source; the user explicitly supersedes G11's released-tag gate. | Dogfooding requires the normal build path to exercise the merged interface. |
| D-38 | An older binary without `--json-usage` fails clearly; help mode remains an explicit opt-in via `TERRIO_USAGE_SOURCE=help`. | Avoid silently changing metadata sources. |
| D-39 | Classify all current leaf commands from the selected upstream revision, not only the existing override set. | User chose complete current-catalog coverage; avoids a default build that only represents a stale subset. |
| D-40 | Unknown native argument types fail closed and name the command/argument. | Do not invent a schema type; resolve or explicitly scope exceptions before default generation succeeds. |
| D-41 | terriocli is the only implementation repo in this orchestration. Provide a separate-session prompt for terrio work, but do not edit terrio or take external action. | User chose local dogfooding and a separate agent handoff. |
| D-42 | Run tasks serially. | Shared spec, override registry, and generated wrappers make parallel changes conflict-prone. |
| D-43 | Use `/home/andrew/AI/terrio` at recorded commit `48efb49` as the dogfood source snapshot unless pre-wave verification finds its HEAD has changed; never use its untracked files as plan inputs. | Reproducibility; the sibling checkout contains unrelated untracked `Makefile`, `TODO.md`, and `docs/research/`. |
| D-44 | Do not change terriocli's MCP tool contract or derive local access policy from the v0.1 usage payload. | The v0.1 payload describes clap usage, while access modes/effects are consumer policy. |
| D-45 | Resolve `type: "unknown"` through a tracked exception registry (`build/native_type_fallbacks.json`), keyed `command.arg` with a decided spec type and rationale; unlisted unknowns still fail closed (D-40 amended). | The merged catalog reports `unknown` for 11 textual clap arguments in 9 leaves, so a blanket fail-closed rule blocks the full default build; D-40 already allows explicitly scoping exceptions before default generation. |
| D-46 | Continue committing on `main`; the plan's `feat/terriocli-core` branch does not exist. | Orchestrations 1-3 committed this work on `main`; keeping one linear bisectable history (user decision). |
| D-47 | When a generated wrapper name collides with a hand-written function (first case: CLI `pipeline` vs `terrio_pipeline()`), the generator appends `_cmd` (`terrio_pipeline_cmd`) instead of failing. | Keeps the existing public pipeline API while giving every catalog leaf an R wrapper; deterministic and documented in the generated roxygen (user decision). |

## 3. Reconnaissance and hazards

- Repository: `/home/andrew/AI/terriocli`, branch `feat/terriocli-core`, starting commit `3808ee5`;
  `planning/GOALS.md` is user-requested work in progress and must be preserved.
- Current full test baseline: `TERRIO_BIN=$PWD/.development/bin/terrio Rscript -e 'devtools::test()'`
  -> **FAIL 0 / WARN 0 / SKIP 0 / PASS 870**.
- No `docs/decisions/` directory or accepted ADRs are present. Durable constraints are in
  `docs/spec-format.md`, `AGENTS.md`, and `planning/EXECUTION_PLAN_1.md` through `_3.md`.
- Relevant file sizes: `R/spec_native.R` 187 lines, `R/spec_build.R` 166, `R/spec_parse.R` 376,
  `build/build_specs.R` 40, `build/compare_sources.R` 345, `R/mcp_schema.R` 150,
  `R/registry.R` 76, native tests 322, build tests 141, MCP schema tests 139.
- Existing `R/spec_native.R` and `R/spec_build.R` consume the pre-merge prototype, not merged v0.1:
  mapper expects `full_path`, `sub_algorithms`, `input_arguments`/`output_arguments`, and top-level
  command nodes; current terrio `crates/terrio-cli/src/usage.rs` emits a versioned wrapper with
  `command`, nested `subcommands`, `path`, and flat clap `arguments` (`long`, `short`, aliases,
  `num_args`, `action`). The v0.1 type vocabulary includes `unknown`.
- `.build_spec()` validates every leaf against `build/access_overrides.json`; full-catalog generation
  therefore requires every current leaf to be classified, including commands added since 0.5.0.
- `build/access_overrides.json` already records consumer policy (`family`, `semantics`, `access_mode`,
  conditional creation/update flags); do not move this policy into the parser or infer it from JSON
  usage.
- terrio `main` at `48efb49` has merged PR #461. `crates/terrio-cli/src/mcp.rs` still uses `READ_ONLY`
  for annotations; `ROADMAP.md` explicitly leaves mutation/idempotency and conditional effects as a
  separate follow-up. The catalog documentation says these semantics are outside v0.1.
- The v0.1 payload reports `type: "unknown"` for 11 arguments in 9 leaves: `clean-coverage.merge_strategy`,
  `footprint.attributes`, `gti-create.resolution`, `gti-create.bbox`, `layer-algebra.operation`,
  `overlay.operation`, `pipeline.input_kind`, `raster-index.resolution`, `raster-index.bbox`,
  `rename-layer.replacement_character`, `sort.method`. terrio source at `48efb49` shows custom clap
  parsers/enums (`Option<char>`, `NAME=VALUE`, `minx,miny,maxx,maxy`), i.e. textual grammar inputs;
  only `overlay.operation` and `sort.method` publish `choices`. These are a dogfooding finding for
  the 4.4.1 crosswalk and handoff prompt, resolved locally through D-45.
- The sibling terrio worktree has pre-existing untracked paths; no worker may clean, stage, or edit
  them. The available `.development` binaries are older than the merged v0.1 interface; orchestrator
  must build the exact selected terrio revision into a separate target path before native acceptance.
- Generated wrappers in `R/terrio_*.R`, `inst/specs/terrio_usage.json`, `NAMESPACE`, and `man/` have
  ownership rules in `AGENTS.md`. Do not hand-edit generated files; use the generator. The orchestrator
  owns roxygen and `R CMD check`.
- Key anchors: `R/spec_native.R::.native_tree/.native_arg/.native_usage/.native_spec`;
  `R/spec_build.R::.native_spec_from_bin/.build_spec/.spec_document`;
  `build/build_specs.R` source default; `Makefile` `spec`/`spec-native`; `R/spec_overrides.R`;
  `build/access_overrides.json`; terrio `usage.rs::requested/describe/argument` and `mcp.rs::READ_ONLY`.

## 4. Wave table

| Wave | Theme | Tasks | Depends on |
| --- | --- | --- | --- |
| 1 | v0.1 adapter | 4.1.1 native payload mapper and fixture tests; 4.1.2 explicit unknown-type exception registry | pre-wave P1-P4 |
| 2 | Complete command policy | 4.2.1 classify all leaves in the selected catalog | 4.1.1, 4.1.2 |
| 3 | Default-source dogfood | 4.3.1 native-default/fail-closed behavior and tests; regenerate spec/wrappers; 4.3.2 wrapper-name collision suffix and wrapper regeneration | 4.1.1, 4.1.2, 4.2.1 |
| 4 | Findings and upstream handoff | 4.4.1 effects crosswalk, bounded proposal, separate-session terrio agent prompt | 4.3.1 |

All tasks run serially (D-42). No parallel file-disjointness claims are made.

## 5. Pre-wave steps (orchestrator)

- **P1** Preserve the existing user change to `planning/GOALS.md`; record its starting diff and do
  not overwrite it while adding plan artifacts.
- **P2** Verify terrio checkout HEAD is still `48efb49`; capture `git status --short` and leave its
  untracked paths untouched. If HEAD changed, stop and ask before substituting a source revision.
- **P3** Build `/home/andrew/AI/terrio` at that exact revision using a separate
  `CARGO_TARGET_DIR=/home/andrew/AI/terrio-targets/json-usage-v0.1`; verify `terrio --version`,
  `--json-usage` root and a nested command, and record the payload revision/hash in `STATE_4.md`.
- **P4** Reconfirm package baseline (870 pass) and check dependencies (`processx`, `jsonlite`,
  `withr`, `devtools`); do not run documentation or package check before the implementation wave.

## 6. Task specifications

### 4.1.1 -- Map merged terrio v0.1 JSON usage

- **Repo:** `/home/andrew/AI/terriocli`
- **Files in scope:** edit `R/spec_native.R`, `tests/testthat/test-spec_native.R`; create or replace
  `tests/testthat/fixtures/json-usage/v0.1.json`. Scratch: `.development/4.1.1/`.
- **Depends on:** none; pre-wave P3 supplies the exact binary and a saved root/nested payload.
- **Spec:** Map the merged v0.1 wrapper (`schema_version`, `unstable`, `program`, `version`,
  `command`) into existing spec Usage/Arg structures. Recursively flatten the nested command tree,
  preserve group parents and document order, and filter to a requested leaf-key set plus its ancestor
  groups. Map `path` to full command paths; flat `arguments` to positionals/options; use `long`,
  `short`, `long_aliases`, and `short_aliases` to populate flag/aliases; map `num_args` to `nargs`,
  positional `position`, `required`, `default`, `choices`, `description`, and `type`. Respect
  booleans/actions and absent/null fields without inventing metadata. Map native `path` as a parser
  draft which the override layer can specialize. For `unknown`, stop with the command and argument
  named (D-40). Keep access modes, geo types, family, semantics, and bucket assignment policy in
  `.apply_overrides()`, not in the mapper. Add a small captured fixture proving root plus nested
  command structure, aliases, flags, multi-value args, booleans, path/string/unknown types, and group
  filtering. Do not change source defaults or overrides in this task.
- **Constraints:** no new dependencies; do not source `build/` in tests; no terrio repo changes;
  never weaken failure on unknown type to make the fixture pass.
- **Anchors:** `R/spec_native.R` named helpers; `tests/testthat/test-spec_native.R` fixture patterns;
  terrio `crates/terrio-cli/src/usage.rs::requested/describe/argument` at `48efb49`;
  `docs/spec-format.md` Arg contract.
- **Acceptance:** `Rscript -e 'devtools::test(filter = "spec_native")'` passes; fixture-only mapper
  tests assert exact flattened keys, aliases, argument counts, and type/error behavior with no binary
  and no network.

### 4.1.2 -- Resolve unknown native argument types through an explicit registry

- **Repo:** `/home/andrew/AI/terriocli`
- **Files in scope:** edit `R/spec_native.R`, `R/spec_build.R`, `tests/testthat/test-spec_native.R`,
  `tests/testthat/test-spec_build.R`; create `build/native_type_fallbacks.json`. Scratch:
  `.development/4.1.2/`.
- **Depends on:** 4.1.1 and pre-wave P3.
- **Spec:** Keep `type: "unknown"` a hard error unless the exact `command.arg` pair is listed in the
  new tracked registry. Add an optional `fallbacks` argument to `.native_spec()`/`.native_arg()`
  (default empty; no I/O in `R/spec_native.R`) and a loader in `R/spec_build.R` that reads the JSON
  registry and fails on malformed entries (unknown entry keys, non-string `type` not in the spec type
  vocabulary, empty/missing `reason`). Validate the registry against the document: every key must
  name an `unknown`-typed argument that exists in the payload, and a registry key for a non-unknown
  argument is a stale-exception error. Seed the registry with all 11 current pairs, each mapped to
  `string` with a short rationale citing the terrio source spelling of the parser/enum (e.g.
  `Option<char>`, `NAME=VALUE`, `minx,miny,maxx,maxy`); keep payload `choices` on those args. Do not
  infer types heuristically, do not add policy fields, and do not change source defaults or
  overrides in this task.
- **Constraints:** no new dependencies; tests use fixture JSON and `local_mocked_bindings()`, never
  the binary; no terrio repo changes; generated artifacts untouched.
- **Anchors:** `R/spec_native.R::.native_arg/.native_spec`; `R/spec_build.R::.native_spec_from_bin`;
  `tests/testthat/test-spec_build.R`; terrio `crates/terrio-cli/src/usage.rs::value_type` and
  `argument`; terrio `crates/terrio-cli/src/cmd/processing.rs`, `vector_dataset.rs`, `pipeline.rs`.
- **Acceptance:** `Rscript -e 'devtools::test(filter = "spec_native")'` and
  `Rscript -e 'devtools::test(filter = "spec_build")'` pass; a fixture test proves an unlisted
  `unknown` still fails with command and argument named; a scratch full-catalog `.native_spec()` run
  over `.development/p3/root-usage.json` maps every leaf with no unknown or stale-exception error and
  reports leaf/group/fallback counts.

### 4.2.1 -- Classify the complete current terrio command tree

- **Repo:** `/home/andrew/AI/terriocli`
- **Files in scope:** edit `build/access_overrides.json` only. Scratch: `.development/4.2.1/`.
- **Depends on:** 4.1.1, 4.1.2 and pre-wave P3.
- **Spec:** Using the exact v0.1 catalog at `48efb49`, add a policy override for every new leaf and
  reconcile existing entries with changed/renamed arguments. Preserve deliberate policy for existing
  commands. Classify command family and semantics, dataset/non-dataset positionals, output creation,
  in-place/destructive behavior, conditional create/update flags, and `geo_type`. Do not mechanically
  infer mutation policy from clap path hints or output argument names. Record ambiguous behavior for
  the later crosswalk rather than guessing; if any leaf cannot be responsibly classified, stop and
  report it as a blocker rather than use a blanket default. Avoid unrelated reclassification of
  existing commands.
- **Constraints:** only edit the overrides file; do not change parser, tests, terrio, generated spec,
  or wrappers in this task. Do not add an effects field to the v0.1 mapper.
- **Anchors:** `build/access_overrides.json`; `R/spec_overrides.R::.apply_overrides/.validate_usage`;
  `planning/ref2/drift-704f4d6.md`; terrio CLI help/docs and source at `48efb49`.
- **Acceptance:** a temporary full native spec build at the recorded binary succeeds through
  `.check_override_keys()` and `.validate_usage()` with no missing or extra command keys; report
  exact leaf/group/override counts and list policy decisions requiring crosswalk follow-up. Use
  `SPEC_OUT=.development/4.2.1/spec.json`; do not overwrite tracked generated artifacts here.

### 4.3.1 -- Default to native usage and dogfood the full catalog

- **Repo:** `/home/andrew/AI/terriocli`
- **Files in scope:** edit `R/spec_build.R`, `build/build_specs.R`, `Makefile`, `AGENTS.md`,
  `tests/testthat/test-spec_build.R`, and `docs/spec-format.md`; regenerate
  `inst/specs/terrio_usage.json` and `R/terrio_*.R` only through the supported generators. Scratch:
  `.development/4.3.1/`.
- **Depends on:** 4.1.1, 4.1.2, 4.2.1.
- **Spec:** Make `native` the default in `.build_spec()` and the build script/`make spec`. Keep
  `TERRIO_USAGE_SOURCE=help` as an explicit alternate. Missing/unsupported `--json-usage` must fail
  clearly; never auto-fallback. Update tests to pin both default-native and explicit-help behavior,
  including an older/mock binary error. The orchestrator then builds the full spec against the exact
  `48efb49` terrio binary, regenerates wrappers, records version and commit, and reviews the generated
  delta. Update the spec contract docs to describe native v0.1 as the default source, overrides as
  policy authority, and the `build/native_type_fallbacks.json` exception registry (unknown types stay
  hard errors unless explicitly listed). Do not change runtime MCP tool schemas or `NAMESPACE`/`man/`
  by hand.
- **Constraints:** no terrio source edits; no automatic help fallback; `unknown` must remain an error;
  generated wrappers/spec only via generators; no doc generation or `R CMD check` by worker.
- **Anchors:** `R/spec_build.R::.build_spec`; `build/build_specs.R` source default; `Makefile` targets;
  `tests/testthat/test-spec_build.R`; `docs/spec-format.md` source contract; `AGENTS.md` generation
  ownership.
- **Acceptance:** `TERRIO_BIN=<exact 48efb49 binary> TERRIO_COMMIT=48efb49 make spec` succeeds and
  records `source: json-usage`; generated spec covers every leaf in that catalog; `make regen`
  reproduces wrappers; `Rscript -e 'devtools::test(filter = "spec_build")'` passes; an old/mock binary
  fails with an actionable error; explicit help source still passes targeted builder tests. At wave
  end, orchestrator runs the full test suite and `R CMD check --no-manual`.

### 4.3.2 -- Resolve generated wrapper name collisions and regenerate wrappers

- **Repo:** `/home/andrew/AI/terriocli`
- **Files in scope:** edit `R/generate.R`, `tests/testthat/test-generate_wrappers.R`; regenerate
  `R/terrio_*.R` only through `make regen`. Scratch: `.development/4.3.2/`.
- **Depends on:** 4.3.1.
- **Spec:** The native catalog adds a `pipeline` leaf whose generated name `terrio_pipeline` is taken
  by the exported job-chaining constructor. Change `.generate_wrappers()` so that a generated name
  taken by an existing non-generated function becomes `<name>_cmd` (deterministic, applied per
  collision), keeps the original spec key in `.terrio_call()`, and still errors if the suffixed name
  also collides. Record the rename in the generated wrapper's roxygen (e.g. an `@note` naming the
  original wrapper) so the API change is discoverable. Add generator tests: a colliding key writes
  only the `_cmd` file and its body calls `.terrio_call("<key>", ...)`; a non-colliding key is
  unchanged; a double collision still errors. Then run `make regen` against the 4.3.1 spec and
  confirm 150 wrapper files, byte-identical regeneration on a second run, and that no hand-written
  `terrio_*.R` was modified. Do not run `devtools::document()` or `R CMD check` (orchestrator owns
  `make docs` and check).
- **Constraints:** no change to `.terrio_call()`, the pipeline engine, or the existing
  `terrio_pipeline()` API; no hand-edits of generated wrappers; no spec/override edits.
- **Anchors:** `R/generate.R::.generate_wrappers/.gen_render`; `tests/testthat/test-generate_wrappers.R`;
  `R/pipeline.R::terrio_pipeline`; `inst/specs/terrio_usage.json` leaf `pipeline`.
- **Acceptance:** `Rscript -e 'devtools::test(filter = "generate_wrappers")'` passes;
  `make regen` writes 150 wrappers including `R/terrio_pipeline_cmd.R`; a second `make regen` leaves
  the trees unchanged (`git status` shows no new diff); `R/terrio_pipeline.R` is not created and
  `R/pipeline.R` is untouched.

### 4.4.1 -- Produce the effects crosswalk and terrio coding-agent prompt

- **Repo:** `/home/andrew/AI/terriocli`
- **Files in scope:** create `planning/ref3/json-usage-effects-crosswalk.md` and
  `planning/TERRIO_EFFECTS_AGENT_PROMPT.md`. Scratch: `.development/4.4.1/`.
- **Depends on:** 4.3.1.
- **Spec:** Compare the dogfooded catalog, terriocli overrides, terrio `mcp.rs::READ_ONLY`, MCP
  annotation tests, and the #386 second-stage proposal. Crosswalk categories include read-only,
  create output, in-place update, conditional create/update, destructive filesystem behavior,
  idempotency, output/input aliasing, and mixed command groups (at least `vsi` and `lineref`). State
  which fields v0.1 supplies and which require a terrio effects table; distinguish current evidence
  from assumptions. Identify coverage and runtime safety tests needed for every leaf and flag-driven
  condition. Propose a bounded follow-up model and note that MCP hints remain per-tool for mixed
  groups unless the upstream design explicitly chooses a contract change. Produce a standalone prompt
  for a separate coding agent operating in `/home/andrew/AI/terrio`: require repository/status
  inspection, plan-first analysis, behavior-based coverage tests, and a stop-for-approval before code;
  tell it not to touch this terriocli checkout and not to push/open a PR without explicit
  authorization.
- **Constraints:** research/report/prompt only; do not edit any terrio file or perform network write
  actions; do not claim effects are conveyed by v0.1; do not silently turn the crosswalk into an
  implementation plan for this repository.
- **Anchors:** `planning/ref3/` output from 4.3.1; `build/access_overrides.json`;
  terrio `crates/terrio-cli/src/mcp.rs::READ_ONLY` and its MCP tests; terrio `ROADMAP.md` metadata
  section; issues #386 and PR #461; terriocli `docs/spec-format.md`.
- **Acceptance:** crosswalk has an explicit mapping status for every current terriocli leaf plus
  focused analysis of conditional and mixed-group cases; includes evidence links/paths and open
  questions. Prompt contains a clear goal, repo boundary, plan-first approval gate, expected tests,
  and no-submit rule. No code files outside the two report/prompt artifacts change.

## 7. Orchestrator closeout

- Before accepting each task, inspect its diff and rerun its targeted acceptance command.
- After 4.3.1, independently verify native generation at `48efb49`, full leaf coverage, wrapper
  regeneration stability, full tests, and `R CMD check --no-manual` (0 errors / 0 warnings).
- After 4.4.1, verify that every crosswalk statement about catalog fields is supported by the v0.1
  payload/docs and that the agent prompt respects D-41.
- Update `planning/GOALS.md`: mark G21 done only if all exit criteria pass; leave G10 as external
  watch if no compatible tagged release exists. Do not implement the terrio follow-up in this plan.
