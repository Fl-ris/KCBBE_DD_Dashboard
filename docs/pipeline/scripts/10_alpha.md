# `10_alpha.R`

Figures in `plots/10_alpha/` (19): within-library diversity per group - alpha by practice, date,
crop and block - the rarefaction curves, and the step-10 Kruskal-Wallis test results.

`v_p_alpha(tests, amp, sc, met)` formats the test sentence that goes beside the figures:
Kruskal-Wallis H, p, and the sample and group counts - with the caveat that the p is **per
library, not per plot** carried in the string itself, so a figure cannot be read without
the pseudoreplication note (see {doc}`../caveats`).

`vis_alpha(tb)` draws the section.
