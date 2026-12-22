-- ============================================================
-- database.sql - the structure of pipeline/out/database.db
--
-- The publish stage executes this file, then appends the rows; dbAppendTable checks column
-- names, so a table that drifts from this file fails the run. Change a table's
-- columns there and here in the same commit. SQLite types are hints, not constraints,
-- but keys are real: the four dimension tables carry PRIMARY KEYs and every child table
-- carries FOREIGN KEYs to them, enforced at build time (stage.R sets
-- PRAGMA foreign_keys = ON and asserts PRAGMA foreign_key_check is empty, so the run
-- fails rather than publish a dangling reference). Deliberately NOT keyed:
--   libraries.sample_id     - libraries with in_pipeline = 0 have no sample, by design;
--   taxa_abundance.scope_id - polymorphic (a sample_id, a date, a year, or an "a | b"
--                             combination depending on scope), so SQLite cannot express
--                             the join; only scope = 'sample' rows point at samples, and
--                             the v_ta_* views join those by hand;
--   samples.plot vs plot_history - the plot label ('B1 (baseline)') and the parcel
--                             number (veldnr) are different key formats;
--   soil_chemistry.sample_id, soil_moisture_ash.sample_id - a soil sample that was
--                             never sequenced has no samples row, so a foreign key
--                             would dangle by design; the readers in 60_soil.R enforce
--                             one row per sample instead.
-- 32 tables, 11 declared indexes (plus the primary-key indexes), 14 views.
-- ============================================================

CREATE TABLE `alpha_tests` (
  `analysis` TEXT,
  `variable` TEXT,
  `strata` TEXT,
  `metric` TEXT,
  `n_samples` INTEGER,
  `n_units` INTEGER,
  `n_groups` INTEGER,
  `permutation` TEXT,
  `n_arrangements` TEXT, -- the count can exceed 64-bit integers, TEXT keeps one storage class
  `min_p` REAL,
  `kruskal_H` REAL,
  `p_value` REAL,
  `p_value_samplewise` REAL,
  `amplicon` TEXT,
  `test` TEXT,
  `unit` TEXT,
  `caveat` TEXT
);

CREATE TABLE `beta_axes` (
  `amplicon` TEXT,
  `distance` TEXT,
  `axis` INTEGER,
  `axis_name` TEXT,
  `var_explained` REAL
);

CREATE TABLE `beta_ordination` (
  `amplicon` TEXT,
  `distance` TEXT,
  `sample_id` TEXT,
  `pc1` REAL,
  `pc2` REAL,
  `pc3` REAL,
  `pc4` REAL,
  `pc5` REAL,
  `pc6` REAL,
  `pc7` REAL,
  `pc8` REAL,
  `pc9` REAL,
  `pc10` REAL,
  FOREIGN KEY (`amplicon`, `sample_id`) REFERENCES `samples` (`amplicon`, `sample_id`)
);

CREATE TABLE `beta_pairwise` (
  `amplicon` TEXT,
  `distance` TEXT,
  `sample_a` TEXT,
  `sample_b` TEXT,
  `beta_distance` REAL,
  `a_sampling_date` TEXT,
  `a_year` INTEGER,
  `a_sample_type` TEXT,
  `a_farming_practices` TEXT,
  `a_covered_crop` TEXT,
  `a_block` TEXT,
  `a_plot` TEXT,
  `a_core` INTEGER,
  `a_plot_date_unit` TEXT,
  `a_field_sample_name` TEXT,
  `b_sampling_date` TEXT,
  `b_year` INTEGER,
  `b_sample_type` TEXT,
  `b_farming_practices` TEXT,
  `b_covered_crop` TEXT,
  `b_block` TEXT,
  `b_plot` TEXT,
  `b_core` INTEGER,
  `b_plot_date_unit` TEXT,
  `b_field_sample_name` TEXT,
  `same_plot` INTEGER,
  `same_plot_date` INTEGER,
  `same_block` INTEGER,
  `same_date` INTEGER,
  `same_farming` INTEGER,
  `both_labelled` INTEGER,
  FOREIGN KEY (`amplicon`, `sample_a`) REFERENCES `samples` (`amplicon`, `sample_id`),
  FOREIGN KEY (`amplicon`, `sample_b`) REFERENCES `samples` (`amplicon`, `sample_id`)
);

CREATE TABLE `beta_partition` (
  `amplicon` TEXT,
  `unit` TEXT,
  `rank` TEXT,
  `transform` TEXT,
  `model` TEXT,
  `dropped_terms` TEXT,
  `n_units` INTEGER,
  `n_practices` INTEGER,
  `n_blocks` INTEGER,
  `n_dates` INTEGER,
  `n_terms` INTEGER,
  `term` TEXT,
  `kind` TEXT,
  `r2` REAL,
  `r2_adj` REAL,
  `f_value` REAL,
  `p_value` REAL,
  `permutation_scheme` TEXT,
  `n_permutations` INTEGER,
  `detail` TEXT
);

CREATE TABLE `beta_tests` (
  `analysis` TEXT,
  `variable` TEXT,
  `strata` TEXT,
  `distance` TEXT,
  `n_samples` INTEGER,
  `n_units` INTEGER,
  `n_groups` INTEGER,
  `permutation` TEXT,
  `n_arrangements` TEXT, -- the count can exceed 64-bit integers, TEXT keeps one storage class
  `min_p` REAL,
  `permanova_pseudo_F` REAL,
  `permanova_p` REAL,
  `permanova_p_samplewise` REAL,
  `permdisp_F` REAL,
  `permdisp_p` REAL,
  `permdisp_p_samplewise` REAL,
  `amplicon` TEXT,
  `test` TEXT,
  `unit` TEXT,
  `caveat` TEXT
);

CREATE TABLE `beta_within` (
  `amplicon` TEXT,
  `distance` TEXT,
  `scope_id` TEXT,
  `scope` TEXT,
  `n_pairs_within` INTEGER,
  `mean_distance_within` REAL,
  `median_distance_within` REAL
);

CREATE TABLE `da_functional` (
  `ko` TEXT,
  `gene` TEXT,
  `process` TEXT,
  `term` TEXT,
  `level` TEXT,
  `reference` TEXT,
  `contrast` TEXT,
  `tested` INTEGER,
  `estimable` INTEGER,
  `lfc` REAL,
  `se` REAL,
  `W` REAL,
  `p_value` REAL,
  `q_value` REAL,
  `significant_q` INTEGER,
  `passed_sensitivity` INTEGER,
  `significant` INTEGER,
  `source_file` TEXT,
  `amplicon` TEXT,
  `ko_set` TEXT,
  `analysis` TEXT
);

CREATE TABLE `da_qiime` (
  `method` TEXT,
  `amplicon` TEXT,
  `variable` TEXT,
  `rank` TEXT,
  `taxon` TEXT,
  `taxon_lineage` TEXT,
  `level` TEXT,
  `reference` TEXT,
  `contrast` TEXT,
  `is_tested_variable` INTEGER,
  `estimable` INTEGER,
  `lfc` REAL,
  `se` REAL,
  `W` REAL,
  `pvalue` REAL,
  `qvalue` REAL,
  `significant` INTEGER,
  `significant_q` INTEGER,
  `passed_sensitivity` INTEGER,
  `is_label_primary` INTEGER,
  `n_lineages_per_label` INTEGER,
  `source_file` TEXT,
  `term` TEXT,
  FOREIGN KEY (`amplicon`, `rank`, `taxon`) REFERENCES `taxa` (`amplicon`, `rank`, `taxon`)
);

CREATE TABLE `da_sensitivity` (
  `amplicon` TEXT,
  `variable` TEXT,
  `rank` TEXT,
  `taxon` TEXT,
  `taxon_lineage` TEXT,
  `contrast` TEXT,
  `estimable` INTEGER,
  `lfc` REAL,
  `se` REAL,
  `pvalue` REAL,
  `qvalue` REAL,
  `significant_q` INTEGER,
  `passed_sensitivity` INTEGER,
  `significant` INTEGER,
  `is_label_primary` INTEGER,
  `n_lineages_per_label` INTEGER,
  `source_file` TEXT,
  `detail` TEXT,
  FOREIGN KEY (`amplicon`, `rank`, `taxon`) REFERENCES `taxa` (`amplicon`, `rank`, `taxon`)
);

CREATE TABLE `data_dictionary` (
  `table` TEXT,
  `table_description` TEXT,
  `column` TEXT,
  `dtype` TEXT,
  `description` TEXT
);

CREATE TABLE `design_balance` (
  `amplicon` TEXT,
  `unit` TEXT,
  `factor` TEXT,
  `level` TEXT,
  `block` TEXT,
  `observations` INTEGER,
  `units` INTEGER,
  `libraries` INTEGER,
  `plots` INTEGER,
  `cores` INTEGER,
  `n_pooled_units` INTEGER,
  `n_dates` INTEGER,
  `blocks_present` INTEGER
);

CREATE TABLE `indicator_species` (
  `amplicon` TEXT,
  `rank` TEXT,
  `taxon` TEXT,
  `indicator_practice` TEXT,
  `indicator_value` REAL,
  `p_value` REAL,
  `permutation_scheme` TEXT,
  `n_permutations` INTEGER,
  `n_units` INTEGER,
  `n_genera_tested` INTEGER,
  `mean_count_conventional` REAL,
  `mean_count_regenerative` REAL,
  `prevalence_conventional` REAL,
  `prevalence_regenerative` REAL,
  `detail` TEXT,
  FOREIGN KEY (`amplicon`, `rank`, `taxon`) REFERENCES `taxa` (`amplicon`, `rank`, `taxon`)
);

CREATE TABLE `libraries` (
  `amplicon` TEXT,
  `sample_id` TEXT,
  `sampling_date` TEXT,
  `block` TEXT,
  `plot` TEXT,
  `core` INTEGER,
  `plot_date_unit` TEXT,
  `in_pipeline` INTEGER,
  `raw_reads` INTEGER,
  `read_pairs_trimmed` INTEGER,
  `pct_trimmed` REAL,
  `reads_denoised` INTEGER,
  `pct_filtered` REAL,
  `reads_filtered` INTEGER,
  `reads_unassigned` INTEGER,
  `rarefied_at` INTEGER,
  `gdna_id` INTEGER,
  `soil_sample_name` TEXT,
  `technician` TEXT,
  `pcr1_cycles` INTEGER,
  `pcr2_cycles` INTEGER,
  `index_i7` TEXT,
  `index_i5` TEXT,
  `xt_index_set` TEXT,
  `seq_lib_number` INTEGER,
  `stock_conc_nm` REAL,
  `vol_for_pool_ul` REAL,
  `pool_input_pmol` REAL,
  `desired_share_of_reads` INTEGER,
  `final_pool_conc_nm` REAL,
  `final_pool_conc_ng_ul` REAL,
  `pcr1_nanodrop_ng_ul` REAL,
  `pcr1_a260_a280` REAL,
  `pcr1_a260_a230` REAL,
  `pcr1_ratios_sane` INTEGER,
  `pcr2_qubit_ng_ul` REAL,
  `avg_size_nt` INTEGER,
  `dilution` INTEGER,
  `gdna_pool_note` TEXT,
  `source_sheet` TEXT,
  `gDNA_concentration` REAL,
  `A260_A280` REAL,
  `A260_A230` REAL
);

CREATE TABLE `picrust2_abundance` (
  `amplicon` TEXT,
  `sample_id` TEXT,
  `marker` TEXT,
  `marker_id` TEXT,
  `abundance` REAL,
  FOREIGN KEY (`amplicon`, `sample_id`) REFERENCES `samples` (`amplicon`, `sample_id`)
);

CREATE TABLE `plot_history` (
  `block` TEXT NOT NULL,
  `veldnr` INTEGER NOT NULL,
  `practice_map` TEXT,
  `period_key` TEXT NOT NULL,
  `period` TEXT,
  `period_start` TEXT,
  `period_end` TEXT,
  `management` TEXT,
  `crop_group` TEXT,
  `amendment` INTEGER,
  `under_sown` INTEGER,
  `flood_window` INTEGER,
  PRIMARY KEY (`block`, `veldnr`, `period_key`)
);

CREATE TABLE `plot_manifest` (
  `file` TEXT,
  `section` TEXT,
  `name` TEXT,
  `title` TEXT,
  `caption` TEXT,
  `amplicon` TEXT,
  `source_tables` TEXT,
  `n_rows` INTEGER,
  `wrote` INTEGER,
  `error` TEXT,
  `draw_warnings` TEXT
);

CREATE TABLE `plot_position` (
  `block` TEXT,
  `veldnr` INTEGER,
  `practice_map` TEXT,
  `run_id` TEXT,
  `run_slot` INTEGER,
  `run_position` INTEGER,
  `run_length` INTEGER,
  `n_runs` INTEGER,
  `n_runs_practice` INTEGER,
  `block_first` INTEGER,
  `block_last` INTEGER,
  `n_units` INTEGER,
  `n_dates` INTEGER,
  `n_libraries` INTEGER,
  `practice_in_metadata` TEXT,
  `practice_agrees_with_metadata` INTEGER,
  `block_raw` TEXT,
  `practice_raw` TEXT,
  `layout_block` TEXT,
  `layout_crop_slot` INTEGER,
  `layout_practice` TEXT
);

CREATE TABLE `power_mde` (
  `amplicon` TEXT,
  `method` TEXT,
  `variable` TEXT,
  `rank` TEXT,
  `contrast` TEXT,
  `power_target` REAL,
  `kind` TEXT,
  `true_logfc` REAL,
  `true_fold` REAL,
  `se_logfc` REAL,
  `mde_logfc` REAL,
  `mde_fold` REAL,
  `mde_logfc_low` REAL,
  `mde_logfc_high` REAL,
  `mde_fold_low` REAL,
  `mde_fold_high` REAL,
  `power_analytic` REAL,
  `power_typical_genus` REAL,
  `n_taxa_tested` INTEGER,
  `n_significant_observed` INTEGER,
  `min_p_observed` REAL,
  `min_q_observed` REAL,
  `p_threshold` REAL,
  `method_note` TEXT
);

CREATE TABLE `qc_samples` (
  `amplicon` TEXT,
  `sample_id` TEXT,
  `import_read_pairs` INTEGER,
  `retention_04` REAL,
  `retention_04b` REAL,
  `retention_06` REAL,
  `retention_08` REAL,
  `reads_after_08` INTEGER,
  `weighted_nsti` REAL,
  `replicate_bc` REAL,
  `replicate_bc_pct` REAL,
  `import_rel` REAL,
  `retention_04_rel` REAL,
  `retention_04b_rel` REAL,
  `retention_06_rel` REAL,
  `retention_08_rel` REAL,
  `final_rel` REAL,
  `flag_import` TEXT,
  `flag_retention_04` TEXT,
  `flag_retention_04b` TEXT,
  `flag_retention_06` TEXT,
  `flag_retention_08` TEXT,
  `flag_final` TEXT,
  `flag_nsti` TEXT,
  `flag_replicate` TEXT,
  `excluded_step10` INTEGER,
  `verdict` TEXT,
  `reasons` TEXT,
  FOREIGN KEY (`amplicon`, `sample_id`) REFERENCES `samples` (`amplicon`, `sample_id`)
);

CREATE TABLE `rarefaction` (
  `sample_id` TEXT,
  `amplicon` TEXT,
  `metric` TEXT,
  `depth` INTEGER,
  `iter` INTEGER,
  `value` REAL,
  `sampling_date` TEXT,
  `year` INTEGER,
  `sample_type` TEXT,
  `farming_practices` TEXT,
  `covered_crop` TEXT,
  `block` TEXT,
  `plot` TEXT,
  `core` INTEGER,
  `plot_date_unit` TEXT,
  `field_sample_name` TEXT,
  FOREIGN KEY (`amplicon`, `sample_id`) REFERENCES `samples` (`amplicon`, `sample_id`)
);

CREATE TABLE `results_summary` (
  `analysis` TEXT,
  `amplicon` TEXT,
  `test` TEXT,
  `status` TEXT,
  `n_tests` INTEGER,
  `n_significant` INTEGER,
  `min_p_or_q` REAL,
  `detail` TEXT,
  `alpha` REAL,
  `p_adjust` TEXT,
  `top_n_da` INTEGER,
  `composition_top` TEXT,
  `ordination` TEXT,
  `design_graph` TEXT,
  `design_file` TEXT,
  `texts_file` TEXT,
  `rendered` TEXT,
  `code_commit` TEXT,
  `code_describe` TEXT,
  `code_dirty` TEXT
);

CREATE TABLE `run_info` (
  `setting` TEXT,
  `value` TEXT
);

CREATE TABLE `samples` (
  `amplicon` TEXT NOT NULL,
  `sample_id` TEXT NOT NULL,
  `sampling_date` TEXT,
  `year` INTEGER,
  `sample_type` TEXT,
  `farming_practices` TEXT,
  `covered_crop` TEXT,
  `block` TEXT,
  `plot` TEXT,
  `core` INTEGER,
  `plot_date_unit` TEXT,
  `field_sample_name` TEXT,
  `raw_reads` INTEGER,
  `read_pairs_trimmed` INTEGER,
  `pct_trimmed` REAL,
  `reads_denoised` INTEGER,
  `pct_filtered` REAL,
  `reads_filtered` INTEGER,
  `reads_unassigned` INTEGER,
  `reads_eukaryota` INTEGER,
  `reads_mitochondria` INTEGER,
  `reads_chloroplast` INTEGER,
  `rarefied_at` INTEGER,
  `excluded_as_outlier` INTEGER,
  `shannon` REAL,
  `evenness` REAL,
  `observed_features` INTEGER,
  `faith_pd` REAL,
  `n_genera_observed` INTEGER,
  `top_genus` TEXT,
  `top_genus_pct` REAL,
  `primary_distance` TEXT,
  `pc1` REAL,
  `pc2` REAL,
  `pc3` REAL,
  `pc4` REAL,
  `pc1_var_explained` REAL,
  `pc2_var_explained` REAL,
  `gDNA_concentration` REAL,
  `A260_A280` REAL,
  `A260_A230` REAL,
  `pct_denoised` REAL,
  `read_pairs_itsxpress` INTEGER,
  `pct_itsxpress` REAL,
  `reads_non_fungal` INTEGER,
  `veldnr_first` INTEGER,
  `veldnr_last` INTEGER,
  `n_veldnr` INTEGER,
  `veldnr_center` REAL,
  `pooled_parcels` INTEGER,
  `spatial_unit` TEXT,
  `run_id` TEXT,
  `run_slot` INTEGER,
  `run_position` INTEGER,
  `run_length` INTEGER,
  `practice_map_plot` TEXT,
  PRIMARY KEY (`amplicon`, `sample_id`)
);

CREATE TABLE `scope_metrics` (
  `scope_id` TEXT,
  `metric` TEXT,
  `scope` TEXT,
  `n` INTEGER,
  `mean` REAL,
  `sd` REAL,
  `se` REAL,
  `min` REAL,
  `median` REAL,
  `max` REAL,
  `amplicon` TEXT,
  `metric_type` TEXT,
  `ci_low` REAL,
  `ci_high` REAL
);

CREATE TABLE `soil_chemistry` (
  `sample_id` TEXT,
  `sampling_date` TEXT,
  `icp_run` TEXT,
  `As` REAL,
  `Bi` REAL,
  `Ca` REAL,
  `Cd` REAL,
  `Co` REAL,
  `Cr` REAL,
  `Cu` REAL,
  `In` REAL,
  `K` REAL,
  `Mg` REAL,
  `Mn` REAL,
  `Na` REAL,
  `Ni` REAL,
  `P` REAL,
  `Pb` REAL,
  `Sc` REAL,
  `Y` REAL,
  `Zn` REAL,
  `qc_note` TEXT
);

CREATE TABLE `soil_moisture_ash` (
  `sample_id` TEXT,
  `sampling_date` TEXT,
  `moisture_pct` REAL,
  `moisture_sd` REAL,
  `moisture_n` INTEGER,
  `ash_pct` REAL,
  `ash_sd` REAL,
  `ash_n` INTEGER,
  `remark` TEXT
);

CREATE TABLE `soil_correlations` (
  `amplicon` TEXT,
  `metric` TEXT,
  `soil_var` TEXT,
  `stratum` TEXT,
  `n` INTEGER,
  `rho` REAL,
  `p` REAL,
  `q` REAL,
  `significant` INTEGER,
  `caveat` TEXT,
  PRIMARY KEY (`amplicon`, `metric`, `soil_var`, `stratum`)
);

CREATE TABLE `spatial_structure` (
  `amplicon` TEXT,
  `unit` TEXT,
  `rank` TEXT,
  `transform` TEXT,
  `test` TEXT,
  `variable` TEXT,
  `spatial_band_parcels` INTEGER,
  `statistic` REAL,
  `p_value` REAL,
  `p_kind` TEXT,
  `permutation_scheme` TEXT,
  `n_permutations` INTEGER,
  `n_units` INTEGER,
  `detail` TEXT,
  `block` TEXT,
  `n_axes` INTEGER,
  `n_runs` INTEGER,
  `n_runs_regenerative` INTEGER
);

CREATE TABLE `step_summaries` (
  `amplicon` TEXT,
  `targets` TEXT,
  `n_samples` INTEGER,
  `total_read_pairs` INTEGER,
  `min_read_pairs` INTEGER,
  `max_read_pairs` INTEGER,
  `mean_read_pairs` INTEGER,
  `step` TEXT,
  `source_file` TEXT,
  `region` TEXT,
  `taxa` TEXT,
  `read_pairs_in` INTEGER,
  `read_pairs_out` INTEGER,
  `pct_retained` REAL,
  `min_sample_pct` REAL,
  `n_threads` INTEGER,
  `mode` TEXT,
  `total_before` INTEGER,
  `total_after` INTEGER,
  `error_rate` REAL,
  `overlap` INTEGER,
  `direction` TEXT,
  `trunc_len` INTEGER,
  `quality_at_trunc_len` INTEGER,
  `quantile` INTEGER,
  `min_quality` INTEGER,
  `n_subsampled` INTEGER,
  `max_position_summarized` INTEGER,
  `note` TEXT,
  `input` TEXT,
  `dada2_settings` TEXT,
  `n_features` INTEGER,
  `total_input` INTEGER,
  `total_non_chimeric` INTEGER,
  `reference` TEXT,
  `confidence` REAL,
  `total_reads` INTEGER,
  `pct_reads_unassigned` REAL,
  `pct_reads_to_phylum` REAL,
  `pct_reads_to_genus` REAL,
  `pct_reads_non_target` REAL,
  `pct_reads_mitochondria` REAL,
  `pct_reads_chloroplast` REAL,
  `asvs_before` INTEGER,
  `asvs_after` INTEGER,
  `reads_before` INTEGER,
  `reads_after` INTEGER,
  `pct_reads_kept` REAL,
  `feature_order` TEXT,
  `asvs_unassigned` INTEGER,
  `reads_unassigned` INTEGER,
  `asvs_eukaryota` INTEGER,
  `reads_eukaryota` INTEGER,
  `asvs_mitochondria` INTEGER,
  `reads_mitochondria` INTEGER,
  `asvs_chloroplast` INTEGER,
  `reads_chloroplast` INTEGER,
  `asvs_non_fungal` INTEGER,
  `reads_non_fungal` INTEGER,
  `n_asvs_table` INTEGER,
  `n_tips` INTEGER,
  `alignment_length` INTEGER,
  `masked_alignment_length` INTEGER,
  `pct_columns_kept` REAL,
  `phylogenetic` INTEGER,
  `sampling_depth` INTEGER,
  `depth_setting` TEXT,
  `advised_depth` INTEGER,
  `low_outliers` TEXT,
  `min_sample_reads` INTEGER,
  `median_sample_reads` INTEGER,
  `n_samples_rarefied` INTEGER,
  `samples_dropped` TEXT,
  `comparisons_run` TEXT,
  `comparisons_skipped` INTEGER,
  `variable` TEXT,
  `n_groups` INTEGER,
  `groups_left_out` INTEGER,
  `samples_excluded_step10` TEXT,
  `collapse_level` INTEGER,
  `n_genus_features` INTEGER,
  `n_genera_tested` INTEGER,
  `n_contrasts` INTEGER,
  `n_significant_pairs` INTEGER,
  `n_significant_genera` INTEGER,
  `p_adjust` TEXT,
  `conserve` INTEGER,
  `design_file` TEXT,
  `permutations` INTEGER,
  `analyses_run` TEXT,
  `analyses_skipped` TEXT,
  `analysis` TEXT,
  `rank` TEXT,
  `exploratory` INTEGER,
  `tested` INTEGER,
  `fixed_effects` TEXT,
  `random_effects` TEXT,
  `n_plots` INTEGER,
  `n_levels` INTEGER,
  `levels_left_out` TEXT,
  `covariates_dropped` TEXT,
  `n_taxa_tested` INTEGER,
  `n_not_estimable` INTEGER,
  `n_structural_zero_taxa` INTEGER,
  `n_significant_taxa` INTEGER,
  `n_significant_taxa_q_only` INTEGER,
  `alpha` REAL,
  `prevalence_cut` REAL,
  `structural_zeros` INTEGER,
  `diff_robust` TEXT,
  `asymptotic_cutoff` TEXT,
  `n_pass` INTEGER,
  `n_warn` INTEGER,
  `n_fail` INTEGER,
  `n_excluded_step10` INTEGER,
  `import_rel_warn` INTEGER,
  `import_rel_fail` INTEGER,
  `retention_rel_warn` INTEGER,
  `retention_rel_fail` INTEGER,
  `final_rel_warn` INTEGER,
  `final_rel_fail` INTEGER,
  `weighted_nsti_warn` INTEGER,
  `weighted_nsti_fail` INTEGER,
  `replicate_bc_pct_warn` INTEGER,
  `replicate_bc_pct_fail` INTEGER,
  `rendered` TEXT,
  `test` TEXT,
  `status` TEXT,
  `n_tests` INTEGER,
  `n_significant` INTEGER,
  `min_p_or_q` REAL,
  `detail` TEXT,
  `top_n_da` INTEGER,
  `composition_top` TEXT,
  `ordination` TEXT,
  `design_graph` TEXT,
  `texts_file` TEXT,
  `code_commit` TEXT,
  `code_describe` TEXT,
  `code_dirty` TEXT,
  `include` TEXT,
  `exclude` TEXT,
  `target` TEXT,
  `asvs_non_eukaryote` INTEGER,
  `reads_non_eukaryote` INTEGER,
  `asvs_non_nematode` INTEGER,
  `reads_non_nematode` INTEGER,
  `asvs_nematomorpha` INTEGER,
  `reads_nematomorpha` INTEGER,
  `ko_set` TEXT,
  `n_kos_in_set` INTEGER,
  `n_kos_predicted` INTEGER,
  `kos_absent` TEXT,
  `n_kos_tested` INTEGER,
  `n_significant_kos` INTEGER,
  `n_significant_kos_q_only` INTEGER,
  `significant_genes` TEXT,
  `rounding` TEXT,
  `n_values_rounded_to_zero` INTEGER,
  `min_kos` INTEGER,
  `ko_table_uuid` TEXT,
  `ko_sets_file` TEXT,
  `ko_sets_sha256` TEXT,
  `asvs` INTEGER,
  `reads` INTEGER,
  `asvs_kept` INTEGER,
  `reads_kept` INTEGER,
  `asvs_nsti_above_max` INTEGER,
  `reads_nsti_above_max` INTEGER,
  `pct_reads_nsti_above_max` REAL,
  `asvs_not_placed` INTEGER,
  `reads_not_placed` INTEGER,
  `pct_reads_not_placed` REAL,
  `asvs_kept_bacteria` INTEGER,
  `pct_reads_kept_bacteria` REAL,
  `asvs_kept_archaea` INTEGER,
  `pct_reads_kept_archaea` REAL,
  `nsti_asv_median` REAL,
  `nsti_asv_p90` REAL,
  `weighted_nsti_min` REAL,
  `weighted_nsti_median` REAL,
  `weighted_nsti_max` REAL,
  `n_kos` INTEGER,
  `n_ecs` INTEGER,
  `n_pathways` INTEGER,
  `placement_tool` TEXT,
  `hsp_method` TEXT,
  `max_nsti` INTEGER,
  `min_align` REAL,
  `edge_exponent` REAL,
  `skip_minpath` INTEGER,
  `no_gap_fill` INTEGER,
  `skip_norm` INTEGER,
  `chunk_size` INTEGER,
  `q2_picrust2_version` TEXT,
  `picrust2_version` TEXT,
  `shim_recursion_limit` INTEGER,
  `qc_retention_08` TEXT
);

CREATE TABLE `taxa` (
  `amplicon` TEXT NOT NULL,
  `rank` TEXT NOT NULL,
  `taxon` TEXT NOT NULL,
  `n_asvs` INTEGER,
  `n_lineages` INTEGER,
  `n_samples` INTEGER,
  `pct_samples` REAL,
  `total_reads` INTEGER,
  `pct_of_filtered_reads` REAL,
  `mean_sample_pct` REAL,
  `max_sample_pct` REAL,
  `assigned_to` TEXT,
  `domain` TEXT,
  `kingdom` TEXT,
  `phylum` TEXT,
  `class` TEXT,
  `order` TEXT,
  `family` TEXT,
  `genus` TEXT,
  `species` TEXT,
  `hypothesis` TEXT,
  `lineage_example` TEXT,
  PRIMARY KEY (`amplicon`, `rank`, `taxon`)
);

CREATE TABLE `taxa_abundance` (
  `amplicon` TEXT NOT NULL,
  `rank` TEXT NOT NULL,
  `taxon` TEXT NOT NULL,
  `reads` INTEGER,
  `n_samples_in_scope` INTEGER,
  `pct` REAL,
  `scope` TEXT NOT NULL,
  `scope_id` TEXT NOT NULL,
  `rank_in_scope` INTEGER,
  PRIMARY KEY (`amplicon`, `rank`, `scope`, `scope_id`, `taxon`)
);

-- indexes

CREATE INDEX beta_key   ON beta_ordination (amplicon, distance);

CREATE INDEX pic_key    ON picrust2_abundance (amplicon, marker, sample_id);

CREATE INDEX daq_key    ON da_qiime (method, amplicon, variable, taxon);

CREATE INDEX das_key    ON da_sensitivity (amplicon, rank, taxon);

CREATE INDEX power_key  ON power_mde (amplicon, kind, true_logfc);

CREATE INDEX rare_key   ON rarefaction (amplicon, metric, sample_id);

CREATE INDEX samp_farm  ON samples (amplicon, farming_practices, sampling_date);

CREATE INDEX samp_key   ON samples (amplicon, sample_id);

CREATE INDEX ta_key    ON taxa_abundance (amplicon, rank, scope, scope_id);

CREATE INDEX ta_taxon   ON taxa_abundance (amplicon, rank, taxon);

CREATE INDEX taxa_key   ON taxa (amplicon, rank, taxon);

-- views. The v_ta_* views re-aggregate taxa_abundance's materialized sample rows into
-- the eight derived scopes, with the same columns as the table. Two rules they share
-- with build_taxa_abundance() in 30_tables.R: pct is taken over every taxon in the
-- scope, BEFORE the single-library rows are dropped by the WHERE clause of the three
-- views that mix the date with something else; and GROUP BY repeats the scope_id
-- expression, because a bare scope_id would bind to a.scope_id (the sample id) and
-- silently group by library instead of by scope.

CREATE VIEW v_ta_date AS
SELECT amplicon, rank, 'date' AS scope, scope_id, taxon, reads, n_samples_in_scope, pct,
       ROW_NUMBER() OVER (PARTITION BY amplicon, rank, scope_id ORDER BY reads DESC, taxon) AS rank_in_scope
FROM (
  SELECT *, ROUND(100.0 * reads / SUM(reads) OVER (PARTITION BY amplicon, rank, scope_id), 4) AS pct
  FROM (
    SELECT a.amplicon, a.rank, CAST(s.sampling_date AS TEXT) AS scope_id, a.taxon,
           SUM(a.reads) AS reads, COUNT(DISTINCT a.scope_id) AS n_samples_in_scope
    FROM taxa_abundance a
    JOIN samples s ON s.amplicon = a.amplicon AND s.sample_id = a.scope_id
    WHERE a.scope = 'sample' AND s.sampling_date IS NOT NULL AND s.sampling_date <> ''
    GROUP BY a.amplicon, a.rank, CAST(s.sampling_date AS TEXT), a.taxon
  )
);

CREATE VIEW v_ta_year AS
SELECT amplicon, rank, 'year' AS scope, scope_id, taxon, reads, n_samples_in_scope, pct,
       ROW_NUMBER() OVER (PARTITION BY amplicon, rank, scope_id ORDER BY reads DESC, taxon) AS rank_in_scope
FROM (
  SELECT *, ROUND(100.0 * reads / SUM(reads) OVER (PARTITION BY amplicon, rank, scope_id), 4) AS pct
  FROM (
    SELECT a.amplicon, a.rank, CAST(s.year AS TEXT) AS scope_id, a.taxon,
           SUM(a.reads) AS reads, COUNT(DISTINCT a.scope_id) AS n_samples_in_scope
    FROM taxa_abundance a
    JOIN samples s ON s.amplicon = a.amplicon AND s.sample_id = a.scope_id
    WHERE a.scope = 'sample' AND s.year IS NOT NULL AND s.year <> ''
    GROUP BY a.amplicon, a.rank, CAST(s.year AS TEXT), a.taxon
  )
);

CREATE VIEW v_ta_farming AS
SELECT amplicon, rank, 'farming' AS scope, scope_id, taxon, reads, n_samples_in_scope, pct,
       ROW_NUMBER() OVER (PARTITION BY amplicon, rank, scope_id ORDER BY reads DESC, taxon) AS rank_in_scope
FROM (
  SELECT *, ROUND(100.0 * reads / SUM(reads) OVER (PARTITION BY amplicon, rank, scope_id), 4) AS pct
  FROM (
    SELECT a.amplicon, a.rank, CAST(s.farming_practices AS TEXT) AS scope_id, a.taxon,
           SUM(a.reads) AS reads, COUNT(DISTINCT a.scope_id) AS n_samples_in_scope
    FROM taxa_abundance a
    JOIN samples s ON s.amplicon = a.amplicon AND s.sample_id = a.scope_id
    WHERE a.scope = 'sample' AND s.farming_practices IS NOT NULL AND s.farming_practices <> ''
    GROUP BY a.amplicon, a.rank, CAST(s.farming_practices AS TEXT), a.taxon
  )
);

CREATE VIEW v_ta_block AS
SELECT amplicon, rank, 'block' AS scope, scope_id, taxon, reads, n_samples_in_scope, pct,
       ROW_NUMBER() OVER (PARTITION BY amplicon, rank, scope_id ORDER BY reads DESC, taxon) AS rank_in_scope
FROM (
  SELECT *, ROUND(100.0 * reads / SUM(reads) OVER (PARTITION BY amplicon, rank, scope_id), 4) AS pct
  FROM (
    SELECT a.amplicon, a.rank, CAST(s.block AS TEXT) AS scope_id, a.taxon,
           SUM(a.reads) AS reads, COUNT(DISTINCT a.scope_id) AS n_samples_in_scope
    FROM taxa_abundance a
    JOIN samples s ON s.amplicon = a.amplicon AND s.sample_id = a.scope_id
    WHERE a.scope = 'sample' AND s.block IS NOT NULL AND s.block <> ''
    GROUP BY a.amplicon, a.rank, CAST(s.block AS TEXT), a.taxon
  )
);

CREATE VIEW v_ta_crop AS
SELECT amplicon, rank, 'crop' AS scope, scope_id, taxon, reads, n_samples_in_scope, pct,
       ROW_NUMBER() OVER (PARTITION BY amplicon, rank, scope_id ORDER BY reads DESC, taxon) AS rank_in_scope
FROM (
  SELECT *, ROUND(100.0 * reads / SUM(reads) OVER (PARTITION BY amplicon, rank, scope_id), 4) AS pct
  FROM (
    SELECT a.amplicon, a.rank, CAST(s.covered_crop AS TEXT) AS scope_id, a.taxon,
           SUM(a.reads) AS reads, COUNT(DISTINCT a.scope_id) AS n_samples_in_scope
    FROM taxa_abundance a
    JOIN samples s ON s.amplicon = a.amplicon AND s.sample_id = a.scope_id
    WHERE a.scope = 'sample' AND s.covered_crop IS NOT NULL AND s.covered_crop <> ''
    GROUP BY a.amplicon, a.rank, CAST(s.covered_crop AS TEXT), a.taxon
  )
);

CREATE VIEW v_ta_date_farming AS
SELECT amplicon, rank, 'date_farming' AS scope, scope_id, taxon, reads, n_samples_in_scope, pct,
       ROW_NUMBER() OVER (PARTITION BY amplicon, rank, scope_id ORDER BY reads DESC, taxon) AS rank_in_scope
FROM (
  SELECT *, ROUND(100.0 * reads / SUM(reads) OVER (PARTITION BY amplicon, rank, scope_id), 4) AS pct
  FROM (
    SELECT a.amplicon, a.rank, CAST(s.sampling_date AS TEXT) || ' | ' || CAST(s.farming_practices AS TEXT) AS scope_id, a.taxon,
           SUM(a.reads) AS reads, COUNT(DISTINCT a.scope_id) AS n_samples_in_scope
    FROM taxa_abundance a
    JOIN samples s ON s.amplicon = a.amplicon AND s.sample_id = a.scope_id
    WHERE a.scope = 'sample' AND s.sampling_date IS NOT NULL AND s.sampling_date <> '' AND s.farming_practices IS NOT NULL AND s.farming_practices <> ''
    GROUP BY a.amplicon, a.rank, CAST(s.sampling_date AS TEXT) || ' | ' || CAST(s.farming_practices AS TEXT), a.taxon
  )
)
WHERE n_samples_in_scope >= 2;

CREATE VIEW v_ta_date_crop AS
SELECT amplicon, rank, 'date_crop' AS scope, scope_id, taxon, reads, n_samples_in_scope, pct,
       ROW_NUMBER() OVER (PARTITION BY amplicon, rank, scope_id ORDER BY reads DESC, taxon) AS rank_in_scope
FROM (
  SELECT *, ROUND(100.0 * reads / SUM(reads) OVER (PARTITION BY amplicon, rank, scope_id), 4) AS pct
  FROM (
    SELECT a.amplicon, a.rank, CAST(s.sampling_date AS TEXT) || ' | ' || CAST(s.covered_crop AS TEXT) AS scope_id, a.taxon,
           SUM(a.reads) AS reads, COUNT(DISTINCT a.scope_id) AS n_samples_in_scope
    FROM taxa_abundance a
    JOIN samples s ON s.amplicon = a.amplicon AND s.sample_id = a.scope_id
    WHERE a.scope = 'sample' AND s.sampling_date IS NOT NULL AND s.sampling_date <> '' AND s.covered_crop IS NOT NULL AND s.covered_crop <> ''
    GROUP BY a.amplicon, a.rank, CAST(s.sampling_date AS TEXT) || ' | ' || CAST(s.covered_crop AS TEXT), a.taxon
  )
)
WHERE n_samples_in_scope >= 2;

CREATE VIEW v_ta_farming_crop AS
SELECT amplicon, rank, 'farming_crop' AS scope, scope_id, taxon, reads, n_samples_in_scope, pct,
       ROW_NUMBER() OVER (PARTITION BY amplicon, rank, scope_id ORDER BY reads DESC, taxon) AS rank_in_scope
FROM (
  SELECT *, ROUND(100.0 * reads / SUM(reads) OVER (PARTITION BY amplicon, rank, scope_id), 4) AS pct
  FROM (
    SELECT a.amplicon, a.rank, CAST(s.farming_practices AS TEXT) || ' | ' || CAST(s.covered_crop AS TEXT) AS scope_id, a.taxon,
           SUM(a.reads) AS reads, COUNT(DISTINCT a.scope_id) AS n_samples_in_scope
    FROM taxa_abundance a
    JOIN samples s ON s.amplicon = a.amplicon AND s.sample_id = a.scope_id
    WHERE a.scope = 'sample' AND s.farming_practices IS NOT NULL AND s.farming_practices <> '' AND s.covered_crop IS NOT NULL AND s.covered_crop <> ''
    GROUP BY a.amplicon, a.rank, CAST(s.farming_practices AS TEXT) || ' | ' || CAST(s.covered_crop AS TEXT), a.taxon
  )
)
WHERE n_samples_in_scope >= 2;

CREATE VIEW v_top_taxa AS SELECT * FROM taxa_abundance WHERE rank_in_scope <= 10;

CREATE VIEW v_samples_units AS SELECT amplicon, plot_date_unit, MIN(sampling_date) AS sampling_date,
                       farming_practices, block, COUNT(*) AS cores FROM samples
                       GROUP BY amplicon, plot_date_unit, farming_practices, block;

CREATE VIEW v_farming_alpha AS SELECT amplicon, scope_id AS farming_practices, metric, n, mean, se,
                       mean - 1.96 * se AS ci_low, mean + 1.96 * se AS ci_high
                       FROM scope_metrics WHERE scope = 'farming';

CREATE VIEW v_da_significant AS SELECT * FROM da_qiime
WHERE significant = 1 AND is_tested_variable = 1;

CREATE VIEW v_da_qiime_label AS SELECT * FROM da_qiime WHERE is_label_primary = 1;

CREATE VIEW v_reads_flow AS SELECT amplicon, sample_id, raw_reads, reads_denoised, reads_filtered,
                    rarefied_at, shannon, evenness, observed_features, faith_pd
                    FROM samples;
