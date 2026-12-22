# KCBBE Dubbele Dijken

Documentation for the soil-data system behind the KCBBE dashboard: the data-preparation
pipeline that publishes the tables, the SQLite database they form, and the Shiny dashboard
that reads them.

| repo | what it is |
| --- | --- |
| [KCBBE_Datadashboard](https://github.com/Fl-ris/KCBBE_Datadashboard) | Snakemake + R pipeline: reads the QIIME2 outputs and the field sheets, writes the dashboard-ready tables, the SQLite database (`pipeline/out/database.db`) and the figure set |
| [KCBBE_DD_Dashboard](https://github.com/Fl-ris/KCBBE_DD_Dashboard) | the R package `kcbbedashboard`: the Shiny app that reads the published tables and never recomputes a model, plus these Sphinx docs |

## Quickstart

Pipeline, from a `KCBBE_Datadashboard` checkout:

```console
snakemake -s pipeline/Snakefile --cores all
```

Dashboard:

```console
Rscript -e 'remotes::install_github("Fl-ris/KCBBE_DD_Dashboard")'
Rscript -e 'kcbbedashboard::run_dashboard()'
```

The dashboard reads `pipeline/out/database.db` from a pipeline checkout: it is found by name
next to the dashboard checkout, or point `KCBBE_DIR` at the pipeline root.

## Building these docs

```console
cd KCBBE_DD_Dashboard
uv venv .venv-docs --python 3.12
uv pip install --python .venv-docs -r docs/requirements.txt
cd docs
make live        # or: make html
```

The generated pages — the data dictionary, the figure gallery and the provenance record —
are built from the pipeline's own metadata (`pipeline/out/data_dictionary.csv`,
`pipeline/out/plot_manifest.csv`, `pipeline/out/run_info.csv`) by `docs/_scripts/gen_*.py`
(`make gen`). They use the sibling `KCBBE_Datadashboard` checkout by default; set
`KCBBE_PIPELINE` to override it. They rebuild on every run and use placeholders when the
pipeline metadata is unavailable. The function reference is generated from this dashboard
checkout.

```{toctree}
---
caption: Pipeline
maxdepth: 2
---

pipeline/running
pipeline/stages
pipeline/scripts
pipeline/outputs
pipeline/figures
pipeline/analysis
pipeline/caveats
pipeline/dev
```

```{toctree}
---
caption: Database
maxdepth: 2
---

database/schema
database/contract
```

```{toctree}
---
caption: Dashboard
maxdepth: 2
---

dashboard/running
dashboard/architecture
dashboard/tabs
dashboard/reference
```

```{toctree}
---
caption: Appendix
maxdepth: 2
---

appendix/logbook
appendix/contributing
```

```{toctree}
---
caption: Generated pages
maxdepth: 1
---

_gen/data_dictionary
_gen/figure_gallery
_gen/provenance
```
