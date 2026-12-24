# ---- Dossier: on-demand web lookups for organisms and pathways -----------------------------------
# The info button in every taxon and pathway row opens one modal that assembles what the web
# knows about the thing clicked: name resolution (the pipeline's labels are not always clean
# names), the local lineage (always available, offline), authoritative pages, a picture where
# one exists, and a short recent-literature list. Every fetch is cached on disk under the user
# cache dir and wrapped in tryCatch, so a machine without internet still gets the local half of
# the dossier. Nothing here runs on a timer or on render: lookups happen on the click only.

# ---- cache ---------------------------------------------------------------------------------------

lookup_cache_dir <- function() {
    d <- file.path(tools::R_user_dir("kcbbedashboard", "cache"), "dossier")
    dir.create(d, showWarnings = FALSE, recursive = TRUE)
    d
}

#' GET one URL into a parsed object (a JSON list, or character lines when as = "text"), caching
#' the parse for `ttl_h` hours. Any failure returns NULL: callers render their fallback instead
#' of crashing on the network.
lookup_get <- function(url, source, query, ttl_h = 24 * 30, as = c("json", "text")) {
    as <- match.arg(as)
    f <- file.path(lookup_cache_dir(),
                   paste0(gsub("[^A-Za-z0-9._-]+", "_", source), "_",
                          gsub("[^A-Za-z0-9._-]+", "_", query), ".rds"))
    if (file.exists(f) && difftime(Sys.time(), file.info(f)$mtime, units = "hours") < ttl_h)
        return(tryCatch(readRDS(f), error = function(e) NULL))
    tmp <- tempfile()
    got <- tryCatch({
        r <- httr::GET(url, httr::timeout(10), httr::write_disk(tmp, overwrite = TRUE),
                       httr::user_agent("kcbbedashboard - Dubbele Dijk research dashboard"))
        if (httr::status_code(r) != 200L) stop(httr::status_code(r))
        if (identical(as, "text")) readLines(tmp, warn = FALSE) else
            jsonlite::fromJSON(tmp, simplifyVector = FALSE)
    }, error = function(e) NULL)
    unlink(tmp)
    if (is.null(got)) return(NULL)
    saveRDS(got, f)
    got
}

# ---- name resolution ----------------------------------------------------------------------------

#' The pipeline's labels carry decorations a web lookup cannot use: the "(indet.)" suffix marks
#' a nearest-ranked ancestor rather than a resolved name, and ITS hypothesis names join genus
#' and epithet with an underscore. Returns NULL for placeholders ("unclassified", empty), else
#' list(name, rank, note).
lookup_resolve <- function(label) {
    if (length(label) != 1L || is.na(label) || !nzchar(trimws(label))) return(NULL)
    s <- trimws(label)
    note <- NULL
    if (grepl("\\(indet\\.?\\)\\s*$", s)) {
        s <- trimws(sub("\\s*\\(indet\\.?\\)\\s*$", "", s))
        note <- "the pipeline's label is a nearest-ranked ancestor, not a resolved name"
    }
    rank <- "genus"
    parts <- strsplit(s, "_", fixed = TRUE)[[1]]
    if (length(parts) == 2L && nzchar(parts[1]) && nzchar(parts[2])) {
        s <- paste(parts[1], parts[2])
        rank <- "species"
        note <- "UNITE hypothesis name: genus and epithet joined"
    }
    if (!nzchar(s) || identical(tolower(s), "unclassified")) return(NULL)
    list(name = s, rank = rank, note = note)
}

#' The lineage breadcrumb, local: the published taxa row of this taxon carries its own chain, so
#' the dossier shows one even with no internet. NULL when the label has no taxa row.
lookup_lineage <- function(amp, taxon) {
    x <- sql("SELECT kingdom, phylum, class, `order`, family, genus
              FROM taxa WHERE amplicon = ? AND taxon = ?", list(amp, taxon))
    if (!nrow(x)) return(NULL)
    cols <- c("kingdom", "phylum", "class", "order", "family", "genus")
    ch <- unlist(x[1, ..cols], use.names = FALSE)
    unique(ch[!is.na(ch) & nzchar(ch)])
}

# ---- web sources ---------------------------------------------------------------------------------

#' NCBI Taxonomy: esearch then esummary for one name. NULL when NCBI has no match or is
#' unreachable; the caller falls back to the higher rank itself.
lookup_ncbi <- function(name) {
    hit <- lookup_get(paste0("https://eutils.ncbi.nlm.nih.gov/entrez/eutils/esearch.fcgi?db=taxonomy",
                             "&retmode=json&retmax=1&term=", utils::URLencode(name)), "ncbi", name)
    id <- hit$esearchresult$idlist[[1]]
    if (is.null(id)) return(NULL)
    s <- lookup_get(paste0("https://eutils.ncbi.nlm.nih.gov/entrez/eutils/esummary.fcgi?db=taxonomy",
                           "&retmode=json&id=", id), "ncbi_summary", name)
    e <- s$result[[id]]
    if (is.null(e)) return(NULL)
    list(taxid = e$taxid, scientificname = e$scientificname, rank = e$rank, division = e$division)
}

#' OpenAlex works for a free-text query, five at a time, most relevant first.
lookup_literature <- function(query, n = 5) {
    x <- lookup_get(paste0("https://api.openalex.org/works?per-page=", n,
                           "&search=", utils::URLencode(query)), "openalex", query)
    w <- x$results
    if (is.null(w)) return(NULL)
    ch <- function(z, k) if (is.null(z[[k]])) "" else as.character(z[[k]])
    data.table(
        title = vapply(w, function(z) ch(z, "display_name"), ""),
        year  = vapply(w, function(z) if (is.null(z$publication_year)) NA_integer_ else
            as.integer(z$publication_year), NA_integer_),
        venue = vapply(w, function(z) {
            s <- z$primary_location$source
            if (is.null(s$display_name)) "" else as.character(s$display_name)
        }, ""),
        doi   = vapply(w, function(z) ch(z, "doi"), ""),
        url   = vapply(w, function(z) ch(z, "id"), ""),
        cited = vapply(w, function(z) if (is.null(z$cited_by_count)) 0L else
            as.integer(z$cited_by_count), 0L))
}

#' OpenAlex returns DOIs either as full URLs or bare identifiers. Keep qualified URLs intact
#' and add the DOI resolver only when needed.
lookup_doi_url <- function(doi) {
    if (length(doi) != 1L || is.na(doi)) return("")
    doi <- trimws(doi)
    if (!nzchar(doi)) return("")
    if (grepl("^https?://", doi)) return(doi)
    paste0("https://doi.org/", sub("^doi:\\s*", "", doi, ignore.case = TRUE))
}

#' A picture for the name: the Wikipedia page image when the page has one, else the first image
#' of a Commons search. The browser loads the file itself, so this needs no server bandwidth
#' beyond the two small API calls.
lookup_image <- function(name) {
    q <- utils::URLencode(name)
    w <- lookup_get(paste0("https://en.wikipedia.org/w/api.php?action=query&format=json&prop=pageimages",
                           "&pithumbsize=520&titles=", q), "wiki", name)
    th <- w$query$pages[[1]]$thumbnail$source
    if (!is.null(th)) return(list(src = th, credit = "Wikipedia"))
    cm <- lookup_get(paste0("https://commons.wikimedia.org/w/api.php?action=query&format=json",
                            "&generator=search&gsrnamespace=6&gsrlimit=1&gsrsearch=", q,
                            "&prop=imageinfo&iiprop=url&iiurlwidth=520"), "commons", name)
    ii <- cm$query$pages[[1]]$imageinfo[[1]]
    th <- ii$thumburl %||% ii$url
    if (!is.null(th)) list(src = th, credit = "Wikimedia Commons") else NULL
}

#' The KEGG ortholog entry, as flat text from the REST API, split into name, definition and the
#' pathway maps it sits in.
lookup_kegg <- function(ko) {
    ko <- sub("^ko:", "", ko)
    txt <- lookup_get(paste0("https://rest.kegg.jp/get/ko:", ko), "kegg", ko, as = "text")
    if (is.null(txt)) return(NULL)
    field <- function(tag) {
        i <- grep(paste0("^", tag, " +"), txt)
        if (!length(i)) return(character())
        out <- sub(paste0("^", tag, " +"), "", txt[i])
        j <- i + 1L
        while (j <= length(txt) && grepl("^ {5,}\\S", txt[j]) && !grepl("^[A-Z][A-Z0-9_]+ +", txt[j])) {
            out <- c(out, trimws(txt[j]))
            j <- j + 1L
        }
        out
    }
    pw <- field("PATHWAY")
    list(name = paste(field("NAME"), collapse = " "),
         definition = paste(field("DEFINITION"), collapse = " "),
         pathway_id = sub("^(map[0-9]+).*", "\\1", pw),
         pathway_name = sub("^map[0-9]+ +", "", pw))
}

# ---- the modal ------------------------------------------------------------------------------------

#' The info button every lookup entry point carries: a data-attribute payload the page script
#' turns into a Shiny input, so the table itself stays plain HTML.
dossier_btn <- function(kind, label, amp = "", note = "") {
    esc <- function(x) gsub("\"", "&quot;", gsub("&", "&amp;", as.character(x)), fixed = TRUE)
    sprintf(paste('<button type="button" class="btn btn-link btn-sm p-0 m-0 dossier-btn"',
                  ' title="Look this up on the web" data-kind="%s" data-label="%s"',
                  ' data-amp="%s" data-note="%s">&#9432;</button>'),
            kind, esc(label), esc(amp), esc(note))
}

dossier_links_ui <- function(name, extra = character()) {
    urls <- c("NCBI Taxonomy" = paste0("https://www.ncbi.nlm.nih.gov/search/?term=",
                                       utils::URLencode(name)),
              "GBIF" = paste0("https://www.gbif.org/species/search?q=", utils::URLencode(name)),
              "Wikipedia" = paste0("https://en.wikipedia.org/wiki/Special:Search?search=",
                                   utils::URLencode(name)))
    if (length(extra)) urls <- c(urls, extra)
    tagList(tags$p(class = "mb-0", lapply(names(urls), function(nm) tags$a(
        href = urls[[nm]], target = "_blank", rel = "noopener",
        class = "btn btn-sm btn-outline-secondary me-1 mb-1", nm))))
}

#' The modal shell. The identity half is local and renders immediately; the three fetched
#' sections (source card, picture, literature) fill in through their uiOutputs as each returns.
dossier_modal <- function(d) {
    kind <- d$kind %||% "organism"
    label <- d$label %||% ""
    if (identical(kind, "organism")) {
        res <- lookup_resolve(label)
        title <- label
        id <- if (is.null(res)) tagList(p(class = "text-muted mb-1",
                    "This label carries no name to look up; the search links below go on the raw label.")) else
              tagList(tags$p(class = "mb-1", tags$b(res$name),
                             if (!is.null(res$note)) tags$span(class = "text-muted",
                                                               sprintf(" - %s", res$note))))
        lin <- if (!is.null(res)) lookup_lineage(d$amp %||% "", res$name) else NULL
        if (is.null(lin) && !is.null(res)) lin <- lookup_lineage(d$amp %||% "", strsplit(res$name, " ")[[1]][1])
        lin_ui <- if (length(lin)) tagList(tags$p(class = "small text-muted mb-1",
                    "lineage in the published table:"),
                    tags$p(class = "small mb-2", paste(lin, collapse = " → "))) else NULL
        links <- if (!is.null(res)) dossier_links_ui(res$name) else dossier_links_ui(label)
        src_title <- "NCBI Taxonomy"
    } else if (identical(kind, "ko")) {
        title <- paste0("KEGG ", d$label)
        id <- tagList(tags$p(class = "mb-1",
            if (nzchar(d$note %||% "")) sprintf("Predicted gene: %s", d$note)))
        lin <- NULL; lin_ui <- NULL
        links <- tagList(tags$p(class = "mb-0", tags$a(
            href = paste0("https://www.kegg.jp/entry/", d$label), target = "_blank",
            rel = "noopener", class = "btn btn-sm btn-outline-secondary", "KEGG entry")))
        src_title <- "KEGG entry"
    } else {
        title <- d$label
        id <- tagList(p(class = "small text-muted mb-1",
            "FAPROTAX groups are literature-defined metabolic guilds with no database page of",
            "their own; the dossier links the group to the project pages and to its literature."))
        lin <- NULL; lin_ui <- NULL
        links <- dossier_links_ui(gsub("_", " ", d$label %||% ""),
                                  extra = c("FAPROTAX" = "https://pages.uoregon.edu/slouca/LoucaLab/archive/FAPROTAX2/lib/php/index.php",
                                            "paper (Science 2016)" = "https://doi.org/10.1126/science.aaf4507"))
        src_title <- "About this group"
    }
    # the close button is explicit: this shiny version renders none of its own, and a modal a
    # reader cannot close reads as a stuck dashboard
    modalDialog(size = "l", easyClose = TRUE, fade = TRUE,
        title = tagList(
            tags$div(class = "d-flex w-100 justify-content-between align-items-center",
                     tags$span(tagList(tags$span(class = "text-muted", "Dossier: "),
                                        tags$b(title))),
                     tags$button(type = "button", class = "btn-close",
                                 `data-bs-dismiss` = "modal", `aria-label` = "Close"))),
        tagList(
            card(class = "mb-3", card_header("Identity"), id, lin_ui, links),
            layout_columns(col_widths = c(8, 4),
                card(card_header(src_title), uiOutput("dossier_src", height = "100%")),
                if (identical(kind, "organism"))
                    card(card_header("Picture"), uiOutput("dossier_img"))),
            card(card_header("Recent literature"), uiOutput("dossier_lit"))))
}

#' Fallback modal for when dossier_modal() would throw: a fresh modal that says so, so a broken
#' label can never leave the previous dossier on screen as if nothing had happened.
dossier_error_modal <- function(d, e) {
    modalDialog(size = "l", easyClose = TRUE,
        title = tagList(
            tags$div(class = "d-flex w-100 justify-content-between align-items-center",
                     tags$span(tagList(tags$span(class = "text-muted", "Dossier: "),
                                        tags$b(d$label %||% ""))),
                     tags$button(type = "button", class = "btn-close",
                                 `data-bs-dismiss` = "modal", `aria-label` = "Close"))),
        p(class = "text-danger", "The dossier could not be built: ", conditionMessage(e)))
}

#' The fetched source card: NCBI for organisms, the KEGG entry for KOs, the project links for
#' FAPROTAX groups. NULL-fetching degrades to a muted line, never an error.
dossier_src_ui <- function(d) {
    if (is.null(d)) return(tagList())
    kind <- d$kind %||% "organism"
    if (identical(kind, "ko")) {
        k <- lookup_kegg(d$label)
        if (is.null(k)) return(tagList(p(class = "text-muted", "KEGG did not answer (offline or error).")))
        tagList(tags$p(tags$b(k$name)),
                if (nzchar(k$definition)) tags$p(class = "small", k$definition),
                if (length(k$pathway_id)) tagList(tags$p(class = "small text-muted mb-1", "in pathway maps:"),
                    tags$p(class = "small",
                           do.call(tagList, lapply(seq_along(k$pathway_id), function(i)
                               tags$a(href = paste0("https://www.kegg.jp/entry/", k$pathway_id[i]),
                                      target = "_blank", rel = "noopener",
                                      paste0(k$pathway_id[i], " ", k$pathway_name[i]),
                                      tags$br()))))),
                tags$p(class = "small text-muted", sprintf("KEGG ortholog %s", d$label)))
    } else if (identical(kind, "faprotax")) {
        tagList(p(class = "small",
            "The group shares in this dashboard are the published FAPROTAX annotation of the",
            "selection: taxa mapped to metabolic functions from the literature of cultured",
            "strains (Louca, Parfrey & Doebeli, Science 2016; FAPROTAX 2)."))
    } else {
        res <- lookup_resolve(d$label)
        if (is.null(res)) return(tagList())
        n <- lookup_ncbi(res$name)
        if (is.null(n) && identical(res$rank, "species"))
            n <- lookup_ncbi(strsplit(res$name, " ")[[1]][1])
        if (is.null(n)) return(tagList(p(class = "text-muted",
            "NCBI Taxonomy has no entry for this name (or did not answer); the search links above cover it.")))
        tagList(tags$p(tags$b(n$scientificname),
                       tags$span(class = "text-muted", sprintf(" - %s, NCBI taxid %s", n$rank, n$taxid))),
                if (!is.null(n$division) && nzchar(n$division))
                    tags$p(class = "small", sprintf("NCBI division: %s", n$division)),
                tags$p(class = "small text-muted",
                       "NCBI names follow the published taxonomy of the type strains; the pipeline's",
                       "reference (SILVA / UNITE) can differ where a lineage is unclassified."))
    }
}

#' The picture card, or the sentence saying there is none.
dossier_img_ui <- function(d) {
    if (is.null(d) || !identical(d$kind %||% "organism", "organism")) return(tagList())
    res <- lookup_resolve(d$label)
    if (is.null(res)) return(tagList(p(class = "text-muted", "No name to search a picture for.")))
    im <- lookup_image(res$name)
    if (is.null(im)) return(tagList(p(class = "text-muted",
        "No picture for this label on Wikipedia or Wikimedia Commons.")))
    tagList(tags$img(src = im$src, style = "max-width:100%;border-radius:6px;"),
            tags$p(class = "small text-muted mt-1 mb-0",
                   sprintf("%s; the page carries the image license.", im$credit)))
}

#' The literature list for whatever the dossier is about: the resolved name, the KEGG name when
#' the KO is known, the humanised group name for FAPROTAX.
dossier_lit_ui <- function(d) {
    if (is.null(d)) return(tagList())
    kind <- d$kind %||% "organism"
    query <- if (identical(kind, "ko")) {
        k <- lookup_kegg(d$label)
        if (!is.null(k) && nzchar(k$name)) k$name else (d$note %||% "")
    } else if (identical(kind, "faprotax")) {
        gsub("_", " ", d$label %||% "")
    } else {
        res <- lookup_resolve(d$label)
        if (is.null(res)) d$label else res$name
    }
    if (!nzchar(query)) return(tagList(p(class = "text-muted", "Nothing to search the literature for.")))
    x <- lookup_literature(query)
    if (is.null(x) || !nrow(x)) return(tagList(p(class = "text-muted",
        "OpenAlex returned nothing for this query (offline or no match).")))
    tagList(tags$ul(lapply(seq_len(nrow(x)), function(i) {
        w <- x[i]
        doi <- lookup_doi_url(w$doi)
        tags$li(tags$a(href = if (nzchar(doi)) doi else w$url,
                       target = "_blank", rel = "noopener", w$title),
                 if (nzchar(w$venue)) tags$span(class = "text-muted",
                     sprintf(" - %s %s", w$venue, if (is.na(w$year)) "" else w$year)),
                 tags$span(class = "text-muted", sprintf(" (cited %d)", w$cited)))
    })),
    tags$p(class = "small text-muted mb-0",
           sprintf("The five most relevant OpenAlex works for \"%s\"; relevance, not evidence.", query)))
}