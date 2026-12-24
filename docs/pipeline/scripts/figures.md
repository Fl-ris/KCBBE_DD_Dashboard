# `pipeline/R/figures.R`

The figure machinery the sections share: the fixed colour scheme, the ggplot theme and
scales, `v_save()` (which writes a PNG plus its `plot_manifest` row, capturing ggplot's
render warnings) and `v_audit()` (used by `dev/fig_audit.R`).

## Colours are fixed, not chosen per figure

Farming practices have one colour pair across every figure (Okabe & Ito, colour-blind
safe): **blue `#0072B2` is conventional, green `#009E73` is regenerative, grey `#b0b7bd`
is a library with no farming practice** (the 2024 baseline survey). They are set by
`farm_fill()`, `farm_colour()` and `farm_shape()` here, not by a palette call inside each
figure, so a figure cannot come up with its own meaning for blue. A third pair, vermillion
`#d55e00` against grey (`PAL_FLAG`), is reserved for **flags**: a library step 10
excluded, or a genus that clears adjusted p < 0.05. It is never a practice.

## Functions

| function | what it does |
| --- | --- |
| `farm_fill`, `farm_colour`, `farm_shape` | the fixed practice scales (fill, colour, point shape) |
| `farm_lab(x)` | display label for a practice, `"none (2024 baseline)"` for the blank |
| `v_theme(base, legend)` | the shared ggplot theme |
| `scale_fill_brewer_n`, `scale_fill_taxon`, `v_clean_x` | brewer/taxon fill scales and tilted x labels |
| `cap_first` | capitalise a label |
| `v_index_text(p, caption, fig_note)` | builds a figure's manifest text |
| `v_save(p, section, name, title, caption, ...)` | writes the PNG plus its manifest row, capturing ggplot's render warnings into `plot_manifest.draw_warnings` |
| `v_audit(p, section, name)` | the audit checks `dev/fig_audit.R` runs: layers that drew nothing, legend keys with no data behind them, mappings where the data has one value, invisible bars/segments, empty facets, NaNs, broken intervals, and more |
| `v_wrap_labels(p, w)` | wraps long axis/legend labels |

`VIS` is an environment holding the manifest rows and the dpi; `make_plots()` sets `VIS$dir`
before the sections run.

## Figure driver

Drives the five figure sections and writes `plot_manifest`. A figure function that dies
part-way leaves a `FUNCTION_<name>` row of its own, so a run with a missing section cannot
read as a run with fewer figures.

```r
FIG_SECTIONS <- c(vis_overview = "00_overview", vis_alpha = "10_alpha", vis_beta = "20_beta",
                  vis_taxonomy = "30_taxonomy", vis_da = "40_da")
```

`make_plots(tb, inps, dir)` sets the output directory on the `VIS` environment, deletes
stale PNGs across all of `plots/`, runs each section function, and collects the manifest
rows. Because the figures rule deletes stale PNGs across `plots/`, `composition` re-draws
after it - the Snakefile lists `plot_manifest.csv` as an input of the composition rule for
exactly that reason.
