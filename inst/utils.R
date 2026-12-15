library(tidyverse)
library(dbplyr) # To make SQL queries for the database.
library(RSQLite) # To connect to the SQL database
library(phyloseq)
library('here')
library(plotly)
library(DBI)
library(data.table)

# ---- The published tables ---------------------------------------------------------------
# The pipeline writes pipeline/out/database.db and pipeline/composition.R writes the pie
# table next to its figures. Those stay in the pipeline repo: KCBBE_DIR points at its root, or it
# is found by name next to this checkout.

TAX_RANKS <- c("kingdom", "phylum", "class", "order", "family", "genus")
TAX_RANK_COLOURS <- c("#4C72B0", "#DD8452", "#55A868", "#C44E52", "#8172B2", "#937860", "#DA8BC3")

# One colour per farming practice, as pipeline/plots_theme.R fixes them across the figures.
FARM_LEVELS <- c("conventional", "regenerative", "2024 baseline")
FARM_COLOURS <- c(conventional = "#0072B2", regenerative = "#009E73", "2024 baseline" = "#b0b7bd")
FARM_SHAPES <- c(conventional = 16, regenerative = 17, "2024 baseline" = 1)
ALPHA_METRICS <- c(Shannon = "shannon", Evenness = "evenness",
                   "Observed features" = "observed_features", "Faith's PD" = "faith_pd")
TREE_TOP <- 300
HEAT_TOP <- 250      # most abundant ASVs drawn as heat map rows
BAR_TOP <- 12        # phyla drawn as themselves per bar set; the rest folds into "other"

PIPE_REPO <- "KCBBE_Datadashboard"

#' A directory holding the published pipeline output this dashboard reads.
published <- function(dir) {
    file.exists(file.path(dir, "pipeline", "out", "database.db"))
}

pipe_root <- local({
    hit <- NULL
    function() {
        if (is.null(hit)) {
            for (d in c(Sys.getenv("KCBBE_DIR"), here::here(), getwd(),
                        system.file(package = "kcbbedashboard"))) {
                if (!nzchar(d)) next
                p <- normalizePath(d, mustWork = FALSE)
                for (k in 1:6) {
                    if (published(p)) {
                        hit <<- p; break
                    }
                    sibling <- normalizePath(file.path(dirname(p), PIPE_REPO), mustWork = FALSE)
                    if (published(sibling)) {
                        hit <<- sibling; break
                    }
                    p <- dirname(p)
                }
                if (!is.null(hit)) break
            }
            if (is.null(hit)) {
                stop("no pipeline/out/database.db found - set KCBBE_DIR to the root of the ",
                     PIPE_REPO, " checkout that holds the published pipeline output")
            }
        }
        hit
    }
})

#' One query against the published tables.
# The connection is kept for the session and re-opened whenever the database file is replaced
# (the pipeline rewrites it), so a running app never reads a stale copy. Opening one per query
# was measured as cheap at this size; sharing it just removes the repeated open/close.
db_con <- local({
    con <- NULL; stamp <- NULL
    function() {
        f <- file.path(pipe_root(), "pipeline", "out", "database.db")
        st <- file.info(f)$mtime
        if (is.null(con) || !identical(st, stamp)) {
            if (!is.null(con)) try(DBI::dbDisconnect(con), silent = TRUE)
            con <<- dbConnect(RSQLite::SQLite(), f)
            stamp <<- st
        }
        con
    }
})

sql <- function(stmt, params = NULL) {
    # an empty bind list is not the same as no bind list to RSQLite, and the date filters below
    # hand over an empty one whenever nothing was picked
    if (!length(params)) params <- NULL
    as.data.table(dbGetQuery(db_con(), stmt, params = params))
}

#' A farming practice as a factor, the 2024 baseline named as what it is.
farm_practice <- function(x) factor(fifelse(nzchar(x), x, "2024 baseline"), levels = FARM_LEVELS)

#' Every published library with its practice: the catalogue the landing tab's pickers draw from, and
#' the shape the cohort they return has (the filters below keep on amplicon x sample_id, because
#' one library id is one plot core read on both amplicons).
all_libs <- function() {
    d <- sql("SELECT amplicon, sample_id, farming_practices, sampling_date FROM samples")
    d[, practice := farm_practice(farming_practices)]
    d[order(amplicon, sampling_date, sample_id)]
}

#' The cohort keys as one string per library, for the row filters below.
cohort_key <- function(cohort) paste(cohort$amplicon, cohort$sample_id)

#' Kingdom to genus flows of the reads of a set of libraries, as pipeline/empress/sankey.py draws
#' them: the top `top` taxa of the deepest rank, each drawn along the ranks its lineage reaches.
sankey_plot <- function(sample_ids, amp, top, label) {
    x <- sql(sprintf(paste0(
        "SELECT t.kingdom, t.phylum, t.class, t.\"order\", t.family, t.genus, SUM(a.reads) AS reads",
        " FROM taxa_abundance a JOIN taxa t ON t.amplicon = a.amplicon",
        "   AND t.rank = a.rank AND t.taxon = a.taxon",
        " WHERE a.amplicon = ? AND a.scope = 'sample' AND a.rank = 'genus'",
        "   AND a.scope_id IN (%s) GROUP BY 1, 2, 3, 4, 5, 6"),
        paste(rep("?", length(sample_ids)), collapse = ", ")),
        c(list(amp), as.list(sample_ids)))
    reads_all <- sum(x$reads)
    x[, depth := apply(.SD, 1L, function(v) max(c(0L, which(nzchar(v))))), .SDcols = TAX_RANKS]
    setorder(x, -reads)
    x <- x[depth > 1L][seq_len(min(top, .N))]
    x[, pct := 100 * reads / reads_all]
    links <- rbindlist(lapply(seq_along(TAX_RANKS)[-length(TAX_RANKS)], function(i) {
        d <- x[depth > i, c(TAX_RANKS[i], TAX_RANKS[i + 1L], "pct"), with = FALSE]
        setnames(d, c("from", "to", "pct")); d[, `:=`(from_rank = i, to_rank = i + 1L)]
        d[, .(pct = sum(pct)), by = c("from", "from_rank", "to", "to_rank")]
    }))
    weight <- rbind(links[, .(rank = from_rank, taxon = from, pct)],
                    links[, .(rank = to_rank, taxon = to, pct)])[, .(weight = sum(pct)),
                                                                 by = c("rank", "taxon")]
    nodes <- merge(unique(rbind(links[, .(rank = from_rank, taxon = from)],
                                 links[, .(rank = to_rank, taxon = to)])),
                   weight, by = c("rank", "taxon"))
    setorder(nodes, rank, -weight)
    id <- setNames(seq_len(nrow(nodes)), paste0(nodes$rank, nodes$taxon))
    colour <- TAX_RANK_COLOURS[(nodes$rank - 1L) %% length(TAX_RANK_COLOURS) + 1L]

    plot_ly() |>
        add_trace(type = "sankey", arrangement = "snap", valueformat = ".1f",
                  node = list(label = paste0(nodes$taxon, " \u00b7 ", TAX_RANKS[nodes$rank]),
                              color = colour, pad = 14, thickness = 16,
                              hovertemplate = "%{label}<br>%{value:.1f} % of the selection<extra></extra>"),
                  link = list(source = id[paste0(links$from_rank, links$from)],
                              target = id[paste0(links$to_rank, links$to)],
                              value = links$pct,
                              color = paste0(colour[id[paste0(links$from_rank, links$from)]], "59"),
                              hovertemplate = paste0("%{source.label} &#8594; %{target.label}",
                                                     "<br>%{value:.1f} % of the selection<extra></extra>"))) |>
        layout(font = list(size = 11), margin = list(l = 20, r = 20, t = 60, b = 20),
               title = list(x = 0.5,
                            text = sprintf("%s: %d taxa, %.0f%% of the reads", label,
                                           nrow(nodes), sum(x$pct))))
}

#' composition.csv as pipeline/composition.R writes it, read once per session.
comp_tbl <- local({
    cached <- NULL
    function() {
        if (is.null(cached)) {
            f <- file.path(pipe_root(), "pipeline", "plots", "composition", "composition.csv")
            if (!file.exists(f)) {
                stop(f, " is missing - run Rscript pipeline/composition.R")
            }
            cached <<- as.data.table(read.csv(f))
        }
        cached
    }
})

#' The selected libraries' composition as one pie: reads pooled over `sample_ids`, the top `top`
#' taxa named, the rest folded into "other", in the Set2 colours and slice order of
#' pipeline/composition.R.
pie_plot <- function(amp, sample_ids, top) {
    comp <- comp_tbl()
    shiny::validate(shiny::need(length(sample_ids) > 0, "No libraries match this selection."))
    x <- comp[amplicon == amp & scope_id %in% sample_ids, .(reads = sum(reads)), by = "taxon"]
    shiny::validate(shiny::need(nrow(x) > 0,
                        paste(amp, "libraries are not in composition.csv - run", "Rscript pipeline/composition.R")))
    # sort before truncating: the grouped sum above comes back in taxon-name order, so cutting
    # first would keep the alphabetically first taxa instead of the most abundant ones
    setorder(x, -reads)
    if (nrow(x) > top) {
        x <- rbindlist(list(x[seq_len(top)], x[, .(taxon = "other", reads = sum(reads))]))
    }
    ramp <- comp[amplicon == amp, .(reads = sum(reads)), by = "taxon"]
    setorder(ramp, -reads)
    colour <- setNames(colorRampPalette(RColorBrewer::brewer.pal(8, "Set2"))(nrow(ramp)), ramp$taxon)

    plot_ly(labels = x$taxon, values = x$reads, type = "pie", sort = FALSE, direction = "clockwise",
            hole = 0, marker = list(colors = colour[x$taxon]),
            textinfo = "label+percent",
            hovertemplate = "%{label}<br>%{percent}<br>%{value:,.0f} reads<extra></extra>") |>
        layout(showlegend = FALSE, margin = list(l = 10, r = 10, t = 60, b = 10),
               title = list(x = 0.5,
                            text = sprintf("%s \u00b7 %s \u00b7 %s", amp,
                                           if (length(sample_ids) == 1L) sample_ids
                                           else sprintf("%d libraries pooled", length(sample_ids)),
                                           unique(comp[amplicon == amp]$rank))))
}

# ---- The real community -----------------------------------------------------------------
# pipeline/empress/run.sh writes the ASV table, its lineage and the phylogeny the tree plot
# needs; the published samples table carries the metadata and the alpha metrics.

TAXONOMY_RANKS <- c("Domain", "Kingdom", "Phylum", "Class", "Order", "Family", "Genus", "Species")

#' The run as a phyloseq object: ASVs x libraries, lineage, phylogeny and library metadata.
ps_real <- local({
    cache <- list()
    function(amp) {
        if (is.null(cache[[amp]])) {
            f <- file.path(pipe_root(), "pipeline", "empress", "out", amp,
                           c("feature-table.tsv", "taxonomy.tsv", "tree.nwk"))
            shiny::validate(shiny::need(all(file.exists(f)),
                            paste("No", amp, "files in pipeline/empress/out -",
                                  "run pipeline/empress/run.sh")))
            tab <- fread(f[1], sep = "\t", skip = 1, comment.char = "")
            otu <- as.matrix(tab[, -1L])
            rownames(otu) <- copy(tab[[1L]])
            tx <- fread(f[2], sep = "\t")
            # tstrsplit fills the short rows in one C-level split, so the rank columns come out
            # of one vectorised sub() per column instead of a per-ASV lapply/vapply loop (which
            # cost about a second on the 22k-ASV 16S table)
            sp <- data.table::tstrsplit(as.character(tx$Taxon), ";", fixed = TRUE, fill = "")
            sp <- lapply(sp[seq_len(min(length(sp), length(TAXONOMY_RANKS)))],
                         function(v) sub("^[a-z]__", "", v))
            if (length(sp) < length(TAXONOMY_RANKS))
                sp <- c(sp, rep(list(""), length(TAXONOMY_RANKS) - length(sp)))
            tax <- do.call(cbind, sp)
            rownames(tax) <- as.character(tx[[1L]])
            colnames(tax) <- TAXONOMY_RANKS
            tree <- ape::read.tree(f[3])
            keep <- Reduce(intersect, list(rownames(otu), rownames(tax), tree$tip.label))
            tree <- ape::keep.tip(tree, keep)
            s <- as.data.frame(sql(paste0("SELECT sample_id, sampling_date, year, farming_practices, block,",
                                          " covered_crop, plot_date_unit FROM samples WHERE amplicon = ?",
                                          " ORDER BY sampling_date, sample_id"), list(amp)))
            rownames(s) <- s$sample_id
            s$practice <- farm_practice(s$farming_practices)
            # only libraries present in the feature table: a name in samples but absent from the
            # tsv would become an all-NA column and fail the figures downstream with an obscure error
            libs <- intersect(rownames(s), colnames(otu))
            shiny::validate(shiny::need(length(libs) > 0,
                            paste("None of the", nrow(s), "published", amp,
                                  "libraries are in the empress feature table - the two disagree")))
            s <- s[libs, ]
            cache[[amp]] <<- phyloseq::merge_phyloseq(
                phyloseq::otu_table(otu[keep, rownames(s), drop = FALSE], taxa_are_rows = TRUE),
                phyloseq::tax_table(tax[keep, , drop = FALSE]),
                phyloseq::phy_tree(tree), phyloseq::sample_data(s))
        }
        cache[[amp]]
    }
})

#' Phylogeny of the most abundant ASVs - all ~22,000 tips tell a reader nothing.
tree_plot <- function(amp, top = TREE_TOP) {
    p <- ps_real(amp)
    p <- phyloseq::prune_taxa(head(names(sort(phyloseq::taxa_sums(p), TRUE)), top), p)
    phyloseq::plot_tree(p, color = "Phylum", shape = "practice", size = "abundance",
                        title = sprintf("%s: %d most abundant ASVs", amp, top)) +
        ggplot2::scale_shape_manual(values = FARM_SHAPES, name = NULL, drop = FALSE)
}

#' Every library as one bar of its published phylum composition - glomming 22,000 ASVs inside
#' phyloseq costs ten seconds a draw, summing the published table does not.
bar_plot <- function(amp, cohort = NULL) {
    x <- sql(paste0("SELECT scope_id AS sample_id, taxon, reads FROM taxa_abundance",
                    " WHERE amplicon = ? AND scope = 'sample' AND rank = 'phylum'"), list(amp))
    # the query is amplicon-scoped already, so the id alone is the right key here
    if (!is.null(cohort) && nrow(cohort))
        x <- x[sample_id %in% cohort$sample_id]
    big <- x[, .(reads = sum(reads)), by = "taxon"][order(-reads)][seq_len(BAR_TOP)]$taxon
    x[, taxon := fifelse(taxon %in% big, taxon, "other")]
    x <- x[, .(reads = sum(reads)), by = .(sample_id, taxon)]
    wide <- dcast(x, taxon ~ sample_id, value.var = "reads", fill = 0L)
    m <- as.matrix(wide[, -1L]); rownames(m) <- wide$taxon
    s <- as.data.frame(sql(paste0("SELECT sample_id, sampling_date, farming_practices",
                                  " FROM samples WHERE amplicon = ?",
                                  " ORDER BY sampling_date, sample_id"), list(amp)))
    rownames(s) <- s$sample_id
    s <- s[intersect(rownames(s), colnames(m)), ]   # a library with no published row is not a bar
    s$practice <- farm_practice(s$farming_practices)
    p <- phyloseq::merge_phyloseq(
        phyloseq::otu_table(m[, rownames(s), drop = FALSE], taxa_are_rows = TRUE),
        phyloseq::tax_table(matrix(wide$taxon, ncol = 1L, dimnames = list(wide$taxon, "Phylum"))),
        phyloseq::sample_data(s))
    phyloseq::plot_bar(phyloseq::transform_sample_counts(p, function(x) 100 * x / sum(x)),
                       x = "sample_id", fill = "Phylum",
                       title = sprintf("%s: composition per library, phylum level", amp)) +
        ggplot2::labs(x = NULL, y = "% of the library") +
        ggplot2::theme(axis.text.x = ggplot2::element_text(angle = 90, hjust = 1, size = 5))
}

#' The libraries in the pipeline's own ordination: beta_ordination under the primary distance of
#' the amplicon, so the axes are the ones the 20_beta figures use, not a fresh PCoA.
ord_plot <- function(amp, cohort = NULL) {
    o <- sql(paste0("SELECT o.sample_id, o.pc1, o.pc2, s.farming_practices, s.sampling_date,",
                    " s.primary_distance FROM samples s JOIN beta_ordination o",
                    " ON o.amplicon = s.amplicon AND o.sample_id = s.sample_id",
                    "   AND o.distance = s.primary_distance WHERE s.amplicon = ?"), list(amp))
    if (!is.null(cohort) && nrow(cohort))
        o <- o[sample_id %in% cohort$sample_id]
    shiny::validate(shiny::need(nrow(o) > 0, paste("No published ordination for", amp)))
    var <- sql(paste0("SELECT axis, var_explained FROM beta_axes WHERE amplicon = ? AND axis <= 2",
                      " AND distance = (SELECT primary_distance FROM samples WHERE amplicon = ? LIMIT 1)"),
               list(amp, amp))
    axis_lab <- function(i) sprintf("PC%d (%.1f%%)", i, var$var_explained[var$axis == i])
    o[, practice := farm_practice(farming_practices)]
    ggplot(o, aes(pc1, pc2, colour = practice, shape = sampling_date)) + geom_point(size = 3) +
        scale_colour_manual(values = FARM_COLOURS, name = NULL, drop = FALSE) +
        labs(x = axis_lab(1L), y = axis_lab(2L), shape = "sampling date",
             title = sprintf("%s: libraries, %s", amp, unique(o$primary_distance))) +
        theme_bw()
}

#' The most abundant ASVs over the libraries, in date order with the practice in the column label, so
#' which ASVs carry which library is readable. ASV names are left off: 250 hashes nobody can read.
#' Glomming to genus first is not an option here, that alone costs ten seconds.
heat_plot <- function(amp, top = HEAT_TOP, cohort = NULL) {
    p <- ps_real(amp)
    # the query is amplicon-scoped already, so the id alone is the right key here; the logical
    # vector is built first because subset_samples evaluates its argument in the data's scope
    if (!is.null(cohort) && nrow(cohort)) {
        keep <- phyloseq::sample_names(p) %in% cohort$sample_id
        p <- do.call(phyloseq::subset_samples, list(p, keep))
    }
    # the heatmap places samples by distance; one sample has no distance to anything
    shiny::validate(shiny::need(phyloseq::nsamples(p) > 1,
        "The heatmap needs at least two libraries - the current selection has fewer."))
    p <- phyloseq::prune_taxa(head(names(sort(phyloseq::taxa_sums(p), TRUE)), top), p)
    phyloseq::plot_heatmap(p, sample.label = "practice", sample.order = phyloseq::sample_names(p),
                           title = sprintf("%s: %d most abundant ASVs", amp, top)) +
        ggplot2::labs(y = "ASV") +
        ggplot2::theme(axis.text.y = ggplot2::element_blank())
}

#' One published alpha metric, one point per library, one box per sampling date and practice.
alpha_plot <- function(amp, metric, cohort = NULL) {
    label <- if (metric %in% names(ALPHA_METRICS)) metric else names(ALPHA_METRICS)[1]
    s <- sql(sprintf(paste0("SELECT sample_id, sampling_date, farming_practices, %s AS value",
                            " FROM samples WHERE amplicon = ?"), unname(ALPHA_METRICS[label])),
             list(amp))
    if (!is.null(cohort) && nrow(cohort))
        s <- s[sample_id %in% cohort$sample_id]
    s <- s[!is.na(value)]
    shiny::validate(shiny::need(nrow(s) > 0,
                        sprintf("%s publishes no %s", amp, label)))
    s[, practice := farm_practice(farming_practices)]
    s[, cell := interaction(sampling_date, practice, sep = " \u00b7 ", drop = TRUE)]
    ggplot(s, aes(cell, value, colour = practice, shape = practice)) +
        geom_boxplot(fill = NA, outlier.shape = NA) + geom_jitter(width = 0.12, size = 1.8) +
        scale_colour_manual(values = FARM_COLOURS, name = NULL, drop = FALSE) +
        scale_shape_manual(values = FARM_SHAPES, name = NULL, drop = FALSE) +
        labs(x = NULL, y = label, title = sprintf("%s: %s per library", amp, label)) +
        theme_bw() + theme(axis.text.x = element_text(angle = 30, hjust = 1))
}

# ---- Quality control ---------------------------------------------------------------------
# The dashboard half of the pipeline's overview: how the libraries were made and where they
# failed. pipeline/00_overview.R draws the same figures once, for the manuscript and its figure
# audit; these rebuild them here from the published tables rather than from those PNGs, so the
# reader can put one amplicon, one practice or one sampling date in the picture and still be reading
# numbers off the same run. The two stay in step through pipeline/out/database.db, which is
# why a rerun of the pipeline is all this tab ever needs.
#
# Two colour rules carry over from pipeline/plots_theme.R: the farming practices keep the blue and
# green they have in every other figure of this dashboard, and vermillion means flagged and never
# a practice. The step palettes belong to their own legends and say nothing about farming.
#
# What a figure means goes in the card under it (inst/ui.R) rather than in a plot caption: a
# caption cannot wrap, so a long one is cut off at the right edge of a narrow card.

# Where the QC tab starts grading; the tab's sliders move the figure and the flag table together,
# so a reader cannot get a Nanodrop panel and a flag list that disagree about the threshold.
# The ranges accepted as pure DNA in the methods literature: 1.8 to 2.0 for A260/280, 1.8 to 2.2
# for A260/230, where a low A260/230 points at phenol, salt, protein or polysaccharide carryover.
QC_BAND_DEFAULT <- c(1.80, 2.00)
QC_A230_DEFAULT <- 1.80
# A dashboard caution, not the pipeline's exclusion rule: the pipeline excludes a library that
# cannot supply the shared rarefied depth, which is a different line and is reported as an error.
QC_THIN <- 0.25                    # "shallow": a kept library under a quarter of the median depth
QC_FLAG_COLOUR <- c(kept = "grey62", flagged = "#d55e00")
QC_SEVERITY <- c(passed = 0L, info = 1L, warning = 2L, error = 3L)
# The share of its input each library kept at a step, in the order the steps run: the names are
# what a reader sees, the values are the published columns.
QC_YIELD <- c("04 trim primers" = "pct_trimmed", "04b ITSxpress" = "pct_itsxpress",
              "06 DADA2 denoise" = "pct_denoised", "08 filter" = "pct_filtered")
# The steps whose log the tab shows: 03 to 10 is the production of the libraries. Step 11 is
# differential abundance, which is a result and not a quality control, so it stays in Statistics.
QC_STEPS <- c("03_import", "04_trim_primers", "04b_itsxpress", "05_trunc_len", "06_denoise",
              "07_taxonomy", "08_filter", "09_phylogeny", "10_diversity")
# The same stages as a reader of the tables meets them: technical names, spaced out so a row label
# is not a file name. A stage the published table adds later falls back to its own name with
# spaces, so the log can never show a blank row label.
QC_STEP_LABELS <- c(
    "03_import" = "03 import",
    "04_trim_primers" = "04 trim primers",
    "04b_itsxpress" = "04b ITSxpress",
    "05_trunc_len" = "05 truncation length",
    "06_denoise" = "06 denoise (DADA2)",
    "07_taxonomy" = "07 taxonomy",
    "08_filter" = "08 filter",
    "09_phylogeny" = "09 phylogeny",
    "10_diversity" = "10 diversity")

fmt_int <- function(x) {
    out <- rep("-", length(x))
    ok <- !is.na(x)
    out[ok] <- formatC(as.numeric(x)[ok], format = "d", big.mark = ",")
    out
}

#' Column widths for a DT table on this tab, in pixels; `right` are the columns to right-align.
#'
#' DT sizes the columns itself unless told not to, and on a table with a wide text column that
#' sizing squeezes every column into the card, so a library id breaks into three lines and a row
#' ends up eight lines tall. The widths here add up wider than the card on purpose: both tables
#' carry scrollX, and a row that stays one line tall is worth the scroll.
dt_widths <- function(w, right = integer()) {
    Map(function(px, i) list(targets = i - 1L, width = sprintf("%dpx", px),
                             className = if ((i - 1L) %in% (right - 1L)) "dt-right" else "dt-left"),
        w, seq_along(w))
}

#' The libraries the QC tab draws, straight out of the published samples table.
#'
#' amp "both" keeps both amplicons, cohort (the landing tab's libraries) keeps those and nothing
#' else. Hiding what step 10 called a failed library is a filter and not a silent default, because
#' it is the one filter that moves every median on the page - a reader wondering why a median
#' moved should find the switch that moved it.
qc_rows <- function(amp = "both", cohort = NULL, keep_failed = TRUE) {
    where <- "1 = 1"
    params <- list()
    if (!identical(amp, "both")) {
        where <- paste(where, "AND amplicon = ?")
        params <- c(params, list(amp))
    }
    x <- sql(sprintf(paste0("SELECT amplicon, sample_id, sampling_date, year, sample_type, block,",
                            " plot_date_unit, farming_practices, raw_reads, read_pairs_trimmed,",
                            " pct_trimmed, read_pairs_itsxpress, pct_itsxpress, reads_denoised,",
                            " pct_denoised, reads_filtered, pct_filtered, rarefied_at,",
                            " excluded_as_outlier, gDNA_concentration, A260_A280, A260_A230",
                            " FROM samples WHERE %s ORDER BY sampling_date, sample_id, amplicon"),
                     where),
             if (length(params)) params else NULL)
    if (!is.null(cohort) && nrow(cohort))
        x <- x[paste(amplicon, sample_id) %in% cohort_key(cohort)]
    shiny::validate(shiny::need(nrow(x) > 0, "No libraries match this selection."))
    x[, practice := farm_practice(farming_practices)]
    x[, failed := as.integer(excluded_as_outlier)]
    x[is.na(failed), failed := 0L]
    if (!keep_failed) x <- x[failed == 0L]
    shiny::validate(shiny::need(nrow(x) > 0,
                                "Nothing is left after hiding the libraries that were set aside."))
    x[]
}

# The pipeline's figure theme, as near as the dashboard needs it: no minor grid, angled x labels.
qc_theme <- function(base = 11) {
    theme_bw(base_size = base) +
        theme(panel.grid.minor = element_blank(),
              axis.text.x = element_text(angle = 30, hjust = 1),
              strip.background = element_rect(fill = "grey95", colour = NA),
              plot.title = element_text(face = "bold"),
              plot.subtitle = element_text(size = base - 1, colour = "grey30"),
              legend.key = element_blank())
}

#' One facet per amplicon, but only when the filter left more than one on the page.
qc_facet <- function(p, x, scales = "free_x") {
    if (uniqueN(x$amplicon) > 1L) p + facet_wrap(~ amplicon, scales = scales) else p
}

#' The shared sequencing depth: what step 10 rarefied the libraries it kept to, per amplicon.
qc_depth_used <- function(x) x[, .(depth = max(rarefied_at, na.rm = TRUE)), by = "amplicon"]

#' Reads at every stage the libraries passed through, summed per amplicon.
flow_plot <- function(x) {
    imp <- x$raw_reads
    trim <- fifelse(is.na(x$read_pairs_trimmed), x$raw_reads, x$read_pairs_trimmed)
    itsx <- fifelse(is.na(x$read_pairs_itsxpress), trim, x$read_pairs_itsxpress)
    st <- rbindlist(list(
        data.table(amplicon = x$amplicon, stage = "imported", reads = imp),
        data.table(amplicon = x$amplicon, stage = "trimmed", reads = trim),
        data.table(amplicon = x$amplicon, stage = "ITSxpress", reads = itsx),
        data.table(amplicon = x$amplicon, stage = "denoised", reads = x$reads_denoised),
        data.table(amplicon = x$amplicon, stage = "filtered", reads = x$reads_filtered),
        data.table(amplicon = x$amplicon, stage = "rarefied",
                   reads = pmin(x$reads_filtered, x$rarefied_at, na.rm = TRUE))))
    fl <- st[, .(reads = sum(reads, na.rm = TRUE)), by = .(amplicon, stage)]
    fl[, stage := factor(stage, levels = unique(stage))]
    p <- ggplot(fl, aes(stage, reads / 1e6, fill = stage)) +
        geom_col() +
        geom_text(aes(label = sprintf("%.1f", reads / 1e6)), vjust = -0.6, size = 3.2) +
        scale_fill_brewer(palette = "YlGnBu", guide = "none") +
        scale_y_continuous(expand = expansion(mult = c(0, 0.16))) +
        labs(x = NULL, y = "million reads",
             title = "Read flow, from import to the shared depth",
             subtitle = "One bar per stage, summed over the libraries shown") +
        qc_theme()
    qc_facet(p, x, scales = "free_y")
}

#' Sequencing depth per library, with the filtered count outlined on top of the imported one.
#'
#' Both amplicons share the x order, because one library id belongs to both amplicons: a column is
#' then the same plot core in both panels, which is what shows a library that sequenced well on one
#' marker and badly on the other. The ITS libraries span four orders of magnitude, so the log
#' switch is not decoration.
depth_plot <- function(x, log_y = FALSE, sort = "depth") {
    d <- copy(x)
    if (identical(sort, "depth")) {
        d[, ord := -sum(raw_reads, na.rm = TRUE), by = "sample_id"]
        setorder(d, ord, amplicon, sample_id)
    } else {
        setorder(d, sampling_date, sample_id, amplicon)
    }
    d[, lab := factor(sample_id, levels = unique(sample_id))]
    rd <- qc_depth_used(d)
    p <- ggplot(d, aes(lab, raw_reads / 1000, fill = practice)) +
        geom_col() +
        geom_col(aes(y = reads_filtered / 1000), fill = NA, colour = "black", linewidth = 0.2) +
        geom_hline(data = rd, aes(yintercept = depth / 1000, linetype = "rarefied to here"),
                   colour = "grey25", linewidth = 0.4) +
        scale_fill_manual(values = FARM_COLOURS, name = NULL, drop = FALSE, na.value = "#b0b7bd") +
        scale_linetype_manual(values = c("rarefied to here" = 2), name = NULL) +
        labs(x = NULL, y = if (log_y) "read pairs (thousands, log10)" else "read pairs (thousands)",
             title = "Sequencing depth per library",
             subtitle = sprintf("%s libraries, %s", nrow(d),
                                if (identical(sort, "depth")) "deepest first"
                                else "in the field's own order")) +
        qc_theme(10)
    if (log_y) p <- p + scale_y_log10(breaks = 10 ^ c(-1, 0, 1, 2, 3))
    p <- p + theme(axis.text.x = element_text(angle = 90, hjust = 1, vjust = 0.5, size = 5))
    qc_facet(p, d)
}

#' What share of its input each library kept at each step, as a distribution over the libraries.
yield_plot <- function(x) {
    long <- data.table::melt(copy(x[, c("amplicon", "sample_id", unname(QC_YIELD)), with = FALSE]),
                            id.vars = c("amplicon", "sample_id"),
                            variable.name = "step", value.name = "pct")
    long <- long[!is.na(pct)]
    long[, step := names(QC_YIELD)[match(as.character(step), unname(QC_YIELD))]]
    shiny::validate(shiny::need(nrow(long) > 0, "These libraries have no per-stage numbers to show."))
    # Only the steps this selection actually has: keeping the full level list would draw an empty
    # ITSxpress slot in a 16S panel, which reads as a step that kept nothing rather than a step
    # that does not exist for this marker.
    long[, step := factor(step, levels = names(QC_YIELD)[names(QC_YIELD) %in% unique(step)])]
    # The medians are per amplicon as well: a shared median would print the ITS number over the
    # 16S box, and the two markers are the one thing here that never shares a depth.
    med <- long[, .(m = median(pct, na.rm = TRUE)), by = c("amplicon", "step")]
    p <- ggplot(long, aes(step, pct, fill = step)) +
        geom_boxplot(outlier.size = 0.8) +
        geom_text(data = med, aes(x = step, y = m, label = sprintf("%.0f%%", m)),
                  vjust = -1.3, size = 3, inherit.aes = FALSE) +
        scale_fill_viridis_d(name = NULL, end = 0.85) +
        scale_y_continuous(expand = expansion(mult = c(0, 0.14))) +
        labs(x = NULL, y = "% of the input kept",
             title = "Yield per stage",
             subtitle = "One box per stage over the libraries shown; the number above it is the median") +
        qc_theme()
    qc_facet(p, x)
}

#' The libraries step 10 dropped, against the libraries it kept.
failed_plot <- function(x, log_y = FALSE) {
    d <- copy(x)[, flag := factor(fifelse(failed == 1L, "flagged", "kept"),
                                  levels = c("kept", "flagged"))]
    rd <- qc_depth_used(d)
    dr <- d[failed == 1L]
    sub <- if (nrow(dr)) {
        sprintf(paste("%d of the %d libraries shown have fewer reads than the shared depth and",
                      "carry no diversity numbers: %s"),
                nrow(dr), nrow(d), paste(sprintf("%s %s", dr$amplicon, dr$sample_id),
                                         collapse = ", "))
    } else {
        sprintf("None of the %d libraries shown fell below the shared depth", nrow(d))
    }
    p <- ggplot(d, aes(flag, reads_filtered / 1000, fill = flag)) +
        geom_boxplot() + geom_jitter(width = 0.15, size = 1.6, alpha = 0.8) +
        geom_hline(data = rd, aes(yintercept = depth / 1000, linetype = "rarefied to here"),
                   colour = "grey25", linewidth = 0.4) +
        scale_x_discrete(labels = c("kept", "excluded")) +
        scale_fill_manual(values = QC_FLAG_COLOUR, breaks = c("kept", "flagged"),
                          labels = c("kept", "excluded: below the shared depth"),
                          name = NULL, drop = FALSE) +
        scale_linetype_manual(values = c("rarefied to here" = 2), name = NULL) +
        labs(x = "library", y = if (log_y) "filtered reads (thousands, log10)" else
             "filtered reads (thousands)",
             title = "Failed libraries and the shared sequencing depth", subtitle = sub) +
        qc_theme()
    if (log_y) p <- p + scale_y_log10(breaks = 10 ^ c(-1, 0, 1, 2, 3))
    qc_facet(p, x)
}

#' Nanodrop purity of the DNA extracts, one point per field sample.
#'
#' A field sample contributes two libraries (16S and ITS) that share one extract, so the points are
#' deduplicated by library id: the reading belongs to the extract, not to the amplicon. These are
#' the extract readings the pipeline publishes in the samples table (step 02 rescaled the ones the
#' field sheet wrote at a thousand-fold scale); the PCR-product readings of the sequencing-run sheet
#' are a different pair, and most libraries have no usable one.
nanodrop_plot <- function(x, band = QC_BAND_DEFAULT, a230_min = QC_A230_DEFAULT) {
    if (length(band) != 2L || any(is.na(band))) band <- QC_BAND_DEFAULT
    if (length(a230_min) != 1L || is.na(a230_min)) a230_min <- QC_A230_DEFAULT
    d <- unique(copy(x)[!is.na(A260_A280) & !is.na(A260_A230)], by = "sample_id")
    shiny::validate(shiny::need(nrow(d) > 0, "No extract in view carries both purity readings."))
    out <- d[A260_A280 < band[1L] | A260_A280 > band[2L] | A260_A230 < a230_min]
    ggplot(d, aes(A260_A280, A260_A230)) +
        annotate("rect", xmin = band[1L], xmax = band[2L], ymin = -Inf, ymax = Inf,
                 fill = "#009E73", alpha = 0.07) +
        geom_hline(yintercept = a230_min, linetype = 2, colour = "grey25", linewidth = 0.4) +
        geom_point(aes(colour = practice, shape = sample_type, size = gDNA_concentration),
                   alpha = 0.85) +
        scale_colour_manual(values = FARM_COLOURS, name = NULL, drop = FALSE) +
        scale_shape_manual(values = c(baseline_2024 = 1, survey_2025 = 16),
                           labels = c("2024 baseline", "2025 survey"),
                           name = "sample type", drop = FALSE) +
        scale_size_area(max_size = 4, name = "gDNA (ng/\u00b5L)") +
        labs(x = "A260/280", y = "A260/230",
             title = "Laboratory QC of the DNA extracts",
             subtitle = sprintf("%d extracts; %d outside the A260/280 band, %d under the A260/230 line",
                                nrow(d), nrow(d[A260_A280 < band[1L] | A260_A280 > band[2L]]),
                                nrow(d[A260_A230 < a230_min]))) +
        qc_theme()
}

#' One row per library and flag, graded at the thresholds the tab carries.
qc_flags <- function(x, band = QC_BAND_DEFAULT, a230_min = QC_A230_DEFAULT) {
    if (length(band) != 2L || any(is.na(band))) band <- QC_BAND_DEFAULT
    if (length(a230_min) != 1L || is.na(a230_min)) a230_min <- QC_A230_DEFAULT
    d <- unique(copy(x), by = c("amplicon", "sample_id"))
    med <- d[, .(med = median(reads_filtered, na.rm = TRUE)), by = "amplicon"]
    dep <- qc_depth_used(d)[, depth := fifelse(is.finite(depth), depth, NA_real_)]
    d <- merge(merge(d, med, by = "amplicon"), dep, by = "amplicon")
    # an amplicon in view can hold nothing but excluded libraries, which leaves it without a depth
    d[, depth_lab := vapply(depth, function(v) if (is.na(v)) "the depth of the libraries kept" else
                                sprintf("the shared depth of %s", fmt_int(v)), character(1))]
    hit <- list(
        d[failed == 1L,
          .(amplicon, sample_id, severity = "error", flag = "excluded: below the shared depth",
            # rarefied_at is NA precisely for these libraries: a library that cannot supply the
            # shared depth is never rarefied, so the depth has to come from the libraries kept.
            detail = sprintf(paste("%s filtered reads, under %s for %s; a library that cannot",
                                   "supply that subsample gets no alpha or beta values"),
                             fmt_int(reads_filtered), depth_lab, amplicon))],
        d[failed == 0L & reads_filtered < QC_THIN * med,
          .(amplicon, sample_id, severity = "warning", flag = "shallow library",
            detail = sprintf(paste("%s filtered reads, under a quarter of the %s median of %s; it was",
                                   "kept, so its diversity numbers come from the shared depth like",
                                   "everyone else's - and when it is the thinnest in view, that depth is",
                                   "drawn from it"),
                             fmt_int(reads_filtered), amplicon, fmt_int(med)))],
        d[!is.na(A260_A280) & (A260_A280 < band[1L] | A260_A280 > band[2L]),
          .(amplicon, sample_id, severity = "warning", flag = "A260/280 outside the band",
            detail = sprintf("A260/280 %.3f, outside the %.2f to %.2f band", A260_A280,
                             band[1L], band[2L]))],
        d[!is.na(A260_A230) & A260_A230 < a230_min,
          .(amplicon, sample_id, severity = "warning", flag = "A260/230 below the minimum",
            detail = sprintf("A260/230 %.3f, under %.2f: something other than DNA came along",
                             A260_A230, a230_min))],
        d[is.na(A260_A280) | is.na(A260_A230),
          .(amplicon, sample_id, severity = "info", flag = "no purity reading",
            detail = "no Nanodrop pair was recorded for this extract")]
    )
    hit <- hit[!vapply(hit, function(y) is.null(y) || !nrow(y), TRUE)]
    fl <- if (length(hit)) {
        f <- rbindlist(hit, fill = TRUE)
        f[, .(flags = paste(flag, collapse = "; "),
              severity = severity[which.max(QC_SEVERITY[severity])],
              detail = paste(detail, collapse = "; ")),
           by = c("amplicon", "sample_id")]
    } else {
        # nothing raised a flag at all, which happens on a narrow filter: the columns still have to
        # be there so the merge below can fill every row with a pass
        data.table(amplicon = character(), sample_id = character(), flags = character(),
                   severity = character(), detail = character())
    }
    out <- merge(d[, .(amplicon, sample_id, sampling_date, practice = as.character(practice), raw_reads,
                       reads_filtered, pct_filtered, rarefied_at, A260_A280, A260_A230)],
                 fl, by = c("amplicon", "sample_id"), all.x = TRUE)
    out[is.na(severity), `:=`(severity = "passed", flags = "-", detail = "-")]
    out[, sev := QC_SEVERITY[severity]]
    setorder(out, -sev, amplicon, sample_id)
    out[, sev := NULL][]
}

#' The QC log of the sequencing pipeline: one row per step and amplicon.
#'
#' step_summaries is what the QIIME2 steps wrote, one very wide table in which every step fills a
#' different handful of columns. This narrows it to what a reader compares - what went in, what
#' came out, what share that is, how many ASVs survived, and what the step did - and leaves the
#' settings in the published table for anyone who wants them.
step_log <- function(amp = "both") {
    # steps 11 and up are analyses and reports, not sequencing steps: 11_ancombc2, 13_qc and
    # 14_results have their own tables (da_qiime, qc_samples, results_summary)
    where <- "step < '11'"
    params <- list()
    if (!identical(amp, "both")) {
        where <- paste(where, "AND amplicon = ?")
        params <- c(params, list(amp))
    }
    s <- sql(sprintf("SELECT * FROM step_summaries WHERE %s ORDER BY step, amplicon, direction",
                     where), if (length(params)) params else NULL)
    shiny::validate(shiny::need(nrow(s) > 0, "This run publishes no step log."))
    num <- function(r, col) {
        v <- r[[col]]
        if (is.null(v) || length(v) != 1L || is.na(v) || (is.numeric(v) && !is.finite(v))) NA_real_
        else as.numeric(v)
    }
    chr <- function(r, col) {
        v <- r[[col]]
        if (is.null(v) || length(v) != 1L) return("")
        v <- as.character(v)
        if (is.na(v) || !nzchar(v)) "" else v
    }
    rows <- lapply(seq_len(nrow(s)), function(i) {
        r <- s[i]
        st <- chr(r, "step")
        unit <- ""; rin <- NA_real_; rout <- NA_real_; pct <- NA_real_
        ain <- NA_real_; aout <- NA_real_; det <- ""
        if (st == "03_import") {
            unit <- "read pairs"
            rout <- num(r, "total_read_pairs")
            det <- sprintf("%s libraries, %s read pairs imported; %s to %s per library, mean %s",
                           fmt_int(num(r, "n_samples")), fmt_int(rout),
                           fmt_int(num(r, "min_read_pairs")), fmt_int(num(r, "max_read_pairs")),
                           fmt_int(num(r, "mean_read_pairs")))
        } else if (st == "04_trim_primers") {
            unit <- "read pairs"
            rin <- num(r, "total_before"); rout <- num(r, "total_after"); pct <- num(r, "pct_retained")
            det <- sprintf("primers %s, error rate %s%%, overlap %s nt",
                           chr(r, "mode"), chr(r, "error_rate"), chr(r, "overlap"))
        } else if (st == "04b_itsxpress") {
            unit <- "read pairs"
            rin <- num(r, "read_pairs_in"); rout <- num(r, "read_pairs_out")
            pct <- num(r, "pct_retained")
            det <- sprintf("%s region against %s, %s threads; the thinnest library kept only %s%%",
                           chr(r, "region"), chr(r, "taxa"), chr(r, "n_threads"),
                           chr(r, "min_sample_pct"))
        } else if (st == "05_trunc_len") {
            tl <- num(r, "trunc_len"); nt <- chr(r, "note")
            # The ITS rows publish a truncation length of 0 and a note explaining why: saying "the
            # forward read is truncated at 0 nt" would be a sentence about a step that did not run.
            det <- if (!is.na(tl) && tl > 0) {
                sprintf(paste("the %s read is truncated at %s nt, where the median quality is still",
                              "%s (%s reads summarised)"),
                        chr(r, "direction"), fmt_int(tl), chr(r, "quality_at_trunc_len"),
                        fmt_int(num(r, "n_subsampled")))
            } else if (nzchar(nt)) {
                sprintf("the %s read is not truncated: %s", chr(r, "direction"), nt)
            } else {
                sprintf("the %s read has no published truncation length", chr(r, "direction"))
            }
        } else if (st == "06_denoise") {
            unit <- "reads"
            rin <- num(r, "total_input"); rout <- num(r, "total_non_chimeric")
            pct <- num(r, "pct_retained"); aout <- num(r, "n_features")
            det <- sprintf("input %s; DADA2 denoising and consensus chimera removal left %s ASVs",
                           chr(r, "input"), fmt_int(aout))
        } else if (st == "07_taxonomy") {
            unit <- "reads"
            rin <- num(r, "total_reads"); rout <- rin
            ain <- num(r, "n_features"); aout <- ain
            sh <- c("to phylum" = "pct_reads_to_phylum", "to genus" = "pct_reads_to_genus",
                    "unassigned" = "pct_reads_unassigned", "non-target" = "pct_reads_non_target",
                    "mitochondria" = "pct_reads_mitochondria",
                    "chloroplast" = "pct_reads_chloroplast")
            keep <- sh[vapply(sh, function(k) !is.na(num(r, k)), TRUE)]
            det <- sprintf(paste("reference %s at confidence %s: %s. Nothing is removed here, the",
                                 "shares only say how much of the table could be named"),
                           chr(r, "reference"), chr(r, "confidence"),
                           paste(sprintf("%s %s%%", names(keep),
                                         vapply(keep, function(k) format(num(r, k)), character(1))),
                                 collapse = ", "))
        } else if (st == "08_filter") {
            unit <- "reads"
            rin <- num(r, "reads_before"); rout <- num(r, "reads_after")
            pct <- num(r, "pct_reads_kept")
            ain <- num(r, "asvs_before"); aout <- num(r, "asvs_after")
            by <- list(unassigned = c("asvs_unassigned", "reads_unassigned"),
                       eukaryota = c("asvs_eukaryota", "reads_eukaryota"),
                       mitochondria = c("asvs_mitochondria", "reads_mitochondria"),
                       chloroplast = c("asvs_chloroplast", "reads_chloroplast"),
                       "non-fungal" = c("asvs_non_fungal", "reads_non_fungal"))
            have <- names(by)[vapply(by, function(k) !is.na(num(r, k[2])) && num(r, k[2]) > 0,
                                     TRUE)]
            det <- if (length(have)) {
                paste0(paste(sprintf("%s: %s ASVs / %s reads", have,
                                     vapply(have, function(k) fmt_int(num(r, by[[k]][1])),
                                            character(1)),
                                     vapply(have, function(k) fmt_int(num(r, by[[k]][2])),
                                            character(1))),
                             collapse = "; "),
                       " - all of it out of the table before the shared depth was set")
            } else {
                "the filter published no per-category counts"
            }
        } else if (st == "09_phylogeny") {
            ain <- num(r, "n_asvs_table"); aout <- num(r, "n_tips")
            det <- sprintf(paste("%s ASVs -> %s tips; alignment %s nt, %s%% of the columns kept",
                                 "after masking"),
                           fmt_int(ain), fmt_int(aout), fmt_int(num(r, "alignment_length")),
                           chr(r, "pct_columns_kept"))
        } else if (st == "10_diversity") {
            unit <- "reads"
            dropped <- chr(r, "samples_dropped")
            det <- sprintf(paste("rarefied to %s reads per library (advised %s, setting %s);",
                                 "median library %s, thinnest library kept %s, %s libraries",
                                 "rarefied%s"),
                           fmt_int(num(r, "sampling_depth")), fmt_int(num(r, "advised_depth")),
                           chr(r, "depth_setting"), fmt_int(num(r, "median_sample_reads")),
                           fmt_int(num(r, "min_sample_reads")), chr(r, "n_samples_rarefied"),
                           if (nzchar(dropped)) paste0("; dropped: ", gsub(";", ", ", dropped))
                           else "")
        }
        data.table(step = st, amplicon = chr(r, "amplicon"), reads_are = unit, reads_in = rin,
                   reads_out = rout, pct_reads_kept = pct, asvs_in = ain, asvs_out = aout,
                   detail = det)
    })
    out <- rbindlist(rows, fill = TRUE)
    lab <- function(s) {
        l <- QC_STEP_LABELS[[s]]
        if (is.null(l)) gsub("_", " ", s) else l
    }
    out[, step := vapply(step, lab, character(1))]
    lv <- unname(QC_STEP_LABELS[QC_STEPS])
    out[, step := factor(step, levels = c(lv, sort(setdiff(unique(step), lv))))]
    out[]
}

#' The handful of numbers a reader wants before reading any of the figures.
qc_metrics <- function(x, band = QC_BAND_DEFAULT, a230_min = QC_A230_DEFAULT) {
    f <- qc_flags(x, band, a230_min)
    rd <- qc_depth_used(x)
    dr <- x[failed == 1L]
    sev <- f[severity != "passed"]
    list(
        list(label = "Libraries in view", value = fmt_int(nrow(x)),
             sub = sprintf("%s field samples over %s plot x date units",
                           fmt_int(uniqueN(x$sample_id)), fmt_int(uniqueN(x$plot_date_unit)))),
        list(label = "Reads imported", value = sprintf("%.1f M", sum(x$raw_reads, na.rm = TRUE) / 1e6),
             sub = sprintf("%s left after the filters",
                           fmt_int(sum(x$reads_filtered, na.rm = TRUE)))),
        list(label = "Median library depth", value = fmt_int(median(x$reads_filtered, na.rm = TRUE)),
             sub = paste("rarefied to:",
                         paste(sprintf("%s %s", rd$amplicon, fmt_int(rd$depth)), collapse = " / "))),
        list(label = "Excluded, too few reads", value = fmt_int(nrow(dr)),
             sub = if (nrow(dr)) paste("which:",
                                       paste(sprintf("%s %s", dr$amplicon, dr$sample_id),
                                             collapse = ", "))
                   else "none fell below the shared depth"),
        list(label = "QC flags raised", value = fmt_int(nrow(sev)),
             sub = sprintf("%s of %s libraries; %d error, %d warning, %d info",
                           fmt_int(nrow(sev)), fmt_int(nrow(f)),
                           nrow(sev[severity == "error"]), nrow(sev[severity == "warning"]),
                           nrow(sev[severity == "info"])))
    )
}

# ---- Alpha diversity -------------------------------------------------------------------
# The dashboard's copy of pipeline/10_alpha.R: within-library diversity per group, the step 10
# Kruskal-Wallis tests behind the group differences, and the rarefaction curves that say whether
# the shared depth was enough to compare richness at all. pipeline/ keeps its static set for the
# manuscript; these read the same published tables (samples, alpha_tests, scope_metrics,
# rarefaction) and let the reader pick the amplicon, the metrics, the grouping and the dates
# instead of opening one PNG per combination.
#
# The colour rule carries over: the farming practices are the blue and green of every other figure, the
# sampling dates are the grey-amber-magenta of pipeline/plots_theme.R, and the red-yellow-green of
# the p-value heatmap belongs to that heatmap alone - green there is a high p, not regenerative.

# The grouping variables the published tests cover, plus block, which the alpha figures draw but
# step 10 never tested (so its panel simply carries no p-values).
ALPHA_VARS <- c("farming practice" = "farming_practices", "sampling date" = "sampling_date",
                "covered crop" = "covered_crop", "block" = "block")
ALPHA_RARE_VARS <- c("sampling date" = "sampling_date", "farming practice" = "farming_practices")
# The pipeline's own date palette; a date outside it gets a colour from a ramp rather than grey, so
# a new sampling season cannot silently turn into a "missing" group.
ALPHA_DATE_COLOURS <- c(`2024-08-05` = "#8a8f94", `2025-04-09` = "#e69f00",
                        `2025-08-20` = "#cc79a7")

#' Which of the four published metrics a selection asks for. The dashboard asks in labels (the
#' checkbox group shows "Shannon"), a caller may also pass the column names, so both work.
alpha_cols <- function(metrics) {
    m <- as.character(metrics)
    hit <- names(ALPHA_METRICS) %in% m
    if (!any(hit)) hit <- unname(ALPHA_METRICS) %in% m
    unname(ALPHA_METRICS)[hit]
}

#' The label a metric or a grouping variable is shown under.
alpha_metric_lab <- function(x) names(ALPHA_METRICS)[match(as.character(x), unname(ALPHA_METRICS))]
alpha_var_lab <- function(x) {
    l <- names(ALPHA_VARS)[match(as.character(x), unname(ALPHA_VARS))]
    ifelse(is.na(l), gsub("_", " ", as.character(x)), l)
}

#' p formatted for a reader: three decimals, or below the smallest one that can be printed.
alpha_p_lab <- function(p) ifelse(is.na(p), "-", ifelse(p < 0.001, "<0.001", sprintf("%.3f", p)))

#' The colours for a set of sampling-date groups.
alpha_date_values <- function(lv) {
    out <- ALPHA_DATE_COLOURS[intersect(lv, names(ALPHA_DATE_COLOURS))]
    miss <- setdiff(lv, names(ALPHA_DATE_COLOURS))
    if (length(miss))
        out <- c(out, stats::setNames(grDevices::rainbow(length(miss), s = 0.55, v = 0.85), miss))
    out
}

#' The fill (or colour) scale a grouping variable deserves: the practice keeps the dashboard's blue and
#' green, the dates keep the pipeline's palette, anything else gets a hue scale of its own.
alpha_scale <- function(var, aesthetic = "fill", lv = character(), ...) {
    ae <- if (identical(aesthetic, "colour")) "colour" else "fill"
    if (identical(var, "farming_practices")) {
        sc <- if (ae == "colour") scale_colour_manual else scale_fill_manual
        sc(values = FARM_COLOURS, na.value = "#b0b7bd", drop = FALSE, ...)
    } else if (identical(var, "sampling_date")) {
        sc <- if (ae == "colour") scale_colour_manual else scale_fill_manual
        sc(values = alpha_date_values(lv), na.value = "grey70", drop = FALSE, ...)
    } else if (ae == "colour") {
        scale_colour_hue(...)
    } else {
        scale_fill_hue(...)
    }
}

#' The libraries of one amplicon in long form: one row per library and metric, with the columns the
#' grouping variables and the date filter work on. Metrics a library does not publish drop their
#' row, which is how the two libraries step 10 excluded and the ITS Faith's PD (never computed)
#' leave the figures without anybody having to name them.
alpha_rows <- function(amp = "16S", metrics = unname(ALPHA_METRICS), cohort = NULL) {
    cols <- alpha_cols(metrics)
    shiny::validate(shiny::need(length(cols) > 0, "Pick at least one diversity metric."))
    where <- "amplicon = ?"
    params <- list(amp)
    x <- sql(sprintf(paste0("SELECT sample_id, sampling_date, year, farming_practices, covered_crop,",
                            " block, %s FROM samples WHERE %s ORDER BY sampling_date, sample_id"),
                     paste(cols, collapse = ", "), where), params)
    if (!is.null(cohort) && nrow(cohort))
        x <- x[sample_id %in% cohort$sample_id]
    shiny::validate(shiny::need(nrow(x) > 0, "No libraries match this selection."))
    x[, practice := farm_practice(farming_practices)]
    # the metrics are a mix of integer and double: coerce so melt cannot silently make them all one
    x[, (cols) := lapply(.SD, as.numeric), .SDcols = cols]
    long <- data.table::melt(
        x, id.vars = c("sample_id", "sampling_date", "year", "practice", "farming_practices",
                       "covered_crop", "block"),
        measure.vars = cols, variable.name = "metric", value.name = "value")
    long <- long[!is.na(value)]
    lv <- alpha_metric_lab(cols)
    long[, metric := factor(lv[match(as.character(metric), cols)], levels = lv)]
    shiny::validate(shiny::need(
        nrow(long) > 0,
        paste0("Nothing to draw - ", amp, " has no value for the metrics selected.",
               if (identical(amp, "ITS")) " ITS carries no Faith's PD,",
               " and a library excluded for too few reads carries no alpha metrics at all.",
               " Pick at least one metric these libraries have.")))
    long[]
}

#' The shared sequencing depth of an amplicon (samples.rarefied_at), used to mark where the
#' rarefaction curves were actually read.
alpha_depth_used <- function(amp) {
    d <- sql("SELECT max(rarefied_at) AS depth FROM samples WHERE amplicon = ?", list(amp))$depth
    if (length(d) != 1L || is.na(d)) NULL else d
}

#' Alpha diversity per group, one free-scaled panel per metric: the figure family that carries
#' alpha_farming_practices_16S.png and its eleven siblings.
alpha_box_plot <- function(x, amp = "16S", var = "farming_practices", points = TRUE) {
    g <- if (identical(var, "farming_practices")) "practice" else var
    shiny::validate(shiny::need(g %in% names(x), "That grouping is not published for these libraries."))
    d <- copy(x)[, grp := as.character(get(g))]
    d[is.na(grp) | !nzchar(grp), grp := "none (2024 baseline)"]
    lv <- if (identical(var, "farming_practices")) FARM_LEVELS else sort(unique(d$grp))
    # wherever a group came from, the 2024 baseline is the odd one out: keep it at the end
    if ("none (2024 baseline)" %in% lv)
        lv <- c(setdiff(lv, "none (2024 baseline)"), "none (2024 baseline)")
    d <- d[!is.na(value)]
    d[, grp := factor(grp, levels = intersect(lv, unique(grp)))]
    shiny::validate(shiny::need(nrow(d) > 0, "No library in view has a value for this grouping."))
    p <- ggplot(d, aes(grp, value, fill = grp)) +
        geom_boxplot(outlier.shape = NA, alpha = 0.75)
    if (points) p <- p + geom_jitter(width = 0.15, size = 1.5, alpha = 0.8)
    p + facet_wrap(~ metric, scales = "free_y", ncol = 2) +
        alpha_scale(var, "fill", lv = levels(d$grp), guide = "none") +
        labs(x = NULL, y = "value per library",
             title = sprintf("Alpha diversity by %s - %s", alpha_var_lab(var), amp),
             subtitle = sprintf("%s libraries; the tests behind the panels are under the figure",
                                uniqueN(d$sample_id))) +
        qc_theme()
}

#' The published tests of one grouping: the Kruskal-Wallis result per metric, as one short line. The
#' words that say what a p-value may carry live under the figure (inst/server.R), where they can wrap.
alpha_p_note <- function(amp, var, metrics = NULL) {
    t <- sql(paste0("SELECT variable, metric, kruskal_H, p_value, n_samples, n_groups",
                    " FROM alpha_tests WHERE amplicon = ?"), list(amp))
    if (!nrow(t)) return(sprintf("No alpha tests are published for %s.", amp))
    t <- t[variable == var]
    if (!nrow(t)) return(sprintf("No test is published for %s - the panels show the spread only.",
                                 alpha_var_lab(var)))
    t[, lab := alpha_metric_lab(metric)]
    if (length(metrics)) t <- t[lab %in% metrics]
    if (!nrow(t)) return("No test is published for the metrics selected.")
    paste0("Kruskal-Wallis - ",
           paste(sprintf("%s: H %.2f, p %s", t$lab, t$kruskal_H, alpha_p_lab(t$p_value)),
                 collapse = "  |  "),
           sprintf(" (n = %d libraries, %d groups)", t$n_samples[1], t$n_groups[1]))
}

#' The published alpha tests as a table: what the boxes and error bars are backed by, with the
#' caveat the pipeline carries on every row.
alpha_tests_table <- function(amp = "16S") {
    t <- sql(paste0("SELECT variable, metric, n_samples, n_groups, kruskal_H, p_value, test, unit,",
                    " caveat FROM alpha_tests WHERE amplicon = ? ORDER BY variable, metric"), list(amp))
    shiny::validate(shiny::need(nrow(t) > 0,
                                sprintf("This run publishes no alpha tests for %s.", amp)))
    t[, variable := alpha_var_lab(variable)]
    t[, metric := alpha_metric_lab(metric)]
    t[, test := gsub("_", " ", test)]
    t[]
}

#' Every published p-value of one amplicon over metric x grouping variable.
alpha_heat_plot <- function(amp = "16S") {
    h <- sql(paste0("SELECT variable, metric, p_value FROM alpha_tests WHERE amplicon = ?"),
             list(amp))
    shiny::validate(shiny::need(nrow(h) > 0,
                                sprintf("This run publishes no alpha tests for %s.", amp)))
    # rev() so the first variable and the first metric land at the top of the tile plot
    lv_var <- alpha_var_lab(unname(ALPHA_VARS))
    lv_var <- rev(lv_var[unname(ALPHA_VARS) %in% unique(h$variable)])
    h[, variable := factor(alpha_var_lab(variable), levels = lv_var)]
    lv_met <- rev(names(ALPHA_METRICS)[unname(ALPHA_METRICS) %in% unique(h$metric)])
    h[, metric := factor(alpha_metric_lab(metric), levels = lv_met)]
    h[, lab := alpha_p_lab(p_value)]
    ggplot(h, aes(variable, metric, fill = p_value)) +
        geom_tile(colour = "white") + geom_text(aes(label = lab), size = 3.2) +
        scale_fill_distiller(palette = "RdYlGn", limits = c(0, 1), name = "p") +
        labs(x = "grouped by", y = NULL,
             title = sprintf("Alpha test p-values - %s", amp),
             subtitle = "Each square asks: do these groups differ on this metric? (Kruskal-Wallis, uncorrected)") +
        qc_theme() + theme(legend.position = "right")
}

#' Mean with a 95% interval per date x farming cell, from the published scope_metrics: error bars
#' instead of boxes, for the cells the farming contrast is actually argued from.
alpha_ci_plot <- function(amp = "16S", metrics = unname(ALPHA_METRICS), cohort = NULL) {
    cols <- alpha_cols(metrics)
    shiny::validate(shiny::need(length(cols) > 0, "Pick at least one diversity metric."))
    d <- sql(sprintf(paste0("SELECT scope_id, metric, n, mean, ci_low, ci_high FROM scope_metrics",
                            " WHERE amplicon = ? AND scope = 'date_farming' AND metric IN (%s)"),
                     paste(rep("?", length(cols)), collapse = ", ")),
               c(list(amp), as.list(cols)))
    # the cells are published for the whole design; the selection picks which dates x practices show
    if (!is.null(cohort) && nrow(cohort))
        d <- d[substr(scope_id, 1L, 10L) %in% unique(cohort$sampling_date) &
               farm_practice(sub(".* \\| ", "", scope_id)) %in% unique(cohort$practice)]
    shiny::validate(shiny::need(nrow(d) > 0,
                                "No published date x farming cell matches the dates and practices of the cores in view."))
    d[, practice := farm_practice(sub(".* \\| ", "", scope_id))]
    d[, date := substr(scope_id, 1L, 10L)]
    lv_met <- alpha_metric_lab(cols)
    d[, metric := factor(alpha_metric_lab(metric),
                         levels = lv_met[lv_met %in% alpha_metric_lab(d$metric)])]
    setorder(d, date, practice)
    d[, cell := factor(scope_id, levels = unique(scope_id))]
    ggplot(d, aes(cell, mean, colour = practice, group = practice)) +
        geom_pointrange(aes(ymin = ci_low, ymax = ci_high),
                        position = position_dodge(width = 0.2), linewidth = 0.9) +
        geom_text(aes(y = ci_high, label = sprintf(" n%d", n)), hjust = 0, vjust = 1.1,
                  size = 2.5, position = position_dodge(width = 0.2)) +
        facet_wrap(~ metric, scales = "free_y", ncol = 2) +
        alpha_scale("farming_practices", "colour", guide = "none") +
        scale_y_continuous(expand = expansion(mult = c(0, 0.12))) +
        labs(x = "date | farming practice", y = "mean with a 95% interval",
             title = sprintf("Alpha diversity per date and farming practice - %s", amp),
             subtitle = "one point per published date x practice cell; n and interval are the published values for the whole design") +
        qc_theme()
}

#' Rarefaction curves: mean over the iterations step 10 drew, per depth and group, with one standard
#' deviation of those iterations as the band.
alpha_rare_plot <- function(amp = "16S", metrics = unname(ALPHA_METRICS), var = "sampling_date",
                           band = TRUE, cohort = NULL) {
    cols <- alpha_cols(metrics)
    shiny::validate(shiny::need(length(cols) > 0, "Pick at least one diversity metric."))
    where <- "amplicon = ? AND metric IN (%s)"
    params <- c(list(amp), as.list(cols))
    where <- sprintf(where, paste(rep("?", length(cols)), collapse = ", "))
    r <- sql(sprintf(paste0("SELECT sample_id, metric, depth, value, ", var, " AS grp, iter",
                            " FROM rarefaction WHERE %s"), where), params)
    # the query is amplicon-scoped already, so the id alone is the right key here
    if (!is.null(cohort) && nrow(cohort))
        r <- r[sample_id %in% cohort$sample_id]
    shiny::validate(shiny::need(nrow(r) > 0, "No rarefaction draws are published for this selection."))
    if (identical(var, "farming_practices")) {
        r <- r[nzchar(grp)]
        r[, grp := as.character(farm_practice(grp))]
        r[, grp := factor(grp, levels = intersect(FARM_LEVELS, unique(grp)))]
    } else {
        r[, grp := factor(grp)]
    }
    agg <- r[, .(mean = mean(value), sd = sd(value)), by = c("metric", "depth", "grp")]
    agg[is.na(sd), sd := 0]
    # one standard deviation here is over the libraries and the iterations of a group at that depth,
    # which is what the pipeline's own bands are; the iteration count is only quoted in the subtitle
    it <- uniqueN(r$iter)
    agg[, metric := factor(alpha_metric_lab(metric), levels = unique(alpha_metric_lab(metric)))]
    p <- ggplot(agg, aes(depth, mean, colour = grp, group = interaction(grp, metric)))
    if (band) p <- p + geom_ribbon(aes(ymin = mean - sd, ymax = mean + sd, fill = grp),
                                   alpha = 0.15, colour = NA)
    dp <- alpha_depth_used(amp)
    p <- p + geom_line(linewidth = 0.9) +
        facet_wrap(~ metric, scales = "free_y", ncol = 2) +
        alpha_scale(var, "colour", lv = levels(agg$grp)) +
        (if (band) alpha_scale(var, "fill", lv = levels(agg$grp), guide = "none") else NULL) +
        labs(x = "reads subsampled per library", y = NULL,
             colour = if (identical(var, "farming_practices")) NULL else alpha_var_lab(var),
             fill = NULL,
             title = sprintf("Rarefaction curves by %s - %s", alpha_var_lab(var), amp),
             subtitle = sprintf(
                 "How complete the picture is at a given depth: the average of %d repeated subsamples%s",
                 it, if (band) "; the band is one SD between them" else "")) +
        qc_theme()
    if (!is.null(dp)) {
        p <- p + geom_vline(xintercept = dp, linetype = 2, colour = "grey25", linewidth = 0.4) +
            labs(caption = sprintf("dashed line: the shared depth every metric is computed at, %s reads",
                                   fmt_int(dp)))
    }
    p + theme(legend.position = if (identical(var, "farming_practices")) "none" else "right")
}

#' Richness against Shannon, per library, faceted by covered crop: more features does not mean more
#' evenness, and the facets give the same libraries a second angle.
alpha_scatter_plot <- function(amp = "16S", cohort = NULL) {
    where <- "amplicon = ? AND shannon IS NOT NULL AND observed_features IS NOT NULL"
    params <- list(amp)
    d <- sql(sprintf(paste0("SELECT sample_id, sampling_date, farming_practices, covered_crop,",
                            " observed_features, shannon FROM samples WHERE %s"), where), params)
    if (!is.null(cohort) && nrow(cohort))
        d <- d[sample_id %in% cohort$sample_id]
    shiny::validate(shiny::need(nrow(d) > 0, "No library in view carries both metrics."))
    d[, practice := farm_practice(farming_practices)]
    d[, crop := fifelse(is.na(covered_crop) | !nzchar(covered_crop), "no crop (2024 baseline)",
                        covered_crop)]
    ggplot(d, aes(observed_features, shannon, colour = practice)) +
        geom_point(size = 2.4, alpha = 0.85) +
        geom_smooth(method = "lm", formula = "y ~ x", se = FALSE, linetype = 2,
                    colour = "grey40", linewidth = 0.6) +
        facet_wrap(~ crop, ncol = 3, scales = "free") +
        scale_colour_manual(values = FARM_COLOURS, name = "farming practice", drop = FALSE) +
        labs(x = "observed features (ASVs)", y = "Shannon",
             title = sprintf("Richness against Shannon - %s", amp),
             subtitle = sprintf("%s libraries; inside one crop the two lie close to a line",
                                nrow(d))) +
        qc_theme()
}

#' The one figure that puts both amplicons in one picture - deliberately not filtered by amplicon,
#' because its whole point is the comparison. A panel per amplicon, the farming practices side by side
#' within it, so practices are compared inside an amplicon and never across the dividing line.
alpha_cross_plot <- function(cohort = NULL) {
    d <- sql("SELECT amplicon, sample_id, farming_practices, shannon FROM samples WHERE shannon IS NOT NULL")
    if (!is.null(cohort) && nrow(cohort))
        d <- d[paste(amplicon, sample_id) %in% cohort_key(cohort)]
    shiny::validate(shiny::need(nrow(d) > 0, "No libraries carry a Shannon value in this selection."))
    d[, practice := farm_practice(farming_practices)]
    ggplot(d, aes(practice, shannon, fill = practice)) +
        geom_boxplot(outlier.shape = NA, alpha = 0.7) +
        geom_jitter(aes(colour = practice), width = 0.13, size = 1, alpha = 0.55) +
        facet_wrap(~ amplicon, ncol = 2) +
        scale_fill_manual(values = FARM_COLOURS, name = NULL, drop = FALSE, na.value = "#b0b7bd",
                          guide = "none") +
        scale_colour_manual(values = FARM_COLOURS, guide = "none", drop = FALSE) +
        labs(x = NULL, y = "Shannon (rarefied)",
             title = "Bacterial and fungal diversity side by side",
             subtitle = sprintf("%d libraries; a panel per amplicon, the practices side by side; the amplicon choice above does not apply", nrow(d))) +
        qc_theme()
}

# ---- Taxonomy -------------------------------------------------------------------------------
# The dashboard's copy of pipeline/30_taxonomy.R: what is in the libraries, at the rank a reader
# picks, how evenly it is spread over them, and how deep the names actually reach. pipeline/ keeps
# its static PNG set for the manuscript and its figure audit; these rebuild the same figures from
# the published tables (taxa, taxa_abundance, samples) so the reader can put one amplicon, one rank,
# one practice or one sampling date in the picture instead of opening one PNG per combination.
#
# The colour rule carries over from pipeline/plots_theme.R: the farming practices are the blue and green
# every other figure here uses, and the taxon palette and the YlGnBu read-share ramp belong to their
# own legends and say nothing about farming. What must not change from bar to bar is what a colour
# means, which is why the taxa a figure names are picked over the whole figure and not per bar.

# Ranks the composition figures draw, finest first. Species is deliberately absent: SILVA names no
# 16S taxon below genus, so the published 16S species rows only mirror genus, and the species figure
# below is ITS-only for the same reason.
TX_RANKS <- c("genus", "family", "order", "class", "phylum")
# Rank order for the figures that show the whole ladder rather than one rank of it.
TX_RANK_LEVELS <- c("kingdom", "phylum", "class", "order", "family", "genus", "species")
TX_TOPN <- 12L          # taxa kept by name before the rest is lumped as 'other'
TX_HEAT_K <- 30L        # genera drawn as heatmap rows
TX_LABEL_N <- 12L       # genera labelled in the prevalence figure
TX_SPECIES_N <- 20L     # species bars in the ITS figure
TX_OTHER <- "grey78"    # the lumped band, see taxon_fill()

#' Capitalise the first character of a rank name, for a title built from a column value.
cap_first <- function(x) sub("^.", toupper(substring(x, 1, 1)), x)

#' Plural of a rank name, for the same reason: the figures say "12 genera", not "12 genuss".
rank_plural <- function(x) {
    switch(as.character(x), genus = "genera", family = "families", species = "species",
           paste0(x, "s"))
}

#' A discrete fill scale that cannot run out of colours (pipeline::scale_fill_taxon).
#'
#' Brewer palettes stop at 8 to 12 classes and a stacked community plot easily has more genera than
#' that, so the ramp is interpolated to the number of keys. The last level is the lumped 'other'
#' band and gets flat grey: the darkest colour of the ramp should not go to the band that says least.
#' `other = NULL` drops that rule for scales with no lumped band (the family colours of the species
#' figure), where every level is a taxon like any other.
taxon_fill <- function(palette = "Spectral", keys = 2, other = TX_OTHER, ...) {
    ggplot2::discrete_scale(
        aesthetics = "fill",
        palette = function(n) {
            mc <- RColorBrewer::brewer.pal.info[palette, "maxcolors"]
            named <- if (is.null(other)) n else max(n - 1L, 1L)
            ramp <- rev(grDevices::colorRampPalette(
                RColorBrewer::brewer.pal(max(min(named, mc), 3L), palette))(named))
            if (is.null(other)) ramp else c(ramp, other)
        },
        guide = ggplot2::guide_legend(nrow = keys), ...)
}

#' Add a sampling-date filter to a WHERE clause; "" is what the inputs send for "no date filter".
#' The n most abundant taxa keep their name, the rest is summed into one 'other' row per bar.
#'
#' A port of 30_taxonomy.R::top_other(). `by` is what one bar of the figure is, `pick_by` chooses
#' which taxa keep their name: picking per bar would find the twelve most abundant genus twelve
#' times in a per-library table and give a reader twelve colours for one taxon, so composition
#' figures pick over the whole figure (pick_by = character(0)) and collapse the lumped rows per bar.
#' Level order is abundance order with 'other' last, because the palette is keyed on it, the stack
#' reads bottom-up by abundance, and 'other' then sits on top of every bar instead of cutting
#' through it. The pipeline version carries any extra columns along with first()/min()/max(); this
#' one is called with only the columns the figures need.
tx_top_other <- function(d, n = TX_TOPN, by = "sample_id", pick_by = by) {
    d <- copy(d); by <- by %||% character(0); pick_by <- pick_by %||% character(0)
    if (!length(pick_by)) { pick_by <- ".whole_figure"; d[, (pick_by) := 1L] }
    rowkey <- function(x) do.call(paste, c(unname(as.list(x)), sep = "||"))   # always >= 2 columns
    sel <- if ("reads" %in% names(d)) "reads" else "pct"
    top <- d[, .(v = sum(.SD[[1L]], na.rm = TRUE)), by = c(pick_by, "taxon"), .SDcols = sel][
              order(-v), .(taxon = head(taxon, n)), by = pick_by]
    keep <- rowkey(top[, c(pick_by, "taxon"), with = FALSE])
    d[, taxon := fifelse(rowkey(cbind(d[, pick_by, with = FALSE], taxon = d$taxon)) %in% keep,
                         taxon, "other")]
    num <- intersect(c("reads", "pct"), names(d))
    out <- d[, lapply(.SD, sum), by = c(by, "taxon"), .SDcols = num]
    if (".whole_figure" %in% names(out)) out[, (".whole_figure") := NULL]
    lv <- out[taxon != "other", .(r = sum(.SD[[1L]], na.rm = TRUE)), by = "taxon",
              .SDcols = if ("reads" %in% names(out)) "reads" else "pct"][order(-r)]$taxon
    out[, taxon := factor(taxon, levels = c(lv, "other"))]
    out[]
}

#' The share of the reads in scope that the taxa a figure names actually carry. Naming twelve
#' genera and leaving 60% of the reads in 'other' is a different claim from naming twelve that are
#' nearly everything, so the figure has to say which it is.
tx_top_share <- function(d) {
    x <- d[!is.na(reads)]
    if (!nrow(x) || !sum(x$reads)) return(NA_real_)
    100 * sum(x[taxon != "other"]$reads) / sum(x$reads)
}

tx_top_cover <- function(d) {
    x <- d[!is.na(reads)]
    if (!nrow(x) || !sum(x$reads)) return("")
    named <- x[taxon != "other"]
    share <- 100 * sum(named$reads) / sum(x$reads)
    if (!x[, any(taxon == "other")])
        return(sprintf("All %d groups here are named, so the stacks carry 100%% of the reads and there is no 'other' band.",
                       uniqueN(named$taxon)))
    sprintf("The %d groups named here carry %.1f%% of the reads in this picture; the rest sits in one 'other' band per bar, so a wide 'other' is the long tail of the community and not a missing measurement.",
            uniqueN(named$taxon), share)
}

#' The libraries a taxonomy figure draws, with the practice as a factor and the bars' own order.
#'
#' The order is the field's: sampling date, then practice, then library id. The figures draw it reversed
#' so the first libraries land on the left, which is what the pipeline's PNGs do and what makes the
#' two sets comparable tile for tile.
tx_samples <- function(amp = "16S", cohort = NULL) {
    x <- sql(paste0("SELECT sample_id, sampling_date, year, farming_practices,",
                    " covered_crop, block, n_genera_observed, top_genus, top_genus_pct",
                    " FROM samples WHERE amplicon = ? ORDER BY sampling_date, farming_practices,",
                    " sample_id"), list(amp))
    # the query is amplicon-scoped already, so the id alone is the right key here
    if (!is.null(cohort) && nrow(cohort))
        x <- x[sample_id %in% cohort$sample_id]
    shiny::validate(shiny::need(nrow(x) > 0, "No libraries match this selection."))
    x[, practice := factor(as.character(farm_practice(farming_practices)), levels = FARM_LEVELS)]
    x[is.na(covered_crop) | !nzchar(covered_crop), covered_crop := "no crop (2024 baseline)"]
    x[]
}

#' The rows behind a composition figure: the published abundance table lumped to the top taxa, with
#' the library metadata (scope "sample") or the group label (a pooled scope) joined on, plus the
#' coverage sentence for the line under the figure.
tx_stack_data <- function(amp = "16S", rank = "genus", top = TX_TOPN, cohort = NULL,
                          scope = "sample") {
    shiny::validate(shiny::need(rank %in% TX_RANKS,
                                sprintf("%s is not published as a composition rank.", rank)))
    a <- sql(paste0("SELECT scope_id, taxon, reads, pct FROM taxa_abundance",
                    " WHERE amplicon = ? AND rank = ? AND scope = ?"), list(amp, rank, scope))
    shiny::validate(shiny::need(nrow(a) > 0,
                                sprintf("%s publishes no %s abundance table.", amp, rank)))
    if (identical(scope, "sample")) {
        sm <- tx_samples(amp, cohort)
        a[, sample_id := scope_id]
        a <- a[sample_id %in% sm$sample_id]
        shiny::validate(shiny::need(nrow(a) > 0, "No library in view has a published composition."))
        a <- tx_top_other(a, n = top, by = "sample_id", pick_by = character(0))
        cov <- tx_top_cover(a)
        a <- merge(a, sm[, .(sample_id, practice, sampling_date, covered_crop, block)],
                   by = "sample_id", all = FALSE)
        a <- a[data.table(sample_id = rev(sm$sample_id), k = seq_len(nrow(sm))), on = "sample_id"][
              order(k)][, k := NULL]
    } else {
        a <- tx_top_other(a, n = top, by = "scope_id", pick_by = character(0))
        cov <- tx_top_cover(a)
        a <- a[order(scope_id, -reads)]
        a[, scope_id := factor(scope_id, levels = unique(scope_id))]
    }
    list(d = a, cover = cov)
}

tx_named <- function(d) uniqueN(d[taxon != "other"]$taxon)

#' Composition per library as stacked bars, one strip per farming practice: the figure that carries
#' stack_genus_per_sample_16S.png and its four siblings (rank and top-N are inputs here).
tx_stack_plot <- function(amp = "16S", rank = "genus", top = TX_TOPN, cohort = NULL) {
    g <- tx_stack_data(amp, rank, top, cohort)
    d <- g$d
    ggplot(d, aes(sample_id, pct, fill = taxon)) +
        geom_col(width = 0.9, colour = NA) +
        facet_wrap(~ practice, ncol = 1, scales = "free_x") +
        labs(x = NULL, y = "% of the library's reads", fill = rank,
             title = sprintf("%s composition per library - %s", cap_first(rank), amp),
             subtitle = sprintf("%d libraries; the %d most abundant %ss keep a colour of their own, the rest sits in one 'other' band",
                                uniqueN(d$sample_id), tx_named(d), rank_plural(rank))) +
        taxon_fill("Spectral", keys = 2) +
        qc_theme(9) +
        theme(axis.text.x = element_text(angle = 90, hjust = 1, vjust = 0.5, size = 5),
              legend.box.just = "left", panel.grid.major.x = element_blank())
}

#' The line under the per-library figure: how much of the selection the named taxa carry, and the
#' one thing a reader has to know about a filtered composition figure - the taxa that keep their
#' name are picked over what is in view, so changing the filter can recolour a band.
tx_stack_note <- function(amp = "16S", rank = "genus", top = TX_TOPN, cohort = NULL) {
    g <- tx_stack_data(amp, rank, top, cohort)
    d <- g$d
    paste(sprintf("Stacks of %d libraries at %s level: %s. ", uniqueN(d$sample_id), rank, g$cover),
          "The taxa that keep their name are the most abundant of the libraries in view, so a wider",
          "top-N list, another practice or one date removed can move a band from 'other' into a named",
          "colour; within one view a colour is always the same taxon. A label ending in '(indet.)'",
          "is a genus the reference could not resolve, standing in for the family above it. Bars keep",
          "the field's own order (date, then practice), and each strip draws only its own libraries, so a",
          "strip with four baseline libraries has wider bars than a practice with twenty - the height of",
          "a band, not its width, is the comparison.")
}

#' The top genera over the libraries as a heatmap: heatmap_top30_*.png, with the number of rows and
#' the libraries in view as inputs.
tx_heat_plot <- function(amp = "16S", rank = "genus", top = TX_HEAT_K, cohort = NULL) {
    sm <- tx_samples(amp, cohort)
    tx <- sql(paste0("SELECT taxon, total_reads FROM taxa WHERE amplicon = ? AND rank = ?"),
              list(amp, rank))
    tops <- head(tx[order(-total_reads)], top)
    d <- sql(paste0("SELECT scope_id AS sample_id, taxon, pct FROM taxa_abundance",
                    " WHERE amplicon = ? AND rank = ? AND scope = 'sample'"), list(amp, rank))
    d <- d[sample_id %in% sm$sample_id & taxon %in% tops$taxon]
    shiny::validate(shiny::need(nrow(d) > 0, "No tile in view carries one of these taxa."))
    d <- merge(d, sm[, .(sample_id, practice)], by = "sample_id")
    # rev() on both axes: the most abundant genus and the oldest library land top-left, as in the
    # pipeline figure, so the two can be read side by side.
    d[, sample_id := factor(sample_id, levels = rev(sm$sample_id))]
    d[, taxon := factor(taxon, levels = rev(tops$taxon))]
    ggplot(d, aes(sample_id, taxon, fill = pct)) +
        geom_tile() +
        facet_wrap(~ practice, ncol = 1, scales = "free_x") +
        scale_fill_distiller(palette = "YlGnBu", trans = "log1p", name = "% reads") +
        labs(x = NULL, y = NULL,
             title = sprintf("%d most abundant %ss over the libraries - %s",
                             uniqueN(d$taxon), rank_plural(rank), amp),
             subtitle = sprintf("%d libraries; a blank tile means the %s had no read in that library, which is a statement about depth, not about the soil",
                                uniqueN(d$sample_id), rank)) +
        qc_theme(8) +
        theme(axis.text.x = element_text(angle = 90, hjust = 1, vjust = 0.5, size = 5),
              panel.grid = element_blank())
}

#' Detection frequency against mean relative abundance: prevalence_abundance_*.png. The point of it
#' is which genera a change would be a statement about, so the abundant-and-ubiquitous corner is the
#' one a dashboard should be showing.
tx_prev_plot <- function(amp = "16S", rank = "genus", label = TX_LABEL_N) {
    g <- sql(paste0("SELECT taxon, n_asvs, n_samples, pct_samples, mean_sample_pct, total_reads",
                    " FROM taxa WHERE amplicon = ? AND rank = ?"), list(amp, rank))
    shiny::validate(shiny::need(nrow(g) > 0,
                                sprintf("%s publishes no %s taxa.", amp, rank)))
    lab <- head(g[order(-total_reads)], max(label, 0L))
    ggplot(g, aes(pct_samples, mean_sample_pct, size = total_reads)) +
        geom_point(alpha = 0.55, colour = "grey35") +
        geom_text(data = lab, aes(label = taxon), size = 2.5, vjust = -0.6, colour = "grey20") +
        scale_x_continuous(labels = function(x) paste0(x, "%")) +
        labs(x = "% of libraries present in", y = "mean % of a library", size = "reads",
             title = sprintf("How common are the %ss? - %s", rank_plural(rank), amp),
             subtitle = sprintf("each point is one %s (%s %ss); marker size = total reads, log-scaled",
                                rank, fmt_int(nrow(g)), rank_plural(rank))) +
        qc_theme()
}

#' Genus richness per library by practice and date: genus_richness_*.png. Counted before rarefaction,
#' which is the caveat the figure has to carry.
tx_richness_plot <- function(amp = "16S", cohort = NULL) {
    d <- tx_samples(amp, cohort)
    d <- d[!is.na(n_genera_observed)]
    shiny::validate(shiny::need(nrow(d) > 0,
                                sprintf("%s publishes no genus richness for these libraries.", amp)))
    ggplot(d, aes(practice, n_genera_observed, fill = practice)) +
        geom_boxplot(outlier.shape = NA, alpha = 0.75) +
        geom_jitter(width = 0.15, size = 1.5) +
        facet_wrap(~ sampling_date) +
        scale_fill_manual(values = FARM_COLOURS, name = "farming practice", drop = FALSE,
                          na.value = "#b0b7bd") +
        labs(x = NULL, y = "genera with >= 1 read",
             title = sprintf("Genus richness per library - %s", amp),
             subtitle = "counted before rarefaction, so this tracks library size as well as variety") +
        qc_theme()
}

#' The most abundant fungal species, coloured by family: top_species_ITS.png. ITS-only on purpose.
tx_species_plot <- function(amp = "ITS", n = TX_SPECIES_N) {
    shiny::validate(shiny::need(
        identical(amp, "ITS"),
        paste("This figure is ITS-only: SILVA names no 16S taxon below genus, so the published 16S",
              "species rows only mirror the genus level and a 16S species bar would be a second name",
              "for the same sequence. Pick ITS to read the fungal species.")))
    sp <- sql(paste0("SELECT taxon, total_reads, family, assigned_to FROM taxa",
                     " WHERE amplicon = 'ITS' AND rank = 'species'"), NULL)
    shiny::validate(shiny::need(nrow(sp) > 0, "This run publishes no ITS species labels."))
    sp[is.na(family) | !nzchar(family), family := "family not classified"]
    sp[, unresolved := fifelse(assigned_to != "species", " (genus at best)", "")]
    top <- head(sp[order(-total_reads)], n)
    nres <- sum(sp$assigned_to == "species", na.rm = TRUE)
    ggplot(top, aes(reorder(taxon, total_reads), total_reads / 1000, fill = family)) +
        geom_col() + coord_flip() +
        taxon_fill("Set2", keys = 3, other = NULL) +
        labs(x = NULL, y = "thousand reads", fill = "family",
             title = "The most abundant fungal species",
             subtitle = sprintf("ITS: %s species labels in UNITE, %d of them resolved below genus; bar colour = family",
                                fmt_int(nrow(sp)), nres)) +
        qc_theme(9)
}

#' How far down the taxonomy each label actually reaches, both amplicons at once: rank_resolution.png.
#' Not filtered by the amplicon input, because the comparison between the two is the figure.
tx_resolution_plot <- function() {
    d <- sql("SELECT amplicon, rank, assigned_to, COUNT(*) AS taxa FROM taxa GROUP BY 1, 2, 3", NULL)
    shiny::validate(shiny::need(nrow(d) > 0, "This run publishes no taxa table."))
    d[is.na(assigned_to), assigned_to := "not classified"]
    d[, rank := factor(rank, levels = intersect(TX_RANK_LEVELS, unique(rank)))]
    ggplot(d, aes(rank, taxa, fill = assigned_to)) +
        geom_col() +
        facet_wrap(~ amplicon, scales = "free") +
        labs(x = "rank of the label", y = "taxa at that rank", fill = "classified down to",
             title = "How deep does the taxonomy get resolved?",
             subtitle = "one bar per label rank; colours name the deepest rank the lineage reaches, never a practice") +
        qc_theme(9) +
        theme(axis.text.x = element_text(angle = 30, hjust = 1), legend.box.just = "left")
}

#' The taxa behind the figures as a table: prevalence, read share and how deep each lineage was
#' classified. This is what the stacked bars and the prevalence point plot are drawn from.
tx_taxa_table <- function(amp = "16S", rank = "genus") {
    x <- sql(paste0("SELECT taxon, n_asvs, n_samples, pct_samples, total_reads,",
                    " pct_of_filtered_reads, mean_sample_pct, max_sample_pct, assigned_to,",
                    " phylum, family FROM taxa WHERE amplicon = ? AND rank = ?",
                    " ORDER BY total_reads DESC"), list(amp, rank))
    shiny::validate(shiny::need(nrow(x) > 0,
                                sprintf("%s publishes no %s taxa.", amp, rank)))
    x[]
}

#' One row per selected library, both markers: the at-a-glance answer to "what is in these
#' samples". Metrics are the published ones (rarefied depth; a library set aside for too few
#' reads has no diversity numbers).
what_summary <- function(cohort) {
    d <- sql(paste0("SELECT amplicon, sample_id, sampling_date, farming_practices, reads_filtered,",
                    " observed_features, n_genera_observed, shannon, top_genus, top_genus_pct",
                    " FROM samples"))
    d <- d[paste(amplicon, sample_id) %in% cohort_key(cohort)]
    shiny::validate(shiny::need(nrow(d) > 0, "No libraries match this selection."))
    d[, practice := farm_practice(farming_practices)][, farming_practices := NULL]
    d[order(sampling_date, sample_id, amplicon)]
}

#' Every taxon whose label or lineage contains `term` (any rank, any amplicon), with its share
#' of each library in the selection. Searching a genus also lists the named species below it.
what_organism <- function(cohort, term, min_chars = 2L, cap = 5000L) {
    term <- trimws(term %||% "")
    shiny::validate(shiny::need(nchar(term) >= min_chars,
                                sprintf("Type at least %d characters of a name.", min_chars)))
    like <- paste0("%", tolower(term), "%")   # % and _ inside a term just widen the match
    d <- sql(paste0("SELECT t.amplicon, t.rank, t.taxon, a.scope_id AS sample_id, a.reads, a.pct",
                    " FROM taxa t JOIN taxa_abundance a",
                    "   ON a.amplicon = t.amplicon AND a.rank = t.rank AND a.taxon = t.taxon",
                    " WHERE a.scope = 'sample' AND a.reads > 0 AND (",
                    " lower(t.taxon) LIKE ? OR lower(ifnull(t.phylum,'')) LIKE ? OR",
                    " lower(ifnull(t.family,'')) LIKE ? OR lower(ifnull(t.genus,'')) LIKE ? OR",
                    " lower(ifnull(t.species,'')) LIKE ? OR lower(ifnull(t.hypothesis,'')) LIKE ?)"),
               rep(list(like), 6L))
    d <- d[sample_id %in% unique(cohort$sample_id)]
    shiny::validate(shiny::need(nrow(d) > 0,
        sprintf("No taxon matching '%s' has a read in the libraries in view.", term)))
    d <- merge(d, unique(cohort[, .(sample_id, practice, sampling_date)]), by = "sample_id")
    d[, pct := round(pct, 2)]
    d <- d[order(-pct)]
    if (nrow(d) > cap) d <- d[seq_len(cap)]
    d[]
}

# ---- Differential abundance ---------------------------------------------------------------
# The dashboard's copy of pipeline/40_da.R: the DESeq2 farming contrast (volcano, fold change
# against abundance, the effect sizes of the genera that cleared the bar, the two counting units
# against each other), the IndVal.g indicators that answer where a fold change does not, and the
# sensitivity grid that says which findings are the model's and which are the filters'. pipeline/
# keeps its PNGs; these read da_deseq2, indicator_species, da_sensitivity and da_compare_farming
# from the same run, so a rerun of the pipeline is all this tab ever needs.
#
# Two colour rules carry over from pipeline/plots_theme.R: vermillion means flagged and is never a
# farming practice, and where a bar or point is coloured by a practice it means the genus is higher in that
# practice - the same blue and green every other figure here uses.

# The two counting units step 11 refits the same model on. The label says what the reader is
# looking at, the short one fits inside a sentence.
DA_UNITS <- c("plot x date units (the independent counting unit)" = "unit",
              "libraries (both cores of one plot counted)" = "sample")
DA_UNIT_SHORT <- c(unit = "plot x date unit", sample = "library")
DA_UNIT_PLURAL <- c(unit = "plot x date units", sample = "libraries")
DA_ALPHA <- 0.05        # the adjusted p the published table calls significant at
DA_LABEL_N <- 8L        # genera the volcano labels
DA_IND_TOP <- 6L        # indicator bars per practice inside a panel
DA_FLAG <- c(`FALSE` = "grey62", `TRUE` = "#d55e00")
DA_SCHEMES <- c(within_date = "permuted within sampling date",
                within_block = "permuted within block")

#' What a counting unit is called on this tab.
da_unit_lab <- function(unit) {
    l <- names(DA_UNITS)[match(unit, unname(DA_UNITS))]
    ifelse(is.na(l), as.character(unit), l)
}
da_unit_short <- function(unit) {
    l <- DA_UNIT_SHORT[[unit]]
    if (is.null(l)) as.character(unit) else l
}
da_unit_plural <- function(unit) {
    l <- DA_UNIT_PLURAL[[unit]]
    if (is.null(l)) as.character(unit) else l
}

#' The DESeq2 rows of one amplicon and counting unit, as step 11 published them.
da_rows <- function(amp = "ITS", unit = "unit") {
    d <- sql(paste0("SELECT taxon, baseMean, lfc_shrunk, lfc_wald, lfc_se, pvalue, padj,",
                    " significant, significant_strict, tested, filter_reason,",
                    " mean_norm_conventional, mean_norm_regenerative, n_columns,",
                    " n_columns_present, n_taxa_tested, shrink_method, design, contrast",
                    " FROM da_deseq2 WHERE amplicon = ? AND unit = ?"), list(amp, unit))
    shiny::validate(shiny::need(nrow(d) > 0,
                                sprintf("This run publishes no DESeq2 contrast for %s on %s.",
                                        amp, da_unit_short(unit))))
    d[, `:=`(tested = as.logical(tested), significant = as.logical(significant),
             significant_strict = as.logical(significant_strict))]
    d[]
}

#' The genera the volcano labels: the smallest adjusted p-values among the genera that were actually
#' tested. Sorting on padj alone cannot do this, because data.table sorts NA first and every genus
#' the abundance filter dropped has no p at all - a plain head(x[order(padj)]) then labels nothing
#' but dropped genera and leaves the tested ones unnamed.
da_labels <- function(x, n = DA_LABEL_N) {
    head(x[is.finite(padj) & tested][order(padj)], max(n, 0L))$taxon
}

#' The figure a DESeq2 run is read from: effect size against evidence, with the unshrunk estimate
#' drawn where shrinkage moved it. volcano_*.png in the pipeline.
da_volcano_plot <- function(amp = "ITS", unit = "unit", label = DA_LABEL_N) {
    x <- da_rows(amp, unit)
    x[, `:=`(y = -log10(pmax(padj, 1e-300)))]
    x[, shown := fifelse(taxon %in% da_labels(x, label), taxon, "")]
    # genera the prevalence/count filters dropped have no fold change or p, so they are not points
    xv <- x[!is.na(padj) & !is.na(lfc_wald) & !is.na(lfc_shrunk)]
    xv[, moved := abs(lfc_wald - lfc_shrunk) > 0.05]
    ns <- sum(x$significant, na.rm = TRUE)
    # a legend key no point can reach is not an encoding: where nothing was found the points go to
    # one grey and the sentence saying so carries it instead
    flagged <- ns > 0L
    pts <- if (flagged) geom_point(alpha = 0.75) else geom_point(alpha = 0.7, colour = "grey45")
    p <- if (flagged) {
        ggplot(xv, aes(lfc_shrunk, y, colour = significant, size = tested)) +
            scale_colour_manual(values = DA_FLAG, breaks = c(FALSE, TRUE),
                                labels = c("not significant", "significant"), name = NULL)
    } else {
        ggplot(xv, aes(lfc_shrunk, y, size = tested))
    }
    p +
        geom_segment(aes(x = lfc_shrunk, xend = lfc_wald, y = y, yend = y),
                     data = function(z) z[(moved)], colour = "grey72", linewidth = 0.35,
                     inherit.aes = FALSE) +
        pts +
        geom_hline(yintercept = -log10(DA_ALPHA), linetype = 2, colour = "grey45") +
        geom_vline(xintercept = 0, colour = "grey80") +
        geom_text(aes(label = shown), size = 2.3, vjust = -0.7, show.legend = FALSE) +
        scale_size_manual(values = c(`TRUE` = 1.6, `FALSE` = 0.7), guide = "none") +
        labs(x = "log2 fold change, regenerative against conventional (apeglm-shrunk)",
             y = expression(-log[10] * " adjusted p"),
             title = sprintf("DESeq2 volcano - %s, %s", amp, da_unit_lab(unit)),
             subtitle = sprintf("%s of %s genera tested; %d significant at adjusted p < %s%s",
                                fmt_int(sum(x$tested)), fmt_int(nrow(x)), ns,
                                format(DA_ALPHA, trim = TRUE),
                                if (flagged) "" else " - every point is drawn in one grey")) +
        qc_theme() + theme(legend.title = element_blank())
}

#' Fold change against abundance: the vertical fan at low counts is where the unreliable estimates
#' live, which is what the baseMean filter of the model exists for. ma_*.png in the pipeline.
da_ma_plot <- function(amp = "ITS", unit = "unit") {
    x <- da_rows(amp, unit)
    ns <- sum(x$significant, na.rm = TRUE)
    flagged <- ns > 0L
    d <- x[baseMean > 0 & !is.na(lfc_shrunk)]
    shiny::validate(shiny::need(nrow(d) > 0, "No genus in view has both a count and a fold change."))
    pts <- if (flagged) {
        geom_jitter(aes(colour = significant), width = 0.15, height = 0, alpha = 0.6, size = 1.4)
    } else {
        geom_jitter(width = 0.15, height = 0, alpha = 0.55, size = 1.4, colour = "grey45")
    }
    p <- ggplot(d, aes(baseMean, lfc_shrunk)) +
        geom_hline(yintercept = 0, colour = "grey70") + pts +
        scale_x_log10() + scale_y_continuous(breaks = function(x) x, labels = function(x) x)
    if (flagged) p <- p + scale_colour_manual(values = DA_FLAG, breaks = c(FALSE, TRUE),
                                              labels = c("not significant", "significant"),
                                              name = NULL)
    p + labs(x = "mean normalised count (log)", y = "log2 fold change (apeglm-shrunk)",
             title = sprintf("DESeq2 fold change against abundance - %s, %s", amp, da_unit_lab(unit)),
             subtitle = sprintf("one point per genus; the shrunk estimate is tight at low counts on purpose, a genus seen in two %s cannot be resolved",
                                da_unit_plural(unit))) +
        qc_theme() + theme(legend.title = element_blank())
}

#' The genera that cleared the bar, or the sentence saying none did.
da_sig <- function(amp = "ITS", unit = "unit") {
    x <- da_rows(amp, unit)
    s <- x[significant %in% TRUE]
    shiny::validate(shiny::need(
        nrow(s) > 0,
        sprintf(paste("%s of %s tested genera reach adjusted p < %s at %s level, so there is no",
                      "effect size to draw here. The volcano above shows the ceiling this run reaches"),
                nrow(s), fmt_int(sum(x$tested)), format(DA_ALPHA, trim = TRUE), da_unit_short(unit))))
    s[]
}

#' Which genera respond to the farming practice, with both estimators on one line: da_bar_*.png.
#'
#' The bar is the apeglm-shrunk effect while the whisker belongs to the unshrunk Wald estimate
#' (lfc_se is its standard error), so the two are drawn as one unit with a connector to the bar end.
#' When shrinkage flattens the whole set, the figure becomes a forest plot of the Wald values
#' instead, and the ring shows what shrinkage took off.
da_bar_plot <- function(amp = "ITS", unit = "unit") {
    sig <- da_sig(amp, unit)
    flat <- max(abs(sig$lfc_shrunk), na.rm = TRUE) < 0.1
    # flat is one TRUE/FALSE for the whole figure, so it cannot go through fifelse()
    sig[, c("bar", "ring") := if (isTRUE(flat)) .(lfc_wald, lfc_shrunk) else .(lfc_shrunk, lfc_wald)]
    sig[, practice := fifelse(bar > 0, "regenerative", "conventional")]
    sig[, taxon_f := reorder(taxon, bar)]
    sig <- sig[order(bar)]
    sub <- sprintf("%d genera with adjusted p < %s; colour is the practice the genus is higher in%s",
                   nrow(sig), format(DA_ALPHA, trim = TRUE),
                   if (flat) " - the shrunk effects sit at about zero, so the marks show the unshrunk estimates and that spread is what shrinkage takes away" else "")
    marks <- if (flat)
        list(geom_segment(aes(x = taxon_f, xend = taxon_f, y = 0, yend = bar), colour = "grey82",
                          linewidth = 0.8),
             geom_point(aes(y = bar), size = 2.8))
    else
        list(geom_col(width = 0.7),
             geom_segment(aes(x = taxon_f, xend = taxon_f, y = bar, yend = ring),
                          colour = "grey55", linewidth = 0.4))
    p <- ggplot(sig, aes(taxon_f, bar, fill = practice, colour = practice)) + marks +
        geom_errorbar(aes(ymin = lfc_wald - 1.96 * lfc_se, ymax = lfc_wald + 1.96 * lfc_se),
                      width = 0.15, linewidth = 0.4, colour = "grey30") +
        geom_point(aes(y = ring), shape = 21, fill = "white", colour = "grey20", size = 1.8) +
        coord_flip() +
        scale_fill_manual(values = FARM_COLOURS, breaks = c("conventional", "regenerative"),
                          name = NULL, guide = if (flat) "none" else "legend") +
        scale_colour_manual(values = FARM_COLOURS, breaks = c("conventional", "regenerative"),
                            name = NULL, guide = if (flat) "legend" else "none") +
        labs(x = NULL,
             y = if (flat) "log2 fold change (unshrunk dot, shrunk ring)"
                 else "log2 fold change (shrunk bar, unshrunk ring + whisker)",
             title = sprintf("Which genera respond to the farming practice - %s", amp),
             subtitle = sub) +
        qc_theme(9) +
        theme(axis.text.x = element_text(angle = 0, hjust = 1, size = 8), legend.box.just = "left")
    p
}

#' The counts the fold changes come from, per practice: da_practice_means_*.png. Read the size of the bar
#' before the size of the ratio, because a genus present in one unit only shows a large fold change
#' on a small count.
da_practice_means_plot <- function(amp = "ITS", unit = "unit") {
    sig <- da_sig(amp, unit)
    long <- data.table::melt(sig[, .(taxon, conventional = mean_norm_conventional,
                                     regenerative = mean_norm_regenerative)],
                             id.vars = "taxon", variable.name = "practice", value.name = "count")
    long[, practice := factor(practice, levels = c("conventional", "regenerative"))]
    long[, taxon := reorder(taxon, count)]
    ggplot(long, aes(taxon, count, fill = practice)) +
        geom_col(position = position_dodge(0.75)) +
        facet_wrap(. ~ practice, ncol = 1, scales = "free_y", strip.position = "left") +
        scale_fill_manual(values = FARM_COLOURS, name = NULL, drop = FALSE) +
        labs(x = NULL, y = "mean normalised count",
             title = sprintf("Abundance of these genera per practice - %s", amp),
             subtitle = sprintf("%s: counts averaged over the %ss, dodged by practice; each panel keeps its own axis scale, so equal bar heights are not equal counts",
                                da_unit_lab(unit), da_unit_short(unit))) +
        qc_theme(9) +
        theme(axis.text.x = element_text(angle = 90, hjust = 1, vjust = 0.5, size = 7))
}

#' The same model on both counting units: da_unit_vs_sample_*.png. The library-level run reaches
#' significance more often because the two cores of one plot are counted twice, which is why the
#' unit-level column is the headline of the published database.
da_unit_vs_sample_plot <- function(amp = "ITS") {
    d <- sql(paste0("SELECT taxon, unit, lfc_shrunk, padj, significant FROM da_deseq2",
                    " WHERE amplicon = ?"), list(amp))
    have <- unique(d$unit)
    shiny::validate(shiny::need(all(c("unit", "sample") %in% have),
                                sprintf("%s is published on one counting unit only, so there is nothing to compare.",
                                        amp)))
    wide <- dcast(d, taxon ~ unit, value.var = c("lfc_shrunk", "padj", "significant"), sep = "_")
    wv <- wide[!is.na(lfc_shrunk_unit) & !is.na(lfc_shrunk_sample)]
    shiny::validate(shiny::need(nrow(wv) > 0, "No genus is tested on both counting units."))
    wv <- wv[, sig_unit := fifelse(pmax(padj_unit, 1e-300) < DA_ALPHA, TRUE, FALSE)]
    flagged <- any(wv$sig_unit, na.rm = TRUE)
    wv[, sig_unit := factor(sig_unit, levels = c(FALSE, TRUE))]
    p <- ggplot(wv, aes(lfc_shrunk_sample, lfc_shrunk_unit)) +
        geom_abline(intercept = 0, slope = 1, linetype = 2, colour = "grey50")
    p <- if (flagged) {
        p + geom_point(aes(colour = sig_unit), size = 1.8, alpha = 0.7) +
            scale_colour_manual(values = DA_FLAG, breaks = c(FALSE, TRUE),
                                labels = c("unit-level n.s.", "unit-level significant"),
                                name = NULL)
    } else {
        p + geom_point(size = 1.8, alpha = 0.6, colour = "grey45")
    }
    p + labs(x = "log2 fold change, libraries (the two cores of one plot counted twice)",
             y = "log2 fold change, plot x date units (the independent counting unit)",
             title = sprintf("The two DESeq2 units compared - %s", amp),
             subtitle = sprintf("%s genera tested on both, same model, both apeglm-shrunk; the diagonal is where the two agree exactly",
                                fmt_int(nrow(wv)))) +
        qc_theme() + theme(legend.title = element_blank())
}

# ---- Indicator species and the sensitivity of a finding ------------------------------------

#' The IndVal.g rows step 11 published for one amplicon.
da_indicator_rows <- function(amp = "ITS") {
    sql(paste0("SELECT taxon, indicator_practice, indicator_value, p_value, permutation_scheme,",
               " n_permutations, n_genera_tested, mean_count_conventional,",
               " mean_count_regenerative, prevalence_conventional, prevalence_regenerative",
               " FROM indicator_species WHERE amplicon = ?"), list(amp))
}

#' Why the indicator figure is not drawn, in as many words as the pipeline's index note: a forest of
#' bars that all fail the same threshold carries no more information than this sentence.
da_indicator_note <- function(amp = "ITS") {
    d <- da_indicator_rows(amp)
    if (!nrow(d))
        return(sprintf("%s: no IndVal.g run is published, so there is no indicator figure to draw.",
                       amp))
    np <- max(d$n_permutations, na.rm = TRUE)
    floor_p <- if (is.finite(np)) 1 / (np + 1) else NA_real_
    sprintf(paste("%s: no genus reaches p < %s as an indicator of either farming practice, out of %s",
                  "genera tested and %s rows published, down to p %s (%d permutations, so the",
                  "smallest p any genus could reach is %s). The figure that would have shown this is",
                  "not drawn; indicator_species stays queryable."),
            amp, format(DA_ALPHA, trim = TRUE), fmt_int(max(d$n_genera_tested, na.rm = TRUE)),
            fmt_int(nrow(d)), alpha_p_lab(max(d$p_value, na.rm = TRUE)), np,
            if (is.na(floor_p)) "n/a" else round(floor_p, 3))
}

#' Distinct genera a practice keeps, as a plain integer: an empty lookup would make the whole
#' sprintf() return character(0) and kill the figure over a missing subtitle number.
practice_count <- function(nprac, practice) { v <- nprac[indicator_practice == practice, g]; if (length(v)) v else 0L }

#' Genera faithful to one farming practice: indicators_top_*.png. IndVal.g is high only when a genus is
#' both comparatively abundant in a practice and found in most of that practice's units, which is a different
#' claim from a fold change and survives when no fold change clears the multiple-testing threshold.
da_indicator_plot <- function(amp = "ITS", top_prac = DA_IND_TOP) {
    d <- da_indicator_rows(amp)
    shiny::validate(shiny::need(nrow(d) > 0,
                                sprintf("%s: no indicator test is published for this amplicon.", amp)))
    sig <- d[p_value < DA_ALPHA]
    shiny::validate(shiny::need(nrow(sig) > 0, da_indicator_note(amp)))
    np <- max(d$n_permutations, na.rm = TRUE)
    floor_p <- if (is.finite(np)) 1 / (np + 1) else NA_real_
    # one row per genus and scheme: the best p of that combination
    one <- sig[order(p_value, -indicator_value)][, .SD[1], by = .(taxon, permutation_scheme)]
    # the cap is per practice inside a panel, not per panel: capping overall once left a practice with no bar
    # at all while eight of its genera cleared p < 0.05
    top <- one[, head(.SD[order(-indicator_value)], top_prac), by = .(permutation_scheme, indicator_practice)]
    top[, practice := as.character(farm_practice(indicator_practice))]
    top[, scheme_lab := DA_SCHEMES[as.character(permutation_scheme)]]
    top[, lab := reorder(taxon, indicator_value)]
    nprac <- one[, .(g = uniqueN(taxon)), by = indicator_practice]
    ggplot(top, aes(indicator_value, lab, fill = practice)) +
        geom_col(width = 0.7) +
        geom_text(aes(label = paste0("p ", ifelse(p_value < 0.01,
                                                   formatC(p_value, format = "fg", digits = 2),
                                                   sprintf("%.3f", p_value)))),
                  hjust = -0.12, size = 2.6) +
        facet_wrap(~ scheme_lab, scales = "free_y", ncol = 2) +
        coord_cartesian(xlim = c(0, 1.18)) +
        scale_fill_manual(values = FARM_COLOURS, name = NULL, drop = FALSE, na.value = "#b0b7bd") +
        labs(x = "IndVal.g (0 to 1: abundant in the practice and faithful to it)", y = NULL, fill = NULL,
             title = sprintf("Genera faithful to one farming practice - %s", amp),
             subtitle = sprintf("up to %d genera per practice in each panel; this run keeps %d conventional and %d regenerative at p < %s in total, some under both schemes",
                                top_prac, practice_count(nprac, "conventional"),
                                practice_count(nprac, "regenerative"),
                                format(DA_ALPHA, trim = TRUE)),
             caption = sprintf("p from %s permutations, so no genus can reach below %s",
                               fmt_int(np), if (is.na(floor_p)) "n/a" else round(floor_p, 3))) +
        qc_theme(9) +
        theme(axis.text.x = element_text(angle = 0, hjust = 1), legend.box.just = "left")
}

#' The published DESeq2 rows as a table, smallest adjusted p first (setorder puts the genera the
#' filters dropped at the bottom, which is where they belong).
da_table <- function(amp = "ITS", unit = "unit") {
    d <- da_rows(amp, unit)
    d <- d[, .(taxon, tested, filter_reason, baseMean, lfc_shrunk, lfc_wald, lfc_se, pvalue, padj,
               significant, mean_norm_conventional, mean_norm_regenerative, n_columns,
               n_taxa_tested, design)]
    setorder(d, -significant, padj)
    d[]
}

#' Genera each method of the farming contrast calls significant: the same counts the pipeline's
#' index note gives, read from da_compare_farming so the two cannot drift apart.
da_methods_note <- function(amp = "ITS") {
    c <- sql(paste0("SELECT deseq2_unit_significant, deseq2_sample_significant,",
                    " ancombc2_significant, n_methods_significant",
                    " FROM da_compare_farming WHERE amplicon = ?"), list(amp))
    if (!nrow(c)) return("")
    meth <- c(deseq2_unit = "DESeq2 on plot x date units", deseq2_sample = "DESeq2 on libraries",
              ancombc2 = "ANCOM-BC2")
    sigc <- paste0(names(meth), "_significant")
    ran <- !vapply(sigc, function(k) all(is.na(c[[k]])), TRUE)   # all NA: the method has no column here
    cnt <- vapply(sigc, function(k) sum(c[[k]], na.rm = TRUE), 0L)
    paste0("Genera each method calls significant (", amp, "): ",
           paste0(meth, ifelse(ran, paste0(" finds ", cnt), " did not run"), collapse = ", "), ". ",
           nrow(c), " genera enter the comparison at all: ", nrow(c[n_methods_significant == 0L]),
           " are missed by every method that ran, ", nrow(c[n_methods_significant == 1L]),
           " by exactly one and ", nrow(c[n_methods_significant >= 2L]), " by two or more.",
           if (any(!ran)) paste0(" ", paste0(meth[!ran], collapse = " and "),
                                 " has no column here because that run never finished - see run_info.") else "",
           " A genus only one method sees stays a hypothesis, not a result. ANCOM-BC2 fits one model",
           " per genus with a plot random intercept, so it has 22 units and no pseudoreplication, and",
           " DESeq2 on plot x date units matches that counting while DESeq2 on libraries does not;",
           " where two methods disagree, the one that matches the randomisation is the one to believe.")
}

# ---- Correlations: PERMANOVA / PERMDISP and variance partitioning -----------------------------
# Two published tables carry this tab, and neither model is recomputed here: beta_tests holds the
# PERMANOVA and PERMDISP of every grouping variable at every distance (pipeline/20_beta.R), and
# beta_partition the adjusted R2 of each design term in a redundancy analysis on the plot x date
# units, permuted within block or within date (pipeline/50_analysis.R).

COR_VARS <- c(farming_practices = "farming practice", covered_crop = "covered crop",
              sampling_date = "sampling date")
COR_DISTS <- c(bray_curtis = "Bray-Curtis", jaccard = "Jaccard",
               weighted_unifrac = "weighted UniFrac", unweighted_unifrac = "unweighted UniFrac")
COR_TERMS <- c(sampling_date = "sampling date", block = "block",
               farming_practices = "farming practice", covered_crop = "covered crop",
               log_depth = "log read depth", a260_230_min = "A260/230 (min)")
COR_MODELS <- c(core = "core (date + block + practice)", no_block = "without block",
                with_crop = "with covered crop", with_technical = "with technical covariates")
COR_SCHEMES <- c(within_block = "within block", within_date = "within sampling date")

# The pipeline's RdYlGn reading of a p-value - red is a low p, green a high one - as an explicit
# scale: the plotly bundle this dashboard ships has no named "RdYlGn", and an unknown name
# silently falls back to a ramp that reads the opposite of the intended one.
COR_P_SCALE <- list(c(0, "#a50026"), c(0.1, "#d73027"), c(0.2, "#fc8d59"), c(0.3, "#fee08b"),
                    c(0.4, "#e6f598"), c(0.5, "#ffffbf"), c(0.6, "#d9ef8b"), c(0.7, "#a6d96a"),
                    c(0.8, "#66bd63"), c(0.9, "#1a9850"), c(1, "#006837"))

#' The PERMANOVA / PERMDISP rows of one amplicon, as pipeline/20_beta.R published them.
cor_tests <- function(amp = "16S") {
    d <- sql("SELECT * FROM beta_tests WHERE amplicon = ?", list(amp))
    shiny::validate(shiny::need(nrow(d) > 0,
                                sprintf("%s: no PERMANOVA test is published.", amp)))
    d
}

#' PERMANOVA or PERMDISP p of every grouping variable at every distance as one interactive heatmap.
#' The grid is complete on purpose: a distance an amplicon was never run under (ITS has no UniFrac)
#' stays an empty cell labelled "not tested" rather than a row that silently disappears.
cor_heat <- function(amp = "16S", test = "PERMANOVA") {
    d <- cor_tests(amp)
    stat <- if (identical(test, "PERMDISP")) "permdisp" else "permanova"
    d2 <- d[, c("variable", "distance",
                if (identical(stat, "permanova")) c("permanova_p", "permanova_pseudo_F")
                else c("permdisp_p", "permdisp_F"),
                "n_samples", "caveat"), with = FALSE]
    setnames(d2, c("var", "dist", "p", "F", "n", "caveat"))
    # the matrix rows follow the y axis (reversed distances), the columns the x axis (variables)
    m <- matrix(NA_real_, nrow = length(COR_DISTS), ncol = length(COR_VARS),
                dimnames = list(rev(unname(COR_DISTS)), unname(COR_VARS)))
    hover <- matrix("", nrow = length(COR_DISTS), ncol = length(COR_VARS),
                    dimnames = dimnames(m))
    for (i in seq_len(nrow(d2))) {
        # m carries display labels as its dimnames, so the keys of the row are mapped through
        m[COR_DISTS[d2$dist[i]], COR_VARS[d2$var[i]]] <- d2$p[i]
        hover[COR_DISTS[d2$dist[i]], COR_VARS[d2$var[i]]] <- sprintf(
            "%s at %s\np = %.3f (F = %.2f, n = %d libraries in %d groups)\n%s",
            test, COR_DISTS[d2$dist[i]], d2$p[i], d2$F[i], d2$n[i],
            d$n_groups[i], d2$caveat[i])
    }
    plot_ly() |>
        add_trace(type = "heatmap", x = colnames(m), y = rownames(m), z = m,
                  zmin = 0, zmax = 1, colorscale = COR_P_SCALE,
                  colorbar = list(title = list(text = paste0(test, " p"))),
                  hoverinfo = "text", text = hover) |>
        add_trace(type = "scatter", mode = "text",
                  x = rep(colnames(m), nrow(m)), y = rep(rownames(m), each = ncol(m)),
                  text = as.vector(t(ifelse(is.na(m), "not tested", sprintf("%.3f", m)))),
                  # dark text on the light half of the scale, white on the dark red half
                  textfont = list(size = 12,
                                  color = ifelse(!is.na(m) & m < 0.35, "#ffffff", "#212529")),
                  hoverinfo = "skip") |>
        layout(xaxis = list(side = "bottom", title = NULL), yaxis = list(title = NULL),
               title = list(x = 0.5,
                            text = sprintf("%s - %s: does the factor shift the community?",
                                           test, amp)))
}

#' The unique-effect rows of one partition model under one permutation scheme.
cor_part_rows <- function(amp = "16S", model = "core", scheme = "within_block") {
    # the model and scheme go into the SQL: a bare `model` inside a data.table filter would
    # resolve to the table's own column and compare it with itself, keeping every row
    d <- sql("SELECT * FROM beta_partition WHERE amplicon = ? AND unit = 'unit'
               AND model = ? AND permutation_scheme = ?", list(amp, model, scheme))
    shiny::validate(shiny::need(nrow(d) > 0,
        sprintf("%s: the %s model publishes no partition rows under %s permutations.",
                amp, model, scheme)))
    d
}

#' One bar per factor: the share of the community (adjusted R2) it explains beyond the other terms
#' of the model, with its permutation p on the bar and F and n on hover.
cor_part_plot <- function(amp = "16S", model = "core", scheme = "within_block") {
    d <- cor_part_rows(amp, model, scheme)
    tot <- d[kind == "total"]
    t <- d[kind == "unique" & term != "(model)"]
    shiny::validate(shiny::need(nrow(t) > 0,
        sprintf("%s: the %s model has no term rows under %s permutations.", amp, model, scheme)))
    # levels run left to right, so the largest share of the community sits at the left
    t[, lab := factor(COR_TERMS[term], levels = COR_TERMS[term][rev(order(r2_adj))])]
    # plain vectors, never ~formulas: a formula left in a trace cannot be JSON-serialised and
    # takes the whole shiny session down with it, which is how the rest of the app went blank
    plot_ly() |>
        add_trace(type = "bar", x = t$lab, y = t$r2_adj, width = 0.6, showlegend = FALSE,
                  marker = list(color = "#8a9199"),
                  hovertext = sprintf(paste0(
                      "%s explains %.3f of the community beyond the other terms",
                      "\npermutation p = %.3f (F = %.2f, n = %d units)"),
                      t$lab, t$r2_adj, t$p_value, t$f_value, t$n_units),
                  hoverinfo = "text") |>
        add_trace(type = "scatter", mode = "text",
                  x = t$lab,
                  y = ifelse(t$r2_adj >= 0, t$r2_adj + 0.002, t$r2_adj - 0.004),
                  text = sprintf("p %.3f", t$p_value), textfont = list(size = 11),
                  hoverinfo = "skip") |>
        layout(shapes = list(type = "line", xref = "paper", x0 = 0, x1 = 1, y0 = 0, y1 = 0,
                             line = list(color = "#495057", width = 1)),
               xaxis = list(title = NULL),
               yaxis = list(title = "adjusted R2 beyond the other terms"),
               title = list(x = 0.5,
                            text = sprintf("%s - %s, permuted %s",
                                           COR_MODELS[model], amp, COR_SCHEMES[scheme])),
               annotations = list(list(x = 1, y = 1, xref = "paper", yref = "paper",
                                       xanchor = 1, yanchor = 0,
                                       text = sprintf("whole model: adjusted R2 %.3f, p %.3f, n = %d units",
                                                      tot$r2_adj[1], tot$p_value[1], tot$n_units[1]),
                                       showarrow = FALSE, font = list(size = 11,
                                                                      color = "#495057"))))
}

# ---- Soil chemistry against diversity -------------------------------------------------
# The two soil tables the pipeline publishes from the lab spreadsheets (60_soil.R):
# moisture and ash on the wet weight as delivered, elements in mg/kg wet weight as
# delivered - not dry-weight normalised, the workbook's own note leaves that open. Both
# are keyed by the soil_ID the samples table calls sample_id; a soil sample that was
# never sequenced has no samples row, and a sequenced library whose soil was not
# measured has no soil row, so the join is inner and the scatter draws only the
# libraries that carry both sides.
SOIL_METRICS <- c(shannon = "Shannon", observed_features = "Observed features",
                  faith_pd = "Faith's PD", n_genera_observed = "Genera observed")
# The labels repeat the columns of the two soil tables: ui.R is read before utils.R is
# sourced (see the note at the top of that file), so the choices live in both places.
SOIL_VARS <- c(moisture_pct = "Moisture (%)", ash_pct = "Ash (%)",
               As = "As (mg/kg)", Bi = "Bi (mg/kg)", Ca = "Ca (mg/kg)", Cd = "Cd (mg/kg)",
               Co = "Co (mg/kg)", Cr = "Cr (mg/kg)", Cu = "Cu (mg/kg)", In = "In (mg/kg)",
               K = "K (mg/kg)", Mg = "Mg (mg/kg)", Mn = "Mn (mg/kg)", Na = "Na (mg/kg)",
               Ni = "Ni (mg/kg)", P = "P (mg/kg)", Pb = "Pb (mg/kg)", Sc = "Sc (mg/kg)",
               Y = "Y (mg/kg)", Zn = "Zn (mg/kg)")

soil_table_of <- function(var)
    if (var %in% c("moisture_pct", "ash_pct")) "soil_moisture_ash" else "soil_chemistry"

#' The diversity x soil pairs of one amplicon, or NULL when the soil table is not
#' published, so the caller can say why there is nothing to draw instead of drawing an
#' empty frame. The variable reaches the SQL as a name between backticks: it is one of
#' the fixed SOIL_VARS keys, never free text, and the table name comes from soil_table_of().
soil_scatter_rows <- function(amp = "16S", metric = "shannon", var = "moisture_pct") {
    if (!(metric %in% names(SOIL_METRICS))) stop("unknown diversity metric: ", metric, call. = FALSE)
    if (!(var %in% names(SOIL_VARS))) stop("unknown soil variable: ", var, call. = FALSE)
    st <- soil_table_of(var)
    published <- sql("SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
                     list(st))$name
    if (!length(published)) return(NULL)
    s <- sql(sprintf("SELECT sample_id, farming_practices, `%s` FROM samples
                      WHERE amplicon = ?", metric), list(amp))
    g <- sql(sprintf("SELECT sample_id, `%s` AS v FROM `%s`", var, st))
    d <- merge(s, g, by = "sample_id")
    d[, practice := factor(fifelse(farming_practices == "none (2024 baseline)", "2024 baseline",
                              farming_practices), levels = FARM_LEVELS)]
    mi <- match(metric, names(d))
    d[!is.na(practice) & !is.na(v) & !is.na(d[[mi]])]
}

#' Spearman rank correlation between one soil variable and one diversity metric, as one
#' scatter: one point per library that carries both sides, coloured by farming practice. The
#' annotation carries the rho, the p and the n; with a few dozen libraries a p near
#' 0.05 is a hint, not a result, and the card's footer says so.
soil_scatter_plot <- function(amp = "16S", metric = "shannon", var = "moisture_pct") {
    d <- soil_scatter_rows(amp, metric, var)
    empty <- function(why)
        plot_ly() |>
            layout(xaxis = list(visible = FALSE), yaxis = list(visible = FALSE),
                   annotations = list(list(x = 0.5, y = 0.5, xref = "paper", yref = "paper",
                                           text = why, showarrow = FALSE,
                                           font = list(size = 13, color = "#495057"))))
    if (is.null(d))
        return(empty(sprintf(
            "The %s table is not published: run the pipeline with the soil spreadsheets (60_soil.R) and rebuild the database.",
            soil_table_of(var))))
    if (nrow(d) < 3L)
        return(empty("Fewer than three libraries carry both sides of this pair."))
    ct <- suppressWarnings(stats::cor.test(d$v, d[[metric]], method = "spearman"))
    p_txt <- if (is.na(ct$p.value)) "p = NA" else
        if (ct$p.value < 0.001) "p < 0.001" else sprintf("p = %.3f", ct$p.value)
    hov <- paste0(d$sample_id, "<br>", d$practice, "<br>", SOIL_METRICS[[metric]], ": ",
                  round(d[[metric]], 3), "<br>", SOIL_VARS[[var]], ": ", round(d$v, 3))
    plot_ly(d, x = ~v, y = d[[metric]], type = "scatter", mode = "markers",
            color = ~practice, colors = FARM_COLOURS,
            text = hov, hoverinfo = "text") |>
        layout(xaxis = list(title = SOIL_VARS[[var]]),
               yaxis = list(title = SOIL_METRICS[[metric]]),
               title = list(x = 0.5,
                            text = sprintf("%s vs %s - %s: does soil track diversity?",
                                           SOIL_METRICS[[metric]], SOIL_VARS[[var]], amp)),
               annotations = list(list(x = 1, y = 1, xref = "paper", yref = "paper",
                                       xanchor = 1, yanchor = 0,
                                       text = sprintf("Spearman rho = %.2f, %s, n = %d libraries",
                                                      ct$estimate, p_txt, nrow(d)),
                                       showarrow = FALSE, font = list(size = 11,
                                                                      color = "#495057"))))
}

#' The tested soil x diversity correlations of one amplicon and stratum, as the pipeline's
#' soil_correlations table published them, best (lowest BH q) first. NULL when the table is not
#' published, so the caller can say why there is nothing to draw instead of drawing an empty frame.
soil_corr_rows <- function(amp = "16S", stratum = "adjusted") {
    published <- sql("SELECT name FROM sqlite_master WHERE type = 'table'
                      AND name = 'soil_correlations'")$name
    if (!length(published)) return(NULL)
    d <- sql("SELECT * FROM soil_correlations
              WHERE amplicon = ? AND stratum = ? AND q IS NOT NULL", list(amp, stratum))
    d[order(q)]
}

#' The q-value grid of one amplicon x stratum: diversity metric down the side, soil variable
#' across, one cell per pair, on the pipeline's red-low / green-high scale. The grid is complete
#' on purpose, the convention cor_heat keeps: a pair the pipeline could not test (an element
#' column the lab left blank, a metric the amplicon lacks) stays an empty cell rather than a row
#' that silently disappears.
soil_corr_heat <- function(amp = "16S", stratum = "adjusted") {
    d <- soil_corr_rows(amp, stratum)
    empty <- function(why)
        plot_ly() |>
            layout(xaxis = list(visible = FALSE), yaxis = list(visible = FALSE),
                   annotations = list(list(x = 0.5, y = 0.5, xref = "paper", yref = "paper",
                                           text = why, showarrow = FALSE,
                                           font = list(size = 13, color = "#495057"))))
    if (is.null(d))
        return(empty("The soil_correlations table is not published: run the pipeline's analysis stage and rebuild the database."))
    mets <- intersect(names(SOIL_METRICS), unique(d$metric))
    vars <- intersect(names(SOIL_VARS), unique(d$soil_var))
    if (!length(mets) || !length(vars))
        return(empty(sprintf("No %s %s correlations are published.", stratum, amp)))
    m <- matrix(NA_real_, nrow = length(mets), ncol = length(vars),
                dimnames = list(unname(SOIL_METRICS[mets]), unname(SOIL_VARS[vars])))
    hover <- matrix("", nrow = length(mets), ncol = length(vars), dimnames = dimnames(m))
    sig <- as.logical(d$significant)
    for (i in seq_len(nrow(d))) {
        mi <- match(d$metric[i], mets); vi <- match(d$soil_var[i], vars)
        if (is.na(mi) || is.na(vi)) next
        m[mi, vi] <- d$q[i]
        hover[mi, vi] <- sprintf("%s vs %s (%s)\nrho = %.2f, p = %.3f, BH q = %.3f, n = %d%s",
                                 unname(SOIL_METRICS[d$metric[i]]), unname(SOIL_VARS[d$soil_var[i]]),
                                 stratum, d$rho[i], d$p[i], d$q[i], d$n[i],
                                 if (isTRUE(sig[i])) "\nSIGNIFICANT (q < 0.05)" else "")
    }
    plot_ly() |>
        add_trace(type = "heatmap", x = colnames(m), y = rownames(m), z = m,
                  zmin = 0, zmax = 1, colorscale = COR_P_SCALE,
                  colorbar = list(title = list(text = "BH q")),
                  hoverinfo = "text", text = hover) |>
        add_trace(type = "scatter", mode = "text",
                  x = rep(colnames(m), nrow(m)), y = rep(rownames(m), each = ncol(m)),
                  text = as.vector(t(ifelse(is.na(m), "\u2013", sprintf("%.2f", m)))),
                  textfont = list(size = 10,
                                  color = ifelse(!is.na(m) & m < 0.35, "#ffffff", "#212529")),
                  hoverinfo = "skip") |>
        layout(xaxis = list(side = "bottom", title = NULL), yaxis = list(title = NULL),
               title = list(x = 0.5,
                            text = sprintf("%s soil x diversity: BH q (%s)", amp,
                                           if (identical(stratum, "adjusted"))
                                               "practice + date adjusted" else "pooled")))
}

#' The pairs to list under the heatmap: those at BH q < 0.05, or - when none is - the closest
#' misses, so the card answers "which are significant" even when the honest answer is "none yet".
#' Formatted for the table: display labels, rho / p / q rounded, significance as yes / no.
soil_corr_pairs <- function(amp = "16S", stratum = "adjusted", q_threshold = 0.05, n_show = 12) {
    d <- soil_corr_rows(amp, stratum)
    if (is.null(d) || !nrow(d)) return(NULL)
    d[, sig := as.logical(significant)]
    hit <- d[sig & q < q_threshold]
    out <- if (nrow(hit)) hit[order(q)] else head(d[order(q)], n_show)
    data.table(`diversity metric` = unname(SOIL_METRICS[out$metric]),
               `soil variable`    = unname(SOIL_VARS[out$soil_var]),
               libraries          = out$n,
               rho                = round(out$rho, 3),
               p                  = signif(out$p, 3),
               `BH q`             = signif(out$q, 3),
               `q < 0.05`         = ifelse(out$sig & out$q < q_threshold, "yes", "no"))
}

# ---- Functional analysis tab (pipeline/faprotax.R) -------------------------------------------
# FAPROTAX runs as a standalone script in the pipeline checkout and writes its two CSVs next to
# database.db instead of tables inside it. This app reads them and never reruns the annotation.

fa_rows <- function() {
    f <- file.path(pipe_root(), "pipeline", "out", "faprotax_groups.csv")
    if (!file.exists(f))
        stop("pipeline/out/faprotax_groups.csv not found - run 'Rscript pipeline/faprotax.R' ",
             "in the ", PIPE_REPO, " checkout first")
    d <- fread(f)
    d[, practice := factor(fifelse(farming_practices == "none (2024 baseline)", "2024 baseline",
                              farming_practices), levels = FARM_LEVELS)]
    d
}

#' The FAPROTAX groups by total labelled reads, most first.
fa_top_groups <- function(x, n = 5) {
    head(x[group != "other", .(s = sum(pct_labelled)), by = group][order(-s)]$group, n)
}

#' Fold every group but the `top` most abundant into "other", on the column `pct`.
fa_lump <- function(x, top, pct) {
    x <- copy(x)   # := below would otherwise rewrite the table every card shares
    x[, p := get(pct)]
    tot <- x[group != "other", .(s = sum(p)), by = group][order(-s)]$group
    x[, group := fifelse(group %in% head(tot, top), group, "other")]
    x[, group := factor(group, levels = c(rev(head(tot, top)), "other"))]
    x
}

fa_y <- function(norm) if (identical(norm, "filtered")) "% of all filtered reads" else "% of labelled reads"

#' Mean share of each functional group over the libraries of a practice.
fa_stack_plot <- function(x, norm = "labelled", top = 10) {
    shiny::validate(shiny::need(nrow(x) > 0, "No FAPROTAX table found."))
    bar <- fa_lump(x, top, if (identical(norm, "filtered")) "pct_filtered" else "pct_labelled")[,
           .(pct = mean(p)), by = .(practice, group)]
    ggplot(bar, aes(practice, pct, fill = group)) +
        geom_col(width = 0.7) +
        scale_fill_brewer(palette = "Spectral", name = NULL) +
        labs(x = NULL, y = paste0(fa_y(norm), ", mean per practice")) +
        qc_theme()
}

#' The same shares per library, one facet per practice, libraries in field order.
fa_sample_plot <- function(x, ids, norm = "labelled", top = 10) {
    shiny::validate(shiny::need(length(ids) > 0, "Pick at least one library."))
    d <- x[sample_id %in% ids]
    shiny::validate(shiny::need(nrow(d) > 0, "None of the chosen libraries carry FAPROTAX groups."))
    d[, sample_id := factor(sample_id, levels = unique(d[order(sampling_date, sample_id)]$sample_id))]
    d <- fa_lump(d, top, if (identical(norm, "filtered")) "pct_filtered" else "pct_labelled")
    ggplot(d, aes(sample_id, p, fill = group)) +
        geom_col(width = 0.8) +
        facet_wrap(~ practice, scales = "free_x", nrow = 1) +
        scale_fill_brewer(palette = "Spectral", name = NULL) +
        labs(x = NULL, y = fa_y(norm)) +
        qc_theme() +
        theme(axis.text.x = element_text(angle = 90, size = 7))
}

#' Box and dots per group and practice: the published shares, drawn per library, not tested.
fa_group_box_plot <- function(x, groups, norm = "labelled") {
    shiny::validate(shiny::need(length(groups) > 0, "Pick at least one group."))
    d <- x[group %in% groups]
    shiny::validate(shiny::need(nrow(d) > 0, "None of the chosen groups are in the table."))
    d[, p := get(if (identical(norm, "filtered")) "pct_filtered" else "pct_labelled")]
    ggplot(d, aes(practice, p, fill = practice)) +
        geom_boxplot(outlier.shape = NA, width = 0.55) +
        geom_jitter(width = 0.12, size = 1, alpha = 0.5) +
        facet_wrap(~ group, scales = "free_y") +
        scale_fill_manual(values = FARM_COLOURS, name = NULL, drop = FALSE) +
        labs(x = NULL, y = fa_y(norm)) +
        qc_theme()
}

#' Per-library annotation confidence. FAPROTAX 2 places every OTU, so coverage is 100%
#' everywhere; what varies is how much of a library's reads rest on uncertain inference: the
#' read-weighted share whose OTU carries no function above a 0.9 best probability.
fa_coverage_plot <- function(x) {
    d <- unique(x, by = "sample_id")
    d[, sample_id := factor(sample_id, levels = d[order(practice, sampling_date)]$sample_id)]
    ggplot(d, aes(sample_id, uncertain_pct, fill = practice)) +
        geom_col(width = 0.8) +
        scale_fill_manual(values = FARM_COLOURS, name = NULL, drop = FALSE) +
        scale_y_continuous(expand = expansion(mult = c(0, 0.05))) +
        labs(x = NULL, y = "% of reads with an uncertain label (best p < 0.9)") +
        qc_theme() +
        theme(axis.text.x = element_text(angle = 90, size = 7))
}

#' The confidence table under that figure.
fa_cov_table <- function(x) {
    d <- unique(x, by = "sample_id")[, .(sample_id, practice, sampling_date,
                                         reads_total, uncertain_pct, confidence_pct,
                                         mean_functions)]
    d[, `:=`(uncertain_pct = round(uncertain_pct, 1),
             confidence_pct = round(confidence_pct, 1),
             mean_functions = round(mean_functions, 2))]
    d
}

# ---- PICRUSt2 subtab (dataset pipeline steps 12/12b) ------------------------------------------
# PICRUSt2 predicts functional abundances from the 16S ASVs themselves. The predictions and the
# nitrogen-cycle test are published by the KCBBE_Datadashboard pipeline from the dataset that
# ran step 12/12b (config: functional_dataset - now the strat16 pilot, a 16S subset of the
# full run); this app reads those published files and never reruns the prediction.

pic_run_note <- "pipeline/out files not found - run the pipeline (snakemake -s pipeline/Snakefile) in the "

pic_rows <- function() {
    f <- file.path(pipe_root(), "pipeline", "out", "picrust2_abundance.csv")
    if (!file.exists(f))
        stop(pic_run_note, PIPE_REPO, " checkout first")
    d <- fread(f)
    d[amplicon == "16S"]   # step 12 ran on 16S only; ITS has no picrust2 output
}

#' The pilot libraries with their practice and date, in field order (from the samples table).
pic_meta <- function() {
    d <- sql("SELECT sample_id, farming_practices, sampling_date FROM samples WHERE amplicon = '16S'")
    d[, practice := farm_practice(farming_practices)]
    d[order(sampling_date, sample_id)]
}

pic_summary <- function() {
    f <- file.path(pipe_root(), "pipeline", "out", "picrust2_summary.csv")
    if (!file.exists(f))
        stop(pic_run_note, PIPE_REPO, " checkout first")
    fread(f)
}

pic_nsti <- function() {
    f <- file.path(pipe_root(), "pipeline", "out", "picrust2_nsti.csv")
    if (!file.exists(f))
        stop(pic_run_note, PIPE_REPO, " checkout first")
    d <- fread(f)
    d[amplicon == "16S"]
}

pic_da <- function() {
    f <- file.path(pipe_root(), "pipeline", "out", "da_functional.csv")
    if (!file.exists(f))
        stop(pic_run_note, PIPE_REPO, " checkout first")
    fread(f)
}

PIC_LABELS <- c(ko = "KEGG orthologues", ec = "EC numbers", pathway = "pathways")

#' Share of each library's predicted abundance per marker, top N drawn as themselves.
pic_shares <- function(x, marker, top) {
    mk <- marker   # keep the argument visible: `marker == marker` in i would match the column against itself
    d <- x[marker == mk, .(abundance = sum(abundance)), by = .(sample_id, marker_id)]
    shiny::validate(shiny::need(nrow(d) > 0,
                   paste0("No ", PIC_LABELS[[marker]], " predictions published.")))
    tot <- d[, .(s = sum(abundance)), by = sample_id]
    d <- merge(d, tot, by = "sample_id")
    d[, pct := 100 * abundance / s][, `:=`(abundance = NULL, s = NULL)]
    rk <- d[, .(p = sum(pct)), by = marker_id][order(-p)]$marker_id
    d[, marker_id := factor(fifelse(marker_id %in% head(rk, top), marker_id, "other"),
                            levels = c(rev(head(rk, top)), "other"))]
    d
}

#' One stacked bar per library, faceted by practice, in field order.
pic_stack_plot <- function(x, meta, marker, top) {
    d <- pic_shares(x, marker, top)
    d <- merge(d, meta, by = "sample_id")
    shiny::validate(shiny::need(nrow(d) > 0, "None of the published predictions match the pilot libraries."))
    d[, sample_id := factor(sample_id, levels = unique(meta$sample_id))]
    ggplot(d, aes(sample_id, pct, fill = marker_id)) +
        geom_col(width = 0.8) +
        facet_wrap(~ practice, scales = "free_x", nrow = 1) +
        scale_fill_brewer(palette = "Spectral", name = NULL) +
        labs(x = NULL, y = paste0("% of predicted ", PIC_LABELS[[marker]], " abundance")) +
        qc_theme() +
        theme(axis.text.x = element_text(angle = 90, size = 7))
}

#' Mean share per practice of the same table.
pic_practice_plot <- function(x, meta, marker, top) {
    d <- pic_shares(x, marker, top)
    d <- merge(d, meta, by = "sample_id")
    shiny::validate(shiny::need(nrow(d) > 0, "None of the published predictions match the pilot libraries."))
    bar <- d[, .(pct = mean(pct)), by = .(practice, marker_id)]
    ggplot(bar, aes(practice, pct, fill = marker_id)) +
        geom_col(width = 0.7) +
        scale_fill_brewer(palette = "Spectral", name = NULL) +
        labs(x = NULL, y = paste0("% of predicted ", PIC_LABELS[[marker]], ", mean per practice")) +
        qc_theme()
}

#' Read-weighted NSTI per library against step 12's 2.0 cut-off.
pic_nsti_plot <- function(nsti, meta) {
    d <- merge(nsti, meta, by = "sample_id")
    shiny::validate(shiny::need(nrow(d) > 0, "No per-library NSTI published."))
    d[, sample_id := factor(sample_id, levels = unique(meta$sample_id))]
    ggplot(d, aes(sample_id, weighted_nsti, fill = practice)) +
        geom_col(width = 0.8) +
        geom_hline(yintercept = 2, linetype = "dashed", colour = "#495057") +
        annotate("text", x = 0.6, y = 2.15, hjust = 0, size = 3, colour = "#495057",
                 label = "step 12 cut-off (NSTI 2)") +
        scale_fill_manual(values = FARM_COLOURS, name = NULL, drop = FALSE) +
        scale_y_continuous(expand = expansion(mult = c(0, 0.08))) +
        labs(x = NULL, y = "read-weighted NSTI") +
        qc_theme() +
        theme(axis.text.x = element_text(angle = 90, size = 7))
}

#' The step-12 summary as a two-column table: what went in, what came out, how well placed.
PIC_SUM_KEYS <- c(n_samples = "libraries", asvs = "ASVs in", reads = "reads in",
                  asvs_kept = "ASVs placed", reads_kept = "reads placed",
                  pct_reads_kept = "% reads placed", pct_reads_not_placed = "% reads not placed",
                  n_kos = "KOs predicted", n_ecs = "EC numbers predicted",
                  n_pathways = "pathways predicted", nsti_asv_median = "median ASV NSTI",
                  weighted_nsti_min = "min library NSTI", weighted_nsti_median = "median library NSTI",
                  weighted_nsti_max = "max library NSTI", placement_tool = "placement tool",
                  max_nsti = "NSTI cut-off", picrust2_version = "PICRUSt2 version",
                  source_dataset = "source dataset")

pic_sum_table <- function(s) {
    s <- s[1]
    keys <- intersect(names(PIC_SUM_KEYS), names(s))
    data.table(setting = unname(PIC_SUM_KEYS[keys]), value = as.character(unlist(s[, ..keys])))
}

#' The nitrogen-cycle test, one term at a time.
pic_da_table <- function(d, term = "farming_practices") {
    tt <- term
    d <- d[term == tt & level != ""]
    shiny::validate(shiny::need(nrow(d) > 0, "No rows for that contrast."))
    d <- d[order(q_value)][, .(ko, gene, process,
                               lfc = round(lfc, 3), se = round(se, 3),
                               p_value = signif(p_value, 3), q_value = signif(q_value, 3),
                               significant_q, tested, estimable)]
    setnames(d, "significant_q", "significant (q < 0.05)")
    d
}

# ---- The database browser ---------------------------------------------------------------------
# The published tables as they are, for the Browse database tab: a catalogue of every table and
# view, the pipeline's own description of each, and the rows up to a limit. This is the one place
# that shows a table without recomputing anything from it, so it reads through its own read-only
# connection: nothing here can write to the published database even by accident. The connection
# reopens whenever the pipeline replaces the file, exactly as db_con() above does.

db_ro <- local({
    con <- NULL; stamp <- NULL
    function() {
        f <- file.path(pipe_root(), "pipeline", "out", "database.db")
        st <- file.info(f)$mtime
        if (is.null(con) || !identical(st, stamp)) {
            if (!is.null(con)) try(DBI::dbDisconnect(con), silent = TRUE)
            con <<- dbConnect(RSQLite::SQLite(), f, readonly = TRUE)
            stamp <<- st
        }
        con
    }
})

#' Every table and view of the published database. The names are also the whitelist the browser's
#' SQL is built from: an identifier cannot be bound as a parameter, so a name that is not here
#' never reaches a query.
db_catalogue <- function() {
    as.data.table(dbGetQuery(db_ro(),
        "SELECT name, type FROM sqlite_master
         WHERE name NOT LIKE 'sqlite_%' AND type IN ('table', 'view')
         ORDER BY type, name"))
}

#' The picker's choices as two optgroups, tables first: the views are the analysis-ready slices
#' and are worth a browse of their own, but they should not bury the tables.
db_choices <- function() {
    d <- db_catalogue()
    out <- list(Tables = d$name[d$type == "table"])
    if (any(d$type == "view")) out$Views <- d$name[d$type == "view"]
    out
}

#' The about card: the pipeline's own description of the table where it publishes one, its size
#' and its shape. The dictionary documents the tables only, so views carry no description.
db_about <- function(name) {
    catalogue <- db_catalogue()
    if (!name %in% catalogue$name)
        stop("db_about: not a table or view of the database: ", name)
    d <- as.data.table(dbGetQuery(db_ro(),
        'SELECT table_description FROM data_dictionary WHERE "table" = ? LIMIT 1', list(name)))
    n <- dbGetQuery(db_ro(), sprintf('SELECT COUNT(*) AS n FROM "%s"', name))$n
    cols <- dbGetQuery(db_ro(), sprintf('PRAGMA table_info("%s")', name))
    list(type = catalogue$type[match(name, catalogue$name)],
         description = if (nrow(d) && !is.na(d$table_description[1]))
             d$table_description[1] else NULL,
         n_rows = n, n_cols = nrow(cols))
}

#' The dictionary card: every column of the table as the database holds it, with the pipeline's
#' dtype and description where the dictionary carries one. Views and computed columns can have no
#' SQLite type and no dictionary entry; those cells stay empty rather than guessed.
db_dictionary <- function(name) {
    cols <- as.data.table(dbGetQuery(db_ro(), sprintf('PRAGMA table_info("%s")', name)))
    dict <- as.data.table(dbGetQuery(db_ro(),
        'SELECT "column", dtype, description FROM data_dictionary WHERE "table" = ?', list(name)))
    d <- cols[, .(name, type)]
    if (nrow(dict)) {
        idx <- match(d$name, dict$column)
        d[, dtype := dict$dtype[idx]]
        d[, description := dict$description[idx]]
    } else {
        d[, `:=`(dtype = NA_character_, description = NA_character_)]
    }
    d[, .(column = name, dtype = fcoalesce(dtype, type), description = fcoalesce(description, ""))]
}

#' The grid's rows: the table up to a limit, in the database's own order. A browser that fetched
#' whole tables would hang on the largest of them, so the limit is the point; the grid and its
#' download carry the same rows.
db_fetch <- function(name, limit = 1000L) {
    if (!name %in% db_catalogue()$name)
        stop("db_fetch: not a table or view of the database: ", name)
    as.data.table(dbGetQuery(db_ro(),
        sprintf('SELECT * FROM "%s" LIMIT ?', name), list(as.integer(limit))))
}
