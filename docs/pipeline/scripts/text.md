# `text.R`

The one set of prose formatters every published string goes through (figure captions in the
manifest, `run_info` values, table `detail` columns): one file, one behaviour, sourced
before anything that publishes prose.

Two percent formatters exist on purpose and are not interchangeable:

- `fmt_pct(x)` — `x` is ALREADY a percentage (`32.5` → `"32.5%"`)
- `fmt_share(x)` — `x` is a fraction of one (`0.325` → `"32.5%"`)

## Functions

| function | what it does |
| --- | --- |
| `fmt_flat(x)` | published prose, normalised once: no doubled spaces, no tabs or newlines, no edge spaces. `v_save()` and every `fmt_*` consumer goes through this |
| `fmt_num(x, digits)` | general number formatting |
| `fmt_dec(x, d)` | fixed-decimal number, `"n/a"` when not finite |
| `fmt_pct(x, d)` | a value that is already a percentage, plus `%` |
| `fmt_share(x, digits)` | a fraction of one, rendered as a percentage |
| `fmt_pval(p)` | p-values, with `"not computed"` for missing ones |
| `fmt_psent(p, digits)` | p-values as percentages |
| `fmt_cnt(x)` | counts with thousands separators |
| `fmt_join(v, n)` | joins a vector into a readable list |
| `fmt_lab(x)` | display labels: underscores to spaces |
