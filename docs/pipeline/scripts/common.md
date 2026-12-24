# `pipeline/R/common.R`

The one set of prose formatters every published string goes through (figure captions in the
manifest, `run_info` values, table `detail` columns): one file, one behaviour, sourced
before anything that publishes prose.

## Functions

| function | what it does |
| --- | --- |
| `fmt_flat(x)` | published prose, normalised once: no doubled spaces, no tabs or newlines, no edge spaces. `v_save()` and every `fmt_*` consumer goes through this |
| `fmt_num(x, digits)` | general number formatting |
| `%||%` | shared fallback for NULL and zero-length values |
| `fmt_lab(x)` | display labels: underscores to spaces |
