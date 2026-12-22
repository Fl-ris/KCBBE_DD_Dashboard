# `composition.R`

Standalone: one small pie of the composition per library plus one pooled, at any taxonomic
rank. Reads the published tables (`out/taxa.csv`), so it needs nothing but R.

```console
Rscript composition.R                        # kingdom, both amplicons
RANK=phylum Rscript composition.R            # ITS is one kingdom: go deeper to see anything
RANK=genus TOP=10 AMPLICONS=16S Rscript composition.R
```

Writes `plots/composition/composition_<amplicon>.png` and `composition.csv` - the long
table a dashboard can draw its own chart from. Nothing goes into `out/`: that directory
holds the published tables, and this is a picture.

The Snakefile rule passes `RANK` from `config.yaml` (`composition_rank`, currently
`kingdom`) and lists `plot_manifest.csv` as an input, so the pies are redrawn after the
figure rule has cleared stale PNGs across `plots/`.
