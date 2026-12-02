library(DESeq2)
library(tidyverse)
library("phyloseq")





biom  <- import_biom("~/Documents/Dataset/Dubbele_Dijken/ITS/e9c809fe-c76b-43cc-9bf9-68b354b8552e/data/feature-table.biom")


ps  <- import_biom("~/Downloads/16S_asv_table.biom")


cts <- as.matrix(otu_table(ps))

dds <- DESeqDataSetFromMatrix(cts[, keep], cd[keep, ], ~ sampling_date + farming_practices)
dds <- DESeq(dds)
res <- results(dds, name = "farming_practices_regenerative_vs_conventional")
head(res[order(res$padj), ])




dds <- DESeq(dds)
resultsNames(dds) # lists the coefficients
res <- results(dds, name="condition_trt_vs_untrt")
# or to shrink log fold changes association with condition:
res <- lfcShrink(dds, coef="condition_trt_vs_untrt", type="apeglm")
