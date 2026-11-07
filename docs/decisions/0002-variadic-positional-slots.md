---
id: "0002"
title: "Invariant 4 Applies to Options Only; Repeatable Positionals May Be Variadic Slots"
status: "Accepted" # Proposed | Accepted | Deprecated | Superseded
date: 2026-11-07
authors:
  - "Andrew G. Brown"
supersedes: null
superseded_by: null
source_context: "EXECUTION_PLAN_6 (decisions D-61, D-62)"
---

# 2. Invariant 4 Applies to Options Only; Repeatable Positionals May Be Variadic Slots

## Context and Problem Statement
The argument constructor `.new_arg()` in `R/arg.R` enforced invariant 4 (D-48) on every
repeatable argument: `max_count` must be unbounded, and `nargs` must be 1. The shipped spec
has one repeatable positional that does not fit: `dem`'s `input` takes two values (the DEM
and a color file for `color-relief`), with `max_count = 2`. The constructor rejected the
data, and the override data (`build/access_overrides.json`) was not checked by the
constructor, so the two disagreed silently.

## Decision Drivers
* The data for `dem` `input` is correct. The constructor text was wrong.
* An option cannot be bounded: its flag repeats for every value. That constraint still holds.
* A positional can be a bounded slot: its tokens are consumed in order.

## Considered Options
1. Keep invariant 4 on all repeatable arguments and split the color file into its own argument.
2. Narrow invariant 4 to options. Allow repeatable positionals with a finite `max_count` and `nargs > 1`.
3. Remove invariant 4 entirely.

## Decision Outcome
Chosen option: "Narrow invariant 4 to options", because it fixes the constructor to match
the data without changing the `dem` signature, and it keeps the option rule that prevents
ambiguous flag repetition.

Rules after this decision:
* Repeatable **option**: `max_count` must be unbounded. `nargs > 1` is an error.
* Repeatable **positional**: `max_count` may be finite. `nargs > 1` is allowed (variadic slot).
* Missing `max_count` on any repeatable argument still defaults to unbounded.

The renderer in `R/job.R` already emits repeatable positionals as separate tokens, so no
runtime code changed.

### Consequences
* **Positive**: The `dem` `input` record is valid without a signature change. The constructor
  text matches what the spec means.
* **Negative**: `.new_arg()` now accepts repeatable positionals with `nargs > 1` by default.
  A caller that wants the old option errors must pass `positional = FALSE`.
* **Trade-off accepted**: splitting the color file into its own argument would have been a
  cleaner signature but would have changed `dem`'s public signature. This was rejected.

## Validation & Compliance
* `tests/testthat/test-arg.R` checks that a repeatable positional with `max_count = 2L` and
  `nargs = 2L` keeps both values, and that options with a bounded count or fixed `nargs`
  still error.
* `tests/testthat/test-spec-contract.R` pins the `dem` `input` record as a repeatable
  positional with `nargs = 2`, `max_count = 2`, `min_count = 1`, and asserts it is the only
  repeatable positional with `nargs > 1`. This test runs without `TERRIO_BIN`.

See also [ADR 0001](0001-repeatable-argument-vector-rule.md), which documents the same arguments.
