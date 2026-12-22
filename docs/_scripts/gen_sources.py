#!/usr/bin/env python3
"""Generate source snapshots used by Sphinx literalinclude directives.

The committed `docs-input/` snapshot supplies config and schema to dashboard CI. Copy them
from a pipeline-layout directory when present; otherwise write commented placeholders so
strict builds remain self-contained.
"""

import mdgen_common as mg

SOURCES = [
    ("pipeline_config.yaml", mg.PIPELINE_REPO / "pipeline" / "config.yaml", "#"),
    ("database_schema.sql", mg.PIPELINE_REPO / "DB" / "database.sql", "--"),
]


def main() -> None:
    for name, source, comment in SOURCES:
        target = mg.GEN / "source" / name
        target.parent.mkdir(parents=True, exist_ok=True)
        if source.exists():
            target.write_text(source.read_text(encoding="utf-8"), encoding="utf-8")
            print(f"gen_sources: {source} -> {target.relative_to(mg.REPO)}")
            continue
        target.write_text(
            f"{comment} Generated placeholder: {source} is not available.\n"
            f"{comment} Refresh docs-input or set KCBBE_PIPELINE to a pipeline-layout "
            "directory for the full source snapshot.\n",
            encoding="utf-8",
        )
        print(f"gen_sources: {source} missing - placeholder written")


if __name__ == "__main__":
    main()
