# Dashboard architecture

The package is small on purpose: one exported function, four app files, and everything
read from the pipeline's published output.

| file | role |
| --- | --- |
| `R/run.R` | `run_dashboard()` — the package's one export: `shiny::runApp(system.file(package = "kcbbedashboard"))` |
| `inst/ui.R` | the page: the tab layout, the cards, the controls |
| `inst/server.R` | the session: sources the modules, renders every output |
| `inst/selection.R` | the landing tab's module — the cohort selection every other tab reads |
| `inst/utils.R` | the data access layer and every figure function (roxygen-documented; see {doc}`reference`) |

## How the app starts

Shiny sources every `.R` file of the app directory into an environment of its own. The
landing tab's module (`selection.R`) is read by both `ui.R` and `server.R`, and `server.R`
sources it into its own environment unconditionally, because the module's closures must
see the `utils.R` functions. `ui.R` reads it the same way, for its half.

## The compile cache

`source()` evaluates without byte-compiling, and the helpers in `utils.R` run on every
figure of every session. So `server.R` compiles them once per R process into a cached
environment and copies the result into its own scope; the cache is keyed on the file's
modification time, so editing `utils.R` recompiles. Each function goes through
`compiler::cmpfun()` with a `tryCatch` fallback to the uncompiled function, a function
that will not compile still runs.

## The cohort

The selection module returns the picked cohort as reactive accessors — the picked cores
(`cores()`), every library in the selection (`libs_all()`), and the picked list itself.
One core id is one soil sample read on both amplicons, so the amplicon switch chooses
which marker of the picked cores the library-level figures read. The practice and date menus
re-pick the list; the list itself is the single source of truth — no card filters the
selection again.

## Data access

`utils.R` talks to the database through `sql()`, a thin dbplyr/RSQLite wrapper. The
connection is kept for the session and re-opened whenever the database file is replaced,
so a pipeline rerun reaches an open dashboard at the next query. `pipe_root()` resolves
the pipeline checkout (see {doc}`../database/contract`); `published()` is the check it
walks on. The figures that need inputs outside the database — the phyloseq tree and the
Sankey flows — read the empress outputs of the pipeline checkout with helpful errors that
name the script to run. The three table families published as CSVs only (FAPROTAX,
PICRUSt2, composition) are read with `fread` directly.

The Browse database tab is the exception that proves the rule: it never recomputes and
never writes, reads through a read-only connection, and builds its SQL only from names the
database itself lists — so a renamed table or column shows up there as a changed catalogue
rather than a broken query.

## Figures are rebuilt

The dashboard's figures are its own copies of the pipeline's figure scripts — it rebuilds
them from the same published tables so a reader can pick an amplicon, a rank, a farming
practice or a sampling date instead of opening one PNG per combination. The pipeline keeps its
static PNG set for the manuscript and its figure audit (`dev/fig_audit.R`); the dashboard
keeps its own set interactive, drawing the same tables the PNGs were drawn from.

## The card pattern

Every figure sits in its own card with the controls that belong to it in a rail directly
to its left, so no figure is read with its sliders scrolled off another part of the tab.
The rails are sticky: a tall card scrolls past its own controls instead of leaving them
behind. The QC tab is the deliberate exception — there one filtered selection of libraries
drives every number, figure and flag on the tab, so a single rail belongs to the whole tab
and no card can disagree with another about what is in view.
