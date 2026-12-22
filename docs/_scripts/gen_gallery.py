#!/usr/bin/env python3
"""gen_gallery.py - the figure gallery, from out/plot_manifest.csv and pipeline/plots/.

Every figure the pipeline publishes, with the caption from the manifest beside it. The
PNGs are committed, so the gallery copies the ones the manifest names into _gen/images/
(the build directory is self-contained; `make clean` removes them again).
"""

import shutil
from collections import Counter, OrderedDict

import mdgen_common as mg

SCRIPT = "gen_gallery.py"
CSV = "plot_manifest.csv"
PAGE = "figure_gallery.md"


def copy_figure(src_rel: str, dst_rel: str) -> bool:
    """Copy one figure from the committed plots/ tree; True when the file is there."""
    src = mg.plots_dir() / src_rel
    if not src.exists():
        return False
    dst = mg.GEN / dst_rel
    if not dst.exists() or dst.stat().st_size != src.stat().st_size:
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(src, dst)
    return True


def main() -> None:
    src = mg.out_dir() / CSV
    rows = mg.read_csv(src)
    if rows is None:
        mg.write_page(PAGE, mg.placeholder_body("Figure gallery", src, SCRIPT))
        print(f"gen_gallery: {src} missing - placeholder page written")
        return

    # Sphinx copies every referenced image into _build/html/_images/ by basename, so two
    # figures sharing a basename would overwrite each other there. The current set has no
    # duplicates; if one ever appears, the colliding figures get a section-prefixed name.
    bases = Counter(r["file"].split("/")[-1] for r in rows if r["file"].endswith(".png"))

    def image_ref(row, section):
        base = row["file"].split("/")[-1]
        if bases[base] > 1:
            return f"images/{section}--{base}"
        return f"images/{row['file']}"

    sections = OrderedDict()
    for r in rows:
        sections.setdefault(r["section"], []).append(r)

    n_copied = n_missing = 0
    for r in rows:
        if (r.get("wrote") or "").strip().upper() == "TRUE" and r["file"].endswith(".png"):
            if copy_figure(r["file"], image_ref(r, r["section"])):
                n_copied += 1
            else:
                n_missing += 1

    parts = [
        "# Figure gallery",
        "",
        mg.do_not_edit(SCRIPT, src),
        "",
        f"Every figure the pipeline publishes - {len(rows)} in {len(sections)} sections - "
        f"with the caption from `plot_manifest` beside it, so a figure cannot lose its "
        f"context. The caption column is what the dashboard renders; the figure policy "
        f"(fixed practice colours, flags, what is deliberately not drawn) is documented in "
        f"[figures](../pipeline/figures.md).",
        "",
        "| section | figures |",
        "| --- | --- |",
    ]
    for name, figs in sections.items():
        parts.append(f"| [{name}](#{name.lower()}) | {len(figs)} |")

    for name, figs in sections.items():
        parts += ["", f"## {name}", "", f"{len(figs)} figures."]
        for r in figs:
            wrote = (r.get("wrote") or "").strip().upper() == "TRUE"
            has_file = r["file"].endswith(".png") and (mg.plots_dir() / r["file"]).exists()
            parts += [
                "",
                f"{{#fig-{name}-{r['name']}}}",
                f"**{r['title']}** — `{r['file']}` · amplicon: {r['amplicon']}",
                "",
            ]
            if wrote and has_file:
                parts += [f"![{r['title']}]({image_ref(r, name)})", ""]
            if r["caption"]:
                parts += [mg.md_prose(r["caption"]), ""]
            meta = f"Source tables: {r['source_tables']} · rows: {r['n_rows']}"
            parts += [meta, ""]
            if not wrote:
                parts += ["```{warning}", f"This figure did not write: {r['error']}", "```", ""]
            elif not has_file:
                parts += ["*The figure file is not in `pipeline/plots/`.*", ""]
            if r["draw_warnings"]:
                parts += [f"*ggplot said while it rendered:* {mg.md_prose(r['draw_warnings'])}", ""]

    path = mg.write_page(PAGE, "\n".join(parts) + "\n")
    print(f"gen_gallery: {len(rows)} figures, {n_copied} images copied"
          + (f", {n_missing} missing from plots/" if n_missing else "")
          + f" -> {path.relative_to(mg.REPO)}")


if __name__ == "__main__":
    main()
