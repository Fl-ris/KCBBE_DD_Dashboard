# Contributing to these docs

How the site is put together, and how to change it.

## The environment

The docs environment is a uv venv at the repo root (`.venv-docs`, Python pinned in
`docs/requirements.txt`):

```console
cd KCBBE_DD_Dashboard
uv venv .venv-docs --python 3.12
uv pip install --python .venv-docs -r docs/requirements.txt
cd docs
```

## Make targets

| target | what it does |
| --- | --- |
| `make html` | build the site into `_build/html` |
| `make check` | strict build — warnings are errors (what CI runs) |
| `make audit` | check the built site's internal links and fragments (after `make html`) |
| `make gen` | regenerate the generated pages into `_gen/` |
| `make live` | serve with auto-reload on <http://127.0.0.1:8000> |
| `make clean` | remove `_build/` and `_gen/` |

## Where content lives

- **Hand-written pages**: `index.md`, `pipeline/`, `database/`, `dashboard/`, `appendix/`.
- **Generated pages**: `_gen/` — gitignored, written by `_scripts/gen_*.py` on every
  `make gen`. Edit the generator or the pipeline, never the page: the data dictionary and
  the provenance record come from the pipeline's own metadata, the figure gallery from
  `plot_manifest.csv`, the function reference from the roxygen blocks of the
  this dashboard checkout (`KCBBE_DD`, default: the current repository).
- **Single source of truth**: the long-form pipeline documentation lives in `pipeline/`
  pages under this directory. The dashboard README is a quick-start plus a pointer.

## Rules

- **Warnings are errors in CI.** Run `make check` (and `make audit`) before pushing.
- **Every page must be in a toctree** — `index.md` or a section page — or the strict build
  fails with "document isn't included in any toctree".
- **Generated pages keep their placeholder mode.** A fresh clone without a sibling
  `KCBBE_Datadashboard` checkout (the pipeline outputs need the QIIME2 dataset) must still
  build; pipeline-backed pages and source snapshots use placeholders. The function reference
  is generated from this dashboard checkout.
- **Cross-links are {doc} roles or relative markdown links**, so they resolve in the build
  and survive renaming; `make audit` checks the result.

## CI

`.github/workflows/docs.yml` builds the site on every push to `main` and every pull
request: `make check` (strict) and `make audit`. On `main` pushes it also uploads
`docs/_build/html` and deploys it to GitHub Pages. CI has no private pipeline checkout, so
pipeline-backed generated pages and source snapshots use placeholders; the function
reference is built from this repository. For a full local build, place the pipeline checkout
next to this repository or set `KCBBE_PIPELINE`.
