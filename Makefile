.PHONY: help spec spec-native regen capture drift docs test check clean

# Variables
R := Rscript

# Default target
help:
	@echo "terriocli Development Makefile"
	@echo "=============================="
	@echo ""
	@echo "Usage: make [target]"
	@echo ""
	@echo "  spec               Build inst/specs/terrio_usage.json from --json-usage"
	@echo "  spec-native        Alias of spec (native --json-usage is the default)"
	@echo "  regen              Regenerate R/terrio_*.R wrappers from the spec"
	@echo "  capture            Capture a terrio help tree (needs TERRIO_BIN; REF=/OUT=)"
	@echo "  drift              Diff two help trees (REF=/NEW=/OLD=; fails on drift)"
	@echo "  docs               Build roxygen2 documentation (NAMESPACE, man/)"
	@echo "  test               Run unit tests via testthat"
	@echo "  check              Build tarball and run R CMD check"
	@echo "  clean              Remove build artifacts"
	@echo ""

# Native --json-usage is the default source. There is no automatic fallback:
# an unsupported binary fails; use TERRIO_USAGE_SOURCE=help to parse --help.
spec:
	@echo "Building terrio usage spec from --json-usage..."
	@$(R) build/build_specs.R
	@echo "[OK] Spec built"

# Compatibility alias; native is already the default.
spec-native:
	@echo "Building terrio usage spec from --json-usage..."
	@TERRIO_USAGE_SOURCE=native $(R) build/build_specs.R
	@echo "[OK] Spec built"

regen:
	@echo "Regenerating terrio wrappers..."
	@$(R) build/generate_wrappers.R
	@echo "[OK] Regeneration complete"

# GNU make places command-line variables (e.g. REF=, OUT=, OLD=, NEW=) in the
# recipe environment, so the scripts read them with Sys.getenv(). No `export`
# plumbing is needed here.
capture:
	@echo "Capturing terrio help tree..."
	@$(R) build/capture_help.R
	@echo "[OK] Help tree captured"

drift:
	@echo "Checking terrio help drift..."
	@$(R) build/drift.R
	@echo "[OK] Drift check complete"

docs:
	@echo "Building roxygen2 documentation..."
	@$(R) --quiet --slave -e "devtools::document()"
	@echo "[OK] Documentation built"

test:
	@echo "Running unit tests..."
	@$(R) --quiet --slave -e "devtools::test()"
	@echo "[OK] Tests complete"

check:
	@echo "Running R CMD check..."
	@R CMD build . && R CMD check --no-manual terriocli_*.tar.gz
	@echo "[OK] Check complete"

clean:
	@echo "Cleaning build artifacts..."
	@rm -rf terriocli.Rcheck terriocli_*.tar.gz .Rhistory .Rdata
	@echo "[OK] Cleaned"
