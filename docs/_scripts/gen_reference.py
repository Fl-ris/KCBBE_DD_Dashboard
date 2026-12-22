#!/usr/bin/env python3
"""gen_reference.py - the function reference pages, from the roxygen blocks of the
KCBBE_DD_Dashboard checkout.

One page per R source file that carries roxygen documentation: every `#'` block above a
`name <- function(...)` or `name <- local({...})` definition becomes an entry - the doc
text as markdown, the signature in an r-highlighted block. The parsing is deliberately
dumb (line-based, like the roxygen blocks it reads). It lives in Python, not R, so the
docs environment stays R-free and the CI build needs no R toolchain; the blocks parse
the same way in either language.

Env: KCBBE_DD points at the dashboard checkout (default: this repository).
"""

import os
import re
from pathlib import Path

import mdgen_common as mg

SCRIPT = "gen_reference.py"
SOURCES = ["R/run.R", "inst/utils.R", "inst/selection.R", "inst/ui.R"]
DEF_RE = re.compile(r"^([A-Za-z._][A-Za-z0-9._]*)\s*<-\s*(function|local\()")


def dd_root() -> Path:
    return Path(os.environ.get("KCBBE_DD", mg.REPO))


def docname(rel: str) -> str:
    return rel[:-2].replace("/", "-").lower()


def parse_file(path: Path):
    """The roxygen-documented definitions of one R file, in source order."""
    lines = path.read_text(encoding="utf-8").splitlines()
    entries, stray = [], []
    i, n = 0, len(lines)
    while i < n:
        if not lines[i].startswith("#'"):
            i += 1
            continue
        doc = []
        while i < n and lines[i].startswith("#'"):
            doc.append(re.sub(r"^#'\s?", "", lines[i]))
            i += 1
        # The documented object is the next line that is not blank or a plain comment:
        # a roxygen block can sit above its definition with a plain # note in between
        # (db_con does), and that must not detach the block from what it documents.
        while i < n:
            s = lines[i].lstrip()
            if not s or (s.startswith("#") and not s.startswith("#'")):
                i += 1
            else:
                break
        if i >= n:
            stray.append((n, "<end of file>"))
            continue
        m = DEF_RE.match(lines[i])
        if not m:
            stray.append((i + 1, lines[i].strip()[:60]))
            i += 1
            continue
        name, kind = m.group(1), m.group(2)
        # Roxygen tags (@export, @param, ...) are package machinery, not prose.
        doc = [l for l in doc if not l.startswith("@")]
        usage = None
        if kind == "function":
            # The signature: from the definition line up to the line whose brace opens
            # the body, brace removed. Multi-line argument lists are kept as written.
            sig = []
            j = i
            while j < n and j - i < 40:
                s = lines[j].rstrip()
                if s.endswith("{"):
                    sig.append(s[:-1].rstrip())
                    break
                sig.append(s)
                j += 1
            usage = "\n".join(sig)
        entries.append({"name": name, "kind": kind,
                        "doc": "\n".join(doc).strip(), "usage": usage})
        i += 1
    return entries, stray


def page_for(rel: str, path: Path) -> str:
    entries, stray = parse_file(path)
    parts = [
        f"# `{rel}` — documented functions",
        "",
        mg.do_not_edit(SCRIPT, path),
        "",
    ]
    if entries:
        parts += [
            f"The {len(entries)} roxygen-documented "
            f"{'definition' if len(entries) == 1 else 'definitions'} of `{rel}`, in source "
            f"order: the doc text is the roxygen block as written, the signature is the "
            f"definition's opening. How the app puts these together is in "
            f"[dashboard architecture](../../dashboard/architecture.md).",
            "",
        ]
        for e in entries:
            parts += [f"## `{e['name']}`", ""]
            if e["doc"]:
                parts += [e["doc"], ""]
            if e["usage"]:
                parts += ["```r", e["usage"], "```", ""]
            else:
                parts += ["*A closure built with `local()`; the implementation is its "
                          "body.*", ""]
    else:
        parts += ["*No roxygen-documented definitions found in this file.*", ""]
    if stray:
        locs = ", ".join(f"line {ln}" for ln, _ in stray[:8])
        parts += [
            f"*{len(stray)} roxygen block(s) do not sit above a function or `local()` "
            f"closure ({locs}); they are not in this reference.*",
            "",
        ]
    return "\n".join(parts) + "\n"


def main() -> None:
    dd = dd_root()
    if not dd.exists():
        print(f"gen_reference: dashboard checkout {dd} not found (set KCBBE_DD) "
              f"- placeholder pages written")
    for rel in SOURCES:
        path = dd / rel
        out = f"reference/{docname(rel)}.md"
        if not path.exists():
            mg.write_page(out, mg.placeholder_body(f"`{rel}` — documented functions",
                                                   path, SCRIPT))
            print(f"gen_reference: {path} missing - placeholder page written")
            continue
        entries, stray = parse_file(path)
        mg.write_page(out, page_for(rel, path))
        note = f" ({len(stray)} stray block(s) skipped)" if stray else ""
        print(f"gen_reference: {rel}: {len(entries)} documented definitions{note} "
              f"-> {(mg.GEN / out).relative_to(mg.REPO)}")


if __name__ == "__main__":
    main()
