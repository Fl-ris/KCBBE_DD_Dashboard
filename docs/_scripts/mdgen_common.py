"""Shared helpers for the docs generators (docs/_scripts/gen_*.py).

The generators read the pipeline's published metadata (pipeline/out/*.csv) and the
committed figure set (pipeline/plots/) and write MyST pages into docs/_gen/. They are
run by `make gen` before `make html`; every page they own is regenerated on every run,
so a missing input yields a placeholder page rather than a broken build.

Environment overrides (useful for testing, or for building against another checkout):

  KCBBE_PIPELINE the pipeline checkout         (default: sibling KCBBE_Datadashboard)
  KCBBE_OUT    the pipeline output directory   (default: <pipeline>/pipeline/out)
  KCBBE_PLOTS  the figure directory            (default: <pipeline>/pipeline/plots)

Standard library only: the docs environment stays slim.
"""

import csv
import os
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
GEN = REPO / "docs" / "_gen"
PIPELINE_REPO = Path(os.environ.get("KCBBE_PIPELINE", REPO.parent / "KCBBE_Datadashboard"))


def out_dir() -> Path:
    return Path(os.environ.get("KCBBE_OUT", PIPELINE_REPO / "pipeline" / "out"))


def plots_dir() -> Path:
    return Path(os.environ.get("KCBBE_PLOTS", PIPELINE_REPO / "pipeline" / "plots"))


def read_csv(path: Path):
    """The rows of a CSV as dicts, or None when the file is missing or empty."""
    if not path.exists():
        return None
    with open(path, newline="", encoding="utf-8") as fh:
        rows = [row for row in csv.DictReader(fh)]
    return rows or None


def md_cell(text) -> str:
    """Text safe for a markdown table cell: one line, pipes escaped."""
    flat = " ".join(str(text if text is not None else "").split())
    return flat.replace("|", "\\|")


def md_prose(text) -> str:
    """Prose for a page body: newlines collapsed, everything else kept (markdown allowed)."""
    return " ".join(str(text if text is not None else "").split())


def write_page(name: str, body: str) -> Path:
    path = GEN / name
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(body, encoding="utf-8")
    return path


def do_not_edit(script: str, source: Path) -> str:
    """The italic note every generated page carries under its title."""
    return (f"*Generated page - do not edit. Produced by `docs/_scripts/{script}` from "
            f"`{source.relative_to(REPO) if source.is_relative_to(REPO) else source}`; "
            f"edit the generator or the pipeline and run `make gen`.*")


def placeholder_body(title: str, missing: Path, script: str) -> str:
    """A page that builds cleanly when the pipeline has not been run."""
    return f"""# {title}

{do_not_edit(script, missing)}

```{{warning}}
**Generated page - no data yet.** `{missing}` does not exist, so this page has nothing
to show.

Run the pipeline in a KCBBE_Datadashboard checkout (`snakemake -s pipeline/Snakefile`),
then rebuild the docs (`cd docs && make gen && make html`).
```
"""
