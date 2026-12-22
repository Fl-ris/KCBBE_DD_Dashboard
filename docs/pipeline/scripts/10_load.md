# `10_load.R`

Readers for the QIIME2 outputs (`.qza` artifacts: biom HDF5 feature table, taxonomy, PCoA,
distance matrices, rarefaction `.qzv`), the sample metadata and the pipeline's log CSVs.
No QIIME2 or bash needed: a `.qza` is a zip whose payload is text or HDF5 - biomformat
cannot parse QIIME2's sparse layout, so the biom payloads are read directly through `rhdf5`.

Conventions used by the rest of the pipeline: taxon labels come from `taxon_label()`
(`"F (indet.)"` for a genus inside family F), and the design is block > plot > core with
`plot_date_unit` as the independent sampling unit. Taxonomy ranks: SILVA 144 (16S) uses
`d..g`; UNITE ITS dynamic uses `k..sh`.

## Functions

| function | what it reads |
| --- | --- |
| `read_qza_table(qza)` | the biom feature table inside a `.qza` (HDF5 payload via rhdf5) |
| `read_taxonomy(qza)` | the taxonomy artifact |
| `read_pcoa(qza)` | PCoA coordinates from the empress artifact |
| `read_distance_matrix(qza)` | distance matrices (UniFrac, Bray-Curtis, ...) |
| `read_rarefaction(qzv, amplicon)` | step-10 rarefaction curves from the `.qzv` |
| `read_meta(tsv)` | the sample metadata, including the lab QC columns |
| `read_csvs(files, tag, chr)` | the pipeline's log CSVs (steps 03–14), with checked types |
| `clean_rank`, `parse_lineages`, `taxon_label` | taxonomy handling and display labels |
| `to_numeric_checked`, `rename_if`, `and_list`, `or_list` | small helpers for the readers |
