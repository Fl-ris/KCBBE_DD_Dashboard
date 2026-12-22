# Logbook and QC report

The internship's own documents live in `Logboek/` of the pipeline repository. They are
compiled with LaTeX, outside Sphinx, and deliberately not part of this site:

| file | what it is |
| --- | --- |
| `Logboek_Floris_Menninga.tex` / `.pdf` | the logbook |
| `QC_report.tex` / `.pdf` (and `QC_raport.pdf`) | the QC report |
| `Logboek.tex` / `Logboek.pdf` | an earlier build of the logbook |
| `PvA/` | flowchart sources (`Flowchart.gv`, `Flowchart.svg`) and a small web tool |

The QC verdicts the QC report describes are what the pipeline republishes as tables
(`qc_samples`, `step_summaries`) and the dashboard's QC tab draws; the database is the
copy the pipeline enforces.
