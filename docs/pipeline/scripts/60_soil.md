# `60_soil.R`

The soil-chemistry side of the design: two lab spreadsheets that sit next to the field
sheets, one row per soil sample, keyed by the same `soil_ID` the sequencing libraries
carry:

- `soil_moisture_ash` — gravimetric moisture and ash content per soil sample (oven
  110 °C for 24 h, ash oven 600 °C for 3 h, two repeats where the sheet holds them),
  averaged over the repeats: moisture = (wet − dry) / wet and ash = residue / wet, both
  on the wet weight as delivered;
- `soil_chemistry` — ICP-MS element concentrations in mg/kg wet weight "as delivered":
  18 elements after the Mg and Pb isotope pairs (m/z 24+26, 206+208) are averaged into
  one column each, with the `icp_run` of the digestion and a `qc_note`.

Readers and joins only, no statistics — the same contract the field sheets keep: a
missing file skips its table with a printed note, so a build without the soil folder
still gets every other table. The dashboard joins both tables to `samples` by
`sample_id` (the sheet's `soil_ID`); a soil sample that was never sequenced has no
`samples` row, and the Correlations tab's soil scatter draws only the libraries that
carry both sides.

Three things the reader has to know, because the workbooks invite the wrong reading:

- **The sheet's own averages are not read.** Its "Average ash content" column is empty
  wherever the two repeat cells exist but the formula was not filled in, so the averages
  here are recomputed from the per-repeat fractions (`moisture_n` / `ash_n` say how many
  repeats went into each).
- **Wet weight, as delivered.** Concentrations are mg/kg wet weight; the workbook's own
  note leaves dry-weight normalisation open, so the pipeline publishes what the lab
  delivered and nothing derived from it (`caution_soil_chemistry_wet_basis` in
  `run_info`). Moisture and ash are on the same wet-weight basis, so the two tables can
  normalise each other if a reader wants to.
- **Absences are published, not dropped.** Rows without a measurement carry a `qc_note`
  with the reason from the workbook's missing-data sheet (explosion, copy-paste error,
  not found in digest), so an absence is visible instead of silent.

## Functions

| function | what it does |
| --- | --- |
| `SOIL_FILES`, `soil_get`, `soil_sheet` | locate and read the two spreadsheets (env-overridable, like the field sheets') |
| `read_soil_moisture_ash` | the repeat blocks of the moisture sheet into one row per soil sample |
| `read_soil_chemistry` | the cleaned ICP sheet into one row per soil sample, isotope pairs averaged |
| `soil_run_info` | the run-record rows: coverage, units, and the wet-weight caution |

## What it does not do

- No dry-weight normalisation, no unit conversion, no outlier removal: the lab's numbers
  as delivered, with the workbook's own flags.
- No statistics on the soil values; the dashboard's Correlations tab draws the Spearman
  scatter, and any model that uses the tables as covariates is the analysis's choice.
