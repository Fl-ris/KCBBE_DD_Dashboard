# `faprotax.R`

Standalone: FAPROTAX-mapper functional annotation of the 16S libraries (Louca lab). It
places the SILVA lineages of `table-filtered.qza` on the FAPROTAX reference tree.

```console
Rscript pipeline/faprotax.R
```

Writes `out/faprotax_groups.csv`, `out/faprotax_coverage.csv` and
`plots/faprotax/faprotax_farming_practices.png`. Overrides: `FAPROTAX_DIR=`,
`RESULTS_DIR=` (defaults in the file).

The dashboard's Functional tab reads the two CSVs; until they exist the tab says so instead
of drawing figures. The FAPROTAX tables are on the `KEEP` list of the tables-stage sweep,
so a full workflow run will not delete them - see the note in {doc}`../stages` about the
earlier ordering advice.
