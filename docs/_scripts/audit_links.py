#!/usr/bin/env python3
"""audit_links.py - check the built site's internal links and fragments.

Sphinx's strict mode (-W) catches broken :doc:/:ref: references and toctree entries, but
not every relative markdown link or URL fragment. This walks the built HTML and reports
hrefs that point at a file or an anchor that is not there.

No network is used: external links are counted and listed, not checked. The pipeline
repository may be private, so its GitHub links require authentication.

Run after `make html`:

    make audit
"""

import sys
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import unquote, urldefrag

BUILD = Path(__file__).resolve().parents[1] / "_build" / "html"


class PageParser(HTMLParser):
    def __init__(self) -> None:
        super().__init__()
        self.links: list[str] = []
        self.ids: set[str] = set()

    def handle_starttag(self, tag: str, attrs) -> None:
        d = dict(attrs)
        if tag == "a" and d.get("href"):
            self.links.append(d["href"])
        if d.get("id"):
            self.ids.add(d["id"])


def main() -> int:
    if not BUILD.exists():
        print("audit: no build found - run `make html` first")
        return 1

    pages = sorted(BUILD.rglob("*.html"))
    problems: list[str] = []
    external: set[str] = set()

    for page in pages:
        raw = page.read_text(encoding="utf-8", errors="replace")
        parser = PageParser()
        parser.feed(raw)
        rel = page.relative_to(BUILD)

        for href in parser.links:
            if href.startswith(("http://", "https://", "mailto:", "//")):
                external.add(urldefrag(href)[0])
                continue
            if href.startswith("#"):
                frag = urldefrag(href)[1]
                if frag and frag not in parser.ids:
                    problems.append(f"{rel}: #{frag} is not an anchor on this page")
                continue
            target, frag = urldefrag(href)
            if not target:
                continue
            path = (page.parent / unquote(target)).resolve()
            if not path.exists():
                problems.append(f"{rel}: {href} -> no such file in the build")
            elif frag and path.suffix == ".html":
                if f'id="{frag}"' not in path.read_text(encoding="utf-8", errors="replace"):
                    problems.append(f"{rel}: {href} -> #{frag} is not an anchor on the target page")

    print(f"audit: {len(pages)} pages, {len(external)} external links, "
          f"{len(problems)} problem(s)")
    for e in sorted(external):
        print(f"  external (unchecked): {e}")
    for p in problems:
        print(f"  PROBLEM: {p}")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
