---
id: "0001"
title: "Repeatable Arguments Accept a Vector and Emit One Token per Value"
status: "Accepted" # Proposed | Accepted | Deprecated | Superseded
date: 2026-11-07
authors:
  - "Andrew G. Brown"
supersedes: null
superseded_by: null
source_context: "EXECUTION_PLAN_6 (decision D-60)"
---

# 1. Repeatable Arguments Accept a Vector and Emit One Token per Value

## Context and Problem Statement
terrio marks some arguments as repeatable. At runtime, the renderer in `R/job.R` already
accepts a vector for these arguments and emits one flag (for options) or one token (for
positionals) per value. The generated wrappers in `R/terrio_*.R` did not say so. Users
reading the reference docs could not tell that `c("a", "b")` is valid, or how it is passed.

## Decision Drivers
* The rule applies to 301 repeatable arguments in the shipped spec, so it must be stated
  once, in the generator, not hand-written per wrapper.
* Generated wrapper signatures are a public surface. Changing them breaks callers.
* The runtime behaviour already existed and was correct.

## Considered Options
1. Change repeatable wrapper signatures to take a list or to add a separate `...` form.
2. Document the existing vector behaviour in the generated `@param` text.
3. Leave the docs as they were.

## Decision Outcome
Chosen option: "Document the existing vector behaviour in the generated `@param` text",
because it describes behaviour that already works without changing any signature or any
runtime code.

Repeatable arguments get one extra sentence in their `@param` text:
* Options: `Repeatable: pass a vector; each value is passed as its own flag.`
* Positionals: `Repeatable: pass a vector; each value is passed as its own argument.`

The sentence is added in `R/generate.R`. It is emitted only when `a$repeatable` is TRUE.

### Consequences
* **Positive**: The rule is stated in the generator and in `man/`. No signature changes.
* **Negative**: 122 wrapper files and 122 `man/` pages change, all in `@param` lines.
  Any future change to this sentence is also a 122-file diff.

## Validation & Compliance
* `make regen` is idempotent (a second run is byte-identical).
* `tests/testthat/test-generate_wrappers.R` checks that repeatable arguments carry the
  sentence and that non-repeatable ones do not.
* Contract rule 2 in `tests/testthat/test-spec-contract.R` requires committed wrappers to
  match regenerated output byte-for-byte.

See also [ADR 0002](0002-variadic-positional-slots.md), which sets the constructor rule for these
arguments.
