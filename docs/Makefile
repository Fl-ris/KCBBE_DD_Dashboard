# Makefile for the KCBBE Dubbele Dijken docs.
#
#   make help   show available targets
#   make html   build the site into _build/html
#   make live   serve it with auto-reload on http://127.0.0.1:8000
#   make gen    regenerate the generated pages into _gen/
#   make clean  remove build output
#
# The venv lives at the repo root (.venv-docs); override with:
#   make PY=/path/to/python html

PY        ?= ../.venv-docs/bin/python
AUTOBUILD ?= ../.venv-docs/bin/sphinx-autobuild
BUILDDIR  := _build

.PHONY: help html gen live clean

help: ## show available targets
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-8s\033[0m %s\n", $$1, $$2}'

html: gen ## build the HTML site into _build/html
	$(PY) -m sphinx -b html -d $(BUILDDIR)/doctrees . $(BUILDDIR)/html
	@echo
	@echo "built: $(BUILDDIR)/html/index.html"

check: gen ## strict build: warnings are errors (what CI runs)
	$(PY) -m sphinx -b html -W -d $(BUILDDIR)/doctrees . $(BUILDDIR)/html
	@echo
	@echo "strict build passed: $(BUILDDIR)/html/index.html"

audit: ## check internal links and fragments in the built site (after html)
	$(PY) _scripts/audit_links.py

gen: ## regenerate generated pages into _gen/ (no-op until _scripts/gen_*.py exist)
	@mkdir -p _gen
	@found=0; for f in _scripts/gen_*.py; do \
		[ -f "$$f" ] || continue; \
		found=1; \
		echo "gen: $$f"; \
		$(PY) "$$f" || exit 1; \
	done; \
	if [ $$found -eq 0 ]; then echo "gen: no _scripts/gen_*.py yet (phase 3) - _gen/ is empty"; fi

live: gen ## serve the site with auto-reload on http://127.0.0.1:8000
	$(AUTOBUILD) . $(BUILDDIR)/html --port 8000

clean: ## remove build output
	rm -rf $(BUILDDIR) _gen
	find . -name '__pycache__' -type d -exec rm -rf {} + 2>/dev/null || true
