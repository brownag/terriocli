# Regenerate the terrio wrappers in R/ from the usage spec.
# Run from the package root: Rscript build/generate_wrappers.R
devtools::load_all(quiet = TRUE)
.generate_wrappers("inst/specs/terrio_usage.json", "R")
