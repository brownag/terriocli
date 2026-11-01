# Drift: planning/ref2/help-48844b1 -> .development/help-704f4d6

| Class | Count |
| --- | --- |
| Commands added | 25 |
| Commands removed | 0 |
| Options added | 4 |
| Options removed | 0 |
| Changed | 2 |
| Parse failures | 0 |
| Root changed | yes |
| MCP changed | no |

## Commands added
- attach-palette
- check
- check-coverage
- clean-coverage
- dataset-copy
- dataset-delete
- dataset-files
- dataset-rename
- gpkg-repack
- gpkg-validate
- layer-algebra
- mdmosaic
- palette-to-rgb
- parquet-create-metadata
- pipeline
- retile
- rgb-to-palette
- simplify-coverage
- tile
- vector-clip
- vsi sozip
- vsi sozip create
- vsi sozip list
- vsi sozip optimize
- vsi sozip validate

## Options added
- convert --kmz-resource
- info --oo
- validate-cog --full-check
- validate-cog --profile

## Changed
- `convert` `--oo.description`: `An open option, as GDAL names it: `KEY=VALUE` (CSV: X_POSSIBLE_NAMES, Y_POSSIBLE_NAMES, GEOM_POSSIBLE_NAMES, AUTODETECT_TYPE, KEEP_GEOM_COLUMNS, SEPARATOR; PMTiles, MBTiles and MVT: ZOOM_LEVEL, CLIP)` -> `An open option, as GDAL names it: `KEY=VALUE` (CSV: X_POSSIBLE_NAMES, Y_POSSIBLE_NAMES, GEOM_POSSIBLE_NAMES, AUTODETECT_TYPE, KEEP_GEOM_COLUMNS, SEPARATOR; Shapefile: ORGANIZE_POLYGONS, the methods of GDAL's OGR_ORGANIZE_POLYGONS; PMTiles, MBTiles and MVT: ZOOM_LEVEL, CLIP; HECRAS: MESHES, GEOMETRY_POLICY, CELL_SUMMARIES, FACE_SUMMARIES, CELL_ATTRIBUTES, FACE_ATTRIBUTES, CELL_SERIES, FACE_SERIES, CELL_MAXIMUM, CELL_MINIMUM, FACE_MAXIMUM, FACE_MINIMUM, TIME_STEP, XS_SUMMARIES, XS_RESULTS, XS_PROFILE, XS_GEOMETRY, STRUCTURE_SERIES, BC_SERIES, REFERENCE_LINE_SERIES, REFERENCE_POINT_SERIES, METADATA_MAX_BYTES, MAX_BYTES)`
- `convert` `--lco.description`: `A vector layer creation option, as GDAL names it: `KEY=VALUE` (CSV: GEOMETRY=AS_WKT|AS_XY; GeoJSON: RFC7946=YES; vector tiles: MINZOOM, MAXZOOM, EXTENT, BUFFER, SIMPLIFICATION, SIMPLIFICATION_MAX_ZOOM, NAME, DESCRIPTION, TYPE)` -> `A vector layer creation option, as GDAL names it: `KEY=VALUE` (CSV: GEOMETRY=AS_WKT|AS_XY; GeoJSON: RFC7946=YES, ID_FIELD, ID_TYPE; GeoJSONSeq: ID_FIELD, ID_TYPE; vector tiles: MINZOOM, MAXZOOM, EXTENT, BUFFER, SIMPLIFICATION, SIMPLIFICATION_MAX_ZOOM, NAME, DESCRIPTION, TYPE)`

## Classification needed

Added commands missing from `build/access_overrides.json`: 25 of 25 added; none of the added commands are already present.

`vsi sozip` is a command group, and groups carry no override today (`.apply_overrides(u, NULL)` in
`build/build_specs.R`; only leaf commands are checked against the overrides). It is listed for
completeness, so **24 leaf commands** need classification in G2, not 25.

| key | description | in overrides? |
| --- | --- | --- |
| `attach-palette` | Attach a palette without changing index values | no |
| `check` | Read all exposed dataset content to detect decoding failures | no |
| `check-coverage` | Find overlapping interiors, unmatched shared nodes and narrow gaps in polygon coverages | no |
| `clean-coverage` | Snap shared boundaries and remove overlaps and enclosed narrow gaps from polygon coverages | no |
| `dataset-copy` | Copy a dataset and every associated file, preserving encoded data | no |
| `dataset-delete` | Delete owned dataset files, preserving referenced VRT assets. Directory datasets include the complete subtree, including extra files | no |
| `dataset-files` | List the owned files of a dataset | no |
| `dataset-rename` | Rename a dataset and its associated files; directory datasets include the complete subtree | no |
| `gpkg-repack` | Repack a GeoPackage in place, preserving all encoded records and schema objects | no |
| `gpkg-validate` | Validate a self-contained GeoPackage against core and extension requirements | no |
| `layer-algebra` | Polygon, line and point layer algebra (seven operations) | no |
| `mdmosaic` | Mosaic multidimensional arrays by their dimension coordinates | no |
| `palette-to-rgb` | Expand a palette-index image to RGB or RGBA | no |
| `parquet-create-metadata` | Create a Parquet metadata-only file from explicit partitions | no |
| `pipeline` | Chain raster/vector operations without serialized intermediate files; load/save GDALG | no |
| `retile` | Retile mosaics into overlapping files and recursive pyramid levels | no |
| `rgb-to-palette` | Convert RGB Byte images to indexed color | no |
| `simplify-coverage` | Simplify shared polygon coverage boundaries while preserving topology | no |
| `tile` | Generate separate XYZ/TMS raster tiles in a directory | no |
| `vector-clip` | Clip points, lines and polygons to a bbox, geometry or polygon/raster template | no |
| `vsi sozip` | Seek-optimized ZIP (SOZip 1.0): create, list, optimize, validate (like `gdal vsi sozip`) | no |
| `vsi sozip create` | Create a SOZip archive from files, or add them to an existing archive (like `gdal vsi sozip create`) | no |
| `vsi sozip list` | List an archive's members with their SOZip status (like `gdal vsi sozip list`) | no |
| `vsi sozip optimize` | Rewrite a zip archive as a SOZip archive (like `gdal vsi sozip optimize`) | no |
| `vsi sozip validate` | Check an archive and its SOZip indexes; exits with status 1 when invalid (like `gdal vsi sozip validate`) | no |
