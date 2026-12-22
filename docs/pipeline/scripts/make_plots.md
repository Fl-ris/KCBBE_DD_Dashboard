# `make_plots.R`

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
