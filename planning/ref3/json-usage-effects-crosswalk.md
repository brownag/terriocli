# JSON usage v0.1 effects crosswalk

Task 4.4.1. Report only: no package code, no terrio change, no external action.

**Snapshots.** The dogfooded catalog is `inst/specs/terrio_usage.json` (tracked; terrio 0.6.0 at
`48efb49`, `source: json-usage`; 154 entries = 150 leaves + 4 groups). The terrio checkout was
observed at `93d8917` while this report was written; the catalog there is `schema_version 0.1.1`
(commit `93d8917` "version the JSON command catalog and guard it with a golden test"). `93d8917`
changes only `usage.rs` (version constant), its schema, the golden test/file, `docs/cli.md` and the
Python tests, so the command sources and `mcp.rs` cited below are identical at both revisions.
Neither revision carries mutation/idempotency metadata.

**Question.** terriocli already derives a rich access policy from `build/access_overrides.json`.
terrio's MCP server derives three hints per tool from a hard-coded `READ_ONLY` list, and terrio's
v0.1 `--json-usage` catalog carries no effects at all. This report maps those three surfaces leaf by
leaf, separates what is *evidence* from what is *assumption*, and scopes a bounded upstream
follow-up.

## Evidence classes

Every status below rests on one of these; the table's `status` column never claims more than the
class allows.

| Class | Meaning | Sources used here |
| --- | --- | --- |
| **E1** | Read directly from a tracked artifact or source file | `inst/specs/terrio_usage.json`; `build/access_overrides.json`; terrio `usage.rs`, `mcp.rs`, `cmd/*.rs`, `schemas/cli-usage-v0.1.schema.json`, `docs/cli.md` |
| **E2** | Consumer policy asserted by terriocli (hand-curated, not measured at runtime) | `build/access_overrides.json` `semantics` and `access_mode`; `docs/spec-format.md` |
| **E3** | Runtime behavior observed or enforced in code for that command | terrio command bodies cited by file:line; terriocli `R/guardrails.R` |
| **A** | Assumption with no runtime test yet | listed in §11 open questions |

## Headline findings

1. **v0.1 conveys no effects.** `usage.rs::describe` emits `name`, `path`, `description`, `aliases`,
   `arguments`, `subcommands`; `argument` adds flags/aliases/position/type/default/choices/arity/
   action/global/value names/delimiter/allow-hyphen-values. There is no `effect`, `idempotent`,
   `conditional_effects`, argument role, or streamability field. `docs/cli.md` states it explicitly:
   "conditional
   requirements, conflicts, mutation/idempotency rules and pipeline-step semantics are outside this
   version." Every effect statement in terriocli is therefore *consumer policy*, not catalog data.
2. **terrio MCP hints are a coarse projection of one list.** `mcp.rs:40` names 11 read-only
   top-level tools; `mcp.rs:375` sets `readOnlyHint = ro`, `destructiveHint = !ro`,
   `idempotentHint = ro`. Every non-read-only tool is therefore destructive and non-idempotent,
   including pure create commands such as `convert` and `warp`.
3. **terriocli's MCP projection differs from terrio's.** `R/mcp_schema.R:113-115` maps
   `readOnlyHint = read_only`, `destructiveHint = mutates_in_place`, `idempotentHint = idempotent`.
   So `convert` is destructive in terrio's server and non-destructive in terriocli's, from the same
   command. This divergence is a policy choice in each consumer, not drift to reconcile silently.
4. **16 leaves are read-only in terriocli; 11 of them are read-only in terrio MCP.** The five
   exceptions (`lineref get-coord`, `lineref get-pos`, `vsi list`, `vsi sozip list`,
   `vsi sozip validate`) sit inside mixed MCP tools whose hint is set per tool, not per leaf.
5. **`vsi sozip create` cannot express its output at all.** Its variadic `PATHS` holds the inputs and
   the output archive as the last element (`vsi.rs:181` `split_last`), so no argument carries
   `create_or_overwrite`. It is the only writing leaf with no output-mode argument.
6. **46 leaves create-or-replace through `--append`/`--overwrite`.** This is a *guardrail*
   distinction (new file vs replace existing), not an effect-class change: both are writes. Only four
   leaves have a flag that flips read vs write (`create_when_arg_present`).
7. **Effects remain unimplemented upstream at both observed revisions.** `ROADMAP.md:25-30` keeps
   "Mutation/idempotency metadata and conditional command effects" unchecked; `planning/GOALS.md`
   (G-effects, G-mcp-hints) and `planning/EXECUTION_PLAN_3.md` tasks 3.1-3.3 describe the work, and
   no `effects.rs`/effect field exists in `crates/terrio-cli/src/`. Whether the maintainers will
   adopt that proposal is an open question (§11).
8. **Two data-quality findings reported, not fixed here:** the `as-features` override types its
   `input` as `vector_dataset` while terrio reads a raster, and terrio HEAD moved from the dogfood
   commit `48efb49` to `93d8917` (catalog `0.1.1`). No artifact was retargeted.

## 1. What v0.1 supplies

| Field group | v0.1 | Used by this crosswalk as |
| --- | --- | --- |
| `schema_version`, `unstable`, `program`, `version` | yes | snapshot identification only |
| command `name`, `path`, `aliases`, `description`, `subcommands` | yes | leaf identification, group structure |
| argument `name`, `long`, `short`, `long_aliases`, `short_aliases` | yes | write-surface column (argument names/flags) |
| argument `position`, `required`, `type`, `default`, `choices`, `num_args`, `action`, `global`, `value_names`, `value_delimiter`, `allow_hyphen_values`, `description` | yes | secondary evidence about arity and free-text parsers |
| command `effect` / `idempotent` / `conditional_effects` | **no** | nothing; every effect is E2 policy |
| per-argument role (`input`/`output`/`in-out`) or access mode | **no** | nothing; terriocli's `access_mode` is E2 |
| dataset kind (`raster_dataset`, `vector_dataset`, …) | **no** | nothing; `geo_type` is E2 |
| pipeline streamability, per-step effects | **no** | nothing; `pipeline_streamable` is E2 |

Consequence: a consumer that reads only the catalog cannot tell `info` from `convert`. It can infer
"this command has an argument whose help says OUTPUT" at best, which is exactly the heuristic that
4.2.1 refused to use as policy (`docs/spec-format.md`: the overrides file is the policy authority).

## 2. Three surfaces compared

| Surface | Where | Granularity | Effect vocabulary | Weakness exposed |
| --- | --- | --- | --- | --- |
| Catalog | `inst/specs/terrio_usage.json` | leaf | none | no effects, no roles |
| terriocli overrides | `build/access_overrides.json` | leaf + per-argument mode | `read_only`, `create_or_overwrite`, `update_in_place`, `conditional_update`, `destructive_fs`; `semantics` {`read_only`, `mutates_in_place`, `idempotent`, `pipeline_streamable`} | hand-curated; not shared with terrio |
| terrio MCP | `mcp.rs:40,375` | top-level tool | `readOnlyHint`, `destructiveHint`, `idempotentHint`, `openWorldHint` | 11-name allow-list; groups collapse many leaves |

The vocabulary alignment is good where both exist: terriocli's five access modes are a superset of
the four effects in the upstream proposal (`read`, `create`, `update_in_place`, `delete`), and
`conditional_update {create_when_arg_present}` matches the proposal's `Condition`, flattened. The gap
is ownership and publication, not shape.

## 3. Mapping status

Each of the 150 leaves gets exactly one status. Statuses describe the **mapping between the three
surfaces**, never a field v0.1 supplies. Precedence is listed top to bottom (first match wins), so a
leaf's secondary traits are visible in its policy column instead.

| Status | Count | Rule | What would close it |
| --- | --- | --- | --- |
| `mixed-group-divergence` | 5 | terriocli `read_only` true, but its MCP tool is not read-only | per-leaf effects (or split tools) |
| `destructive` | 4 | any argument `destructive_fs` | `delete` effect + destructive hint |
| `in-place` | 5 | any argument `update_in_place`, no `destructive_fs` | `update_in_place` effect |
| `aliasing` | 1 | writes, but no argument carries an output mode | argument roles or per-command alias rule |
| `conditional` | 8 | a flag or optional output changes the effect class | `conditional_effects` |
| `aligned-read` | 11 | terriocli `read_only` and MCP read-only agree | nothing; corroborated by absence of an output argument |
| `create` | 116 | writes a new output; no conditional trigger | `create` effect + idempotency |

Totals: **150** leaves. Family split (catalog order): pointcloud 42, vector 41, raster 39, vsi 9,
manage 8, meta 6, multidim 4, crs 1. Policy split: 16 `read_only`, 13 `mutates_in_place`,
105 `idempotent` (45 not), 77 `pipeline_streamable: false`.

Reading the table: `write surface` lists the arguments that carry a non-`none` mode, in the form
`name(mode)`; the function and flag names come from the catalog (E1), the modes from the overrides
(E2). **No row receives an effect field from v0.1.** The `evidence` column names the classes that
support the status: every row has E1 (the catalog arguments/flags) and E2 (terriocli policy); rows
whose status is `conditional` or `aliasing` add E3, a source line or runtime guard cited in §5 or §7.
`--append`/`--overwrite`/`--update`/`--dry-run`/`--resume` are listed because the catalog exposes
them (E1) and they gate behavior (§5). `MCP tool hint` is the *top-level* tool that would
invoke this leaf, with terrio's current triple from `mcp.rs:375`; `[read-only]` means
`ro=1, destructive=0, idempotent=1`, `[destr, non-idem]` means `ro=0, destructive=1,
idempotent=0`.

## 4. Leaf table

| # | leaf (spec key) | wrapper | family | write surface (arg=terriocli mode) | terriocli policy | MCP tool hint | evidence | status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | `as-features` | `terrio_as_features` | vector | input(read), output(create); --append --overwrite | write, new output; idem=F; stream=T | as-features [destr, non-idem] | E1,E2 | create |
| 2 | `attach-palette` | `terrio_attach_palette` | raster | palette(read), input(read), output(create); --overwrite | write, new output; idem=T; stream=F | attach-palette [destr, non-idem] | E1,E2 | create |
| 3 | `blend` | `terrio_blend` | raster | input(read), overlay(read), output(create) | write, new output; idem=T; stream=F | blend [destr, non-idem] | E1,E2 | create |
| 4 | `buffer` | `terrio_buffer` | vector | input(read), output(create); --append --overwrite | write, new output; idem=F; stream=T | buffer [destr, non-idem] | E1,E2 | create |
| 5 | `calc` | `terrio_calc` | raster | output(create), input(read), outfile(create); --overwrite | write, new output; idem=T; stream=F | calc [destr, non-idem] | E1,E2 | create |
| 6 | `catalog` | `terrio_catalog` | raster | index(read), output(create) | write, new output; idem=T; stream=F | catalog [destr, non-idem] | E1,E2 | create |
| 7 | `centroid` | `terrio_centroid` | vector | input(read), output(create); --append --overwrite | write, new output; idem=F; stream=T | centroid [destr, non-idem] | E1,E2 | create |
| 8 | `check` | `terrio_check` | meta | input(read) | read-only; idem=T; stream=F | check [read-only] | E1,E2 | aligned-read |
| 9 | `check-coverage` | `terrio_check_coverage` | vector | input(read), output(create); --append --overwrite | write, new output; idem=F; stream=F | check-coverage [destr, non-idem] | E1,E2 | create |
| 10 | `clean` | `terrio_clean` | vector | input(read), output(create); --append --overwrite | write, new output; idem=F; stream=T | clean [destr, non-idem] | E1,E2 | create |
| 11 | `clean-collar` | `terrio_clean_collar` | raster | input(cond), output(create); --update | write, in-place; idem=T; stream=F; --output=read | clean-collar [destr, non-idem] | E1,E2,E3 | conditional |
| 12 | `clean-coverage` | `terrio_clean_coverage` | vector | input(read), output(create); --append --overwrite | write, new output; idem=F; stream=F | clean-coverage [destr, non-idem] | E1,E2 | create |
| 13 | `combine` | `terrio_combine` | vector | input(read), output(create); --append --overwrite | write, new output; idem=F; stream=T | combine [destr, non-idem] | E1,E2 | create |
| 14 | `compare` | `terrio_compare` | raster | reference(read), input(read) | read-only; idem=T; stream=F | compare [read-only] | E1,E2 | aligned-read |
| 15 | `concat` | `terrio_concat` | vector | input(read), output(create); --append --overwrite | write, new output; idem=F; stream=F | concat [destr, non-idem] | E1,E2 | create |
| 16 | `concave-hull` | `terrio_concave_hull` | vector | input(read), output(create); --append --overwrite | write, new output; idem=F; stream=T | concave-hull [destr, non-idem] | E1,E2 | create |
| 17 | `contour` | `terrio_contour` | raster | input(read), output(create); --append --overwrite | write, new output; idem=F; stream=T | contour [destr, non-idem] | E1,E2 | create |
| 18 | `convert` | `terrio_convert` | manage | input(read), output(create); --append --overwrite | write, new output; idem=F; stream=T | convert [destr, non-idem] | E1,E2 | create |
| 19 | `convex-hull` | `terrio_convex_hull` | vector | input(read), output(create); --append --overwrite | write, new output; idem=F; stream=T | convex-hull [destr, non-idem] | E1,E2 | create |
| 20 | `create` | `terrio_create` | vector | output(create), schema(read), like(read); --update --overwrite | write, new output; idem=F; stream=F | create [destr, non-idem] | E1,E2 | create |
| 21 | `create-raster` | `terrio_create_raster` | raster | output(create), like(read); --overwrite | write, new output; idem=T; stream=F | create-raster [destr, non-idem] | E1,E2 | create |
| 22 | `crs` | `terrio_crs` | crs | - | read-only; idem=T; stream=F | crs [read-only] | E1,E2 | aligned-read |
| 23 | `dataset-copy` | `terrio_dataset_copy` | manage | source(read), destination(create); --overwrite | write, new output; idem=T; stream=F | dataset-copy [destr, non-idem] | E1,E2 | create |
| 24 | `dataset-delete` | `terrio_dataset_delete` | manage | inputs(destr) | write, in-place; idem=T; stream=F | dataset-delete [destr, non-idem] | E1,E2 | destructive |
| 25 | `dataset-files` | `terrio_dataset_files` | manage | input(read) | read-only; idem=T; stream=F | dataset-files [read-only] | E1,E2 | aligned-read |
| 26 | `dataset-rename` | `terrio_dataset_rename` | manage | source(destr), destination(create); --overwrite | write, in-place; idem=F; stream=F | dataset-rename [destr, non-idem] | E1,E2 | destructive |
| 27 | `dem` | `terrio_dem` | raster | input(read), output(create) | write, new output; idem=T; stream=F | dem [destr, non-idem] | E1,E2 | create |
| 28 | `dissolve` | `terrio_dissolve` | vector | input(read), output(create); --append --overwrite | write, new output; idem=F; stream=T | dissolve [destr, non-idem] | E1,E2 | create |
| 29 | `edit` | `terrio_edit` | vector | input(cond), output(create); --overwrite | write, in-place; idem=T; stream=F; --output=read | edit [destr, non-idem] | E1,E2,E3 | conditional |
| 30 | `edit-raster` | `terrio_edit_raster` | raster | input(update) | write, in-place; idem=T; stream=F | edit-raster [destr, non-idem] | E1,E2 | in-place |
| 31 | `enhance` | `terrio_enhance` | raster | input(read), output(create) | write, new output; idem=T; stream=T | enhance [destr, non-idem] | E1,E2 | create |
| 32 | `export-schema` | `terrio_export_schema` | vector | input(read), output(create); --overwrite | write, new output; idem=F; stream=F | export-schema [destr, non-idem] | E1,E2 | create |
| 33 | `fill-nodata` | `terrio_fill_nodata` | raster | input(read), output(create), mask(read) | write, new output; idem=T; stream=F | fill-nodata [destr, non-idem] | E1,E2 | create |
| 34 | `filter approximatecoplanar` | `terrio_filter_approximatecoplanar` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 35 | `filter assign` | `terrio_filter_assign` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 36 | `filter chipper` | `terrio_filter_chipper` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 37 | `filter cluster` | `terrio_filter_cluster` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 38 | `filter colorization` | `terrio_filter_colorization` | pointcloud | input(read), output(create), raster(read) | write, new output; idem=T; stream=F | filter [destr, non-idem] | E1,E2 | create |
| 39 | `filter covariancefeatures` | `terrio_filter_covariancefeatures` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 40 | `filter crop` | `terrio_filter_crop` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 41 | `filter csf` | `terrio_filter_csf` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 42 | `filter dbscan` | `terrio_filter_dbscan` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 43 | `filter decimation` | `terrio_filter_decimation` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 44 | `filter dem` | `terrio_filter_dem` | pointcloud | input(read), output(create), raster(read) | write, new output; idem=T; stream=F | filter [destr, non-idem] | E1,E2 | create |
| 45 | `filter eigenvalues` | `terrio_filter_eigenvalues` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 46 | `filter elm` | `terrio_filter_elm` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 47 | `filter estimaterank` | `terrio_filter_estimaterank` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 48 | `filter expression` | `terrio_filter_expression` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 49 | `filter hag_delaunay` | `terrio_filter_hag_delaunay` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 50 | `filter hag_nn` | `terrio_filter_hag_nn` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 51 | `filter head` | `terrio_filter_head` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 52 | `filter hexbin` | `terrio_filter_hexbin` | pointcloud | input(read), output(create), density(create) | write, new output; idem=T; stream=F | filter [destr, non-idem] | E1,E2 | create |
| 53 | `filter iqr` | `terrio_filter_iqr` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 54 | `filter locate` | `terrio_filter_locate` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 55 | `filter lof` | `terrio_filter_lof` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 56 | `filter mad` | `terrio_filter_mad` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 57 | `filter merge` | `terrio_filter_merge` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=F | filter [destr, non-idem] | E1,E2 | create |
| 58 | `filter miniball` | `terrio_filter_miniball` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 59 | `filter nndistance` | `terrio_filter_nndistance` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 60 | `filter normal` | `terrio_filter_normal` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 61 | `filter outlier` | `terrio_filter_outlier` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 62 | `filter overlay` | `terrio_filter_overlay` | pointcloud | input(read), output(create), datasource(read) | write, new output; idem=T; stream=F | filter [destr, non-idem] | E1,E2 | create |
| 63 | `filter pmf` | `terrio_filter_pmf` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 64 | `filter radialdensity` | `terrio_filter_radialdensity` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 65 | `filter range` | `terrio_filter_range` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 66 | `filter reciprocity` | `terrio_filter_reciprocity` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 67 | `filter sample` | `terrio_filter_sample` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 68 | `filter skewnessbalancing` | `terrio_filter_skewnessbalancing` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 69 | `filter smrf` | `terrio_filter_smrf` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 70 | `filter sort` | `terrio_filter_sort` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 71 | `filter splitter` | `terrio_filter_splitter` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 72 | `filter tail` | `terrio_filter_tail` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 73 | `filter voxelcenternearestneighbor` | `terrio_filter_voxelcenternearestneighbor` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 74 | `filter voxeldownsize` | `terrio_filter_voxeldownsize` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 75 | `filter zsmooth` | `terrio_filter_zsmooth` | pointcloud | input(read), output(create) | write, new output; idem=T; stream=T | filter [destr, non-idem] | E1,E2 | create |
| 76 | `footprint` | `terrio_footprint` | vector | input(read), output(create), mask(read); --append --overwrite | write, new output; idem=F; stream=F | footprint [destr, non-idem] | E1,E2 | create |
| 77 | `formats` | `terrio_formats` | meta | - | read-only; idem=T; stream=F | formats [read-only] | E1,E2 | aligned-read |
| 78 | `gpkg-repack` | `terrio_gpkg_repack` | manage | input(update) | write, in-place; idem=T; stream=F | gpkg-repack [destr, non-idem] | E1,E2 | in-place |
| 79 | `gpkg-validate` | `terrio_gpkg_validate` | meta | input(read) | read-only; idem=T; stream=F | gpkg-validate [read-only] | E1,E2 | aligned-read |
| 80 | `grid` | `terrio_grid` | raster | input(read), output(create) | write, new output; idem=T; stream=T | grid [destr, non-idem] | E1,E2 | create |
| 81 | `gti-create` | `terrio_gti_create` | raster | input(read), output(create), mask(read); --overwrite | write, new output; idem=F; stream=F | gti-create [destr, non-idem] | E1,E2 | create |
| 82 | `identify` | `terrio_identify` | meta | inputs(read) | read-only; idem=T; stream=F | identify [read-only] | E1,E2 | aligned-read |
| 83 | `info` | `terrio_info` | meta | input(read) | read-only; idem=T; stream=F | info [read-only] | E1,E2 | aligned-read |
| 84 | `is-valid` | `terrio_is_valid` | vector | input(read), output(create); --append --overwrite | write, new output; idem=F; stream=T | is-valid [destr, non-idem] | E1,E2 | create |
| 85 | `layer-algebra` | `terrio_layer_algebra` | vector | input(read), method(read), output(create); --append --overwrite | write, new output; idem=F; stream=F | layer-algebra [destr, non-idem] | E1,E2 | create |
| 86 | `lineref create` | `terrio_lineref_create` | vector | output(create), lines(read), points(read) | write, new output; idem=T; stream=F | lineref [destr, non-idem] | E1,E2 | create |
| 87 | `lineref get-coord` | `terrio_lineref_get_coord` | vector | parts(read) | read-only; idem=T; stream=F | lineref [destr, non-idem] | E1,E2 | mixed-group-divergence |
| 88 | `lineref get-pos` | `terrio_lineref_get_pos` | vector | parts(read) | read-only; idem=T; stream=F | lineref [destr, non-idem] | E1,E2 | mixed-group-divergence |
| 89 | `lineref get-subline` | `terrio_lineref_get_subline` | vector | output(create), parts(read) | write, new output; idem=T; stream=F | lineref [destr, non-idem] | E1,E2 | create |
| 90 | `make-point` | `terrio_make_point` | vector | input(read), output(create); --append --overwrite | write, new output; idem=F; stream=T | make-point [destr, non-idem] | E1,E2 | create |
| 91 | `make-valid` | `terrio_make_valid` | vector | input(read), output(create); --append --overwrite | write, new output; idem=F; stream=T | make-valid [destr, non-idem] | E1,E2 | create |
| 92 | `mdconvert` | `terrio_mdconvert` | multidim | input(read), output(create) | write, new output; idem=T; stream=F | mdconvert [destr, non-idem] | E1,E2 | create |
| 93 | `mdinfo` | `terrio_mdinfo` | multidim | input(read) | read-only; idem=T; stream=F | mdinfo [read-only] | E1,E2 | aligned-read |
| 94 | `mdmosaic` | `terrio_mdmosaic` | multidim | inputs(read), output(create) | write, new output; idem=T; stream=F | mdmosaic [destr, non-idem] | E1,E2 | create |
| 95 | `mdread` | `terrio_mdread` | multidim | input(read) | read-only; idem=T; stream=F | mdread [read-only] | E1,E2 | aligned-read |
| 96 | `mosaic` | `terrio_mosaic` | raster | input(read), output(create) | write, new output; idem=T; stream=F | mosaic [destr, non-idem] | E1,E2 | create |
| 97 | `nearblack` | `terrio_nearblack` | raster | input(cond), output(create); --update | write, in-place; idem=T; stream=F; --output=read | nearblack [destr, non-idem] | E1,E2,E3 | conditional |
| 98 | `neighbors` | `terrio_neighbors` | raster | input(read), output(create) | write, new output; idem=T; stream=T | neighbors [destr, non-idem] | E1,E2 | create |
| 99 | `nodata-to-alpha` | `terrio_nodata_to_alpha` | raster | input(read), output(create) | write, new output; idem=T; stream=T | nodata-to-alpha [destr, non-idem] | E1,E2 | create |
| 100 | `overlay` | `terrio_overlay` | vector | input(read), overlay(read), output(create) | write, new output; idem=F; stream=F | overlay [destr, non-idem] | E1,E2 | create |
| 101 | `overviews` | `terrio_overviews` | raster | input(update), like(read) | write, in-place; idem=T; stream=F | overviews [destr, non-idem] | E1,E2 | in-place |
| 102 | `palette-to-rgb` | `terrio_palette_to_rgb` | raster | input(read), output(create); --overwrite | write, new output; idem=T; stream=F | palette-to-rgb [destr, non-idem] | E1,E2 | create |
| 103 | `pansharpen` | `terrio_pansharpen` | raster | pan(read), spectral(read), output(create) | write, new output; idem=T; stream=F | pansharpen [destr, non-idem] | E1,E2 | create |
| 104 | `parquet-create-metadata` | `terrio_parquet_create_metadata` | manage | inputs(read), output(create); --overwrite | write, new output; idem=T; stream=F | parquet-create-metadata [destr, non-idem] | E1,E2 | create |
| 105 | `partition` | `terrio_partition` | vector | input(read), output(create); --overwrite --append | write, new output; idem=F; stream=T | partition [destr, non-idem] | E1,E2 | create |
| 106 | `pipeline` | `terrio_pipeline_cmd` | manage | load(read), save(create), output(create); --overwrite | write, new output; idem=F; stream=T | pipeline [destr, non-idem] | E1,E2,E3 | conditional |
| 107 | `pixel-info` | `terrio_pixel_info` | raster | input(read), position_dataset(read), output(create) | write, new output; idem=T; stream=F | pixel-info [destr, non-idem] | E1,E2,E3 | conditional |
| 108 | `polygonize` | `terrio_polygonize` | raster | input(read), output(create), mask(read); --append --overwrite | write, new output; idem=F; stream=F | polygonize [destr, non-idem] | E1,E2 | create |
| 109 | `proximity` | `terrio_proximity` | raster | input(read), output(create) | write, new output; idem=T; stream=T | proximity [destr, non-idem] | E1,E2 | create |
| 110 | `raster-index` | `terrio_raster_index` | raster | input(read), output(create), mask(read); --overwrite | write, new output; idem=F; stream=F | raster-index [destr, non-idem] | E1,E2 | create |
| 111 | `rasterize` | `terrio_rasterize` | raster | input(read), output(create), like(read) | write, new output; idem=T; stream=F | rasterize [destr, non-idem] | E1,E2 | create |
| 112 | `reclassify` | `terrio_reclassify` | raster | input(read), output(create) | write, new output; idem=T; stream=T | reclassify [destr, non-idem] | E1,E2 | create |
| 113 | `rename-layer` | `terrio_rename_layer` | vector | input(cond), output(create); --overwrite | write, in-place; idem=F; stream=F; --output=read | rename-layer [destr, non-idem] | E1,E2,E3 | conditional |
| 114 | `retile` | `terrio_retile` | raster | inputs(read), output(create), csv(create), tile_index(create); --resume --dry-run | write, new output; idem=T; stream=F | retile [destr, non-idem] | E1,E2,E3 | conditional |
| 115 | `rgb-to-palette` | `terrio_rgb_to_palette` | raster | input(read), output(create); --overwrite | write, new output; idem=T; stream=F | rgb-to-palette [destr, non-idem] | E1,E2 | create |
| 116 | `rpftoc-create` | `terrio_rpftoc_create` | raster | input(read), output(create); --overwrite | write, new output; idem=T; stream=F | rpftoc-create [destr, non-idem] | E1,E2 | create |
| 117 | `sample` | `terrio_sample` | vector | input(read), output(create), raster(read) | write, new output; idem=F; stream=F | sample [destr, non-idem] | E1,E2 | create |
| 118 | `segmentize` | `terrio_segmentize` | vector | input(read), output(create); --append --overwrite | write, new output; idem=F; stream=T | segmentize [destr, non-idem] | E1,E2 | create |
| 119 | `set-field-type` | `terrio_set_field_type` | vector | input(read), output(create); --append --overwrite | write, new output; idem=F; stream=T | set-field-type [destr, non-idem] | E1,E2 | create |
| 120 | `set-geom-type` | `terrio_set_geom_type` | vector | input(read), output(create); --append --overwrite | write, new output; idem=F; stream=T | set-geom-type [destr, non-idem] | E1,E2 | create |
| 121 | `sieve` | `terrio_sieve` | raster | input(read), output(create), mask(read) | write, new output; idem=T; stream=F | sieve [destr, non-idem] | E1,E2 | create |
| 122 | `simplify` | `terrio_simplify` | vector | input(read), output(create); --append --overwrite | write, new output; idem=F; stream=T | simplify [destr, non-idem] | E1,E2 | create |
| 123 | `simplify-coverage` | `terrio_simplify_coverage` | vector | input(read), output(create); --append --overwrite | write, new output; idem=F; stream=F | simplify-coverage [destr, non-idem] | E1,E2 | create |
| 124 | `singlepart` | `terrio_singlepart` | vector | input(read), output(create); --append --overwrite | write, new output; idem=F; stream=T | singlepart [destr, non-idem] | E1,E2 | create |
| 125 | `sort` | `terrio_sort` | vector | input(read), output(create) | write, new output; idem=F; stream=T | sort [destr, non-idem] | E1,E2 | create |
| 126 | `sql` | `terrio_sql` | vector | input(read), output(create); --append --overwrite | write, new output; idem=F; stream=T | sql [destr, non-idem] | E1,E2 | create |
| 127 | `swap-xy` | `terrio_swap_xy` | vector | input(read), output(create); --append --overwrite | write, new output; idem=F; stream=T | swap-xy [destr, non-idem] | E1,E2 | create |
| 128 | `tile` | `terrio_tile` | raster | input(read), output(create); --resume --dry-run | write, new output; idem=T; stream=F | tile [destr, non-idem] | E1,E2,E3 | conditional |
| 129 | `translate` | `terrio_translate` | raster | input(read), output(create) | write, new output; idem=T; stream=T | translate [destr, non-idem] | E1,E2 | create |
| 130 | `unscale` | `terrio_unscale` | raster | input(read), output(create) | write, new output; idem=T; stream=T | unscale [destr, non-idem] | E1,E2 | create |
| 131 | `update` | `terrio_update` | vector | input(read), output(update) | write, in-place; idem=F; stream=F | update [destr, non-idem] | E1,E2 | in-place |
| 132 | `update-raster` | `terrio_update_raster` | raster | input(read), output(update) | write, in-place; idem=T; stream=F | update-raster [destr, non-idem] | E1,E2 | in-place |
| 133 | `validate-cog` | `terrio_validate_cog` | meta | input(read) | read-only; idem=T; stream=F | validate-cog [read-only] | E1,E2 | aligned-read |
| 134 | `vector-clip` | `terrio_vector_clip` | vector | input(read), output(create), like(read); --append --overwrite | write, new output; idem=F; stream=F | vector-clip [destr, non-idem] | E1,E2 | create |
| 135 | `vector-grid` | `terrio_vector_grid` | raster | input(read), output(create) | write, new output; idem=T; stream=T | vector-grid [destr, non-idem] | E1,E2 | create |
| 136 | `vector-index` | `terrio_vector_index` | vector | input(read), output(create); --overwrite | write, new output; idem=F; stream=F | vector-index [destr, non-idem] | E1,E2 | create |
| 137 | `vertices` | `terrio_vertices` | vector | input(read), output(create); --append --overwrite | write, new output; idem=F; stream=T | vertices [destr, non-idem] | E1,E2 | create |
| 138 | `viewshed` | `terrio_viewshed` | raster | input(read), output(create) | write, new output; idem=T; stream=T | viewshed [destr, non-idem] | E1,E2 | create |
| 139 | `vsi copy` | `terrio_vsi_copy` | vsi | source(read), destination(create) | write, new output; idem=T; stream=F | vsi [destr, non-idem] | E1,E2 | create |
| 140 | `vsi delete` | `terrio_vsi_delete` | vsi | path(destr) | write, in-place; idem=T; stream=F | vsi [destr, non-idem] | E1,E2 | destructive |
| 141 | `vsi list` | `terrio_vsi_list` | vsi | path(read) | read-only; idem=T; stream=F | vsi [destr, non-idem] | E1,E2 | mixed-group-divergence |
| 142 | `vsi move` | `terrio_vsi_move` | vsi | source(destr), destination(create) | write, in-place; idem=F; stream=F | vsi [destr, non-idem] | E1,E2 | destructive |
| 143 | `vsi sozip create` | `terrio_vsi_sozip_create` | vsi | paths(read) | write, new output; idem=F; stream=F | vsi [destr, non-idem] | E1,E2,E3 | aliasing |
| 144 | `vsi sozip list` | `terrio_vsi_sozip_list` | vsi | input(read) | read-only; idem=T; stream=F | vsi [destr, non-idem] | E1,E2 | mixed-group-divergence |
| 145 | `vsi sozip optimize` | `terrio_vsi_sozip_optimize` | vsi | input(read), output(create) | write, new output; idem=T; stream=F | vsi [destr, non-idem] | E1,E2 | create |
| 146 | `vsi sozip validate` | `terrio_vsi_sozip_validate` | vsi | input(read) | read-only; idem=T; stream=F | vsi [destr, non-idem] | E1,E2 | mixed-group-divergence |
| 147 | `vsi sync` | `terrio_vsi_sync` | vsi | source(read), destination(create) | write, new output; idem=T; stream=F | vsi [destr, non-idem] | E1,E2 | create |
| 148 | `warp` | `terrio_warp` | raster | input(read), output(create), cutline(read) | write, new output; idem=T; stream=T | warp [destr, non-idem] | E1,E2 | create |
| 149 | `xyz` | `terrio_xyz` | raster | input(read), output(create) | write, new output; idem=T; stream=F | xyz [destr, non-idem] | E1,E2 | create |
| 150 | `zonal-stats` | `terrio_zonal_stats` | vector | input(read), output(create); --append --overwrite | write, new output; idem=F; stream=T | zonal-stats [destr, non-idem] | E1,E2 | create |

## 5. Conditional and flag-driven cases

"Conditional" here means a *call-level* change of effect class. The 46 `--append`/`--overwrite`
gates are **not** in this section: they decide create-vs-replace inside the same write class (§5.6).

### 5.1 `create_when_arg_present` — write unless an output flag is given (4 leaves)

`clean-collar`, `edit`, `nearblack`, `rename-layer` each declare their dataset input as
`conditional_update` with `create_when_arg_present: "output"`. In terriocli's guardrails
(`R/guardrails.R::.effective_access`) that resolves to `update_in_place` when `output` is absent and
`read_only` when it is present; the output argument is a normal `create_or_overwrite`. Covered by
`tests/testthat/test-guardrails.R:79` ("rename-layer without output is refused, with output passes").

Upstream equivalent is a conditional effect on the command: default `update_in_place`, plus
`{when_flag: "output", effect: create}`. Because an MCP tool call cannot see which flags will be set,
the tool hint must use the unconditional effect (`update_in_place` → destructive), which is what the
proposal says and what terrio's current `READ_ONLY` list already does by omitting these commands.

### 5.2 `pixel-info` — the opposite direction (1 leaf)

`--output` is `Option<String>` (`crates/terrio-cli/src/cmd/pixel_info.rs:59-62`); the format match
writes to the file only when `--output` is given and otherwise to stdout (`:129-175`, stdout at
`:173`). So the effect is **read** by default and
**create** when `--output` is given. terriocli models the output as `create_or_overwrite` and sets
`semantics.read_only: false` with the comment "-o/--output writes points, so this command is not
read_only", i.e. it chooses the conservative maximum. That is safe but means a no-output
`pixel-info` call is treated as a write by both consumers. Closing it needs
`{when_flag: "output", effect: create}` over a `read` default. The upstream proposal names this
exact case. Note the runtime alias guard at `pixel_info.rs:81-82` (output may not equal input or the
position dataset).

### 5.3 `tile` / `retile --dry-run` — read at runtime (2 leaves)

`raster_tile.rs:112-117` and `raster_retile.rs:87-90`: with `--dry-run` the command computes a plan
and prints JSON; `to_directory` (the writer) is in the `else` branch only. Static policy still marks
the output `create_or_overwrite`. Needed: `{when_flag: "dry-run", effect: read}`.

### 5.4 `tile` / `retile --resume` — conditional fill (2 leaves)

Both declare "Output directory must be new unless `--resume`" (`raster_tile.rs:13`,
`raster_retile.rs:9`). With `--resume`, existing tiles are trusted and missing ones are added, so the
call is create-plus-conditional-update, not pure create. Whether existing tiles are ever rewritten
determines whether `resume` is idempotent; that is an assumption today (§11 Q4).

### 5.5 `pipeline --overwrite` without an output — in-place replacement (1 leaf)

`pipeline.rs:41-45`: when neither `--save` nor `--output` is given but `--overwrite` is,
`plan.overwrite_output()` replaces the loaded definition's own output. terriocli's override leaves
`overwrite` at `none` and records no in-place basis, so the guardrails do not see this path. Needed:
`{when_flag: "overwrite", effect: update_in_place}` gated on the absence of `--output`/`--save`, or an
explicit "overwrite only affects the pipeline's own output" contract from upstream.

### 5.6 `--append` / `--overwrite` / `--update` (46 leaves)

These flags turn a fresh create into a replace or in-place update at runtime; terriocli encodes them
as `update_when_arg_present` and, when the target already exists, resolves the mode to
`update_in_place`, which the guardrails then gate on `allow_update`. The effect class stays "write";
what changes is idempotency and whether an existing dataset is destroyed. For a shared model the
useful distinction is `create` vs `update_in_place` **plus** a boolean "replaces existing output",
not a fifth effect.

### 5.7 `vsi sozip` write flags (2 leaves)

`vsi.rs:83`: `--overwrite` means "Replace an existing output (create adds to it otherwise; optimize
refuses it)". So `create` without `--overwrite` appends members to an existing archive (not a
create-only effect, and not idempotent), and `optimize` refuses an existing output unless
`--overwrite` is set. terriocli declares `vsi sozip create` non-idempotent (matches) and
`vsi sozip optimize` idempotent with output `create_or_overwrite` (unverified, §11 Q10).

## 6. Mixed command groups

MCP exposes one tool per top-level command, so every leaf under a group inherits that group's single
hint triple (`mcp.rs:352-375`). Four catalog groups exist — `filter`, `lineref`, `vsi`, and `sozip`
(nested at `vsi sozip`) — but only `lineref` and `vsi` mix read-only and writing leaves:

| MCP tool | Leaves | Read-only leaves | Creating leaves | Destructive leaves | Current hint |
| --- | --- | --- | --- | --- | --- |
| `vsi` | 9 | `vsi list`, `vsi sozip list`, `vsi sozip validate` | `vsi copy`, `vsi sync`, `vsi sozip create`, `vsi sozip optimize` | `vsi delete`, `vsi move` | readOnly 0, destructive 1, idempotent 0 |
| `lineref` | 4 | `lineref get-coord`, `lineref get-pos` | `lineref create`, `lineref get-subline` | — | readOnly 0, destructive 1, idempotent 0 |
| `filter` | 42 | — | 42 | — | readOnly 0, destructive 1, idempotent 0 |

The `vsi` hint is asserted true in `crates/terrio-cli/tests/mcp.rs:500`. terriocli's per-leaf policy
is finer: it marks `vsi list` and the two read-only `sozip` leaves `read_only`, so its own MCP schema
for a per-leaf command (it has no group tools) would say read-only where terrio says destructive.

**Rule for the follow-up.** Hints remain per tool. That means:

- the tool hint must be the *most dangerous* effect among its leaves (today: destructive for `vsi`,
  `lineref`, `filter`), and `docs/mcp.md` must say so;
- per-leaf truth belongs in the effects table/catalog, and a consumer that can address subcommands
  (terriocli, the CLI, a future client) uses that instead;
- splitting `vsi`/`lineref` into per-subcommand tools is a **contract change** and is out of scope
  unless the upstream design explicitly chooses it (terrio's own plan defers it). This report does
  not recommend it now.

A group node itself carries no effect: the catalog's group entries have `arguments: []` and only
`subcommands`, and the effects table should reject/ignore group entries rather than assign them one.

## 7. Output/input aliasing

| Case | Evidence | Current handling | Gap |
| --- | --- | --- | --- |
| `vsi sozip create` | `vsi.rs:181` splits `PATHS` into inputs + last-element output | none: `PATHS` is a single `read_only` variadic | no output policy at all; guardrails cannot refuse replacing an existing archive; `--overwrite` meaning is archive-specific |
| `pixel-info -o` | `pixel_info.rs:81-82` | runtime error when output aliases input or position dataset | good pattern, per-command |
| `convert`, `dataset-copy`, `dataset-rename`, `update-raster`, `tile` | distinct input/output args | existence check only; no path comparison | `convert a.tif a.tif --overwrite` is permitted when overwrite is enabled (assumption; needs a runtime test) |
| `pipeline --overwrite` | `pipeline.rs:44-45` | override records no in-place basis | aliases the definition's own output (§5.5) |

The general rule a shared model needs is "an output path equal to an input path is an in-place
update, not a create" — either declared per command or enforced at runtime. Only `pixel-info`
enforces it today (E3); everything else is assumption (A).

## 8. Idempotency

terriocli declares 105 leaves idempotent and 45 not. For most leaves this is E2 policy, not measured
behavior. Three distinct meanings are conflated and should be separated upstream:

1. **Same-result idempotency** — running twice with the same inputs produces the same bytes
   (`convert`, `warp`, `translate`).
2. **Retry idempotency** — a second identical call succeeds and leaves the same result. A create
   command refused by an overwrite guard is *not* retry-idempotent even if the bytes would match.
3. **No-op idempotency** — the second call recognizes there is nothing to do (`gpkg-repack`,
   `vsi sozip optimize`, `tile --resume`).

Leaves whose declared idempotency is a pure assumption and needs a behavior test:
`dataset-delete` (delete absent), `gpkg-repack`, `vsi sozip optimize`, `tile`/`retile --resume`,
`create --update`, `update-raster`, `overviews`, `edit-raster`.

This is the largest evidence gap in the crosswalk: the status column says what the *policy* is, not
that the policy is right.

## 9. Coverage and runtime safety tests needed

**Upstream (terrio, one effects table).**

1. **Coverage:** walk every leaf from `usage::commands()` and assert an effects entry exists; failure
   names the command path. Group nodes must not require an entry.
2. **Shape:** every entry's effect is in the vocabulary; a conditional entry names a flag that the
   catalog actually exposes for that command (catches stale `when_flag`s).
3. **Conditional behavior, per flag:** `pixel-info` (no `--output` read / `--output` create),
   `nearblack`, `edit`, `clean-collar`, `rename-layer` (with/without output), `tile`/`retile`
   (`--dry-run` read, `--resume` fill), `pipeline --overwrite` without output.
4. **Idempotency behavior:** run each assumption-flagged leaf twice in a temp dir and assert the
   declared outcome (`dataset-delete`, `gpkg-repack`, `vsi sozip optimize`, `tile`/`retile
   --resume`, `create --update`).
5. **Aliasing:** `convert in==out`, `dataset-copy src==dst`, `vsi sozip create` last PATHS element
   equal to an earlier one — assert the documented outcome (refuse or update in place), not silence.
6. **Mixed groups:** for `vsi` and `lineref`, assert each leaf's effect and that the tool-level hint
   equals the documented projection (worst case).
7. **MCP derivation:** replace the `READ_ONLY` assertions (`mcp.rs:457-460`,
   `tests/mcp.rs:500`, `:660`) with table-derived expectations; assert the two documented changes
   (`pixel-info`, `vsi list`) when that lands.
8. **Golden catalog:** any new field bumps `schema_version` and regenerates
   `tests/golden/cli-usage.json` in the same commit (`usage_golden` already enforces this).

**Consumer (terriocli; not this task, listed so the gap is visible).**

9. Every catalog leaf has an override and every override names a real argument — already enforced
   (`.check_override_keys`, `.validate_usage`; 150/150).
10. Guardrail behavior for the eight conditional leaves and for `vsi sozip create` (which has no
    output argument, so guardrails do nothing today).
11. A drift test pinning this crosswalk's counts would be false precision; if a test is wanted, pin
    "every leaf maps to one status" in the generator, not the prose.

## 10. Bounded follow-up model (upstream only)

One table, three catalog fields, one derivation, one coverage test — matching terrio's own proposal
`planning/EXECUTION_PLAN_3.md` tasks 3.1-3.3 (`planning/GOALS.md` G-effects, G-mcp-hints,
`ROADMAP.md:25-30`):

- **Vocabulary:** `effect: read | create | update_in_place | delete`; `idempotent: bool`;
  `conditional_effects: [{when_flag, effect}]`.
- **Placement:** a single `effects.rs` table keyed by command path, with a coverage test; the
  catalog publishes the three fields for leaf commands only (groups carry none).
- **Version:** the next catalog schema version after the current `0.1.1`. The exact number belongs to
  the terrio plan/agent; the proposal's `0.1.4` was written before `0.1.1` shipped.
- **MCP hints:** derive `readOnlyHint`/`destructiveHint`/`idempotentHint` from the table, using the
  unconditional effect for conditional commands; keep one hint set per tool, including mixed groups;
  document that in `docs/mcp.md`.
- **Explicitly out of scope (keeps it bounded):** per-argument JSON Schema (`inputSchema`),
  splitting `vsi`/`lineref`/`filter` tools, pipeline step-level effects/schema, argument roles
  beyond what effects need, a `pipeline_streamable` field (terriocli-only today), and any change to
  tool names/descriptions.
- **Consumer consequence (separate work):** with the catalog carrying effects, terriocli could
  reduce its duplicate `semantics` block — but that is a future terriocli plan, not authorized here.

## 11. Open questions

1. Will upstream adopt the effects vocabulary at all, and publish it only on leaf commands in a
   `0.1.x` patch?
2. What does `idempotent` mean for create commands whose second run is *refused* by an overwrite
   guard — same bytes, or successful retry?
3. `vsi sozip create`: should the last `PATHS` element be modeled as an output (argument role), and is
   that arity/role change acceptable?
4. `tile`/`retile --resume`: are existing tiles rewritten or trusted? Decides idempotency and
   whether resume is a conditional update.
5. `dataset-delete` on an absent dataset: error or success?
6. `gpkg-repack` on an already compact file: byte-identical no-op?
7. `pipeline --overwrite` with no output: is replacing the definition's own output in place the
   intended contract, and is it a conditional effect?
8. Mixed groups: tool-level worst-case hints permanently, or a future split (contract change)?
9. `as-features input`: terrio reads a raster (description: "The input raster") but the override says
   `vector_dataset`. Intentional or a bug? (Reported, not reclassified here.)
10. Does `vsi sozip optimize` succeed or refuse on a second run with `--overwrite`?

## 12. Evidence index

terriocli (`/home/andrew/AI/terriocli`):

| Path | What it establishes |
| --- | --- |
| `inst/specs/terrio_usage.json` | dogfooded catalog: 154 entries, 150 leaves, 4 groups; source `json-usage`; terrio 0.6.0 @ `48efb49` |
| `build/access_overrides.json` | 150 leaf policies: `family`, `semantics`, per-argument `access_mode`/`geo_type`, `create_when_arg_present`, `update_when_arg_present` |
| `docs/spec-format.md` | override vocabulary, bucket rules, "overrides are the policy authority" |
| `R/spec_overrides.R` | enums, defaults (unlisted positional ⇒ `read_only`), validation |
| `R/guardrails.R` | runtime resolution of `conditional_update` and `update_when_arg_present`; overwrite/in-place refusal; backup behavior |
| `R/mcp_schema.R:113-115` | terriocli MCP hints from `semantics` (`destructiveHint = mutates_in_place`) |
| `tests/testthat/test-guardrails.R` | conditional and append/overwrite behavior tests (lines 79, 91, 107, 115) |
| `tests/testthat/test-mcp_schema.R:10-25` | terriocli annotation expectations |

terrio (`/home/andrew/AI/terrio`, observed at `93d8917`; dogfood snapshot `48efb49`):

| Path | What it establishes |
| --- | --- |
| `crates/terrio-cli/src/usage.rs:68-88` | catalog fields emitted per command (no effects) |
| `schemas/cli-usage-v0.1.schema.json` | `schema_version` const `0.1.1`, full field list, `additionalProperties: false` |
| `docs/cli.md:3500-3520` | "mutation/idempotency rules and pipeline-step semantics are outside this version" |
| `crates/terrio-cli/src/mcp.rs:40` | `READ_ONLY` (11 names) |
| `crates/terrio-cli/src/mcp.rs:352-375` | per-tool hints `ro / !ro / ro`, one tool per top-level command |
| `crates/terrio-cli/src/mcp.rs:441-460` | annotation test for `info` (read-only) and `convert` (not read-only, not idempotent) |
| `crates/terrio-cli/tests/mcp.rs:500` | `vsi` tool destructive hint (mixed group) |
| `crates/terrio-cli/tests/mcp.rs:660` | `gpkg-repack` not read-only |
| `ROADMAP.md:25-30` | effects item still unchecked |
| `planning/GOALS.md` G-effects / G-mcp-hints | the proposal's scope and sequencing |
| `planning/EXECUTION_PLAN_3.md:166-215` | tasks 3.1-3.3: table, catalog fields, hint derivation |
| `crates/terrio-cli/src/cmd/raster_tile.rs:13,112-117` | `--resume` precondition, `--dry-run` plan-only |
| `crates/terrio-cli/src/cmd/raster_retile.rs:9,87-90` | same for retile |
| `crates/terrio-cli/src/cmd/pipeline.rs:41-45` | `--overwrite` without output replaces the plan's output |
| `crates/terrio-cli/src/cmd/pixel_info.rs:59-62,81-82,129-175` | optional `--output`, alias guard, stdout path |
| `crates/terrio-cli/src/cmd/vsi.rs:83,178-190` | sozip `--overwrite` semantics; `PATHS` split into inputs + output |

## Provenance and limits

The leaf table and the counts in §3 were derived mechanically from the two tracked JSON files above
(all leaves = keys of `build/access_overrides.json`; catalog surface and flag names from
`inst/specs/terrio_usage.json`; MCP hint from the `READ_ONLY` list read at `mcp.rs:40`), with the
status rubric of §3 applied in the stated precedence order. Nothing in this report was produced by
running terrio: no terrio command was executed, no output file was created, and no network request
was made. The two tracked JSON artifacts are the only reproduction inputs a reader needs.

Limits: statuses are policy mappings, not measurements. Where a statement depends on runtime
behavior beyond the cited source line (idempotency, resume rewrite, delete-absent), it is marked as
an assumption and carried into §11. The catalog snapshot is `48efb49`; terrio `93d8917` changes only
the catalog version/golden test relative to it, so no effect conclusion changes, but a future
catalog that adds effects would invalidate §1 and §3.
