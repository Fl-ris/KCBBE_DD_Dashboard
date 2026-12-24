# Public documentation input snapshot

This directory mirrors the pipeline layout expected by `docs/_scripts/`. It was generated
from the validated ANCOM-BC2 run of 2026-12-24: 33 normalized base tables, 45 compatibility
views, and 138 referenced figures. It contains only the inputs needed to build the documentation:

- `pipeline/out/data_dictionary.csv`
- `pipeline/out/plot_manifest.csv`
- `pipeline/out/run_info.csv`
- the PNGs referenced by `plot_manifest.csv`
- `pipeline/config.yaml`
- `DB/database.sql`

`pipeline/out/database.db`, other output tables, raw QIIME2 artifacts, and metadata
workbooks are deliberately excluded. Local home-directory prefixes in `run_info.csv`
are normalized to `~/` for publication.

To refresh the snapshot, copy the current outputs and referenced figures into this same
layout, then run `make -C docs clean check audit`. Set `KCBBE_PIPELINE` to another
pipeline-layout directory when testing a fresh run without replacing the snapshot.
