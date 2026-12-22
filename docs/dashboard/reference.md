# Function reference

Every roxygen-documented function of the `kcbbedashboard` package, generated into
`_gen/reference/` by `docs/_scripts/gen_reference.py` from this dashboard checkout
(or wherever `KCBBE_DD` points), so one Sphinx build hosts the narrative and the API
together. Rebuild with `make gen && make html`; editing a roxygen block and rebuilding
updates the site. If the checkout is unavailable, the pages say so instead of breaking
the build.

The doc text is the roxygen block as written; the signature is the definition's opening.
How the app is put together is in {doc}`architecture`, and what each figure reads is in
{doc}`tabs`.

```{toctree}
---
caption: kcbbedashboard
maxdepth: 1
---

../_gen/reference/inst-utils
../_gen/reference/inst-selection
../_gen/reference/inst-ui
../_gen/reference/r-run
```
