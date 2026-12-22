#!/usr/bin/env python3
"""gen_runinfo.py - the provenance page, from out/run_info.csv.

The run record of the published database: the settings, versions and counts behind every
published table, and the caveats a viewer has to respect. The hand-written caveats that
need more context are in docs/pipeline/caveats.md.
"""

import mdgen_common as mg

SCRIPT = "gen_runinfo.py"
CSV = "run_info.csv"
PAGE = "provenance.md"


def setting_block(parts, row) -> None:
    name = row["setting"]
    parts += [
        f"{{#prov-{name}}}",
        f"**`{name}`**",
        "",
        mg.md_prose(row["value"]),
        "",
    ]


def main() -> None:
    src = mg.out_dir() / CSV
    rows = mg.read_csv(src)
    if rows is None:
        mg.write_page(PAGE, mg.placeholder_body("Provenance", src, SCRIPT))
        print(f"gen_runinfo: {src} missing - placeholder page written")
        return

    cautions = [r for r in rows if r["setting"].startswith("caution_")]
    rest = [r for r in rows if not r["setting"].startswith("caution_")]

    parts = [
        "# Provenance",
        "",
        mg.do_not_edit(SCRIPT, src),
        "",
        f"The run record of the published database - {len(rows)} settings - as the pipeline "
        f"writes it: the versions, paths and counts behind every published table, including "
        f"how many permutations and simulated draws each p-value rests on. The caveats a "
        f"viewer has to respect come first; the hand-written versions that need more "
        f"context are in [known caveats](../pipeline/caveats.md).",
        "",
        "## Caveats to respect",
        "",
    ]
    if cautions:
        for r in cautions:
            setting_block(parts, r)
    else:
        parts += ["*No `caution_*` settings in this run record.*", ""]

    parts += ["## Run record", ""]
    for r in rest:
        setting_block(parts, r)

    path = mg.write_page(PAGE, "\n".join(parts) + "\n")
    print(f"gen_runinfo: {len(rows)} settings ({len(cautions)} cautions) -> {path.relative_to(mg.REPO)}")


if __name__ == "__main__":
    main()
