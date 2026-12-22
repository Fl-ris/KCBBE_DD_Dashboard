# `70_dictionary.R`

The data dictionary text, plus the parts generated from the tables themselves: SQL types
and the coverage report come from the written tables, so the dictionary cannot drift away
from the data. An undocumented column makes the run print a note.

The descriptions live in a registry at the top of the file - `COLUMN_DOC` holds the column
descriptions shared by several tables (amplicon, sample_id, sampling_date, year, ...), and
per-table entries describe the rest. `describe_column(tbl, col)` resolves a column's text,
`dup_keys()` catches a description registered twice, and `build_dictionary(tables)` (called
by the `publish` stage) produces `data_dictionary.csv`: one row per table and column,
including the conventions that are easy to get wrong from a database alone - empty string
vs NA, which fold change is the headline, which unit a p-value belongs to, which distance
is primary.

The generated data-dictionary page of this site (Phase 3) is built from that same CSV.
