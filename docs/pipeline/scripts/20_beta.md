# `20_beta.R`

Figures in `plots/20_beta/` (23): PCoA ordinations per distance and unit, barplot
distances, within/between distances, and the practice-label null.

`v_p_beta(tests, amp, sc, dst)` formats the PERMANOVA/PERMDISP sentence - pseudo-F and p
for both tests, with the note that PERMDISP p < 0.05 means the groups differ in spread,
which PERMANOVA also reads as a difference.

`vis_beta(tb)` draws the section. The ordinations use the pipeline's own PCoA axes
(`beta_ordination` under the primary distance of the amplicon), so the figures and the
tables show the same axes rather than a fresh decomposition.
