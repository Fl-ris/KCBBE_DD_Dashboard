#!/usr/bin/env python3
"""gen_dictionary.py - the data dictionary page, from out/data_dictionary.csv.

One page, every table, every column: the pipeline builds the dictionary from the written
tables (70_dictionary.R), so this page cannot drift from the data.
"""

from collections import OrderedDict

import mdgen_common as mg

SCRIPT = "gen_dictionary.py"
CSV = "data_dictionary.csv"
PAGE = "data_dictionary.md"


def main() -> None:
    src = mg.out_dir() / CSV
    rows = mg.read_csv(src)
    if rows is None:
        mg.write_page(PAGE, mg.placeholder_body("Data dictionary", src, SCRIPT))
        print(f"gen_dictionary: {src} missing - placeholder page written")
        return

    # Group the rows by table, keeping the CSV's order.
    tables = OrderedDict()
    for r in rows:
        t = tables.setdefault(r["table"], {"description": r["table_description"], "columns": []})
        t["columns"].append(r)

    n_cols = sum(len(t["columns"]) for t in tables.values())
    parts = [
        "# Data dictionary",
        "",
        mg.do_not_edit(SCRIPT, src),
        "",
        f"Every table and every column of the published database - {len(tables)} tables, "
        f"{n_cols} columns - as the pipeline itself describes them. The dictionary is built "
        f"from the written tables by `70_dictionary.R`, so it cannot drift from the data; "
        f"the conventions that are easy to get wrong from a database alone (empty string "
        f"vs NA, which fold change is the headline, which unit a p-value belongs to) are "
        f"in the descriptions. The table catalog in prose is in "
        f"[published outputs](../pipeline/outputs.md).",
        "",
        "| table | columns | what it is |",
        "| --- | --- | --- |",
    ]
    for name, t in tables.items():
        parts.append(f"| [`{name}`](#{name.lower()}) | {len(t['columns'])} "
                     f"| {mg.md_cell(t['description'])} |")

    for name, t in tables.items():
        parts += [
            "",
            f"## `{name}`",
            "",
            mg.md_prose(t["description"]),
            "",
            "| column | dtype | description |",
            "| --- | --- | --- |",
        ]
        for c in t["columns"]:
            parts.append(f"| `{mg.md_cell(c['column'])}` | {mg.md_cell(c['dtype'])} "
                         f"| {mg.md_cell(c['description'])} |")

    path = mg.write_page(PAGE, "\n".join(parts) + "\n")
    print(f"gen_dictionary: {len(tables)} tables, {n_cols} columns -> {path.relative_to(mg.REPO)}")


if __name__ == "__main__":
    main()
