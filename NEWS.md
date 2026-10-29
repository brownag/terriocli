# terriocli 0.0.0.9000

* One lazy R wrapper per terrio command (125), generated from the pinned usage spec
  (terrio 0.5.0 @ 48844b1). Calls build a `terrio_job`; nothing runs until `terrio_run()`.
* Pipelines through the native `|>` pipe, with `terrio_pipeline()` for explicit chains.
* `terrio_run()` with `dry_run = TRUE` to inspect the exact command line, and structured
  results for JSON output.
* Guardrails for mutation safety: access modes per argument, `.allow_update`,
  `.overwrite` and `.backup`, with session defaults from `terriocli.*` options.
* `terrio_install()` from a checksummed GitHub release, `cargo`, or pip.
* Agent tool schemas for MCP and OpenAI function calling (`terrio_tool_schema()`,
  `terrio_tool_schemas()`, `write_tool_schemas()`).
* `as_gdalg_json()` exports a pipeline as a streamed GDAL 3.11 `.gdalg.json`.
* `as_terra()` and `as_sf()` read terrio outputs into terra and sf objects.
