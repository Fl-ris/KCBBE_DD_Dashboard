#!/usr/bin/env python3
"""Generate source snapshots used by Sphinx literalinclude directives.

The pipeline checkout may be private and is not available in dashboard CI. Copy its
config and schema when present; otherwise write commented placeholders so strict builds
remain self-contained. No pipeline source is duplicated in the dashboard repository.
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
            f"{comment} Set KCBBE_PIPELINE or build beside KCBBE_Datadashboard "
            "for the full source snapshot.\n",
            encoding="utf-8",
        )
        print(f"gen_sources: {source} missing - placeholder written")


if __name__ == "__main__":
    main()
