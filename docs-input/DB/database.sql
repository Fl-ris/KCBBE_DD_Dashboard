-- Normalized dashboard database.  The CSV files remain the import contract; this file defines
-- the relational facts and the compatibility views used by the pipeline and Shiny app.
-- Publish into a new database, enable PRAGMA foreign_keys, and run PRAGMA foreign_key_check.

CREATE TABLE `amplicon` (
  `amplicon` TEXT PRIMARY KEY,
  `flow` TEXT,
  `primary_distance` TEXT
);

CREATE TABLE `sampling_unit` (
  `plot_date_unit` TEXT PRIMARY KEY,
  `sampling_date` TEXT,
  `year` INTEGER,
  `sample_type` TEXT,
  `farming_practices` TEXT,
  `covered_crop` TEXT,
  `block` TEXT,
  `plot` TEXT
);

CREATE TABLE `sample` (
  `sample_id` TEXT PRIMARY KEY,
  `plot_date_unit` TEXT,
  `core` INTEGER,
  `field_sample_name` TEXT,
  `gDNA_concentration` REAL,
  `A260_A280` REAL,
  `A260_A230` REAL,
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
  FOREIGN KEY (`plot_date_unit`) REFERENCES `sampling_unit` (`plot_date_unit`)
);

CREATE TABLE `parcel` (
  `block` TEXT NOT NULL,
  `veldnr` INTEGER NOT NULL,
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
  `layout_crop_slot` TEXT,
  `layout_practice` TEXT,
  PRIMARY KEY (`block`, `veldnr`)
);

CREATE TABLE `sample_parcel` (
  `sample_id` TEXT NOT NULL,
  `block` TEXT NOT NULL,
  `veldnr` INTEGER NOT NULL,
  PRIMARY KEY (`sample_id`, `block`, `veldnr`),
  FOREIGN KEY (`sample_id`) REFERENCES `sample` (`sample_id`),
  FOREIGN KEY (`block`, `veldnr`) REFERENCES `parcel` (`block`, `veldnr`)
);

CREATE TABLE `library` (
  `amplicon` TEXT NOT NULL,
  `sample_id` TEXT NOT NULL,
  `in_pipeline` INTEGER,
  `raw_reads` INTEGER,
  `read_pairs_trimmed` INTEGER,
  `pct_trimmed` REAL,
  `reads_denoised` INTEGER,
  `pct_denoised` REAL,
  `read_pairs_itsxpress` INTEGER,
  `pct_itsxpress` REAL,
  `pct_filtered` REAL,
  `reads_filtered` INTEGER,
  `reads_unassigned` INTEGER,
  `reads_eukaryota` INTEGER,
  `reads_mitochondria` INTEGER,
  `reads_chloroplast` INTEGER,
  `reads_non_fungal` INTEGER,
  `rarefied_at` REAL,
  `excluded_as_outlier` INTEGER,
  `top_genus` TEXT,
  `top_genus_pct` REAL,
  `gdna_id` TEXT,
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
  `seq_sheet_available` INTEGER NOT NULL,
  PRIMARY KEY (`amplicon`, `sample_id`),
  FOREIGN KEY (`amplicon`) REFERENCES `amplicon` (`amplicon`),
  FOREIGN KEY (`sample_id`) REFERENCES `sample` (`sample_id`)
);

CREATE TABLE `alpha_metric` (
  `amplicon` TEXT NOT NULL,
  `sample_id` TEXT NOT NULL,
  `metric` TEXT NOT NULL,
  `value` REAL,
  PRIMARY KEY (`amplicon`, `sample_id`, `metric`),
  FOREIGN KEY (`amplicon`, `sample_id`) REFERENCES `library` (`amplicon`, `sample_id`)
);

CREATE TABLE `taxon` (
  `taxon_id` INTEGER PRIMARY KEY,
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
  `lineage_example` TEXT,
  UNIQUE (`amplicon`, `rank`, `taxon`),
  FOREIGN KEY (`amplicon`) REFERENCES `amplicon` (`amplicon`)
);

CREATE TABLE `taxon_lineage` (
  `taxon_id` INTEGER NOT NULL,
  `rank` TEXT NOT NULL,
  `value` TEXT,
  PRIMARY KEY (`taxon_id`, `rank`),
  FOREIGN KEY (`taxon_id`) REFERENCES `taxon` (`taxon_id`)
);

CREATE TABLE `abundance` (
  `amplicon` TEXT NOT NULL,
  `sample_id` TEXT NOT NULL,
  `taxon_id` INTEGER NOT NULL,
  `count_unit` TEXT NOT NULL,
  `reads` INTEGER NOT NULL,
  PRIMARY KEY (`amplicon`, `sample_id`, `taxon_id`, `count_unit`),
  FOREIGN KEY (`amplicon`, `sample_id`) REFERENCES `library` (`amplicon`, `sample_id`),
  FOREIGN KEY (`taxon_id`) REFERENCES `taxon` (`taxon_id`)
);

CREATE TABLE `ordination_axis` (
  `amplicon` TEXT NOT NULL,
  `distance` TEXT NOT NULL,
  `axis` INTEGER NOT NULL,
  `axis_name` TEXT,
  `var_explained` REAL,
  PRIMARY KEY (`amplicon`, `distance`, `axis`),
  FOREIGN KEY (`amplicon`) REFERENCES `amplicon` (`amplicon`)
);

CREATE TABLE `ordination_coordinate` (
  `amplicon` TEXT NOT NULL,
  `distance` TEXT NOT NULL,
  `sample_id` TEXT NOT NULL,
  `axis` INTEGER NOT NULL,
  `coordinate` REAL,
  PRIMARY KEY (`amplicon`, `distance`, `sample_id`, `axis`),
  FOREIGN KEY (`amplicon`, `sample_id`) REFERENCES `library` (`amplicon`, `sample_id`),
  FOREIGN KEY (`amplicon`, `distance`, `axis`) REFERENCES `ordination_axis` (`amplicon`, `distance`, `axis`)
);

CREATE TABLE `distance_pair` (
  `amplicon` TEXT NOT NULL,
  `distance` TEXT NOT NULL,
  `sample_a` TEXT NOT NULL,
  `sample_b` TEXT NOT NULL,
  `beta_distance` REAL,
  PRIMARY KEY (`amplicon`, `distance`, `sample_a`, `sample_b`),
  FOREIGN KEY (`amplicon`, `sample_a`) REFERENCES `library` (`amplicon`, `sample_id`),
  FOREIGN KEY (`amplicon`, `sample_b`) REFERENCES `library` (`amplicon`, `sample_id`)
);

CREATE TABLE `rarefaction_measurement` (
  `amplicon` TEXT NOT NULL,
  `sample_id` TEXT NOT NULL,
  `metric` TEXT NOT NULL,
  `depth` INTEGER NOT NULL,
  `iter` INTEGER NOT NULL,
  `value` REAL,
  PRIMARY KEY (`amplicon`, `sample_id`, `metric`, `depth`, `iter`),
  FOREIGN KEY (`amplicon`, `sample_id`) REFERENCES `library` (`amplicon`, `sample_id`)
);

CREATE TABLE `scope_entity` (
  `scope_entity_id` INTEGER PRIMARY KEY,
  `amplicon` TEXT NOT NULL,
  `scope` TEXT NOT NULL,
  `scope_key` TEXT NOT NULL,
  UNIQUE (`amplicon`, `scope`, `scope_key`),
  FOREIGN KEY (`amplicon`) REFERENCES `amplicon` (`amplicon`)
);

CREATE TABLE `scope_metric` (
  `scope_entity_id` INTEGER NOT NULL,
  `metric` TEXT NOT NULL,
  `metric_type` TEXT,
  `n` INTEGER,
  `mean` REAL,
  `sd` REAL,
  `se` REAL,
  `min` REAL,
  `median` REAL,
  `max` REAL,
  `ci_low` REAL,
  `ci_high` REAL,
  PRIMARY KEY (`scope_entity_id`, `metric`),
  FOREIGN KEY (`scope_entity_id`) REFERENCES `scope_entity` (`scope_entity_id`)
);

CREATE TABLE `beta_within_fact` (
  `scope_entity_id` INTEGER NOT NULL,
  `distance` TEXT NOT NULL,
  `n_pairs_within` INTEGER,
  `mean_distance_within` REAL,
  `median_distance_within` REAL,
  PRIMARY KEY (`scope_entity_id`, `distance`),
  FOREIGN KEY (`scope_entity_id`) REFERENCES `scope_entity` (`scope_entity_id`)
);

CREATE TABLE `soil_analyte` (
  `analyte` TEXT PRIMARY KEY
);

CREATE TABLE `soil_sample` (
  `sample_id` TEXT PRIMARY KEY,
  `sampling_date` TEXT,
  `icp_run` TEXT,
  `qc_note` TEXT,
  `remark` TEXT,
  `has_chemistry` INTEGER NOT NULL,
  `has_moisture` INTEGER NOT NULL,
  FOREIGN KEY (`sample_id`) REFERENCES `sample` (`sample_id`)
);

CREATE TABLE `soil_measurement` (
  `sample_id` TEXT NOT NULL,
  `analyte` TEXT NOT NULL,
  `value` REAL,
  `sd` REAL,
  `n` INTEGER,
  PRIMARY KEY (`sample_id`, `analyte`),
  FOREIGN KEY (`sample_id`) REFERENCES `soil_sample` (`sample_id`),
  FOREIGN KEY (`analyte`) REFERENCES `soil_analyte` (`analyte`)
);

CREATE TABLE `da_run` (
  `run_id` INTEGER PRIMARY KEY,
  `method` TEXT NOT NULL,
  `amplicon` TEXT NOT NULL,
  `variable` TEXT NOT NULL,
  `rank` TEXT NOT NULL,
  `source_file` TEXT NOT NULL,
  UNIQUE (`method`, `amplicon`, `variable`, `rank`, `source_file`),
  FOREIGN KEY (`amplicon`) REFERENCES `amplicon` (`amplicon`)
);

CREATE TABLE `da_result` (
  `run_id` INTEGER NOT NULL,
  `taxon_id` INTEGER NOT NULL,
  `taxon_lineage` TEXT NOT NULL,
  `term` TEXT NOT NULL,
  `level` TEXT NOT NULL,
  `reference` TEXT NOT NULL,
  `contrast` TEXT NOT NULL,
  `is_tested_variable` INTEGER NOT NULL,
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
  PRIMARY KEY (`run_id`, `taxon_id`, `taxon_lineage`, `term`, `level`, `reference`, `contrast`, `is_tested_variable`),
  FOREIGN KEY (`run_id`) REFERENCES `da_run` (`run_id`),
  FOREIGN KEY (`taxon_id`) REFERENCES `taxon` (`taxon_id`)
);

CREATE TABLE `indicator_result` (
  `taxon_id` INTEGER NOT NULL,
  `indicator_practice` TEXT NOT NULL,
  `permutation_scheme` TEXT NOT NULL,
  `indicator_value` REAL,
  `p_value` REAL,
  `n_permutations` INTEGER,
  `n_units` INTEGER,
  `n_genera_tested` INTEGER,
  `mean_count_conventional` REAL,
  `mean_count_regenerative` REAL,
  `prevalence_conventional` REAL,
  `prevalence_regenerative` REAL,
  `detail` TEXT,
  PRIMARY KEY (`taxon_id`, `indicator_practice`, `permutation_scheme`),
  FOREIGN KEY (`taxon_id`) REFERENCES `taxon` (`taxon_id`)
);

CREATE TABLE `soil_correlation` (
  `amplicon` TEXT NOT NULL,
  `metric` TEXT NOT NULL,
  `soil_var` TEXT NOT NULL,
  `stratum` TEXT NOT NULL,
  `n` INTEGER,
  `rho` REAL,
  `p` REAL,
  `q` REAL,
  `significant` INTEGER,
  `caveat` TEXT,
  PRIMARY KEY (`amplicon`, `metric`, `soil_var`, `stratum`),
  FOREIGN KEY (`amplicon`) REFERENCES `amplicon` (`amplicon`),
  FOREIGN KEY (`soil_var`) REFERENCES `soil_analyte` (`analyte`)
);

CREATE TABLE `beta_partition` (
  `amplicon` TEXT NOT NULL,
  `unit` TEXT NOT NULL,
  `rank` TEXT NOT NULL,
  `transform` TEXT NOT NULL,
  `model` TEXT NOT NULL,
  `dropped_terms` TEXT,
  `n_units` INTEGER,
  `n_practices` INTEGER,
  `n_blocks` INTEGER,
  `n_dates` INTEGER,
  `n_terms` INTEGER,
  `term` TEXT NOT NULL,
  `kind` TEXT NOT NULL,
  `r2` REAL,
  `r2_adj` REAL,
  `f_value` REAL,
  `p_value` REAL,
  `permutation_scheme` TEXT NOT NULL,
  `n_permutations` INTEGER,
  `detail` TEXT,
  PRIMARY KEY (`amplicon`, `unit`, `rank`, `transform`, `model`, `permutation_scheme`, `term`, `kind`),
  FOREIGN KEY (`amplicon`) REFERENCES `amplicon` (`amplicon`)
);

CREATE TABLE `qc_samples` (
  `amplicon` TEXT NOT NULL,
  `sample_id` TEXT NOT NULL,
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
  `flag_import` INTEGER,
  `flag_retention_04` INTEGER,
  `flag_retention_04b` INTEGER,
  `flag_retention_06` INTEGER,
  `flag_retention_08` INTEGER,
  `flag_final` INTEGER,
  `flag_nsti` INTEGER,
  `flag_replicate` INTEGER,
  `excluded_step10` INTEGER,
  `verdict` TEXT,
  `reasons` TEXT,
  PRIMARY KEY (`amplicon`, `sample_id`),
  FOREIGN KEY (`amplicon`, `sample_id`) REFERENCES `library` (`amplicon`, `sample_id`)
);

CREATE TABLE `alpha_tests` (
  `analysis` TEXT NOT NULL,
  `variable` TEXT NOT NULL,
  `strata` TEXT NOT NULL,
  `metric` TEXT NOT NULL,
  `n_samples` INTEGER,
  `n_units` INTEGER,
  `n_groups` INTEGER,
  `permutation` TEXT,
  `n_arrangements` TEXT,
  `min_p` REAL,
  `kruskal_H` REAL,
  `p_value` REAL,
  `p_value_samplewise` REAL,
  `amplicon` TEXT NOT NULL,
  `test` TEXT NOT NULL,
  `unit` TEXT NOT NULL,
  `caveat` TEXT,
  PRIMARY KEY (`amplicon`, `analysis`, `variable`, `strata`, `metric`, `unit`, `test`),
  FOREIGN KEY (`amplicon`) REFERENCES `amplicon` (`amplicon`)
);

CREATE TABLE `beta_tests` (
  `analysis` TEXT NOT NULL,
  `variable` TEXT NOT NULL,
  `strata` TEXT NOT NULL,
  `distance` TEXT NOT NULL,
  `n_samples` INTEGER,
  `n_units` INTEGER,
  `n_groups` INTEGER,
  `permutation` TEXT,
  `n_arrangements` TEXT,
  `min_p` REAL,
  `permanova_pseudo_F` REAL,
  `permanova_p` REAL,
  `permanova_p_samplewise` REAL,
  `permdisp_F` REAL,
  `permdisp_p` REAL,
  `permdisp_p_samplewise` REAL,
  `amplicon` TEXT NOT NULL,
  `test` TEXT NOT NULL,
  `unit` TEXT NOT NULL,
  `caveat` TEXT,
  PRIMARY KEY (`amplicon`, `analysis`, `variable`, `strata`, `distance`, `unit`, `test`),
  FOREIGN KEY (`amplicon`) REFERENCES `amplicon` (`amplicon`)
);

CREATE TABLE `results_summary` (
  `analysis` TEXT NOT NULL,
  `amplicon` TEXT NOT NULL,
  `test` TEXT NOT NULL,
  `status` TEXT NOT NULL,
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
  `rendered` INTEGER,
  `code_commit` TEXT,
  `code_describe` TEXT,
  `code_dirty` INTEGER,
  PRIMARY KEY (`analysis`, `amplicon`, `test`, `status`),
  FOREIGN KEY (`amplicon`) REFERENCES `amplicon` (`amplicon`)
);

CREATE TABLE `run_info` (
  `setting` TEXT PRIMARY KEY,
  `value` TEXT
);

CREATE TABLE `data_dictionary` (
  `table` TEXT NOT NULL,
  `table_description` TEXT,
  `column` TEXT NOT NULL,
  `dtype` TEXT,
  `description` TEXT,
  PRIMARY KEY (`table`, `column`)
);

CREATE TABLE `plot_manifest` (
  `file` TEXT PRIMARY KEY,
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
  PRIMARY KEY (`block`, `veldnr`, `period_key`),
  FOREIGN KEY (`block`, `veldnr`) REFERENCES `parcel` (`block`, `veldnr`)
);

-- Library-level compatibility views.  The base facts stay in long form; these views retain the
-- published wide CSV/SQL contracts rather than duplicating those columns in storage.
CREATE VIEW `v_library_alpha` AS
SELECT `amplicon`, `sample_id`,
       MAX(CASE WHEN `metric` = 'shannon' THEN `value` END) AS `shannon`,
       MAX(CASE WHEN `metric` = 'evenness' THEN `value` END) AS `evenness`,
       MAX(CASE WHEN `metric` = 'observed_features' THEN `value` END) AS `observed_features`,
       MAX(CASE WHEN `metric` = 'faith_pd' THEN `value` END) AS `faith_pd`,
       MAX(CASE WHEN `metric` = 'n_genera_observed' THEN `value` END) AS `n_genera_observed`
FROM `alpha_metric`
GROUP BY `amplicon`, `sample_id`;

CREATE VIEW `v_library_ordination` AS
SELECT l.`amplicon`, l.`sample_id`,
       MAX(CASE WHEN c.`axis` = 1 THEN c.`coordinate` END) AS `pc1`,
       MAX(CASE WHEN c.`axis` = 2 THEN c.`coordinate` END) AS `pc2`,
       MAX(CASE WHEN c.`axis` = 3 THEN c.`coordinate` END) AS `pc3`,
       MAX(CASE WHEN c.`axis` = 4 THEN c.`coordinate` END) AS `pc4`,
       ROUND(MAX(CASE WHEN a.`axis` = 1 THEN a.`var_explained` END), 2) AS `pc1_var_explained`,
       ROUND(MAX(CASE WHEN a.`axis` = 2 THEN a.`var_explained` END), 2) AS `pc2_var_explained`
FROM `library` l
JOIN `amplicon` am ON am.`amplicon` = l.`amplicon`
LEFT JOIN `ordination_axis` a
  ON a.`amplicon` = l.`amplicon` AND a.`distance` = am.`primary_distance`
LEFT JOIN `ordination_coordinate` c
  ON c.`amplicon` = l.`amplicon` AND c.`distance` = a.`distance`
 AND c.`sample_id` = l.`sample_id` AND c.`axis` = a.`axis`
GROUP BY l.`amplicon`, l.`sample_id`;

CREATE VIEW `v_library_base` AS
SELECT l.*,
       s.`plot_date_unit`, s.`core`, s.`field_sample_name`,
       s.`gDNA_concentration`, s.`A260_A280`, s.`A260_A230`,
       s.`veldnr_first`, s.`veldnr_last`, s.`n_veldnr`, s.`veldnr_center`,
       s.`pooled_parcels`, s.`spatial_unit`, s.`run_id`, s.`run_slot`,
       s.`run_position`, s.`run_length`, s.`practice_map_plot`,
       u.`sampling_date`, u.`year`, u.`sample_type`, u.`farming_practices`,
       u.`covered_crop`, u.`block`, u.`plot`,
       am.`primary_distance`,
       a.`shannon`, a.`evenness`, a.`observed_features`, a.`faith_pd`, a.`n_genera_observed`,
       o.`pc1`, o.`pc2`, o.`pc3`, o.`pc4`,
       o.`pc1_var_explained`, o.`pc2_var_explained`
FROM `library` l
JOIN `sample` s ON s.`sample_id` = l.`sample_id`
LEFT JOIN `sampling_unit` u ON u.`plot_date_unit` = s.`plot_date_unit`
LEFT JOIN `amplicon` am ON am.`amplicon` = l.`amplicon`
LEFT JOIN `v_library_alpha` a ON a.`amplicon` = l.`amplicon` AND a.`sample_id` = l.`sample_id`
LEFT JOIN `v_library_ordination` o ON o.`amplicon` = l.`amplicon` AND o.`sample_id` = l.`sample_id`;

CREATE VIEW `samples` AS
SELECT `amplicon`, `sample_id`, `sampling_date`, `year`, `sample_type`, `farming_practices`,
       `covered_crop`, `block`, `plot`, `core`, `plot_date_unit`, `field_sample_name`,
       `raw_reads`, `read_pairs_trimmed`, `pct_trimmed`, `reads_denoised`, `pct_filtered`,
       `reads_filtered`, `reads_unassigned`, `reads_eukaryota`, `reads_mitochondria`,
       `reads_chloroplast`, `rarefied_at`, `excluded_as_outlier`, `shannon`, `evenness`,
       `observed_features`, `faith_pd`, `n_genera_observed`, `top_genus`, `top_genus_pct`,
       `primary_distance`, `pc1`, `pc2`, `pc3`, `pc4`, `pc1_var_explained`,
       `pc2_var_explained`, `gDNA_concentration`, `A260_A280`, `A260_A230`, `pct_denoised`,
       `read_pairs_itsxpress`, `pct_itsxpress`, `reads_non_fungal`, `veldnr_first`,
       `veldnr_last`, `n_veldnr`, `veldnr_center`, `pooled_parcels`, `spatial_unit`, `run_id`,
       `run_slot`, `run_position`, `run_length`, `practice_map_plot`
FROM `v_library_base`
WHERE `in_pipeline` = 1;

CREATE VIEW `libraries` AS
SELECT `amplicon`, `sample_id`,
       CASE WHEN `in_pipeline` = 1 THEN `sampling_date` END AS `sampling_date`,
       CASE WHEN `in_pipeline` = 1 THEN `block` END AS `block`,
       CASE WHEN `in_pipeline` = 1 THEN `plot` END AS `plot`,
       CASE WHEN `in_pipeline` = 1 THEN `core` END AS `core`,
       CASE WHEN `in_pipeline` = 1 THEN `plot_date_unit` END AS `plot_date_unit`,
       `in_pipeline`, `raw_reads`, `read_pairs_trimmed`, `pct_trimmed`, `reads_denoised`,
       `pct_filtered`, `reads_filtered`, `reads_unassigned`, `rarefied_at`, `gdna_id`,
       `soil_sample_name`, `technician`, `pcr1_cycles`, `pcr2_cycles`, `index_i7`, `index_i5`,
       `xt_index_set`, `seq_lib_number`, `stock_conc_nm`, `vol_for_pool_ul`, `pool_input_pmol`,
       `desired_share_of_reads`, `final_pool_conc_nm`, `final_pool_conc_ng_ul`,
       `pcr1_nanodrop_ng_ul`, `pcr1_a260_a280`, `pcr1_a260_a230`, `pcr1_ratios_sane`,
       `pcr2_qubit_ng_ul`, `avg_size_nt`, `dilution`, `gdna_pool_note`, `source_sheet`,
       CASE WHEN `in_pipeline` = 1 THEN `gDNA_concentration` END AS `gDNA_concentration`,
       CASE WHEN `in_pipeline` = 1 THEN `A260_A280` END AS `A260_A280`,
       CASE WHEN `in_pipeline` = 1 THEN `A260_A230` END AS `A260_A230`
FROM `v_library_base`
WHERE `seq_sheet_available` = 1;

-- design_balance is a derived view, not a second stored copy of the sample design.  The long
-- helper keeps empty factor levels (the 2024 baseline) visible and provides both unit and library
-- readings without repeating the aggregation logic.
CREATE VIEW `v_design_balance_source` AS
SELECT `amplicon`, `sample_id`, `plot_date_unit`, `sampling_date`, `block`, `plot`, `core`,
       `farming_practices`, `covered_crop`, COALESCE(`pooled_parcels`, 0) AS `pooled`
FROM `samples`
WHERE `plot_date_unit` IS NOT NULL AND `plot_date_unit` <> '';

CREATE VIEW `v_design_balance_long` AS
SELECT s.`amplicon`, r.`unit`, 'farming_practices' AS `factor`, s.`farming_practices` AS `level`,
       s.`block`, s.`plot_date_unit`, s.`sample_id`, s.`sampling_date`, s.`plot`, s.`core`, s.`pooled`
FROM `v_design_balance_source` s
CROSS JOIN (SELECT 'unit' AS `unit` UNION ALL SELECT 'library') r
UNION ALL
SELECT s.`amplicon`, r.`unit`, 'covered_crop', s.`covered_crop`,
       s.`block`, s.`plot_date_unit`, s.`sample_id`, s.`sampling_date`, s.`plot`, s.`core`, s.`pooled`
FROM `v_design_balance_source` s
CROSS JOIN (SELECT 'unit' AS `unit` UNION ALL SELECT 'library') r
UNION ALL
SELECT s.`amplicon`, r.`unit`, 'sampling_date', s.`sampling_date`,
       s.`block`, s.`plot_date_unit`, s.`sample_id`, s.`sampling_date`, s.`plot`, s.`core`, s.`pooled`
FROM `v_design_balance_source` s
CROSS JOIN (SELECT 'unit' AS `unit` UNION ALL SELECT 'library') r
UNION ALL
SELECT s.`amplicon`, r.`unit`, 'block', s.`block`,
       s.`block`, s.`plot_date_unit`, s.`sample_id`, s.`sampling_date`, s.`plot`, s.`core`, s.`pooled`
FROM `v_design_balance_source` s
CROSS JOIN (SELECT 'unit' AS `unit` UNION ALL SELECT 'library') r;

CREATE VIEW `design_balance` AS
SELECT `amplicon`, `unit`, `factor`, `level`, 'all' AS `block`,
       COUNT(DISTINCT CASE WHEN `unit` = 'unit' THEN `plot_date_unit` ELSE `sample_id` END) AS `observations`,
       COUNT(DISTINCT `plot_date_unit`) AS `units`,
       COUNT(DISTINCT `sample_id`) AS `libraries`,
       COUNT(DISTINCT `plot`) AS `plots`,
       COUNT(DISTINCT `plot` || '/' || `core`) AS `cores`,
       COUNT(DISTINCT CASE WHEN `pooled` <> 0 THEN `plot_date_unit` END) AS `n_pooled_units`,
       COUNT(DISTINCT `sampling_date`) AS `n_dates`,
       COUNT(DISTINCT `block`) AS `blocks_present`
FROM `v_design_balance_long`
GROUP BY `amplicon`, `unit`, `factor`, `level`
UNION ALL
SELECT `amplicon`, `unit`, `factor`, `level`, `block`,
       COUNT(DISTINCT CASE WHEN `unit` = 'unit' THEN `plot_date_unit` ELSE `sample_id` END) AS `observations`,
       COUNT(DISTINCT `plot_date_unit`) AS `units`,
       COUNT(DISTINCT `sample_id`) AS `libraries`,
       COUNT(DISTINCT `plot`) AS `plots`,
       COUNT(DISTINCT `plot` || '/' || `core`) AS `cores`,
       COUNT(DISTINCT CASE WHEN `pooled` <> 0 THEN `plot_date_unit` END) AS `n_pooled_units`,
       COUNT(DISTINCT `sampling_date`) AS `n_dates`,
       1 AS `blocks_present`
FROM `v_design_balance_long`
GROUP BY `amplicon`, `unit`, `factor`, `level`, `block`;

CREATE VIEW `rarefaction` AS
SELECT r.`sample_id`, r.`amplicon`, r.`metric`, r.`depth`, r.`iter`, r.`value`,
       b.`sampling_date`, b.`year`, b.`sample_type`, b.`farming_practices`, b.`covered_crop`,
       b.`block`, b.`plot`, b.`core`, b.`plot_date_unit`, b.`field_sample_name`
FROM `rarefaction_measurement` r
JOIN `v_library_base` b ON b.`amplicon` = r.`amplicon` AND b.`sample_id` = r.`sample_id`;

CREATE VIEW `beta_axes` AS
SELECT `amplicon`, `distance`, `axis`, `axis_name`, `var_explained`
FROM `ordination_axis`;

CREATE VIEW `beta_ordination` AS
SELECT `amplicon`, `distance`, `sample_id`,
       MAX(CASE WHEN `axis` = 1 THEN `coordinate` END) AS `pc1`,
       MAX(CASE WHEN `axis` = 2 THEN `coordinate` END) AS `pc2`,
       MAX(CASE WHEN `axis` = 3 THEN `coordinate` END) AS `pc3`,
       MAX(CASE WHEN `axis` = 4 THEN `coordinate` END) AS `pc4`,
       MAX(CASE WHEN `axis` = 5 THEN `coordinate` END) AS `pc5`,
       MAX(CASE WHEN `axis` = 6 THEN `coordinate` END) AS `pc6`,
       MAX(CASE WHEN `axis` = 7 THEN `coordinate` END) AS `pc7`,
       MAX(CASE WHEN `axis` = 8 THEN `coordinate` END) AS `pc8`,
       MAX(CASE WHEN `axis` = 9 THEN `coordinate` END) AS `pc9`,
       MAX(CASE WHEN `axis` = 10 THEN `coordinate` END) AS `pc10`
FROM `ordination_coordinate`
GROUP BY `amplicon`, `distance`, `sample_id`;

CREATE VIEW `beta_pairwise` AS
SELECT d.`amplicon`, d.`distance`, d.`sample_a`, d.`sample_b`, d.`beta_distance`,
       sa.`sampling_date` AS `a_sampling_date`, sa.`year` AS `a_year`,
       sa.`sample_type` AS `a_sample_type`, sa.`farming_practices` AS `a_farming_practices`,
       sa.`covered_crop` AS `a_covered_crop`, sa.`block` AS `a_block`, sa.`plot` AS `a_plot`,
       sa.`core` AS `a_core`, sa.`plot_date_unit` AS `a_plot_date_unit`,
       sa.`field_sample_name` AS `a_field_sample_name`,
       sb.`sampling_date` AS `b_sampling_date`, sb.`year` AS `b_year`,
       sb.`sample_type` AS `b_sample_type`, sb.`farming_practices` AS `b_farming_practices`,
       sb.`covered_crop` AS `b_covered_crop`, sb.`block` AS `b_block`, sb.`plot` AS `b_plot`,
       sb.`core` AS `b_core`, sb.`plot_date_unit` AS `b_plot_date_unit`,
       sb.`field_sample_name` AS `b_field_sample_name`,
       sa.`plot` = sb.`plot` AS `same_plot`,
       sa.`plot` = sb.`plot` AND sa.`sampling_date` = sb.`sampling_date` AS `same_plot_date`,
       sa.`block` = sb.`block` AS `same_block`,
       sa.`sampling_date` = sb.`sampling_date` AS `same_date`,
       sa.`farming_practices` = sb.`farming_practices` AND sa.`farming_practices` <> '' AS `same_farming`,
       sa.`farming_practices` <> '' AND sb.`farming_practices` <> '' AS `both_labelled`
FROM `distance_pair` d
JOIN `samples` sa ON sa.`amplicon` = d.`amplicon` AND sa.`sample_id` = d.`sample_a`
JOIN `samples` sb ON sb.`amplicon` = d.`amplicon` AND sb.`sample_id` = d.`sample_b`;

CREATE VIEW `plot_position` AS SELECT * FROM `parcel`;

CREATE VIEW `scope_metrics` AS
SELECT e.`amplicon`, e.`scope`, e.`scope_key` AS `scope_id`, m.`metric`, m.`metric_type`,
       m.`n`, m.`mean`, m.`sd`, m.`se`, m.`min`, m.`median`, m.`max`, m.`ci_low`, m.`ci_high`
FROM `scope_metric` m JOIN `scope_entity` e ON e.`scope_entity_id` = m.`scope_entity_id`;

CREATE VIEW `beta_within` AS
SELECT e.`amplicon`, f.`distance`, e.`scope_key` AS `scope_id`, e.`scope`,
       f.`n_pairs_within`, f.`mean_distance_within`, f.`median_distance_within`
FROM `beta_within_fact` f JOIN `scope_entity` e ON e.`scope_entity_id` = f.`scope_entity_id`;

-- Every sample is mapped to every non-empty scope cell.  The entity table makes the scope
-- explicit instead of overloading a free-text scope_id in a fact table.
CREATE VIEW `scope_map` AS
SELECT s.`amplicon`, s.`sample_id`, 'sample' AS `scope`, s.`sample_id` AS `scope_key`, e.`scope_entity_id`
FROM `samples` s JOIN `scope_entity` e
  ON e.`amplicon` = s.`amplicon` AND e.`scope` = 'sample' AND e.`scope_key` = s.`sample_id`
UNION ALL
SELECT s.`amplicon`, s.`sample_id`, 'date', CAST(s.`sampling_date` AS TEXT), e.`scope_entity_id`
FROM `samples` s JOIN `scope_entity` e
  ON e.`amplicon` = s.`amplicon` AND e.`scope` = 'date' AND e.`scope_key` = CAST(s.`sampling_date` AS TEXT)
WHERE s.`sampling_date` IS NOT NULL AND s.`sampling_date` <> ''
UNION ALL
SELECT s.`amplicon`, s.`sample_id`, 'year', CAST(s.`year` AS TEXT), e.`scope_entity_id`
FROM `samples` s JOIN `scope_entity` e
  ON e.`amplicon` = s.`amplicon` AND e.`scope` = 'year' AND e.`scope_key` = CAST(s.`year` AS TEXT)
WHERE s.`year` IS NOT NULL
UNION ALL
SELECT s.`amplicon`, s.`sample_id`, 'farming', s.`farming_practices`, e.`scope_entity_id`
FROM `samples` s JOIN `scope_entity` e
  ON e.`amplicon` = s.`amplicon` AND e.`scope` = 'farming' AND e.`scope_key` = s.`farming_practices`
WHERE s.`farming_practices` IS NOT NULL AND s.`farming_practices` <> ''
UNION ALL
SELECT s.`amplicon`, s.`sample_id`, 'block', s.`block`, e.`scope_entity_id`
FROM `samples` s JOIN `scope_entity` e
  ON e.`amplicon` = s.`amplicon` AND e.`scope` = 'block' AND e.`scope_key` = s.`block`
WHERE s.`block` IS NOT NULL AND s.`block` <> ''
UNION ALL
SELECT s.`amplicon`, s.`sample_id`, 'crop', s.`covered_crop`, e.`scope_entity_id`
FROM `samples` s JOIN `scope_entity` e
  ON e.`amplicon` = s.`amplicon` AND e.`scope` = 'crop' AND e.`scope_key` = s.`covered_crop`
WHERE s.`covered_crop` IS NOT NULL AND s.`covered_crop` <> ''
UNION ALL
SELECT s.`amplicon`, s.`sample_id`, 'date_farming',
       s.`sampling_date` || ' | ' || s.`farming_practices`, e.`scope_entity_id`
FROM `samples` s JOIN `scope_entity` e
  ON e.`amplicon` = s.`amplicon` AND e.`scope` = 'date_farming'
 AND e.`scope_key` = s.`sampling_date` || ' | ' || s.`farming_practices`
WHERE s.`sampling_date` IS NOT NULL AND s.`sampling_date` <> ''
  AND s.`farming_practices` IS NOT NULL AND s.`farming_practices` <> ''
UNION ALL
SELECT s.`amplicon`, s.`sample_id`, 'date_crop',
       s.`sampling_date` || ' | ' || s.`covered_crop`, e.`scope_entity_id`
FROM `samples` s JOIN `scope_entity` e
  ON e.`amplicon` = s.`amplicon` AND e.`scope` = 'date_crop'
 AND e.`scope_key` = s.`sampling_date` || ' | ' || s.`covered_crop`
WHERE s.`sampling_date` IS NOT NULL AND s.`sampling_date` <> ''
  AND s.`covered_crop` IS NOT NULL AND s.`covered_crop` <> ''
UNION ALL
SELECT s.`amplicon`, s.`sample_id`, 'farming_crop',
       s.`farming_practices` || ' | ' || s.`covered_crop`, e.`scope_entity_id`
FROM `samples` s JOIN `scope_entity` e
  ON e.`amplicon` = s.`amplicon` AND e.`scope` = 'farming_crop'
 AND e.`scope_key` = s.`farming_practices` || ' | ' || s.`covered_crop`
WHERE s.`farming_practices` IS NOT NULL AND s.`farming_practices` <> ''
  AND s.`covered_crop` IS NOT NULL AND s.`covered_crop` <> ''
UNION ALL
SELECT s.`amplicon`, s.`sample_id`, 'all', 'all', e.`scope_entity_id`
FROM `samples` s JOIN `scope_entity` e
  ON e.`amplicon` = s.`amplicon` AND e.`scope` = 'all' AND e.`scope_key` = 'all';

CREATE VIEW `v_scope_abundance_base` AS
SELECT m.`scope_entity_id`, t.`rank`, t.`taxon`, a.`taxon_id`,
       SUM(a.`reads`) AS `reads`, COUNT(DISTINCT a.`sample_id`) AS `n_samples_in_scope`
FROM `scope_map` m
JOIN `abundance` a ON a.`amplicon` = m.`amplicon` AND a.`sample_id` = m.`sample_id`
JOIN `taxon` t ON t.`taxon_id` = a.`taxon_id`
WHERE NOT (t.`amplicon` = '16S' AND t.`rank` = 'species')
GROUP BY m.`scope_entity_id`, t.`rank`, t.`taxon`, a.`taxon_id`;

CREATE VIEW `v_scope_abundance_raw_pct` AS
SELECT b.*,
       100.0 * b.`reads` / SUM(b.`reads`) OVER (PARTITION BY b.`scope_entity_id`, b.`rank`) AS `pct_raw`
FROM `v_scope_abundance_base` b;

-- R's round() uses ties-to-even; SQLite's round() rounds exact halves away from zero.  Correct
-- exact half cases so the compatibility view has the same published percentages as the CSV.
CREATE VIEW `v_scope_abundance_pct` AS
SELECT p.*,
       CASE
         WHEN ABS(p.`pct_raw` * 10000 - FLOOR(p.`pct_raw` * 10000) - 0.5) < 0.0000001
         THEN (FLOOR(p.`pct_raw` * 10000) +
               (CAST(FLOOR(p.`pct_raw` * 10000) AS INTEGER) % 2)) / 10000.0
         ELSE ROUND(p.`pct_raw`, 4)
       END AS `pct`
FROM `v_scope_abundance_raw_pct` p;

CREATE VIEW `v_scope_abundance_filtered` AS
SELECT p.*
FROM `v_scope_abundance_pct` p
JOIN `scope_entity` e ON e.`scope_entity_id` = p.`scope_entity_id`
WHERE NOT (e.`scope` IN ('date_crop', 'farming_crop', 'date_farming', 'year_farming')
           AND p.`n_samples_in_scope` < 2);

CREATE VIEW `v_scope_abundance_ranked` AS
SELECT f.*,
       ROW_NUMBER() OVER (PARTITION BY f.`scope_entity_id`, f.`rank`
                          ORDER BY f.`reads` DESC, f.`taxon`) AS `rank_in_scope`
FROM `v_scope_abundance_filtered` f;

CREATE VIEW `taxa_abundance` AS
SELECT e.`amplicon`, r.`rank`, e.`scope`, e.`scope_key` AS `scope_id`, r.`taxon`,
       r.`reads`, r.`n_samples_in_scope`, r.`pct`, r.`rank_in_scope`
FROM `v_scope_abundance_ranked` r
JOIN `scope_entity` e ON e.`scope_entity_id` = r.`scope_entity_id`;

CREATE VIEW `v_ta_sample` AS SELECT * FROM `taxa_abundance` WHERE `scope` = 'sample';
CREATE VIEW `v_ta_date` AS SELECT * FROM `taxa_abundance` WHERE `scope` = 'date';
CREATE VIEW `v_ta_year` AS SELECT * FROM `taxa_abundance` WHERE `scope` = 'year';
CREATE VIEW `v_ta_farming` AS SELECT * FROM `taxa_abundance` WHERE `scope` = 'farming';
CREATE VIEW `v_ta_block` AS SELECT * FROM `taxa_abundance` WHERE `scope` = 'block';
CREATE VIEW `v_ta_crop` AS SELECT * FROM `taxa_abundance` WHERE `scope` = 'crop';
CREATE VIEW `v_ta_date_farming` AS SELECT * FROM `taxa_abundance` WHERE `scope` = 'date_farming';
CREATE VIEW `v_ta_date_crop` AS SELECT * FROM `taxa_abundance` WHERE `scope` = 'date_crop';
CREATE VIEW `v_ta_farming_crop` AS SELECT * FROM `taxa_abundance` WHERE `scope` = 'farming_crop';
CREATE VIEW `v_ta_all` AS SELECT * FROM `taxa_abundance` WHERE `scope` = 'all';
CREATE VIEW `v_top_taxa` AS SELECT * FROM `taxa_abundance` WHERE `rank_in_scope` <= 10;

CREATE VIEW `taxa` AS
SELECT t.`amplicon`, t.`rank`, t.`taxon`, t.`n_asvs`, t.`n_lineages`, t.`n_samples`,
       t.`pct_samples`, t.`total_reads`, t.`pct_of_filtered_reads`, t.`mean_sample_pct`,
       t.`max_sample_pct`, t.`assigned_to`,
       MAX(CASE WHEN l.`rank` = 'domain' THEN l.`value` END) AS `domain`,
       MAX(CASE WHEN l.`rank` = 'kingdom' THEN l.`value` END) AS `kingdom`,
       MAX(CASE WHEN l.`rank` = 'phylum' THEN l.`value` END) AS `phylum`,
       MAX(CASE WHEN l.`rank` = 'class' THEN l.`value` END) AS `class`,
       MAX(CASE WHEN l.`rank` = 'order' THEN l.`value` END) AS `order`,
       MAX(CASE WHEN l.`rank` = 'family' THEN l.`value` END) AS `family`,
       MAX(CASE WHEN l.`rank` = 'genus' THEN l.`value` END) AS `genus`,
       MAX(CASE WHEN l.`rank` = 'species' THEN l.`value` END) AS `species`,
       MAX(CASE WHEN l.`rank` = 'hypothesis' THEN l.`value` END) AS `hypothesis`,
       t.`lineage_example`
FROM `taxon` t LEFT JOIN `taxon_lineage` l ON l.`taxon_id` = t.`taxon_id`
GROUP BY t.`taxon_id`;

CREATE VIEW `da_qiime` AS
SELECT r.`method`, r.`amplicon`, r.`variable`, t.`rank`, t.`taxon`, d.`taxon_lineage`,
       d.`level`, d.`reference`, d.`contrast`, d.`is_tested_variable`, d.`estimable`,
       d.`lfc`, d.`se`, d.`W`, d.`pvalue`, d.`qvalue`, d.`significant`, d.`significant_q`,
       d.`passed_sensitivity`, d.`is_label_primary`, d.`n_lineages_per_label`,
       r.`source_file`, d.`term`
FROM `da_result` d
JOIN `da_run` r ON r.`run_id` = d.`run_id`
JOIN `taxon` t ON t.`taxon_id` = d.`taxon_id`;

CREATE VIEW `da_sensitivity` AS
SELECT `amplicon`, `variable`, `rank`, `taxon`, `taxon_lineage`, `contrast`, `estimable`,
       `lfc`, `se`, `pvalue`, `qvalue`, `significant_q`, `passed_sensitivity`, `significant`,
       `is_label_primary`, `n_lineages_per_label`, `source_file`,
       'Imported QIIME2 ANCOM-BC2 pseudo-count sensitivity result (significant = q < 0.05 and passed_sensitivity). Non-estimable rows are retained for audit, not treated as sensitivity tests.' AS `detail`
FROM `da_qiime`
WHERE `method` = 'ancombc2' AND `variable` = 'farming_practices' AND `rank` = 'genus'
  AND `contrast` = 'regenerative vs conventional' AND `is_tested_variable` = 1
  AND `level` = 'regenerative' AND `reference` = 'conventional';

CREATE VIEW `indicator_species` AS
SELECT t.`amplicon`, t.`rank`, t.`taxon`, i.`indicator_practice`, i.`indicator_value`,
       i.`p_value`, i.`permutation_scheme`, i.`n_permutations`, i.`n_units`, i.`n_genera_tested`,
       i.`mean_count_conventional`, i.`mean_count_regenerative`, i.`prevalence_conventional`,
       i.`prevalence_regenerative`, i.`detail`
FROM `indicator_result` i JOIN `taxon` t ON t.`taxon_id` = i.`taxon_id`;

CREATE VIEW `soil_correlations` AS
SELECT `amplicon`, `metric`, `soil_var`, `stratum`, `n`, `rho`, `p`, `q`, `significant`, `caveat`
FROM `soil_correlation`;

CREATE VIEW `soil_chemistry` AS
SELECT s.`sample_id`, s.`sampling_date`, s.`icp_run`,
       MAX(CASE WHEN m.`analyte` = 'As' THEN m.`value` END) AS `As`,
       MAX(CASE WHEN m.`analyte` = 'Bi' THEN m.`value` END) AS `Bi`,
       MAX(CASE WHEN m.`analyte` = 'Ca' THEN m.`value` END) AS `Ca`,
       MAX(CASE WHEN m.`analyte` = 'Cd' THEN m.`value` END) AS `Cd`,
       MAX(CASE WHEN m.`analyte` = 'Co' THEN m.`value` END) AS `Co`,
       MAX(CASE WHEN m.`analyte` = 'Cr' THEN m.`value` END) AS `Cr`,
       MAX(CASE WHEN m.`analyte` = 'Cu' THEN m.`value` END) AS `Cu`,
       MAX(CASE WHEN m.`analyte` = 'In' THEN m.`value` END) AS `In`,
       MAX(CASE WHEN m.`analyte` = 'K' THEN m.`value` END) AS `K`,
       MAX(CASE WHEN m.`analyte` = 'Mg' THEN m.`value` END) AS `Mg`,
       MAX(CASE WHEN m.`analyte` = 'Mn' THEN m.`value` END) AS `Mn`,
       MAX(CASE WHEN m.`analyte` = 'Na' THEN m.`value` END) AS `Na`,
       MAX(CASE WHEN m.`analyte` = 'Ni' THEN m.`value` END) AS `Ni`,
       MAX(CASE WHEN m.`analyte` = 'P' THEN m.`value` END) AS `P`,
       MAX(CASE WHEN m.`analyte` = 'Pb' THEN m.`value` END) AS `Pb`,
       MAX(CASE WHEN m.`analyte` = 'Sc' THEN m.`value` END) AS `Sc`,
       MAX(CASE WHEN m.`analyte` = 'Y' THEN m.`value` END) AS `Y`,
       MAX(CASE WHEN m.`analyte` = 'Zn' THEN m.`value` END) AS `Zn`,
       s.`qc_note`
FROM `soil_sample` s LEFT JOIN `soil_measurement` m ON m.`sample_id` = s.`sample_id`
WHERE s.`has_chemistry` = 1
GROUP BY s.`sample_id`;

CREATE VIEW `soil_moisture_ash` AS
SELECT s.`sample_id`, s.`sampling_date`,
       MAX(CASE WHEN m.`analyte` = 'moisture_pct' THEN m.`value` END) AS `moisture_pct`,
       MAX(CASE WHEN m.`analyte` = 'moisture_pct' THEN m.`sd` END) AS `moisture_sd`,
       MAX(CASE WHEN m.`analyte` = 'moisture_pct' THEN m.`n` END) AS `moisture_n`,
       MAX(CASE WHEN m.`analyte` = 'ash_pct' THEN m.`value` END) AS `ash_pct`,
       MAX(CASE WHEN m.`analyte` = 'ash_pct' THEN m.`sd` END) AS `ash_sd`,
       MAX(CASE WHEN m.`analyte` = 'ash_pct' THEN m.`n` END) AS `ash_n`,
       s.`remark`
FROM `soil_sample` s LEFT JOIN `soil_measurement` m ON m.`sample_id` = s.`sample_id`
WHERE s.`has_moisture` = 1
GROUP BY s.`sample_id`;

CREATE VIEW `v_samples_units` AS
SELECT `amplicon`, `plot_date_unit`, MIN(`sampling_date`) AS `sampling_date`,
       `farming_practices`, `block`, COUNT(*) AS `cores`
FROM `samples` GROUP BY `amplicon`, `plot_date_unit`, `farming_practices`, `block`;

CREATE VIEW `v_farming_alpha` AS
SELECT `amplicon`, `scope_id` AS `farming_practices`, `metric`, `n`, `mean`, `se`,
       `mean` - 1.96 * `se` AS `ci_low`, `mean` + 1.96 * `se` AS `ci_high`
FROM `scope_metrics` WHERE `scope` = 'farming';

CREATE VIEW `v_da_significant` AS
SELECT * FROM `da_qiime` WHERE `significant` = 1 AND `is_tested_variable` = 1;
CREATE VIEW `v_da_qiime_label` AS SELECT * FROM `da_qiime` WHERE `is_label_primary` = 1;
CREATE VIEW `v_reads_flow` AS
SELECT `amplicon`, `sample_id`, `raw_reads`, `reads_denoised`, `reads_filtered`, `rarefied_at`,
       `shannon`, `evenness`, `observed_features`, `faith_pd`
FROM `samples`;
