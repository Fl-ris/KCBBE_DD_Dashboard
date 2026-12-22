# Running the dashboard

The Shiny dashboard for the KCBBE Dubbele Dijken soil data: how the libraries were made
and graded, how diverse and how composed they are, and which genera differ between the two
farming practices. It reads everything from the published output of the analysis pipeline
and never recomputes a model — a rerun of the pipeline in the pipeline checkout is all the
app ever needs. What it reads, and what breaks when that changes, is the
{doc}`../database/contract`.

## Install and run

```console
Rscript -e 'remotes::install_github("Fl-ris/KCBBE_DD_Dashboard")'
Rscript -e 'kcbbedashboard::run_dashboard()'
```

`run_dashboard()` is the package's one export: it runs the app from the installed
package's `inst/` directory. Running from a source checkout works the same way — Shiny
finds `inst/` either way.

## Finding the data

The dashboard reads `pipeline/out/database.db` from a KCBBE_Datadashboard checkout. The
checkout is found by walking up to six levels from each candidate root — the `KCBBE_DIR`
environment variable, the current project (`here`), the working directory, the installed
package — looking for the pipeline checkout itself, or a sibling named
`KCBBE_Datadashboard` that holds a published database:

```r
Sys.setenv(KCBBE_DIR = "~/Documenten/Git/KCBBE_Datadashboard")
```

Without either, the app stops with a message naming the table it looked for rather than
showing an empty tab.

## The FAPROTAX tables

The Functional analysis tab reads two CSVs — `pipeline/out/faprotax_groups.csv` and
`faprotax_coverage.csv` — that `pipeline/faprotax.R` writes. Until they exist the tab says
so instead of drawing figures; run `Rscript pipeline/faprotax.R` once in the pipeline
checkout. (The workflow's `faprotax` rule builds them as part of the default target, but a
manual run is the cheap way to get them early.) FAPROTAX is used unmodified (Louca &
Parfrey).

## How the app is driven

The landing tab holds the one sample selection every other tab reads: picking a farming
practice or a sampling date replaces the list of picked plot cores with exactly the cores that
match, and the list is then free to edit by hand. The amplicon switch chooses which marker
of a picked core the library-level figures read. The published tests — alpha, differential
abundance, correlations — always cover the whole design, whatever is chosen here; the
selection changes what the library-level figures draw, never what the tests claim.
