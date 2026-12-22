# Sphinx configuration for the KCBBE Dubbele Dijken documentation.
#
# Build from this directory:
#   make html   # build into _build/html
#   make live   # serve with auto-reload on http://127.0.0.1:8000
#
# The environment is the uv venv at the repo root (.venv-docs, see requirements.txt).

# -- Project information -----------------------------------------------------

project = "KCBBE Dubbele Dijken"
author = "Floris Menninga"
copyright = "2026, Floris Menninga"

# -- General configuration ---------------------------------------------------

extensions = [
    "myst_parser",
    "sphinx_copybutton",
    "sphinx_design",
    "sphinxcontrib.mermaid",
]

source_suffix = {
    ".rst": "restructuredtext",
    ".md": "markdown",
}

exclude_patterns = [
    "_build",
    "**/.DS_Store",
]

# MyST: colon fences (sphinx-design directives), definition lists, variable
# substitutions, and block attributes on directives.
myst_enable_extensions = [
    "colon_fence",
    "deflist",
    "substitution",
    "attrs_block",
]

# -- Options for HTML output -------------------------------------------------

html_theme = "furo"
html_static_path = ["_static"]
# Copied into the output root by sphinx itself (works with `make live` too): _extra/404.html
# is the page GitHub Pages serves for missing URLs. html_extra_path copies the contents of
# the directory, so _extra/404.html lands at the site root.
html_extra_path = ["_extra"]
html_title = "KCBBE Dubbele Dijken — pipeline & dashboard"
